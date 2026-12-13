# homepage-hero (delta)

## MODIFIED Requirements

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

## ADDED Requirements

### Requirement: Hero 首屏视觉构成
Hero SHALL 在保持静态直出与既有语义结构（唯一 `h1`、单一主 CTA `<a>`、至多一个次级锚点 `<a>`）的前提下提供品牌视觉层：品牌渐变标题、装饰性光晕与网格纹理、eyebrow 徽章与首屏事实条；这些视觉层 SHALL 为非交互内容（不含 `<a>` 或按钮），装饰性节点 SHALL 标 `aria-hidden`。Hero SHALL 与顶栏出血相接（上顶顶栏等高的负外边距并以等值内边距补偿），且其内锚点与链接计数 SHALL 不因视觉层增加而变化。

#### Scenario: 视觉层不增加交互元素
- **WHEN** 渲染 `HeroSection`
- **THEN** `a[href="/assistant"]` 出现恰好一次、`href="#..."` 锚点链接出现恰好一次，与加视觉层前一致

#### Scenario: 装饰节点不进入无障碍树
- **WHEN** 检查光晕、网格纹理与滚动提示节点
- **THEN** 它们均带 `aria-hidden="true"` 且不含可读文本语义
