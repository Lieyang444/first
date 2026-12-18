# Tasks — add-city-module

状态：**实施完成，待授权提交**。清单按 `AGENTS.md` 规则 3 排序：§1 是失败测试，先实跑看到红（Java 域含"编译不过"这一形态，如实记录红的理由），才允许 §2 的实现转正。每条勾选必须带验证证据。

验证命令一律走 `harness/commands.md` 在册口径；单类跑测用 `mvn -f backend/pom.xml test -Dtest=<类名>`（多类逗号分隔），全量走 `make verify`。

## §0 前置

- [x] 0.1 契约先行：新建 `contracts/city.openapi.yaml`（两条读端点、`CitySummary`/`CityDetail`/`CityError` schema、`category` 六值枚举、422/404 错误例）。锁值 `LOCKED_SHA256` 留占位，§3.1 计算。（证据：文件存在且被 `CityOpenApiContractTest` 定位并哈希）
- [x] 0.2 `npx openspec validate add-city-module --strict` 通过。（证据：实跑输出 `Change 'add-city-module' is valid`，exit 0；§3.2 又复跑一次同样 valid）

## §1 先写失败测试（RED）

- [x] 1.1 `CitySchemaMigrationTest`（H2 实测，照 `PostSchemaMigrationTest` 手法）：V6 列清单恰 **20 列**（原文误记 21 列，按 V6 实算更正：`id, slug, name, name_en, category, summary, province, latitude, longitude, timezone, description, highlights_json, cover_url, gallery_json, video_url, best_season, transport_note, tips_json, created_at, updated_at`）、`uk_cities_slug` 与 `idx_cities_category` 存在、三个 `*_json` 列最小插入后读回 `[]`、重复 slug 抛 `DuplicateKeyException`、`category` 无 CHECK（DDL 收表外值）、DATETIME(3) 毫秒往返、DECIMAL(9,6) 经纬度往返、`updated_at` 不由库维护。**先跑：红**——表不存在（H2 报 `CITIES` 找不到），建 V6 前实跑复现。（证据：建 V6 后 `Tests run: 8, Failures: 0, Errors: 0`）
- [x] 1.2 `CityServiceTest`（内存假仓储）：limit 手解口径（缺省 20/边界 1 与 50 通过、0/51/非数字抛 `INVALID_PAYLOAD` 且 detail 含收到值）、`category` 校验（空=不过滤、六枚举值通过、表外值抛 `UNKNOWN_CATEGORY`）、详情命中与未命中（抛 `CITY_NOT_FOUND`）。**先跑：红**——测试编译失败，`cannot find symbol: City / CityCategory / CityService / CityRepository / CityIssue / CityRejectException`（主代码尚不存在，Java 域的红即此形态）。（证据：实现后 `Tests run: 15, Failures: 0, Errors: 0`）
- [x] 1.3 `CityApiHttpTest`（`@SpringBootTest(RANDOM_PORT)` + JDK HttpClient）：空列表 `{items:[]}`、slug 升序、`category` 筛选、limit/分类的三条 422 形状、详情十九键与数组解析、可空键以 `null` 在位、404 同形（未知 slug 与非法字符 slug 逐字节同体）。**先跑：红**——同 1.2 的编译红。（证据：`Tests run: 15, Failures: 0, Errors: 0`；403 那一轮的真实响应体 `{"timestamp":…,"status":403,"error":"Forbidden","path":"/api/cities"}` 促成了 §2.6）
- [x] 1.4 `CityViewKeySetTest`：Summary 六键、Detail 十九键、列表外壳一键 `items`、错误体两键，全部**有序恰等**；期望清单从本变更 spec 逐字重抄，MUST NOT 由被测类型派生。**先跑：红**——同 1.2 编译红。（证据：`Tests run: 8, Failures: 0, Errors: 0`）

## §2 迁移与后端实现（GREEN）

