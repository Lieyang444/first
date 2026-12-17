# openapi-contracts

## Purpose

让 `contracts/` 下的 OpenAPI 文档集成为可被机器消费的接口事实源：接口范围全覆盖、文档集自身合法、完整性有锁清单守卫、运行时响应与契约互相对账、总览文档由契约生成且过期即失败；同时这道集成层不得进入请求处理路径、不得新增对外 HTTP 面。

## ADDED Requirements

### Requirement: 后端全部 HTTP 端点均有契约出处

`contracts/` 的 OpenAPI 文档集合 SHALL 覆盖后端运行时注册的每一条 HTTP 端点（method 与路径模板逐条对应），且 SHALL NOT 含后端不存在的多余 operation。该覆盖关系 SHALL 由一道守卫测试从 `RequestMappingHandlerMapping` 的实际端点集合与文档集解析出的 path×method 集合双向比对得出，SHALL NOT 依赖人工维护的端点清单。

#### Scenario: 新增端点未登记契约即判红

- **WHEN** 在任一 `@RestController` 上新增一条端点并使其被 Spring 注册，而 `contracts/` 下任何文档都未声明该 method 与该路径模板
- **THEN** 覆盖面守卫测试失败，失败信息指出缺失的 `METHOD /path` 与其所属 controller
- **AND** 补齐对应契约条目（并同步锁清单）后该测试转绿

#### Scenario: 当前接口范围全覆盖

- **WHEN** 对当前后端跑覆盖面守卫
- **THEN** 断言集合大小为 29 条端点（7 个 controller），且此前无契约出处的 `GET /api/hello`、`GET /api/assistant/ping` 与 `/api/tasks` 域 5 条端点各自命中一个 operation
- **AND** 反向比对无"契约有、后端无"的项

### Requirement: 文档集版本单一且结构自洽

`contracts/` 下每份 `*.openapi.yaml` SHALL 声明同一 OpenAPI 版本 `3.0.3`；文档集 SHALL 结构自洽——所有 `$ref` 可解析、全局 `operationId` 唯一、每个 operation 至少声明一个 2xx 响应与一个非 2xx 响应（4xx/5xx 或 `default`）。该自洽性 SHALL 由真实 YAML 解析得出，SHALL NOT 以字符串包含代替解析。

#### Scenario: 混入异版本即判红

- **WHEN** 任一契约文件的 `openapi:` 值不是 `3.0.3`（例如新文件误写 `3.1.0`）
- **THEN** 文档集守卫失败并指明文件名与实际版本，且提示本仓版本基线的出处

#### Scenario: 结构缺陷逐项可定位

- **WHEN** 某契约含悬空 `$ref`、重复的 `operationId`，或某 operation 只声明 200 而无任何失败响应
- **THEN** 文档集守卫分别报出该文件与该项缺陷（悬空引用路径 / 重复的 operationId 值 / 缺失败响应的 `METHOD /path`）

### Requirement: 契约文件完整性由锁清单统一守卫

每份契约文件的内容完整性 SHALL 由单一清单 `contracts/contract.lock`（文件名到整文件 SHA-256 的映射）守卫：新增契约文件而清单无对应条目、或文件字节与清单值不符，SHALL 判红。清单 SHALL 与既有 `OpenApiContractTest.LOCKED_SHA256`、`AuthOpenApiContractTest.LOCKED_SHA256` 两处常量互证一致，且这两个常量 SHALL 保持原位与原值（前端跨语言复核从 Java 源码正则提取它们）。全部契约文件与派生视图 SHALL 处于版本控制之下。

#### Scenario: 改契约而不同步清单即判红

- **WHEN** 修改任一契约文件的任意一个字节而不改 `contracts/contract.lock`
- **THEN** 锁清单守卫失败，失败信息给出该文件的期望值与实测值，并指明"变更即 diff 评审"的同步流程出处

#### Scenario: 清单与既有快照锁互证

- **WHEN** 清单中 `auth.openapi.yaml` 或 `home-ranking.openapi.yaml` 的条目值与对应 Java 测试里的 `LOCKED_SHA256` 常量不相等
- **THEN** 守卫失败并指出两者不一致，即使该文件内容恰好等于其中一方的值

