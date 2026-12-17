# design — add-user-authentication

auth 域的实现形态与决策论证。行为承诺见 `specs/authentication/spec.md`；本文件回答"怎么实现、为什么这么选"，遵 `openspec/AGENTS.md` 规则 3（行为与实现分离）。

## 0. 既有约束对齐

| 既有约束 | 出处 | 本单元落法 |
| --- | --- | --- |
| 认证框架钉 Spring Security 7 | `TECH_SELECTION.md` B4 | 引 `spring-boot-starter-security`；`SecurityFilterChain` 承载用户态鉴权；不自写认证过滤器 |
| 「AI 生成的安全配置必须由有经验成员 review 后方可合入」 | 同上 | `SecurityConfig` 单列为 tasks.md 一项，勾选条件写明"人工 review 通过"，不接受 AI 自证 |
| 非 ORM，JdbcTemplate + 端口 | ADR-0002 / ADR-0007 | `UserAccountRepository` 等三端口，唯一实现为 JdbcTemplate 系 |
| 错误形状 `{error, detail}` | `RankingApiAdvice` / `TaskApiAdvice` 既有惯例 | 新增 `AuthApiAdvice`，`basePackages` 限定 `com.example.app.auth`，不改全局形状 |
| 常量时序比较防旁路 | `AdminAuthFilter.java:31`（`MessageDigest.isEqual`） | 令牌摘要比较沿用同一手法；密码比较交由口令哈希验证（现为 bcrypt，见 §5.1 偏离）匹配，天然定长比较 |
| 双向兼容 DDL（H2 `MODE=MySQL` 与 MySQL 8.0 均可执行） | `V1__homepage_aggregation.sql` 头注 | V2 迁移禁用生成列/函数索引/CHECK 之外的方言件，见 §4 D-4 |
| 契约唯一出处 + SHA-256 快照锁 | `contracts/home-ranking.openapi.yaml` | 新增 `contracts/auth.openapi.yaml`，接入同一锁机制 |
| 单实例假设 A8 | `homepage-data-aggregation` A8 | 限流与会话缓存进程内自建，不引 Redis/Bucket4j；多实例化归 backlog `add-rank-perf-and-multi-instance-cache` |
| 管理端点沿用 `X-Admin-Token` | D-6 | `/api/admin/users/**` 由既有 `AdminAuthFilter` 覆盖（路径前缀已是 `/api/admin/**`），不新增管理鉴权链 |

## 1. 模块范围与包结构

**范围内**：邮箱+密码认证全生命周期、邮箱验证、账户锁定与解冻、软删除、会话签发/轮转/吊销、密码修改与重置、面向终端用户的响应安全边界。

**范围外**：见 `proposal.md` Out of Scope（第三方登录、MFA、RBAC、后台 UI、邮件投递实现、GDPR 导出、人机验证、泄漏库比对）。

```text
backend/src/main/java/com/example/app/auth/
├── AuthController.java              # 11 个用户端点，出参一律 AuthDtos.*，禁止返回实体
├── AuthAdminController.java         # /api/admin/users/** 3 端点（受既有 AdminAuthFilter 保护）
├── AuthDtos.java                    # record 白名单 DTO：UserPublic / TokenPair / ErrorBody
├── AuthenticationService.java       # 用例编排：注册/验证/登录/刷新/登出/改密/找回/删除
├── UserStateMachine.java            # 纯函数：(当前态, 事件) → 目标态；表外迁移抛错
├── UserStatus.java                  # 封闭四值枚举，wire() 是契约 enum 与库内取值的单源
├── AuthEvent.java                   # 触发事件枚举，名称即 auth_audit.event 落库值
├── UserState.java                   # record：状态 + 失败计数 + locked_until（状态机的输入/输出）
├── TransitionContext.java           # record：now + 锁定期 + 阈值（可注入时钟，不读墙钟）
├── Transition.java                  # record：目标态 + statusChanged/countersChanged（幂等与审计的判据）
├── IllegalStateTransition.java      # 表外迁移信号（缺陷 → 500，不得降级为 4xx）
├── UserAccount.java                 # record：user_account 行，state()/emailVerified() 由它给出
├── UserSession.java                 # record：user_session 行，摘要定长 64 在构造器把关
├── AuthVerification.java            # record：一次性凭证行，usableAt(now, maxAttempts) 判可用
├── UserAccountRepository.java       # 端口
├── UserSessionRepository.java       # 端口
├── AuthVerificationRepository.java  # 端口
├── JdbcUserAccountRepository.java   # 唯一实现（ADR-0007）
├── JdbcUserSessionRepository.java
├── JdbcAuthVerificationRepository.java
├── AuthAuditRecorder.java           # 审计落行的唯一闸：只有 statusChanged 才写（非端口，无第二实现）
├── AuditRow.java                    # record：auth_audit 读模型，字段即落库拼写
├── AuthPersistenceConfig.java       # 三端口 + 审计的 @Bean 装配宿主（惯例同 RankingConfig）
├── PasswordHasher.java              # bcrypt + DelegatingPasswordEncoder（§5.1 实现偏离）
├── PasswordPolicy.java              # 长度 12..72 + 内置弱密码黑名单
├── EmailPolicy.java                 # 形状校验 + 归一化（小写、丢弃 +tag），唯一键落归一值
├── CodeHasher.java                  # HMAC-SHA-256 摘要，purpose 参与输入（跨用途不可互换）
├── CodePurpose.java                 # email_verify|password_reset，wire()/fromWire 单源
├── TokenIssuer.java                 # SecureRandom 签发 + HMAC 摘要，access/refresh 域分离
├── AuthSessionCache.java            # 端口：access 摘要 → 会话行
├── TtlAuthSessionCache.java         # 进程内 TTL 实现（惯例同 RankingCache）
├── SessionLookup.java               # 会话读路径 + 缓存旁路 + 吊销逐出（装配宿主在 §7）
├── LoginRateLimiter.java            # 端口：Dimension × key → Decision
├── InMemoryLoginRateLimiter.java    # 进程内滑动窗口 + LRU 键上限（单实例假设 A8）
├── EmailSenderPort.java             # 端口：send(purpose, recipient, code)，在业务事务内调用
├── LoggingEmailSender.java          # 唯一实现：INFO 掩码收件人、不含验证码；码仅 DEBUG
├── AuthIssue.java                   # enum：§2.4 状态码/文案/retry-after 的单源
├── AuthFailedException.java         # issue + detail + retryAfterSeconds，由 AuthApiAdvice 映射
├── AuthSecurityConfig.java          # Spring Security 7 SecurityFilterChain【需人工 review】
├── AuthApiAdvice.java               # basePackages 限定的错误映射，形状 {error, detail}
├── AuthProperties.java              # @ConfigurationProperties("auth")
└── RegistrationCleanupTask.java     # @Scheduled 未验证账户超期清理（惯例同 RankingScheduler）
```

