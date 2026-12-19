# add-user-direct-messages 设计说明

本文件承接 proposal.md 的实现裁决。spec 只写可观察行为，这里写「为什么这样选、备选为什么被否」。

## D-1 术语收口：站内信 = 私信 = DM

产品文档 §3.3 与 §4.3 对同一功能用了「站内信」与「私信」两个词，本变更全部按私信落地，capability `user-direct-messages`，代码与路由统一 `dm`/`conversation`/`message`。系统公告**不是**站内信：它是 B 链通知域的 `category=system` 投递，产品文档把它列在通知一节。这条收口要写在这里，否则后续三份文档会继续各说一半，且「站内信」容易被后来者理解成「平台发给我的信」而错归通知。

## D-2 会话规范化：固定序两人主键 + 数据库级唯一

`conversation` 用 `user_a_id`/`user_b_id` 两列且**强制 `user_a_id < user_b_id`**（发起时按 `user_id` 大小排序后写入），配 `uk_conversation_pair (user_a_id, user_b_id)`。

- 备选「`conversation_participant` 上做 `(user_a, user_b)` 查找」被否：那需要一个 `conversation` → 「这两人」的反向索引，最终还是要建同一张关系表，却把「两人只有一个会话」的不变式留给应用层。应用层「先查再插」在并发下必然产出两个会话（两个请求都查到空），这是竞态而不是概率问题。
- 备选「直接用 `conversation_participant` 派生会话身份」被否：会话列表需要 `last_message_*`，从参与者表派生要么聚合要么冗余，聚合就是 N+1（见 D-4）。
- 代价要写清：这个结构**只能容纳两人会话**。将来做群聊必须是「另立 `conversation_member` 关系表 + 新开端点前缀 + 治理限额重新定义」，不得在 `conversation` 上原地加人——那会让唯一键和「陌生对象」的定义同时失效。

## D-3 `seq` 发号：会话内单调递增，不用全局序列

`message.seq` 是**每会话独立**的 1..n 递增整型，用于已读水位线与 keyset 分页，与 `created_at` 解耦。

取号用「在事务内对该会话的行加锁后取 `MAX(seq)+1`」：`SELECT ... FOR UPDATE` 锁 `conversation` 主键行，再插入。理由——MySQL 下这是最少的机制（无新序列表、无 Redis、无号段），且锁粒度天然是「一个会话」，两人各自发消息不争抢。

- 备选「全局序列表」被否：全仓无第二处需要全局序列，为一个双人场景引入一个跨会话热点，收益为零。
- 备选「直接用 `created_at` 排序」被否：同一毫秒内两条消息不可分辨，且已读水位线需要一个「严格大于」的整型锚点；用时间戳比较要处理精度与并列，`GREATEST` 语义也随之复杂化（见 D-5）。
- `uk_message_seq (conversation_id, seq)` 是并发正确性的最后一道闸：取号逻辑若出错，表现为一次插入失败而不是静默产生两条同 seq 消息。

## D-4 会话列表只查 `conversation_participant` 一张表

`conversation` 上冗余 `last_message_id`、`last_message_at`、`last_message_preview`（截断 120 码点）。发消息事务内一并更新这三个冗余列。列表查询因此是单表 `SELECT ... WHERE user_id = ? AND deleted_at IS NULL ORDER BY last_message_at DESC, conversation_id DESC LIMIT n`。

- 被消除的 N+1：不冗余则每行要回查 `message` 取最后一条与预览；一页 20 条就是 20 次点查，而列表页是轮询频率最高的入口（D-7）。
- 一致性口径：冗余列**允许短暂落后于真实消息，不允许超前**。实现上「插入 message」与「更新 conversation 冗余列」同事务，失败一起回滚，因此不存在「预览指向一条不存在的消息」的状态。
- `last_message_preview` 在举报或删除后不清空原文（墓碑只作用于消息本体），这是有意的：预览属本地列表呈现，清空逻辑会引入「谁有权清」的第二套语义。

## D-5 已读是水位线，且与通知的逐条已读是两个世界

