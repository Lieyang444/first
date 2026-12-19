# attractions

## ADDED Requirements

### Requirement: 景点数据模型由主表、关联表与两张互动真值表构成

系统 SHALL 以 `attraction` 表承载景点（`name` 非空、`name_zh`/`description`/`cover_url` 可空、`gallery_json` 与 `tags_json` 为应用层序列化的文本列、`city_id` 非空、`status` 取值 `draft`/`published`），以 `attraction_post` 复合主键 `(attraction_id, post_id)` 承载景点与帖子的多对多关联，以 `attraction_rating`（含 `updated_at`）与 `attraction_bookmark`（仅 `created_at`）承载评分与收藏真值。所有表 MUST NOT 建库级外键。

#### Scenario: 关联表不接受重复关联

- **WHEN** 同一对 `(attraction_id, post_id)` 被写入两次
- **THEN** 第二次写入被复合主键拒绝或以 upsert 收敛为一行，库里不存在重复行

#### Scenario: 可改的行与只增删的行时间戳列不同

- **WHEN** 比对 `attraction_rating` 与 `attraction_bookmark` 的列清单
- **THEN** 前者含 `updated_at`、后者不含，两者的主键都恰为 `(attraction_id, user_id)`

### Requirement: 公开列表支持分页、按城市筛选与六种排序

系统 SHALL 提供 `GET /api/attractions`，查询参数 `pageSize`（`1..100`，缺省 `20`）、`offset`（`>=0`，缺省 `0`）、`cursor`、`cityId`、`sort`（`createdAt`/`rating`/`reviews`/`name`/`bookmarkCount`/`popularity` 六个取值，缺省 `createdAt`），外壳 SHALL 为 `{items, offset, pageSize, total, nextCursor}` 五键，元素 SHALL 为十二键摘要（`id`、`name`、`nameZh`、`coverImage`、`tags`、`status`、`cityId`、`citySlug`、`cityName`、`ratingAvg`、`ratingCount`、`bookmarkCount`）。`cursor` 与 `offset` MUST NOT 同时生效，`cursor` MUST NOT 用于 `createdAt` 以外的排序。

#### Scenario: 游标只服务创建时刻排序

- **WHEN** 请求带 `cursor` 且 `sort=rating`
- **THEN** 返回 400 且 `errors` 的键为 `cursor`，不返回任何数据

#### Scenario: 未知城市是空列表而不是 404

- **WHEN** 请求的 `cityId` 在 `cities` 里不存在
- **THEN** 返回 200 且 `items` 为空数组、`total` 为 `0`

#### Scenario: 聚合排序下顺序仍逐字确定

- **WHEN** 若干景点的评分、收藏与热度全为零且以 `sort=rating` 请求
- **THEN** 返回顺序由 `id` 唯一确定（末位 tie-break 为 `id ASC`，即 `id` 升序），两次相同请求逐字节相同

**本条 2026-12-18 两处校正**：① 本 Scenario 原写「`id` 倒序」，与排行条的「末位 tie-break `id ASC`」矛盾，按 `id ASC` 改正，裁决理由与盘上常量实测见 design D-5 末尾的 tie-break 方向段；② 条头原列四个 `sort` 取值，是 D-5 补进 `reviews`/`name` 之前的旧计数，现按盘上 `AttractionSort` 的六个取值补齐，两个新取值的口径与不进 `supportsCursor()` 的理由同见 D-5。

### Requirement: 详情按景点 ID 返回十七键完整信息

系统 SHALL 提供 `GET /api/attractions/{id}`，返回列表十二键在前、追加 `description`、`gallery`、`createdAt`、`updatedAt`、`posts` 的十七键视图；`posts` 元素 SHALL 恰为 `id`、`title`、`coverUrl` 三键。详情 MUST NOT 承诺热度键。

**2026-12-18 校正**：原标签「十六键」与本条自己的算式（12 + 5）不符，改正为十七键；键名与顺序的权威清单见 design「键集」表。

#### Scenario: 无关联帖子时是空数组

- **WHEN** 请求一个没有关联帖子的已发布景点
- **THEN** `posts` 键在位且值为空数组，不是 `null`、也不省略该键

#### Scenario: 非法 id 与不存在合流为同一个失败

- **WHEN** 路径 id 不是数字，或该 id 不存在
- **THEN** 两者返回逐字节相同的 404 体，不产生第二种失败形状

### Requirement: 排行按评分、热度或收藏数返回 Top N

系统 SHALL 提供 `GET /api/attractions/ranking`，`by` 取 `rating`（缺省）、`popularity`、`bookmark` 之一，`limit` 取 `1..20`（缺省 `10`），外壳 SHALL 为单键 `{items}`，元素 SHALL 为十二键（在摘要十二键中去掉 `status` 并在最前追加 `rank`，`rank` 从 `1` 连续递增）。热度 SHALL 取自 `page_view_stats` 中 `entity_type='attraction'` 的最近七个自然日之和；三种排序 MUST NOT 把多张表摊进同一个 `GROUP BY`，MUST 以 `id ASC` 作为末位 tie-break。

**2026-12-18 校正**：元素键数原标签「十一键」与本条自己的算式（12 − 1 + 1）不符，改正为十二键；实测分量清单见 design「键集」表。

#### Scenario: 三个口径各自排得出可区分的顺序

