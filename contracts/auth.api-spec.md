# 认证 API 接口规范草案（注册 / 登录 / Token 验证）

> **本文件性质：派生规范视图（derived view），非规范出处。**
>
> wire 形状的唯一出处是 [`auth.openapi.yaml`](./auth.openapi.yaml)，该文件挂 `AuthOpenApiContractTest.LOCKED_SHA256` 快照锁，任何修改须同步锁值并走 diff 评审；行为语义的规范出处是 `openspec/changes/add-user-authentication/specs/authentication/spec.md`（21 条 Requirement，已过 `openspec validate --strict`）与 `openspec/changes/add-user-authentication/design.md`。**本文件与上述任一处冲突时，一律以上述为准。**
>
> 编写目的：为后续「认证前端页面」单元提供一份可直接对照的接口消费清单。所有条目均标注可跳转的出处行号，未标注出处的句子是本文件的组织性文字。
>
> 起草日期：2026-12-15。**契约已因 §8.1／§8.6／§8.7 的处置改动过 3 次**，当前锁值 `sha256 202342fd…`（见 §9）。§2／§3／§5／§6 表内指向契约的 `:NNN` 是**发现时**的行号，未随三次改动逐条重算，会有 1–17 行漂移；核请以 schema 名／字段名／状态码为锚，§4.1 的行号本轮已重算校准。

---

## 1. 通用约定

| 项 | 约定 | 出处 |
| --- | --- | --- |
| Base path | 用户面 `/api/auth`，管理面 `/api/admin/users` | design §2（:75） |
| 媒体类型 | `application/json; charset=utf-8`，204 无体 | design §2（:75） |
| 时间格式 | ISO8601 UTC，`format: date-time` | design §2（:75）、契约 `:432` |
| 字段命名 | snake_case（wire）；禁用清单同时按 snake+camel 双拼写校验 | design §5.5、§5.6 第 3 层 |
| 鉴权头 | 用户面 `Authorization: Bearer <access_token>`，`bearerFormat: opaque` | 契约 `securitySchemes`（:386-391） |
| 管理面鉴权 | 请求头 `X-Admin-Token`，必填；取 `homepage.admin.api-token`，回退 env `ADMIN_API_TOKEN`，皆缺位即 401 | 契约 `parameters.AdminToken`（:400-406） |
| 传输 | 仅 HTTPS（部署层职责，dev 例外） | design §5.7 |
| 额外属性 | **所有** schema `additionalProperties: false` | 契约各 schema |
| 禁止 | `Set-Cookie` 不得出现；表外端点（如 `/api/auth/forgot-password` 别名、`/api/auth/register/confirm`）不得存在 | design §5.7、§2.1 注（:97） |

四态主体状态是全部"需辨认主体"端点的公共语义：`email_unverified | active | locked | deleted`（契约 `:428`），映射单源为 `AuthenticationService.refusedByStatus(...)`，落点为 `login`/`refresh`/`password/change`/`delete`/`password/reset-confirm`/`GET me`（design §2.4 :156）。

---

## 2. 端点总表

实测 15 条 path，与契约自述"auth 域 11 个用户端点 + 4 个管理端点"一致。

| # | 方法 | 路径 | 用途 | 凭证 | 成功码 | 成功响应体 | 契约行 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | POST | `/api/auth/register` | 注册，落 `email_unverified`，不自动激活、不签发令牌 | 无 | 201 | `UserPublic` | `:27` |
| 2 | POST | `/api/auth/verify-email` | 消费验证令牌，`email_unverified → active` | 无 | 204 | 空 | `:58` |
| 3 | POST | `/api/auth/verify-email/resend` | 重发验证邮件，幂等 | 无 | 202 | `Acknowledgement` | `:84` |
| 4 | POST | `/api/auth/login` | 凭据换会话，四态在此分别映射 200/401/403/423 | 无 | 200 | `TokenPair` | `:105` |
| 5 | POST | `/api/auth/refresh` | 轮转令牌对，旧 refresh 立即失效 | refresh 令牌 | 200 | `TokenPair` | `:143` |
| 6 | POST | `/api/auth/logout` | 吊销该 refresh 所属会话，恒 204 | refresh 令牌（body 可省） | 204 | 空 | `:174` |
| 7 | GET | `/api/auth/me` | 当前主体公开字段 | access 令牌 | 200 | `UserPublic` | `:189` |
| 8 | POST | `/api/auth/password/change` | 已登录改密，吊销全部旧会话并重签发 | access 令牌 | 200 | `TokenPair` | `:214` |
| 9 | POST | `/api/auth/password/reset-request` | 发起找回密码，恒定 202 | 无 | 202 | `Acknowledgement` | `:243` |
| 10 | POST | `/api/auth/password/reset-confirm` | 消费重置码，置密并解锁 | 无 | 204 | 空 | `:266` |
| 11 | POST | `/api/auth/delete` | 自助软删，立即吊销全部会话 | access 令牌 | 204 | 空 | `:293` |
| A1 | POST | `/api/admin/users/{id}/lock` | 管理员锁定，与自动锁定走同一迁移 | Admin-Token | 204 | 空 | `:308` |
| A2 | POST | `/api/admin/users/{id}/unlock` | 管理员解锁，失败计数归零 | Admin-Token | 204 | 空 | `:334` |
| A3 | GET | `/api/admin/users/{id}` | 读公开字段（管理员亦不得读凭据） | Admin-Token | 200 | `UserPublic` | `:350` |
| A4 | DELETE | `/api/admin/users/{id}` | 管理员软删，幂等，不覆盖 `deleted_at` | Admin-Token | 204 | 空 | `:369` |

页面单元的核心三件事只需其中 6 条：注册＝1+2（+3 补发），登录＝4，续期＝5，登出＝6，**Token 验证＝7**。

---

## 3. 逐接口规格

以下"状态码集合"逐条取自契约各 path 的 `responses` 键；错误响应体一律为 §5 的 `Error`（除特别注明）。

### 3.1 `POST /api/auth/register`

请求体 `RegisterRequest`（`required: [email, password]`，`:495`）。

| 字段 | 类型 | 必填 | 格式 / 长度 | 契约行 |
| --- | --- | --- | --- | --- |
| `email` | string | 是 | `format: email`，maxLength 254；服务端归一化＝小写 + 去 plus | `:499`；design §2.2 :103 |
| `password` | string | 是 | minLength 12（按字符的冗余下界）；**上界不由 schema 表达**，唯一口径是 UTF-8 字节 12..72，越界 422 `WEAK_PASSWORD` | `:514-521`；口径声明见契约 `info.description` |

响应：201 `UserPublic`（**无令牌、无验证码**，design §2.5 :203-212）｜401｜409｜422｜429。

```json
{ "id": 43, "email": "Traveler@Example.com", "status": "email_unverified", "created_at": "2026-12-14T03:25:44.108Z" }
```

`409 EMAIL_TAKEN` 与 `422 WEAK_PASSWORD` 均不回显提交值（`:217`）。实现侧注册为**零写入**的四条拒绝路径：频控、邮箱格式、弱密码、邮箱占用（`AuthenticationService.java:87`）。

### 3.2 `POST /api/auth/verify-email`