前端零改动：本单元不交付任何页面，`/login` 等归后续消费单元。

## 2. 接口定义

Base path `/api/auth`；管理面 `/api/admin/users`。全部 `application/json; charset=utf-8`（除 204）。时间字段一律 ISO8601 UTC。

### 2.1 端点总表

| # | 方法 路径 | 用途 | 需会话 | 成功码 | 可能状态码 |
| --- | --- | --- | --- | --- | --- |
| 1 | `POST /api/auth/register` | 注册，落 `email_unverified` | 否 | 201 | 401 409 422 429 |
| 2 | `POST /api/auth/verify-email` | 消费验证令牌 → `active` | 否 | 204 | 401 422 429 |
| 3 | `POST /api/auth/verify-email/resend` | 重发验证邮件（幂等） | 否 | 202 | 429（其余一律 202，不泄露状态） |
| 4 | `POST /api/auth/login` | 凭据换会话 | 否 | 200 | 401 403 422 423 429 |
| 5 | `POST /api/auth/refresh` | 轮转令牌对 | refresh 令牌 | 200 | 401 403 423 429 |
| 6 | `POST /api/auth/logout` | 吊销 refresh（幂等） | refresh 令牌 | 204 | 204 恒定（含令牌无效，见 D-5） |
| 7 | `GET /api/auth/me` | 当前主体公开字段 | access 令牌 | 200 | 401 403 423 |
| 8 | `POST /api/auth/password/change` | 已登录改密（重签发会话） | access 令牌 | 200 | 401 403 422 423 |
| 9 | `POST /api/auth/password/reset-request` | 发起找回密码（恒定 202） | 否 | 202 | 422 429 |
| 10 | `POST /api/auth/password/reset-confirm` | 消费重置码 → 置密并激活 | 否 | 204 | 401 422 423 429 |
| 11 | `POST /api/auth/delete` | 自助软删 | access 令牌 | 204 | 401 423 |
| A1 | `POST /api/admin/users/{id}/lock` | 管理员锁定 | Admin-Token | 204 | 401 404 409 |
| A2 | `POST /api/admin/users/{id}/unlock` | 管理员解锁 | Admin-Token | 204 | 401 404 409 |
| A3 | `GET /api/admin/users/{id}` | 读公开字段 | Admin-Token | 200 | 401 404 |
| A4 | `DELETE /api/admin/users/{id}` | 管理员软删（幂等） | Admin-Token | 204 | 401 404 |

表外端点（如 `/api/auth/forgot-password` 别名、`/api/auth/register/confirm`）SHALL NOT 存在，避免同一意图双入口漂移（对齐"链接单源"惯例）。

### 2.2 请求体定义

| 端点 | 请求字段（全部必填除注明） |
| --- | --- |
| register | `email`（≤254，RFC 5322 宽松式 + 归一化小写去 plus）、`password`（12..72 字节） |
| verify-email | `code`（64 hex，验证令牌值） |
| verify-email/resend | `email` |
| login | `email`、`password` |
| refresh | `refresh_token` |
| logout | `refresh_token`（可缺省；缺省即无操作，仍 204） |
| password/change | `current_password`、`new_password`（12..72） |
| password/reset-request | `email` |
| password/reset-confirm | `code`（64 hex）、`new_password`（12..72） |
| delete | 无体 |
| admin lock | `reason`（可选，≤200，仅入审计，不回显） |

### 2.3 响应字段白名单

`UserPublic` 是 auth 域**唯一**的用户出参形态，`AuthDtos.UserPublic` record 逐字段固定，`additionalProperties: false`：

```text
id            integer   主体 id（新签发的新主体与旧行不同）
email         string    注册时提交的原始邮箱（未归一化，用户可读）
status        enum      email_unverified | active | locked | deleted
created_at    string    ISO8601 UTC
```

仅此四字段。`email_verified_at`、`failed_login_count`、`locked_until`、`deleted_at` 全部**不进响应**（前者对客户端无行动价值，后三者是攻击者最有用的内部信号）。锁定剩余时间只经 `Retry-After` 头表达。

`TokenPair`（仅 login/refresh/password-change 的 2xx）：

```text
access_token   string   不透明令牌（§5.1）
refresh_token  string   新签发的一次性轮转令牌
token_type     string   恒 "Bearer"
expires_in     integer  access 有效期秒数（默认 900）
user           object   UserPublic
```

`Error`（全部非 2xx）：`{ "error": string, "detail": string }`，键集合恰为 2。

### 2.4 状态码 × 错误码矩阵

