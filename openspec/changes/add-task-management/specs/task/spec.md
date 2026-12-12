# task (delta)

## ADDED Requirements

### Requirement: 任务数据模型

系统 SHALL 以统一的任务视图对外表达任务，字段命名一律 camelCase，并包含标签、截止日期与优先级三项业务字段。

#### Scenario: 响应含全部约定字段

- **WHEN** 任一成功响应返回任务视图
- **THEN** 视图含 `taskId`、`title`、`tags`、`priority`、`dueDate`、`createdAt`、`updatedAt` 七个字段；不含 `ownerId`、`userId` 等归属字段，也不含 `status`、`version`

#### Scenario: 可选字段取缺省值

- **WHEN** 创建任务时只提交 `title`
- **THEN** `tags` 为空数组、`priority` 为 `MEDIUM`、`dueDate` 为 null

#### Scenario: 截止日期按自然日且不限未来

- **WHEN** 创建任务时提交一个早于今天的 `dueDate`
- **THEN** 创建成功并按 `YYYY-MM-DD` 原样回显，不做"必须晚于今天"的校验，也不做时区换算

### Requirement: 创建任务

系统 SHALL 接受 POST `/api/tasks` 创建任务，成功返回 201 与完整任务视图；`tags` 为字符串数组，入库前逐项去首尾空白、丢弃空白项、按首次出现顺序去重。

#### Scenario: 带标签、截止日期与优先级创建

- **WHEN** POST `/api/tasks` 携带合法 `title` 与 `tags:["工作","季度"]`、`priority:"HIGH"`、`dueDate:"2026-12-31"`
- **THEN** 返回 201，`tags` 原序回显为两项，`priority` 为 `HIGH`，`dueDate` 为 `2026-12-31`，`createdAt` 与 `updatedAt` 均已赋值

#### Scenario: 标签归一化

- **WHEN** 提交 `tags:[" 工作 ","工作","","私人"]`
- **THEN** 保存并回显为 `["工作","私人"]`

#### Scenario: 标签数量或长度超限

- **WHEN** 提交数组长度超过 10，或任一标签去首尾空白后超过 20 字
- **THEN** 返回 400 且 `errors.tags` 给出中文文案，任务不落库

#### Scenario: 标签类型错误

- **WHEN** `tags` 不是数组（如字符串或对象）
- **THEN** 返回 400 `{errors:{tags:…}}`，任务不落库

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
- **THEN** 返回 400 且 `errors` 含 `title` 键

#### Scenario: 更新时同样校验标题

- **WHEN** PATCH 一个存在的任务并提交去首尾空白后长度小于 10 的 `title`
- **THEN** 返回 400 且 `errors.title` 文案与创建时一致，任务保持原值

### Requirement: 读取任务列表与详情

系统 SHALL 提供 GET `/api/tasks` 返回全部任务的数组（按 `updatedAt` 倒序），以及 GET `/api/tasks/{taskId}` 返回单个任务视图。

#### Scenario: 列出全部任务

- **WHEN** 已存在若干任务后 GET `/api/tasks`
- **THEN** 返回 200 与 `{items:[…]}`，含此前创建的任务，按 `updatedAt` 倒序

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

系统 SHALL 对所有按 id 寻址的读写接口（GET 详情、PATCH 更新、DELETE 删除）采用同一套「任务不存在」处理策略：凡该 taskId 无法指向一个当前存在的任务，一律返回 404 与可读中文错误 `{"error":"任务不存在","taskId":"<请求中的 taskId>"}`，且对 id 格式非法、任务从未存在、任务已被删除三种成因给出不可区分的响应；不得使用 403，也不得返回不含可读信息的框架默认错误体。

#### Scenario: 更新不存在的任务 id

- **WHEN** PATCH `/api/tasks/{taskId}` 携带一个从未存在的 taskId
- **THEN** 返回 404，响应体为 `{"error":"任务不存在","taskId":"<请求中的 taskId>"}`，字段恰好两个，不含 `timestamp`、`status`、`path` 等框架字段

#### Scenario: 三个端点行为逐项一致

- **WHEN** 对同一个不存在的 taskId 分别调用 GET 详情、PATCH 更新、DELETE 删除
- **THEN** 三者的状态码、`error` 文案、`taskId` 回显与响应字段数量完全相同

#### Scenario: id 格式非法与不存在不作区分

- **WHEN** taskId 为 `not-a-uuid`、`1` 等任意无法指向存在任务的字符串
- **THEN** 一律返回 404「任务不存在」，不做 id 格式预校验、不返回 400

#### Scenario: 已删除的任务等同不存在

- **WHEN** 删除某任务后再对其调用 PATCH 或 GET
- **THEN** 返回 404「任务不存在」，与从未存在的 taskId 的响应不可区分

#### Scenario: 存在性判定优先于字段校验

- **WHEN** PATCH 一个不存在的 taskId，且请求体本身也不合法（如 `title` 少于 10 个字符，或为 `{}`）
- **THEN** 返回 404 而非 400

### Requirement: 删除任务

系统 SHALL 支持 DELETE `/api/tasks/{taskId}` 物理删除任务，成功返回 204 且无响应体；删除后该任务对所有读取路径不可见。

#### Scenario: 删除成功

- **WHEN** DELETE 一个存在的 taskId
- **THEN** 返回 204 无响应体；随后 GET 该 id 返回 404「任务不存在」，列表也不再包含它

#### Scenario: 重复删除

- **WHEN** 对已删除的 taskId 再次 DELETE
- **THEN** 返回 404「任务不存在」（删除不承诺幂等成功）
