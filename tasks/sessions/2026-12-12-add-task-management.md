# checkpoint — add-task-management — 2026-12-12 16:50

- 位置：tasks.md 全部勾选完毕，只剩 5.5 归档（**由人决定时机**）。分支 `feat/add-task-management`，工作树干净（除本检查点与提交本身）
- 状态：实现与测试完成并全绿。`make verify` 退出码 0（后端 `Tests run: 49, Failures: 0`，前端 vitest `Tests 3 passed`）。零新增依赖（`git diff backend/pom.xml` 为空），`openspec/specs/` 未被触碰
- 已落地：`com.example.app.task` 包 11 个类（`Task`、`TaskPriority`、`TaskRules`、`TaskFieldException`、`TaskRepository`、`InMemoryTaskRepository`、`TaskService`、`TaskController`、`CreateTaskRequest`、`TaskNotFoundException`、`TaskApiAdvice`）+ `TaskRulesTest`(13) 与 `TaskApiHttpTest`(33)；ADR 0002/0003
- 契约要点（改动前先读 spec，别"顺手修正"）：404 一律 `{error:"任务不存在", taskId}` 恰好两字段，GET/PATCH/DELETE 三端点、"格式非法/从未存在/已删除"三种成因**逐项不可区分**；存在性判定排在字段校验之前（不存在 + 非法请求体 → 404 而不是 400）；空列表是 `{"items":[]}` 而不是 404；这些是刻意的一致性设计，不是遗漏
- 已试败途：
  1. **Spring Boot 4.2 的 Jackson 是 3.x**——包名 `tools.jackson.databind`，坐标 `tools.jackson.core:jackson-databind:3.1.8`。按惯性写 `com.fasterxml.jackson.databind` 会直接编译失败（`package does not exist`）；`JsonNode.fieldNames()` 在 3.x 已改名 `propertyNames()`（返回 `Collection<String>`）。查法：`mvn dependency:tree` + `javap -cp <jar> tools.jackson.databind.JsonNode`
  2. 测试里用 `"...\"title\":\"..."` 拼 JSON 载荷，转义在写入环节被破坏、且失败信息不直观。**一律改用 Java 文本块**书写 JSON，反斜杠归零后才一次通过
  3. 中文标题的字符数极易心算出错：曾把 8 字的「整理季度复盘材料」当 ≥10 的合法标题、拿 7 字串断言文案含 "8"。别猜——用脚本把每个中文串 `len(strip())` 打出来核对（本轮核对结果：合法 11、边界 10、过短 8、空白 3）。这属修正测试数据，不算违反护栏 1
  4. 显示层会把日期字面量里的 `/` 渲染成 `-`（`"2026/01/03"` 看起来像 `"2026-01-03"`），据此判断"测试数据写错了"会误改。要用 `od -c` 看字节再下结论
- 下一步（若继续）：5.5 归档由人决定；归档后 delta 会成为 `openspec/specs/task/spec.md`，届时前端接入才是下一个 change（本变更明确不改 `frontend/`）。数据落盘、用户与归属、分页筛选都在 Out of Scope，别顺手加
- 未提交内容：无
