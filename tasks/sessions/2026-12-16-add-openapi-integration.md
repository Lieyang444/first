# checkpoint — add-openapi-integration — 2026-12-19（§1/§3/§6 全量交付 + §4 覆盖面守卫落地（4.3 半边未闭合）+ §7.1 治理先行；进度 16/41；`make contract-check` 31/31 全绿；后端全量 1105/0/0/3 BUILD SUCCESS；`openspec validate --strict` 通过；两道人工闸未过；B1/B2 待裁决）

> 文件名沿用本变更 `tasks.md` §8.6 指定名（`2026-12-16-…`，即变更创建日）；未改名以免与 §8.6 的验收字面冲突。本文件是**按 8.6 承诺的复写版**（原为 2026-12-18 15:05 的中途写入），同一文件覆盖、未另开新档。

## 0. 当前位置

- 位置：`openspec/changes/add-openapi-integration/tasks.md` 实测 **已勾 16 条 / 共 41 条**（`grep -c '^- \[x\]'` = 16）。已勾：§1 的 1.1/1.2/1.3（`:12`、`:14`、`:20`）、§3 的 3.1/3.2/3.3（`:41`、`:49`、`:54`）、§4 的 4.1/4.2/4.4（`:65`、`:68`、`:74`）、§6 的 6.1/6.2/6.3/6.4（`:87`、`:91`、`:99`、`:104`）、§7 的 7.1（`:111`）、§8 的 8.1（`:134`）与 8.6（`:141`）。
  **历史口径更正链（后续以本行为准）**：口头报的 "3/46" 错 → 总数实为 41；"3/41" 漏算 8.6（实为 4）；§3 三条后 7/41；§6 四条 + §7.1 后 12/41；§4 三条后 15/41；本轮 8.1 实测通过后 **16/41**。
- 章节行号（本轮实测，159 行）：§0:5 §1:10 §2:31 §3:39 §4:63 §5:78 §6:85 §7:109 §8:132 §9:143 基线:148。
- 状态：§1、§3、§6 **交付且验证**；§4 **主体交付**（4.3 的「29 条全覆盖」半边依赖 §2 与 B1，见 §4）；§7.1 **交付**（治理先行有 diff 证据）；§2、§5、§7.2–§7.8、§8.2–§8.5、§9 未开工或 blocked；§0.1 仍 `[ ]`（`make test-unit` / `make verify` **两项未采集**，如实标注）。
- 一句话结论：契约面现在有三道常驻真判据（字节锁 + 结构合法性 + 端点覆盖面双向比对）加一道派生视图守卫，全部自证有牙；但**两道人工闸未过**（§0.2 授权、§9.1/9.2 签名），故 §7.4 契约入库、8.5 提交、5.2 豁免删除、2.x「如实冻结异构形状」**在授权前一律不可推进**。另有 **B1/B2 两项需人裁决**（见 §7），都不是技术缺口。

## 1. 口径更正与实测到的新事实（接手者请先读这一节）

