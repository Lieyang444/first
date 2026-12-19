# Tasks — add-user-direct-messages

状态：propose，未开始实施。依赖 `add-user-profile` 与 `add-user-notifications` **均已归档**：A 链提供 `handle` 寻址、`CurrentUserReader`、`(account)` 路由组与 `SignInGate`；B 链提供 `dm_block` 表与拉黑写路径。排序遵循 `AGENTS.md` 规则 3：先实跑看到红，再进实现。

## §0 前置与裁决闸口

- [ ] 0.1 采集基线（未改 `src/` 时）：`mvn -B -f backend/pom.xml test`、`cd frontend && npm test`、`npx openspec validate --all --strict` 三项通过数，并逐字留档在册既有失败**三条**：`spec/task` 的 `requirements[0]`、`spec/toolchain` 的 `requirements[2]` 长文本告警，以及 `change/add-spots-list-page` 的 "Change must have at least one delta"（该目录未跟踪、与本三链无关）。本变更入台账后 items 总数应 +1，三条既有失败保持原样。
- [ ] 0.2 复核规格改动面：本单元 **MODIFIED 无**（逐条核对 `openspec/specs/posts/spec.md` 11 条、`typed-response-surface` 6 条、`homepage-site-chrome` 全部，确认不改其任何键与槽位）。特别复核一条易错判断：MUST NOT 对 `user-notifications` 写 MODIFIED——它尚未归档、不在 `openspec/specs/`，MODIFIED 的目标必须是已部署 Requirement（`openspec/AGENTS.md:29-33`）。未读汇总的边界按 design D-8 以「本单元自带独立端点、铃铛不合并」落地。
- [ ] 0.3 **裁决闸口（三链共同）**：确认 A 链 tasks §0.5 的三项人工裁决已答复——品牌命名、后端中文 detail 与前端英文 UI 的分工、`CurrentUser` 族上移与新包守卫登记方式。未裁决则按 A 链登记的默认口径实施并在检查点显式记录「按乙实施」，MUST NOT 因等待而夹带来历不明的实现。
- [ ] 0.4 复核 A、B 两链交付面已就位：`dm_block` 表存在且拉黑写端点可用；`GET /api/users/{handle}` 可解析；`V11`/`V12` 已应用、迁移序号可取 `V13`。任一缺失即停下上报，MUST NOT 在本单元内重复建 `dm_block` 或自建寻址端点。
- [ ] 0.5 复核双引擎可移植性前提（读 `V1`/`V2`/`V11`/`V12` 头注）：`DATETIME(3) + CURRENT_TIMESTAMP(3)`、独立 `CREATE INDEX`、不用 `TIMESTAMP`、不用 CHECK 与生成列、无跨域外键；本迁移 MUST NOT 使用 `ON DUPLICATE KEY UPDATE`（幂等靠 INSERT + 捕获 `DuplicateKeyException` 后重查）。取号用 `SELECT ... FOR UPDATE`，须在 H2 与 MySQL 两侧都实测该锁语义可用；H2 侧不等价则登记「仅 MySQL 实测」并给出并发用例的替代取证方式。

## §1 先写失败测试（RED）

