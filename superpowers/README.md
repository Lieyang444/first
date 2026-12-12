# superpowers/ — 技能库

参考 [obra/superpowers](https://github.com/obra/superpowers)：把可靠的开发流程沉淀为**可自动触发的技能**。技能不是参考资料，是强制流程——"The agent checks for relevant skills before any task. Mandatory workflows, not suggestions."

## 目录约定

```text
superpowers/skills/
└── <skill-name>/          # 目录名 = 技能名，动宾/动名词 kebab-case
    ├── SKILL.md           # 唯一入口：frontmatter(name, description) + 流程正文
    └── <ref>.md           # 可选：过长内容的参考附件（正文只留主干）
```

frontmatter 规范：`name` 与目录名一致；`description` 用第三人称写清**触发条件**（"Use when ..."），这是自动触发的唯一依据，必须精确。

## 技能清单与本项目工作流的映射

| 阶段 | 技能 | 何时触发 |
| --- | --- | --- |
| 动手前 | `brainstorming` | 任何"想做个什么"的念头，写码之前 |
| 计划 | `writing-plans` | 设计获批，需要拆成 tasks.md |
| 实施 | `executing-plans` | 按已批准计划逐项执行 |
| 实施 | `test-driven-development` | 每个实现任务，RED-GREEN-REFACTOR |
| 排障 | `systematic-debugging` | 任何 bug / 意外行为，替代猜测式修补 |
| 收尾 | `verification-before-completion` | 宣称"完成/修好了"之前 |
| 评审 | `requesting-code-review` | 整个变更完成、合并之前 |
| 元技能 | `writing-skills` | 要把反复经验沉淀为新技能时 |

未内置但值得按需补装（直接从上游仓库拷贝即可）：`dispatching-parallel-agents`（并行子代理编排）、`using-git-worktrees`（隔离工作区）、`receiving-code-review`（回应评审意见）、`finishing-a-development-branch`（分支收尾决策）。

## 让技能被自动触发

技能库需要挂到工具的加载路径。二选一：

```bash
# 方式 A：OpenSpec 风格（多工具通用）
mkdir -p .agents && ln -s ../superpowers/skills .agents/skills

# 方式 B：Claude Code 风格
mkdir -p .claude && ln -s ../superpowers/skills .claude/skills
```

或在 `AGENTS.md` 保持现有路由表（本骨架默认方式）：不支持技能自动加载的工具，靠路由表显式指路。软链方式对 Cursor/Codex 等支持 SKILL.md 约定的工具可直接生效；上游 superpowers 也可作为插件安装，与本目录二选一以免重复触发。

## 与 OpenSpec 的分工

OpenSpec 决定**做什么、做成什么样算完**；技能规定**执行每个阶段时的行为纪律**。同一个变更里两者同时生效：apply 阶段按 `tasks.md` 走（openspec），怎么走（TDD、调试、验证）由技能管。

## 维护原则

- 技能正文写"必须做的步骤"，不写"建议考虑"；模糊处直接给出默认决策。
- 一个技能一种场景；写不进一个触发条件的就该拆开。
- 新增/修改技能走 `writing-skills`，并在真实会话里验证触发与执行效果。
