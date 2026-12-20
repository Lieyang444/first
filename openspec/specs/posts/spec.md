# posts Specification

## Purpose

对外提供文章的读写能力：公开侧是无凭据的已发布文章列表与详情，认证侧是作者本人对文章的创建、整体替换与删除。本能力规定三件事——对外视图的恰键集与可空性（作者归属不对公开面泄露）、公开读面与认证写面各自的失败合流口径（哪几种成因必须不可区分）、以及前端经薄 BFF 消费该接口时承诺的透传与运行时校验边界。存储位于仓储端口之后，落在既有 `posts` 表上（V3 增量迁移扩列，ADR-0007 非 ORM 裁决）。

## Requirements

### Requirement: 文章对外视图为九键且不含作者标识

系统 SHALL 以固定九键的文章视图对外表达文章：`id`、`title`、`content`、`coverImage`、`tags`、`status`、`publishedAt`、`createdAt`、`updatedAt`，键名一律 camelCase。视图 MUST NOT 含 `authorId` 或任何等价的归属字段。`coverImage` SHALL 以"键必写出、值可为 `null`"的方式出现，MUST NOT 因值为 null 而省略该键。列表形状 SHALL 为 `{"items":[…]}`。

#### Scenario: 任何文章响应恰好九个键

- **WHEN** 列表或详情成功返回一篇文章
- **THEN** 该文章对象的键集合恰为 `id`、`title`、`content`、`coverImage`、`tags`、`status`、`publishedAt`、`createdAt`、`updatedAt` 九个，不含 `authorId`
- **AND** 一篇没有封面的文章里 `coverImage` 键仍在位、值为 `null`

#### Scenario: 列表为空时不是失败

- **WHEN** 库里没有任何已发布文章时请求 `GET /api/posts`
- **THEN** 返回 200 且响应体为 `{"items":[]}`，MUST NOT 返回 404 或 `{"items":null}`

### Requirement: 公开读面只暴露已发布文章

`GET /api/posts` 与 `GET /api/posts/{id}` SHALL NOT 要求任何凭据，且 SHALL 只暴露状态为 `published` 的文章。列表 SHALL 按 `publishedAt` 倒序返回。一篇仍是 `draft` 的文章在公开读面上的失败 SHALL 与"该文章不存在"合流为同一个 404，二者逐项不可区分。路径 `id` 的格式非法（非数字）SHALL 同样落入该 404，MUST NOT 为格式非法单独返回 400。

#### Scenario: 草稿详情与不存在同样 404

- **WHEN** 无凭据请求一篇存在但状态为 `draft` 的文章详情
- **THEN** 返回 404，响应体与"该 id 从未存在"逐键同形（`{"error":"文章不存在","postId":"<请求的 id>"}`）
- **AND** 调用方无法从状态码或响应体判断这一行是否真的存在

#### Scenario: 非法 id 不产生第四种失败

- **WHEN** 请求 `GET /api/posts/abc` 或 `GET /api/posts/99999999999999999999`
- **THEN** 返回与"文章不存在"完全相同的 404 形状，MUST NOT 返回 400 或 500

#### Scenario: limit 的取值与越界口径

- **WHEN** 请求 `GET /api/posts` 且带 `limit` 查询参数
- **THEN** 缺省为 20，取值域为 1 到 50 的整数；`limit` 非整数或越界 SHALL 返回 400 且体为 `{"errors":{"limit":<中文文案>}}`，MUST NOT 静默截断或夹紧到边界值

### Requirement: 创建文章时作者取自凭据且缺省为草稿

`POST /api/posts` SHALL 从 `Authorization` 凭据推出作者，MUST NOT 接受请求体声明的作者字段。请求体省略 `status` 时 SHALL 创建为 `draft`——省略一个字段 MUST NOT 直接得到"已发布"。全部字段校验 SHALL 先于写仓储，因此校验失败的请求 MUST NOT 留下任何半成品文章。成功 SHALL 返回 201 与完整文章视图。

#### Scenario: 省略 status 得到草稿

- **WHEN** 带有效凭据提交只含 `title` 与 `content` 的创建请求
- **THEN** 返回 201，视图里 `status` 为 `"draft"`、`coverImage` 为 `null`、`tags` 为 `[]`，且该文章此刻在公开读面上读不到（404）

