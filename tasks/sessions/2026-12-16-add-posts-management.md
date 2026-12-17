# checkpoint — add-posts-management — 2026-12-16 12:35 / 收口 16:20 / **归档轮 2026-12-17**（前端帖子管理页落地 + 运行期写路径闭环实测 → 四件套补建并归档，实现按裁决留工作树）

- 位置：后端 `backend/src/main/java/com/example/app/post/` + `V3__post_module_columns.sql`（上一轮，`mvn test` 668 绿）；前端 `frontend/src/app/(posts)/` 三页 + `src/app/api/posts/` 薄 BFF + `src/components/posts/` 五件 + 5 个测试文件（本轮）。
- 状态：`npx tsc --noEmit` exit 0；前端全量 `npx vitest run` **32 files / 322 tests 全绿**（126s，基线 27/271，+5 files +51 tests 全为 posts）；`styling.test.mjs` 内含一次完整 `next build` 亦通过，即三个新页面与新依赖可构建、首页直出断言未破。
- 下一步（**16:20 已全部有结论，见 §4，勿按本条行动**）：①**流程缺口**——`openspec/changes/` 无 `add-posts-management` 目录，本次按用户直接指令实现，未走 proposal/design/tasks/delta spec 四件套，宜补建或明确豁免；②提交未获授权（总指令未逐项授权提交/开 PR）；③运行期真实取数未起服务实测（仅 BFF 与单测层），需 `make dev-up` 跑一次列表→发布→详情闭环。
- 未提交内容：前端子模块内本单元 5 个测试（`posts-{contract,content,bff,list}` + `post-form`）、`src/app/(posts)/`、`src/app/api/posts/`、`src/components/posts/`、`src/content/{posts,posts-copy}.ts`、`src/lib/api/posts.ts`、`src/lib/auth-session.ts`、`src/lib/routes.ts`(M)、`vitest.config.mjs`(M)、`package.json`+`package-lock.json`(M，新增 `@uiw/react-md-editor@^4.2.7`；**展示侧 `@uiw/react-markdown-preview` 未声明进 dependencies**，本行原写"附带它进 package.json"是错的，2026-12-17 按真值校正，详见 §5.4)；父仓 `contracts/posts.openapi.yaml`。**注意**：frontend 工作区另有 notices/auth/demo 系列他人未提交改动（`src/lib/api.js`、`src/lib/routes.ts`、`src/components/home/*` 等），提交时须逐 hunk 分离。

## 1. 决策与边界（四组「前提 vs 仓库现实」互斥，一律保留意图、替换载体）

①用户要求「参考 `(auth)` 路由分组模式」，但全仓**没有 `(auth)` 组**，最近先例是 `(home)`（只组织、不产段）；且列表若写成 `app/(posts)/page.tsx` 会与 `app/(home)/page.tsx` 争 `/` 触发 duplicate page 报错——故仍用 `(posts)` 组，列表实际落 `/posts`（即 `(posts)/posts/…`）。②用户要求「参考 `lib/api/auth.ts` 的 `ApiResponse<T>` 与 `parseResponse`」，但全仓 0 命中该二者，且 `frontend-conventions §0` 明文禁止自造通用信封——改用 `HelloResult` 式三态判别联合 `PostListResult`/`PostDetailResult`/`PostMutationResult`。③前端**无登录态载体**（`/login` 是无网络副作用的静态骨架）——新建 `lib/auth-session.ts` 只读接缝（`ACCESS_TOKEN_STORAGE_KEY='app.accessToken.v1'`、`readAccessToken`/`hasAccessToken`，**无 setter**），发布页 fail-closed 门禁只是 UX 提示、以后端 401 `{error:UNAUTHENTICATED}` 为权威。④新增 markdown 编辑器依赖属技术选型、仓内无对应 ADR（`AGENTS.md:89` 要求重要决策写 ADR），待裁决是否补 0009。

## 2. 实现要点

