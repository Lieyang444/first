# AGENTS.md — AI 助手入口指令

本文件是本仓库所有 AI 编码助手的唯一启动入口。开始任何工作前先按顺序读完本文件；其余文件按需加载。

## 加载顺序（上下文引导）

1. 本文件（规则与路由）
2. `openspec/project.md`（项目是什么、用什么技术栈、遵循什么规范）
3. `openspec/changes/`（有没有在途变更？当前做哪一个？）
4. `harness/commands.md`（可以运行什么命令）
5. 按需：`context/architecture.md`、`context/conventions.md`、**技术约定规则集 `.codebuddy/rules/*-conventions.md`**（见下表，写代码前读所涉层那一份）、相关 `openspec/specs/<capability>/spec.md`、`superpowers/skills/<name>/SKILL.md`、`TECH_SELECTION.md`（涉及目标产品技术栈/依赖/部署选型时）

不要一次性读取全部内容；只加载与当前变更相关的规格与技能（上下文卫生优先）。

## 技术约定规则集（第三类规则：代码里已成型的模式）

`AGENTS.md` 管原则（YAGNI/DRY/TDD）与流程（propose→apply→verify→archive），`context/conventions.md` 管跨栈通用条目；**"这个域的代码实际怎么写"在 `.codebuddy/rules/` 下按层拆分**，写代码前只读所涉那一份，不要全读：

| 文件 | 什么时候读 |
| --- | --- |
| `.codebuddy/rules/backend-conventions.md` | 写 `backend/src/**` 任何 Java：分层、注入、事务边界、DTO 出参、错误映射、响应面守卫、测试骨架 |
| `.codebuddy/rules/api-conventions.md` | 动 controller / ApiAdvice / 请求响应结构 / `contracts/*.openapi.yaml`：无信封响应、错误码、状态码、响应头、CORS 禁令、契约测试 |
| `.codebuddy/rules/database-conventions.md` | 写 `**/db/migration/*.sql` 或 `Jdbc*` 仓储：双引擎 SQL、命名与主键索引、公共字段责任、幂等写法 |
| `.codebuddy/rules/frontend-conventions.md` | 写 `frontend/src/**`：目录职责、命名与导出形态、`'use client'` 边界、状态优先级、文案单源、契约镜像 |
| `.codebuddy/rules/styling-conventions.md` | 动 `globals.css` 或任何 `className`：令牌两级分层、留白刻度、`.fx-*` 层、断点、动效降级、Hero 层序 |

五个文件都写的是**代码里已核实成型的模式**（结论带 `path:line` 证据），并各自有「已知偏离」节：那里的条目是登记过的历史事实，**照抄会扩散技术债，顺手统一会撞坏钉住它们的测试**。与既有 spec/ADR 重叠处一律引用不重写。

## 子模块（AIWorkSpace 工作空间结构）

本仓库根是工作空间主仓库（superproject）：只承载工作空间级关切——规格（`openspec/`）、技能（`superpowers/`）、命令面（`harness/` + `Makefile`）、跨会话记忆（`context/`、`tasks/`）。产品代码全部位于两个 git submodule 中，主仓库通过 `.gitmodules` + gitlink（按 commit sha 引用指针，非内容跟踪）引入：

| 子模块 | 路径（根下） | 远端（`.gitmodules` URL） | 职责定位 | 技术栈 |
| --- | --- | --- | --- | --- |
| frontend | `frontend/` | `https://github.com/Lieyang444/first_frontend.git` | 用户界面 SPA，仅经 `/api` 调用后端，不含业务规则 | Next.js 16.5（App Router）+ React 19 + Vitest 5 + Tailwind CSS 4.3 + shadcn/ui（Radix base）（npm 项目 `my-first-project-frontend`） |
| backend | `backend/` | `https://github.com/Lieyang444/first_backend.git` | REST API 服务（`/api/**`），业务规则与数据持久化所在 | Java 25（release，B2）+ Spring Boot 4.2.0（webmvc，虚拟线程启用）+ Spring AI 2.1.0（BOM 管理，openai starter，缺省 `spring.ai.model.chat=none`）+ Maven，根包 `com.example.app` |

主仓库远端为 `https://github.com/Lieyang444/first.git`。

### 路径与命名约定

- 子模块名 = 目录名 = `frontend` / `backend`，小写单词，固定位于工作空间根下，不嵌套、不改名。
- 正式远端为 GitHub 仓库（主 `first`，子模块 `first_frontend` / `first_backend`，命名 = 主仓名 + 下划线 + 子模块名）。工作空间根下另有同级 bare 仓库 `frontend.git` / `backend.git` 作为本地备份远端（子模块内 remote 名 `local`），仅作离线备份，不作为引用来源。
- 子模块工作树内的 `.git` 是指针文件（`gitdir: ../.git/modules/<name>`），对象库统一收纳在主仓库 `.git/modules/<name>/`（由 `git submodule absorbgitdirs` 保证）。
- 新增子模块固定流程：先在 GitHub 备好远端仓库（命名 `first_<name>`）→ `git submodule add <url> <name>`（路径即名称，一次到位）→ `git submodule absorbgitdirs` → 更新本文件子模块章节 → 提交。`.gitmodules` 属工作空间级配置，调整须走 openspec 变更并记 ADR。

