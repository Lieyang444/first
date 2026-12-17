# posts

## REMOVED Requirements

### Requirement: 文章对外视图为九键且不含作者标识

**Reason**：本变更把列表 items 从九键文章视图换成十二键摘要视图，"任何文章响应恰好九个键"这条 scenario 的标题本身就是旧形状的断言，保留它会与新增的摘要键集直接矛盾。

**Migration**：由本文件 ADDED 的「文章对外视图分详情九键与列表十二键摘要」完整接替，其中"不含 `authorId`"与"`coverImage` 键必写出、值可为 `null`"两条约束逐字保留、语义不变；详情页出参键集逐字不变。

### Requirement: 公开读面只暴露已发布文章

**Reason**：该 Requirement 的正文规定"列表 SHALL 按 `publishedAt` 倒序返回"，且它有一条 scenario 的标题就是"limit 的取值与越界口径"（1..50）。本变更把缺序键改为 `createdAt`（可空列不能做游标，见 design D-8）并以 `pageSize`（1..100）取代 `limit`，两处都与该正文/场景标题直接冲突，无法在同一标题下自圆。

**Migration**：由本文件 ADDED 的「公开读面只暴露已发布文章并按两种模式分页」完整接替，其中"草稿与不存在合流为同一个不可区分的 404"与"路径 id 格式非法也落入该 404、不产生第四种失败"两条判定逐字保留、语义不变。

## ADDED Requirements

### Requirement: 文章对外视图分详情九键与列表十二键摘要

系统 SHALL 以两套视图对外表达文章：详情、创建与更新用九键文章视图（`id`、`title`、`content`、`coverImage`、`tags`、`status`、`publishedAt`、`createdAt`、`updatedAt`）；列表用同九键在前、追加 `commentCount`、`upVoteCount`、`bookmarkCount` 三键的摘要视图。两套视图键名一律 camelCase，MUST NOT 含 `authorId` 或任何等价归属字段。`coverImage` SHALL 以"键必写出、值可为 `null`"出现，MUST NOT 因值为 null 而省略该键。列表外壳 SHALL 为 `{items, offset, pageSize, total, nextCursor}` 五键。

#### Scenario: 详情出参仍是九个键

- **WHEN** 详情、创建或更新成功返回一篇文章
- **THEN** 该文章对象的键集合恰为 `id`、`title`、`content`、`coverImage`、`tags`、`status`、`publishedAt`、`createdAt`、`updatedAt` 九个，不含 `authorId`，也不含任何计数键
- **AND** 一篇没有封面的文章里 `coverImage` 键仍在位、值为 `null`

#### Scenario: 列表摘要出参是十二个键

- **WHEN** `GET /api/posts` 成功返回一篇文章
- **THEN** 该文章对象的键集合恰为上述九键加 `commentCount`、`upVoteCount`、`bookmarkCount` 共十二个，前九键的相对次序与详情视图逐字相同
- **AND** 没有任何互动的一篇文章里三个计数键仍在位、值为 `0`（MUST NOT 为 `null`、MUST NOT 省略键）

#### Scenario: 列表为空时不是失败

- **WHEN** 库里没有任何已发布文章时请求 `GET /api/posts`
- **THEN** 返回 200 且 `items` 为空数组，外壳五键全部在位，MUST NOT 返回 404 或 `{"items":null}`

### Requirement: 公开读面只暴露已发布文章并按两种模式分页

`GET /api/posts` 与 `GET /api/posts/{id}` SHALL NOT 要求任何凭据，且 SHALL 只暴露状态为 `published` 的文章。列表缺省 SHALL 按 `createdAt` 倒序返回，同一时刻以 `id` 倒序破并列。一篇仍是 `draft` 的文章在公开读面上的失败 SHALL 与"该文章不存在"合流为同一个 404，二者逐项不可区分。路径 `id` 的格式非法（非数字）SHALL 同样落入该 404，MUST NOT 为格式非法单独返回 400。旧的 `limit` 查询参数 SHALL 退役，服务端 MUST NOT 读取它、MUST NOT 为它保留任何分支。

#### Scenario: 草稿详情与不存在同样 404

