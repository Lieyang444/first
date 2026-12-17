# checkpoint — 注册落库端到端验证 — 2026-12-17 02:55（验证「注册成功 ⇒ user_account 新增对应记录」，并测出两条会静默改变结论的环境事实）

- 位置：本轮**未改任何仓内代码**，只新增本检查点；验证脚本在 `/tmp/register-409-test.sh`（一次性、仓外）。取证对象：`POST /api/auth/register` → `AuthenticationService.register`（`AuthenticationService.java:91-128`）→ `JdbcUserAccountRepository.insert`（`:60-85`）→ 表 `wanderchina.user_account`（DDL 见 `V2__user_authentication.sql:13-32`）。
- 结论：**通过**。两次成功注册各自新增一行且逐字段一致；三类被拒注册零新增；`uk_user_account_email` 在 DB 层也实测拦得住重复。
- 环境偏差（必须先记）：用户给的连接信息是 `root/123456 @ localhost:3306`，但 3306 实测 `ERROR 2003 (111)` **无实例在跑**，且按既有取证 3306 上是**不属于本项目的共享实例**（其 root 口令非 123456 且不可改）。本项目可写实例是 **3307**（`datadir=/tmp/wanderchina-datadir`），`.env` 的 URL 就指它。所以验证用的是**同一用户名与口令、端口 3307**。真实机器上删掉 `.env` 那行 URL 即回落缺省 3306，凭据不变。

## 1. 六个环节与判据（每条都实测过）

| 环节 | 判据（通过条件） | 实测 |
|---|---|---|
| ① 接口被接受 | `POST /api/auth/register` 返回 **201**（`AuthController.java:62-66` 的 `@ResponseStatus(CREATED)`），响应体含 `id`/`email`/`status`/`created_at` | 第 1 次 `201 {"id":2,...}`；第 2 次 `201 {"id":4,...}` |
| ② 确实新增一行 | 调用前后 `SELECT COUNT(*)` **恰好 +1**（本轮基线 0→1→2），且新行 `id` 等于响应 `id` | `id=2` 与 `id=4` 各自对应一次 201 |
| ③ 邮箱内容一致 | `email` = 提交原值（仅 trim）；`email_normalized` = `EmailPolicy.normalize`（trim + 小写 + 去 local 的 `+tag`） | 提交 `Register.Test+promo@Example.COM` → `email` 原样、`email_normalized=register.test@example.com` |
| ④ 口令未存明文且**确实等于注册口令** | `password_hash` 非明文、带算法前缀；并用「正确口令登录得 403 `EMAIL_UNVERIFIED`、错误口令登录得 401 `INVALID_CREDENTIALS`」反向锁死——因 `AuthenticationService.java:313` 先算 `credentialsMatch`，凭据过了才轮到状态判定，所以 403 与 401 的**分野**本身就是 hash 匹配的证据 | hash 前缀 `{bcrypt`、长度 68；正确口令 → `403 该邮箱尚未完成验证。`；错误口令 → `401 邮箱或密码不正确。` |
| ⑤ 初态与时间戳正确 | `status=email_unverified`（`UserAccount.newRegistration`）、`failed_login_count=0`、`email_verified_at IS NULL`、`created_at` 由 DDL 默认值产生且与响应 `created_at` 逐毫秒相等 | `created_at=2026-12-17 02:49:46.144` == 响应 `2026-12-17T02:49:46.144Z` |
| ⑥ 伴生写入同步 | `auth_verification` 多一行 `purpose=email_verify`（存 hash 不存明文，`consumed_at IS NULL`）、`auth_audit` 多一行 `event=REGISTER_SUBMIT` 且 `to_status=email_unverified` | 两表各 +1；`auth_audit` 为 `event=REGISTER_SUBMIT, from_status=NULL, to_status=email_unverified, actor=self` |

**负向对照（证明"新增"确由注册成功触发）**：弱口令 `Short1!2345` → `422 WEAK_PASSWORD 密码长度须为 12 至 72 字节。`；畸形邮箱 `not-an-email` → `422 INVALID_PAYLOAD 邮箱格式不正确。`；重复邮箱（大小写 + `+tag` 变体，归一化同值）→ `409 EMAIL_TAKEN 该邮箱已注册。`；三种情况 `user_account`/`auth_verification`/`auth_audit` **行数与既有行 id 全部不变**，后端日志零 ERROR。另在 DB 层直接手工插一条同 `email_normalized` → `ERROR 1062 ... for key 'user_account.uk_user_account_email'`，即唯一索引是并发窗口之外的第二道真防线（`AuthenticationService.java:111-121` 把 `DuplicateKeyException` 翻译成 409 而非 500）。

## 2. 两条会静默改变结论的环境事实（下轮必读）

**其一，注册频控是 `3 次 / IP / 3600 秒`，且频控在邮箱与口令策略之前计数。** 真值在 `AuthProperties.java:232` `registerByIp = new Bucket(3, Duration.ofSeconds(3600))`，落点在 `AuthenticationService.java:93`（`admit(REGISTER_BY_IP, ...)` 是方法第一句）。后果：**被策略拒掉的失败注册也消耗额度**，所以连发四次注册时第四次会拿到 `429 RATE_LIMITED 操作过于频繁，请稍后重试。` 而不是它本该返回的 409——我第一次批量测就撞上了，误以为"重复邮箱"这一支不工作。判据本身没错，是**测法**被频控挡住了。频控器是**进程内**的（`InMemoryLoginRateLimiter`），重启后端即清零，所以我用一次干净重启补测到了真实的 409。任何"注册没落库"的排查都必须先排除这一条。

**其二，同一个 `datadir` 起两个 mysqld 时，第二个不会报错退出，而是一遍遍重试文件锁。** 现象是错误日志里持续刷 `Unable to lock ./ibdata1 error: 11`（error 11 = EAGAIN），而端口探测看起来是"通的"——因为服务的是先起的那个实例。本轮脚本内那次 `mysqld &` 就撞上这个（更早由受管后台任务起的实例还在），实际取证走的是老实例，数据没有被双写风险（第二个从未拿到锁、未写任何页）。**启动前必须 `pgrep -x mysqld` 确认无残留**，别只看端口。单实例复核结果：重启后 InnoDB 错误计数 **0**、`ready for connections`，2 行用户 / 2 行验证码 / 2 行审计全部完好。

## 3. 收尾与遗留

测试数据**刻意保留**在 `wanderchina.user_account`（`id=2`、`id=4`）以便复查；要清回空基线执行 `DELETE FROM wanderchina.auth_audit WHERE user_id IN (2,4); DELETE FROM wanderchina.auth_verification WHERE user_id IN (2,4); DELETE FROM wanderchina.user_account WHERE id IN (2,4);`（注意 `AUTO_INCREMENT` 会留在 5，行号不会复用，这是正常现象不是脏数据）。实例已按既有口径**优雅关停**：`3307 CLOSED`、无 mysqld 残留。`make healthcheck` 见文末；`make verify` 本轮未重跑——本轮零 `src/`/`tests/`/`scripts/` 改动，同工作树的全量在 02:41 已 `MAKE_EXIT=0`（后端 676 / 前端 322，日志 `/tmp/verify-datasource-reverify.log`）。遗留项无新增。
