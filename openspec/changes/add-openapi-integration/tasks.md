# add-openapi-integration 实施清单

状态：propose 骨架，获批后按 TDD 逐条实施并勾选（每条附验证证据）。约定：实现类任务前先写失败测试并**观察到红灯输出**；`make verify` 红灯下不叠加改动；勾 6.5 之前不得宣称完成。

## §0 前置

- [ ] 0.1 记录实施前基线：`make test-unit` 墙钟耗时、`make verify` exit 码、`sha256sum contracts/*.openapi.yaml` 两个当前锁值，写入本文件末尾"基线"小节（用于 D-10 的性能承诺与后续比对）。
- [ ] 0.2 向人请求两项授权并记录裁决原文：① `contracts/auth.openapi.yaml` + `contracts/auth.api-spec.md` 纳入版本控制并提交；② 本轮允许 git 提交且按 `AGENTS.md:49` 先子后主。未获授权则 §7.4 与提交类动作全部停在待办，不得自行提交。

## §1 契约读取支撑件与锁清单

- [x] 1.1 RED：写 `OpenApiLockManifestTest`，断言 `contracts/` 下每份 `*.openapi.yaml` 在 `contracts/contract.lock` 有对应条目且值等于实测 `sha256sum`，并断言清单里 `auth.openapi.yaml`/`home-ranking.openapi.yaml` 两条与两份 Java 测试里的 `LOCKED_SHA256` 常量逐字符相等。跑 `mvn -B -f backend/pom.xml test -Dtest=OpenApiLockManifestTest`，观察"清单文件不存在"红灯。
  - 红灯证据（改动前基线：`mvn -o -B -f backend/pom.xml -q test-compile` exit 0，wall 5.074s，故红灯可归因于本改动）：`Tests run: 3, Failures: 2, Errors: 0` → `java.lang.AssertionError: 锁清单不存在：…/contracts/contract.lock（tasks 1.2 待落地；格式为每行 '<sha256>  <basename>'）`，位置 `OpenApiLockManifestTest.java:44` 与 `:59`；第三条纯函数自证用例当时已绿（它不依赖盘上文件）。BUILD FAILURE，wall 16.5s。
- [x] 1.2 GREEN：新增 `contracts/contract.lock`（四→五条目按 §2 递增，先两份既有契约）与 `ContractFiles.java` 测试支撑件（向上定位 `contracts/`、读取清单、算 sha），复跑转绿。记录耗时。
  - 绿灯证据：`Tests run: 3, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS`，Maven `Total time: 5.370 s`（外部 wall 7.249s）。
  - 零手抄：清单由 `cd contracts && sha256sum *.openapi.yaml > contract.lock` 生成，`sha256sum -c contract.lock` 5 行全 `OK`（exit 0）。刻意**不含注释行**——`#` 注释会让 `sha256sum -c` 报 improperly formatted、失去这条独立复核手段；同步纪律改由测试失败信息 + `contracts/README.md`（task 7.3）承载。
  - 偏离①（数量）：本条写"先两份既有契约"，但 1.1 判据原文是"每份 `*.openapi.yaml` 都要有条目"。实测 `contracts/` 现有 **5** 份（多出 `attractions`/`city`/`posts` 三份，系 §2 计划外新增），按两份写会令守卫自红。故清单一次落 5 条，以判据字面为准。
  - 偏离②（互证范围）：规格只点名 auth、home-ranking 两处 Java 常量，另把同机制的第三处 `city/CityOpenApiContractTest.java:35` 一并纳入交叉互证（加严，未改任何常量文本）。三处常量与当前文件字节逐字符相符，互证零冲突。
  - 披露：`contract.lock` 取的是当前工作树字节，即把他人在途的 `home-ranking`/`posts` 哈希写进锁（锁语义＝"变更即 diff 评审"）。`home-ranking` 因常量被同批在制品同步更新而自洽；`posts` 无 Java 常量故无第三方向互证。`contract.lock` 本身尚未入库（依赖 0.2 授权）。
- [x] 1.3 判据加固：临时改一个契约字节 → 复跑须红且失败信息含期望/实测两个 sha；改回后须绿（证据贴失败-通过两条输出，不留任何契约字节改动）。
  - 选 `city.openapi.yaml`（tracked 且 clean，复原可用 git 自证）。`cp` 备份后 `printf '\n' >>` 制造一字节漂移：`Tests run: 3, Failures: 1` → `city.openapi.yaml 哈希漂移 清单值=75ec77ad…773219 实测=f1687f8f84af99165d241043d995d6577d8a9a737a0ceb1c71ea7eb56a6ea22c；改契约必须同步 contract.lock（变更即 diff 评审）：openspec/changes/add-openapi-integration/specs/openapi-contracts/spec.md`。两个 sha 均在失败信息内。
  - 复原后：实测回到 `75ec77ad…773219`、`git diff --stat contracts/city.openapi.yaml` 为空、`git status --porcelain contracts/` 与漂移前逐项一致（仅 ` M home-ranking`/` M posts`/`?? attractions`/`?? contract.lock`）。无任何契约字节改动残留。
  - 交叉守卫（判据③）当时未连带变红是设计使然：它比对「清单 ↔ Java 常量」，字节漂移不在其路径上。常量↔清单↔实测字节构成三段链，任一环节单独分叉分别由 ①/①+③/③ 捕获；三处同时改则视为一次经评审的锁更新，符合锁语义。
  - 补判据③自身的可观测红灯（上条只论证了「应当在什么时候红」，没证明「它真的会红」）：把「清单 ↔ Java `LOCKED_SHA256`」的比对从 for 循环内联断言抽成纯函数 `snapshotLockProblems(manifest, javaLocks, javaLockSources)`，并加常驻反例 `snapshotLockProblems_selfProof_divergenceAndMissingEntryBothTurnRed` —— 反例1 只在清单侧改一个值，断言失败信息同时带出 `清单值=`/`常量值=` 与**该 Java 源码路径**和 `SYNC_RULE`；反例2 让清单缺该契约条目，断言含 `缺少清单条目` + 源码路径；正例（两侧逐字相等）断言问题集为空，证明不是恒红。本测试自身文件在子仓为 `??`、归本变更所有，故变异可在此文件做。
    - 绿灯：`mvn -o -B -f backend/pom.xml test -Dtest=OpenApiLockManifestTest` → `Tests run: 4, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS`，Maven `Total time: 13.922 s`（原为 3 条用例）。
    - 变异自证：在本类 `snapshotLockProblems` 声明后插入一行 `if (true) return problems; // MUTATION` 短路真实比对 → `Tests run: 4, Failures: 1`，唯一失败正是 `snapshotLockProblems_selfProof_divergenceAndMissingEntryBothTurnRed(OpenApiLockManifestTest.java:80)`，另 3 条保持绿（证明短路只打到判据③，没牵连其余）。
    - 复原：`cp` 回备份后 `diff -q` 逐字一致、`grep -c MUTATION` = 0，复跑 `Tests run: 4, Failures: 0, Errors: 0` / `BUILD SUCCESS`。
    - 真文件侧实测（把规格 THEN 第三子句「即使该文件内容恰好等于其中一方的值」从「`snapshotLockProblems` 签名不读文件字节」的结构性保证换成观测证据）：**只改 `contract.lock` 里 `auth.openapi.yaml` 一行的末位十六进制字符**（`…9470`→`…947f`；`diff` 与逐字符比对均为「全文件 436 字节、仅 1 行、仅 1 字符」），契约文件字节完全不动，故 auth 实测仍逐字等于 `AuthOpenApiContractTest.LOCKED_SHA256`——即构造出「文件内容恰好等于常量那一方的值、而清单值 ≠ 常量值」。跑 `-Dtest='OpenApiLockManifestTest,AuthOpenApiContractTest'` → `Tests run: 9, Failures: 2`：`lockManifest_crossChecksExistingJavaSnapshotLocks(OpenApiLockManifestTest.java:64)` 判红于 `auth.openapi.yaml 两套锁分叉 清单值=…947f 常量值=…9470（常量在 backend/src/test/java/com/example/app/auth/AuthOpenApiContractTest.java）`（同时带出两个值、常量所在源码路径与 `SYNC_RULE` 出处）；`lockManifest_coversEveryContractFile_matchesMeasuredSha_andHasNoRedundantEntry(:55)` 连带判红于 `哈希漂移 清单值=…947f 实测=…9470`。同一批里 `AuthOpenApiContractTest` `Tests run: 5, Failures: 0` **保持绿**——文件哈希快照锁锁的是文件字节、不读清单，证明三处锁各司其职且 lock 侧单独分叉必被互证判据捕获（Maven `BUILD FAILURE`，wall 7.5s）。
    - 该实验复原：`cp /tmp/contract.lock.bak` 后 `diff -q` 逐字一致、`sha256sum -c contract.lock` 5 行全 `OK`、复跑 `-Dtest=OpenApiLockManifestTest` → `Tests run: 4, Failures: 0, Errors: 0` / `BUILD SUCCESS`（wall 7.7s）；`git status --short contracts/contract.lock` 仍是原本 `??`（未入库，故复原不经 git，改由 `diff -q` + `sha256sum -c` 双向自证）。

