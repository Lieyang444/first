# Design — add-attractions-module

## 实测事实（先于任何决策，全部本会话内跑过）

1. `V1__homepage_aggregation.sql:35-40` 的 `spot` 恰四列（`id/title/cover_url/published_at`），且它是首页榜单 `JdbcRankingQueryRepository.java:36-53` 的唯一数据源；其 wire 六键被 `RankingViews.java:64-70`、`RankingViewKeySetTest.java:230`、`RankingWireGoldenTest.java:141-148,186` 三处锁死。
   **【2026-12-17 15:1x 校正，本条前半已过期】**：`V7__spot_rating_favorites.sql:14-15` 已 `ALTER TABLE spot` 加 `rating DECIMAL(2,1)` 与 `favorite_count BIGINT`（在途单元 `homepage-top-spots-multi-sort`），`RankingViews.TopSpotItem` 实读为 **8 键**（`:71-78`，新增 `rating`/`favorite_count`）。⇒ 「spot 恰四列」「wire 六键锁死」两个说法**不得再用作理由**。D-1 的结论不变且更强（现在多了一条：`spot` 上的这两列与本单元的两张真值表构成两套真相，见 backlog `reconcile-spot-with-attraction`），但不 ALTER 的可用理由只剩「`city_id`/`status` NOT NULL 无法给历史行有意义回填」+ 三处 wire 锁的存在性（键数已变，锁仍在）。
2. `backend/src/main/java` 全量 `grep -l city` **零命中**：城市域今天没有任何代码，`add-city-module` 只有 `proposal.md` + `specs/`、`add-city-management` 只有 `proposal.md` + `design.md`，两者都还没有 `tasks.md`。
   **【2026-12-17 15:1x 校正，本条已整体过期】**：`ls src/main/java/com/example/app/city/` 现有 **10 个主源文件**（`City`/`CityApiAdvice`/`CityCategory`/`CityConfig`/`CityController`/`CityError`/`CityIssue`/`CityRejectException`/`CityRepository`/`CityService`），其中 **`CityRepository` 是 `public interface`（`:17`）**。
   **【2026-12-18 复点，仅改计数，口径不变】**：实数应为 **12 个主源文件**（上面十条之外还有 `JdbcCityRepository`、`CityViews`），test 侧另有 **6 个文件**（`CityApiHttpTest`/`CityOpenApiContractTest`/`CityRows`/`CitySchemaMigrationTest`/`CityServiceTest`/`CityViewKeySetTest`），且 `contracts/city.openapi.yaml` 已落盘。⇒ 「10 个」是按当时目录快照写的，读作「已有完整 main+test 两面在册」即可；「MUST NOT 依赖 `com.example.app.city.CityRepository`」这条裁决**不受影响**（理由是口径，不是可用性）。
   故 D-3 与本文件其它各处「尚不存在的 `CityRepository`」一律读作「**已存在，但本单元 MUST NOT 依赖 `com.example.app.city.CityRepository`**」——理由是口径而非可用性：景点域校验 `cityId` 只需「该 id 的行存在且已发布」这一条存在性判定，走自己的 `AttractionRepository.existsCity` 一条 SQL 即可；依赖城市域的仓储接口会把「城市列表的读取口径」变成景点域的隐式依赖，而那份口径还在被 `add-city-management` 改动中。
3. `page_view_stats`（V1:8-15）主键 `(entity_type, entity_id, stat_date)`，注释写着「'guide'（当前仅此类型参与榜单）」，`entity_type VARCHAR(16)`。
4. `V4__post_engagement_tables.sql:61-83`：`post_vote`/`post_bookmark` 都用复合主键 `(post_id, user_id)`、都不建二级索引，头注的理由是「主键前缀已覆盖本单元唯一访问路径，再加索引是纯写放大」。`post_comment` 有 `updated_at` 而 `post_bookmark` 没有，区分依据是「可改的行需要留下最后改动时刻」。
5. `JdbcPostVoteRepository.java:13-24`：upsert 用 `ON DUPLICATE KEY UPDATE col = VALUES(col)`，H2 `MODE=MySQL` 认；「UPDATE 不中就 INSERT」的两步写法在并发下各有一个可留下坏数据的窗口。
6. `V3__post_module_columns.sql:24-31`：MySQL 拒绝给 `TEXT` 设字面量默认值（错误 1101），MUST 写成 `DEFAULT ('')` 多一层括号；`tags_json` 当年用的是 `VARCHAR(512) NOT NULL DEFAULT '[]'`。
7. `AuthSecurityConfig.java:57-161`：链是 `.anyRequest().authenticated()` fail-closed，公开面靠四组点名常量；`SERVLET_GUARDED_PATHS` 已含 `/api/admin/**`（X-Admin-Token 由 `AdminAuthFilter` 在 filter 层守），`RecommendAdminController.java:30` 就挂在这条下面。
8. `ResponseSurfaceArchitectureTest.java:158` 的 `ALLOWED_BY_PACKAGE` 是 `Map.of(...)`，上限 10 对、在册 7 对。
   **【2026-12-17 15:1x 校正】**：实数现为 **8 对**（`guard/ResponseSurfaceArchitectureTest.java:162` 起，键行 163/164/165/171/174/191/194/199，`add-city-module` 已占走一对）。⇒ **§3.2 原写的「第 8 对」过期，attraction 实为第 9 对**，距 `Map.of` 上限 10 对只剩**一次**余量。因此 backlog 的 `response-surface-map-of-entries-before-11th-pair`（迁 `Map.ofEntries`）**MUST 提前到与 §3.2 同批做**：否则第 10 对还能勉强塞进去，第 11 对会在**编译期**以「`Map.of` 最多 10 对参数」炸在守卫测试里，而炸点不在违规代码里，排查成本极高。
   **【2026-12-18 路径校正】**：这个守卫测试的完整路径是 `backend/src/test/java/com/example/app/**guard**/ResponseSurfaceArchitectureTest.java`。`guardfixture` 是**另一个包**，里面只有 `GuardFixtures.java` 与 `ResponseSurfaceFixtures.java` 两件——按「guardfixture 里的那个测试」去找会指错文件。本单元 §3.2 要追加条目和 `FORBIDDEN` 的，是 `guard/` 下这一件。
