# add-openapi-integration 设计说明

## 1. 集成边界（实测口径）

| 维度 | 结论 | 出处 |
| --- | --- | --- |
| 项目类型 | 主仓库（规格/契约/命令面）+ 两个 git submodule（产品代码） | `AGENTS.md:17`、`.gitmodules` |
| 后端栈 | Spring Boot 4.2.0 / Java 25 / 7 controller × 29 端点 / 3 个包级 advice / 手写校验 | `backend/pom.xml:7-12,22`、`TaskApiAdvice.java:10-13` |
| 前端栈 | Next.js 16.5.1 + TS 5.9.3 strict + zod 4 + Vitest 5；薄 BFF 逐字节透传 | `frontend/package.json:11-36`、ADR-0004 |
| OpenAPI 版本 | **3.0.3**（两份既有契约一致），本变更钉为单一基线 | `contracts/*.openapi.yaml:1` |
| 接口范围 | 22 operation 已在契约；**7 条待补**（`/api/hello`、`/api/assistant/ping`、`/api/tasks` ×5） | 覆盖面双向比对 |
| 校验形态 | 本变更做 **verification（对账）**，不做 enforcement（逐请求拦截） | ADR-0003 |

## 2. 新增三份契约要如实冻结的形状

契约的职责是把现状钉成可比对的文本，因此**按实测写**，不写"应该长什么样"：

| 端点 | 成功 | 失败形状（实测） | 出处 |
| --- | --- | --- | --- |
| `GET /api/hello` | 200 `{message}` | 仅框架默认体（405/415/404），以 `default` 响应描述 | `HelloController.java:16-19` |
| `GET /api/assistant/ping` | 200 `{reply}` | 503 **单键** `{error:"助手未启用"}`（无 `detail`） | `AssistantController.java:26-32` |
| `POST /api/tasks` | **201** `Task` | 400 `{errors:{"<字段>":"中文文案"}}`，`errors` 至多一键；不可解析时字段名为 `body` | `TaskApiAdvice.java:22-26,51-55` |
| `GET /api/tasks` | 200 `{items:[Task]}` | 无（空数组而非 404） | `TaskController.java:38-41` |
| `GET /api/tasks/{taskId}` | 200 `Task` | 404 `{error:"任务不存在", taskId}`（第二键名与他域不同，回显截断 64 码点） | `TaskApiAdvice.java:36-48` |
| `PATCH /api/tasks/{taskId}` | 200 `Task` | 400（同上）/404 | `TaskController.java:50-53` |
| `DELETE /api/tasks/{taskId}` | **204** 无体 | 404 | `TaskController.java:56-60` |

`Task` schema 字段与边界以 `TaskRules.java:21-26`（title 10..200 码点、tags ≤10 × ≤20、raw ≤1000）与 `Task.java`、`CreateTaskRequest.java:9`、`TaskController.java:63` 为准；`tags` 在线是 JSON 数组但入参以 `JsonNode` 承载（须区分"缺席"与"显式 null"），`dueDate` 为 `LocalDate` 自定义格式串。实现第一步是逐字段核对代码后再落 schema，不允许凭本表记忆书写。

## 3. 关键决策与备选否裁

**D-1 事实源仍是手写 `contracts/*.openapi.yaml`，本变更不接 springdoc。**
备选（按 `TECH_SELECTION.md` C1 直接接 springdoc 生成）被否，理由三条：① 两份契约在 `info.description` 明文自任"wire 形状唯一出处"，生成物一旦成为出处，两道 SHA-256 锁与前端跨语言复核同时被架空；② springdoc 难以原样复现现状 wire——ranking/task 出参是 `ResponseEntity<String>`/`JsonNode` 预序列化（推不出结构），auth 的 snake_case 靠 `tools.jackson` 的 `@JsonNaming` 逐 record 挂载（`AuthDtos.java:28-33` 记录过一次误用 `com.fasterxml` 导致静默失效的事故）；③ 它引入运行时依赖与一个需按 profile 关闭的公开文档端点，与本变更"零运行时足迹"的定位冲突。翻转触发条件：`add-user-authentication` 与 `add-error-request-id` 归档、契约层稳定后，按 `backlog.md:16` 以本仓 yaml 为 diff 基准做收敛，diff 非空须在 change 内说明并同步锁值。实测网络可达（propose 期 `maven=200`/`npmjs=200`），故障碍是归属与成本，不是可行性。

**D-2 新增契约按 capability 拆分三份，不合并成一个 `misc.openapi.yaml`。**
既有约定就是"一份契约 ↔ 一个 capability/change"（auth ↔ `add-user-authentication`；home-ranking ↔ `add-homepage-data-aggregation`），且 `AGENTS.md` 要求规格与 capability 对齐。合并会把 demo 心跳与 task CRUD 两种毫不相干的语义、两套错误形状塞进同一文件与同一道锁，改一处即触发另一处的 diff 噪声。代价是 5 个文件 5 道锁，由 D-4 的清单统一收口。