| 情形 | 码 | `error` | 附带头 |
| --- | --- | --- | --- |
| 字段缺失/类型错/JSON 不可解析 | 422 | `INVALID_PAYLOAD` | — |
| 密码不合策略 | 422 | `WEAK_PASSWORD` | — |
| 邮箱已被未删除主体占用 | 409 | `EMAIL_TAKEN` | — |
| 凭据不符 / 主体不存在 / 主体已删除 | 401 | `INVALID_CREDENTIALS` | — |
| 验证码或重置码错误、过期、已消费（三例同形） | 401 | `VERIFICATION_CODE_INVALID` | — |
| 令牌缺失/过期/已吊销/签名不符 | 401 | `TOKEN_INVALID` | — |
| 凭据正确但 `email_unverified` | 403 | `EMAIL_UNVERIFIED` | — |
| 凭据正确但 `locked` | 423 | `ACCOUNT_LOCKED` | `Retry-After: <剩余秒>` |
| 频控触发 | 429 | `RATE_LIMITED` | `Retry-After: <窗口秒>` |
| 管理端点目标主体不存在 | 404 | （既有形状，码 `USER_NOT_FOUND`） | — |
| 管理端点对 `deleted` 主体 lock/unlock | 409 | `INVALID_CREDENTIALS` 不适用 → 用 `USER_NOT_FOUND`（404 语义更准，实现取 404） | — |

四态映射的落点：`login`/`refresh`/`password/change`/`delete`/`password/reset-confirm` 五个"需辨认主体"的端点上，`active`→各自成功码、`locked`→423、`email_unverified`→403、`deleted`→401，`GET /api/auth/me` 同理。实现侧由 `AuthenticationService.refusedByStatus(...)` 单源承担（同 `AuthIssue` 是 enum 的理由：映射写第二处，两处迟早漂移）。

**落地裁决（§6.3 refresh）**

1. **未携带 `refresh_token` 走 401 `TOKEN_INVALID`，不走 422**。§2.1 第 5 行给 refresh 登记的可能状态码是 `401 403 423 429`，其中没有 422；"没带令牌"与"带了但不可用"对调用方是同一个事实（这次请求没有可用会话），给 422 等于为同一事实造第四种可分辨形状。同理适用于 `delete`（其状态码集合是 `401 423`）与 `me`（`401 403 423`）。
2. **`deleted` 在 refresh 上是 `INVALID_CREDENTIALS` 而非 `TOKEN_INVALID`**：§2.4 把"主体已删除"与"凭据不符"写在同一行，而 refresh 在同一张四态映射的落点清单里——令牌本身没坏，坏的是它背后的主体。
3. **`case DELETED` 一格的唯一守卫在 refresh**。`softDelete` 墓碑化 `email_normalized`，使已删除主体在 login 的按邮箱查询上根本查不到（"与未知邮箱同形"正是靠墓碑成立），故 login 里那一格结构上不可达、测试也无法达；真正可达处是所有"按 id 读主体"的路径（refresh/me/delete）。实测：把 `refusedByStatus` 的 `case DELETED` 改成 `TOKEN_INVALID`，`AuthenticationServiceLoginTest` 13 条全绿、只有 `AuthenticationServiceRefreshTest` 红。

### 2.5 示例响应结构

以下全部令牌与邮箱值均为文档占位示例（非真实凭据，无需轮换）；wire 形状以 `contracts/auth.openapi.yaml` 为准，示例若与契约冲突以契约为准。

**login 200（`active`）**

```json
{
  "access_token": "b7f3c91e4a5d8062f1c0e9d7a3b5c8f26e1d4a7c9b0f3e5d8a1c4b7e0d3f6a9c",
  "refresh_token": "0d9f2a7c5e1b8340af6c3d9e7b2a5f8c1e4d7a0b3c6f9e2d5a8b1c4e7f0d3a6b9c2e5f8a1d4b7c0",
  "token_type": "Bearer",
  "expires_in": 900,
  "user": {
    "id": 42,
    "email": "Traveler@Example.com",
    "status": "active",
    "created_at": "2026-12-14T03:21:07.412Z"
  }
}
```

**login 423（`locked`，凭据正确）** — 头：`Retry-After: 512`

```json
{ "error": "ACCOUNT_LOCKED", "detail": "账户已临时锁定，请于 512 秒后重试。" }
```

**login 403（`email_unverified`，凭据正确）**

```json
{ "error": "EMAIL_UNVERIFIED", "detail": "邮箱尚未验证，请查收验证邮件并完成验证。" }
```

**login 401（`deleted` 或邮箱不存在或密码错——三者逐字节同一响应）**

```json
{ "error": "INVALID_CREDENTIALS", "detail": "邮箱或密码不正确。" }
```

**register 201**（无令牌、无验证码）

```json
{
  "id": 43,
  "email": "Traveler@Example.com",
  "status": "email_unverified",
  "created_at": "2026-12-14T03:25:44.108Z"
}
```

**register 422（弱密码，不回显提交值）**

```json
{ "error": "WEAK_PASSWORD", "detail": "密码长度须为 12 至 72 字节。" }
```

**verify-email 204** — 空响应体，无 `Set-Cookie`。

**reset-request 202（对存在与不存在的邮箱完全一致）**

```json
{ "detail": "若该邮箱已注册，重置说明已发送。" }
```

**me 200** = `UserPublic` 原样。**logout/delete 204** 空体。**refresh 200** = `TokenPair`（`refresh_token` 必为新值，不回显提交值）。

## 3. 状态转换规则

`UserStateMachine.transition(当前态, 事件)` 为纯函数，表外组合抛 `IllegalStateTransition`（→ 500 不应发生，出现即为缺陷；管理面对非法目标返回 404/204 见 §2.4）。

