# task

## Purpose
对外提供任务的增删改查能力：统一的任务数据模型与响应视图、领域级字段校验（码点度量口径、标签归一化、优先级与截止日期规则）、REST 接口（/api/tasks 系列），存储位于仓储端口之后（骨架期为内存实现，见 ADR-0002）。

## Requirements

> 全文件的度量口径由「字段度量口径（字符与空白）」统一定义；字段类型、可空性与缺省值以「任务数据模型」的属性总表为准。文中所有「个字符」均指该口径下的码点数。

### Requirement: 任务数据模型

系统 SHALL 以统一的任务视图对外表达任务，字段命名一律 camelCase，并包含标签、截止日期与优先级三项业务字段。下表同时是响应视图与请求体的唯一字段清单。

| 字段 | 类型 | 请求侧 | 响应可空 | 取值域与约束 | 缺省值 |
| --- | --- | --- | --- | --- | --- |
| `taskId` | string | 不可提交 | 否 | 服务端生成的随机 UUID 字符串（小写、36 个字符、含连字符），全局唯一，客户端不得指定或修改 | 服务端生成 |
| `title` | string | 必填 | 否 | 去首尾空白后不少于 10 个字符且不超过 200 个字符 | 无 |
| `tags` | string[] | 可选 | 否（可为空数组） | 至多 10 项；每项去首尾空白后 1～20 个字符且不含控制字符；按首次出现顺序去重 | `[]` |
| `priority` | string | 可选 | 否 | `LOW`、`MEDIUM`、`HIGH` 三者之一，大小写敏感 | `MEDIUM` |
| `dueDate` | string | 可选 | **可为 null** | 严格的 `YYYY-MM-DD` 合法自然日；不做「晚于今天」校验，不做区间上下界校验，不做时区换算 | `null` |
| `createdAt` | string | 不可提交 | 否 | ISO-8601 UTC 时间戳，格式见「错误响应与通用约定」 | 服务端生成 |
| `updatedAt` | string | 不可提交 | 否 | 同上 | 服务端生成，创建时等于 `createdAt` |

#### Scenario: 响应含全部约定字段

- **WHEN** 任一成功响应返回任务视图
- **THEN** 视图含 `taskId`、`title`、`tags`、`priority`、`dueDate`、`createdAt`、`updatedAt`，字段恰好七个；不含 `ownerId`、`userId` 等归属字段，也不含 `status`、`version`

#### Scenario: 保留字段与非表内字段一律忽略

- **WHEN** 创建或更新的请求体携带 `taskId`、`createdAt`、`updatedAt`、`status`、`ownerId`、`userId` 或任何不在上表「请求侧」列中的字段
- **THEN** 返回成功而非 400，且这些字段的值不得改变服务端生成的 `taskId`、`createdAt`、`updatedAt` 或任何业务字段（例如携带 `taskId:"fixed-id"` 创建后，返回的 `taskId` 仍是服务端生成的 UUID 且不等于 `"fixed-id"`）

#### Scenario: 可选字段取缺省值

- **WHEN** 创建任务时只提交 `title`
- **THEN** `tags` 为空数组、`priority` 为 `MEDIUM`、`dueDate` 为 null

#### Scenario: 截止日期按自然日且不限未来

- **WHEN** 创建任务时提交一个早于今天的 `dueDate`
- **THEN** 创建成功并按 `YYYY-MM-DD` 原样回显，不做"必须晚于今天"的校验，也不做时区换算

#### Scenario: 截止日期不设业务区间上下界

- **WHEN** 创建任务时提交 `dueDate:"0001-01-01"` 或 `dueDate:"9999-12-31"`
- **THEN** 两者均创建成功并原样回显；本变更不接受任何业务区间校验，`dueDate` 的唯一约束是「严格的 `YYYY-MM-DD` 合法自然日」

### Requirement: 字段度量口径（字符与空白）

系统 SHALL 用统一口径度量所有长度与空白，标题与标签、创建与更新共用同一实现，避免同一文案在不同字段下含义漂移。

