# add-user-direct-messages

状态：propose（待人工批准；批准前不写产品代码，`AGENTS.md` 规则 1/2）。三个用户模块变更的第三个（C 链），依赖 `add-user-profile` 与 `add-user-notifications`，见 Impact 末段。

## Why

「站内信」在产品文档里与「私信」是同一件事（设计报告 §3.3 与 §4.3 同一条目两种叫法），本变更统一按**私信（DM）**落地，capability 名 `user-direct-messages`。系统公告不属这里——它是通知域 `category=system` 的投递，产品文档把它列在通知一节。术语先钉死，否则三份规格会各写一半。

现状是彻底的零：`notification`/`message`/`conversation`/`dm`/`follow` 五个关键词在 backend 与 frontend 两侧**全仓零命中**（`contracts/` 亦无 `messages`、`conversations` 路径）。既没有会话概念也没有消息载体，因此本单元不是「给私信加限制」，而是从零建一套带治理约束的双向通信，而治理约束恰恰是它的主体——**私信是全站唯一能让陌生人主动触达陌生人的通道**，没有别的模块有这个属性。

三条硬约束决定了它不能按「聊天软件」的直觉来做：

- **实时性只能靠轮询**。全仓无 WebSocket、无 SSE、无 `@Async`、无事件总线，`spring-boot-starter-web` 之外无 webflux 依赖。引入长连接是一次独立的基建变更，MUST NOT 借本单元夹带。产品口径随之要写清：M1 的私信是「打开页面看到新消息」，不是「对方一发你就收到」。
- **陌生触达必须先有拒绝能力**。拉黑表 `dm_block` 已由 B 链 `V12` 建好、C 链只消费（B 链 design D-9：通知扇出需要双向过滤，所以建表时机在前）。若本单元先交付「任何人可发起会话」再交付拉黑，中间态就是一个无法拒绝的私信入口——这类顺序错误在评审里看不出来，上线才炸。
- **寻址依赖 A 链的 `handle`**。会话的另一端必须有一个稳定、唯一、可公开寻址的标识。用邮箱是隐私外泄，用 `id` 是不可读且暴露规模，所以本单元必须在 A 链之后。

## What Changes

- **数据**：新增 `V13__direct_message_tables.sql`，四张表。
  - `conversation`：会话主体，**参与者规范化为 `user_a_id < user_b_id` 的固定序** + `uk_conversation_pair (user_a_id, user_b_id)`，使「同一两人只会有一个会话」由数据库保证而非应用层查重（并发下应用层查重必然产生两条）。另含 `initiator_id`、`last_message_id`/`last_message_at` 冗余列、`status`（`active`/`archived`）。
  - `conversation_participant`：`PRIMARY KEY (conversation_id, user_id)`，承载**每人的私有状态**——`last_read_seq`（已读水位线）、`unread_count`、`accepted_at`（首次接受该会话的时刻，陌生治理的判据）、`cleared_at`（本地清空，不删对方内容）、`deleted_at`（单方退出会话列表）。
  - `message`：`seq` 为**会话内单调递增整型**（发号见 design D-3），`uk_message_seq (conversation_id, seq)` 与 `uk_message_client (sender_id, client_message_id)` 双唯一键——后者承担幂等重发，是乐观气泡失败后不产生重复消息的前提；`content` 上限 2000 码点、`content_type` M1 恒为 `text`、`status`（`sent`/`delivered`/`read`/`recalled`）、`deleted_at` 做墓碑。
  - `message_report`：举报表（`reporter_id`/`message_id`/`reason_code`/`detail`/`created_at`）。**处置后台不在本单元**，但入口与表必须在同一变更交付——先放一个不写入的按钮就是新增死链（同类裁决见 `frontend/src/lib/routes.ts:12-13`）。
  - 跨域不建外键（`user_id` 系列所有权在 `auth`/`userprofile`，与 V12 同一手法）。
