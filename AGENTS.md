# AGENTS.md — AI 助手入口指令

本文件是本仓库所有 AI 编码助手的唯一启动入口。开始任何工作前先按顺序读完本文件；其余文件按需加载。

## 加载顺序（上下文引导）

1. 本文件（规则与路由）
2. `openspec/project.md`（项目是什么、用什么技术栈、遵循什么规范）
3. `openspec/changes/`（有没有在途变更？当前做哪一个？）
4. `harness/commands.md`（可以运行什么命令）
5. 按需：`context/architecture.md`、`context/conventions.md`、相关 `openspec/specs/<capability>/spec.md`、`superpowers/skills/<name>/SKILL.md`

不要一次性读取全部内容；只加载与当前变更相关的规格与技能（上下文卫生优先）。

## 硬性规则

1. **无变更不写产品代码**：任何 `src/`、`tests/`、`scripts/` 的改动必须归属于 `openspec/changes/<change-id>/` 下的某个在途变更。纯文档勘误、格式修复除外。
2. **先计划后动手**：新需求先走 propose（proposal + delta specs + tasks），人确认后再实施。实施前若需求模糊，先执行技能 `superpowers/skills/brainstorming/SKILL.md`。
3. **TDD 强制**：实现任务遵循 `test-driven-development` 技能——先写失败测试并观察其失败，再写最小实现使其通过。先写实现后补的测试一律删除重写。
4. **只用注册的命令**：运行命令前先查 `harness/commands.md`；没有合适的 target 就先到 Makefile/scripts 里补一个，再执行。不要即兴发明命令序列。
5. **证据优先**：宣称"完成"之前必须执行 `verification-before-completion` 技能——以相关 spec 的每个 Scenario 为验收单，贴出验证证据（命令输出、失败-通过记录）。
6. **护栏不可越**：见 `harness/guardrails.md`。同一问题连续 3 次修复失败即停止并向人类汇报，不要第 4 次重试。
7. **状态要留痕**：完成重要决策写 `context/decisions/` ADR；跨会话继续工作前读 `tasks/sessions/` 最新检查点，结束时写新检查点。

## 意图 → 动作路由表

| 你想做的事 | 走哪里 |
| --- | --- |
| 有模糊想法，不知道做什么 | 技能 `brainstorming`，然后 `/openspec-explore`（若装了 CLI） |
| 开始一个新功能/改动 | `openspec/changes/README.md` 的 propose 流程 |
| 实施某个变更 | 读该变更的 `tasks.md`，用 `executing-plans` + `test-driven-development` 技能 |
| 遇到 bug / 测试挂了 | 技能 `systematic-debugging`，禁止猜测式修补 |
| 一个变更做完 | 技能 `verification-before-completion` → `requesting-code-review` → 归档（`openspec/changes/README.md`） |
| 会话要中断/换人接手 | 写 `tasks/sessions/YYYY-MM-DD-<change-id>.md` 检查点 |
| 反复踩坑想沉淀 | 用 `writing-skills` 技能新增技能到 `superpowers/skills/` |

## 沟通与提交

- 提交信息遵循 Conventional Commits（`context/conventions.md`），subject 引用 change id，如 `feat(health-check): add probe script`
- 计划文档、规格、检查点用中文；代码、标识符、目录名用英文 kebab-case
- 每完成一个 task 在 `tasks.md` 勾选，让中断的会话能恢复位置
