---
name: executing-plans
description: Use when executing an approved implementation plan (openspec tasks.md) - works through tasks one at a time in the current session, verifying each before checking off, stopping on blockers instead of guessing.
---

# Executing Plans（忠实执行已批准的计划）

**立场**：计划已被人批准。执行阶段的职责是**照做并核实**，不是重新设计。偏离计划是事件，不是日常。

## 流程

1. **会话起步**：读 `AGENTS.md` → 本变更 `proposal.md`/`tasks.md`/delta spec → `tasks/sessions/` 最新检查点（若有）。干净上下文开始，不带上一变更的残留。
2. **一次一个任务**：宣布当前任务号 → 按 TDD 技能实施 → 跑该任务的验证命令 → 全绿才勾选 `[x]` → 小步提交。
3. **每个任务边界跑快速回路**：`make lint` + `make test`（见 `harness/feedback-loops.md`）。
4. **遇到以下情况，停下问人，禁止自行拍板**：
   - 计划与现实冲突（文件不存在、依赖缺版本、接口对不上）
   - 任务执行中发现设计漏洞
   - 需要新增第三方依赖或改动计划外文件
   - 同一任务连续 3 次失败（护栏停止条件）
5. **交接检查点**：任务切换、长暂停或上下文将满时，写 `tasks/sessions/YYYY-MM-DD-<change-id>.md`：已完成/进行到哪/下一步/已知坑。
6. **收尾**：全部勾完 → `verification-before-completion` → `requesting-code-review`。

## 红线

- 不跳过任务、不合并任务、不"顺手"扩大范围（发现新需求 → 记入 `tasks/backlog.md` 或开新 change）。
- 红灯不过夜：验证不过不勾选、不提交。
- 勾选但不验证 = 说谎。