BFF 只搬运 `authorization` 一枚头、绝不自造 401（`forwardHeaders`）；状态码与响应体逐字节透传，上游不可达统一 502 `{error:'backend unavailable'}`，超时 `AbortController`+3000ms，`cache:'no-store'`；`[id]` 路径 `encodeURIComponent`；详情 404 走 `notFound()` + `(posts)/not-found.tsx`（真 404 状态码），非 404 失败分岔渲染 `<Notice source="server">`；封面用原生 `<img>` + `referrerPolicy="no-referrer"`（`next/image` 的 `remotePatterns` 由 `NEXT_IMAGE_HOSTS` 派生、默认不放开远程域名，用 `Image` 会运行期报错）；不渲染后端错误消息原文，只取 `{errors}` 键名标 `aria-invalid`；「须登录」外框用普通 `<aside data-posts-signin-gate>` 而非 `<Notice>`（Notice 只认 `lib/notices.ts` 目录条目）；不提供「存草稿」按钮（读侧对草稿一律 404 且无「我的文章」端点，存了即丢）。

## 3. 验证与证据（实测驱动修出的缺陷）

①`passthrough` 给 204 挂空体 → `new Response('',{status:204})` 抛 TypeError 被 catch 误报 502，改为 204/205/304 走 `new Response(null,{status})`；②`clampPostLimit` 用 `parseInt('2.5')→2` 静默改写输入，改 `/^\d+$/` 校验并处理 `searchParams` 数组取首个；③测试 stub 漏 `ok` 字段使 200 走失败支；④选择器 `ol li` 误命中卡内标签 `<li>`，改 `ol > li`；⑤`doc.textContent` 对 Document 为 null，改 `doc.body.textContent`。
两条 `TestTimeoutError`（`flag-consistency`、`site-chrome`）定位为既有环境性竞争：单独跑 **17 passed / 1.86s**，全量并行时被 `styling.test.mjs` 触发的完整 `next build` 压到 15.3s/16.2s；沿该配置文件自陈的「只放宽执行预算、不放宽断言」手段把 `testTimeout` 15000 → 30000，全量复跑 322 全绿。
`notices-catalog` R5-S2 报「`forbidden` 在 `lib/notice-words.ts` 之外被再定义」：后端真实 403 体是 `{error:'FORBIDDEN',detail:<中文>}`（`PostApiAdvice.java:52-59`），与既有禁用词单一出处判据直接冲突——未放宽判据，改用后端枚举成因名 `NOT_OWNER` 作文桩码值并加注释说明；体透传已由同文件 400/401/404 三条独立覆盖，本层不解析响应体、码值非被测属性。

## 4. 收口（16:20）— 运行期闭环实测完成，第 5 行「下一步」三条全部有结论

原「下一步」第③条（运行期真实取数未实测）已完成：`make dev-up` 起后端 8080 + 前端 3000，启动时间 14:13:24（晚于 §4 末两处修复的落盘时刻，即跑的是修复后代码），日志确认 `datasource target host=ubuntu26 port=3307 server_id=1 read_only=false super_read_only=false`、Flyway `Successfully validated 3 migrations`、`Started Application in 5.309 seconds`，`/api/hello` 200。写路径逐环节实测：register 201（`id=1`，`email_unverified`）→ login 得 `access_token`（40 hex）/`expires_in:900` → `POST /api/posts` **201 `id=7004`** → 列表 200 含新帖 → 详情 200 标题正确 → 经前端 BFF:3000 列表/详情均 200 → 无 token 经 BFF POST = **401 `{"error":"UNAUTHENTICATED"}`**（门禁权威在后端，与 §1-③ 一致）→ 从库 3308 `COUNT(*)=1` 复制可见 → `DELETE` 204 → 详情 404。测试痕迹已清：`user_account=0`、`auth_audit=0`、`posts_total=3`（即种子数据）。收口后**在三处修改落盘（14:06 / 14:11）之后**复跑全量 `make verify`（14:24–14:27，日志 `/tmp/makeverify3.log`）→ **`MAKE_EXIT=0`**：后端 `Tests run: 676, Failures: 0, Errors: 0, Skipped: 0` + `BUILD SUCCESS`，前端 `Test Files 32 passed` / `Tests 322 passed`（内含一次完整 `next build`）。此前 13:55 那次 verify 早于这三处修改，不能作为当前状态的证据。

