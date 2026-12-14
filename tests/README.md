# tests/ — 仓库级测试与全仓测试布局

测试分三处，按"跟谁的工具链跑"划分，不按目录对称性划分：

| 位置 | 跑什么 | 为什么在这里 |
| --- | --- | --- |
| `backend/src/test/java/` | JUnit 5，随 `mvn test` | 跟后端构建走，不跨语言 |
| `frontend/src/**`（`*.test.tsx` 等）与 `frontend/**/*.test.mjs` | Vitest（含真产物 HTML 的 styling/contrast 检查） | 跟前端构建走，需要 `next build` 产物 |
| `frontend/tests/e2e/` | Playwright 浏览器 E2E（`make e2e`） | 依赖、配置与用例必须在同一个 npm 项目里：Playwright 用自身 require 解析用例中的 `import '@playwright/test'`，用例放到 `frontend/node_modules` 之外会 `Cannot find module` 而一条也跑不起来（实测） |
| `tests/`（本目录） | 仓库级 bash 脚本单测（启停、healthcheck 探针） | 两端都不归属，且不需要任何 npm/Maven 运行时 |

```text
tests/
└── unit/         # 快速回路（L2，目标 < 30s）：无真实服务、无网络、无 sleep
    └── test_<name>.sh          # 例：test_devrun.sh 覆盖 scripts/dev-*.sh 与 scripts/e2e.sh
```

约定（细则见 `context/conventions.md` 与 TDD 技能）：

- 测试与被测代码同一个 change 提交，且测试先行。
- 测试名引用 spec 的 Scenario 名（形如 `Scenario: <场景名> —— <判据>`），形成"规格 ↔ 测试"双向可追溯。
- 确定性强制：无 sleep、无真实网络时钟、无共享可变状态；不稳定测试按 bug 处理。
- 集成/E2E 自备 fixture 与清理，可单独运行单个文件；E2E 每条 `test()` 自行导航，不依赖执行顺序。
- 需要真服务的用例必须写明运行前置命令与它依赖的模式（dev 还是 `next build` 产物）；
  判据只在某种模式下成立时，用显式 skip 表明前提，不在另一种模式上假装通过。

运行：

```bash
make test-unit                                   # 后端 mvn test + 前端 vitest
bash tests/unit/test_devrun.sh                   # 启停脚本与 e2e 入口的单测（无服务、无网络）
make build && make dev-up ARGS="--build"         # E2E 前置：要有在跑的前端；--build 才能跑满生产判据
make e2e                                         # Playwright；基址与模式自动取自 .run/state.env
make dev-down                                    # 用完交还端口
```