请求体 `CodeRequest`（`:526`）：`code` string 必填，`pattern: ^[0-9a-f]{64}$`（`:530`）。
响应：204 空体（无 `Set-Cookie`）｜401｜422｜429。
语义：验证令牌的错误／过期／已消费三种成因**同形**返回 401 `VERIFICATION_CODE_INVALID`；同一码错误尝试累计达 5 次即作废（design §5.2）。

### 3.3 `POST /api/auth/verify-email/resend`

请求体 `EmailRequest`：`email` string 必填，maxLength 254（`:518-522`）。
响应：202 `Acknowledgement`｜429。**其余一律 202**——对 `active` 账户亦回 202 但不投递，因此该端点不可用于探测验证状态（契约 summary `:62`）。

### 3.4 `POST /api/auth/login`

请求体 `LoginRequest`（`required: [email, password]`，`:508`）。

| 字段 | 类型 | 必填 | 格式 / 长度 | 契约行 |
| --- | --- | --- | --- | --- |
| `email` | string | 是 | maxLength 254 | `:512` |
| `password` | string | 是 | **无格式与长度约束** | `:513-514` |

`password` 故意不设长度约束：登录端点不预告口令策略，前端**不得**把它当作规则的在线来源（见 §6.4）。

响应：200 `TokenPair`｜401｜403｜422｜423（带 `Retry-After`）｜429（带 `Retry-After`）。

四态映射：`active`→200，`email_unverified`→403 `EMAIL_UNVERIFIED`，`locked`→423 `ACCOUNT_LOCKED`，`deleted`→401 `INVALID_CREDENTIALS`。三种 401 情形（邮箱不存在／密码错／主体已删）**逐字节同一响应**（design §2.5 :197-201）。锁定阈值默认连续 5 次失败、时长 15 分钟，且**只适用于 `active`**。

### 3.5 `POST /api/auth/refresh`

请求体 `RefreshRequest`（`required: [refresh_token]`，`:535`）：`refresh_token` string 必填，无附加格式约束。
响应：200 `TokenPair`｜401｜403｜423｜429。
两条已落地裁决：未携带令牌走 **401 `TOKEN_INVALID` 而非 422**（该端点状态码集合不含 422，`AuthenticationService.java:428`）；主体已删返回 **`INVALID_CREDENTIALS` 而非 `TOKEN_INVALID`**（令牌本身没坏，坏的是它背后的主体，design §2.4 :161）。

### 3.6 `POST /api/auth/logout`

请求体 `RefreshRequest`，**整个 body 可省略**（`requestBody.required: false`，`:179-180`）；一旦提供 body，则 `refresh_token` 字段必填。缺省即无操作。
响应：**恒 204**，含令牌无效的情形（design D-5——避免登出成为"令牌是否曾有效"的 oracle）。

### 3.7 `GET /api/auth/me`（Token 验证端点）

无请求体。响应：200 `UserPublic`｜401｜403｜423。
语义：校验 access 令牌并按四态映射；非 `active` 时**先吊销该令牌所属会话再抛错**（`AuthenticationService.java:440-443` 同口径）。该端点**不设频控**（§5.4 七桶里没有 `me` 桶，也没有 `refresh` 桶）。

### 3.8 `POST /api/auth/password/change`

请求体 `PasswordChangeRequest`（`required: [current_password, new_password]`）：两字段均 string 必填；`current_password` 无任何长度约束（同登录端点，不预告策略），`new_password` 带 minLength 12，长度上界同 §3.1 的 `password`——按 UTF-8 字节 12..72 判定，不由 schema 表达。
响应：200 `TokenPair`｜401｜403｜422｜423。
副作用：更新哈希 → 失败计数不变 → **吊销全部旧会话** → 签发一对新令牌，四件事同事务。

### 3.9 `POST /api/auth/password/reset-request`

请求体 `EmailRequest`（同上）。响应：202 `Acknowledgement`｜422｜429。
对存在与不存在的邮箱返回**完全一致的响应**（含字节序列与耗时量级），响应体只有一个键：

```json
{ "detail": "若该邮箱已注册，重置说明已发送。" }
```

### 3.10 `POST /api/auth/password/reset-confirm`

请求体 `PasswordResetConfirmRequest`（`required: [code, new_password]`）：`code` 必填 `^[0-9a-f]{64}$`；`new_password` 必填，约束与 §3.1 的 `password` 完全一致（minLength 12 按字符；实际判定为 UTF-8 字节 12..72，越界 422 `WEAK_PASSWORD`）。
响应：204｜401｜422｜423｜429。
副作用：置密 + 解锁 + 失败计数归零 + 吊销全部旧会话；`email_unverified` 主体经此路径亦转 `active` 并写 `email_verified_at`。

### 3.11 `POST /api/auth/delete`

无请求体。响应：204｜401｜423。
软删：置 `deleted` 与 `deleted_at`，不物理删行；`email_normalized` 墓碑化以释放邮箱唯一性；立即吊销全部会话。重复删除幂等，`deleted_at` 保持首次值。

### 3.12 管理端 A1–A4

路径参数 `id`：`in: path`，必填，`integer` / `format: int64`（`:393-399`）。全部需 `X-Admin-Token` 头。

| 端点 | 请求体 | 状态码（契约实测） |
| --- | --- | --- |
| A1 `lock` | `AdminReasonRequest`：`reason` **可选**，string，maxLength 200，仅入 `auth_audit.actor_note`，不回显于任何响应（`:563-568`） | 204｜401｜404 |
| A2 `unlock` | 无 | 204｜401｜404 |
| A3 `GET /{id}` | 无 | 200 `UserPublic`｜401｜404 |
| A4 `DELETE /{id}` | 无 | 204｜401｜404 |

注意：管理端走 `X-Admin-Token` 的 `AdminAuthFilter`，与用户认证链**并存且互不介入**（design D-6），两套凭证不可互换。

---

## 4. 字段约束总表

### 4.1 请求体（9 个 schema，全部 `additionalProperties: false`）

| schema | 必填集 | 关键约束 | 契约行 |
| --- | --- | --- | --- |
| `RegisterRequest` | `email`, `password` | email maxLength 254 + `format: email`；password minLength 12（字符），上界见口径声明 | `:506-521` |
| `LoginRequest` | `email`, `password` | email maxLength 254；password 无约束 | `:522-531` |
| `EmailRequest` | `email` | maxLength 254 | `:532-539` |
| `CodeRequest` | `code` | `^[0-9a-f]{64}$` | `:540-548` |
| `RefreshRequest` | `refresh_token` | 无附加约束 | `:549-555` |
| `PasswordChangeRequest` | `current_password`, `new_password` | current_password 无约束；new_password minLength 12（字符），上界见口径声明 | `:556-566` |
| `PasswordResetConfirmRequest` | `code`, `new_password` | code 64 hex；new_password minLength 12（字符），上界见口径声明 | `:567-578` |
| `AdminReasonRequest` | 无（全可选） | reason maxLength 200 | `:579-586` |
| `Acknowledgement`（响应） | `detail` | 不可区分端点的恒定体 | `:496-503` |

