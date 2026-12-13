# add-task-management

状态：archived（2026-12-12 apply 并归档，主仓 `185ff73`；task delta 已合入 `openspec/specs/task/spec.md`（10 条 requirements），`make verify` 49→62 全绿）。原提案记录：propose 阶段经人批准后进入 apply。

## Why

`openspec/project.md` 里"产品功能：待定"，仓库目前只有 `demo-api` 的 `/api/hello`。首个真实功能需求已经到来：任务管理——用户创建带标签、截止日期与优先级的任务，并对其做增删改查。

现在落地有两条具体缺陷需要先定清楚，否则实现会随手漂移：

1. **无约束的标题**：若不定义下限，任意长度的 title 都能入库，前端与后端各自的"合法性"判断会分叉。需求已给定下限 10 个字符，但"少于 10 时报什么错、错误体长什么样"没有答案。
2. **无契约的 404**：Spring Boot 对未匹配资源默认输出 `{"timestamp":…,"status":404,"error":"Not Found","path":…}`，既不可读，也让"更新一个不存在的任务 id"这件事没有稳定契约——客户端无法区分"路径写错""任务从未存在""任务已被删除"。

## What Changes

新增 capability `task`：后端提供 `/api/tasks` 的任务增删改查，任务含 `tags`（字符串数组）、`dueDate`（`YYYY-MM-DD`，可空）、`priority`（`LOW|MEDIUM|HIGH`）；创建与更新时 `title` 去首尾空白后不得少于 10 个字符，否则返回带字段名与字符数的 400；所有按 id 寻址的读写接口共用一个「任务不存在」出口，返回 404 与可读中文错误信息，行为在各端点间逐项一致。

新增结构：后端 `com.example.app.task` 包（模型、仓储、服务、HTTP 接口、错误映射）。零新增第三方依赖（决策与备选比较见 `design.md`）。

## Impact

- **新增 spec**：`specs/task/spec.md`（ADDED，7 个 Requirement）
- **新增代码**：`backend/src/main/java/com/example/app/task/`（`Task`、`TaskPriority`、`TaskRepository`、`InMemoryTaskRepository`、`TaskService`、`TaskController`、`CreateTaskRequest`、`UpdateTaskRequest`、`TaskNotFoundException`、`TaskFieldException`、`TaskApiAdvice`）
- **新增测试**：`backend/src/test/java/com/example/app/task/TaskApiHttpTest.java`、`backend/src/test/java/com/example/app/task/TaskRulesTest.java`
- **依赖**：无新增（不引入 `spring-boot-starter-validation`、不引入 JPA/H2，理由见 design.md D-1/D-2）
- **既有行为**：`demo-api` 的 `/api/hello` 不受影响；`TaskApiAdvice` 以 `basePackages` 限定在 task 包内，不改变其他接口的错误响应
- **数据寿命**：内存仓储，**进程重启即清空**——这是本变更的自觉取舍，持久化由后续 change 承接（D-1）
- **风险与回滚**：新增包与既有代码零耦合，回滚 = revert 提交 + 删除本变更目录；不触碰 `openspec/specs/`，归档前当前真相不变
- **依赖关系**：无前置 change；与在途的 `add-health-check` 无交集

## Out of Scope

- **不做用户与归属**：本仓库没有认证能力（无 auth），任务不区分所有者，也不涉及登录、鉴权、401/403。引入用户体系是独立的架构 change。
- **不做持久化**：不引入数据库与 ORM，重启后数据清空。
- **不改前端**：`frontend/` 不新增页面与调用；前端接入是下一个 change。
- **不做分页、筛选、排序、关键词搜索、批量操作**：列表一次返回全部。
- **不做完成状态（status）与并发版本号（version）**：需求未要求，避免范围蔓延。
- **不做提醒与通知**：到期不推送，不做时区换算（`dueDate` 按自然日解释，允许填过去的日期）。
- **不做独立标签实体**：`tags` 只是任务上的字符串集合，无标签级 CRUD。