9. `.codebuddy/rules/api-conventions.md:57`：400 与 422 两档并存是历史事实，「新接口按其所在域的既有档位写，不要在同一域内混用」。

以下三条是**动工当天（2026-12-17 13:0x 复核）的并发施工事实**，它们推翻了本设计初稿的两条前提，写在这里是为了让后来者不会照着初稿施工：

10. 迁移目录实有 `V1..V7`。`V6__city_module.sql` 是 `add-city-module` 落盘的完整 `cities`（`slug VARCHAR(80) NOT NULL` + `uk_cities_slug` + `idx_cities_category`，五组字段齐全），但 `src/main/java/com/example/app/city/` **不存在**——该单元只有五个红灯测试文件。`V7__spot_rating_favorites.sql:14-15` 属另一并发单元（头注 `homepage-top-spots-multi-sort`），给 `spot` 加 `rating DECIMAL(2,1) NOT NULL DEFAULT 0.0` 与 `favorite_count BIGINT NOT NULL DEFAULT 0`。
11. 该并发此刻让后端 **test 源不可编译**，两处判红都在别人名下：`city/CityRows.java:36`（自身 18 形参对 19 实参）与 `ranking/CacheAndAlertTest.java:129` + `RankingWireGoldenTest.java:167-169`（未跟上 `RankingQueryRepository.SpotRow` 的六分量）。Maven 的 `testCompile` 编译**全部** test 源，所以本单元任何 `-Dtest='Attraction*'` 作用域跑都拿不到判据。MUST NOT 为了让自己的测试能跑而去改这两处。
12. 由 11 引出本单元的取证分两层：**不依赖 Maven 的证据现在出示**——用 `java -cp /root/.m2/repository/com/h2database/h2/2.5.252/h2-2.5.252.jar org.h2.tools.RunScript` 在 `jdbc:h2:mem:probe;MODE=MySQL` 上按 V1→V9 连跑，实测九份迁移语法、四张新表、索引列序、`TEXT` 带括号默认值、复合主键拦重复、`ON DUPLICATE KEY UPDATE` 改分。**测试类的判据等 test 源恢复可编译再跑**，未跑完的条目 MUST NOT 勾已完成，只能登记「正文已落盘 + 外部阻塞 + 证据路径」。这是本单元与 MySQL 侧复验同类的「单向证据」纪律，不是一次失职。

## 决策

### D-1 新建 `attraction` 表，不 ALTER `spot`

三条理由，任一条单独即否决 ALTER：

- `city_id` 与 `status` 都是 `NOT NULL`，而 `spot` 已有历史行——没有任何有意义的回填值可给它们，强行 `DEFAULT` 会造出一批"归属一个不存在的城市"的假行。
- `spot` 是首页榜单的既有真值源，动它的列等于同时动三处在册 wire 锁（事实 1）。本单元 MUST NOT 牵动任何在册金标。
- `openspec/attraction/attraction-guides.md` 定的实体树用名就是 `attractions`，`add-city-module` 的正文也按 `attractions.city_id` 写。表名跟着已有规格走，不另造词。

双真相（`spot` 与 `attraction` 并存）是**有意的中间态**：`spot` 继续只服务首页榜单，`attraction` 服务景点域。收敛动作（榜单改读 `attraction`）登记 backlog `reconcile-spot-with-attraction`，它需要一次独立的契约变更。

### D-2 迁移编号：V8 景点主表与关联表、V9 互动表

初稿取的是 V6/V7/V8，其中 V6 是本单元自建的 `cities` 锚点表——那条已经被现实作废（实测事实 10）。现在的号：`V8__attraction_module.sql`（`attraction` + `attraction_post`）、`V9__attraction_engagement_tables.sql`（两张互动表）。

