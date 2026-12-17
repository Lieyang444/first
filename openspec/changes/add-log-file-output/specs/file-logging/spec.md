# file-logging

## Purpose

让后端运行日志由应用自身配置驱动地落盘：关键信息（启动、错误与异常、重要操作）写入文件，级别与路径可配、格式可读，且落盘故障不波及服务主流程。这是所有后端子模块共用的单一日志出口。

## ADDED Requirements

### Requirement: 日志由应用自身配置落盘而非外部重定向

后端应用 SHALL 在运行期把日志同时输出到控制台与一个由 `logging.file.name` 指定的文件，落盘由应用内嵌 Logback 配置驱动，SHALL NOT 依赖任何外部脚本对 stdout 的重定向。缺省配置下 `logging.file.name` 指向相对工作目录的 `logs/application.log`（合理且非系统目录），使本地零配置即可落盘。

#### Scenario: 零配置启动即产生日志文件

- **WHEN** 以未设置任何 `logging.*` 环境变量、且 `application.yml` 采用本变更给定缺省值的方式启动后端
- **THEN** 相对工作目录下产生 `logs/application.log`（或其滚动后的归档文件），且控制台仍有日志输出
- **AND** 该文件的产生不来自 `scripts/devrun-common.sh` 的 stdout 重定向——直接 `java -jar` 启动时同样产生该文件

#### Scenario: 关键信息确实进入文件

- **WHEN** 一次运行中依次发生：应用启动、一条 `log.error`（如 `LogAlertPort` 的聚合失败打点）、一条 `log.warn`（如 `SessionLookup` 的缓存错误打点）、一条 `log.info`（如 `LoggingEmailSender` 的投递打点）
- **THEN** 日志文件含有与上述四类对应的行，包含启动行与这三条不同级别的打点
- **AND** 各打点既在控制台也在文件出现（双输出）

### Requirement: 日志级别可通过配置项设置

日志级别 SHALL 由 `logging.level.root` 配置（并支持按 logger 名的包级细化 `logging.level.<logger>`），取值覆盖 `DEBUG`/`INFO`/`WARN`/`ERROR`；环境变量（如 `LOGGING_LEVEL_ROOT`）SHALL 按 Spring Boot 宽松绑定覆盖配置文件值。低于所配置级别的日志 SHALL NOT 出现在文件，等于或高于的 SHALL 出现。

#### Scenario: 级别过滤作用于文件输出

- **WHEN** 将 `logging.level.root` 设为 `WARN` 并运行一段同时发出 DEBUG/INFO/WARN/ERROR 四级日志的代码
- **THEN** 文件只含 WARN 与 ERROR 两级行，不含 DEBUG 与 INFO 行
- **AND** 改用环境变量 `LOGGING_LEVEL_ROOT=ERROR` 覆盖时，文件只含 ERROR 行

#### Scenario: 默认级别不泄露敏感明文

- **WHEN** 未显式设置级别、采用缺省配置运行
- **THEN** `logging.level.root` 的缺省为 `INFO`，使 `LoggingEmailSender` 的 DEBUG 验证码行不落盘
- **AND** 缺省配置不把任何 logger 设为 DEBUG（避免明文凭据进入文件，与 `add-user-authentication` 的日志脱敏纪律一致）

### Requirement: 文件路径可通过配置项设置且默认合理

日志文件位置 SHALL 由 `logging.file.name`（完整文件名）或 `logging.file.path`（目录 + 默认文件名）配置，环境变量按宽松绑定覆盖；缺省路径 SHALL 为相对工作目录的合理位置，不写系统目录、不写仓库根之外的绝对路径。

#### Scenario: 配置覆盖默认路径

- **WHEN** 通过 `logging.file.name` 或 `LOGGING_FILE_NAME` 指定一个临时目录下的文件名后启动
- **THEN** 日志写入该指定文件，而缺省的 `logs/application.log` 不产生
- **AND** 指定目录不存在时应用 SHALL 创建它（不因目录缺失而启动失败）

### Requirement: 日志格式含时间戳、级别与消息

文件日志的每一行 SHALL 至少包含时间戳、级别、消息内容三要素，且由 `logging.pattern.file` 单一出处定义（SHALL NOT 另建 `logback-spring.xml` 产生第二份格式定义）。该 pattern SHALL 为 `add-error-request-id` 预留 `%X{request_id}` 字段位、为 `add-user-authentication` 的掩码预留扩展位置，但本能力 SHALL NOT 自行填充这两者字段值。

#### Scenario: 三要素在场且格式单一出处

- **WHEN** 读取一条文件日志行，并检查仓库中定义日志格式的位置
- **THEN** 该行含可解析的时间戳、明确的级别标记（DEBUG/INFO/WARN/ERROR 之一）与消息文本
- **AND** 全仓仅 `application.yml` 的 `logging.pattern.file` 定义文件格式（无第二处 Logback XML 覆盖它）
- **AND** 该 pattern 文本含 `%X{request_id}` 字段位（供在途关联标识变更使用），但本能力不产生该字段的值

### Requirement: 落盘失败不影响服务主流程

日志文件初始化或写入失败（路径不可写、目录无权限、磁盘满、文件被占用）时，应用 SHALL 正常启动并继续服务请求；业务代码中的 `log.info`/`log.warn`/`log.error` 调用 SHALL NOT 因落盘失败而抛出异常或中断调用方。失败 SHALL 以控制台诊断行呈现（若控制台亦不可用则静默降级），SHALL NOT 生成未处理异常栈到调用方。

#### Scenario: 不可写路径下应用照常服务

- **WHEN** 将 `logging.file.name` 指向一个不可写位置（如只读目录或把路径指向一个已存在的目录）后启动，并请求 `GET /api/hello`
- **THEN** 应用启动成功、`GET /api/hello` 返回正常业务响应（200），业务链路不因日志落盘失败而 500
- **AND** 调用打日志的业务方法不抛出与日志写入相关的异常
- **AND** 控制台可见一条落盘失败的诊断信息（或明确静默降级），而非未捕获的异常栈冒泡到调用方

### Requirement: 日志滚动防止文件无限增长

文件日志 SHALL 按大小与时间滚动并保留有限历史（`logging.logback.rollingpolicy.*`），避免单文件无限增长；滚动策略同样由配置项设置，不在代码里硬编码。

#### Scenario: 滚动参数可配且缺省存在

- **WHEN** 检查 `application.yml` 的 rolling 配置，并以一个极小的 max-file-size 运行产生大量日志
- **THEN** 缺省含明确的 max-file-size、max-history 与 file-name-pattern；调小 max-file-size 后产生多个归档文件而非单个超大文件