## §2 补齐接口范围（29/29）

- [ ] 2.1 逐字段核对 task 域真值：读 `Task.java`、`CreateTaskRequest.java`、`TaskController.java`（含 `TaskListView`、PATCH 的裸 `JsonNode`）、`TaskRules.java:21-26`、`TaskApiAdvice.java`，把 `Task`/`TaskListView`/`CreateTaskRequest` 的字段名、类型、可空性、边界与 400/404 两种形状整理成对照表，附在本 task 勾选行后作为契约依据（禁止凭 design §2 表格记忆书写）。
- [ ] 2.2 RED：给 `OpenApiDocumentSetTest`（§3 建立）与覆盖面守卫补 task 域断言前，先写 `contracts/task.openapi.yaml` 的**判据测试**——断 5 个 operation、201/204 成功码、400 的 `{errors}` 至多一键、404 的 `{error,taskId}` 两键、title 10..200 与 tags ≤10×≤20 的边界。观察文件不存在红灯。
- [ ] 2.3 GREEN：写 `contracts/task.openapi.yaml`（`openapi: 3.0.3`、全 schema `additionalProperties: false`、按现状如实描述、`operationId` 全局唯一），同步 `contract.lock`，复跑转绿。
- [ ] 2.4 同 2.2/2.3 的方式补 `contracts/demo-api.openapi.yaml`（1 operation：200 `{message}`；405/415/404 以 `default` 描述框架默认体）与 `contracts/ai-assistant.openapi.yaml`（1 operation：200 `{reply}`；503 **单键** `{error}`，`example` 取实测文案）。两份均先红灯后绿灯，并各自入清单。
- [ ] 2.5 复核 5 份契约的 `info.description` 与既有两份同构（自任 wire 出处 + 改契约须同步锁的口径），并确认未触碰 `auth.openapi.yaml`/`home-ranking.openapi.yaml` 任一字节（`git diff --stat` 为空的证据）。

## §3 文档集合法性守卫

- [x] 3.1 RED：写 `OpenApiDocumentSetTest`（snakeyaml 解析，不开 Spring 上下文）——断言全部文件 `openapi == "3.0.3"`、`$ref` 全部可解析、全局 `operationId` 唯一、每个 operation ≥1 个 2xx 且 ≥1 个非 2xx（4xx/5xx 或 `default`）。先用一条内联构造的反例（如临时注入 `3.1.0` 文本）验证各判据真的会红，再删除反例。
  - 落地：`backend/src/test/java/com/example/app/contract/OpenApiDocumentSetTest.java`（新增，未启 Spring；`Yaml(new SafeConstructor(new LoaderOptions()))` 真解析，满足规格 `spec.md:27` 的「SHALL NOT 以字符串包含代替解析」）。判据五条＝可解析 / 版本须为**字符串** `"3.0.3"`（`openapi: 3.1` 会被 YAML 读成 `Double`，故类型与值同断）/ `$ref` 可解析且禁跨文件远程 / 全局 `operationId` 唯一 / 每操作 ≥1 个 2xx 且（≥1 个 4xx·5xx·`default` 或恰为单个无 `content` 的 204）。
  - 偏离①（反例常驻不删）：口径要求"临时注入反例…再删除反例"，实际把反例**常驻**为 `everyCriterion_turnsRedOnItsOwnFixture_andStaysGreenOnACleanOne`，每条判据各配一个反例 + 一个正例（正例证不是恒红）。理由：一次性反例删掉后，判据退化（被后人改成恒真）就再无人发现；常驻自证与同包 `OpenApiLockManifestTest` 的 `_selfProof_` 同一取向，且不碰 `contracts/` 下的他人在制哈希锁。
  - 真·临时注入证据（对齐口径字面：对本测试自身文件做定点变异——该文件 untracked、归本变更所有；跑完逐字复原）：
    - 变异 C（删掉 `KNOWN_PARSE_DEFECTS` 里 `posts` 条目 → 模拟"解析不了的契约未登记"）：`mvn exit=1`，`documentSet_…:117 Expecting empty but was: ["posts.openapi.yaml 不是合法 YAML：mapping values are not allowed here（第 77 行第 36 列）offending: summary: 创建文章（需 Authorization: Bearer <access>）；…"]` → 判据①「未登记即判红、且能定位文件/行列/源码」有牙。
    - 变异 B（`exemptionsFor` 强制返回空集 → 模拟豁免失效）：`mvn exit=1`，2 条失败，主守卫报 `auth.openapi.yaml POST /api/auth/logout 只声明成功、未声明任何失败响应（4xx/5xx 或 default），实测 [204]` → 证明 204 豁免是**承重**的（不是死代码），也实证「规格 vs design D-5」冲突真实存在，见 3.3 上报②。
    - 变异 A（虚构豁免键 `POST /api/auth/nope`）：`mvn exit=1`，`deliberatelyTotalOperationExemptions_…:174 [auth.openapi.yaml 里找不到 POST /api/auth/nope——操作被改名或删除时，删掉豁免条目]` → 证明豁免集本身也被反向核验，不会沦为永久免罪符。
  - 复原：三次变异后 `cp` 回原文件，`diff -q` 报"逐字复原"，复跑 `Tests run: 5, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS`。
- [x] 3.2 GREEN：以解析实现（`ContractFiles` + snakeyaml `SafeConstructor`）让 5 份真契约全绿；记录解析耗时（应 <50ms）。
  - 绿灯证据：`Tests run: 5, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS`，Maven `Total time: 14.634 s`（外部 wall 16.7s；含 114 个测试源文件全量 testCompile）。
  - 耗时实测：`[OpenApiDocumentSetTest] 解析 3 / 5 份契约，耗时 47 ms（豁免 2 份）`，复跑为 46 ms → 满足「<50ms」，但**样本只覆盖 3 份**（见偏离②），故该数字是"当前可解析子集"的耗时，不是 5 份全绿的耗时。耗时只 `System.out` 打印、不设 `assertThat` 阈值：CI 冷启动类加载抖动会让固定阈值假红，D-10 的性能承诺由 0.1 基线小节人工比对。
  - 复用：只读复用 `ContractFiles`（`contractBasenames()`/`contractFile()`），本类不重复实现路径定位与 sha；判据全部为 `static` 纯函数（`structuralProblems`/`duplicateOperationIdProblems`/`resolveRef`），故能在自带 fixture 上自证而不碰盘上契约。**未锁契约份数**——新增契约应自动进这道门（与 §1 同取向）。
  - 偏离②（数量，**需上报**）：口径"让 5 份真契约全绿"未达成——实测仅 **3/5** 份能被 YAML 解析。`home-ranking.openapi.yaml`（第 224 行第 45 列）与 `posts.openapi.yaml`（第 77 行第 36 列）各有一处「标量里含 `冒号+空格` 而未加引号」，见 3.3 上报①。两份由 `KNOWN_PARSE_DEFECTS` 棘轮承载：豁免集与"实测解析失败集"须两向恰等（漏登记→主守卫红；被修好仍留着条目→棘轮红；根因文本变了→棘轮红），不是放松守卫。