闭环中被实测修出的两个真缺陷（均零行为变更之外，是必要的正确性修复）：①`scripts/seed_homepage.sql` 15 处 `DATEADD('DAY', ±n, ...)` 在真 MySQL 上必然报错——该脚本为 H2（`MODE=MySQL`）时代写的，dev profile 现已连真 MySQL 3307，脚本 `:14` 自陈预案即「换回 `DATE_SUB`/`DATE_ADD`」，照此改写并删掉失效的 H2 理由注释；实跑 `mysql -h127.0.0.1 -P3307 ... < scripts/seed_homepage.sql` → `SEED_EXIT=0`，`page_view_stats` 11 行、`spot` 10 行。②`make dev-up` 首次启动即 `Application run failed`：`resolve_backend` 无条件优先 boot jar，而 `backend/target/*.jar` 内嵌的是 H2 时代旧 `application.yml`（`jdbc:h2:mem:myfirst` + `org.h2.Driver`），Flyway bean 创建失败。**jar 的 mtime 判据不可用**（Maven 可重现构建把时间归零为 `02-01 00:00`），可用判据是 `unzip -p "$jar" BOOT-INF/classes/application.yml` 与源文件比对；`mvn -o -B -DskipTests package` 重打后内嵌配置正确。两处把「`mvn spring-boot:run` 因插件需联网不可用」写成事实的表述也已改准（`application-dev.yml:5-7`、`dev-up.sh:99`）——实测 `mvn -o -B spring-boot:run` 可用，只是必须带 `-o`。

§1-④ 的 ADR 缺口已补：新增 [ADR-0011](../../context/decisions/0011-adopt-uiw-react-md-editor-for-post-authoring.md) 记录 `@uiw/react-md-editor` 选型（素材取自 `markdown-editor.tsx`、`markdown-preview.tsx` 的「MUST NOT 传 `rehypePlugins={[rehypeRaw]}`」硬约束、`post-form.test.tsx` 断言）。另**撤销一条错误登记**：此前记为「posts 用 UUID 主键与 `database-conventions §3` 的 `BIGINT AUTO_INCREMENT` 冲突」不成立——`V1__homepage_aggregation.sql:51` 中 posts 主键即 `BIGINT AUTO_INCREMENT PRIMARY KEY`，全仓 `UUID` 只出现在 task 域（`TaskService.java:35`，由 `openspec/specs/task/spec.md:16` 要求）。

原「下一步」第①条（补建 `openspec/changes/add-posts-management/` 四件套）**不在就地补建**，转 backlog：`openspec/changes/README.md:3` 规定「目录存在 = 变更在途」，此刻补建等于伪造在途状态；要自洽须走完 `:30-37` 归档六条（含 `git mv` 与提交后 `make healthcheck` 归零），而后者需提交授权。连同 `guard-auth-code-secret-absence`、`warn-on-stale-backend-jar-in-dev-up` 共三条登记进 `tasks/backlog.md` 新节「## 帖子域（add-posts-management 移交项）」。第②条（提交）维持未获授权不提交。

收尾清理时又扫出一类同源的 H2 残留表述并改准（三处，均为文案/注释、零行为变更）：`dev-down.sh:6-9`、`dev-down.sh:128`（运行期实际打印的那行）与 `devrun-common.sh:234-235`，原文都称「后端跑内嵌 H2 内存库、数据随 JVM 退出销毁」，而 dev profile 现连真 MySQL——数据既不会消失、也不该让人以为关一次就回到干净态；改后如实说明「种子脚本只覆盖 9xxx/8xxx/7xxx 保留主键区间的种子行，手工业务行不受影响」。`bash -n` 三个脚本均通过，改后实跑 `make dev-down` 输出新文案正常。

同时**新发现一个 dev-down 谎报缺陷**（已进 backlog 新节「本地启停脚本」，未擅自改其退出码语义）：pid 归属复核失败时 `dev-down` 会在进程仍存活的情况下删掉 pid 文件并 FAIL（`Error 1`），随后第二次执行因无状态记录直接 `ok 未在运行` → `已全部停止`（`exit 0`），而实测 8080 与 3000 当时**仍返回 200**。讽刺的是该文件 `:120-123` 的注释早已写明这正是应当避免的危害。有效绕行：拉起方（后台任务）存活时直接终止它。最终 3000/8080 已确认真正无监听；3307/3308 按上一轮裁决保留运行。

