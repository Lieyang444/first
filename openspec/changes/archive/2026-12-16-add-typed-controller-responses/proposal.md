# add-typed-controller-responses

状态：**archived（2026-12-16）**。批准方式：人对上一轮明确列出的三项授权（git 提交、design D-5 移交裁决、归档执行与顺序）给出裁决原文「批准」，无附加限定；原文已抄进本变更 `tasks.md` 的 0.2 勾选行。按该批准，delta 经 `npx openspec archive add-typed-controller-responses -y` 合入稳态 spec、措辞按实现真值校正五处，目录迁入本归档路径。

落库 sha（先子后主，均按 `AGENTS.md:49`）：backend `2aa312db34f875dbf2a0d6c9ea825b6d3585553a`（已推 `local` 与 `origin/main`，含本变更 30 个文件；`make verify` exit 0：后端 594/594、前端 26 files）；父仓实施记录 `9d60fe27a21ee53af427928d8d5715e5790f841d`（已推 `origin/main`，含 tasks 0–9.6 全勾、0.2 裁决原文、ADR-0009、architecture 与 backlog 的本变更行、会话检查点及 backend gitlink）。frontend 子模块**零提交**：本变更对前端零文件改动（20 项既有未提交改动属他人变更，未混入）。本归档提交的 sha 由提交自身生成、无法自引用，以其父提交 `9d60fe27` 为上溯锚点。

## Why

### 现状口径（实测，逐条可跳读）

后端 7 个 `@RestController`、29 条 HTTP 端点（`grep -c @\{Get,Post,Put,Patch,Delete\}Mapping` 实测 = 29：`AuthController` 11、`AuthAdminController` 4、`TaskController` 5、`RecommendAdminController` 5、`HomeController` 2、`AssistantController` 1、`HelloController` 1）。按**出参在 Java 类型层能不能说出形状**分三档：

| 档 | 端点 | 出参声明 | 判定 |
| --- | --- | --- | --- |
| 已合规（参照实现） | auth 15、`GET /api/hello` | `AuthDtos.UserPublic/TokenPair/Acknowledgement`、`HelloResponse` record | 有白名单架构守卫（`AuthResponseGuardArchitectureTest`），多一个字段就得多改一处测试 |
| 类型存在但**领域对象直出** | task 4（POST/list/detail/PATCH） | `ResponseEntity<Task>`、`TaskListView(List<Task>)` | 违 `TECH_SELECTION.md` B5「DTO 与 Entity 分离」——`Task.java:6-8` javadoc 自任「任务领域对象，**同时是对外视图**」，仓储行映射与对外视图同一个 record |
| **无类型**（本变更主体） | `HomeController` 2、`RecommendAdminController` 4（第 5 条是 204 无体）、`AssistantController` 1 = **7 条** | `ResponseEntity<String>` ×6、`ResponseEntity<Map<String,String>>` ×1 | 榜单体来自 `RankingService.RankedBody(String json, boolean cacheHit)`；推荐位体由 `RecommendAdminService.viewMap()` 手工 `LinkedHashMap` + `mapper.writeValueAsString`；ai 的两个不同形状（200 `{reply}` / 503 `{error}`）共用一个 `Map<String,String>` |

三个 `@RestControllerAdvice` 另计，**全部**返回 `ResponseEntity<Map<String,Object>>`（`AuthApiAdvice` 用 `LinkedHashMap` 定键序并条件挂 `Retry-After`、`RankingApiAdvice` 用 `Map.of`、`TaskApiAdvice` 用 `Map.of` 造 `{errors:{字段:文案}}` 与 `{error,taskId}`）。

### 三个真实代价

