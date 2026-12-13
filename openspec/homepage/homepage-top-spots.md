# homepage-top-spots — 热门景点榜（Top 10）完整规格

> 首页热门景点排行榜：近 7 天攻略浏览量倒序的 Top 10 景点卡片，接受编辑推荐位覆盖。模块定位与目标：用单一热度信号（近 7 天攻略浏览量）给新访客"现在大家都在看什么"的即时答案，并承担首页 → 景点攻略域的主导流。技术约束同 `homepage-hero.md`（React + Next.js App Router、Tailwind CSS + shadcn/ui、mobile-first、next/image）。

## 1. 模块边界

### 包含（In Scope）
- 榜单区块 `SpotsRanking`：标题"热门景点"、名次徽章、景点封面、景点名、近 7 天浏览数、`推荐` 徽章（editorial 条目）。
- 排序口径消费：近 7 个自然日（T-7 至 T-1，不含当天）攻略浏览量倒序，Top 10；数据仅经 `homepage-data-aggregation` 读接口获取，不直查业务表。
- 编辑推荐位覆盖展示：`source="editorial"` 条目渲染 `推荐` 徽章，名次即接口 `rank`（覆盖算法归数据单元实现，本单元只渲染）。
- 点击卡片跳转景点攻略详情 `/spots/[id]`（`next/link`；目标页本体 Out of Scope）。
- 数字格式化（万以下千分位、万以上 `x.x万`）、封面 `next/image` 响应式加载。
- 区块级降级：接口失败/超时渲染定高占位；数据为空数组时整块不渲染。

### 不包含（Out of Scope，且不在其余任何单元）
- 浏览量埋点采集与实时性（README 假设 A7）、聚合任务与覆盖算法实现（归 `homepage-data-aggregation`）。
- 按城市/兴趣的分类榜、千人千面推荐、独立榜单页与分页。
- 景点详情页 `/spots/[id]` 的任何实现。

## 2. 页面结构与交互流程

```
app/(home)/page.tsx
└─ <ErrorBoundary fallback={<HomeBlockSkeleton blockId="top-spots" />}>
   └─ <SpotsRanking />                    (RSC；容器 id="top-spots" 供 Hero 锚点滚动)
      ├─ SectionHeader   标题 + 辅助说明"按近 7 天热度排序"
      └─ <ol class="ranking-grid">
         └─ <SpotCard ×N>                 (shadcn/ui Card asChild 包 next/link)
            ├─ RankBadge(1..10)           视觉数字 aria-hidden + sr-only"第 x 名"
            ├─ next/image cover(4:3)      sizes 按断点网格档
            ├─ 景点名                      单行 truncate
            ├─ ViewsLabel                 "近7天 {views_7d}"
            └─ RecommendedBadge           仅 source="editorial"
```

交互流程：SSR 阶段 RSC 调 BFF `/api/home/top-spots`（3s 超时预算）→ 成功则直出列表；无客户端取数、无轮询，重新进页即重新取数。

## 3. 核心场景

正常路径

- WHEN 接口返回 10 条 THEN 渲染 10 张卡、名次徽章 1–10 连续 AND 首屏内卡片随 HTML 直出（RSC），无骨架闪烁。
- WHEN 某条目 `source="editorial"` THEN 该卡渲染 `推荐` 徽章且名次与接口 `rank` 一致 AND `source="auto"` 条目无该徽章。
- WHEN `views_7d = 12345` THEN 展示 `1.2万`（一位小数向下取整）AND `views_7d = 9876` 展示 `9,876`。
- WHEN 访客点击第 3 名卡片 THEN 跳转 `/spots/{spot_id}` AND hover 阶段 prefetch 已触发（Playwright network 断言）。

异常路径

- WHEN 接口 500 或超时（>3s）THEN `ErrorBoundary` 渲染 280px 定高骨架 AND 页面其余区块正常渲染、Hero LCP 不受拖累。
- WHEN 接口返回空数组 `[]` THEN 区块整体不渲染（无空壳标题、无 DOM 残留）AND 前端日志区分"业务空"与"接口错"两条路径。
- WHEN 返回条数 < 10 THEN 按实际条数渲染 AND 名次徽章仍从 1 连续编号。
- WHEN 封面图加载失败 THEN 该卡显示品牌渐变占位 AND 其余信息正常、布局不位移（CLS 贡献 0）。
- WHEN 返回数据违反契约（重复 `spot_id`/缺字段）THEN 前端防御性去重并丢弃非法条、继续渲染 AND 上游回归由 `homepage-data-aggregation` 的 OpenAPI schema 快照在 CI 拦截。

