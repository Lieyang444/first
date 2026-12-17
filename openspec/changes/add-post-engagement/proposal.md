# Proposal

## Why

帖子详情页今天只有读侧：`backend/src/main/java/com/example/app/post/` 提供 5 条端点（列表、详情、创建、更新、删除），没有任何读者反馈通道。前端 `frontend/src/app/(posts)/posts/[id]/page.tsx` 因此渲染不出一块交互区——读者既不能表态（赞同/反对）、不能留存（收藏），也不能讨论（评论/回复）。这三件事是内容型站点的最低闭环，也是 `add-posts-management` 归档时在 proposal Out of Scope 里明确推后的一项。

第二动因是复用刚交付的身份机制：`implicit-current-user-for-post-writes` 把"调用者是谁"收成了 `CurrentUser` 参数与 `CurrentUserArgumentResolver`（ADR-0012），但它只服务写侧的"必须登录"。三个子资源同时需要另一种形态——**公开可读、但响应里含"我和这条资源的关系"**（我投了什么、我有没有收藏、这条评论我能不能删）。这类端点缺凭据时 MUST NOT 失败，否则未登录读者连赞同数都看不到。所以本单元要在同一套解析机制上补一个"可缺席"的调用者值，而不是在每个 controller 里各自 `try 拿一下拿不到就算了`——后者正是刚被消灭的那种复制。

第三个动因是一处必须现在钉死的隐私与耦合判断：评论要显示作者昵称，而 `user_account` 只有 `email`（`AuthDtos.UserPublic` 逐字为 `id, email, status, createdAt`，无昵称、无头像列）。评论列表是**公开端点**，直接把 email 放出去等于把注册邮箱向全网枚举。本单元必须决定"公开可见的作者标识是什么、由谁生成"，不能留给前端去猜。

## What Changes

- 后端新增三张表（`V4__post_engagement_tables.sql`）：`post_comment`（两级线程 + 软删）、`post_vote`（每人每篇至多一票，取值 +1/-1）、`post_bookmark`（每人每篇至多一条）。全部落在既有 `com.example.app.post` 包所对应的域内，MUST NOT 新建 `engagement` 包（backlog `engagement-reuse-post-package-and-current-user`）。
- 后端新增 8 条端点：投票 `GET/PUT /api/posts/{id}/vote`、收藏 `GET/PUT /api/posts/{id}/bookmark`、评论 `GET /api/posts/{id}/comments`、`GET /api/posts/{id}/comments/{commentId}/replies`、`POST /api/posts/{id}/comments`、`DELETE /api/posts/{id}/comments/{commentId}`。写侧声明 `CurrentUser`，公开读侧声明新增的 `OptionalCurrentUser`。
- 新增 `OptionalCurrentUser` 与 `OptionalCurrentUserArgumentResolver`：与 `CurrentUserArgumentResolver` 共用同一套凭据抽取与认证接缝查询，差别只在失败口径——写侧 fail-closed 成 401，读侧降级为"匿名"并照常返回。
- 新增 `PostAuthorDirectory` 只读端口（批量按 id 取公开标识），实现读 `user_account.email` 并在服务侧掩码成 `前 3 码点 + "***"`，公开视图里 MUST NOT 出现完整邮箱、也 MUST NOT 出现 `author_id`（沿用 `PostViews.java:13` 那条"authorId 不在视图里"的在册契约决定）。
- 前端新增三个客户端组件并挂到详情页：`VoteButtons`（👍/👎 计数、已选项高亮、乐观更新失败回滚）、`BookmarkButton`（`Bookmark`/`BookmarkCheck` 填充切换、乐观更新失败回滚）、`CommentSection`（`CommentList` 顶层评论含内嵌回复、`CommentItem` 头像/昵称/内容/时间/回复、`CommentInput` 发布与回复）。
- 明确排除四件事：不做评论编辑与分页楼中楼无限展开（超出首屏所需，登记 backlog）；不动 `posts.reply_count`（该列是首页热门榜的承重列，动它等于改已归档的首页契约）；不做 `PostView` 键集变更（投票数走独立端点，`PostViewKeySetTest` 的键序锁 MUST NOT 改）；不做前端登录闭环（今天全仓无代码写入令牌，见 Impact）。

