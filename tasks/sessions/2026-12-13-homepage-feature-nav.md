# checkpoint — add-homepage-feature-nav — 2026-12-13 14:32

- 位置：tasks.md 1.1~4.2 全部完成并勾选，只剩 4.3 git（**提交推送逐项须经用户批准**，"开工+全流程"授权不含 git 逐项批准豁免）与归档（时机由人决定）。分支方案待 git 请示：frontend 子仓 HEAD=84aae72（feature/homepage-ai-entry，已推干净），本单元新改动叠在其上未提交——按 ai-entry 先例建议新起 `feature/homepage-feature-nav`；主仓 main@0166a53 工作树未提交（change 四件套 + backlog + 本检查点 + gitlink 待 bump）
- 状态：TDD RED→GREEN 全程有据。RED：3 文件失败（feature-nav.test.tsx 文件级收集失败 + hero/flag-consistency 扩展用例，共 4 failed 用例 + 文件级），根因 = `@/content/feature-nav`、`@/components/home/feature-nav` 缺模块与 ROUTES 缺 COMMUNITY/GUIDES；既有 26 用例零回归。GREEN：`npm test` **73/73**（ai-entry 轮 48 + 本单元 25：feature-nav 15 + flag-consistency +1 + hero 合页扩展 + styling 冒烟 +1）、`npx tsc --noEmit` exit 0、`make verify` exit 0、`make healthcheck` 0 WARN 0 FAIL 且唯一在途=本变更四件套齐备、`validate add-homepage-feature-nav --strict` 通过
- 已落地（frontend 子仓，全部未提交）：新文件 `src/content/feature-nav.ts`（FeatureNavCardSchema：id 三元联合 community/guides/ai、title 2–8、subtitle 5–40、icon z.custom、href=z.enum(Route 值集)、flag=z.enum(['AI_CHAT','ALWAYS'])；列表 length(3)+id 不重复 superRefine；FEATURE_NAV_CARDS 声明序 社区/景点攻略/AI 助手（Users/MapPin/Bot，D-6 暂定中文）+ visibleNavCards(cards,features) 纯函数（声明序过滤、ALWAYS 恒真、0 卡 console.warn 恰一次，features 参数显式 boolean 值类型绕开 as const 字面量坑）+ gridItemClass(total,index)（仅 (3,2)/(1,0) 返回 md:col-span-2 lg:col-span-1）+ assertFeatureNavCards 负例入口）、`src/components/home/feature-nav.tsx`（RSC；id="feature-nav"、ul aria-label="功能导航"、容器类恒定串 `grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3`（gap 后置，冒烟锁连续子串）、Card asChild 整卡单链接、可访问名=标题+sr-only 全角冒号+副文案、icon aria-hidden、无 h1、0 卡返 null）；修改 `src/lib/routes.ts`（+COMMUNITY='/community'、GUIDES='/spots'，D-1 注释含 404 预期）、`src/app/(home)/page.tsx`（AiSceneCards 后挂 FeatureNav，D-5 顺序）；测试新增 feature-nav.test.tsx（15 用例），扩展 flag-consistency.test.tsx（renderPair 三组件 + ALWAYS 恒真新用例）、hero.test.tsx（合页扩至三组件，CTA 恰一次互锁）、styling.test.mjs（首页产物含 id="feature-nav"+三卡标题+纯路由锚点，冒烟 6→7 条）
- 已试败途：
  1. **textOf 剥空白过猛**：可访问名断言 helper 用 `\s+→''` 会吃掉文案合法词内空格（"AI 助手"→"AI助手"）；改 `\n\s*→''` 只去标签间换行缩进
  2. **next build 对 __tests__ 做 type check**：测试 helper 对象缺 icon 字段/flag 加宽成 string → build 冒烟在 beforeAll 挂；helper 加 icon 并 `as unknown as FeatureNavCard` 放宽负例注入
  3. 上轮教训仍有效：单次 Write 过大触发 prompt 超限——本文件测试分 3 块（Write+2×Edit）写盘成功