#### Scenario: 未知状态值报字段错误而非被兜底

- **WHEN** 创建请求携带 `status` 为 `"Published"`、`"PUBLISHED"` 或任何 `draft`/`published` 之外的值
- **THEN** 返回 400 且体为 `{"errors":{"status":"文章状态只能是 draft 或 published"}}`，MUST NOT 大小写不敏感地接受，也 MUST NOT 静默读成 `draft`

### Requirement: 整体替换语义为请求体即新全集

`PUT /api/posts/{id}` SHALL 把请求体当作文章字段的新全集：请求体未出现的可选字段 SHALL 被清空（`coverImage` → `null`、`tags` → `[]`），MUST NOT 保留原值；`title` 与 `content` 缺失或为空白 SHALL 返回 400。请求体省略 `status` SHALL 视为"状态不变"而不是"回落草稿"。`publishedAt` SHALL 只在状态真的发生变化时刷新，对一篇已发布文章重复提交 `status=published` MUST NOT 改变其 `publishedAt`。成功 SHALL 返回 200 与**回读整行后**的视图。

#### Scenario: 省略可选字段即清空

- **WHEN** 对一篇带封面与三个标签的文章提交只含 `title` 与 `content` 的 PUT
- **THEN** 返回 200，新视图里 `coverImage` 为 `null`、`tags` 为 `[]`、`status` 与替换前相同、`publishedAt` 与替换前相同、`updatedAt` 已推进

#### Scenario: 状态未变化不刷新发布时间

- **WHEN** 对一篇 `publishedAt` 为 T 的已发布文章提交 `status=published` 的合法 PUT
- **THEN** 返回 200 且 `publishedAt` 仍为 T（反复 PUT 不构成把文章顶到榜单更前位置的手段）

#### Scenario: 状态真的翻转时才刷新

- **WHEN** 把一篇 `draft` 文章 PUT 成 `status=published`
- **THEN** 返回 200，`status` 为 `"published"` 且 `publishedAt` 刷新为本次写入时刻，此后该文章在公开读面可读

### Requirement: 删除为物理删除且不承诺幂等

`DELETE /api/posts/{id}` 成功 SHALL 返回 204 且无响应体。删除 SHALL 是物理删除，MUST NOT 以状态位标记代替。删一篇不存在的文章 SHALL 返回 404，MUST NOT 返回 204。

#### Scenario: 删除成功后再删同一 id

- **WHEN** 作者删除自己的文章成功后，用同一凭据再次对同一 id 发起 DELETE
- **THEN** 第二次返回 404 且体为 `{"error":"文章不存在","postId":"<id>"}`，MUST NOT 返回 204

#### Scenario: 成功响应无体

- **WHEN** 删除成功
- **THEN** 状态码为 204，响应体长度为 0

### Requirement: 写路径按"先认人、再认行、最后认归属"的顺序判定

对需要凭据的三条写端点，系统 SHALL 依次判定调用者身份（失败 401）、目标文章是否存在（失败 404）、存在者是否属于调用者（失败 403）。该顺序承重：MUST NOT 在凭据不可用时回答任何关于 `id` 是否存在的信息，也 MUST NOT 让不存在的 id 收到 403。凭据不可用的五种成因（无 `Authorization` 头、前缀非 `Bearer`、令牌为空、认证接缝未装配、令牌不存活）SHALL 合流为同一个 401，MUST NOT 在其中区分令牌不存在与令牌已失效。

#### Scenario: 无凭据时不回答存在性

- **WHEN** 不带任何凭据对一篇确实存在的文章发起 PUT 或 DELETE
- **THEN** 返回 401 且体为 `{"error":"UNAUTHENTICATED","detail":"缺少或无效的访问令牌"}`，MUST NOT 出现 403 或 404

#### Scenario: 有效凭据但文章属于他人

- **WHEN** 用户 B 用自己的凭据 PUT 或 DELETE 用户 A 的文章
- **THEN** 返回 403 且体为 `{"error":"FORBIDDEN","detail":"这篇文章不属于当前用户"}`

#### Scenario: 有效凭据但文章不存在

- **WHEN** 带有效凭据 PUT 或 DELETE 一个不存在的 id
- **THEN** 返回 404，MUST NOT 返回 403（否则 404 就成了"这篇文章存在"的可靠探针）

