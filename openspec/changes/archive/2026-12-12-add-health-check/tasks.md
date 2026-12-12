# Tasks — add-health-check

实施纪律：每项按 TDD（先写失败测试→观察 RED→最小实现→GREEN）；勾选前该项对应检查必须真实跑绿。见 `superpowers/skills/test-driven-development/SKILL.md`。

## 1. 测试先行（RED）

- [x] 1.1 新建 `tests/unit/test_healthcheck.sh`：构造临时目录 fixture，断言"结构完整时退出码 0、缺目录时输出 MISSING 行且退出码 1"；运行确认失败（脚本还不存在）
- [x] 1.2 补断言：changes/ 下存在缺 tasks.md 的变更目录时输出 FAIL 行

## 2. 实现（GREEN）

- [x] 2.1 新建 `scripts/healthcheck.sh`：结构检查段（调用 `scripts/doctor.sh`）
- [x] 2.2 增加命令面检查段（`make -n` 核对 Makefile target，缺失记 WARN）
- [x] 2.3 增加变更完整性检查段（proposal/tasks 存在且非空、delta 含 Requirement）
- [x] 2.4 `chmod +x`，运行 1.1/1.2 测试至全绿

## 3. 接线与登记

- [x] 3.1 根 `Makefile` 增加 `healthcheck` target 调用该脚本
- [x] 3.2 `harness/commands.md` 登记表新增一行（用途/时机/预期输出）
- [x] 3.3 `AGENTS.md` 加载顺序第 5 步之后无需改动（确认即可）

## 4. 验证与收尾

- [x] 4.1 `make healthcheck` 在仓库当前状态跑通（允许 WARN，不允许 FAIL）
- [x] 4.2 执行 verification-before-completion：对照 delta spec 三个 Scenario 贴证据（见文末）
- [x] 4.3 `make verify` 全绿；提交 PR/合并后归档本变更 —— verify 已绿（2026-12-12，exit=0，证据见文末）；已快进合入 `main` 并于 2026-12-12 归档（经用户批准），delta 合入 `openspec/specs/health-check/spec.md`

## 验证证据（apply @ 2026-12-12，TDD：RED 0/4 → GREEN 4/4）

RED 观察：`bash tests/unit/test_healthcheck.sh` → `0 passed, 4 failed`（healthcheck.sh 尚不存在）。

| delta Scenario | 证据 |
| --- | --- |
| 项目健康时通过 | 测试 T1 PASS；真实仓库 `make healthcheck` → 16 OK 结构 + 8 OK target + 2 OK 变更，`0 WARN, 0 FAIL`，exit=0 |
| 结构缺失时报错定位 | 测试 T2 PASS（fixture 删 AGENTS.md → 输出 `MISSING ... AGENTS.md`，exit=1） |
| 在途变更四件套不完整时报警 | 测试 T3 PASS（fixture `changes/broken` 缺 tasks.md → 输出 `FAIL ... broken`，exit=1） |
| 占位 target 产生 WARN 不失败 | 测试 T4 PASS（fixture Makefile 删 dev-frontend → 输出 `WARN ... dev-frontend`，exit=0） |

`make verify`：exit=0（lint 直通 + javac 编译 + 后端 `Tests run: 62, Failures: 0` BUILD SUCCESS + 前端 vitest `Tests 6 passed`）。

实现附注：为支持测试 fixture，`scripts/doctor.sh` 增加 `DOCTOR_ROOT` 环境变量覆盖（缺省行为不变）；healthcheck 用 `HEALTHCHECK_ROOT` 同理由。
