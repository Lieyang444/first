# add-user-authentication — authentication 规格 delta

## ADDED Requirements

### Requirement: 任一 auth 端点按主体状态产出唯一响应码映射

任一 auth 端点对请求所涉主体状态的判定 SHALL 产出下表唯一映射，且该映射 SHALL 在同一请求内只判定一次（以处理开始时的状态为准，不因同请求内的副作用重判）：

| 主体状态 | 语义 | 响应码 | 错误码 |
| --- | --- | --- | --- |
| `active` | 凭据有效且账户可用 | 200（签发/读成功）| — |
| `locked` | 凭据正确但账户暂时冻结 | 423 | `ACCOUNT_LOCKED` |
| `deleted` | 账户已删除，主体不再存在 | 401 | `INVALID_CREDENTIALS` |
| `email_unverified` | 凭据正确但邮箱未通过验证 | 403 | `EMAIL_UNVERIFIED` |

#### Scenario: 四态登录响应码矩阵

- **WHEN** 分别以 `active`、`locked`、`deleted`、`email_unverified` 四账户提交各自**正确**的邮箱与密码至 `POST /api/auth/login`
- **THEN** 依次返回 200（含会话体）、423（含 `Retry-After`）、401、403，错误码依次为 —/`ACCOUNT_LOCKED`/`INVALID_CREDENTIALS`/`EMAIL_UNVERIFIED`，且仅 `active` 一例签发会话令牌

### Requirement: 凭据本身不正确一律 401 且状态映射仅在凭据正确后判定

凭据本身不正确（密码不匹配或主体不存在）SHALL 一律 401 + `INVALID_CREDENTIALS`，SHALL NOT 因状态而改变该形状。`locked` 与 `email_unverified` 的映射 SHALL 仅在凭据正确后判定。

#### Scenario: 凭据错误优先于状态判定

- **WHEN** 以 `locked` 与 `email_unverified` 账户分别提交**错误**密码
- **THEN** 两例均返回 401 + `INVALID_CREDENTIALS`（而非 423/403），且 `locked` 例的 `Retry-After` 头不存在

### Requirement: 用户状态为四值封闭枚举且不存在第五态或空值

系统 SHALL 为每个用户主体维护恰好一个状态，取值 SHALL 为封闭枚举 `email_unverified | active | locked | deleted`，SHALL NOT 存在第五态或空值，SHALL NOT 以布尔列组合替代该枚举。

#### Scenario: 状态列拒绝非法值

- **WHEN** 直接向 `user_account.status` 写入 `pending`、空串或 NULL
- **THEN** 写入被数据库层拒绝（约束或枚举校验报错），无该状态行存在

### Requirement: 状态迁移仅由声明转换表产生且与副作用同事务

用户状态迁移 SHALL 仅由 design §3 转换表列出的 `(当前态, 触发事件) → 目标态` 组合产生，SHALL NOT 存在表外迁移；每次迁移 SHALL 在同一事务内完成状态变更与其副作用（计数重置、令牌签发/消费、审计日志），不得出现"状态已变而副作用未落"的中间态。

#### Scenario: 验证成功单向激活

- **WHEN** `email_unverified` 账户提交正确且未过期的验证令牌
- **THEN** 状态变 `active`、该令牌被标记已消费、后续重复提交同一令牌返回 401 `VERIFICATION_CODE_INVALID` 且状态保持 `active` 不变

#### Scenario: 锁定与解冻往返

- **WHEN** `active` 账户连续认证失败达阈值被锁，随后锁定期到期再次以正确密码登录
- **THEN** 到期前登录返回 423 且 `Retry-After` 为正整数秒；到期后登录返回 200 且状态落为 `active`、失败计数归零

### Requirement: 声明的迁移集完备、deleted 为终态且重复事件幂等

