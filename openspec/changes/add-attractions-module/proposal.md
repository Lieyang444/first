# Proposal

状态：propose（批准方式：用户在会话内直接下达「开发景点模块后端」并给出字段清单与三类接口，即视为批准实施；提交另行取得授权）

## Why

`research_report_wanderchina_attractions.md` §P-1 把「`spot` 占位表与 `attractions` 双真相」「`cities` 表在任何迁移里都不存在」列为景点域动工前的两条承重前置。本单元开工前的实查是：`V1__homepage_aggregation.sql:35-40` 的 `spot` 只有四列、后端 `src/main/java` 无任何 city 包。

**动工当天两条前置各推进了一半，本提案据此校正（复核于 2026-12-17）**：`cities` 表已由并发落盘的 `V6__city_module.sql` 建成（`slug VARCHAR(80) NOT NULL` + `uk_cities_slug` + `idx_cities_category`，完整五组字段），但**城市域的 main 代码仍为零**——`src/main/java/com/example/app/city/` 不存在，只有五个红灯测试文件（`CitySchemaMigrationTest`/`CityServiceTest`/`CityApiHttpTest`/`CityViewKeySetTest`/`CityRows`）。所以本单元的口径是：**join 与按 id 校验存在性都直接落到 `cities` 这张表的一条 SQL 上，MUST NOT 依赖尚不存在的 `CityRepository`**；这不算抢城市域的真相，本单元对它只读 `id/slug/name` 三列。另一半前置未动：`spot` 仍是首页榜单唯一真值源，而且 `V7__spot_rating_favorites.sql:14-15` 又给它加了 `rating DECIMAL(2,1) NOT NULL DEFAULT 0.0` 与 `favorite_count BIGINT NOT NULL DEFAULT 0`——**双真相从「一张占位表」升级为「两套景点评分与收藏真值」**，本单元的 D-1 与 backlog `reconcile-spot-with-attraction` 因此更承重，不是更轻。

本变更按用户给定的字段清单（`name` 必填、`nameZh`、`description`、`coverImage`、`gallery`、`tags`、`cityId` 必填、`status`）与三类接口（列表含分页/按城市筛选/排序、按 ID 详情、按评分/热度/收藏数 Top N）交付景点域的读出口与两张互动真值表，使「按城市浏览景点」这件事第一次在仓库里可查、可测、可扩展。

## What Changes

- **两张迁移**（初稿是三张、含一张 `cities` 锚点表；`V6__city_module.sql` 并发落盘后锚点已无必要，见上方校正说明与 design 实测事实 10）：
  - `V8__attraction_module.sql`：`attraction` 主表 + `attraction_post` 多对多关联表（复合主键、无库级外键）+ 两条列表索引。
  - `V9__attraction_engagement_tables.sql`：`attraction_rating`（一人一景点一分可改，含 `updated_at`）与 `attraction_bookmark`（只插只删，仅 `created_at`）。
  - **取号纪律**：V6/V7 已被并发单元占用，本单元取 V8/V9，且 MUST 在每次写盘前重查目录——同一天里已有两个单元在抢号；若 V8 被占则整体顺延，MUST NOT 复用别人的号，也 MUST NOT 改别人文件腾号。
- **新域包 `com.example.app.attraction`**，文件族照 `post` 域登记命名：`AttractionController`、`AttractionAdminController`、`AttractionApiAdvice`、`AttractionService`、`AttractionRepository`/`JdbcAttractionRepository`、`AttractionViews`、`AttractionRules`、`AttractionSort`、`AttractionRankingBy`、`AttractionCursor`、`AttractionListQuery`、`Attraction`、`AttractionStatus`、`AttractionReject`（状态码×错误码单一出处）、`AttractionFieldException`、`AttractionNotFoundException`、`AttractionConfig`。
- **九条端点，三面分档**（契约先行，新增 `contracts/attractions.openapi.yaml`）：
  - 公开读：`GET /api/attractions`（`pageSize`/`offset`|`cursor`/`cityId`/`sort`）、`GET /api/attractions/{id}`、`GET /api/attractions/ranking`（`by=rating|popularity|bookmark` + `limit`）。
  - 凭据写：`PUT`/`DELETE /api/attractions/{id}/rating`、`PUT`/`DELETE /api/attractions/{id}/bookmark`。
  - 管理写（`X-Admin-Token`）：`POST /api/admin/attractions`、`PUT /api/admin/attractions/{id}`、`PUT`/`DELETE /api/admin/attractions/{id}/posts/{postId}`（关联表维护）。
