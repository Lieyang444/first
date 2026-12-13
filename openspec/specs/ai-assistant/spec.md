# ai-assistant

## Purpose
后端 AI 助手接入层：Spring AI 2.1 标准装配（`spring-ai-bom` 单点管理版本，openai starter 为默认 provider）、无凭据环境下的显式降级语义（探活端点 503/200/404 三态可区分），以及"构建与测试永不触网"的护栏。选型论证见 `context/decisions/0005-adopt-spring-ai-2-1-with-openai-starter.md`（TECH_SELECTION B6）。

## Requirements
### Requirement: Spring AI 标准装配
后端 SHALL 经 `spring-ai-bom`（2.1.x 线，与 Spring Boot 4.2.x 官方兼容线一致）管理 Spring AI 依赖版本，并经 model starter 引入模型接入能力；未配置模型提供方时应用 SHALL 正常启动，构建与测试 SHALL 不依赖网络与模型密钥。

#### Scenario: 未配置密钥时上下文照常启动
- **WHEN** 不设置任何 `spring.ai.*` 模型选择与环境密钥，运行完整测试套件（`mvn test`）
- **THEN** Spring 上下文加载成功，全部测试通过，退出码 0，无外部网络调用

#### Scenario: 版本由 BOM 统一管理
- **WHEN** 检查 `backend/pom.xml` 中的 Spring AI 依赖
- **THEN** 所有 `org.springframework.ai:*` 依赖不写显式版本号，版本仅由 `spring-ai-bom` 属性单点声明

### Requirement: 助手探活端点
后端 SHALL 提供 `GET /api/assistant/ping`：模型启用时返回 200 与模型应答文本；未启用时返回 503 与 `{error:"助手未启用"}`，两种状态与 404 路径不存在 SHALL 可区分。

#### Scenario: 未启用时明确降级
- **WHEN** 缺省配置（全部 `spring.ai.model.*` 选择属性为 `none`）时请求 `GET /api/assistant/ping`
- **THEN** 响应状态码 503，响应体含 `error` 字段且值为"助手未启用"

#### Scenario: 启用时返回模型应答
- **WHEN** ChatClient 装配可用（模型提供方已配置）时请求 `GET /api/assistant/ping`
- **THEN** 响应状态码 200，响应体 `reply` 为模型返回的非空文本
