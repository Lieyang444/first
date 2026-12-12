# toolchain

## Purpose
为开发者（含 AI 助手）提供可复现、非交互的前后端构建命令面，使任何新克隆环境都能用统一命令完成安装、检查、测试、构建与本地联调。

## Requirements
### Requirement: 可复现的前后端构建命令面
系统 SHALL 通过根目录 Makefile 提供覆盖前后端两端的非交互命令（setup/lint/typecheck/test/build/run），使新克隆环境经 `make setup && make build && make test` 达到可运行状态。

#### Scenario: 后端从零到绿灯
- **WHEN** 在装有 JDK 21+ 与 Maven ≥ 3.9 的环境运行 `mvn -f backend/pom.xml test`
- **THEN** Spring Boot 4 应用的全部测试通过，退出码 0

#### Scenario: 前端从零到绿灯
- **WHEN** 在装有 Node ≥ 20.9 的环境依次运行 `npm install`、`npm test`、`npm run build`（于 frontend/）
- **THEN** 测试通过且产出 `.next/` 构建物（Next.js 16 / Turbopack），退出码均为 0

#### Scenario: 一键并行开发
- **WHEN** 运行 `make dev-backend` 与 `make dev-frontend`
- **THEN** 后端监听 8080、前端 Next.js dev server 监听 3000，且前端页面经 `/api`（Route Handler 薄 BFF 服务端转发）可调用到后端接口

### Requirement: 双端版本由各自清单锁定
后端依赖版本 SHALL 由 `backend/pom.xml`（parent 版本 + Boot BOM）管理，前端依赖版本 SHALL 由 `frontend/package.json` + lockfile 管理；两端互不引用，升级各自独立成 change。

#### Scenario: 前端升级不触碰后端
- **WHEN** 仅修改 `frontend/package.json` 中依赖版本并重新 `npm install`
- **THEN** 后端构建与测试不受影响，`mvn -f backend/pom.xml test` 仍为绿灯
