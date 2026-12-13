# homepage-data-aggregation — page_view_stats 聚合与 recommend_slots 推荐位完整规格

> 首页榜单的唯一数据源：`page_view_stats` 浏览量日聚合任务、`recommend_slots` 编辑推荐位的数据模型与管理 API、两榜覆盖算法与读接口。模块定位与目标：以 T+1 跑批 + 人工推荐位为 `homepage-top-spots` 与 `homepage-hot-posts` 提供稳定、可解释、可缓存的榜单读模型；首页前端不得绕过本单元直查业务表。单元形态：后端服务（无 UI），前端约束不适用处按 §5 说明降级为契约要求。

## 1. 模块边界

### 包含（In Scope）
- `page_view_stats` 表与日聚合任务：按 `(entity_type, entity_id, stat_date)` 日粒度浏览量计数；T+1 每日 02:00（聚合时区，假设 A6）跑批；支持回算近 8 天，幂等重跑。
- 景点热度口径：`views_7d(spot) = Σ stats(guide)`，其中 guide ∈ 该 spot 关联攻略、日期窗口 T-7..T-1（近 7 自然日，不含当天）。
- `recommend_slots` 表 + 管理 API（CRUD + 校验），无 UI（后台界面为后续独立 change，交付 seed 脚本替代）。
- 覆盖算法（两榜共用，见 §2 流程）与服务端实现，输出带 `source` 标记的最终名次。
- 两个读接口（首页榜单唯一出口）+ 缓存（300s + 推荐位写操作自动失效）：
  `GET /api/home/top-spots?limit=10`、`GET /api/home/hot-posts?limit=10`。
- OpenAPI 契约文件与 codegen 产物（消费侧类型由此生成，契约冻结以本单元为唯一出处）。

### 不包含（Out of Scope，且不在其余任何单元）
- 浏览量事件的前端采集/SDK/实时流（事件入库 `page_view_events` 为平台既有事实，假设 A7）；推荐算法模型（仅单指标排序 + 人工推荐位）。
- 推荐位管理后台 UI、内容审核、hot-posts 回复计数的维护（帖子域既有字段，本单元只读取）。
- 榜单结果的多语言化（接口输出实体原始字段，本地化归消费单元/未来 i18n 方案）。

## 2. 服务结构与数据流（本单元的"页面结构与交互流程"）

```
数据流：page_view_events(既有) ──每日 02:00──▶ 聚合任务 ──upsert──▶ page_view_stats
榜单请求：消费单元 ─▶ GET /api/home/* ─▶ 缓存层(300s) ─miss─▶ 查询编排：
   1. 自然榜候选：top-spots ← stats 7 日窗口按 spot 聚合 join spot 表取 title/cover；
                   hot-posts ← posts 表既有 reply_count 倒序
   2. editorial：recommend_slots 取 page='home' AND slot_key=对应 AND enabled
                 AND start_at<=now<end_at
   3. 覆盖：editorial 按 position 钉位(1..limit) → 自然榜按 rank 剔除重复实体
           → 依序填剩余名次 → 截断 limit → 输出 rank 连续 1..limit
推荐位写侧：管理 API CRUD ─▶ 校验 ─▶ 落库 ─▶ 发布事件 ─▶ 缓存失效
```

排序确定性：自然榜并列按实体发布时间倒序（A2/A3）；同 `(slot_key, position)` 多条生效记录取 `max(id)` 并记 WARN（结果必须确定，不依赖行序）。

## 3. 核心场景

正常路径

- WHEN 消费方以默认参数请求 `GET /api/home/top-spots?limit=10` THEN 返回 ≤10 条、`rank` 从 1 连续、每条含 `source` 标记 AND 命中缓存时 P99 < 200ms、响应带 `X-Cache: HIT|MISS`。
- WHEN `recommend_slots` 存在 `slot_key='home_top_spots', position=3` 的生效条目 THEN 第 3 名为该 editorial 实体 AND 自然榜中同实体被剔除、其余名次顺延无空洞、无重复实体。
- WHEN 聚合任务当日 02:00 执行 THEN `page_view_stats` 覆盖写 T-1 日行（upsert）AND 任务结束后 `views_7d` 窗口滚动为 T-7..T-1。
- WHEN 管理 API 创建/修改/停用推荐位 THEN 落库成功并在 5s 内两榜缓存失效（下一次请求 `X-Cache: MISS`）AND 变更审计字段（`updated_at`）更新。

异常路径

- WHEN 聚合任务当日失败或未运行 THEN 读接口仍以最近一次 stats 数据返回（陈旧但确定，`views_7d` 窗口顺延）AND 任务失败触发告警（连续 2 日失败升级 oncall）。
- WHEN 任务重跑同一 `stat_date` THEN 结果与单次执行逐行一致（幂等：按日 delete+insert 或 upsert，禁止累加）AND 重跑不产生重复行。
- WHEN editorial 实体已被删除/下架（join 不到可用实体）THEN 该推荐位跳过、名次由自然榜补位 AND 记 WARN 供运营巡检（读接口不因脏推荐位报错）。
- WHEN 请求 `limit` 越界（`limit<1 || limit>20`）THEN 返回 422 与结构化错误 AND `limit` 缺省时恒为 10。
- WHEN 冷启动（stats 表为空/新部署）THEN 接口返回 200 + 空数组（合法业务态，消费方整块不渲染）AND 不返回 5xx。
- WHEN 缓存层整体不可用 THEN 请求穿透直查（保证可用性优先于 P99）AND 打点 `cache_error` 供告警。
- WHEN 管理 API 写入非法（`position` 越界、时间窗倒置、`item_id` 不存在）THEN 422 拒绝并逐项返回错误码 AND 不产生半成品行（单事务）。

## 4. 数据结构

