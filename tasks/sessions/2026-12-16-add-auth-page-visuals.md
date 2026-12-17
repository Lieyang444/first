# checkpoint — add-auth-page-visuals — 2026-12-16 07:45（apply 轮：视觉先行完成并验证）

- 位置：`openspec/changes/add-auth-page-visuals/tasks.md` 全 7 条已勾、0 未勾；四件套齐备，`npx openspec validate --strict` valid。
- 状态：英文 `/login`、`/register` 两页 + 原创背景图 `auth-journey.webp` 已实现，`tsc` 干净、`make verify` exit 0（后端 594、前端 27 files / 271 tests，基线 26/262 +9 为本测试文件），真机截图两页视觉确认通过。
- 下一步：git 提交未获本变更的明示授权（用户对总指令的「批准」针对「直接新建页面与背景图」的工作方式，未逐项授权提交）；归档须等 `add-frontend-auth-pages` 接手同路径页面后再排。
- 未提交内容：`frontend/` 子模块内本变更 5 个新文件（`src/app/login/page.tsx`、`src/app/register/page.tsx`、`src/components/auth/auth-shell.tsx`、`src/content/auth-page-copy.ts`、`src/assets/auth-journey.webp`）+ 1 个测试（`src/__tests__/auth-page-visuals.test.tsx`）；父仓 `openspec/changes/add-auth-page-visuals/` 整个目录。**注意**：frontend 工作区另有 20 项他人未提交改动（notices 系列），backlog/architecture/specs README 也有他人 hunk，提交时必须逐 hunk 分离，不得混入。
- 已试败途（灵魂）：① ImageGen 编辑去水印失败（水印仍在）→ 改 sharp 用左邻浅色区域 + 径向渐变羽化覆盖，`ViewImage` 复核无痕；② `sharp.flipyr()` 不存在、手工拼 alpha buffer 报 unsupported format → 改用 SVG 径向渐变 `dest-in` 遮罩；③ 首版 scrim 复用 `bg-hero-scrim` 88% 罩 → 截图全白，改 `bg-veil` + 左侧局部遮罩后意象可见；④ 截图工具首试超时（dev server 被 `&` 回收）→ 用后台任务重启再截图。

## 1. 决策与边界

以「视觉先行」独立变更承载，不碰 `add-frontend-auth-pages` 的 P-1/P-2 门禁文件；两页是静态 RSC 骨架，表单无网络副作用。与功能单元是接手关系：它在同路径挂事件与 API 层，复用本单元的壳/文案/图像。见 proposal 与 design。

## 2. 视觉与文案

背景图提示词（英文）写入 `design.md` §3；生成后 2016×1152 → sharp 去水印 → WebP 156K。文案单源 `auth-page-copy.ts` 用 zod + 构建期零 CJK 断言，与 hero/nav 同纪律。登录页标题 "Welcome back, traveller"、注册页 "Start your China journey"，两页 eyebrow 分别 "Your trip is almost ready" / "Every great trip starts here"，底部承诺 "Ask before you fly. Ask once you land."（来自首页既有文案，不在组件内联副本）。

## 3. 验证与证据

红灯 import 解析失败 → 实现后 9/9 绿；zod 把 17 字符的 "Create an account" 挡住 → 按不放宽判据缩为 "Create account"；`tsc` exit 0；`npm run build` 两页 `○ (Static)`；`make verify` exit 0；真机截图（1440×629 与 1024×447）确认右侧启程意象、左侧留白与表单卡同时可见。

## 4. References

- [change tasks（全证据）](../../openspec/changes/add-auth-page-visuals/tasks.md)
- [delta spec](../../openspec/changes/add-auth-page-visuals/specs/auth-page-visuals/spec.md)
- [design](../../openspec/changes/add-auth-page-visuals/design.md)
