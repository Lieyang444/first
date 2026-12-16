# checkpoint — add-typed-controller-responses — 2026-12-16 06:52（apply 收尾轮：§9 登记 + 逐条验收 + 归档预检）

- 位置：`openspec/changes/add-typed-controller-responses/tasks.md`，§0–§8 全部完成并带实测证据；§9.1–§9.5 已勾选，未勾只剩 **0.2**（等人裁决）、**9.5b**（等授权，本轮新拆）、**9.6**（本文件）。
- 状态：全量 `make verify` **`VERIFY_EXIT=0`**（本变更全程第一次整体通过），后端 `Tests run: 594, Failures: 0, Errors: 0, Skipped: 0`、前端 `26 files / 262 tests`，墙钟 144s 对基线 119s（+25s，远低于"退化超 60s 须回来重裁决"阈值）。`npx openspec validate --strict` exit 0、`make healthcheck` `doctor: 16 OK, 0 missing` / `0 WARN, 0 FAIL`。守卫 12/12 绿。**delta spec 实测为 6 条 Requirement × 15 条 Scenario，逐条矩阵见 tasks 文末「§9.4 证据」，全部有证据。**
- 状态收口（2026-12-16 晚，人裁决原文「批准」后）：三项授权（git 提交、D-5 移交、归档执行与顺序）一并获批并逐项执行完毕。backend `2aa312db34f875dbf2a0d6c9ea825b6d3585553a`（30 个本变更文件，`make verify` exit 0: 594/594 + 26 files）、父仓实施记录 `9d60fe27a21ee53af427928d8d5715e5790f841d`（tasks 全勾、0.2 裁决原文、ADR-0009、architecture/backlog 本变更行、会话检查点、backend gitlink）、归档提交 `90263b65f9e48d619328fac12fbab2dde397673e`（CLI 合入 6 Requirement、五处措辞校正、proposal 状态 archived + 落库 sha、目录 git mv 入 `archive/2026-12-16-add-typed-controller-responses/`），三个 sha 均已推 `origin/main`（backend 另推其 `local` 裸仓）；frontend 零提交（本变更前端零文件改动）。归档后 `healthcheck` 0 WARN 0 FAIL、`validate --all --strict` 19 passed，唯一 failed 是历史既有的 `spec/task` long-requirement warning（本变更未改该文件）。在途剩 6 条他人变更，不由本变更排序。归档前本轮确实零 git 写操作，以上均为获批后动作。
- 未提交内容（提交前快照，供追溯；提交后工作区只剩他人 hunk）：`git -C backend diff --name-only` = **15 项**，其中 `pom.xml`（`spring-boot-starter-security`，注释自称 `change: add-user-authentication`）与 `src/main/resources/application.yml`（`logging.*`，注释自称 `change: add-log-file-output`）**不是本变更产物**，逐 hunk 归属已核；余 13 项为本变更改动的 9 个产品文件 + 2 个既有测试文件（`AggregationServiceTest`、`CacheAndAlertTest`，只改打桩的参数匹配器）。新建文件 **17 个** = 产品 9（`ai/{AssistantApiAdvice,AssistantDisabled,AssistantDisabledException,AssistantReply}`、`ranking/{RankingError,RankingViews}`、`task/{TaskFieldErrors,TaskGone,TaskViews}`）+ 测试类 7（`AssistantPingKeySetTest`、`RankingViewKeySetTest`、`RankingWireGoldenTest`、`RankingErrorKeySetTest`、`TaskErrorKeySetTest`、`TaskViewKeySetTest`、`guard/ResponseSurfaceArchitectureTest`）+ 夹具 1（`guardfixture/ResponseSurfaceFixtures.java`）。**更正一处自记数字**：tasks 文末 §8 证据把新建产品文件写成"6 件"，实测是 **9 件**（漏数了 `ai` 域的 4 件里的 3 件），按本节为准。`git -C frontend status --short` = **20 项**、与 §0.1 基线同计数同集合，本变更前端改动面为**零文件**。父仓 `git status --short` = 18 项。
- 已试败途（新会话别重走）：见 §6。

