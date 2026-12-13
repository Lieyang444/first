# add-homepage-hero

状态：archived（2026-12-13，经用户"开工"+"子仓+主仓都提交推送、本次一并归档"批准实施：delta 4 条 ADDED 合入 `openspec/specs/homepage-hero/spec.md`、1 条 MODIFIED 合入 `openspec/specs/demo-api/spec.md`；frontend 子仓 c2d5aab 已推送 origin/feature/homepage-hero；主仓指针 bump + 文档同批提交推送）

## Why

首页 6 个交付单元（`openspec/homepage/README.md` 索引）中，hero 是零依赖静态单元、主转化入口（PRD 1.3"首页首屏品牌传达与主转化入口"）。样式栈已就位（`specs/styling/`：Tailwind v4 + shadcn/ui Radix base + TS strict 底座，ADR-0006），hero 的 `HeroActions`（Button `asChild` 包 `next/link`）正是该栈的目标消费形态。经 explore 确认：单元规格成熟（`openspec/homepage/homepage-hero.md`，WHEN/THEN + `HeroContent` 契约完备），真实缺口不在单元间依赖，而在验收工具链与仓库现状之间——本变更按分层验收落地。

## What Changes

- **`src/lib/routes.ts`（新，本单元拥有）**：`ROUTES` 常量对象，`AI_CHAT = "/assistant"` 冻结（类型经 `typeof` 派生收窄，禁止裸字符串；会话页本体 Out of Scope，短期内该链接为 404 中间态，改名由引用处编译失败暴露）。
- **`src/content/hero.config.ts`（新）**：`HeroContent` 类型 + `HERO_CONTENT` 构建期常量 + `assertHeroContent`（zod，模块加载即 parse：title ≤60 / subtitle ≤160 / label ≤24 / alt 非空 / anchorId `[a-z0-9-]{1,64}`），超长即构建/CI 失败。
- **组件（新，`src/components/home/`）**：`HeroSection`（RSC 唯一入口）= `HeroBackground`（`next/image` `priority` + `fetchpriority=high` + 响应式 `sizes`，渐变先绘制为底层、图片 fade 叠加，CLS=0）+ 标题组（页面唯一 `h1`，clamp 截断）+ `HeroActions`（主 CTA `Button asChild`→`ROUTES.AI_CHAT`；次级引导 `a`→`#top-spots`，`secondaryCta` 可缺省）。
- **背景占位图**：`src/assets/hero-desktop.webp`（1366×768，ffmpeg `gradients` 滤镜生成，色调与 `fallbackGradient` 同族）；品牌定稿图到位后仅换 `hero.config.ts` 一行 import。
- **首页让位**：`app/page.jsx` → `app/(home)/page.tsx`（RSC，渲染 HeroSection）；demo 三态页迁 `app/(home)/demo/page.tsx`（内容等价迁移，BFF `/api/hello` 零改动）——demo-api 规格挂载路径随之 MODIFIED。
- **新依赖**：`zod`（第一个新增运行时依赖，按 ADR-0006 源码拷贝模式的口径登记：构建期校验的真实运行时依赖，非 CLI 工具）。

## Impact

- 仅 `frontend/` 子模块：新增 routes/content/组件/资产 + page 重组；既有测试 13 条零回归预期（hello-route/api 测 BFF 与 lib，不涉页面路径；ui 测 button/card）。
- 规格：新增 capability `homepage-hero`；`specs/demo-api/spec.md` 一条 MODIFIED（"前端消费示例接口"场景打开路径 首页→`/demo`）。
- **验收分层（本次显式移交）**：vitest 层（文案快照、唯一 h1、CTA 单 `<a>` + href、渐变兜底、zod 负例、build HTML 冒烟含 `fetchpriority`）随本变更交付；浏览器层（Playwright 三档截图/禁 JS/锚点两例、axe 扫描、Lighthouse LCP/CLS、Storybook 演示）移交 `tasks/backlog.md` 新登记条目 `add-frontend-e2e-toolchain`，其 checklist 以 `openspec/homepage/homepage-hero.md` 第 4 节为准逐项补齐。
- 单元文档 `openspec/homepage/homepage-hero.md` 作为输入源保留不动；归档后稳态规格 `specs/homepage-hero/spec.md` 为真相。

## Out of Scope

- 单元规格自身 Out of Scope 全部继承：个性化 Hero、多语言、A/B、视频/动效背景、文案运营后台可配（假设 A1：不可后台配；PRD 1.3 若定稿要求可配则数据依赖升格 API 另立变更）。
- AI 会话页与 `?q=` 消费（AI 助手域）、`AiSceneCards` 与 `AI_CTA` 导出（`homepage-ai-entry` 单元，见 design D-1）、`#top-spots` 榜单本体。
- 浏览器级验收工具链（backlog 移交项，design D-3）。
