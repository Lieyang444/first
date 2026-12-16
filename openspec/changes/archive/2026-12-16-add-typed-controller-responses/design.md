# add-typed-controller-responses 设计

状态：propose。本文件只记录决策与备选，不含实现。行号引用以 propose 期实测为准，实施时若已漂移须先复核再引用。

## 1. 决策

**D-1 验收线是「wire 逐字节不变」，不是「测试全绿」。**

本变更是**类型层重构**：把已经存在于运行时的事实挪进 Java 类型系统，不新说任何一句话。判据分三层，缺一不可：① 既有 `HomeRankingHttpTest` 全绿（含 `:220`/`:222` 冷启动体逐字节 `isEqualTo("[]")`、`:239` HIT 体逐字节等于 MISS 体、`:140`/`:303` `spot_id`/`post_id` 必 `isTextual()`、`:308-312` `author` 必存在且含 `nickname` 键、`tags` 为数组、`last_reply_at` 含 `T`）；② 两份既有契约的 SHA-256 实测不变（`sha256sum contracts/home-ranking.openapi.yaml` 现值 `8015c966…ece37`，与 `OpenApiContractTest.java:23` 常量一致；`contracts/auth.openapi.yaml` `202342fd…a9470`，与 `AuthOpenApiContractTest.java:25-26` 一致）；③ 前端 `top-spots-contract.test.ts` 与 `content/top-spots.ts` 的 zod 镜像原样全绿。

三层之外**再加一道本变更新的 characterization 锁**（tasks §1）：改造**前**在旧码上，用 `CacheAndAlertTest.CacheHitNoDbTest` 同型的 `@MockitoBean RankingQueryRepository` 夹具（其 `SpotRow(88, "契约示例", "https://cdn/88.jpg", 12345)` 是完全确定的输入）固定两榜与推荐位视图的**逐字节响应体 + 恰键集 + Content-Type**，观察它在旧码上绿、改一个键序就红（自证），然后要求改造后仍绿。

*为什么不满足于「现有测试全绿」*：实测 ranking 榜单体在全仓**没有任何字面量锁**——只有 `[]` 与"HIT==MISS"两条，键序、null 输出、字段拼写全都不在断言里。而 `content/top-spots.ts:62-88` 的 `normalizeTopSpots` 是"脏项只丢不炸"，wire 一旦变化（典型是 `spot_id` 变数字）表现是**整榜静默清空**。没有 golden 锁的重构，等于把这条最坏失效方向留给自己人肉检查。

*characterization 测试"上来就绿"是否违反 TDD 纪律*（`AGENTS.md` 规则 3 要求先观察红灯）：不违反，但须显式承认它是**保留锁**而非行为规格。本仓有同族先例——`OpenApiContractTest` 的 `LOCKED_SHA256` 就是绿态基线锁。它的"牙齿"另有证明方式：tasks §1 要求注入一次键序扰动使其判红并贴出证据，证伪"恒绿"。

**D-2 ranking 缓存改存值对象（不改存"预序列化体 + HIT 反解"）。**

正面回应 `RankingService.java:16-21` 的三条在册理由，逐条裁决：

- 理由①「字段名是 snake_case 契约」——**不再成立**。`@JsonProperty` 逐字段标注把同一件事从 `LinkedHashMap.put` 的字符串字面量搬进类型声明，且可被 grep 与契约逐项比对。
- 理由②「`spot_id`/`post_id` 按契约为字符串」——**由"手工 `String.valueOf`"升级为类型承载**：DTO 组件声明成 `String`，忘记转换是编译错误。这是本变更的主要收益之一，不是障碍。
- 理由③「hot-posts 半数字段是 D-7 占位列的回退常量，没有可直接序列化的自然形状」——**部分成立，按新形状裁决**：`post_type:"discussion"` / `tags:[]` / `author:{nickname:null}` / `last_reply_at` 回退确实是占位实现，但"占位"说的是**取值来源**，不是"没有形状"。形状由契约与 `homepage-top-spots` 规格 `:39` 已经钉死了，DTO 只是把它写出来。占位的语义改用注释承载（`// D-7 占位列回退，归后续内容/帖子域`），不再靠"只好用 Map"来表达。

备选（否）：

