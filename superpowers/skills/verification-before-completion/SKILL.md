---
name: verification-before-completion
description: Use before claiming any task is done, fixed, or working - requires re-verification with fresh evidence (command output, scenario-by-scenario checks) instead of asserting from memory or intent. "It should work" is not a claim you may make.
---

# Verification Before Completion（先证据，后结论）

**铁律：任何"完成/已修复/可以通过"的宣称，必须刚刚产生于一次真实验证，而不是你的记忆或推断。**

## 收尾核对清单

1. **重跑完整回路**：`make verify`（lint+typecheck+test），从**当前工作区状态**，粘贴关键输出。
2. **逐 Scenario 对账**：打开本变更 delta spec，每个 `#### Scenario:` 对应一条证据——测试名、命令输出行、或人工验证的确切现象。做成表格逐行勾选，缺证据的项回去补，不允许"应该覆盖了"。
3. **边界自测**：对新增行为手动试一次空输入/错误路径（或确认已有测试覆盖），只看 happy path 不算验完。
4. **看 diff 全貌**：`git diff` 通读——有没有计划外文件、调试残留、被注释掉的代码、无用的 `console.log`？
5. **tasks.md 全勾且诚实**：每个勾选项能立刻演示其验证方式。
6. **环境一致**：宣称"跑通了"前先 `make setup`（或确认幂等无操作），排除"靠我机器上残留状态"的假绿。

## 常见自欺与对策

- 改了代码没重跑测试就说过了 → 规矩：宣称前 5 分钟内必须有绿灯输出。
- 测试通过但测的是错的东西 → 故意把实现改坏一处，确认对应测试真的变红；改坏不红 = 测试无效。
- "只是小改动不会影响别处" → 小改动走全量 `make verify`，成本已经由 harness 压到几分钟内。
- 上次跑过是绿的 → 上次不算数。

通过本清单后，进入 `requesting-code-review`；评审通过后按 `openspec/README.md` 归档。