- [x] 2.1 `V6__city_module.sql`：`CREATE TABLE cities`（**20 列**，属性总表见 proposal/spec）+ `CREATE UNIQUE INDEX uk_cities_slug` + `CREATE INDEX idx_cities_category (category, slug)`；双引擎纪律（独立索引语句、无 ENGINE/CHARSET、无 CHECK、TEXT 默认走 `DEFAULT ('[]')`、不写 ON UPDATE）。跑 1.1 → 绿。（证据：`now at version v6`；本变更后再落的 V7/V8/V9 属别的变更，1.1 在 `now at version v9` 下仍绿，说明它钉的是列清单而不是版本号）
- [x] 2.2 领域与端口：`City`（record，含 `CityCategory` 枚举与三个 `List<String>`，紧凑构造器归一不可变拷贝）、`CityCategory`（六值 + `fromWire` 读取时守）、`CityRepository`（`list(category,limit)`/`findBySlug`/`deleteAll` 仅供测试）。（证据：随 1.2 转正；写侧 insert 不在本变更范围，故夹具直写 SQL，见检查点）
- [x] 2.3 `JdbcCityRepository`：具名 `COLUMNS` 常量、私有 RowMapper、`instant(rs,col)` 私有辅助、经纬度 `BigDecimal→Double` 且 NULL 保 NULL、三个 `*_json` 用注入的 `ObjectMapper` 解码（失败包 `IllegalStateException` 冒 500，照 `JdbcPostRepository` "不静默降级"裁决）。（证据：随 1.3 转正，数组解析与可空键用例覆盖）
- [x] 2.4 `CityIssue` 枚举（error/status/detail 单一出处）+ `CityRejectException` + `CityError`（record，`error`→`detail` 声明序）+ `CityApiAdvice`（`basePackages` 限定）。（证据：三条错误码的 422/404 形状由 1.3 断言；404 的 detail 固定不含 slug，逐字节同体用例覆盖防探测）
- [x] 2.5 `CityService`：limit/category 校验（常量 `LIMIT_MIN/MAX/DEFAULT`，顺序固定"先 category 后 limit"）+ 详情合流 404；`CityViews`（`CitySummaryView`/`CityDetailView`/`CityListView`，每件挂 `@JsonNaming(SnakeCaseStrategy)`，import 走 `tools.jackson.*` 半包，映射点 `summaryFrom`/`detailFrom`）；`CityController`（两条 GET）；`CityConfig` 显式 `@Bean`（复用容器 `ObjectMapper`，不注册第二颗 Clock）。（证据：1.2/1.3/1.4 全绿 = 48 例 city 断言合计）
- [x] 2.6 安全 allowlist 登记城市两条公开读端点。**偏离原计划并在此登记**：原写"增 `PRE_EXISTING_PUBLIC_PATHS` 两条"，实施改为**另立 `CITY_ENDPOINT_PATHS` 数组**（`/api/cities`、`/api/cities/*`），理由是那条数组承重的性质是"认证域动工之前就有的公开面不许被弄红"，混入新端点会把它退化成"当前全部公开面"的抄写；此理由已写进 `PRE_EXISTING_PUBLIC_PATHS` 与 `CITY_ENDPOINT_PATHS` 的类注，与 `POST_ENDPOINT_PATHS` 同一先例。仍是逐条窄口径、无 `**`。（证据：1.3 匿名 200 用例；补两条前实测 403）
- [x] 2.7 `ResponseSurfaceArchitectureTest` 登记：`ALLOWED_BY_PACKAGE` 加 `com.example.app.city` 四件（`CityListView`/`CitySummaryView`/`CityDetailView`/`CityError`）、`FORBIDDEN` 加 `City`/`CityCategory`；全守卫套件保持绿。（证据：`ResponseSurfaceArchitectureTest` 12/12 绿，`AuthResponseGuardArchitectureTest` 5/5、`AuthResponseGuardRuntimeTest` 6/6 绿。**另做变异检查证明登记承重**：临时从白名单摘掉 `CityDetailView` 即红，且违规文案精确点名 `com.example.app.city.CityController#detail 的载荷是 …CityViews$CityDetailView：不在具名视图类型白名单内`，随后原样恢复并复跑回绿）