`conversation_participant.last_read_seq` 单调不减，更新语句固定为 `GREATEST(last_read_seq, ?)`；`unread_count` 由 `last_read_seq` 反查得到或同事务递减，MUST NOT 出现「未读数为负」。写成功返 **204 无响应体**（与 B 链读侧「返回视图」的 200 有意区分：这是一个纯状态推进，客户端不需要新信息）。

- 为什么 `GREATEST`：客户端可能乱序（轮询与手动刷新并发）、可能重放。`GREATEST` 让接口天然幂等，重复调用与乱序调用都不回退。
- **这是本单元最容易被做错的地方**：B 链通知的已读是**逐条 `read_at`**（`user_notification.read_at`）+ 用户级 `cursor.watermark`，语义是「某条通知被读过」。私信的已读是**每会话一个整型水位线**。若私信页复用 B 链的已读端点，会出现「读完私信把通知全标已读」的真实数据损失，且它看起来完全正常、只在用户找不到未读通知时才暴露。
- 因此以**两条反向测试**钉住：私信页任何交互 MUST NOT 触发 `POST /api/notifications/*/read`；通知页任何交互 MUST NOT 触发 `POST /api/conversations/*/read`。判据是网络调用面（请求计数为 0），不是 UI 呈现。

## D-6 陌生治理的计量口径，以及「不可枚举」这条硬约束

三条限额、三个稳定码，计量口径必须写死（不写死就会被实现成最省事的那种）：

1. `DM_INTRO_LIMIT`（409）——陌生会话（对端 `accepted_at IS NULL`）下，非发起方未回复前，发起方累计只能有 1 条 `sent` 消息。判据是**消息数**，按 `conversation_id` + `sender_id` + `accepted_at IS NULL` 计。
2. `DM_STRANGER_QUOTA`（409）——每人每日可**新触达的陌生对象** ≤ 5。判据是**当日新建且对端未接受的会话数（按对象去重）**，不是消息数。同一陌生对象当天再开一次会话不重复计数（由 `uk_conversation_pair` 天然保证只有一条会话）。
3. `DM_DISABLED_BY_POLICY`（403）——对端策略不接受（未成年人模式默认关闭，或配置关闭陌生人私信）。

「不可枚举」约束：`DM_BLOCKED`（对方拉黑我）与 `DM_DISABLED_BY_POLICY` 的**响应状态码、响应体键集、错误文案三者必须逐字一致**（统一 403 + `{error:"DM_ACCESS_CLOSED"}`）。理由：如果两者可分辨，陌生人私信就变成一台拉黑探测机（「发一条看看返回哪个码就知道有没有被拉黑」），这是隐私泄露而不是便利。因此**对外只暴露一个稳定码 `DM_ACCESS_CLOSED`**，`DM_BLOCKED` 与 `DM_DISABLED_BY_POLICY` 只作为服务端内部原因码进日志，MUST NOT 出现在响应里。前端目录档 `messaging_closed`（D-11）正对应这个唯一外显码。

> 口径说明：外显稳定码只有三个（`DM_INTRO_LIMIT`、`DM_STRANGER_QUOTA`、`DM_ACCESS_CLOSED`），与 proposal「陌生治理」「拉黑」两条一致；`DM_BLOCKED`/`DM_DISABLED_BY_POLICY` 仅存在于 `DmIssue` 枚举与日志，不进取约、不进响应。契约测试 MUST 断言这两个串在整份 OpenAPI 文档中出现次数为 0。

限额计数存哪里：M1 用 `conversation` 表的 `created_at` + `initiator_id` 直接查（当日、发起方、对端未接受），**不建配额表**。配额表要为「按日重置」引入一个可被篡改的可变状态，而按会话事实查询是不可篡改的、且天然幂等。

## D-7 轮询而不是长连接；不可见即停

列表页 `/messages` 每 30s 一次、线程页 `/messages/[id]` 在页面可见时每 8s 一次；`document.visibilityState !== 'visible'` 立即停表，回到可见时先做一次立即刷新再续表。复用 B 链在册的同一条判据「页面隐藏即停轮询」，不新造机制。