1. **§4 的规格硬数字全部过期，实测口径如下（勿再按 29/7 立判据）**：`spec.md:22` 写「29 条端点（7 个 controller）」；实测 `RequestMappingHandlerMapping` 注册 **63 条运行时端点**、文档集解析出 **28 条 operation**、`grep -rln @RestController src/main/java` 22 个文件里 **7 个是 `*ApiAdvice`**（真 controller 15 个）。上一版检查点记的「70 mapping 注解 / 5 契约 / 40 契约内操作」是**源码静态计数**，与运行时注册表口径不同且偏低/偏高都不准——本变更一律以 **63 / 28 / 35（台账）** 为准。
2. **`operationId` 分布：3/5 份契约根本没有它**。`attractions 0 / auth 15 / city 0 / home-ranking 7 / posts 0`。⇒ §6.2 的「稳态规格出处」列**已定案不依赖 operationId**（改为扫稳态规格文本里的逐字 `/api/...` 路径，见 §5 偏离①），不要回头改成按 operationId 建键。
3. **`contracts/index.md` 的行数口径**：生成器打印「4895 字节，55 行」，而 `wc -l` = 54 —— 差异是末行无换行符，**不是内容不一致**；核对时以 `wc -c` 4895 或 `OpenApiIndexTest` 的逐行相等断言为准。
4. **`index.md` 的「稳态规格出处」列 28 行全为 `—`，且这不是匹配 bug**（需上报，非本变更修复范围）：实测交叉为空的原因是双侧错位——能解析的 3 份契约（attractions/auth/city）对应变更**全都还在途未归档**，稳态规格里没有它们端点的逐字路径；反过来稳态规格确实写出路径的端点（`/api/home/top-spots`、`/api/posts`、`/api/tasks`、`/api/hello`、`/api/assistant/ping`）恰好落在**解析不了的两份契约**（home-ranking/posts，即 B1）或**还不存在的契约**（§2 的 task/demo/ai 三份）里。这一列要等 B1 修好 + §2 补齐 + 相关变更归档后才会开始有内容。
5. **两份 city 规格互斥，单改分支无法调和**（§2 的前置障碍）：已完成侧 `openspec/changes/add-city-module/specs/cities/spec.md:26` 要求成功体是 `{items:[CitySummary]}` 外壳 + 非枚举分类 **422 `UNKNOWN_CATEGORY`**（`:41`、`:68`）；提案侧 `openspec/changes/add-city-management/specs/city/spec.md:39` 要求成功体**就是 JSON 数组本身、MUST NOT 包裹 `items`/`total`**，`:46`/`:49` 要求未知分类 → **200 `[]`**。两种形状互斥 ⇒ 只改分类分支，提案侧仍会因外壳判据红。且 §2 三份契约的形状冻结本身卡在 **§9.2 人工签名**。
6. **跨语言复核依赖常量文本**：`frontend/src/__tests__/notice-normalize.test.ts:195-196` 用正则 `/LOCKED_SHA256\s*=\s*"([0-9a-f]{64})"/` **从 Java 源码文本里提取**锁值 ⇒ 三处 `LOCKED_SHA256` 常量的**文本形态不可改写**（改数组、换行、加注释打断都会让前端测试假红）。task 7.6 收敛定位逻辑时只能动 `locateContractsFile()`。
7. **治理前置已达成**：`harness/commands.md:24`、`:25` 已注册 `contract-check` / `contract-doc`（**先注册后实现**，顺序符合 `harness/commands.md:3`）；`scripts/healthcheck.sh:17` target 清单从 8 项 → **10 项**。
8. **`contracts/` 里混有一份非契约文档** `auth.api-spec.md`（已跟踪）。清单与总览只收 `*.openapi.yaml`，生成 `index.md` 时不要把 `.md` 当契约扫进去。

## 2. §1 锁清单守卫实测（交付且验证）

改动前编译基线：`mvn -o -B -f backend/pom.xml -q test-compile` → exit 0。

- **1.1 RED**：`Tests run: 3, Failures: 2`，红于 `锁清单不存在：…/contracts/contract.lock`（`OpenApiLockManifestTest.java:44`、`:59`）。
- **1.2 GREEN**：`mvn -o -B -f backend/pom.xml test -Dtest=OpenApiLockManifestTest` → `Tests run: 3, Failures: 0`，`BUILD SUCCESS`，`Total time: 5.370 s`。清单由 `sha256sum *.openapi.yaml > contract.lock` 生成（**零手抄**）。
- **1.3 判据加固**：给 `city.openapi.yaml` 追加一个换行 → `Tests run: 3, Failures: 1`，失败信息**同时**含锁值 `75ec77ad…773219` 与漂移实测 `f1687f8f…6ea22c`；`cp` 复原后回到 `75ec77ad…773219`，`git diff --stat` 为空、`git status --porcelain contracts/` 逐项一致（**零残留**）。
- **判据③（清单 ↔ Java 常量互证）两级证据**：纯函数级 `snapshotLockProblems(...)` 常驻反例覆盖「单侧改值」「缺条目」两种分叉 + 一个空集正例（证明非恒红）；真文件级**只改 `contract.lock` 里 auth 行末位字符**（`…9470`→`…947f`，实测 436 字节 / 1 行 / 1 字符），契约字节不动 ⇒ 复跑 `-Dtest='OpenApiLockManifestTest,AuthOpenApiContractTest'` → `Tests run: 9, Failures: 2`，**两条同时红**（清单侧报「两套锁分叉」并带常量所在源码路径；`AuthOpenApiContractTest` 5 条**保持绿**——文件哈希快照锁只锁字节不读清单，可见三处锁各司其职）。复原经 `diff -q` 逐字一致 + `sha256sum -c contract.lock` 5 行全 `OK` 双重自证。
- 独立复核（本文件写盘前可复跑）：`cd contracts && sha256sum -c contract.lock` → 5 行全 `OK`，`EXIT=0`。

