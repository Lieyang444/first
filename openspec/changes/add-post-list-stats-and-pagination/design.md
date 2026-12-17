# Design

本设计的三条硬事实来自 3307 活库（MySQL 8.4.13，`sql_mode` 含 `ONLY_FULL_GROUP_BY`）与测试运行库（H2 2.5.252，`MODE=MySQL;DATABASE_TO_LOWER=TRUE`）的实测，2026-12-17 采集，产物在 `/tmp/v5probe-*.sql|sh`。它们不是推测，落到实现时 MUST NOT 凭直觉改写。

- **事实 1**：`WHERE (created_at, id) < (?, ?)` 这类行构造器比较在 MySQL 8 上**语法可用、结果正确，但不被范围优化**。给它 `(created_at, id)` 索引后 `EXPLAIN` 是 `type=index` + `Backward index scan; Using index`（谓词留在 attached_condition），`EXPLAIN ANALYZE` 显示深游标仍扫 200 行、与 `LIMIT 5 OFFSET 195` 同量级；`FORCE INDEX` 也救不回来。写成展开式 `created_at < ? OR (created_at = ? AND id < ?)` 才拿到 `Covering index range scan … reverse`、只扫 2 行。
- **事实 2**：把 `LEFT JOIN post_vote` 与 `LEFT JOIN post_comment` 摊进同一个 `GROUP BY p.id`，扇出会**同时虚高两个计数**（实测 post 2 的评论数 2 → 4、post 5 的 `SUM(vote_value)` -1 → -2）。`COUNT(DISTINCT c.id)` 只救得回计数，`SUM(DISTINCT v.vote_value)` **不是合法修法**（post 5 得 -1 纯属巧合，post 2 得 0）。
- **事实 3**：`ORDER BY` 一个相关标量子查询时，MySQL **不对 ORDER BY 里的那份子查询与投影里的那份去重**（实测 `loops=200` 对 `loops=8`），且 `LIMIT` 不会收窄聚合——按聚合排序的代价恒为"全部已发布行 × 每行一次计数"。

## D-1 列表摘要用独立 record，不给 `PostView` 加键

列表 items 换成新的 `PostViews.PostSummaryView`（`PostView` 九键原序 + `commentCount`/`upVoteCount`/`bookmarkCount`，共十二键，平铺不嵌套）。`PostView` 一字不动。

两个备选都被否决。**扩 `PostView`**：详情、创建、更新三处出参与列表共用同一个 record，加键等于把三计数一并塞进详情页——而详情页已经从 `/vote`、`/bookmark`、`/comments` 三个端点读到同一批事实，于是同一个数字在同一页上有两处真值、两条可能互相过期的路径。这是最贵的那种"顺手"。**嵌套视图**（`{post:{…}, commentCount:…}`）：改的是消费者要摊平一层的读取形状，收益为零。

平铺十二键的代价是字段清单在两个 record 里重复九行。这是可接受的重复：两份视图各自的键集是各自端点的对外承诺，一个端点的键变了不该让另一个跟着红。类注须写明这一点。

`PostViewKeySetTest` 的改动是本单元**主动开的契约变更**，与"放宽判据消红"的区分要说清：`:95`（列表外壳）从 `["items"]` 改为五键、`:98`（列表 items 元素）从九键改为十二键，两处都是**换更强的断言**（键更多、且逐个逐字比），不是放松；`:106`/`:118`/`:134` 三处详情与 PUT 的 `assertNineKeys` MUST NOT 动——它们是"详情未被动扩面"的正证。

## D-2 三个计数的口径，以及为什么 `commentCount` 与 `replyCount` 必须不同

- `commentCount`：某篇文章下 `deleted_at IS NULL` 的评论行数，**顶层与回复都算**——读者眼里的"N 条评论"包含回复。
- `upVoteCount`：`post_vote` 里 `vote_value = 1` 的行数，**不含反对票**，与详情页 `VoteStateView.upCount` 同一事实。
- `bookmarkCount`：`post_bookmark` 的行数。
- 三个值类型是 `long`（JSON number），MUST NOT 用 `int`。

