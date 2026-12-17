# add-openapi-integration

状态：propose（待人工批准；批准前不写产品代码）

## Why

### 项目类型与现有技术栈（集成对象的实测口径）

本仓库是**主仓库 + 两个 git submodule** 的同源单体：主仓库持规格/契约/命令面（`openspec/`、`contracts/`、`Makefile`、`harness/`），产品代码全部在子模块内（`AGENTS.md:17`）。

- 后端 `backend/`：Spring Boot **4.2.0**（`backend/pom.xml:7-12`）+ Java 25（`pom.xml:22`），7 个 `@RestController`、**29 条 HTTP 端点**；controller 薄、校验手写（ADR-0003 明文不引 `spring-boot-starter-validation`，全仓 `@Valid`/`jakarta.validation` 零命中）、失败经 3 个 `basePackages` 限定的包级 advice 转换。
- 前端 `frontend/`：Next.js **16.5.1** + TypeScript 5.9.3 严格模式 + zod 4 + Vitest 5；经 ADR-0004 的**薄 BFF 逐字节透传**（`src/app/api/**/route.*`）同源消费后端，无 axios/SWR/react-query，无 codegen 依赖。
- OpenAPI 现状：**已有两份手写契约**，均 `openapi: 3.0.3` —— `contracts/home-ranking.openapi.yaml`（350 行、7 operation，已入库自 commit `440f0f9`）与 `contracts/auth.openapi.yaml`（651 行、15 operation，**从未入库**）。两份文件在 `info.description` 里自declare「wire 形状唯一出处……任何修改必须同步 `LOCKED_SHA256`」，并由 `OpenApiContractTest` / `AuthOpenApiContractTest` 做**整文件 SHA-256 快照锁**。

所以本次不是"从零引入 OpenAPI"，而是**把已有的 contract-first 资产接入机器可消费层**。这个判断决定了下面的范围与"不做什么"。

### 四个真实缺口

1. **接口范围有 7 条盲区。** 契约共 22 个 operation，全部在后端有实现（无多余项）；但反过来不成立——`GET /api/hello`、`GET /api/assistant/ping` 与**整个 `/api/tasks` 域 5 条**（`TaskController.java:32-60`）零 OpenAPI 覆盖。机制原因：两个契约测试只守"契约里含这些 path"，不守"后端所有端点都在契约里"。
2. **事实源本体不在版本控制里。** `git ls-files contracts/` 只返回 `home-ranking.openapi.yaml`；`auth.openapi.yaml` 与 `auth.api-spec.md` 是 `??` 未跟踪。而 `AuthOpenApiContractTest.locateContractsFile()` 找不到文件即 `throw new AssertionError`，前端 `lib/notice-contract.ts:18-21` 与 `notice-normalize.test.ts:191-205` 也读盘并复核哈希——**一次全新 `--recurse-submodules` 克隆必然 `make verify` 红灯**，且"改契约即 diff 评审"这道纪律对未入库文件形同虚设（没有基线可 diff）。
3. **契约是"纸面对纸面"，运行时无人对账。** 全仓无 OpenAPI 解析器、无 schema 校验器（`pom.xml` 与 `package.json` 对 `openapi|swagger|springdoc` 零命中）。运行时守卫 `AuthResponseGuardRuntimeTest` 断的是**硬编码**的 11 键黑名单，`AuthControllerTest.java:73` 的 required 键集是「逐字抄自 contracts」。已登记的直接后果（`tasks/backlog.md:40`）：`AdminAuthFilter.java:33-37` 实际产出 `{"error":"UNAUTHORIZED"}`，是 auth 契约 10 枚枚举外的**第 11 枚**，「本次实测发现……且全绿」。另有已确认的断言缺陷：`AuthOpenApiContractTest.errorCodes_areClosedSet()` 只断 9 枚码，漏 `USER_NOT_FOUND`（契约实为 10 枚）——删掉该码测试仍绿。
4. **前端类型与契约靠手抄镜像维系。** `content/top-spots.ts:2-3` 自认「手写类型的过渡偏离……codegen 落地后本文件的镜像测试被取代」；`notices.ts:96-107` 手抄 10 枚码、`notice-normalize.ts:32-40` 手抄 7 枚、`SHAPE_ORIGINS` 8 种形状里 **6 种 `contract:false`**（无契约出处，只有"代码实测出处"）。漂移已发生：`top-spots.ts:36` 注释称 limit 上限 50，而契约 `home-ranking.openapi.yaml:187-191` 与 `HomeController.java:54-57` 都是 1..20。