取号纪律要写成一条可执行的：**每次写盘前重查 `db/migration/`，被占就整体顺延**。这不是形式主义——本单元设计到动工的几十分钟里，V6 与 V7 两个号被并发单元先后占掉，Flyway 对「同一版本两个文件」是直接报错、所有 `@SpringBootTest` 一起炸。顺延成本低（两个文件名），抢号成本高（整棵测试树）。

两个文件而不是三个：`cities` 已经存在，不需要我们建；剩下的「本域骨架」与「可独立回退的互动面」两分正是 V3/V4 分家的同一考量。

### D-3 `city_id` 不建库级外键，存在性校验自己查 `cities` 表

`database-conventions §3` 在册：本仓不建库级外键。城市归属的完整性由 `uk_cities_slug` + 应用层存在性校验支撑——落点是管理面写入口（`POST`/`PUT /api/admin/attractions`）：`cityId` 在 `cities` 里查不到 ⇒ 字段级 400，错误文案点名 `cityId`。

**但这条校验 MUST NOT 走 `CityRepository`——那个类今天不存在**（实测事实 10：城市域 main 代码为零，只有红灯测试）。本单元自己发一条 `SELECT 1 FROM cities WHERE id = ?` 兜住它，列表侧的 `citySlug`/`cityName` 也用自己 SQL 里的 `LEFT JOIN cities`。这不是重复实现城市域，而是本单元对它只读三列、不认领它的口径；等城市域 main 代码落地，这两处 SQL 要不要收编归它裁决（MUST NOT 由本单元替它决定，也 MUST NOT 现在就把不存在的端口当依赖写进端口注释）。

### D-4 序列化列：`tags_json VARCHAR(512) DEFAULT '[]'`、`gallery_json TEXT DEFAULT ('[]')`

MUST NOT 使用 MySQL `JSON` 列类型（H2 兼容性零先例，`research_report_wanderchina_attractions.md` §1.4 已裁决）。`tags_json` 照 posts 既有列型（事实 6）保持两域同形；`gallery_json` 因为图片 URL 单条可达 512 字符、九条就溢出 `VARCHAR(512)`，用 `TEXT`，并按事实 6 写成 `DEFAULT ('[]')`。两列都只展示不筛选，应用层用注入的 `ObjectMapper` 序列化/反序列化。

### D-5 排序是封闭枚举，游标只服务 `createdAt`

```
AttractionSort { CREATED_AT("createdAt"), RATING("rating"), REVIEWS("reviews"), NAME("name"), BOOKMARK_COUNT("bookmarkCount"), POPULARITY("popularity") }
```

**`REVIEWS` 与 `NAME` 是 2026-12-17 15:2x 依并发前端单元的实际消费面补进来的**（`frontend/src/content/mock-spots.ts:32` 的 `SPOT_SORTS = ['rating','reviews','name']`、缺省 `rating`）。裁决取「供应方向已落盘的消费面对齐」而不是反过来，理由有三：该文件头注 `:5-7` 逐字承诺「后端 `/api/attractions` 接手时替换的是 `queryMockSpotPage` 这一个消费点，**类型、查询语义与 URL 收口都按后端口径设计**，届时列表骨架零重写」——即前端自己认定后端是权威，那就不该由后端砍掉它已经钉上四个 Vitest 用例的排序入口；本文件第 126 行已论证「加一个排序键的改动面只有三处」，两个键共六处，成本低于让前端改白名单并重签测试；且 `reviews`（按评分数）与 `name`（按名称）与用户原始需求里的「列表可排序」同向，不是为迁就而新增的畸形口径。**两条 MUST 如实登记**：① `REVIEWS` 与 `RATING` 一样是对**聚合值**排序（`rating_count` 是 D-6 的相关标量子查询算出来的，不是表列），因此 `ORDER BY` 吃不到任何索引、必然 filesort，数据量起来后退化——这与 `RATING` 的既有处境相同，不是新增缺陷，但 MUST NOT 假装它有索引；② 两者都 MUST NOT 进 `supportsCursor()`，`NAME` 理论上能做成字典序游标，本单元刻意不做，为的是让「只有 `CREATED_AT` 能游标」保持一条无需查表的规则。缺省值维持后端口径 `createdAt`（MUST NOT 跟前端改成 `rating`：缺省走聚合排序会让默认列表放弃游标能力，那是更大的损失）。

