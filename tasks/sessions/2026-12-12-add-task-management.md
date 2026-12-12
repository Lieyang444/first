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

---

# checkpoint — add-task-management — 2026-12-12 17:25（spec 审查与修订）

- 触发：人要求按「安全 / 数据设计 / 逻辑 / 异常路径 / 可测性」五类审查 delta spec，并把「必须修改」与「强烈建议修改」逐项改完
- 位置：`specs/task/spec.md` 从 7 个 Requirement 扩到 10 个（新增「字段度量口径（字符与空白）」「错误响应与通用约定」「访问边界与容量取舍」），并补字段属性总表；`design.md` 追加 D-7；`tasks.md` 追加第 6 节与 RED/GREEN 证据
- 状态：`make verify` 退出码 0，后端 `Tests run: 62, Failures: 0`（49 → 62），前端 `Tests 3 passed`。零新增依赖、`openspec/specs/` 仍未被触碰。5.5 归档仍待人决定
- 会改变运行时行为的只有 4 处，全部先 RED 后 GREEN：`TaskRules` 由 `trim()`/`length()` 改 `strip()`/`codePointCount`；标签项数改在归一化后判定（并加原始长度硬上限 1000 + 控制字符拒绝）；`TaskService.clockNow()` 截断到微秒；`TaskApiAdvice` 把 404 回显截断到 64 码点
- 重要更正（推翻上一份检查点的一条"契约要点"）：**「存在性判定排在字段校验之前」只在请求体可解析为 JSON 对象时成立**。畸形 JSON 在反序列化阶段就被 `TaskApiAdvice.onUnreadableBody` 接住返回 400 `errors.body`，根本进不到 `requireFound`。实现没错，是旧 spec 写得过宽，现已收窄并补 Scenario
- 刻意未改（论证见 tasks.md 第 6 节）：不新增稳定错误码（会破坏 404「字段恰好两个」）、不软删/不加审计（与 L166 物理删除的核心意图冲突）、不加请求体大小上限（属新配置决策，留给独立 change）
- 踩坑：Java 文本块里**单个双引号不需要转义**，写了 `'工作'` 会得到非法 JSON；不可见空白（U+3000/U+00A0）在编辑环节会被吞，测试里一律用 `\u3000`/`\u00A0` 转义书写
- 未提交内容：本次修订（spec、design、tasks、3 个主类、2 个测试类、本检查点）尚未提交，等人以 5.4 的格式提交或指示代为提交

---

# checkpoint — add-task-management — 2026-12-12 19:55（归档执行，收尾）

- 触发：人批准合并与归档。`feat/add-task-management` 全部提交快进合入 `main`
- 已执行（5.5）：delta 全量合入 `openspec/specs/task/spec.md`（10 Requirement，仅头部转稳态格式：标题去 (delta)、补 Purpose、ADDED→Requirements）；本目录移入 `openspec/changes/archive/2026-12-12-add-task-management/`；specs/README 当前规格清单、ADR-0002/0003 关联路径同步为归档路径
- 验证：归档后 `make verify` 退出码 0（后端 62 + 前端 6），`make healthcheck` 0 WARN 0 FAIL
- 本变更闭环。前端接入（task UI）是下一个 change 的事；数据落盘/用户/分页仍留 Out of Scope
