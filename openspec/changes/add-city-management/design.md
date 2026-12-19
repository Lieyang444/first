# design — add-city-management

## 方案概述

城市立为独立 capability：`V6` 建 `cities` 表（景点草稿 §3.2 五列逐字保留 + 四组业务字段 + `category` 筛选列），`com.example.app.city` 包按 `post`/`ranking` 两个较新域的手法落地——`JdbcTemplate` + 手写 RowMapper、出参全部是 `CityViews` 内嵌 record、错误映射走域内 `CityApiAdvice`、状态码单一出处是域内枚举 `CityIssue`、装配集中在 `CityConfig` 显式 `@Bean`。公开读三条、管理写三条，另出一条跨域读端口 `CityDirectory` 供景点域接入。

## 关键决策

### D-1 两个稳定标识：`slug` 对外、`id` 对内

需求要"编号"，景点草稿要 `/api/cities/{slug}`，`attractions` 要 `city_id`。三处口径不合流就会有两套编号互相翻译。裁决：**`slug` 是唯一对外标识**（URL 安全、可读、`uk_cities_slug` 兜唯一性），**`id` 是唯一对内标识**（`attractions.city_id` 指向它，对齐草稿 §3.1 的 `idx_attractions_city_active`）。两者都出现在每一条读响应里，所以景点侧两条接入路径（按 slug 拼链接、按 id 存指针）都不必等第二次变更。

备选与否决：只用 `id`（对外暴露自增序号，可枚举、改名即断链）；只用 `slug` 当外键（`VARCHAR(80)` 做关联列，草稿 §3.1 那条复合索引宽度立刻失控）。

`slug` 规则：`[a-z0-9][a-z0-9-]{1,79}`，输入去首尾空白后转小写、内部空白折成单个 `-`；`categories` 是保留字（D-5）。

### D-2 列定义：草稿五列逐字不动，其余按需求四组增列

| 组 | 列 | 类型 | 约束与责任 |
| --- | --- | --- | --- |
| 基础 | `id` | `BIGINT` | `AUTO_INCREMENT PRIMARY KEY`；对内标识 |
| 基础（编号） | `slug` | `VARCHAR(80)` | `NOT NULL`，`uk_cities_slug`；对外标识 |
| 基础 | `name` | `VARCHAR(80)` | `NOT NULL` |
| 分类 | `category` | `VARCHAR(40)` | `NOT NULL`，`idx_cities_category`；筛选维度 |
| 地理 | `region` | `VARCHAR(60)` | 可空，`idx_cities_region` |
| 地理 | `latitude` | `DECIMAL(10,6)` | 可空，`-90..90` |
| 地理 | `longitude` | `DECIMAL(10,6)` | 可空，`-180..180` |
| 文化 | `summary` | `VARCHAR(280)` | 可空；列表卡片摘要（宽度取草稿 §3.2 `attractions.summary` 同值） |
| 文化 | `history` | `TEXT` | 可空，应用层上限 4000 码点 |
| 文化 | `features` | `TEXT` | 可空，应用层上限 2000 码点 |
| 媒体 | `cover_url` | `VARCHAR(512)` | 可空，`http(s)://` |
| 媒体 | `video_url` | `VARCHAR(512)` | 可空，`http(s)://` |
| 实用 | `transport` | `VARCHAR(500)` | 可空 |
| 实用 | `opening_hours` | `VARCHAR(160)` | 可空 |
| 实用 | `best_time` | `VARCHAR(120)` | 可空 |
| 公共 | `created_at` | `DATETIME(3)` | `NOT NULL DEFAULT CURRENT_TIMESTAMP(3)`，插入后指名回读 |
| 公共 | `updated_at` | `DATETIME(3)` | `NOT NULL`，每条 UPDATE 的 SET 清单显式传入 |

三点说明：

