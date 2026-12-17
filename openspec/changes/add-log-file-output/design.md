# Design — add-log-file-output

## 1. 能力落点：后端而非前端

"日志文件输出"的边界由技术事实决定：前端是浏览器运行时，`console.*` 写进开发者工具、浏览器沙箱无本地文件写权限；两个 Next.js Route Handler 是薄 BFF，刻意不打日志（ADR-0004 逐字节透传）。因此能力只落后端 Spring Boot，落点在其内嵌 Logback（Spring Boot 4.2 经 `spring-boot-starter-logging` 默认装配；测试侧 `AuthLogRedactionTest` 已直接 cast `ch.qos.logback.classic.Logger`，证明 Logback 在依赖树内）。前端不在本变更范围。

## 2. 配置单一出处：application.yml，不建 logback-spring.xml（D-1）

| 维度 | 选定：`application.yml` 的 `logging.*` | 否决：新增 `logback-spring.xml` |
| --- | --- | --- |
| 出处数量 | 一处，与在途两条变更共改同一 pattern | XML 与 yml 两处，Logback XML 会覆盖 `logging.pattern.file`，造成"改了 yml 不生效"的静默漂移 |
| 依赖 | 零新增（Spring Boot 原生映射） | 零新增，但多一个配置文件要维护 |
| 在途协同 | `add-error-request-id` 要加 `%X{request_id}`、`add-user-authentication` 要加 `[REDACTED]` 掩码——都在 yml 的 pattern 上做 | 两条变更的 delta 原文点名 `application.yml`，引入 XML 与之冲突 |

Spring Boot 把 `logging.file.name`、`logging.level.root`、`logging.pattern.file`、`logging.logback.rollingpolicy.*` 原生映射到 Logback 的 `RollingFileAppender`，无需 XML。选它。

## 3. 默认口径

| 项 | 默认值 | 理由 |
| --- | --- | --- |
| `logging.file.name` | `logs/application.log` | 相对工作目录，非系统目录，本地零配置可跑；不写仓库根外的绝对路径 |
| `logging.level.root` | `INFO` | **安全约束**：`LoggingEmailSender` 的验证码明文只在 DEBUG 行（`LoggingEmailSender.java:17` 与 `add-user-authentication` design §5.5）；默认 DEBUG 会把明文写进文件，是凭据泄露。与 `add-user-authentication` 的脱敏纪律一致 |
| `logging.pattern.file` | Spring Boot 文件 pattern 六字段（时间戳/级别/PID/线程/logger/消息）显式固化 | 满足用户"时间戳 + 级别 + 消息"要求，并保留运维熟悉的线程与 logger 名 |
| `logging.logback.rollingpolicy.max-file-size` | `10MB` | 常见合理值，避免单文件无限增长 |
| `logging.logback.rollingpolicy.max-history` | `30` | 保留一个月历史，够离线排障 |
| `logging.logback.rollingpolicy.file-name-pattern` | `${LOG_FILE}.%d{yyyy-MM-dd}.%i.gz` | 按日 + 序号滚动并 gzip，历史可读且省空间 |

环境变量覆盖走 Spring Boot 宽松绑定：`LOGGING_FILE_NAME`、`LOGGING_LEVEL_ROOT` 等，不改代码。这是 ADR-0004 薄 BFF 之外的运维通道，不与它冲突（那是请求转发，这是本地配置）。

## 4. 写入失败容错（核心风险点）

Logback 的 FileAppender 在初始化失败（路径不可写、目录不存在且无法创建、路径指向目录）时，默认行为是报告 status error 而非抛出致命异常，应用继续启动；运行时 `doAppend` 的 IOException 也走 Appender 内部错误处理，不冒泡到调用 `log.info` 的业务代码。本变更依赖这一既有语义，不自行包装。

须用**失败注入测试**证明而非假设：把 `logging.file.name` 指向不可写位置后启动并请求 `GET /api/hello`，断言主流程 200、调用日志的方法不抛异常、控制台有诊断行。若实测 Logback 在当前版本下会阻断启动，则退路是在 pattern 之外加一个容错 Appender 装饰器——但先看到失败再决定（systematic-debugging，禁止猜测式修补）。

## 5. 与在途变更的协同边界

- `add-error-request-id`：其 tasks 4.3 计划给 `application.yml` pattern 加 `%X{request_id}`。本变更建立 pattern 单一出处时预留该字段位；字段值的产生与净化归那条变更，本变更不做。
- `add-user-authentication`：其 design §5.5 规划六字段 `[REDACTED]` 掩码。本变更不实现掩码值，只在 pattern 结构上留出可扩展位置；默认 root=INFO 使验证码 DEBUG 行不落盘（见 §3）。
- 两者当前都假设"既有六字段掩码逻辑"存在，但实测 `application.yml` 并无该配置——这是一个已登记的缺口，本变更把 pattern 建立起来，恰好为该缺口提供落点，但 SHALL NOT 顺手替别人实现（触 `harness/guardrails.md:10`）。
- `add-observability-baseline`（backlog）：actuator + micrometer + 告警是"日志 → 指标"的升级，与本变更是增强关系，不重叠；本变更不碰指标链。

## 6. 测试策略

TDD 强制（AGENTS.md 规则 3）：先写失败测试，再写最小配置转绿。测试分两层：

1. 静态断言（快）：解析 `application.yml`，断言 `logging.file.name`/`level.root`/`pattern.file`/`rollingpolicy` 五组缺省存在且值合理；断言全仓无 `logback*.xml`（格式单一出处）；断言 pattern 含 `%X{request_id}` 位且 `level.root != DEBUG`。
2. 运行态断言（失败注入）：以不同 `logging.*` 属性启动 Spring 上下文，断言文件生成/级别过滤/路径覆盖/格式三要素/不可写路径下主流程存活。优先用 Spring Boot 的 `LoggingSystem` 与临时目录隔离，避免污染全局 logger 配置；若跨测试串味则用子进程 `java -jar` 隔离。

## 7. 迁移与回滚

零数据迁移、零后端逻辑改动。新增 `logging:` 配置段与一组测试；回滚即删该段与测试。既有代码里所有 `log.info/warn/error` 打点一行不改——它们从"只进控制台"变为"控制台 + 文件"，行为兼容。契约 `contracts/` 逐字节不变。