- [x] 3.3 判据加固：故意在某个测试资源里放一个悬空 `$ref` 与重复 `operationId`（放测试自身 fixture，不改契约），确认失败信息分别能定位文件名与具体缺陷；断言"版本混用"场景（新增一份 3.1 文件的 fixture）判红。
  - 悬空 `$ref`：fixture `dangling.openapi.yaml` → 失败信息含文件名 + 原引用 `#/components/schemas/Nope` + 缺失片段 `Nope`；`hasSize(1)` 确认不多报。跨文件/远程 `$ref`（`./shared.yaml#/responses/Ok`）另有一条反例，报「是跨文件/远程引用，本仓契约要求单份自洽」。
  - 重复 `operationId`：fixture 分属 `a.openapi.yaml`/`b.openapi.yaml` 两处 → 报 `operationId 'doThing' 重复出现在 [a… GET /api/a, b… GET /api/b]`，并配"同一份文件单独看不算重复"的正例，证明判据真是**跨文件**而非恒红。
  - 版本混用：`openapi: 3.1`（未加引号）与 `openapi: "3.1.0"`（字符串）两条反例都判红，前者失败信息带出实测类型名 `Double`——这正是"只比字符串相等"会漏掉的写法。
  - 定位能力加固（3.3 的 THEN 半边）：`parseFailureMessage_namesFileLineAndOffendingSource` **不写死行列字面量**，而是从失败信息里抠出 `第 N 行第 M 列` 再回源码核对 `lines[N-1].charAt(M-1) == ':'`——把「坐标算错」和「fixture 改行」这两种假红区分开（snakeyaml 2.7 的 `MarkedYAMLException` 无 `getSnippet()`，offending 源码行由 `describeParseFailure` 自己按 mark 取）。
  - 上报①（**权限阻塞，需授权**）：两处 YAML 语法缺陷 `home-ranking.openapi.yaml` 根因 `detail: recommend slot not found: 42`（HEAD 版同错在 line 210 column 45）、`posts.openapi.yaml` 根因 `summary: 创建文章（需 Authorization: Bearer <access>）`（HEAD 版 line 41 column 36）。两处**都已在 HEAD 里**（`git show HEAD:contracts/…` 复现同错），说明此前的契约测试只比哈希、从未真解析过这两份文件。最小改法＝各给该标量加一对引号，**零契约语义变化**、不改任何响应/字段；但这两个文件在父仓是他人在制（` M`），本变更不得改他人未提交在制品，故未修。授权后即删 `KNOWN_PARSE_DEFECTS` 对应条目，棘轮会立刻验证修法与记录相符。
  - 上报②（**规格冲突，需裁决**）：`specs/openapi-contracts/spec.md:27` 要求"每个 operation 至少声明一个 2xx 响应与一个非 2xx 响应"，而 `auth.openapi.yaml` 的 `POST /api/auth/logout` 只声明 `204`，其 summary 自述「恒 204（含令牌无效，见 design D-5——避免成为有效性 oracle）」，实现侧 `AuthController.java:90` + `AuthenticationService.java:491`（注释「缺省即无操作，仍回 204」）与之一致。二者字面互斥：补失败分支会造出规格明令禁止的令牌有效性 oracle。本变更以 `DELIBERATELY_TOTAL_OPERATIONS` **点名豁免**承载（只放行「恰为单个无 `content` 的 204」这一种形状；只声明 `200` 带体的操作仍判红），既不放宽判据也不擅自改 auth 契约。**建议按 S05 先例改判提案侧**：在规格里写明「恒 204 的幂等端点除外」。裁决前该冲突留在代码里可见。
  - 上报③（工具误报，仅备案）：写该文件时工具侧提示 `[unsafe_yaml_load]`，指向的是 Python `yaml.load` 语义；本类用的是 snakeyaml `SafeConstructor`（不构造任意类型实例），提示不适用。

## §4 覆盖面守卫

- [x] 4.1 上下文口径确认：写 `OpenApiEndpointCoverageTest` 前，先验证测试上下文已装配 auth 两条类级条件（`auth.code.secret` 在测试配置里存在），否则 `RequestMappingHandlerMapping` 少 15 条端点会造成"契约多余项"误判——把实测的端点总数打印出来作为证据。
  - 实测（2026-12-19）：`[OpenApiEndpointCoverageTest] 上下文 AnnotationConfigServletWebServerApplicationContext / application；实测运行时端点 63 条，文档集 operation 28 条，台账 35 条`。auth 15 条在注册表内（`POST /api/auth/register`、`/login`、`/logout` 三条常驻断言钉住，缺位即整域误判）。
  **规格硬数字过期**：`spec.md:22` 写「29 条端点（7 个 controller）」，实测注册表 **63 条**；`grep -rln @RestController src/main/java` 22 个文件里 7 个是 `*ApiAdvice`，真 controller 15 个。故本 task 按实测口径实施，29/7 作为过期数字上报，不按其立判据。
- [x] 4.2 RED：从 `RequestMappingHandlerMapping` 取端点（method + 路径模板，模板变量名归一为 `{var}`），与文档集解析出的 path×method 集合双向比对；先只跑现状，观察恰有 7 条缺失的红灯（`/api/hello`、`/api/assistant/ping`、`/api/tasks` ×5）——这条红灯是 §2 的机器验收单。
  - 实测红灯：`Tests run: 3, Failures: 1`，`[后端有、契约无（Scenario「新增端点未登记契约即判红」）] Expecting empty but was: [35 条]`，逐条带 `METHOD /path` 与 `controller#方法 [模板 …]`。**不是 7 条而是 35 条**，分解（三类成因）：① 12 条＝`home-ranking`（7）＋`posts`（5）两份契约在 HEAD 里各有一处 YAML 标量未加引号而整体解析不了，其 operation 无法参与比对（同 `OpenApiDocumentSetTest.KNOWN_PARSE_DEFECTS`；两文件在工作区是他人未提交在制品 ` M`，本变更零改动）；② 15 条＝§2 要补的三份契约范围 7 条（`/api/hello`、`/api/assistant/ping`、`tasks` 域 5 条，与规格预期的 7 条**逐条吻合**）＋`posts` 域从未被任何契约声明的 8 条互动/评论面存量；③ 8 条＝Spring Boot `BasicErrorController` 的 `/error` 八个方法，框架错误派发面，规格同篇 SHALL NOT 禁止本变更新增对外 HTTP 面，不为其立契约承诺。
  - 结论：这条红灯作为 §2 的机器验收单**只覆盖其中的 ②-7 条**；①③ 与 ②-8 条不属于 §2，须各自另行裁决（①归契约作者、③建议明示豁免为框架面）。
- [ ] 4.3 GREEN：§2 完成后复跑，断言 29 条端点全覆盖、反向无多余项；并加一条"新增未登记端点即红"的自证（在测试内部构造一个合成端点条目加入运行时集合，断言比对失败）。
  - 已落地的半边：自证 `comparisonFailsOnAnUnregisteredEndpoint`（合成 `GET /api/__coverage-probe__` 注入运行时集合，断言它被报成缺口且归属可读）+ 反向判据 `noDocumentedOperationLacksARuntimeEndpoint`（28 条 operation 全部命中注册表，实测多余项为 0）+ 严格开关纯函数自证。未落地的半边：「29 条全覆盖」须等 §2 的三份契约与 ① 的 YAML 修复，二者都不在本 task 可关闭范围（§2 的形状冻结还卡在 §9.2 人工签名）。
  - 为让守卫现在就能常驻生效，既有 35 条缺口以**显式台账**承载（`LEDGER_UNPARSEABLE` 12 / `LEDGER_NO_CONTRACT` 15 / `LEDGER_FRAMEWORK` 8，判据为「实测缺口 ⊆ 台账」）：新增未登记端点立即判红（Scenario -012 的 THEN 与 AND 两条均成立——补齐契约后端点自动离开实测缺口集合，不需改本文件），台账只减不增并由 `ledgerMatchesTheMeasuredBaseline` 钉住三组数量，条目增删都是显式 diff；`CONTRACT_STRICT=1` 时台账整体失效（与 5.4 给 §5 豁免集定义的失效路径同构），`unexpectedGaps` 纯函数在 fixture 上常驻证明「置位即全部追究」，不是死代码。
- [x] 4.4 性能复验：确认本类与 `AuthResponseGuardRuntimeTest` 命中同一 Spring TestContext 缓存（打印上下文 id 或复用证据），记录 `make test-unit` 新耗时并与 0.1 基线对比，退化超 15s 须回来调整（合并上下文或改 webEnvironment）。
  - 复用对象改为 `AuthControllerTest` 并**逐字复制其 properties**（`AuthResponseGuardRuntimeTest` 多一条 `homepage.admin.api-token`，缓存键不同必然另开上下文；`AuthControllerTest` 那份是含 auth 装配的最小块）。实测复用成立：本类单跑 `Time elapsed: 7.501 s` → 与 `AuthControllerTest` 同 JVM 合跑 `1.579 s`，合跑总墙钟 `Total time: 15.166 s` vs `AuthControllerTest` 单跑 `14.470 s`，**增量 0.7s**，远低于 15s 阈值；`@MockitoBean` 不影响复用（bean override 不参与缓存键，Framework 7.1 语义）。
  - `make contract-check` 墙钟 `6.761 s → 22.718 s`（`Tests run: 25 → 31`，全绿）。这 +16s 不是回归而是该子集此前**不含任何需要 Spring 上下文的守卫**，而本守卫的判据依赖注册表、无法降级为无上下文；套件侧因上面的复用只增约 0.7s。0.1 的基线从未采集（该 task 仍 `[ ]`），故"与基线对比"无法执行，此处给出的是可复现的对照实测。

## §5 运行时与契约对账