每个值持有一个 `static final String` 的 `ORDER BY` 片段常量，`fromWire` 只认**六个**逐字标记（**2026-12-18 校正**：原文写「四个」，是本段下面补进 `REVIEWS`/`NAME` 之前的旧文字，与同一文件里给出的六个枚举、六个 `ORDER BY` 常量自相矛盾；盘上 `AttractionSort.java:30-41` 实测六个取值，`AttractionListQueryTest` 已按六个逐字标记判表外值 400）、表外值抛字段级 400 且字段名为 `sort`，SQL 里只允许拼枚举持有的常量、MUST NOT 拼入参原文。`supportsCursor()` 仅 `CREATED_AT` 为真：按评分/收藏/热度翻页时，一条新投票就会让某条景点在页间跳位或重复出现，那是聚合排序游标的固有缺陷，本单元不把它端出去——按聚合排序只能 `offset` 翻页。这条与在途单元 `PostListSort.supportsCursor()` 同源，但两套枚举与两套边界常量 MUST NOT 合并（`PostRules` 与 `PostCommentRules` 刻意不合并的先例在册）。

**六个排序值各自持有的 `ORDER BY` 表达式（2026-12-18 补：实读有 worker 报「`REVIEWS`/`POPULARITY` 找不到对应的表列或口径，不敢写 `ORDER BY` 常量」，此段把隐式裁决写明）**：`CREATED_AT` → `attraction.created_at DESC, attraction.id DESC`（唯一与两条在册索引同向的一支，也是唯一可游标的一支）；`RATING` → `rating_avg DESC, rating_count DESC, id ASC`；`REVIEWS` → `rating_count DESC, id ASC`；`BOOKMARK_COUNT` → `bookmark_count DESC, id ASC`；`POPULARITY` → `views_7d DESC, id ASC`；`NAME` → `name ASC, id ASC`。两条口径要钉死，因为它们在 V8 里**都没有对应的表列**：`REVIEWS` 取的是 D-6 标量子查询的 `rating_count`（评分人数，不是评论数——本域今天没有评论表，「reviews」这个词在前端 `mock-spots.ts:32` 里的语义就是「评价数」），`POPULARITY` 取的是 D-6 的 `views_7d`（7 日窗口浏览量，与排行 `by=popularity` 逐字同一口径，两处 MUST 用同一个常量而不是各写一份 SQL）。这两个键的 `ORDER BY` 吃不到索引、必然 filesort，是 D-5 ① 已登记的结构性代价。

**末位 tie-break 的方向唯一为 `id ASC`（2026-12-18 校正：specs/spec.md「聚合排序下顺序仍逐字确定」那条 Scenario 原写「`id` 倒序」，与本文件六个 `ORDER BY` 全部以 `id ASC` 收尾、以及 spec 排行条「MUST 以 `id ASC` 作为末位 tie-break」互相矛盾——三处只有那一处写反，故改 spec 而不是改常量）**。裁决理由两条，都是结构性的而不是偏好：① 同一份全零数据会经 `list?sort=rating` 与 `ranking?by=rating` 两个入口出去，两者吃同一个 `rating_avg DESC, rating_count DESC` 前缀，末位若反向则两个端点对同一份数据给出相反顺序，等于把同一个口径写成两套真相，而 §1.7 与 §1.6 各自断言"顺序逐字确定"时谁都发现不了；② 首页榜单在册先例 `AttractionRankingBy` 的三个口径末位皆 `attraction.id ASC`，让列表跟着它而不是反过来。如实登记唯一的例外及其理由：`CREATED_AT` 一支是 `attraction.created_at DESC, attraction.id DESC`——那里的 `id DESC` **不是** tie-break 而是与 `created_at DESC` 同向的主排序分量，目的是让整支 `ORDER BY` 与在册索引 `idx_attraction_status_created(status, created_at, id)` 的索引序同向（索引三列都是 ASC，但倒扫时逐列反向读，故 `id` 必须一起 DESC 才能避免额外排序）。「tie-break 一律 ASC」与「`CREATED_AT` 整支 DESC」是两条不同层的规则，MUST NOT 用其中一条去"统一"另一条。盘上实测：`AttractionSort.java:50-55` 六支常量、`AttractionRankingBy.java:32-34` 三支常量，末位 tie-break 除 `CREATED_AT` 外全部 `attraction.id ASC`。

### D-6 聚合计数走相关标量子查询，游标谓词用展开式

摘要列常量形如在 posts 的 `SUMMARY_COLUMNS` 形态上追加三个标量子查询：

```
, (SELECT COALESCE(AVG(r.rating_value),0) FROM attraction_rating r WHERE r.attraction_id = attraction.id) AS rating_avg
, (SELECT COUNT(*)               FROM attraction_rating r WHERE r.attraction_id = attraction.id)           AS rating_count
, (SELECT COUNT(*)               FROM attraction_bookmark b WHERE b.attraction_id = attraction.id)         AS bookmark_count
, (SELECT COALESCE(SUM(s.views),0) FROM page_view_stats s WHERE s.entity_type = 'attraction'
       AND s.entity_id = attraction.id AND s.stat_date >= ?)                                               AS views_7d
```

