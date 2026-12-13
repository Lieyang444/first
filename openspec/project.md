# project.md — 项目约定

OpenSpec 约定文件：所有 change 与所有 AI 会话共享的项目级上下文。保持简短（一页原则），细节放 `context/`。

## 项目概述

- **名称**：my-first-project
- **定位**：面向 AI coding 的开发项目骨架——以 harness / OpenSpec / Superpowers 三大理念组织的实验与生产起点。
- **产品功能**：待定。首个真实功能需求到来时，第一个 change 定义它。

## 技术栈（set-up-toolchain 落地，2026-12-12）

- **后端** `backend/`：Java 25（release，B2 基线，2026-12-13 落地；虚拟线程 `spring.threads.virtual.enabled=true`）+ Spring Boot 4.2.0（`spring-boot-starter-webmvc`）+ Spring AI 2.1.0（`spring-ai-bom` 管理，openai starter，缺省不装配）+ Maven 独立项目；根包 `com.example.app`（add-spring-ai，2026-12-12）
- **前端** `frontend/`：Next.js 16.5（App Router）+ React 19 + Vitest 5 独立 npm 项目；`/api/*` 由薄 BFF（Route Handlers）服务端转发 :8080（migrate-frontend-to-nextjs，2026-12-12）；样式栈 Tailwind CSS 4.3（CSS-first）+ shadcn/ui（Radix base，源码入仓 `src/components/ui/`），TS 底座 strict + allowJs（frontend-styling-stack，2026-12-13）
- **组织**：前后端双独立项目并列，无父 POM；入口聚合在根 `Makefile` 命令面。版本策略见 `harness/environment.md`

## 项目组织约定

- 产品代码 `src/`，测试 `tests/`（unit 与 integration 分目录），工具脚本 `scripts/`。
- 目录与文件命名：英文 kebab-case；文档正文中文；代码与标识符英文。
- 一能力一 capability：`openspec/specs/<capability>/` 与代码模块尽量一一对应，命名一致。

## 开发规范（摘要，详见 context/conventions.md）

- 提交：Conventional Commits，subject 引用 change id。
- 分支：主干保持绿灯；实施在 feature 分支或 worktree。
- 测试：TDD 强制；测试与被测代码同 change 提交。
- 依赖：新增第三方依赖必须在 proposal 中给出理由与备选比较。

## 领域词汇表

| 术语 | 定义 |
| --- | --- |
| change | 一次可交付意图的完整提案与实施记录 |
| capability | 一块对外可观察的能力，规格的组织单位 |
| delta spec | 变更对某 capability 的增删改描述 |
| 归档 | delta 合入 specs/ 并使变更进入 archive/ 的动作 |

（随领域成型持续补充。）