- **WHEN** 对同一份数据分别以 `by=rating`、`by=popularity`、`by=bookmark` 请求
- **THEN** 三份 `items` 的顺序由该口径的取值决定且互不相同，`rank` 都从 `1` 递增

#### Scenario: 表外排序口径被拒

- **WHEN** 请求 `by=views`
- **THEN** 返回 400，`errors` 的键为 `by`，错误文案点名 `rating`、`popularity`、`bookmark` 三个合法值

### Requirement: 评分与收藏是每人一条的凭据写面

系统 SHALL 提供 `PUT`/`DELETE /api/attractions/{id}/rating`（打分 `1..5`，重复打分为改分而非加票）与 `GET`/`PUT /api/attractions/{id}/bookmark`（收藏状态读 + 布尔体写，取消收藏就是 `PUT {"bookmarked":false}`，无 `DELETE`）。三个**写**动作（评分 `PUT`/`DELETE`、收藏 `PUT`）对无凭据请求 SHALL 返回 401，而收藏状态 `GET` 匿名 SHALL 返回 200 且值为 `{bookmarked:false}`（读侧用 `OptionalCurrentUser`，认不出人照常回答）。成功 SHALL 分别返回 `{value, ratingAvg, ratingCount}` 与一键 `{bookmarked}`。`ratingAvg` SHALL 由应用层舍入到一位小数，无评分时为 `0.0` 而非 `null`。

#### Scenario: 重复打分改的是同一条

- **WHEN** 同一用户对同一景点先打 5 分再打 2 分
- **THEN** `ratingCount` 不变、`ratingAvg` 随之变化，库里该用户该景点仍只有一行

#### Scenario: 重复收藏不叠加计数

- **WHEN** 同一用户连续两次收藏同一景点（`PUT {"bookmarked":true}` 两次）
- **THEN** 该景点详情的 `bookmarkCount` 为 `1`（计数从详情十二键观测，收藏状态端点本身不承诺这个键），`attraction_bookmark` 里该 `(景点, 用户)` 仍只有一行

**本条 2026-12-18 校正**：原文写「收藏 `PUT`/`DELETE` + 两键 `{bookmarked, bookmarkCount}`」且「两面对无凭据一律 401」，与同仓库同语义的在册先例 `post/PostBookmarkController`（只有 `@GetMapping` + `@PutMapping`）、`post/BookmarkRequest`（入参 `JsonNode` 自判 400）、`post/EngagementViews.BookmarkStateView`（一键）以及前端已落盘判据 `frontend/src/lib/__tests__/attraction-engagement-bff.test.ts:172-174` 的 `toEqual({ bookmarked: false })` 同时冲突，故整条按 design D-10 的两段校正改写：收藏面无 `DELETE`、响应恰一键、`GET` 匿名 200；`bookmarkCount` 的对外承诺只在摘要与详情的十二键里。评分面维持 `PUT`/`DELETE` 与三键不变。

### Requirement: 景点内容与帖子关联由管理面维护

系统 SHALL 在 `/api/admin/attractions` 下提供创建、整体替换与关联维护（`PUT`/`DELETE /api/admin/attractions/{id}/posts/{postId}`），该面 SHALL 由既有 `/api/admin/**` 的 `X-Admin-Token` 门禁承担而不新增任何安全链配置。校验 SHALL 为字段级：`name` 必填、`cityId` 必填且必须指向 `cities` 中存在的行、`description` 不超过 2000、`coverImage` 不超过 512、`tags` 不超过 10 条且单条不超过 20、`gallery` 不超过 9 条且单条不超过 512。

#### Scenario: 一次只报第一个非法字段

- **WHEN** 请求同时缺少 `name` 且 `cityId` 指向不存在的城市
- **THEN** 返回 400 且 `errors` 恰含一个键，不同时报出两个字段

#### Scenario: 关联草稿帖子被拒而不是静默写入

- **WHEN** 管理请求把一个状态非 `published` 的帖子关联到景点
- **THEN** 返回 400 且 `errors` 的键为 `postId`，关联表不新增该行

#### Scenario: 无管理令牌无法写入

- **WHEN** 请求 `/api/admin/attractions` 而不携带 `X-Admin-Token`
- **THEN** 返回 401，景点表行数不变

### Requirement: 未发布景点对所有读写面合流为不可区分的 404

系统 SHALL 使状态非 `published` 的景点在三个公开读端点与两个用户写端点上返回与"该景点不存在"逐字节相同的 404，MUST NOT 让调用方用状态码差异枚举出哪些 id 是未发布景点。

#### Scenario: 草稿与不存在的响应逐字节相同

- **WHEN** 分别请求一个草稿景点的详情与一个从未存在的 id
- **THEN** 两次响应的状态码与响应体逐字节相同

### Requirement: 参数校验一律以 400 字段级错误报出

系统 SHALL 以原始字符串接收全部查询参数并手工解析，非法值 SHALL 返回 400 与 `{"errors":{"<字段>":"中文文案"}}`；401/404/409 类失败 SHALL 返回 `{"error":"<稳定错误码>","detail":"<中文文案>"}`，状态码与错误码 SHALL 由单一枚举给出。本域 MUST NOT 使用 422 档，也 MUST NOT 在同一响应内混用两种外壳。

#### Scenario: 越界页大小不是框架的 400

- **WHEN** 请求 `?pageSize=abc` 与 `?pageSize=101`
- **THEN** 两者都返回 400 且体为 `{"errors":{"pageSize":…}}`，形状由本域给出而非类型转换失败