**口令长度口径（页面侧只需记这一条）**：`password` / `new_password` 的真实约束是 **UTF-8 字节 12..72**，由服务端 `PasswordHasher` 按 `getBytes(UTF_8).length` 判定，越界一律 422 `WEAK_PASSWORD`。schema 里保留的 `minLength: 12` 按**字符**计、只是冗余下界（对汉字口令比服务端更严，不会产生契约外的响应）；schema **不声明** `maxLength`——OpenAPI 长度关键字按字符计，写 `maxLength: 72` 会反过来宣称"74 字节合法"，让服务端产出契约声称不可能的 422。因此前端 **SHALL NOT** 用长度关键字做本地校验或写提示文案，字符计数提示可以显示，但放行判据必须是服务端的 422。完整声明见契约 `info.description`「密码长度口径」段（该段同时声明 401 不发 `WWW-Authenticate`）。

### 4.2 响应体（3 个 schema）

`UserPublic`——auth 域**唯一**的用户出参形态（`:416`）：

| 字段 | 类型 | 必填 | 约束 | 契约行 |
| --- | --- | --- | --- | --- |
| `id` | integer | 是 | `format: int64` | `:420` |
| `email` | string | 是 | `format: email`，注册时提交的原始值（未归一化，用户可读） | `:424` |
| `status` | string | 是 | enum `email_unverified｜active｜locked｜deleted` | `:428` |
| `created_at` | string | 是 | `format: date-time`，ISO8601 UTC | `:432` |

**仅此四字段。** `email_verified_at`、`failed_login_count`、`locked_until`、`deleted_at`、`password_hash`、`salt`、`verification_code` 一律不进响应——前三者中后两个是攻击者最有用的内部信号，锁定剩余时间只经 `Retry-After` 头表达（design §2.3 :126）。注意 `password_hash` 与 `salt` 不是两个独立泄露面：哈希编码串内嵌 salt，一处泄露即双违例（design D-2、§5.1）。

`TokenPair`（仅 login / refresh / password-change 的 2xx，`:440`）：`access_token` string、`refresh_token` string（新签发的一次性轮转令牌）、`token_type` string 且 enum 仅 `Bearer`（`:450`）、`expires_in` integer（access 有效期秒，默认 900）、`user` object（`UserPublic`）。

`Error`（全部非 2xx，`:461`）：见 §5。

---

## 5. 统一错误响应规范

### 5.1 形状

```json
{ "error": "ACCOUNT_LOCKED", "detail": "账户已临时锁定，请于 512 秒后重试。" }
```

键集合恰为 `{error, detail}`，两键均必填（`:461`）。`error` 为大写下划线稳定码；`detail` 为中文人读说明，**SHALL NOT 回显用户提交的凭据值**（`:491`）。SHALL NOT 在响应中携带堆栈、SQL、类名、内部路径或字段级校验框架原始报文；422 不回显解析器类名、行列偏移原文或 Java 异常名。

### 5.2 状态码 × 错误码矩阵

| 情形 | HTTP | `error` | 附带头 |
| --- | --- | --- | --- |
| 字段缺失／类型错／JSON 不可解析 | 422 | `INVALID_PAYLOAD` | — |
| 密码不合策略 | 422 | `WEAK_PASSWORD` | — |
| 邮箱已被未删除主体占用 | 409 | `EMAIL_TAKEN` | — |
| 凭据不符／主体不存在／主体已删除 | 401 | `INVALID_CREDENTIALS` | — |
| 验证码或重置码错误、过期、已消费（三例同形） | 401 | `VERIFICATION_CODE_INVALID` | — |
| 令牌缺失／过期／已吊销／签名不符 | 401 | `TOKEN_INVALID` | — |
| 凭据正确但 `email_unverified` | 403 | `EMAIL_UNVERIFIED` | — |
| 凭据正确但 `locked` | 423 | `ACCOUNT_LOCKED` | `Retry-After: <剩余秒>` |
| 频控触发 | 429 | `RATE_LIMITED` | `Retry-After: <窗口秒>` |
| 管理端目标主体不存在 | 404 | `USER_NOT_FOUND` | — |

同一违例在任何端点 SHALL 产生同一 `error` 码。客户端**只能按 `error` 分支，不得按 `detail` 文案分支**——detail 是人读中文，且同一码可覆盖多种成因。

### 5.3 两条附带头规则

`Retry-After` 在 `AccountLocked` 与 `RateLimited` 两个响应里定义为**必填**头，类型 `integer`、`minimum: 1`（`:594-599`、`:607-612`）。423 缺此头客户端便无从知道何时可重试。

### 5.4 关于 423 的实现须知

423 Locked 源自 RFC 4918（WebDAV），**不是** RFC 9110 的认证类状态码。本仓按规格借用它表达"凭据正确但账户暂时冻结"，并强制伴随 `Retry-After`。代码生成器须按契约显式声明处理，不可假定其为标准认证码（契约 `info.description`）。

### 5.5 频控取值（进程内滑动窗口）

| 端点 | 维度 | 取值 |
| --- | --- | --- |
| `login` | ip | 10 次 / 60s |
| `login` | email | 5 次 / 300s |
| `register` | ip | 3 次 / 3600s |
| `verify-email`、`password/reset-confirm` | ip | 10 次 / 300s |
| `password/reset-request`、`verify-email/resend` | email | 1 次 / 60s |

触发即 429 + `Retry-After`，且**不进入凭据校验分支**（先频控后认证，省掉被刷时的口令哈希开销），**不改动账户状态或失败计数**。

**`refresh`、`logout`、`me` 三个端点没有频控桶**：§2.1 给 refresh 登记的 `429` 在该端点不可达。取舍理由是 refresh 令牌为 384 bit 随机串，限流对"猜中一枚令牌"收益为零，而复用 `login_by_ip` 桶反而会让握着某用户 refresh 的攻击者吃光该 IP 的登录配额、把限流变成登出工具。因此**前端不应为 refresh 写 429 退避分支**。

---

## 6. Token 生成、校验与失效机制

### 6.1 方案选型与两条否决

采用**不透明随机串 + 会话表**，两项否决均已裁决并记录理由：

- **否决 JWT 自包含**：本域吊销要求高（改密、删除、锁定都需即时生效），JWT 需额外 deny-list，等于"既建会话表又发 JWT"，复杂度双份而收益仅在多实例水平扩展（那属 backlog 的 Redis 单元）。
- **否决 Cookie 会话**：前后端分离、仓内无 cookie 基础设施。令牌走 `Authorization: Bearer` 头，**SHALL NOT 出现 `Set-Cookie`**。

### 6.2 生成

`access` 与 `refresh` 均由 `SecureRandom` 生成随机不透明串：**access 32 字节、refresh 48 字节**，hex 表达。会话状态入 `user_session` 表。

摘要域分隔：access 与 refresh 共用配置 `auth.code.secret`，以 `access_token:` / `refresh_token:` 前缀做 HMAC 域分离，替代"再起一把密钥"（新增一个必须部署的 secret 是运维负债，域前缀是公开常量、不增加秘密）。

一次性凭证（邮箱验证码／密码重置码）另轨：`SecureRandom` 32 字节 → **64 hex 字符**（128-bit 安全强度），TTL 24h，单次消费，同一码错误尝试达 5 次即作废，重发即作废旧码。

### 6.3 存储：只存摘要，不存明文

`user_session` 表列（`V2__user_authentication.sql:34-44`）：