#### Scenario: 干净克隆可跑通契约守卫

- **WHEN** 从版本控制做一次干净检出并在该工作树运行契约守卫测试
- **THEN** 不因契约文件缺失而报 `AssertionError`（事实源本体及其派生视图均已入库），认证与榜单两道契约测试均可执行

### Requirement: 运行时响应与其契约出处对账

后端在运行时实际产出的错误响应，其 `error` 码取值 SHALL 是其所属契约 `Error.error` 枚举的子集，其响应体键集 SHALL 与该 operation 声明的 `required` 与 `properties` 一致；对账所需的枚举与键集 SHALL 在测试执行时从契约文件解析得出，SHALL NOT 硬编码于测试源码。已知越出枚举的运行时码 SHALL 以显式豁免集表达，该集合 SHALL 只减不增。

#### Scenario: 越枚的新错误码即判红

- **WHEN** 任一 advice 或过滤器实际返回一个不在其契约枚举内、且不在豁免集内的 `error` 值
- **THEN** 对账测试失败并列出该值、产生它的端点与其契约出处
- **AND** 豁免集当前恰含唯一成员 `UNAUTHORIZED`（`/api/admin/*` 的 401，由 `AdminAuthFilter` 直写），出现第二个成员即判红

#### Scenario: 契约演进时守卫自动跟随

- **WHEN** 契约的 `Error` 白名单新增第三个键 `request_id`（如在途 `add-error-request-id` 落地）并同步锁值
- **THEN** 键集对账断言随契约解析结果一同放宽，无需修改测试源码即保持有效；反向地，若运行时未产出契约 required 的键则判红

#### Scenario: 纸面口径三方一致

- **WHEN** 对账文档集的 `Error.error` 枚举与 `add-user-authentication` design §2.4 的码×状态矩阵、以及契约各 operation 的 `responses` 键与 design §2.1 的矩阵
- **THEN** 三者逐值相等；若某一方被单点修改则判红（此为 `tasks/backlog.md:40` 登记的前两段判据）

### Requirement: 接口总览文档由契约生成且过期即失败

`contracts/index.md` SHALL 由 `contracts/` 文档集解析生成，内容为端点 × 方法 × 所属契约文件 × operationId × 稳态规格出处 × 锁值前缀的总览；它 SHALL NOT 被手工编辑。生成物与文档集的同步关系 SHALL 由一道测试以"内存生成后与入库文件比对"维护，不一致即判红；重新生成 SHALL 经注册的 `make contract-doc` 命令。

#### Scenario: 改契约未重生成文档即判红

- **WHEN** 新增或修改任一契约条目而不重新生成 `contracts/index.md`
- **THEN** 该测试失败并指出总览与文档集的具体差异行

#### Scenario: 生成过程无副作用

- **WHEN** 全量测试运行（`make test-unit`）执行到该比对测试
- **THEN** 无任何文件被写入或修改（生成器只返回字符串，写盘仅发生在 `make contract-doc` 显式调用时）

### Requirement: 集成层不进入请求处理路径且不新增对外面

本能力 SHALL 完全落在测试与构建期：SHALL NOT 新增 filter、interceptor、`@ControllerAdvice`、`@RequestMapping` 或任何 `src/main/**` 运行时代码；SHALL NOT 新增后端或前端依赖；SHALL NOT 暴露 `/v3/api-docs`、Swagger UI 或其他文档端点。契约文本 SHALL NOT 含堆栈、SQL、类名、内部路径或真实凭据。

#### Scenario: 无新增运行时面

- **WHEN** 本变更全部实施完成后检查后端与前端依赖清单及运行时注册的 handler 集合
- **THEN** `backend/pom.xml` 与 `frontend/package.json` 的 dependencies 与 devDependencies 与本变更前逐行相同；覆盖面守卫断言的端点集合仍为原有 29 条，不含文档端点

#### Scenario: 契约不泄露内部细节

- **WHEN** 扫描全部契约文件的描述性文本
- **THEN** 不含 `Exception` 类名、SQL 语句、绝对或相对内部路径、真实邮箱或凭据样例；auth 域出参白名单守卫（`AuthResponseGuardRuntimeTest`、`AuthResponseGuardArchitectureTest`）保持通过