- **后端**：新增包 `com.example.app.directmessage`（`DmIssue`、规则、service、repository、`DmViews`、`DmApiAdvice`）；七条端点——`GET /api/conversations`（keyset）、`POST /api/conversations`（对端按 `handle` 寻址）、`GET /api/conversations/{id}/messages`（keyset，上翻）、`POST /api/conversations/{id}/messages`、`POST /api/conversations/{id}/read`（水位线）、`DELETE /api/conversations/{id}`、`POST /api/messages/{id}/report`。另含两条只读辅助端点 `GET /api/dm/settings`（读「是否接受陌生人私信」）与 `GET /api/dm/unread-summary`（私信自己的未读汇总，与 B 链的铃铛汇总**互不合并**，见 Impact）。**发送与列表响应不含任何投递/在线/正在输入语义**。
- **陌生治理（本单元的核心，不是附加项）**：陌生会话（对端 `accepted_at IS NULL`）下，一人对同一陌生对象**首条只能是 1 条纯文本**，对方回复前不可再发；每人每日可**新触达的陌生对象 ≤ 5**（按 `conversation_participant.accepted_at IS NULL` 的会话数按日计，非按消息数）；未成年人模式开启时**默认关闭**陌生人私信（开关值来自配置，M1 不建用户侧设置页，读侧先可判）。三条超限各给稳定码：首条限制 `DM_INTRO_LIMIT`（409）、每日配额 `DM_STRANGER_QUOTA`（409）、策略不接受则与拉黑**共用同一个外显码** `DM_ACCESS_CLOSED`（403）——`DM_BLOCKED` 与 `DM_DISABLED_BY_POLICY` 只作服务端内部原因码进日志，MUST NOT 出现在响应里，否则陌生人私信会变成一台拉黑探测机（详见 design D-6）。
- **拉黑**：双向拦截（我拉黑对方 → 对方发给我的在落库前拒绝；对方拉黑我 → 我收到 403 `DM_ACCESS_CLOSED`，与「对方关闭陌生人私信」的响应形态**逐字一致**，不可枚举）。拉黑动作本身复用 B 链 `dm_block` 的既有写路径，本单元只加读侧过滤与错误语义。
- **契约**：新增 `contracts/user-direct-messages.openapi.yaml`（OpenAPI 3.0.3、`additionalProperties: false`、复用 `bearerAuth` 与 `components.responses.Error`），同批进 `contracts/contract.lock` 与 `DmOpenApiContractTest.LOCKED_SHA256`，并 `make contract-doc` 重生成 `contracts/index.md`。
- **前端**：新路由 `/messages`（会话列表）与 `/messages/[conversationId]`（线程），归 `(account)` 路由组（A 链建组，本单元只加页面）；取数层 `lib/api/dm.ts`；轮询而非长连接——列表页 30s、线程页在页面可见时 8s，`document.visibilityState !== 'visible'` 即停（复用 B 链「页面隐藏即停轮询」的同一条判据，不新造机制）。
- **状态口径**：线程页六态（未加载 / 加载中 / 空会话 / 正常 / 失败 / 不可发送）+ 三个在途（发送中 / 发送失败可重试 / 已读上报中）。发送是乐观气泡：本地先出「发送中」，失败**退回原文可编辑**，MUST NOT 只标红而清空用户输入。上翻历史时新消息到达**不得把视口拉回底部**，改为给一条「N 条新消息」的续接条。
- **文案**：新增一个目录档 `messaging_closed`（403 专属）——headline `Messages can't be sent here.` / reason `This person doesn't accept messages from you.` / action `View their posts`。三段字数 6/7/3，均在 `WORD_BUDGET = { headline: 12, reason: 20, action: 6 }`（`frontend/src/lib/notices.ts:18`）内；reason 之所以可以给，是因为这句话在「被拉黑」与「对方关闭陌生人私信」两种成因下**同为真**，不构成编造（`lib/notices.ts:5` 的给 reason 前置条件）。这是三条链里**唯一**新增的目录档。

## Impact