#### Scenario: 401 与 403 必须可区分

- **WHEN** 分别构造"没有凭据"与"凭据可用但不是作者"两种失败
- **THEN** 前者状态码 401、后者 403，`error` 值分别为 `UNAUTHENTICATED` 与 `FORBIDDEN`，客户端可据 401 触发重新登录而对 403 不重试

### Requirement: 字段校验以 Unicode 码点为度量且一次只报一个字段

系统 SHALL 按下列上限校验文章字段，长度一律以 **Unicode 码点**计数：`title` 去首尾空白后 2 到 120 码点；`content` 去首尾空白后非空且不超过 20000 码点；`coverImage` 可为 null 或空（均归一为 null），给了值则不超过 512 码点且必须以 `http://` 或 `https://` 开头且不含控制字符；`tags` 逐项去空白、丢弃空白项、按首次出现顺序去重后不超过 10 项、每项不超过 20 码点且不含控制字符，原始数组超过 1000 项直接判失败，`tags` 不是字符串数组或含非字符串项判失败。校验 SHALL 在遇到首个非法字段时即失败，因此 400 响应体的 `errors` 对象 SHALL 至多含一个键。请求体连 JSON 都解析不了 SHALL 走同一形状、字段名归为 `body`。

#### Scenario: 中英文混排按码点计量

- **WHEN** 标题含 emoji 或非 BMP 字符且其码点数为 120
- **THEN** 该标题判为合法；码点数为 121 时返回 400 且文案报出实际码点数

#### Scenario: 非法标签数组形状报字段错误

- **WHEN** 请求体的 `tags` 是字符串、对象，或数组里含数字元素
- **THEN** 返回 400 且体为 `{"errors":{"tags":<中文文案>}}`，MUST NOT 落框架默认错误体

#### Scenario: 不可解析的请求体不泄露内部结构

- **WHEN** 请求体不是合法 JSON 对象
- **THEN** 返回 400 且体为 `{"errors":{"body":"请求体不是可解析的 JSON 对象"}}`，MUST NOT 出现框架默认的 `timestamp`/`status`/`path` 五键体

### Requirement: 并发写入撞车与消失分开判

写路径的状态更新 SHALL 由一条带归属与状态闸门的 UPDATE 完成（无 `@Transactional` 包装、每条写路径恰好一条语句）。该语句影响 0 行时，系统 SHALL 回读该行以区分两种成因：行已不在 SHALL 返回 404，行仍在（说明状态被并发请求改掉）SHALL 返回 409 且体为 `{"error":"文章已被其他请求修改，请重新读取后再试","postId":"<id>"}`。

#### Scenario: 状态闸门被并发请求触发

- **WHEN** 两个 PUT 请求先后读到同一篇 `draft` 文章，第一个先把它改成 `published`，第二个随后以自己的快照提交
- **THEN** 第二个请求返回 409，`postId` 回显请求里的 id 且回显长度截断到 64 码点

### Requirement: 前端经薄 BFF 逐字节透传且不自造语义

前端 SHALL 经 `/api/posts` 与 `/api/posts/{id}` 两条薄 BFF 路由消费后端：上游的状态码与响应体 SHALL 逐字节透传，MUST NOT 由 BFF 发明后端没有的语义（包括不得在此判定"草稿 vs 不存在"）。请求头 SHALL 只搬运 `authorization` 一枚。上游不可达或超过 3000 毫秒未响应 SHALL 统一返回 502 且体为 `{"error":"backend unavailable"}`。动态段拼进上游路径前 SHALL 做 URL 编码。

#### Scenario: 后端拒绝原样到达浏览器

- **WHEN** 浏览器经前端 BFF 发起一次无凭据的创建请求
- **THEN** 前端路由返回后端给的 401 与 `{"error":"UNAUTHENTICATED",…}` 原文，状态码与响应体均未被改写，BFF 未自行判过期或自造 401

#### Scenario: 204 无体不被误报成链路失败

- **WHEN** 经 `/api/posts/{id}` 转发一次成功删除，上游返回 204 无体
- **THEN** 前端路由返回 204 且无响应体，MUST NOT 因给 204 挂空串而抛错并降级成 502

