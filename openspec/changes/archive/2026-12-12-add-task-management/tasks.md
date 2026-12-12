# Tasks — add-task-management

按序执行；每对"测试 → 实现"必须先在 `make test` 中看到 RED，再写最小实现到 GREEN。任何断言失败不许改断言迁就实现（`harness/guardrails.md` 绝对禁止 1）。

## 1. 提案与基线

- [x] 1.1 确认四件套齐备：`openspec/changes/add-task-management/{proposal.md,design.md,tasks.md,specs/task/spec.md}`，并已取得人的批准（就 D-1 内存仓储、D-2 零依赖手工校验、D-3 404 契约逐项批准）
- [x] 1.2 建立实施分支 `feat/add-task-management`（主干保持绿灯）
- [x] 1.3 记录基线：运行 `make verify`，确认改动前双端全绿，输出留档到本文件末尾「验证记录」

## 2. 数据模型与仓储（先测试后实现）

- [x] 2.1 **RED**：新建 `backend/src/test/java/com/example/app/task/TaskRulesTest.java`，纯单元测试覆盖 `TaskRules` 的四条规则——标题去空白后长度下限 10 与上限 200、`priority` 严格大写枚举解析、`dueDate` 的 `YYYY-MM-DD` 严格解析、`tags` 去空白/丢空白项/首次出现顺序去重/单个 ≤20 字/总数 ≤10。运行 `make test`，预期编译失败或断言失败
- [x] 2.2 **GREEN**：新建 `backend/src/main/java/com/example/app/task/Task.java`、`TaskPriority.java`、`TaskRules.java`（含 `TaskFieldException`），使 2.1 通过
- [x] 2.3 **GREEN**：新建 `TaskRepository.java`（接口：`save`/`findById`/`findAll`/`delete`/`deleteAll`）与 `InMemoryTaskRepository.java`（`ConcurrentHashMap` 实现，design.md D-1），使既有测试仍绿

## 3. 创建接口与标题校验

- [x] 3.1 **RED**：新建 `backend/src/test/java/com/example/app/task/TaskApiHttpTest.java`（沿用 `HelloApiHttpTest` 的 `@SpringBootTest(RANDOM_PORT)` + JDK `HttpClient` + AssertJ 风格，`@BeforeEach` 调 `deleteAll()` 清空），先只写 spec「创建任务」「标题长度下限校验」两节的用例：完整字段创建 201、缺省值、标签归一化、标签超限、标签类型错误、title<10 报 400 且文案含 10 与当前字符数、按去空白后计长、恰好 10 通过、缺失/空白/超 200、更新时同样校验。运行 `make test` 记录 RED
  - 偏离说明：**「更新时同样校验标题」这条 Scenario 的用例挪到 4.1**——PATCH 端点在 4.2 才落地，若写在 3.1 会让 3.2 无法转 GREEN，破坏"每步 RED 后必到 GREEN"的纪律。用例本身一字未减：`update_validatesTitleWithTheSameRuleAsCreate`
- [x] 3.2 **GREEN**：新建 `task/api` 侧最小实现——`CreateTaskRequest.java`、`TaskService.java`、`TaskController.java`（仅 `POST` 与 `GET` 列表）、`TaskFieldException.java`、`TaskApiAdvice.java`（`@RestControllerAdvice(basePackages="com.example.app.task")`，把 `TaskFieldException` 映射为 400 `{errors:{字段:文案}}`），使 3.1 通过
  - 附带：`HttpMessageNotReadableException` 也映射为同一形状的 400（字段名归 `body`），让 400 只有一种形状

## 4. 更新、详情、删除与 404 一致策略