| 契约文件 | sha256 |
| --- | --- |
| `attractions.openapi.yaml` | `718db340819f991b4babb4d1accfaf127bea61ad2150732fb549f1aaf8d34314` |
| `auth.openapi.yaml` | `202342fd1bac6e9a862380b4acee6cd7751b13f11cb1618c2cbceac9e20a9470` |
| `city.openapi.yaml` | `75ec77adfad7a02a7e77a6bd42899a9ebf8cbf9308d467ad55f806aa0e773219` |
| `home-ranking.openapi.yaml` | `4ebb69349cb9d1aa9a0d5d00f99b5a396592844626e165674457841ff6680017` |
| `posts.openapi.yaml` | `ed506b9b037876b074aa642cdd58af3c801ea07a097c3bd120c72e27dcc56004` |

注：`home-ranking` 与 `posts` 在父仓是 ` M`（他人在制），其锁值随字节变动需同步——清单**不含注释**（`#` 会让 `sha256sum -c` 报 improperly formatted 而失去独立复核手段），同步纪律由测试失败信息 + `contracts/README.md`（task 7.3）承载。三向互证：`auth/AuthOpenApiContractTest.java:25`、`ranking/OpenApiContractTest.java:29`、`city/CityOpenApiContractTest.java:35`。

## 3. §3 文档集合法性守卫实测（交付且验证）

`backend/src/test/java/com/example/app/contract/OpenApiDocumentSetTest.java`（约 570 行，`??`，归本变更所有）。**不启 Spring 上下文**，`Yaml(new SafeConstructor(new LoaderOptions()))` 真解析，满足 `specs/openapi-contracts/spec.md:27` 的「SHALL NOT 以字符串包含代替解析」。判据五条：可解析 / `openapi` 须为**字符串** `"3.0.3"` / `$ref` 可解析且禁跨文件远程 / 全局 `operationId` 唯一 / 每操作 ≥1 个 2xx 且（≥1 个 4xx·5xx·`default`，或恰为单个无 `content` 的 204）。

首跑 `Tests run: 5, Failures: 0` / `BUILD SUCCESS`，`Total time: 14.634 s`；解析耗时打印 47 / 46 / 58 ms（不设阈值，CI 冷启动会假红）。

变异验牙口（对**本测试自身文件**定点变异，跑完 `cp` 复原 + `diff -q`）：C＝删 `KNOWN_PARSE_DEFECTS` 的 `posts` 条目 → 主守卫报未登记解析失败（`第 77 行第 36 列`，与 python 侧逐字一致）；B＝`exemptionsFor` 强制空集 → 报 `auth.openapi.yaml POST /api/auth/logout … 实测 [204]`，证明 204 豁免**承重**；A＝虚构豁免键 `POST /api/auth/nope` → `deliberatelyTotalOperationExemptions_…:174` 报「里找不到」，证明豁免集被反向核验、不会沦为永久免罪符。

设计取向（勿回头改）：反例**常驻**而非「注入后删除」（一次性反例删掉后判据退化成恒真就再无人发现）；且不碰 `contracts/` 下的他人在制哈希锁。豁免集记**根因源码文本而非行号**（他人 diff 会移行，锁行号会假红）。**不锁契约份数**——新增契约应自动进这道门。写完后先修 6 处自查缺陷再首跑（空豁免集、text block 括号错位、fixture 误用整表 keySet、硬编码行/列号、`collect` 重载推断、裸 cast），已记录在 tasks 3.1 说明。

## 4. §4 覆盖面守卫实测（本轮新增，主体交付）

交付物：`backend/src/test/java/com/example/app/contract/OpenApiEndpointCoverageTest.java`（6 用例，`??`，归本变更所有），**注入生产 `RequestMappingHandlerMapping`**（判据依赖运行时注册表，无法降级为无上下文）。

