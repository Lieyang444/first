# 0009 - 榜单缓存改存值对象，auth 域错误体记录件移交下游

- 状态：accepted
- 日期：2026-12-16
- 关联：openspec/changes/add-typed-controller-responses/（design D-2、D-5）；移交对象 openspec/changes/add-error-request-id/；前置 ADR-0007（MySQL/Flyway/JdbcTemplate 栈）

## 背景

`add-typed-controller-responses` 要把全仓 HTTP 出参从弱类型（`ResponseEntity<String>` 预序列化体、`Map` 错误体、直接返回领域实体）收口为具名 record 视图，并立一道全仓架构守卫。落到实现上有两处真分叉，且**两处最省事的写法恰好是本次否决的写法**——这类决策会被后来人重开，故把否决理由留在手边（design.md 会随归档进 archive）。

分叉一：缓存里放什么。`RankingService.java:16-21` 有**三条在册理由**解释"为什么榜单出参手工拼 `LinkedHashMap` 再 `writeValueAsString`、缓存直接存预序列化串"，那是 `add-homepage-data-aggregation` 当时的显式取舍。出参改成 record 后，缓存要么继续存 JSON 串（HIT 时得反解回对象才能交给 Spring），要么改存对象。约束条件：TTL 300 秒；`RankingCache` 是进程内实现（多实例语义在 backlog）；零新增依赖与零配置（design D-9）；两份契约字节 MUST 零漂移（后端 `LOCKED_SHA256` 加前端跨语言复核）；`make verify` 墙钟预算。

分叉二：三个 `@RestControllerAdvice` 的 `@ExceptionHandler` 出参也是 `Map`，要不要顺手一起具名化。`add-error-request-id/design.md` 的改动计划表（`:23` 那一行）明文写着要改 `AuthApiAdvice`（其源码 `:38-50` 等三个出口）加 `request_id` 键与 `X-Request-Id` 头，并同步契约与锁；同表 `:27` 又写明它**不改** `TaskApiAdvice`、`RankingApiAdvice`。

## 决策

榜单缓存改存**值对象**，端口形状收敛为"集中一次受检转型"：

```java
public interface RankingCache {
    <T> Optional<List<T>> get(String key, Class<T> type);
    void put(String key, List<?> items);
    void invalidateAll();
}
```

unchecked 收在 `TtlRankingCache` 内部一处；读侧对首元素做一次 `type.isInstance` 受检校验，失配即按既有语义当"缓存不可用"处理（抛错 → `cache_error` 打点 → 穿透直查），不新增第三种行为。

`AuthApiAdvice` **不动**，其错误体记录件化移交 `add-error-request-id`，本变更因此零改动 `auth/` 下任何文件。该留白的口径钉为**部分达成**并双重固定：守卫 `ResponseSurfaceArchitectureTest` 的 `EXEMPT` 在册豁免（键为全限定类名、值含 `handoffChangeId`；另有断言钉"豁免面恰为一个类"与"豁免不再咬住任何东西即判红"），加 `tasks/backlog.md` 的 `type-auth-api-advice-error-body`。