| 列 | 类型 | 语义 |
| --- | --- | --- |
| `access_token_hash` | `CHAR(64)` NOT NULL | HMAC-SHA-256 hex，**非令牌明文** |
| `refresh_token_hash` | `CHAR(64)` NOT NULL | 同上 |
| `access_expires_at` / `refresh_expires_at` | `DATETIME(3)` NOT NULL | 双轨有效期 |
| `rotated_from_id` | `BIGINT` | 轮转链，重放检测用 |
| `revoked_at` | `DATETIME(3)` | 吊销时刻 |

一次性凭证同规则：`auth_verification.code_hash CHAR(64)`，"只存摘要；明文只经邮件信道"（`:54`）。存储形式 `Hex(HMAC_SHA256(server_secret, purpose + ":" + code))`，比较走 `MessageDigest.isEqual` 恒定时间。`server_secret` 取 `auth.code.secret`，回退 env `AUTH_CODE_SECRET`，**两者皆缺位时应用启动失败**（fail-fast，而非运行时降级为明文比较）。

### 6.4 校验

1. 按 `Authorization` 头取 access，算 HMAC 摘要查 `user_session`。
2. `AuthSessionCache` 以 60s TTL 缓存 access 摘要 → **整行 `UserSession`**（不是主体 id）。取整行的理由是把"存活判定只有一条路径"变成结构性质：命中后直接对该行调 `accessLiveAt(now)`，无需回库；行在 TTL 内被吊销或轮转，由 `revoke`/`rotate` 的显式逐出兜住。有一条测试专门钉住"**命中 ≠ 放行**"。
3. 命中后仍要判主体状态：非 `active` 时**先吊销这条会话、再抛状态映射错误**。这次吊销必须活过 401/403/423（`@Transactional(noRollbackFor = AuthFailedException.class)`），否则默认回滚会得到"对外照样 423、库里那条会话照旧可用"的假防线。

refresh 校验走 `SessionLookup.byRefreshToken`，即"按摘要查行 → `.filter(s -> s.refreshLiveAt(now))`"（`SessionLookup.java:89-92`），因此已过期或已吊销的令牌一律查不到 → 401 `TOKEN_INVALID`。

### 6.5 轮转与失效

| 触发 | 行为 | 出处 |
| --- | --- | --- |
| `refresh` 成功 | **先** `revoke(current)` **再** insert 新行（`rotated_from_id = current.id`）；顺序不可反，反序则中间任何一步抛错会留下"两枚 refresh 同时可用" | `AuthenticationService.java:413、445-451` |
| refresh 令牌被重放（已轮转／已过期／已吊销） | 查不到 → 401 `TOKEN_INVALID` | `SessionLookup.java:89-92` |
| `logout` | 吊销该 refresh **所属那一条**会话；恒 204 | design D-5 |
| `password/change`、`password/reset-confirm`、`delete`、管理员删 | `revokeAllForUser`，连带整张缓存逐出 | `AuthenticationService.java:554、732、791、920、1006` |
| access 到期 | 默认 900s（`auth.session.access-ttl`） | design §7 |
| refresh 到期 | 默认 30d（`auth.session.refresh-ttl`） | design §7 |
| 主体转 `locked`／`deleted` | 该主体全部会话在下一次访问时按四态映射拒绝并吊销 | §3.7 |

TTL 与锁定参数全部可配：`auth.session.access-ttl` 900s、`auth.session.refresh-ttl` 30d、`auth.session.cache-ttl` 60s、`auth.lockout.threshold` 5、`auth.lockout.duration` 15m、`auth.code.ttl` 24h、`auth.code.max-attempts` 5、`auth.registration.ttl-days` 30。

### 6.6 口令哈希（与 Token 校验同属凭据面）

实际默认算法为 **bcrypt**（`{bcrypt}$2a$12$...`，cost 由 `auth.password.bcrypt-strength` 配、生产缺省 12），而 design §5.1 原文写 Argon2id——这是一条已登记实现偏离，动因是硬依赖缺失（`spring-security-crypto` 的 `Argon2PasswordEncoder` 运行时引用 BouncyCastle，本仓本地仓库无 `bcprov` 且无外网出口），不是算法偏好。三条原承诺一条未减：编码串仍内嵌 salt（且 `user_account` 根本没有 salt 列）、id 前缀保留平滑升级位、72 字节上界与 bcrypt 自身入参边界一致。

登录流程**无条件走完一次口令哈希验证**：邮箱不存在时对一个固定占位哈希执行同等价计算，再统一返回 401，使三种 401 的响应体与头逐字节一致。时序守卫是两条判据的合取（P99 差 < 20ms 保留生产尺度承诺；新增"交错配对中位数差 < 实测单次 bcrypt 的一半"提供在任何强度下都有效的相对判据）。

密码策略：长度 12..72 字节，且 SHALL NOT 命中内置常见弱密码黑名单（最小 200 条）；**不做复杂度强制**——理由记为"长度 + 泄漏比对 比复杂度更有效"。

---

## 7. 与外部权威规范及工程实践的对照

分档口径：**符合**（本仓做法即外部推荐做法）／**已声明偏离**（本仓有意为之且仓内有裁决或理由，可辩护）／**沉默偏离**（外部有推荐、本仓未提及也未做，但不构成冲突）／**真冲突**（外部为 SHALL 且本仓做法直接抵触）／**外部无规定**。外部条款一律不自动取得本仓规范效力；凡落入"真冲突"或建议改动的，进 §8 或待裁决清单，不改写本仓条文。

### 7.1 口令与账户验证面（OWASP ASVS v4.0.3 V2、NIST SP 800-63B）

| 外部条款 | 要点 | 本仓实测 | 归档 |
|---|---|---|---|
| ASVS 2.1.2 | 允许口令至少 8 字符（推荐 ≥64 字符） | 下限 12 **字节**高于要求；上限 72 **字节**见下 | 下限符合；上限见真冲突 |
| ASVS 2.1.3 / NIST 800-63B §5.1.1.2 | 组合后长度 ≥ 64 字符者**必须**允许；"Truncation SHALL NOT be performed" | 上界按 UTF-8 **字节**计（`PasswordPolicy.java:41` → `PasswordHasher.java:103-105` 取 `getBytes(UTF_8).length`），故 22 个汉字（66 字节）即被拒 | **真冲突** → §8.6 |
| NIST 800-63B §5.1.1.2 | 应比对已泄露口令集，且 SHALL NOT 因此截断 | 内置黑名单最小 200 条（`PasswordPolicy.java:66-147` 两个数组），全量泄漏库比对**已显式登记为债务**（`:14` "本单元不引入外部信道"） | 已声明偏离 |
| NIST 800-63B §5.1.1.2 / ASVS 2.1.7 | SHALL NOT 强制复杂度、SHALL NOT 强制定期改密 | 恰好如此：`PasswordPolicy.java:12-13` 明写"刻意不做复杂度强制"；仓内无任何到期改密机制 | **符合**（且理由与外部一致） |
| ASVS 2.2.1 | 每账户至少 100 次失败尝试／小时 | login 为 email 维度 5 次／300s ≈ 60 次／小时，且另有 ip+email 双维 | **符合**（严于要求） |
| ASVS 2.2.1 附注 | 应缓解账户锁定 DoS | 频控按 ip 与 email 双维分别计量，单一维度打满不锁死账户 | **符合** |
| 账户存在性枚举的两种立场 | 注册与重置接口对"邮箱是否存在"应给出不可区分的响应；另一立场是产品上必须告知"邮箱已被占用" | login／reset-request 走统一 401／不可区分响应并补齐等价哈希计算（design §5.3）；register 明确回 `409 EMAIL_TAKEN`（design §2.4） | **已声明偏离**（选择性屏蔽，注册接口取产品立场） |