- **4.1 上下文口径（实跑）**：打印 `[OpenApiEndpointCoverageTest] 上下文 AnnotationConfigServletWebServerApplicationContext / application；实测运行时端点 63 条，文档集 operation 28 条，台账 35 条`。auth 15 条确在注册表内（`POST /api/auth/register`、`/login`、`/logout` 三条常驻断言钉住，缺位即整域误判）——这正是本条 task 要防的「契约多余项」误判。
- **4.2 RED（已取得）**：`Tests run: 3, Failures: 1`，`[后端有、契约无（Scenario「新增端点未登记契约即判红」）] Expecting empty but was: [35 条]`，逐条带 `METHOD /path` 与 `controller#方法 [模板 …]`。**不是 tasks 4.2 预期的 7 条而是 35 条**，三类成因（已逐条核对）：
  - **12 条**＝两份在 HEAD 里就解析不了的契约贡献的 operation（`home-ranking` 7 + `posts` 5，按缩进提取确认）无法参与比对 —— 即 **B1**，两文件在工作区是他人在制 ` M`，本变更零改动；
  - **15 条**＝§2 要补的三份契约范围 **7 条**（`/api/hello`、`/api/assistant/ping`、`tasks` 域 5 条，与规格预期的 7 条**逐条吻合**）**＋ posts 域从未被任何契约声明的 8 条**互动/评论面存量；
  - **8 条**＝Spring Boot `BasicErrorController` 的 `/error` 八个方法（框架错误派发面）。**决策：不为其立契约承诺**，理由是规格同篇 SHALL NOT 禁止本变更新增对外 HTTP 面，为 `/error` 立契约反而是新增承诺。
  ⇒ 这条红灯作为 §2 的机器验收单**只覆盖其中的 ②-7 条**；①③ 与 ②-8 条须各自另行裁决（①归契约作者、②-8 归 posts 域、③建议明示豁免为框架面）。
- **4.3 保持未勾**（半边未闭合）。已落地：自证 `comparisonFailsOnAnUnregisteredEndpoint`（合成 `GET /api/__coverage-probe__` 注入运行时集合，断言它被报成缺口且归属可读）+ 反向判据 `noDocumentedOperationLacksARuntimeEndpoint`（28 条 operation 全命中注册表，**实测多余项 0**）+ `unexpectedGaps`/`strictRequestedFrom` 纯函数自证。未落地：「29 条全覆盖」须等 §2 三份契约与 B1 的 YAML 修复，二者都不在本 task 可关闭范围（§2 的形状冻结还卡在 §9.2 人工签名）。
  - 为使守卫**现在就常驻生效**，既有 35 条缺口以**显式台账**承载（`LEDGER_UNPARSEABLE` 12 / `LEDGER_NO_CONTRACT` 15 / `LEDGER_FRAMEWORK` 8），判据取「**实测缺口 ⊆ 台账**」而非集合相等——这样 Scenario -012 的 THEN 与 AND 两条同时成立：**补齐契约后端点自动离开实测缺口集合，不需改本测试**；台账只减不增，三组数量由 `ledgerMatchesTheMeasuredBaseline` 钉住，条目增删都是显式 diff；`CONTRACT_STRICT=1` 时台账整体失效（与 5.4 给 §5 豁免集定义的失效路径同构），纯函数在 fixture 上常驻证明「置位即全部追究」，不是死代码。实测：`实测缺口 35 / 台账 35 / 判据实际追究 0（CONTRACT_STRICT=false）`；终版 `Tests run: 6, Failures: 0` / `BUILD SUCCESS`。
- **4.4 性能复验（实跑）**：复用对象定为 **`AuthControllerTest`** 并**逐字复制其 properties**（`AuthResponseGuardRuntimeTest` 多一条 `homepage.admin.api-token`，缓存键不同必然另开上下文；`AuthControllerTest` 那份是含 auth 装配的最小块）。`-Dtest=AuthControllerTest` → `Total time: 14.470 s`（本类单跑 `7.501 s`）；`-Dtest='AuthControllerTest,OpenApiEndpointCoverageTest'` → `Total time: 15.166 s`、本类 `1.579 s`，**增量 0.7s**，远低于 15s 阈值。`@MockitoBean` 不参与 TestContext 缓存键（Framework 7.1 语义），复用成立。
  ⚠ 「与 0.1 基线对比」**无法执行**——`make test-unit` 基线从未采集（0.1 仍 `[ ]`），此处给的是可复现对照实测而非估值。`make contract-check` 墙钟 `6.761 s → 22.718 s`（25 → 31 用例），这 +16s 不是回归，而是该子集此前**不含任何需要 Spring 上下文的守卫**。

## 5. §6 总览文档生成实测（交付且验证）

`ContractIndex.java`（生成器 245 行）+ `OpenApiIndexTest.java`（7 用例）+ 产物 `contracts/index.md`（4895 字节）。

