# design — add-posts-management

回填件：下面每条决策都是 2026-12-16 实施时实际做出的选择，理由取自当时的实测与当行代码注释，不是事后重构的"理想理由"。D-9 是本变更的偏差登记（契约与实现的错位、依赖声明缺失、注释漂移），一律登记不静默修正。

## D-1 路由落点：`(posts)` 组 + `/posts`，列表不占根路径

指令要求参考 `(auth)` 组，但全仓没有该组，唯一先例是 `(home)`（只组织、不产生路径段）。沿用同型件即 `app/(posts)/posts/**` → 路径 `/posts`。不可写成 `app/(posts)/page.tsx`：它与 `app/(home)/page.tsx` 都解析到 `/`，Next 直接 duplicate page 构建期报错（实测）。备选是把列表做成 `app/posts/page.tsx` 不用组，否决——那会让"帖子域三页"失去一处统一的域内 `not-found.tsx` 挂载点。

## D-2 前端返回形状：三态判别联合，不自造 `ApiResponse<T>`

指令要求参考 `lib/api/auth.ts` 的 `ApiResponse<T>` 与 `parseResponse`，全仓 0 命中，且 `frontend-conventions §0` 明文禁止自造通用信封。改按仓内已有的 `HelloResult` 式写法给出 `PostListResult`/`PostDetailResult`/`PostMutationResult` 三态判别联合：把"链路失败"与"后端拒绝了"表达成不同类型，而不是一个信封里的两个可空字段——信封一旦允许 `{ok:true, error:…}` 同时成立，判据就退化成"猜哪个字段先写"。

## D-3 登录态：只读接缝 + 门禁权威在后端

前端没有任何登录态载体（`/login` 是无网络副作用的静态骨架）。新建 `lib/auth-session.ts` 只给读侧接缝（`readAccessToken`/`hasAccessToken`），**刻意不提供 setter**：本单元不负责登录流程，留一个 setter 就会长出第二条"前端以为已登录"的事实源。发布页的 fail-closed 外框（`<aside data-posts-signin-gate>`）只是 UX 提示，权威判据是后端 401 `{error:UNAUTHENTICATED}`。不用 `<Notice>` 承载它，因为 Notice 只认 `lib/notices.ts` 的在册条目。

## D-4 写路径的判定顺序与三处失败合流（本域最需要机器守住的一段）

顺序是 401 → 404 → 403，且**顺序本身是安全属性**：把 403 排在 404 之前，任何人拿一个不存在的 id 就能收到 403，从此 404 变成"这篇文章存在"的可靠探针，归属检查就成了可枚举 id 空间的信息来源（`PostService.java:20-27`）。三处刻意合流：① 凭据不可用的五种成因（无头、前缀非 `Bearer`、令牌空、接缝缺席、令牌不存活）合流成同一个 401——区分"没令牌"与"令牌过期"有用，区分"不存在"与"已吊销"则是把凭据探测面交出去；② 公开读面的"草稿"与"不存在"合流成同一个 404，否则任何人可枚举出哪些 id 是未发布文章；③ 路径 `id` 格式非法也进 404，**刻意不做 id 格式预校验**——一旦为格式非法返回 400，一致性就出现可探测的裂缝。

与写面刻意不对称的是：写面按"存在→归属"两判、**不看状态**（作者必须能改自己的草稿），读面只看状态、不看归属。两面各自自洽、交叉处无矛盾。

## D-5 不用事务、每条写路径恰好一条语句

`PostService` 零 `@Transactional`（`backend-conventions §2.1` 说事务"只住 service 方法"，那是限制不是配额）。每条写路径一条语句，原子性由数据库对单语句的保证给出；"状态与 `published_at` 必须同一条 UPDATE"这件事被下沉成 `PostRepository#update` 的契约。留一个空事务只会让人误以为这里有多语句需要保护。并发用乐观闸门：`UPDATE … WHERE id=? AND author_id=? AND status=?`，影响 0 行时**回读**该行来区分 404（行真没了）与 409（状态被并发改掉）——不回读就只能在这两者里猜一个。

## D-6 `publishedAt` 只在状态真的翻转时刷新

对一篇已发布文章重复 PUT `status=published` 不刷新 `publishedAt`。否则反复 PUT 就成了操纵热榜排序的手法（热榜按 `published_at` 倒序读 `posts`，见 `RankingQueryRepository`）。这条判据把"内容编辑"与"发布时刻"这两个语义分开：前者推 `updatedAt`，后者只在状态变化时推 `publishedAt`。