## 4. 数据结构

消费 DTO 为 `homepage-data-aggregation` 契约的消费侧镜像（由 codegen 生成，禁止手改）：

```ts
interface TopSpot {
  rank: number;          // 1..10；服务端已按覆盖算法排序，前端不再排序
  spot_id: string;       // 非空；用于 /spots/[id]
  title: string;         // 1..80 字符；渲染单行 truncate
  cover_url: string;     // 绝对 URL；域名须在 next.config images.remotePatterns 白名单
  views_7d: number;      // ≥0 整数；近 7 自然日 Σ关联攻略浏览量（口径见数据单元 §4）
  source: "auto" | "editorial";
}

// SpotsRanking 无业务 Props（RSC 自取数）；子组件契约：
interface SpotCardProps { item: TopSpot }
interface HomeBlockSkeletonProps { blockId: "top-spots"; height?: number /* 默认 280 */ }
```

BFF 层：`/api/home/top-spots` 透传上游 + `AbortController` 3s 超时 + 上游错误映射为异常（触发 ErrorBoundary），不做数据加工。

## 5. 响应式与可访问性

- 375px：横向滑动列表（`overflow-x-auto` + `snap-x`，卡宽 240px、右露下一卡 16px 作可滑提示）；768px：两列网格；1366px：五列两行。`sizes` 与断点一一对应。
- 列表用 `<ol>` + `aria-label="热门景点 Top 10"`；名次数字 `aria-hidden` + `sr-only`"第 x 名"；`推荐` 徽章同规则附 `sr-only` 说明。
- 整卡为单一链接（卡内无嵌套可聚焦元素），焦点环与 shadcn `Card` hover 态一致；横滑容器支持键盘左右键滚动。
- 对比度：徽章文字对底 ≥ AA；`views_7d` 次要文本 ≥ AA-large。

## 6. 依赖与复用关系

- 有依赖 → `homepage-data-aggregation`：唯一数据源与契约冻结方；本单元可对 mock 契约（MSW）并行开发，联调点为聚合任务上线。与 `homepage-hot-posts` 无相互依赖，可并行。
- 复用：`HomeBlockSkeleton`（与 hot-posts 共用，按 `blockId` 定高）、`RankBadge`/`ViewsLabel`（导出供 hot-posts 复用）、shadcn/ui `Card`、`ROUTES.SPOT_DETAIL`。
- 被依赖：`homepage-hero` 次级引导的目标锚点 `#top-spots` 由本单元挂载；锚点 id 以 `HOME_ANCHORS` 常量单一来源管理（与 `routes.ts` 同目录），变更需同步 Hero。

## 7. ACCEPTANCE Checklist

功能

- [ ] MSW 契约数据（10 条含 2 条 editorial）下，名次、`推荐` 徽章位置、去重断言通过（vitest + testing-library）
- [ ] `views_7d` 格式化边界快照：0 / 999 / 9876 / 10000 / 999999
- [ ] 点击卡片 URL 为 `/spots/{spot_id}`；hover prefetch 断言（Playwright）
- [ ] 空数组 → 容器不存在于 DOM；接口 500 → 280px 定高骨架

契约与集成

- [ ] 消费侧类型由 OpenAPI schema codegen 生成，CI diff 为空即通过
- [ ] BFF 3s 超时生效（MSW delay 4s 用例触发 fallback）

响应式与可访问性

- [ ] 375/768/1366 截图对比无溢出；375px 横滑可触达第 10 卡
- [ ] axe 扫描 0 violation：`<ol>` 语义、sr-only 名次、单链接卡结构
- [ ] 接口失败前后 CLS < 0.1（Playwright perf 断言）

交付物

- [ ] `SpotsRanking` 接入 `app/(home)/page.tsx`，与 Hero 的 `#top-spots` 锚点滚动联调用例通过
- [ ] CI 全绿（截图对比、axe、契约 codegen 三类均含）

## 8. 与 PRD 的对应

对应 1.3 产品要求"首页展示热门景点榜（近 7 天攻略热度）"；依赖 1.4 的 `page_view_stats`、`recommend_slots`、景点/攻略实体概要。数据依赖：需要 API（唯一入口 `/api/home/top-spots`）。与其他单元依赖：有 → `homepage-data-aggregation`（契约先行可并行）。