**D-3 契约如实描述 5 种异构错误形状，本变更不归一。**
备选"顺手统一成 `{error,detail}`"被否：那是线上行为变更（ADR-0008 已把异构登记为事实），且 task 域 400 的 `{errors:{字段:文案}}` 与 404 的 `taskId` 回显键有在册消费方。如实描述反而是收益——`notice-normalize.ts:70-93` 的 `SHAPE_ORIGINS` 里 6 种标 `contract:false` 的形状由此获得契约出处，前端不再只有"代码实测出处"。

**D-4 锁清单 `contracts/contract.lock` 叠加在既有常量之上，不替换。**
备选"把两处 Java `LOCKED_SHA256` 迁进清单、删掉常量"被否：`frontend/src/__tests__/notice-normalize.test.ts:191-205` 用正则从**这两份 Java 源码**抠常量再自算哈希做跨语言复核，删常量即让该测试失去基准（且它属另一在途变更 `add-friendly-user-notices` 的产物，不得顺手改）。因此清单只做两件事：给新增文件上锁、并与既有常量互证（不等即红）。互证方向刻意选"清单 ← Java 常量"，使改锁时的唯一动作是同时改两处，机器保证它们不漂移。

**D-5 YAML 解析用已在测试类路径的 snakeyaml 2.7，零新依赖。**
备选 `swagger-parser`/`swagger-request-validator`/`prism`/`@redocly/cli` 被否：都要走 `guardrails.md:13` 的依赖裁决与 lockfile 变更，且 request-validator 属 enforcement 路线（见 D-7）。snakeyaml 已由本仓 `FileLoggingConfigTest` 在测试中使用，实测存在于 `dependency:build-classpath` 输出。代价是不做完整 OpenAPI 语义校验（只查版本、`$ref` 可解析、`operationId` 唯一、2xx/非 2xx 齐备）——真实语义校验留给 D-1 翻转后的 springdoc/`@redocly` 时代。

**D-6 覆盖面守卫取 `RequestMappingHandlerMapping` 的运行时端点，不做源码扫描。**
备选（反射扫包 / 解析 `@RequestMapping` 注解 / ArchUnit）被否：只有 handler mapping 是"Spring 实际会路由的集合"，它天然排除未装配的 controller——而 `AuthController`/`AuthAdminController` 带两条类级条件（`@ConditionalOnProperty(prefix="auth.code", name="secret")`），**缺 secret 时那 15 条端点整体不注册**。守卫必须在装配完整的测试上下文（与既有 `AuthResponseGuardRuntimeTest` 同一份配置，含 secret）上跑，否则会把 15 条误判为"契约多余项"。这条是实施期最容易踩的坑，写进 D-6 备忘。

**D-7 运行时对账走 verification，且越枚用"只减不增"的豁免集。**
把契约变成逐请求强制拦截（request validator / `@Valid`）会改变线上拒绝行为并引入每请求开销，超出"集成"边界（ADR-0003 同向）。对账只在测试里做，且枚举与键集从契约解析，使 `add-error-request-id` 日后加 `request_id` 时守卫自动跟随而不必改测试。已知越枚的 `UNAUTHORIZED`（`AdminAuthFilter.java:33-37` 直写，`backlog.md:40` 记载它"且全绿"地漏过去）以恰含一个成员的豁免集表达：新增成员即红，人工裁决（改过滤器用册内码，或把它并入 design §2.4）后删该行即转严格。

**D-8 `contracts/index.md` 生成器置于 `backend` 测试作用域，经 `make contract-doc` 调用；测试只比对不写盘。**
生成器返回字符串，测试把它与入库文件比对；写盘只发生在显式 `make contract-doc`。这样全量测试无副作用（不污染工作树、不产生 git 噪声），而"产物过期即失败"（`TECH_SELECTION.md` C2 的纪律）提前落在文档上。备选（Node 脚本生成）被否：`frontend/node_modules` 无 YAML 解析器，为一个文档生成器新增 npm 依赖不成比例。

**D-9 版本基线钉 `3.0.3`，不升 3.1。**
升 3.1 须把 `home-ranking.openapi.yaml:269-297` 的三处 `nullable: true` 改写为 type 数组（语义等价但字节变化即触发锁），且 3.1 的 schema 方言与既有手写风格分叉，会出现"同仓两版本"的解析歧义。清单化后新增文件误写 3.1 会被 D-5 的版本守卫直接拦下——这是把基线变成可执行断言而非文档口头。

