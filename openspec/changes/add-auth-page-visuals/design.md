# design — add-auth-page-visuals

## 0. 边界与门禁

本单元是被明确批准的「视觉先行」独立变更，只交付 `/login`、`/register` 的静态视觉骨架与背景图。`add-frontend-auth-pages` 的功能门禁（P-1 凭据落点、P-2 F4 豁免）仍未解除，本单元不碰它的任何文件、不引用其 delta 作承诺。两单元最终落在相同页面路径上，是**接手关系**而非并行写：功能单元解除门禁后在这些文件上挂事件与 API 层，视觉层（壳组件、文案单源、背景图）原样复用。

## 1. 视觉语言（对齐既有真值）

- 浅底深字、留白优先：沿用 `globals.css` 的 `--fx-surface-*`、`--color-brand-*`、`--color-ink-*`、`fx-shell`、网格纹理 `fx-grid` 与光晕 `fx-orb`，与 Hero 完全同源。
- 背景图 `auth-journey.webp` 与 `hero-desktop.webp` 同目录、同样的 `next/image` 静态导入形态（`StaticImageData`），这样 vitest 下资产解析为 URL 字符串的结构校验方式与 Hero 一致，不引入新测试基建。
- 底部品牌渐变兜底层 + `object-cover` 图片，与 `HeroBackground` 同构：图片未解码时渐变可见、绝对定位不占文档流（CLS=0）。图片上方的浅色 scrim 保证表单区域深字对比度不依赖将来换图。

## 2. 文案与可访问性

- 文案集中在 `src/content/auth-page-copy.ts`，模块加载即 zod parse（照 `hero.config.ts`、`nav.config.ts`），非法文案构建/CI 即失败；两页从该单源取标题、副标题、字段标签、按钮文案与 `alt`。
- 每页恰一个 `h1`（与 `auth-session-ui` 规格的可访问性条款同口径，提前满足）；每个输入有 `<label htmlFor>` 关联，提交按钮可触达尺寸 ≥44px。
- 表单控件无 `onSubmit` 网络副作用——这不是功能半成品，而是本单元刻意的 Out of Scope；用静态扫描测试锁住"零 `fetch`、零凭据、零 `/api/auth/`"。

## 3. 背景图创作与版权口径

图像由本轮生成（提示词见 `tasks.md` 证据），为无文字、无第三方标识的原创水彩风插画。生成过程产出的水印经图像工具以相邻浅色区域羽化覆盖后转 WebP（quality 85，2016×1152，156K），最终资产内无可识别文字与水印；中间 PNG 不入库。图像 `alt` 为英文描述性文案，来自文案单源，非空。

## 4. 文件落点与冲突规避

| 文件 | 归属 | 与 `add-frontend-auth-pages` 的关系 |
| --- | --- | --- |
| `src/app/login/page.tsx`、`src/app/register/page.tsx` | 本单元新建 | 同路径，功能单元接手时在这些文件上挂事件；文件名不冲突 |
| `src/components/auth/auth-shell.tsx` | 本单元新建 | 功能单元规划的是 `src/components/auth/**` 下 `auth-session`/`auth-api` 等，文件名不冲突 |
| `src/content/auth-page-copy.ts` | 本单元新建 | 功能单元规划的 `auth-password-policy.ts` 是另一文件，不冲突 |
| `src/assets/auth-journey.webp` | 本单元新建 | 无冲突 |
| `src/__tests__/auth-page-visuals.test.tsx` | 本单元新建 | 功能单元规划的是 `auth-*.test.*` 另一族，不冲突 |

## 5. 验收策略

先写静态直出与源码扫描的红灯测试（`renderToStaticMarkup` 验 h1/英文/单源/背景图 alt，源码扫描验零网络零凭据），再写实现。图像资产以文件尺寸与 WebP 格式做机器判据，不以主观审美做断言。`make verify` 全量须保持既有用例计数不减、新增用例数等于本单元新增测试文件用例数。