- **结构性无副作用**：`render()`/`operations()`/`steadySpecSources()`/`diffLines()` 全部只返回 `String`/集合，唯一的 `Files.writeString` 在 `write()` 里，而 `write()` 只在 `writeRequested()` 为真时被调用 ⇒「生成过程无副作用」是**结构成立**，不靠"记得别写"。双证据：常驻断言 `testRunWritesNothingUnderContracts` 对 `contracts/` 下**全部**文件做 name→sha 快照；命令行侧 `make contract-check` 前后 `git status --short contracts/` 与 8 个文件的 `sha256sum` 两份 diff **均为空**。
- **6.2 GREEN**：`make contract-doc` → `已重新生成 …/contracts/index.md（4895 字节，55 行）`，`Tests run: 7, Failures: 0, Skipped: 1`（跳过的是 `testRunWritesNothingUnderContracts`，本次就是来写盘的，用 `assumeFalse(writeRequested())` 让位），`BUILD SUCCESS`，`Total time: 14.616 s`。产物含 `## 端点总览（28 条 operation）` + `## 未纳入总览的契约（2 份）`。
- **6.3 过期即失败（实跑红→绿）**：选 `city.openapi.yaml`（tracked 且 clean，复原可用 git 自证），给第 36 行 `description` 追加**一个字符**（`。`，UTF-8 3 字节：6213→6216），`diff` 确认仅 1 行差异 → `Tests run: 7, Failures: 1`，唯一失败报 **`第 42 行不一致` / `第 43 行不一致`**（正是 city 两行）且两侧行内容给全、锁值列 `75ec77ad` → `c433c1f7`；另 6 条保持绿。`cp` 复原后 `diff -q` 逐字一致、`git diff --stat` 为空、`sha256sum -c` 全 `OK`、复跑 `7, Failures: 0`。
- 三处**设计定案**（勿回头改）：① 「稳态规格出处」不依赖 operationId，改为扫 `openspec/specs/**/*.md` 里逐字写出的 `/api/...` token 并归一路径变量名（`{id}`/`{slug}`/`{taskId}` → `{}`）后**精确相等**才命中，由常驻用例 `specColumnIsDrivenByPathTemplateNotOperationId` 钉住；人工映射表被排除（它比契约先过期，而"过期的总览"正是本要求要消灭的东西）。② 「锁值」列取**实测整文件 sha** 而非 `contract.lock` 抄件——否则 6.3 要求的"改一个描述字符即红"会**落空**（改描述不改总览一个字）；"实测 ≠ 清单"那层仍由 `OpenApiLockManifestTest` 判红，两道守卫各管一段。③ 解析失败的两份进「未纳入总览的契约」小节并带完整根因（含行列与 offending 源码行），**不静默省略**——静默会让这张表"看起来是全的"，比缺一块更糟。
- 复用：`parse`/`describeParseFailure`/`stringKeyed` 从 `OpenApiDocumentSetTest` 上移到 `ContractFiles`（该类定位是"读取支撑件、不含判据"），守卫与生成器共用；迁移后回归 `Tests run: 18, Failures: 0`。

## 6. §7.1 命令面与治理实测（交付）

- **治理先行有 diff 证据**：先往 `harness/commands.md` 注册表插两行（`:24`、`:25`，在 `make verify` 行之前，写明"何时运行"与"预期输出"），**再**实现 Makefile target。
- **`make verify` 未改的证据**：`git diff -U0 -- Makefile | grep -c '^[-+]verify:'` → **0**（`verify: lint typecheck test` 只作为上下文行出现）；整份 diff 只有 `.PHONY` 加两个名字 + 在 `verify` 与 `changes` 之间新增 8 行。
- 开关取**或**（`-Dcontract.write=true` + `CONTRACT_WRITE=true`）：surefire 是否把命令行 `-D` 用户属性转发给 fork JVM 属插件行为，而 fork 子进程继承父进程 env 是无条件的——两条都置位不是图方便，是不赌其中一条生效；取值按布尔严格解析，`1` 不算开启。
- 两次自打自红（都改实现而非放宽断言）：① `writeSwitchIsOffByDefault` 断言真实进程里开关为 false，在 `contract-doc` 模式下必然自相矛盾（`Failures: 1` → `Expecting value to be false but was true`）→ 抽成纯函数 `writeRequestedFrom(property, env)` 用五组取值常驻自证；② Makefile 里原写 `CONTRACT_WRITE=1`，被该自证当场证伪（`Boolean.parseBoolean("1")` 为 false）→ 统一为 `true` 并同步注册表措辞。
- `-Dsurefire.failIfNoSpecifiedTests=false` 的理由：`-Dtest` 是模式选择器，某类被改名/挪包时默认"零匹配即整体失败"会把"守卫被删了"误报成"契约坏了"；关掉后漏匹配由总数与逐类清单暴露（本文件每条证据都逐类列数，正是为此）。
- **7.2 保持未勾**：`scripts/healthcheck.sh:17` 已 8 → 10 项（一并补 `contract-doc` 是**加严偏离**：7.2 只点名 `contract-check`，但"唯一写盘路径"的存在性同样该被探针看见），两项实测均 `OK 命令面就绪`；清单加长不打红既有测试（`grep -rn 'healthcheck' backend/src/test` 零命中）。**2026-12-19 复跑 `make healthcheck` → `healthcheck: 1 WARN, 0 FAIL`**，唯一 WARN 是 `变更 add-spots-list-page 无 delta spec`（该目录父仓 `??`，其下只有 `proposal.md`/`tasks.md`，**非本变更引入**：补清单前的基线实测同样是 1 WARN 且同源）。本变更不替别人的在途变更补 delta spec（那等于替别人的 change 定验收单）→ **8.3 的"0 WARN 0 FAIL"同样不可宣称**。

