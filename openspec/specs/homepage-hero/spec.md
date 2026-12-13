# homepage-hero

## Purpose
首页首屏的品牌传达与主转化入口（PRD 1.3）：RSC 静态直出的 Hero 区块（页面唯一 `h1`、副标题、品牌定稿主 CTA、可选次级锚点引导），文案与资源集中于 `src/content/hero.config.ts` 单一来源并构建期 zod 校验，背景图 `next/image` 优先加载且渐变恒在底层兜底。首屏品牌视觉层（渐变标题、光晕与网格纹理、eyebrow 徽章、事实条）与"clamp 行数按构建期长度上限充分给定、定稿文案任何断点不得截断"的口径由 `add-homepage-site-chrome` 单元补入。单元规格与设计论证见 `openspec/changes/archive/2026-12-13-add-homepage-hero/`（含输入源 `openspec/homepage/homepage-hero.md`）。

## Requirements

### Requirement: Hero 首屏静态直出
首页 SHALL 以 RSC 静态直出 Hero 区块：品牌标题（页面唯一 `h1`）、副标题、主 CTA 全部包含在首屏 HTML 中，无运行时取数。首页全部面向用户的文案 SHALL 为英文（海外市场唯一定位，中文文案退役），主 CTA 文案 SHALL 精确等于 design 阶段定稿的**英文**标语并以快照锁定，且经 `Button asChild` 渲染为指向 `ROUTES.AI_CHAT` 的单一 `<a>` 元素。原中文定稿 `"Stuck in China? Ask now"` 经本单元改判后失效，任何以该字符串为判据的断言 MUST 同步改为新英文定稿，MUST NOT 保留双文案兼容分支。

#### Scenario: 首屏 HTML 完整
- **WHEN** `npm run build` 后检查首页预渲染产物
- **THEN** HTML 含英文标题、英文副标题与主 CTA 文案，`h1` 有且仅有一个，且 Hero 可见文本不含 CJK 字符

#### Scenario: 主 CTA 为真实链接
- **WHEN** `npm run build` 后统计首页 HTML
- **THEN** 定稿英文 CTA 文案的出现次数恰为 1，且该节点是 `<a href="/assistant">`

#### Scenario: 旧中文定稿不再存在
- **WHEN** `npm run build` 后检查首页 HTML
- **THEN** 不含 `Stuck in China? Ask now`

### Requirement: Hero 内容构建期校验
Hero 全部文案与资源 SHALL 集中于 `content/hero.config.ts` 构建期常量，模块加载时 SHALL 经 zod 校验（title ≤60、subtitle ≤160、CTA label ≤24、背景 `alt` 非空、`anchorId` 匹配 `[a-z0-9-]{1,64}`），非法配置 SHALL 在构建/CI 即失败。

#### Scenario: 超长文案拦截
- **WHEN** 以 title 超 60 字符（或 subtitle/label 超限）的 raw 配置调用校验
- **THEN** 抛出校验错误，构建与 CI 失败，无降级渲染路径

#### Scenario: 装饰性空 alt 拦截
- **WHEN** 背景配置 `alt` 为空串
- **THEN** 校验抛错（装饰性场景应改传渐变而非图片）

### Requirement: Hero 背景图性能与兜底
Hero 背景 SHALL 经 `next/image` 加载且带 `priority`（输出 `fetchpriority="high"`）与响应式 `sizes`；品牌渐变 SHALL 先绘制为底层、图片叠加其上——图片失败或缺失时渐变可见、布局零偏移。运行态文案兜底 `line-clamp` 的行数 SHALL 按构建期校验给定的长度上限充分给定（在受支持的最窄断点下也不截断定稿文案），即 clamp 只用于防御超长的运行态注入，SHALL NOT 使通过构建期校验的定稿标题或副标题在任何断点被省略号截断；容器 SHALL NOT 有横向溢出。

#### Scenario: 构建产物携带性能标记
- **WHEN** `npm run build` 后检查首页 HTML 中的背景 `img`
- **THEN** 该 img 含 `fetchpriority="high"` 与非空 `sizes`/`srcset`

#### Scenario: 渐变恒在底层
- **WHEN** 以合法配置渲染 Hero
- **THEN** 背景容器同时含渐变类与图片节点，渐变不依赖图片加载成功即存在

#### Scenario: 定稿标题不被截断
- **WHEN** 生产构建页面分别以桌面与 390px 视口渲染定稿标题与副标题
- **THEN** 两者均以完整文本结尾（末尾无省略号），实际显示行数不超过 clamp 声明的行数

### Requirement: 次级锚点引导
Hero MAY 配置次级引导（label ≤20 字符）：SHALL 渲染为页内锚点链接（默认 `#top-spots`），不产生路由变化；未配置时 SHALL 整条不渲染。

#### Scenario: 锚点链接渲染
- **WHEN** 配置含 `secondaryCta`
- **THEN** 输出 `<a href="#top-spots">`（anchorId 可配，默认 top-spots）

#### Scenario: 未配置即不渲染
- **WHEN** 配置省略 `secondaryCta`
- **THEN** Hero 输出不含任何锚点引导节点

### Requirement: Hero 首屏视觉构成
Hero SHALL 在保持静态直出与既有语义结构（唯一 `h1`、单一主 CTA `<a>`、至多一个次级锚点 `<a>`）的前提下提供品牌视觉层：品牌渐变标题、装饰性光晕与网格纹理、eyebrow 徽章与首屏事实条；这些视觉层 SHALL 为非交互内容（不含 `<a>` 或按钮），装饰性节点 SHALL 标 `aria-hidden`。Hero SHALL 与顶栏出血相接（上顶顶栏等高的负外边距并以等值内边距补偿），且其内锚点与链接计数 SHALL 不因视觉层增加而变化。

#### Scenario: 视觉层不增加交互元素
- **WHEN** 渲染 `HeroSection`
- **THEN** `a[href="/assistant"]` 出现恰好一次、`href="#..."` 锚点链接出现恰好一次，与加视觉层前一致

#### Scenario: 装饰节点不进入无障碍树
- **WHEN** 检查光晕、网格纹理与滚动提示节点
- **THEN** 它们均带 `aria-hidden="true"` 且不含可读文本语义