`commentCount` 会是从 `deleted_at IS NULL` 派生的**第一个对外计数**。同域在册的另外三个计数口径是**含软删**的（`PostCommentRepository.java:56`「顶层评论总数（含软删节点）」、`:75`、`:78`、`JdbcPostCommentRepository.java:119`「刻意不带 `deleted_at` 条件」），理由也写在册上：`total` 与 `items` 谓词不一致会出现"总数 5、翻完只见 4 条"。两个口径不矛盾，因为它们回答两个不同的问题：评论分页的 `total` 回答"这一楼有几层"，必须与同请求里的 `items` 同谓词，否则翻页对不上；列表的 `commentCount` 回答"这篇有人在说的内容有多少条"，一条被作者删掉的评论不该再为这篇文章招揽点击。实现 MUST NOT 为了"看起来一致"把任一侧改成另一侧的口径，也 MUST NOT 复用 `replyCountsByParentIds`（`:148-162`）——那句 SQL 没有 `deleted_at` 条件，复用即错。

键名与 `VoteStateView.upCount` 并存（一个域里 `upCount` 与 `upVoteCount` 指同一事实）是有意的，规则要说得出口：`VoteStateView` 里的 `{upCount, downCount, myVote}` 是**一次投票的两臂加我自己的票**，`up`/`down` 是一对；摘要里的 `{commentCount, upVoteCount, bookmarkCount}` 是**三张表各自的行数**，命名统一为 `<资源>Count`。摘要是三键并列所以必须自说明（`upCount` 孤立出现在三个计数中间会被读成"某个 count"），而投票态是成对出现所以 `up`/`down` 足够。登记 backlog：若日后单篇端点与列表端点的键名要统一，走独立的契约变更单元。

## D-3 一次成句：相关标量子查询，禁止双 LEFT JOIN 摊平

列表 SQL 的投影里挂三个相关标量子查询（照 `(SELECT COUNT(*) FROM post_comment c WHERE c.post_id = p.id AND c.deleted_at IS NULL)` 的形态），排序按聚合时也 `ORDER BY` 同一表达式。一次往返出整页文章加三个计数。

否决"先取一页 id、再对三张表各做一次 `WHERE post_id IN (...) GROUP BY post_id` 批量补计数"：那个形态在**默认 `createdAt` 排序**下成立，但**按计数排序**时不成立——计数不在主查询里，就没法在 SQL 层排出来，只能在内存里排，而在内存里排必须先取出满足谓词的**全部**文章再排，`LIMIT` 失效。一个端点里的两种排序走两条读路径还会带来另一种风险：两条路径的 tie-break 或谓词写歪一点，同一页在两种排序下会给出不同的成员。所以只留一条读路径。

**禁止**把 `post_vote` 与 `post_comment` 两个 `LEFT JOIN` 摊进同一个 `GROUP BY`——事实 2 是实测过的错，不是风格偏好。如果日后要换形态，只能是**预聚合派生表**（`LEFT JOIN (SELECT post_id, COUNT(*) … GROUP BY post_id) c ON …`，实测给出同一顺序且规避扇出），MUST NOT 用 `COUNT(DISTINCT …)` 打补丁。

按聚合排序的代价是结构性的（事实 3），本单元如实登记：`ORDER BY` 计数 = 全部已发布行 × 每行一次计数。当前量级可接受；计数器物化列（`posts.reply_count` 那一族）另立单元裁决，本单元 MUST NOT 写那一列。

批量聚合的手法在仓内已有先例可抄其 `placeholders(int)` 手法（`JdbcPostCommentRepository.java:181-186`：定长占位符串、值一律走绑定），但本形态用不到它——标量子查询的绑定是 `p.id` 相关引用，没有 `IN` 列表。

`COUNT(CASE WHEN vote_value = 1 THEN 1 END)` 这类可移植写法纪律仍适用（`JdbcPostVoteRepository.java:80-92` 类注实测：`SUM(vote_value = 1)` 是 MySQL 的布尔乘法写法，H2 不认）。本形态用 `COUNT(*)` 配 `WHERE vote_value = 1` 的子查询谓词，天然绕开这个分叉，但 MUST NOT 改成 `SUM(vote_value = 1)`。

## D-4 游标是 `(created_at, id)` 的不透明编码，谓词写展开式

