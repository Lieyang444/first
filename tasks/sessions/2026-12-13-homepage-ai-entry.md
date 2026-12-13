# checkpoint — add-homepage-ai-entry — 2026-12-13 14:12

- 位置：tasks.md 1.1~4.2 全部完成并勾选，只剩 4.3 git（**提交推送逐项须经用户批准**，"开工"授权不含 git）与归档（时机由人决定）。分支：frontend 子仓沿用 `feature/homepage-hero`（HEAD=c2d5aab 已推，本单元新改动叠其上未提交——是否另开分支/续用同一分支待 git 请示时一并定）；主仓 main@82191d0 工作树未提交
- 状态：TDD RED→GREEN 全程有据。RED：4 测试文件因 `@/content/ai-scenes`、`@/components/home/ai-scene-cards`、`@/lib/features` 缺模块失败（3 用例 + 3 文件收集失败）。GREEN：`npm test` **48/48**（hero 轮 25 + 本单元 23：ai-scenes 11 + ai-scene-cards 6 + flag-consistency 3 + hero 互锁 2 + build 冒烟 1）、`npx tsc --noEmit` exit 0、`make verify` exit 0（后端零回归）、`make healthcheck` 0 WARN 0 FAIL 且唯一在途=本变更、`npx openspec validate --all` 8 passed 0 failed（`spec/task` 既有长度 WARNING 与本变更无关）、`validate add-homepage-ai-entry --strict` 通过
- 已落地（frontend 子仓，全部未提交）：新文件 `src/lib/features.ts`（FEATURES.AI_CHAT=true，D-2 独立文件）、`src/content/ai-scenes.ts`（AiSceneSchema：id 封闭六元联合/label 2–8/presetQuestion 5–200；列表 length(6)+id 不重复+href 全量 TextEncoder ≤2048 字节 superRefine；AI_CTA + sceneHref(URLSearchParams，D-6) + assertAiScenes/assertAiCta；图标 Stamp/Map/Train/CreditCard/Languages/PhoneCall，中文暂定文案 D-5）、`src/components/home/section-header.tsx`（h2+副文案+可选 id，D-7 本单元拥有）、`src/components/home/ai-scene-cards.tsx`（id="ai-scenes"、ul aria-label="AI 助手快捷场景"、Card asChild 包 Link 整卡单链接、sr-only"向 AI 助手提问"拼接、icon aria-hidden、flag gate 返 null 不留占位）；修改 `src/lib/routes.ts`（+AI_QUERY_PARAM='q'）、`src/components/ui/card.tsx`（Card 根 asChild，`import { Slot } from "radix-ui"` + `Slot.Root`，与 button.tsx 同源，默认路径零变化）、`src/content/hero.config.ts`（primaryCta 改 import AI_CTA.label/href，值不变、href 保持纯 /assistant 不带 ?q=，D-1）、`src/components/home/hero-actions.tsx`（主 CTA flag gate，次级锚点不受 gate 影响）、`src/app/(home)/page.tsx`（挂 `<AiSceneCards />`）；测试新增 ai-scenes.test.tsx/ai-scene-cards.test.tsx/flag-consistency.test.tsx，扩展 hero.test.tsx（互锁 describe）+ styling.test.mjs（区块直出产物断言，冒烟 5→6 条）
- 已试败途：
  1. **vi.mock 工厂的 exports 实例被缓存复用**——`vi.resetModules()`+动态 import 翻 flag 时工厂不再执行，flag=false 用例仍渲染出区块；改 mock 导出 getter（`get AI_CHAT(){return flagRef.value}`）后实时读取生效
  2. **Next RSC 产物文本双写**：`.next/server/app/index.html` 内嵌 RSC payload（inline script JSON）重复 CTA 文案 3 次——"同屏恰一次"在产物层必须锁可见文本节点上下文 `>Stuck in China? Ask now<`，纯文本 match 会 +2
  3. `vi.mock` 工厂引用外层变量必须 `vi.hoisted`（直接闭包 let 触发提升报错）
  4. describe 回调是同步函数，内部不能 `await import()`——动态 import 提到文件顶层与 hero.test.tsx 既有顶层 await 惯例并齐
