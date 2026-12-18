# Proposal

状态：implemented（批准方式：用户在会话内直接下达「开发城市模块后端」并追加「请继续」，即视为批准实施；提交仍另行取得授权，截至本行落地尚未提交）。city 域定向套件 48 例全绿、契约已锁哈希、守卫登记经变异检查证明承重；`make verify` 域内绿、全仓尚有 6 条 post/ranking 域在册失败（已逐条确权为非本变更引入，证据见 tasks §3.2）。

## Why

景点域（`openspec/attraction/attraction-guides.md`）已经把「城市」定为整棵实体树的根：`cities 1 ──< N attractions 1 ──< N attraction_guides`，景点列表按城市浏览（US-3）、详情页要展示所属城市（US-1），而 `attractions.city_id` 指向的 `cities` 表**在任何迁移里都不存在**——V1 只留下 `spot`/`guide` 两张占位表，`research_report_wanderchina_attractions.md` §P-1 把「双真相/缺表」列为景点域动工前的承重前置。景点模块动工前必须先有城市这张表与它的公开读出口，否则 `city_id` 无处可指、按城市筛选无从谈起。

第二个动因是字段口径。指南 §3.2 为 `cities` 只定了最小四列（`id/slug/name` + 时间戳），够 join 不够「管理城市数据」：一个旅游站的城市的**基础信息、地理位置、文化描述、媒体资源、实用信息**五组字段今天没有任何一处定义。本变更一次把口径定齐，避免景点域、内容域日后各改各的表。

## What Changes

- **新表 `cities`（`V6__city_module.sql`）**：主键 `BIGINT AUTO_INCREMENT`；`slug` 唯一索引 `uk_cities_slug`；`category VARCHAR(40) NOT NULL` 为分类筛选轴，配 `idx_cities_category (category, slug)`。字段分五组（属性总表见 delta spec「城市数据模型」）：基础信息（`slug/name/name_en/category/summary`）、地理位置（`province/latitude/longitude/timezone`）、文化描述（`description/highlights_json`）、媒体资源（`cover_url/gallery_json/video_url`）、实用信息（`best_season/transport_note/tips_json`）+ 公共两列。三个 `*_json` 列按在册纪律用 `TEXT NOT NULL DEFAULT ('[]')`（V3 `content`/`tags_json` 的表达式默认值写法），只展示不筛选，应用层序列化；**不使用 MySQL JSON 列类型**（H2 兼容性零先例，`research_report_wanderchina_attractions.md` §1.4 裁决）。
- **新域包 `com.example.app.city`**（文件族照 `task`/`post` 登记命名）：`CityController`、`CityApiAdvice`、`CityService`、`CityRepository`/`JdbcCityRepository`、`CityViews`、`CityError`、`CityIssue`（状态码×错误码单一出处）、`CityRejectException`、`City`（领域对象）、`CityCategory`（封闭枚举，DDL 无 CHECK、读取时守）、`CityConfig`（显式 `@Bean` 装配）。
- **两条公开读端点**（契约先行 `contracts/city.openapi.yaml`）：
  - `GET /api/cities`：列表，`{items:[CitySummary]}` 外壳；`category` 分类筛选（枚举外值 422 `UNKNOWN_CATEGORY`）；`limit` 以原始字符串手解，`LIMIT_MIN=1`/`LIMIT_MAX=50`/`LIMIT_DEFAULT=20`（指南 §7 口径），非数字或越界 422 `INVALID_PAYLOAD`；按 `slug` 升序；空列表返回空 `items` 不是 404。
  - `GET /api/cities/{slug}`：详情全字段视图；未知 slug 404 `CITY_NOT_FOUND`（格式非法并入同一 404，不产生第二种失败）。
- **安全链登记**：`AuthSecurityConfig.PRE_EXISTING_PUBLIC_PATHS` 增 `/api/cities`、`/api/cities/*` 两条窄口径（api-conventions §7 纪律：新公开端点必须点名进 allowlist）。
- **守卫登记**：`ResponseSurfaceArchitectureTest.ALLOWED_BY_PACKAGE` 登记 `com.example.app.city` 四件出参；`FORBIDDEN` 预登记领域对象 `City`/`CityCategory`（照 `Post`/`PostStatus`「新域落地时先登记」先例，把「领域当出参」堵在门口）。
- **关联锚点**：`cities` 表与 `CityRepository` 是「城市归属」的唯一真值；景点域未来的 `attractions.city_id` 按仓规**不建库级外键**（database-conventions §3），由 `uk_cities_slug` + `idx_cities_category` + 应用层存在性校验支撑。本变更不出任何景点端点。

## Capabilities

- `cities`（新建）：城市目录的公开读出口与数据模型权威。

## Impact

- 依赖：无在途变更依赖；与 `add-post-list-stats-and-pagination` 只共享「V 版本号取实查后下一个」这一条纪律——实查 `db/migration/` 现有 V1..V5，本变更取 **V6**。`research_report_wanderchina_attractions.md` §1.4 曾建议景点域取 V6，该建议非在途变更，随本变更落号顺延为 V7+。
- 对景点域的供给（2026-12-17 补记，由 `add-attractions-module` 登记）：`V6__city_module.sql` 已落库，`attractions.city_id` 从此有了可校验存在性的目标，`uk_cities_slug` 是城市归属的唯一真防线。**这直接解掉了 `research_report_wanderchina_attractions.md` §P-1 的「`cities` 表在任何迁移里都不存在」那条前置**——景点域 MUST NOT 再自建任何 cities 表或锚点表，只 join 与按 id 校验存在性。本变更自己的两条公开读端点、守卫登记与 Out of Scope 不因这条补记改变。
- 牵动文件：`backend/src/main/resources/db/migration/`（新增 V6）、`AuthSecurityConfig.java`（两行）、`ResponseSurfaceArchitectureTest.java`（两处登记）、`contracts/`（新增 `city.openapi.yaml`）。不触碰 `posts`/`spot`/`guide`/`recommend_slots` 任何既有表与视图，不牵动任何在册 wire 金标。
- 前端零改动：本变更无消费方，BFF 路由随未来城市页面另行交付。
- MySQL 活库：活库 flyway 现仅 1..3（backlog 在册缺口），V4/V5 本就未上活库，V6 随同批次复验，口径与 `add-post-engagement` 检查点 §4 相同（仅 H2 实测，MySQL 侧待复验，不声称双向已验）。
- 提交状态：后端工作树现存未提交的 auth/post 代码（backlog `land-posts-domain-code-after-auth-unit` 阻塞），本变更代码同树落位、随同批次取得提交授权。

## Out of Scope

- **写侧/管理端 CRUD**（`/api/admin/cities` 及鉴权语义）：已登记在 attraction 指南 §7 的读浏览单元，另立变更；本单元数据由 SQL 直接维护（与 V1 占位表同一现状）。
- **`GET /api/cities/{slug}/attractions`**：依赖 `attractions` 表，属景点域单元；本单元只交付它要 join 的锚点。
- 标签（`tags`）与搜索、offset 分页：指南明确「无搜索、无 offset 分页」，列表量控只有 `limit`。
- 城市封面图注入/CDN 口径、i18n 文案链：不碰前端。
