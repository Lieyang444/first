# set-up-toolchain

状态：archived（2026-12-12 apply 并归档，主仓 `da5a7c1`；toolchain + demo-api 两条 delta 已合入 `openspec/specs/`）。原提案记录：2026-12-12 已与用户确认三项选型——前端 Vue 3 + Vite、前后端双独立项目并列、在本项目内落地（前端选型后被 `2026-12-12-migrate-frontend-to-nextjs` 取代）。

## Why

骨架期 `Makefile` 各 target 均为占位（TODO），`harness/environment.md` 处于"技术栈未定"状态：没有可运行的代码，TDD 循环与 L0–L5 反馈回路都没有载体。用户已定方向：后端 Java Spring Boot、构建管理用 Maven、前端 Vue 3 + Vite、前后端为并列的两个独立项目（不引入父子 POM 聚合），由骨架的 Makefile 命令面统一收敛入口。

## What Changes

- 新增 `backend/`：独立 Maven 项目，Spring Boot 4.2.0（parent 为 `spring-boot-starter-parent`，编译目标 Java 21），提供一个示例 REST API `GET /api/hello`，TDD 起步
- 新增 `frontend/`：独立 npm 项目，Vue 3.5 + Vite 8，dev server 代理 `/api` 到后端 8080，示例页面消费 hello API
- 接线命令面：`Makefile` 的 setup/lint/typecheck/test/build 等 target 指向两端真实命令；`harness/commands.md`、`harness/environment.md`、`openspec/project.md` 同步登记
- 新增 capability：`toolchain`（可复现构建与运行命令面）、`demo-api`（示例 API 及其前端消费）

## Impact

- specs：ADDED `toolchain`、`demo-api`
- 代码区：新增 `backend/`、`frontend/`；`src/`、`tests/` 占位 README 作废移除
- 文档：Makefile、harness/{commands,environment}.md、openspec/project.md、tasks/backlog.md；归档时更新 context/architecture.md
- 风险：本沙箱到 Maven Central / npm registry 的连通性未验证。不通则 pom/代码照常产出，构建类验证项标记未完成并给出用户本地执行命令
- 回滚：删除 `backend/`、`frontend/` 两目录并还原上述文档（git revert 单提交）

## Out of Scope

数据库/ORM、鉴权、CI/CD、前端产物打包进后端 jar 或容器化部署、代码风格插件（Spotless/Checkstyle/ESLint/Prettier，后续独立 change）、任何业务功能。
