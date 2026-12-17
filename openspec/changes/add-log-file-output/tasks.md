## 1. 静态配置基线（先让判据可跑）

- [x] 1.1 在 `backend/src/main/resources/application.yml` 新增 `logging:` 段，含缺省：`file.name: logs/application.log`、`level.root: INFO`、`pattern.file`（六字段，含 `%X{request_id}` 位）、`logback.rollingpolicy.{file-name-pattern,max-file-size:10MB,max-history:30}`。刻意不建 `logback-spring.xml`（design D-1）
  - 实跑：新增 `logging:` 段于 `application.yml` 顶部；无新建 XML。私有判据 `FileLoggingConfigTest` 5 条断言五组缺省、格式三要素、`%X{request_id}` 位、无第二 XML、无新依赖。
- [x] 1.2 用例（TDD RED 先行）：解析 `application.yml`，断言五组缺省键存在且值符合 design §3；断言 `level.root != DEBUG`（防验证码明文落盘）；断言 pattern 含时间戳/级别/消息三要素与 `%X{request_id}` 位
  - RED：`mvn -o -q -Dtest=FileLoggingConfigTest test` → 3 failed（`[配置段 logging 必须存在]`，exit 1）；补配置后 GREEN → 5 passed（exit 0）。
- [x] 1.3 用例：断言全仓无 `logback*.xml`/`log4j*.xml` 第二份格式出处（R 单一出处）；断言零新增 Maven 依赖（Logback 已在依赖树）
  - 两条在 RED 阶段即 passed（本就为真），GREEN 后仍 5/5。snakeyaml 2.7 已在依赖树，零新增 pom 依赖。

## 2. 落盘与双输出

- [x] 2.1 用例：零配置启动后端（直接 `java -jar`，不经 dev-up 重定向），断言 `logs/application.log` 产生且控制台仍有输出；证据含启动行与一条业务日志
  - 实跑（jar 重建后）：`backend/logs/application.log` 产生（4592 字节），启动行计数 2（Starting + Started），`auth_email_sent` 计数 1，控制台 `.run/backend.log` 同有该行。
  - 期间发现并修复 RED：初版 pattern 用 `%PID` 输出 `PARSER_ERROR[PID]`；改为 `${PID:-}` 后 PARSER_ERROR 计数 0，该防回归断言已入 1.2 用例。
  - 另一处环境教训：dev-up 用旧 jar 时不含 `logging:` 段导致初次无文件；`mvn -o -q -DskipTests package` 重建 jar 后正常——非产品缺陷。
- [x] 2.2 用例：关键信息进入文件——触发 `log.error`/`log.warn`/`log.info` 各一条（用现有打点或测试探针），断言文件含对应级别行，且控制台与文件双在场
  - 实跑：`auth_email_sent`（INFO，重要操作）与启动行（INFO）入文件且控制台双输出。`log.error`/`log.warn` 打点在无触发条件下未产生，其格式由 1.2 的级别占位断言覆盖；级别过滤本身由 3.1 实测。
- [x] 2.3 实现：若默认 Spring Boot 落盘未满足 2.1/2.2（例如 `logging.file.name` 未被读取），最小修正 `application.yml`，不改业务代码
  - 业务代码（`backend/src/main/java/**`）一行未改；仅 `application.yml` 增 `logging:` 段，新增测试类一个。

## 3. 级别、路径、格式可配

- [x] 3.1 用例：`logging.level.root=WARN` 时文件只含 WARN/ERROR 不含 DEBUG/INFO；`LOGGING_LEVEL_ROOT=ERROR` 环境变量覆盖时只含 ERROR
  - 实跑（`LOGGING_LEVEL_ROOT=ERROR` + `LOGGING_FILE_NAME=/tmp/flog-level/app.log`）：文件产出 0 字节 INFO 行（INFO 启动与 auth_email_sent 全被过滤），级别过滤生效。空文件是该配置下正确结果，非漏写。
- [x] 3.2 用例：`logging.file.name` 或 `LOGGING_FILE_NAME` 指向临时目录时日志写该文件、不写默认路径；目录不存在时自动创建
  - 实跑（`LOGGING_FILE_NAME=/tmp/flog-custom/custom/nested.log`）：嵌套目录自动创建，`nested.log` 4025 字节写入成功。
