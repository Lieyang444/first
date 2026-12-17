# add-log-file-output

状态：propose（待人工批准；批准前不写产品代码）

## Why

项目当前运行期没有应用级日志文件输出。后端 Spring Boot 4.2 默认经 `spring-boot-starter-logging` 装配 Logback，但 `backend/src/main/resources/application.yml`（全 48 行）与 `application-dev.yml` **都没有 `logging:` 段**，Glob 也确认全仓无 `logback*.xml` / `log4j*.xml`。结果是所有日志只走 Console Appender（stdout）：`.run/backend.log` 里那行 `2026-12-16T01:00:09.894Z INFO ... Starting Application` 是 `scripts/devrun-common.sh` 把进程 stdout 重定向到文件，不是应用自己的 FileAppender——进程一旦不归 dev-up 管（部署、容器、直接 `java -jar`），这层"日志"就没了。

与此同时，代码里已经有一批值得留存的结构化日志，却因为没有落盘而只能现场看：启动由 Spring Boot 自打；错误与异常有 `LogAlertPort`（`homepage_aggregation_failed`）、`AggregationService`（`homepage aggregation run aborted`）、`SessionLookup`（`auth_session_cache_error`）、`RegistrationCleanupTask`（`auth_registration_cleanup aborted`）的 `log.error`/`log.warn`；重要操作有 `LoggingEmailSender`（`auth_email_sent`）、`RegistrationCleanupTask`（`auth_registration_cleanup expired`）的 `log.info`。这些打点存在，但进程结束后无处可查、无法离线排障。

前端 `frontend/` 是浏览器侧 `console.*`（`spots-ranking.tsx`、`feature-nav.ts`、`content/top-spots.ts`），浏览器沙箱**不能写本地文件**；两个 Route Handler（`hello/route.js`、`home/top-spots/route.ts`）是薄 BFF 且刻意不打日志（ADR-0004 逐字节透传）。因此"日志文件输出"的能力边界天然落在后端服务端，前端不在此变更范围（见 Out of Scope）。

## What Changes

- 后端新增 capability `file-logging`：把 Spring Boot 的运行日志从"仅控制台"改为"控制台 + 文件"双输出，落盘由应用自身配置驱动，不依赖任何外部重定向脚本。
- 日志配置集中在 `application.yml` 的 `logging:` 段（**单一出处，不另建 `logback-spring.xml`**）：`logging.file.name` 指定路径、`logging.level.root` 指定默认级别、`logging.pattern.file` 固化格式、`logging.logback.rollingpolicy.*` 定义滚动（按大小 + 历史天数）。Spring Boot 原生把这些属性映射到 Logback 的 RollingFileAppender，零新增配置文件；这样在途两条变更要改的 pattern 仍只有一处，不会产生 XML 与 yml 两份配置漂移。
- 日志级别、文件路径、滚动策略与格式全部通过配置项设置，遵循 Spring Boot 原生 `logging.*` 命名空间：级别用 `logging.level.root`（及按需的包级 `logging.level.<logger>`），文件路径用 `logging.file.name`（或 `logging.file.path` + 默认文件名），格式用 `logging.pattern.file`。缺省值写入 `application.yml`，使本地零配置即可运行；默认值取相对工作目录的 `logs/application.log`（合理且不污染系统目录）。环境变量（如 `LOGGING_FILE_NAME`、`LOGGING_LEVEL_ROOT`）按 Spring Boot 宽松绑定覆盖，无需改代码。
- 文件日志格式含时间戳、级别、消息，并保留线程与 logger 名（Spring Boot 文件 pattern 默认六字段已含这些，本变更把它显式固化，不留隐式默认）。**与在途变更协同**：`add-error-request-id` 计划在 `application.yml` 的 pattern 增加 `%X{request_id}` 字段位、`add-user-authentication` 规划六字段 `[REDACTED]` 掩码——这两处当前都假设存在"既有六字段掩码逻辑"，但实测 `application.yml` 并无该配置（见调研）。本变更建立 pattern 单一出处时 SHALL 为这两条预留字段位与掩码钩子，且 SHALL NOT 在别处再建第二份 pattern 定义，避免两份日志配置漂移。
- 写入失败容错：日志 Appender 的初始化/写入异常 SHALL NOT 冒泡打断业务主流程——业务代码里的 `log.info/warn/error` 调用永不因落盘失败而抛出；文件不可写、目录不存在、磁盘满等情形下应用仍正常启动并服务请求，失败只以控制台的一行诊断呈现（若控制台亦不可用则静默降级）。这一条是本变更的核心验收点，须有失败注入测试。
- 覆盖的日志内容：启动（Spring Boot 自带 Starting/Started）、错误与异常（现有 `log.error`/`log.warn` 打点）、重要操作（现有 `log.info` 打点）。本变更**不新增**业务日志点——只是让既有打点真正落盘；新增打点属各自 capability 的事。

## Capabilities

### New Capabilities

- `file-logging`：应用运行日志可配置地落盘，且落盘故障与服务主流程隔离。这是跨域复用能力——任何子模块的日志都经同一处配置输出，未来新增能力不必各自造日志文件方案。

### Modified Capabilities

无。本变更不改任何既有 capability 的 delta；`file-logging` 是新增能力，其配置与其它在途变更的交叉点（pattern 字段位、掩码钩子）在 Impact 与 design 中登记为协同项，而非 MODIFIED 他域 spec（那会触 `harness/guardrails.md:10`）。

## Impact

- 后端改动：`backend/src/main/resources/application.yml` 新增 `logging:` 段（默认 level/file/pattern/rolling）。这是与 `add-error-request-id`（`%X{request_id}` 字段位）、`add-user-authentication`（六字段 `[REDACTED]` 掩码）**共享的单点配置**，改它时须同时满足三者的口径；本变更负责把单点建立起来并留好扩展位，不替那两条实现它们的字段值。
- 后端不新增配置文件；`logback-spring.xml` 刻意不建，理由见 What Changes。
- 依赖：零新增 Maven 依赖——Logback 已由 `spring-boot-starter-logging` 传递引入（SpringBoot 4.2 默认栈，测试侧 `AuthLogRedactionTest` 已直接 cast `ch.qos.logback.classic.Logger`，证明镜像里有 Logback）。触 `harness/guardrails.md:13` 的"安装新依赖不走 change"不成立。
- 测试：新增 Logback 配置与失败容错的测试。TDD 强制——先写失败测试（文件是否生成、级别是否生效、格式三要素、写失败不打断主流程），再写最小配置使其通过（AGENTS.md 硬性规则 3）。
- 前端：不受影响。浏览器 `console.*` 与两个薄 BFF 保持不变；前端不引任何日志依赖。
- backlog：`add-observability-baseline`（actuator + micrometer + 告警规则）是"日志 → 指标/告警"的升级，与本变更是增强关系而非重叠——本变更只做文件落盘这一层，不碰指标与告警链。

## Out of Scope

- 浏览器侧日志落盘：沙箱无文件写权限，技术上不可行。
- 前端 Route Handler 打日志：当前刻意不打（ADR-0004 薄 BFF 逐字节透传），新增打点属独立变更。
- `request_id` 字段值填充与六字段掩码值实现：分属 `add-error-request-id` 与 `add-user-authentication`；本变更只在 pattern 里预留位置，不实现其值。
- actuator/micrometer 指标与告警：归 `add-observability-baseline`。
- 日志集中采集/检索系统（ELK 一类）：本仓无此类基础设施，且需引入外部依赖，另行立项。
