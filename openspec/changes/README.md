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

## 归档检查清单（archive 动作必须逐项做完）

1. delta 全量合入 `openspec/specs/<capability>/spec.md`（稳态格式：去 delta 标题、补 `## Purpose`、`ADDED/MODIFIED Requirements`→`## Requirements`；措辞按**实现真值**校正，不接受与代码矛盾的条文入库）。
2. `openspec/specs/README.md` 当前规格清单追加该 capability 与归档日期。
3. `context/architecture.md` post-archive sync（组件清单一行 + 必要时数据/控制流条目；本页出现"计划/应该"即违规）。
4. `proposal.md` 状态行改为 `archived`，并写入批准方式与落库 sha。
5. `tasks.md` 全部勾选且每条带验证证据；`npx openspec validate <id> --strict` 通过。
6. `git mv` 目录入 `archive/YYYY-MM-DD-<change-id>/`；提交后 `make healthcheck` 须报 0 WARN 0 FAIL 且在途变更为空。

第 4 条历史上漏过四次（`2026-12-12-set-up-toolchain`、`-add-task-management`、`-add-health-check`、`-migrate-frontend-to-nextjs` 归档时状态行仍留 propose/implemented，已于 2026-12-14 补记 archived）——状态行是"是否已完成"的唯一人读入口，漏写会让人误判还有活可干。

## 示例（只读）

`archive/2026-12-12-add-health-check/` 是走过完整生命周期的示例（propose → apply → verify → archive），四件套齐备，供**阅读**参考生命周期与四件套写法。

`archive/` 下任何目录都已失效：**禁止对已归档 change 执行 apply/verify/archive**——它的 delta 已合入 `openspec/specs/`，再走一遍会重复写入稳态规格；目录也不在 `changes/` 顶层，`npx openspec validate <id>` 与 `make healthcheck` 都看不到它。要开始新工作，按上面"开一个变更"新建目录。
