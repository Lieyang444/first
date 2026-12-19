# Tasks — add-user-notifications

状态：propose，未开始实施。依赖 `add-user-profile` 归档（`CurrentUserReader`、`(account)` 路由组、`SignInGate` 外框、P0–P6 状态机手法）。排序遵循 `AGENTS.md` 规则 3：先实跑看到红，再进实现。

## §0 前置

- [ ] 0.1 采集基线（未改 `src/` 时）：`mvn -B -f backend/pom.xml test`、`cd frontend && npm test`、`npx openspec validate --all --strict` 三项通过数，并逐字留档在册既有失败**三条**：`spec/task` 的 `requirements[0]`、`spec/toolchain` 的 `requirements[2]` 长文本告警，以及 `change/add-spots-list-page` 的 "Change must have at least one delta"（该目录未跟踪、与本三链无关）。本变更含两个 delta 面（`user-notifications` 与 `homepage-site-chrome`），入台账后 items 总数应 +1（同一 change 计一项）。
- [ ] 0.2 复核规格保持判定：逐条核对 `openspec/specs/posts/spec.md`（11 条）与 `openspec/specs/typed-response-surface/spec.md`（6 条），确认三类互动写路径的线上面零变化 → 不触发 MODIFIED；同时确认本变更对 `homepage-site-chrome` 的「全站顶栏与 Hero 出血相接」触发 MODIFIED（顶栏新增账号区铃铛槽位，属该需求枚举内容之外的新增），delta 已按整段替换写法给出。
- [ ] 0.3 复核双引擎可移植性前提（读 `V1`/`V2`/`V11` 头注）：`DATETIME(3) + CURRENT_TIMESTAMP(3)`、独立 `CREATE INDEX`、不用 `TIMESTAMP`、不用 CHECK 与生成列、无跨域外键；本迁移 MUST NOT 使用 `ON DUPLICATE KEY UPDATE`（幂等靠 INSERT + 捕获 `DuplicateKeyException` 重查）。
- [ ] 0.4 核对 A 链交付面已就位：`CurrentUserReader` 可跨域取当前用户、`app/(account)/` 与域内 `not-found.tsx` 存在、`SignInGate` 外框形态可复用。缺失则停下上报，MUST NOT 在本单元重复造一套门禁。

## §1 先写失败测试（RED）

- [ ] 1.1 迁移 schema 测试：三表可建（`user_notification`、`user_notification_cursor`、`dm_block`）；`uk_notification_group` 对同一聚合键第二次插入抛重复键；`user_notification.expire_at` NOT NULL；三条索引存在；`dm_block` 复合主键幂等。**同时真跑一次 MySQL 侧**，不可用则登记「仅 H2 实测」。
- [ ] 1.2 扇出测试 `NotificationFanoutTest`：三类互动各触发一次并断言通知行的 `category`/`type`/`actor_id`/`target_*` 逐字段值；自操作零行；双向拉黑各零行；帖子域与景点域两族 `type` 都成立；聚合命中同桶时 `aggregated_count` 递增且 `actor_ids` 追加；扇出异常时互动写入回滚（构造一个会抛的用例）。
- [ ] 1.3 通知 HTTP 测试 `NotificationHttpTest`（沿用 `PostApiHttpTest` 的 `send()` 范式）：匿名 `GET /api/notifications` 200 且 `items` 为空数组、MUST NOT 401；合法凭据 200 且键集 `{items,nextCursor}` 逐字钉死；`PUT /api/notifications/{id}/read` 的 `{read:true/false}` 双向切换并返回服务端计数；匿名 → 401、id 不存在 → 404（体两键 `{error, notificationId}`、回显截断 64 码点）、他人通知 → 403 且数据不变；`read-all?category=interaction` 后互动类未读为 0 且系统类不变，**断言 `user_notification` 行 `updated_at` 无变化**；`GET /api/unread-summary` 两维真实计数（构造 120 条断言不截断）；`size` 越界与非数字 → 422 参数码，MUST NOT 静默按默认值返回。
- [ ] 1.4 清理任务测试：已读 31 天删、未读 31 天不删、未读 91 天删。
- [ ] 1.5 守卫登记：`ResponseSurfaceArchitectureTest.ALLOWED_BY_PACKAGE` 增 `com.example.app.notification` 出参，`FORBIDDEN` 增 `Notification`/`NotificationCategory`/`NotificationType`；MUST NOT 放宽任何豁免面断言。
- [ ] 1.6 既有互动回归：确认 `PostVoteHttpTest`、`PostBookmarkHttpTest`、`PostCommentHttpTest` 与景点侧对应测试**零修改**全绿（它们是本单元「线上面零变化」的证据来源，若必须改它们即为设计缺陷）。
- [ ] 1.7 前端测试先红：`notifications-page.test.tsx`（空态用中性底色且不出现失败提示、Tab 与全部已读入口随空集合缺席、未登录呈现门禁而非空态）；`unread-badge.test.tsx`（一级只红点、二级 99+ 截断、计数为 0 元素整体移除、可访问名称含计数）；`notifications-feed.test.tsx`（乐观消点、以服务端计数校准、失败回滚到最近服务端快照而非减法、聚合行按 `aggregated_count` 扣减）；轮询测试（30 秒节拍、`visibilitychange` 立即拉与隐藏即清定时器、`BroadcastChannel` 多标签共享一次）。
- [ ] 1.8 顶栏测试：以 `FEATURES.AI_CHAT` 真/假两态渲染，断言账号区铃铛与 CTA 门控互不影响；断言未登录时账号区呈现登录入口而非隐藏。
- [ ] 1.9 实跑并贴出 §1.1–§1.8 全部红灯输出与原因。未记录不得进 §2。