## 备选方案

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| A（选定）缓存存值对象，`get` 带 `Class<T>` 受检读 | 类型直达控制器，springdoc 可静态推出 schema；进程内缓存重启即空，天然无跨版本兼容面 | 泛型擦除下需一次受检转型；端口不再是"什么都能塞的 String" | 选 |
| B 缓存存预序列化串，HIT 时反序列化成 DTO 再交给 Spring | 端口不变，改动面最小 | ① HIT 从"零加工"变成 parse 加再写一遍，比直接缓存对象更贵；② **决定性缺点：跨版本静默丢字段**——TTL 300s 意味着滚动发布时旧进程写下的字符串会被新 DTO 读，字段一旦对不上 Jackson 会静默丢字段，且 300s 后自愈，几乎查不到 | 否 |
| C 缓存继续存 String、控制器保留 `ResponseEntity<String>`、守卫给 ranking 开永久豁免 | 本变更几乎不用碰 ranking | 这两条端点正是 `add-openapi-integration/design.md:33`（D-1 ②）在册登记的"springdoc 推不出结构"的障碍本体，也是首页被消费最多的两条；给它们开永久豁免等于把本变更目标掏空 | 否 |
| D 缓存同时存对象与预序列化串 | 两条读路都快 | 双份真相，`invalidateAll` 的失效语义要各做一遍，且仍不能把类型给到控制器 | 否 |
| E（选定）`AuthApiAdvice` 移交 `add-error-request-id` | 由本就要动那三个出口的变更顺手引入记录件，最省冲突；本变更不被它的归档门禁串联 | advice 具名化本轮只覆盖 ranking/task，auth 是空白；守卫里留下一处"合法的不全绿" | 选 |
| F 本变更顺手把三个 handler 换成 `AuthError(error, detail)` 记录件 | 一轮做完，判据当场全绿 | 两个变更对同一文件、同一批键各写一遍；且 `add-error-request-id` 的 T1（等 `add-user-authentication` 归档后出 MODIFIED delta）会把本变更一起卡在那道门禁上——为一个记录件付串行代价不值 | 否 |
| G 不具名化也不登记豁免，守卫直接放过 | 零成本 | 留白不可审计，"全仓 advice 出参具名"会被一句"已完成"盖过 | 否 |

## 后果

- 正面（含实现真值）：wire 逐字节未变，由改造前建立、改造后仍逐字符等快照的 `RankingWireGoldenTest`（13 例）证明，含 HIT 回放体与 MISS 体同串；HIT 路径仍零数据库查询（`CacheAndAlertTest.CacheHitNoDbTest` 的"合计恰好一次"断言未改且绿，缓存里换成值对象没有改变 HIT 短路的位置）；出参键集与拼写改为由契约文件反查（`RankingViewKeySetTest`）而非测试内手抄；后端用例 551 → 594、前端 262 例不变，`make verify` 墙钟 119s → 144s（+25s）。
- 一条容易被记反的事实：改造前 ranking 读接口用 `LinkedHashMap`（插入序，跨进程稳定），而两个 advice 的 `Map.of` 错误体其键序由 JDK 每 JVM 随机盐决定（OpenJDK 27 的 `ImmutableCollections.SALT32L`，同一段代码连开 4 个 JVM 实测得 3 次 `[detail, error]`、1 次 `[error, detail]`）。所以"改成 record 会不会改变键序"这个问题在错误体上方向是反的：record 的组件序是这些错误体**史上第一个确定序**，取契约/spec 序属加固而非改 wire。后人 MUST NOT 把它表述成"成员序保持不变"。
- 代价（明确承认的取舍）：① `get` 必须给出目标 `Class<T>`、`put` 只收 `List<?>`，端口的表达力被刻意收窄以换取一次可审计的受检转型；② 跨版本兼容面是**被推迟而非消除**——进程内缓存重启即空、新旧值不共存，所以值对象加字段或改名今天不需要兼容策略，换 Redis 之后这个面会重现，且失配表现是"可用性不掉但命中率断崖、`cache_error` 打点激增"，容易被误判成网络问题（已在 backlog `add-rank-perf-and-multi-instance-cache` 追加口径）；③ 测试侧有三处**签名层**替身被迫跟随（`CacheAndAlertTest.CacheFaultHttpTest` 两条打桩、`AggregationServiceTest.FakeCache` 形参），断言与验证次数一律未改；④ 守卫现在存在两套不同的"放过"概念——按包白名单（永久事实）与 `EXEMPT` 移交豁免（会作废），各有独立的"不可静默扩大"断言，读代码的人必须分辨，否则会拿后者去洗前者。
- 未来什么信号出现时应重新评估：出现多实例部署或把 `RankingCache` 换 Redis（须新增"值对象 ↔ JSON"编解码与版本化裁决，本 ADR 的方案 A 代价 ② 立即生效）；`add-error-request-id` 落地（届时须从 `EXEMPT` 删掉那条豁免——守卫有一条专门用例盯这件事，删不干净会判红；本 ADR 第二条决策随之闭合，按 append-only 追加注记或标 superseded，不改写本文）；若 JDK 移除该随机盐或 Jackson 承诺 `Map` 序列化序，上文那条键序事实须按新实测改写。
