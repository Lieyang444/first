# user-direct-messages (delta)

## ADDED Requirements

### Requirement: 同一两人的会话由数据库唯一键保证唯一

系统 SHALL 以固定序两列（`user_a_id < user_b_id`）与其上的唯一键承载双人会话身份，使同一对用户至多存在一个会话，MUST NOT 依赖应用层「先查再插」来保证该不变式。

#### Scenario: 并发发起同一会话只得到一个

- **WHEN** 用户 A 与用户 B 几乎同时向对方发起会话
- **THEN** 两个请求返回同一个 `conversationId`，`conversation` 中该二人组合只有一行

#### Scenario: 反向寻址命中同一会话

- **WHEN** A 曾向 B 发起会话，此后 B 向 A 发起
- **THEN** 不新建会话，返回既有会话且其 `initiator_id` 保持为首次发起方

#### Scenario: 与第三人的会话互不干扰

- **WHEN** A 分别与 B、C 各建立一个会话
- **THEN** 得到两个不同的 `conversationId`，二者的消息与已读状态完全独立

### Requirement: 会话列表按人可读并以 keyset 向前翻页

系统 SHALL 为已认身的调用方返回其未删除会话的列表，按最近消息时刻倒序，采用游标分页，MUST NOT 提供偏移量分页参数。

#### Scenario: 列表首屏返回游标与是否有下一页

- **WHEN** 已认身调用方请求 `GET /api/conversations`
- **THEN** 响应含会话数组、`nextCursor` 与 `hasNext` 两键，每项含对端公开身份摘要、最后一条消息预览与截断、本人未读数

#### Scenario: 游标续拉不重复不遗漏

- **WHEN** 以首屏返回的 `nextCursor` 续拉
- **THEN** 返回项与首屏无交集，且首屏末项与续拉首项在排序上相邻

#### Scenario: 本人删除的会话不再出现

- **WHEN** A 删除了自己与 B 的会话（`deleted_at` 置位），随后请求列表
- **THEN** 该会话不在列表中；B 的列表仍可见该会话，内容不受影响

#### Scenario: 拒绝 offset 类参数

- **WHEN** 请求携带 `offset` 或 `page` 参数
- **THEN** 该请求不被当作分页依据；实现 MUST NOT 同时接受游标与偏移量两种口径

### Requirement: 发起会话以对端 handle 寻址且解析失败不产生会话

系统 SHALL 仅以对端的 `handle` 作为发起会话的寻址输入，并在对端不存在或不可发起时不创建任何会话行。

#### Scenario: handle 不存在时不落库

- **WHEN** 以不存在的 `handle` 发起会话
- **THEN** 返回 404 且错误体含 `{error, handle}` 两键，`conversation` 无新增行

#### Scenario: 不能向自己发起会话

- **WHEN** 调用方以自己的 `handle` 发起会话
- **THEN** 返回 400 且字段名为 `handle`，不产生会话

#### Scenario: 不以邮箱或内部 id 寻址

- **WHEN** 请求体以 `email` 或 `userId` 作为对端标识
- **THEN** 请求因缺少 `handle` 返回 400，服务端不尝试解析邮箱或 id

### Requirement: 会话内消息序号单调递增且重复提交不产生重复消息

系统 SHALL 为每条消息分配会话内单调递增整型 `seq`，并以 `(sender_id, client_message_id)` 唯一键使同一客户端消息标识的重复提交返回首次结果。

#### Scenario: seq 在会话内连续且无空洞

- **WHEN** 同一会话内先后成功写入三条消息
- **THEN** `seq` 依次为 1、2、3，且不同会话的 `seq` 各自从 1 起、互不影响

#### Scenario: 超时重试复用同一客户端标识不重复入库

- **WHEN** 客户端以同一 `clientMessageId` 因超时重发同一内容
- **THEN** 只有一条消息存在，第二次请求返回首次写入的消息视图（同一 `id` 与 `seq`）

#### Scenario: 不同消息标识即使内容相同也各存一条

- **WHEN** 同一发送者以两个不同的 `clientMessageId` 发送完全相同的文本
- **THEN** 产生两条独立消息，各有自己的 `seq`

#### Scenario: 超长内容被拒且不占号

- **WHEN** 消息内容超过 2000 码点
- **THEN** 返回 400 且字段名为 `content`，该会话的 `seq` 上界不变

### Requirement: 陌生会话下的首条限制与每日陌生对象配额

系统 SHALL 在对端尚未接受该会话时，限制发起方累计只能发送一条文本消息，并限制每人每日可新触达的陌生对象数量不超过 5。

