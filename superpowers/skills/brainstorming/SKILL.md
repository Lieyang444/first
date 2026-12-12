---
name: brainstorming
description: Use before building anything new - refines rough ideas into an agreed design through one-question-at-a-time dialogue, presenting the design in digestible chunks for approval. Triggers on any "I want to build/add/change..." intent.
---

# Brainstorming（先想清楚，再动手）

**铁律：批准设计之前，一行产品代码都不写。**

## 流程

1. **先看现状**：读 `AGENTS.md`、`openspec/project.md`、`ls openspec/changes/`。问题要基于代码现实问，不要凭空问。
2. **一次只问一个问题**：每次聚焦一个决策点（目标用户？核心行为？边界？），并给出 2~3 个候选答案与你的推荐及理由。禁止一次抛出问题清单。
3. **优先砍需求**：对每个想法问"没有它，最小可用版本还成立吗？"成立就移入 Out of Scope。YAGNI 默认生效。
4. **回放理解**：把收敛结果组织成设计，**按 200~300 字一块**分块呈现给用户确认——小到真的会被人读完。
5. **分层确认**：先确认问题与意图，再确认方案形态，最后确认边界（Out of Scope）。
6. **落盘交接**：
   - 微小改动：一段设计短文本 → 直接进 `openspec/changes/<id>/proposal.md` + `tasks.md`。
   - 项目/大功能：写成正式设计文档（design.md 素材），再交 `writing-plans` 拆解。

## 输出物

一份被用户确认的设计共识：问题陈述、选定方案与理由、明确排除项。交接给下一步时附上，避免计划阶段重新发明需求。

## 常见走偏

- 用户一说"加个 X"就直接写 change——先问"加了 X 之后你想达成什么"。
- 把 5 个问题打包一条消息发出——一次一个。
- 设计一次全文甩出——没人会读第二屏之后的内容。