### frontend 子模块

- 目录：`next.config.mjs`、`package.json`、`tsconfig.json`（strict + allowJs）、`postcss.config.mjs`、`components.json`（shadcn，style=radix-nova）、`vitest.config.mjs`、`src/`（`app/` App Router：`layout.jsx` 根布局、`page.jsx` 页面、`globals.css` Tailwind v4 入口 + shadcn 语义 token、`api/hello/route.js` 薄 BFF 转发到 `http://localhost:8080`；`lib/api.js` API 封装、`lib/utils.ts` cn、`components/ui/` shadcn 组件（Radix base，本地源码）、`__tests__/` Vitest 用例）。
- 命令（在子模块内或由根 Makefile 聚合执行）：`npm install` / `npm test` / `npm run dev`（:3000）/ `npm run build`（产物 `.next/`）/ `npm run start`（生产服务器）。
- 约定：`node_modules/`、`.next/` 由子模块自带 `.gitignore` 排除，永不入库。

### backend 子模块

- 目录：`pom.xml`（无父 POM，独立 Maven 项目；Spring AI 版本经 `spring-ai-bom` 单点管理）、`src/main/java/com/example/app/`（`Application` 入口 + 按 capability 分包，如 `task/`、`ai/`）、`src/main/resources/application.yml`（:8080；模型装配缺省关闭，启用见 TECH_SELECTION B6）、`src/test/java/`（含 HTTP 端到端测试）。
- 命令（根 Makefile 已用 `mvn -f backend/pom.xml ...` 聚合并保持兼容）：`mvn test` / `mvn spring-boot:run` / `mvn -DskipTests package`。
- 约定：`target/` 由子模块自带 `.gitignore` 排除，永不入库。

### 与主项目的协作方式

- 根 `Makefile` 是跨仓库操作的统一入口（`make setup / test / build / dev-backend / dev-frontend / verify`），子模块转换后路径未变，命令面无需调整。
- 跨仓库契约是 `/api` REST 接口：接口变更先改 `openspec/` 规格，再改 backend，最后 frontend 联调，收尾更新主仓库 gitlink。
- 提交顺序固定"先子后主"：先在子模块内 commit 并 push 获得稳定 sha，再回主仓库 `git add <子模块路径>` 提交 gitlink；否则主仓库引用远端取不到的 commit（dangling gitlink），他人 `--recurse-submodules` 克隆会失败。
- 日常操作：克隆用 `git clone --recurse-submodules <url>`（本地 file 协议加 `-c protocol.file.allow=always`）；已克隆的用 `git submodule update --init --recursive`；同步子模块远端主干用 `git submodule update --remote`；`git submodule status` 前缀 `+` 表示工作树 sha 与主仓库记录不一致，需补提交。
- 子模块内分支约定与主仓库一致（`feat/<change-id>` 等），提交信息同样遵循 Conventional Commits 并引用 change id；不要在子模块里留未推送的长期分支让主仓库指针悬空。

### 更新本文件时的子模块信息点清单

工作空间结构变化后，检查子模块章节是否仍覆盖以下关键信息点：

1. 每个子模块的职责边界（做什么、明确不做什么）；
2. 技术栈与版本基线；
3. 目录结构与入口文件；
4. 构建 / 测试 / 启动命令及执行位置；
5. 仓库间契约（API 前缀、代理、端口、联调方式）；
6. 子模块路径、命名约定与远端 URL 规则（含新增子模块流程）；
7. 提交与同步顺序（先子后主）及悬空指针防护；
8. 根命令面（Makefile / `harness/commands.md`）如何覆盖子模块；
9. 主仓库与子模块的职责划分（什么改动放哪里、规格与代码的归属关系）。

## 硬性规则

1. **无变更不写产品代码**：任何 `src/`、`tests/`、`scripts/` 或子模块（`frontend/`、`backend/`）内产品代码的改动必须归属于 `openspec/changes/<change-id>/` 下的某个在途变更。纯文档勘误、格式修复除外。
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
| 写/改某一层的产品代码 | 先读对应 `.codebuddy/rules/<层>-conventions.md`（见上方规则集表） |
| 遇到 bug / 测试挂了 | 技能 `systematic-debugging`，禁止猜测式修补 |
| 一个变更做完 | 技能 `verification-before-completion` → `requesting-code-review` → 归档（`openspec/changes/README.md`） |
| 会话要中断/换人接手 | 写 `tasks/sessions/YYYY-MM-DD-<change-id>.md` 检查点 |
| 反复踩坑想沉淀 | 用 `writing-skills` 技能新增技能到 `superpowers/skills/` |
| 查技术选型约束 / 想改技术栈 | 读 `TECH_SELECTION.md`（改约束须走 openspec 变更 + ADR） |

## 沟通与提交

- 提交信息遵循 Conventional Commits（`context/conventions.md`），subject 引用 change id，如 `feat(health-check): add probe script`
- 计划文档、规格、检查点用中文；代码、标识符、目录名用英文 kebab-case
- 每完成一个 task 在 `tasks.md` 勾选，让中断的会话能恢复位置