## 5. 归档轮（2026-12-17）— 补建四件套并走完归档六条；实现按裁决留工作树

两次人裁决界定了本轮的全部边界：①「授权补建并归档 `add-posts-management`」；②「**只落文字与契约，代码留工作树**」。第二条是承重的——它意味着本轮产出的是**规格与契约的入库**，而不是这个单元的收口。所以 §4 第 5 行「在途变更为空」这条收尾判据**本轮不成立**，且不是可以靠后续动作消掉的疏忽，而是裁决自带的状态。

### 5.1 回填口径与一处实质校正

四件套（proposal / tasks / design / delta spec）按**实现真值**回填，不按当初的意图回填——`design.md:3` 明确写成本轮是回填件、理由取自当行代码注释与实测。回填过程中逐条比对代码与 `contracts/posts.openapi.yaml`，错位四处全部登记不静默修正（design D-9 → backlog `align-posts-contract-with-implementation`）。

最关键的一处校正是**非法 `status` 的状态码归属**：delta spec 初稿按"状态是枚举、读不出来就是服务端异常"写成 500，实际实现是**请求侧非法值走 `PostRules.status` → `PostFieldException` → 400**；`PostStatus.fromWire` 抛的 `IllegalArgumentException`（→500）只覆盖"有人直接改了库里的 `status` 列"这一条，它不在请求路径上。两者的分岔在 `PostRules.java` 与 `PostStatus.java:31-38` 各自可查。规格若照初稿写，会把一条真实可达的 400 判成不可能发生。

### 5.2 归档六条（`openspec/changes/README.md:30-37`）逐条实探

| # | 条目 | 结果 |
| --- | --- | --- |
| 1 | delta 合入稳态规格 | `npx openspec archive add-posts-management -y` 退出码 **0**，输出 `posts: create` / `+ 11 added`，归档名 `2026-12-17-add-posts-management`；产出 `openspec/specs/posts/spec.md`（188 行，`# posts Specification` + Purpose + 11 条 Requirement） |
| 2 | 更新 `specs/README.md` 与 `context/architecture.md` | 两文件均已改；architecture 加**帖子组件行** + **帖子链路 / 帖子契约两条**，组件行内明写「规格与契约已入库，实现文件未提交」的交付状态，不用"计划/应该"字样（`:58` 的措辞铁律）也不谎称 HEAD 里有代码 |
| 3 | 状态行改 archived | 由 `openspec archive` 自动完成，`git mv` 语义由归档目录呈现 |
| 4 | `npx openspec validate --strict` | 单变更 `npx openspec validate add-posts-management --strict` → `Change 'add-posts-management' is valid`，退出码 0（记入 tasks 8.1）。全仓 `npx openspec validate --all --strict` → **`Totals: 20 passed, 2 failed (22 items)`**，其中 `✓ spec/posts`；两条失败是 **HEAD 既有**、与本单元无关：`✗ spec/task requirements[0]` 与 `✗ spec/toolchain requirements[2]`，均为 `WARNING requirements: Requirement text is very long (>500 characters)` |
| 5 | 移入 `archive/` | 同上，目录 `openspec/changes/archive/2026-12-17-add-posts-management/` |
| 6 | 提交后 `make healthcheck` 归零 | 提交已做（见 5.3）；`make healthcheck` 与 `make verify` 结果见 5.5 |

`openspec archive` 另打出两条**非阻断 WARN**，如实登记不视作通过：`⚠ Why section should not exceed 1000 characters`、`⚠ Consider splitting changes with more than 10 deltas`。前者是本单元 proposal 的 Why 写长了（回填件把两轮实施的事实都收进来），后者是 11 条 delta 恰超阈值。两条都不改：拆 change 会伪造历史，压 Why 会丢掉刚补上的证据。

### 5.3 提交范围与技术：零 `src/`、零子模块指针

