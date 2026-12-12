# openspec/AGENTS.md — 规格书写与操作规范

AI 助手在本目录工作时（propose / apply / verify / archive）遵循本规范。格式与 OpenSpec 官方约定一致，纯 Markdown，无特殊语法。

## spec.md 格式

稳态规格（`specs/<capability>/spec.md`）：

```markdown
# <capability>

## Purpose
一句话说明该能力为谁解决什么问题。

## Requirements
### Requirement: <需求名>
<系统名> SHALL <可验证的行为陈述>。

#### Scenario: <场景名>
- **WHEN** <触发条件>
- **THEN** <可观察的结果>
```

delta 规格（`changes/<id>/specs/<capability>/spec.md`）：在稳态格式之上用分组标题表达增删改——

```markdown
## ADDED Requirements
### Requirement: ...（同上格式）

## MODIFIED Requirements
### Requirement: <已存在的需求名>
（写出修改后的完整版本，不是 diff）

## REMOVED Requirements
### Requirement: <将被删除的需求名>
（附一行删除原因）
```

## 书写规则

1. **SHALL 而非 SHOULD**：只写承诺性行为；软性期望进 design.md。
2. **每个 Requirement 至少一个 Scenario**：Scenario 是验收单的最小单元，写不出 Scenario 的需求说明还没想清楚。
3. **行为而非实现**：spec 描述"外部可观察什么"；"怎么实现"属于 design.md。实现细节进 spec 会让每次重构都变成规格变更。
4. **可测试性自检**：每个 Scenario 应能翻译为一个（组）测试。翻译不出来就改写。
5. **MODIFIED 写全量**：合并时整段替换，因此必须给出修改后的完整需求文本。

## proposal.md 格式

```markdown
# <change-id>

## Why          # 问题/动机，现状哪里不行
## What Changes # 一句话到几句话的改动范围
## Impact       # 受影响的 specs / 代码区域 / 依赖；风险与回滚方式
## Out of Scope # 明确不做什么（防范围蔓延）
```

## tasks.md 格式

```markdown
# Tasks — <change-id>

## 1. <阶段名>
- [ ] 1.1 <单一动作，含确切文件路径与验证方式>
- [ ] 1.2 ...
```

任务粒度：一项 15~60 分钟、可独立验证、按依赖排序；实现类任务默认按"先测试后代码"拆成一对。写给"热情但没品味、没上下文、讨厌写测试的初级工程师"也能照做无误（superpowers 的写作标准）。

## design.md（可选）

微小变更可省略。需要写时的最小结构：方案概述、关键决策与备选比较、数据/接口形态、迁移与回滚。

## 操作自检清单

- propose 后：目录结构对、格式对、每个 Requirement 有 Scenario、tasks 有确切路径。
- apply 前：人已在对话中批准 proposal。
- archive 前：tasks 全勾、`make verify` 绿、delta 已逐条合并进 specs/、Scenario 逐条有证据。
