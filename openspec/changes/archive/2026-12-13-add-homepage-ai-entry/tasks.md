# add-homepage-ai-entry — 实施任务

顺序即依赖；每步完成勾验。RED 先于 GREEN（TDD）。

## 1. RED（测试先行，记录失败）

- [x] 1.1 新增 `__tests__/content/ai-scenes.test.tsx`：AI_CTA 快照（label 逐字符）；6 卡 `sceneHref` 经 `URLSearchParams` 往返等于 presetQuestion（中文/空格/问号用例）；zod 负例（5 项、空 presetQuestion、>200 字符、href >2048 字节均 throw）；id 封闭联合不重复。
- [x] 1.2 扩展 `__tests__/home/hero.test.tsx`（或合页用例文件）：合页 `renderToStaticMarkup` 同屏 "Stuck in China? Ask now" 恰一次；`hero.config.primaryCta` 与 `AI_CTA` 同源；flag 双隐藏用例（`vi.mock('@/lib/features')` + 动态 import AiSceneCards 与 HeroActions，flag=false 时区块容器与主 CTA 同时消失）。
- [x] 1.3 新增 `__tests__/home/ai-scene-cards.test.tsx`：`id="ai-scenes"` 容器、`ul` + `aria-label="AI 助手快捷场景"`、6 链接可访问名含场景名+预置问题（sr-only）、icon aria-hidden、区块标题 h2 且页面唯一 h1 不破。
- [x] 1.4 扩展 styling 冒烟（build 产物断言）：首页 HTML 含 `id="ai-scenes"` 与 6 场景文本。运行 `npm test` 记录 RED 清单与原因。

## 2. GREEN（实现）

- [x] 2.1 `src/lib/routes.ts`：追加 `AI_QUERY_PARAM = 'q'`。
- [x] 2.2 `src/lib/features.ts`：`FEATURES = { AI_CHAT: true } as const`。
- [x] 2.3 `src/content/ai-scenes.ts`：`AiSceneSchema`（zod：label 2–8、presetQuestion 5–200、href ≤2048 字节 TextEncoder 守卫）+ `AI_SCENES`（长度恒 6、id 不重复封闭联合）+ `AI_CTA` + `sceneHref()`；图标 Stamp/Map/Train/CreditCard/Languages/PhoneCall（D-5）。
- [x] 2.4 `src/components/ui/card.tsx`：Card 根 `asChild`（Slot；import 来源按 button.tsx 实测同源，D-4）。
- [x] 2.5 `src/components/home/section-header.tsx`：h2 + 副文案 + 可选 id（D-7）。
- [x] 2.6 `src/components/home/ai-scene-cards.tsx`：RSC 区块，flag gate，Card asChild 包 next/link，sr-only 拼接可访问名。
- [x] 2.7 `src/content/hero.config.ts`：primaryCta 改 import `AI_CTA.label/href`（值不变，href 不带 `?q=`，D-1）；`hero-actions.tsx` 主 CTA 加 flag gate；`(home)/page.tsx` 挂 `<AiSceneCards />`。
- [x] 2.8 `npm test` 全绿 + `tsc --noEmit` exit 0。

## 3. 债务登记

- [x] 3.1 backlog `add-frontend-e2e-toolchain` 条目追加本单元浏览器层判据：三档截图（375 单列 6 卡/768 两列/1366 三列）、axe 0 violation、区块零网络请求、flag=false 双构建产物同消失、hydration 无告警。
- [x] 3.2 检查点文档登记 A4 暂定文案债务（单点 `ai-scenes.ts` 替换）。

## 4. 验证与收口

- [x] 4.1 主仓 `make verify` exit 0（后端零回归）+ `make healthcheck` 无新增 WARN/FAIL。
- [x] 4.2 `npx openspec validate add-homepage-ai-entry --strict` 通过。
- [x] 4.3 检查点落 `tasks/sessions/`；AskUserQuestion 请示 git 提交/推送与归档时机（逐项，勿代决）。

## 验证证据（apply 收口 + 归档）

- RED：4 测试文件因 `@/content/ai-scenes`/`@/components/home/ai-scene-cards`/`@/lib/features` 缺模块失败（3 用例失败 + 3 文件收集失败）
- GREEN：`npm test` 48/48（新增 23：ai-scenes 11 + ai-scene-cards 6 + flag-consistency 3 + hero 互锁 2 + build 冒烟 1）、`npx tsc --noEmit` exit 0
- 主仓：`make verify` exit 0（后端零回归）、`make healthcheck` 0 WARN 0 FAIL、`npx openspec validate --all` 8 passed 0 failed、`validate add-homepage-ai-entry --strict` 通过（`spec/task` 长度 WARNING 为既有项非本变更）
- git（逐项批准）：frontend `feature/homepage-ai-entry` 新分支 `84aae72`（14 files +500/−10）已推 origin；主仓 `66b12c9` 已推 origin/main（gitlink c2d5aab→84aae72）
- 归档：delta 4 条 ADDED 合入 `openspec/specs/homepage-ai-entry/spec.md`（补 Purpose）；specs/README 清单追加；architecture.md 组件行 + 首页链路 bullet 同步；本目录移入 `archive/2026-12-13-add-homepage-ai-entry/`