- [x] 5.1 纸面三方一致（backlog:40 前两段）RED→GREEN：解析契约 `Error.error` 枚举与 `add-user-authentication` design §2.4 矩阵逐值比对；解析各 operation `responses` 键与 design §2.1 矩阵逐值比对。design 文本按锚点解析（锚点唯一性断言，仿 `notice-contract.ts:26-28` 的"恰好命中 1 处"口径），任一方单改即红。
  - 落地：`backend/src/test/java/com/example/app/contract/DesignPaperCrossCheckTest.java`（5 条用例 + 7 个不读盘的纯函数）。三方 = `contracts/auth.openapi.yaml` 的 `components.schemas.Error.properties.error.enum`（按解析树取，非文本包含）↔ `design.md` §2.4 矩阵与 §2.1 总表 ↔ 实现侧 `AuthIssue.values()`。列位置按表头文本定（`成功码`/`可能状态码`），不写死下标。
  - **首跑三条红，全是本测试自己的真错**，且三条都属于"看起来是绿的"那类失效，逐条按实测形状修而非放宽断言：① 锚点判据的期望文本是凭想象写的（`contains("错误码")`），而 §2.4 的真实表头是 `| 情形 | 码 | \`error\` | 附带头 |`——改为钉住真实表头特征，并顺带把 §2.1 解析器依赖的两列名显式钉住；② `enum` 是 `List` 不是 `Map`，多套两层 `ContractFiles.stringKeyed()` 会被**静默替换成空 Map**（`stringKeyed` 对非 Map 返回 `Map.of()`），于是断言对着 `{}` 报"没有 enum 节点"——去掉多余两层并在代码处注明该静默语义；③ 常驻反例第 ④ 步的期望值漏算了 design 侧独有的 `401`（分叉必须两侧都列，不能只报一边）。另修两处编译错（`section()` 内 `lines` 重复声明、`String` 没有 `strip(String)` 单参重载）。
  - 绿灯证据：`mvn -o -B -f backend/pom.xml test -Dtest=DesignPaperCrossCheckTest` → `Tests run: 5, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS`，`Total time: 14.266 s`。
  - **变异自证三轮**（临时改 `design.md`，跑完复原）：轮一改 §2.1 `GET /api/auth/me` 状态码加一枚 `418` + §2.4 把 `RATE_LIMITED` 写成 `RATE_LIMITE2` → `Failures: 3`，红的恰是应红的三条且点名分叉值（`"GET /api/auth/me|418"`、`只在「design §2.4 矩阵」里有 [RATE_LIMITE2]，「契约 enum」未登记`），`endpointSet_*` 与锚点条不受牵连仍绿（正确）。轮二把 §2.1 两格 `409` 删掉（模拟"漂移被修好"）→ `Failures: 1`，`statusCodeSets_*` 报 `Expecting actual: [] to contain ... ["POST /api/admin/users/{id}/unlock|409", …] / could not find`，即**台账残留也判红**，棘轮两向闭合。轮三把 `### 2.4 状态码 × 错误码矩阵` 改名 → `Failures: 3`，锚点条报 `Expected size: 1 but was: 0`，堵住"章节改名→解析静默返回空集→空对空看起来绿"这一最坏方向。复原：`sha256` 与变异前逐字符一致（`82415c63…408b`）、`git status --porcelain` 该文件为空（零残留）。
  - **选择器缺口修补**：本类既不以 `OpenApi` 开头也不以 `Contract` 结尾，`make contract-check` 的 `-Dtest='OpenApi*Test,*Contract*Test'` **选不中它**——新守卫会只在单跑时生效、CI 路径静默不覆盖。已把选择器扩为 `…,*CrossCheckTest` 并同步 `harness/commands.md`（写明为何须显式列出）。扩后 `make contract-check` → `Tests run: 37, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS`，`Total time: 13.302 s`，覆盖类清单含 `DesignPaperCrossCheckTest`（31→37 = 本类 +5 与 7.5 的常驻反例净增 +1）。
  - **未达成部分如实登记**：本条要求的"逐值相等"在 `POST /api/admin/users/{id}/lock|unlock` 两格上不成立——design §2.1 登记 `409` 而契约与实现只有 `404`，依据是 design 自己的 §2.4 落地裁决（「`INVALID_CREDENTIALS` 不适用 → 用 `USER_NOT_FOUND`（404 语义更准，实现取 404）」），即 §2.1 那一格是被本节裁决推翻的残留。**本变更不擅自裁决该改哪一方**（规格冲突须仲裁），改为把这二条点名登记进 `REGISTERED_PAPER_DRIFTS` 并做两向恰等棘轮：裁决为"design 删 409"则须同步删台账条目（轮二已证明删与不删各自会被本条验证），裁决为"契约补 409"则本条立即转绿。故 5.1 的守卫本体完整、纸面全等尚待该裁决。
- [ ] 5.2 运行时枚举对账 RED→GREEN：向真实端点发出足以触发各失败分支的请求（auth 401/422/429/409/423 至少各一次、ranking 401/404/422、task 400/404、assistant 503），收集实际 `error` 值，断言 ⊆ 契约枚举 ∪ 豁免集；豁免集 SHALL 恰含唯一成员 `UNAUTHORIZED`（附 `AdminAuthFilter.java:33-37` 与 `backlog.md:40` 出处），出现第二个成员即红。贴出实测收集到的码集合。
- [x] 5.3 键集对账：断言各失败响应体的键集 ⊆ 所属 operation 声明的 `properties`、且 ⊇ 契约 `required`；断言当前 auth 错误体恰 `{error, detail}` 两键，并在测试注释注明"在途 `add-error-request-id` 加 `request_id` 后本断言随契约放宽、无需改测试"（用一条 fixture 演示放宽路径有效）。
  - 落地：`backend/src/test/java/com/example/app/auth/AuthErrorBodyKeyContractTest.java`（4 条用例 + 纯函数 `bodyKeyProblems`）。真 HTTP 触发五个失败分支——422（`register` 不可解析体）、409（邮箱占用）、401（未知邮箱）、403（凭据对但未验证）、202（`verify-email/resend` 的不可区分回执，换 `Acknowledgement` 第二个 schema 以证明解析路径不只对 `Error` 成立）；每条现场解析所属 operation 的声明 schema 并对账「⊆ properties ∧ ⊇ required」。
  - **顺手消灭了第二份真相**：`AuthControllerTest.java:74-82` 的四个键集合原是手抄件（注释写着「逐字抄自 contracts/auth.openapi.yaml」），现改为 `contractRequired("UserPublic"|"TokenPair"|"Error"|"Acknowledgement")` 现场解析，测试文件内不再出现任何手抄键名；替换前实测四者的 `required` 与抄件逐值相同（且各自 `required == properties` 键集），故是纯机械替换、无语义漂移。解引用能力收进 `ContractFiles`（新增 `resolveRef`/`byPointer`/`propertyKeys`/`requiredKeys`），理由写在类注里：`OpenApiDocumentSetTest` 已遍历全档查悬空但只产问题清单、不交回节点，导致每个想做"按声明对账"的守卫都得再抄一份解引用。
  - **契约的三种响应引用形态都覆盖**：内联 `content.schema.$ref`（register 409）、`responses.$ref → components.responses.X`（register 401 → `RateOrAuth`）、以及 `responses.X` 再指回 schema；两级都解，**悬空引用直接判红而不降级成空映射**（空映射会让 ⊆ 判据对任意键放行）。
  - 绿灯证据：`-Dtest=AuthErrorBodyKeyContractTest` → `Tests run: 4, Failures: 0, Errors: 0, Skipped: 0`；`make contract-check` 由 37 → `Tests run: 41, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS`（类名含 `Contract` 故自动落入既有选择器，无需再扩）；重构 `ContractFiles` + `AuthControllerTest` 后合跑 `-Dtest='Auth*Test,AuthenticationService*Test,OpenApi*Test,DesignPaper*,City*Test'` → `Tests run: 326, Failures: 0, Errors: 0, Skipped: 0` / SUCCESS，`Total time: 31.583 s`（36 个测试类，零牵连）。上下文与 `AuthControllerTest` 同缓存键（properties 逐字相同），合跑 `Time elapsed: 2.111 s`。
  - **变异自证五轮**（临时改 `contracts/auth.openapi.yaml`，跑完复原）：① 删 `Error.properties.detail` + 给 `Acknowledgement.required` 加 `request_id` → `Failures: 2`，⊆ 与 ⊇ 两向同时点名（`实测含契约未声明的键 [detail]` 四处、`缺少契约 required 的键 [request_id]`）；② 删 `Acknowledgement` 的 `additionalProperties: false` → `declaredSchemas_*` 红并点名两个共用该 schema 的端点；③ `schemas/Error`→`schemas/Errrrr` → 两用例红于 `引用 … 在片段「Errrrr」处悬空——降级成空集会放行所有键，故直接判红`；④ **只往 `properties` 加 `request_id`（不进 `required`）→ `AuthControllerTest`(17) 与 `AuthErrorBodyKeyContractTest`(4) 共 `Tests run: 21, Failures: 0` / SUCCESS，一行测试未改**——这就是"随契约放宽、无需改测试"的实证（fixture ① 只是常驻版本）；⑤ 再把 `request_id` 写进 `required`（实现未跟上）→ `Tests run: 21, Failures: 8` 横跨两类，全部是实现未跟上的正确信号。复原后 `sha256` 与基线逐字符一致、`git status` 该文件为空。
  - **过程中两处自纠**（都记在这里，因为它们是判据质量的一部分）：一是第 ② 轮变异首次施加时 `sed` 地址范围 `/…/,+3` 差一行，`$ref` 那行没被改到，本轮红只归因于 `additionalProperties`——改用 `+5` 并把「确认变异已落到文件」写进命令后重做；二是第 ④ 轮变异抓出**本类自己写的一条坏判据** `assertThat(properties).isEqualTo(required)`（把"今天契约的 properties 与 required 恰好同键"这个事实当成判据，契约合法放宽时反而会红着要求人改测试），已删除并在用例注释里写明为何刻意不断言这一条。
  - **遗留（登记不动）**：`AuthResponseGuardRuntimeTest.java:96` 的 `ALLOWED_KEYS` 是第五处手抄键名集合，但它的权威来源是 **design §2.3 的准出白名单**而非契约（还被用来断言 `FORBIDDEN_KEYS.doesNotContainAnyElementsOf(ALLOWED_KEYS)`），改成契约派生等于替换口径归属，超出 5.3 的授权范围，留作待裁决项而非顺手改。
