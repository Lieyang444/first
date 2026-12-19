# 命令注册表

AI 助手只运行下表中的命令。需要新能力时：先在本表登记语义，再实现到 `Makefile`/`scripts/`。命令的实际定义以根目录 `Makefile` 为准，本表解释"何时用、预期什么"。

技术栈（migrate-frontend-to-nextjs、add-spring-ai、frontend-styling-stack 后）：后端 `backend/`（Maven + Spring Boot 4.2 + Spring AI 2.1，模型装配缺省关闭）、前端 `frontend/`（Next.js 16 App Router + Tailwind CSS 4.3 + shadcn/ui（Radix base），`/api/*` 由 Route Handlers 薄 BFF 转发 8080）。

| 命令 | 用途 | 何时运行 | 预期输出 |
| --- | --- | --- | --- |
| `make help` | 列出全部命令 | 忘了有什么时 | target 列表 |
| `make setup` | 双端依赖安装（后端 compile 解析依赖 + 前端 npm install） | 会话开始依赖缺失时；幂等 | 成功退出码 0，无交互 |
| `make doctor` | 环境体检（git/java/mvn/node 版本 + 结构） | 报错疑似环境问题时；接手他人工作时 | 逐项版本与 OK/MISSING |
| `make healthcheck` | 一键健康探针：结构完整性 + Makefile 关键 target + 在途变更四件套 | `make setup` 之后、开工之前的固定闸门 | 逐项 OK/WARN/FAIL + 汇总行；FAIL=0 则退出码 0，否则 1 |
| `make lint` | 静态检查 | 每次编辑后的快速回路 | 当前直通（backlog 规划接入 Spotless/ESLint） |
| `make format` | 自动格式化 | lint 报格式问题 | 当前直通（同上） |
| `make typecheck` | javac 编译后端 | 改动 Java 类型边界后 | 编译无错误退出码 0 |
| `make test` | 双端测试：`mvn test` + `vitest run` | RED-GREEN 循环高频；每完成一个 task | 全绿；失败含定位信息 |
| `make test-integration` | 集成层说明（后端 HTTP 端到端已含于 mvn test） | 需要确认分层语义时 | 说明输出，退出码 0 |
| `make build` | 产物构建：后端 boot jar + 前端 .next/（next build） | 提交前、发布演练 | jar 与 .next/ 产出，退出码 0 |
| `make dev-backend` | 前台运行 Spring Boot（:8080） | 联调；后台执行时用 `&` 或 tmux | Started Application 日志 |
| `make dev-frontend` | 前台运行 Next.js dev server（:3000，/api 经薄 BFF 转发 8080） | 联调 | ready + Local: URL |
| `make dev-up` | 一键后台启动前后端（幂等；自动注入 `APP_ORIGIN`/`BACKEND_URL`；后端缺 jar 时回退离线 classpath 直跑） | 需要常驻两端做端到端证据时；重复执行=健康检查，不会重复拉起 | `[dev-up] OK` 逐行 + 两个 URL 与日志路径；端口被陌生进程占用则 FAIL 退 1（绝不代杀） |
| `make dev-down` | 一键关闭 `make dev-up` 拉起的前后端（幂等；TERM 优雅退出，超时才 KILL，随后复核端口已释放；端口默认取 `.run/state.env` 里 `dev-up` 实绑的端口，故换过端口也无需重复传参） | 联调结束、交还端口时；可重复执行 | `[dev-down] OK` 已释放/已清理，或"未在运行"；退 0。端口仍被占用退 1（此时 `state.env` 保留，真实端口不丢），需 `ARGS=--force` 才处理非本脚本记录的进程 |
| `make e2e` | 跑前端 Playwright E2E（`frontend/tests/e2e/`；基址与"生产/开发"模式自动取自 `.run/state.env`，故换端口后无需重复传参；不负责起停服务） | 改了首页 Hero/顶栏等运行态行为、或归档变更前需要运行态证据时。生产判据需先 `make build && make dev-up ARGS=--build` | `Running N tests` + 全 passed；跳过项会写明原因。服务没起来/缺 `@playwright/test`/缺 chromium 均 FAIL 退 1 并给出安装或启动命令，不会静默跳过 |
| `make contract-check` | 只跑契约守卫子集（`OpenApi*Test` + `*Contract*Test` + `*CrossCheckTest`）的快速入口，不起全量套件；`*CrossCheckTest` 承载契约↔design↔实现的纸面三方对账，落在两个既有命名模式之外，故须显式列出，否则该守卫只在单跑时生效 | 改了 `contracts/**`、任一 `design.md` 的 §2.1/§2.4 表格或契约守卫源码后；提交契约前的最快回路 | `Tests run: N, Failures: 0, Errors: 0` / `BUILD SUCCESS`；失败信息带文件名 + 具体缺陷（行列、期望/实测 sha、`METHOD /path`） |
| `make contract-doc` | **唯一**重新生成 `contracts/index.md` 的写盘路径（内部置 `contract.write=true` 与 `CONTRACT_WRITE=true`）；除此之外任何测试运行都不写文件 | 新增/修改任一契约条目之后必须跑一次，否则 `OpenApiIndexTest` 判红 | 打印写入字节数与差异行，退出码 0；生成的总览含端点×方法×契约×operationId×稳态规格出处×锁值前 8 位 |
| `make verify` | lint+typecheck+test 全量 | 宣称完成前、归档前、合并前 | 全绿，输出作为验收证据 |
| `make changes` | 列出在途 openspec 变更 | 会话引导阶段 | change id 列表 |
| `openspec validate <id>`（可选 CLI） | 校验变更文档结构 | propose 之后、apply 之前 | 结构合法 |
| `openspec archive <id>`（可选 CLI） | 归档已完成变更 | verify 通过后 | delta 合入 specs/，目录入 archive/ |

## 约定

- 任何 target 都必须在**非交互**模式下可运行（AI 无法回答提问）。
- 失败输出必须可行动：指明失败位置与建议动作。
- 新增命令的判定标准：会被流程用到（写进了某个技能、spec 或文档），而不是"顺手有用"。
- `dev-backend`/`dev-frontend` 是前台常驻进程：自动化流程用 `make dev-up`（它已负责后台化、轮询就绪、记录 pid），
  不要自己 `&` 起前台 target；`dev-up` 起的两端一律用 `make dev-down` 收，别用 `kill -9` 绕过归属校验。
- 启停类脚本的运行态在 `<repo>/.run/`（pid / 日志 / `state.env`，已 gitignore）。日志是排查现场，`dev-down` 不清。
- `make e2e` 只跑用例、不起服务：它刻意不自建一份 next（同时存在两份会让端口归属混乱、`dev-down` 认不到自己该停谁）。
  产物报告在 `.run/playwright-report/`、trace/截图在 `.run/playwright-artifacts/`，随 `.run/` 一起被忽略。
