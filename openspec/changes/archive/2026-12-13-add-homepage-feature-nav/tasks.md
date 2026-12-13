# add-homepage-feature-nav — 实施任务

顺序即依赖；RED 先于 GREEN（TDD）。

## 1. RED（测试先行，记录失败）

- [x] 1.1 新增 `src/__tests__/feature-nav.test.tsx`：三卡 href 顺序等于声明序（COMMUNITY→GUIDES→AI_CHAT）；真实 `<a href>`；zod 负例（未知 id/副文案 41 字符/标题 1 字符）；`visibleNavCards` 表驱动（3/2/1/0 卡，0 卡 console.warn 一次）；`gridItemClass` 表驱动（total=3 index=2 与 total=1 含 md:col-span-2 lg:col-span-1，其余无 span）；a11y 结构（ul aria-label="功能导航"、可访问名含标题+：+副文案、icon aria-hidden、无 h1）。
- [x] 1.2 扩展 `src/__tests__/flag-consistency.test.tsx`：renderPair 加入 FeatureNav——flag=false 时 nav 输出无 `/assistant` 卡且 `/community` `/spots` 在场；flag=true 三卡在场。合页 CTA 计数用例扩展（nav AI 卡文本不含 CTA 文案，合页 "Stuck in China? Ask now" 仍恰一次——扩展 hero.test 合页或本文件断言）。
- [x] 1.3 扩展 styling 冒烟：首页 HTML 含 `id="feature-nav"` 与三卡标题文本。运行记录 RED。

## 2. GREEN（实现）

- [x] 2.1 `src/lib/routes.ts`：追加 COMMUNITY='/community'、GUIDES='/spots'（D-1 注释含 404 预期）。
- [x] 2.2 `src/content/feature-nav.ts`：FeatureNavCardSchema（zod：id 三元联合/title 2–8/subtitle 5–40/icon 非空/href Route 值集/flag 枚举含 ALWAYS）+ `FEATURE_NAV_CARDS`（长度恒 3）+ `visibleNavCards()`（声明序 + 0 卡 warn）+ `gridItemClass()`。
- [x] 2.3 `src/components/home/feature-nav.tsx`：RSC 区块（id="feature-nav"、ul aria-label、Card asChild 包 Link、sr-only 可访问名、icon aria-hidden、gridItemClass 装配、0 卡 null）。
- [x] 2.4 `src/app/(home)/page.tsx`：AiSceneCards 之后挂 `<FeatureNav />`。
- [x] 2.5 `npm test` 全绿 + `tsc --noEmit` exit 0。

## 3. 债务登记

- [x] 3.1 backlog `add-frontend-e2e-toolchain` 追加本单元判据（prefetch 网络/新标签/3-2-1 卡三档截图/tap≥44px/axe/死链 crawl 三卡）。
- [x] 3.2 检查点落 `tasks/sessions/`（含 D-1/D-2 口径张力记录）。

## 4. 验证与收口

- [x] 4.1 主仓 `make verify` exit 0 + `make healthcheck` 无新增 WARN/FAIL。
- [x] 4.2 `npx openspec validate add-homepage-feature-nav --strict` 通过。
- [x] 4.3 AskUserQuestion 请示 git 提交/推送（子仓分支方案）与归档时机（逐项，勿代决）。

## 验证证据（apply 收口 + 归档）

- RED：3 文件失败（feature-nav.test.tsx 文件级收集失败 + hero/flag-consistency 扩展用例 4 failed），根因 = `@/content/feature-nav`/`@/components/home/feature-nav` 缺模块 + ROUTES 缺 COMMUNITY/GUIDES；既有 26 用例零回归
- GREEN：`npm test` 73/73（新增 25：feature-nav 15 + flag-consistency +1 + hero 合页扩展 + styling 冒烟 +1 等）、`npx tsc --noEmit` exit 0（含 __tests__，next build 亦 type check）
- 主仓：`make verify` exit 0、`make healthcheck` 0 WARN 0 FAIL（唯一在途=本变更四件套齐备）、`validate add-homepage-feature-nav --strict` 通过
- git（逐项批准，三项均按推荐）：frontend 新分支 `feature/homepage-feature-nav` `b5ad767`（8 files +389/−8，自 84aae72 起出）已推 origin 并 ls-remote 确认；主仓 `c686f74` 已推 origin/main（gitlink 84aae72→b5ad767）
- 归档：delta 4 条 ADDED 合入 `openspec/specs/homepage-feature-nav/spec.md`（补 Purpose；R2 措辞按实现校正为 `visibleNavCards` 纯函数）；specs/README 清单追加；architecture.md 组件行 + 首页链路 bullet 同步；本目录移入 `archive/2026-12-13-add-homepage-feature-nav/`
