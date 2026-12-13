# redesign-homepage-overseas-market — design

## D-1 定位重写：从「被困在中国」到「China trip, unblocked」

旧定位的隐含读者是**已经在中国境内、被流程卡住的中文用户**，其语义无法平移给海外读者（未入境者不存在 "stuck in China" 的体验）。新定位改为面向**计划或正在入境中国的海外旅行者**，核心价值主张定为「把入境中国的全流程摩擦（签证/支付/交通/网络/语言）压缩成一次问答」，目标用户三类：首次入境的自由行散客、商务与技术差旅、访华留学生与探亲访客。英文定稿的具体标语在 apply 前由人从候选中定稿，AI 不自定品牌语。

## D-1b 英文定稿文案包（人 2026-12-13 从候选中选定 A 案，apply 以此为准）

- Hero `title`（h1，≤60）：`Travel in China without the friction`（36）
- Hero `subtitle`（≤160）：`Visas, payments, trains, SIM cards — get an answer in seconds instead of a day of forum threads.`（97）
- 主 CTA `label`（≤24，整页恰一次）：`Ask TripCopilot`（15）——该值由 `content/ai-scenes.ts` 的 `AI_CTA` 持有（规格 §1 契约拥有者），Hero 只 import，`ai-scenes.test.tsx` 的 inline snapshot 随之更新
- 次级锚点 `label`（≤20）：`Browse top spots`
- 顶栏 CTA（独立文案，不复用主 CTA，保持整页唯一）：`Ask AI`
- 品牌标语（≤24）：`AI copilot for China`

## D-1c zod 上限按英文重算（design D-2 的具体落点）

现上限是按中文密度定的，英文直译会顶破。**逐条实测**（把定稿英文串逐个代入现有上限）被破的五处：
`nav.config` 导航项 `label: max(8)`（`Highlights`=10）、页脚分组 `title: max(8)`（`Developers`=10）、
`ai-scenes` 场景 `label: max(8)`（`Emergency`=9）、`feature-nav` 卡 `title: max(8)`（`Community`=9、
`AI Assistant`=12）与 `subtitle: max(40)`（定稿 44/45）、`highlights` `title: max(14)`/`desc: max(64)`
（定稿最长 26/115）、`heroStat.label: max(12)`（`Rolling window`=14）。改判口径：
**放宽只发生在结构标签与卡片文案**（导航/分组/场景名/卡题/卡副题/事实条），
页脚链接 `max(16)` 与社链 `max(16)` 实测够用故不动；**Hero 与 CTA 的品牌文案上限不动**
（title≤60 用 36、subtitle≤160 用 97、CTA≤24 用 15）——它们是防截断纪律的一部分，不是按语言伸缩的余量。
每次放宽必须同时给足 `line-clamp` 行数（沿用"行数按构建期长度上限充分给足"口径）。

## D-1d 非品牌分区文案表（功能直给型，随 D-1b 同批定稿）

品牌三件套（Hero 标题/副标题/主 CTA/品牌标语）由人定稿；以下是**功能性**文案，按同一口吻（动词开头、
不吹捧、不承诺未交付能力）由本单元定并逐字落表，避免"实现随手写"造成快照与页面各说各话：
顶栏 CTA `Ask AI`、跳转链接 `Skip to main content`、导航 `Highlights / Top spots / AI scenes / Community`、
Hero 事实条 `Top spots / Rolling window / Question scenes`、
榜单区 `Top spots this week` + `The 10 destinations travellers viewed most in the last 7 days` +
`<ol aria-label="Top 10 spots this week">` + 徽章 `Editor's pick` + `sr-only "Rank x"`、
流程区 `How it works`、亮点区 `Why ask it directly`、场景区 `Ask the questions you actually have` +
`sr-only` 后缀 + `ul[aria-label="AI assistant quick prompts"]`、
页脚分组 `Product / Explore / Developers / Legal` + `All rights reserved` + 演示数据声明。
`views-label` 单位由中文数量词 `万` 改 `K/M`（阈值 10000、向下取整、一位小数三点语义不变）。

