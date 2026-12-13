# add-homepage-site-chrome — design

## 方案概述

站点外框挂在根布局（`app/layout.jsx`）：`SiteHeader`（client，需监听滚动与抽屉开合）→ `<main id="main">` → `SiteFooter`（RSC，零 JS）。导航与页脚的链接形态收敛到 `content/nav.config.ts` 单一来源，`href` 一律由 `navHref()` 派生：锚点分支强制经 `homeAnchorHref()`，路由分支收紧到 `Route` 联合类型，因此配置文件里不出现任何裸 href 字符串，也不可能写出指向未定义路由的字面量。

视觉层不引入任何动画库：品牌色与动效时长进 `globals.css` 令牌（`@theme inline` 的 `--color-brand-*` + `:root` 的 `--fx-*`），可组合的表达交给 `fx-*` 工具类，组件层只引用令牌、不写死颜色值。

## 关键决策

**D-1 顶栏 CTA 文案独立为「问 AI」，不复用 `AI_CTA.label`。** `styling.test.mjs` 钉死整页 `>Stuck in China? Ask now<` 恰好一次，该文案的唯一持有者是 Hero；顶栏若复用同一 label 会立刻破断言，也让首屏出现两个同文案主 CTA 抢转化焦点。

**D-2 社链图标存语义键而非组件引用。** 初版写 `icon: Github`（lucide），`npx vitest run` 与 `next build` 同时失败：`Export Github doesn't exist in target module`——lucide-react 1.x 已移除全部品牌图标。改为内容层只声明 `icon: 'github'`（zod `z.enum(['github'])` 仍是构建期硬校验），真实 SVG 由 `site-footer.tsx` 的 `SOCIAL_ICONS` 映射持有：内容配置保持图形无关，新增社链只加一个键。

**D-3 `NavItem.id` 刻意不叫 `top-spots`。** 既有纪律要求 `'top-spots'` 字面量在 `src/` 只出现在 `lib/home-anchors.ts`；导航项若用同名 id，要么复制字面量、要么被 grep 误判。导航项用语义中立的 `spots`，落点仍走 `HOME_ANCHORS.TOP_SPOTS`。

**D-4 动效实现分层：令牌进 CSS，组合进 `fx-*`，组件只引用令牌。** keyframes、多层渐变遮罩、conic 描边无法用 Tailwind utility 表达，硬写会变成组件里的 `style={{...}}` 字符串（不可复用、不可审计、颜色易绕过令牌）。故 `globals.css` 只放三类东西：`@theme inline` 的 `--color-brand-*`、`:root` 的 `--fx-*`（时长/缓动/位移）、`.fx-*` 工具类；组件层出现颜色字面量即视为违规。

**D-5 `Reveal` 用"渐进增强"而非 SSR 隐藏。** SSR 必须直出完整内容并带 `data-fx-state="idle"`，隐藏态只写在 `@media (scripting: enabled)` 内。若把 `opacity: 0` 写成基础态，则 JS 失败、爬虫与关闭 JS 的场景会读到空白页；降级靠层叠顺序而非 `!important`，保证 `prefers-reduced-motion` 时直接可见。

**D-7 顶栏挂在根布局而非首页路由组，接受其影响面。** 放在 `app/layout.jsx` 才能给所有路由一致的外框，也让 `href="#main"` 跳转链接在任意页面成立。代价是占位页（`/assistant`、`/community`、`/spots`）也获得顶栏与页脚——这是有意结果：它们本就是同站页面，无外框反而是缺陷。由此派生一个真实约束：顶栏静止态不能用浅底，否则占位页白底上的白色导航文本不达 AA，故取 `bg-slate-950/70`。

**D-8 光晕类装饰必须落在被裁切的区块内。** `fx-orb-aurora` 关键帧含 translate，装饰元素用绝对定位外溢是常规做法，但只要父区块没有 `overflow-hidden`，位移就会撑大文档宽度。这不是审美问题而是布局缺陷，只能靠实测 `scrollWidth - clientWidth` 发现，DOM 断言测不到。

## 风险与取舍

| 风险 | 处置 |
| --- | --- |
| 动效造成 CLS 或首屏卡顿 | 全部动效只用 `transform`/`opacity`（合成层），不动 layout 属性；入场为 stagger translate+fade，不改变盒模型尺寸 |
| 顶栏 sticky 遮挡锚点内容 | 由 D-9 的 `scroll-margin-top` 统一解决，而非在每个 section 上手写 `pt` |
| 半透明顶栏在浅色页面上对比度不足 | 静止 `/70` 深底 + 滚动 `/90`，按白底占位页校验 AA |
| 新增外链（GitHub）失效或成为跟踪源 | `target="_blank" rel="noreferrer noopener"`；URL 只在 `nav.config.ts` 出现一处 |
| 权限开关不一致（顶栏显示 AI 入口而页面关闭） | 顶栏两处 CTA 与 Hero/区块同样 gate `FEATURES.AI_CHAT`，由 `site-chrome.test.tsx` 断言同开同关 |

**D-9 滚动偏移放在全局 CSS 而不是各区块。** `section[id] { scroll-margin-top: 5rem }`（80px > 顶栏 64px）一条规则覆盖全部 4 个锚点，避免每加一个区块就重复一次魔数。

## 已知的验证边界

单元与产物测试能覆盖结构、可达性属性与 SSR 直出，覆盖不了渲染几何（截断、溢出、落点、对比度）。因此本单元的验收刻意分两层，且第二层用生产构建（`next build` + `next start`）而非 dev server：dev 的 HMR 遮罩与图片白名单报错会污染 Console 判读，且 prod 的静态直出形态与产物测试一致。Playwright 视觉回归与 axe 全量扫描未在本单元引入，继续归 `add-frontend-e2e-toolchain`。
