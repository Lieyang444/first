# city

## Purpose

规定「城市」这一归属维度的对外口径：城市用哪两个标识、谁能读谁能写、列表与筛选返回什么形状、字段不合法时报什么码、以及未来的景点域凭什么接口引用一座城市存在并与之关联。本能力只覆盖城市自身的定义与读写，不含景点集合端点，也不含城市删除。

## ADDED Requirements

### Requirement: 城市同时携带对外标识 `slug` 与对内标识 `id`

每座可读到的城市 SHALL 同时携带 `slug`（对外、URL 安全、唯一）与 `id`（对内、供其他域的引用列指向）。`slug` SHALL 由输入归一化得到：去首尾空白、转小写、内部空白折为单个 `-`，且 MUST 匹配 `[a-z0-9][a-z0-9-]{1,79}`。`slug` 的唯一性 SHALL 由库级唯一索引 `uk_cities_slug` 保证，MUST NOT 依赖"先查再插"。`categories` SHALL 是保留 `slug`，创建时命中即按非法 `slug` 拒绝，以避免该城市被分类枚举端点永久遮蔽。`slug` 一经创建 MUST NOT 可变。

#### Scenario: 中文名称归一化成可用 slug

- **WHEN** 以 `slug` 为 `"  Hangzhou West Lake "` 创建城市
- **THEN** 返回 201，响应内 `slug` 为 `hangzhou-west-lake`，且可用该 slug 读到详情

#### Scenario: 保留 slug 被拒

- **WHEN** 以 `slug` 为 `categories` 创建城市
- **THEN** 返回 422 且 `error` 为 `INVALID_SLUG`，库内城市数不变

#### Scenario: 并发创建同名 slug 只有一座成功

- **WHEN** 两个请求以同一 `slug` 提交创建
- **THEN** 一个返回 201、另一个返回 409 且 `error` 为 `CITY_SLUG_TAKEN`，库内该 slug 只有一行

### Requirement: 公开城市读端点对匿名调用者可用

`GET /api/cities`、`GET /api/cities/categories`、`GET /api/cities/{slug}` SHALL 在不携带任何凭据时正常返回，MUST NOT 因缺少凭据返回 401 或 403。这三条路径 SHALL 在安全链白名单中显式登记，MUST NOT 依赖"默认放行"或通配到 `/api/**`。白名单的匹配粒度 SHALL 不跨越路径段，因此未来挂在 `/api/cities/{slug}/` 之下的子资源 MUST NOT 因这条登记而自动公开。

#### Scenario: 匿名读者取得城市列表

- **WHEN** 不带任何请求头请求 `GET /api/cities`
- **THEN** 返回 200 而非 401/403

### Requirement: 城市列表返回裸数组且筛选命中不到时为空数组

`GET /api/cities` 的成功响应体 SHALL 是 JSON 数组本身，MUST NOT 包裹 `items`/`total` 之类的外壳。列表 SHALL 支持 `category` 与 `region` 两个可组合的筛选参数。当筛选条件不命中任何城市（含分类本身不存在的情况）或库内没有城市时，SHALL 返回 200 与空数组，MUST NOT 返回 404。列表元素 SHALL 是固定的摘要视图键集，不含 `history`、`features`、`transport` 等详情字段。

#### Scenario: 按分类筛选

- **WHEN** 先创建两座分类分别为 `historic` 与 `coastal` 的城市，再请求 `GET /api/cities?category=coastal`
- **THEN** 返回 200，数组长度为 1，其元素的 `category` 为 `coastal`

#### Scenario: 未知分类是空数组不是 404

- **WHEN** 请求一个从未被任何城市使用的分类 `?category=desert`
- **THEN** 返回 200 与 `[]`

#### Scenario: 列表元素不含详情字段

- **WHEN** 检视列表元素的键集合
- **THEN** 键集含 `id`/`slug`/`name`/`category`/`summary`，不含 `history`、`features`、`transport`、`openingHours`

### Requirement: `limit` 手工解析且越界为 422

`GET /api/cities` 的 `limit` 参数 SHALL 以原始字符串取出后手工解析，缺省值 SHALL 为 20、下界 `LIMIT_MIN` SHALL 为 1、上界 `LIMIT_MAX` SHALL 为 50。缺省值、上界、下界三个数字 SHALL 各只有一个常量出处。非整数、小于下界或大于上界的 `limit` SHALL 返回 422 且 `error` 为 `INVALID_PAYLOAD`，MUST NOT 被静默截断到上界，MUST NOT 返回 500 或 Spring 默认的类型转换错误页。系统 MUST NOT 提供 offset 分页或搜索参数。

