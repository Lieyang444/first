# add-homepage-ai-entry

状态：archived（2026-12-13，经用户"按照你推荐的来"批准开工；apply 验证全绿后 git 逐项批准，子仓 `84aae72`/主仓推送完成后归档）

## Why

homepage 6 单元中第二个静态零依赖单元（`openspec/homepage/homepage-ai-entry.md`）：把"不知道从哪开始"的新访客一步送进 AI 会话——6 个高频场景卡 + `AI_CTA` 契约。更重要的是**收口 hero 归档时移交的债务**：add-homepage-hero design D-1/D-8 明确 `AI_CTA`/`presetQuestion`/`?q=` 契约随本单元交付，届时 Hero 的 primaryCta 从字面量切换为 import 同源（规格 §3"import 而非复制"）。当前 `hero.config.ts` 里 label 是字面量 + 快照互锁，正是本变更要替换的占位形态。

## What Changes

- **`src/content/ai-scenes.ts`（新，契约拥有者）**：`AiScene`（id 六元封闭联合 / label 2–8 字符 / icon LucideIcon / presetQuestion 5–200 字符且序列化 URL ≤2048 字节）+ `AI_SCENES`（zod 锁长度恒 6、id 不重复）+ `AI_CTA`（label 快照锁 "Stuck in China? Ask now"，href=`ROUTES.AI_CHAT`，presetQuestion 首问示例）；模块加载即 zod parse。
- **`src/lib/routes.ts`（扩展）**：追加共享契约常量 `AI_QUERY_PARAM = 'q'`（规格 §4：与 routes.ts 同文件管理）。
- **`src/lib/features.ts`（新）**：`FEATURES = { AI_CHAT: true } as const`——AiSceneCards 与 Hero 主 CTA 的唯一开关（规格 §3 异常路径 4）。
- **`src/components/home/section-header.tsx`（新，本单元拥有）**：区块标题 h2 + 副文案，两榜单元后续复用。
- **`src/components/home/ai-scene-cards.tsx`（新）**：RSC 区块（`id="ai-scenes"`），`<ul aria-label="AI 助手快捷场景">` × 6 `SceneCard`（Card `asChild` 包 `next/link`，可访问名 = 场景名 + sr-only 预置问题，icon aria-hidden）；`FEATURES.AI_CHAT=false` 时整块不渲染。
- **`src/components/ui/card.tsx`（扩展）**：`Card` 根支持 `asChild`（Radix Slot 组合，默认渲染零变化）——整卡单链接的规格形态所需，按钮基线的同款能力。
- **`src/content/hero.config.ts`（切换同源）**：`primaryCta` 引用 `AI_CTA` 的 label/href（值不变，快照零漂移；href 保持纯路由不带 `?q=`，见 design D-1）。
- **`src/components/home/hero-actions.tsx`（gate）**：主 CTA 受 `FEATURES.AI_CHAT` 控制（flag 一致性）。
- **`src/app/(home)/page.tsx`**：Hero 下方挂 `<AiSceneCards />`。
- 不新增运行时依赖（zod/lucide-react/radix-ui 均已在）。

## Impact

- 关联规格：新增 capability `homepage-ai-entry`（4 条 ADDED）；`homepage-hero` 稳态规格**零修改**（AI_CTA 切换不改值、flag 默认 true，既有 Scenario 全部仍真——design D-1/D-2 记录了张力与依据）。
- 页面结构：首页从单 Hero 变为 Hero + AiSceneCards 两区块；页面唯一 `h1` 不破（区块标题 h2）。
- 浏览器层验收（375/768/1366 截图、axe、网络零请求断言、flag 双构建产物用例）延续分层口径，追加登记进 backlog `add-frontend-e2e-toolchain`。
- 假设 A4（6 场景清单与文案待 1.3 定稿校）：本实现为暂定文案，单点 `ai-scenes.ts` 替换（同 hero 暂定文案债务族，检查点登记）。
- 风险：Card asChild 扩展动到 CLI 生成文件——本地维护面，默认路径零变化 + 既有 ui.test 回归护栏。