### 为什么现在做

`TECH_SELECTION.md` 的 **C1**（OpenAPI 为唯一接口事实源）、**C2**（CI 用 openapi-typescript 生成客户端，产物过期即构建失败）、**F4**（禁止手写接口类型与裸 fetch）是目标态，其 `:11` 规定禁止条款只能经 openspec 变更解除；`tasks/backlog.md:16` 的 `typed-api-client` 是这笔欠账的登记处。而在途 `add-frontend-auth-pages` 的唯一剩余开工门禁正是 **P-2**（是否临时豁免 F4），它需要一个"契约层能不能马上给出类型/校验"的答案才能裁决。本变更交付的正是这个答案的**前半段**：把事实源补齐、上锁、接上机器守卫——这三件事不做完，codegen 只是把漂移自动化一遍。

## What Changes

范围一句话：**补齐事实源 + 上机器守卫 + 生成可核对的文档，零产品运行时代码、零新增依赖。**

1. **补齐接口范围（29/29）**：新增 3 份契约，与既有 capability-keyed 命名一致——`contracts/task.openapi.yaml`（5 operation）、`contracts/demo-api.openapi.yaml`（1）、`contracts/ai-assistant.openapi.yaml`（1）。三份一律 `openapi: 3.0.3`，**按现状如实描述**异构形状：task 400 = `{errors:{"<字段|body>":"<中文文案>"}}`（至多一键）、task 404 = `{error:"任务不存在",taskId:回显截断 64 码点}`、字段非法为 **400**（而 auth/ranking 为 422）；assistant 503 = 单键 `{error:"助手未启用"}`、200 = `{reply}`；无 advice 覆盖处的 405/415 以 `default` 响应描述框架默认体。字段边界取自 `TaskRules.java:21-26`（title 10..200 码点、tags ≤10 个 × ≤20 码点、raw ≤1000）与 `dueDate` 的 `LocalDate` 口径。
2. **锁清单与入库**：新增 `contracts/contract.lock`（文件名 → sha256 的清单）+ `contracts/README.md`（版本基线、变更四步流程、所有权）。守卫测试遍历 `contracts/*.openapi.yaml`：无锁条目即红；并**与两份既有 Java `LOCKED_SHA256` 常量互证**（正则取常量比对清单值），使清单成为唯一新增的收口点而**不改动那两处常量**——前端 `notice-normalize.test.ts:191-205` 依赖从 Java 源码正则提取它们。`contracts/auth.openapi.yaml` 与 `auth.api-spec.md` 纳入版本控制（本变更唯一需要 git 动作的项）。
3. **契约自身合法性守卫**（`OpenApiDocumentSetTest`，用已在测试类路径的 snakeyaml 2.7，零新依赖）：全部文件版本恰为 3.0.3；`$ref` 无悬空；`operationId` 全局唯一；每个 operation 至少一个 2xx 与一个非 2xx（2xx 之外的 4xx/5xx 或 `default`）。
4. **覆盖面守卫**（`OpenApiEndpointCoverageTest`）：从 `RequestMappingHandlerMapping` 取运行时真实注册端点，模板归一（`{id}` 等）后断言 ⊆ 契约 path×method 集合；反向断言契约无多余项。此后新增 controller 而未登记契约即判红——把缺口 1 变成结构性不可能。
5. **运行时符合性对账**（backlog:40 的三段判据）：`error` 枚举 == design §2.4 矩阵、契约 `responses` 键 == design §2.1，以及**运行时可达 error 值 ⊆ 契约枚举**（后者从契约解析得出，不硬编码，故 `add-error-request-id` 日后给 `Error` 加 `request_id` 时守卫自动跟随）。已知越枚的 `UNAUTHORIZED` 以**只减不增的豁免集**收口（唯一成员、附 backlog 出处），越界新值即红，人工裁决后删该行即转严格。
6. **接口总览文档自动生成 + 过期即失败**：`contracts/index.md` 由契约解析生成（端点 × 方法 × 契约文件 × operationId × 稳态规格出处 × 锁值前缀），经 `make contract-doc` 重生成；测试在内存生成并比对已入库文件，不一致即红（C2「产物过期即构建失败」的纪律先落在文档上）。生成物禁止手工编辑（`harness/guardrails.md:14`）。
7. **命令面与治理**：新增 `make contract-check`（只跑 OpenAPI 守卫子集的快速入口）并注册进 `harness/commands.md` 与 `scripts/healthcheck.sh` 的 target 存在性清单；`make verify` 保持 `lint typecheck test` 不变（契约测试本已随 `mvn test` 跑到）。同步 `context/architecture.md`（其 `:44` 现仍写"springdoc 自动暴露与 codegen 归 backlog"）。
8. **修复两处已确认缺陷**：`errorCodes_areClosedSet` 补第 10 枚 `USER_NOT_FOUND`；`locateContractsFile()` 两处逐字复制收敛为单一测试支撑件。