声明的迁移集 SHALL 覆盖：`(无)→email_unverified`（注册成功）、`email_unverified→active`（验证令牌正确且未过期）、`active→locked`（连续认证失败达阈值，或管理员锁定）、`locked→active`（锁定期到期自动解冻，或管理员解锁，或完成密码重置）、`active→deleted`（用户自助删除或管理员删除）、`email_unverified→deleted`（用户删除自身未验证账户，或注册后超 `registration_ttl_days` 未验证由清理任务删除）。

`deleted` SHALL 是终态：SHALL NOT 有任何迁移离开 `deleted`。

同一触发事件重复到达 SHALL 幂等（不产生额外迁移行、不重复递增计数）。

#### Scenario: 终态不可逆

- **WHEN** 对 `deleted` 账户依次尝试登录、找回密码、邮箱验证、管理员解锁
- **THEN** 四例均返回 401 + `INVALID_CREDENTIALS`，状态保持 `deleted`，且各例响应体与"未知邮箱"对应请求逐字节一致

#### Scenario: 管理员锁定走同一迁移

- **WHEN** 管理员经 `/api/admin/users/{id}/lock` 锁定一个 `active` 账户，随后该账户以正确密码登录
- **THEN** 状态落 `locked` 并记录触发者为该管理员，登录返回 423 且 `Retry-After` 存在（与自动锁定同形）

### Requirement: 禁用凭据键名不得以任一拼写出现在任何响应

系统 SHALL 保证 auth 域任一 HTTP 响应（含 2xx、4xx、5xx、任意内容协商结果）的响应体中，SHALL NOT 出现下列键名及其 camelCase 拼写，无论其值为何、无论嵌套多深：`password`、`password_hash`、`password_salt`、`salt`、`verification_code`、`verification_code_hash`、`password_reset_code`、`password_reset_code_hash`、`password_reset_expires_at`、`failed_login_count`、`last_failed_login_at`、`locked_until`、`totp_secret`、`token_hash`、`email_verified_at`。

判定 SHALL 以"键名命中"为准，与值是否为 null、是否脱敏无关——`"salt": null` 亦为违例。

#### Scenario: 全端点响应敏感键零命中

- **WHEN** 对 11 个用户端点与 4 个管理端点各执行正常与异常路径一组请求，并对每个响应体递归收集全部键名（含数组元素内嵌套对象）
- **THEN** 收集结果与禁用键名集合的交集为空；断言 SHALL 同时覆盖 snake_case 与 camelCase 两种拼写，任一命中即测试失败

#### Scenario: 违例注入可被守卫捕获

- **WHEN** 在测试内构造一个额外携带 `"password_hash": "$argon2id$..."` 键的响应对象并执行守卫断言
- **THEN** 守卫断言失败并报告命中键名与所在路径（证明守卫有牙齿，而非恒真通过）

### Requirement: 响应字段准出判据为 design §2.3 白名单

上述清单是**底线黑名单而非充分判据**：响应字段的准出判据 SHALL 为 design §2.3 白名单（`UserPublic` 四字段 / `TokenPair` 五字段 / `Error` 两字段），白名单外的任何键出现即为违例，无论它是否在上述清单中列出；黑名单的作用是为"未来误加列"提供第二道显式拦截。

#### Scenario: 管理端点同样受限

- **WHEN** 以有效 `X-Admin-Token` 请求 `GET /api/admin/users/{id}` 与用户列表端点
- **THEN** 返回 200 且响应体不含任一禁用键（管理员不得读凭据），可读字段限于 design §2.3 列出的白名单

### Requirement: 令牌与锁定剩余信息的出现范围受限

访问令牌 SHALL 按端点白名单出现：`access_token`/`refresh_token`/`token_type`/`expires_in` 仅允许出现在 `POST /api/auth/login`、`POST /api/auth/refresh`、`POST /api/auth/password/change`、`POST /api/auth/logout` 的 2xx 成功响应中，SHALL NOT 出现在任何其它端点或任何非 2xx 响应中；`refresh_token` SHALL 每次签发均为新值（轮转），SHALL NOT 回显请求所提交的 `refresh_token`。