#### Scenario: 对方未回复前只能发一条

- **WHEN** A 向从未与自己通信过的 B 发出第 1 条消息后，立即尝试发第 2 条
- **THEN** 第 2 条被拒，返回 409 且 `error` 为 `DM_INTRO_LIMIT`；B 回复之后 A 可继续发送

#### Scenario: 每日陌生对象达到上限后拒绝新建

- **WHEN** A 当日已向 5 个不同陌生对象发起会话，随后向第 6 个陌生对象发起
- **THEN** 请求被拒，返回 409 且 `error` 为 `DM_STRANGER_QUOTA`，且该错误在发起阶段即给出而非发送消息阶段

#### Scenario: 同一陌生对象当日重复发起不重复计数

- **WHEN** A 当日已就 B 建立会话，再次向 B 发起
- **THEN** 命中既有会话、配额计数不增加

#### Scenario: 已达成的会话不受陌生限额影响

- **WHEN** 对端已接受过的会话中继续发送多条消息
- **THEN** 全部成功，`DM_INTRO_LIMIT` 不参与判定

### Requirement: 不可发起访问以单一稳定码呈现且不可枚举成因

系统 SHALL 在「对端拉黑了我」与「对端不接受陌生人私信」两种成因下返回完全一致的状态码、响应体键集与错误文案，MUST NOT 在对外响应中区分二者。

#### Scenario: 被拉黑后发起访问被拒

- **WHEN** B 已拉黑 A，A 向 B 发起会话或发送消息
- **THEN** 返回 403 且响应体为 `{error: "DM_ACCESS_CLOSED"}`，不写入任何消息

#### Scenario: 策略关闭时响应逐字一致

- **WHEN** 对端因未成年人模式而关闭陌生人私信，A 向其发起
- **THEN** 响应的状态码、键集与 `error` 值与「被拉黑」情形逐字节相同

#### Scenario: 内部成因只进日志不进响应

- **WHEN** 分别触发上述两种成因
- **THEN** 服务端日志可分辨二者，而响应体中不存在任何指示具体成因的键或措辞

#### Scenario: 拉黑者一侧不被通知被拉黑尝试

- **WHEN** A 因被 B 拉黑而请求失败
- **THEN** B 侧不产生任何通知或记录条目

### Requirement: 会话已读是每会话水位线且与通知已读互不触发

系统 SHALL 以每参与者每会话的 `last_read_seq` 承载已读状态，更新时取较大者使该值单调不减且重复调用无副作用，MUST NOT 与通知域的逐条已读相互调用。

#### Scenario: 上报水位线返回 204 且未读归零

- **WHEN** 会话中 `seq` 最大为 7，成员上报已读至 7
- **THEN** 返回 204 无响应体，该成员该会话未读数为 0

#### Scenario: 乱序与重复上报不回退

- **WHEN** 水位线已到 7，随后上报 3
- **THEN** 水位线仍为 7，请求成功，未读数不因这次调用而变化

#### Scenario: 读私信不改通知读状态

- **WHEN** 用户在私信线程页完成任何交互（含上报已读）
- **THEN** 通知域的逐条已读端点调用次数为 0，通知未读数不变

#### Scenario: 读通知不改私信读状态

- **WHEN** 用户在通知页执行单条已读或全部已读
- **THEN** 私信会话的已读上报端点调用次数为 0，各会话水位线不变

### Requirement: 线程历史以 keyset 上翻且非法游标不回落首页

系统 SHALL 以游标向前翻取会话历史，并在游标不可解析或越界时返回带字段名的 400，MUST NOT 回落到最新一页。

#### Scenario: 上翻取到更早的消息

- **WHEN** 携带 `before` 游标请求 `GET /api/conversations/{id}/messages`
- **THEN** 返回严格早于该游标的消息，按 `seq` 倒序，含指向更早位置的 `nextCursor`

#### Scenario: 不可解析的游标返回 400

- **WHEN** 游标缺版本前缀、base64 解码失败或分量越界
- **THEN** 返回 400 且字段名为 `cursor`，响应不含任何消息内容

#### Scenario: 越界数值不引发服务端错误

- **WHEN** 游标分量为超过 19 位的数字或小于 1 的值
- **THEN** 返回 400 而不是 500，服务端不将该值绑定到数据库查询

#### Scenario: 非成员读取线程被拒

- **WHEN** 未参与该会话的已认身用户请求其消息
- **THEN** 返回 403 且响应不泄露该会话是否存在

