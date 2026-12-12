---
name: systematic-debugging
description: Use when encountering any bug, test failure, or unexpected behavior - enforces root-cause investigation over guess-and-fix patching. Four phases: reproduce, isolate, fix the cause not the symptom, guard with a test.
---

# Systematic Debugging（找根因，不贴创可贴）

**铁律：不理解成因之前不做任何修复性修改。** "改一下试试看"不是调试，是抽奖。

## 四阶段

1. **复现**：先让问题 100% 可复现——一条命令、一个失败测试、一组固定输入。偶发问题先解决"可复现性"：固定随机种子、条件等待、最小化输入。不能复现就不能开始。
2. **隔离**：二分定位——回退到最近正常版本对比；砍掉输入直到最小复现样例；在调用链上插桩，**打印实际值**而不是推理"应该是什么值"。用 `git bisect` 缩小提交范围。目标：指出一行代码/一个条件，并解释从输入到异常的路径。
3. **修复原因**：在故障源头修，不在症状处吞。三个自检问题——"同样的输入再来一次，还会发生吗？""这条路径上还有谁能触发同样状态？""修复是否让某个假设变成显式（而不是靠运气成立）？"答不好就还没修到根因。
4. **测试守护**：先为这个 bug 写**失败测试**（TDD 的 RED 天然满足），再上修复，确认 GREEN。测试留在仓库里——每个 bug 的学费至少换这一个东西。

## 停止条件

- 连续 3 次修复失败 → 触发 `harness/guardrails.md` 停止条件：写检查点到 `tasks/sessions/`，带证据找人。
- 发现根因是设计缺陷 → 停止修补，回到 openspec 开 change 改规格，不在执行阶段偷偷改架构。

## 红线

- 为让套件变绿而 skip/删除测试 = 护栏违规。
- 一次改多处再全量跑 = 无法归因，禁止。一次一个假设，一次一个验证。