锁定的可重试信息 SHALL 经 `Retry-After` 响应头表达，SHALL NOT 以 `locked_until` 或任何等价字段进入响应体。

#### Scenario: 令牌出现范围受白名单约束

- **WHEN** 请求 `GET /api/auth/me`，以及触发任一 auth 端点的 401/403/423 失败响应
- **THEN** 响应体不含 `access_token`/`refresh_token`/`token_type`/`expires_in` 中任一键，且不含请求原先提交的 refresh 令牌明文

### Requirement: 凭据明文严禁进入响应、日志与错误详情


密码明文、邮箱验证码明文、重置码明文 SHALL NOT 出现在响应体、结构化日志的任何字段或消息文本、错误 `detail` 文本、以及请求参数校验的违例提示中。`detail` SHALL 只描述"哪一项不合规及其规则"，SHALL NOT 回显用户提交的凭据值。请求体的访问日志 SHALL 对 `password`、`current_password`、`new_password`、`verification_code`、`password_reset_code`、`refresh_token` 六个字段名做值替换（替换为固定掩码），SHALL NOT 记录请求体原文。

#### Scenario: 弱密码违例不回显提交值

- **WHEN** 注册时提交一个长度不足的密码
- **THEN** 返回 422 + `WEAK_PASSWORD`，`detail` 说明长度规则但响应体与 `detail` 均不含所提交的密码字符串

#### Scenario: 日志零明文断言

- **WHEN** 执行注册、登录失败、验证码错误、改密成功四条链路各一次，收集该次进程输出的全部日志行
- **THEN** 日志中不含任一明文密码与明文验证码字符串；承载这些值的字段（若存在）其值 SHALL 为固定掩码而非截断的原文

### Requirement: 未认证面上账户存在性不可区分


在未提供有效会话的端点上（`register`、`password/reset-request`、`verify-email/resend`），系统 SHALL 使"邮箱不存在"、"邮箱存在但处于 `deleted`"两种情形对客户端**不可区分**：响应状态码、响应体（含 `error`/`detail` 文案与字段集合）、响应头集合 SHALL 逐字节一致，且服务端处理耗时 SHALL 落在同一量级（对不存在的邮箱 SHALL 执行一次与真实校验代价同档的虚拟哈希计算）。找回密码请求对"存在且 `active`"与"不存在"亦 SHALL 返回同一 202 形状。凭据提交面（`login`）SHALL 在密码不匹配或主体不存在时返回同一 401 形状，SHALL NOT 使用可区分"邮箱未注册"与"密码错误"的错误码或文案。

#### Scenario: 未知邮箱与已删除邮箱同形

- **WHEN** 分别以一个从未注册的邮箱和一个 `deleted` 账户的邮箱调用 `POST /api/auth/password/reset-request`
- **THEN** 两例状态码、响应体字节序列、响应头集合完全一致（均 202 + 同一 body），断言以字节比较而非语义比较

#### Scenario: 登录失败不区分原因

- **WHEN** 分别以不存在的邮箱、存在但密码错误的邮箱各登录一次
- **THEN** 两例均为 401 且 `error=INVALID_CREDENTIALS`、`detail` 文案完全一致，且响应耗时差值 SHALL 小于 20ms（虚拟哈希生效，不因提前返回而显著更快）

#### Scenario: 已删除主体不得成为枚举 oracle

- **WHEN** 攻击者对 100 个邮箱（含 50 个 `deleted`、50 个不存在）批量调用未认证端点
- **THEN** 全部响应归约为同一形状，无任何响应携带 `status`、`deleted`、`ACCOUNT_DELETED` 或计数信息

### Requirement: 注册进入 email_unverified 且响应不携带令牌

系统 SHALL 在 `POST /api/auth/register` 通过全部字段校验后创建状态为 `email_unverified` 的账户：SHALL NOT 自动激活，SHALL NOT 返回任何访问令牌，成功 SHALL 返回 201 且响应体仅含 design §2.3 的公开用户字段。