| 当前态 | 触发事件 | 目标态 | 副作用（同事务） | 该事件对外可见响应 |
| --- | --- | --- | --- | --- |
| （无主体） | `REGISTER_SUBMIT` 且字段校验通过 | `email_unverified` | 插行；生成验证码摘要；投递验证邮件；审计 | 201 |
| （无主体） | 字段不合规 | （无） | 无写入（校验先于写入，无半成品行） | 422 |
| （无主体） | 邮箱被非 `deleted` 主体占用 | （无） | 无写入 | 409 |
| `email_unverified` | `EMAIL_CODE_VALID` | `active` | 标记码已消费；`email_verified_at`；失败计数置 0；审计 | 204 |
| `email_unverified` | `EMAIL_CODE_INVALID/EXPIRED/CONSUMED` | `email_unverified`（不变） | 验证尝试计数 +1（同码错误累计达 5 次作废该码） | 401（三例同形） |
| `email_unverified` | `LOGIN_SUCCESS`（凭据正确） | 不变 | 不计数、不签发 | 403 |
| `email_unverified` | `LOGIN_FAILURE`（凭据错） | 不变 | 零写入——锁定机制只适用于 `active`（规格 Requirement「锁定由连续认证失败阈值驱动」） | 401 |
| `email_unverified` | `RESET_CONFIRMED` | `active` | 置密；`email_verified_at`；计数置 0；吊销全部会话；审计 | 204（裁决①，见下表后注） |
| `email_unverified` | `SELF_DELETE` / `ADMIN_DELETE` | `deleted` | 置 `deleted_at`；墓碑化 `email_normalized`；吊销全部会话 | 204 |
| `email_unverified` | `REGISTRATION_TTL_EXPIRED`（清理任务） | `deleted` | 同上；批量逐行审计 | —（内部） |
| `active` | `LOGIN_FAILURE` 且计数 < 阈值-1 | `active` | 计数 +1；`last_failed_login_at` | 401 |
| `active` | `LOGIN_FAILURE` 且计数达阈值（默认 5） | `locked` | 计数 +1；`locked_until = now + lockout`；审计 | 401（触发的那一次仍 401，见规格 Scenario） |
| `active` | `ADMIN_LOCK` | `locked` | `locked_until = now + lockout`；审计含操作者与 reason | 204 |
| `active` | `LOGIN_SUCCESS` | `active` | 计数置 0；签发会话（access+refresh） | 200 |
| `active` | `PASSWORD_CHANGED` | `active` | 更新 `password_hash`；吊销全部旧会话；签发新会话 | 200 |
| `active` | `RESET_CONFIRMED` | `active` | 更新 `password_hash`；计数置 0；解锁；吊销全部旧会话 | 204 |
| `active` | `SELF_DELETE` / `ADMIN_DELETE` | `deleted` | 置 `deleted_at`；墓碑化；吊销全部会话 | 204 |
| `locked` | `LOCKOUT_ELAPSED`（访问时惰性判定，无调度器） | `active` | 计数置 0；`locked_until` 置 NULL；审计 | 本次请求按 `active` 路径处理 |
| `locked` | `ADMIN_UNLOCK` | `active` | 同上 | 204 |
| `locked` | `RESET_CONFIRMED` | `active` | 置密 + 解锁 + 计数置 0 + 吊销全部旧会话 | 204 |
| `locked` | `LOGIN_SUCCESS`（凭据正确） | `locked`（不变） | 不计数、不延长 `locked_until`（防延长攻击者自锁） | 423 + `Retry-After` |
| `locked` | `LOGIN_FAILURE`（凭据错） | `locked`（不变） | 同上：零写入 | 401 `INVALID_CREDENTIALS`（规格「凭据错误优先于状态判定」优先于本表旧行的"一律 423"） |
| `locked` | `SELF_DELETE` | `deleted` | 同 `active` 删除 | 204 |
| `deleted` | **任何事件** | `deleted`（终态，无离开迁移） | 无副作用 | 401 `INVALID_CREDENTIALS`（与未知邮箱同形） |

三条横切规则：① 判定发生在请求开始时的状态快照上，同请求内不因副作用重判；② 状态变更与其副作用必须在同一事务；③ 锁定解冻采用**惰性判定**（读时比较 `locked_until` 与 now），不引入调度器——避免"定时器未跑导致状态与实际不符"这一类漂移，也让解冻不依赖进程存活。

**规则②的必要推论：拒绝路径的写入必须提交。** 本表有几行是"先写入、再拒绝"——`active + LOGIN_FAILURE` 要先落 `failed_login_count`（达阈值那一次还要落 `locked_until` 与审计行），`email_unverified + EMAIL_CODE_INVALID` 要先落 `auth_verification.attempts`。而 §2.4 的对外结果是一个 HTTP 错误码，`AuthenticationService` 用 `AuthFailedException`（`RuntimeException`）作失败信道，Spring 的默认回滚规则会连带把这次计数一起抹掉：**对外照样回 401（看起来完全正常），库里却一笔没记**，于是"连续失败达阈值即锁"这道防线永不触发、限流与锁定也就永远区分不出来。因此编排层的每个方法都是 `@Transactional(noRollbackFor = AuthFailedException.class)`——语义是"认证被拒是这次请求的正常结果，不是一次失败的工作单元"。基础设施异常（发信失败、库错）不在排除之列，照常整体回滚。代价是一道靠纪律维持的不变式：**抛出点之前的写入必须是这次拒绝的全部预期效果**，故判定顺序（先频控 → 再格式 → 再主体 → 最后码）必须让每个拒绝分支要么没写过、要么写完了。已由 `AuthenticationServiceVerifyEmailTest.anExpiredCodeIsStillCountedAgainstItsCode_butStaysUnusableAndUnconsumed` 钉住（去掉 `noRollbackFor` 恰此一条红）。

**顺带一条关于 `auth_verification.attempts` 的事实**：该端点只提交码值、查找只按摘要，所以"值错了"在结构上**永远不会命中任何行**——这个计数器只能被"命中但已过期/已废"的码推高，猜码流量推不动它（`aWrongCodeNeverResolvesToARow_soThereIsNothingToCount_andNothingToLeak`）。§5.2 的"同码错满 5 次作废"因此不是抗爆破的那道墙（抗爆破靠的是摘要不可逆 + 本端点自身的 IP 频控），它的作用是让一枚已经泄露、正在被慢慢试的码提前退役。

