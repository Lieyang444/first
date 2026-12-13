# add-spring-ai — 实施清单

## 1. 测试先行（RED）

- [x] 1.1 `AssistantApiHttpTest`：真实上下文 + 缺省配置 → `GET /api/assistant/ping` 断言 503 与 `{error:"助手未启用"}`；跑 `mvn test` 记录 RED（404，端点不存在）
- [x] 1.2 `AssistantEnabledHttpTest`（实施修正：Boot 4 无 WebMvc 切片惯例，改 `@SpringBootTest(RANDOM_PORT)` + `@MockitoBean` ChatModel/ChatClient.Builder）：启用态 200 + `reply` 字段断言

## 2. 实现（GREEN）

- [x] 2.1 `pom.xml`：`spring-ai.version=2.1.0` + dependencyManagement 导入 spring-ai-bom + 依赖 spring-ai-starter-model-openai（不带版本号）
- [x] 2.2 `application.yml`：缺省全部 7 个 `spring.ai.model.*` 选择属性 `none`（实施修正：仅 chat=none 不够，其余 6 个开关 matchIfMissing=true 默认装配，无凭据启动即失败，见 D-3）+ 启用路径注释
- [x] 2.3 `com.example.app.ai.AssistantService`：注入 `ChatModel` 的 ObjectProvider 探测启用态（实施修正：不能探测 ChatClient.Builder，2.1 下其无条件注册且缺省态解析抛异常，见 D-6）；`AssistantController`：200/503 两态
- [x] 2.4 `mvn test` 全绿（含既有 62 条零回归）

## 3. 文档与登记

- [x] 3.1 TECH_SELECTION.md 新增 B6（Spring AI 2.1.x 约束，注明经本变更+ADR-0005 引入）
- [x] 3.2 AGENTS.md 子模块表 backend 技术栈列、openspec/project.md 技术栈行、harness/commands.md 技术栈行同步 Spring AI
- [x] 3.3 ADR-0005 落库（accepted）

## 4. 验证与收尾

- [x] 4.1 父仓 `make verify` 全绿、`make healthcheck` 0 WARN 0 FAIL
- [x] 4.2 backend 子模块提交推送 → 父仓指针 bump + 文档提交推送（归档时机由人决定）
- [x] 4.3 归档（2026-12-13 经用户指示执行：delta 2 条 ADDED 合入 `openspec/specs/ai-assistant/spec.md`（稳态格式补 Purpose），change 移入 `archive/2026-12-13-add-spring-ai/`，specs/README 与 ADR-0005 关联行同步，architecture.md 组件表+数据流善后；`make healthcheck` 0 WARN 0 FAIL，在途清零）

## 验证证据（apply @ 2026-12-12）

- RED：`mvn -B test` → Tests run: 63, Failures: 1（AssistantApiHttpTest 期望 503 实际 404，端点不存在），exit=1。
- 环境坑（与变更无关但记录）：沙箱出网须经本地代理且 Maven Central 经代理仅 ~50KB/s，改 `~/.m2/settings.xml` 配代理 + 阿里云镜像后正常；本机 Maven user.home 为 `/nonexistent`，settings/仓库实际在 `/nonexistent/.m2/`。
- GREEN 迭代：第一轮 43 错——openai starter 除 chat 外 6 个功能开关默认装配，无 key 启动即败（D-3 修正为 7 属性全 none）；第二轮 64 跑 1 败——缺省态 ping() 解析 chatClientBuilder 抛 UnsatisfiedDependencyException 得 500（D-6 改 ChatModel 判据）。
- GREEN 终态：`mvn -B test` → **Tests run: 64, Failures: 0, Errors: 0**, BUILD SUCCESS（exit=0），含 AssistantApiHttpTest(503)/AssistantEnabledHttpTest(200) 两条新测试。
- 父仓：`make verify` exit=0（后端 64 + 前端 6）；`make healthcheck` 0 WARN, 0 FAIL。