- **`TEXT` 列写成可空、不给默认值。** MySQL 拒绝 `TEXT` 的字面量默认值（错误 1101，`V3` 实测在册），表达式默认值 `DEFAULT ('')` 是"NOT NULL 且有默认"这个组合的唯一解；本表没有那个组合需求，可空 + 应用层把空白归一成 `null` 更诚实：`null` 是"没填"，`''` 是"填了个空"，而消费侧要区分这两态（D-11）。
- **坐标用 `DECIMAL(10,6)` 不用 `DOUBLE`。** 6 位小数≈0.11 m，够城市级定位；定点数在两库比较与回读都不带二进制浮点尾差，`CityRules` 的区间校验才有确定语义。
- **`category` 是 `NOT NULL`。** 一个没有分类的城市会让 `idx_cities_category` 的部分索引路径与"分类枚举出口"同时出洞（它读的是 `DISTINCT category`，`NULL` 不进 DISTINCT 结果，那这座城市就从可筛选面上消失了）。

### D-3 错误体只有一个形状，状态码只从 `CityIssue` 出

全部失败响应都是 `CityError(String error, String detail)` 序列化出的 `{ "error": ..., "detail": ... }`，与 `post`/`ranking` 两域完全同形，前端一处适配即可。状态码的**唯一**出处是 `CityIssue` 枚举常量，控制器与 `CityApiAdvice` 都不写字面量数字。

| `error` | HTTP | 触发 |
| --- | --- | --- |
| `INVALID_PAYLOAD` | 422 | 请求体不是 JSON 对象，或出现未知字段 |
| `INVALID_SLUG` | 422 | slug 空/超长/含 `[a-z0-9-]` 之外字符/首尾是 `-`/为保留字 `categories` |
| `INVALID_NAME` | 422 | name 去空白后为空或超 80 码点 |
| `INVALID_SUMMARY` | 422 | summary 超 280 码点 |
| `INVALID_CATEGORY` | 422 | category 为空或超 40 码点 |
| `INVALID_REGION` | 422 | region 超 60 码点 |
| `INVALID_COORDINATE` | 422 | 纬度不在 `-90..90`、经度不在 `-180..180`，或只给其一 |
| `INVALID_URL` | 422 | cover_url/video_url 非 `http(s)://` 开头或超 512 码点 |
| `INVALID_TEXT` | 422 | `history` 超 4000 或 `features` 超 2000 码点，或其余可选字符串超列宽 |
| `CITY_SLUG_TAKEN` | 409 | POST 时 slug 已存在 |
| `CITY_NOT_FOUND` | 404 | slug 不存在（读与 PUT 共用） |

三条实现约束：**遇首个非法字段即抛出**（不聚合字段错误，因此不引入 `{errors:{字段:消息}}` 这种嵌套 Map 形状，`ResponseSurfaceArchitectureTest` 的 `NESTED_MAP_EXEMPTIONS` 无需登记新条目）；`detail` 只说哪个字段不合法与期望形状，**不回显用户提交的值**（避免把注入内容原样反射回响应）；唯一性冲突依赖 `uk_cities_slug` 捕获 `DuplicateKeyException` 转 409，而不是"先查再插"——后者在并发下必漏。

### D-4 列表返回裸数组，`limit` 手写解析

`GET /api/cities` 成功体是**裸 JSON 数组**（无信封，符合"成功体=资源本身"），每项是 `CitySummaryView`。`limit` 以 `String` 原样取出后手工解析：缺省 20，须为整数且落在 `LIMIT_MIN=1..LIMIT_MAX=50`，越界或非数字 → 422 `INVALID_PAYLOAD`。仓内没有分页组件，也不引入 offset：筛选参数只有 `category` 与 `region`，两者可组合，全部走索引。

空结果返回 `200 []`，**绝不 404**。这条对"筛选"语义是必需的：一个还没有 coastal 城市的站点，`?category=coastal` 的空数组是正确答案；未知分类同理返回空数组而不是 404，否则"分类是否存在"这条信息就从不存在的表里泄露进了状态码。

### D-5 `category` 是归一化自由文本，另开一条枚举出口

不建 `categories` 表、不用 ENUM：分类集合会随内容演进而需求里没有"分类也要 CRUD"。`category` 存归一化后的自由文本（去首尾空白、`toLowerCase(Locale.ROOT)`、内部空白折单个 `-`，`VARCHAR(40)`），因此 `GET /api/cities/categories` 用一条 `SELECT category, COUNT(*) ... GROUP BY category ORDER BY category` 就能给出前端筛选器的全部数据，出参 `CityCategoryView(String category, long cityCount)`。