## §2 契约先行

- [ ] 2.1 新增 `contracts/notification.openapi.yaml`（3.0.3、`additionalProperties: false`、复用 `bearerAuth` 与 `components.responses.Error`）；四条端点、游标分页、401/403/404/422/200 状态码与 `NotificationIssue` 枚举一一对应。
- [ ] 2.2 同批登记 `contracts/contract.lock` 与 `NotificationOpenApiContractTest.LOCKED_SHA256`；`make contract-check` 至绿后 `make contract-doc` 重生成 `contracts/index.md`。

## §3 迁移与后端实现（GREEN）

- [ ] 3.1 新增 `V12__user_notifications.sql`：`user_notification`（列与索引按 design D-1/D-2/D-5/D-8）、`user_notification_cursor`（`user_id` 主键 + `watermark`）、`dm_block`（`PRIMARY KEY (user_id, blocked_user_id)`）。头注写明：为什么存状态不存事件、为什么逐条 `read_at` 与用户级水位线并存、为什么 `dm_block` 归本迁移建表而由私信单元复用（D-9）、为什么 `actor_ids` 用 `VARCHAR(512)` 存 JSON 串。
- [ ] 3.2 新增 `notification` 包：`NotificationIssue`、`NotificationType`/`NotificationCategory` 枚举（含 `post_*` 与 `attraction_*` 两族 + `announcement`）、`NotificationRules`（`size` 以原始 `String` 接收再解析，上下限 `static final` 常量登记）、实体与 repository（含聚合 INSERT + 捕获重复键重查）、`NotificationFanoutService`（自操作过滤 + 双向拉黑过滤集中于此）、`NotificationService`（未读谓词单点、批量目录解析、计数 COUNT 现算）、`NotificationViews`、`NotificationController`、`NotificationApiAdvice`、`NotificationConfig`。
- [ ] 3.3 三处最小扇出调用点（帖子投票/评论/收藏、景点对应路径）各加一行，MUST NOT 新建事件类、线程池或 `@Async`。
- [ ] 3.4 清理任务（`expire_at` 批删，保留期常量登记）；`AuthSecurityConfig` 补放行行并复核顺序仍在 `anyRequest().authenticated()` 之前。

## §4 前端实现

- [ ] 4.1 `content/notifications.ts`（`NotificationView`/`NotificationPageView` schema、`normalizeNotifications` 逐项 `safeParse` + 去重 + `dropped` 计数 `console.warn`；可空性按 A 链 D-10 分配 `.nullish()`/`.nullable()`）+ `content/notifications-copy.ts`（Tab 名、空态、聚合渲染串、全部已读确认文案；过 `WORD_BUDGET` 与禁用词表）。
- [ ] 4.2 `lib/api/notifications.ts` 与 `components/account/notifications-failure.ts`（与 A 链 `profile-failure.ts` 同构；`NOTIFICATIONS_CONTRACT_CODES` 与契约枚举做差集测试，MUST NOT 手抄码表）；新增 `app/api/notifications/**` 与 `app/api/unread-summary/route.ts` 薄 BFF 转发（逐字节透传上游状态码与体）。
- [ ] 4.3 `components/account/unread-badge.tsx`（本单元唯一新增 UI 基件：一级红点档与二级数字档 + 99+ 截断 + 计数并入可访问名称 + 计数为 0 整体移除）。
- [ ] 4.4 未读汇总轮询件：30 秒固定 + 路由切换与 `visibilitychange` 立即拉 + 隐藏暂停 + `BroadcastChannel` 共享一次；零新增依赖。
- [ ] 4.5 `app/(account)/notifications/page.tsx`：链接式 Tab（复用 `post-sort-tabs.tsx` 形态）、列表复用尾部 3 张定高骨架与「失败只出一条 + 重试、第一页原位留着」形态（`posts-feed.tsx:172-187`）、点开条目才算已读、全部已读按阈值二次确认、聚合行展开显示触发人集合。
- [ ] 4.6 顶栏账号区挂 `components/site-chrome/site-header.tsx:91-119`：核对窄屏退化、`min-h-11` 触控面积、与 `FEATURES.AI_CHAT` 门控互不干扰；MUST NOT 在顶栏引入新动效类。

## §5 验证与收尾

- [ ] 5.1 `make verify` 全绿并贴数；与 §0.1 基线比对，既有互动与契约 wire 断言零修改全绿。
- [ ] 5.2 逐 Scenario 建证据表（本目录两份 delta 合计 12 条 Requirement、37 个 Scenario：`user-notifications` 11 条 / 31，`homepage-site-chrome` 1 条 / 6）。不可复用的新增判据三条：「页面隐藏即停轮询」、「全部已读不批量 UPDATE 通知行」、「打开面板不等于全部已读」。
- [ ] 5.3 运行态取证：显式声明 `E2E_TOPOLOGY` 后 `make e2e`（需先 `make dev-up`，结束 `make dev-down`）；顶栏在真实浏览器下断言铃铛红点与 `min-h-11`。
- [ ] 5.4 `make healthcheck` 0 WARN 0 FAIL；`npx openspec validate add-user-notifications --strict` 通过。
- [ ] 5.5 归档前置提醒（写入检查点）：本变更的 `homepage-site-chrome` MODIFIED 文本基于 A 链归档后的版本，归档时按实现真值校正措辞；`.codebuddy/rules/api-conventions.md` §2「没有分页」须按 keyset 实现真值收敛为一条统一表述；合规缺口（通知条目举报入口未落）登记 backlog；未读徽标新增色对在暗色挂载点接通时须登记进 `contrast.test.mjs` 在册色对清单。