GREEN 阶段补齐的**表外功能文案**（原表未覆盖、实现时必须逐字落地，避免"随手写"）：Hero 眉题
`Live AI answers · ask before you fly, ask once you land`、Hero 事实条容器
`aria-label="Product facts"`、亮点区容器 `aria-label="Product highlights"`、功能导航容器
`aria-label="Feature navigation"`、功能导航可访问名分隔由全角 `：` 改半角 `": "`、场景区卡内
`sr-only` 后缀 `, ask the AI assistant`、预置问题的直角引号 `「」` 改弯引号、场景区辅助说明
`The questions people ask most, already written out — one click sends them as they are`、
页脚描述段 `Get the plan sorted before you fly, and the answer in the moment once you land. Ask in
your own language.`、社链列表 `aria-label="External links"`、外链 `sr-only` ` (opens in a new tab)`、
汉堡开关 `Open navigation` / `Close navigation`、流程区步骤取自 `content/how-it-works.ts`（4 步）、
社会证明标题 `From people who made the trip`（仅在有素材时随条目渲染）。
`/demo` 三态提示按 demo-api delta 改英文：`Connecting to the backend…` / `Backend unavailable: `。

## D-1c 之外的数据侧语言（裁决 3）

上游契约 `TopSpotItem.title` 现为中文专名，`title_en` 需后端契约 + 种子 + 双端改动，属另一单元。
故本单元明确：**实现侧文案全英文，数据侧标题原样渲染**，`Hero/页脚/顶栏零 CJK` 的断言只覆盖
实现侧可见文本，MUST NOT 把榜单卡标题纳入（否则等于用测试偷渡一个未交付的契约改动）。

## D-2 语言是单一定位，不是 i18n

人否掉了中英双语，故本单元**不引入 locale 路由与语言切换**。全站英文意味着：`content/*.ts` 的 zod 长度上限要按英文重算（现 title≤60 / subtitle≤160 是按中文密度定的，英文同义表达更长），且 clamp 行数须按新上限重给（沿用 `add-homepage-site-chrome` 立的口径：行数按构建期长度上限充分给足，定稿文案任何断点不得截断）。

## D-3 断言改判清单（逐条，不静默）

| 现断言 | 位置 | 改判后判据 |
| --- | --- | --- |
| 含 `Stuck in China? Ask now` | `styling.test.mjs:96` | 含新英文定稿 CTA |
| 该文案整页恰一次 | `:114` | 新 CTA 整页恰一次（顶栏 CTA 仍独立文案） |
| `AI_CTA.label` inline snapshot | `ai-scenes.test.tsx:11` | 更新为新英文定稿 |
| flag 开/关含该文案两态 | `flag-consistency.test.tsx:47/58` | 换成新定稿字符串，两态语义不变 |
| Hero 可见文本含 CJK | 新增 | Hero 可见文本 MUST NOT 含 CJK 字符（防中文回潮） |

RED 阶段扫源后**扩充**的改判面（原 proposal 只列了品牌 CTA 一条链，实际中文可见文案的锁定断言更多，
逐条登记以免"顺手改掉"）：