- [ ] 5.4 `CONTRACT_STRICT=1` 路径：验证置位时豁免集失效、`UNAUTHORIZED` 使测试判红（证明豁免是真的口子而非死代码），并确认默认关闭。
- [x] 5.5 契约泄露扫描守卫（对账 spec「Scenario: 契约不泄露内部细节」，报告判据 `S12_openapi_error-025`）。**原 tasks 清单未列此条**——判据在 spec 里、清单漏了承载件，故补登记一条并写明来源，不把它塞进 5.2/5.3 以免口径糊掉。
  - 落地：`backend/src/test/java/com/example/app/contract/ContractLeakageScanTest.java`（4 条用例 + 纯函数 `hits(String)` / `walk(...)`）。
  - **扫的是解析树语义节点，不是文件原文**——这是本条的全部难度：契约 `#` 注释里写"见 `backend/src/.../CityViews`"不进 OpenAPI 解析树、也就不进任何对外产物；写在 `description` 里的实现文件名<b>会</b>随契约分发到前端与第三方。故注释里的引用不在本条射程内（`city.openapi.yaml:2`、`posts.openapi.yaml:3-4` 已另记待办）。
  - **模式集按 spec THEN 子句逐项配齐共 7 枚**：异常类名 / SQL 语句 / 内部路径 / 真实邮箱 / 凭据样例（判据点名的五类）＋ 源文件名 / 全限定类名（仓内实测高发的内部路径具体形态，分开列才能在报表里说清泄露的是哪一类）。凭据样例一枚最难，要不误伤协议名：契约大量合法地写 `scheme: bearer`、`bearerFormat: opaque`、`Authorization: Bearer <access>`、"三个写动作要 Bearer 凭据"，故该模式要求 `Bearer` 后跟 ≥16 位 ASCII 凭据字符集并用否定前瞻放过尖括号/引号占位；`eachLeakPatternIsObservable` 里同时钉住这三条**不得误报**（否则一条把协议名当泄露的模式会让全档长红、判据作废）。邮箱模式对 RFC 2606 保留域同样命中，是刻意的先严后宽：实测五份契约语义节点里邮箱形态**零命中**，今天为不存在的情形写豁免分支就是凭想象加规则。
  - **三种状态都得发声**：可解析且干净（auth、city）；可解析但有泄露（attractions 实测 **7 处**，逐条为 `文件|模式|文档内指针` 进 `REGISTERED_LEAKS` 做两向恰等棘轮）；**解析不了所以根本没扫到**（home-ranking、posts，即 `OpenApiDocumentSetTest.KNOWN_PARSE_DEFECTS` 那两份）——第三种最危险，扫描器静默跳过时报表一片干净，故"未扫描集合"本身是判据，且每条在册理由当天复核（该文件若其实已能解析，判红于"归因已失效"）。另有自反判据 `scanner_walksEveryRegionOfTheDocument` 钉住叶子总数下界 600/300/200（实测基线 **833/476/332**），取错子树会让上面两条瞬间变干净。
  - 绿灯证据：`mvn -o -B -f backend/pom.xml test -Dtest=ContractLeakageScanTest` → `Tests run: 4, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS`，`Total time: 14.912 s`；`make contract-check` 由 41 → **`Tests run: 45, Failures: 0, Errors: 0, Skipped: 0`** / SUCCESS（类名以 `Test` 结尾且含 `Contract`，自动落入既有选择器，无需扩）。
  - **变异自证四轮**（契约全部复原、`sha256` 与基线逐字符一致、`git status contracts/` 只剩他人两个 ` M` 与本变更 `??`）：① 往 attractions 一处 description 造新泄露 → 被两类模式同时点名；② 把该处 `.java` 字样清掉 → **台账残留判红**（"已修好请删条目"方向闭合）；③ 给 city 插一段坏 YAML → `unscannedFiles_*` 抓到（未扫描集合不是摆设）；④ 本轮新增两枚模式后，往 `city.openapi.yaml` 的 `description` 塞 `ops@example-corp.com` 与 `Bearer eyJ…StlLn2pZ` → `Failures: 1`，报表精确产出 `city.openapi.yaml|邮箱样例|/paths//api/cities/get/parameters/0/description` 与 `…|凭据样例|<同一指针>` 两条新条目，复原（`diff -q` 逐字一致 + `sha256sum` 回到 `75ec77ad…773219`）后 `Tests run: 4, Failures: 0` / SUCCESS。
  - **不擅自清理在册 7 处**：命中全在 `attractions.openapi.yaml`（他人域、`??` 在途），其 `description` 写的是实现级论证（"中文文案的唯一出处是 `AttractionReject.java:50`"这类），删这些字句等于替该域作者重新决定契约该写什么，且改后须同步 `contract.lock` 与 `make contract-doc`——属需裁决项，故守卫只登记不代改。**该判据因此是 ⚠️ 而非 ✅**：守卫已就位、泄露本体仍在。

## §6 总览文档生成

- [x] 6.1 RED：写 `OpenApiIndexTest` + 生成器（返回字符串、无写盘），断言生成结果与入库 `contracts/index.md` 逐行相等；先在文件缺失状态下观察红灯。
  - 落地：`backend/src/test/java/com/example/app/contract/ContractIndex.java`（生成器，245 行）与 `OpenApiIndexTest.java`（7 条用例）。**生成器结构上不具备写盘能力**：`render()`/`operations()`/`steadySpecSources()`/`diffLines()` 全部只返回 `String`/集合，唯一的 `Files.writeString` 在 `write()` 里，而它只在 `writeRequested()` 为真时被调用（见 7.1 的开关）。所以 Scenario「生成过程无副作用」是结构性成立，不靠"记得别写"。
  - 红灯证据（`mvn -o -B -f backend/pom.xml test -Dtest=OpenApiIndexTest`，改动前该测试不存在故红灯可归因于本改动）：`Tests run: 7, Failures: 2` → ① `committedIndex_matchesInMemoryGenerationLineByLine(:55)` 报 `接口总览不存在：跑一次 make contract-doc 生成它（tasks 6.2；规格要求它是入库的派生视图，缺失即视为总览从未生成）`（缺失态的可行动信息，不是裸 NPE）；② `diffLines_pinpointsEveryFormOfStaleness…(:116)` 报 `Expected size: 1 but was: 2`。BUILD FAILURE，wall 18.0s。
  - 第②条当时是**本测试自己的断言写窄了**（不是判据缺陷）：中间删一行会让两侧从缺失点起整体错位，`diffLines` 于是同时报"第 N 行不一致"与"行数不同"两条。修法是把过期形态拆成三个 fixture 分别断言（改一个字符 → 恰 1 条并带两侧行内容；中间删行 → 恰 2 条；仅尾部缺 → 恰 1 条报行数与起点），而不是放宽判据。复跑后该用例绿。