## Impact

- **新增（主仓库，契约与文档）**：`contracts/task.openapi.yaml`、`contracts/demo-api.openapi.yaml`、`contracts/ai-assistant.openapi.yaml`、`contracts/contract.lock`、`contracts/README.md`、`contracts/index.md`。
- **新增（子模块 `backend/`，全部 test scope）**：`src/test/java/com/example/app/contract/` 下 `OpenApiDocumentSetTest`、`OpenApiEndpointCoverageTest`、`OpenApiLockManifestTest`、`ContractRuntimeConformanceTest`、测试支撑件与文档生成器。
- **改动（子模块 `backend/`）**：仅 `AuthOpenApiContractTest`（补漏断枚、复用定位支撑件），**不改** `LOCKED_SHA256` 常量值、**不改** `src/main/**` 任何一字节。
- **改动（主仓库文档/命令面）**：`Makefile`（`contract-doc`、`contract-check`）、`harness/commands.md`、`scripts/healthcheck.sh`、`context/architecture.md`、`tasks/backlog.md`（勾销 `typed-api-client` 的契约侧前置、登记 ranking `additionalProperties:false` 与 `UNAUTHORIZED` 裁决后续）、`README.md`（补一句指向 `contracts/index.md`——现 README 对 `/api/` 零命中）。
- **git 动作**：`contracts/auth.openapi.yaml` 与 `contracts/auth.api-spec.md` 纳入跟踪并提交；按 `AGENTS.md:49` **先子后主**（先 `backend/` 子模块内提交取稳定 sha，再主仓 `git add backend` 提交 gitlink）。本轮授权边界此前为"不动 git"，**此两项须人明确授权**。
- **依赖关系（按 `openspec/changes/README.md:27-28` 声明）**：
  - 与 `add-error-request-id` **同文件冲突**：其 design `:17-27` 要给 auth 契约 `Error` 加 `request_id` 并重算锁。本变更**不触碰两份既有契约的字节**，故两者可串行无冲突；但清单 `contract.lock` 须在其改锁后同步，**建议本变更先行**（它把清单建立起来，后续改锁只剩一处）。
  - 与 `add-frontend-auth-pages` **互补而非竞争**：其 P-2（F4 豁免）裁决可直接引用本变更的守卫层作为"过渡偏离可被机器看护"的依据；其 tasks 2.1/2.2（手写 `auth-types.ts` + 镜像测试）仍按原计划走，codegen 落地时一并退役。本变更**不代为裁决 P-2**。
  - 与 `add-user-authentication`：无代码交集；其 §7.4 人工签名/归档是本变更 tasks §6 严格化的软前置（`UNAUTHORIZED` 裁决归属其 design §2.4）。
