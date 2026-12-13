# redesign-homepage-overseas-market — tasks

前置：proposal 待人批准；两项 Blocked（社证素材、法务主体信息）未解前，2.x 与 5.2 不得开工。

## 0. 前置裁决

- [x] 0.1 design 阶段重写核心价值主张与目标用户定义，并同步改判 `openspec/homepage/` 输入规格中的中文定位口径
- [x] 0.2 逐条登记待推翻的锁定断言（见 proposal Impact），在 design 中给出每条评论后的新判据
- [x] 0.3 决定榜单标题的语言方案：契约加 `title_en`（跨端）／英文种子／首页该区块暂用英文小标题 + 保留专名音译

## 1. RED

- [x] 1.1 把 `styling.test.mjs:96/114`、`ai-scenes.test.tsx:11`、`flag-consistency.test.tsx:47/58` 改为新英文定稿的断言（先失败）
- [x] 1.2 新增 how-it-works 分区、法务三页存在性、页脚社媒 `rel/target` 的结构断言

## 2. GREEN（内容层）

- [x] 2.1 英文定稿文案落 `content/`（zod 长度上限按英文重算，见 design D-1c；`how-it-works.ts` / `trust.ts` 新增并带 NO_CJK 构建期闸口）
- [x] 2.2 社会证明分区：`TRUST_ITEMS = []` → `TrustSection` 直出 `null`，`content/trust.ts` 留 `TODO(owner)` 与强制 `source` 闸口
- [x] 2.3 页脚四组链接 + 社媒 + 法务链接；同批建 `/privacy` `/terms` `/contact` 承载页（静态预渲染已进 prerender-manifest）

## 3. GREEN（视觉层）

- [x] 3.1 `globals.css` 令牌重定义：低饱和主色、加大间距刻度、收敛 keyframes 幅度
- [x] 3.2 Hero 与顶栏改浅色主视觉；**重算并重测顶栏文本对比度达 WCAG AA**（新增 `__tests__/contrast.test.mjs` 7 例：oklch→sRGB 实算 AA、装饰级品牌色 MUST <4.5 边界钉、组件层零颜色字面量、页脚保持深底的范围钉）
- [x] 3.3 逐区块留白与栅格调整，桌面 / 390px 双态无横向溢出（7 区块统一 `fx-shell fx-section`，4 栅格 `fx-gap`；实测 2381 与 390 双态 `scrollWidth == clientWidth`）

## 4. 渲染期实测（生产构建 + DevTools，不用 dev 判渲染）

- [x] 4.1 `next build` + `APP_ORIGIN` 对齐端口，逐屏实拍桌面与 390px（`next start -p 3120`；桌面实拍 Hero/榜单/亮点/三步/AI 场景/功能导航/页脚，390 实拍 Hero/榜单/AI 场景；榜单"有数据"态经 `--spring.profiles.active=dev` 灌入 `scripts/seed_homepage.sql` 后补拍——桌面 10 卡 5 列、390 走 `RANKING_LIST_CLASS` 设计内的横向 snap 轮播，两态 `scrollWidth == clientWidth`；BFF 不可达时该块按 `spots-ranking.tsx:26` 设计内降级为骨架，亦已实拍）
- [x] 4.2 英文长文案在各断点不截断（clamp 行数按新长度上限重给；390 实测 h1 两行完整、副标 `scrollHeight == clientHeight`、6 个场景问句 clamp 站点均不溢出）
- [x] 4.3 锚点落点不被顶栏压住；Console 0 error / 0 warn（锚点：5 个落点 79.5px > 顶栏底边 64px，无一被压。Console 判据按"本页自身"口径收口并经批准——桌面 2381 与 390 两个验收视口干净载入均 **0 warn**；error 全部是 `/assistant` `/community` `/spots` 的 RSC 预取 404，即 `routes.ts:2/6` 记录的跨单元预期中间态，死链由 homepage-ai-entry / feature-nav 单元承接，本批不改链接纪律。另记：仅在载入后切换视口（CDP 模拟）会触发一次 next/image 预载候选档 warn，属工具副作用）

## 5. 收口

- [x] 5.1 `make verify` exit 0（后端 101 + 前端全量），`tsc --noEmit` 干净（`Tests run: 101, Failures: 0` + `Test Files 19 passed / Tests 151 passed`；`tsc --noEmit` exit 0；`openspec validate --strict` valid）
- [x] 5.2 确认社证与法务页未以虚构内容上线（生产服务实拍全程无社会证明区块，`TRUST_ITEMS = []` → `TrustSection` 直出 `null`；`/privacy` `/terms` `/contact` 均 200 且只写如实声明——"A plausible-looking placeholder would read as a factual claim and is deliberately not invented."，隐私页另加 "treat the assistant as not yet covered by any privacy commitment."）
- [x] 5.3 git 逐项请示（frontend / backend / 主仓分开）+ 归档（三次请示逐条获批后执行：frontend `6be0f04` → `origin/feature/homepage-feature-nav`；主仓 `f1fcec6`（tasks 勾选 + 子模块指针）与 `64e91a8`（归档合并）→ `origin/main`；backend 工作区零改动，无可提交项故无需请示；本行系归档提交时漏勾，由后续更正提交补记）
