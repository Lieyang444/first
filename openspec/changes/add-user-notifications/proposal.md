# add-user-notifications

状态：propose（待人工批准；批准前不写产品代码，`AGENTS.md` 规则 1/2）。三个用户模块变更的第二个（B 链），依赖见 Impact 末段。

## Why

互动写路径今天「纯写不发事件」。三条写路径实测：投票 `post/JdbcPostVoteRepository.java:38-49`、评论 `post/PostCommentService.java:89`、收藏的置态写入——三者都只落自己的表，不通知任何人。被赞、被评论、被回复的作者因此完全无从得知，内容型站点的反馈闭环缺一整段：写侧有动作、读侧有列表，中间「有人对你做了件事」这层不存在。

第二，仓内没有任何通知设施。`backend/src` 全量检索 notification/unread 只命中 `onUnreadableBody`（JSON 不可读处理器，如 `post/PostApiAdvice.java:43`），是假命中；`V1`–`V10` 十次迁移里没有 notification 相关表；前端 `lib/notice*.ts` 是「用户面提示文案」能力（`user-facing-notices`），与通知中心无关；顶栏 `components/site-chrome/site-header.tsx:91-119` 现在只有一个 CTA 位，`components/ui/` 只有 4 件、没有未读徽标。也就是说本单元从零建表、从零建页、从零建一个徽标件。

第三有几处必须现在裁决、留给实现会出事的具体问题：

- **没有事件总线，也不许引入**。`typed-response-surface` 明令该能力零新增依赖（`openspec/specs/typed-response-surface/spec.md:108`），仓内 grep 无 EventBus。所以「最小发布点」只能是在既有写事务内同步扇出，扇出异常随主事务回滚（宁可让用户重按一次赞，也不产出无法补偿且无人知晓的缺失通知）。
- **通知类型必须同时容纳 `post_*` 与 `attraction_*`**。互动表有两套（`V4__post_engagement_tables.sql`、`V9__attraction_engagement_tables.sql`），前端 `lib/api/engagement.ts:39-42` 证明同一组件已跨两域复用；只挂帖子域会让景点的收藏与评论永远不产生通知。
- **已读模型三选一必须选对**。每行 `read_at` 时间戳是唯一能支持「已读/未读双向切换」的形态（标未读即 `SET read_at = NULL`）；用户级游标做不到单条切换，独立 `notification_reads` 表要两处反连接。「全部已读」则相反，用 O(1) 的用户级水位线表，判未读谓词为 `read_at IS NULL AND created_at > watermark`，避免一次 UPDATE 上万行。
- **实时性不能靠常驻连接**。不引入 WebSocket（要自研重连、心跳、退避，而本模块两个子功能都是单向服务端到客户端），也不用 SSE（Next.js `maxDuration` 上限与代理缓冲会把常驻流变成需额外运维的组件）。替代方案是轮询：未读汇总前端固定 30 秒一次 + 路由切换与 `visibilitychange` 立即拉、页面隐藏暂停、打开的会话内 5 秒一次（C 链复用），多标签页用 `BroadcastChannel` 共享一次拉取。
- **合规缺口必须显式登记**。《网络信息内容生态治理规定》第 16 条要求显著便捷的投诉举报入口，而举报的落点与处置链路涉及一张独立表与后台，本单元不做（见 Out of Scope），风险如实登记在 Impact。

## What Changes

- **数据**：新增 `V12__user_notifications.sql`——`user_notification`（存「状态」而非「事件」：`category(interaction|system)`、`type`、`actor_id`、`target_type/target_id`、`snapshot_title`/`snapshot_excerpt`、聚合列 `group_key`/`aggregated_count`/`actor_ids`、`read_at`、`expire_at`）、`user_notification_cursor`（`user_id` 主键 + `watermark`，承载「全部已读」的 O(1) 水位线）、`dm_block`（`PRIMARY KEY (user_id, blocked_user_id)`，双向拉黑关系表）。三条索引：`(user_id, id)`、`(user_id, read_at, id)`、`(expire_at)`。`dm_block` 归本单元建表而由 C 链复用，理由见 design D-9。
- **后端**：新增包 `com.example.app.notification`（`NotificationIssue`、`NotificationFanoutService`、`NotificationService`、repository、`NotificationViews`、`NotificationController`、`NotificationApiAdvice`）；在帖子与景点两域的三条互动写路径内各加一处最小扇出调用；新增清理任务（未读保留 90 天、已读 30 天）。
- **端点**：`GET /api/notifications?category=&cursor=&size=`（200 `{items,nextCursor}`，公开可缺席读、匿名不 401）、`PUT /api/notifications/{id}/read`（`{"read":true|false}`，200 返回该条与服务端计数）、`PUT /api/notifications/read-all?category=`（只清当前分类，200 新计数）、`GET /api/unread-summary`（200 `{notifications, directMessages}` 真实计数）。
- **契约**：新增 `contracts/notification.openapi.yaml`，同批进 `contract.lock` 与 `NotificationOpenApiContractTest.LOCKED_SHA256`，`make contract-doc` 重生成总览。
- **前端**：新页面 `app/(account)/notifications/page.tsx`（Tab：全部/未读/互动/系统，复用链接式 Tab 先例 `components/posts/post-sort-tabs.tsx`、`components/home/spot-city-filter.tsx:1-30`）；新增 `components/account/unread-badge.tsx`（`components/ui/` 现无徽标件，这是本单元唯一的新 UI 基件）；顶栏铃铛入口挂 `site-header.tsx:91-119`；`content/notifications.ts` + `content/notifications-copy.ts` + `lib/api/notifications.ts` + `components/account/notifications-failure.ts`；未读汇总轮询件（30 秒 + `visibilitychange` + `BroadcastChannel`）。
- **徽标两级口径**：一级入口（顶栏铃铛）只给红点，回答「有没有」；二级入口（通知页 Tab、分组标题）给精确数字并 99+ 截断；未读为 0 时元素整体移除而非灰点；`aria-label` 并入计数（如 `Inbox, 4 unread`），MUST NOT 只靠颜色传达。
- **状态口径**：沿用 A 链的 P0–P6 区块仲裁与 Q0–Q2 页面仲裁（页面级未登录门禁由 A 链交付的 `SignInGate` 承载），本单元新增的是「聚合行的展开与计数扣减」「全部已读的不可撤销确认」「乐观消点与以服务端计数校准」三态。