- **缓存继续存 String，服务层返回 `RankedBody(String json, boolean cacheHit)` 不变，控制器保留 `ResponseEntity<String>` + 守卫给它开豁免清单**。否因：这两条恰是 `add-openapi-integration/design.md:33`（D-1 ②）在册登记的"springdoc 推不出结构"的障碍本体，也是首页被消费最多的两条端点；给它们开永久豁免等于把本变更的目标掏空。
- **缓存存 String，HIT 时反序列化成 DTO 再交给 Spring 序列化**。否因有两条，第二条是决定性的：① HIT 从"零加工"变成"parse + 再写一遍"，比直接缓存对象更贵；② **跨版本兼容面**——TTL 300s 意味着滚动发布时旧进程写下的字符串会被新 DTO 读，字段一旦对不上，Jackson 会**静默丢字段**（最危险的静默降级，且 300s 后自愈，几乎查不到）。对象缓存是进程内的，重启即清空，天然不存在这个面。
- **缓存同时存对象与预序列化串**。否因：双份真相，`invalidateAll` 的失效语义要各做一遍，且仍不能把类型给到控制器。

端口形状（唯一未定型件，取"集中一次受检转型"）：

```java
public interface RankingCache {
    <T> Optional<List<T>> get(String key, Class<T> type);
    void put(String key, List<?> items);
    void invalidateAll();
}
```

unchecked 收在 `TtlRankingCache` 内部一处，读侧对首元素做一次 `type.isInstance` 校验，不符即按既有 D-4/D-5 语义当"缓存不可用"处理（抛错→`cache_error` 打点→穿透直查），不新增第三种行为。

**必须如实登记的测试侧连带改动**（不是"改断言使其通过"，但确实是编辑测试文件，须在实施记录里逐条给出前后 diff）：`CacheAndAlertTest.CacheFaultHttpTest`（`:79-80`）的两条 Mockito 打桩 `cache.get(anyString())` / `put(anyString(), anyString())` 须随签名改为 `cache.get(anyString(), any())` / `put(anyString(), any())`；`AggregationServiceTest.FakeCache`（`:69`）跟签名改方法形参。三处**断言、期望值、验证次数一律不改**（`harness/guardrails.md:9`）。`CacheHitNoDbTest`（`CacheAndAlertTest.java:112`，`@Nested`）只 `cache.invalidateAll()`，签名不变。

**D-3 时间字段在 DTO 里取 `String`，不用 `Instant`。**

今天 `RankingService.java:91` 与 `RecommendAdminService.java:160-162` 用 `.toString()` 手工产出 ISO 串（`updated_at` 还含 `== null ? null : …`）。若 DTO 改用 `Instant` 交给 Jackson，字节等价就押在"Jackson 3 的 `Instant` 序列化器输出与 `Instant.toString()` 完全一致"这条本仓**未验证过**的第三方行为上（含 `Z` 与 `+00:00`、零小数位是否省略等分歧面）。取 `String` 则等价性由"同一行代码、同一个表达式"直接保证，无需任何推断。

代价如实登记：springdoc 日后接线时这些字段推出来是 `type: string` 而非 `format: date-time`。不违 C1——契约才是唯一出处（`add-openapi-integration` D-1 已裁决），需要 `format` 由那个变更用 `@Schema` 裁决，本变更不越界。

**D-4 ai 探活的两个形状用「成功 DTO + 一个 ai 域 advice」，不用 `ResponseEntity<?>`。**

一个方法要说出 200 `{reply}` 与 503 `{error}` 两种体，Java 没有 union。三条路：

- 返回 `ResponseEntity<AssistantPing>`（sealed interface  permitting 两 record）：类型安全，但 springdoc 对 sealed 接口推 oneOf 的能力本仓未验证，且引入一个"只为返回而存在的类型"。
- 返回 `Object` / `Map`：直接违背本变更目标，排除。
- **取此**：控制器 `ping()` 返回 `AssistantReply`，未启用时抛 `AssistantDisabledException`，由新增的 `ai/AssistantApiAdvice`（`basePackages = com.example.app.ai`）映射为 503 + `AssistantDisabled("助手未启用")`。返回类型恰是成功形状，守卫无需豁免；503/200/404 三态可区分的 `ai-assistant` 规格判据（`openspec/specs/ai-assistant/spec.md:18-20`）不变。

须声明：新增这个 advice **不是**在交付 backlog `notice-advice-gap-non-auth-domains`（那条的目标是消除 advice 覆盖之外的 Spring 默认体：各域 404/405、ai 模型故障 500 等）。本变更只为"自己要改型的这一个分支"补映射，其余覆盖缺口原样留在那条 backlog，MUST NOT 顺手勾掉。

