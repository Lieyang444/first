# add-openapi-integration 实施清单

状态：propose 骨架，获批后按 TDD 逐条实施并勾选（每条附验证证据）。约定：实现类任务前先写失败测试并**观察到红灯输出**；`make verify` 红灯下不叠加改动；勾 6.5 之前不得宣称完成。

## §0 前置

- [ ] 0.1 记录实施前基线：`make test-unit` 墙钟耗时、`make verify` exit 码、`sha256sum contracts/*.openapi.yaml` 两个当前锁值，写入本文件末尾"基线"小节（用于 D-10 的性能承诺与后续比对）。
- [ ] 0.2 向人请求两项授权并记录裁决原文：① `contracts/auth.openapi.yaml` + `contracts/auth.api-spec.md` 纳入版本控制并提交；② 本轮允许 git 提交且按 `AGENTS.md:49` 先子后主。未获授权则 §7.4 与提交类动作全部停在待办，不得自行提交。

## §1 契约读取支撑件与锁清单

- [ ] 1.1 RED：写 `OpenApiLockManifestTest`，断言 `contracts/` 下每份 `*.openapi.yaml` 在 `contracts/contract.lock` 有对应条目且值等于实测 `sha256sum`，并断言清单里 `auth.openapi.yaml`/`home-ranking.openapi.yaml` 两条与两份 Java 测试里的 `LOCKED_SHA256` 常量逐字符相等。跑 `mvn -B -f backend/pom.xml test -Dtest=OpenApiLockManifestTest`，观察"清单文件不存在"红灯。
- [ ] 1.2 GREEN：新增 `contracts/contract.lock`（四→五条目按 §2 递增，先两份既有契约）与 `ContractFiles.java` 测试支撑件（向上定位 `contracts/`、读取清单、算 sha），复跑转绿。记录耗时。
- [ ] 1.3 判据加固：临时改一个契约字节 → 复跑须红且失败信息含期望/实测两个 sha；改回后须绿（证据贴失败-通过两条输出，不留任何契约字节改动）。

## §2 补齐接口范围（29/29）

- [ ] 2.1 逐字段核对 task 域真值：读 `Task.java`、`CreateTaskRequest.java`、`TaskController.java`（含 `TaskListView`、PATCH 的裸 `JsonNode`）、`TaskRules.java:21-26`、`TaskApiAdvice.java`，把 `Task`/`TaskListView`/`CreateTaskRequest` 的字段名、类型、可空性、边界与 400/404 两种形状整理成对照表，附在本 task 勾选行后作为契约依据（禁止凭 design §2 表格记忆书写）。
- [ ] 2.2 RED：给 `OpenApiDocumentSetTest`（§3 建立）与覆盖面守卫补 task 域断言前，先写 `contracts/task.openapi.yaml` 的**判据测试**——断 5 个 operation、201/204 成功码、400 的 `{errors}` 至多一键、404 的 `{error,taskId}` 两键、title 10..200 与 tags ≤10×≤20 的边界。观察文件不存在红灯。
- [ ] 2.3 GREEN：写 `contracts/task.openapi.yaml`（`openapi: 3.0.3`、全 schema `additionalProperties: false`、按现状如实描述、`operationId` 全局唯一），同步 `contract.lock`，复跑转绿。
- [ ] 2.4 同 2.2/2.3 的方式补 `contracts/demo-api.openapi.yaml`（1 operation：200 `{message}`；405/415/404 以 `default` 描述框架默认体）与 `contracts/ai-assistant.openapi.yaml`（1 operation：200 `{reply}`；503 **单键** `{error}`，`example` 取实测文案）。两份均先红灯后绿灯，并各自入清单。
- [ ] 2.5 复核 5 份契约的 `info.description` 与既有两份同构（自任 wire 出处 + 改契约须同步锁的口径），并确认未触碰 `auth.openapi.yaml`/`home-ranking.openapi.yaml` 任一字节（`git diff --stat` 为空的证据）。

## §3 文档集合法性守卫

- [ ] 3.1 RED：写 `OpenApiDocumentSetTest`（snakeyaml 解析，不开 Spring 上下文）——断言全部文件 `openapi == "3.0.3"`、`$ref` 全部可解析、全局 `operationId` 唯一、每个 operation ≥1 个 2xx 且 ≥1 个非 2xx（4xx/5xx 或 `default`）。先用一条内联构造的反例（如临时注入 `3.1.0` 文本）验证各判据真的会红，再删除反例。
- [ ] 3.2 GREEN：以解析实现（`ContractFiles` + snakeyaml `SafeConstructor`）让 5 份真契约全绿；记录解析耗时（应 <50ms）。
- [ ] 3.3 判据加固：故意在某个测试资源里放一个悬空 `$ref` 与重复 `operationId`（放测试自身 fixture，不改契约），确认失败信息分别能定位文件名与具体缺陷；断言"版本混用"场景（新增一份 3.1 文件的 fixture）判红。

