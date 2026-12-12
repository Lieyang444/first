# Tasks — add-health-check

实施纪律：每项按 TDD（先写失败测试→观察 RED→最小实现→GREEN）；勾选前该项对应检查必须真实跑绿。见 `superpowers/skills/test-driven-development/SKILL.md`。

## 1. 测试先行（RED）

- [ ] 1.1 新建 `tests/unit/test_healthcheck.sh`：构造临时目录 fixture，断言"结构完整时退出码 0、缺目录时输出 MISSING 行且退出码 1"；运行确认失败（脚本还不存在）
- [ ] 1.2 补断言：changes/ 下存在缺 tasks.md 的变更目录时输出 FAIL 行

## 2. 实现（GREEN）

- [ ] 2.1 新建 `scripts/healthcheck.sh`：结构检查段（调用 `scripts/doctor.sh`）
- [ ] 2.2 增加命令面检查段（`make -n` 核对 Makefile target，缺失记 WARN）
- [ ] 2.3 增加变更完整性检查段（proposal/tasks 存在且非空、delta 含 Requirement）
- [ ] 2.4 `chmod +x`，运行 1.1/1.2 测试至全绿

## 3. 接线与登记

- [ ] 3.1 根 `Makefile` 增加 `healthcheck` target 调用该脚本
- [ ] 3.2 `harness/commands.md` 登记表新增一行（用途/时机/预期输出）
- [ ] 3.3 `AGENTS.md` 加载顺序第 5 步之后无需改动（确认即可）

## 4. 验证与收尾

- [ ] 4.1 `make healthcheck` 在仓库当前状态跑通（允许 WARN，不允许 FAIL）
- [ ] 4.2 执行 verification-before-completion：对照 delta spec 三个 Scenario 贴证据
- [ ] 4.3 `make verify` 全绿；提交 PR/合并后归档本变更