创建时 SHALL 生成一枚验证令牌并投递邮件；响应 SHALL NOT 含该令牌值（令牌只经邮件信道交付）。

#### Scenario: 注册响应形状与状态

- **WHEN** 以合法未占用邮箱注册
- **THEN** 返回 201，`status` 字段为 `email_unverified`，响应体不含 `access_token`/`refresh_token`/`verification_code` 中任一键，且库内新增一行该状态记录

### Requirement: 验证令牌具 TTL 且三态失败同形

验证令牌 SHALL 具 TTL（默认 24h）与单次消费性：消费后、过期后、或提交错误值 SHALL 一律 401 `VERIFICATION_CODE_INVALID`（三例同形），SHALL NOT 区分"过期"与"错误"。

#### Scenario: 令牌三态同形拒绝

- **WHEN** 分别以已消费、已过期、随机错误的令牌调用 `POST /api/auth/verify-email`
- **THEN** 三例均返回 401 且 `error` 同为 `VERIFICATION_CODE_INVALID`、`detail` 文案一致，账户状态保持 `email_unverified`

### Requirement: 重复注册 409 而删除后重注册为全新主体

同一邮箱在 `email_unverified` 或 `active` 存续期内重复注册 SHALL 返回 409 `EMAIL_TAKEN`；已 `deleted` 邮箱重新注册 SHALL 成功并产生**全新主体**（新 `id`，与旧行无会话或数据继承）。

#### Scenario: 删除后同邮箱重注册为新主体

- **WHEN** 一个 `deleted` 账户的邮箱重新注册，随后查询两个主体的 `id`
- **THEN** 注册返回 201，新主体 `id` 与旧行不同，且新主体的会话与旧行无任何关联（旧行的 refresh 令牌对新主体无效）

### Requirement: 重发端点幂等且不可用于探测验证状态

重发端点 SHALL 幂等且受该端点独立限流约束，对 `active` 账户请求重发 SHALL 返回 202 但不投递邮件（不可据此探测验证状态）。

#### Scenario: 已激活账户重发探测无信号

- **WHEN** 分别对 `email_unverified` 与 `active` 账户调用 `POST /api/auth/verify-email/resend`
- **THEN** 两例均返回 202 且响应体一致，仅前者产生一封投递记录（探测者无法从响应区分）

### Requirement: 锁定由连续认证失败阈值驱动且计数不可被客户端读取


系统 SHALL 按账户维度统计连续认证失败次数，达到可配阈值（默认 5 次）时 SHALL 将该 `active` 账户迁移为 `locked` 并设置可配锁定期（默认 15 分钟）；锁定生效期间即使凭据正确亦 SHALL 返回 423 + `Retry-After`（值为距解冻的剩余秒数，正整数）。一次成功登录 SHALL 将失败计数归零。失败计数、计数窗口、解冻时刻 SHALL NOT 出现在任何响应或日志中（见敏感字段禁条）。锁定期满后的首次认证请求 SHALL 按 `active` 路径处理并自然解冻。限流（按 IP/账户的请求频控）与锁定 SHALL 是两个独立机制：限流触发返回 429 `RATE_LIMITED` + `Retry-After`，SHALL NOT 改变账户状态，SHALL NOT 累加失败计数。

#### Scenario: 阈值边界触发锁定

- **WHEN** 一个 `active` 账户连续失败 4 次后第 5 次仍失败，随即以正确密码登录
- **THEN** 第 5 次失败返回 401（未锁定前的最后一次仍为 401），随后正确密码登录返回 423 + `Retry-After`，状态为 `locked`

#### Scenario: Retry-After 随时间递减且为正

- **WHEN** 在锁定生效后立即、以及等待 60 秒后各请求一次登录
- **THEN** 两例均 423，且后一例的 `Retry-After` 比前一例小约 60（允许 ±5 秒时钟误差），两例值均为正整数

#### Scenario: 限流不改状态不增计数