#### Scenario: 超出上界被拒

- **WHEN** 请求 `GET /api/cities?limit=51`
- **THEN** 返回 422 且 `error` 为 `INVALID_PAYLOAD`

#### Scenario: 非数字被拒

- **WHEN** 请求 `GET /api/cities?limit=abc`
- **THEN** 返回 422 且 `error` 为 `INVALID_PAYLOAD`

#### Scenario: 合法 limit 生效

- **WHEN** 库内有 3 座城市而请求 `?limit=2`
- **THEN** 返回 200 且数组长度为 2

### Requirement: 城市详情按 slug 读取，未知 slug 为 404

`GET /api/cities/{slug}` 命中时 SHALL 返回 200 与该城市的完整详情视图；`slug` 不存在时 SHALL 返回 404 且 `error` 为 `CITY_NOT_FOUND`。详情视图 SHALL 覆盖需求列出的四组字段（基础信息、地理位置、文化描述、媒体资源、实用信息）以及两个时刻字段。

#### Scenario: 详情含四组字段

- **WHEN** 创建一座填全字段的城市后按 slug 读详情
- **THEN** 返回 200，响应内 `latitude`/`longitude`/`region`、`history`/`features`、`coverUrl`/`videoUrl`、`transport`/`openingHours`/`bestTime` 逐一对应提交值

#### Scenario: 未知 slug 为 404

- **WHEN** 请求 `GET /api/cities/no-such-city`
- **THEN** 返回 404 且 `error` 为 `CITY_NOT_FOUND`

### Requirement: 分类枚举出口给出可用分类及各城数量

系统 SHALL 提供 `GET /api/cities/categories`，返回当前实际存在城市的分类去重清单及每个分类下的城市数量，供消费侧生成筛选器。该端点 SHALL 公开可读，库内无城市时 SHALL 返回 200 与空数组。该端点的路径 SHALL 优先于 `GET /api/cities/{slug}` 的字面量冲突得到解析。

#### Scenario: 枚举出已有分类与数量

- **WHEN** 库内有 2 座 `historic` 与 1 座 `coastal` 城市，请求 `GET /api/cities/categories`
- **THEN** 返回 200，数组含 `{category:"historic",cityCount:2}` 与 `{category:"coastal",cityCount:1}`

### Requirement: 出参键集恒定且字段名为 camelCase

城市出参 SHALL 全部由 `CityViews` 的内嵌 record 承载，MUST NOT 以实体类型或 `Map` 作为响应体。视图 MUST NOT 挂 `@JsonInclude(NON_NULL)`：可空字段未填时 SHALL 输出 `null` 而不是省略该键，使同一视图的键集合与键序在任意数据下恒定。字段名 SHALL 为 camelCase。视图 SHALL 通过响应面架构守卫的包白名单登记，实体类型 SHALL 登记进禁用清单。

#### Scenario: 未填的可选字段输出 null 而非缺键

- **WHEN** 创建一座只填必填字段的城市并读其详情
- **THEN** 返回 200，键集完整，`history`/`coverUrl`/`openingHours` 等未填字段值为 `null`

#### Scenario: 键序稳定

- **WHEN** 分别读取一座字段全空与一座字段全填的城市的详情
- **THEN** 两次响应的键顺序逐项相同

### Requirement: 失败响应只有一个形状且状态码出自域内枚举

城市域的所有失败响应 SHALL 是 `{ "error": ..., "detail": ... }` 两键形状，由 `CityError` 承载。HTTP 状态码 SHALL 只有一个出处——域内枚举 `CityIssue` 的常量，控制器与 `@RestControllerAdvice` MUST NOT 出现字面量状态码，也 MUST NOT 复用其他域的建议器。字段级不合法 SHALL 返回 422，并在遇首个非法字段时立即中止，MUST NOT 引入按字段名索引的嵌套 Map 错误体。`detail` MUST NOT 回显调用者提交的原始值。校验 MUST NOT 依赖 `@Valid` 或 `starter-validation`。

#### Scenario: 名称为空返回 422

- **WHEN** 以空 `name` 创建城市
- **THEN** 返回 422，体为两键形状且 `error` 为 `INVALID_NAME`

#### Scenario: 坐标越界返回 422