**本表与规格/契约的三处对齐**（实现取此口径，`UserStateMachine` 类注有同一份记录；措辞冲突时按 §2.5「与契约冲突以契约为准」裁决）：

1. **`locked` 上的登录事件按凭据结果分叉**。规格 Scenario「凭据错误优先于状态判定」要求 `locked` 账户提交**错误**密码返回 401 且无 `Retry-After`，与本表旧行"无论凭据对错一律 423"矛盾。取规格：登录先验凭据，故本表把该行拆为 `LOGIN_SUCCESS`（423）与 `LOGIN_FAILURE`（401）两支，两支在 `locked` 下都零写入——旧行"不延长 deadline、不增计数"的防自锁意图完整保留。
2. **`email_unverified + RESET_CONFIRMED → active`**。§2.4 称四态映射覆盖 reset-confirm，但 §2.1 端点表与 `contracts/auth.openapi.yaml` 都未给该端点声明 403，故不新增 403；语义上也自洽：**有效**重置码即邮箱控制权证明，与 `EMAIL_CODE_VALID` 的信任来源相同，因此置密即激活。攻击者无有效码时只能拿到 401，构不成存在性 oracle。
3. **`locked + RESET_CONFIRMED → active`（204）优先于本端点声明的 423**。重置是锁定账户的恢复路径（锁定几乎总因忘记密码触发），若回 423 则用户须再等一个锁定期才能自救。契约中的 423 保留为"已声明、本实现不产生"，客户端仍须能处理它。

## 4. 数据形态

`V2__user_authentication.sql`，遵 V1 头注的双向兼容纪律（`BOOLEAN` 代 `TINYINT(1)`、独立 `CREATE INDEX`、省略 `ENGINE/CHARSET`、`DATETIME(3)` + `CURRENT_TIMESTAMP(3)`）。

```sql
-- add-user-authentication（design D-1/D-4）：用户主体 + 会话 + 一次性凭证 + 审计四表。
-- 双向兼容点：不用生成列/函数索引/CHECK 表达式方言（见 D-4 探针裁决）；status 取值校验放应用层
-- 与触发式审计双保险，DDL 层不加 CHECK（H2 与 MySQL 对 CHECK 报错文本不一致，且 V1 已确立不加先例）。

CREATE TABLE user_account (
  id                 BIGINT AUTO_INCREMENT PRIMARY KEY,
  email              VARCHAR(254) NOT NULL,          -- 原始提交值，用户可读，出响应
  email_normalized   VARCHAR(254) NOT NULL,          -- 归一化值，唯一性依据；删除时墓碑化
  password_hash      VARCHAR(255) NOT NULL,          -- 口令哈希编码串（内嵌 salt，见 D-2；现为 bcrypt，§5.1 偏离）
  status             VARCHAR(20)  NOT NULL,          -- email_unverified|active|locked|deleted
  failed_login_count INT          NOT NULL DEFAULT 0,
  last_failed_login_at DATETIME(3),
  locked_until       DATETIME(3),
  email_verified_at  DATETIME(3),
  created_at         DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at         DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  deleted_at         DATETIME(3)
);

CREATE UNIQUE INDEX uk_user_account_email ON user_account (email_normalized);
CREATE INDEX idx_user_account_status ON user_account (status, locked_until);

CREATE TABLE user_session (
  id                  BIGINT AUTO_INCREMENT PRIMARY KEY,
  user_id             BIGINT       NOT NULL,
  access_token_hash   CHAR(64)     NOT NULL,          -- HMAC-SHA-256 hex，非令牌明文（D-3）
  refresh_token_hash  CHAR(64)     NOT NULL,
  access_expires_at   DATETIME(3)  NOT NULL,
  refresh_expires_at  DATETIME(3)  NOT NULL,
  rotated_from_id     BIGINT,                         -- 轮转链，用于重放检测
  created_at          DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  revoked_at          DATETIME(3)
);

CREATE INDEX idx_user_session_access  ON user_session (access_token_hash);
CREATE INDEX idx_user_session_refresh ON user_session (refresh_token_hash);
CREATE INDEX idx_user_session_user    ON user_session (user_id, revoked_at);

CREATE TABLE auth_verification (
  id          BIGINT AUTO_INCREMENT PRIMARY KEY,
  user_id     BIGINT      NOT NULL,
  purpose     VARCHAR(20) NOT NULL,                  -- email_verify|password_reset
  code_hash   CHAR(64)    NOT NULL,                  -- 只存 HMAC 摘要，明文永不落库
  expires_at  DATETIME(3) NOT NULL,
  consumed_at DATETIME(3),
  attempts    INT         NOT NULL DEFAULT 0,        -- 同码错误尝试数，达 5 作废
  created_at  DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
);

CREATE INDEX idx_auth_verification_lookup ON auth_verification (user_id, purpose, consumed_at);

CREATE TABLE auth_audit (
  id          BIGINT AUTO_INCREMENT PRIMARY KEY,
  user_id     BIGINT,
  event       VARCHAR(40) NOT NULL,                  -- 与 §3 触发事件同名
  from_status VARCHAR(20),
  to_status   VARCHAR(20),
  actor       VARCHAR(40)  NOT NULL,                 -- 'self'|'system'|'admin'
  actor_note  VARCHAR(200),                          -- 管理员 reason，不回显
  occurred_at DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
);

CREATE INDEX idx_auth_audit_user ON auth_audit (user_id, occurred_at);
```

**D-4 邮箱唯一性与软删共存（关键裁决）**：`deleted` 行不得阻塞同邮箱重注册，同时须保留原行以供审计。

