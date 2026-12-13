# checkpoint — add-homepage-hero — 2026-12-13 13:50

- 位置：tasks.md 1.1~4.1 全部完成并勾选，只剩 4.2 git（**提交推送逐项须经用户批准**，"开工"授权不含 git）与 4.3 归档（时机由人决定）。分支：frontend 子仓 `feature/homepage-hero`（自 main@1c6d884）；主仓在 main 工作树未提交
- 状态：TDD RED→GREEN 全程有据。RED：hero.test.tsx 缺模块失败 + styling build 冒烟 typecheck 红（12 passed/2 skipped）。GREEN：`npm test` 25/25（原 13 + hero 11 + build 冒烟新增 1）、`npx tsc --noEmit` exit 0、`make verify` exit 0（后端 64/64 零回归）、`make healthcheck` 0 WARN 0 FAIL 且唯一在途=本变更、预渲染产物 `.next/server/app/index.html`=Hero 首页、`demo.html` 存在（demo 迁 /demo 生效）
- 已落地（frontend 子仓，全部未提交）：`src/lib/routes.ts`（ROUTES.AI_CHAT='/assistant'，本 change 创建并拥有）；`src/content/hero.config.ts`（HeroContent + assertHeroContent zod：title≤60/subtitle≤160/label≤24/secondaryCta.label≤20/alt 非空/anchorId `[a-z0-9-]{1,64}`，模块加载即 parse）；`src/components/home/{hero-section,hero-background,hero-actions}.tsx`；页面重组：新 `(home)/page.tsx`（RSC）、`page.jsx` 等价迁 `(home)/demo/page.tsx`（转 tsx）、删旧 page.jsx；`src/assets/hero-desktop.webp`（占位）；测试 `hero.test.tsx`(11) + `styling.test.mjs` build 冒烟扩至 5 条；`npm i zod`（运行时依赖首个新增，D-6 口径：构建期完成使命但运行时 import 链存在，按真实语义登记）
- 占位图生成命令（可复现，品牌定稿图到货后换 `hero.config.ts` 单行 import + 复审渐变）：`ffmpeg -y -loglevel error -f lavfi -i "gradients=s=1366x768:c0=0x0284c7:c1=0x4338ca:x0=0:y0=0:x1=1366:y1=768:d=1" -frames:v 1 src/assets/hero-desktop.webp`（sky-600→indigo-700 同族，1366×768 webp ~3.5KB）
- 契约要点（后续 homepage 单元开工前先读）：① `ROUTES`/`hero.config` 是唯一文案与路由来源，组件不留样式旁路；② CTA label 快照 "Stuck in China? Ask now" 与 ai-entry 的 AI_CTA 快照互锁（D-1），`?q=`/presetQuestion 随 ai-entry 交付；③ demo 页现在 `/demo`（demo-api MODIFIED delta 待归档合入）；④ 新组件沿用 radix-nova 语境 `asChild`，勿加 `-b base`；⑤ title/subtitle 为**暂定文案**（暂定 "Stuck in China? Ask your AI travel copilot." / "Real, local answers…"），仅 label 系品牌定稿，快照只锁 label——品牌定稿时一并替换
- 已试败途：
  1. **next@16.5.1 的 `priority` 不再自动给 img 输出 `fetchpriority="high"`**（源码 `get-img-props.js` 只在用户显式传 `fetchPriority` 时透传；priority 改为 head 里 `<link rel="preload" as="image">`）——需显式传 `fetchPriority="high"` 才满足规格 §4"img 携带 fetchpriority"；build 冒烟断言因此一次 RED→修正转绿
  2. **next/image@16.5 无 `media` prop**（类型已移除）——`mobileSrc` 美术方向做不了双 Image；实现取规格允许的"缺省 desktopSrc + sizes 裁切"路径，`mobileSrc` 保留为类型/校验槽位，供未来 `<picture>` 或上游恢复 media 时启用
  3. tsc rest 解构会丢可选键类型：`const { secondaryCta, ...rest } = HERO_CONTENT` 后 `rest.secondaryCta` 报 TS2339——断言改在源对象上 `expect(secondaryCta).toBeTruthy()`
  4. RED 阶段 `next build` 会对 `__tests__/*.tsx` typecheck，引用未创建模块即拖垮 styling 冒烟的 beforeAll build——预期噪音，勿排除测试目录出 tsconfig（先例同 frontend-styling-stack 检查点第 3 条）
- 下一步：4.2 git 逐项请示——(a) frontend 子仓提交并推送 `feature/homepage-hero`；(b) 主仓提交推送：change 四件套 + backlog 登记 + 子模块指针 bump + 本检查点。4.3 归档（demo-api MODIFIED 合入稳态规格 + homepage-hero 落 specs/）时机由人决定
- 未提交内容：frontend 子仓（routes/config/组件三件/页面重组/两测试/webp/zod 依赖入 package.json+lock）；主仓（openspec/changes/add-homepage-hero/ 五文件、tasks/backlog.md 前端工程节、tasks/sessions 本文件、frontend gitlink 指针）

---

# checkpoint — add-homepage-hero — 2026-12-13 14:05（子仓推送与归档落库）

- 触发：人批准"子仓+主仓都提交推送、本次一并归档"
- 子仓已推送：frontend `c2d5aab`（feat: add homepage hero…，12 files +322/−11，git 识别 rename page.jsx→(home)/demo/page.tsx 77%）→ origin/feature/homepage-hero；`git ls-remote` 确认远端=本地 HEAD、status 干净后才动归档。子仓 main 尚未合入该分支（先例：合 main 与分支清理系另行指示，未获批准不动）
- 归档已执行：delta 4 条 ADDED 全量合入 `openspec/specs/homepage-hero/spec.md`（稳态格式：去 (delta)、补 Purpose、ADDED→Requirements）；demo-api 1 条 MODIFIED 合入稳态规格（消费页面挂载 → `/demo`，两处 Scenario"首页"→`/demo`）；specs/README 清单追加 homepage-hero；change 目录移入 `openspec/changes/archive/2026-12-13-add-homepage-hero/`；proposal 状态行转 archived；tasks 4.2 拆 a/b 并全勾 + 验证证据节
- architecture.md post-archive sync：组件清单 +homepage-hero 行；前端请求链 bullet 改 `(home)/demo/page.tsx`；新增"首页首屏"链路 bullet（含 zod/ROUTES 说明）
- 遗留提示：① 品牌定稿到货换 `hero.config.ts`（背景图单行 import + title/subtitle 暂定文案 + 渐变 token 复审）；② 浏览器级验收在 backlog `add-frontend-e2e-toolchain`；③ `?q=`/AI_CTA 契约随 ai-entry 单元交付（D-1/D-8）；④ frontend `feature/homepage-hero` 合 main 与远端分支清理待另行指示