1. **它锁死了 C1 的落地路径，且这笔阻碍是别的变更在册登记过的。** `TECH_SELECTION.md:85-89` C1 要求「后端经 springdoc 暴露 OpenAPI 规格」，`tasks/backlog.md:16` 的 `typed-api-client` 是登记处。在途 `add-openapi-integration/design.md:33`（D-1 第②条）把否决 springdoc 的理由明写为「springdoc 难以原样复现现状 wire——ranking/task 出参是 `ResponseEntity<String>`/`JsonNode` 预序列化（**推不出结构**）」，其 `proposal.md:55` 的 Out of Scope 又把这条列为翻转障碍。也就是说：只要这 7 条端点的类型还是 `String`，生成的 schema 就只能写 `type: string`，C1/C2 的整条链路在**首页两条最常被消费的读接口**上必然退化。本变更消掉的正是这一条障碍，而不是与它竞争。
2. **wire 契约没有一处由类型系统承载，全部靠字符串键与人工纪律。** `spot_id`/`post_id` 按契约是**字符串**：`HomeRankingHttpTest:140`/`:303` 断 `isTextual()`，前端 `content/top-spots.ts:22` 是 `z.string().min(1)`。今天这件事由 `RankingService.java:57`/`:79` 的 `String.valueOf(row.spotId())` 保证，字段名由 10 处 `item.put("spot_id", …)` 的**字符串字面量**保证，键序由 `LinkedHashMap` 的插入序保证。把 `String.valueOf` 漏掉一次，编译成本是零、单测大概率照样绿；而下游 `normalizeTopSpots`（`content/top-spots.ts:62-88`）的口径是「脏项只丢不炸」，`safeParse` 会对**每一条**判失败并计数丢弃——表现是首页 Top 10 区块**整块凭空消失**，且前端只打一条 `console.warn`。这与 `tasks/backlog.md:40`（`UNAUTHORIZED` 越枚且全绿）、`add-user-authentication` tasks §8.3 那族「全绿但契约已破」的失效方向同构。
3. **B5 是本仓自己立的规范，且 auth 域已经证明了正确形态。** `TECH_SELECTION.md:71-75` B5 把「Controller/Service/Repository 分层、**DTO 与 Entity 分离**」列为强制规约；auth 域按 `AuthDtos`（一个 final class 装齐全部出参 record）+ §8.1 三层守卫落地，其类注 `:11-13` 写明「多一个字段就等于放开一个字段——新增字段必须同时改契约、改白名单测试」。task/ranking/ai 三个域没有这套东西，其中 task 是**明确的反向**（领域对象即视图）。

### 为什么现在做

`add-openapi-integration` 把 springdoc 翻转的触发条件写成「契约层稳定后」，但它的 D-1 ② 与 Out of Scope 都只登记了障碍、没有交付消除障碍的工作；`backlog.md:16` 的 `typed-api-client` 也不含"把出参改成可推出结构的类型"这一前置。这笔债不放，codegen 落地时 ranking 两条端点仍要手写 schema 兜底——而手写兜底恰是 F4 禁止的形态。同时本变更把 auth 已验证有效的**架构守卫**扩到全仓，使「统一出参写法」从评审偏好变成机器判据。

## What Changes

范围一句话：**7 条无类型端点 + 4 条领域对象直出端点改成具名视图类型，并把出参写法变成全仓机器守卫；wire 逐字节不变、零新增依赖、零对外 HTTP 面。**