游标锚点是 `(created_at, id)`：`created_at` 是 `NOT NULL`（D-8），`id` 破并列（实测 10 篇共用同一时刻下，只用 `created_at` 会漏或重）。编码是 base64url(`"<epochMilli>:<id>"`)，对客户端**不透明**——客户端不该知道也不必知道游标里是什么，把 `(时间, id)` 的形状暴露出去等于把"你可以自己造游标、也可以拿别的接口的 id 拼一个"这件事写进契约。

谓词 MUST 写展开式 `(p.created_at < ? OR (p.created_at = ? AND p.id < ?))`，MUST NOT 写 `(created_at, id) < (?, ?)`。这是事实 1 的直接结论，且理由不是性能优化而是**语义可达性**：展开式才有 index range seek，行构造器式在 MySQL 上等价于"扫过游标之上的所有行"，那正是键集分页要解决的问题本身。两库对展开式的行为一致（H2 侧实测同样吃到索引 + `index sorted`）。

排序方向是 `createdAt DESC`，所以游标谓词是"更小"；`id` 的 tie-break 方向与主键同向（`DESC`）。三键排序（如 `upVoteCount DESC`）的游标要带第三个分量吗——不带。本单元的游标**只服务 `createdAt` 排序**：`sort` 为 `upVoteCount`/`commentCount` 时 MUST NOT 接受 `cursor`，回 400 字段错（`{"errors":{"cursor":…}}`，文案点名"cursor 目前只支持 sort=createdAt"）。备选是 `(计数, id)` 复合游标，但计数会随新投票移动，翻页时同一篇文章会在页间跳来跳去——那不是分页 bug 而是聚合排序游标的固有行为，把这种语义在首版就端出去是给未来的自己埋雷。按计数排序走 offset 模式，明确登记。

游标编码的**实测偏离（2026-12-17，已接受）**：实现落为 `"v1." + base64url("<epochMilli>:<id>")`，多一个 `v1.` 前缀。原句"纯 base64url"做不到它自己要求的性质——无填充的 base64url 串同时是合法的填充 base64，`Zm9v` 会被解码器成功解成 `foo`，于是解码器分不出"这串是畸形"和"这串是另一份合法载荷"，坏游标的 400 判据就写不出来。加一个字母前缀把编码从 base64 的字母表里摘出来，是唯一不需要重写校验的做法。游标对外仍不透明（前缀属内部形状，spec 未承诺），编码 MUST NOT 被任何消费侧解析。

游标解码失败（非 base64、缺分隔符、非数字、epochMilli 越界）MUST 回 400 字段错 `{"errors":{"cursor":…}}`，MUST NOT 回落第一页，也 MUST NOT 回 500。档位取 400 而非 422：`PostRules.java:170-172` 在册理由是"同一个域内的一致性优先于跨域的一致性"。

## D-5 信封五键恒在，两种模式互斥

`PostListPageView {items, offset, pageSize, total, nextCursor}`。

五键**恒在**，缺席的一侧输出 `null`：游标模式下 `offset` 为 `null`；偏移模式下 `nextCursor` 也可能是 `null`（本页就是末页时）。

**偏移模式的 `nextCursor` 恒为 `null`（补锁）**。D-4 已定游标只服务 `createdAt`，那么 `sort` 为 `upVoteCount`/`commentCount` 时服务端给出一个**非 null 但用了就 400** 的游标，是明知消费者用了必错还给它——那是把契约的坑留给对方。所以：`sort=createdAt` 时按"多取一行"给值或 `null`；其余两个排序**恒 `null`**，即使 `total` 表明还有下一页。"还有没有下一页"在那个模式下由**消费侧已读条数**与 `total` 比较回答（见 D-14，那里还写明为什么 MUST NOT 用响应回显的 `offset` 去算）。spec 里"`nextCursor` SHALL 仅当存在下一页时为非 null"是**必要条件而不是充分条件**，这条补锁不与之冲突，但 §1.2/§1.5 的用例 MUST 按"计数排序下恒 null"写，MUST NOT 写成"还有下一页时非 null"。这是 `.codebuddy/rules/api-conventions.md:39`（"可空字段照常输出 null 不省略键"）的直接适用，也让前端可以无条件读键。刻意**不引入** `hasNext`：`nextCursor` 为 `null` 就是"没有下一页"，两个键表达一件事迟早分叉。这与 `CommentViews.java:60-62` 的"不引入无人消费的键"是同一条纪律的两次应用，不冲突。

