# frontend-styling-stack

状态：archived（2026-12-13，经用户"批准"指令实施并归档：delta 已全量合入 `openspec/specs/styling/spec.md`；frontend 子仓 1c6d884 已推送 origin/feature/frontend-styling-stack；主仓指针 bump + 文档提交推送待用户指示）

## Why

`openspec/homepage/` 的 6 份首页单元规格（hero / feature-nav / top-spots / hot-posts / ai-entry + README）全部以"React + Next.js App Router（RSC 优先）、**Tailwind CSS + shadcn/ui**、mobile-first、next/image"为技术前提，并直接引用其具体语义：shadcn/ui `Button`/`Card` 以 `asChild` 包 `next/link`（hero、feature-nav、top-spots、hot-posts、ai-entry 共 5 处）、徽章配色沿用 shadcn 语义 token（`primary`/`secondary`）、`fallbackGradient` 为 Tailwind 渐变类名字符串（hero）。而 `frontend/` 现状**没有任何样式栈**：`package.json` 仅 next/react/react-dom + vitest，无 tailwind/shadcn 依赖，无 postcss 配置，甚至没有全局 CSS 文件（`src/app/` 仅 layout.jsx/page.jsx）；ADR-0004 明确把"无样式"记为迁移遗留。同时 TECH_SELECTION.md 前端约束 F1–F4 无样式栈条款——按该文件第 0 节，改技术栈须经 openspec 变更 + ADR 补记（先例：add-spring-ai 经 ADR-0005 新增 B6）。样式栈不先立项落地，homepage 6 个单元规格一个都无法开工。

## What Changes

- **Tailwind CSS v4 样式管线**（4.3.5，npm latest，2026-12-13 查证）：`tailwindcss` + `@tailwindcss/postcss` + `postcss`（官方 Next.js 指南三件套，dev 依赖）；新增 `frontend/postcss.config.mjs`；新增 `frontend/src/app/globals.css`（`@import "tailwindcss"`，CSS-first——v4 无 tailwind.config.js、无 content 数组）；`src/app/layout.jsx` 引入 globals.css。
- **TS 底座（最小编辑）**：`typescript` + `@types/*`（dev 依赖）；`jsconfig.json` → `tsconfig.json`（`strict: true` + `allowJs: true` + `@/*` 别名）。这是 shadcn CLI 的硬前提（生成 `.tsx` 与 components.json tsConfig paths），同时使 F1 的"TypeScript 严格模式"从 ADR-0004 悬空状态转为就位。既有 JS 文件与测试零改动。
- **shadcn/ui 组件基线（Radix base）**：`shadcn@4.24.1`（npm latest，2026-12-13 查证；旧包 `shadcn-ui` 已废弃）init 生成 `frontend/components.json` + `src/lib/utils.ts`（`cn()`）+ globals.css 主题段（`@theme inline` + `:root/.dark` 语义变量）；`add` 首批基线组件 `button`、`card` 进 `src/components/ui/`。**base 必须显式选 Radix**——2026-07 起 CLI 默认 base 是 Base UI（`render={}` API），与 homepage 规格的 `asChild` 语义冲突，论证见 design.md D-2 / ADR-0006。
- **文档与登记**：TECH_SELECTION.md 新增 F5 样式栈条款；ADR-0006 落 `context/decisions/`；project.md、frontend/README.md（现仍写 Vue3+Vite8，滞后）等文档行同步。

## Impact

- 仅 `frontend/` 子模块：package.json + lockfile、postcss.config.mjs、tsconfig.json（替代 jsconfig.json）、globals.css、layout.jsx 一行 import、components.json、src/lib/utils.ts、src/components/ui/ 首批组件；新增 dev 依赖 tailwindcss/@tailwindcss/postcss/postcss/typescript/@types/*（护栏 7 备选比较见 design.md D-1/D-2/D-5）。
- `openspec/specs/` 新增 capability `styling`（delta 见本目录 specs/styling/spec.md）。
- 既有 vitest 6 条测试零回归；后端、Makefile 命令面零改动（工具链规格的"双端版本由各自清单锁定"不受扰动）。
- homepage 6 单元自此解除技术前提阻塞，各自另开 change 实施。
- 环境注意（add-spring-ai 验证证据遗留）：沙箱出网须经本地代理；npm 慢时可配 npmmirror 镜像。

## Out of Scope

- homepage 6 单元的任何页面实现与它们专属的组件/blocks——本变更只交付样式管线 + 组件基线 + token 底座；各单元需要的其余组件（badge、skeleton 等）由各自 change 经 CLI `add` 引入。
- 主题切换 UI 与深色模式体验设计（`.dark` token 段随 init 就位，但不做切换器与验收）；品牌级设计 token（oklch 色板定制、字体、圆角）另行议。
- 既有 JS 文件（`src/lib/api.js`、`src/app/*.jsx`、测试）的 TS 改写——`allowJs` 并存，改写随后续 change。
- F4/C2 类型化客户端（springdoc 未落，维持 ADR-0004 结论）。
