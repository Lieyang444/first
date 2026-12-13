# homepage-data-aggregation

## Purpose

首页两个榜单（top-spots / hot-posts）的唯一数据源与读出口，homepage 六单元的关键路径起点：把浏览事件按自然日聚合成 `page_view_stats`，以可注入时钟推导 T-7..T-1 的 `views_7d` 口径，再用单一 `ranking-service` 覆盖算法把"自然热度"与"人工推荐位"合成名次连续的榜单，经 300s TTL 缓存对外提供只读接口；同时交付推荐位的管理 CRUD（校验完整、鉴权 fail-closed）与入仓即冻结的 OpenAPI 契约。本单元同时是后端数据层的首建单元：MySQL 8.0 + Flyway 迁移 + JdbcTemplate 仓储端口 + 调度 + 缓存 + 管理鉴权五件套的首例落地（TECH_SELECTION B3 修订与 ADR-0007）。单元规格与设计论证见 `openspec/changes/archive/2026-12-13-add-homepage-data-aggregation/`（含 D-1 双形态与 H2 探针结果、D-2 JdbcTemplate 措辞裁决、D-7 四张占位域表所有权归后续内容/帖子域单元、A8 单实例假设）。

## Requirements

### Requirement: 日聚合任务幂等且 views_7d 口径确定

系统 SHALL 提供每日 02:00（聚合时区，默认 Asia/Shanghai，可配）的浏览量日聚合任务：从 `page_view_events` 按 `(entity_type, entity_id, stat_date)` 聚合写入 `page_view_stats`，写入方式 SHALL 为按日 delete+insert（或等价 upsert），SHALL NOT 累加；同 `stat_date` 重复执行 SHALL 逐行一致且不产生重复行；每次执行 SHALL 覆盖回算 T-1..T-8。`views_7d(spot)` SHALL 定义为该 spot 关联全部 guide 在 T-7..T-1 窗口（不含当天）的 views 求和，窗口计算 SHALL 经可注入时钟推导。任务失败时读接口 SHALL 以最近一次 stats 数据继续服务（窗口顺延，不报 5xx）。

#### Scenario: 同 stat_date 双跑逐行一致

- **WHEN** 聚合任务对同一 `stat_date` 连续执行两次
- **THEN** `page_view_stats` 该日各行内容与单次执行完全一致，行数不变、无重复键冲突

#### Scenario: 窗口口径三例

- **WHEN** 以固定时钟构造跨日事件分布（含当天 T 日事件、spot 关联多个 guide）
- **THEN** `views_7d` 仅计 T-7..T-1 窗口内全部关联 guide 之和，T 日事件不计入，多 guide 求和正确

#### Scenario: 任务失败数据顺延

- **WHEN** 当日聚合任务抛出异常
- **THEN** 读接口仍返回基于最近一次 stats 的榜单（HTTP 200），且告警端口收到 `taskFailed` 打点

### Requirement: 榜单读接口输出名次连续且带 source 标记

系统 SHALL 提供 `GET /api/home/top-spots?limit=10` 与 `GET /api/home/hot-posts?limit=10` 作为首页榜单唯一读出口：响应 SHALL 为按 `rank` 升序数组，`rank` 从 1 连续无空洞，每条含 `source ∈ {auto, editorial}` 封闭枚举与实体字段（top-spots：`spot_id/title/cover_url/views_7d`；hot-posts 镜像 `HotPost`）；`limit` 缺省 10、越界（<1 或 >20）SHALL 返回 422 结构化错误 `{"error":"INVALID_LIMIT","detail":...}`；冷启动（stats 空表）SHALL 返回 200+空数组；响应 SHALL 带 `X-Cache: HIT|MISS` 头，正常路径 300s TTL 缓存。`title` 服务端截断（1..80 字符）、`cover_url` SHALL 为绝对 URL、时间字段 SHALL 为 ISO8601 UTC。

#### Scenario: 默认参数返回合法榜单

- **WHEN** 消费方以缺省 limit 请求 top-spots 且数据非空
- **THEN** 返回 ≤10 条、rank 从 1 连续、每条含封闭枚举 source，二次请求 `X-Cache: HIT` 且无 DB 查询

#### Scenario: limit 边界矩阵

- **WHEN** limit 依次取 0/1/10/20/21
- **THEN** 0 与 21 返回 422 且错误体含 `error=INVALID_LIMIT`，1/10/20 返回 200 且条数不超 limit

#### Scenario: 冷启动空表

- **WHEN** `page_view_stats` 与实体表为空时请求任一榜单
- **THEN** 返回 200 与空数组，不返回 5xx

### Requirement: 推荐位覆盖算法确定且单实现共用