### Requirement: 私信未读汇总独立于通知未读汇总

系统 SHALL 提供私信自己的未读汇总端点，MUST NOT 修改通知域既有汇总端点的响应结构，且顶栏通知徽标 MUST NOT 并入私信未读。

#### Scenario: 两个汇总端点各自独立

- **WHEN** 同一用户既有 3 条未读通知又有 2 条未读私信
- **THEN** `GET /api/dm/unread-summary` 返回私信口径 2，`GET /api/unread-summary` 返回通知口径 3，二者互不影响

#### Scenario: 铃铛只反映通知

- **WHEN** 用户私信未读从 0 变为 5 而通知未读保持 0
- **THEN** 顶栏铃铛不显示徽标；私信未读仅在 `/messages` 页内呈现

### Requirement: 新消息到达不得改变用户当前阅读位置

系统 SHALL 在用户未停在列表或线程底部时保留其滚动位置，以续接提示替代自动定位，并在页面不可见时停止轮询。

#### Scenario: 上翻时新消息不拉回底部

- **WHEN** 用户正停在历史消息区阅读，此时轮询取到 2 条新消息
- **THEN** 视口位置不变，页面出现一条「2 new messages」续接提示，点击后才跳到底部

#### Scenario: 已在底部时新消息直接可见

- **WHEN** 用户已停在底部且轮询取到新消息
- **THEN** 新消息直接渲染在末尾并出现新内容播报，不出现续接提示

#### Scenario: 页面隐藏即停止轮询

- **WHEN** 标签页切到后台
- **THEN** 轮询请求立即停止（后续时间窗内请求数为 0），切回可见时先立即刷新一次再恢复周期

### Requirement: 访问关闭的失败呈现使用唯一新增目录档且与未登录严格分路

系统 SHALL 为私信域的 403 呈现一个专用文案档，并确保 403 与 401 走不同分支，MUST NOT 使 403 触发重新登录引导。

#### Scenario: 403 渲染专用档三段文案

- **WHEN** 发送请求收到 403 `DM_ACCESS_CLOSED`
- **THEN** 呈现 headline `Messages can't be sent here.`、reason `This person doesn't accept messages from you.`、action `View their posts`，而非通用失败文案

#### Scenario: 401 仍走登录引导

- **WHEN** 同一端点因凭据缺失返回 401
- **THEN** 呈现登录门禁文案与登录入口，不出现 `Messages can't be sent here.`

#### Scenario: 该档之外不新增文案档

- **WHEN** 检视本单元对文案目录的改动
- **THEN** 新增键只有 `messaging_closed` 一个；私信域其余失败复用既有档位

### Requirement: 举报被记录且重复举报幂等

系统 SHALL 允许会话成员举报其中一条消息并落库，重复举报同一消息不产生重复记录，且举报入口 MUST NOT 指向不存在的写路径。

#### Scenario: 举报成功且落库

- **WHEN** 会话成员对一条消息提交 `reasonCode=harassment`
- **THEN** 返回 204，`message_report` 新增一行含举报人、被举报消息、原因码与时间

#### Scenario: 重复举报不重复工单

- **WHEN** 同一举报人对同一消息再次举报
- **THEN** 返回 204 且该 `(reporter_id, message_id)` 仍只有一行

#### Scenario: 非法原因码被拒

- **WHEN** 提交目录外的 `reasonCode`
- **THEN** 返回 400 且字段名为 `reasonCode`，不落库

#### Scenario: 非成员不能举报

- **WHEN** 非该会话成员举报其中消息
- **THEN** 返回 403，不落库

### Requirement: 对外响应不含投递、在线与输入状态语义

系统 SHALL 在私信的所有对外响应与呈现中排除送达回执、在线状态与正在输入指示，MUST NOT 因字段先建而对外暴露。

#### Scenario: 消息视图不含投递语义键

- **WHEN** 检视 `GET /api/conversations/{id}/messages` 的响应项
- **THEN** 不含 `deliveredAt`、`isOnline`、`typing` 任何一键；`status` 取值不出现 `delivered`

#### Scenario: 页面不渲染在线或输入指示

- **WHEN** 检视线程页呈现
- **THEN** 不存在在线绿点、「正在输入」文案或同类占位元素

#### Scenario: 规格措辞不承诺实时

- **WHEN** 检视本单元对外可观察承诺的措辞
- **THEN** 新消息可见性以「打开页面后在一个刷新周期内可见」表述，不出现「实时送达」