## 1. 改造前后 wire 快照对照（本变更唯一"零漂移"的实质证据）

改造前后**逐字节相同**，且改造前那份快照是在**零产品代码改动**下实测得到并被锁下的（tasks §1.1，`RankingWireGoldenTest` 13/13 绿）。两条读接口体原文（字面量现住 `RankingWireGoldenTest:141` / `:150`）：

```
top-spots : [{"spot_id":"11","title":"西湖音乐喷泉","cover_url":…,"views_7d":470,"rank":1,"source":"auto"},
             {"spot_id":"33","title":"雷峰塔",…,"views_7d":0,"rank":2,"source":"editorial"},
             {"spot_id":"22","title":"灵隐寺",…,"views_7d":200,"rank":3,"source":"auto"}]
hot-posts : [{"post_id":"101","title":"求推荐：杭州一日游","reply_count":30,"rank":1,"source":"auto",
              "author":{"nickname":null},"post_type":"discussion","tags":[],"last_reply_at":"2026-01-15T08:30:45Z"}, …]
```

对照表（改造前 → 改造后，"改动面"列是本变更真正动过的东西，wire 列没动）：

| 出参 | 改造前实现 | 改造后实现 | wire |
| --- | --- | --- | --- |
| `GET /api/home/top-spots` | `String`（服务层手工 `mapper.writeValueAsString`，`LinkedHashMap` 插入序） | `ResponseEntity<List<RankingViews.TopSpotItem>>`（MVC 消息转换器） | 逐字节等快照，MISS 与 HIT 同串 |
| `GET /api/home/hot-posts` | 同上 | `…<List<HotPostItem>>` | 同上，含 `author.nickname:null` 与 `tags:[]` |
| 推荐位 POST/GET/PUT/PATCH | `String`（`RecommendAdminService.viewMap()` 十个 `put`） | `RecommendSlotView`（十组件，声明序 = 旧 `put` 序） | `#ID#`/`#TS#` 占位外逐字符等 §1.2 快照；`id` 首位**未按契约序挪到第 9 位**（见 §2 偏离 C） |
| `GET /api/assistant/ping` | `Map`（503 与 200 两态） | `AssistantReply` / `AssistantDisabled` + `AssistantApiAdvice` | 键集恰 `{reply}` / `{error}` 不变 |
| task 四端点 | `Task`（领域对象直接外泄）+ 内嵌 `TaskController$TaskListView` | `TaskViews.TaskView` / `TaskListView` | 七键 camelCase 不变，`priority` 仍是大写枚举名 |
| 两个 advice 的错误体 | `Map.of(...)` | `RankingError` / `TaskGone` / `TaskFieldErrors` | 键集与取值不变；**成员序是"新获得"而非"保持"**（见 §3） |

关键判据的实测归属（不是纸面推定）：`spot_id` 由 `String` 改 `long` 这个变异**能编译、能启动**，`Tests run: 17, Failures: 3` 里红的全是**字节锁**（差异恰为 `"spot_id":"11"` vs `"spot_id":11`），而恰键集守卫 `RankingViewKeySetTest` **4 例全绿**——"键名不变只变类型"这类改动键集守卫结构性无感，真正拦住它的是 golden 字面量锁。前端后果链：`frontend/src/content/top-spots.ts:24` 是 `spot_id: z.string().min(1)`，数值会让 `:62` 的 `normalizeTopSpots` 逐项 `safeParse` 失败 → `items` 全空 → 区块整块不渲染，即 spec 点名的"整榜被静默丢弃"。

## 2. design 偏离登记（五处，全部按 guardrails"偏离即登记"落档）