MUST NOT 把这三张表 `LEFT JOIN` 进同一个 `GROUP BY`：实测的双 JOIN 扇出会同时虚高两个计数（在途单元实测 9/9）。MUST NOT 用 `COUNT(DISTINCT …)` 打补丁。游标谓词 MUST 是展开式 `(created_at < ? OR (created_at = ? AND id < ?))`，MUST NOT 写行构造器比较（实测 MySQL 不范围优化它）。`nextCursor` 用「多取一行」判定 ⇒ SQL 取 `pageSize + 1`。按聚合排序没有索引可吃是**结构性代价**，登记在头注里而不是优化掉。

`views_7d` 的 7 日窗口起点由 service 层算好作为参数传入（`LocalDate.now().minusDays(6)`），MUST NOT 在 SQL 里写 `DATE_SUB(CURDATE(), INTERVAL 7 DAY)`——那是 MySQL 方言件，H2 侧写法不同，参数化两边同一句话。

**参数绑定顺序是这条决策的连带后果，必须写明（2026-12-18 补：实读有 worker 报「这是最容易写错、而单测最不容易发现的点」，判断正确）**：`views_7d` 的 `?` 长在 **SELECT 列清单里**，因此它比 WHERE 里的任何参数都先绑定。列表 SQL 的绑定顺序恒为「① 窗口起点（`LocalDate`）→ ② `cityId` 筛选（若给）→ ③ 游标展开式的三个分量（`created_at`、`created_at`、`id`，若给）→ ④ `LIMIT`（`pageSize + 1`）→ ⑤ `OFFSET`」；排行 SQL 恒为「① 窗口起点 → ② `LIMIT`」。落点纪律：每个查询方法的参数数组在**方法内就地按这个顺序列出**，并写一行注释点名「第 1 位是 7 日窗口起点，因为它在 SELECT 里」——MUST NOT 用 `LinkedHashMap`/builder 之类"看起来更安全"的具名绑定绕过位置（本仓 positional `?` 是在册口径），也 MUST NOT 为了少一个参数而把窗口起点内联成字符串（那会把 D-7 的方言中立性丢掉）。这条错位没有任何一条"业务断言"能稳定抓到它——它通常表现为「按 popularity 排序时全零」「或 `LIMIT` 收到了一个日期」，所以 MUST 在 §2.5 落地时配一条**专门数占位符个数**的判据（列/排行各一条：拼出的 SQL 里 `?` 的个数与参数数组长度相等，且首参是窗口起点），而不是依赖 HTTP 层用例顺带发现。

### D-7 平均值口径在应用层，不交给 SQL 的 `ROUND`

MySQL 的 `AVG` 返回 `DECIMAL`、H2 返回近似数值类型，两侧 `ROUND(x,1)` 的返回形状也不一致。因此 SQL 只出原始平均数，Java 侧读 `getDouble` 后做 `Math.round(avg * 10) / 10.0`，对外恒为一位小数的 JSON number；`rating_count = 0` 时对外 `ratingAvg` 取 `0.0`（不是 `null`）——键集稳定优先于"用 null 表达无数据"，理由与 posts 的 `coverImage` 键必写出同源，且本域禁 `@JsonInclude(NON_NULL)`（`backend-conventions.md:65`）。

### D-8 评分与收藏两表形状不同，upsert 一句话完成

`attraction_rating` 可改（1..5 之间重新打分）⇒ 带 `updated_at`；`attraction_bookmark` 只有存在与不存在 ⇒ 只有 `created_at`。这是事实 4 里 `post_comment` 与 `post_bookmark` 那条区分的逐字沿用。两表都 `PRIMARY KEY (attraction_id, user_id)`、都**不建二级索引**（本单元访问路径只有「按 `attraction_id` 统计」与「按复合主键定位一条」，事实 4 的写放大理由同样成立）。

`rating_value SMALLINT NOT NULL`，1..5 由 `AttractionRules.rating` 守——DDL 无 CHECK 是 V4 头注的在册纪律（两库报错文本不一致，且封闭集合归应用层）。upsert 用 `ON DUPLICATE KEY UPDATE rating_value = VALUES(rating_value), updated_at = VALUES(updated_at)`（事实 5）。MUST NOT 写 `SUM(rating_value = 1)` 一类 MySQL 布尔乘法（H2 不认，`JdbcPostVoteRepository.java:80-92` 类注在册）。

### D-9 热度复用 `page_view_stats` 的新 `entity_type` 取值，本单元只读

`entity_type` 是 `VARCHAR(16)`（事实 3），新增 `'attraction'` 取值不改列、不影响 `'guide'` 的既有聚合。本单元 MUST NOT 新增浏览量写入路径：埋点属聚合域（`RankingScheduler`/`JdbcStatsRepository`），登记 backlog `attraction-view-count-ingestion`。

由此「热度 Top N」在今天数据为空时全部并列 ⇒ 排行 MUST 用确定性 tie-break `views_7d DESC, id ASC`，逐字沿用首页榜单 `ORDER BY views_7d DESC, s.id ASC` 的做法。评分与收藏同理，各自的 tie-break 都是 `id ASC`。这条纪律的价值恰好要在空库上测：三个排序键都要有「全零输入下顺序仍逐字确定」的用例。