### 7.2 令牌与会话面（ASVS V3、RFC 9700）

| 外部条款 | 要点 | 本仓实测 | 归档 |
|---|---|---|---|
| ASVS 3.2.2 | 令牌随机化 ≥ 64 bit（128 bit 起） | access 32 字节 = 256 bit、refresh 48 字节 = 384 bit（§6.2） | **符合**（远超） |
| ASVS 3.2.1 | 认证成功后应签发新会话 | login 无条件新建会话并发新对 | **符合** |
| ASVS 3.3.3 | 改密／改邮箱／删号须使旧会话失效 | `revokeAllForUser` 在改密／重置／删号／管理员删四处调用（`:554、732、791、920、1006`） | **符合** |
| ASVS 3.4.1 / 3.4.3 | 应有时效、闲置与绝对上限，且登出即失效 | access 短期 + refresh 轮转 + 显式 logout 吊销（§6.4、§6.5） | **符合** |
| ASVS 3.1.1 / RFC 9700 §4.1 | 令牌 SHALL NOT 出现在 URL／查询串中 | 走 `Authorization` 头，D-3 明确否决 Cookie 与 URL 携带（design §5.7） | **符合** |
| RFC 9700 §4.14.2 | public client 检测到 refresh token 重放时**必须**撤销该令牌所属全部会话 | 有 `rotated_from_id` 轮转链列，但该列从不进 WHERE、无按链撤销查询；重放仅 401，链上新令牌仍活（§8.3） | **真冲突**（前端 SPA 即 public client）→ §8.3 |
| RFC 9700 §2.2.2 / §4.14.1 / §4.14.2 | token 端点限流 | 经核实这三节**均无** token 端点限流条款；NIST 的节流要求只明确覆盖"对某账户的失败认证尝试" | **外部无规定**（故 refresh 无频控桶不构成对外部条款的违反，见 design §5.4 裁决） |

### 7.3 输出编码与数据校验面（ASVS V5）

ASVS 5.1.2／5.1.4 要求对所有输入做白名单式结构校验、并拒绝未声明的字段。本仓 9 个请求 schema 全部 `additionalProperties: false`（§4.1），`email` 带 `maxLength: 254`、一次性 `code` 带 `pattern: '^[0-9a-f]{64}$'`（契约 `:499`、`:557`）——**符合**，且"多键即 422"这条在实现侧由 `HttpMessageNotReadableException` handler 落地（`AuthApiAdvice.java:52-54`），不是纸面承诺。

响应侧 ASVS 的对应要求（输出按目标上下文编码）在本仓表现为出参白名单：`AuthResponseGuardArchitectureTest` 断出参类型、`AuthResponseGuardRuntimeTest` 断键名集合。**符合**，但守卫覆盖面有一处盲区，见 §8.1 末段。

### 7.4 错误与状态码面（RFC 9110、RFC 9457、RFC 4918）

| 外部条款 | 要点 | 本仓实测 | 归档 |
|---|---|---|---|
| RFC 9457 (Problem Details) | 提供 `type`／`title`／`status`／`detail`／`instance` 的标准错误体，`Content-Type: application/problem+json` | 本仓错误体恰 `{error, detail}` 两键，机读码在 `error` 而非 `type`，媒体类型仍是 `application/json` | **已声明偏离**（本仓自成一套且契约锁定；不采纳 problem+json 是本单元既有裁决，非疏漏） |
| RFC 9110 状态码语义（4xx 分类） | 400 语法错、401 未认证、403 已认证无权、404 不可见、409 冲突、422 语义错、429 过量 | design §2.4 状态码 × 错误码矩阵与四态单源映射 `refusedByStatus(...)` 一致 | **符合** |
| RFC 9110 §15.5.2 | 401 响应**必须**含 `WWW-Authenticate` 挑战头 | `AuthApiAdvice.java:38-50` 只在 423／429 追加 `Retry-After`（`:43`）；全仓 grep `WWW-Authenticate` 于 `backend/src`、`contracts/`、`openspec/changes/add-user-authentication/` **零命中** | **沉默偏离** → 见 §7.6 与 §8.7 |
| RFC 4918 (WebDAV) | 423 Locked 的出处 | IANA 状态码登记表核实 423 **不属** RFC 9110 注册集，其出处是 RFC 4918 | **已声明偏离**（契约 `info.description` 已显式声明 423 借用并强制配 `Retry-After`） |
| RFC 6585 §4 | 429 应带 `Retry-After` | 契约把 `Retry-After` 定为 `required: true`、`integer`、`minimum: 1`（`:594-599`、`:607-612`），实现侧 `:43` 落地 | **符合**（严于 RFC 的" SHOULD"） |

### 7.5 中文工程实践佐证

公众号通道可用（更正记录见 `tasks/sessions/2026-12-15-explore-next-unit.md` 第 4 节），命中 4 篇带完整元数据的原文，与本草案的对照结论：

谷云科技 iPaaS 一文的"错误码分层（通用码 + 业务码 + 描述分离）"与本仓 `{error, detail}` 两键 + 封闭枚举同构，可作实践佐证；Ray 的银河技术一文对登录机制的梳理与 §6 的"不透明令牌 + 会话表"路线一致。程序员老鄧／Hollis 两篇论幂等与唯一性的文章明确支持 §8.2 的判断——"先查后插在高并发下两请求都会查到不存在，唯一索引只是兜底，必须捕获 `DuplicateKeyException` 翻译成业务语义而非直接 500"。

**限制**：该通道返回的是混合结果集，"refresh token 轮转"与"JSR 380 校验"两类关键词命中为 **0**，故本节只能标为"通用技术资料"，不可作为这两项议题的独立佐证。

### 7.6 未能逐字核实的外部条款

下列条目由检索子代理给出要点，但**正文未逐字核对**，本节只登记要点方向，不得据以改动本仓条文；后续引用前须人工复核原文：RFC 9110 §15.5.2／§15.5.4／§15.5.10／§15.5.21（含 401 须发挑战头那句原话）、RFC 6585 §4、RFC 4918 中 423 的定义原文、NIST §5.2.2 的具体节流数值、NIST SP 800-63B 是否另有"generic authentication response"专条、RFC 6749 §6 与 RFC 6750 §2 原文、RFC 9700 全篇是否另有 token 端点限流句、NIST 修订版（Rev.4）的正式发布状态。Cookie 与 `Authorization` 头之间的规范性权衡句同样未能核实，§7.2 该行只能引 ASVS 3.2.3／3.4.x／3.1.1 支撑。

---

## 8. 本次实测新发现的缺陷与缺口

以下 8 条均为本次逐条核对契约、规格与实现时新发现。**处置台账（2026-12-15，经用户"按建议执行"与"按照你的建议来"两次授权，共两轮）**：