- 不引入 WebSocket/SSE 的依据是全仓事实：`spring-boot-starter-web` 之外无 webflux/无 `@ServerEndpoint`、无 SSE `SseEmitter` 用法、无 `@Async`、无事件总线。长连接需要连接态管理与横向扩展方案，是一次独立基建变更，MUST NOT 借本单元夹带。
- 规格的措辞随之收敛为「打开页面后 ≤ 一个轮询周期内可见新消息」，MUST NOT 写「实时送达」。写「实时」而实现轮询是典型的假达标。
- 上翻不拉回底部：线程页若不在底部且轮询取到更靠后的消息，MUST NOT 改变 `scrollTop`，改为渲染一条「N new messages」续接条（点击才到底）。这条判据要独立成 Scenario，因为默认实现（渲染后 `scrollIntoView`）100% 会违反它。

## D-8 未读汇总独立、铃铛不合并

本单元自带 `GET /api/dm/unread-summary`，B 链 `GET /api/unread-summary` 零改动。M1 顶栏铃铛**只代表通知未读**，私信未读只在 `/messages` 页内呈现。

- 为什么不合并：合并要改 B 链规格文本，而 B 链尚未归档、`openspec/specs/` 无 `user-notifications`，对它写 MODIFIED 会得到一个不能合并的 delta（MODIFIED 的目标必须是已部署 Requirement，`openspec/AGENTS.md:29-33`）。
- 为什么不「顺手在 B 链 delta 里补一句」：那会让 C 链的交付依赖「修改另一条在途链的文本」，两链一旦有人改口就互相踩。C 链自有一条端点，边界清清楚楚，将来若要合并红点，是一次新的、独立可审的变更。

## D-9 幂等发送与乐观气泡

客户端每个待发气泡生成 `client_message_id`（UUID），随请求发出；`uk_message_client (sender_id, client_message_id)` 命中已存在记录时**返回首条结果而不重复插入**（200 + 同一视图）。这让「用户点发送→网络超时→用户再点」不产生重复消息。

- 为什么用 `(sender_id, client_message_id)` 而不是全局唯一 `client_message_id`：客户端重开页面、清缓存都不必要求全局唯一性，且全局唯一会让同一文本在不同会话被误判重复。
- 前端失败口径：**失败退回原文可编辑**。只标红不保留原文、或清空输入框让用户重写，都是不可接受的（用户已经打好的 2000 码点内容不能因为一次 5xx 消失）。
- 重试 MUST 复用同一 `client_message_id`。换新 id 等于绕过幂等键。

## D-10 游标复用既有 `PostListCursor` 形态，禁 offset

线程页与列表页都用 keyset。游标线上形态照抄 `post/PostListCursor.java:45-70` 的既有约定：`"v1." + base64url(<payload>)` 无填充，**并同样带上下界守卫**——那处的教训是「`Long.parseLong` 解得开不等于能用」，一个 17 位毫秒数在 Java 侧合法、到 MySQL 侧越界成 500。私信游标 payload 只有一个分量（`seq` 或 `last_message_at`+`conversation_id`），守卫是 `seq >= 1` 与 `seq <= Long.MAX_VALUE` 的字面量长度判（超 19 位直接 400）。

- MUST NOT 提供 `offset`：混用两套分页会产生「同一页出现两次同一条消息」的经典错页。仓内已有同形裁决——`JdbcPostRepository.java:148-152` 明确「cursor 与 offset 只给一个，都给就 `IllegalStateException`」。
- 失败一律 400 且带字段名 `cursor`，MUST NOT 回落首页（回落首页会让客户端以为自己站在第一页之后）。

## D-11 唯一新增目录档 `messaging_closed`

```
messaging_closed:
  headline: "Messages can't be sent here."      (6 词 ≤ 12)
  reason:   "This person doesn't accept messages from you."  (7 词 ≤ 20)
  action:   "View their posts"                  (3 词 ≤ 6)
```

