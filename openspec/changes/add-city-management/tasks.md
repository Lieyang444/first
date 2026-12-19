# Tasks — add-city-management

状态：**进行中**。清单按 `AGENTS.md` 规则 3 排序：§1 是失败测试，必须先实跑看到它红并记下红的理由，才允许进 §2 的实现。本单元的核心验收判据是「既有域的断言零修改全绿」——`PostApiHttpTest`、`PostViewKeySetTest`、`AuthSecurityConfigTest` 本单元 MUST NOT 改动；帖子域与认证域尚未入库，`git diff` 给不出证据，取证用 `stat -c '%y'` 的 mtime。

## §0 前置

- [ ] 0.1 记录实施前基线（未改 `src/` 时采集）：`mvn -o -f backend/pom.xml test` 的通过数、`npx openspec validate --all --strict` 的通过/失败数（既有两条 HEAD 侧失败逐字留档以便收尾比对）。本单元四件套入台账后 `--all` 的 items 总数应 +1，两条既有失败应保持原样。
- [ ] 0.2 复核规格保持判定：确认本单元对 `openspec/specs/` 既有能力零 MODIFIED（城市是新 capability，不触碰 posts/auth/ranking 的状态码与出参键集）。逐字比对 `openspec/attraction/attraction-guides.md` §3.2 的 `cities` 五列，确认 `V6` 的 `id`/`slug`/`name`/`created_at`/`updated_at` 列名、类型、宽度、唯一索引名 `uk_cities_slug` 与草稿一致。
- [ ] 0.3 核实两库可移植性前提（读 `V1`/`V3`/`V5` 头注逐条确认沿用）：`DATETIME(3) + CURRENT_TIMESTAMP(3)`、独立 `CREATE INDEX`、不用 `TIMESTAMP`、不用 CHECK/生成列/ENUM/外键；`TEXT` 列若 `NOT NULL` 默认值必须写 `DEFAULT ('')`（MySQL 错误 1101）——本表 `TEXT` 列全部可空、不给默认值，绕开该坑并写进迁移头注。确认 3307 活 MySQL 实例可用性，不可用则按既有做法登记「仅 H2 实测，MySQL 侧待活库复验」，MUST NOT 声称双向已验。
- [ ] 0.4 确认装配前提：读 `PostConfig:41-46` 关于「`Clock` 只能有一颗」的记载，确认 `CityConfig` 以参数注入复用 `RankingConfig#rankingClock`，MUST NOT 注册第二颗 `Clock` bean。

## §1 先写失败测试（RED）

