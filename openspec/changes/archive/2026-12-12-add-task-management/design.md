# design — add-task-management

## 方案概述

后端新增 `com.example.app.task` 包，分层为「模型 + 仓储 + 服务 + HTTP 接口 + 错误映射」。HTTP 层只做路由与视图组装；所有校验与归属判定集中在 `TaskService`；所有"读不到这个 id"的结论集中在 `TaskService.requireFound()` 一个私有出口。测试沿用仓库既有风格：`@SpringBootTest(RANDOM_PORT)` + JDK `HttpClient` + AssertJ，真实 HTTP 层验证，不用 Web 测试切片（`HelloApiHttpTest` 已论证：Boot 4 拆分后测试注解坐标不稳，HttpClient 升级最稳）。

## 关键决策与备选比较

### D-1 持久化：内存仓储（零新增依赖）

| 方案 | 新增依赖 | 优 | 劣 | 结论 |
| --- | --- | --- | --- | --- |
| **A. 内存仓储**（`ConcurrentHashMap`） | 无 | 零依赖；TDD 回路最快；先把 API 契约与校验规则钉死 | 重启清空 | **采纳** |
| B. JPA + H2 | `spring-boot-starter-data-jpa`、`h2` | 真持久化 | 产品功能仍是"待定"的第一个模块就上 ORM 与表结构，属过早架构决策；护栏 7 要求依赖有理由 | 否 |
| C. JSON 文件落盘 | 无 | 重启不丢 | 需自管写并发与文件锁，复杂度落在骨架期最不想要的地方 | 否 |

迁移与回滚：`TaskRepository` 是接口，持久化实现由后续 change 替换（如 `JpaTaskRepository`），HTTP 层与 spec 不变。回滚即 revert，无数据遗留。

### D-2 字段校验：手工实现，不引入 validation starter

| 方案 | 新增依赖 | 结论 |
| --- | --- | --- |
| **A. 手工校验 + `TaskFieldException`** | 无 | **采纳** |
| B. `spring-boot-starter-validation` | 1（Hibernate Validator 全家桶） | 否：当前只有 4 条规则（标题长度、优先级枚举、日期格式、标签数量与长度），声明式收益低于依赖成本 |

代价是校验代码自己写；换来错误文案完全可控（可精确到"当前 3 个字符"），且不把依赖决策塞进第一个业务模块。

### D-3 「任务不存在」的一致策略：单一异常出口 + 包内 advice

现状证据：Spring Boot 默认 404 响应体为 `{"timestamp":…,"status":404,"error":"Not Found","path":…}`，无可读信息；`ResponseStatusException` 在本项目同样只落到该默认体（既有 chat/kb 之外的通用行为）。因此必须自建映射。

- **单一出口**：`TaskService.requireFound(taskId)` 查不到即抛 `TaskNotFoundException`。"id 格式非法""从未存在""已删除"三种成因全部走这一条路，**不做 id 格式预校验**——一旦为格式非法返回 400，就制造了可被探测的差异，"一致"也就破了。
- **不返回 403**：403 等于宣布"资源存在"。本变更无归属概念，更无 403 的用武之地。
- **`TaskApiAdvice` 用 `basePackages` 限定在 task 包**：不改变 `demo-api` 等其他接口的错误响应形状，避免一个业务模块顺手改掉全站错误格式。
- **响应体**：`{"error":"任务不存在","taskId":"<请求中的 id>"}`，字段恰好两个——`error` 供人读，`taskId` 供前端定位失败行；不带框架字段。

### D-4 无归属边界

仓库没有认证能力，任务因此没有所有者。spec 显式承诺"不区分调用者"，以免读者把"没有隔离"当成遗漏。等 auth 落地时，归属作为独立 change 引入，届时 404 策略要扩展覆盖"越权访问"（并继续保持不可区分）。

### D-5 `tags` 为字符串集合，非独立实体

需求只要求任务"包含标签"。独立标签实体（多对多、标签级 CRUD）会引入第二套 API 与生命周期，属范围蔓延。归一化规则：逐项去首尾空白 → 丢弃空白项 → 按首次出现顺序去重 → 单个 ≤ 20 字 → 最多 10 个。