- 契约要点（后续 homepage 单元开工前先读）：① `FEATURE_NAV_CARDS` 唯一出处=`content/feature-nav.ts`，渲染序=声明序，加卡须同步规格 §2；② `FeatureKey = keyof FEATURES | 'ALWAYS'`（D-2，ALWAYS 是恒真逃生门不进 FEATURES）；新组件接 flag 同读 `lib/features.ts`；③ 3-2-1 补位逻辑只在 `gridItemClass` 纯函数，容器类恒定串被 styling 冒烟锁为连续子串——改容器 class 顺序会破冒烟；④ `/community` `/spots` 目标页未交付，404 属 D-1 预期中间态，页面单元交付时应顺带消解；⑤ AI 卡 href=ROUTES.AI_CHAT 纯路由不带 ?q=（与 Hero CTA 同口径），场景卡 ?q= 模式不扩散到 nav；⑥ 三卡中文文案为 D-6 暂定稿，单点替换 `feature-nav.ts` 字面量（测试只锁结构/拼接模式，styling 冒烟只断在场不锁次数）
- 口径张力记录（propose 时已留档）：D-1 规格 §2 举例 `/ai` 实以 ROUTES.AI_CHAT='/assistant' 为准；D-2 规格原文 `lib/flags.ts` 实以稳态 `lib/features.ts` 为准——稳态规格归档措辞已按实测写
- 浏览器层债务：已追加进 backlog `add-frontend-e2e-toolchain`（prefetch 仅可见卡一次、tap≥44px、3/2/1 卡三档截图补位、axe、三卡死链 crawl、新标签无 query 泄漏）
- 下一步：4.3 git 逐项请示——(a) frontend 子仓提交推送（建议新分支 feature/homepage-feature-nav，自 84aae72 起出）；(b) 主仓提交推送 main（四件套 + backlog + 检查点 + gitlink bump）。归档（4 条 ADDED 落 specs/homepage-feature-nav/ + specs/README + architecture.md 同步）时机由人决定
- 未提交内容：frontend 子仓（新 2 源文件 + 改 2 源文件 + 新 1 测试 + 改 3 测试）；主仓（openspec/changes/add-homepage-feature-nav/ 四件套含勾选、tasks/backlog.md 追加、tasks/sessions 本文件、frontend gitlink 指针待提交后 bump）

---

# checkpoint — add-homepage-feature-nav — 2026-12-13 14:40（子仓推送与归档落库）

- 触发：人三项批准（均"按照你推荐的来"）——子仓新分支提交推送 / 主仓提交推送 main / git 完成后一并归档
- 子仓已推送：frontend `b5ad767`（feat: add homepage feature-nav…，8 files +389/−8，3 新文件）→ origin/feature/homepage-feature-nav（新分支，自 84aae72 即 ai-entry 分支 HEAD 起出）；`git ls-remote` 确认远端=本地 HEAD、status 干净后才动归档。遗留：`feature/homepage-hero`、`feature/homepage-ai-entry`、`feature/homepage-feature-nav` 均未合子仓 main、远端 `feature/frontend-styling-stack` 未删——均待另行指示，勿动
- 主仓 apply 提交已推送：`c686f74`（四件套 + backlog 追加 + 检查点 + gitlink 84aae72→b5ad767）→ origin/main
- 归档已执行：delta 4 条 ADDED 全量合入 `openspec/specs/homepage-feature-nav/spec.md`（稳态格式：去 (delta)、补 Purpose、ADDED→Requirements；R2 措辞按实现校正 `filter`→`visibleNavCards` 纯函数，稳态与代码一致铁律）；specs/README 清单追加 homepage-feature-nav；architecture.md 组件清单 +homepage-feature-nav 行 + 首页首屏 bullet 重写（三区块 + feature-nav 来源 + ROUTES 三新键 404 预期 + FeatureKey/ALWAYS 措辞）；proposal 状态转 archived、tasks 4.3 勾选 + 验证证据节；change 目录移入 `openspec/changes/archive/2026-12-13-add-homepage-feature-nav/`
- 归档后验证：`npx openspec validate --all` 9 passed 0 failed（spec/task 长度 WARNING 为既有项）、`make healthcheck` 0 WARN 0 FAIL 且在途变更=0
- 遗留提示：① 三卡中文文案为 D-6 暂定稿，定稿单点替换 `content/feature-nav.ts`；② 浏览器级验收判据已在 backlog `add-frontend-e2e-toolchain`（本单元追加节）；③ `/community` `/spots` 404 待社区/攻略页面单元交付时消解；④ homepage 6 单元中静态三件套（hero/ai-entry/feature-nav）已齐，下一单元选型待定（榜单/AI 会话页本体等）
