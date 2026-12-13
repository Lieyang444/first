# homepage-hot-posts — 热门问题/帖子流（Top 10）完整规格

> 首页社区热门内容流：按回复数倒序的 Top 10 问题/帖子摘要卡片，接受编辑推荐位覆盖。模块定位与目标：用"讨论最活跃"信号把首页流量导向社区域，向新访客展示社区的互动氛围。技术约束同 `homepage-hero.md`（React + Next.js App Router、Tailwind CSS + shadcn/ui、mobile-first、next/image）。

## 1. 模块边界

### 包含（In Scope）
- 帖子流区块 `HotPostsFeed`：标题"热门讨论"、帖子摘要卡（类型徽章 `问答/讨论`、标题、作者昵称、回复数、最后回复相对时间、标签）。
- 排序口径消费：全量回复数倒序（无时间窗），Top 10；数据仅经 `homepage-data-aggregation` 读接口获取。
- 编辑推荐位覆盖展示：`source="editorial"` 渲染 `推荐` 徽章，规则与景点榜完全一致（共用组件）。
- 问题帖与普通帖两种样式的区分展示（`post_type` 驱动徽章与图标，版式同一）。
- 点击卡片跳转帖子详情 `/posts/[id]`（`next/link`；详情页本体 Out of Scope）。
- 区块级降级策略同 `homepage-top-spots`（失败定高占位、空数据整块不渲染）。

### 不包含（Out of Scope，且不在其余任何单元）
- 发帖/回复功能本身、帖子详情页 `/posts/[id]`。
- "关注的人的动态"时间线流、热度衰减加权（仅回复数单指标，不引入衰减公式）。
- 回复计数的落库维护（帖子域既有计数字段，本单元只消费）。

## 2. 页面结构与交互流程

```
app/(home)/page.tsx
└─ <ErrorBoundary fallback={<HomeBlockSkeleton blockId="hot-posts" />}>
   └─ <HotPostsFeed />                    (RSC；容器 id="hot-posts")
      ├─ SectionHeader   标题 + 辅助说明"按回复数排序"
      └─ <ol class="feed-grid">
         └─ <PostCard ×N>                 (shadcn/ui Card asChild 包 next/link)
            ├─ TypeBadge                  "问答" | "讨论"（post_type 驱动）
            ├─ 标题                       两行 line-clamp
            ├─ 作者行                      昵称 + "· {relativeTime}"
            ├─ ReplyCountPill             复用 ViewsLabel 同款 pill 样式，图标为对话气泡
            └─ TagChips(≤2)               超出 2 个折叠为 "+n"
```

交互流程：SSR 阶段 RSC 调 BFF `/api/home/hot-posts`（3s 超时预算）→ 直出列表；相对时间在 SSR 时以服务端时钟计算一次，不做客户端定时刷新。

## 3. 核心场景

正常路径

- WHEN 接口返回 10 条（含 `post_type="question"` 3 条）THEN 问答卡渲染 `问答` 徽章、讨论卡渲染 `讨论` 徽章 AND 两类卡片版式对齐、列表名次连续。
- WHEN `last_reply_at` 距当前 <24h THEN 时间展示"x 小时前" AND ≥24h 展示 `MM-DD`（同年）或 `YYYY-MM-DD`（跨年）。
- WHEN 某条目 `source="editorial"` THEN 渲染 `推荐` 徽章且名次与 `rank` 一致 AND 与 `homepage-top-spots` 的徽章组件渲染结果像素级一致（共用组件回归）。
- WHEN 帖子 `tags` 有 5 个 THEN 仅展示前 2 个 + `+3` 折叠标记 AND 无 hover-only 信息（折叠内容在详情页可见，卡上不隐藏关键信息）。

异常路径

- WHEN 接口 500 或超时（>3s）THEN 渲染 280px 定高骨架 AND 页面其余区块与 Hero LCP 不受影响。
- WHEN 接口返回空数组 THEN 区块整体不渲染 AND 前端日志按"业务空"分类记录。
- WHEN `author.nickname` 为 null（作者注销）THEN 作者行回落为"匿名用户" AND 时间戳与回复数仍正常展示（单字段缺失不拖垮整卡）。
- WHEN 返回条数 < 10 THEN 按实际条数渲染 AND 名次仍从 1 连续编号。
- WHEN `reply_count` 字段缺失或为负（契约违约）THEN 丢弃该条并继续渲染其余 AND 上游由数据单元 schema 快照在 CI 拦截。