- 采纳方案：**墓碑化**。软删时 `email_normalized` 改写为 `'deleted#' || id || '#' || email_normalized`（原值追加而非覆盖，审计可读），`email` 列保持原值不动。唯一索引仍是单列 `email_normalized`，零方言风险，重注册自然不冲突。代价：无法用归一化邮箱直接索引查到已删行（改由 `email` 列或 `user_id` 查，管理面查询量可忽略）。
- 否决方案 A：`GENERATED ALWAYS AS (CASE WHEN status='deleted' THEN NULL ELSE email_normalized END) STORED` + 唯一索引。MySQL 8.0 与 H2 2.x 的生成列语法与 NULL 唯一语义存在差异，违 V1 双向兼容纪律，且需要新增探针实测。
- 否决方案 B：唯一索引含 `deleted_at` 列。MySQL 与 H2 中 `deleted_at IS NULL` 的多行不参与唯一约束，恰好把未删除行放行——**语义反向，不可用**。

会话与验证明文只存摘要：即便数据库整表泄露，攻击者也拿不到可用令牌；查询按摘要等值命中，无需解密路径。

**摘要等值比较的可移植性前提（§4.3 落地时记录，2026-12-14）**：`access_token_hash`/`refresh_token_hash`/`code_hash`
都是 `CHAR(64)`，MySQL 默认 collation 属 **PAD SPACE** 家族（`*_ci`）——63 个 `a` 与该列补齐后的 64 个 `a` 判等，
大小写之差也不成立；H2 则两种都判不等。因此**"递一个被截短/改大小写的摘要应当查不到"这条断言不可移植**，
测试里刻意不断言它，否则会得到一个"H2 绿、MySQL 红"的环境依赖断言（违 V1 双向兼容纪律）。防线因此放在
**摘要生成侧**：`CodeHasher` 产出的摘要恒为 64 位小写 hex（`CodeHasherTest` 以 `^[0-9a-f]{64}$` 钉死），
长度与字符集都固定，collation 差异没有可达路径；`UserSession` 构造器再拒一次非 64 长摘要，堵住手写常量的旁路。

## 5. 安全校验要求

### 5.1 密码哈希

`Argon2PasswordEncoder.defaultsForSpringSecurity_v5_8()`：Argon2id，`m=19MiB, t=2, p=1, saltLength=16`，输出形如 `$argon2id$v=19$m=19456,t=2,p=1$<b64salt>$<b64hash>`。**关键事实（D-2）**：该编码串**内嵌 salt**，因此 `password_hash` 一旦泄露即同时泄露 `salt`——二者在响应禁用清单中不是两个独立条目，而是一处泄露即双违例。这是把 `password_hash` 列为硬禁的直接理由，实现与评审不得以"只给了 hash 没给 salt"为由放宽。

密码长度上界 72 字节为 Argon2 入参规范化与 DoS 边界所设（与 bcrypt 惯例一致，避免实现间截断差异）。密码策略：长度 12..72，且 SHALL NOT 命中内置常见弱密码黑名单（最小 200 条，来自公开 top-passwords 前缀）；不做复杂度强制（长度 + 泄漏比对比复杂度更有效，泄漏库比对登记为债务）。哈希升级：编码串首段即算法标识，未来换参数经 `DelegatingPasswordEncoder` 平滑迁移，旧串继续可验。

**实现偏离（§3 落地时记录，2026-12-14）**：默认算法实际取 **bcrypt**（`$2A`，cost 由 `auth.password.bcrypt-strength` 配、生产缺省 12），编码串形如 `{bcrypt}$2a$12$<22 位 salt><31 位 hash>`，而非上文的 Argon2id。动因是硬依赖缺失而非算法偏好：`Argon2PasswordEncoder` 运行时引用 `org/bouncycastle/crypto/params/Argon2Parameters`（用 `strings` 在 `spring-security-crypto-7.2.0.jar` 常量池核实），本仓本地仓库无 bcprov jar 且无外网出口（`mvn dependency:get` 实测连本地代理 `127.0.0.1:33703` 均拒）。**上文的三条承诺一条不减**：

1. **D-2 完好**——bcrypt 串同样内嵌 salt，且 `V2__user_authentication.sql` 的 `user_account` 根本没有 salt 列，salt 除编码串外无处可放；"泄露 `password_hash` 即泄露 `salt`"与算法无关，禁用清单仍是一处泄露即双违例。
2. **升级位完好**——id 前缀使日后把 bcprov 加回来、把默认 id 改成 `argon2` 时，既有 `{bcrypt}` 串凭 id 继续可验，无须停机全量重哈希；届时的全部改动是在 `PasswordHasher` 里注册 `"argon2" -> Argon2PasswordEncoder.defaultsForSpringSecurity_v5_8()`。
3. **72 字节上界不变**——bcrypt 自身的入参边界也是 72 字节，口径无需换算。

代价与派生项：§5.3 的"无条件走完一次 Argon2 验证"相应为"一次 bcrypt 验证"，占位哈希机制不变；bcrypt cost 可配是**必需**而非便利——否则 §6.4 的 1000×2 次 P99 压测在 cost 12 下单次就要数百毫秒，套件时长不可接受，而该测试验的是"两条分支代价相同"这一机制，不是 KDF 的绝对代价。Argon2id 切换登记为债务，不改变本 change 的任何对外行为承诺。

### 5.2 一次性凭证

验证码/重置码：`SecureRandom` 32 字节 → 64 hex 字符（128-bit 安全强度），TTL 24h，单次消费，同一码错误尝试达 5 次即作废（防在线穷举）；重发即作废旧码。存储：`Hex(HMAC_SHA256(server_secret, purpose + ":" + code))`，比较走 `MessageDigest.isEqual`（对齐 `AdminAuthFilter` 既有防旁路手法）。`server_secret` 取配置 `auth.code.secret`，回退 env `AUTH_CODE_SECRET`，**两者皆缺位时应用启动失败**（fail-fast，而非运行时降级为明文比较——比 `AdminAuthFilter` 的"请求期 401"更严，因为无 secret 时整个认证都不可信）。

### 5.3 时序与枚举防护

