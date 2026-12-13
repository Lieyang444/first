# add-spring-ai — 设计决策

## D-1 版本线：Spring AI 2.1.x，经 BOM 引入

兼容矩阵（2026-12 官方文档与发布信息核对）：

| Spring AI 线 | 要求的 Spring Boot | 本仓适配性 |
| --- | --- | --- |
| 2.1.0（GA 2026-11-20） | 4.2.x | ✅ 与 Boot 4.2.0 同线，含 13 个 CVE 修复 |
| 2.0.x（维护至 2.0.3） | 4.1.x | ❌ 跨 Boot 大版本，属字节码级不兼容 |
| 1.1.x | 3.5.x | ❌ 隔两代 |

- 引入方式：properties 声明 `spring-ai.version=2.1.0` + `dependencyManagement` 导入 `org.springframework.ai:spring-ai-bom`（BOM 只管版本不含 Boot 引用，与 spring-boot-starter-parent 并轨无冲突——Grails 9 同款用法）。Maven Central 直出，无需额外仓库。
- Java 17+ 门槛：本仓 release=21，满足。

## D-2 Provider starter：openai 为默认，备选比较（护栏 7）

| 方案 | 结论 |
| --- | --- |
| **spring-ai-starter-model-openai（选）** | 事实标准；OpenAI 兼容协议覆盖面最广（官方端点/Azure/国内兼容网关/Ollama 的 /v1），换端点只改 `spring.ai.openai.base-url`，不换代码 |
| spring-ai-starter-model-ollama | 本地免 key，但默认面向本机 Ollama 服务，CI 与生产形态不同构；留作切换项 |
| LangChain4j | 能力相当但非 Spring 官方栈，与 B1"Boot 同代演进"心智不符，且 auto-configuration 需自配 |
| 裸官方 SDK（openai-java） | 无 ChatClient/advisor 抽象，后续每加一个 provider 都要重写胶水；与"接 Spring AI"的用户要求直接冲突 |

## D-3 装配开关：缺省全部 7 个 `spring.ai.model.*` 选择属性置 `none`，构建永不触网

- 骨架期 CI/单测不允许依赖外部模型服务与密钥。缺省全 `none` 使 starter 在 classpath 上但不装配任何模型 bean，上下文照常启动；既有 `ApplicationContextTest` 与全部 HTTP 测试零扰动。
- 实测修正（2026-12-12，GREEN 首轮）：`spring.ai.model.chat` 只控制 Chat/ResponsesChat 两个自动配置；openai starter 其余功能——decision/embedding/image/moderation/audio.speech/audio.transcription——的 `@ConditionalOnProperty` 均 `matchIfMissing=true`（默认装配），无凭据启动即在 `OpenAiAudioSpeechAutoConfiguration` 抛 "At least one credential source must be specified"。故 `application.yml` 须逐开关置 `none`（7 个属性，见 yml 注释），属性名经 2.1.0 autoconfigure jar 反编译核实。
- 启用路径纯配置：`SPRING_AI_MODEL_CHAT=openai` + `SPRING_AI_OPENAI_API_KEY`（Boot 环境变量绑定，无代码分支；其余 6 开关保持 none 即只启用对话）。
- 测试策略（实施修正）：不用 WebMvcTest（Boot 4 下仓内惯例为 JDK HttpClient 真实 HTTP，见 HelloApiHttpTest 注释）——两条 `@SpringBootTest(RANDOM_PORT)`：一条缺省配置断言 503；一条 `@MockitoBean` ChatModel+ChatClient.Builder 断言 200，ChatClient 调用链不进 CI。

## D-4 端点形态：`GET /api/assistant/ping`，可区分降级

- 对齐 demo-api 哲学：链路探活而非业务功能；`com.example.app.ai` 独立包，不受 `TaskApiAdvice`（限 task 包）影响，advice 语义不扩散。
- 未启用时 503 + `{error:"助手未启用"}`——与 404（路径不存在）、200（模型应答）三态可区分，前端可据此显示配置指引。

## D-5 TECH_SELECTION 同步：新增 B6 而非改 B1

B1 只管 Boot 版本线；AI 层是新增关注点，单列 B6（Spring AI 2.1.x + BOM 管理 + provider 经 starter 切换、CI 禁触网），避免把 B1 改写成多职责条款。

## D-6 启用态判据：`ChatModel` 存在性，不用 `ChatClient.Builder`

实测教训（GREEN 第二轮）：2.1 的 `ChatClientAutoConfiguration`（spring-ai-autoconfigure-model-chat-client，starter 传递引入）**无条件**注册 prototype bean `chatClientBuilder`，其构造依赖 `ChatModel`。缺省态该 bean 定义存在但解析必抛 `UnsatisfiedDependencyException`（prototype 不预热，故上下文能启动、请求时 500）。因此 `AssistantService` 以 `ObjectProvider<ChatModel>.getIfAvailable()` 判启用——缺省返回 null 不触碰坏 Builder；启用时才解析容器 Builder 构链。曾考虑 `spring.ai.chat.client.enabled=false`（该自动配置的真实开关，实测 `@ConditionalOnProperty(prefix=spring.ai.chat.client, name=enabled, matchIfMissing=true)`），但那样启用需多绑一个环境变量，违背 D-3"启用仅两变量"，弃。