**A｜§4.3：组件层递归审计（最重要的一处，原文预言失败即发生）。** design D-6 写"白名单 record 内部的 Map 不违规"，原文 4.3 预言"取值域断言与守卫至少一条判红"——首次施加变异（`TaskView.priority` 改回 `TaskPriority`）实测 **两条都不红**：守卫报文仍是"未结出参违规共 11 条"、无一条 `TaskView#…` 新条目，键集 6 例也绿。按原文"若两条都不红，说明判据有一个是虚的，回来修判据"定性：虚的是守卫——`effectivePayload` 只折最外层、从不进 record 组件，一个白名单 DTO 能夹带任意禁用类型。修法**不是放宽**而是**加判据**：新增 `addNestedViolations` 组件层递归（组件层同样查按包白名单、不查 `String` 而单查 `Object`、只对 `com.example.app.` 前缀递归）、`effectivePayload` 补数组分支、补 `everyWhitelistedPayloadIsARecord`（否则普通 class 的 `getRecordComponents()` 为空、组件审计静默失效），用例 7 → 10（后又到 12）。同一变异复跑红单 **11 → 15**，新增恰 4 条 `FORBIDDEN_TYPE`，其中 `#list` 要沿 `TaskListView → List<TaskView> → TaskView → TaskPriority` 递归两层才抓到。**顺带得到一条否定性事实**：改回枚举后 wire 逐字节不变（Jackson 按枚举名序列化），所以"取值域断言"永远抓不到它，原文设想的"两条都红"不成立。

**B｜§7.2/§7.3：`TaskFieldErrors` 的窄口径组件层豁免。** A 修完，登记 `TaskFieldErrors` 后守卫仍报 **2 条**红（`TaskApiAdvice#onFieldError`/`#onUnreadableBody`）。放宽组件层 Map 判据正是 `harness/guardrails.md:9` 禁止的做法，且会立刻让常驻报警器 `nestedSmugglingsAreCaught` 变红。落为**在册豁免**而非改判据，三重的窄各挡一种滥用：键精确到 `(TaskFieldErrors,"errors")`（豁免属形状不属端点，写 `(TaskApiAdvice, anything)` 做不到）；只在声明类型**恰为** `Map<String,String>` 时放行（登记本身不构成放行，夹具 `SmuggledMap.extra` 的 `Map<String,Object>` 即使被登记也过不了）；**只在组件层查询**，顶层 Map 判据排在白名单之前，没有任何办法用它把一个直接返回 `Map` 的 handler 洗白。配两条自证用例，其中 `aNestedWaiverThatNoLongerBitesIsRed` 拿 `SmuggledMap.extra` 当对照靶。移交对象 `add-openapi-integration`，出处只写在守卫里、不在 backlog 另开条目（开第二条出处就是造双事实源）。

**C｜§6.1：键序出处从契约改为 DDL 表列序。** 原文要求键序+键集合都出自契约管理端 schema。实测契约是 `allOf[RecommendSlotInput, {id, updated_at}]`，合并序把 `id` 排在 `enabled` **之后**，而今日 wire 的 `id` 在**首位**且被 golden 逐字符锁着——照契约序断言就是逼实现改 wire、直接撞零漂移前提。故两个出处**分家**：键集合仍取契约，键序取 `V1__homepage_aggregation.sql` 的 `recommend_slots` 列序（恰等今日 wire），正当出处是原文自己引的 `openspec/specs/homepage-data-aggregation/spec.md:68`「字段即表列（不含 `id`/`updated_at`）」；测试内 `tableColumnOrder()` 真解析 DDL、**形状不符就显式抛错**，不回退成手抄清单。口径统一为一句：**只在出处与 wire 相等的地方断序**。

**D｜§5.1/§4.1：RED 用例不许 `import` 尚不存在的类。** 原文要求"跑，红（类不存在 = 编译失败）"。实测照做会让**整个 test 源集中断**、同一次运行其余 62 例一并红，红灯范围从"一条待实现的判据"膨胀成"全仓不能编译"。改为**按类名反射加载**，红灯精确落在 `loadView` 那一步、报文自解释；也不用 `assumeTrue` 跳过（跳过的用例是绿灯的假象）。

**E｜§4.4：入参边界的判据从"该行无 diff"收窄为"入参声明逐字未变"。** 原文要"`git diff` 里 `@RequestBody JsonNode body` 一行须无改动"，但那行的**返回类型**正是本变更要改的对象，同一物理行必进 diff，判据在 §4.2 完成后必然不成立。改用 `git show HEAD:…` 与当前文件各自的**入参声明集合**排序后 `diff` 无输出来取证。三个 `@RequestBody JsonNode` 入参全程未碰（proposal Out of Scope 第 1 条）。