- **安全链登记**：`AuthSecurityConfig` 新增 `ATTRACTION_ENDPOINT_PATHS` 一组公开读路径；管理写面天然落在既有 `SERVLET_GUARDED_PATHS` 的 `/api/admin/**` 之内，安全链对该面零改动。
- **守卫登记**：`ResponseSurfaceArchitectureTest.ALLOWED_BY_PACKAGE` 追加 `com.example.app.attraction` 一件（第 8 对，`Map.of` 上限 10 对之内）；`FORBIDDEN` 预登记领域对象 `Attraction`/`AttractionStatus`。
- **关联锚点**：`attraction_post` 是景点↔帖子唯一真值；`cities` 是城市归属唯一真值。本单元不出任何城市端点。

## Capabilities

- `attractions`（新建）：景点目录的公开读出口、景点互动（评分/收藏）真值、景点与帖子的关联维护。

## Impact

- 依赖：~~`V6` 抢在 `add-city-module` 之前落一张最小锚点表~~ **该依赖已作废**——`V6__city_module.sql` 由 city 单元自己完整落盘，本单元无需也不得再建 cities 表，读面直接只读它的 `id/slug/name`（详见 design 实测事实 10 与 D-3）；与 `add-post-list-stats-and-pagination` 只共享「V 号取实查后下一个」与「分页参数手解」两条纪律，不触碰 `posts` 表与 posts 契约。
- 牵动文件：`backend/src/main/resources/db/migration/`（新增 V8/V9 两个文件，V6/V7 是并发单元名下、本单元不动）、`AuthSecurityConfig.java`（一组路径）、`ResponseSurfaceArchitectureTest.java`（两处登记）、`contracts/attractions.openapi.yaml`（新增）。**不触碰** `spot`/`guide`/`recommend_slots`/`page_view_stats` 任何既有表的列，也不动首页榜单三处 wire 锁。
- 前端零改动：本单元无消费方，BFF 路由与卡面随未来景点页面单元另行交付。
- MySQL 活库：活库 `flyway_schema_history` 现仅 1..3（backlog 在册缺口），V4/V5 本就未上活库，本单元新增的 V8/V9 随同批次复验（V6/V7 由各自单元登记）；当前会话内 3307 实例已由用户关停且明确不得重启，故本单元口径为**仅 H2 `MODE=MySQL` 实测，MySQL 侧待活库复验**，MUST NOT 声称双向已验。
- 基线状态：后端工作树带着 `add-post-list-stats-and-pagination` 未提交的 §2 实现，`PostWireGoldenTest` 与 posts 契约同步（该单元 §2.9）在册为红。本单元验证只跑 attraction 作用域 + `openspec validate --all --strict`，MUST NOT 声称 `mvn test` 全量绿，在册红项逐条留档不并入本单元。

## Out of Scope

- 首页榜单从 `spot` 迁到 `attraction`：牵动三处在册 wire 锁与 `contracts/home-ranking.openapi.yaml`，登记 backlog `reconcile-spot-with-attraction`。
- 浏览量埋点写入（热度真值的上游）：`page_view_stats` 的 `entity_type` 今天只有 `'guide'` 取值在用，本单元只新增 `'attraction'` 读侧口径、不新增写入路径，登记 backlog `attraction-view-count-ingestion`。
- 城市端点与城市五组字段：归 `add-city-module` / `add-city-management`。
- 景点分类榜、个性化推荐、多语言、搜索：沿用 `openspec/homepage/README.md:29` 的全局排除清单。
- 景点图集的独立表与 CDN 口径：`gallery_json` 只展示不筛选，独立表等到需要按图检索时再立。