### D-10 三面分档：公开读 / 凭据写 / 管理写

- 公开读 `/api/attractions/**` 进新增的 `ATTRACTION_ENDPOINT_PATHS` permitAll 组。这条 permitAll 的承重含义（"链不管它"而不是"它全部公开"）照 `AuthSecurityConfig.java:65-112` 的注释理解。
- 评分/收藏写复用 `com.example.app.post.CurrentUser` 与既有 `CurrentUserArgumentResolver`——该 resolver 由 `PostConfig` 的 `WebMvcConfigurer` 全局注册，跨包直接可用。MUST NOT 复制第二个 resolver（DRY，且两份 resolver 会互相抢解析顺序）。这条跨包 import 是**有意的既有耦合**：把 `CurrentUser` 提到共享包属重构，与 backlog「跨域 advice 基类」同源，登记而不做。
- 景点行的增改与关联维护走 `/api/admin/attractions**`，天然落在既有 `/api/admin/**`（事实 7）⇒ **安全链对这个面零改动**，门禁由 `AdminAuthFilter` 的 `X-Admin-Token` 承担。
- 读面与写面对草稿的口径合一：`status != 'published'` 的景点对所有读接口与所有用户写接口都是 404，与"不存在"合流成同一个不可区分的失败（posts 域在册纪律：否则可用状态码差异枚举未发布内容）。

**收藏端点的形状：`GET` + `PUT`（带布尔体），没有 `DELETE`，响应一键（2026-12-18 校正，推翻本设计初稿的 `PUT` + `DELETE`）**。依据是同一个仓库里同域、同语义、已落盘的先例：`post/PostBookmarkController.java` 的 `@RequestMapping("/api/posts/{id}/bookmark")` 只有两个方法——`@GetMapping`（形参 `OptionalCurrentUser caller`）与 `@PutMapping`（`@RequestBody BookmarkRequest`），**没有 `@DeleteMapping`**；`post/BookmarkRequest.java:18` 是 `record BookmarkRequest(JsonNode bookmarked)`（用 `JsonNode` 而不是 `boolean`，好让自己判 400 而不是让 Jackson 抢先把类型错变成 400）；响应体是 `post/EngagementViews.java:49` 的 `record BookmarkStateView(boolean bookmarked)`——**一键**。前端在途单元已经按这个形状把景点侧的 BFF 路由建好了（`frontend/src/app/api/attractions/[id]/bookmark/route.ts` 只有 GET 与 PUT；`lib/dev/attraction-engagement-store.ts:267-294` 匿名 GET 回 `{bookmarked:false}` + 200、PUT 收到非布尔体回 400 `{"errors":{"bookmarked":...}}`），并且 `frontend/src/lib/__tests__/attraction-engagement-bff.test.ts:172-174` 用 `toEqual({ bookmarked: false })` 把「恰一键」钉成了断言。⇒ 本单元若坚持初稿的 `PUT` + `DELETE` + 两键响应，就会同时偏离在册先例和前端的既有判据，而两侧各自都是绿的、只有联调会炸。取消 `DELETE` 不损失能力：取消收藏就是 `PUT {"bookmarked":false}`，幂等性由 upsert 与「存在/不存在二态」共同保证。**`bookmarkCount` 的对外承诺不在状态端点上重复**——它已经在列表摘要与详情的 12 键里承诺过（见「键集」表），状态端点只回答「调用方自己收藏了没有」，这与帖子侧逐字同构。评分端点**保持**三键 `{value, ratingAvg, ratingCount}` 并**保留 `DELETE`**：① §1.8 的判据要求「`DELETE` 后再 `PUT` 计数回到 1」，删掉 DELETE 会同时删掉「重新打分」这条真实用户动作的可执行表达；② 前端 mock 里**没有任何 rating 的形状**（`attraction-engagement-store.ts` 只有 comments 与 bookmark 两面），所以没有先例可对齐、也没有前端判据会被我们改坏；③ 打分后的响应本来就是「改分后的聚合反馈」而不是「我自己的状态」，语义与收藏端点不同形是应当的。

**401 只适用于三个写动作，收藏状态 `GET` 匿名是 200（2026-12-18 校正第二处：spec 原文「两面对无凭据请求 SHALL 返回 401」把写侧档位误推广到了读侧）**。依据是在册先例 `post/PostBookmarkService#state`（:82-88）：形参是 `OptionalCurrentUser`，注释逐字写「身份缺席时连那次等值查询都不发：匿名读者的答案恒为 `false`」，随后 `caller.present() && bookmarks.exists(...)` 短路 ⇒ 匿名得到 200 + `{bookmarked:false}`，全链路没有任何 401。本域逐字照此，理由不是"宽容"而是必要性：详情页的收藏按钮要在用户登录之前就能渲染出未选中态，若匿名 `GET` 是 401，前端就得为「未登录」和「后端出错」两种情形写分支，而这两者在按钮上本该长得一样。**注意这条豁免不改变任何其它面的档位**：评分 `PUT`/`DELETE` 与收藏 `PUT` 仍用 `CurrentUser`（非 Optional）⇒ 无凭据 401 + `{error, detail}`（spec 的 401/404 外壳条），且收藏 `GET` 对草稿景点仍是 404（`state` 第一步就是 `attractionService.detail(rawId)`，读不到景点就读不到它的收藏态，与 `PostBookmarkService#state` :79-80 的注释同一条理由）。落点判据：§1.8 里「匿名 `GET` 200 且恰一键为 `false`」与「匿名 `PUT` 401」MUST 成对出现——只测后者会让「读侧误用 `CurrentUser`」这种实现存活到联调。