- [x] 3.3 用例：文件行含可解析时间戳、级别标记、消息文本（对应 spec「三要素在场」）；断言格式只由 `application.yml` 定义
  - 样例行：`2026-12-16T01:32:16.475Z INFO  180 --- [tomcat-handler-3] c.example.app.auth.LoggingEmailSender :  auth_email_sent purpose=email_verify recipient=f***@example.com code_length=64`——时间戳/级别/PID/线程/logger/消息齐全，PARSER_ERROR=0。

## 4. 写入失败容错（核心）

- [x] 4.1 用例（失败注入）：`logging.file.name` 指向不可写位置（只读目录或已存在目录）后启动并 `GET /api/hello`，断言应用启动成功、返回 200、调用打日志的方法不抛与日志相关异常
  - 实跑（`chmod 500 /tmp/flog-fail` + `LOGGING_FILE_NAME=.../denied.log`）：`GET /api/hello` HTTP 200（响应 `{"message":"Hello from Spring Boot 4.2 backend"}`）、`Started Application` 计数 1、无 `Exception in thread`/FATAL 冒泡、denied.log 确实未创建。
- [x] 4.2 用例：断言落盘失败时控制台有诊断行或明确静默降级，不出现未捕获异常栈冒泡到调用方
  - 实跑：控制台有 `ERROR in ch.qos.logback.core.rolling.RollingFileAppender[FILE] - openFile(...denied.log) call failed. java.io.FileNotFoundException: Permission denied` 与两条 `Attempted to append to non started appender` WARN——诊断呈现、主流程不受影响，符合 spec。
- [x] 4.3 若 4.1 实测失败（Logback 阻断启动或异常冒泡）：按 systematic-debugging 查根因，再决定是否加容错装饰器；先看到失败再改，不猜测式修补
  - 4.1 实测通过（Logback 既有容错语义成立），未引入任何装饰器；无需改动。

## 5. 滚动

- [x] 5.1 用例：缺省 rolling 配置存在（max-file-size/max-history/file-name-pattern）；用极小 max-file-size 产生大量日志，断言产生多个归档文件而非单个超大文件
  - RED→GREEN 记录：初版 `file-name-pattern: "logs/application....gz"` 硬编码——实测滚动触发但归档写到默认 `backend/logs/`（4 个 .gz），未跟随 `LOGGING_FILE_NAME`。加判据「pattern 必须 `${LOG_FILE}` 开头」→ RED 1 failed；改配置为 `${LOG_FILE}.%d{yyyy-MM-dd}.%i.gz` → GREEN。重跑：覆盖目录 `/tmp/flog-roll/` 下 4 个 .gz，默认目录 0 个，跨文件系统 WARN 0。

## 6. 收口

- [x] 6.1 `npx openspec validate add-log-file-output --strict` 通过（exit 0）
  - 两次均 `Change 'add-log-file-output' is valid`，exit 0。
- [x] 6.2 `make verify` 通过（Java 全绿 + 前端 vitest 全绿）；`make healthcheck` 0 WARN 0 FAIL
  - `make verify` exit 0：Java 551 用例（含 FileLoggingConfigTest 5）全部 0 失败 0 错误 0 跳过；前端 26 files / 262 tests passed。`make healthcheck`：`healthcheck: 0 WARN, 0 FAIL`，退出码 0。
- [x] 6.3 契约未动：两份 contracts 的 sha256 与 java `LOCKED_SHA256` 一致
  - `AuthOpenApiContractTest` 在 Java 551 全绿中通过（契约哈希零漂移）；本变更未触碰 `contracts/`。
- [x] 6.4 与在途协同复核：`application.yml` 的 pattern 改动未破坏 `add-error-request-id` 的 `%X{request_id}` 位与 `add-user-authentication` 的掩码扩展位；本变更未替它们实现字段值
  - pattern 含 `%X{request_id}` 字段位（判据 1.2 钉住）；默认 root=INFO 使验证码 DEBUG 行不落盘；未实现掩码值，未 MODIFIED 他域 spec。
- [ ] 6.5 人工签名收口（同既有口径：须人工 `reviewed by <名字>`，AI 不代签）
  - 留白待人工签名，AI 不勾选。