**D-5 `AuthApiAdvice` 排除在外，并把它的记录件化移交 `add-error-request-id`。**

`add-error-request-id/design.md:24-27` 的计划表明文要改「`AuthApiAdvice`（`:38-50` 等三个出口）构造响应体时加 `request_id` 键并加 `X-Request-Id` 头」，同时同步契约与锁。若本变更先把 `Map` 换成 `AuthError(error, detail)` 记录件，两个变更会对同一文件、同一批键各写一遍，且它的 T1（等 `add-user-authentication` 归档后出 MODIFIED delta）会把本变更一起卡在那道门禁上——为一个记录件付串行代价不值。裁决：**它本来就要动那三个出口，由它顺手引入记录件最省冲突**；本变更因此**不动 `auth/` 任何文件**（`AuthDtos`、`AuthApiAdvice`、两个 auth 契约测试、`AuthResponseGuard*Test` 全部零改动）。

已知残留（不假装解决）：advice 出参具名化只覆盖 ranking/task 两个，auth 一个是空白。写进 `tasks/backlog.md` 与 delta spec 的 Scenario，使"全仓 advice 出参具名"这条判据在移交完成前**明确处于部分达成**，而非用一句"已完成"盖过。

**apply 轮落地情况（2026-12-16）**：本条要求的两半在 propose 期只落地了一半——delta spec 末条 Requirement 与其 Scenario 已写明"部分达成 + 移交对象须登记"，但同规格首条 Requirement 却写作"三个 advice 的每个 `@ExceptionHandler` 同样受该约束"、其 Scenario 写作"断言……三个 advice 的 `@ExceptionHandler` 违规集合为空"，与本裁决方向相反。若照字面实现，守卫上线当天要么误报 `AuthApiAdvice`、要么被迫放宽判据，且会把 auth 拖回本变更范围而使本裁决失效。已在 apply 轮把这两处改为**在册豁免**口径：豁免须点名 advice 类、写明移交对象变更 id 与理由，且被豁免的 handler 仍须被扫到再按清单放行，豁免集合本身另断言恰为一个类，使豁免面不可静默扩大。三处文本（本条、首条 Requirement、其 Scenario）现同向。

**D-6 统一守卫 `ResponseSurfaceArchitectureTest` 的判定口径。**

结构照 `AuthResponseGuardArchitectureTest`（该文件的三条实测教训全部继承，不重踩）：

- 扫描按注解、按需反射，不需要请求发生；**载荷类型**由 `effectivePayload` 式解包得出——剥 `ResponseEntity`、剥 `List`/`Collection`，**不剥 `Map`**（auth 的突变测试证明"剥 Map"会让 `Map<String,Object>` 伪装成 `String` 而假绿）。
- 判定返回结构化的 `(Class payload, Reason reason)`，断言比对 `Class` 与 `Reason` 枚举，**不用违规文本子串**（同一突变测试的证据：fixture 方法名 `leakMap` 含 `Map`，子串断言等于没断言）。
- 反恒真两条必留：扫描能真找到 `@RestController`（断言扫到 ≥7 个生产 controller）、已知坏形状必判红。fixture 住 `com.example.app.guardfixture`（`AuthResponseGuardArchitectureTest:76-78` 实测：住子包会被递归扫进生产包、主用例当场红）。
- 生产扫描的 base 是 `com.example.app`（根），因此**唯一可靠的排除手段是按包排除 fixture 根**，为此须同时断言"fixture 根下每个类的 simple name 都以 `Fixture` 结尾且不含业务包"，把逃逸面收成一条可评审的清单；这个残留缺口写进测试注释与本文件，不隐瞒。
- 白名单按包给：`ranking → {RankingViews.*, RankingError, …}`、`task → {TaskViews.*, TaskFieldErrors, TaskGone}`、`ai → {AssistantReply, AssistantDisabled}`、根包 → `{HelloResponse}`、`auth → AuthDtos 三件（沿用既有守卫，本变更不重复守也不改）`；`Void`（204 无体）全局放行。清单只增不减，新增即须同步契约与本测试两处。
- advice 用同一套判定另开一条扫描（`@RestControllerAdvice`），因为 `TaskApiAdvice`/`RankingApiAdvice` 也在本变更改型范围内。

`TaskFieldErrors(Map<String,String> errors)` 能通过守卫是因为**它本身是白名单里的具名 record**，其内部的 `Map` 不违规——`errors` 的键是字段名、集合开放是契约事实（`task.openapi.yaml` 侧描述见 `add-openapi-integration` §2），不是类型偷懒。