- [ ] 1.1 迁移层：新增 `backend/src/test/java/com/example/app/city/CitySchemaMigrationTest.java`（照 `PostSchemaMigrationTest` 在 H2 `MODE=MySQL` 下实测）。判据：`cities` 可建；17 列逐列可指名插入与回读；`uk_cities_slug` 对同 slug 第二次插入抛重复键；`information_schema.indexes` 能查到 `uk_cities_slug`/`idx_cities_category`/`idx_cities_region`；`created_at` 由默认值生成非空；`latitude`/`longitude` 的 `DECIMAL(10,6)` 回读不带浮点尾差。MySQL 侧若活库可用另跑一次。
- [ ] 1.2 公开读 HTTP 测试：新增 `CityApiHttpTest.java`（`@SpringBootTest(RANDOM_PORT)` + JDK `HttpClient`，照 `PostApiHttpTest` 的 `send()` 范式，头为 null 时**不发**该头）。判据至少覆盖：匿名 `GET /api/cities` 回 200（**不是** 401/403，这条是安全链白名单的正证）且体是裸数组；`?category=` 命中与不命中（后者 200 `[]`，非 404）；`?region=` 与 `?category=` 组合；`?limit=2` 生效；`?limit=51`/`?limit=0`/`?limit=abc` 三例回 422 且体键序逐字 `["error","detail"]`、`error` 为 `INVALID_PAYLOAD`；`GET /api/cities/{slug}` 未知 slug 回 404 且 `error` 为 `CITY_NOT_FOUND`；列表按 `id` 升序；`GET /api/cities/categories` 匿名 200 且 `{category,cityCount}` 计数精确；**该路径不被 `{slug}` 模板吃掉**（存在一座 slug 恰为其它值的城市时仍返回分类清单）。
- [ ] 1.3 管理写 HTTP 测试：新增 `CityAdminApiHttpTest.java`。判据：无 `X-Admin-Token` 的 `POST` 回 401 且库内城市数不变（fail-closed 正证）；带令牌 `POST` 回 201 且响应体是 17 键详情；重复 slug 回 409 且 `error` 为 `CITY_SLUG_TAKEN`；`name` 空回 422 `INVALID_NAME`、`latitude=91` 回 422 `INVALID_COORDINATE`、只给 `longitude` 回 422 `INVALID_COORDINATE`、`coverUrl="ftp://x"` 回 422 `INVALID_URL`、`slug="categories"` 回 422 `INVALID_SLUG`、请求体含未知字段回 422 `INVALID_PAYLOAD`；`PUT` 成功整体替换且 `slug`/`createdAt` 不变、`updatedAt` 变新；`PUT` 体含 `slug` 回 422；`PUT` 未知 slug 回 404；`detail` MUST NOT 回显提交的原始值（用含 `<script>` 的 name 断言响应体不含该串）。
- [ ] 1.4 键集锁：新增 `CityViewKeySetTest.java`（照 `PostViewKeySetTest`，期望键序**从需求字段总表独立重抄**，MUST NOT 从 `CityViews` 派生）。覆盖四个出参形状（列表元素 9 键 / 详情 17 键 / 分类元素 2 键 / 错误体 2 键）与三种失败形状；断言全空城市与全填城市的键序逐项相同（锁「不挂 `NON_NULL`」）；断言响应键集合不含 `history` 于列表元素、不含任何 snake_case 键。
- [ ] 1.5 规则与端口单元测试：`CityRulesTest.java`（slug 归一化边界：首尾空白、连续空白、大写、长度 80/81、首尾 `-`、保留字；坐标边界 `-90`/`90`/`91`；URL 前缀；码点上限用 emoji 测而不用 `length()`）、`CityDirectoryTest.java`（`exists` 真假、批量解析单条 SQL、空集合不发 SQL、不存在的 id 不抛异常）、`CityServiceTest.java`（用仓内内存假仓储范式，锁 `CITY_NOT_FOUND`/`CITY_SLUG_TAKEN` 判定与 `updated_at` 显式写入）。
- [ ] 1.6 实跑并记录失败：`mvn -o -f backend/pom.xml test -Dtest='City*'`，贴出红灯输出与失败原因（预期：新增类型不存在导致 test 源编译失败）。这是本单元第一手红灯证据，未记录不得进 §2。

## §2 迁移与后端实现（GREEN）

- [ ] 2.1 新增 `backend/src/main/resources/db/migration/V6__city_module.sql`：`CREATE TABLE cities`（17 列，定义见 design D-2）+ `uk_cities_slug` 列内唯一 + 独立 `CREATE INDEX idx_cities_category`、`idx_cities_region`。头注逐条写明：为什么 `id`/`slug`/`name`/两个时刻逐字对齐景点草稿 §3.2（草稿未来落地时该段可整段删除并引用本能力）、为什么不建外键（引用方 `attractions` 不存在，所有权不在本域）、为什么不建 CHECK（两库行为不一致，校验在应用层）、为什么 `TEXT` 可空不给默认值（MySQL 1101）、为什么坐标用 `DECIMAL(10,6)` 不用 `DOUBLE`（跨库无二进制尾差）、为什么 `updated_at` 不写 `ON UPDATE`（写路径显式带时刻，沿用 V3 口径）。只增不改，MUST NOT 触碰 V1 的 `spot`/`guide` 占位表，MUST NOT 插 seed 数据。
- [ ] 2.2 领域与规则：`City`（领域 record，登记进守卫 `FORBIDDEN`）、`CityRules`（`LIMIT_MIN=1`/`LIMIT_MAX=50`/`LIMIT_DEFAULT=20` 三个常量各只有一处出处；`RESERVED_SLUGS=Set.of("categories")`；slug 归一化与校验；列宽码点上限；坐标与 URL 校验；`CityFieldException`）、`CityIssue`（枚举，状态码单一出处，照 `AuthIssue` 范式，取值见 design D-3 表）、`CityExceptionWithSlug`（携带 slug，供 advice 出 `detail`）。
- [ ] 2.3 仓储：`CityRepository` 端口 + `JdbcCityRepository`（`LIMIT` 手工拼接前已经过程式解析、不接原始串；**MUST NOT `SELECT *`**；MUST NOT 用 `NamedParameterJdbcTemplate`（仓内 0 处先例）；插入后指名回读 `created_at`；每条 UPDATE 的 SET 清单显式含 `updated_at`；`list` 用 `ORDER BY id ASC` 并把「不用 name 排序」的跨库 collation 理由写进注释；`categories()` 用 `GROUP BY category ORDER BY category`）。
- [ ] 2.4 服务与跨域端口：`CityService`（公开读列表/详情/分类 + 管理写创建/整体替换；slug 唯一性靠捕获 `DuplicateKeyException` 转 `CITY_SLUG_TAKEN`，MUST NOT 先查再插）、`CityDirectory` 接口（`exists(long)` / `findRefs(Collection<Long>)`）+ `JdbcCityDirectory`（单条 `WHERE id IN (...)`；空集合不发 SQL；不抛 404）、`CityRef`（登记进守卫 `FORBIDDEN`）。类注写明它是只读端口，先例是 `post` 域 `PostAuthorDirectory`。
- [ ] 2.5 出参：`CityViews`（`SummaryView` 9 键 / `DetailView` 17 键 / `CategoryView` 2 键，键序见 design D-11；MUST NOT 挂 `@JsonInclude(NON_NULL)`；wire 键 camelCase），错误体 `CityError(String error, String detail)`。
- [ ] 2.6 控制器与建议器：`CityController`（`GET /api/cities`、`GET /api/cities/categories`、`GET /api/cities/{slug}`；`limit` 以原始 `String` 取出后交 `CityRules` 解析）、`CityAdminController`（`GET`/`POST /api/admin/cities`、`PUT /api/admin/cities/{slug}`）、`CityApiAdvice`（**域内自己的** `@RestControllerAdvice(basePackages="com.example.app.city")`，MUST NOT 复用他域 advice；MUST NOT 出现字面量状态码，一律取自 `CityIssue`；`CityFieldException` → 422，`DuplicateKey` 与 not-found 在 advice 之前的服务层已转成异常）。
- [ ] 2.7 装配：`CityConfig`（`@Configuration(proxyBeanMethods = false)`，显式 `@Bean` 注册仓储/服务/目录；`Clock` 以参数注入复用 `RankingConfig#rankingClock` 那颗，MUST NOT 注册第二颗）。

