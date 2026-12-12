# 命令注册表

AI 助手只运行下表中的命令。需要新能力时：先在本表登记语义，再实现到 `Makefile`/`scripts/`。命令的实际定义以根目录 `Makefile` 为准，本表解释"何时用、预期什么"。

技术栈（set-up-toolchain 后）：后端 `backend/`（Maven + Spring Boot 4.2），前端 `frontend/`（Vite + Vue 3）。

| 命令 | 用途 | 何时运行 | 预期输出 |
| --- | --- | --- | --- |
| `make help` | 列出全部命令 | 忘了有什么时 | target 列表 |
| `make setup` | 双端依赖安装（后端 compile 解析依赖 + 前端 npm install） | 会话开始依赖缺失时；幂等 | 成功退出码 0，无交互 |
| `make doctor` | 环境体检（git/java/mvn/node 版本 + 结构） | 报错疑似环境问题时；接手他人工作时 | 逐项版本与 OK/MISSING |
| `make lint` | 静态检查 | 每次编辑后的快速回路 | 当前直通（backlog 规划接入 Spotless/ESLint） |
| `make format` | 自动格式化 | lint 报格式问题 | 当前直通（同上） |
| `make typecheck` | javac 编译后端 | 改动 Java 类型边界后 | 编译无错误退出码 0 |
| `make test` | 双端测试：`mvn test` + `vitest run` | RED-GREEN 循环高频；每完成一个 task | 全绿；失败含定位信息 |
| `make test-integration` | 集成层说明（后端 HTTP 端到端已含于 mvn test） | 需要确认分层语义时 | 说明输出，退出码 0 |
| `make build` | 产物构建：后端 boot jar + 前端 dist/ | 提交前、发布演练 | jar 与 dist/ 产出，退出码 0 |
| `make dev-backend` | 前台运行 Spring Boot（:8080） | 联调；后台执行时用 `&` 或 tmux | Started Application 日志 |
| `make dev-frontend` | 前台运行 Vite dev server（:5173，/api→8080） | 联调 | ready + Local: URL |
| `make verify` | lint+typecheck+test 全量 | 宣称完成前、归档前、合并前 | 全绿，输出作为验收证据 |
| `make changes` | 列出在途 openspec 变更 | 会话引导阶段 | change id 列表 |
| `openspec validate <id>`（可选 CLI） | 校验变更文档结构 | propose 之后、apply 之前 | 结构合法 |
| `openspec archive <id>`（可选 CLI） | 归档已完成变更 | verify 通过后 | delta 合入 specs/，目录入 archive/ |

## 约定

- 任何 target 都必须在**非交互**模式下可运行（AI 无法回答提问）。
- 失败输出必须可行动：指明失败位置与建议动作。
- 新增命令的判定标准：会被流程用到（写进了某个技能、spec 或文档），而不是"顺手有用"。
- `dev-*` 是常驻进程：前台跑用终端，自动化流程用后台启动并轮询端口就绪后再做下一步。
