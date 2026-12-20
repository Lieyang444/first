# homepage-site-chrome

## Purpose
首页（及全站）的站点外框（PRD 1.3 首页可用性基线）：根布局挂载 sticky 顶栏与 RSC 页脚，导航/页脚/社链链接形态收敛到 `src/content/nav.config.ts` 单一来源并构建期 zod 校验（href 一律经 `navHref()` 派生，锚点走 `lib/home-anchors.ts`），配 `#main` 跳转链接、锚点滚动偏移、移动端抽屉与令牌化动效降级。单元规格与设计论证见 `openspec/changes/archive/2026-12-13-add-homepage-site-chrome/`。

## Requirements

### Requirement: 全站顶栏与 Hero 出血相接
系统 SHALL 在根布局渲染全站 sticky 顶栏，包含品牌标识、导航项、账号区、通知铃铛、AI 入口 CTA 与移动端菜单按钮；顶栏 SHALL 覆盖在 Hero 之上而非置于其下方（Hero 上顶等高于顶栏高度并以等值 `padding-top` 补偿），使其半透明深底始终叠在深色 Hero 上，SHALL NOT 在页面顶部形成与两侧内容割裂的浅色带。顶栏 AI CTA 文案 SHALL 独立于 `AI_CTA.label`，使定稿主 CTA 文案在整页仅出现一次；顶栏 CTA SHALL 与 Hero CTA 同样受 `FEATURES.AI_CHAT` 门控（同开同关）。账号区 SHALL 在确认存在凭据时给指向个人中心的入口、确认无凭据时给指向登录页的入口，两种情形都 SHALL 可见；账号区的加入 MUST NOT 改变 AI CTA 的门控语义，也 MUST NOT 使顶栏在窄屏产生横向溢出。通知铃铛 SHALL 只在已登录侧出现，并以红点而非数字表达未读；铃铛 SHALL 与账号入口并列在顶栏右侧控件组、MUST NOT 嵌在账号区容器之内。

#### Scenario: 顶栏与 CTA 门控一致
- **WHEN** 分别以 `FEATURES.AI_CHAT` 为真与为假渲染含顶栏的页面
- **THEN** 为真时顶栏含指向 `ROUTES.AI_CHAT` 的链接，为假时顶栏不含任何 AI 入口链接，且其余导航项与账号区不受影响

#### Scenario: 主 CTA 文案整页唯一
- **WHEN** `npm run build` 后检查首页 HTML
- **THEN** `>Ask TripCopilot<` 出现恰好一次（顶栏 CTA 使用独立文案，不沿用 `AI_CTA.label`）

#### Scenario: 未登录时顶栏给登录入口而非隐藏

- **WHEN** 客户端解析完成且无凭据时渲染顶栏
- **THEN** 账号区呈现指向登录页的入口且其可点区域不小于 44px，导航项照常在场；MUST NOT 出现「账号区整块缺席」的实现，且不含铃铛

#### Scenario: 已登录时顶栏给个人中心入口

- **WHEN** 测试注入凭据后渲染顶栏
- **THEN** 账号区呈现指向个人中心的入口，通知铃铛并列在其右侧且位于该账号区容器之外；两枚链接分别取自在册 `ROUTES.ME` 与 `ROUTES.NOTIFICATIONS` 常量而非裸 href 字面量

#### Scenario: 铃铛只给红点且计数为零时缺席

- **WHEN** 未读数分别为 5、120、0 时渲染顶栏
- **THEN** 前两者出现红点且都不出现数字，第三者红点元素整体缺席（MUST NOT 用灰点表达零）；未读为 5 时铃铛的可访问名称含未读语义与数字，因此未读状态并非只靠颜色传达

#### Scenario: 首帧不闪账号入口且窄屏不溢出

- **WHEN** 服务端渲染产物与 390px 视口下分别检查顶栏
- **THEN** 首帧不含账号区任一侧入口与铃铛（只有等高占位），且 `document.documentElement.scrollWidth - clientWidth` 仍为 0

### Requirement: 导航与页脚链接单一来源
顶栏导航项、页脚链接分组与社链 SHALL 集中于 `content/nav.config.ts`，模块加载时 SHALL 经 zod 构建期校验；配置内 SHALL NOT 出现裸 href 字符串——链接一律经 `navHref()` 派生，锚点分支强制走 `homeAnchorHref()`（锚点 id 取自 `lib/home-anchors.ts`），路由分支取值收紧到 `Route` 联合类型。社链图标 SHALL 存语义键而非组件引用，图形由渲染层映射持有。

#### Scenario: 指向未定义路由的字面量不可表达
- **WHEN** 检查 `content/nav.config.ts` 中的导航与页脚条目
- **THEN** 所有 href 均由 `navHref()` 产生；新增条目的路由值不在 `Route` 联合内则类型检查失败

#### Scenario: 图标包缺失品牌图形不破坏构建
- **WHEN** 图标库不含某品牌图形（如 lucide-react 1.x 已移除 `Github`）而配置声明该社链
- **THEN** 配置层仍通过校验（仅语义键），图形由 `site-footer.tsx` 的内联 SVG 映射提供，`next build` 不因缺失导出而失败