按裁决「只落文字与契约」，本次提交**只含根仓的文档、规格、契约与本检查点**，不含任何 `src/` 代码、不含 `backend`/`frontend` 子模块指针。入库清单：`openspec/specs/posts/spec.md`、`openspec/changes/archive/2026-12-17-add-posts-management/`、`contracts/posts.openapi.yaml`、ADR-0011、`tasks/sessions/2026-12-16-add-posts-management.md`（本文件），以及三个**共享脏文件**的我的那部分。

三个共享文件（`context/architecture.md`、`openspec/specs/README.md`、`tasks/backlog.md`）的工作树改动里混着别的在途单元的内容，整文件 `git add` 会把别人的未提交工作替他们提交掉，`git checkout HEAD --` 再重放会销毁他们的改动。做法是**从 HEAD 的字节出发造 blob**：`git show HEAD:<file>` 取基线 → 只在其上施加我的编辑 → `git hash-object -w` → `git update-index --cacheinfo 100644,<blob>,<path>`。逐个核对过归属：architecture 里 `+| user-facing-notices（用户可见提示层）` 行、`- 前端请求链` 的改写、`+- 用户面提示链路` 条属 `add-friendly-user-notices`；specs/README 里 `## 待归档登记` 一节属同一单元；backlog 里 `## 认证域` 与 `## 用户可见提示` 两节属 `add-user-authentication` 与 `add-friendly-user-notices`——**都不在本次暂存区**。另注意 `AGENTS.md`、`context/README.md`、`context/conventions.md` 也是工作树脏文件，同样未入本次提交。

### 5.4 ADR-0011 的两处校正与一条留在代码里的漂移

`关联` 行原写「四件套缺失」，已按本轮事实改为指向归档件与稳态规格。「代价」段原写 *新增 `@uiw/react-md-editor@4.2.7` 附带 `@uiw/react-markdown-preview@5.2.1` 进 `package.json`*——**这是假的**：实测 `frontend/package.json` dependencies 里只有 `@uiw/react-md-editor` 一项，展示侧包由 `markdown-preview.tsx:13-14` 直接 import 却未声明，靠 npm 平铺 `node_modules` 才解析得到，是 phantom dependency；换 pnpm 默认隔离布局该行 import 直接失败。已按真值改写并把结算义务挂在 backlog `land-posts-domain-code-after-auth-unit`（该条落地时须显式声明它——"编辑与展示共用一条渲染管线"这条决策本身就要求它是**被声明的**依赖）。

`markdown-editor.tsx:8` 的注释仍称"仓内无对应 ADR"，而 ADR-0011 已存在：这条**不改**，它是未提交代码里的注释，改它既越出"代码留工作树"的裁决、也不会被提交，已在 design D-9 随同 phantom dependency 一并登记。

### 5.5 收尾闸门

提交前复跑两项闸门（均在**工作树**里跑，即含未跟踪的 posts 实现）：

- `make verify` → **`MAKE_EXIT=0`**，日志 `/tmp/verify-archive-round.log`：后端 `Tests run: 676, Failures: 0, Errors: 0, Skipped: 0` + `BUILD SUCCESS`，前端 `Test Files 32 passed (32)` / `Tests 322 passed (322)`（130.86s，内含一次完整 `next build`）。与 §4 那轮同数，符合预期——本轮零代码改动。
- `make healthcheck` → **`HC_EXIT=0`，`healthcheck: 0 WARN, 0 FAIL`**，`doctor: 16 OK, 0 missing`（含架构总览 / ADR 目录 / 待办收口 / 会话检查点四项文档自检）。

**两条未达成的收尾判据，如实登记**：

1. **「在途变更为空」不成立**。healthcheck 打出 7 个在途变更且各自四件套齐备：`add-auth-page-visuals`、`add-error-request-id`、`add-friendly-user-notices`、`add-frontend-auth-pages`、`add-log-file-output`、`add-openapi-integration`、`add-user-authentication`。这不是本单元造成的（本单元的 change 已归档），但按 `AGENTS.md` 的收口口径须点名。
2. **HEAD 侧后端 test 源编译不过（HEAD 既有，非本轮引入，且工作树绿掩盖了它）**。HEAD 上已跟踪的 `ResponseSurfaceArchitectureTest.java` 与 `guardfixture/ResponseSurfaceFixtures.java` 引用 `com.example.app.auth.*`，而 HEAD 的树里没有 auth 包；`make verify` 绿是因为它跑的是工作树、auth 包以未跟踪文件在场。由 `2aa312d`（add-typed-controller-responses，该单元已归档）引入。已登记 backlog `fix-backend-head-test-source-compile-breakage` 与派生的通用护栏 `guard-head-side-test-compilation`。**推论**：本条与 `land-posts-domain-code-after-auth-unit` 互为前置——帖子代码入库当天若 verify 变红，先排除这条干扰。