- [ ] 1.1 迁移 schema 测试：四表可建；`uk_conversation_pair` 对同一二人组合（含反向写入被规范化为同序后）第二次插入抛重复键；`uk_message_seq` 同会话同 seq 二次插入抛重复键；`uk_message_client` 同发送者同客户端标识二次插入抛重复键；`message_report` 的 `(reporter_id, message_id)` 唯一；`conversation_participant.last_read_seq`/`unread_count` NOT NULL 且默认 0；`message.status`/`deleted_at`/`content_type` 列存在，`status` 默认 `sent`（取值封闭性在应用层判，不用 CHECK）。
- [ ] 1.2 会话唯一性与寻址测试：并发发起同一会话得同一 id；反向寻址命中同一会话且 `initiator_id` 不变；不存在 handle → 404 `{error, handle}` 且零落库；自己 → 400 字段名 `handle`；以 `email`/`userId` 寻址 → 400。
- [ ] 1.3 seq 与幂等测试：单会话内三条消息 seq 为 1/2/3；两会话各自从 1 起；同 `clientMessageId` 重发返回同一 `id`+`seq` 且只有一行；不同 `clientMessageId` 同文本各存一条；超 2000 码点 → 400 且 seq 上界不变。
- [ ] 1.4 治理测试（**本单元的核心红**）：陌生会话第 2 条 → 409 `DM_INTRO_LIMIT`，对端回复后放行；当日第 6 个陌生对象 → 409 `DM_STRANGER_QUOTA` 且在发起阶段给出；同一陌生对象重复发起不增计数；已接受会话不受限。
- [ ] 1.5 **不可枚举测试**（独立成组，最易被实现者无意破坏）：构造「B 拉黑 A」与「B 策略关闭陌生人私信」两态，逐字节比对两次响应的状态码、响应体键集、`error` 值与文案，MUST 全等；并断言响应体中不存在任何指示成因的键；断言 B 侧不因 A 被拒而产生任何通知行。
- [ ] 1.6 已读水位线测试 + **两条跨域反向测试**：上报返 204 无体；乱序上报不回退；未读数不为负；私信页任一交互触发的通知已读端点请求数为 0；通知页任一交互触发的私信已读端点请求数为 0（判据是请求计数，不是 UI）。
- [ ] 1.7 分页与游标测试：`before` 游标严格倒序、无交集；缺前缀/解码失败/越界/超 19 位/小于 1 → 全部 400 且字段名 `cursor`，MUST NOT 出现 500；携带 `offset`/`page` 不被当分页依据；非成员读线程 → 403 且不泄露会话是否存在。
- [ ] 1.8 举报与契约测试：举报 204 落库；重复举报幂等；目录外 `reasonCode` → 400 字段名 `reasonCode`；非成员 → 403 不落库；`additionalProperties: false` 下消息视图与列表项不出现 `deliveredAt`/`isOnline`/`typing` 任一键，`status` 不出现 `delivered`。

## §2 契约先行

- [ ] 2.1 新增 `contracts/user-direct-messages.openapi.yaml`（OpenAPI 3.0.3）：九条端点（七条主 + `GET /api/dm/settings` + `GET /api/dm/unread-summary`）、`bearerAuth`、复用 `components.responses.Error`、所有对象 `additionalProperties: false`；错误码枚举含**外显码** `DM_ACCESS_CLOSED`、`DM_INTRO_LIMIT`、`DM_STRANGER_QUOTA`、`INVALID_CURSOR`、`INVALID_HANDLE`、`MESSAGE_NOT_FOUND`，MUST NOT 把内部码 `DM_BLOCKED`/`DM_DISABLED_BY_POLICY` 写进契约。
- [ ] 2.2 同批登记 `contracts/contract.lock` 与 `DmOpenApiContractTest.LOCKED_SHA256`，跑 `make contract-doc` 重生成 `contracts/index.md`（漏跑会让文档与契约脱节，属在册历史教训）。
- [ ] 2.3 错误体形态按 `.codebuddy/rules/api-conventions.md` 实测口径写：无信封、字段错误为 `{errors:{field:...}}`、423/429 类必带 `Retry-After`。本单元若有 429（发送频控），`Retry-After` 头 MUST 存在并有用例。

## §3 迁移与后端实现（GREEN）