### Requirement: 移动端导航抽屉可达性
视口低于断点时导航 SHALL 收为菜单按钮 + 抽屉：按钮 SHALL 有 `aria-expanded` 反映开合、尺寸 SHALL ≥44×44 CSS 像素、抽屉开启时 SHALL 可经 Escape 关闭并把焦点交回按钮；页面 SHALL NOT 因抽屉或装饰元素产生横向溢出。

#### Scenario: 抽屉开合与焦点归位
- **WHEN** 390px 视口下激活菜单按钮后按 Escape
- **THEN** `aria-expanded` 由 `true` 变 `false`，焦点回到菜单按钮

#### Scenario: 无横向溢出
- **WHEN** 390px 视口渲染完整首页
- **THEN** `document.documentElement.scrollWidth - clientWidth` 为 0

### Requirement: 主体跳转链接与地标结构
根布局 SHALL 提供指向主内容的跳转链接（`href="#main"`）且为可聚焦节点序列中的首个，主体内容 SHALL 包在 `id="main"` 的 `<main>` 元素内，使键盘与读屏用户可跳过顶栏。

#### Scenario: 跳转链接与主体配对
- **WHEN** `npm run build` 后检查任意页面 HTML
- **THEN** 同时存在 `href="#main"` 与 `id="main"`，且无障碍树中跳转链接先于顶栏导航

### Requirement: 锚点落点不被顶栏遮挡
所有可被导航指向的区块（带 `id` 的 `section`）SHALL 声明滚动偏移，使其经锚点滚动后的顶边位于 sticky 顶栏之下（偏移量 SHALL 大于顶栏高度）；该偏移 SHALL 由一条全局规则给出而非逐区块重复设置。

#### Scenario: 四个锚点落点一致
- **WHEN** 生产构建页面上依次点击顶栏四个导航锚点
- **THEN** 目标 section 顶边滚动后位于视口 80px 处（顶栏高 64px），区块标题不被遮挡

### Requirement: 全站页脚静态直出
系统 SHALL 在根布局渲染 RSC 页脚（不引入客户端 JS），包含品牌与标语、至少一组分类链接、外部社媒链接与法务链接（`/privacy`、`/terms`、`/contact`）；外部社媒链接 SHALL 带 `target="_blank"` 与 `rel="noreferrer noopener"`；版权行 SHALL 含 `©` 与四位年份及品牌名，且页脚全部可见文案 SHALL 为英文。法务三链接 SHALL 指向同批交付的承载页（静态直出、`id="main"` 与顶栏外框齐备），SHALL NOT 指向未交付路由形成死链。

#### Scenario: 页脚出现在构建产物
- **WHEN** `npm run build` 后检查首页 HTML
- **THEN** HTML 含页脚链接分组与匹配 `©\s*20\d{2}` 的版权行

#### Scenario: 外链安全属性
- **WHEN** 渲染页脚社媒链接
- **THEN** 每个外链同时含 `target="_blank"` 与包含 `noreferrer` 和 `noopener` 的 `rel`

#### Scenario: 法务链接有承载页
- **WHEN** 生产构建产物中依次请求页脚三个法务路径
- **THEN** 三者均返回 200 且渲染出正文容器（非 404），页脚在三个页面上同样存在

### Requirement: 亮点区块位置与既有区块次序稳定
首页 SHALL 新增 `id="highlights"` 亮点区块，其条目数据 SHALL 集中于 `content/highlights.ts` 并经构建期 zod 校验；该区块 SHALL 置于热榜区块之后，且本单元 SHALL NOT 移动或重命名任何既有区块的 `id` 与 DOM 语义结构。亮点卡片 SHALL NOT 渲染为链接（无对应落地页）。

#### Scenario: 区块次序不变
- **WHEN** `npm run build` 后按文档顺序取首页各区块的 `id`
- **THEN** 既有 `top-spots`、`ai-scenes`、`feature-nav` 相对次序不变，`highlights` 位于 `top-spots` 之后

#### Scenario: 亮点卡非链接
- **WHEN** 渲染亮点区块
- **THEN** 卡片节点不含 `<a>`，区块标题为唯一的 `h2`（由 `SectionHeader` 持有）

### Requirement: 动效令牌化与降级
页面动效 SHALL 只使用 `transform` 与 `opacity`（不改变布局属性），颜色与时长 SHALL 取自 `globals.css` 令牌（`--color-brand-*`、`--fx-*`），组件层 SHALL NOT 出现硬编码颜色值；滚动渐显 SHALL 为渐进增强——SSR 直出完整内容，隐藏态仅在脚本可用时生效，且在 `prefers-reduced-motion` 下直接可见（不依赖 `!important`）。含位移的装饰元素 SHALL 位于被裁切的容器内。

#### Scenario: 关闭脚本仍见完整内容
- **WHEN** 检查含渐显包裹的区块的 SSR HTML
- **THEN** 文本内容完整存在且初始态标记为未隐藏语义（隐藏只由脚本可用时的样式施加）

#### Scenario: 装饰不撑大文档
- **WHEN** 渲染含极光光晕的区块
- **THEN** 该区块容器声明裁切（`overflow-hidden`），任意时刻不产生文档级横向滚动条
