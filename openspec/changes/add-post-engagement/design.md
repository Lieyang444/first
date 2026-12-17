# Design — add-post-engagement

## D-1 三张表留在 post 包与 posts 所属域，不新建 `engagement` 包

三资源的代码全部落在 `com.example.app.post`。硬约束来自常驻守卫 `ResponseSurfaceArchitectureTest`：`:487-491` 那条组件层豁免面断言是 `containsExactlyInAnyOrder` **恰为两件**，新开一个带 advice 的包会让它判红，而消红最省事的路径是往豁免清单再加一件——那正是该守卫自证用例明令禁止的"静默扩大豁免面"。留在 post 包的连带收益是 `PostApiAdvice` 的 `basePackages = "com.example.app.post"` 天然覆盖新 controller，八条端点的错误映射零新增配置；代价是这个包会继续变大（现状 20 个 main 文件），但"包大小"没有守卫看护而"豁免面"有，两害取其轻。已在 backlog 记为 `engagement-reuse-post-package-and-current-user`，本单元落地即销。

## D-2 公开读 + 身份相关字段：新增 `OptionalCurrentUser`，而不是在 controller 里 try 一下

投票数、收藏态、评论的"我能不能删"都要知道调用者是谁，但这四类端点缺凭据时 MUST NOT 失败——未登录读者看赞同数是正常需求。ADR-0012 的 `CurrentUser` 是 fail-closed 的（拿不到凭据就抛 `PostAccessDeniedException`），复用它会让 `GET /api/posts/{id}/vote` 对匿名读者回 401。

方案是给同一个解析器族加第二个类型：`OptionalCurrentUser`，`supportsParameter` 只认这个类型，`resolveArgument` **永不抛**——凭据缺失、前缀不符、接缝缺席、令牌不存活一律解析成"缺席"。两个解析器共用同一套抽取逻辑（`CurrentUserArgumentResolver` 里那个静态方法），所以"什么算可用凭据"这条口径仍然只有一处定义。这是刻意的不对称：**写侧的失败必须显形，读侧的失败必须静默降级**，因为读侧失败没有任何可补救动作——弹登录框是打断，把计数藏起来是撒谎。

读侧因此存在一处真实歧义：`myVote: null` 既可能是"这个用户没投票"也可能是"本请求没识别出身份"。本单元把这个消歧责任交给客户端并写进规格：前端手里有没有令牌是它自己的事实（`readAccessToken()`），它据此决定是显示真实态还是显示登录引导，而不是让后端猜。MUST NOT 为了让后端"自证身份"而在读侧回 401。

## D-3 评论的公开作者标识：掩码邮箱前缀，由后端生成，视图里没有 `author_id`

`user_account` 没有昵称也没有头像列（`AuthDtos.UserPublic` = `id, email, status, createdAt`），而评论列表是公开端点。三种可行形态里：直接出 `email` 等于把注册邮箱向全网枚举，排除；出 `author_id` 让前端渲染"用户 12"，与 `PostViews.java:13` 那条在册契约决定（「`authorId` 不在视图里」）正面相撞，而且会打开"按 id 枚举用户"的面，排除；所以后端生成一个不可逆的短标识——`user_account.email` 本地部分的前 3 个码点 + `"***"`（本地部分不足 3 码点则全取再加 `"***"`）。

取前 3 码点而不是完整邮箱是隐私上界的选择：3 个字符的组合空间远小于邮箱本身，无法据此还原地址，同时足以让两条评论在视觉上可区分。头像不引入任何图片素材，由前端按 `authorLabel` 做确定性首字符 + 调色，MUST NOT 用随机色（刷新一次换一色会让同一个人看起来像两个人）。

跨域读表手法有先例：`JdbcRankingQueryRepository` 早就在跨域读 `posts` 的 `reply_count`/`published_at`（V3 迁移头注逐字讨论过这条依赖）。因此 `PostAuthorDirectory` 是一个**只读端口**、只有一个批量方法 `Map<Long, String> labelsOf(Collection<Long> ids)`、MUST NOT 提供写路径。批量而非逐条，是为了让一页评论的作者查询是 1 次查询而不是 N 次。

## D-4 投票与收藏用 PUT 幂等置态，不用 POST/DELETE 对

`PUT /api/posts/{id}/vote` 收 `{"value": 1|-1|0}`，`PUT /api/posts/{id}/bookmark` 收 `{"bookmarked": true|false}`，两者都返回资源的完整状态而不是 204。选这个形状的理由是乐观更新的正确性：前端点一下要先改界面再发请求，失败要回滚——如果接口是 POST/DELETE 两个动词，"当前态"要由前端自己推（我上次点的是什么、有没有可能点了两次），并发点击或失败重试就会推出一个和服务器不一致的态。幂等置态让"客户端想要的态"和"服务器最终记下的态"是同一个值，重试天然安全（网络超时后重发同一个 PUT 不会把赞翻成取消）。`value: 0` 表示取消投票，MUST NOT 用 DELETE，因为"取消"在这里是一个业务态而不是资源不存在——收藏取消后 `bookmarked: false` 仍是一个可读事实。

每人每篇至多一条由库级复合主键 `PRIMARY KEY (post_id, user_id)` 承担，MUST NOT 依赖"先查再插"的应用层判重（并发双击会插出两行）。同一个人从 👍 改 👎 是 `UPDATE` 同一行的 `value`，不是删了再插——后者在两个请求交错时会留下"两票"或"零票"的中间态。

## D-5 评论只做两级，父评论完整性走应用层，软删保留节点