| 条 | 去向 | 落点 |
| --- | --- | --- |
| 8.1 | **已处置** | 删契约枚举中的 `UNAUTHORIZED`，同步 `AuthOpenApiContractTest.LOCKED_SHA256`；契约枚举现与 design §2.4 逐值相等 |
| 8.2 | **已处置** | `register` 内 catch `DuplicateKeyException` 翻译为 `EMAIL_TAKEN`，并补一条确定性竞态用例（已做 mutation 验证其有效） |
| 8.3 | 已登记单元 | backlog `revoke-refresh-family-on-replay` |
| 8.4 | 已登记单元 | backlog `align-design-2.1-with-contract-on-admin-409` |
| 8.5 | 已登记单元 | backlog `frontend-auth-dto-id-as-string` |
| 8.6 | **契约侧已处置**（口径矛盾消除；≥64 字符的外部冲突仍是 open 单元） | 契约删三处 `maxLength: 72` 并声明唯一口径为 UTF-8 字节 12..72；backlog `decide-password-length-bound-unit` 保留、收窄为该外部冲突 |
| 8.7 | **已处置** | 契约 `info.description` 补 401 声明段（与 423 段同式）；backlog `declare-absent-www-authenticate-header` 关闭 |
| 8.8 | **已处置**（纯登记） | backlog `swap-bcrypt-back-to-argon2id` |

下面各节保留发现时的原始描述与"建议处置"字样，作为该发现的证据记录；**当前状态一律以上表为准**。

### 8.1 契约错误码枚举比规格登记的多两枚，其中一枚无任何出处

契约 `Error.error` 枚举实测 **11** 个值（`:465-477`），而 delta spec「错误响应形状统一且错误码封闭」登记 **9** 个，design §2.4 矩阵登记 **10** 个（含 `USER_NOT_FOUND`）。多出的 `UNAUTHORIZED`（`:476`）在 `openspec/changes/add-user-authentication/specs/`、`design.md` 与 `backend/src/main/java/com/example/app/auth/` 三处 grep **全部零命中**——它既无规格登记，实现也从不产出。

规格自述"SHALL NOT 新增未登记码"，且其 Scenario 要求"集合与 design §2.4 登记的码集合完全相等（无缺失、无多余）"，故该枚枚举值与规格直接冲突。

**为何全绿未暴露（守卫盲区）**：现有三个守卫各断一件事——`AuthResponseGuardArchitectureTest` 断出参**类型**白名单（`:50` `ALLOWED`、`:58` `FORBIDDEN` 均为 Class 集合），`AuthResponseGuardRuntimeTest` 断响应**键名**集合（`:96` `ALLOWED_KEYS`），`AuthOpenApiContractTest` 只断契约**文件 SHA-256 未漂移**（`:111-112`）。没有任何一处比对"契约声明的枚举 == 规格登记的码集合"。Scenario 那句"无多余"在实现层面不可测。

**已处置（择一结果：删除）**。契约枚举现 10 值，与 design §2.4 矩阵的 `error` 列**逐值相等**（已逐条比对）；`LOCKED_SHA256` 同步为 `372cd88d022ea0cf8a3b062b2ba8cab6f5071e0c5d8c961e1eafa01fe3d97d67`。之所以取"删"而不是"登记为管理端 401 正式码"：该码在 specs、design、实现三处零命中，没有任何一方产出或消费它，登记它等于为一个不存在的行为发明规范。specs 那条 Requirement 列 9 码并括注"完整对照以 design §2.4 矩阵为准"，故 `USER_NOT_FOUND` 经该括注取得登记（是合法的第 10 码），而 `UNAUTHORIZED` 连这条通道都没有。契约的该 `description` 已补写"集合与 design §2.4 矩阵逐值相等"以固定这一关系。

**但上段的守卫盲区本身未修**：本次只清掉了已经混进来的那一枚，"没有任何一处比对契约枚举 == 规格登记码集合"这个结构性缺口仍在，下次再混进一枚未登记码依然全绿。已登记为 backlog `assert-contract-error-enum-matches-spec`。

### 8.2 注册为"先查后插"，唯一约束冲突未翻译成 409，并发下会漏成 500

`AuthenticationService.register` 实测形态是先 `accounts.findByEmailNormalized(normalized).isPresent()` → 抛 `EMAIL_TAKEN`，再 `accounts.insert(...)`（`:101-106`）。`UserAccountRepository` 的 javadoc 声明 insert 会抛 `DuplicateKeyException` 且"由用例翻译成 409 EMAIL_TAKEN"（`:28-29`），但 `DuplicateKeyException` 在 auth 包内**仅这一处 javadoc 命中，无任何 catch**；`AuthApiAdvice` 只有 3 个 handler（`AuthFailedException`、`HttpMessageNotReadableException`、`HttpMediaTypeNotSupportedException`），**不含** `DataIntegrityViolationException`/`DuplicateKeyException`。

后果：两个请求并发注册同一邮箱，都通过 exists 检查，第二个 insert 抛 `DuplicateKeyException` → 无人翻译 → Spring 默认 500。这与本仓 javadoc 自述的意图直接矛盾，也与检索到的中文工程共识一致（"先查再插在高并发下两请求都查到不存在，唯一索引只是兜底；必须 catch `DuplicateKeyException` 转业务语义，不能直接抛 500"）。

**已处置**。`register` 内 catch `DuplicateKeyException` 并翻译为 `EMAIL_TAKEN`，与 exists 快路径并存（快路径保留：它是常态路径，翻译只兜并发窗口）。墓碑串含 `id`（`JdbcUserAccountRepository#softDelete` 把 `email_normalized` 改写为 `deleted#<id>#<原值>`），已删除行不再占用原值，故该翻译不会误伤规格「deleted 邮箱重新注册 SHALL 成功并产生全新主体」。回滚语义已核：本方法在 insert 之前没有任何库内写入（频控是进程内计数、两条策略校验是纯函数、exists 只读），因此 `noRollbackFor` 在这里不留脏数据。

新增用例 `AuthenticationServiceRegisterTest#whenTheExistsCheckMissesButTheUniqueIndexWins_theRaceStillAnswersEmailTaken_notA500`：以 spy 强制 exists 返回空来**确定性**复现竞态窗口（测试里 bcrypt 强度为 4，起真线程赌调度会得到一条偶发红条），第二次 INSERT 撞的是真唯一索引。**该用例的有效性已用 mutation 验证**：把 catch 内的翻译换成 `throw race` 后重跑，该类 16 条中**仅此 1 条**失败，且失败原因正是 `DuplicateKeyException: Unique index or primary key violation: "public.uk_user_account_email ON public.user_account(email_normalized...)"`——同时证明了窗口真实、索引真实、以及不翻译的表现就是 500。

### 8.3 refresh 重放被拒绝，但不撤销整条轮转链（有链的数据、无链的行为）

`user_session.rotated_from_id` 与 `UserSession.java:17` 注释称其"是重放检测的链"，但实测该列在 `JdbcUserSessionRepository` 只出现在三处：SELECT 列清单（`:30`）、结果映射（`:39`）、INSERT 列与绑定（`:55、:62`）——**从不进入任何 WHERE 条件**，也不存在按轮转链撤销的查询。`revokeAllForUser` 存在，但只被改密／重置／删号／管理员删五处调用（`:554、732、791、920、1006`），不在 refresh 路径上。