- **WHEN** 无凭据请求一篇存在但状态为 `draft` 的文章详情
- **THEN** 返回 404，响应体与"该 id 从未存在"逐键同形（`{"error":"文章不存在","postId":"<请求的 id>"}`）
- **AND** 调用方无法从状态码或响应体判断这一行是否真的存在

#### Scenario: 非法 id 不产生第四种失败

- **WHEN** 请求 `GET /api/posts/abc` 或 `GET /api/posts/99999999999999999999`
- **THEN** 返回与"文章不存在"完全相同的 404 形状，MUST NOT 返回 400 或 500

#### Scenario: 缺序按创建时刻而非发布时刻

- **WHEN** 库里有一篇"三天前创建、一分钟前才发布"的文章与一篇"一分钟前创建并立即发布"的文章
- **THEN** 缺序列表把后者排在前者之前（排序键是 `createdAt`，`publishedAt` 不参与缺序）
- **AND** 该行为是用户可见的变更：列表语义从"最新发布的文章"变为"最新创建的文章"

#### Scenario: limit 退役后不再影响结果

- **WHEN** 请求带 `limit=1`（一个退役前的合法值）
- **THEN** 该参数被忽略，`items` 的大小由 `pageSize` 的缺省值决定（20，受实际总数限制），MUST NOT 返回 400、MUST NOT 按 1 截断

### Requirement: 列表分页的两种模式互斥且游标不透明

`GET /api/posts` SHALL 支持偏移模式（`offset` 缺省 `0`、下限 `0`；`pageSize` 缺省 `20`、取值 `1` 到 `100`）与游标模式（`cursor` 加 `pageSize`）。`cursor` 与 `offset` 同时提供 SHALL 返回 400 且体为 `{"errors":{"cursor":<中文文案>}}`。`cursor` SHALL 是服务端编码的不透明值，其内部形状不属对外契约；格式非法 SHALL 返回 400，MUST NOT 回落首页、MUST NOT 返回 500。`nextCursor` SHALL 只在缺序（按创建时刻排序）下可能为非 null，且仅当存在下一页；按计数排序时 SHALL 恒为 `null`，即使仍有下一页。

#### Scenario: 同时给游标和偏移是请求错误而不是"游标优先"

- **WHEN** 请求同时带 `cursor` 与 `offset`
- **THEN** 返回 400 且体为 `{"errors":{"cursor":…}}`，MUST NOT 静默按其中一种模式返回数据

#### Scenario: 坏游标不被兜底成首页

- **WHEN** `cursor` 不是合法的不透明值（非 base64url、缺分隔符、分量非数字、时刻越界）
- **THEN** 返回 400 且体为 `{"errors":{"cursor":…}}`，MUST NOT 返回首页数据（那会让客户端以为自己翻到了第一页之后的位置）

#### Scenario: 可缺席的一侧输出 null 而不是省键

- **WHEN** 以游标模式请求一页
- **THEN** 外壳里 `offset` 键仍在位、值为 `null`
- **AND** 当本页已是最后一页时 `nextCursor` 值为 `null` 而 `items` 仍正常返回，MUST NOT 为此多返回一个 404 或省略 `nextCursor` 键

#### Scenario: pageSize 越界与非整数

- **WHEN** `pageSize` 为 `0`、`101`、`abc` 或 `2.5`
- **THEN** 返回 400 且体为 `{"errors":{"pageSize":<中文文案>}}`，MUST NOT 静默夹紧到边界值或回落缺省 20

#### Scenario: 按计数排序时不给一个用了就会失败的游标

- **WHEN** `sort=upVoteCount` 且本页之后按 `total` 还有下一页
- **THEN** `nextCursor` 为 `null`（该排序下游标不可用，给出非 null 值等于给调用方一个必然 400 的输入）
- **AND** "还有没有下一页"在该模式下由消费侧已读条数与 `total` 比较得出，`total` 仍照常给出

### Requirement: 列表按游标翻页不重不漏

游标 SHALL 编码"排序键值加破并列 id"这一对分量，MUST NOT 只编码排序键。同一份不变的数据上，从首页逐页翻到底所得的文章 id 序列 SHALL 与一次性取出全部文章时的缺序序列逐位相同。

#### Scenario: 并列时刻跨页时不丢行

