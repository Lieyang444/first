# openspec/ — 规格驱动层

参考 [Fission-AI/OpenSpec](https://github.com/Fission-AI/OpenSpec)：在写任何代码之前，人和 AI 先就"要做什么、怎么算做对了"达成书面一致。规格不是瀑布式文档，而是可以随时迭代的轻量共识层——"fluid not rigid, iterative not waterfall"。

## 目录结构与职责

```text
openspec/
├── project.md        # 项目级约定：技术栈、规范、组织方式（所有 change 共享）
├── AGENTS.md         # 规格书写规范与操作指引（AI 必读）
├── specs/            # 当前真相（source of truth）：已实现能力"现在是什么样"
│   └── <capability>/spec.md
└── changes/          # 在途变更：想改成"什么样"
    ├── <change-id>/
    │   ├── proposal.md       # 为什么改、改什么范围
    │   ├── design.md         # 技术方案（复杂变更必写，微小变更可省）
    │   ├── tasks.md          # 分步实施清单（AI 的执行脚本）
    │   └── specs/<capability>/spec.md   # delta：ADDED/MODIFIED/REMOVED Requirements
    └── archive/              # 已完成变更，只读历史
        └── YYYY-MM-DD-<change-id>/
```

## 变更生命周期

```text
explore（想清楚） → propose(建 changes/<id>/ 四件套) → 人审批准
      → apply（按 tasks.md 实施，TDD） → verify(实现逐条对上 Scenario)
      → archive（delta 合并进 specs/，目录移入 archive/，真相前进一格）
```

- **propose**：`mkdir openspec/changes/<change-id>/`，按 `AGENTS.md` 的格式写四件套。装了 CLI 则用 `/openspec-propose <id>` 并由 `openspec validate <id>` 校验结构。
- **apply**：AI 按 `tasks.md` 逐项实施并勾选；过程纪律由 superpowers 技能提供（executing-plans、test-driven-development）。
- **verify**：以 delta spec 的每个 `#### Scenario:` 为验收单核对证据（技能 verification-before-completion + `make verify`）。
- **archive**：`openspec archive <id>`，或手工：把 delta 中 ADDED/MODIFIED 合入 `openspec/specs/<capability>/spec.md`、删除 REMOVED 条目，然后 `mv changes/<id> "changes/archive/$(date +%F)-<id>"`。

## 命名与状态约定

- change id：动词开头 kebab-case（`add-health-check`），一个变更一个可交付的意图，别做成大杂烩。
- capability：名词 kebab-case（`health-check`）。delta 的目录结构必须与目标 `specs/<capability>/` 对应。
- **状态用位置表达，不用字段**：在 `changes/` = 在途；在 `archive/` = 已完成。文件里不维护 status 字段，避免说谎。
- 同一时间尽量只有一个在途变更进入 apply 阶段；多个 propose 并存是健康的。

## 与 OpenSpec CLI 的兼容

本骨架的目录与文件格式与 `openspec init` 产物同构。安装 CLI 后在项目根运行 `openspec init`（选择合并），即可获得 `/openspec-explore`、`/openspec-propose`、`/openspec-apply-change`、`/openspec-verify-change`、`/openspec-archive-change` 命令与自动校验；不装 CLI，手工按本文件与 `AGENTS.md` 执行也完全可用。