- **字符**：按 Unicode 码点计数（Java `String#codePointCount`）。非基本多文种平面字符（如 emoji）计为 1 个字符，不得按 UTF-16 代码单元计数。
- **空白**：`Character#isWhitespace` 为真的字符，即 Java `String#strip()` 所去除的集合。半角空格、制表符、换行与 U+3000 全角空格均算空白；U+00A0 不换行空格**不算**空白（Java 口径的既定取舍）。
- **顺序**：标签归一化固定为「逐项去首尾空白 → 丢弃空白项 → 按首次出现顺序去重 → 逐项长度校验 → 项数校验」，因此所有数量与长度上限一律在归一化**之后**判定。

#### Scenario: 长度按码点计数

- **WHEN** 提交的 `title` 为 `"任务😀😀清单测试用"`（9 个码点、11 个 UTF-16 代码单元）
- **THEN** 返回 400 且 `errors.title` 文案给出的当前字符数为 **9**（而非 11），任务不落库

#### Scenario: 含 emoji 的边界值通过

- **WHEN** 提交的 `title` 为 `"任务标题清单测试😀用"`（10 个码点、11 个 UTF-16 代码单元）
- **THEN** 创建成功返回 201，`title` 原样回显

#### Scenario: 全角空格视为空白

- **WHEN** 提交的 `title` 为 `"　短标题　"`（U+3000 全角空格各一个包裹「短标题」）
- **THEN** 返回 400 且 `errors.title` 文案给出的当前字符数为 **3**

#### Scenario: 不换行空格不视为空白

- **WHEN** 提交的 `title` 为 U+00A0 不换行空格各一个包裹「短标题」
- **THEN** 返回 400 且 `errors.title` 文案给出的当前字符数为 **5**（两端 U+00A0 未被去除）

### Requirement: 创建任务

系统 SHALL 接受 POST `/api/tasks` 创建任务，成功返回 201 与完整任务视图；`tags` 为字符串数组，入库前按「字段度量口径」规定的顺序归一化。

#### Scenario: 带标签、截止日期与优先级创建

- **WHEN** POST `/api/tasks` 携带合法 `title` 与 `tags:["工作","季度"]`、`priority:"HIGH"`、`dueDate:"2026-12-31"`
- **THEN** 返回 201，`tags` 原序回显为两项，`priority` 为 `HIGH`，`dueDate` 为 `2026-12-31`，`createdAt` 与 `updatedAt` 均为形如 `2026-12-12T17:01:44.814998Z` 的 ISO-8601 UTC 字符串且两者相等

#### Scenario: 标签归一化

- **WHEN** 提交 `tags:[" 工作 ","工作","","私人"]`
- **THEN** 保存并回显为 `["工作","私人"]`

#### Scenario: 标签数量超限按归一化后计数

- **WHEN** 提交 11 个标签，但其中有重复项、归一化后只剩 2 项
- **THEN** 创建成功返回 201 且 `tags` 为去重后的 2 项；项数上限判定发生在去重之后

#### Scenario: 标签数量或长度超限

- **WHEN** 提交归一化后数组长度超过 10，或任一标签去首尾空白后超过 20 个字符
- **THEN** 返回 400 且 `errors.tags` 给出中文文案（文案中的当前计数为归一化后的值），任务不落库

#### Scenario: 原始数组长度硬上限

- **WHEN** 提交的 `tags` 原始数组长度超过 1000（未归一化即已越界）
- **THEN** 返回 400 且 `errors.tags` 给出中文文案，任务不落库；该硬上限只是防止单请求构造超大数组的保护措施，与上一条同属 400 `errors.tags`，本规范不承诺两者文案一致

#### Scenario: 标签类型错误

- **WHEN** `tags` 不是数组（如字符串或对象）
- **THEN** 返回 400 `{errors:{tags:…}}`，任务不落库

#### Scenario: 标签元素类型错误

- **WHEN** `tags` 是数组但存在非字符串元素（如 `["a",1]` 或 `[["x"]]`）
- **THEN** 返回 400 `{errors:{tags:…}}`，任务不落库

#### Scenario: 标签含控制字符

- **WHEN** 任一标签去首尾空白后仍含控制字符（`Character#isISOControl` 为真，如换行、制表符、U+0000）
- **THEN** 返回 400 `{errors:{tags:…}}`，任务不落库

#### Scenario: 显式 null 与空数组同义

- **WHEN** 创建时提交 `tags:null` 或 `tags:[]`
- **THEN** 两者都返回 201 且 `tags` 为 `[]`

#### Scenario: 创建时可选字段取值非法