- **WHEN** 有十篇文章共用同一个 `created_at` 时刻，`pageSize` 为 3，用游标逐页翻到底
- **THEN** 十篇各出现恰好一次、顺序与缺序一致，MUST NOT 出现某篇被跳过或重复出现

#### Scenario: 翻页过程与全量单次读取同序

- **WHEN** 数据不变，分别用游标逐页取完与单次大 `pageSize` 取一次
- **THEN** 两条路径得到的 id 序列逐位相同

### Requirement: 列表排序取值封闭为三个标记且方向固定倒序

`sort` 查询参数 SHALL 只接受 `createdAt`（缺省）、`upVoteCount`、`commentCount` 三个逐字标记，方向一律倒序，MUST NOT 提供方向参数。表外值 SHALL 返回 400 且体为 `{"errors":{"sort":<中文文案>}}`，大小写变体 SHALL 视为表外值，MUST NOT 回落缺省。排序键 MUST NOT 由请求原文拼进 SQL。

#### Scenario: 大小写变体不被宽容

- **WHEN** `sort` 为 `CreatedAt` 或 `UPVOTECOUNT`
- **THEN** 返回 400 且体为 `{"errors":{"sort":…}}`，MUST NOT 大小写不敏感地接受

#### Scenario: 未开放的排序键是错误而不是缺省

- **WHEN** `sort` 为 `bookmarkCount`（本单元未开放的排序键）
- **THEN** 返回 400，MUST NOT 静默回落成 `createdAt`（静默回落会让调用方以为自己按收藏数排了序）

#### Scenario: 按计数排序只走偏移模式

- **WHEN** `sort` 为 `upVoteCount` 或 `commentCount` 且请求带 `cursor`
- **THEN** 返回 400 且体为 `{"errors":{"cursor":…}}`，文案点名游标目前只支持 `sort=createdAt`

### Requirement: 列表摘要三计数与整页文章同句产出

`commentCount` SHALL 计该文章下 `deleted_at IS NULL` 的评论行数（顶层与回复都计）；`upVoteCount` SHALL 计 `vote_value = 1` 的投票行数、不含反对票；`bookmarkCount` SHALL 计收藏行数。三个计数 SHALL 与整页文章在同一条 SQL 语句内产出，MUST NOT 由服务层逐条文章往返取数。`commentCount` 与评论域的 `replyCount`、评论分页 `total`（两者在册口径为含软删）口径不同是有意的。本能力 MUST NOT 写入或读取 `posts.reply_count`。

#### Scenario: 软删评论不为文章招揽点击

- **WHEN** 一篇文章有 3 条可见评论与 1 条作者已删除的评论
- **THEN** 列表摘要里 `commentCount` 为 `3`
- **AND** 同一篇文章的评论分页响应里 `total` 为 `4`（含软删，与同请求的 `items` 同谓词）——两个数字不同是各自口径的正确结果

#### Scenario: 反对票不计入赞同数

- **WHEN** 一篇文章有 2 张赞同票与 5 张反对票
- **THEN** 列表摘要里 `upVoteCount` 为 `2`（不是 `7`、不是 `-3`）

#### Scenario: 取数不随页大小线性增长

- **WHEN** 请求 `pageSize=100` 的一页
- **THEN** 服务层为这一页发出的取数语句数不随页内文章数增长（MUST NOT 出现"每条文章一次计数"的往返），且三个计数与文章成员出自同一条语句

### Requirement: 列表卡片展示三个互动计数并按零值口径取舍

帖子列表的每张卡片 SHALL 展示赞同数、评论数与收藏数。三者的图标 SHALL 是纯装饰、MUST NOT 进入辅助技术播报。赞同数或评论数为 `0` 时 SHALL 照实显示 `0`；收藏数为 `0` 时 SHALL 不渲染该项。大于 `999` 的计数 SHALL 以**向下取整**的一位小数 `k` 形式呈现。计数文案 SHALL 来自站点文案清单，MUST NOT 硬编码在组件内。

#### Scenario: 三个计数全为零时只有两项出现