**D-7 ranking DTO 的 wire 拼写用逐字段 `@JsonProperty`，不用 `@JsonNaming`。**

`AuthDtos` 用"逐个 record 挂 `@JsonNaming(SnakeCaseStrategy)`"是对的（它的组件全是纯字母 camelCase）。ranking 有一个它没有的字段：`views_7d`。`views7d` 经 SnakeCaseStrategy 是否得到 `views_7d` 取决于第三方对数字边界的处理，本仓**无一手验证**，而这类"注解看着生效、键集其实错了"的静默失效在本仓已经发生**两次**（`AuthDtos.java:22-33` 记录：注解挂外壳类无效；Jackson 3 的注解包名是 `tools.jackson` 而非 `com.fasterxml`，导错包编译过、启动过、转换一声不响不生效）。所以 ranking 走**显式逐字段 `@JsonProperty`**：拼写与契约 1:1 可 grep 比对，不押在任何命名策略推导上。

实施期两条硬前置（写进 tasks，顺序不可颠倒）：① 先写**恰键集** RED 测试（对每个新 DTO 断言线上键集合与契约 properties 完全相等，无多余无缺失），它是这一族静默失效的唯一报警器；② 再写 DTO。**注意 `@JsonProperty` 住在 `com.fasterxml.jackson.annotation`，而 `@JsonNaming` 住在 `tools.jackson.databind.annotation`**——本仓这套 Jackson 3 的两半包名不一致，`AuthDtos.java:29-33` 已为此写过一整段，本变更须在 DTO 类注里原样转述这条陷阱。

`task` 域 DTO 保持 camelCase（无注解），与今日 `Task` 的 camelCase wire 一致。

**D-8 `Task` 退回纯领域对象的边界。**

`TaskViews.TaskView` 七个组件、`priority` 取 `String` 并由 `TaskPriority.name()` 显式映射（理由照 `AuthDtos.java:35-37`：不把契约押在"有没有加 `@JsonValue`"；实测全仓 `@JsonValue`/`@JsonInclude`/`@JsonProperty` 零命中，`TaskPriority` 今天就是按枚举名序列化）。映射点唯一：`TaskViews.from(Task)`。仓储与 service 继续用 `Task`，本变更**不动** `TaskRules`、不改任何校验、不改 `TaskController` 的 PATCH 入参。`Task.java:6-8` 的 javadoc「同时是对外视图」随之改写为"仅领域对象，对外视图见 `TaskViews`"（纯注释，无行为）。

**D-9 零依赖、零运行时足迹、零对外面。**

不改 `pom.xml`、不改 `package.json`（不触发 `guardrails.md:14` 的依赖裁决）；不引 springdoc、不加 filter/interceptor、不暴露任何新端点。新增的唯一运行时常驻是一个 advice 类（`AssistantApiAdvice`），其开销仅在 ai 未启用分支被触发时才有意义。

**D-10 排期：一次 apply 一个，本变更不与两个 openapi 相关变更并行落码。**

`openspec/changes/README.md:27-28` 定死 apply 一次只推进一个。本变更与 `add-openapi-integration` 的代码零同文件冲突（它只动测试与 `contracts/`，本变更只动 `src/main` 的 10 个文件），文档层与 `tasks/backlog.md`、`context/architecture.md` 同文件（串行改，后落地者负责把前者的措辞读进去）。与 `add-error-request-id` 的关系是**互补 + 移交**（D-5），实施顺序两种都成立，但本变更后落地它时其 design 表格里的 `RankingApiAdvice` 行号已漂移，须由它复核行号。

## 2. 未决与须请示

- **若 golden 字节锁在改造后无法转绿**（例如 Jackson 对 record 的键序或 null 输出与手工组装有未知差异）：MUST 停下向人汇报具体差异，MUST NOT 放宽 golden 断言、MUST NOT 改契约、MUST NOT 退回到"给 ranking 开守卫豁免"来让它看起来过了。这是本变更唯一预见的高风险点，处置方式只能是"报告 + 重新裁决"。
- **`item_id` 的 JSON 类型**：今天是 `long` 直出数字（`RecommendAdminService.java:157`）。视图保持数字即字节等价；但 `add-frontend-auth-pages` 侧有 backlog `frontend-auth-dto-id-as-string` 的"前端 id 用 string"倾向（那是前端 DTO 口径，不是后端 wire）。本变更**保持数字不变**，任何"后端 id 转字符串"都属 wire 变更、须先改契约。
