# my-first-project

一个面向 AI coding 的项目骨架，基于三大理念构建：

| 理念 | 参考 | 一句话职责 |
| --- | --- | --- |
| **Harness（执行支架）** | agentic harness 通行实践 | 让 AI 助手"跑得起来、验得过"：统一指令入口、确定性命令面、可复现环境、分层反馈回路与护栏 |
| **OpenSpec（规格驱动）** | [Fission-AI/OpenSpec](https://github.com/Fission-AI/OpenSpec) | 让 AI 助手"做对的东西"：先谈妥规格再写代码，规格是当前真相，变更以提案为单位流转与归档 |
| **Superpowers（技能增强）** | [obra/superpowers](https://github.com/obra/superpowers) | 让 AI 助手"用正确的方式做"：把头脑风暴、计划、TDD、调试、验证等流程沉淀为可自动触发的技能 |

三者关系：**OpenSpec 定义"做什么与如何验收"，Superpowers 控制"怎么做"，Harness 保障"环境可靠、反馈及时、越界有护栏"**，`context/` 作为跨会话的共享记忆把三者串成闭环。

## 目录结构总览

```text
my-first-project/
├── README.md                  # 你在这里：项目总览与使用方法
├── AGENTS.md                  # Harness 主入口：AI 助手的启动指令与硬性规则
├── Makefile                   # Harness 命令面：所有操作收敛为 make <target>
├── harness/                   # 理念一：执行支架
│   ├── README.md              #   支架职责与设计原则
│   ├── environment.md         #   运行环境与可复现性
│   ├── commands.md            #   命令注册表（与 Makefile 一一对应）
│   ├── feedback-loops.md      #   分层反馈回路与验证时机
│   └── guardrails.md          #   护栏：禁止事项与停止条件
├── openspec/                  # 理念二：规格驱动（兼容 OpenSpec CLI）
│   ├── README.md              #   本目录职责、生命周期与命名约定
│   ├── project.md             #   项目约定：技术栈、规范、组织方式
│   ├── AGENTS.md              #   规格书写规范（Requirement/Scenario 格式）
│   ├── specs/                 #   当前真相：已实现能力的规格
│   └── changes/               #   在途变更：每个变更一个目录
│       ├── <change-id>/       #     proposal.md + design.md + tasks.md + delta specs
│       └── archive/           #     已完成变更（YYYY-MM-DD-<change-id>/）
├── superpowers/               # 理念三：技能库（兼容 SKILL.md 约定）
│   ├── README.md              #   技能触发机制与安装路径说明
│   └── skills/                #   每个技能一个目录：<name>/SKILL.md
├── context/                   # 上下文管理：跨会话共享记忆
│   ├── README.md              #   上下文分层与加载策略
│   ├── architecture.md        #   架构总览（活文档）
│   ├── conventions.md         #   编码/提交/分支约定
│   └── decisions/             #   ADR 架构决策记录（append-only）
├── tasks/                     # 任务编排：会话级执行状态
│   ├── README.md              #   编排规则与 openspec tasks.md 的关系
│   ├── backlog.md             #   未排期工作项收口
│   └── sessions/              #   会话检查点（跨会话交接）
├── contracts/                 # 跨端 API 契约唯一出处（OpenAPI yaml + SHA-256 快照锁）
│   └── index.md               #   接口总览入口：端点 × 方法 × 契约 × operationId × 稳态规格出处 × 锁值（由 make contract-doc 生成，勿手改）
├── frontend/                  # 产品代码：Next.js App Router + 薄 BFF（独立子项目）
├── backend/                   # 产品代码：Spring Boot（独立 git 子仓，产品测试在其 src/test/）
├── tests/                     # harness 级脚本测试（unit/ 与 integration/；产品测试在各自子项目内）
└── scripts/                   # 工具脚本：Makefile target 的具体实现
```

## 三大理念如何协同落地

一次功能开发的完整数据流：

1. **对齐意图**（Superpowers `brainstorming` + OpenSpec `explore`）：在对话中把模糊需求收敛为设计共识，不写代码。
2. **形成规格**（OpenSpec `propose`）：在 `openspec/changes/<change-id>/` 生成 `proposal.md`（为什么）、delta specs（`ADDED/MODIFIED/REMOVED Requirements` + WHEN/THEN 场景）、`design.md`（怎么做）、`tasks.md`（分步清单）。人审这份计划，而不是审零散的对话。
3. **执行**（Superpowers `executing-plans` / `test-driven-development`，运行在 Harness 之上）：按 `tasks.md` 逐项实现，严格 RED-GREEN-REFACTOR；所有动作只用 `Makefile` 注册的命令（`harness/commands.md`），每次改动由 `harness/feedback-loops.md` 定义的分层反馈即时验证。
4. **验证与收尾**（Superpowers `verification-before-completion` + OpenSpec `verify-change`）：以规格中的 Scenario 为验收单逐条核对证据，然后 `archive`：delta 合并进 `openspec/specs/`（当前真相前进一格），变更目录进入 `changes/archive/`。
5. **沉淀**（`context/` + Superpowers `writing-skills`）：架构变化更新 `context/architecture.md`，重要取舍写 ADR，反复踩的坑提炼成新技能放入 `superpowers/skills/`。

协同要点：OpenSpec 管**状态**（真相与变更），Superpowers 管**过程质量**（技能是强制流程而非建议），Harness 管**可执行性与安全边界**（命令面 + 反馈 + 护栏），Context 管**记忆**（谁在什么时候以什么理由做了什么）。四者各自独立可替换，通过本目录约定松耦合。

## 初始化后的使用方法

### 第 0 步：接入你的 AI 工具（一次性）

- 大多数工具（Claude Code、Codex、Cursor、Copilot 等）会自动读取根目录 `AGENTS.md`，无需配置。
- 想让技能被自动触发：把 `superpowers/skills/` 链接或复制到工具的加载路径（如 `.agents/skills/`、`.claude/skills/`，详见 `superpowers/README.md`）。
- 可选：安装 OpenSpec CLI（`npm i -g @fission-ai/openspec`，需 Node ≥ 22.20），运行 `openspec init` 获得 `/openspec-*` 斜杠命令。本骨架的手工结构与 CLI 产物兼容，init 时选择合并而非覆盖。

### 第 1 步：启动一次会话

对 AI 助手说："读取 AGENTS.md，然后我们开始 <你想做的事>"。助手按 `AGENTS.md` 的加载顺序读取上下文（AGENTS → openspec 状态 → harness 命令面），并保持干净的新会话起点。

### 第 2 步：走一遍标准流程（针对**新建**的变更，不是归档示例）

新工作一律从 `openspec/changes/` 下的**新目录**开始（建法与归档检查清单见 `openspec/changes/README.md`）。`changes/archive/` 下的目录全部已失效：它们的 delta 已合入 `openspec/specs/`，**只读**，对其执行 apply/verify/archive 会重复写入稳态规格——四件套的写法可以读，但别拿它动手。

```bash
# 看有什么在途（空则按 changes/README.md 新建一个 change）
make changes

# 审阅四件套：proposal（为什么）/ delta specs（验收单）/ design（怎么做）/ tasks（步骤）
cat openspec/changes/<change-id>/proposal.md

# 让 AI 执行："按照 <change-id> 的 tasks.md 实施，遵循 TDD 技能"——先 RED 再 GREEN
make test          # 实施过程中的快速反馈回路
make verify        # 收尾前的完整验证（lint + typecheck + test）

# 逐条以 delta spec 的 Scenario 核对证据后归档
npx openspec validate <change-id> --strict   # 归档前必须 valid
# 手工：git mv openspec/changes/<change-id> openspec/changes/archive/$(date +%F)-<change-id>
# 或 CLI：openspec archive <change-id>
# 归档动作的完整检查清单（含状态行、specs/README、architecture.md 同步）见 changes/README.md
```

想读一个走完完整生命周期的真实例子：`openspec/changes/archive/2026-12-13-add-homepage-data-aggregation/`（含 design 的 8 条决策、tasks 的逐条验证证据、归档后的稳态规格与 ADR-0007）。

## 命名约定

| 对象 | 规则 | 示例 |
| --- | --- | --- |
| change id | 动词开头的 kebab-case | `add-health-check`、`refactor-config-loading` |
| capability（规格目录） | 名词性 kebab-case | `openspec/specs/health-check/` |
| 规格文件 | 固定文件名 `spec.md` | `specs/<capability>/spec.md` |
| 归档目录 | `YYYY-MM-DD-<change-id>` | `archive/2026-12-12-add-health-check/` |
| 技能目录 | 动名词 kebab-case，等于 frontmatter 的 name | `writing-plans/SKILL.md` |
| ADR | `NNNN-<kebab-title>.md` 四位递增 | `0001-adopt-three-pillars.md` |
| 会话检查点 | `YYYY-MM-DD-<change-id>.md` | `sessions/2026-12-12-add-health-check.md` |
| 通用 | 目录与文件一律 kebab-case，英文；文档正文中文 | — |

## 扩展指南

- **技术栈落地时**：把 `harness/environment.md` 与 `Makefile` 的占位 target 替换为真实命令，并在 `openspec/project.md` 记录技术栈约定——这一步本身应作为一个 change（如 `set-up-toolchain`）走完整流程。
- **加能力**：新建 `openspec/specs/<capability>/` 只能由归档动作产生，不要手工直接在 `specs/` 里发明规格。
- **加技能**：遵循 `superpowers/skills/writing-skills/SKILL.md`，一个技能只解决一种反复出现的场景。
- **加子项目/monorepo**：`src/<package>/` 下各自维护 `src/<package>/README.md` 作为局部上下文入口，`openspec/specs/` 按 capability 而非包组织。
- **规模变大时**：`tasks/sessions/` 检查点可升级为工具自带的任务列表；`context/` 可按领域拆分，但 `AGENTS.md` 始终是唯一的加载入口。

## 当前状态

骨架已长成真实项目（截至 2026-12-14）：10 个变更走完 propose → apply → verify → archive，`openspec/specs/` 下 10 份稳态规格。前端 `frontend/` 为 Next.js（App Router + 薄 BFF，vitest 73 项），后端 `backend/` 为 Spring Boot（101 项；dev 用 H2 内存 `MODE=MySQL`，生产 MySQL 8.0 + Flyway，见 `TECH_SELECTION.md` B3），跨端 wire 形状由 `contracts/home-ranking.openapi.yaml` 单一出处 + SHA-256 快照锁把住。收尾前的两道门是 `make verify` 与 `make healthcheck`；在途变更看 `make changes`。

`tests/` 只放 harness 级脚本测试（如 `unit/test_healthcheck.sh`），产品测试在各自子项目内（`frontend/src/__tests__/`、`backend/src/test/`）。根目录**没有** `src/`——产品代码在 `frontend/` 与 `backend/`，别再按旧骨架的 `src/` 找。