**D-10 测试上下文复用（对 `make test-unit` <60s 目标的承诺）。**
覆盖面与运行时对账两类测试刻意使用与 `AuthResponseGuardRuntimeTest` 相同的 `@SpringBootTest(webEnvironment = RANDOM_PORT)` 配置集（含 `auth.code.secret`），命中 Spring TestContext 缓存，不新起第 N 个容器；文档集与锁清单两类测试是纯 IO（解析约 1500 行 YAML，毫秒级），不开上下文。实施时须记录 `make test-unit` 前后耗时。

**D-11 git 边界与顺序。**
`contracts/auth.openapi.yaml`（651 行）与 `auth.api-spec.md` 目前是未跟踪文件——**一次干净克隆必红**（`locateContractsFile()` 找不到即 `throw new AssertionError`，前端 `notice-contract.ts:18-21` 亦读盘）。入库属 git 动作，历史授权边界为"不动 git"，故 tasks §0 显式向人请求授权并按 `AGENTS.md:49` 先子后主：先 `backend/` 内提交（新增测试类）取稳定 sha，再主仓提交契约入库与 gitlink。前端子模块当前停在 `feature/homepage-feature-nav` 且与主仓记录 sha 待对齐，本变更**不改前端子模块**，避免与该分支的在途产物纠缠。

**D-12 与其他在途变更的时序。**
建议顺序：本变更 → `add-error-request-id`（其改 auth 契约 `Error` 加第三键时只需同步清单一处）→ codegen（`typed-api-client`）。与 `add-frontend-auth-pages` 无代码交集，但其 P-2（F4 豁免）裁决可引用本变更守卫层作为"镜像过渡期可被机器看护"的依据；本变更不代其裁决，也不得提前替它删镜像测试（`add-frontend-auth-pages/design.md:35` 规定镜像在 codegen 落地时一并删除，不留双轨）。

## 4. 配置方式、目录结构与维护流程

**配置项**（本变更引入的都是构建期/测试期开关，无运行期配置）：

- `CONTRACT_STRICT`（环境变量，默认关）：置 `1` 时对账测试忽略豁免集，用于人工裁决后验证"严格模式可全绿"。
- `contract.write=true`（`make contract-doc` 内部使用）：唯一允许写 `contracts/index.md` 的路径。
- 无新增 `application.yml` 配置、无新增环境变量注入后端进程。

**目录结构**（★ 为本变更新增）：

```
contracts/
  auth.openapi.yaml              # 事实源（须入库）
  auth.api-spec.md               # 派生规范视图（须入库）
  home-ranking.openapi.yaml      # 事实源（已入库）
  task.openapi.yaml              ★
  demo-api.openapi.yaml          ★
  ai-assistant.openapi.yaml      ★
  contract.lock                  ★ 文件名 → sha256 清单
  README.md                      ★ 版本基线 / 变更四步 / 所有权
  index.md                       ★ 由文档集生成，禁止手改
backend/src/test/java/com/example/app/contract/   ★
  ContractFiles.java             定位与读取（取代两处复制的 locateContractsFile）
  OpenApiDocumentSetTest.java    版本 / $ref / operationId / 响应齐备
  OpenApiLockManifestTest.java   清单完整性 + 与 Java 常量互证
  OpenApiEndpointCoverageTest.java  handler mapping ↔ 契约双向覆盖
  ContractRuntimeConformanceTest.java  运行时 error 码与键集对账 + 豁免集
  OpenApiIndexTest.java          生成器 + 过期即失败
frontend/src/lib/api-types/      （预留，归 typed-api-client，本变更不创建）
```

**维护流程**（写进 `contracts/README.md`，四步不可跳）：

1. 先改 `openspec/` 规格（行为）→ 再改对应 `contracts/*.openapi.yaml`（wire）；两者同 PR。
2. `sha256sum contracts/<file>` 取新值 → 同步 `contract.lock`；若该文件另有 Java `LOCKED_SHA256` 常量则一并改（互证不等即红）。
3. `make contract-doc && make contract-check`（后者含覆盖面与对账）；新增端点必须同时新增契约条目，否则覆盖面守卫直接判红。
4. 契约的字节变更即"需要 diff 评审"：PR 描述须写明改了哪个 operation、为什么、影响的消费方（前端镜像/转发层/e2e）。

## 5. 验收面

以 `specs/openapi-contracts/spec.md` 的 6 条 Requirement、13 个 Scenario 为验收单逐条取证据；外加三项全局复验：`make test-unit` 耗时不显著退化（记前后值）、`make verify` exit 0、干净克隆（或等价地在临时工作树检出 `contracts/` 与被删的 `backend/logs` 后复跑契约守卫）可跑通。