因此当前行为是：被轮转的旧 refresh 重放 → 查不到 → 401 `TOKEN_INVALID`（拒绝是对的），但**该轮转链上仍在用的新会话不受影响**。外部实践共识是"检测到已消费令牌被重放，应将该 family 整体标记为已泄露并撤销其下全部令牌"，因为重放意味着令牌已泄露，而攻击者此刻手里的新令牌同样该作废。

这是一条真实的安全强度差距，建议单列一个变更单元评估，不要塞进本单元（涉及规格新增 Requirement + 新查询 + 新测试）。

### 8.4 design §2.1 给 A1/A2 登记的 409 在契约与实现里都不可达

design §2.1 第 A1/A2 行的"可能状态码"写 `401 404 409`，而契约 `lock`（`:308`）与 `unlock`（`:334`）的 responses 只有 `204/401/404`；design §2.4 末行自己也已改口"实现取 404"。这是与 refresh 的 `429` 同类的"登记态码不可达"，区别是 refresh 那条在 design §5.4 写了显式裁决与理由，A1/A2 这条没有。建议 §9 归档时顺手把 §2.1 那两格的 409 去掉，或补一句裁决。

### 8.5 前端消费 `id` 的精度风险（页面单元开工前须定）

`UserPublic.id` 与路径参数 `id` 均为 `integer` / `format: int64`（`:420`、`:397-398`），数据库侧是 `BIGINT AUTO_INCREMENT`。JavaScript `Number` 的安全整数上限是 2^53−1，若前端 DTO 直接用 `number` 承载，理论上存在精度丢失面。中文实践源亦点名"DB bigint 返回前端转字符串防 JS 精度丢失"。当前自增 id 远未触界，属低概率但可零成本规避的一类（前端 DTO 用 `string` 承载 id）。此项属前端单元裁决，不改契约。

### 8.6 口令长度上界的口径在契约内部就自相矛盾，且对非 ASCII 口令与外部规范直接抵触

三处口径实测不一致：

- 实现按 **UTF-8 字节**：`PasswordPolicy.java:41` 调 `PasswordHasher.utf8Length`，该方法为 `value.getBytes(StandardCharsets.UTF_8).length`（`PasswordHasher.java:103-105`），阈值常量名为 `MIN_BYTES`／`MAX_BYTES`（`:25-26`），违例文案也是"须为 12 至 72 字节"（`:28`）。
- design §2.2 `:103` 写"12..72 **字节**"，与实现一致。
- 契约 `password` 写 `minLength: 12` / `maxLength: 72`（`:502-503`，另 `new_password` 两处 `:548-549`、`:560-561`）。OpenAPI 的 `maxLength` 按**字符**计数，而紧挨着的 `description` 又写"12..72 字节"（`:504`）——**同一 schema 内约束与说明分属两个口径**。

后果有两层。第一层是契约自洽性：若消费方按 `maxLength: 72` 生成本地校验或类型，一个 40 个汉字的口令（120 字节）在契约侧合法、在实现侧 422 `WEAK_PASSWORD`，即实现会产出契约声明"不可能"的响应。第二层是与外部权威的真冲突：ASVS 2.1.3 与 NIST 800-63B §5.1.1.2 要求允许组合长度 ≥ 64 **字符**且明确"不得截断"，而按字节计的 72 上界会把 22 个汉字（66 字节）拒之门外——对中文用户，这不是边缘案例而是常见形态。

本仓的字节口径不是随意为之：design §5.1 `:364` 与 `:370` 给了理由（bcrypt 自身入参边界即 72 字节，显式拒绝优于不同实现间静默截断），且"不截断"这条外部要求本仓是**满足**的。冲突点仅在"上界应当以字符还是字节表达、以及字节上界该取多大"。

建议处置（需裁决，不宜自行统一）：三处口径必须择一。若保留字节口径（与 bcrypt 边界一致，改动最小），则契约应把该约束改为 `maxLength` 配 `description` 明示"按 UTF-8 字节计，schema 的 maxLength 不表达此约束"，并把字节上界抬到能容纳 64 个非 ASCII 字符的量级（64 × 3 = 192，需同时评估 bcrypt 侧如何处理超长入参——**注意 bcrypt 的 72 字节是硬边界，抬高即触碰截断问题，不可只改校验层**）；若改为字符口径，则须在设计侧新增超长时的显式处理（Pre-Hashing 一类），属独立单元。此项与 §7.1 表中"真冲突"行同因，建议合并裁决。

处置结果（2026-12-15，经用户"按建议来"授权）：**契约内部那处自相矛盾已消除**，取"统一为字节口径"。三处 `maxLength: 72` 全部删除（`RegisterRequest.password`、两处 `new_password`），改为在字段 `description` 指向口径、并在 `info.description` 新增「密码长度口径」段作为唯一出处：真实约束是 UTF-8 字节 12..72、越界 422 `WEAK_PASSWORD`、`minLength: 12` 仅为按字符的冗余下界、客户端 SHALL NOT 据长度关键字做本地校验。这里**不采用**上文建议的"`maxLength` 配 `description` 明示不表达此约束"写法——保留一个已知语义错误的关键字去承载"它不准"的说明，比直接删掉它更容易被代码生成器当真。字节上界**未**抬到 192：那会撞上 bcrypt 72 字节硬边界，属需要 Pre-Hashing 方案的独立决策。**因此 ASVS 2.1.3／NIST 800-63B"≥64 字符"的外部冲突仍然 open**，backlog `decide-password-length-bound-unit` 保留并收窄为仅该项。改后 `sha256sum` 已重算并同步 `AuthOpenApiContractTest.LOCKED_SHA256`，后端全量 542 条复跑全绿。

### 8.7 401 响应不发 `WWW-Authenticate`

`AuthApiAdvice.onAuthFailure`（`:38-50`）构造 `ResponseEntity` 时只在带 `retryAfterSeconds` 时追加 `Retry-After` 头（`:43`），全仓 `WWW-Authenticate` 于 `backend/src`、`contracts/`、`openspec/changes/add-user-authentication/` 三处 grep **零命中**，契约也没有声明任何挑战格式。（此处发现时的原描述写作"两个 security scheme"，经复核不准确：契约唯一的 securityScheme 是 `bearerAuth`，管理端凭据是 `components.parameters.AdminToken` 这个 `in: header` 共享参数，不是 scheme。）

RFC 9110 §15.5.2 把该头列为 401 的 MUST，用途是告知客户端可用的认证方案（如 `Bearer error="invalid_token"`）。本仓使用自定义 `{error, detail}` 错误体而非 RFC 6750 的 `error`／`error_description`＋`scope` 格式，因此直接发一个标准 `Bearer` 挑战反而会引入第二套错误表达。

该项**不构成缺陷**，但它是一条未被任何仓内文档记录过的对外部条款的沉默偏离——现有 `info.description` 只声明了 423 的借用，没提 401 挑战头。**注意**：该 MUST 句正文本次未逐字核实（见 §7.6），故此处只登记"缺该头且无声明"这一实测事实，不据外部条款判定违规。

