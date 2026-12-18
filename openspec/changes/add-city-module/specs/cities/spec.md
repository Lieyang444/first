# cities

## ADDED Requirements

### Requirement: cities 表为城市数据唯一权威且分类为封闭枚举

系统 SHALL 以 `cities` 表承载全部城市数据，按五组列覆盖基础信息（`slug`、`name`、`name_en`、`category`、`summary`）、地理位置（`province`、`latitude`、`longitude`、`timezone`）、文化描述（`description`、`highlights_json`）、媒体资源（`cover_url`、`gallery_json`、`video_url`）、实用信息（`best_season`、`transport_note`、`tips_json`）与公共两列（`created_at`、`updated_at`）。

#### Scenario: slug 唯一且为公开标识

- **WHEN** 以已存在的 `slug` 插入第二行
  **THEN** 唯一索引 `uk_cities_slug` 拒绝该插入（应用层收到 `DuplicateKeyException`），MUST NOT 出现同 slug 双行

#### Scenario: 分类是应用层封闭枚举

- **WHEN** 任一写入口或筛选参数给出 `category` 取值
  **THEN** 合法域恰为 `historic`、`modern`、`nature`、`coastal`、`food`、`frontier` 六值；DDL MUST NOT 加 CHECK 约束（两库报错文本不一致的在册纪律），越界值在 DDL 层可存入、在应用读取与筛选时判红

#### Scenario: 三个 JSON 列用 TEXT 存储且默认空数组

- **WHEN** 一行未显式写 `highlights_json`/`gallery_json`/`tips_json`
  **THEN** 三列 MUST 读出为字符串 `[]`（`TEXT NOT NULL DEFAULT ('[]')`，V3 表达式默认值先例），MUST NOT 使用 MySQL JSON 列类型

### Requirement: 城市列表端点支持分类筛选与量控

`GET /api/cities` SHALL 公开（无凭据）返回 200 与 `{items:[CitySummary]}` 外壳，按 `slug` 升序。查询参数 `category` 缺省或为空表示不过滤，非枚举值返回 422 `UNKNOWN_CATEGORY`。`limit` MUST 以原始字符串接收再手工解析，`LIMIT_MIN=1`、`LIMIT_MAX=50`、`LIMIT_DEFAULT=20`；非数字或越界返回 422 `INVALID_PAYLOAD` 且 MUST NOT 静默截断或回退默认值。

#### Scenario: 空目录不是失败

- **WHEN** 库里没有任何城市时请求 `GET /api/cities`
  **THEN** 返回 200 且 `items` 为空数组，MUST NOT 返回 404

#### Scenario: 分类筛选只返回该类城市

- **WHEN** 库中有 `historic` 与 `modern` 两类城市，请求 `GET /api/cities?category=historic`
  **THEN** `items` 恰为全部 `historic` 城市、按 `slug` 升序，不含他类

#### Scenario: 越界 limit 与未知分类都是 422

- **WHEN** 请求 `?limit=0`、`?limit=51`、`?limit=abc` 或 `?category=bogus`
  **THEN** 前三者返回 422 `{"error":"INVALID_PAYLOAD", …}`，最后者返回 422 `{"error":"UNKNOWN_CATEGORY", …}`；错误体恰两键 `error`、`detail`

### Requirement: CitySummary 视图为六键且键序固定

列表 `items` 元素 SHALL 恰为六键、snake_case、次序为 `slug`、`name`、`name_en`、`category`、`summary`、`cover_url`。可为 null 的键 MUST NOT 省略（客户端有权无条件读该键）。MUST NOT 含 `id`、时间戳或 `description` 等长文本。

#### Scenario: 无封面城市仍输出该键

- **WHEN** 某城市 `cover_url` 为空时出现在列表
  **THEN** 该元素 `cover_url` 键在位、值为 `null`，六键不缺不增

### Requirement: 城市详情端点返回十九键全量视图

`GET /api/cities/{slug}` SHALL 公开返回 200，视图恰为十九键、snake_case、次序为 `slug`、`name`、`name_en`、`category`、`summary`、`province`、`latitude`、`longitude`、`timezone`、`description`、`highlights`、`cover_url`、`gallery`、`video_url`、`best_season`、`transport_note`、`tips`、`created_at`、`updated_at`。`highlights`、`gallery`、`tips` SHALL 以 JSON 数组出参（库内 TEXT 反序列化，空值出空数组）。未知或格式非法的 slug 一律 404 `{"error":"CITY_NOT_FOUND", …}`，MUST NOT 为格式非法单独返回 400。

#### Scenario: 详情含解析后的媒体与文化数组

- **WHEN** 请求一个 `gallery_json` 存有三条 URL 的城市 slug
  **THEN** 200 且 `gallery` 为三元素字符串数组，十九键完整、可空键以 `null` 在位

#### Scenario: 不存在的城市不泄露存在性差异

- **WHEN** 请求从未存在的 slug 与含非法字符的 slug
  **THEN** 两者返回逐字节同形的 404 错误体（`error=CITY_NOT_FOUND`）

### Requirement: city 域错误体为两键记录且状态码单一出处

city 域全部失败响应 SHALL 为恰两键、固定序 `{"error":"<稳定码>","detail":"<中文文案>"}` 的具名 record，状态码与错误码的映射 SHALL 只住在域内枚举 `CityIssue`（`CITY_NOT_FOUND`=404、`INVALID_PAYLOAD`=422、`UNKNOWN_CATEGORY`=422），advice MUST NOT 各自判码，MUST NOT 使用框架默认错误体或 `Map.of` 构造。

#### Scenario: 错误体键序确定

- **WHEN** 任一端点返回错误
  **THEN** 响应体键序恒为 `error` 在前、`detail` 在后，多次请求逐字节一致

### Requirement: 城市公开读端点在安全链点名放行

`/api/cities` 与 `/api/cities/*` SHALL 逐条点名进入 `AuthSecurityConfig` 的公开 allowlist（认证启用时匿名可读，MUST NOT 用 `/api/cities/**` 宽口径），使未来新增的 `/api/admin/cities` 默认落入认证侧而非被通配符顺带放行。

#### Scenario: 链配置含两条窄口径

- **WHEN** 检查公开路径清单
  **THEN** 其中恰含 `/api/cities` 与 `/api/cities/*` 两条（城市域当前无更深路径），不含 `**` 通配

### Requirement: 本能力为景点归属提供关联锚点

`cities` SHALL 是「城市归属」的唯一真值：未来景点域新增 `attractions.city_id` 时以本表 `id` 为引用目标（值域）、`slug` 为公开定位符，跨域引用 MUST NOT 建库级外键（database-conventions §3），完整性由引用侧应用层存在性校验支撑。本能力 MUST NOT 新增任何景点端点或景点表。

#### Scenario: 关联锚点就绪且无越界交付

- **WHEN** 审查本变更交付面
  **THEN** `cities` 含稳定自增 `id` 与唯一 `slug`，且全仓不因本变更出现 `attractions` 表或 `/api/cities/{slug}/attractions` 端点