- [x] 4.1 **RED**：在 `TaskApiHttpTest` 补 spec「读取任务列表与详情」「局部更新任务」「删除任务」的用例：空列表返回 `{items:[]}`、详情 200、只改提交字段、显式 null 清空、标签整体替换、无字段 400、可选字段非法 400、`updatedAt` 刷新且 `createdAt` 不变、删除 204 与删除后 404
- [x] 4.2 **GREEN**：`TaskController` 补 `GET /{taskId}`、`PATCH /{taskId}`、`DELETE /{taskId}`；`TaskService` 补 `detail`/`update`/`delete`，PATCH 入参用 `JsonNode` 以区分"未提供"与"显式 null"（design.md D-6）
- [x] 4.3 **RED**：补 spec「『任务不存在』一致处理策略」全部用例——不存在 id 的 PATCH 返回 404 且响应体恰含 `error`+`taskId` 两字段、GET/PATCH/DELETE 三端点响应逐项一致、`not-a-uuid` 与 `1` 等非法格式同样 404 不做格式预校验、已删除等同不存在、存在性优先于字段校验（不存在 + 非法请求体 → 404）
- [x] 4.4 **GREEN**：`TaskService.requireFound(taskId)` 作为唯一出口抛 `TaskNotFoundException`；`TaskApiAdvice` 映射为 404 `{error, taskId}`。确认全实现无 `403`、无 `ResponseStatusException`

## 5. 收尾与验证

- [x] 5.1 运行 `make verify`，全绿后把关键输出摘录到本文件末尾「验证记录」，逐条对照 spec 的 7 个 Requirement 说明对应测试
- [x] 5.2 确认未触碰 `openspec/specs/`（`git status --short` 不应出现该目录）、未新增任何依赖（`git diff backend/pom.xml` 为空）
- [x] 5.3 写会话检查点 `tasks/sessions/2026-12-12-add-task-management.md`（AGENTS.md 规则 7）
- [x] 5.4 提交信息遵循 Conventional Commits 并引用 change id，例如 `feat(task): add task data model and api (add-task-management)`
- [x] 5.5 归档（2026-12-12 执行，经用户批准）：delta 已合入 `openspec/specs/task/spec.md`（10 条 Requirement 全量），本目录移入 `openspec/changes/archive/2026-12-12-add-task-management/`

## 6. spec 审查与修订（人审核后追加）

按「安全 / 数据设计 / 逻辑 / 异常路径 / 可测性」五类审查 delta spec，得出 10 条必须修改（M1–M10）与 10 条强烈建议修改（R1–R10），另有 3 条经论证不予采纳（X1–X3）。

- [x] 6.1 **RED**：为 4 条会改变运行时行为的修订补测试（度量口径码点/空白、归一化后计数、时间戳格式、404 回显上限），`mvn -Dtest=TaskRulesTest,TaskApiHttpTest test` 记录 10 条新断言失败
- [x] 6.2 **GREEN**：`TaskRules` 改用 `strip()` + `codePointCount`，标签项数改在归一化后判定并加原始长度硬上限 1000 与控制字符拒绝；`TaskService.clockNow()` 截断到微秒；`TaskApiAdvice.truncate()` 把 404 回显截断到 64 码点
- [x] 6.3 重写 `specs/task/spec.md`：新增「字段度量口径（字符与空白）」「错误响应与通用约定」「访问边界与容量取舍」三个 Requirement 与字段属性总表；收窄 404 契约作用域与「存在性优先」条款；补齐创建侧可选字段、`tags` 元素类型、控制字符、请求侧字段白名单等缺口（M1–M10、R1–R10 全部落地）
- [x] 6.4 同步 `design.md`：追加 D-7 记录度量口径与响应可预测性的取舍，更新视图表的时间戳精度
- [x] 6.5 运行 `make verify` 全绿并记录；确认仍未触碰 `openspec/specs/`、未新增依赖

## 验证记录

### 基线（1.3，改动前）

```
[INFO] Tests run: 3, Failures: 0, Errors: 0, Skipped: 0
[INFO] BUILD SUCCESS
 Test Files  1 passed (1)
      Tests  3 passed (3)
make verify 退出码 0
```

### 2.1 RED（TaskRules 尚不存在）

```
[ERROR] TaskRulesTest.java:[21,20] cannot find symbol   symbol: variable TaskRules
[ERROR] TaskRulesTest.java:[28,41] cannot find symbol   symbol: class TaskFieldException
```

### 2.2/2.3 GREEN