登录流程 SHALL 无条件走完一次口令哈希验证（现为 bcrypt，见 §5.1 实现偏离）：邮箱不存在时对一个固定占位哈希执行同等价计算，再统一返回 401。响应体与头 SHALL 在三种 401 情形下逐字节一致。压测断言：1000 次"存在但密码错"与 1000 次"不存在"的 P99 耗时差 < 20ms。未认证面（`reset-request`/`resend`/`register` 的存在性侧面）SHALL 恒返回同一形状，异步投递在响应之后（`@Async` 或事件），使响应时间不随分支变化。

**占位哈希的守卫归属（§6.3 login 牙齿检查实测，2026-12-14）**：把 `AuthenticationService.login` 的占位哈希分支改成"邮箱不存在就直接抛 401"，`AuthenticationServiceLoginTest` 的 13 条**一条都不红**（实测 `Tests run: 13, Failures: 0, Errors: 0`）。原因是本节的两个承诺分属两层：三情形同形断的是**形状**（`(error, status, detail)` 三元组），去掉占位哈希后形状照旧一致；占位哈希改变的是**耗时**，而形状类断言天然看不见耗时。故上述 P99 压测（tasks 6.4 `LoginTimingUniformityTest`）是这条机制**唯一**的计划内守卫——它不可因"登录测试已全绿"而被略过，且须自带牙齿（临时移除占位哈希计算后该测试须红）。

**上述"P99 差 < 20ms"作为唯一判据不成立（§6.4 落地实测，2026-12-15）**：本仓测试装配把 bcrypt 强度取 4 以压住套件时长（§5.1），单次比对实测 1.342ms，于是删掉占位哈希这一整行只让未知侧 P99 从 1.654ms 降到 0.231ms——P99 差 1.416ms，**远小于 20ms，字面判据照样绿**（实测：全束 339 条仅 `LoginTimingUniformityTest` 红，且红的是下面这条补充判据，字面那条未触发）。低强度下 20ms 这道闸的量级尺度比被检缺陷大一个数量级，这是配置带来的必然结果，不是采样不足。因此该守卫的实现为**两条判据的合取**：① 原文的 P99 差 < 20ms，保留它对**生产尺度**的承诺（强度 12 的迭代量是强度 4 的 2^8=256 倍，外推单次约 0.3s，届时缺失就是数百毫秒的差）；② 新增的交错配对「中位数差 < 实测单次 bcrypt 的一半」，容差由用例内实测的分母导出而非写常数，故它在任何强度下都保持牙齿。本节对外承诺不变，变的是**验证手法**：单看绝对毫秒数目的时序守卫，在测试用低成本 KDF 下必须换成相对量。

### 5.4 频控

进程内滑动窗口（**实施偏离，§5.3 落地**：本段原写"令牌桶"。取滑窗不取桶，是因为本节的取值读起来就是"N 次/窗口"的硬上限，而令牌桶额外引入"积累余额 → 边界突发可一次放行多次"的语义，与 §5.4 想要的效果相反；且"被拒的尝试不消耗配额"这条只有滑窗表达得清楚）：`login` 按 `ip` 10 次/60s、按 `email` 5 次/300s；`register` 按 ip 3 次/3600s；`verify-email`/`password/reset-confirm` 按 ip 10 次/300s；`password/reset-request`/`resend` 按 email 1 次/60s。触发即 429 + `Retry-After` + `RATE_LIMITED`，SHALL NOT 进入凭据校验分支（先频控后认证，省掉被刷时的口令哈希开销），SHALL NOT 改动账户状态或失败计数。

**本表没有 refresh 桶（§6.3 落地注）**：§2.1 第 5 行为 `POST /api/auth/refresh` 列了 `429`，但本节七个桶里没有它，实现因此**不**给 refresh 设闸门，§2.1 的那个 `429` 在该端点不可达。取舍理由：refresh 令牌是 96 位 hex（384 bit），限流对"猜中一枚令牌"这件事的收益是零，而对"重放一枚已窃得的令牌"这件事限流也不解决问题（那本来就是轮转 + 状态重判在管的）；反过来若复用 `login_by_ip` 桶，一个握着某用户 refresh 令牌的攻击者只要高频调用 refresh，就能吃光该 IP 的**登录**配额，把限流变成一台针对合法用户的登出工具——这比它想防的问题更糟。故不新增桶、也不复用他桶；`LoginRateLimiterTest` 的七桶矩阵就是本节取值的全部。§2.1 的该格保留为"合法但不产生"的状态码集合元素，不另开测试（为不存在的闸门断言"它没触发"是恒真断言）。

### 5.5 日志脱敏

结构化日志 SHALL NOT 含密码/验证码/重置码/refresh 明文。落地：`AuthProperties` 声明掩码字段清单，Logback 侧对 `password|current_password|new_password|code|verification_code|password_reset_code|refresh_token|access_token` 的值替换为 `[REDACTED]`；测试断言为"四链路日志全文不含已知明文值"（值来自测试变量，非模式匹配，防漏网）。审计表 `actor_note` 存管理员 reason，属人工输入，SHALL NOT 出现在任何响应。

### 5.6 响应守卫三层（把"严禁"变成可断言）

1. **出参类型层**：架构测试扫描 `AuthController`/`AuthAdminController` 全部 public 方法，断言返回类型 ∈ `ResponseEntity<AuthDtos.*>` 且泛型实参在白名单 record 内；出现实体类型（`UserAccount*`）即失败。禁 `Map<String,Object>` 出参（会绕过一切形状约束）。
2. **契约层**：`contracts/auth.openapi.yaml` 全部响应 schema `additionalProperties: false` + SHA-256 快照锁，接既有 `OpenApiContractTest` 机制。
3. **运行时树断言**：测试工具类对每个响应 JSON 递归收集键名，与禁用清单（snake+camel 双拼写）求交，非空即失败；并配一条**违例注入用例**（故意加 `password_hash` 键）证明守卫非恒真。

三层各自的失效方向不同：1 防"新端点随手返回实体"，2 防"契约被悄悄放宽"，3 防"DTO 里混进派生 getter"（如 record 之外的 Jackson 反射发现）。

