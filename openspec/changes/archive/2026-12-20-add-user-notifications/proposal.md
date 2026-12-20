# add-user-notifications

状态：propose（待人工批准；批准前不写产品代码，`AGENTS.md` 规则 1/2）。三个用户模块变更的第二个（B 链），依赖见 Impact 末段。

## Why

互动写路径今天「纯写不发事件」。三条写路径实测（行号为「主写完成后应插入扇出调用」的位置）：投票 `post/PostVoteService.cast` :82→:83、评论 `post/PostCommentService.create` :90→:91、收藏 `post/PostBookmarkService.set` :68→:69——三者都只落自己的表，不通知任何人。被赞、被评论、被回复的作者因此完全无从得知，内容型站点的反馈闭环缺一整段：写侧有动作、读侧有列表，中间「有人对你做了件事」这层不存在。

第二，仓内没有任何通知设施。`backend/src` 全量检索 notification/unread 只命中 `onUnreadableBody`（JSON 不可读处理器，如 `post/PostApiAdvice.java:43`），是假命中；`V1`–`V11` 十一次迁移里没有 notification 相关表（`V12` 槽位空，本单元占它）；前端 `lib/notice*.ts` 是「用户面提示文案」能力（`user-facing-notices`），与通知中心无关；顶栏真路径是 `components/site/site-header.tsx`（`site-chrome/` 只是规格与测试的命名，不是目录），A 链已在 `:121-137` 交付账号区（`data-account-area` 在 `:125`、`ROUTES.ME` 在 `:129`、`ROUTES.LOGIN` 在 `:133`），品牌与导航在 `:91-119`、CTA 在 `:139-150`——**铃铛挂账号区，不是挂 CTA 位**；`components/ui/` 只有 4 件（`alert`/`button`/`card`/`reveal`）、没有未读徽标；`lib/routes.ts:4-28` 有 `ME` 与 `PROFILE_EDIT` 但**没有 `NOTIFICATIONS`**，`app/(account)/` 下也没有 `notifications/`。也就是说本单元从零建表、从零建页、从零建一个徽标件与一条路由。

第三有几处必须现在裁决、留给实现会出事的具体问题：

- **没有事件总线，也不许引入**。`typed-response-surface` 明令该能力零新增依赖（`openspec/specs/typed-response-surface/spec.md:108`），仓内 grep 无 EventBus。所以「最小发布点」只能是**在主写完成后同步调用扇出器**。这里有一条原提案写错的实测前提必须纠正：**不存在「随主事务回滚」这回事**——`PostVoteService.java:32`、`PostCommentService.java:17`、`PostBookmarkService.java:23`、`PostService.java:13` 的类注逐字声明不使用 `@Transactional`，全仓 `@Transactional` 实测只在 `auth/AuthenticationService`。为扇出去给这三条写路径补事务，等于改动帖子域既有语义、越出本单元范围。故人已裁决为**最终一致**：主写必成、通知可缺，扇出失败只记日志与错误计数，不回滚互动。
- **通知类型只落帖子域，景点侧不发**（本条是原提案的一处实质错误，已人工改判）。原提案按帖子域对称推出 `attraction_*` 一族，并写成「景点的收藏与评论」——实测**景点域既没有评论也没有投票**（只有 1–5 分打分与收藏，`AttractionEngagementService` 的 `rate`/`removeRating`/`setBookmark`）；更硬的一条是**景点互动没有接收人**：`V8__attraction_module.sql:39-64` 的 `attraction` 表没有 `created_by`/`author_id`/`owner_id` 任何一列，`V9` 的 `attraction_rating` 与 `attraction_bookmark` 都只记 `(attraction_id, user_id)` 两元关系，景点是平台种子内容而不是某个用户的内容，「被打分」「被收藏」在数据结构上无处可发。前端 `lib/api/engagement.ts:39-42` 只证明**互动组件**跨两域复用，推不出**通知接收人**跨两域存在。故 `type` 枚举只有 `post_*` 一族 + `announcement`，MUST NOT 凭空指定接收人。
- **已读模型三选一必须选对**。每行 `read_at` 时间戳是唯一能支持「已读/未读双向切换」的形态（标未读即 `SET read_at = NULL`）；用户级游标做不到单条切换，独立 `notification_reads` 表要两处反连接。「全部已读」则相反，用 O(1) 的用户级水位线表，判未读谓词为 `read_at IS NULL AND created_at > watermark`，避免一次 UPDATE 上万行。
- **实时性不能靠常驻连接**。不引入 WebSocket（要自研重连、心跳、退避，而本模块两个子功能都是单向服务端到客户端），也不用 SSE（Next.js `maxDuration` 上限与代理缓冲会把常驻流变成需额外运维的组件）。替代方案是轮询：未读汇总前端固定 30 秒一次 + 路由切换与 `visibilitychange` 立即拉、页面隐藏暂停、打开的会话内 5 秒一次（C 链复用），多标签页用 `BroadcastChannel` 共享一次拉取。
- **合规缺口必须显式登记**。《网络信息内容生态治理规定》第 16 条要求显著便捷的投诉举报入口，而举报的落点与处置链路涉及一张独立表与后台，本单元不做（见 Out of Scope），风险如实登记在 Impact。