- **WHEN** POST 提交不属于 `LOW`/`MEDIUM`/`HIGH` 的 `priority`（大小写敏感），或非 `YYYY-MM-DD` 合法日期的 `dueDate`
- **THEN** 返回 400 且 `errors` 的键指向该字段，任务不落库

#### Scenario: 可选字段值为非字符串

- **WHEN** `tags` 之外的可选字段（`priority`、`dueDate`）或 `title` 的值不是字符串而是数字、布尔、数组或对象
- **THEN** 返回 400 且 `errors` 的键指向该字段；系统不得因类型不符而回落缺省值静默创建

### Requirement: 标题长度下限校验

系统 SHALL 要求 `title` 去首尾空白后不少于 10 个字符且不超过 200 个字符，创建与更新一律执行同一套校验；不满足时返回 400 与指明字段名及实际字符数的中文错误。

#### Scenario: 标题少于 10 个字符

- **WHEN** 提交的 `title` 去首尾空白后长度小于 10（如 8 个字符）
- **THEN** 返回 400 `{errors:{title:…}}`，文案同时给出下限 10 与当前字符数 8，任务不落库

#### Scenario: 长度按去空白后计算

- **WHEN** 提交 `"   短标题   "`（去空白后 3 个字符）
- **THEN** 返回与"短标题"相同的 400，`errors.title` 中的当前字符数为 3

#### Scenario: 恰好 10 个字符通过（边界）

- **WHEN** `title` 去首尾空白后长度恰为 10
- **THEN** 创建成功返回 201，`title` 为去首尾空白后的值

#### Scenario: 标题缺失或全为空白

- **WHEN** 未提交 `title`，或其值去首尾空白后为空
- **THEN** 返回 400 且 `errors` 含 `title` 键

#### Scenario: 标题超过 200 个字符

- **WHEN** `title` 去首尾空白后长度大于 200
- **THEN** 返回 400 且 `errors` 含 `title` 键，文案同时给出上限 200 与当前字符数

#### Scenario: 更新时同样校验标题

- **WHEN** PATCH 一个存在的任务并提交去首尾空白后长度小于 10 的 `title`
- **THEN** 返回 400 且 `errors.title` 文案与创建时一致，任务保持原值

#### Scenario: 标题不可置 null

- **WHEN** PATCH 请求体把 `title` 显式置为 null
- **THEN** 返回 400 且 `errors` 含 `title` 键（`title` 不属于「显式 null 即清空」的可选字段），任务保持原值

### Requirement: 读取任务列表与详情

系统 SHALL 提供 GET `/api/tasks` 返回全部任务（按 `updatedAt` 倒序，`updatedAt` 相同的以 `taskId` 倒序决胜，构成全序），以及 GET `/api/tasks/{taskId}` 返回单个任务视图。列表不分页，一次返回全部任务。

#### Scenario: 列出全部任务

- **WHEN** 已存在若干任务后 GET `/api/tasks`
- **THEN** 返回 200 与 `{items:[…]}`，含此前创建的任务，按 `updatedAt` 倒序、同值时按 `taskId` 倒序；响应不含 `total`、`page` 等分页字段

#### Scenario: 无任务时返回空数组

- **WHEN** 系统中没有任何任务时 GET `/api/tasks`
- **THEN** 返回 200 与 `{"items":[]}`，而非 404

#### Scenario: 读取存在的任务

- **WHEN** GET `/api/tasks/{taskId}` 且该任务存在
- **THEN** 返回 200 与完整任务视图

### Requirement: 局部更新任务

系统 SHALL 支持 PATCH `/api/tasks/{taskId}` 局部更新 `title`、`tags`、`priority`、`dueDate`：请求体中未出现的字段保持原值，显式为 null 的可选字段被清空或回落缺省，`tags` 为整体替换。

#### Scenario: 只改动提交了的字段

- **WHEN** PATCH 一个含 `tags`、`dueDate`、`priority` 的任务，请求体只含 `priority:"HIGH"`
- **THEN** 返回 200，`priority` 变为 `HIGH`，`title`、`tags`、`dueDate` 保持原值

#### Scenario: 显式 null 清空可选字段

- **WHEN** PATCH 请求体把 `dueDate` 置为 null
- **THEN** 返回 200，`dueDate` 为 null；同理 `tags` 置 null 后为 `[]`、`priority` 置 null 后为 `MEDIUM`