### D-11 错误档位取 posts 档，键名 camelCase

字段/参数级校验失败 ⇒ **400** `{"errors":{"<字段>":"中文文案"}}`，一次只报第一个非法字段；401/404/409 ⇒ `{"error":"<稳定错误码>","detail":"<中文文案>"}`，状态码×错误码由 `AttractionReject` 一个枚举单点给出。依据事实 9「按其所在域的档位写、同域不混用」：景点是内容域、与 posts 同族，且用户给的字段名（`nameZh`/`coverImage`/`cityId`）本身就是 camelCase。MUST NOT 抄 ranking 的 422 档，也 MUST NOT 在同一响应里混两种外壳。

参数一律以原始 `String` 接收再手解（`api-conventions.md:62`），边界用 `static final` 常量登记：`PAGE_SIZE_MIN=1`/`PAGE_SIZE_MAX=100`/`PAGE_SIZE_DEFAULT=20`、`OFFSET_MIN=0`、`RANKING_LIMIT_MIN=1`/`RANKING_LIMIT_MAX=20`/`RANKING_LIMIT_DEFAULT=10`（后三个与首页榜单 `HomeController.java:23-25` 同界，因为排行天然同形；这是两个域各自的常量声明，不是共享常量）。

**路径参数与查询参数分属两个档位（2026-12-18 补：实读有 worker 报「§1.6 要求路径 id 非法也落 404，但 D-11 只登记了 query 参数边界，找不到依据」——空洞是真的，判据在 §1.6 而依据缺在这里，现补上）**：`{id}` 是**资源标识**而不是用户可纠正的输入，所以它的任何失败——非数字、超出 `long`、负数、以及存在但 `status != 'published'`——都进同一个 404，且响应体逐字节相同（§1.6 钉的是「两次响应逐字节相同」，包括 404 的 `error`/`detail` 文案 MUST 是同一句，MUST NOT 写成「id 格式非法」这种会泄露"我们区分了格式错与不存在"的文案）。查询参数相反，是用户可纠正的输入，全部走 400 + `errors.<字段>`（`cursor` 与 `offset` 同时给出也在这档，字段名 `cursor`，见 §1.4）。落点上这要求 controller 里对 `{id}` 的手解 MUST 把 `NumberFormatException` 就地转成"与不存在同一条"的 `AttractionReject`，MUST NOT 让它冒到 Spring 的默认 400，也 MUST NOT 新加一个 `NOT_FOUND_BAD_ID` 之类的错误码。

### D-12 响应面：单包 + 8 键白名单余量内

`AttractionViews` 出三件正常载荷（`AttractionSummaryView` 十二键、`AttractionDetailView` **十七键**、`AttractionRankingItem` **十二键**。后两个标签原写十六/十一，2026-12-18 按盘上 record 实测分量数改正：详情的算式是「摘要 12 键 + 追加 5 键」= 17，排行元素的算式是「摘要 12 键去掉 `status` 加 `rank`」= 12，两处旧标签都按自己的算式少数了 1。键名与顺序是承诺、个数只是标签，改正标签不改变任何对外形状）+ **两件外壳**（`AttractionListPageView` 五键、`AttractionRankingView` 一键）+ 互动两件（`AttractionRatingView`、`AttractionBookmarkView`）+ 关联元素一件（`AttractionPostItem` 三键）+ 错误体一件（`AttractionReject`）。外壳必须是两件而不是一件：列表外壳五个键、排行外壳一个键，共用一个 record 就得让某个端点带着永远为 `null` 的四个键出去，那是把"两个端点各自的承诺"糊成一份最大公倍数——`CommentViews.CommentListView` 与 `PostViews.PostListPageView` 各立一事就是先例。Java 类名与契约 schema 名不同名在这里是允许的（在册先例：`PostListPageView` 对契约 `PostListView`），但 MUST 在类注里点名这条不同名是有意的。它们全部登记进 `ALLOWED_BY_PACKAGE` 的 `com.example.app.attraction` 条目——**必须单包**，因为 `Map.of` 上限 10 对（事实 8），把一个域拆成两包就会提前撞上限。第 11 对到来前 MUST 先迁 `Map.ofEntries`，登记 backlog。领域对象 `Attraction`/`AttractionStatus` 预登记 `FORBIDDEN`，把「领域对象当出参」堵在门口（照 `Post`/`PostStatus` 先例）。