`nextCursor` 由"多取一行"判定：SQL 取 `pageSize + 1` 行，够 `pageSize + 1` 就裁到 `pageSize` 并给 cursor，不够就 `null`。这比再跑一次 `COUNT(*)` 便宜，且判定的就是"还有没有下一行"这件事本身。`total` 是另一件事（满足谓词的总行数），仍单独 `COUNT(*)`，两种模式都给。

**`cursor` 与 `offset` 同时出现 → 400**，体 `{"errors":{"cursor":…}}`，文案点名两者不可同时提供。否决的两个备选：cursor 静默胜出（调用方以为自己请求第 3 页、实际拿到游标续拉的一页，是最难查的那类错）；`offset` 静默被忽略（同上）。`PostRules` 的既有纪律是"遇首个非法字段即抛、一次只报一个字段"，本单元沿用。

## D-6 `limit` 退役，`pageSize` 是唯一的页大小参数名

请求参数：`pageSize`（缺省 20，1..100）、`offset`（缺省 0，≥0）、`cursor`、`sort`。响应 `pageSize` 回显请求值（缺省时回显 20），`offset` 回显请求值或 `null`。

不给退役的 `limit` 留同名别名。posts 列表从未上线、契约从未被外部消费者读过（`contracts/posts.openapi.yaml` 连 sha 锁都没有，唯一读者是 `posts-contract.test.ts:12`），全仓唯一消费者是本仓前端；一个永久别名的收益是零，代价是"两个名字指同一件事，哪个生效要读代码才知道"。`PostRules.LIMIT_MIN/MAX/DEFAULT` 改名为 `PAGE_SIZE_MIN/MAX/DEFAULT` 并把上界从 50 放宽到 100——注意 `PostCommentRules.PAGE_SIZE_*`（上界仍是 50）与它是**两套独立常量**，`PostRules.java:40` 的注释说"两者刻意独立"这条仍成立，MUST NOT 合并成一个共享常量。

为什么用 `pageSize` 而不是与评论域同名的 `size`：评论域的信封是 `{items, page, size, total}`，那是**按页号跳页**的语义；本单元的偏移模式是**按偏移量续拉**，请求键 `offset` 与响应键 `offset` 一一对应，`pageSize` 与 `pageSize` 一一对应。两套信封的键名各按各自的语义走，登记在册跨域不一致（backlog：评论域契约下次被打开时一并裁决是否统一）。

## D-7 排序取值封闭：入参 → 枚举 → 编译期 SQL 常量

仓内**零先例**（全仓 `ORDER BY` 都是字面量常量：`JdbcPostRepository.java:106`、`JdbcPostCommentRepository` 的 `ORDER_ASC`、`JdbcRankingQueryRepository.java:49/58`、`AuthAuditRecorder.java:116`）。这既意味着没有可抄的范式，也意味着 MUST NOT 发明一个"可扩展的排序注册表"——那等于为未来可能的第三个排序值先付抽象税，且给字符串拼接留了口子。

形态：`PostListSort` 枚举，三个值各持有一个 `static final String` SQL 片段常量，`fromWire(String)` 只认三个逐字标记（MUST NOT 大小写不敏感，与 `PostRules` 里 `status` 的在册口径同族：`"Published"` 不认），表外值抛 `PostFieldException("sort", …)` → 400。Controller 侧以原始 `String` 接收（手法照 `PostService.java:50-52`：交给 Spring 绑定会让框架决定错误体文案）。SQL 拼接处只允许拼枚举持有的常量，MUST NOT 拼入参原文。

方向不提供参数：三个排序值都是 `DESC`，没有需求要 `ASC`。加一个 `direction` 参数就是加一倍的状态组合与一倍要守的断言，而它今天无人消费。

## D-8 默认排序键从 `published_at` 改为 `created_at`