- **WHEN** 以 `latitude` 为 `91` 创建城市
- **THEN** 返回 422 且 `error` 为 `INVALID_COORDINATE`

#### Scenario: 只给一个坐标被拒

- **WHEN** 只提交 `longitude` 而不提交 `latitude`
- **THEN** 返回 422 且 `error` 为 `INVALID_COORDINATE`

### Requirement: 管理写端点要求管理令牌且缺位时拒绝

`GET /api/admin/cities`、`POST /api/admin/cities`、`PUT /api/admin/cities/{slug}` SHALL 落在既有 `/api/admin/*` 管理凭据闸门之内，MUST NOT 新增认证过滤器或改动 CORS 配置。管理令牌未配置时，这类端点 SHALL 一律拒绝（fail-closed），MUST NOT 退化为匿名可写。`POST` 成功 SHALL 返回 201 与完整详情视图，`PUT` SHALL 是整体替换并在成功时返回 200 与完整详情视图，`PUT` MUST NOT 接受修改 `slug`（请求体出现 `slug` 即按未知字段返回 422）。本能力 MUST NOT 提供城市删除端点。

#### Scenario: 无管理令牌不可写

- **WHEN** 不携带 `X-Admin-Token` 请求 `POST /api/admin/cities`
- **THEN** 返回 401，库内城市数不变

#### Scenario: 整体替换保留标识与创建时刻

- **WHEN** 对已有城市 `PUT` 一份新的全字段内容
- **THEN** 返回 200，`slug` 与 `createdAt` 不变，`name`/`history` 等变为新值，`updatedAt` 变新

#### Scenario: PUT 携带 slug 被拒

- **WHEN** `PUT /api/admin/cities/hangzhou-west-lake` 的请求体里带 `slug`
- **THEN** 返回 422 且 `error` 为 `INVALID_PAYLOAD`，该城市内容不变

#### Scenario: PUT 未知 slug 为 404

- **WHEN** 对不存在的 slug 发起 `PUT`
- **THEN** 返回 404 且 `error` 为 `CITY_NOT_FOUND`

### Requirement: 向其他域只经只读端口暴露城市引用

系统 SHALL 提供跨域只读端口 `CityDirectory`，含按 `id` 判断城市是否存在、以及把一批 `id` 批量解析为最小城市引用（`id`/`slug`/`name`）两个方法，供未来的景点域校验归属与批量显示城市名。该端口 MUST NOT 提供任何写路径，MUST NOT 抛出 404 类异常（不存在表达为 `false` 或结果集缺项），MUST NOT 要求调用方自行拼 `cities` 表的 SQL。批量解析 SHALL 以单条查询服务一批 id，MUST NOT 逐项查询；空入参 SHALL 返回空结果且不发查询。城市与引用方之间的完整性 SHALL 由应用层校验，MUST NOT 建立库级外键。

#### Scenario: 批量解析出城市名

- **WHEN** 以两个已存在的城市 id 调用批量解析
- **THEN** 返回的映射含两个键，值内 `name` 与库内一致

#### Scenario: 不存在的 id 不抛异常

- **WHEN** 以不存在的 id 判断存在性
- **THEN** 返回 `false`，不抛异常

#### Scenario: 空入参不触库

- **WHEN** 以空集合调用批量解析
- **THEN** 返回空映射

### Requirement: 列表与枚举排序固定且迁移双引擎可执行

城市列表 SHALL 按 `id` 升序返回，分类枚举 SHALL 按 `category` 升序返回，二者 MUST NOT 依赖 `name` 排序（两库对中文排序规则不等价），系统 MUST NOT 暴露 `sort` 参数。`V6__city_module.sql` SHALL 只新增 `cities` 表与 `idx_cities_category`、`idx_cities_region` 两条索引，MUST NOT 修改任何既有迁移或既有表，且 SHALL 在 MySQL 8 与 H2 `MODE=MySQL` 下都能执行成功。`updated_at` SHALL 由每条 UPDATE 的 SET 清单显式写入，`created_at` SHALL 由列默认值生成并在插入后指名回读。

#### Scenario: 列表按创建先后稳定返回

- **WHEN** 依次创建三座城市后请求列表
- **THEN** 数组顺序与创建先后一致

#### Scenario: H2 迁移后索引就位

- **WHEN** 在 H2 `MODE=MySQL` 上完成 Flyway 迁移
- **THEN** `cities` 表存在，且 `uk_cities_slug`、`idx_cities_category`、`idx_cities_region` 均可在元数据中查到