| 现断言 | 位置 | 改判后判据 |
| --- | --- | --- |
| 场景区 h2 = `卡在中国问题？直接问` | `ai-scene-cards.test.tsx:16` | `Ask the questions you actually have` |
| 场景区 `aria-label="AI 助手快捷场景"` | `:21` | `AI assistant quick prompts` |
| 榜单 `<ol aria-label="热门景点 Top 10"` | `spots-ranking.test.tsx:65` | `Top 10 spots this week` |
| 编辑位徽章匹配 `推荐` | `:74` | `Editor's pick` |
| 名次 `sr-only "第 x 名"` | `:104/:159` | `Rank x` |
| 阅读数 `1.9万` / `1.2万` / `99.9万` | `:105`、`views-label.test.tsx` | `19.9K` / `12.9K` / `999.9K`，并补 `1.5M` |
| 顶栏 `aria-label="主导航"`、抽屉 `主导航（移动端）`、CTA `问 AI` | `site-chrome`、`styling.test.mjs:131` | `Main navigation` / `Main navigation (mobile)` / `Ask AI` |
| 页脚分组 `产品/探索/开发者`、`保留所有权利` | `site-chrome:77/:79`、`styling:138` | `Product/Explore/Developers/Legal`、`All rights reserved` |
| 页脚 AI 项 `AI 助手`/`AI 提问场景`、非 AI 项 `产品亮点`/`景点攻略` | `site-chrome:122-125` | `AI Assistant`/`AI prompt scenes`/`Highlights`/`Guides` |
| 亮点区标题 `为什么直接问它` | `styling.test.mjs:135` | `Why ask it directly` |
| 场景区直出 `签证材料`/`紧急求助` | `:109/110` | 场景名英文（`Visa`/`Emergency`） |
| 功能导航三卡标题 `社区/景点攻略/AI 助手` | `:122` | `Community/Guides/AI Assistant` |
| 场景预置问题"含 CJK+空格+问号"作为 URL 往返样本 | `ai-scenes.test.tsx:54-62` | 改为"含非 ASCII 多字节 + 空格 + 问号"（意图是 percent-encoding 无损，与语言无关） |
| 场景名/卡题/卡副题/事实条的 zod 长度上限断言 | `ai-scenes.test.tsx:31-38` 等 | 按 D-1c 放宽后的上限同步（上限值本身是判据，必须同步改） |

GREEN 阶段又扫出的**第三处**改判面（表外文案 + 一条按裁决 3 收窄判据的断言）：

| 现断言 / 现判据 | 位置 | 改判后判据 |
| --- | --- | --- |
| 功能导航 `aria-label="功能导航"` | `feature-nav.test.tsx:139` | `Feature navigation`（组件同批改英文） |
| 每卡可访问名 = 标题+`：`+副文案 | `feature-nav.test.tsx:154` | 标题+`": "`+副文案；分隔符随全站英文改半角，拼接判据不变 |
| 首页可见文本零 CJK **未排除数据侧** | `styling.test.mjs` 同名用例 | 先摘除 `#top-spots` 整块再判；否则后端在跑时中文专名会造成假失败（裁决 3 的直接后果） |

同时新增：`#how-it-works` 的 `<ol>`+3~4 项+唯一 `h2`+零 fetch、社会证明空数组整块不渲染、
法务三路径 200 且静态预渲染且承载页含 `#main` 与页脚、页脚每个外链逐个校验 `target`+`rel`、
首页/顶栏/页脚/Hero 可见文本零 CJK。

## D-4 视觉：浅色为主 + 留白刻度，但令牌纪律不变

现视觉是深色渐变 Hero + 极光光晕，属国内 SaaS 常见表达。海外简洁风改为浅色主视觉、加大间距刻度、低饱和主色、动效幅度收敛。**纪律不变**：颜色仍只从 `--color-brand-*` / `--fx-*` 令牌取，`fx-*` 类仍只在 `globals.css`，组件层不得出现颜色字面量。

## D-5 顶栏对比度口径必须重算

旧口径「静止 `bg-slate-950/70` 深底」存在的理由，是保证顶栏压在**白底占位页**上时白色导航文本达 AA。改浅色顶栏后该推理失效：需改为深字浅底并重新实测对比度，且占位页（除首页外仍全 404）也要复测——这是一条真实回归面，不能靠肉眼。

## D-6 社会证明默认不渲染

无真实素材时该分区 MUST 整块不渲染（与 top-spots 空数组时整块消失同构），而非渲染假评价。渲染条件是内容数组非空且每项带 `source` 字段可追溯。伪造 testimonial 属虚构事实，本单元明确禁止。

## D-7 页脚法务链接与承载页同批

`/privacy` `/terms` `/contact` 当前不存在；只加链接会新增三条死链。故 delta 要求同批建三页静态直出承载页，正文以人提供的主体信息为准，未提供时页面显示明确的待补充声明而非空页。

## 风险

主视觉转浅色会连带影响 Hero 事实条与渐变标题的可读性；榜单封面的渐变占位（种子图域名不可达）在浅色底上观感变化最大；英文文案变长可能顶破现有栅格列数。三项都只能在 `next build` + `next start` 的实拍里发现，DOM 断言测不到。
