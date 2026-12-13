# add-homepage-feature-nav

状态：archived（2026-12-13，经用户"开工 feature-nav"批准开工；apply 验证全绿后 git 逐项批准（三项均"按照你推荐的来"），子仓 `b5ad767`/主仓 `c686f74` 推送完成后归档）

## Why

homepage 6 单元中最后一个零依赖静态单元（`openspec/homepage/homepage-feature-nav.md`）：三张一级入口卡（社区/景点攻略/AI 助手）把"这不是我想要的板块"的访客在浏览深度 2 一键分流到对的产品域。同时兑现规格 §6/§8 的职责：三消费方（Hero 主 CTA、ai-entry 区块、导航 AI 卡）的 `FEATURES.AI_CHAT` 一致性合页用例归本单元统一断言。复用面已就位：`Card asChild`、`SectionHeader`、flag/ROUTES 常量均系既有底座。

## What Changes

- **`src/lib/routes.ts`（扩展）**：追加 `ROUTES.COMMUNITY = '/community'`、`ROUTES.GUIDES = '/spots'`（本单元首次定义；目标页本体属各域边界，短期 404 属预期，同 `/assistant` 先例）。
- **`src/content/feature-nav.ts`（新，契约文件）**：`FeatureNavCard`（id 三元封闭联合 / title 2–8 / subtitle 5–40 / icon LucideIcon / href Route / flag `FeatureKey = keyof FEATURES | 'ALWAYS'`）+ `FEATURE_NAV_CARDS`（zod 于模块加载校验：长度恒 3、id 联合不重复）+ `visibleNavCards()`（按 flag 过滤、保持声明序、0 卡 console.warn 防全误关）。
- **`src/components/home/feature-nav.tsx`（新）**：RSC 区块（`id="feature-nav"`），`<ul aria-label="功能导航">` × 过滤后 1..3 卡（Card asChild 包 next/link，可访问名 = 标题 + "：" + 副文案 sr-only 拼接，icon aria-hidden）；网格自适应纯函数 `gridItemClass(total, index)`（375 单列 / 768 两列且 3 卡第三张通栏 / 1366 三列；2 卡两列、1 卡通栏不留孤列）。
- **`src/app/(home)/page.tsx`（扩展）**：AiSceneCards 之后挂 `<FeatureNav />`（默认无区块标题纯三卡，规格 §6 默认形态）。
- **flag 一致性合页用例**：扩展 `flag-consistency.test.tsx` 为三消费方（FeatureNav 加入 renderPair）——flag=false 时 AI 卡与场景卡区块、Hero 主 CTA 同时消失，社区/攻略卡在场。
- 不新增运行时依赖（zod/lucide-react/radix-ui 均已在）。

## Impact

- 关联规格：新增 capability `homepage-feature-nav`（4 条 ADDED）；`homepage-hero`、`homepage-ai-entry` 稳态规格零修改（ROUTES 加键不动既有值；hero.config zod 的 `z.enum([ROUTES.AI_CHAT])` 不受 Route 联合扩充影响）。
- 页面结构：首页第三区块；唯一 h1、既有区块结构零影响。
- 浏览器层验收（hover prefetch、新标签打开、3/2/1 卡三档截图、tap ≥44px、axe、死链 crawl）延续分层口径，追加登记 `add-frontend-e2e-toolchain`。
- 口径张力两条以稳态为准（design D-1/D-2 记录）：flag 文件取已落稳态的 `lib/features.ts`（规格 §4 原文 `lib/flags.ts` 为早期设想）；AI 卡 href 用常量 `ROUTES.AI_CHAT=/assistant`（规格 §Out-of-Scope 的 `/ai` 系举例措辞）。
- 卡片标题/副文案为暂定中文文案（1.3 定稿项，同 A4 债务族），单点 `feature-nav.ts` 替换。
