# add-city-management

## Why

「城市」是本产品所有内容实体的归属维度，但它在后端**一行代码都不存在**：`backend/src` 全量检索 `city|城市|attraction` 零命中，`db/migration/V1..V5` 没有 `cities` 表，`contracts/` 没有城市契约。唯一描述过城市的是草稿规格 `openspec/attraction/attraction-guides.md`（下称**景点草稿**）§3.2/§7，它把 `cities` 定成只有 `id/slug/name` 三列的浏览维度。

这个空缺有两个直接后果：

1. **景点域落地时会自己发明城市字段。** 景点草稿 §3.1 的 `attractions.city_id` 需要一个可校验、可批量解析名称的归属目标；§7.2 的 `GET /api/cities/{slug}/attractions` 需要一个已冻结的城市读口径。谁先写景点，谁就把城市的形状定死了——而那个人关心的不是城市。
2. **需求要求的数据比草稿三列多得多。** 本次需求明列城市要有基础信息（名称、编号）、地理位置（经纬度、区域）、文化描述（历史背景、特色）、媒体资源（图片、视频链接）、实用信息（交通、开放时间），并要支持列表查询、详情查看、按分类筛选。草稿那三列一条也支撑不了。

因此本变更把城市立成一个**独立 capability**：先把表、读接口、写接口和跨域引用口径冻结下来，让景点域接入时只做"引用"而不做"定义"。

## What Changes

- 新增迁移 `V6__city_module.sql`：建 `cities` 表。其中 `id`/`slug`/`name`/`created_at`/`updated_at` **逐字对齐**景点草稿 §3.2（列名、类型、宽度、唯一索引名一致），在此之上加本次需求要求的四组字段与一个 `category` 筛选列。
- 新增 capability 包 `com.example.app.city`，按 `.codebuddy/rules/backend-conventions.md` §1 的文件族命名落地。
- 公开读（无需凭据）：`GET /api/cities`（`?category=` 筛选 + `?limit=` 截断，裸数组）、`GET /api/cities/categories`（分类枚举出口）、`GET /api/cities/{slug}`（详情）。
- 管理写（`X-Admin-Token`，沿用 `AdminAuthFilter`）：`GET /api/admin/cities`、`POST /api/admin/cities`、`PUT /api/admin/cities/{slug}`（整体替换）。
- 新增跨域读端口 `CityDirectory`：给未来的景点域做「城市是否存在」校验与「一批 city_id → 城市名」批量解析。这是"便于后续景点模块关联调用"的落点，口径照 `post` 域的 `PostAuthorDirectory` 先例。
- 新增契约 `contracts/cities.openapi.yaml`，并在 `AuthSecurityConfig`、`ResponseSurfaceArchitectureTest` 各登记一处。

## Impact

- **specs**：新增 `openspec/specs/city/spec.md`（归档时由本 delta 合入）。
- **景点草稿的关系**：本变更**取代**景点草稿 §7.2 里与城市直接相关的两条口径——错误体档位统一为 `{error, detail}`（草稿要求的 `INVALID_PAYLOAD` 作为错误码保留，见 design D-3）、`GET /api/cities` 的响应形状（草稿只说了"城市列表"，本变更给出字段总表）。草稿的 `limit` 上下限 `1/50/20` 逐字沿用。草稿 §3.2 的 `cities` 五列不动，只做增量扩展，因此草稿未来落地时 `cities` 这一段可直接删除并引用本 capability。
- **代码区域**：`backend/src/main/resources/db/migration/V6__city_module.sql`（新增）、`backend/src/main/java/com/example/app/city/**`（新增）、`backend/src/test/java/com/example/app/city/**`（新增）、`auth/AuthSecurityConfig.java`（加一段路径清单 + 链上一行）、`test/.../guard/ResponseSurfaceArchitectureTest.java`（登记白名单与禁用清单）、`contracts/cities.openapi.yaml`（新增）。
- **依赖**：无新增依赖。不引入 JPA、不引入 starter-validation、不引入分页组件。
- **风险**：① `GET /api/cities/categories` 与 `GET /api/cities/{slug}` 是同段路径，字面量优先于模板，因此一个叫 `categories` 的城市永远读不到——由 `CityRules` 拒绝该保留 slug 关闭这个口（design D-5）。② 新增公开端点若忘了进安全链白名单，默认 `anyRequest().authenticated()` 会让它上线即 403；由 `CityApiHttpTest` 的匿名 200 用例兜住。
- **回滚**：删除 `city` 包与两个测试包、撤 `AuthSecurityConfig`/守卫的登记行、删契约文件。`V6` 迁移**不删**（Flyway 只增不改），回滚后 `cities` 表留存但无人读写，不影响任何既有域。

## Out of Scope

- **不做删除端点**。城市一旦被景点引用，删除就是一次跨域完整性决策（级联？软删？禁止？），而引用方今天还不存在。留到景点域变更里连同 `attractions.city_id` 一起裁。
- **不做 `GET /api/cities/{slug}/attractions`**。它需要 `attractions` 表，属景点域（景点草稿 §7.2 的同一行）。本变更只交出 `CityDirectory` 与稳定的 `id`/`slug` 两个标识。
- **不做分页与搜索**。与仓库现状和景点草稿 §7.1 一致：列表只有 `limit` 截断。
- **不动 V1 的 `spot`/`guide` 占位表**，也不把城市维度接进首页热门榜（跨域变更，需另开）。
- **不做图集**：媒体资源按需求列出的两项落地（`cover_url` 图片、`video_url` 视频链接），不建 `city_media` 附表。
- **不做前端消费侧**（BFF 转发、页面、契约镜像）；不做 seed 数据（仓库无 seed 先例，测试数据由用例自造）。