- **WHEN** 一篇文章的赞同数、评论数与收藏数都是 `0`
- **THEN** 卡片上出现赞同项与评论项、值显示为 `0`（"还没有讨论"是读者要看到的否定答案）
- **AND** 收藏项整项不出现（新文章收藏为零是常态，不是一个信号）

#### Scenario: 缩写向下取整而不是四舍五入

- **WHEN** 计数为 `1234`、`1999`、`1000` 或 `999`
- **THEN** 呈现为 `1.2k`、`1.9k`、`1k`、`999`——`1999` MUST NOT 呈现为 `2k`，`999` MUST NOT 进入缩写
- **AND** 同一篇文章在同一环境下始终得到同一个字符串（呈现不随运行环境的语言或区域设置而变）

#### Scenario: 图标不产生播报

- **WHEN** 辅助技术读取一张卡片的互动计数行
- **THEN** 只播报数字与其含义，MUST NOT 播报图标本身

### Requirement: 列表向下续拉至末尾，失败即收敛

帖子列表 SHALL 在读者滚动到接近列表底部时自动续拉下一页，MUST NOT 提供翻页按钮。每次续拉 MUST 使用与当前排序一致的分页模式（`createdAt` 用游标、按计数排序用偏移），MUST NOT 在一次续拉请求里同时带 `cursor` 与 `offset`。已展示集合 SHALL 按文章 id 去重。续拉失败 SHALL 只给出**一条**提示并停止自动续拉，且 MUST 保留一个由读者主动触发的重试入口。

#### Scenario: 滚动到底取到全部文章且不重复

- **WHEN** 库里有超过一页的文章，读者从首屏一路滚动到底
- **THEN** 每篇文章各出现恰好一次，顺序与所选排序一致，MUST NOT 出现重复卡片或跳过某篇

#### Scenario: 按计数排序时续拉不会自找 400

- **WHEN** 当前排序是按赞同数或按评论数，读者滚动到列表底部
- **THEN** 续拉请求带偏移量、MUST NOT 带游标，因此 MUST NOT 触发服务端"游标只支持 `createdAt`"的 400

#### Scenario: 续拉失败不变成请求风暴

- **WHEN** 某次续拉请求失败且失败提示停留在视口内
- **THEN** 页面上只有一条提示，且不再自动发起后续请求（读者主动重试前 MUST NOT 反复请求）

#### Scenario: 缺少滚动观测能力时首屏不受影响

- **WHEN** 运行环境不提供滚动可见性观测能力
- **THEN** 首屏文章列表照常完整渲染、不报错，MUST NOT 因为增强不可用而什么都不显示

### Requirement: 排序有三个链接入口，切换即重置列表

帖子列表页 SHALL 提供最新、最热、最多讨论三个排序入口，分别请求 `createdAt`、`upVoteCount`、`commentCount`。入口 SHALL 是链接而非按钮，使切换可分享、可后退、且在脚本不可用时仍可用；当前排序项 SHALL 以 `aria-current="page"` 标明，MUST NOT 冒充需要方向键焦点模型的选项卡语义。入口文案 SHALL 来自站点文案清单。地址栏中的排序值不在三者之内时 SHALL 渲染缺序列表——该口径与服务端对同一非法值返回 400 并存且都正确。切换排序 SHALL 丢弃此前已累积的页并重新从第一页加载。

#### Scenario: 切换排序清空并重新加载

- **WHEN** 读者在"最新"下已滚动加载了五页，随后切到"最热"
- **THEN** 列表内容整体换成按赞同数排序的结果且只含第一页，此前累积的五页 MUST NOT 残留在列表里

#### Scenario: 地址栏里的陌生排序渲染缺序而不是错误页

- **WHEN** 有人手工把地址改成 `?sort=random` 并打开本页
- **THEN** 页面渲染缺序（最新）列表，MUST NOT 整页报错（地址栏是读者可手改的外部输入，本页要给的是一页可用内容）
- **AND** 服务端对 `sort=random` 仍返回 400，两者不冲突：API 调用方需要明确的失败，读者需要可用的页面

#### Scenario: 三个入口是可导航的链接

- **WHEN** 检查三个排序入口
- **THEN** 三者各自指向带对应排序标记的地址、当前项带 `aria-current="page"`，MUST NOT 出现选项卡角色或其要求的方向键交互