#### Scenario: 标签整体替换而非追加

- **WHEN** 对已有 `tags:["工作","季度"]` 的任务 PATCH `tags:["私人"]`
- **THEN** 返回 200 且 `tags` 为 `["私人"]`

#### Scenario: 无字段可更新

- **WHEN** PATCH 请求体为 `{}`，或不含 `title`/`tags`/`priority`/`dueDate` 中任何一个
- **THEN** 返回 400 `{errors:{body:…}}`，文案指明至少需提供一个待更新字段，任务保持原值

#### Scenario: 可选字段取值非法

- **WHEN** PATCH 提交不属于 `LOW`/`MEDIUM`/`HIGH` 的 `priority`（大小写敏感），或非 `YYYY-MM-DD` 合法日期的 `dueDate`
- **THEN** 返回 400 且 `errors` 的键指向该字段，任务保持原值，不产生部分写入

#### Scenario: 更新后刷新 updatedAt

- **WHEN** 一次成功的 PATCH
- **THEN** 返回视图的 `updatedAt` 不早于 `createdAt`，`createdAt` 保持创建时的值不变

### Requirement: 「任务不存在」一致处理策略

系统 SHALL 对**路径恰好匹配 `/api/tasks/{taskId}` 单个非空路径段**的三个读写接口（GET 详情、PATCH 更新、DELETE 删除）采用同一套「任务不存在」处理策略：凡该 taskId 无法指向一个当前存在的任务，一律返回 404 与可读中文错误 `{"error":"任务不存在","taskId":"<回显值>"}`，且对 id 格式非法、任务从未存在、任务已被删除三种成因给出不可区分的响应；不得使用 403，也不得返回不含可读信息的框架默认错误体。回显值为请求中路径段的原文，但 SHALL 截断至最多 64 个码点，以免响应体长度随探测输入无界增长。

#### Scenario: 更新不存在的任务 id

- **WHEN** PATCH `/api/tasks/{taskId}` 携带一个从未存在的 taskId
- **THEN** 返回 404，响应体为 `{"error":"任务不存在","taskId":"<回显值>"}`，字段恰好两个，不含 `timestamp`、`status`、`path` 等框架字段

#### Scenario: 三个端点行为逐项一致

- **WHEN** 对同一个不存在的 taskId 分别调用 GET 详情、PATCH 更新、DELETE 删除
- **THEN** 三者的状态码、`error` 文案、`taskId` 回显与响应字段数量完全相同

#### Scenario: id 格式非法与不存在不作区分

- **WHEN** taskId 为 `not-a-uuid`、`1` 等任意无法指向存在任务的单个非空路径段
- **THEN** 一律返回 404「任务不存在」，不做 id 格式预校验、不返回 400

#### Scenario: 超长 id 的回显被截断

- **WHEN** 请求路径的 taskId 段超过 64 个码点（如 300 个字符）
- **THEN** 返回 404，`taskId` 回显值为前 64 个码点，响应体总长度不随输入长度线性增长

#### Scenario: 已删除的任务等同不存在

- **WHEN** 删除某任务后再对其调用 PATCH 或 GET
- **THEN** 返回 404「任务不存在」，与从未存在的 taskId 的响应不可区分

#### Scenario: 存在性判定优先于字段校验

- **WHEN** PATCH 一个不存在的 taskId，且请求体是**可解析的 JSON 对象**但内容不合法（如 `title` 少于 10 个字符，或为 `{}`）
- **THEN** 返回 404 而非 400

#### Scenario: 请求体无法解析时不适用存在性优先

- **WHEN** PATCH 一个不存在的 taskId，且请求体连 JSON 都无法解析（如 `{`）
- **THEN** 返回 400 `{errors:{body:…}}`——反序列化发生在进入存在性判定之前，本规范不承诺该情形返回 404

#### Scenario: 多段路径不在本契约承诺范围内

- **WHEN** 请求路径为 `/api/tasks/a/b`、`/api/tasks//x` 等不匹配单个非空路径段的形状
- **THEN** 该请求不落入本 Requirement；系统返回框架默认的 404 错误体，本变更不承诺其形状

### Requirement: 删除任务

系统 SHALL 支持 DELETE `/api/tasks/{taskId}` 物理删除任务，成功返回 204 且无响应体；物理删除后数据不可恢复，本变更不提供回收站、软删除标记与删除审计。