中途一次真实红灯，根因是**测试字面量自身字符数算错**，不是实现缺陷：把 8 个字符的「整理季度复盘材料」当成 ≥10 的合法标题用，又用 7 个字符的串去断言文案含 "8"。按护栏 1 复核实现后，用 Python 逐串核对去空白后的字符数（合法串 11、边界串 10、过短串 8、空白串 3）并只修正测试数据，**未放宽或删改任何断言**。

```
[INFO] Tests run: 13, Failures: 0 -- in com.example.app.task.TaskRulesTest
[INFO] Tests run: 16, Failures: 0, Errors: 0, Skipped: 0
[INFO] BUILD SUCCESS
```

### 3.1 RED（无 controller，全部 404）

```
[ERROR] Tests run: 17, Failures: 17 -- in com.example.app.task.TaskApiHttpTest
expected: 201 / 400   but was: 404
```

排障期间的关键环境事实（会反复踩，记此）：Spring Boot 4.2 的 Jackson 是 **3.x**，坐标 `tools.jackson.core:jackson-databind:3.1.8`、包名 `tools.jackson.databind`；`com.fasterxml.jackson.databind` 已不在 classpath（只剩 2.21 的 annotations）。Jackson 3 里 `JsonNode.fieldNames()` 改名 `propertyNames()`（返回 `Collection<String>`）。

### 3.2 GREEN

```
[INFO] Tests run: 17, Failures: 0 -- in com.example.app.task.TaskApiHttpTest
[INFO] Tests run: 33, Failures: 0, Errors: 0, Skipped: 0
[INFO] BUILD SUCCESS
```

`createdAt`/`updatedAt` 实测序列化为 ISO-8601 UTC（含 `T`、以 `Z` 结尾），`dueDate` 为 `YYYY-MM-DD`，与 design.md 的视图约定一致。

### 4.1/4.3 RED（PATCH/GET 详情/DELETE 尚未存在）

```
[ERROR] Tests run: 33, Failures: 15 -- in com.example.app.task.TaskApiHttpTest
[ERROR] Tests run: 49, Failures: 15, Errors: 0, Skipped: 0
```

### 4.2/4.4 GREEN + 5.1 全量

```
[INFO] Tests run: 49, Failures: 0, Errors: 0, Skipped: 0
[INFO] BUILD SUCCESS
      Tests  3 passed (3)        # 前端 vitest 未受影响
make verify 退出码 0
```

5.2 核对：`git diff backend/pom.xml` 为空（零新增依赖）；`git status --short openspec/specs` 为空（当前真相未动）；`grep -rn "ResponseStatusException\|403\|FORBIDDEN" backend/.../task/` 只命中 `TaskApiAdvice` 里解释"为什么不用 403"的注释。

### Requirement → 测试对照（7/7 覆盖）