两榜 SHALL 共用单一 `ranking-service` 覆盖实现（仅参数化 slot_key 与实体查询策略，禁止两份复制）：`recommend_slots` 中 `page='home'` 且对应 `slot_key`、`enabled` 且 `start_at<=now<end_at` 的条目按 `position` 钉位，自然榜 SHALL 剔除与 editorial 重复实体后依序填剩余名次并截断 limit；同 `(slot_key, position)` 多条生效 SHALL 取 `max(id)` 并记 WARN；editorial 实体 join 不到（已删除/下架）SHALL 跳过该位由自然榜补位并记 WARN，读接口 SHALL NOT 因脏推荐位报错。

#### Scenario: editorial 钉位与顺延无洞

- **WHEN** 存在 `position=3` 的生效推荐位实体且其自然榜排名为 7
- **THEN** 输出第 3 名该实体（`source=editorial`）、自然榜第 7 名被剔除、其余名次顺延连续，输出无重复实体

#### Scenario: 同位冲突与脏实体确定性

- **WHEN** 同 `(slot_key, position)` 存在两条生效记录，或某生效推荐位实体在实体表不存在
- **THEN** 同位取 `max(id)` 生效并出 WARN；脏实体位被跳过、由自然榜补位并出 WARN，rank 仍连续

#### Scenario: 随机化名次连续性

- **WHEN** 以固定随机种子生成 200 组自然榜/editorial 组合执行覆盖算法
- **THEN** 每组输出的 rank 均从 1 连续无空洞且无重复实体

### Requirement: 管理 API 校验完整鉴权默认关闭

系统 SHALL 提供 `/api/admin/recommend-slots` 管理 CRUD（POST/GET 集合级，PUT/PATCH/DELETE `/{id}`）：字段即表列（不含 `id/updated_at`），校验 SHALL 覆盖 `slot_key` 枚举、`item_id` 分型存在性、`start_at<end_at`、`position ∈ 1..20`，非法 SHALL 逐项返回 422 错误码且 SHALL NOT 产生半成品行（校验先于写入，单条 DML 原子生效）；PATCH SHALL 为现值与提交值合并后过同一套全量校验；写成功 SHALL 在 5s 内失效两榜缓存并回显库内 `updated_at` 真值。全部管理端点 SHALL 要求 `X-Admin-Token`，token 取配置属性 `homepage.admin.api-token`、回退环境变量 `ADMIN_API_TOKEN`，两者皆缺位 SHALL 一律 401（fail-closed）；读接口不受鉴权影响。

#### Scenario: 校验负例矩阵且无半成品行

- **WHEN** 依次提交 position=0、position=21、start_at≥end_at、不存在的 item_id 的创建请求
- **THEN** 各返回 422 且携带对应错误码，`recommend_slots` 表零新增行

#### Scenario: 写后缓存失效

- **WHEN** 创建一条生效推荐位后 5s 内请求对应榜单
- **THEN** 响应 `X-Cache: MISS` 且新实体出现在钉位

#### Scenario: 未配置 token 时 fail-closed

- **WHEN** 服务端既未配置 `homepage.admin.api-token` 也未配置 `ADMIN_API_TOKEN`，而请求携带任意 token 访问管理端点
- **THEN** 返回 401，数据无任何变更

### Requirement: 缓存故障可用性与告警打点降级

缓存层不可用（实现抛错）时榜单读接口 SHALL 穿透直查并正常返回（可用性优先），SHALL 输出 `cache_error` 结构化打点；聚合任务失败 SHALL 经告警端口打点且连续失败计数达 2 日 SHALL 升级输出（结构化日志级，监控级告警为登记债务）。

#### Scenario: 缓存故障穿透

- **WHEN** 缓存实现抛异常时请求榜单
- **THEN** 返回 200 正常榜单（穿透直查）且 `cache_error` 打点存在

#### Scenario: 连续失败升级

- **WHEN** 聚合任务连续两日失败
- **THEN** 第二日产生升级级别的告警输出（含日期与连续失败计数）

### Requirement: OpenAPI 契约文件为唯一出处且快照锁定

`contracts/home-ranking.openapi.yaml` SHALL 为两读接口与管理 API 的契约唯一出处（含全部字段、`source` 枚举、422/401 错误 schema），SHALL 先于消费单元联调合入；CI SHALL 以文件内容快照（SHA-256）断言防无评审漂移；springdoc 自动暴露与 codegen 接线归 backlog `typed-api-client`，接线时 SHALL 以本文件为 diff 基准。

#### Scenario: 契约快照断言

- **WHEN** CI 执行契约快照测试
- **THEN** 契约文件哈希与库内锁定值一致，任何未同步锁值的修改使 CI 失败

#### Scenario: 契约完整性

- **WHEN** 检查契约文件内容
- **THEN** 两读接口的响应 schema 含 rank/source/实体字段与 X-Cache 头定义，管理端点含全部写操作与错误码