### D-6 局部更新的「未提供」vs「显式 null」

PATCH 用 `JsonNode` 承载请求体而非普通 DTO，因为 record/POJO 无法区分"字段没出现"与"字段值为 null"。语义定为：未出现 → 保持原值；显式 `null` → 可选字段清空或回落缺省（`dueDate`→null、`tags`→`[]`、`priority`→`MEDIUM`），`title` 必填不可置 null。

### D-7 度量口径与响应可预测性（spec 审查后追加）

spec 原文用「个字符」「去首尾空白」却不定义口径，实测会分叉出两套实现，故在此钉死并同步实现。

| 维度 | 采纳 | 备选与否决理由 |
| --- | --- | --- |
| 字符计数 | Unicode 码点（`String#codePointCount`） | 否：`String#length()` 按 UTF-16 代码单元，`"😀"` 记 2，中文 emoji 混排时下限判定与文案报数都会失真 |
| 空白 | `Character#isWhitespace`，即 `String#strip()` | 否：`String#trim()` 只去 `<= U+0020`，中文常用的 U+3000 全角空格去不掉，"去首尾空白后 3 个字符"这类断言在两种口径下结果不同。代价：U+00A0 不换行空格按 Java 口径不算空白，已在 spec 中显式声明 |
| 标签项数 | 归一化（去空白 → 丢空白 → 去重）之后判定 ≤10；归一化前只对原始长度做 1000 的硬上限 | 否：只按原始长度判定会让 `["工作"," 工作 ", …×11]` 这类"去重后只剩 2 项"的合法请求被拒；只按归一化后判定则单个请求可构造数万元素先被全量解析再判，故加硬上限兜底 |
| 时间戳 | 写入时截断到微秒，序列化为 ISO-8601 UTC，小数秒固定为 0/3/6 位 | 否：不截断则出现纳秒 9 位小数，客户端解析与测试断言都无法预测。截断到秒被否决——会让同一秒内的创建与 PATCH 得到相同 `updatedAt`，列表排序失去判定力 |
| 404 回显 | 路径段原文，但截断到 64 个码点 | 否：不截断则响应体长度随探测输入线性增长（实测 300 字符 id → 339 字节）。真实 id 恒为 36 字符，截断不影响正常前端定位失败行 |

## 数据与接口形态

字段命名一律 camelCase，前后端一致（前端接入时不改名）。

任务视图：

| 字段 | 类型 | 约束 |
| --- | --- | --- |
| `taskId` | string | UUID，服务端生成 |
| `title` | string | 去首尾空白后 10–200 个字符（码点，见 D-7） |
| `tags` | string[] | 见 D-5 与 D-7；缺省 `[]`，不为 null |
| `priority` | string enum | `LOW` \| `MEDIUM` \| `HIGH`，大小写敏感；缺省 `MEDIUM` |
| `dueDate` | string \| null | `YYYY-MM-DD` 合法日期；缺省 null；允许早于当天 |
| `createdAt` / `updatedAt` | string | ISO-8601 UTC，小数秒 0/3/6 位（D-7） |

端点：

| 端点 | 成功 | 失败 |
| --- | --- | --- |
| `POST /api/tasks` | 201 + 视图 | 400 字段错误 |
| `GET /api/tasks` | 200 `{items:[…]}` | — |
| `GET /api/tasks/{taskId}` | 200 + 视图 | 404 |
| `PATCH /api/tasks/{taskId}` | 200 + 视图 | 400 字段错误 / 404 |
| `DELETE /api/tasks/{taskId}` | 204 | 404 |

错误体：400 `{"errors":{"<字段>":"中文文案"}}`；404 `{"error":"任务不存在","taskId":"…"}`。

## 迁移与回滚

无 schema、无落盘数据，回滚 = revert 提交 + 移除本变更目录。后续接入持久化时，只需新增 `TaskRepository` 实现并在 proposal 中论证依赖，HTTP 契约与 spec 不动。