- **受影响的 specs**：新增 capability `user-direct-messages`（本目录 delta）。**MODIFIED 无**，这里有一条容易写错的判断要留档：未读汇总的边界看似要改 B 链，但 `user-notifications` 尚未归档、`openspec/specs/` 里没有这个能力（实测该目录 15 项中无它），而 MODIFIED 的目标必须是已部署的 Requirement（`openspec/AGENTS.md:29-33`），对它写 MODIFIED 会得到一个无法合并的 delta。正确做法是**本单元自有一条 `GET /api/dm/unread-summary`，B 链的 `GET /api/unread-summary` 零改动**，两者的铃铛红点合并与否属顶栏呈现层、M1 裁决为**不合并**（铃铛只代表通知未读，私信未读只在 `/messages` 呈现），裁决理由记在 design D-8，MUST NOT 为省一个端点去改 B 链的规格文本。`homepage-site-chrome` 的 MODIFIED 亦无——顶栏不为私信开第三个槽位，入口收在 A 链已建的账号区内。`posts`、`typed-response-surface`、`post-engagement` 逐条核对后均不触发：本单元不改动它们任何键。
- **对 A、B 两链的依赖是硬的**：A 链提供 `handle` 寻址、`(account)` 路由组与 `CurrentUserReader`；B 链提供 `dm_block` 表与拉黑写路径、以及「页面隐藏即停轮询」的判据。三链实施序 A → B → C 不可调换。
- **后端 main**：迁移 `V13__direct_message_tables.sql`；新包 `directmessage`；改 `AuthSecurityConfig` 补 `/api/conversations/**`、`/api/messages/**`、`/api/dm/**` 三组放行行（该类是 fail-closed 结构，`auth/AuthSecurityConfig.java:63-190`，**漏写表现为 403 空体而不是「不开放」**）；改 B 链未读汇总处一行（若 D-8 裁决变更）。
- **后端守卫**：`ResponseSurfaceArchitectureTest.ALLOWED_BY_PACKAGE` 登记 `com.example.app.directmessage` 新出参、`FORBIDDEN` 登记域对象；**MUST NOT 动任何「豁免面恰为 N 件」的断言**（ADR-0012:34）。
- **前端**：`lib/notice-normalize.ts` 新增 `DM_CONTRACT_CODES` 与 403 分支（今天 `access_restricted` 类语义全仓不存在，`403` 一律落 `generic_failure`）；`lib/notices.ts` 加 `messaging_closed` 档并进 `REASON_FORBIDDEN_KEYS` 之外的「可给 reason」集合；`lib/routes.ts` 加 `MESSAGES` 静态段进 `ROUTES` 与 `Route` 联合，`/messages/[conversationId]` 属「前缀 + 动态段」按 D-12 只导出 `MESSAGE_CONVERSATION_PREFIX`。
- **规则文档**：`.codebuddy/rules/api-conventions.md` §2 现写「没有分页：无 `page`/`offset`/`cursor`」。本单元与 A、B 两链同为 keyset，归档时**三链合并为一次校正**，不各写一版。
- **风险与回滚**：最大风险是治理被实现成装饰——三条陌生限额若只写进 design 而没有各自的稳定码与测试，等于没有。次风险是已读语义串味：私信的已读是**每会话水位线**（单调不减，`GREATEST` 更新，写成功返 204），通知的已读是**逐条 `read_at`**，两者不可混用；B 链已读接口若被私信页复用会产生「读完私信把通知也标完」的真实事故，本单元以两条反向测试钉住。第三风险是轮询频率与未读计数放大查询压力，故会话列表**只查 `conversation_participant` 一张表**（冗余 `last_message_*` 列消除 N+1，见 design D-4）。回滚：V13 只新增表与索引、不 ALTER 既有表，回滚即停用九条端点与两个路由；`dm_block` 属 V12，回滚本单元不影响 B 链。
- **依赖**：`add-user-profile`、`add-user-notifications`（均须先归档）；并沿用 A 链登记的**登录闭环未交付**缺口——`add-frontend-auth-pages` 的 P-1~P-5 未裁决前，「已登录」在真实浏览器里不可观测为真，本单元的已登录分支以测试注入凭据取证，MUST NOT 伪造已登录态。

## Out of Scope

1. 实时推送。WebSocket/SSE/长轮询一律不引入：无相关依赖、无先例，且服务端连接态管理是一次独立的基建变更。M1 的私信在规格上明写为轮询语义，不写「实时」。
2. 富媒体消息。`content_type` 列先建但 M1 恒为 `text`，不做图片、语音、名片、位置。理由与 A 链不做头像上传同源：无对象存储依赖、无 multipart 先例。
3. 群聊与多人会话。`conversation` 表的两人规范化（`user_a < user_b`）就是按「M1 无群聊」这一前提选的；将来要群聊必须**另立 `conversation_member` 关系表并新开端点前缀**，不得在 `conversation` 上原地扩容——那会让 `uk_conversation_pair` 与治理限额的口径同时失效。
4. 举报处置后台。本单元只交付举报入口与落库；受理、处置、申诉链路是运营侧独立变更。明令**不做假入口**：没有落库通道就没有按钮。
5. 用户侧私信设置页（是否接受陌生人私信、免打扰）。M1 只有配置项与读侧端点，写侧留待有 UI 承载时开。未成年人模式的默认值走配置，不在本单元建模式开关本身。
6. 撤回的用户可见语义。`status='recalled'` 与 `deleted_at` 墓碑列先建，M1 不提供撤回动作的端点；提供的是「将来撤回不改变消息 seq、不产生空洞」的结构前提。
7. 在线状态、正在输入、已读回执的逐人展示（`delivered`/`read` 列先建，M1 不渲染）、暗色模式、i18n、关注/粉丝关系、`UserPublic` 键集变更。