## 键集

| 视图 | 键（顺序即声明序） |
|---|---|
| 列表摘要 12 键 | `id` `name` `nameZh` `coverImage` `tags` `status` `cityId` `citySlug` `cityName` `ratingAvg` `ratingCount` `bookmarkCount` |
| 详情 17 键（原标签 16，2026-12-18 按算式 12+5 改正） | 上述 12 键在前，追加 `description` `gallery` `createdAt` `updatedAt` `posts`（元素为 `AttractionPostItem`：`id` `title` `coverUrl`） |
| `AttractionListPageView` 5 键 | `items` `offset` `pageSize` `total` `nextCursor` |
| `AttractionRankingView` 1 键 | `items`，元素为 `AttractionRankingItem` 12 键（原标签 11，2026-12-18 按算式 12−1+1 改正）= 摘要 12 键去掉 `status`、在最前追加 `rank` |
| `AttractionRatingView` | `value` `ratingAvg` `ratingCount` |
| `AttractionBookmarkView` | `bookmarked`（**一键**，与帖子侧 `BookmarkStateView` 同形；`bookmarkCount` 只在摘要/详情的 12 键里承诺——理由见 D-10 的 2026-12-18 校正段） |

详情与列表两套视图键集各自是各自端点的对外承诺，重复的键不算重复的真值（同一行 SQL 出）；`AttractionDetailView` 里不出现 `viewCount`——热度只在排行口径里对外承诺，避免"详情页显示 0 热度"这种误导性的既有承诺。

**「列名 ≠ wire 键名」的两处对照，必须写明，否则实现期各写一份（2026-12-18 补）**：① 封面：`attraction.cover_url` ↔ wire 键 `coverImage`（`V8:44` 的列注同时点了这两个名字却没裁定取哪个，而 §3.4 ④ 只说「MUST 在契约里定死一个」却没定）。裁决取 wire 侧不变：列名已随 V8 落盘、改列名等于篡改已执行的历史（§0.4）；键名 `coverImage` 是对用户原始需求里点名的字段名的承诺，也不能改。落点：列清单具名常量里保留 `cover_url`，RowMapper 里显式 `rs.getString("cover_url")` 填 `coverImage` 分量，类注点名这条不同名是有意的。MUST NOT 在 SQL 里写 `AS cover_image`——那会造出「列名/别名/键名」三处各异，且测试极易顺着别名误断成 `coverUrl`；本单元任何测试 MUST NOT 断言 `coverUrl` 这个键（它只存在于下面②里的另一件事）。② 反向的一件：`AttractionPostItem` 的三键是 `id/title/coverUrl`（§1.6 逐字钉住，照的是帖子域在册的关联元素形状），它的源列是 `post.cover_image`——与①正好把两个词反着用。这不是笔误而是"各自照各自的先例"，MUST 逐字落地，MUST NOT 为了"看起来一致"把其中一处改名，那会同时打破 §1.6 的判据和前端已建的转发判据。③ 前端 `content/attractions.ts:52-72` 的 `attractionDetailSchema` 另有 `city`/`cityZh` 两个键名（后端是 `cityId`/`citySlug`/`cityName`）与一个**八字键的 `facts` 对象**（`ATTRACTION_FACT_KEYS`：`openingHours`/`ticket`/`bestTime`/`suggestedDuration`/`address`/`transport`/`closedOn`/`payment`）。键名映射是前端 BFF 的职责，后端不为其改名；而 **`facts` 在今天的后端契约里无处取值**——V8 没有这八列、详情的 17 键里也没有这个键。这是一块真实的契约空洞，但**补它属契约变更**（八列 + 详情视图追加一键 + 管理面入参与校验 + 守卫登记），不在本单元授权内：MUST NOT 自行加列加键，MUST 登记 backlog `attraction-facts-field-source` 并在 §4.6 会话文档里点名「前端详情页 facts 区暂由 content 常量供数」。

## 可扩展性（写给后来者）

加第五个排序键的改动面是**三处、且只有三处**：`AttractionSort` 加一个枚举值与一个 `ORDER BY` 常量、`AttractionRulesTest` 加一条表内标记用例、契约 yaml 的 `sort` 枚举加一个取值。不需要动 SQL 骨架、不需要动游标、不需要动 service——这正是 D-5 用封闭枚举而不是"可扩展排序注册表"的理由：注册表会把"新排序键必须同步游标能力"这条隐含约束变成运行期意外。

加第二类互动（例如"打卡"）的落点是 D-8 的形状：一张 `(attraction_id, user_id)` 复合主键表 + 一件视图 + `ALLOWED_BY_PACKAGE` 同一包条目追加一件。加真实浏览量写入口不动排行 SQL，只补 `entity_type='attraction'` 的写入方（backlog 已登记）。