#### Scenario: 删除成功

- **WHEN** DELETE 一个存在的 taskId
- **THEN** 返回 204 无响应体；随后 GET `/api/tasks/{该 id}` 返回 404「任务不存在」，GET `/api/tasks` 的 `items` 中也不再包含该 id

#### Scenario: 重复删除

- **WHEN** 对已删除的 taskId 再次 DELETE
- **THEN** 返回 404「任务不存在」（删除不承诺幂等成功）

### Requirement: 错误响应与通用约定

系统 SHALL 对 task 接口的错误响应使用统一形状与时序约定，使前端与测试可稳定断言，且不影响其他接口的错误格式。

- **400**：一律为 `{"errors":{"<字段名>":"<中文文案>"}}`，`errors` 只含一个键；请求体本身无法解析时字段名为 `body`。
- **404**：一律为 `{"error":"任务不存在","taskId":"<回显值>"}`。
- **Content-Type 与编码**：以上错误响应与成功响应的 `Content-Type` 为 `application/json`，所有中文文案以 UTF-8 编码。
- **时间戳格式**：`createdAt` 与 `updatedAt` 为 ISO-8601 UTC 字符串，以 `Z` 结尾，小数秒为 0、3 或 6 位（服务端时钟截断至微秒）。
- **文案模板**：长度类错误的文案固定为「<字段中文名词组>至少/最多 <限制> 个字符，当前 <实际码点数> 个」，其中数字为十进制阿拉伯数字。

#### Scenario: 校验失败的形状可稳定断言

- **WHEN** 任一字段校验失败
- **THEN** 状态码 400，响应体恰好一层 `errors` 对象且只含一个字段键，`Content-Type` 为 `application/json`

#### Scenario: 缺少请求体

- **WHEN** POST `/api/tasks` 不带请求体
- **THEN** 返回 400 `{errors:{body:"请求体不是可解析的 JSON 对象"}}`（文案以固定字符串为准），任务不落库

#### Scenario: 时间戳格式确定

- **WHEN** 任一成功响应返回任务视图
- **THEN** `createdAt` 与 `updatedAt` 匹配正则 `^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{3}|\.\d{6})?Z$`

#### Scenario: 非 JSON 内容类型与不支持的方法不承诺形状

- **WHEN** POST `/api/tasks` 携带 `Content-Type: text/plain`，或对 `/api/tasks/{taskId}` 使用未定义的 `PUT`
- **THEN** 分别返回 415 与 405；两者的响应体形状由框架决定，本变更不承诺其为统一 `{errors:…}` 形状

#### Scenario: 服务端错误不承诺形状

- **WHEN** 发生未预期的服务端内部错误
- **THEN** 本变更不承诺 5xx 响应的响应体形状（当前无可知的触发路径）

### Requirement: 访问边界与容量取舍

系统 SHALL 显式声明本变更刻意不提供的能力，使读者不会把「没有隔离与保护」当成遗漏。这些取舍由 `proposal.md` 的 Out of Scope 承接，并在此处成为对外承诺的一部分。

#### Scenario: 无认证与无归属

- **WHEN** 任意调用者（不携带任何凭据）读写系统中已存在的任务
- **THEN** 请求全部按正常语义成功处理；系统不识别调用者身份，不存在任务归属，任何调用者都可读取、更新与删除任何任务

#### Scenario: 无限流与无请求体大小上限

- **WHEN** 短时间内并发提交大量创建请求，或提交超大请求体（如数百 KB 的 `title`）
- **THEN** 系统一律按正常语义处理（校验通过则创建、字段超限则 400），不返回 429、不返回 413，也不因请求体大小在解析前被拒

#### Scenario: 无并发写保护与无幂等保护

- **WHEN** 并发提交多个内容完全相同的创建请求，或对同一任务并发 PATCH
- **THEN** 创建请求各自成为独立任务（不承诺去重与幂等，无 `Idempotency-Key` 支持）；并发 PATCH 的读改写不保证原子，本变更不承诺「最后写入者有序可预测」，也不提供版本号或乐观锁

#### Scenario: 数据寿命为进程生命周期

- **WHEN** 服务进程重启
- **THEN** 全部任务数据丢失，这是内存仓储的自觉取舍，持久化由后续 change 承接