### 5.7 令牌形态与传输（D-3）

access/refresh 均为 `SecureRandom` 随机不透明串（access 32 字节、refresh 48 字节 hex），会话状态入库，`AuthSessionCache` 以 60s TTL 缓存 access 摘要→主体，减少每请求查库（惯例同 `RankingCache`）。**实施偏离（§5.2 落地）**：缓存值取整行 `UserSession` 而非主体 id。理由是把"存活判定只有一条路径"变成结构性质——若缓存只存主体 id，命中后仍须回库取 `expires_at` 才能判活，缓存只省了一次索引查找却留下两套"是否可用"的口径；缓存整行则命中后直接对该行调 `accessLiveAt(now)`，行在 TTL 内被吊销/轮转由 `revoke`/`rotate` 的显式逐出兜住。代价是缓存行内含 `revoked_at` 等永不外发的字段，但该缓存不出进程、不进日志，且 `AuthSessionCacheTest.aCacheHitOnAnAccessThatExpiredSinceThenIsStillRefused` 钉住"命中 ≠ 放行"。摘要域分隔：access 与 refresh 共用 `auth.code.secret`，以 `access_token:` / `refresh_token:` 前缀做 HMAC 域分离，替代"再起一把密钥"（新增一个必须部署的 secret 是运维负债，而域前缀是公开常量，不增加秘密）。**否决 JWT 自包含方案**：auth 的吊销要求高（改密、删除、锁定都需即时生效），JWT 需额外 deny-list，等于"既建会话表又发 JWT"，复杂度双份而收益仅在多实例水平扩展——那属 backlog 的 Redis 单元。**否决 Cookie 会话**：本仓前端与后端分离、无 cookie 基础设施，且 `TECH_SELECTION` B4 只说"前端只持有会话/令牌"；令牌走 `Authorization: Bearer` 头，SHALL NOT 出现 `Set-Cookie`。传输 SHALL 仅 HTTPS（部署层，dev 例外）。

## 6. 关键决策与备选

| # | 决策 | 备选与之否决理由 |
| --- | --- | --- |
| D-1 | 新建 capability `authentication` + 包 `com.example.app.auth` | 复用 `ranking` 包加 auth 类：违"一 capability 一包"，且把身份件与榜单件耦合进同一 `ApiAdvice` 作用域 |
| D-2 | `password_hash` 与 `salt` 视为同一泄露面（口令哈希编码串内嵌 salt，bcrypt 与 Argon2id 皆然） | 分开对待会让"只返回 hash"看起来合规，实际双泄露 |
| D-3 | 不透明令牌 + 会话表，非 JWT | 见 §5.7：即时吊销是硬需求，JWT 反而要两套机制 |
| D-4 | 软删墓碑化 `email_normalized` | 生成列（方言风险，违 V1 纪律）；含 `deleted_at` 的唯一索引（语义反向） |
| D-5 | `logout` 恒 204（含令牌无效） | 返回 401 会向"是否曾有效"提供信号；登出无成功可失去，幂等 204 更安全 |
| D-6 | 用户认证链与 `X-Admin-Token` 链并存、互不介入 | 把 admin token 塞进 Spring Security 会制造"两种主体一个链"的授权歧义；两链各自的测试也各自独立 |
| D-7 | 不改 `homepage-hero` 的「Community 只锁 href」口径 | 本单元不交付 `/community` 路由；提前改判会让 hero 规格出现无实现的条文 |
| D-8 | 解冻惰性判定，不建调度器 | 定时解冻会让"进程停机期间"状态与真实时间脱节，产生可预测的错误 423 窗口 |

## 7. 迁移与回滚

- **迁移**：`V2__user_authentication.sql`（V1 已占用）。四表全新增，无既有表列变更，无数据回填。生产 MySQL 8.0 由 Flyway 启动期执行；dev/test H2 `MODE=MySQL` 同一脚本，实现期须实测 `ON UPDATE CURRENT_TIMESTAMP(3)` 与 `DATETIME(3)` 在 H2 的可用性（V1 已列出该兼容性实测点，V2 沿用同一结论）。
- **配置新增**：`auth.code.secret`（缺位即启动失败）、`auth.session.access-ttl`（默认 900s）、`auth.session.refresh-ttl`（默认 30d）、`auth.session.cache-ttl`（默认 60s，§5.2 读缓存）、`auth.lockout.threshold`（5）、`auth.lockout.duration`（15m）、`auth.registration.ttl-days`（30）、`auth.code.ttl`（24h）与 `auth.code.max-attempts`（5，见 §5.2）、`auth.password.bcrypt-strength`（12，§5.1 偏离的产物）、`auth.rate-limit.{login-by-ip,login-by-email,register-by-ip,verify-email-by-ip,reset-confirm-by-ip,reset-request-by-email,resend-by-email}.{requests,window}`（七桶取值见 §5.4）。缺省值必须使**本地零配置可跑**，但 `auth.code.secret` 例外（fail-fast，见 §5.2）。以上均由 `AuthProperties`（tasks 3.5）绑定并校验：除 secret 外，`lockout.threshold`/`lockout.duration` 非正、`session.cache-ttl` 非正（关缓存应当换 `AuthSessionCache` 实现，而不是把 TTL 设成 0 让装配点在 §7 才炸）、bcrypt 强度越 4..31 亦启动失败；其生产装配宿主随本节 `AuthSecurityConfig` 一并接入（在那之前 fail-fast 不接管既有上下文）。
- **回滚**：revert 提交 + 删除 `V2` 文件（未上生产前无数据风险；若已上生产，四表均为旁路表，无外键被既有表引用，DROP 即净）。`SecurityFilterChain` 的回滚风险最高——`AuthSecurityConfig` 一旦配错会波及 `/api/home/**` 等既有公开端点，故 tasks.md 把"既有端点仍匿名可达"列为该配置的首要验证项，不接受仅测新端点即勾选。
