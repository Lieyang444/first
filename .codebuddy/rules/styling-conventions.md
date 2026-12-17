---
description: 前端视觉与样式约定——Tailwind v4 CSS-first 令牌、shadcn/ui 接入、颜色两级令牌与对比度、留白刻度 fx-shell/fx-section、.fx-* 装饰层、移动优先断点、触控尺寸、动效降级、next/image 层级。写 globals.css、components/ui、任何 className 或做页面视觉时读此文。
alwaysApply: false
enabled: true
---

# styling-conventions — 样式与视觉约定

适用范围：`frontend/src/app/globals.css`、`frontend/src/components/**`、`frontend/src/app/**` 的一切 `className` 与样式改动。证据路径省略前缀 `frontend/src/`（`components/`、`app/`、`content/`、`__tests__/` 均相对 `frontend/src/`；写作 `src/...` 时同样相对 `frontend/`）。结构约定见 `.codebuddy/rules/frontend-conventions.md`。

## 1. 技术底座（Tailwind v4 是 CSS-first，不是 tailwind.config.js）

- 入口在 `src/app/globals.css` 顶部三行 import：`tailwindcss` → `tw-animate-css` → `shadcn/tailwind.css`。**没有 `tailwind.config.js`**，不要新建；主题一律走 CSS 的 `@theme inline`。
- 令牌分两层，方向不能反：`:root` 里放 `--fx-*` 原始令牌（真实 oklch 值、clamp 刻度），`@theme inline` 把它们**接进 utility 命名空间**（`--color-surface-hero: var(--fx-surface-hero)`），组件层因此只写类名。新增颜色要**同时**落这两层，只落一层会出现"令牌存在但没有对应 utility"。
- shadcn（Radix base）生成的 `components/ui/*` 用语义类（`bg-background` / `text-muted-foreground` / `ring-brand-ink-a/60`），不改它的语义类语义。
- 深色模式有底座（`@custom-variant dark (&:is(.dark *))`）但**不是当前交付面**：不要在没有变更要求时就地为暗色补一整套令牌，那会把未验收的表面带进线上。

## 2. 颜色：两级品牌令牌 + 组件层零字面量

同一支颜色无法同时满足"深底上够亮"与"浅底上承白字"，所以品牌色分两级，**用错级是这个仓库最常见的视觉缺陷**：

| 令牌 | L / 用途 | 硬约束 |
| --- | --- | --- |
| `--color-brand-a/b/c/glow` | 装饰级（chroma 0.08~0.15）：光晕、描边、渐变、深底上的图形 | **不得**用作浅底正文色（对浅底仅 2.9:1） |
| `--color-brand-ink-a/b/c/glow` | 文字与 CTA 级：L ≤ 0.52 | 白字压在其上 ≥ 4.5:1 |
| `--color-on-brand` | `oklch(0.99 0.005 250)` | 写在品牌渐变底上的文字用它，不写 `text-white` |

- 判据是**实算**的：`src/__tests__/contrast.test.mjs` 直接从 `globals.css` 解析 `oklch()` 值、换算 sRGB 相对亮度、按 WCAG 2.1 算对比度，并要求半透明令牌先摊平到底色（含"刻意偏暗的照片底"与"遮罩合成后仍达 AA"两组判据）。改颜色 = 改令牌 = 该文件重算；写在组件里的颜色绕不开这条，也不该绕。
- 该文件还有一条**反向断言**：装饰级品牌色对浅底必须**低于** AA。把它调亮到能过正文判据会让这条反向断言红——那不是 bug，是在提醒你在跨级误用。
- 组件层禁止颜色字面量，扫描正则覆盖 `slate-\d`、`white/`、`text-white`、`bg-white`、`border-white`、`from-*-<数字>`、`to-*-<数字>`、`#hex`。当前钉住 4 个文件（`site-header`、`hero-section`、`hero-background`、`hero-actions`）；**新建视觉件请自觉按同一口径写**，别指望"还没被扫到"。
- 半透明叠加用 `color-mix(in oklab, …)`（现仓写法），不要手算 rgba 十六进制。

## 3. 留白：用刻度类，不要自己写 px

区块节奏收敛成四个类，值由 `:root` 的 clamp 令牌决定（`--fx-shell-max: 72rem`、`--fx-shell-x: clamp(1rem,4vw,2.5rem)`、`--fx-section-y: clamp(3.5rem,8vw,8.5rem)`、`--fx-section-y-sm`、`--fx-grid-gap`）：

```277:285:frontend/src/app/globals.css
.fx-shell {
    margin-inline: auto;
    width: 100%;
    max-width: var(--fx-shell-max);
    padding-inline: var(--fx-shell-x);
}
.fx-section { padding-block: var(--fx-section-y); }
.fx-section-sm { padding-block: var(--fx-section-y-sm); }
.fx-gap { gap: var(--fx-grid-gap); }
```

这条纪律在 CSS 自己的注释里就写着（同文件 275 行）："用在组件上时 MUST 同时删掉原来的 px / py 工具类——本文件不在 `@layer` 内，会压过工具类"。