- 契约要点（后续 homepage 单元开工前先读）：① `AI_CTA` 三要素唯一出处=`content/ai-scenes.ts`，hero.config 已 import 同源（label 快照双文件互锁）；Hero CTA 当前**不带** `?q=`（D-1，产品决策留档）；② `AI_QUERY_PARAM='q'` 在 routes.ts，编码=URLSearchParams、href ≤2048 字节，AI 域消费实现不得反向修改；③ `FEATURES.AI_CHAT` 在 `lib/features.ts`，新组件消费 gate 时同读该常量，禁止旁路；④ `SectionHeader` 本单元拥有，两榜单元直接复用（不合形态再开 MODIFIED）；⑤ Card `asChild` 已是底座能力，整卡链接形态直接复用；⑥ 6 场景中文文案为 **A4 暂定稿**，定稿替换单点=`ai-scenes.ts` 字面量（快照只锁 AI_CTA.label，场景内容不锁）
- 浏览器层债务：已追加进 backlog `add-frontend-e2e-toolchain`（三档布局截图、axe 0 violation、区块零网络请求、flag 双构建产物矩阵、hydration 无告警）
- 下一步：4.3 git 逐项请示——(a) frontend 子仓提交（分支去留一并请示：续用 feature/homepage-hero 或新起 feature/homepage-ai-entry）与推送；(b) 主仓提交推送：change 四件套 + backlog 追加 + 本检查点 + 子模块指针 bump。归档（4 条 ADDED 落 `specs/homepage-ai-entry/` + architecture.md 同步）时机由人决定
- 未提交内容：frontend 子仓（新 4 源文件 + 改 4 源文件 + 新 3 测试 + 改 2 测试）；主仓（openspec/changes/add-homepage-ai-entry/ 四件套、tasks/backlog.md 追加、tasks/sessions 本文件、frontend gitlink 指针待提交后 bump）

---

# checkpoint — add-homepage-ai-entry — 2026-12-13 14:25（子仓推送与归档落库）

- 触发：人三项批准——子仓新分支 `feature/homepage-ai-entry` 提交推送 / 主仓提交推送 main / git 完成后一并归档
- 子仓已推送：frontend `84aae72`（feat: add AI scene cards…，14 files +500/−10，7 新文件）→ origin/feature/homepage-ai-entry（新分支，自 c2d5aab 即 hero 分支 HEAD 起出）；`git ls-remote` 确认远端=本地 HEAD、status 干净后才动归档。遗留：`feature/homepage-hero` 与 `feature/homepage-ai-entry` 均未合子仓 main、远端 `feature/frontend-styling-stack` 未删——均待另行指示，勿动
- 主仓 apply 提交已推送：`66b12c9`（四件套 + backlog 追加 + 检查点 + gitlink c2d5aab→84aae72）→ origin/main
- 归档已执行：delta 4 条 ADDED 全量合入 `openspec/specs/homepage-ai-entry/spec.md`（稳态格式：去 (delta)、补 Purpose、ADDED→Requirements）；specs/README 清单追加 homepage-ai-entry；architecture.md 组件清单 +homepage-ai-entry 行 + 首页首屏 bullet 重写（双区块 + ai-scenes/features 来源 + AI_QUERY_PARAM + 会话页本体归 AI 域措辞）；proposal 状态转 archived、tasks 4.3 勾选 + 验证证据节；change 目录移入 `openspec/changes/archive/2026-12-13-add-homepage-ai-entry/`
- 归档后验证：`npx openspec validate --all` 全 passed 0 failed、`make healthcheck` 0 WARN 0 FAIL 且在途变更=0
- 遗留提示：① 6 场景中文文案与 `AI_SCENES`/`AI_CTA.presetQuestion` 为 A4 暂定稿，1.3 定稿单点替换 `ai-scenes.ts`；② 浏览器级验收判据已在 backlog `add-frontend-e2e-toolchain`（本单元追加节）；③ Hero CTA 是否携 `?q=` 首问属产品决策（D-1），需要时开小变更做 hero 规格 MODIFIED；④ `?q=` 会话侧消费实现属 AI 助手域边界