1. **ranking 两条读接口 DTO 化 + 缓存承载值对象**。新增 `ranking/RankingViews`（`TopSpotItem`、`HotPostItem`、`HotPostAuthor` 三 record，逐个挂 `@JsonNaming(SnakeCaseStrategy)`，组件声明序 = 现 `LinkedHashMap` 插入序）。`RankingService.RankedBody(String json, boolean cacheHit)` 改为 `RankedBody<T>(List<T> items, boolean cacheHit)`；`RankingCache` 端口从 `Optional<String>/put(String,String)` 改为定型的 `Optional<List<T>> get(String key, Class<T> type)` / `put(String key, List<?> value)`（详见 design D-2 对 `RankingService.java:19-21` 三条在册理由的逐条裁决）；`TtlRankingCache.Entry.value` 由 `String` 改为 `Object`。序列化点从 service 内部（`RankingService.java:66`、`:93`）收敛为**唯一一处**——Spring 的 Jackson 消息转换器。`HomeController` 返回 `ResponseEntity<List<RankingViews.TopSpotItem>>` 与 `…<HotPostItem>>`，`X-Cache` 与 `Content-Type` 挂法不变。
2. **推荐位管理 4 条写读端点 DTO 化**。新增 `RankingViews.RecommendSlotView`（十字段，键序 = 现 `RecommendAdminService.viewMap()` 顺序 `id/page/slot_key/item_type/item_id/position/start_at/end_at/enabled/updated_at`），替换 `view()`（`:150`）与 `list()`（`:43-48`）的手工 map；控制器出参改为视图与 `List<RecommendSlotView>`。`item_id` 在视图里保持与今日一致的 JSON 数字、`start_at/end_at/updated_at` 沿用 ISO 字符串口径（由 `Instant` + `@JsonFormat` 还是 `String` 承载，按 design D-3 以 golden 测试实测裁决，不凭推断）。
3. **ai 探活端点 DTO 化**。`AssistantReply(String reply)` 承载 200；503 的单键 `{error:"助手未启用"}` 由 `AssistantDisabled(String error)` 承载，经新增的 `ai/AssistantApiAdvice`（`basePackages` 限 `com.example.app.ai`）发出，控制器返回类型因此是**恰好的** `AssistantReply` 而不是 `ResponseEntity<?>`（两条路取舍见 design D-4）。ai 规格「两种状态与 404 SHALL 可区分」保持。
4. **task 域满足 B5**。新增 `task/TaskViews`（`TaskView` 七字段 + `TaskListView(List<TaskView>)`；`priority` 以 `String` 承载、由 `TaskPriority.name()` 显式映射，理由照 `AuthDtos.java:35-37`「不把契约押在 @JsonValue 有没有加」），`TaskController` 四个出参改用视图；`Task` 退回纯领域对象（其 javadoc 第 6-8 行的「同时是对外视图」口径随之作废，仓储与 service 的用法不变）。
5. **两个 advice 的出参具名化**。`RankingApiAdvice` → `RankingError(String error, String detail)`；`TaskApiAdvice` → `TaskFieldErrors(Map<String,String> errors)`（`errors` 的键是字段名、天然开放，故保持 Map）与 `TaskGone(String error, String taskId)`（64 码点截断逻辑不变）。副作用是**加固**：`Map.of` 的迭代序本无定义，record 声明序确定，两体键序由"随 Jackson 高兴"变成恒定。`AuthApiAdvice` **不动**——理由与移交见 Impact 与 design D-5。
6. **全仓统一出参守卫 `ResponseSurfaceArchitectureTest`**（照 `AuthResponseGuardArchitectureTest` 的"结构层"同型件）：扫 `com.example.app` 下全部 `@RestController` 与三个 advice 的每个 handler，按包白名单断言**载荷类型 ∈ 清单**，`Map`/`String`/`Object`/领域 record 作载荷即违规；并照抄该文件的两条反恒真纪律——fixture 必须住**兄弟包**（`AuthResponseGuardArchitectureTest:76-78` 记录了"住子包会被当生产 controller 扫进去、主用例当场红"的实测坑），且判定断言比对 `Class` + `Reason` 枚举而非违规文本子串（同文件 `:36-41` 记录了子串断言被突变测试证明假绿的事故）。
7. **字节等价锁先行（本变更的验收线）**：在改造**前**的代码上，用 `HomeRankingHttpTest` 同一套 `JdbcTemplate` 直灌 H2 的夹具机制，新增 characterization 测试固定两榜与推荐位视图的**逐字节响应体**与恰键集，观察其在旧码上绿，再改造并要求保持绿。三道既有锁（`OpenApiContractTest` 契约①、`AuthOpenApiContractTest` 契约②、`notice-normalize.test.ts:191-205` 从 Java 源码正则抠常量的跨语言锁③）必须**一条都不动**就全绿——其中锁③要求那两处 `LOCKED_SHA256` 常量的**字面形式**不得重构，本变更不触碰这两个文件。
8. **文档与登记**：`context/architecture.md` 同步出参形态与守卫；`tasks/backlog.md` 三条——`AuthApiAdvice` 的 `Error` 记录件移交（归 `add-error-request-id` 顺手交付或后续小变更）、`typed-api-client`/`add-openapi-integration` D-1 ② 的前置消解注记、ranking 缓存值对象化后 `add-rank-perf-and-multi-instance-cache` 换 Redis 时新增的序列化边界注记。

## Impact