这条端点的路径与 `GET /api/cities/{slug}` 冲突由**字面量优先**解决：Spring 的路径匹配里 `/api/cities/categories` 比模板 `/api/cities/{slug}` 更具体，会先匹配到字面量；同时在 `CityRules.RESERVED_SLUGS` 里把 `categories` 设为保留字，保证不会出现一座 slug 真叫 `categories` 的城市被这条路由永久遮蔽。

### D-6 排序固定 `ORDER BY id ASC`

不暴露 `sort` 参数，列表与分类聚合外的所有读都按 `id ASC`。理由是跨引擎确定性：`name` 是中文，MySQL 8 默认 `utf8mb4_0900_ai_ci` 与 H2 `MODE=MySQL` 的排序规则不等价，按 `name` 排序会在"本地 H2 绿、MySQL 红"之间来回摇摆，而 `make verify` 要求两引擎同时通过。`id ASC` 同时给了分页式追加一个稳定前缀（将来加分页不必先改排序）。这条理由必须留在仓库注释里，否则后人会当成"忘了做排序功能"。

### D-7 不做删除端点

DELETE 的语义取决于"有景点引用这座城市时怎么办"（拒绝删、级联删还是软删），而景点域还不存在。现在定任何一种都是拿不存在的约束做决定，且一旦公开就成契约。故本变更只提供 `POST`（创建）与 `PUT`（整体替换），删除留到有景点引用之后由独立变更定义——`uk_cities_slug` 与 `attractions.city_id` 都在，届时不必改表。

### D-8 跨域读端口 `CityDirectory`

需求要"便于后续景点模块关联调用"。参照 `post` 域的 `PostAuthorDirectory` 手法，出一个 Java 接口而不是让景点域直接注入 `JdbcTemplate` 查 `cities`：

```java
public interface CityDirectory {
    boolean exists(long id);
    Map<Long, CityRef> findRefs(Collection<Long> ids);
}
```

`CityRef(long id, String slug, String name)` 是最小引用，让景点列表一次批量解析出 `city_name` 而不成 N+1 查询。两个方法都不抛 404——"不存在"时 `exists` 返回 `false`、`findRefs` 的 map 里缺那个键，具体报什么错误码由调用方（景点域）自己决定，端口只回答"有没有 / 是什么"。`findRefs` 对空入参直接返回空 map 不发 SQL。跨域引用不建库级外键（草稿 §3.1 未建，仓内也无外键先例），存在性校验在应用层做。

### D-9 媒体只有 `cover_url` 与 `video_url` 两列

需求要"图片、视频链接"。不建 `city_media` 附表：多图需要排序、类型、alt 文本，是一整套自己的 CRUD 契约，而需求只给了"链接"。两列都按 `VARCHAR(512)` + 应用层 `http(s)://` 前缀校验处理，未填时键仍在、值为 `null`（D-11）。将来要多图时新增 `city_media` 表并保留 `cover_url` 作为封面指针即可，不需迁移这两列的语义。

### D-10 管理端点复用 `AdminAuthFilter`，无 token 即 fail-closed

`POST /api/admin/cities` 与 `PUT /api/admin/cities/{slug}` 落在 `/api/admin/*`，该前缀已在 `AdminAuthFilter` 注册，因此**不新增任何安全配置**：filter 链零改动，`homepage.admin.api-token` 未配置时按既有行为全部 401（fail-closed），不出现"忘了配 token 结果城市能被匿名改写"。公开读的三条路径靠 `AuthSecurityConfig` 白名单放行（见下）。`PUT` 不允许改 `slug`——它是对外标识，改名属于换城市；请求体里出现 `slug` 按"未知字段"处理成 422。

### D-11 出参键集恒定，不给任何视图挂 `@JsonInclude(NON_NULL)`

