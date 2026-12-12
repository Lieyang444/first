---
name: test-driven-development
description: Use during implementation of any behavior change - enforces strict RED-GREEN-REFACTOR; write a failing test first, watch it fail, write minimal code to pass. Delete any code written before its test.
---

# Test-Driven Development（RED-GREEN-REFACTOR，无例外）

**铁律：没有先失败的测试，就没有产品代码。** 先写了实现？删掉，重来。不留"参考稿"。

## 循环

1. **RED**：为下一个可观察行为写一个测试（来自 tasks.md 当前项 / spec 的某个 Scenario）。运行它，**亲眼看它失败**，且失败原因正是"行为缺失"而非笔误。
2. **GREEN**：写**让测试通过的最小代码**。不多写一行：不顺手加参数、不留 TODO 优化点、不做没要求的防御分支。再运行，亲眼看它通过。
3. **REFACTOR**：绿灯下清理命名/重复/结构，重构期间不新增行为，测试保持绿。
4. 回到 1。

## 细则

- **测试测行为不测实现**：断言外部可观察结果（返回值、输出、状态），不断言私有函数调用次数。spec 的 Scenario 就是测试名字来源。
- **一个测试一个行为**："当 X 则 Y"；测试名讲清因果。需要两个断言才说完 = 拆成两个测试。
- **红灯排查用 systematic-debugging**，不许瞎改测试凑绿；改测试使其适配实现前，必须确认测试本身写错了（看 diff 自证）。
- **确定性**：禁 `sleep` 轮询（用条件等待/假时钟）、禁网络与真实外部服务（用替身）、禁顺序依赖。
- **覆盖率是副产品**：每个 Scenario 有测试 + 每个分支决策有动机，比追数字重要。

## 何时可以例外

仅两类：一次性探索原型（明确不入库）、纯文档/骨架文件改动。例外也要向人声明，不能默认豁免。
