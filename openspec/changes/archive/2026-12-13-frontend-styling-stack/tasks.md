# Tasks — frontend-styling-stack

前置：本 change 获批准后方可 apply；实施在 feature 分支或 worktree（AGENTS.md 开发规范）。沙箱出网须经本地代理，npm 慢时配 npmmirror 镜像（add-spring-ai 验证证据遗留）。

## 0. 基线

- [x] 0.1 记录基线：`cd frontend && npm install && npm test && npm run build` 全绿（vitest 6 条 + `.next/` 产出），输出存档备查

## 1. 测试先行（RED）

- [x] 1.1 新增 `frontend/src/__tests__/styling.test.mjs`（`testEnvironment: 'node'`）：断言 `frontend/postcss.config.mjs` 存在且插件名为 `@tailwindcss/postcss`；`frontend/src/app/globals.css` 存在且含 `@import "tailwindcss"`；`src/app/layout.jsx` 引入 globals.css。跑 `npm test` 记录 RED（文件不存在）
- [x] 1.2 新增 `frontend/src/__tests__/ui.test.tsx`：渲染 `Button asChild` 包 `next/link` 与 `Card`，断言输出 `<a href>` 且组件样式类合并（cn 语义）。先安装 dev 依赖 `@testing-library/react`（护栏 7 理由：渲染断言的最小承载，仅 dev）；vitest 配置补 jsdom+TSX 支持。跑 `npm test` 记录 RED（组件不存在）
- [x] 1.3 构建冒烟：在 styling.test.mjs 增加用例，spawn `npm run build`（vitest timeout ≥180s）后断言 `.next` 静态 CSS 含 Tailwind preflight/utility 标记（`--tw-`）。记录 RED（实施修正：Next 16 Turbopack 产物在 `.next/static/chunks/*.css` 而非 webpack 的 `.next/static/css/`，断言递归扫描 `.next/static`）

## 2. 实现（GREEN）

- [x] 2.1 样式管线：`npm i -D tailwindcss@^4.3.5 @tailwindcss/postcss@^4.3.5 postcss`；新建 `frontend/postcss.config.mjs`；新建 `frontend/src/app/globals.css`（`@import "tailwindcss"`）；`src/app/layout.jsx` 加 globals.css import。验证：`npm test` 的 1.1/1.3 转绿、`npm run build` 绿、既有 6 条零回归
- [x] 2.2 TS 底座：`npm i -D typescript @types/react @types/react-dom @types/node`；删 `frontend/jsconfig.json`，新建 `frontend/tsconfig.json`（`strict: true`、`allowJs: true`、`checkJs: false`、`paths: {"@/*": ["./src/*"]}`，其余按 Next 16 模板）。验证：`npx tsc --noEmit` exit 0；vitest 全绿（存量 JS 不受 checkJs 影响）
- [x] 2.3 shadcn init（Radix base，见 D-2）：`npx shadcn@4.24.1 init -b radix -p nova --no-monorepo -y` 非交互完成（实施修正：4.24.1 无 `radix-nova` 预设——网上旧教程过时，实际 `-p nova` + `-b radix` 组合，style 落库自动记 `radix-nova`）。产物核对：`frontend/components.json`（style=radix-nova、`rsc: true`）、`src/lib/utils.ts`（`cn`）、globals.css 主题段（`@import "tw-animate-css"`、`@import "shadcn/tailwind.css"`、`@custom-variant dark`、`@theme inline` + `:root/.dark`）。验证：`npm run build` 绿；globals.css 原 `@import "tailwindcss"` 行保留在首行
- [x] 2.4 基线组件：`npx shadcn@4.24.1 add button card` → `src/components/ui/button.tsx`、`card.tsx`。验证：1.2 转绿、`npx tsc --noEmit` 绿、`npm test` 全绿
- [x] 2.5 依赖收口核对：`shadcn` CLI 移入 devDependencies（实施修正：init 误置 dependencies）；运行时新增 radix-ui/class-variance-authority/cn/lucide-react/tw-animate-css 为源码拷贝模式必然成本，保留——tasks 原口径"运行时仅 next/react/react-dom"过严，按此放宽；lockfile 复现验证 `npm ci`（404 包）通过