照 `PostViews` 的在册否决（"可为 null"不等于"可省略"，键必须恒在，消费侧卡面无条件读）：本域三档出参的键集与键序都是**固定契约**，缺值输出 `null` 而不是删键。字段名用 camelCase，与 `post`/`ranking` 两域一致（景点草稿只规定列名是 snake_case，未规定线上 JSON 命名，不构成冲突）。

| 视图 | 用途 | 键（序即线上序） |
| --- | --- | --- |
| `CitySummaryView` | `GET /api/cities` 元素 | `id, slug, name, category, region, latitude, longitude, summary, coverUrl`（9 键） |
| `CityDetailView` | 详情、POST 201、PUT 200、管理列表元素 | `id, slug, name, category, region, latitude, longitude, summary, history, features, coverUrl, videoUrl, transport, openingHours, bestTime, createdAt, updatedAt`（17 键） |
| `CityCategoryView` | `GET /api/cities/categories` 元素 | `category, cityCount`（2 键） |

三个视图的键序同源于 D-2 那张列总表的分组顺序（标识 → 基础 → 分类/地理 → 文化 → 媒体 → 实用 → 时刻），所以 `CitySummaryView` 的九键是 `CityDetailView` 十七键的**保序前缀加 `coverUrl` 提前**——提前它是因为卡片要图。这条"保序"关系由 `CityViewKeySetTest` 用两份**独立重抄**的清单钉住，不从 `CityViews` 派生期望值（照 `PostViewKeySetTest` 的在册手法：让被测类型自己声明"我该有哪些键"是自我论证）。

`slug` 与 `id` 同进两个视图，是 D-1 双标识在出参上的兑现；`createdAt`/`updatedAt` 序列化为 ISO-8601 本地日期时间串（与 `post` 域同）。

## 安全链与守卫登记（改动清单）

`AuthSecurityConfig` 新增常量与一行链体：

```java
private static final String[] CITY_ENDPOINT_PATHS = { "/api/cities", "/api/cities/*" };
// 链体：.requestMatchers(CITY_ENDPOINT_PATHS).permitAll()
```

`/api/cities/*` 的单星号**不跨 `/`**，所以将来 `GET /api/cities/{slug}/attractions` 不会被这条放行，必须补一行——这是刻意的：届时那条端点的鉴权口径要单独确认，不能靠通配符默认公开。

`ResponseSurfaceArchitectureTest.ALLOWED_BY_PACKAGE` 登记 `com.example.app.city`（覆盖 `CityViews` 全部出参 record 与 `CityError`）；`FORBIDDEN` 预登记 `City` 与 `CityRef`，防止实体类直接从控制器漏出去。`Map.of` 键数断言当前 7 对，加本域后 8 对仍在安全区。

## 迁移与回滚

`V6__city_module.sql` 只做一件事：`CREATE TABLE cities` + 两条二级索引（`uk_cities_slug` 在列定义内，`idx_cities_category`、`idx_cities_region` 独立 `CREATE INDEX`）。全 DDL 只用 MySQL 8 与 H2 `MODE=MySQL` 都接受的语法：`BIGINT AUTO_INCREMENT PRIMARY KEY`、`DATETIME(3)`、`TEXT`、`DECIMAL(10,6)`、表级 `ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`（对齐 `V3` 写法）。只增不改，不触碰 V1 的 `spot`/`guide` 占位表，不插 seed 数据（seed 会让"空数组"契约在测试环境不可复现）。

回滚 = `DROP TABLE cities`，无数据依赖（本变更没有任何表引用 `cities`），`Flyway clean` 或手工 drop 都干净。

## 明确不做

不用 JPA/Hibernate 与任何 ORM 基类（仓内只有 `JdbcTemplate`）；不用 `NamedParameterJdbcTemplate`（仓内 0 处先例）；不 `SELECT *`（RowMapper 逐列名读）；不加 `CHECK`/`ENUM`/`FOREIGN KEY`（两库行为不一致，校验口径统一在应用层）；不加 `@Valid`/`starter-validation`（手写校验是仓库既定）；不实现 `GET /api/cities/{slug}/attractions`（属景点域，本变更只备好 `CityDirectory`）；不自写认证过滤器、不配 CORS；不新增分页组件。