- [x] 6.2 GREEN：实现生成（端点 × 方法 × 契约文件 × operationId × 稳态规格出处 × 锁值前缀 8 位），生成首版 `contracts/index.md` 并入库。
  - 绿灯证据：`make contract-doc` → `[OpenApiIndexTest] 已重新生成 …/contracts/index.md（4895 字节，55 行）`，`Tests run: 7, Failures: 0, Errors: 0, Skipped: 1`（跳过的是 `testRunWritesNothingUnderContracts`——它管"普通运行不写盘"，本次就是来写盘的，用 `assumeFalse(writeRequested())` 让位），`BUILD SUCCESS`，Maven `Total time: 14.616 s`。产物 `contracts/index.md`：`## 端点总览（28 条 operation）` + `## 未纳入总览的契约（2 份）`。
  - 普通运行复核：`make contract-check` → `Tests run: 25, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS`（其中 `OpenApiIndexTest` 7/7 **无跳过**），wall 8.5s。
  - 偏离①（「稳态规格出处」的来源口径，**原设计点在此定案**）：不按 `operationId` 反查，改为**扫稳态规格文本**——`ContractIndex.steadySpecSources()` 遍历 `openspec/specs/**/*.md`，用正则抓其中逐字写出的 `/api/...` token，路径变量名归一（`{id}`/`{slug}`/`{taskId}` → `{}`）后与契约路径**精确相等**才算命中。理由：实测 5 份契约只有 auth(15) 与 home-ranking(7) 声明 `operationId`，attractions/city/posts 一个都没有；按 operationId 建键会让一半以上的行天生空白，而空白会被读成"该端点没有规格约束"——那是假事实。人工映射表也排除：它比契约先过期，而"过期的总览"正是本要求要消灭的东西。列口径由常驻用例 `specColumnIsDrivenByPathTemplateNotOperationId` 钉住（fixture 里两份 operationId 全缺的操作仍能从真实 posts 稳态规格命中，`{slug}` 对上 `{id}`）。
  - 偏离②（「锁值」列取**实测整文件 sha** 而非 `contract.lock` 里的抄件）：六列里没有 description/summary，若取清单值，则 6.3 要求的"给某 operation 加一个描述字符即红"会**落空**（改描述不改变总览一个字）。取实测值后任意字节改动都会翻掉这一列，总览守卫自己就有牙；"实测 ≠ 清单"那层仍由 `OpenApiLockManifestTest` 判红，两道守卫各管一段。表头注里写明这一取舍。
  - 发现①（**需上报，非本变更修复范围**）：28 行的「稳态规格出处」**全为 `—`**，且这不是匹配 bug。实测交叉为空：能解析的 3 份契约（attractions/auth/city）对应的变更 `add-attractions-module`/`add-user-authentication`/`add-city-management` 全都还在途、未归档，稳态规格里没有它们端点的逐字路径；反过来，稳态规格确实写出路径的那些端点（`/api/home/top-spots`、`/api/posts`、`/api/tasks`、`/api/hello`、`/api/assistant/ping`）恰好落在**解析不了的两份契约**（home-ranking/posts，见 3.3 上报①）或**还不存在的契约**（§2 的 task/demo/ai 三份）里。所以这一列要等 3.3 上报① 修好、§2 补齐、相关变更归档之后才会开始有内容。
  - 偏离③（未解析契约不静默省略）：解析失败的两份进「未纳入总览的契约」小节，带锁值与 `describeParseFailure` 的完整根因（含行列与 offending 源码行）。规格只要求总览由文档集生成，没规定解析不了时怎么表现——静默省略会让这张表"看起来是全的"，那比缺一块更糟。
  - 复用（消除第三份实现）：把 `parse`/`describeParseFailure`/`stringKeyed`(含 `stringKeyedOrNull`) 从 `OpenApiDocumentSetTest` 上移到 `ContractFiles`（该类的定位即"测试侧读取支撑件、不含判据"，解析属读取不属判据），守卫与生成器共用。回归：迁移后 `mvn -o -B -f backend/pom.xml test -Dtest='OpenApi*Test,*Contract*Test'` → `Tests run: 18, Failures: 0` / `BUILD SUCCESS`（与迁移前逐类同数：auth 5 / DocumentSet 5 / LockManifest 4 / city 2 / ranking 2），wall 16.3s。`describeParseFailure` 另加一个不带文件名的重载，避免表格里"文件名一列 + 原因里再重复一遍文件名"。
- [x] 6.3 过期即失败自证：给某 operation 加一个描述字符（临时改契约）→ 复跑须红并指出差异行 → 撤销改动须绿；并证明测试运行期间无文件被写入（`git status --short contracts/` 前后一致）。
  - 选 `city.openapi.yaml`（tracked 且 clean，复原可用 git 自证）。`cp` 备份后给第 36 行 `description: 列表外壳 {items:[CitySummary]}` 追加**一个字符**（`。`，UTF-8 占 3 字节：6213 → 6216），`diff` 确认全文件仅 1 行、每行仅差这 1 个字符。
  - 红灯：`mvn -o -B -f backend/pom.xml test -Dtest=OpenApiIndexTest` → `Tests run: 7, Failures: 1`，唯一失败正是主守卫，`Expecting empty but was: ["第 42 行不一致\n  入库: | GET | `/api/cities` | `city.openapi.yaml` | _(未声明)_ | `—` | `75ec77ad` |\n  生成: … `c433c1f7` |", "第 43 行不一致\n …"]`——**行号精确到 42/43（正是 city 的两行），两侧行内容都给全**；另 6 条保持绿（证明只打过这一点）。
  - 复原：`cp /tmp/city.openapi.yaml.bak` 后 `diff -q` 逐字一致（`RESTORED_BYTE_IDENTICAL`）、`git diff --stat -- contracts/city.openapi.yaml` **为空**、`git status --short contracts/` 与漂移前逐项一致（`STATUS_IDENTICAL`）、`cd contracts && sha256sum -c contract.lock` 5 行全 `OK`；复跑 `Tests run: 7, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS`（wall 7.8s）。
  - 「测试期间无文件被写入」的**双重**证据：① 常驻断言 `testRunWritesNothingUnderContracts` 对 `contracts/` 下**全部**文件（不只 `*.openapi.yaml`——会被顺手写的恰是 `index.md`/`contract.lock` 这类非契约文件）做 name→sha 快照，跑两遍 `render()` 后断言快照相等；② 命令行侧 `make contract-check` 前后各取一次 `git status --short contracts/` 与 `find contracts -type f | xargs sha256sum`（8 个文件），两份 diff 输出**均为空**。
- [x] 6.4 `README.md` 增一行指向 `contracts/index.md` 的接口总览入口（当前 README 对 `/api/` 零命中）。
  - 在"目录结构总览"的 `contracts/` 条目下加一行子项：`│   └── index.md # 接口总览入口：端点 × 方法 × 契约 × operationId × 稳态规格出处 × 锁值（由 make contract-doc 生成，勿手改）`。选这个位置是因为它就在"契约唯一出处"那一行下面，读到契约目录的人下一眼就看到入口，而不是在文末的状态段里。
  - 未做（刻意）：不改 `README.md:124` 那段"当前状态"里"`contracts/home-ranking.openapi.yaml` 单一出处"的过期表述——那属于 task 7.7/7.8 的文档同步范围，且它描述的是归档时点的事实，不在本条口径内。


## §7 命令面、治理与缺陷修复

- [x] 7.1 新增 `make contract-check`（只跑 OpenAPI 守卫测试子集的快速入口）与 `make contract-doc`（唯一写盘路径，内部 `contract.write=true`），在 `harness/commands.md` 注册表补两行；`make verify` 定义保持不变（附 diff 证据说明未改 `verify`）。
  - **治理先行**：先往 `harness/commands.md` 注册表插两行（放在 `make verify` 行之前，写明"何时运行"与"预期输出"），再实现 Makefile target——`harness/commands.md:3` 要求的顺序。注册表里的语义与最终实现逐条对得上（含"唯一写盘路径"与预期输出的具体形态）。
  - `make verify` 未改的证据：`git diff -U0 -- Makefile | grep -c '^[-+]verify:'` → **0**（diff 里 `verify: lint typecheck test` 只作为上下文行出现）；整份 diff 只有两处改动——`.PHONY` 加两个名字，与在 `verify` 与 `changes` 之间新增 8 行（3 行注释 + 2 个 target）。
  - `contract-check` 实测：`Tests run: 25, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS`（auth 5 + DocumentSet 5 + LockManifest 4 + Index 7 + city 2 + ranking 2），wall 8.5s——比全量套件快一个量级，符合"快速回路"定位。
  - `contract-doc` 实测：见 6.2 绿灯证据；target 末尾附打印 `git status --short -- contracts/`，让"这次确实重生成过"当场可见而不是事后自证。
  - 偏离①（开关取**或**：`-Dcontract.write=true` + `CONTRACT_WRITE=true`）：surefire 是否把命令行 `-D` 用户属性转发给 fork JVM 属插件行为，而 fork 子进程继承父进程 env 是无条件的。两条都置位不是图方便，是不赌其中一条生效。取值按布尔严格解析（只认 `true`），`1` 不算开启。
  - 迭代证据（两次自己打红自己，都改了实现而非放宽断言）：① 最初 `writeSwitchIsOffByDefault` 断言**真实进程**里开关为 false —— 在 `contract-doc` 模式下必然自相矛盾：`Tests run: 7, Failures: 1` → `writeSwitchIsOffByDefault:188 Expecting value to be false but was true`。改为把判定抽成纯函数 `ContractIndex.writeRequestedFrom(property, env)`，用五组取值常驻自证（两个 null→关、`true`/null→开、null/`true`→开、双 false→关、`1`→关）。② 当时 Makefile 里写的是 `CONTRACT_WRITE=1`，被这条自证当场证伪（`Boolean.parseBoolean("1")` 是 false）→ 统一成 `CONTRACT_WRITE=true` 并同步注册表措辞。同时给"无副作用"用例加 `assumeFalse(writeRequested())`：那条判据管的是普通运行，而 `contract-doc` 那次就是来写盘的。
  - `-Dsurefire.failIfNoSpecifiedTests=false`：`-Dtest` 是模式选择器，一旦某类被改名/挪包，默认行为是"零匹配即整体失败"，那会把"守卫被删了"误报成"契约坏了"。关掉它之后，选择器漏匹配由 25 这个总数与逐类清单暴露（本文件每条证据都逐类列数，就是为了这件事）。
