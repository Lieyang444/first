# Tasks — migrate-frontend-to-nextjs

补记说明：实施先于文档（2026-12-12 用户指令后直接执行），本清单按实际执行顺序补记，勾选项均有文末证据支撑。

## 1. 工程换血

- [x] 1.1 重写 `frontend/package.json`（next ^16.5.1 / react+react-dom ^19.3.1 / vitest ^5.1.2 + @vitejs/plugin-react ^6.3.1 + jsdom ^31.2.0；scripts 换 `next dev/build/start`）
- [x] 1.2 删除 Vue/Vite 遗留：`index.html`、`vite.config.js`、`src/main.js`、`src/App.vue`、旧 `dist/`、旧 `package-lock.json`
- [x] 1.3 新增 `next.config.mjs`（不配 rewrites，注释说明避免与 Route Handler 同路径遮蔽）、`vitest.config.mjs`（官方配方：plugin-react + jsdom + `@` 别名）、`jsconfig.json`（`@/*`）
- [x] 1.4 `rm -rf node_modules && npm install` 全新安装（83 包，无 peer 冲突），lockfile 重新生成

## 2. 实现

- [x] 2.1 `src/app/layout.jsx`（`lang="zh-CN"`、metadata）+ `src/app/page.jsx`（`'use client'`，App.vue 三态机等价重写 + 卸载取消保护）
- [x] 2.2 `src/app/api/hello/route.js` 薄 BFF：透传上游状态/体/content-type；上游不可达 → 502 `{"error":"backend unavailable"}`；`BACKEND_URL` 可覆盖
- [x] 2.3 `src/api.js` 零改动平移至 `src/lib/api.js`；`__tests__/api.test.js` 仅改 import 路径
- [x] 2.4 新增 BFF handler 单测 `__tests__/hello-route.test.js`（200 透传 / 非 2xx 透传 / 不可达 502）
- [x] 2.5 文档面同步：`AGENTS.md`、`openspec/project.md`、`harness/commands.md`、`harness/environment.md`（Node ≥20.9）、根 `Makefile`（dev-frontend :3000、产物 `.next/`）

## 3. 验证

- [x] 3.1 `npm test`：vitest 6/6 绿（3 条既有 + 3 条新增）
- [x] 3.2 `next build`：Turbopack 编译成功，路由表 `/`（静态）+ `/api/hello`（动态 ƒ）
- [x] 3.3 生产服务器实测：后端在 → 200 透传 mock 消息；后端停 → 502 `{"error":"backend unavailable"}`；页面 HTML 含 `<html lang="zh-CN">`、`/_next/` 指纹与三态初始文案
- [x] 3.4 根 `make test` 双端全绿（后端 62 通过 + 前端 6 通过）；`make verify` exit=0
- [x] 3.5 归档（2026-12-12 执行，经用户批准）：两条 MODIFIED 已分别全量合入 `openspec/specs/toolchain/spec.md` 与 `openspec/specs/demo-api/spec.md`，本目录移入 `archive/2026-12-12-migrate-frontend-to-nextjs/`；ADR-0004 维持 accepted（无后续变更推翻）

## 证据（2026-12-12）

- vitest：`Test Files 2 passed (2) / Tests 6 passed (6)`
- build：`✓ Compiled successfully`（Turbopack, Next.js 16.5.1）
- curl（next start :3000）：`200 {"message":"Hello from Spring Boot 4.2 backend (mock :8080)"}`；杀 mock 后 `HTTP/1.1 502 Bad Gateway` + `{"error":"backend unavailable"}`
- 根 make test：后端 `Tests run: 62, Failures: 0` BUILD SUCCESS + 前端 `Tests 6 passed`
- 残留检查：前端源码与配置零 Vue/Vite 痕迹（仅 `@vitejs/plugin-react` 包名与迁移注释含字样）