表结构概要（与 PRD 1.4 概要对齐后的落地 DDL 以本表为准；字符集/引擎遵循项目 MySQL 规范）：

```sql
CREATE TABLE page_view_stats (
  entity_type  VARCHAR(16)  NOT NULL,            -- 'guide'（当前仅此类型参与榜单）
  entity_id    BIGINT       NOT NULL,            -- 攻略 id
  stat_date    DATE         NOT NULL,            -- 聚合时区自然日（假设 A6）
  views        BIGINT       NOT NULL DEFAULT 0,  -- 当日浏览量
  updated_at   DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  PRIMARY KEY (entity_type, entity_id, stat_date) -- 天然幂等键
);

CREATE TABLE recommend_slots (
  id          BIGINT AUTO_INCREMENT PRIMARY KEY,
  page        VARCHAR(32)  NOT NULL,             -- 'home'
  slot_key    VARCHAR(64)  NOT NULL,             -- 'home_top_spots' | 'home_hot_posts'
  item_type   VARCHAR(16)  NOT NULL,             -- 'spot' | 'post'
  item_id     BIGINT       NOT NULL,
  position    SMALLINT     NOT NULL,             -- 1..20（接口 limit 上限 20）
  start_at    DATETIME(3)  NOT NULL,
  end_at      DATETIME(3)  NOT NULL,             -- 校验 start_at < end_at
  enabled     TINYINT(1)   NOT NULL DEFAULT 1,   -- signed，见项目规范布尔约定
  updated_at  DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  KEY idx_recommend_slots_lookup (page, slot_key, enabled, start_at, end_at)
);
```

读接口契约（OpenAPI 锁定，示例为 top-spots；hot-posts 字段见消费侧镜像 `HotPost`）：

```jsonc
// GET /api/home/top-spots?limit=10 → 200
[{ "rank": 1, "spot_id": "88", "title": "西湖", "cover_url": "https://cdn/…w=800",
   "views_7d": 12345, "source": "auto" }]
// 错误形态：422 {"error": "INVALID_LIMIT", "detail": "limit must be 1..20"}
```

管理 API（内部端点，需管理鉴权）：`POST/PUT/PATCH/DELETE /api/admin/recommend-slots[/:id]`、`GET /api/admin/recommend-slots?page=home`；字段即表列（不含 `id/updated_at`），校验规则：`slot_key` 枚举、`item_id` 存在性（spot/post 分型校验）、时间窗、`position` 范围。管理 API 契约文件与本单元读契约同文件交付。

## 5. 响应式与可访问性（后端单元降级表述）

本单元无 UI，响应式不适用；可访问性经契约传导至消费方：输出字段必须完整非误导——`title` 1..80/120 字符截断规则前置在服务端（防前端 truncate 前泄漏长文本布局）、`cover_url` 必为可渲染绝对 URL、`source` 枚举封闭（消费方据此渲染 `推荐` 徽章的 sr-only 语义）。时间字段一律 ISO8601 UTC，消费方展示换算。

## 6. 依赖与复用关系

- 上游：`page_view_events`（平台既有）、spot/guide 关联关系、posts 表 `reply_count`（帖子域既有）——三者为外部事实，本单元只读。
- 下游：`homepage-top-spots`、`homepage-hot-posts` 唯一数据源；契约冻结（OpenAPI + codegen）必须最先合入，两榜对 mock 并行开发。
- 复用：项目 DB 规范（`DATETIME(3)`、signed `TINYINT(1)`、索引显式命名 `idx_/uk_`）；缓存与告警用基础设施既有件。管理端点复用平台管理鉴权中间件。
- 两榜共用逻辑（覆盖算法、editorial join 去重）实现于单一模块 `ranking-service`，两接口仅参数化 `slot_key` 与实体查询策略，禁止复制粘贴两份。

## 7. ACCEPTANCE Checklist

聚合与口径

- [ ] 幂等：同 `stat_date` 双跑逐行一致（集成测试，delete+insert 断言）
- [ ] `views_7d` 口径用例：攻略跨日分布、spot 关联多 guide 求和、T 日数据不纳入，三例通过
- [ ] 任务失败次日场景：接口仍返回顺延窗口数据 + 告警打点存在（故障注入用例）

覆盖算法（表驱动，两榜各跑一遍）

- [ ] 钉位/去重/顺延/截断四类用例通过；同位冲突取 `max(id)` 且出 WARN
- [ ] editorial 实体已删除 → 跳过补位 + WARN（脏数据用例）
- [ ] `rank` 输出恒连续无空洞（property-based 随机化用例）

接口与缓存

- [ ] OpenAPI schema 快照进 CI（变更即 diff 评审）；消费侧 codegen diff 为空
- [ ] `limit` 边界（0/1/10/20/21）→ 422/正常矩阵通过；冷启动空表 → 200+[]
- [ ] 缓存 HIT/MISS 与写后失效（5s 内）用例通过；缓存故障注入 → 穿透可用 + 打点
- [ ] 管理 API 校验负例（越界/时间窗倒置/不存在的 item_id）全部 422 且无半成品行

交付物

- [ ] 两张表迁移脚本、聚合任务、`ranking-service`、两读接口、管理 API、seed 脚本合入
- [ ] 契约文件先于两榜联调合入（里程碑断言：两榜 MSW mock 与本契约 diff 为空）

## 8. 与 PRD 的对应

对应 1.4 数据模型概要中的 `page_view_stats` 与 `recommend_slots`（DDL 为概要的落地细化，落库前对照 1.4 原文校对）；是 1.3"热门景点榜、社区热门流、编辑推荐位"三条产品要求的服务端唯一支撑。数据依赖：需要 API（自身为提供方）；与其他单元依赖：无上游，被两榜依赖，关键路径起点。