- [ ] 3.1 新增 `V13__direct_message_tables.sql`：`conversation`（含 `user_a_id<user_b_id` 规范化约定、`uk_conversation_pair`、`last_message_id`/`last_message_at`/`last_message_preview` 冗余列）、`conversation_participant`（复合主键 + `last_read_seq`/`unread_count`/`accepted_at`/`cleared_at`/`deleted_at`）、`message`（`seq` + 三索引 + `status`/`deleted_at`/`content_type`）、`message_report`。头注写明：为什么固定序规范化而不是关系表反查（D-2）、为什么 `seq` 会话内而非全局（D-3）、为什么冗余 `last_message_*`（D-4）、为什么 `dm_block` 不在本迁移（B 链 D-9）、为什么不建外键。
- [ ] 3.2 新增包 `com.example.app.directmessage`：`DmIssue`（含内部码与外显码的映射，映射表就在枚举里）、规则类（陌生首条、每日配额、策略关闭）、`DmService`、`JdbcConversationRepository`/`JdbcMessageRepository`、`DmViews`（`ConversationSummaryView`/`MessageView`/`UnreadSummaryView`）、`DmApiAdvice`。域对象 MUST NOT 出现在出参。
- [ ] 3.3 取号实现按 design D-3：事务内 `SELECT ... FOR UPDATE` 锁会话行后 `MAX(seq)+1`；MUST NOT 用全局序列表、MUST NOT 用 `created_at` 充当排序锚。
- [ ] 3.4 发消息事务体：插 `message` → 更新 `conversation` 三个冗余列 → 递增对端 `unread_count`，三处同事务；`uk_message_client` 命中时走「查回首条」分支且不更新冗余列（否则会重复推进预览）。
- [ ] 3.5 已读端点：`UPDATE ... SET last_read_seq = GREATEST(last_read_seq, ?)`，成功返 204 无体；`unread_count` 由水位线反查或同事务递减，禁止负值。
- [ ] 3.6 游标类 `DmPageCursor` 复用 `post/PostListCursor.java:45-70` 的线上形态（`v1.` + base64url 无填充）与上下界守卫手法；MUST NOT 提供 offset 通路（对齐 `JdbcPostRepository.java:148-152` 的「二选一，都给即异常」裁决）。
- [ ] 3.7 治理判据按事实查询实现（`conversation.created_at` + `initiator_id` + 对端 `accepted_at IS NULL`），MUST NOT 建配额计数表（D-6）。
- [ ] 3.8 改 `auth/AuthSecurityConfig`：补 `/api/conversations/**`、`/api/messages/**`、`/api/dm/**` 三组放行行。该类是 fail-closed 结构（`:63-190`），**漏写表现为 403 空体而不是「不开放」**，须有一条「匿名请求这些路径得到预期状态码」的用例作为哨兵。
- [ ] 3.9 守卫登记：`ResponseSurfaceArchitectureTest.ALLOWED_BY_PACKAGE` 加 `com.example.app.directmessage` 新出参、`FORBIDDEN` 加域对象；MUST NOT 修改任何「豁免面恰为 N 件」的断言（ADR-0012:34）。

## §4 前端单源、取数层与归一

- [ ] 4.1 `lib/routes.ts`：`MESSAGES = '/messages'` 进 `ROUTES` 与 `Route` 联合；`/messages/[conversationId]` 属「前缀 + 动态段」按 D-12 不进联合，只导出 `MESSAGE_CONVERSATION_PREFIX = '/messages'` 与 href 拼接函数。全仓 MUST NOT 再出现字面量 `'/messages/'`。
- [ ] 4.2 `lib/notices.ts` 新增 `messaging_closed` 档，三段文案逐字按 design D-11；核对字数在 `WORD_BUDGET`（`:18`）内；确认它进「可给 reason」集合而非 `REASON_FORBIDDEN_KEYS`。
- [ ] 4.3 `lib/notice-normalize.ts` 新增 `DM_CONTRACT_CODES` 与 403 → `messaging_closed` 分支；该分支 MUST 与 401 分支严格分路（`post/PostAccessDeniedException.java:11-12` 的死循环警告）；码集按 R15 与契约枚举做差集比对，不手抄第二份口径。
- [ ] 4.4 `lib/api/dm.ts`：九条端点的取数封装，全部走既有薄 BFF 转发模式；游标以不透明串透传，前端 MUST NOT 解析或构造游标内容。
- [ ] 4.5 轮询 hook（列表 30s / 线程 8s）：`document.visibilityState !== 'visible'` 即清表，回可见先立即刷新；复用 B 链同一条判据与实现，MUST NOT 新造第二套可见性判定。