`PostRepository.java:27` 的端口注与 `JdbcPostRepository.java:106` 的 SQL 都按 `published_at DESC` 排。改为 `created_at DESC, id DESC`。

真正的理由不是"需求点名了 `createdAt`"，而是 D-4：可空列不能做游标。`publishedAt` 在契约里可空（`PostViews.java` 的 `publishedAt` 组件、`contracts/posts.openapi.yaml` 的 `required` 不含它、`posts-contract.test.ts:68-69` 钉住"必填即违例"）。如果排序键和游标键分家（按 `published_at` 排、按 `created_at` 游标），游标谓词筛的和排序依据的不是同一列，页与页之间会既漏又重——那比"排序键可空"更糟。`COALESCE(published_at, created_at)` 被否：表达式不能直接被现有索引服务，等于放弃索引化键集。

语义变化要说清：草稿转已发布时 `published_at` 刷新、`created_at` 不变，所以"先写后发"的老文章在新排序下会排在按新写就发布的文章之后。这是可接受的（列表变成"最新文章"而不是"最新发布的文章"），但属用户可见行为变更，MUST 在 spec delta 的 MODIFIED scenario 里写明，MUST NOT 悄悄改。

`idx_posts_status(status, published_at)`（`V3:54`）保留不动：它服务的是别的读路径，且删一个在册索引是独立的决策。

## D-9 V5 只加一个索引，第三列显式写 `id`

`CREATE INDEX idx_posts_status_created ON posts (status, created_at, id)`，独立语句（`.codebuddy/rules/database-conventions.md:32`：H2 没有内联 `KEY` 语法）。

第三列**显式**写 `id`：InnoDB 的二级索引会隐式追加主键，所以 `(status, created_at)` 在 MySQL 上已能服务 D-4 的展开式 range；但 H2 不保证同一件事，写成三列是取两库交集而不是赌一方。头注须写明这个理由——否则后来的人会当成冗余列删掉。

不给 `post_comment` 加 `(post_id, deleted_at)`、不给 `post_vote`/`post_bookmark` 加 `(post_id, vote_value)`。V4 的"不建二级索引"裁决（`V4:70-71`）仍成立：三张表的主键以 `post_id` 为前导列，`WHERE post_id = ?` 的计数已能走主键范围。计数谓词不是覆盖索引（要回表读 `deleted_at`/`vote_value`）这一点登记 backlog，等真实量级证明需要时再加——加索引在两个库上都是一次迁移与一次活库验证，为一个没有测量支撑的猜测付这个代价不值。

## D-10 契约先锁后改

backlog `align-posts-contract-with-implementation` 是一条 MUST：改 posts wire 前 MUST 先为它建字节锁（照 `RankingWireGoldenTest` 手法）。本单元遵此，且顺序不能反：先落 `PostWireGoldenTest`（锁**改之前**的 wire），跑绿，再落改型的实现，让金样的 diff 就是本单元对 wire 改动的逐字清单。锁的是 wire 而不是 yaml——`contracts/posts.openapi.yaml` 另有三处在册错位（PUT 未声明 400、`PostInput.description` 与实现相反、`route.ts:23-28` 缺 204 分支）属那条 backlog，本单元 MUST NOT 顺手修，否则金样里混进与本页无关的 diff。

## D-11 `posts.reply_count` 是红线

`JdbcRankingQueryRepository` 按 `ORDER BY reply_count DESC` 读首页热门榜，那一列属已归档的首页契约。本单元的评论数走查询期聚合，MUST NOT 写、读或以任何方式依赖 `posts.reply_count`。该列至今仍无写入者（首页热门榜实际按恒 0 排序），这条在册欠账属首页契约，另立单元裁决（已在 backlog）。

---

D-12 起是消费侧（前端）的裁决。它们同样受实测与在册规范约束，其中 D-15 记了一处**对用户口径的有意偏离**。

## D-12 卡面三计数：图标而非 emoji、零值口径三个不统一、`k` 缩写手写