## 7. 全量与命令面实测（本轮已采集项 / 仍未采集项，严格区分）

已实测（2026-12-19）：

```bash
make contract-check                                   # Tests run: 31, Failures: 0, Errors: 0, Skipped: 0 / BUILD SUCCESS（冷编译 22.718 s；本文件写盘前复跑 14.409 s，差值全是增量 testCompile）
mvn -o -B -f backend/pom.xml test                     # Tests run: 1105, Failures: 0, Errors: 0, Skipped: 3 / BUILD SUCCESS / 01:08 min
npx --no-install openspec validate add-openapi-integration --strict   # Change 'add-openapi-integration' is valid / EXIT=0   → 8.1 勾选
make healthcheck                                      # 1 WARN, 0 FAIL（唯一 WARN 归属他人在途变更）
```

后端全量日志留在 `/tmp/speccheck/be_mvn_full_after_S12_4.log`（224 KB）。`8.1` 的验收字面是「`npx openspec validate … --strict` 通过（贴输出）」，实测完全吻合，故本轮勾选；用 `--no-install` 是为不新增依赖（规格要求本变更「无新增依赖」）。

**仍未跑，不得当作通过**：`make verify`（8.2 的 exit 0 门槛）、`make test-unit`（0.1 基线）、`npx vitest run`（本轮未复跑前端）。跑全量前先预期在册的外部失败（post/ranking 域 6 条，见 `2026-12-17-add-city-module.md` §4），归属至今未确权。

## 8. 已试败途（新会话务必先读）

- **本轮自红（已修，勿重复犯）**：`LEDGER_NO_CONTRACT` 误含一条 `GET /api/posts/{}`，使三组并集成 16 条、与「三组互不相交」断言冲突 → 删该条改回 12/15/8 = 35 后 6/6 绿。台账三组数量必须与实测缺口总数自洽。
- **spring-webmvc 实际解析版本是 7.1.0**（Boot 4.2.0 → Framework 7.1.0）：`getPatternValues()` / `getMethodsCondition()` 可用；本地仓库里那个 6.0.9 jar 是干扰项，**勿按 6.x 判断 API 可用性**。
- `@MockitoBean` **不参与 TestContext 缓存键**（实测复用成立，见 §4 的 4.4）。
- snakeyaml 2.7 是**传递 compile 依赖**，`grep snakeyaml backend/pom.xml` 零命中属正常（"无新增依赖"的 diff 证据仍成立）。API 实测：`SafeConstructor(LoaderOptions)` 存在；`Mark.getLine()/getColumn()` 是 **0-based**；`MarkedYAMLException` **无 `getSnippet()`**（offending 源码行须自己按 mark 取）；`ScannerException` 是其子类；列号语义与 PyYAML 一致。
- Java 源码字符串里**禁用半角引号**（text block 内同理，容易编译错）。
- 清单**刻意不含注释行**（`#` 会让 `sha256sum -c` 报 improperly formatted，失去独立复核手段）。
- 编译期坑（已修）：`new UncheckedIOException(NoSuchAlgorithmException)` **非法** → 用 `IllegalStateException`；`forEach` lambda 内调 `throws IOException` 的方法编不过 → 改增强 `for`；text block 与 `String.format` 混用易括号错位。
- `mvn -o clean` 在本仓**不可用**（`maven-clean-plugin` 离线解析失败），清产物用 `rm -rf backend/target/classes backend/target/test-classes`。跑后端一律带 `-o` 与 `-f backend/pom.xml`；Jackson 3、`maven.compiler.release=25`，勿按 Jackson 2 写序列化断言。
- `TaskOutput` **不吃后台 mvn 的 task_id**（返回 not found）→ 长任务改成把输出重定向到 `/tmp/speccheck/*.log` 后读文件。
- 已排除、**勿重复调查**：`contracts/auth.api-spec.md` 非契约；F7 非并行争 CPU；7002 端口在前非状态污染；`DELETE FROM posts` 非主因；`spot-ranking.ts(119,7)` tsc 报错、`RankingViewKeySetTest` 陈旧 class、`spots/[slug]` 路由不存在；vitest 5.1.2 已移除 `poolMatchGlobs`；`grep '^### \['` 计数 0 属行格式误判。