## Impact

- **受影响的 specs**：新增 capability `user-notifications`（本目录 delta，11 条 Requirement / 31 个 Scenario）；MODIFIED `homepage-site-chrome`「全站顶栏与 Hero 出血相接」（本目录另有一份 delta，1 条 Requirement / 6 个 Scenario，在 A 链归档后的文本上二次整段替换）。`posts` 与 `post-engagement` 的 MODIFIED 无——三条互动写路径的**响应字节、状态码、判定顺序零变化**，本单元只在其事务内追加一次扇出调用；若某条路径的既有 HTTP 判据因本单元而变，视为缺陷而非预期。
- **后端 main**：迁移 `V12__user_notifications.sql`；新包 `notification`；改 `post`/`attraction` 两域的三条写路径（各一处调用，MUST NOT 抽成事件总线或异步线程池）；改 `AuthSecurityConfig` 补放行行（`/api/notifications/**` 与 `/api/unread-summary` 属需登录，`/api/notifications` 的公开可缺席读走 `OptionalCurrentUser`，仍需放行行）。
- **后端守卫**：`ResponseSurfaceArchitectureTest.ALLOWED_BY_PACKAGE` 登记新出参、`FORBIDDEN` 登记域对象（`Notification`、`NotificationCategory`、`NotificationType`），MUST NOT 放宽任何豁免面断言；`actor_ids` 用 `VARCHAR(512)` 存 JSON 串而非 JSON 类型（避开 MySQL/H2 类型差异）。
- **前端**：顶栏 `site-header.tsx` 是全站承重件，加铃铛须同步核对窄屏退化与 `min-h-11` 触控面积；新增轮询件不得引入新依赖（`BroadcastChannel` 与 `setInterval` 足够）。
- **规则文档**：`.codebuddy/rules/api-conventions.md` §2「没有分页：无 `page`/`offset`/`cursor`」「要加分页，先开变更」——本单元正式引入 keyset 游标 `{items,nextCursor}` 与 `size` 参数，归档时须按实现真值校正该节（与 A、C 链同一份收敛，避免三处口径漂移）。
- **合规风险（如实登记）**：本单元的通知条目**不含**举报入口。法规要求的便捷投诉举报入口在用户内容侧已有评论，在通知侧缺失；入口与其处置链路单独立项（C 链交付举报表与消息侧入口，通知条目侧的入口作为同表复用项在同一立项内补）。本单元不伪造一个只弹提示不落库的入口。
- **性能与规模化取舍**：未读计数先 `COUNT` 现算、不建冗余计数器列（与 ADR-0013:23 的「不维护反范式计数」偏好一致）；MySQL 与 H2 都不支持 partial index，未读计数完全依赖 `(user_id, read_at, id)` 复合索引；Redis 短 TTL、fan-out on write、每日对账列为「规模化再补」，本单元不做。
- **回滚**：V12 只新增表与索引，回滚即停用四条端点与通知页、摘除顶栏铃铛；三条写路径的扇出调用点各是一行，可原位摘除。
- **依赖**：`add-user-profile`（A 链——`CurrentUserReader` 端口、`(account)` 路由组与域内 404、`P0–P6` 状态机与 `SignInGate` 外框、`content` 单源与归一层手法）与 `add-frontend-auth-pages`（M0 登录闭环，其 P-1~P-5 待人工裁决）。今天全仓无令牌写入路径，「收到通知」在真实浏览器里尚不可观测为真；本单元用测试注入凭据取证并诚实登记，MUST NOT 伪造未读数。

## Out of Scope

1. 举报入口与其处置链路（含后台）。单独立项；本单元不实现「只弹提示不落库」的假入口。
2. WebSocket/SSE 常驻推送、移动端推送、邮件补齐。轮询口径见 Why 第四点与 design D-6。
3. 通知的个性化推荐与频控策略（免打扰时段、聚合窗口调优）。报告已建议单独立项。
4. 系统公告的**发布后台**。本单元只落 `category=system` + `type=announcement` 的读取与呈现口径，公告的产生方式（人工插库或后台）不在范围内。
5. Redis 缓存、分区分表、fan-out on write、读写混合（DTIM）等百万级方案；反范式未读计数列。
6. 关注/粉丝关系与「互关可见」类可见性策略；暗色模式；i18n。
7. 通知的删除与清空（只承诺已读切换、全部已读与到期清理，不承诺用户手删单条）。