## §5 两张页面

- [ ] 5.1 `/messages`：会话列表 + 未读呈现；骨架复用 `HomeBlockSkeleton` 且定高显式给值（单行 68）；空态用中性底色 `bg-muted/50 border-border/60`，与失败态 `border-destructive/40 bg-destructive/10` 一眼可分；未登录走 `SignInGate` 页内呈现（无中间件层可挂重定向）。
- [ ] 5.2 `/messages/[conversationId]`：六态（未加载/加载中/空会话/正常/失败/不可发送）+ 三在途（发送中/失败可重试/已读上报中）；上翻续接条判据独立实现并单独取证（默认实现 100% 会违反 D-7）。
- [ ] 5.3 乐观气泡：本地先出「发送中」→ 成功替换为服务端视图；失败**退回原文可编辑**且保留 `clientMessageId` 供重试复用。MUST NOT 清空输入或换新 id。
- [ ] 5.4 不可发送态（403 `DM_ACCESS_CLOSED`）呈现为页内一段文案 + `View their posts` 动作，MUST NOT 渲染为禁用后无解释的输入框，也 MUST NOT 用 toast 一闪而过。
- [ ] 5.5 明令不引入：`loading.tsx`、`error.tsx`、ErrorBoundary、toast、spinner、进度条、成功提示、在线绿点、正在输入占位、新的 `.fx-*` 动效类、私造 warning/success 色档。正文色只取既有 ink/brand-ink 族（装饰级 `brand-*` 对浅底仅 2.9:1 不作正文）；可点控件 `min-h-11`；禁用态不得只靠 `disabled:opacity-50` 表达。
- [ ] 5.6 入口收在 A 链已建的顶栏账号区内（不改顶栏槽位结构，故 `homepage-site-chrome` 无 MODIFIED）；390px 视口下两页零横向溢出，线程页输入区不被键盘/长词撑破。

## §6 验证与收尾

- [ ] 6.1 `make verify` 全绿（lint + typecheck + test），贴出前后端通过数并与 §0.1 基线逐项比对；既有 posts、认证、通知线上面断言 MUST 零修改全绿（`git diff` 或 mtime 取证）。
- [ ] 6.2 逐 Scenario 建证据表（本 delta 共 13 条 Requirement、45 个 Scenario），每条写「判据 → 测试文件与用例名 → 实测输出」。四处必须新增、不可复用既有判据：不可枚举的逐字节全等、两条跨域已读反向请求计数为 0、上翻不拉回底部、403 与 401 分路。
- [ ] 6.3 并发唯一性必须真并发取证（≥2 线程打同一对端），不接受「逻辑上不会发生」的说明；MySQL 与 H2 两侧结果都要记录，H2 不等价则如实登记差异。
- [ ] 6.4 若涉及运行态证据：显式声明 `E2E_TOPOLOGY=full|frontend-only` 后跑 `make e2e`（缺声明即 skip 是在册的「双向假达标」教训）；e2e 只跑用例不起服务，需先 `make dev-up`、结束 `make dev-down`。
- [ ] 6.5 `make healthcheck` 须 0 WARN 0 FAIL；`npx openspec validate add-user-direct-messages --strict` 通过。
- [ ] 6.6 登记移交项：轮询语义与「实时」差距需产品侧确认、举报处置后台待立项、用户侧私信设置页待立项、撤回端点待立项、`api-conventions.md` §2「没有分页」按三链实现真值合并校正一次、暗色挂载点接通时新增状态色对须登记进 `contrast.test.mjs`、登录闭环未交付导致「已登录态在真实浏览器不可观测」的诚实登记。写 `tasks/sessions/` 检查点。