| Requirement | 用例 |
| --- | --- |
| 任务数据模型 | `create_withAllFields_returns201WithSevenFieldView`、`create_withTitleOnly_appliesDefaults`、`create_withPastDueDate_echoesItUnchanged`；`TaskRulesTest.dueDateParsesIsoNaturalDayIncludingPastDates` |
| 创建任务 | `create_withAllFields…`、`create_normalizesTagsTrimmingDroppingBlankAndDeduplicating`、`create_withMoreThanTenTags…`、`create_withTooLongSingleTag…`、`create_withNonArrayTags…`、`create_withNonStringTagItem…` |
| 标题长度下限校验 | `create_withTitleShorterThanTen_returns400NamingLimitAndActualLength`、`create_countsTitleLengthAfterTrimming`、`create_withExactlyTenChars_returns201WithTrimmedTitle`、`create_withMissingOrBlankTitle…`、`create_withTitleLongerThanTwoHundred…`、`update_validatesTitleWithTheSameRuleAsCreate`；`TaskRulesTest` title 五例 |
| 读取任务列表与详情 | `list_withNoTasks_returns200WithEmptyItems`、`list_returnsCreatedTasks`、`list_isOrderedByUpdatedAtDescending`、`detail_existingTask_returns200WithFullView` |
| 局部更新任务 | `update_onlySubmittedField_otherFieldsKeepOriginalValues`、`update_explicitNullClearsOptionalFieldsOrFallsBackToDefault`、`update_replacesTagsEntirelyInsteadOfAppending`、`update_withNoUpdatableField_returns400AndKeepsOriginal`、`update_withInvalidOptionalValue_returns400AndWritesNothing`、`update_refreshesUpdatedAtButKeepsCreatedAt` |
| 「任务不存在」一致处理策略 | `update_missingTaskId_returns404WithOnlyErrorAndTaskId`、`notFound_isIdenticalAcrossGetPatchAndDelete`、`malformedTaskIdIsTreatedExactlyLikeMissing`、`deletedTaskIsIndistinguishableFromNeverExisting`、`existenceIsJudgedBeforeFieldValidation` |
| 删除任务 | `delete_existingTask_returns204AndHidesItEverywhere`、`delete_twice_returns404` |
| 字段度量口径（字符与空白） | `TaskRulesTest.titleLengthCountsCodePointsNotUtf16Units`、`titleStripsIdeographicSpaceButKeepsNonBreakingSpace`、`tagLengthCountsCodePointsNotUtf16Units` |
| 错误响应与通用约定 | `create_timestampsMatchPatchedIsoInstantFormat`、`update_unparsableBodyOnMissingTask_stillReturns400BodyError`（另：415/405 与 5xx 为声明式范围外条款，不断言形状） |
| 访问边界与容量取舍 | `create_ignoresReservedAndUnknownFields`（白名单面）；无认证、无限流、无并发保护、重启清空四条为对既有实现与 `proposal.md` Out of Scope 的声明式承诺，无可自动化断言，人工核对 |

修订新增（6.1）另外命中：`create_withElevenTagsDeduplicatingToTwo_returns201`、`create_withControlCharacterInTag_returns400FieldError`、`notFound_echoesAtMostSixtyFourCodePointsOfTaskId`；`TaskRulesTest.tagCountIsJudgedAfterNormalizationNotOnRawSize`、`tagCountMessageReportsNormalizedSize`、`tagRejectsEmbeddedControlCharacters`、`rawTagArrayBeyondHardCapIsRejectedBeforeNormalization`。

### 6.1 RED（修订断言先失败）

```
[ERROR] Tests run: 20, Failures: 5, Errors: 1 -- in com.example.app.task.TaskRulesTest
[ERROR] Tests run: 39, Failures: 4 -- in com.example.app.task.TaskApiHttpTest
  titleLengthCountsCodePointsNotUtf16Units        expected 当前 9 个（实现按 UTF-16 报 11）
  titleStripsIdeographicSpaceButKeepsNonBreakingSpace  trim() 未去 U+3000
  tagLengthCountsCodePointsNotUtf16Units          同上
  tagRejectsEmbeddedControlCharacters             未校验控制字符，未抛异常
  tagCountIsJudgedAfterNormalizationNotOnRawSize  归一化前计数，11 项直接 400
  tagCountMessageReportsNormalizedSize            文案报的是原始计数
  create_timestampsMatchPatchedIsoInstantFormat   纳秒 9 位小数不匹配 0/3/6 位
  create_withElevenTagsDeduplicatingToTwo…        expected 201 but was 400
  create_withControlCharacterInTag…               expected 400 but was 201
  notFound_echoesAtMostSixtyFourCodePointsOfTaskId  回显 300 个字符未截断
```

### 6.2/6.5 GREEN + 全量

```
[INFO] Tests run: 20, Failures: 0, Errors: 0 -- in com.example.app.task.TaskRulesTest
[INFO] Tests run: 39, Failures: 0, Errors: 0 -- in com.example.app.task.TaskApiHttpTest
[INFO] Tests run: 62, Failures: 0, Errors: 0, Skipped: 0     # make verify（49 → 62）
      Tests  3 passed (3)                                     # 前端 vitest 未受影响
make verify 退出码 0
```

修订后复核：`git diff backend/pom.xml` 仍为空（零新增依赖）；`git status --short openspec/specs` 为空（当前真相未动）。