`parent_id IS NULL` 是顶层评论，非空即回复，且回复的回复一律挂到顶层（两级封顶）。这条约束 MUST NOT 用 CHECK 或生成列表达（H2 与 MySQL 的 CHECK 报错文本不一致、生成列的 NULL 唯一语义有差，V2 迁移头注已逐条裁决过这类方言件），完整性走应用层：创建时校验父评论存在、属于同一篇文章、本身是顶层评论，任一不满足都回 **400 字段错误 `parentId`**，而不是 404。选 400 的理由是回显一个任意 commentId 会新开一处 id 回显面（posts 侧为路径 id 回显专门建了 64 码点截断守卫，见 `PostExceptionWithId`），而"父评论不存在"本质是请求字段非法；这与"请求 `status` 非法走 400 而不是 500"是同一个已实测的取向。

软删（`deleted_at`）不删行。删除一条有回复的评论如果物理删行，它的回复就挂空了——要么整串消失（读者看不到上下文），要么变成孤儿（下次查询查不出来）。所以删只是置 `deleted_at`，读取时该节点内容替换成固定文案「该评论已被删除」、`deleted: true`、`can_delete: false`，其回复照常呈现。重复删除第二次回 **404**，与 posts 侧「删一篇不存在的工作 404 而不是 204」的在册口径逐字对齐。

## D-6 回复内嵌首屏窗口 + 独立回复端点，评论计数用 COUNT 不碰 `posts.reply_count`

`GET /api/posts/{id}/comments` 返回顶层评论的分页，每条内嵌至多 5 条回复与**精确的** `replyCount`（wire 键，值来自 COUNT）；超出窗口由 `GET /api/posts/{id}/comments/{commentId}/replies` 取。内嵌而不是让前端逐条去拉，是为了避免"一页 20 条评论 → 21 次请求"的 N+1：服务端用一次 `WHERE parent_id IN (...)` 把这一页所有回复捞回来分组。内嵌而非全量，是为了不让一条被刷到几千回复的帖子把首屏撑爆——窗口是常数，响应上界因此可静态算出。

评论数不用 `posts.reply_count`。该列是 V1 占位表留下的、首页热门榜的承重列（`JdbcRankingQueryRepository` 按 `ORDER BY reply_count DESC` 读它，V3 头注逐字写明"动这两列即动首页已归档契约"）。让评论写入它，等于让一个已归档的排序契约在没人评审的情况下改变语义。所以评论计数走 `COUNT(*)`，`reply_count` 保持"无写入者"的原状并登记 backlog。

## D-7 错误形状复用既有四件套，新增的只有 comment 404

400 复用 `PostFieldException` → `PostFieldErrors {errors:{字段:文案}}`；401/403 复用 `PostAccessDeniedException` → `PostDenied {error, detail}`（403 用于"评论不是你的"）；404 新增 `CommentNotFoundException` → 新增错误体 `CommentGone {error, commentId}`。不复用 `PostGone` 是因为它的第二个键名是 `postId`——拿它回"评论不存在"会让字段名说谎。新增 handler 挂在**同一个** `PostApiAdvice` 上：`theExemptionSurfaceIsExactlyTheRegisteredAdvice` 断言豁免面恰为一个 advice，再加一个 advice 类就会撞上它，且本就没有理由这么做。投票/收藏没有 409——它们是幂等置态（D-4），不存在乐观并发失败面。

`PostExceptionWithId` 的两个访问器随之内命名为泛化名（`resourceId()`/`truncatedResourceId()`）：这个类今天同时被"文章不存在""文章冲突""评论不存在"三种失败共用，继续叫 `postId()` 会在第三条路径上说谎。改名是纯内部的（wire 不变、`PostGone` 与 `PostConflict` 的键名不动），且这个类是本会话刚建的未入库文件，改名成本此刻最低。

## D-8 前端三个组件都是客户端组件，凭据只决定"能不能提交"，不作授权判据

三块都挂在详情页服务端组件之下的客户端边界里（`'use client'`），因为它们的态由交互产生、且只有浏览器能读到令牌。乐观更新统一按这个顺序：改本地态 → 发请求 → 用响应态覆盖（响应是最终真值，本地推算是过渡态）→ 失败则回滚到请求前的态并给一行可读提示。MUST NOT 在失败时静默保留乐观态：那会让界面和服务器不一致且用户无从发现。

未登录时三块都呈现但不可提交：投票与收藏点击后不发明本地态、不假装有数，而是给一行"登录后即可表态/收藏"的引导；评论输入区呈现但提交禁用并说明原因。这条口径与 `auth-session.ts` 的 fail-closed 纪律一致：读到令牌为 null 就是未登录，UI 不猜、不降级成"匿名也能提交"。真正的授权判据始终在后端（写侧无可用凭据即 401），前端那一层只是决定请求带不带 `Authorization` 头。

## D-9 为什么今天看不到"已投票高亮"，以及怎么让它可验证

`auth-session.ts:3-6` 明文「今天全仓没有任何代码会写入令牌」，登录/注册页是 `add-auth-page-visuals` 的静态骨架。所以真实浏览器里 `readAccessToken()` 恒为 null，用户点名要的两处登录态可观测行为（已投票项高亮、收藏图标填充）今天都不会出现。本单元**不伪造**这个态：不改登录页、不塞一个测试令牌进 localStorage。可验证性改由测试承担——用例分别 mock `readAccessToken()` 返回 null 与返回一枚令牌，断言未登录分支呈现引导态且不发写请求、已登录分支发出带凭据的请求并按响应高亮。同时登记 backlog：登录闭环交付后，这两处需要一次真实浏览器手验，测试替身不能替代它。