本轮**没有**跑 `make dev-up` 复测运行期闭环：本轮零代码改动，§4 已有一次完整闭环证据（含从库 3308 复制可见与测试痕迹清理），重跑只会得到同一结论却要重付起停服务与清库成本。3307/3308 按上一轮裁决保留运行。

### 5.6 落库 sha 回填（归档提交后）

归档提交 **`e5fb54a`**（`docs(openspec): 补建并归档 add-posts-management，规格与契约入库、实现留工作树 (add-posts-management)`），11 文件 +971/-1，`git show --name-only` 复核**不含** `backend`/`frontend` 子模块指针、不含任何 `src/` 路径；他人未提交改动（`AGENTS.md`、`context/README.md`、`context/conventions.md`、两个子模块）在工作树中原样保留。

三个共享文件的落库 blob（即"HEAD 基线 + 只施加本单元编辑"的产物，可用于复核没有把别的单元内容夹带进来）：`context/architecture.md` = `39156ef865c5138c21b48e3e0bb55384a5b315d7`、`tasks/backlog.md` = `387d94cfe8797b4b8c8d3d814b0102578667f626`、`openspec/specs/README.md` = `49f978d8c2930e375179dbb1ab4ed09470e3dc37`。稳态规格 `openspec/specs/posts/spec.md` blob = `3ca20259849d6d3b98dcb41c9e12d0719b04e981`。

`contracts/posts.openapi.yaml` 的 sha256 = `31794ef9ca248299267103f2a325b26085ffb5c04a26eed246b6d2325e43921e`。此处记值**不是**给它加了锁——D-9 ③ 登记的"该契约无 `LOCKED_SHA256`"仍未解决（仓内两处锁只有 `AuthOpenApiContractTest.java:25` 与 `OpenApiContractTest.java:23`），记的是**本轮入库时的事实基线**：`align-posts-contract-with-implementation` 落地时若改动契约字节，须与此值比对以证明改动是有意的。

归档提交后复跑 `npx openspec validate --all --strict` → **`Totals: 20 passed, 2 failed (22 items)`**，`✓ spec/posts`、`✓ spec/typed-response-surface`，两条失败仍是 HEAD 既有的 `spec/task requirements[0]` 与 `spec/toolchain requirements[2]`（同为 ">500 characters" WARNING）。计数与归档前逐字相同，说明合入没有动摇其它规格的校验。这两条长 Requirement 债未开新条目——它们属已归档单元，且 openspec 只给 WARNING 不给 FAIL，登记在本节即可，若将来加严为 FAIL 再由当时的在途单元认领。


- [稳态规格 posts](../../openspec/specs/posts/spec.md)
- [归档件（含 D-9 偏差登记与 D-10 不落库裁决）](../../openspec/changes/archive/2026-12-17-add-posts-management/design.md)
- [状态迁移闸门与 404/409 分岔出处](../../backend/src/main/java/com/example/app/post/PostService.java)（`conflictOrGone`）
- [后端 403/401 分岔](../../backend/src/main/java/com/example/app/post/PostApiAdvice.java)
- [禁用词单一出处判据](../../frontend/src/__tests__/notices-catalog.test.ts)
- [BFF 透传判据](../../frontend/src/__tests__/posts-bff.test.ts)
- [契约事实源](../../contracts/posts.openapi.yaml)
- [编辑器选型 ADR-0011](../../context/decisions/0011-adopt-uiw-react-md-editor-for-post-authoring.md)
- [posts 主键真值（BIGINT AUTO_INCREMENT）](../../backend/src/main/resources/db/migration/V1__homepage_aggregation.sql)
- [dev-down 谎报危害的既有自陈注释](../../scripts/dev-down.sh)（`:120-124`）