## §4 覆盖面守卫

- [ ] 4.1 上下文口径确认：写 `OpenApiEndpointCoverageTest` 前，先验证测试上下文已装配 auth 两条类级条件（`auth.code.secret` 在测试配置里存在），否则 `RequestMappingHandlerMapping` 少 15 条端点会造成"契约多余项"误判——把实测的端点总数打印出来作为证据。
- [ ] 4.2 RED：从 `RequestMappingHandlerMapping` 取端点（method + 路径模板，模板变量名归一为 `{var}`），与文档集解析出的 path×method 集合双向比对；先只跑现状，观察恰有 7 条缺失的红灯（`/api/hello`、`/api/assistant/ping`、`/api/tasks` ×5）——这条红灯是 §2 的机器验收单。
- [ ] 4.3 GREEN：§2 完成后复跑，断言 29 条端点全覆盖、反向无多余项；并加一条"新增未登记端点即红"的自证（在测试内部构造一个合成端点条目加入运行时集合，断言比对失败）。
- [ ] 4.4 性能复验：确认本类与 `AuthResponseGuardRuntimeTest` 命中同一 Spring TestContext 缓存（打印上下文 id 或复用证据），记录 `make test-unit` 新耗时并与 0.1 基线对比，退化超 15s 须回来调整（合并上下文或改 webEnvironment）。

## §5 运行时与契约对账

- [ ] 5.1 纸面三方一致（backlog:40 前两段）RED→GREEN：解析契约 `Error.error` 枚举与 `add-user-authentication` design §2.4 矩阵逐值比对；解析各 operation `responses` 键与 design §2.1 矩阵逐值比对。design 文本按锚点解析（锚点唯一性断言，仿 `notice-contract.ts:26-28` 的"恰好命中 1 处"口径），任一方单改即红。
- [ ] 5.2 运行时枚举对账 RED→GREEN：向真实端点发出足以触发各失败分支的请求（auth 401/422/429/409/423 至少各一次、ranking 401/404/422、task 400/404、assistant 503），收集实际 `error` 值，断言 ⊆ 契约枚举 ∪ 豁免集；豁免集 SHALL 恰含唯一成员 `UNAUTHORIZED`（附 `AdminAuthFilter.java:33-37` 与 `backlog.md:40` 出处），出现第二个成员即红。贴出实测收集到的码集合。
- [ ] 5.3 键集对账：断言各失败响应体的键集 ⊆ 所属 operation 声明的 `properties`、且 ⊇ 契约 `required`；断言当前 auth 错误体恰 `{error, detail}` 两键，并在测试注释注明"在途 `add-error-request-id` 加 `request_id` 后本断言随契约放宽、无需改测试"（用一条 fixture 演示放宽路径有效）。
- [ ] 5.4 `CONTRACT_STRICT=1` 路径：验证置位时豁免集失效、`UNAUTHORIZED` 使测试判红（证明豁免是真的口子而非死代码），并确认默认关闭。

## §6 总览文档生成

- [ ] 6.1 RED：写 `OpenApiIndexTest` + 生成器（返回字符串、无写盘），断言生成结果与入库 `contracts/index.md` 逐行相等；先在文件缺失状态下观察红灯。
- [ ] 6.2 GREEN：实现生成（端点 × 方法 × 契约文件 × operationId × 稳态规格出处 × 锁值前缀 8 位），生成首版 `contracts/index.md` 并入库。
- [ ] 6.3 过期即失败自证：给某 operation 加一个描述字符（临时改契约）→ 复跑须红并指出差异行 → 撤销改动须绿；并证明测试运行期间无文件被写入（`git status --short contracts/` 前后一致）。
- [ ] 6.4 `README.md` 增一行指向 `contracts/index.md` 的接口总览入口（当前 README 对 `/api/` 零命中）。

## §7 命令面、治理与缺陷修复