- **WHEN** 对 `POST /api/auth/login` 以同一 IP 突发至触发限流
- **THEN** 返回 429 + `Retry-After` + `error=RATE_LIMITED`，期间无任何账户状态变为 `locked`，且各账户失败计数不变

### Requirement: 登录签发令牌对，刷新使旧令牌一次性失效

有效凭据登录 SHALL 签发 `access_token` 与 `refresh_token`，响应 SHALL 含 `token_type=Bearer` 与 `expires_in`（access 有效期秒数，默认 900）。

`POST /api/auth/refresh` SHALL 以现值有效且未被消费且主体状态为 `active` 的 refresh 令牌换取新的一对，且 SHALL 使旧 refresh 令牌立即失效（轮转）；使用已失效、已消费或已过期的 refresh 令牌 SHALL 返回 401 `TOKEN_INVALID`，其响应 SHALL NOT 携带任何令牌。

#### Scenario: 轮转使旧令牌一次性失效

- **WHEN** 以同一 refresh 令牌连续两次调用 `POST /api/auth/refresh`
- **THEN** 第一次返回 200 且 `refresh_token` 与提交值不同，第二次返回 401 `TOKEN_INVALID`，两次响应均不回显提交的 refresh 明文

### Requirement: 登出吊销该刷新令牌且幂等

`POST /api/auth/logout` SHALL 吊销该 refresh 令牌使其此后不可用，且 SHALL 幂等（重复吊销同一令牌 SHALL 返回 204 而非 401）。

#### Scenario: 登出幂等

- **WHEN** 对同一 refresh 令牌连续两次调用 `POST /api/auth/logout`
- **THEN** 两例均返回 204，且此后用该令牌 refresh 返回 401 `TOKEN_INVALID`

### Requirement: 携带 access 令牌读当前主体按状态映射并吊销失效会话

携带有效 access 令牌访问 `GET /api/auth/me` SHALL 返回 200 与该主体的公开字段；令牌缺失、签名不符或已过期 SHALL 返回 401 `TOKEN_INVALID`；令牌有效但主体已非 `active` SHALL 按状态映射返回（`locked`→423、`deleted`→401、`email_unverified`→403）并 SHALL 同时吊销该令牌所属会话。

#### Scenario: 令牌有效但状态已变

- **WHEN** 一个已签发会话的账户被管理员锁定后，客户端携带其仍处有效期内的 access 令牌请求 `GET /api/auth/me`
- **THEN** 返回 423 + `Retry-After` + `error=ACCOUNT_LOCKED`，且该会话的 refresh 令牌此后立即不可用（返回 401）

#### Scenario: 访问令牌过期

- **WHEN** 以超过 `expires_in` 的 access 令牌请求 `GET /api/auth/me`
- **THEN** 返回 401 + `error=TOKEN_INVALID`，响应体不含任何令牌字段与用户字段

### Requirement: 错误响应形状统一且错误码封闭


auth 域全部非 2xx 响应 SHALL 使用与仓内既有约定一致的形状 `{"error": <STABLE_CODE>, "detail": <人读中文说明>}`，`error` SHALL 为大写下划线稳定码且 SHALL 仅取自本规格登记的封闭集合：`INVALID_PAYLOAD`、`WEAK_PASSWORD`、`EMAIL_TAKEN`、`INVALID_CREDENTIALS`、`TOKEN_INVALID`、`VERIFICATION_CODE_INVALID`、`EMAIL_UNVERIFIED`、`ACCOUNT_LOCKED`、`RATE_LIMITED`（完整对照以 design §2.4 矩阵为准），SHALL NOT 新增未登记码，SHALL NOT 在响应中携带堆栈、SQL、类名、内部路径或字段级校验框架原始报文。状态码 SHALL 语义正确：字段校验不合规 422、认证主体不可识别 401、策略拒绝 403、状态锁定 423、频控 429、邮箱占用 409、资源不存在 404。同一违例在任何端点 SHALL 产生同一 `error` 码。