- 为什么可以给 reason：`lib/notices.ts:5` 的条件是「仅在成因可如实陈述时给」。这句话在「被拉黑」与「对方关闭陌生人私信」两种成因下**同为真**，因此它不是编造，也不是把已知说成未知。同时它没有指明是哪一种，正好匹配 D-6 的不可枚举约束。
- 候选名 `access_restricted`（配 headline "This profile isn't open to you."）在此**明确弃用**并留档：那套文案描述的是「查看某人主页被拒」，而三条用户模块链里没有任何一条在 M1 交付受限主页视图（A 链 Out of Scope 第 3 条把 403 留在 `generic_failure`）。给一个不存在的遭遇建档位是负债。
- 归一层：今天 403 在 `notice-normalize.ts` 里无任何分支、一律落 `generic_failure`（`:192`/`:195`/`:231` 三处兜底）。本单元要加 `DM_CONTRACT_CODES` 与 403 → `messaging_closed` 分支，且该分支 MUST 与 401（重登录引导）严格分路——`post/PostAccessDeniedException.java:11-12` 在册警告过「403 与 401 混同会造成重登录—再失败死循环」。
- 这是三链中唯一新增的目录档（A、B 两链的 403 均落 `generic_failure`）。

## D-12 举报入口与举报表同批交付，处置后台单独立项

`POST /api/messages/{id}/report` 落 `message_report`，`reason_code` 封闭枚举（`spam`/`harassment`/`scam`/`other`）+ `detail` 可空。同一 `(reporter_id, message_id)` 重复举报返回 204（幂等，不产生重复工单）。

- 为什么入口必须与表同批：先放一个不写入的按钮就是新增死链（`frontend/src/lib/routes.ts:12-13` 的同族裁决），也是 A 链 Out of Scope 第 5 条把举报推给本单元的理由——私信是第一个出现「陌生内容」的地方，没有举报就没有可申诉路径。
- 明确不做处置后台：受理队列、处置动作、对举报人的反馈闭环都是运营侧独立变更。M1 只承诺「举报被记录且可查询（DB 层）」。

## D-13 墓碑与 `recalled` 先建列、不给端点

`message.deleted_at` 与 `message.status='recalled'` 在 V13 建出，M1 无任何端点写入。目的是把「撤回不改变 `seq`、不产生编号空洞」这一结构前提第一天就定下来——若将来允许物理删除或 seq 复用，D-5 的水位线语义会崩（`last_read_seq=8` 而 8 号消息被删又重号，读状态会错位到另一条消息上）。

## D-14 未成年人模式的默认关闭走配置，不建开关本身

「接受陌生人私信」在 M1 是一个配置项（`app.dm.allow-stranger`，默认 `true`），未成年人模式开启的账号按策略覆盖为 `false`（策略在 service 层判，不落列）。本单元不交付用户侧开关 UI，也不交付未成年人模式本身（那是独立合规变更）。

- 为什么不留空实现：`GET /api/dm/settings` 读侧必须先可判，否则 C 链的 `DM_ACCESS_CLOSED` 分支无法测试——没有可构造的策略关闭态，那条 403 通路就只能靠 mock，属假达标。

## D-15 迁移形态（`V13__direct_message_tables.sql`）

四张表，`DATETIME(3)` + `CURRENT_TIMESTAMP(3)`（与 V2/V4/V12 一致）；不用 CHECK 约束（枚举封闭性走应用层，与 posts 域、V12 同一手法）；跨域不建外键（`user_id` 系列所有权在 `auth`/`userprofile`）。索引：`uk_conversation_pair`、`message` 的 `uk_message_seq`/`uk_message_client`、`(conversation_id, seq DESC)`、`conversation_participant` 的 `(user_id, deleted_at, last_message_at)`、`message_report` 的 `(reporter_id, message_id)` 唯一。三条独立 `CREATE INDEX` 语句（与 V12 同风格，便于逐条回滚）。

序号说明：现有迁移实测为 `V1__homepage_aggregation.sql` … `V10__spot_slug.sql`，A 链取 V11、B 链取 V12，本单元取 V13。三链并行开发时若有人先合，序号要顺延而不是插号。

## D-16 回滚

V13 只新增表与索引，不 ALTER 任何既有表；`dm_block` 属 B 链 V12，回滚本单元不影响通知。回滚动作 = 停用九条端点 + 两个路由 + 顶栏账号区里的私信入口。举报表随本单元一起停用（无别的读者）。