## 4. 数据结构

消费 DTO 为 `homepage-data-aggregation` 契约的消费侧镜像（codegen 生成，禁止手改）：

```ts
interface HotPost {
  rank: number;            // 1..10；服务端已排序
  post_id: string;         // 非空；用于 /posts/[id]
  title: string;           // 1..120 字符；渲染两行 line-clamp
  author: { nickname: string | null };   // null 渲染为"匿名用户"
  reply_count: number;     // ≥0 整数；帖子域既有计数字段（口径由数据单元保证）
  last_reply_at: string;   // ISO8601 UTC；SSR 时按服务端时钟转相对时间
  post_type: "question" | "discussion";
  tags: string[];          // 0..10 项；展示前 2 个
  source: "auto" | "editorial";
}

interface PostCardProps { item: HotPost }
// HomeBlockSkeleton 复用 homepage-top-spots 定义，blockId="hot-posts"
```

BFF 层：`/api/home/hot-posts` 透传 + 3s `AbortController` 超时 + 错误映射为异常，不做数据加工。

## 5. 响应式与可访问性

- 375px：单列纵排，卡片 tap 目标 ≥44px；768px：两列；1366px：两列宽卡（标题利用横向空间减至一行）。
- 列表用 `<ol>` + `aria-label="热门讨论 Top 10"`；`问答/讨论/推荐` 徽章均有 `sr-only` 等价文本；回复数以 `sr-only`"x 条回复"补语义（pill 图形 aria-hidden）。
- 整卡单一链接、焦点环与 `homepage-top-spots` 的 `SpotCard` 同款式（同族组件保持同一交互语言）；键盘 Tab 依次触达 10 卡。
- 徽章与 pill 配色沿用 shadcn 语义 token（`secondary`/`primary`），对比度 ≥ AA；时间戳次要文本 ≥ AA-large。

## 6. 依赖与复用关系

- 有依赖 → `homepage-data-aggregation`：唯一数据源与契约冻结方（回复计数经其统一读模型出口，满足"榜单唯一数据源"约束）；可对 MSW mock 契约并行开发。与 `homepage-top-spots` 无相互依赖，可并行。
- 复用：`HomeBlockSkeleton`、`RankBadge`、`RecommendedBadge`、`SectionHeader`（均与 top-spots 共用，来自 `components/home/ranking/`）；相对时间工具函数 `formatRelativeTime` 收进 `lib/time.ts`（Hero 不使用，两榜共用）。
- 被依赖：无。`ROUTES.POST_DETAIL` 常量本单元首次定义，后续帖子域复用。

## 7. ACCEPTANCE Checklist

功能

- [ ] MSW 契约数据（10 条，含问答 3 条、editorial 2 条、null 昵称 1 条）下，徽章、名次、"匿名用户"回落断言通过
- [ ] 相对时间边界快照：1h / 23h / 25h / 跨年各一档（固定 `Date` 注入）
- [ ] 点击卡片 URL 为 `/posts/{post_id}`；hover prefetch 断言（Playwright）
- [ ] 空数组 → 容器不存在；接口 500 → 280px 定高骨架；`author.nickname=null` 单字段回落

契约与集成

- [ ] 消费侧类型由 OpenAPI schema codegen 生成，CI diff 为空即通过
- [ ] BFF 3s 超时生效（MSW delay 4s 用例）

响应式与可访问性

- [ ] 375/768/1366 截图对比无溢出、两行 clamp 生效
- [ ] axe 扫描 0 violation；`<ol>` 语义、徽章 sr-only、单链接卡结构通过
- [ ] 与 SpotCard 的同族组件快照比对（徽章/pill 像素级一致）

交付物

- [ ] `HotPostsFeed` 接入 `app/(home)/page.tsx`；与 top-spots 共用的 ranking 组件抽出至 `components/home/ranking/`
- [ ] CI 全绿（截图对比、axe、契约 codegen）

## 8. 与 PRD 的对应

对应 1.3 产品要求"首页社区热门内容流（按回复热度）"；依赖 1.4 的帖子实体（含回复计数）与 `recommend_slots` 概要。数据依赖：需要 API（唯一入口 `/api/home/hot-posts`）。与其他单元依赖：有 → `homepage-data-aggregation`（契约先行可并行）。