#### Scenario: 形状与码集合封闭

- **WHEN** 遍历触发 auth 域全部已登记的错误路径并收集其 `error` 值
- **THEN** 集合与 design §2.4 登记的码集合完全相等（无缺失、无多余），每个响应体键集合恰为 `{error, detail}`，无任何响应含 `stackTrace`/`exception`/`path`/`sql` 键

#### Scenario: 422 不回显框架原始报文

- **WHEN** 提交一个 JSON 语法错误的注册请求体，以及一个字段类型错误的请求体
- **THEN** 两例分别返回 422 `INVALID_PAYLOAD`，`detail` 为中文可读说明，响应体不含解析器类名、行列偏移原文或 Java 异常名

### Requirement: 删除为终态软删且释放邮箱唯一性


用户经 `POST /api/auth/delete`（携带有效会话）或管理员经 `/api/admin/users/{id}` DELETE 发起删除时，系统 SHALL 将状态置 `deleted` 并写入 `deleted_at`，SHALL NOT 物理删除 `user_account` 行（保留审计与外键完整性）；删除 SHALL 立即吊销该主体全部会话，此后任何旧令牌 SHALL 返回 401。删除成功 SHALL 返回 204。`deleted` 主体的登录、找回密码、改密、刷新 SHALL 全部返回 401 `INVALID_CREDENTIALS` 且与未知邮箱不可区分。邮箱唯一性约束 SHALL 使 `deleted` 行不再阻塞同一邮箱重新注册（见 design §4 D-4 裁决），且重新注册产生新主体（见注册需求）。

#### Scenario: 软删保留行并吊销会话

- **WHEN** 一个持有有效会话的 `active` 账户自助删除，随后分别查库、用旧 refresh 令牌刷新、用同邮箱重新登录
- **THEN** 删除返回 204；库内该 `id` 行仍存在且 `status='deleted'`、`deleted_at` 非空；旧 refresh 返回 401 `TOKEN_INVALID`；同邮箱登录返回 401 `INVALID_CREDENTIALS`

#### Scenario: 删除不阻塞重新注册

- **WHEN** 删除某邮箱账户后立即以该邮箱重新注册
- **THEN** 注册返回 201 且状态 `email_unverified`，不返回 409 `EMAIL_TAKEN`

#### Scenario: 重复删除幂等

- **WHEN** 对已是 `deleted` 的主体再次经管理员 DELETE
- **THEN** 返回 204，`deleted_at` 保持首次值不变（不被覆盖），无额外审计行产生

### Requirement: OpenAPI 契约文件为 wire 形状唯一出处且快照锁定


`contracts/auth.openapi.yaml` SHALL 为 auth 域全部 11 个用户端点与 4 个管理端点的契约唯一出处，SHALL 覆盖每个端点的全部请求字段、2xx 响应 schema、以及四态响应矩阵（200/401/403/423/429/409/422）与错误码枚举；`UserPublic` 与全部响应 schema SHALL 声明 `additionalProperties: false` 以在契约层锁死"不额外吐字段"。CI SHALL 以文件内容 SHA-256 快照断言防无评审漂移（沿用 `contracts/home-ranking.openapi.yaml` 的既有锁机制）。该文件 SHALL 显式声明 423 为借用码（源自 RFC 4918）并要求伴随 `Retry-After`，以便代码生成器与客户端明确其非 RFC 9110 认证类语义。

#### Scenario: 契约快照断言

- **WHEN** CI 执行契约快照测试
- **THEN** `contracts/auth.openapi.yaml` 哈希与库内锁定值一致，任何未同步锁值的修改使 CI 失败

#### Scenario: 契约含四态矩阵与无额外属性

- **WHEN** 检查契约文件内容
- **THEN** `login` 端点 responses 含 200/401/403/423/429 全部条目及对应 schema；`UserPublic` schema 含 `additionalProperties: false` 且其 `properties` 不含任一禁用敏感键名；423 响应定义含 `Retry-After` 头