## D-7 PUT 是整体替换：省略即可清空，但 `status` 例外

`coverImage`/`tags` 省略即清空（`null`/`[]`）——那是 PUT 的应有语义，本域没有 PATCH，若省略即保留就等于悄悄提供了 PATCH。`status` 例外：省略视为"状态不变"而不是"回落草稿"，因为让省略一个字段静默把已发布文章撤下首页，是一个客户端无法从请求体读出的副作用。这条不对称写在 `PostService.java:117-119`，规格里拆成两条 Scenario 分别钉住。

## D-8 与 `add-friendly-user-notices` 的禁用词判据冲突：不放宽判据，改测试夹具

`notices-catalog` 测试有一条 R5-S2 判据「后端错误码值不得在 `lib/notice-words.ts` 之外被再定义」。帖子域真实 403 体是 `{error:'FORBIDDEN',detail:<中文>}`（`PostApiAdvice.java:52-59` 的 `Reason.NOT_OWNER.wire()`），直接拿它当测试桩码值会撞该判据。**没有放宽判据**，而是把该用例的码值换成后端枚举成因名 `NOT_OWNER` 并加注释说明；理由是该层不解析响应体、码值不是被测属性，而体的透传已由同文件 400/401/404 三条独立覆盖（检查点 §3）。

## D-9 契约与实现的错位：登记，不静默修任何一侧

回填规格时逐条比对代码与 `contracts/posts.openapi.yaml`，测出四处错位。共同处置原则是**不就地改代码、也不就地改契约**：契约的字节改动会牵动 `add-openapi-integration` 的覆盖面守卫，代码的改动属另一条变更的授权范围；本变更只把它们变成在册条目（`tasks/backlog.md` 的 `align-posts-contract-with-implementation` 与 `land-posts-domain-code-after-auth-unit`）。

| # | 错位 | 代码真值 | 契约文本 | 规格写法 |
| --- | --- | --- | --- | --- |
| ① | PUT 的 400 | 有：`PostApiHttpTest.java:475-489` 断言非法字段返回 400 | `contracts/posts.openapi.yaml:87-129` 的 PUT 只声明 200/401/403/404/409，无 `'400'` | 规格按代码真值写 400（「整体替换语义」的 title/content 缺失即 400） |
| ② | `PostInput.description` | POST 省略 `status` ⇒ `draft`；PUT 省略 ⇒ 状态不变 | `:213-215` 写「省略时后端按 published 处理」 | 规格按代码真值写，并各给一条 Scenario |
| ③ | 无 sha 锁 | — | `sha256sum` = `31794ef9…`，但 `LOCKED_SHA256` 实测只存在于 `AuthOpenApiContractTest.java:25` 与 `OpenApiContractTest.java:23` | 规格不声称"契约有字节锁"；唯一机器锁是前端 `posts-contract.test.ts` 的字段集结构锁 |
| ④ | BFF 的 204 处理不对称 | `[id]/route.ts:30-32` 特判 204/205/304；`route.ts:23-28` 无此特判 | 契约集合端点无 2xx 空响应 | 规格的 204 Scenario 只承诺单篇路由；集合侧登记为潜在不对称（今日无调用路径触发：POST 恒 201） |

另有两处非契约漂移，随 `land-posts-domain-code-after-auth-unit` 一并处理：`@uiw/react-markdown-preview@5.2.1` 被 `markdown-preview.tsx:13-14` 直接 import 但 `package.json` dependencies 里没有它（phantom dependency，严格安装器下会当场炸），ADR-0011 第 31 行却称它"进 `package.json`"——本轮已按实现真值校正该句；`markdown-editor.tsx:8` 注释仍称"仓内无对应 ADR"而 ADR-0011 已存在。

## D-10 本轮不落库的裁决与其代价

人裁决「只落文字与契约，代码留工作树」。代价必须写明：**归档后的稳态规格描述的行为，在 HEAD 的树里并不存在**（`openspec/specs/posts/spec.md` 指向的代码全部在未跟踪文件里）。这是对 `openspec/specs/README.md` 铁律 2「内容必须与代码实际行为一致」的一种特殊状态——内容**与真实存在并通过验证的代码一致**，但那部分代码尚未提交。之所以仍选择归档而不是继续在 backlog 挂着：backlog 的 `:75` 明写「取得提交授权后一次性做完，不要只建目录」，而本变更的规格内容是已验证事实的结算，长期不入库会让 `context/architecture.md` 的组件行无处可指。落库的阻塞与解除条件见 `proposal.md` Impact 第 6 条。
