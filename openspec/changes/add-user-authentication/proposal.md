# add-user-authentication

状态：propose（待人工批准；批准前不写产品代码）

## Why

wanderchina 当前**没有任何用户身份能力**。explore 实测（2026-12-14）逐仓核对结果：

- 后端 `com.example.app` 下仅 `ai`/`ranking`/`task` 三包，零用户表、零登录端点、零会话机制；`Flyway` 只有 `V1__homepage_aggregation.sql`，`db/migration/` 内无任何用户相关表。
- 全仓唯一含 "auth" 的类是 `ranking/AdminAuthFilter.java`，它是 `/api/admin/**` 的 `X-Admin-Token` 共享密钥门禁（D-6），**不是用户认证**：无主体、无会话、无状态、不可复用于终端用户。
- 前端零登录页；`homepage-site-chrome` 顶栏的 Community 链接按 `homepage-hero` 规格刻意指向**未交付路由**，只锁 `href` 不断言状态码——即首页已在为"尚未存在的账号体系"占位。
- `TECH_SELECTION.md` B4 已钉死 **Spring Security 7**（与 Boot 4.x 同代线），并附两条硬约束：「前端只持有会话/令牌，不自行实现鉴权逻辑」「AI 生成的安全配置必须由有经验成员 review 后方可合入」。

因此本单元的真实形态是**身份层首建单元**，而非"给既有 auth 补文档"。它要同时落地四件先例：用户主体与状态机、凭据存储与校验、会话签发与吊销、以及本仓第一条**面向终端用户的响应安全边界**（此前所有接口的响应体里根本没有敏感字段，故从未建立过"什么不得出响应"的书面约束）。proposal 的职责是把每个由此产生的口径选择显式裁决，不假装"复用既有件"。

用户已给定两条不可协商的硬约束，本规格将其转为可验证条文：① 任何响应严禁包含 `password_hash`/`salt`/`verification_code` 类敏感字段；② `active`/`locked`/`deleted`/`email_unverified` 四态分别对应 200/423/401/403。

## What Changes

- **新增 capability `authentication`**（后端包 `com.example.app.auth`，对齐"一 capability 一包"惯例）：邮箱+密码认证全生命周期——注册、邮箱验证、登录、会话轮转与吊销、改密、找回密码、账户软删，共 15 个端点（11 个用户端点 + 4 个管理端点，定义见 design §2.1）。
- **用户状态机入库**：`user_account.status` 封闭四值 `email_unverified|active|locked|deleted`，状态到响应码的映射为封闭表（active→200、locked→423、deleted→401、email_unverified→403），流转只由规格列出的触发事件驱动（design §3 转换表）。
- **响应安全边界成为可断言的规格**：auth 域所有响应 SHALL 经白名单 DTO 出参；配套三层机械守卫——架构测试扫描 controller 返回类型、契约 `additionalProperties: false` + SHA-256 快照锁、响应 JSON 树递归断言敏感键名零命中（含 snake/camel 双拼写）。敏感字段"不出现"不再是评审口头承诺。
- **凭据存储形态收口**：密码 Argon2id（Spring Security 7 `Argon2PasswordEncoder`，参数见 design §5.1）、验证与重置令牌只存 HMAC-SHA-256 摘要、明文永不相加列也不出响应/日志。
- **枚举防护成为规格**：未认证面（注册、找回密码）对"未知邮箱"与"已删除账户"返回**逐字节同构**的 401 响应与同量级耗时（含对未知邮箱执行一次虚拟哈希），使 `deleted=401` 的映射本身不构成账户存在性泄露。
- **423 借用与 `Retry-After` 强制配对**：423 源于 RFC 4918（WebDAV）而非 RFC 9110 认证类状态码，Spring Security 默认不产该码，故需显式映射，并在契约与规格中强制同时携带 `Retry-After`，否则客户端无从知道何时可重试（design D-3）。
- **新增契约文件 `contracts/auth.openapi.yaml`**：沿用 `contracts/home-ranking.openapi.yaml` 既有模式（唯一 wire 出处 + `OpenApiContractTest` SHA-256 锁），含四态响应矩阵与错误码枚举。
- **依赖新增**：`spring-boot-starter-security`（Boot BOM 管理，即 B4 的 Spring Security 7）、`bcprov-jdk18on`（Argon2 原生实现，Spring Security 依赖它提供 `Argon2PasswordEncoder`）。不引入 Spring Session/Redis（单实例假设 A8 沿用，会话自建表 + `JdbcTemplate` 端口，遵 ADR-0007 非 ORM）。
- **不改动既有件**：`AdminAuthFilter` 与 `/api/admin/**` 的 `X-Admin-Token` 门禁保持原样，与用户认证是两条独立链（design D-6）；用户态鉴权由 Spring Security 过滤器链承担。