三个计数排在卡面日期行下方（`post-card.tsx:75-77` 之后）。图标用 `lucide-react`（`ThumbsUp`/`MessageSquare`/`Bookmark`）——`lucide-react@^1.91.0` 已在 `package.json` 的 `dependencies`，**不新增依赖**。不用 emoji 字符不是审美问题：emoji 是文本节点，读屏按 Unicode 名称播报（"THUMBS UP SIGN"），而 lucide 的图标是 `svg` 且默认带 `aria-hidden`，播报交给旁边的数字。装饰三件套仍要满足（`aria-hidden` + `pointer-events-none`，容器 `post-card.tsx:34` 已 `overflow-hidden`）。

零值口径**三个不统一**，这是本条最容易被日后"顺手统一"的地方：

- `upVoteCount` 与 `commentCount` 为 `0` 时照实显示 `0`。"0 条评论"是一个可据以决策的否定答案——它告诉读者这篇还没有讨论。
- `bookmarkCount` 为 `0` 时**整格不渲染**（用户口径正是"为 0 才隐藏收藏"）。区别在于赞同与评论回答"别人对这篇文章做了什么"（讨论热度，读者关心它为零），收藏是"别人把这篇文章收走了"——一个私密个人动作的数量对读者的选择几乎不提供信息，一篇新文章收藏为零是常态而不是信号。
- 该口径 MUST 在测试里用同一篇文章的三个零值钉住（前两个出现 `0`、第三个整格缺席），否则一定会被统一掉。

`> 999` 缩写为 `1.2k`，实现是 `String(Math.floor(n / 100) / 10) + k`：1234 → `1.2k`、999 → `999`（不进缩写）、1000 → `1k`（JS 的 Number→String 天然去掉尾零，所以**不需要** `toFixed(1)`——`toFixed` 会给 `1.0k`，反而要多写一条去零分支）、12345 → `12.3k`。MUST NOT 用 `Intl.NumberFormat(locale, {notation:'compact'})`：它的输出随 locale 变（中文环境给 `1.2万` 而非 `1.2k`），且默认四舍五入（1999 → `2k`），两者都会让同一篇文章在服务端与浏览器、不同语言机器上给出两个字符串。`post-card.tsx:10-19` 为日期定死 `en-GB` + `timeZone:'UTC'` 是同一条理由的在册先例。缩写是纯函数、放 `content/posts.ts`（与 `clampPostLimit` 同侧）；`k` 这个后缀字符 MUST 来自 `content/posts-copy.ts`（`frontend-conventions` §6：面向用户的字面量单点归文案文件）。`>= 1_000_000` 不开放 `M` 档，按同一式子会得 `12345.6k`——它不美观但不错，登记 backlog。

## D-13 翻页形态：无限滚动替换翻页控件，三条状态两个归属

取代 §3.5 原来写的"翻页控件"。三条状态、两个归属，这条分界是本条的核心：

- **排序归 URL**（`?sort=`）。切换排序 = 换 URL = 服务端整页重渲染；客户端 feed 组件带 `key={sort}`，换 key 即重挂载，累积数组自然回到第一页——"清空列表并重新加载"是免费的，不需要任何清理代码。附带收益：链接可分享、浏览器后退回到原排序。
- **已读页的累积归客户端**（`posts-feed.tsx` 内 `items`/`cursor`/`offset`/`loading`/`failed`）。它 MUST NOT 进 URL：`?offset=60` 会要求 RSC 按 offset 取数，且用户滚动位置与 offset 在前进后退时必然对不上。
- **加载态归客户端局部 state**，不引状态库（`frontend-conventions` 无状态库），一个 `useState` 加一处手写 effect 足够。

MUST NOT 同时保留"翻页控件 + 无限滚动"两种形态：同一件事两个入口，且键盘用户会先 Tab 到那个视觉上已被滚动取代的按钮。

`posts-list.tsx` MUST 仍是 async RSC 并取第一页（首屏不靠客户端二次请求，这既是 SEO 也是 LCP），把第一页 + 信封交给新的 `'use client'` `components/posts/posts-feed.tsx`。这是本单元唯一新增的 `'use client'` 帖子组件，合法触发条件是 `IntersectionObserver` 属浏览器 API（`frontend-conventions` §3 明列）。MUST NOT 把 `PostCard` 本身变成客户端组件——它今天零客户端 JS 的在册属性（`post-card.tsx:1`）要保住。

