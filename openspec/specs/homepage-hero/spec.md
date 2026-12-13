# homepage-hero

## Purpose
首页首屏的品牌传达与主转化入口（PRD 1.3）：RSC 静态直出的 Hero 区块（页面唯一 `h1`、副标题、品牌定稿主 CTA、可选次级锚点引导），文案与资源集中于 `src/content/hero.config.ts` 单一来源并构建期 zod 校验，背景图 `next/image` 优先加载且渐变恒在底层兜底。单元规格与设计论证见 `openspec/changes/archive/2026-12-13-add-homepage-hero/`（含输入源 `openspec/homepage/homepage-hero.md`）。

## Requirements
### Requirement: Hero 首屏静态直出
首页 SHALL 以 RSC 静态直出 Hero 区块：品牌标题（页面唯一 `h1`）、副标题、主 CTA 全部包含在首屏 HTML 中，无运行时取数；主 CTA 文案 SHALL 精确等于品牌定稿 `"Stuck in China? Ask now"`（快照锁定）且经 `Button asChild` 渲染为指向 `ROUTES.AI_CHAT` 的单一 `<a>` 元素。

#### Scenario: 首屏 HTML 完整
- **WHEN** `npm run build` 后检查首页预渲染产物
- **THEN** HTML 含标题、副标题与主 CTA 文案，且 `h1` 有且仅有一个

#### Scenario: 主 CTA 为真实链接
- **WHEN** 以合法 `HeroContent` 渲染 `HeroSection`
- **THEN** 输出含单一 `<a href="/assistant">`（值取自 `ROUTES.AI_CHAT`），无嵌套交互元素

### Requirement: Hero 内容构建期校验
Hero 全部文案与资源 SHALL 集中于 `content/hero.config.ts` 构建期常量，模块加载时 SHALL 经 zod 校验（title ≤60、subtitle ≤160、CTA label ≤24、背景 `alt` 非空、`anchorId` 匹配 `[a-z0-9-]{1,64}`），非法配置 SHALL 在构建/CI 即失败。

#### Scenario: 超长文案拦截
- **WHEN** 以 title 超 60 字符（或 subtitle/label 超限）的 raw 配置调用校验
- **THEN** 抛出校验错误，构建与 CI 失败，无降级渲染路径

#### Scenario: 装饰性空 alt 拦截
- **WHEN** 背景配置 `alt` 为空串
- **THEN** 校验抛错（装饰性场景应改传渐变而非图片）

### Requirement: Hero 背景图性能与兜底
Hero 背景 SHALL 经 `next/image` 加载且带 `priority`（输出 `fetchpriority="high"`）与响应式 `sizes`；品牌渐变 SHALL 先绘制为底层、图片叠加其上——图片失败或缺失时渐变可见、布局零偏移；运行态文案超限兜底 `line-clamp`，容器无横向溢出。

#### Scenario: 构建产物携带性能标记
- **WHEN** `npm run build` 后检查首页 HTML 中的背景 `img`
- **THEN** 该 img 含 `fetchpriority="high"` 与非空 `sizes`/`srcset`

#### Scenario: 渐变恒在底层
- **WHEN** 以合法配置渲染 Hero
- **THEN** 背景容器同时含渐变类与图片节点，渐变不依赖图片加载成功即存在

### Requirement: 次级锚点引导
Hero MAY 配置次级引导（label ≤20 字符）：SHALL 渲染为页内锚点链接（默认 `#top-spots`），不产生路由变化；未配置时 SHALL 整条不渲染。

#### Scenario: 锚点链接渲染
- **WHEN** 配置含 `secondaryCta`
- **THEN** 输出 `<a href="#top-spots">`（anchorId 可配，默认 top-spots）

#### Scenario: 未配置即不渲染
- **WHEN** 配置省略 `secondaryCta`
- **THEN** Hero 输出不含任何锚点引导节点