- **新增（子模块 `backend/`，主源）**：`ranking/RankingViews.java`、`ai/AssistantReply.java`、`ai/AssistantDisabled.java`、`ai/AssistantApiAdvice.java`、`ai/AssistantDisabledException.java`、`task/TaskViews.java`；错误体记录件与守卫随 §5/§6 落位（`ranking/RankingError.java`、`task/TaskFieldErrors.java`、`task/TaskGone.java`、`src/test/java/com/example/app/guardfixture2/`）。
- **改动（子模块 `backend/`，主源）**：`ranking/HomeController.java`、`ranking/RecommendAdminController.java`、`ranking/RankingService.java`、`ranking/RecommendAdminService.java`、`ranking/RankingCache.java`、`ranking/TtlRankingCache.java`、`ranking/RankingApiAdvice.java`、`ai/AssistantController.java`、`task/TaskController.java`、`task/TaskApiAdvice.java`、`task/Task.java`（仅 javadoc 口径）。**`auth/` 全部零改动**（含 `AuthApiAdvice`、`AuthDtos`）。
- **新增（子模块 `backend/`，测试）**：`ranking/RankingWireGoldenTest`（字节等价锁）、`ranking/RankingViewKeySetTest`、`task/TaskViewKeySetTest`、`ai/AssistantPingKeySetTest`、`guard/ResponseSurfaceArchitectureTest` 与 `guardfixture/` 夹具。
- **改动（子模块 `backend/`，测试）**：**须如实登记的连带面**——`RankingCache` 端口签名变化会让 `CacheAndAlertTest.CacheFaultHttpTest`（`:79-80` 两条 Mockito 打桩 `cache.get(anyString())` / `put(anyString(), anyString())`）与 `AggregationServiceTest.FakeCache`（`:69`）在**参数匹配器/形参层**必须跟随，共三处。三处**断言、期望值与 `verify` 次数一律不改**（`harness/guardrails.md:9` 禁止改断言使其通过）；`HomeRankingHttpTest`、`RecommendAdminHttpTest` 与 `CacheAndAlertTest.CacheHitNoDbTest` 一行不改。若任何断言在此处必然变红，按 `harness/guardrails.md:19` 停止并汇报，不就地放宽。
- **前端（子模块 `frontend/`）**：**预期零改动**。`app/api/home/top-spots/route.ts:23-29` 是 `res.text()` 纯透传，wire 字节等价即零影响；`content/top-spots.ts` 的 zod 镜像与 `top-spots-contract.test.ts` 必须**原样全绿**，它们变红就是本变更破坏了 wire 的证据，不是要改的对象。**注意**：`title_en` 是契约声明、后端**尚未交付**的字段（`content/top-spots.ts:24-27` 注明"后端未交付即整体缺席"），本变更 MUST NOT 顺手补它——补了就是把 `homepage-top-spots` 规格 `:39` 那条可空性判据变成另一回事。
- **契约与规格**：`contracts/*.openapi.yaml` **零字节改动**（两份既有 sha 必须实测不变），不新增契约文件；不改 `openspec/specs/`（`harness/guardrails.md:13`），新行为约束由本变更的 delta 能力 `typed-response-surface` 承载。
- **依赖**：**零新增**。Jackson 3（`tools.jackson`）与 Spring 的 Jackson 自动装配已就位；springdoc 不在本变更（见 Out of Scope），`pom.xml` 与 `package.json` 均不改 → 不触发 `guardrails.md:14` 的依赖裁决。
- **性能**：HIT 路径新增一次内存内序列化（≤20 条小 record），换来的是缓存值类型化与出参可推结构；「HIT 零 DB」既有锁不受影响（被省掉的 DB 往返才是主要成本）。判据沿用 `add-homepage-data-aggregation` design D-10 的先例——**以结构性断言替代数值判据**：`CacheHitNoDbTest` 的"仓储端口合计恰好一次"保持绿，`make test` 墙钟与基线对比（退化超 60s 回来重裁决）。本变更 MUST NOT 声称任何 P99 数字，数值基线仍归 backlog `add-rank-perf-and-multi-instance-cache`。
- **安全**：不新增对外 HTTP 面（无 `/v3/api-docs`、无 Swagger UI）；不放宽任何鉴权；守卫是**收紧**（出参类型清单只增不减）。auth 的凭据不出域三层守卫继续生效。
- **git 边界**：产品代码分布在两个 submodule，按 `AGENTS.md:49` **先子后主**；本轮授权边界此前为「不动 git」，**提交须人另行授权**，未获授权时代码留在工作树里不提交。
- **与其他在途变更的时序与冲突（按 `openspec/changes/README.md:27-28` 声明，apply 一次只推进一个）**：
  - `add-openapi-integration`（0/41，待批准）：**无硬依赖**，本变更可独立实施。若它先行，其 `contract.lock` 与覆盖面守卫会把"契约零漂移"变成自动证据，本变更 tasks §7 的人工 `sha256sum` 比对可省；若本变更先行，须自行贴两个 sha 前后一致的证据。同文件冲突点：`tasks/backlog.md`、`context/architecture.md`（两边都要写，串行改）。它与 `AuthApiAdvice` 无关，与本变更的**代码零同文件冲突**。
  - `add-error-request-id`（2/16）：其 `design.md:27` 明文「不改：`TaskApiAdvice`、`RankingApiAdvice`、其测试」，与本变更 §5 **正好互补**（我把这两个 advice 具名化，它只改 `AuthApiAdvice`）；**代价是移交**：auth 的 `Error` 记录件由**它**在加 `request_id` 时顺手引入最省冲突（它本来就要动那三个出口并同步契约），本变更因此在 `AuthApiAdvice` 上留一处已知不对称并在 backlog 登记。本变更后其 design 里指向 `RankingApiAdvice`/`TaskApiAdvice` 的行号会漂移，属文档级瑕疵。
  - `add-user-authentication`（34/40）：无代码交集（本变更不碰 `auth/`）。其 tasks `:29-30` 登记的 `rankingClock` bean 冲突与 `AdminAuthFilter` 归属（物理在 ranking 包、由 `RankingConfig.java:70-77` 注册覆盖 `/api/admin/*`）本变更一行不动。
  - `add-friendly-user-notices`（37/38）与 backlog `notice-advice-gap-non-auth-domains`：本变更新增的 `AssistantApiAdvice` **只为已被本变更改型的 503 分支服务**，不承接"消除 advice 之外 Spring 默认体"那条 backlog 判据（各域 404/405、ai 模型故障 500 仍落框架默认体）——那条 backlog 的覆盖面不在本变更，勿据本变更勾选它。
  - `add-frontend-auth-pages`（0/27，门禁 P-2 是否临时豁免 F4）：无交集，本变更不改前端也不代为裁决 P-2。