## What Changes

- **数据**：新增 `V12__user_notifications.sql`——`user_notification`（存「状态」而非「事件」：`category(interaction|system)`、`type`、`actor_id`、`target_type/target_id`、`snapshot_title`/`snapshot_excerpt`、聚合列 `group_key`/`aggregated_count`/`actor_ids`、`read_at`、`expire_at`）、`user_notification_cursor`（`user_id` 主键 + `watermark`，承载「全部已读」的 O(1) 水位线）、`dm_block`（`PRIMARY KEY (user_id, blocked_user_id)`，双向拉黑关系表）。三条索引：`(user_id, id)`、`(user_id, read_at, id)`、`(expire_at)`。`dm_block` 归本单元建表而由 C 链复用，理由见 design D-9。
- **后端**：新增包 `com.example.app.notification`（`NotificationIssue`、`NotificationFanoutService`、`NotificationService`、repository、`NotificationViews`、`NotificationController`、`NotificationApiAdvice`）；在**帖子域**三条互动写路径的主写完成后各加一处最小扇出调用（**景点域零改动**，理由见上）；新增清理任务（未读保留 90 天、已读 30 天）。
- **端点**：`GET /api/notifications?category=&cursor=&size=`（200 `{items,nextCursor}`，公开可缺席读、匿名不 401）、`PUT /api/notifications/{id}/read`（`{"read":true|false}`，200 返回该条与服务端计数）、`PUT /api/notifications/read-all?category=`（只清当前分类，200 新计数）、`GET /api/unread-summary`（200 `{notifications, directMessages}`；`notifications` 是真实计数，`directMessages` **本单元恒返 `0`** —— 私信会话与参与者表属 C 链 `V13`，B 链算不出这一维，而契约形状一次定死可免 C 链再改一次锁值，0 在当期是「站内无私信」的真值而非占位假数，人已裁决并登记为 C 链接管项）。
- **契约**：新增 `contracts/notification.openapi.yaml`，同批进 `contract.lock` 与 `NotificationOpenApiContractTest.LOCKED_SHA256`，`make contract-doc` 重生成总览。
- **前端**：新页面 `app/(account)/notifications/page.tsx`（Tab：全部/未读/互动/系统，复用链接式 Tab 先例 `components/posts/post-sort-tabs.tsx`、`components/home/spot-city-filter.tsx:1-30`）；新增 `components/account/unread-badge.tsx`（`components/ui/` 现无徽标件，这是本单元唯一的新 UI 基件）；顶栏铃铛入口挂 `components/site/site-header.tsx` 的**账号区 `:121-137`**（不是 `:91-119` 的品牌+导航段，也不是 `:139-150` 的 CTA 段）；`lib/routes.ts` 需新增 `NOTIFICATIONS` 常量（现仅有 `ME`/`PROFILE_EDIT`）；`content/notifications.ts` + `content/notifications-copy.ts` + `lib/api/notifications.ts` + `components/account/notifications-failure.ts`；未读汇总轮询件（30 秒 + `visibilitychange` + `BroadcastChannel`）。
- **徽标两级口径**：一级入口（顶栏铃铛）只给红点，回答「有没有」；二级入口（通知页 Tab、分组标题）给精确数字并 99+ 截断；未读为 0 时元素整体移除而非灰点；`aria-label` 并入计数（如 `Inbox, 4 unread`），MUST NOT 只靠颜色传达。
- **状态口径**：`P0–P6`/`Q0–Q2` 在 `frontend/src` **零命中、不是代码实体**，只是设计报告的编号；实施按 A 链的实测载体接：`ProfileState` 联合（`my-profile.tsx:36-41`）、`ProfileBlockStatus`（`profile-block.tsx:29`）、`profileFailureOf`（`profile-failure.ts:65-82`）、`notFound()`。页面级未登录门禁也**不是** `SignInGate` 承载——`SignInGate` 真身在 `components/posts/sign-in-gate.tsx:17`、早于 A 链且属帖子域；/me 的未登录态实测由 `ProfileLoadNotice` 的 identity 臂（`profile-load-notice.tsx:46-57`）+ `ProfileBlock` + `my-profile.tsx:144-156` 这条链承载，本单元复用这条链。本单元新增的是「聚合行的展开与计数扣减」「全部已读的不可撤销确认」「乐观消点与以服务端计数校准」三态。

## Impact