建议处置（择一，需裁决）：在契约 `info.description` 里补一句与 423 同式的声明（"本 API 的 401 不发 `WWW-Authenticate`，认证方案由本契约 security scheme 静态声明，错误语义一律走 `{error, detail}`"）；或按 RFC 6750 §3 补发 `Bearer error=...` 挑战头（则须同时决定它与错误体的关系，属更大改动）。倾向前者。

处置结果（2026-12-15，经用户"按建议来"授权）：**取前者**，`info.description` 新增「关于 401」段，与既有的 423 段同式，覆盖四点：所有 401（未认证／令牌失效过期／凭据不符）均不发 `WWW-Authenticate`；方案在契约里静态声明且不做运行时协商（用户端 `securitySchemes.bearerAuth`，管理端 `parameters.AdminToken`）；失败语义一律是 `Error` 的 `{error, detail}`，本仓不采用 RFC 9110／RFC 6750 的挑战-重放表达，以免同一失败出现两套可被客户端分辨的形状；客户端 SHALL NOT 读取该头来决定重试，重试时机只由状态码、`Error.error` 与 423 的 `Retry-After` 决定。**本项仍是"缺声明"的处置而非缺陷修复**——是否发该头本身是否违反 RFC 9110 §15.5.2 的 MUST 尚未逐字核实（§7.6），故未改任何代码行为。`sha256sum` 与快照锁同步见 §9。

### 8.8 Argon2id 回切未登记为债务

design §5.1 原文承诺 Argon2id，实现落 bcrypt（§6.6），动因是 `bcprov` 缺失的硬依赖问题而非算法偏好。这类"实现偏离原承诺"在本仓的既有纪律是登记到 `tasks/backlog.md`——同一节的另一条（全量泄漏库比对）就是这么处理的（`PasswordPolicy.java:14` "登记为债务"）。

实测 `tasks/backlog.md`（43 行）grep `argon2`／`bcprov`／`bouncy` **零命中**：口令黑名单那条债务有登记，算法回切这条没有。后果是它只活在 design §5.1 的散文里，任何只看 backlog 的人不会知道还欠着一次算法迁移，而 `DelegatingPasswordEncoder` 的 `{id}` 前缀机制恰恰是为这次迁移预留的。

建议处置：在 `tasks/backlog.md` 增一行，写清触发条件（拿到 `bcprov` 或恢复外网出口）与已完成的前置（编码串 id 前缀、旧串继续可验）。此项是纯登记动作，不改代码与契约。

### 8.9 已核实为"无问题"的两项（记录以免重复排查，另附一条顺带确认）

- **注册频控是否前置于邮箱查重**：**是**。`AuthenticationService.register` 的顺序是 `admit(REGISTER_BY_IP, clientIp, now)`（`:92`）→ `EmailPolicy.check`（`:94`）→ `PasswordPolicy.check`（`:97`）→ 邮箱查重（`:102`）→ `insert`（`:106`）。频控在一切可能泄露存在性的分支之前，注册接口不构成免频控的枚举信道。
- **一次性凭证与摘要存储**：`code` 走 `codeHasher.hash(purpose.wire(), code)` 后入库（`:111-113`），明文只进邮件（`:118`），与 §6.3 一致。

---

## 9. 结论

注册、登录、Token 验证三类的接口、字段约束、错误规范与令牌生命周期**在仓内已有完整且自洽的权威定义**：15 条端点、9 个请求 schema 的必填集与长度格式约束、恰两键的错误体、四态单源映射、不透明令牌 + 会话表下的生成—摘要存储—判活—轮转—吊销全链路，均可逐条回指契约行号与实现行号。本草案是这份定义的面向页面消费者的重排，不新增规范效力。

真正的增量是 §8 的 8 条实测发现：一枚无出处的 `UNAUTHORIZED` 及它背后的守卫盲区、注册唯一约束的 500 漏口、refresh 重放不做 family 撤销、两处"登记但不可达"的状态码、一个前端 id 精度项、口令长度上界的三处口径分歧、401 缺挑战头且无声明、Argon2id 回切未入 backlog。另有一项排查后确认无问题（§8.9 的频控前置），记下来免得下次重查。

外部对照的净结论（§7）：本仓在**凭据强度与频控**（§7.1 后四行）与**输入结构校验**（§7.3）两面上不仅合规、且多处严于 ASVS／NIST 的门槛，包括两处容易被误判为"做得不够"实则与权威同向的取舍（不强制复杂度、不强制定期改密）；在**令牌面**只有一处真冲突——refresh 重放不做 family 撤销（§8.3），而它恰是 RFC 9700 对 public client 的 MUST，严重性应据此上调；在**错误面**的两条偏离（不采纳 problem+json、不发 `WWW-Authenticate`）都可辩护，本轮之后两条都已落成契约里的显式声明（后者见 §8.7 处置结果）。此外 §7.6 列明了本次**未能逐字核实**的外部条款，这些只登记方向、不构成改动依据。

处置结果（2026-12-15，经用户"按建议执行"与"按照你的建议来"两次授权，共两轮）：**§8.1、§8.2、§8.7、§8.8 处置完毕；§8.6 契约侧处置完毕、外部冲突留 open 单元；§8.3–§8.5 登记为单元**。第一轮：契约删去 `UNAUTHORIZED` 并同步快照锁（现枚举与 design §2.4 逐值相等），`register` 增加唯一约束冲突到 409 的翻译并配一条已经过 mutation 验证的有效用例，Argon2id 回切债务补入 backlog。第二轮（纯契约文字，零代码行为改动）：§8.7 在 `info.description` 补「关于 401」段，§8.6 删三处 `maxLength: 72` 并把唯一口径统一为 UTF-8 字节 12..72、同段落入 `info.description`，§4.1 口径说明与行号同步校准。§8.3–§8.5 单列为 backlog 单元（`revoke-refresh-family-on-replay`、`align-design-2.1-with-contract-on-admin-409`、`frontend-auth-dto-id-as-string`）。另登记一条本次处置过程中新识别的单元 `assert-contract-error-enum-matches-spec`：8.1 只清掉了已混入的那枚码，而"无一处比对契约枚举与规格登记集"这个让它得以混入的结构性缺口仍在。

仍待人的事项（不是我能代决的）：其一，§8.6 收窄后剩下的那条**外部冲突**——72 字节上界与 ASVS 2.1.3／NIST 800-63B"允许 ≥ 64 字符且不得截断"直接抵触（22 个汉字即被拒），处置必须连 bcrypt 的 72 字节硬边界一起考虑（Pre-Hashing 一类），保持为 open 单元 `decide-password-length-bound-unit`；其二，§7.4 的复选框须由具备 Spring Security 经验的成员在行末追加 `reviewed by <名字>`（`TECH_SELECTION.md` B4 的签字纪律，我不代签）；其三，§9.1–§9.5 的变更归档（含 `git mv`）与三仓提交／推送——"本轮不动 git"仍生效，三仓工作区目前全部未提交。验证口径（两轮契约改动之后复跑）：后端全量 `mvn -o test` **542 条全绿、BUILD SUCCESS**；`npx openspec validate add-user-authentication --strict` 通过；`sha256sum contracts/auth.openapi.yaml` 与 `AuthOpenApiContractTest.LOCKED_SHA256` 一致（`202342fd…`）。本文件的规范效力不变——它是派生视图，改的是契约、实现、测试与 backlog。
