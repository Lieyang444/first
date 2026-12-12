# openspec/changes/ — 在途变更

每个想要引入的改动先在这里成为提案；**目录存在 = 变更在途**，移入 `archive/` = 已完成。生命周期与 CLI 命令见 `../README.md`，四件套格式见 `../AGENTS.md`。

```text
changes/
├── <change-id>/                    # 动词开头 kebab-case
│   ├── proposal.md                 # 必需：Why / What / Impact / Out of Scope
│   ├── tasks.md                    # 必需：分步实施清单（AI 执行并勾选）
│   ├── design.md                   # 可选：技术决策（微小变更省略）
│   └── specs/<capability>/spec.md  # 必需（改行为时）：delta requirements
└── archive/
```

## 开一个变更（手工版）

```bash
id=add-my-feature
mkdir -p "openspec/changes/$id/specs/<capability>"
# 写 proposal.md → delta spec → tasks.md（复杂变更加 design.md）
```

然后停下，把提案交给人审阅；**获得批准前不写产品代码**。

## 并行与依赖

- 允许多个变更同时处于 propose 状态；apply（实施）一次只推进一个，避免规格与代码交叉污染。
- 变更间有先后依赖时：在 proposal.md 的 Impact 一节写明"依赖：\<change-id\>"，按序归档。

## 示例

`archive/2026-12-12-add-health-check/` 是走过完整生命周期的示例（propose → apply → verify → archive），四件套齐备，可直接拿来练 apply → verify → archive 全流程。