## 3. 守卫违规清单 16 → 0 全程（逐跳点名"消失的那几条"）

原文 9.6 写作"从 `7+5` 到 0"，实测开工红单是 **16 条 = 11 个 handler + 5 个 `@ExceptionHandler`**（ai 1 + ranking 读 2 + admin 4 + task 4 = 11；`RankingApiAdvice` 2 + `TaskApiAdvice` 3 = 5），另在册豁免 3 条（`AuthApiAdvice` 三个 handler，**照样被扫出、只是不计入未结项**）；propose 期估的"7+5"少算了 4 个 handler，以实测为准。

| 跳 | 触发 | 消失/新增的恰是 |
| --- | --- | --- |
| 起点 **16** | §2.2 建守卫，对现状判红 | 分布逐条对上 design，无溢出无缺口，不改提案 |
| **16 → 15** | §3.2 ai 域 | `AssistantController#ping`；ai 包零违规 |
| **15 → 11** | §4.2 task 视图 | 4 条 task handler（`create`/`detail`/`update` 的 `Task` + `list` 的内嵌 `TaskListView`） |
| （变异）**11 → 15 → 11** | §4.3 组件层递归 | 变异期新增恰 4 条 `TaskPriority FORBIDDEN_TYPE`，改回后消失 |
| **11 → 9** | §5.5 ranking 读接口 | `HomeController#topSpots`、`#hotPosts`（白名单同轮登记 `TopSpotItem`/`HotPostItem`/**`HotPostAuthor`**——第三件不是多余，组件层查同一份按包白名单，`author` 不落册则递归仍红） |
| **9 → 5** | §6.2 推荐位视图 | `RecommendAdminController#create/#list/#patch/#replace`，余 5 条恰为 advice |
| **5 → 2** | §7.2 三件 record 落册后 | 剩 `TaskApiAdvice#onFieldError`/`#onUnreadableBody`（`TaskFieldErrors` 的 `errors` 组件是 Map，见 §2-B） |
| **2 → 0** | §7.2 窄口径豁免 | 余 0；用例数 10 → **12**（新增两条豁免自证），非用例被删 |

**两处"必须为红"的常驻报警器**：① 在册豁免必须还咬得住东西（`aNestedWaiverThatNoLongerBitesIsRed`——`errors` 哪天换成具名视图类型就红、应删登记）；② 未登记或值类型非 `String` 的 Map 组件仍判红。白名单与 `EXEMPT` 两套"放过"刻意分开、互不复用。

## 4. 一条会骗人的实测事实：这两个错误体在改造前从未有过稳定字节序

`RankingApiAdvice`/`TaskApiAdvice` 的 404 体写的是 `Map.of(k1,v1,k2,v2)`，而 `ImmutableCollections` 的哈希表探测混入一个**每次 JVM 启动只取一次的随机盐**（机制核实到字段：外类私有静态 `SALT32L` 由 `runtimeSetup()` 每 JVM 赋一次，`MapN` 自己只有 `table`/`size`）。两条独立证据：同一份代码连续两次 `mvn test` 得到**相反**的实得序；一次性探针连开 5 个 JVM 得 4:1（OpenJDK 27.0.1.1）。

**推论（写报告、写归档措辞时不得记反）**：record 是这些体**史上第一个确定序**，所以 delta spec `specs/typed-response-surface/spec.md:5` 的"wire 逐字节不变是硬前置"在错误体上唯一可满足的读法是"钉序之后才谈得上不变"；**任何地方都不得表述为"成员序保持不变"**（ADR-0009 后果段已明令）。对照事实：三条读接口的 golden 逐字节锁之所以可能，是因为那三处当年用 `LinkedHashMap`（插入序确定）——只有两个 advice 用了 `Map.of`，这也是全仓唯一两处"键序不可锁"的出参。

## 5. 归档预检（`openspec/changes/README.md:30-37` 六条，本轮逐条实探）

① delta 合入 `openspec/specs/typed-response-surface/spec.md`：**未做**，受 `harness/guardrails.md:10` 禁止（注意 `proposal.md:49` 把这条记作 `guardrails.md:13`，是引用漂移，已登记、与归档清单第 ④ 条同轮修）。合入时须按实现真值校正两处措辞：错误体序不写"保持不变"；`AssistantApiAdvice` **只覆盖 503 一条分支**（ai 域其它 404/405/500 仍落框架默认五键体，§3.3 边界声明）。② `openspec/specs/README.md` 追加条目：**未做**，同禁——但**该文件此刻已带一个 `## 待归档登记` 分节**，列着 `user-facing-notices/` 并明写"规格仍在 delta、未合入稳态 spec、不伪装成已归档"（mtime `2026-12-16_00:41`，早于本变更 apply 首次编辑 `04:35`，属 `add-friendly-user-notices` 那轮在人批准下的动作；父仓 `git status` 里那条 `M openspec/specs/README.md` **不是本变更引入的**，别误判成越界）。归档那轮可沿用同一格式，但仍须先取得人的批准；且真归档时要顺手检查该分节是否已留有本能力占位，避免出现"同一能力同时出现在待归档与已归档两处"。③ `context/architecture.md` post-archive sync：**已提前交付**（§9.3 五处同步；页面 `grep "计划\|应该\|准备"` 只剩 `:57` 规则自身），归档时只需摘掉「待归档合入稳态 spec」标注、把规格指向改指稳态 spec。④ `proposal.md` 状态行改 `archived` + 批准方式与**落库 sha**：**未做**，"落库 sha"逻辑上要求先有提交，而提交授权未获得，故依赖 ① 之外的 git 授权；README `:39` 登记这条历史漏过四次。⑤ tasks 全勾 + `--strict`：后者**已满足**，前者只差 0.2 / 9.5b / 9.6 三处非本轮可闭环项（本轮顺手补勾了 §6.1–6.4 四条漏勾项，见下）。⑥ `git mv` 入 `archive/YYYY-MM-DD-<id>/` 且**在途为空**：**当前不可能满足**——在途实测 **7 条**（`add-error-request-id`、`add-friendly-user-notices`、`add-frontend-auth-pages`、`add-log-file-output`、`add-openapi-integration`、本变更、`add-user-authentication`），"在途为空"要求其余 6 条先全部归档；且本变更与 `add-openapi-integration`（D-1 ① 事实源归属）、`add-error-request-id`（`AuthApiAdvice` 移交，其 0.2 ② 裁决仍未获）都有在册依赖，按 `README.md:28`「按序归档」，**归档顺序须由人排**。

## 6. 已试败途 / 环境陷阱（这一节是检查点的灵魂）

- **放宽组件层 `Map` 判据来消红**：禁止（`harness/guardrails.md:9`），且会立刻拆掉 `nestedSmugglingsAreCaught` 这条常驻报警器。正解见 §2-B。
- **把 `AuthApiAdvice` 塞进白名单**：错。它属**在册豁免**（带 `handoffChangeId` 与理由、面恰一项、必须还咬得住），白名单只放"今天已合规"的类型；两套放过混用会让人读不出移交关系。
- **在测试里 `import` 尚不存在的类**、或**用 `assumeTrue` 跳过未实现类的 RED 用例**：前者炸掉整个 test 源集，后者制造绿灯假象。两条都已在 §2-D 给出替代做法。
- **`mvn clean` 不可用**：本环境只能 `rm -rf backend/target/classes backend/target/test-classes`；Maven 增量还会假报 `Nothing to compile - all classes are up to date` 掩盖改动。`surefire-reports/*.xml` **不随删目录清空**，本轮清掉过两份一次性探针遗留的过期报告（`ScratchProbeTest`），否则 XML 计数比 maven 自报的多 1。
- **未跟踪文件的 git 证据恒空**：`backend`/`frontend` 是子模块，`src/test/java/com/example/app/auth/` 整目录在 backend 内未跟踪，对它跑 `git status`/`git diff` 永远"无改动可比"。auth 相关判据必须改用 **SHA / mtime / 用例计数**；且 auth 路径过滤必须在 `git -C backend` 下跑，在父仓跑会**假绿**。
- **两份契约的 SHA 锁别记错**：`contracts/home-ranking.openapi.yaml` = `8015c966…ece37`（等 `OpenApiContractTest:23` 的 `LOCKED_SHA256`）、`contracts/auth.openapi.yaml` = `202342fd…0a9470`（等 `AuthOpenApiContractTest:26`）。前端 `notice-normalize.test.ts:191-204` **不是**第二份硬编码 SHA——它正则读后端 `LOCKED_SHA256` 当期望值再比对文件实际哈希，别记成"同值双锁"。
- **`@JsonProperty` 的包名陷阱**：它在 `com.fasterxml.jackson.annotation`，而 `tools.jackson.databind.annotation` 包内实测**没有** `JsonProperty` 类（`unzip -l` 只有 `JsonNaming`/`EnumNaming`/`JsonAppend` 等），所以 spec 设想的"错包导入还能编译"在本仓**不可复现**；真正能编译的错包陷阱是 `@JsonNaming`（`AuthDtos.java:28-33` 记载过一次静默失效），而本变更四个视图不用它。
- **同文件长中文 `old_string` 易匹配失败**：用短且唯一的锚点分次改，或按行号 `sed`。
- **一处不可修的既有缺陷（已转 backlog）**：`contracts/home-ranking.openapi.yaml:210` 的 `detail: recommend slot not found: 42` 未加引号，plain scalar 里带 `": "` 是 YAML 语法错误，**整份契约进不了任何 YAML 解析器**（snakeyaml `ScannerException, line 210`）。§5.1 因此只能按"锚点唯一 + 块尾按缩进回落"切出 `components.schemas` 块再交给 snakeyaml 真解析。它同时被两处 SHA 锁与 `add-openapi-integration/proposal.md:61` 的 Out of Scope 钉住，本变更不可修，登记为 backlog `fix-home-ranking-contract-yaml-syntax`。

## 7. 本轮新登记的 backlog 与 ADR

`tasks/backlog.md` 新建分节 `## 出参类型层与契约文字（add-typed-controller-responses 移交项）`（位于 `## 想法池` 之前）承载 **3** 条：`type-auth-api-advice-error-body`（移交 `add-error-request-id`）、`fix-home-ranking-contract-yaml-syntax`、`decide-recommend-patch-explicit-null-semantics`；另 **2** 条就地追加进既有条目（口径"出参类型层前置已交付"进 `typed-api-client`、"缓存值已由 `String` 改值对象、换 Redis 须新增编解码裁决"进 `add-rank-perf-and-multi-instance-cache`）。原文只要求 3 条，实测落 5 条，偏离已登记。`decide-recommend-patch-explicit-null-semantics` 的来源是 §6.4 实测矩阵：合并判据是 `body.has(field)`，显式 `null` 与"缺席"走不同分支，其中 `enabled: null` 被 `asBoolean()` **静默折成 `false`**（唯一不报错的一条），全仓对该文件按 `:null` 扫描命中 **0** 处——零覆盖属入参语义，不碰、也不新增断言（新增断言等于替入参语义做裁决）。

ADR：`context/decisions/0009-store-typed-views-in-ranking-cache-and-defer-auth-error-dto.md`（accepted，照 `0000-template.md` 五段，备选表 **7** 行——含被否的 G「不具名也不登记豁免」，只写选定方案等于没留下"为什么不放过"的理由）。`context/decisions/README.md` 无索引清单需同步（`0008` 同样未列）。

## 8. References

- [openspec 变更目录（四件套，含 tasks.md 文末 §1–§9.4 全部证据段）](../../openspec/changes/add-typed-controller-responses/tasks.md)
- [delta spec（6 Requirement × 15 Scenario 验收单）](../../openspec/changes/add-typed-controller-responses/specs/typed-response-surface/spec.md)
- [归档检查清单（六条）](../../openspec/changes/README.md)
- [护栏（`:9` 不得放宽判据消红、`:10` 禁直接编辑 specs）](../../harness/guardrails.md)
- [ADR-0009 缓存存值对象 + auth 错误体移交](../../context/decisions/0009-store-typed-views-in-ranking-cache-and-defer-auth-error-dto.md)