#### Scenario: 上游不可达时的兜底

- **WHEN** 后端未启动或超过 3000 毫秒未响应
- **THEN** 前端路由返回 502 且体为 `{"error":"backend unavailable"}`

### Requirement: 前端页面把上游 404 转为真 404 且渲染不放开原始 HTML

前端 SHALL 提供 `/posts` 列表页、`/posts/{id}` 详情页与 `/posts/create` 发布页三个路由，列表页 MUST NOT 占用站点根路径 `/`。详情页在收到上游 404 时 SHALL 渲染 404 状态码的页面；收到其它失败（非 2xx、不可达）时 SHALL 在页内呈现失败提示块而非 404。详情页与编辑器的 Markdown 渲染 SHALL NOT 启用"让原始 HTML 生效"的配置。表单提交失败时 SHALL NOT 渲染后端错误消息原文，只取 `errors` 的键名标注到对应字段。

#### Scenario: 上游 404 得到真 404

- **WHEN** 用户访问一篇不存在（或仍是草稿）的文章详情页
- **THEN** 页面以 404 状态码呈现"文章不存在"页面，而非 200 的软失败页

#### Scenario: 其它失败不冒充 404

- **WHEN** 详情页取数时上游返回 500 或链路不可达
- **THEN** 页面呈现服务不可用类提示块，状态码不是 404

#### Scenario: 用户正文里的 HTML 不生效

- **WHEN** 文章正文含 `<img onerror=…>` 或 `<script>` 一类的原始 HTML
- **THEN** 渲染侧把它当作文本呈现，MUST NOT 产生可执行节点；后端错误文案也不作为 HTML 注入页面

### Requirement: 取值封闭性归应用层且 schema 只做增量扩列

文章状态取值域 SHALL 由应用层封闭为 `draft` 与 `published` 两值，数据库层 MUST NOT 依赖 CHECK 或外键来保证这一点。承载文章的 schema 变更 SHALL 是只增列、只增索引的增量迁移，MUST NOT 破坏既有占位行按默认值插入的能力。库内出现应用层未知的环境状态值时 SHALL 抛出异常暴露，MUST NOT 静默兜底成任一已知状态。

#### Scenario: 绕过应用写坏库内状态值时暴露而非静默

- **WHEN** 有人绕过应用直接把某行 `posts.status` 改成 `"archived"`，随后读取该行
- **THEN** 读取路径抛出异常暴露这一事实，MUST NOT 被静默读成 `draft`（表现为永久不可见且无诊断信息）或 `published`（表现为泄露未审内容）

### Requirement: 已发布文章列表可按作者定位符过滤

系统 SHALL 支持 `GET /api/posts` 接受可选查询参数 `author`，其值域为 `user_profile.handle`，命中时只返回该作者的已发布文章，且分页、排序与响应形状 MUST 与不带该参数时逐字一致。本端点 MUST NOT 校验 `author` 的形态，MUST NOT 因 `author` 无匹配而返回 404 或 400——无匹配（含形态根本不符合定位符形态的取值）一律返回 200 与空 `items`。作者过滤 MUST 复用既有「已发布」可见性判定，MUST NOT 另立一套可见性规则。

#### Scenario: 按作者过滤只出该作者的已发布文章

- **WHEN** 以某个存在作者的 handle 请求 `GET /api/posts?author=<handle>`
- **THEN** 响应 200，`items` 全部属于该作者且均为已发布，`nextCursor`、`offset`、`sort` 等分页字段口径与不带 `author` 时逐字相同

#### Scenario: 无匹配返回空集合而非 404

- **WHEN** `author` 的值在库内没有对应作者，或其形态根本不符合定位符形态
- **THEN** 响应 200 且 `items` 为空数组，MUST NOT 出现 404 或 400；该行为与该端点既有口径「无数据时 `items` 为空数组，不是 404」一致

#### Scenario: 作者过滤不改变既有参数校验顺序

- **WHEN** 携带 `author` 的同时给出越界的 `pageSize`，或让 `cursor` 与 `offset` 同时出现
- **THEN** 400 仍按 `pageSize` → `sort` → 模式判定 的既有顺序一次只报一个字段；`author` 不参与该顺序、不新增归字段、也不新增错误码