## 9. 人工闸、待裁决项与 blocked 项（授权前不得推进）

- **闸①（tasks §0.2，未过）**：需人明确两项授权并记录裁决原文 —— ① `contracts/auth.openapi.yaml` + `auth.api-spec.md` 纳入版本控制并提交；② 本轮允许 git 提交且先子后主。**连带 blocked**：**7.4**（契约入库）、**8.5**（提交）、**2.x 的「如实冻结异构形状」写入**。**「继续」这类指令不构成对该闸的授权。**
- **闸②（tasks §9.1 / §9.2，「AI 不得代签」）**：`UNAUTHORIZED` 越枚处置裁决（影响 **5.2** 豁免集能否删除 → 也 blocked）；5 份契约「接受把 task 400/404 异构形状、assistant 单键 503 写为契约承诺」须由具备 API 设计经验的成员签 `reviewed by`。§2 三份新契约的形状冻结正卡在这里。
- **待裁决 B1（YAML 语法缺陷，权限阻塞）**：`home-ranking.openapi.yaml` 根因 `detail: recommend slot not found: 42`（实测 `第 224 行第 45 列`；HEAD 版同错在 line 210 column 45）；`posts.openapi.yaml` 根因 `summary: 创建文章（需 Authorization: Bearer <access>）`（实测 `第 77 行第 36 列`；HEAD 版 line 41 column 36）。两处**都已在 HEAD 里**（`git show HEAD:contracts/…` 复现同错，行号后移系他人在制新增行），说明此前的契约测试只比哈希、从未真解析过这两份文件。**最小改法＝各给该标量加一对引号，零契约语义变化**、不改任何响应/字段；但两文件在父仓是他人在制（` M`），本变更不得代改。当前由 `OpenApiDocumentSetTest.KNOWN_PARSE_DEFECTS` + 覆盖面台账 12 条承载；授权后删登记条目即可由棘轮自证修法与记录相符。**这 12 条也是 §4 缺口里唯一"改一处即消解"的部分。**
- **待裁决 B2（规格冲突）**：`specs/openapi-contracts/spec.md:27` 要求「每个 operation 至少声明一个 2xx 与一个非 2xx 响应」，而 `auth.openapi.yaml` 的 `POST /api/auth/logout` responses 实测仅 `['204']`，其 summary 自述「恒 204（含令牌无效，见 design D-5——避免成为有效性 oracle）」，实现侧 `AuthController.java:90` + `AuthenticationService.java:491`（注释「缺省即无操作，仍回 204」）与之一致。**规格要失败分支、设计要恒 204，字面互斥**：补失败分支会造出规格明令禁止的令牌有效性 oracle。本变更以 `DELIBERATELY_TOTAL_OPERATIONS` **点名豁免**承载（只放行「恰为单个无 `content` 的 204」这一种形状）。**建议按 S05 先例改判提案侧**（规格里写明「恒 204 的幂等端点除外」），但**未认定哪一方应改**，裁决前冲突留在代码里可见。
- **上报（工具误报，仅备案）**：写 `OpenApiDocumentSetTest` 时工具侧提示 `[unsafe_yaml_load]` 指向 Python `yaml.load`；本类用 snakeyaml `SafeConstructor`（不构造任意类型实例），提示不适用。
- **blocked：task 7.6 不可执行**。`ranking/OpenApiContractTest.java` 是子仓 ` M` 的**他人在制品**，禁改；新测试已按此自建定位逻辑（`ContractFiles`），7.6 须等该文件落定后再做。
- **blocked（未解除）：「干净克隆可跑通契约守卫」这条 Scenario 当前不成立**。`backend/src/test/java/com/example/app/auth/` **整目录在子仓为 `?? untracked`**（对比：`city/*` 已跟踪且干净）。文件在盘可读所以本地全绿，但无提交授权时干净检出拿不到 auth 契约测试与本变更新增的 4 个 `contract/` 测试。
- **已关闭（非暂停）：S05 `S05_city-006`**。用户裁决原文：**「改判为提案侧待实施（推荐）」** ⇒ 实现、契约、测试**一律不动**，判据**维持 ❌ 不改档**。此前「改实现为 200 + 空数组」的方案已被取代，**不得因后续任何「按你建议来」重开改实现路径**。裁决已就地写入 `/root/workspaces/test1/research_report_spec_coverage.md` 的判据行、§三 一览、§六 集中度段与 §七 结论段（§七 同时更正了我原先「一条决策可解锁一批判据」的错误估算——实测只解锁 **1** 条）。V1 迁移的删除/合并待办也已由用户裁决**维持现状、不删不合**，勿再提议。
- **主动不做（不得自动重启）**：代修他人未提交在制品 `AttractionSqlShapeTest.java`；帖子域 slug 化；把 `limit` 的 400 补回实现。
- **未决规格缺陷（已记报告，未动文件）**：posts 主规格三对互斥 Scenario；首页主 CTA 三份规格互斥；中文 `aria-label` 与「整页零 CJK」裁决 D-3 冲突；`add-post-list-stats-and-pagination/tasks.md` 31 处过期 `[ ]`；README 对 `/api/` 命中 0（已由 6.4 修口）。
- **待单独排期**：S04 前端认证转发与页面层（32 条 ❌）。