- [ ] 7.2 `scripts/healthcheck.sh` 的 target 存在性清单补 `contract-check`（当前清单 8 项），跑 `make healthcheck` 须 0 WARN 0 FAIL。
  - 清单已补：`scripts/healthcheck.sh:17` 从 8 项 → 10 项（`contract-check` 与 `contract-doc`）。一并补 `contract-doc` 是**加严偏离**：7.2 只点名 `contract-check`，但"唯一写盘路径"的存在性同样该被探针看见，少一个就等于总览无法重生成。
  - 新增两项实测：`OK 命令面就绪 target contract-check`、`OK 命令面就绪 target contract-doc`。
  - 清单加长不会打红既有测试：`grep -rn 'healthcheck' backend/src/test` 与 `grep -rn 'dev-frontend' --include=*.java --include=*.ts backend/src/test frontend/src` **均零命中**（没有任何测试固定 target 数量或清单内容），实测复跑 healthcheck 也确认。
  - **验收未达标，保持未勾选**：`make healthcheck` → `healthcheck: 1 WARN, 0 FAIL`。唯一 WARN 是 `变更 add-spots-list-page 无 delta spec`——该变更目录在父仓未跟踪（`?? openspec/changes/add-spots-list-page/`，实测其下只有 `proposal.md` 与 `tasks.md`，无 `specs/`），**不是本变更引入**：补清单之前的基线实测同样是 `1 WARN, 0 FAIL`、同一个来源。本变更不替别人的在途变更补 delta spec（那等于替别人的 change 定验收单）。需人工裁决：由该变更的作者补 `specs/**/spec.md`，或把它移出 `openspec/changes/`；裁决前 8.3 的"healthcheck 0 WARN 0 FAIL"同样不可宣称。

- [x] 7.3 写 `contracts/README.md`：版本基线 3.0.3 及其理由（D-9）、契约变更四步流程、5 份契约与 capability 的对应所有权、锁互证口径（清单 ← Java 常量）、"生成物禁止手改"（`guardrails.md:14`）。
  - 落地：`contracts/README.md`。task 点名的五项逐条就位（版本基线＋D-9 理由、四步流程、所有权表、三段锁互证图、生成物禁止手改），另加两块：**谁在守什么**（6 个契约守卫类各守哪一条 + 「新增守卫须落得进 `make contract-check` 选择器」这条 5.1 踩过的坑）与**在册缺口**（两份解析失败、36 条无契约承诺端点的三组成因、attractions 7 处泄露、design §2.1 的 `409` 残留）。
  - **两处引用按实测纠错**（照抄 task 原文会写出假事实）：① task 原文引 `guardrails.md:14`，实测该禁止条款（第 5 条「手工编辑锁定文件（lockfile、生成代码）」）在 **`guardrails.md:11`**，README 按真实行号写并注明该偏移；② 原想写"每份契约第一行是 `openapi: 3.0.3`"，实测 `attractions`/`city`/`posts` 三份前面有注释块，`openapi:` 分别在第 **42/6/9** 行，故措辞改为"顶层 `openapi` 字段"并把行号差异写进去。
  - 所有权表刻意**不写"谁能改"**（那是组织问题、会腐烂），改写"改错了会被谁抓"：每份契约指向锁住其 wire 真值的机器件（`AttractionWireGoldenTest` 五份金样 / `AuthErrorBodyKeyContractTest` 现场解析 / `CityViewKeySetTest`+`CityError` / `ranking/OpenApiContractTest` / `PostViewKeySetTest`+前端 `posts-contract.test.ts`）。表内 9 个被引用件已逐个 `find` 核实存在；`home-ranking` 的归属按 `info.title` 写 `add-homepage-data-aggregation`，并注明它已归档、稳态规格在 `openspec/specs/homepage-data-aggregation`（`ls openspec/changes/` 里查不到它是正常的）。
  - 复核：新增 `README.md` 不进锁清单也不进文档集解析（`ContractFiles.contractNames()` 只取 `*.openapi.yaml`），`make contract-check` 仍 `Tests run: 45, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS`；`npx --no-install openspec validate add-openapi-integration --strict` → `Change 'add-openapi-integration' is valid`。
- [ ] 7.4 契约入库（依赖 0.2 授权）：`git add contracts/` 后 `git status --short contracts/` 无 `??`；一次干净检出的等价复验（临时工作树或移开契约目录后复跑契约守卫须红、恢复后须绿）以证明"干净克隆必红"已被消除。
- [x] 7.5 修已确认缺陷 A：`AuthOpenApiContractTest.errorCodes_areClosedSet()` 补第 10 枚 `USER_NOT_FOUND`；先证"删掉该码测试仍绿"（临时 fixture 或反向断言），修后证"删码即红"。**不得改 `LOCKED_SHA256` 常量值。**
  - **先复现缺陷（改动前，红灯不可观测＝缺陷本身）**：原断言是 `assertThat(yaml).contains(九枚码名)` 的**文本包含**式，且期望集里没有 `USER_NOT_FOUND`。实测：`sed -i '490d' contracts/auth.openapi.yaml` 删掉 `- USER_NOT_FOUND` 一行后跑 `-Dtest=AuthOpenApiContractTest#errorCodes_areClosedSet` → `Tests run: 1, Failures: 0` / `BUILD SUCCESS`——契约删掉真实在册的错误码，守卫完全无感。这就是报告判据 `S12_openapi_error-014` 记为 ❌ 的机器证据。
  - **修法（关键不是补那一枚，而是取消手抄期望集）**：期望侧改引实现真相 `AuthIssue.values()`（`AuthIssue` 是 public enum，实测恰 10 值，含 `USER_NOT_FOUND`），契约侧由新增的 `declaredErrorCodes(String)` 按 `Error.error` 说明锚点解析 `enum` 列表，再由**不读盘的纯函数** `closedSetProblems(declared, implemented)` 做双向对账（缺、多、重复三类分叉各自点名）。期望集不再在本类出现第二份，实现加码而契约漏登、或契约多登记一枚，都必红。
  - **常驻反例**（不依赖临时改契约即可在 CI 观察到判据会红）：`errorCodes_closedSetSelfProof_missingExtraAndDuplicateAllTurnRed` —— 正例断言问题集为空（证明非恒红）；删一枚 → 断言含 `契约缺少`；加一枚未实现的 → 含 `契约多登记`；重复一枚 → 含 `重复`。
  - 绿灯证据：`mvn -o -B -f backend/pom.xml test -Dtest=AuthOpenApiContractTest` → `Tests run: 6, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS`（原 5 条 + 常驻反例 1 条）。
  - 修后复现同一变异：再删 `- USER_NOT_FOUND` → `Failures: 1`，`errorCodes_areClosedSet` 报 `Expecting actual ... Expected size: 10 but was: 9`，即"删码即红"成立；复原后 `sha256sum contracts/auth.openapi.yaml` 回到 `202342fd1bac…a9470`（与基线小节逐字符一致）、`git status --porcelain contracts/auth.openapi.yaml` 为空。
  - **`LOCKED_SHA256` 常量文本零改动**（本条硬约束）：该常量的**文本**被前端跨语言复核 `frontend/src/__tests__/notice-normalize.test.ts:195` 以正则读源码的方式依赖，故只改断言逻辑、不碰常量行；`contractHash_matchesLockedSnapshot` 仍绿即证。
- [ ] 7.6 修已确认缺陷 B：`AuthOpenApiContractTest.locateContractsFile()` 与 `OpenApiContractTest.locateContractsFile()` 的逐字复制收敛为 `ContractFiles` 单一实现，两处调用点改造后复跑两类测试须绿（前端跨语言复核须仍绿——它正则读的是 `LOCKED_SHA256` 常量所在源码文本）。
- [x] 7.7 `context/architecture.md` 同步：`:44` 那句"springdoc 自动暴露与 openapi-typescript codegen 归 backlog"须改为实现真值（5 份契约 + 清单 + 5 类守卫已就位；springdoc/codegen 仍是 backlog 的表述保留但须准确）；出现"计划/应该"描述既有能力的措辞即违规。
  - 落地：改写 `context/architecture.md` 的「榜单契约」条目为「契约层（`contracts/`，change: add-openapi-integration 交付）」。**行号按实测纠正**：task 原文引 `:44`，该句实际在 **`:47`**（capability 表占了两行位置）。
  - 补齐的实现真值（原句只提"一份契约 + 一个 SHA 锁"）：5 份 `*.openapi.yaml` 与统一版本基线、`contract.lock` 的三段互证（含"常量文本被前端 `notice-normalize.test.ts:195` 正则读源码依赖"这条跨语言约束，改格式化会判红）、`index.md` 唯一写盘路径与逐行相等判据、`README.md` 承载的规则、6 类常驻守卫各自守什么、快速回路与其选择器字符串。
  - 措辞合规自查：既有能力一律陈述式（"是""含""常驻""断言"），springdoc/codegen 保留 backlog 表述但改称"仍归 backlog `typed-api-client`（本变更未引运行时依赖、未开任何文档端点）"——把"没做"说明白而不是写成"计划做"。另按要求把两处**在册事实**写进正文以免被当成新发现：两份契约的 YAML 语法缺陷（含归属：他人未提交在制品）、task/demo/ai-assistant 三域尚无契约文件。
  - 复验：`make healthcheck` → `1 WARN, 0 FAIL`（WARN 是 `add-spots-list-page` 无 delta spec，与本变更无关，见 7.2）；`npx --no-install openspec validate add-openapi-integration --strict` → valid。