## Impact

- **受影响规格**：新增 `openspec/specs/authentication/spec.md`（归档时由本 delta 合入）；`openspec/specs/homepage-hero/spec.md` 中「Community 指向未交付路由，只锁 href 不断言状态码」的口径**保持不变**——本单元不交付 `/community` 路由，故不触发 MODIFIED（design D-7）。
- **代码区域**：`backend/src/main/java/com/example/app/auth/`（新建包）、`backend/src/main/resources/db/migration/V2__user_authentication.sql`（V1 已占用）、`backend/src/test/java/com/example/app/auth/`、`contracts/auth.openapi.yaml`、`context/architecture.md`（归档时 post-archive sync）。前端零改动。
- **依赖与前置**：无在途变更（`openspec/changes/` 当前为空，propose 合规）。与 backlog `add-observability-baseline`（登录失败/锁定打点升为指标）和 `add-ci-pipeline`（响应守卫接入 CI）存在**增强关系而非阻塞关系**：本单元先以测试内断言落地守卫，两者到位后接线。
- **风险与回滚**：
  - 风险 1 — Spring Security 7 配置面由 AI 生成，违 B4「必须 review」即合入。缓解：tasks.md 把安全配置单列为一项，验证方式写明"需人工 review 通过方可勾选"，不接受自证。
  - 风险 2 — 423 客户端兼容性。缓解：契约显式声明 + `Retry-After` 强制 + 文档登记该码为借用。
  - 风险 3 — 软删保留行导致同邮箱唯一键冲突。缓解：`deleted` 行释放唯一键占用（design §4 `deleted_at` 参与唯一索引的取舍与裁决）。
  - 回滚：本单元纯新增（新包、新迁移、新契约），无既有表列变更、无既有端点行为变更；回滚即 revert 提交并删除 `V2` 迁移（未上生产前无数据迁移风险）。

## Out of Scope

以下明确不做，防范围蔓延：

1. **第三方登录 / OAuth2 / SSO**（微信、Google）——独立单元，需 `spring-boot-starter-oauth2-client` 与主体映射策略。
2. **MFA / TOTP / 恢复码**——状态机与令牌表结构按可扩展预留（不建列，避免无使用者的空列），需要时以 MODIFIED + 增量迁移演进。
3. **角色与授权模型（RBAC/ABAC）**——本单元只做"你是谁 + 你能不能用"（认证与状态闸门），不做"你能不能碰这条资源"。`X-Admin-Token` 管理门禁维持现状。
4. **管理后台 UI**（封禁/解锁/查用户）——沿用 backlog `add-recommend-slot-admin-ui` 的"先 JSON API + token，后台后补"路线；本单元只交付 `/api/admin/users/**` 的状态变更端点（受既有 `X-Admin-Token` 保护）。
5. **邮箱投递实现**——`EmailSenderPort` 端口 + 结构化日志实现（沿用 `AlertPort` 惯例），真实 SMTP/服务商接线归后续基础设施单元。
6. **GDPR 数据导出与右传**、**多租户**、**图形验证码/人机验证**（限流与退避先顶住）、**设备与登录地理风控**。
7. **密码策略外部泄漏库比对**（HaveIBeenPwned k-anonymity）——登记为登记债务，本单元只做长度与黑名单最小策略。