- [ ] 7.1 新增 `make contract-check`（只跑 OpenAPI 守卫测试子集的快速入口）与 `make contract-doc`（唯一写盘路径，内部 `contract.write=true`），在 `harness/commands.md` 注册表补两行；`make verify` 定义保持不变（附 diff 证据说明未改 `verify`）。
- [ ] 7.2 `scripts/healthcheck.sh` 的 target 存在性清单补 `contract-check`（当前清单 8 项），跑 `make healthcheck` 须 0 WARN 0 FAIL。
- [ ] 7.3 写 `contracts/README.md`：版本基线 3.0.3 及其理由（D-9）、契约变更四步流程、5 份契约与 capability 的对应所有权、锁互证口径（清单 ← Java 常量）、"生成物禁止手改"（`guardrails.md:14`）。
- [ ] 7.4 契约入库（依赖 0.2 授权）：`git add contracts/` 后 `git status --short contracts/` 无 `??`；一次干净检出的等价复验（临时工作树或移开契约目录后复跑契约守卫须红、恢复后须绿）以证明"干净克隆必红"已被消除。
- [ ] 7.5 修已确认缺陷 A：`AuthOpenApiContractTest.errorCodes_areClosedSet()` 补第 10 枚 `USER_NOT_FOUND`；先证"删掉该码测试仍绿"（临时 fixture 或反向断言），修后证"删码即红"。**不得改 `LOCKED_SHA256` 常量值。**
- [ ] 7.6 修已确认缺陷 B：`AuthOpenApiContractTest.locateContractsFile()` 与 `OpenApiContractTest.locateContractsFile()` 的逐字复制收敛为 `ContractFiles` 单一实现，两处调用点改造后复跑两类测试须绿（前端跨语言复核须仍绿——它正则读的是 `LOCKED_SHA256` 常量所在源码文本）。
- [ ] 7.7 `context/architecture.md` 同步：`:44` 那句"springdoc 自动暴露与 openapi-typescript codegen 归 backlog"须改为实现真值（5 份契约 + 清单 + 5 类守卫已就位；springdoc/codegen 仍是 backlog 的表述保留但须准确）；出现"计划/应该"描述既有能力的措辞即违规。
- [ ] 7.8 `tasks/backlog.md` 同步：`typed-api-client`（`:16`）补注契约侧前置已就位及剩余范围；登记后续两项——ranking `Error` 缺 `additionalProperties: false` 的不对称、`UNAUTHORIZED` 越枚的人工裁决（`:40` 的第三段判据已由 §5.2 收口，裁决后删豁免行）；`assert-contract-error-enum-matches-spec` 标注已落地范围。

## §8 收口

- [ ] 8.1 `npx openspec validate add-openapi-integration --strict` 通过（贴输出）。
- [ ] 8.2 `make verify` exit 0（后端全量 + 前端 262 用例均须绿；`make test-unit` 新耗时写入本文件）。
- [ ] 8.3 `make contract-check` 单独入口全绿；`make healthcheck` 0 WARN 0 FAIL。
- [ ] 8.4 以 `specs/openapi-contracts/spec.md` 的 13 个 Scenario 为验收单逐条贴证据（含"无新增依赖"的 `pom.xml`/`package.json` diff 为空证据、"无新增 HTTP 面"的端点集合证据）。
- [ ] 8.5 提交顺序执行并记录 sha：**先** `backend/` 子模块内提交（Conventional Commits，subject 含 `add-openapi-integration`）取稳定 sha，**再**主仓提交契约/文档/命令面与 gitlink（依赖 0.2 授权）。
- [ ] 8.6 写会话检查点 `tasks/sessions/2026-12-16-add-openapi-integration.md`（当前位置、锁值表、未决裁决、下一步）。

## §9 人工裁决与签名（AI 不得代签）

- [ ] 9.1 `UNAUTHORIZED` 越枚的处置裁决（改 `AdminAuthFilter` 用册内码，还是并入 design §2.4 成为第 11 枚）——影响 §5.2 豁免集能否删除；由人裁决并在本行末写 `裁决：<结论> / reviewed by <名字>`。
- [ ] 9.2 本变更新增 5 份契约的"如实冻结异构形状"确认（即接受把 task 400/404 异构形状、assistant 单键 503 写为契约承诺），须由具备 API 设计经验的成员在本行末追加 `reviewed by <名字>` 后方可勾选（`TECH_SELECTION.md:11` 禁止条款边界 + `harness/guardrails.md` 规格冲突须仲裁）。

## 基线（0.1 填写）

- `make test-unit` 耗时：待填
- `make verify` exit：待填
- `sha256sum contracts/home-ranking.openapi.yaml`：待填
- `sha256sum contracts/auth.openapi.yaml`：待填