## 3. 文档与登记

- [x] 3.1 `TECH_SELECTION.md` 新增 F5（样式栈约束：Tailwind ≥4.3 CSS-first + shadcn/ui Radix base 源码入仓 + 语义 token 主题、禁混其他样式方案，注明经本变更 + ADR-0006 引入）
- [x] 3.2 `openspec/project.md` 前端技术栈行、AGENTS.md 子模块表 frontend 行与 frontend 目录段（jsconfig→tsconfig、补 postcss/components.json/globals.css/components-ui）、`harness/commands.md` 技术栈行同步（实施修正：不存在 frontend/README.md，摘要期记忆有误，无此项）
- [x] 3.3 ADR-0006 落 `context/decisions/0006-adopt-tailwind-v4-with-shadcn-radix-base.md`（accepted，按 0000-template；备选表从 design.md D-2/D-5 浓缩）
- [x] 3.4 `tasks/sessions/2026-12-13-frontend-styling-stack.md` 检查点

## 4. 验证与收尾

- [x] 4.1 父仓 `make verify` 全绿、`make healthcheck` 0 WARN 0 FAIL
- [x] 4.2a frontend 子模块提交推送（2026-12-13 经用户指示执行：`1c6d884` feat: add Tailwind CSS v4 + shadcn/ui (Radix base) styling stack，14 files +7443/−1606，推送 origin/feature/frontend-styling-stack 并经 ls-remote 确认远端=本地 HEAD、工作树干净）
- [x] 4.2b 父仓指针 bump + 文档提交推送（2026-12-13 经用户指示执行：main 单提含子模块指针 frontend→1c6d884 与全部文档，提交前 `make verify` exit 0，推送 origin/main 并经 ls-remote 确认）
- [x] 4.3 归档（2026-12-13 经用户指示执行：delta 4 条 ADDED 全量合入 `openspec/specs/styling/spec.md`（仅头部转稳态格式：去 (delta)、补 Purpose、ADDED→Requirements）；specs/README 当前规格清单追加 styling；本目录移入 `archive/2026-12-13-frontend-styling-stack/`；ADR-0006 关联路径同步为归档路径）

## 验证证据（apply @ 2026-12-13）

- 基线（0.1）：`npm test` → Tests 6 passed；`npm run build` exit 0（`.next/` 正常，dev/prod 路由表原样）。
- RED（第 1 节）：`npm test` → Test Files 2 failed | 2 passed (4)，Tests 4 failed | 6 passed (10)——styling.test.mjs 4 失败（3 文件缺失 + `.next` 无 CSS 产物），ui.test.tsx 文件级失败（`@/components/ui/button` 无法解析）。
- 中间态记录：tsconfig 就位但组件未 add 前，`npm run build` typecheck 拦 `__tests__/ui.test.tsx`（TS2307）——TDD 预期中间态，init+add 后一次转绿（见"已试败途"3，检查点）。
- shadcn init 实测（2.3）：`init -b radix -p radix-nova` 报 "Invalid preset"（可用：nova/vega/maia/lyra/mira/luma/sera/rhea）→ 改 `-b radix -p nova` 成功；"Verifying framework. Found Next.js / Validating Tailwind CSS. Found v4"；产出 components.json（style=radix-nova、rsc=true、cssVariables=true）、src/lib/utils.ts、globals.css 主题段。
- GREEN 终态：`npx tsc --noEmit` exit 0；`npm test` → **Tests 13 passed (13)**（styling 4 含构建冒烟 15.9s、ui 3 含 asChild 合并断言、既有 6 零回归）；`npm ci`（删 node_modules 全新装 404 包）后复跑仍 13 passed。
- 父仓：`make verify` exit=0（后端零回归 + 前端 13）；`make healthcheck` 0 WARN, 0 FAIL（含"变更 frontend-styling-stack 四件套齐备"）。