否决"纯 RSC 累加 `?offset=` 的无限滚动"（每次续拉是一次整页 RSC 请求）：一次滚动换来一整个文档与整棵树的重渲染，代价与收益不成比例。

无 JS 用户的口径要说清：本单元之前无 JS 用户看到的就只有第一页（今天没有翻页控件），无限滚动**不改变**这一点，不是回归。MUST NOT 为此加一个"下一页"链接当兜底——那等于把本条刚否决的翻页控件从后门带回。登记 backlog。

跨页累积 MUST 按 `id` 去重（追加前过滤已存在的 id）。服务端已保证不重，但 React 侧一旦 key 重复会整列表重渲染并丢滚动位置；`normalizePosts` 的按 id 去重是同一条纪律的在册先例。

## D-14 "还有下一页"在两种模式下判据不同，前端统一成推导量 `hasMore`

信封里没有 `hasNext`（D-5 已定：两个键表达一件事迟早分叉）。于是"还有没有下一页"要由消费者判，而**两种模式的判据本来就不是同一个**——这是本条存在的理由，也是最容易写错的一处：

- 游标模式（`sort=createdAt`）：判据是 `nextCursor !== null`。它出自服务端"多取一行"，回答的就是"还有没有下一行"。
- 偏移模式（`sort=upVoteCount|commentCount`）：判据是 **`已读条数 < total`**，其中"已读条数"是**消费侧自己累积的条数**（feed 里的 `items.length`），MUST NOT 改用响应回显的 `offset` 去算。理由两条：① D-6 规定 `offset` 是"回显请求值或 `null`"，首页不显式带 `offset` 时那一格就是 `null`，而 JS 里 `null + 3 === 3` 会**碰巧算对**——靠隐式类型转换成立的判据迟早在下次重构里静默变错；② 消费侧本来就知道自己读了多少条，让它的真值去依赖一个本不必依赖的 echo 字段是自找耦合。`total` 两种模式都给（D-5），那次 `COUNT(*)` 就是为这件事付的。此模式 MUST NOT 读 `nextCursor`：按 D-4 计数排序不接受游标，且按 D-5 补锁该模式下它恒为 `null`。拿一个值域与自己不匹配的键来驱动自己的翻页是错的。

前端 MUST 把两支收进一个函数（`lib/api/posts.ts` 导出 `hasMorePosts(body, sort, readCount)`——`readCount` 是消费侧自己累积的条数，不是响应回显的 `offset`），`PostsFeed` 只消费它的返回值，MUST NOT 在组件里就地写判据。三支断言各一条：游标模式下 `nextCursor` 非 null 判"有"；偏移模式下 **`nextCursor` 为 `null` 但 `readCount < total` 仍判"有"**（这条 fixture 是"读游标会判错、读总数才对"的唯一正证）；偏移模式下 `readCount === total` 判"无"。

随之而来的硬约束：**续拉请求的模式必须与排序一致**。`sort=createdAt` → 下一次带 `cursor`；否则 → 下一次带 `offset = items.length`。混用会在第二页直接吃到 400（D-4 与 D-5 的互斥判据），而且是在用户滚动时才发生——最难复现的位置。

## D-15 排序 Tab 是三个 `<Link>`，标签是英文（一处有意偏离，须登记）

三个入口对应 `createdAt` / `upVoteCount` / `commentCount`，文案 `Latest` / `Most liked` / `Most discussed`（真值以 `posts-copy.ts` 为准）。

**用户口径写的是「最新 / 最热 / 最多讨论」，这里实现为英文标签，是有意偏离**，理由是仓库在册裁决：本站为英文单语站，`posts-copy.ts` 全站无面向用户的中文文案。同一页不可能一半中文一半英文；中文标签的前提是先有"语言切换"这一独立决策。这条偏离 MUST 在 §4.7 检查点里如实写明，MUST NOT 沉默实现。

用 `<Link href="?sort=…">` 而非 `<button onClick>`：它承载的是"换一页内容"的导航语义，只有 `<a>` 才有正确浏览器行为（中键新标签、链接可复制、前进后退对得上），且不需要客户端状态就能工作。读屏侧用 `nav` + `aria-label`，当前项 `aria-current="page"`，MUST NOT 标 `role="tab"`——真正的 tablist 要求方向键切换与 `aria-controls` 一整套焦点模型，三个链接冒充 tablist 是给辅助技术一个假的承诺（常见且真实的可访问性错）。