- **受影响的 specs**：新增 capability `user-notifications`（本目录 delta，11 条 Requirement / 31 个 Scenario）；MODIFIED `homepage-site-chrome`「全站顶栏与 Hero 出血相接」（本目录另有一份 delta，1 条 Requirement / 6 个 Scenario，在 A 链归档后的文本上二次整段替换）。`posts` 与 `post-engagement` 的 MODIFIED 无——三条互动写路径的**响应字节、状态码、判定顺序零变化**，本单元只在各自主写完成后追加一次扇出调用，**不新增事务边界**；若某条路径的既有 HTTP 判据因本单元而变，视为缺陷而非预期。
- **后端 main**：迁移 `V12__user_notifications.sql`；新包 `notification`；改 `post` 域三条写路径（各一处调用，MUST NOT 抽成事件总线或异步线程池、MUST NOT 补 `@Transactional`）；**`attraction` 域零改动**；改 `AuthSecurityConfig` 补放行行（`/api/notifications/**` 与 `/api/unread-summary` 属需登录，`/api/notifications` 的公开可缺席读走 `OptionalCurrentUser`，仍需放行行）。
- **后端守卫**：`ResponseSurfaceArchitectureTest.ALLOWED_BY_PACKAGE` 登记新出参、`FORBIDDEN` 登记域对象（`Notification`、`NotificationCategory`、`NotificationType`），MUST NOT 放宽任何豁免面断言；`actor_ids` 用 `VARCHAR(512)` 存 JSON 串而非 JSON 类型（避开 MySQL/H2 类型差异）。
- **前端**：顶栏 `site-header.tsx` 是全站承重件，加铃铛须同步核对窄屏退化与 `min-h-11` 触控面积；新增轮询件不得引入新依赖（`BroadcastChannel` 与 `setInterval` 足够）。
- **规则文档**：`.codebuddy/rules/api-conventions.md` §2「没有分页：无 `page`/`offset`/`cursor`」「要加分页，先开变更」**这条规则文本已经过期**：keyset 游标在仓内**早已实现并在册**——`post/PostController.java:61` 的 `cursor`、`post/PostListCursor.java:38`、`openspec/specs/posts/spec.md:197` 与 `:206`、`attraction/AttractionController.java:73-74`、`AttractionViews.java:114`（五键游标）。所以本单元**不是「引入分页」而是复用既有游标先例**，MUST NOT 因为这条过期条款而另开一个变更或绕开 `PostListCursor` 的手法自造一套。规则文本的校正是 A 链**有意移交但未兑现**的待办（见 A 链 `proposal.md:37` 与 `tasks.md:60`），归入与 A、C 链同一份收敛，不在本单元单独动规则文件。
- **合规风险（如实登记）**：本单元的通知条目**不含**举报入口。法规要求的便捷投诉举报入口在用户内容侧已有评论，在通知侧缺失；入口与其处置链路单独立项（C 链交付举报表与消息侧入口，通知条目侧的入口作为同表复用项在同一立项内补）。本单元不伪造一个只弹提示不落库的入口。
- **性能与规模化取舍**：未读计数先 `COUNT` 现算、不建冗余计数器列（与 ADR-0013:23 的「不维护反范式计数」偏好一致）；MySQL 与 H2 都不支持 partial index，未读计数完全依赖 `(user_id, read_at, id)` 复合索引；Redis 短 TTL、fan-out on write、每日对账列为「规模化再补」，本单元不做。
- **回滚**：V12 只新增表与索引，回滚即停用四条端点与通知页、摘除顶栏铃铛；三条写路径的扇出调用点各是一行，可原位摘除。
- **依赖**：`add-user-profile`（A 链——`CurrentUserReader` 端口（真身 `backend/src/main/java/com/example/app/identity/CurrentUserReader.java`，包名是 `identity` 不是 `userprofile`）、`(account)` 路由组与域内 404、`ProfileState`/`ProfileBlockStatus`/`profileFailureOf` 状态载体（**不是**无实体的 `P0–P6`）、`ProfileLoadNotice` identity 臂门禁链（**不是** `SignInGate`）、`content` 单源与归一层手法）与 `add-frontend-auth-pages`（M0 登录闭环，其 P-1~P-5 待人工裁决）。今天全仓无令牌写入路径，「收到通知」在真实浏览器里尚不可观测为真；本单元用测试注入凭据取证并诚实登记，MUST NOT 伪造未读数。

## Out of Scope

1. 举报入口与其处置链路（含后台）。单独立项；本单元不实现「只弹提示不落库」的假入口。
2. WebSocket/SSE 常驻推送、移动端推送、邮件补齐。轮询口径见 Why 第四点与 design D-6。
3. 通知的个性化推荐与频控策略（免打扰时段、聚合窗口调优）。报告已建议单独立项。
4. 系统公告的**发布后台**。本单元只落 `category=system` + `type=announcement` 的读取与呈现口径，公告的产生方式（人工插库或后台）不在范围内。
5. Redis 缓存、分区分表、fan-out on write、读写混合（DTIM）等百万级方案；反范式未读计数列。
6. 关注/粉丝关系与「互关可见」类可见性策略；暗色模式；i18n。
7. 通知的删除与清空（只承诺已读切换、全部已读与到期清理，不承诺用户手删单条）。