## Out of Scope

- **请求体入参的强类型化**（`RecommendAdminController` 的 `@RequestBody JsonNode` ×3、`TaskController` PATCH 的 `JsonNode`、`CreateTaskRequest.tags` 的 `JsonNode`）。三处都是**刻意**的：`RecommendAdminController.java:19-21` 与 `TaskController.java:50` 的 javadoc 各自写明"用 JsonNode 承载才能区分『字段缺席』与『显式 null』"（PATCH 语义），`CreateTaskRequest.java:6-8` 写明 tags 用 JsonNode 才能把"tags 不是数组"报成字段级 400 而非框架反序列化错误。换成 record 会连带改变错误码与状态（现 422/400 手写口径，换 DTO 后未知字段与类型不符会落 `HttpMessageNotReadableException`），那是行为变更，须先改规格与契约。用户诉求是**返回值**强类型化，本变更严格按此边界执行。
- **springdoc-openapi 接线与 schema 生成本体**。本变更只交付它的**前置**（出参可推结构）；接线仍归 `typed-api-client`，且要正面回答 `add-openapi-integration` D-1 ① 的"事实源归属"问题（生成物 vs 手写契约 + 两道 SHA-256 锁），那不是本变更能顺手裁决的。
- **归一 5 种异构错误响应形状**（`{error,detail}` / `{errors:{…}}` / `{error,taskId}` / 单键 `{error}` / 框架默认体）。ADR-0008 已把它登记为既有事实，属行为变更；本变更**逐形状如实具名化**，不合并、不改键名、不改状态码。
- **`AuthApiAdvice` 的记录件化**（在册占用见 design D-5）与 `contracts/` 任何字节改动。
- **缓存换 Redis / 多实例语义**（backlog `add-rank-perf-and-multi-instance-cache`）、**P99 压测基线**、**`title_en` 后端交付**、**`spring-boot-starter-validation`**（ADR-0003 已裁决手写）。
- **CI 流水线**（backlog `add-ci-pipeline`）：守卫是本仓 JUnit 测试，`make verify` 已覆盖，流水线本体不在本变更。
