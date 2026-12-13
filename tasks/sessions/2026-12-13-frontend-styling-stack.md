# checkpoint — frontend-styling-stack — 2026-12-13 12:10

- 位置：tasks.md 1~4.1 全部完成并勾选，只剩 4.2 提交推送（**git 操作逐项须经用户批准**）与归档（由人决定时机）。分支：主仓与 frontend 子仓均为 `feature/frontend-styling-stack`
- 状态：实现与测试全绿。`make verify` 退出码 0（前端 vitest `Tests 13 passed` 含构建冒烟，后端零回归）；`make healthcheck` 0 WARN 0 FAIL（本 change 四件套齐备）；`npx tsc --noEmit` exit 0；`npm ci` 全新安装复现通过
- 已落地（frontend 子仓）：Tailwind CSS 4.3.5 CSS-first 管线（`postcss.config.mjs` + `src/app/globals.css` + `layout.jsx` 引入）；TS 底座 `tsconfig.json`（strict + allowJs + checkJs:false + `@/*`）替代 jsconfig.json；shadcn CLI 4.24.1 init **Radix base**（`components.json` style=`radix-nova`、`src/lib/utils.ts`、globals.css 主题段）+ `add button card`（`src/components/ui/button.tsx`、`card.tsx`）；测试 `styling.test.mjs`(4) + `ui.test.tsx`(3)。主仓：TECH_SELECTION 新增 F5、ADR-0006（accepted）、project.md/AGENTS.md/commands.md 技术栈行同步
- 契约要点（后续 homepage 单元改动前先读）：公共组件组合 API 是 **`asChild`（Radix 语义）**，shadcn CLI 默认 base 已是 Base UI（`render={}`）——新增组件必须沿用 components.json 的 radix-nova 语境，勿加 `-b base`；颜色只用语义 token（`bg-primary`/`text-muted-foreground`…），禁色值硬编码（F5）；globals.css 顶部 `@import "tailwindcss"` 与主题段是 CLI 维护面，手写样式加在文件末尾
- 已试败途：
  1. **Next 16（Turbopack）CSS 产物在 `.next/static/chunks/*.css`**，不是 webpack 时代的 `.next/static/css/`——构建冒烟断言按前者递归扫描；产物判据用 `--tw-` 自定义属性
  2. **shadcn 4.24.1 无 `radix-nova` 预设**（网上旧教程过时），实际可选 `nova/vega/maia/lyra/mira/luma/sera/rhea`；正确组合是 `-b radix -p nova`，落库后 components.json 的 style 自动记为 `radix-nova`
  3. RED 阶段 tsconfig 就位后 `npm run build` 会 typecheck `__tests__` 下的 `.tsx`（引用未创建组件即红）——TDD 中间态属预期，init+add 后一次转绿；勿把 `__tests__` 从 tsconfig include 里排除
  4. shadcn init 会把 CLI 自身写进 `dependencies`——语义是构建工具，已移入 devDependencies；其余新增运行时依赖（radix-ui/class-variance-authority/cn/lucide-react/tw-animate-css）是源码拷贝模式的必然成本，保留（tasks 2.5 原口径的"运行时仅 next/react/react-dom"按实施修正放宽）
- 下一步：4.2 git（frontend 子仓提交推送 → 主仓指针 bump + 文档提交，逐项请示）；归档时机由人决定（同 add-spring-ai 待归档队列）
- 未提交内容：frontend 子仓（样式栈全部文件）；主仓（change 四件套、TECH_SELECTION F5、ADR-0006、project.md/AGENTS.md/commands.md、本检查点）

---

# checkpoint — frontend-styling-stack — 2026-12-13 12:20（子仓推送与归档）

- 触发：人指示"提交并推送前端的子仓库，完成后进行归档；确认推送成功后再执行归档"
- 子仓已推送：frontend `1c6d884`（feat: add Tailwind CSS v4 + shadcn/ui (Radix base) styling stack，14 files +7443/−1606）→ origin/feature/frontend-styling-stack；`git ls-remote` 确认远端=本地 HEAD、`git status` 干净后才动归档
- 归档已执行（主仓文件操作，未提交）：delta 4 条 ADDED 全量合入 `openspec/specs/styling/spec.md`（稳态格式：去 (delta)、补 Purpose、ADDED→Requirements）；specs/README 清单追加 styling；change 目录移入 `openspec/changes/archive/2026-12-13-frontend-styling-stack/`；ADR-0006 关联路径同步归档路径；proposal 状态行转 archived；tasks 4.2 拆分（4.2a 子仓完成勾选、4.2b 主仓提交待指示、4.3 归档勾选）
- 剩余（主仓，全部未提交）：4.2b 指针 bump（frontend gitlink → 1c6d884）+ 文档提交推送——AGENTS.md/TECH_SELECTION(F5)/harness/commands.md/openspec/project.md/specs(README+styling)/ADR-0006/changes archive 移动/本检查点
- 在途变更现在只剩 add-spring-ai（applied 待归档，时机由人决定）；homepage 6 单元可基于 styling 规格开工，新组件记得留在 radix-nova 语境（`-b radix` 语义）勿加 `-b base`
- 未提交内容：主仓上述清单；子仓无

---

# checkpoint — frontend-styling-stack — 2026-12-13 12:35（主仓落库与收尾）

- 触发：人指示"按照已批准的全部内容执行"——批准范围剩余项即 4.2b 主仓提交推送 + 归档善后同步（先例 `74c64c6` post-archive sync）
- 善后同步（随本提落库）：`context/architecture.md` 组件清单新增 styling 行（指向 `openspec/specs/styling/spec.md`）、数据流段补"前端样式管线"条目、外部依赖行加 tailwindcss 4.3 + shadcn/ui（Radix base）；`tasks/backlog.md` 的 `frontend-typescript-strict` 条目改写为"strict+allowJs tsconfig 底座已落地，剩余为存量 .js/.jsx 迁 .ts/.tsx"。根 README 核查后无需改（无逐 change 完成表；先例 `0b3d878` 仅示例措辞，已就位）
- 落库方式：回 main 分支单提（线性历史直上 main 先例；`feature/frontend-styling-stack` 与 main 同 HEAD ed60c80、零独有提交，checkout 无损）；提交含 frontend 指针 2ac505f→1c6d884 + 文档共 12 项；提交前 `make verify` 复跑 exit 0（后端 64 + 前端 13）；推送 origin/main 并以 ls-remote 确认远端=本地 HEAD
- 遗留（待人逐项指示，不在本次批准范围）：add-spring-ai 归档；删除 `feat/add-task-management` 分支（本地+远端）；B2 Java 25 欠账（后端 release=21）；主仓 `feature/frontend-styling-stack` 本地分支处置
- 未提交内容：无（主仓与子仓工作树均干净）