## §3 契约与验证

- [x] 3.1 `CityOpenApiContractTest`：面断言（两条路径、六枚举值、三个错误码、十九键名）+ `LOCKED_SHA256` 由 `sha256sum contracts/city.openapi.yaml` 实算落锁。（证据：实算 `75ec77adfad7a02a7e77a6bd42899a9ebf8cbf9308d467ad55f806aa0e773219` 与 `LOCKED_SHA256` 逐字相等；`Tests run: 2, Failures: 0, Errors: 0`）
- [x] 3.2 `make verify`：**本变更域内全绿，全仓未全绿**（如实登记，不写"全仓绿"）。实跑 `Tests run: 945, Failures: 5, Errors: 1`，6 条红**全部落在 post/ranking 域、逐条已确权为非本变更引入**：
  - `PostCurrentUserHttpTest.readEndpoints_withoutCredentials_stayPublic:199` 与 `PostWireGoldenTest.{emptyListBodyIsByteLocked:191,listBodyIsByteLocked:173}`：红在**响应体键集**而非授权——同用例的 `statusCode()==200` 断言是先通过的（正证本变更 §2.6 的匿名可达生效），多出的 `offset/pageSize/total/nextCursor` 出处是 `PostViews.PostListPageView`（10:25 落笔，五个组件的 record，早于本变更任何编辑），条目里的 `commentCount/upVoteCount/bookmarkCount` 出自 add-post-engagement。
  - `PostWireGoldenTest.{fieldErrorBodiesAreByteLocked:202,outOfRangeLimitBodyIsByteLocked:210}`：`expected 400 but was 200`，是 post 服务侧对越界 limit 的处置改成放行（与游标分页同一批），安全链只会把访问收紧成 401/403、不可能把 400 变 200。
  - `RankingViewKeySetTest.topSpotItemCarriesExactlyTheDeliveredContractKeys:83`：`没有为 RankingViews$TopSpotItem#rating（类型 double）登记探针值`——spot-rating 那批（`V7__spot_rating_favorites.sql` + `RankingViews.java` 12:56 新增 `@JsonProperty("rating") double rating`）没有同步扩 `probeValue` 的 `double` 分支。
  - **确权手法**：用"断言语义 + 生产代码 mtime/出处 + 本变更文件集与 post/ranking 主代码零交集"三条合证。**刻意未用**检查点 §5.1 建议的 `git stash` 确权法——同一工作树此刻有并发实例在写（见 `tasks/sessions/2026-12-17-add-city-module.md` §3），stash 会连带抹掉对方未提交的在途改动。
  - 结构性判据：一条安全链 allowlist 与一条守卫白名单登记都**不可能**改变 post/ranking 响应体的键集或状态码；`typecheck`（`mvn compile`）通过。
  - `npx openspec validate add-city-module --strict` 复跑：`Change 'add-city-module' is valid`，exit 0。
- [x] 3.3 MySQL 活库复验按实登记：活库 flyway 现仅 1..3（在册缺口），V6 与 V4/V5 同批待复验，MUST NOT 声称双向已验。（本变更只在 H2 上验证迁移语义）
- [x] 3.4 proposal 状态行改 `implemented` 并记批准方式（已改，原批准方式半句保留）；本 tasks 全部勾选带证据（本文件即为证）；写 `tasks/sessions/2026-12-17-add-city-module.md` 检查点（该文件由同树实例 14:58 首开，本轮以 §7 增量段续写而非覆盖）；**提交仍未做**——按 `land-posts-domain-code-after-auth-unit` 纪律等用户授权，且需先在同树停掉并发实例再取全量闸门证据。