- **性能**：运行时零影响——不加 filter/interceptor/校验中间件，不改 `pom.xml`（jar 体积不变）、不改 `package.json`；请求路径上一行代码都没变。测试侧新增成本为解析 4 份 yaml（约 1500 行，毫秒级）与复用既有 `@SpringBootTest(RANDOM_PORT)` 上下文配置（刻意与 `AuthResponseGuardRuntimeTest` 同注解以命中 Spring 上下文缓存，不新起容器），`make test-unit` 的 <60s 目标须实测保持。
- **安全**：不新增任何对外 HTTP 面（无 `/v3/api-docs`、无 Swagger UI）；契约内容受既有纪律约束——不含堆栈、SQL、类名、内部路径、真实凭据（`auth.openapi.yaml:474` 的 `Error` 描述口径），`UserPublic` 出参白名单守卫不变；锁清单即契约完整性防线（静默改契约即红）。前端类型生成期须处理的 `id` 精度问题（backlog:48）不在本变更引入。

## Out of Scope

- **`springdoc-openapi` 运行时生成与 Swagger UI/Redoc 在线文档**。实测 `~/.m2` 无 `org/springdoc/` 任何构件，但 Maven Central 与 npm registry 当前可达（本变更 propose 期实测 `maven=200`、`npmjs=200`）——**障碍不是网络，而是事实源归属**：springdoc 的生成物若成为新出处，两份手写契约及其两道锁即被架空（这正是 `backlog.md:16` 要求"springdoc 接线后须以该 yaml 为基准做 diff 收敛"的原因）；且它难以原样复现现状 wire（ranking/task 出参是 `ResponseEntity<String>`/`JsonNode` 预序列化，springdoc 只能推出 `string`；auth 的 snake_case 靠 `tools.jackson` 的 `@JsonNaming` 逐 record 挂载，`AuthDtos.java:28-33` 记录过一次静默失效事故）。它同时引入运行时依赖与一个需按 profile 关闭的公开文档端点——独立 change 处理。
- **`openapi-typescript` 客户端代码生成**（C2/F4 的落地点）。它替换 `frontend/src/lib/api.js`、改写 `add-frontend-auth-pages` 的 tasks 2.1/2.2、需新增 npm 依赖并改 lockfile（`guardrails.md:13` 依赖须走 change），且其消费方在途未开工。本变更把它的**前置与接口**钉死（清单、守卫、失效方向"契约变更而前端类型未同步即红"），落地归 `typed-api-client`。
- **归一 5 种异构错误响应形状**（`{error,detail}` / `{errors:{...}}` / `{error,taskId}` / 单键 `{error}` / 框架默认体）。这是 ADR-0008 登记的既有事实，属行为变更，须独立 change；本变更的契约**如实描述现状**，不承担"顺手改一致"的诱惑。
- **引入 `spring-boot-starter-validation` 或请求体强制校验（enforcement）**。ADR-0003 已裁决手写；把契约变成逐请求的强制拦截会改变线上拒绝行为并引入每请求开销，超出"集成"边界。本变更交付的是**对账（verification）**。
- **修改 `contracts/auth.openapi.yaml` / `home-ranking.openapi.yaml` 的字节**（含给 ranking `Error` 补 `additionalProperties: false` 的不对称）：留作 backlog 后续，避免与 `add-error-request-id`、`add-user-authentication` 对同一文件的在册主张相互踩踏。
- **CI 流水线**（`backlog.md:9`，仓内目前无任何 CI）：`contract-check` 提供可被 CI 直接调用的入口，但流水线本身不在本变更。