## 10. 未提交内容（**均未入库，需 §0.2 授权**）

新建、当前 `??`：`contracts/contract.lock`、`contracts/index.md`、`contracts/attractions.openapi.yaml`（§2 要补的 task/demo-api/ai-assistant 三份**尚未创建**）、`backend/src/test/java/com/example/app/contract/{ContractFiles,OpenApiLockManifestTest,OpenApiDocumentSetTest,OpenApiIndexTest,ContractIndex,OpenApiEndpointCoverageTest}.java`、`tasks/sessions/2026-12-16-add-openapi-integration.md`（本文件自身）。

本变更改、` M`：`openspec/changes/add-openapi-integration/tasks.md`（16 条勾选 + 证据 + 基线小节）、`Makefile`（`.PHONY` 两名字 + 两个 target，`verify` 零改动）、`harness/commands.md`（注册两行）、`scripts/healthcheck.sh`（清单 8→10 项）、`README.md`（6.4 一行入口）。

工作树里**不属于本变更**的在制（不得代改、不得顺手提交）：父仓 ` M contracts/home-ranking.openapi.yaml`、` M contracts/posts.openapi.yaml`、` M scripts/seed_homepage.sql`、` M tasks/backlog.md`、` M openspec/changes/add-post-list-stats-and-pagination/tasks.md`；`?? openspec/changes/{add-attractions-module,add-city-management,add-spots-list-page}/`、`?? .codebuddy/rules/spec-driven-workflow.md`；`backend` 子仓多个 ` M`（含 `pom.xml`、`ranking/*`、`guard/ResponseSurfaceArchitectureTest.java`、`ranking/OpenApiContractTest.java`）+ 多个 `??`；`frontend` 子仓 17 ` M` + 3 `??`。`backend`/`frontend` 是 submodule（gitlink mode 160000），提交须**先子后主**（`AGENTS.md:49`）。

## 11. 相邻核对报告的完整性（供接手者复用）

`cd /tmp/speccheck && python3 final_check.py` → **exit 0**（**必须在 `/tmp/speccheck/` 下跑**，脚本用相对路径读 `id2source.json`，在仓库根跑会 `FileNotFoundError`）。本文件写盘前刚复跑，实测输出：基准 id 数 491 = 第二节表行数 491（正则不匹配 0 行）、缺失 0 / 多余 0、状态分布 **`{✅325, ⚠️102, ❌64}`** 与脚本 `:42-43` 期望相符、§三 64 行 / §四 102 行且与第二节双向等价、12 组编号连续。

本轮已随 §4 交付把报告改档到位：§一 openapi 行 `14|5|4|5` 与合计 `491|325|102|64`；§三 标题改 64 并删 `-012` 行；判据 ID 前缀实测是 **`S12_openapi_error-`**（不是 `S12-openapi-`，按后者 grep 零命中）：`-012` ❌→✅（带本轮新证据栏）、`-013` **维持 ❌**（仅更新证据/缺口栏，4.3 未闭合）、`-018`（干净克隆可跑通契约守卫）/`-024`（无新增运行时面）**维持 ⚠️**；§六 首句 64/60/93.8% 与 S12 段 `10❌/7✅/8⚠️` 的「5 条属本簇」拆分、集成层段重写；§七 计数与进展段；§九 补 1105 与日志路径。**这三条判据的状态不得被后续会话"顺手"改档**——`-013` 要等 §2 + B1，`-024`/`-018` 要等 §5 对账。
