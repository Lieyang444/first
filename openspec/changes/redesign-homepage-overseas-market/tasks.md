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

- [ ] 3.1 `globals.css` 令牌重定义：低饱和主色、加大间距刻度、收敛 keyframes 幅度
- [ ] 3.2 Hero 与顶栏改浅色主视觉；**重算并重测顶栏文本对比度达 WCAG AA**
- [ ] 3.3 逐区块留白与栅格调整，桌面 / 390px 双态无横向溢出

## 4. 渲染期实测（生产构建 + DevTools，不用 dev 判渲染）

- [ ] 4.1 `next build` + `APP_ORIGIN` 对齐端口，逐屏实拍桌面与 390px
- [ ] 4.2 英文长文案在各断点不截断（clamp 行数按新长度上限重给）
- [ ] 4.3 锚点落点不被顶栏压住；Console 0 error / 0 warn

## 5. 收口

- [ ] 5.1 `make verify` exit 0（后端 101 + 前端全量），`tsc --noEmit` 干净
- [ ] 5.2 确认社证与法务页未以虚构内容上线
- [ ] 5.3 git 逐项请示（frontend / backend / 主仓分开）+ 归档
