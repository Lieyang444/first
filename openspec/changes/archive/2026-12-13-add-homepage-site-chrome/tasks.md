# add-homepage-site-chrome — tasks

前置：人已在对话中批准 proposal（三项：子模块分支提交 / 补本单元并归档 / 两处远端推送）。

## 1. RED（测试先行）

- [x] 1.1 新建 `frontend/src/__tests__/site-chrome.test.tsx`：顶栏直出态（导航项 href 由 `navHref()` 派生、CTA 文案独立于 `AI_CTA.label`）、`FEATURES.AI_CHAT` 同开同关、页脚分组与社链属性、版权行。
- [x] 1.2 在 `frontend/src/__tests__/styling.test.mjs` 增补"站点外框 + 亮点区块参与 SSR 直出"产物断言（`aria-label="主导航"`、`href="#main"` + `id="main"`、`id="highlights"`、版权年份），复用文件内既有那次 build，不另起 describe。

## 2. GREEN（实现）

- [x] 2.1 `lib/home-anchors.ts` 扩锚点常量；`content/nav.config.ts` 落地品牌/导航/页脚/社链单源 + 构建期 zod 校验（社链图标为语义键，不引用组件）。
- [x] 2.2 `content/highlights.ts` 落地 4 条亮点 + `HERO_STATS`（场景数与 `AI_SCENES.length` 同源）+ 标题/副标题常量，zod 校验。
- [x] 2.3 `app/globals.css` 增品牌色令牌（`--color-brand-*`）、动效变量与 keyframes、`fx-*` 工具类；隐藏态只写在 `@media (scripting: enabled)` 内；`prefers-reduced-motion` 靠层叠顺序降级（不用 `!important`）。
- [x] 2.4 `components/ui/reveal.tsx`：IntersectionObserver 渐显，SSR 直出 `data-fx-state="idle"` 的完整内容；无 IO 环境直接置 shown。
- [x] 2.5 `components/site/site-header.tsx`：sticky 顶栏 + 滚动加深 + 渐变分隔线 + 跳转链接 + 桌面导航 + 移动端抽屉（Escape 收起、焦点回按钮）；两处 CTA 均 gate `FEATURES.AI_CHAT`。
- [x] 2.6 `components/site/site-footer.tsx`：RSC 页脚（光晕、品牌区、社链 `target="_blank" rel="noreferrer noopener"`、三组链接、`© {year}` + 免责行）。
- [x] 2.7 `components/home/highlight-grid.tsx`：`#highlights` 区块（h2 归 `SectionHeader`，卡片图标 `aria-hidden`）。
- [x] 2.8 `components/home/hero-section.tsx`：视觉层（光晕/网格/eyebrow/渐变标题/stagger/事实条/装饰性 SCROLL 提示，均非链接）。
- [x] 2.9 `app/layout.jsx` 挂顶栏 + `<main id="main">` + 页脚，metadata 品牌化；`app/(home)/page.tsx` 把亮点区块插在榜单**之后**并给静态区块包 `Reveal`（榜单不包，避免掩盖 Suspense 替换）。
- [x] 2.10 既有区块 hover 观感统一（`fx-lift fx-ring-hover`）、区块标题装饰条；`ai-scene-cards`/`feature-nav` 锚点 id 改引 `HOME_ANCHORS`。

## 3. 渲染期缺陷修复（生产构建 + DevTools 实测驱动）

- [x] 3.1 标题截断：`h1` 固定 2 行 clamp 把定稿标题切成 `your AI travel…` → 改为按 zod 长度上限给足行数（`line-clamp-5 md:line-clamp-3`），副标题同理（`line-clamp-4 md:line-clamp-3`）。实测桌面/390px 均完整显示 3 行。
- [x] 3.2 顶栏灰带：Hero 上顶 64px（`-mt-16 pt-16`）与顶栏出血相接；静止态顶栏 `/55 → /70`、滚动态 `/85 → /90`（占位页白底上仍需达 AA）。实测顶栏与 Hero 无接缝。
- [x] 3.3 横向溢出：亮点区块补 `overflow-hidden`（光晕关键帧会平移出区块）。实测 390px 视口 `scrollWidth - clientWidth` 由 27 → 0。
- [x] 3.4 锚点遮挡：`globals.css` 增 `section[id] { scroll-margin-top: 5rem }`。实测点四个导航锚点后 section 顶边均落 80px（顶栏 64px），不再压住区块标题。
- [x] 3.5 渐显触发过晚：`Reveal` 阈值改为 `threshold: 0` + `rootMargin: 0px 0px 20% 0px`，避免快速滚动时先看到空白。

## 4. 债务登记（不在本单元做）

- [x] 4.1 dev 模式图片白名单坑（`NEXT_IMAGE_HOSTS=images.example.com` 缺失时 `spot-cover.tsx` 全屏 Runtime Error，prod 只走 fallback 故产物测试测不到）与 `frontend/.env.local.example` 缺失，仍留在口头 pending，未擅自写 `tasks/backlog.md`。
- [x] 4.2 Playwright 视觉回归与 axe 全量扫描：继续归 `add-frontend-e2e-toolchain`。本单元只做了人工 + DevTools 定向实测。

## 5. 验证与收口

- [x] 5.1 `npx tsc --noEmit` 通过。
- [x] 5.2 `make verify`（lint + typecheck + test）exit 0：后端 101 项、前端 17 files / 129 tests 全绿。
- [x] 5.3 `openspec validate add-homepage-site-chrome --strict` valid。
- [x] 5.4 生产构建证据（非 dev server）：`next build` + `APP_ORIGIN=http://localhost:3210 next start` → 首页 200、`/api/home/top-spots` 200 `x-cache: HIT`、榜单 10 卡直出（`aria-busy` 清除、无骨架残留）。
- [x] 5.5 浏览器 Console：error/warn 0（61 条缓冲全为 log 级）。
- [x] 5.6 移动端 390×844 实测：无横向溢出、汉堡 44×44、抽屉开合 + Escape 收起 + 焦点回按钮、无障碍树顺序正确（跳转链接为首个可聚焦节点）。