## §3 登记与契约

- [ ] 3.1 安全链白名单：`auth/AuthSecurityConfig.java` 新增 `CITY_ENDPOINT_PATHS = {"/api/cities", "/api/cities/*"}` 与链体一行 `.requestMatchers(CITY_ENDPOINT_PATHS).permitAll()`。注释须写明 `*` 不跨 `/`，因此未来 `/api/cities/{slug}/attractions` MUST 另加一行、不得靠通配默认公开。MUST NOT 改 `AuthSecurityConfigTest` 既有断言，MUST NOT 新增认证过滤器或 CORS 配置。
- [ ] 3.2 响应面守卫：`test/.../guard/ResponseSurfaceArchitectureTest.java` 的 `ALLOWED_BY_PACKAGE` 登记 `com.example.app.city`（覆盖 `CityViews` 三件出参与 `CityError`），`FORBIDDEN` 登记 `City`、`CityRef`。MUST NOT 动 `NESTED_MAP_EXEMPTIONS` 或任何「豁免面恰为 N 件」的断言（本域错误体是两键扁平形状，不需要嵌套 Map 豁免）。
- [ ] 3.3 契约：新增 `contracts/cities.openapi.yaml`，六个端点（三条公开读 + 三条管理写）逐端点给出参数、状态码与 schema；错误 schema 复用 `{error, detail}` 两键形状；`limit` 的 `minimum:1 maximum:50 default:20` 与 `CityRules` 常量对齐。

## §4 验证与收尾

- [ ] 4.1 后端全量：`mvn -o -f backend/pom.xml test` 全绿，记录 `Tests run` 通过数与相对基线的增量。既有 `PostApiHttpTest`/`PostViewKeySetTest`/`AuthSecurityConfigTest` 用 `stat -c '%y'` mtime 佐证零修改。
- [ ] 4.2 `make verify` 退出码 0；`make healthcheck` 无新增 WARN/FAIL；`npx openspec validate --all --strict` 本变更通过且既有两条失败原样。
- [ ] 4.3 Scenario 逐条对账：`specs/city/spec.md` 每条 Scenario 指向一个具体测试方法，逐条登记（写不出对应用例的 Scenario 说明规格没写清楚，改写而不是删证据）。
- [ ] 4.4 会话检查点：新增 `tasks/sessions/2026-12-17-add-city-management.md`，登记基线数、红灯证据、TDD 实际顺序偏差（如有）、MySQL 侧是否实测、移交项（`GET /api/cities/{slug}/attractions` 待景点域、删除端点待景点引用、`AuthSecurityConfig` 那行子资源白名单待补）。台账：`tasks/backlog.md` 增「城市模块（add-city-management 移交项）」新节。