选中态用文本级品牌色 `text-brand-ink-a`（`posts-list.tsx:50` 已在册的用法），MUST NOT 用装饰级 `brand-a` 给文字上色（`styling-conventions` 的文本/装饰分级）；触控目标 `min-h-11`。

三个链接由 `content/posts.ts` 里的 `POST_SORTS` 常量数组生成，MUST NOT 读 `searchParams.sort` 的原文拼进 href。页面读 `sort` MUST 走白名单收口函数（表外值退回 `createdAt`）。注意这与后端的 400 是**两个不同口径**且都对：后端服务 API 调用方，"给我一个不认识的排序"要明说；本页的 `sort` 来自用户可手改的地址栏，给一个不认识的值渲染缺序页比给一个错误页有用。这条差异 MUST 写进函数注释，否则后来的人会"顺手统一"成 400。

## D-16 续拉骨架：恰好三张卡，复用 `animate-pulse`，不新增 `.fx-*`

哨兵进视口到下一页返回之间，在列表尾部渲染**恰好 3 张**卡片骨架（新 `components/posts/post-card-skeleton.tsx`）。为什么是 3：1 张太弱，读者分不清"没有更多了"与"正在来"；`pageSize`（20）张会自己造出一整屏假内容、把真内容推得更远，反而更晚被读到。3 张约等于窄屏一屏的一半，是"有东西在路上"的最小充分信号。这个数属产品口径，MUST 用断言钉住骨架数恰为 3。

形状照 `components/home/block-skeleton.tsx` 的三条在册约束：`data-skeleton` 标记、**定高**（骨架换成真卡时不产生布局位移、滚动位置不跳）、`aria-busy="true"` 与 `sr-only` 的 "Loading" 播报只在 loading 成立（`block-skeleton.tsx:16-18` 的 R12 口径）。脉冲 MUST 复用 Tailwind `animate-pulse`，MUST NOT 新增 `.fx-*` 动效类——新的 `fx-` 动画类要同步进 reduced-motion 名单（`styling-conventions` 在册），漏了就是对前庭敏感用户的不友好；`animate-pulse` 已在那份名单内。骨架形状要贴近真卡（封面块 + 两行文本），MUST NOT 用等高纯色块。

## D-17 续拉失败 MUST 收敛：一次通知、停观测、手动重试

`IntersectionObserver` 在无限滚动里是一个隐式重试器：请求失败后骨架仍在视口内、哨兵依然可见，observer 会再次触发，滚到页底的失败用户会吃到一次请求风暴。所以失败时 MUST ① `disconnect()` 掉 observer；② 列表尾部给出**一条**通知（复用 `components/notice.tsx`），不是每页一条；③ 给一个手动"再试一次"入口（沿用 `posts-list.tsx:37` 把 href 指回本页的做法），用户点它才重新 `observe`。失败态骨架 MUST NOT 继续脉冲（`block-skeleton.tsx:41-42` 在册：脉冲是"进行中"的动效，与失败提示互相矛盾）。

首屏失败（RSC 侧的 `posts-list.tsx:27-40` 降级）与续拉失败是**两个不同的失败位**、共用同一个 `Notice`，MUST NOT 合并成一条路径：前者在渲染期、没有重试语义，后者在客户端、有。

测试环境是 jsdom（`vitest.config.mjs`），**jsdom 不实现 `IntersectionObserver`**。所以 `reveal.tsx:25` 的"API 不存在就直接放行"退化分支不是可选项，而是单测实际走到的那条路径：MUST 先实现退化分支（无 observer 时列表首屏照常渲染、不报错），MUST NOT 让组件在没有该 API 时抛错或什么都不渲染。骨架与失败态的断言 MUST 直接渲染 `PostCardSkeleton` / `PostsFeed` 的显式 props，而不是指望静态渲染里 effect 会跑（`posts-list.test.tsx:38` 用的是 `renderToStaticMarkup`，effect 不执行）。
