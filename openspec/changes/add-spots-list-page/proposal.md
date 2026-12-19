# Proposal — add-spots-list-page

## Why

`ROUTES.GUIDES = '/spots'`（`frontend/src/lib/routes.ts:9`）自 add-homepage-top-spots 起在册，
首页榜单卡片的详情链接也早已指向 `/spots/<id>`，但 `/spots` 本体一直未交付——feature-nav 点
「Guides」短期 404，是登记过的预期中间态（routes.ts:6 注释）。后端景点模块
（add-attractions-module）当前只覆盖 Java 侧读面，`/api/attractions` 尚未联调。列表页先用
mock 数据先行交付，可以把「城市筛选 / 排序 / 卡片网格 / 无限滚动」这套前端骨架先落地并钉上
测试，后端就绪后只需把取数函数换成经 BFF 的 fetch（同 PostsFeed 从直出页接力的形态），
交互层与数据层零重写。

## What Changes

- 新增 `frontend/src/content/mock-spots.ts`：Spot 类型（封面图、评分、评分数、城市、中英名称、
  标签）+ zod schema + 15 条 mock 数据（6 城市、评分 3.8–4.8、标签 11 种、含 2 条无封面），
  以及城市/排序白名单、筛选排序分页纯函数、URL 生成函数、响应式栅格常量。
- 新增 `frontend/src/content/spots-copy.ts`：页面英文文案单源（全站英文单语既有裁决，
  中文只作为景点名数据出现）。
- 新增 `frontend/src/components/spots/`：spot-list-card（卡片）、spot-city-filter（城市筛选
  链接组）、spot-sort-tabs（排序链接组）、spot-card-skeleton（骨架）、spots-feed（客户端无限
  滚动，模式同 components/posts/posts-feed.tsx 的在册约束）。
- 新增 `frontend/src/app/spots/page.tsx`：RSC 读 searchParams（city/sort），服务端直出第一页。
- 新增 4 个 Vitest 用例文件（mock 查询层 / 卡片 / 筛选排序 / 无限滚动）。

## Impact

- 关联能力：homepage-top-spots（复用 `spotDetailHref` 与 `SPOT_DETAIL_PREFIX`，不改其规格）、
  styling（只用语义令牌类与 fx-* 既有类，不加新令牌）。
- 不改后端、不新增 BFF 路由（mock 数据在构建期常量层，无网络请求）；后端 `/api/attractions`
  联调单元接手时，替换 `queryMockSpotPage` 消费点即可。
- `/spots/<id>` 详情页仍不在本单元范围（沿用「短期 404 属预期中间态」先例）。
- 测试：`npm test`（vitest）新增 4 文件；`npm run build` 承接类型与构建校验。
