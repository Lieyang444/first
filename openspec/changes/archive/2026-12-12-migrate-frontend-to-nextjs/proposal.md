# migrate-frontend-to-nextjs

状态：archived（2026-12-12 归档，主仓 `c60ebc3`；两条 MODIFIED 已合入 `openspec/specs/toolchain` 与 `openspec/specs/demo-api`，ADR-0004 保持 accepted）。补记原文：实施先于本 change 文档，2026-12-12 用户显式指令"A 薄 BFF + 一次性切换"即为提案批准；本文件为 TECH_SELECTION.md 第 0 节"改造本仓库须另走 openspec 变更并记 ADR"与 E3 形式要件的补记，实现与验证证据见 tasks.md。

## Why

TECH_SELECTION.md（2026-12-12 定稿）把产品前端约束为 Next.js ≥16.5.1 App Router（F1）并禁止 Vue/Nuxt（F2），而骨架前端仍是 Vue 3.5 + Vite 8，与选型约束不一致；双心智模型会稀释 AI 编码语料并造成双重维护（F2/F3 论证）。迁移窗口恰在成本最低点：前端仅 1 个页面、4 个文件（约 70 行有效代码）、零路由、零状态库、零样式文件。

## What Changes

`frontend/` 从 Vue 3 + Vite 一次性全量重写为 Next.js 16.5（App Router）+ React 19：数据层采用薄 BFF（`app/api/hello/route.js` 纯转发 :8080），渲染模式客户端为主（`'use client'`），测试框架保留 Vitest 5。

## Impact

- specs（delta 见 `specs/`）：`toolchain`（前端从零到绿灯 / 一键并行开发两个 Scenario 更新）、`demo-api`（前端消费示例接口：链路经薄 BFF，降级语义归一为 502）
- 代码：`frontend/` 整体换血——删 `index.html`/`vite.config.js`/`main.js`/`App.vue`/旧 `dist/`；新增 `src/app/`（layout/page/api handler）、`src/lib/api.js` 平移；后端零改动
- 依赖：移除 vue/@vitejs/plugin-vue/vite；新增 next 16.5.1、react/react-dom 19.3.1、@vitejs/plugin-react、jsdom；vitest 5 保留（Next 官方收录方案）
- 文档面同步：`AGENTS.md`、`openspec/project.md`、`harness/commands.md`、`harness/environment.md`、根 `Makefile` 描述
- 风险与回滚：纯前端变更，回滚 = revert frontend 子模块提交并回退主仓库 gitlink。风险与备选论证见 ADR-0004 与工作区报告 `research_report_vue_to_nextjs_migration.md`

## Out of Scope

- 不做 TypeScript 化（保持原项目纯 JS，最小化单次变更面；F1 的 TS 严格模式另行 change，已入 backlog）
- 不做 OpenAPI 生成的类型化客户端（F4/C2，依赖后端先接 springdoc，已入 backlog）
- 不启用 SSR/ISR/`'use cache'`（无 SEO 诉求；RSC 切换留给任务页演进）
- 不做部署流水线（D1 的 Vercel/standalone 属产品化阶段）
