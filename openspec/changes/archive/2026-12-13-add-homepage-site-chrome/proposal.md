# add-homepage-site-chrome

状态：apply 完成、验证全绿，待归档（propose 经人三项批准：提交到 `feature/homepage-feature-nav` / 补本 openspec 单元并归档 / 两处挂起远端推送一并执行）

依赖：已归档的 `add-homepage-hero`、`add-homepage-ai-entry`、`add-homepage-feature-nav`、`add-homepage-top-spots`。本单元不改后端、不改契约、不改取数形态。

## Why

首页此前是一个"区块堆叠页"：没有顶部导航、没有页脚、没有整页骨架，用户落到页面上只有 Hero 一块，看不到站点边界，也无法在区块间跳转或返回。要成为可用的标准首页，缺的是**站点外框**（顶栏 + 主体锚点 + 含版权与链接的页脚），而不是第五个内容区块。

同时首轮视觉评估发现页面"平、静态、缺层次"：无品牌色体系、无任何入场与滚动动效、卡片 hover 仅换文字颜色。

实施过程中用生产构建 + 真实浏览器逐屏实拍，暴露并修掉了 4 个**只有渲染后才会现形**的缺陷（这些不是可选打磨，是缺陷）：

1. **主标题被切**：`h1` 固定 `line-clamp-2`，而定稿标题 43 字符在桌面需 3 行 → 实际渲染为 `your AI travel…`。
2. **顶栏成灰带**：顶栏半透明坐在 Hero 之上（Hero 从顶栏下方开始），半透明深色叠白底 → 视起来是一条灰带，与深色 Hero 割裂。
3. **移动端横向溢出**：亮点区块的极光光晕在关键帧里平移，而该区块未裁切 → 390px 视口文档溢出 27px（可横向拖动）。
4. **锚点跳过去被压住**：sticky 顶栏 64px，但锚定区块无滚动偏移 → 点导航后 `#highlights` 顶边落在 -20px，区块标题藏在顶栏下。

## What Changes

新增（全部前端）：

- `components/site/site-header.tsx`：全站 sticky 顶栏（品牌、导航项、AI CTA、移动端抽屉 + Escape 收起、`href="#main"` 跳转链接）。
- `components/site/site-footer.tsx`：全站页脚（品牌与标语、三组链接、GitHub 外链、`© 年份 + 品牌` 版权行与免责行；社链图形用内联 Octicon GitHub mark）。
- `content/nav.config.ts`：品牌名/标语、导航项、页脚分组与社链的单一来源，构建期 zod 校验，`href` 一律经 `navHref()` 派生（锚点分支强制走 `homeAnchorHref()`，本文件不出现裸 href）。
- `content/highlights.ts`：4 条亮点与 Hero 事实条数据（`HERO_STATS` 的场景数与 `AI_SCENES.length` 同源），构建期 zod 校验。
- `components/home/highlight-grid.tsx`：`#highlights` 亮点区块（置于榜单之后，不移动任何既有区块）。
- `components/ui/reveal.tsx`：滚动进入视口渐显（IntersectionObserver，渐进增强）。

修改既有文件（收口，不扩散）：

- `app/layout.jsx`：挂顶栏/页脚，主体改为 `<main id="main">`，metadata 品牌化为 TripCopilot。
- `app/(home)/page.tsx`：装配亮点区块（榜单之后），静态区块包 `Reveal`。
- `components/home/hero-section.tsx`：加品牌视觉层（极光光晕、网格纹理、eyebrow 徽章、渐变标题、stagger 入场、事实条、装饰性 SCROLL 提示）；上顶 64px 与顶栏出血相接；**clamp 行数改为按断点给足**。
- `lib/home-anchors.ts`：锚点常量扩到 4 个（`HIGHLIGHTS`/`AI_SCENES`/`FEATURE_NAV` 等），区块与导航共用同一来源。
- `components/home/{section-header,spot-card,ai-scene-cards,feature-nav}.tsx`：统一 hover 观感（抬升 + 品牌色描边）与区块标题装饰条；后两者锚点 id 改引 `HOME_ANCHORS`。
- `app/globals.css`：品牌色与动效令牌、keyframes、`fx-*` 工具类、`section[id] { scroll-margin-top }`、`prefers-reduced-motion` 降级。
- `src/__tests__/site-chrome.test.tsx`（新增）与 `src/__tests__/styling.test.mjs`（增补站点外框的构建产物断言，复用同一次 build）。

**不改**：后端任何代码、`contracts/` 契约、榜单取数形态与 `Suspense` 边界、既有区块的 DOM 语义结构。

## Impact

- **受影响规格**：新增 capability `homepage-site-chrome`；MODIFIED `homepage-hero` 的背景/兜底需求（把 `line-clamp` 兜底细化为"行数按构建期长度上给定，定稿文案任何断点不得被截断"），并 ADDED 一条 Hero 首屏视觉构成需求。
- **受影响代码**：`frontend/src/` 下 7 新建 + 10 修改（17 files，+1143/−19 行），零新依赖。
- **新增外部图形**：GitHub 品牌图形——lucide-react 1.91 已移除全部品牌图标（`import { Github }` 在构建期即 `Export Github doesn't exist`），故内容层只声明语义键 `icon: 'github'`，SVG 由渲染层持有。
- **验收分层**：结构/可达性/flag 一致性/构建产物由 vitest（17 files 129 tests）覆盖；4 个渲染期缺陷由生产构建（`next build` + `next start`）+ Chrome DevTools Protocol 实测覆盖（溢出量、锚点落点、标题行数、opacity）；Playwright 截图对比与 axe 全量扫描仍归既有 backlog `add-frontend-e2e-toolchain`。
- **风险与回滚**：顶栏/页脚挂在根布局，影响**所有路由**而非仅首页——占位页（`/assistant`、`/community` 等）也获得外框，这是有意结果；静止态顶栏取 `/70` 深底以保证白底占位页上的白色导航文本仍达 WCAG AA。回滚 = revert 本单元单个提交，无数据与接口面影响。
