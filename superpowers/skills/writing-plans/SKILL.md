---
name: writing-plans
description: Use after a design is approved, to break the work into a detailed implementation plan of bite-sized tasks with exact file paths and verification steps, written to openspec/changes/<id>/tasks.md. Assumes an implementer with no project context and an aversion to testing.
---

# Writing Plans（把设计拆成无误的执行脚本）

**读者设定**：热情、没品味、没项目上下文、讨厌写测试的初级工程师。他能照做无误，计划才算合格。

## 流程

1. **输入检查**：没有批准的设计共识（brainstorming 或已有 spec）就退回，不凭空规划。
2. **确定 delta 边界**：本计划对应哪个 capability？写 `changes/<id>/specs/<capability>/spec.md` 的 ADDED/MODIFIED/REMOVED。
3. **纵向切片拆分**：每个任务交付一条**可独立验证**的完整行为（测试+实现一对），而不是"写完所有 model 再写所有 controller"的水平切片。
4. **按依赖排序**：地基（数据结构/接口）在前，胶水在后；能并行注记（P）。
5. **写死细节**：每个任务必须含**确切文件路径**与**验证命令**（`make test` 或 `harness/commands.md` 中已注册项）。出现"适当的/相应的/原则上"等含糊词即重写。
6. **任务粒度**：15~60 分钟；超过 1 小时就拆。
7. **自检**：从头读 tasks.md，假装自己毫无上下文——每一步都能回答"改哪个文件、跑什么命令、看到什么算过"吗？

## 输出物

`openspec/changes/<id>/tasks.md`（格式见 `openspec/AGENTS.md`）+ delta spec。交给人批准后进入 `executing-plans`。

## 常见走偏

- 计划里出现"实现完成后补测试"——测试必须与行为同任务、且先行。
- 一个任务跨 5 个文件 3 个概念——拆。
- 验证方式是"人工看一下没问题"——换成可机器判定的命令或可勾选的具体现象。