- [x] 7.8 `tasks/backlog.md` 同步：`typed-api-client`（`:16`）补注契约侧前置已就位及剩余范围；登记后续两项——ranking `Error` 缺 `additionalProperties: false` 的不对称、`UNAUTHORIZED` 越枚的人工裁决（`:40` 的第三段判据已由 §5.2 收口，裁决后删豁免行）；`assert-contract-error-enum-matches-spec` 标注已落地范围。
  - 四处改动：① `typed-api-client`（**`:16`，与 task 原文一致**）追加"add-openapi-integration 追加口径（勿重复登记）"，写明契约侧前置已交付、**本条剩余范围因此收窄为纯 codegen 侧**（design D-1 ①③ 两条否决理由本变更刻意未动），并加一条接线纪律——**不要新写一套锁**，新增生成物若要锁就复用 `contract.lock` 的清单形态；② 新增 `close-contract-additional-properties-asymmetry`（落 `:79`）；③ 新增 `decide-admin-filter-unauthorized-code`（落 `:47`，纯裁决项）；④ `assert-contract-error-enum-matches-spec` 末尾标注落地进度。
  - **task 原文两处与实际不符，按真值登记**：(a) 原文引 `:40`，实测 `assert-contract-error-enum-matches-spec` 在 **`:45`**；(b) 原文说"第三段判据**已由 §5.2 收口**，裁决后删豁免行"——**不成立**：§5.2 依赖 §9.1 的人工裁决（AI 不得代签），本轮**未落地**，豁免集尚未写进任何测试。故标注里明写"第 ③ 段仍未落地，卡在 §9.1"，没有把未做的事写成已做。
  - ②的实测**比 task 描述的范围更宽**：原文只说"ranking `Error` 缺 `additionalProperties: false`"，实测不对称是全仓性的——`additionalProperties` 对 `type: object` 的计数为 `auth` 13/12、`attractions` 1/14、`posts` 1/9、`city` **0/4**、`home-ranking` **0/8**，即除 auth 外四份近乎全缺，不止 ranking 的 `Error` 一处。条目里写清后果（`additionalProperties` 缺位＝wire 多返一个键仍然"符合契约"，5.3 那类 ⊆ 判据抓不到未来的静默放宽）、不擅自回改的授权理由，以及三步正确姿势（先修 yaml 语法、加严时须同步跑该域 wire 金样且**不得反过来删实现字段凑绿**、最后补一条两向恰等的跨档守卫）。
  - ③与④刻意分列（并在条目首句自陈理由）：④那条还含未落地的第 ③ 段，裁决落地不等于它完成；合成一条会让"裁决已做、守卫未做"这种半完成状态无法表达。③里给出两个互斥选项各自的下游改动面（选项①动 3 处固化期望且撞上 `add-user-authentication` §7.5"一行未改"；选项②会让第 ① 段"契约 enum == §2.4"当场分叉）与裁决后的必做动作（删豁免行 + 验 `CONTRACT_STRICT=1` 真判红，即 5.4）。
  - ④另登记一条**本变更新发现、原条目未覆盖**的第四格漂移：design §2.1 给 `lock|unlock` 登记 `409`、契约与实现都是 `404`、而 design 自己的 §2.4 裁决取 404 ⇒ §2.1 那一格是被推翻的残留；并如实标注"原条目所列 A1/A2 的 `409` 是否就是同一格**未去重核实**"，不假装已核对。
  - 复验：`make healthcheck` → `1 WARN, 0 FAIL`；`openspec validate --strict` → valid。backlog 是纯文档，无测试路径，故不跑套件。

## §8 收口

- [x] 8.1 `npx openspec validate add-openapi-integration --strict` 通过（贴输出）。
  - 实测（2026-12-19）：`npx --no-install openspec validate add-openapi-integration --strict` → `npm notice run 'openspec' validate add-openapi-integration --strict` / `Change 'add-openapi-integration' is valid`，`EXIT=0`。用 `--no-install` 是为了不新增任何依赖（规格要求本变更「无新增依赖」）。
- [ ] 8.2 `make verify` exit 0（后端全量 + 前端 262 用例均须绿；`make test-unit` 新耗时写入本文件）。
- [ ] 8.3 `make contract-check` 单独入口全绿；`make healthcheck` 0 WARN 0 FAIL。
  - 前半已达成、后半未达成，故**保持未勾**：`make contract-check` → `Tests run: 31, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS`（Maven `Total time: 22.718 s` 冷编译；本文件写盘前复跑 `14.409 s`，差值全在增量 `testCompile`）；`make healthcheck`（2026-12-19 复跑）→ `healthcheck: 1 WARN, 0 FAIL`，唯一 WARN 为 `变更 add-spots-list-page 无 delta spec`，来源是他人在途变更目录（`?? openspec/changes/add-spots-list-page/`，其下只有 `proposal.md`/`tasks.md`），非本变更引入，见 7.2 说明与 §9 上报。
- [ ] 8.4 以 `specs/openapi-contracts/spec.md` 的 13 个 Scenario 为验收单逐条贴证据（含"无新增依赖"的 `pom.xml`/`package.json` diff 为空证据、"无新增 HTTP 面"的端点集合证据）。
- [ ] 8.5 提交顺序执行并记录 sha：**先** `backend/` 子模块内提交（Conventional Commits，subject 含 `add-openapi-integration`）取稳定 sha，**再**主仓提交契约/文档/命令面与 gitlink（依赖 0.2 授权）。
- [x] 8.6 写会话检查点 `tasks/sessions/2026-12-16-add-openapi-integration.md`（当前位置、锁值表、未决裁决、下一步）。**中途写入（2026-12-18 15:05），非收口版**：四要素齐（进度 3/41 实测、5 份锁值表、§9 两闸与 S05 裁决、下一步 8 步顺序），但 §4/§8.2 的全量实测尚未采集，收口时须复写本文件而非另开新档。
  - **2026-12-19 已按该承诺复写**（同一文件、未另开新档）：进度更正为 **16/41**（本行里的 "3/41" 是当时那次中途写入的历史口径，勿再引用），补入 §4 覆盖面守卫 35 条缺口的三类成因、§6 总览交付、`make contract-check` 31/31 与后端全量 `Tests run: 1105, Failures: 0, Errors: 0, Skipped: 3` 实测。`make verify` / `make test-unit` 两项**仍未采集**，0.1 保持 `[ ]`。

## §9 人工裁决与签名（AI 不得代签）

- [ ] 9.1 `UNAUTHORIZED` 越枚的处置裁决（改 `AdminAuthFilter` 用册内码，还是并入 design §2.4 成为第 11 枚）——影响 §5.2 豁免集能否删除；由人裁决并在本行末写 `裁决：<结论> / reviewed by <名字>`。
- [ ] 9.2 本变更新增 5 份契约的"如实冻结异构形状"确认（即接受把 task 400/404 异构形状、assistant 单键 503 写为契约承诺），须由具备 API 设计经验的成员在本行末追加 `reviewed by <名字>` 后方可勾选（`TECH_SELECTION.md:11` 禁止条款边界 + `harness/guardrails.md` 规格冲突须仲裁）。

## 基线（0.1 填写）

- `make test-unit` 耗时：待填（截至 1.3 未跑过 `make test-unit`，不宜填估值；§4.4 前补采）
- `make verify` exit：待填（同上）
- `sha256sum contracts/*.openapi.yaml`（2026-12-18 实测，5 份，同 `contracts/contract.lock`）：
  - `attractions.openapi.yaml` `718db340819f991b4babb4d1accfaf127bea61ad2150732fb549f1aaf8d34314`
  - `auth.openapi.yaml` `202342fd1bac6e9a862380b4acee6cd7751b13f11cb1618c2cbceac9e20a9470`
  - `city.openapi.yaml` `75ec77adfad7a02a7e77a6bd42899a9ebf8cbf9308d467ad55f806aa0e773219`
  - `home-ranking.openapi.yaml` `4ebb69349cb9d1aa9a0d5d00f99b5a396592844626e165674457841ff6680017`
  - `posts.openapi.yaml` `ed506b9b037876b074aa642cdd58af3c801ea07a097c3bd120c72e27dcc56004`
- 单类守卫耗时基线：`OpenApiLockManifestTest` Maven `Total time` 5.370s（Spring 上下文未启动，供 §3/§4 对照）。
- `sha256sum contracts/auth.openapi.yaml`：待填