## Capabilities

### New Capabilities

- `post-engagement`：读者反馈三资源的可见性口径、身份相关字段的生成规则、两级评论的完整性约束、软删后的呈现口径，以及"公开读 + 身份相关字段"这类端点缺凭据时 MUST NOT 失败的判定口径。单列一条能力（而非三条）的理由是三资源共享同一条读侧降级口径与同一条"身份参数即授权声明"约束，拆三条会让同一条 Requirement 逐字重复三遍。

### Modified Capabilities

无。逐条核对 `openspec/specs/posts/spec.md` 的 11 条 Requirement 后确认：它们规定的是文章自身的状态码、错误体形状、判定顺序与 `PostView` 键集，本单元不新增也不改动 `PostView` 的任何键，只在同前缀下新增子资源端点，因此不触发 MODIFIED。

## Impact

- 后端 main（全在 `com.example.app.post`）：新增迁移 `V4__post_engagement_tables.sql`；新增 `OptionalCurrentUser`、`OptionalCurrentUserArgumentResolver`、`PostAuthorDirectory`/`JdbcPostAuthorDirectory`；新增评论侧 `PostComment`/`PostCommentRepository`/`JdbcPostCommentRepository`/`PostCommentService`/`PostCommentController`/`PostCommentRules`/`CommentNotFoundException`；新增投票与收藏侧各自的 service/repository/controller；新增出参持有类 `EngagementViews` 与错误体 `CommentGone`；改 `PostApiAdvice`（加 comment 404 handler，**仍是同一个 advice**，不加第二个）、`PostExceptionWithId`（访问器 `postId()`/`truncatedPostId()` 泛化为 `resourceId()`/`truncatedResourceId()`，纯内部改名、wire 不变）、`PostConfig`（新 bean）、`PostCurrentUserHttpTest` 所在的解析器注册点（同一个 `WebMvcConfigurer` 追加第二个解析器）。
- 后端守卫：`ResponseSurfaceArchitectureTest.ALLOWED_BY_PACKAGE` 的 `com.example.app.post` 条目须登记新增出参（这是该清单设计好的增长方式，见它自己的注释「§5.5 转绿两条，§6.2 再加四条」）；`FORBIDDEN` 须新增 `PostComment`、`VoteChoice` 两件——**新域落地时就先登记**，与 `Post`/`PostStatus` 同一手法。MUST NOT 动 `NESTED_MAP_EXEMPTIONS` 或任何豁免面断言。
- 前端：新增 `src/components/posts/vote-buttons.tsx`、`bookmark-button.tsx`、`comment-section.tsx`（含 `comment-list.tsx`/`comment-item.tsx`/`comment-input.tsx`）；扩展 `src/lib/api/posts.ts` 或新增 `src/lib/api/engagement.ts`；详情页 `src/app/(posts)/posts/[id]/page.tsx` 挂载三块；新增对应 vitest 用例。
- 未登录态的诚实登记：`frontend/src/lib/auth-session.ts:3-6` 明文「今天全仓没有任何代码会写入令牌」（登录/注册页是静态骨架），所以 `readAccessToken()` 恒返回 `null`，"已选项高亮""收藏已填充"在真实浏览器里今天**不可观测为真**。本单元把登录分支完整实现并用测试注入凭据覆盖两个分支，同时把"登录闭环未交付"登记到 backlog，MUST NOT 为了让界面好看而伪造一个已登录态。
- 在册阻塞照实登记：帖子域实现整体未入库（backlog `land-posts-domain-code-after-auth-unit`），本单元新增代码同样编译期依赖未入库的 `com.example.app.auth.AccessTokenSubjectResolver`，实施与验证在工树完成，提交须与该条一并结算；未经用户授权不提交。
