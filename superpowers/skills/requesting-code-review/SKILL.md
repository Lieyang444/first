---
name: requesting-code-review
description: Use when a change is complete and ready for merge - prepares a review-ready summary against the approved spec, self-reviews the diff by severity, and routes critical issues back to implementation before human review.
---

# Requesting Code Review（把评审做便宜）

目标：让评审人（人或 AI reviewer）用最少注意力做出可靠判断。**评审是被打断成本最高的协作动作，材料不合格就是浪费别人生命。**

## 前置资格（缺一不发起）

- `verification-before-completion` 已完成，证据在案。
- `tasks.md` 全部勾选，`make verify` 绿。
- 提交历史干净：每个 task 小步提交，信息遵循 Conventional Commits。

## 自评清单（按严重度排序，先修再送审）

1. **Critical（阻断）**：行为与 delta spec 不符；安全隐患（注入、泄密、权限）；破坏公共接口且未在 proposal 声明。→ 立即回实施，修复后重跑验证。
2. **High**：重复实现已有工具函数；引入新依赖而 proposal 未论证；测试只测 happy path；错误被吞。
3. **Medium**：命名不达意；注释缺失或说谎；函数超一屏；magic number。
4. **Low**：风格、格式（应尽量被 `make lint` 自动拦截）。

自评看 diff 问三句：删掉这段会怎样？半年后陌生人看得懂吗？这个 if 的 else 分支真实存在吗？

## 评审请求材料（模板）

```markdown
## 变更：<change-id>
对照规格：openspec/changes/<id>/specs/... （N 个 Requirement）
范围：新增 X 文件 / 修改 Y 文件，+A -B 行
## 已验证
- [x] make verify 输出（贴关键行）
- 逐 Scenario 证据表（verification 技能产物）
## 需要重点看的
- <决策点与备选，1~3 条>
## 已知取舍
- <接受的技术债及原因>
```

## 收到反馈时

逐条回应：采纳→改；不采纳→给理由。事实性反驳（"这里其实会 Y"）必须先做最小复现验证再回复，禁止凭记忆争论。Critical 反馈一律阻断合并，无例外。