- **用 `.fx-section` 时必须删掉该元素原有的 `py-*` / `px-*`**，否则两套留白叠加，刻度失去意义。这条最容易在"给已有区块加视觉效果"时踩到。
- 需要新刻度时改/加 `--fx-*` 令牌，不要在组件里写 `padding: 3rem`。

## 4. `.fx-*` 装饰层：什么进 CSS，什么留 utility

- 判据：keyframes、多层 `radial-gradient`、mask 挖空描边这类结构，Tailwind utility 表达不了 → 进 `globals.css` 的 `.fx-*` 层；能用 utility 表达的**一律用 utility**，不要为省事在 CSS 里堆 `.my-card`。
- 命名统一 `fx-` 前缀（与 shadcn 生成物区分）。当前有 `.fx-orb`/`.fx-float`/`.fx-enter`/`.fx-grid`/`.fx-cover-missing`/`.fx-text-brand`/`.fx-text-hero`/`.fx-ring-hover`/`.fx-lift`/`.fx-sheen`/`.fx-marquee`/`.fx-reveal`。
- **新增任何带动画的 `.fx-*` 类，必须同步 `@media (prefers-reduced-motion: reduce)` 清单**（该清单当前列 8 个选择器）。这个块刻意放在 `globals.css` 最后，靠层叠顺序覆盖前面的动画声明，**不用 `!important`**。
- 入场动画用纯 CSS（`.fx-enter` 的 stagger），"禁 JS 也照常播放"——动画不是内容的依赖。滚动渐显（`.fx-reveal`）是渐进增强：只有浏览器支持 `scripting` 媒体特性时才允许先隐藏。

## 5. 装饰层必须无害

任何纯装饰元素（光晕、网格纹理、高光、骨架）三件套齐备：`aria-hidden="true"` + `pointer-events-none`（否则会吃掉卡片 hover）+ 所在容器 `overflow-hidden`（否则会撑出横向滚动）。当前 `components/` 下 `aria-hidden` 已 29 处。

## 6. 响应式：移动优先

- 基线（无前缀）必须是移动端可用形态，`sm:` / `md:` / `lg:` 逐级增强。当前用量分布约为 `md:` 25、`sm:` 20、`lg:` 15、`xl:` 1、`2xl:` 0——**不要顺手补 `xl:`/`2xl:` 档**，除非确有该档的判据。
- 唯一的 `xl:` 用法是榜单 5 列档，且它以**常量**形式存在：`RANKING_LIST_CLASS`（`src/content/top-spots.ts:91`）导出类串，`spot-card.test.tsx` 逐档断言（含 `overflow-x-auto`、`snap-x`、`md:grid-cols-2`、`xl:grid-cols-5`）。承载响应式承诺的类串请照此提为常量并配断言，散在 JSX 里的类串是无人看守的承诺。
- `sizes` 属性同理集中（`COVER_SIZES`），断点要与栅格档一致。
- 触控目标 44×44px：写 `min-h-11` / `size-11`（Tailwind 的 11 = 2.75rem = 44px），不要写 `min-h-[44px]`。

## 7. 图片与 Hero 的层级顺序

Hero 是既有范式，新页面复用同一层序（层错了会出现"文字压在图上不可读"或"装饰盖住交互"）：

1. 渐变兜底（`.fx-*` 渐变类，图未加载或加载失败时的底）
2. `next/image` 的 `fill` 图（`sizes` 用集中常量）
3. scrim 遮罩（半透明令牌，实算判据要求合成后仍 AA）
4. 装饰层（`aria-hidden` + `pointer-events-none`）
5. 内容层（stagger 入场）

- 封面"无图"与"加载失败"两态**共用同一渐变**（`.fx-cover-missing`，`data-cover='error'` 切档），且必须与真图同尺寸——不引发布局位移（CLS）。
- 装饰性场景**不要塞图**：改传渐变即可，`alt` 禁止空串（`hero.config.ts` 的 zod 判据）。

## 8. 已知偏离（别照抄）

- "组件层禁颜色字面量"的机器判据目前只覆盖 4 个文件；其余文件历史上写过 `slate-*`/`text-white`。**新代码按 §2 的口径写**，不要以"这个文件里有 slate"为先例。
- 页脚 `bg-slate-950` 是被**反向钉住**的例外：`contrast.test.mjs` 断言它必须仍在（钉住改动范围，防止顺手改出第二套深底表面）。不要"顺手统一"页脚。
- `content/*.ts` 里出现 Tailwind 类名字符串（如 `fallbackGradient`）是刻意的：色值集中在 `globals.css`，类名进配置。这里只允许语义令牌类，不允许色值。

## 9. 引用而非重写

- 底座选型（Tailwind v4 + shadcn Radix base 的理由）：`context/decisions/0006-adopt-tailwind-v4-with-shadcn-radix-base.md`。
- 样式域的稳态行为承诺：`openspec/specs/styling/spec.md`。
- 首页各区块视觉承诺：`openspec/specs/homepage-hero/spec.md`、`openspec/specs/homepage-site-chrome/spec.md`、`openspec/specs/homepage-top-spots/spec.md`。
- 文案与内容配置的校验范式：`.codebuddy/rules/frontend-conventions.md` §6。
- 命令：`make test`（含对比度与样式扫描）；运行态证据用 `make dev-up` + `make e2e`。
