# 0005 - 后端引入 Spring AI 2.1.x（BOM 管理），provider 用 openai starter 且缺省关闭装配

- 状态：accepted
- 日期：2026-12-12
- 关联：openspec/changes/archive/2026-12-13-add-spring-ai/（design.md D-1~D-3）；稳态规格 openspec/specs/ai-assistant/spec.md；TECH_SELECTION.md B6（经本决策新增）

## 背景

用户要求后端为 "Spring Boot + Spring AI + Java + Maven" 栈；核查后仅 Spring AI 缺失（pom 只有 webmvc + test）。Spring AI 2.1.0 于 2026-11-20 GA，官方兼容矩阵按 Boot 大版本硬分线（2.1.x→4.2、2.0.x→4.1、1.1.x→3.5，跨线是字节码级不兼容），本仓 Boot 4.2.0 正落 2.1.x 线上。TECH_SELECTION 原无 AI 层条款，按第 0 节须经 openspec 变更 + ADR 补记；护栏 7 要求新增依赖给出理由与备选比较。

## 决策

我们决定经 `dependencyManagement` 导入 `org.springframework.ai:spring-ai-bom:2.1.0`（版本号单点声明），模型接入选 `spring-ai-starter-model-openai`；`application.yml` 缺省把全部 7 个 `spring.ai.model.*` 选择属性置 `none`（实测：除 chat 外其余功能开关 `matchIfMissing=true` 默认装配，无凭据启动即失败，仅 `chat=none` 不够）——starter 在 classpath 但不装配任何模型 bean，构建与测试永不触网，启用纯靠环境变量（`SPRING_AI_MODEL_CHAT` + `SPRING_AI_OPENAI_API_KEY`）；交付 `GET /api/assistant/ping` 探活端点作为接线的真实证据（启用 200+reply，未启用 503+error，启用判据为 `ChatModel` bean 存在性而非 ChatClient.Builder——后者 2.1 下无条件注册，见 change design D-6）。

## 备选方案

- **2.0.x / 1.1.x 线**：分别要求 Boot 4.1 / 3.5，与 B1（Boot ≥4.2）冲突，跨 Boot 大版本不可行，排除。
- **ollama starter**：本地免 key 是优点，但默认形态面向本机服务，CI/生产不同构；保留为"只换 starter 坐标"的切换项，不作默认。
- **LangChain4j**：能力相当，但非 Spring 官方栈、auto-configuration 需自配，与 B1"Boot 同代演进"的选型心智不符，排除。
- **裸官方 SDK（openai-java）**：无 ChatClient/advisor 抽象，多 provider 时胶水重写，且与用户"接 Spring AI"的要求直接冲突，排除。
- **不配 provider，仅引 BOM**：Spring AI 成为零使用依赖，违反护栏 7"新增依赖必须有理由"，排除。

## 后果

- 正面：获得 Spring 官方 AI 抽象（ChatClient/advisor/工具调用底座），版本随 BOM 单点升级；CI 零网络依赖；provider 切换成本收敛为一行坐标 + 两个配置项。
- 代价与约束：Spring AI 2.x 迭代快（ChatMemory 已弃用、2.1.1 已排期），升级须走独立 change；B6 新增"CI 禁触网、缺省 selection=none"红线；`/api/assistant/ping` 是探活不是业务，具体 AI 功能仍须各自开 change。
