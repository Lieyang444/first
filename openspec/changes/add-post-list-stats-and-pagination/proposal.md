# Proposal

## Why

`GET /api/posts` 今天是一句写死的 SQL：`JdbcPostRepository.java:104-108` 的 `SELECT ... WHERE status = ? ORDER BY published_at DESC, id DESC LIMIT ?`，唯一的量控是 `limit`（`PostRules.java:174-183`，1..50，缺省 20）。它有三处不够用：

第一处是**列表卡片没有互动信号**。`add-post-engagement` 交付了投票、收藏、评论三张表与三组单篇端点，但那些数字只有进入详情页才看得到——读者在列表上无法判断"哪篇有人在讨论"。前端 `post-card.tsx:28-31` 今天只渲染封面、标题、标签和日期。要补这个信号，如果按"每条文章调一次单篇端点"的做法就是 20 条 60 次往返的 N+1，必须一次成句。

第二处是**没有翻页能力**。`PostRepository.java:27-28` 的端口只有 `findPublished(int limit)`，没有 offset、没有游标、没有总数。文章过了几十篇以后，超出 `limit` 的内容在公开读面上**永久不可达**。`.codebuddy/rules/api-conventions.md:38` 明写"要加分页，先开变更"——就是本变更。

第三处是**排序锚点选错了列，而且这个错列不能当游标**。现存排序键是 `published_at`，而 `publishedAt` 在契约里是**可空**列（`contracts/posts.openapi.yaml` 的 `required` 不含它，`posts-contract.test.ts:68-69` 还专门钉住"必填即违例"）。可空列做键集游标是错的：NULL 在 B-tree 比较里不可比，"比游标更大还是更小"这个问题没有答案。`created_at` 是 `NOT NULL`，并且它正是本单元点名的排序锚点。

## What Changes

- **列表出参换成十二键摘要**。新增 `PostViews.PostSummaryView`：`PostView` 现有九键原序在前，追加 `commentCount`、`upVoteCount`、`bookmarkCount` 三键（`long`）。**`PostView` 本身一字不改**——详情、创建、更新三处出参仍是九键。理由见 design D-1：扩 `PostView` 会把三键一并塞进详情页，而详情页已经从 `/vote`、`/bookmark`、`/comments` 三个端点拿到同一批事实，同一事实出现两处真值是长期债。
- **三计数一次成句**。列表查询用**相关标量子查询**在同一句 SQL 内产出三个计数，MUST NOT 在 service 侧"先取一页 id 再逐条补计数"。实测（3307 活库 + H2 2.5.252）证明把 `post_vote` 与 `post_comment` 两个 `LEFT JOIN` 摊进同一个 `GROUP BY` 会**同时虚高**两个计数，所以该形态被本单元显式禁止（design D-3 附实测数字）。
- **`commentCount` 排除软删**。它是同表内**第一条**带 `deleted_at IS NULL` 的计数谓词；同域的 `replyCount` 与评论分页 `total` 在册口径是"**含**软删"（`PostCommentRepository.java:56/75/78`、`JdbcPostCommentRepository.java:119`），两者的口径差异是有意的，design D-2 写明为什么必须不同。
- **双模式分页**：偏移模式 `?offset=&pageSize=`，游标模式 `?cursor=&pageSize=`。响应信封固定五键 `{items, offset, pageSize, total, nextCursor}`，两种模式下**五键恒在**（缺席的一侧输出 `null` 而不是省键，遵 `.codebuddy/rules/api-conventions.md:39`）。游标是不透明值，`nextCursor` 靠"多取一行"判定。
- **排序取值封闭**：`sort` 只接受 `createdAt`（默认）、`upVoteCount`、`commentCount` 三个标记，方向一律 `DESC`，不提供方向参数。表外值回 400 字段错，MUST NOT 回落默认。
- **`limit` 退役，由 `pageSize` 取代**（默认 20、上限 100）。不留同名别名：posts 列表从未上线、全仓唯一消费者是本仓前端，一个永久别名是纯负债。
- **默认排序从 `publishedAt` 改为 `createdAt`**（design D-8）。
- **列表页三项消费侧改动**（design D-12~D-17）：① `post-card.tsx` 底部加三计数行，`lucide-react` 图标（已在依赖内，**不新增依赖**）+ 数字，赞同/评论为 `0` 照实显示、**收藏为 `0` 整项不渲染**，`> 999` 手写向下取整缩写为 `1.2k`；② 翻页控件换成**无限滚动**（`IntersectionObserver` 哨兵 + 尾部 3 张骨架卡），续拉的分页模式按排序分叉（`createdAt` 用游标、按计数排序用偏移），"还有下一页"在两种模式下判据不同、前端收敛为一个推导量；③ 顶部三个排序 Tab（`Latest`/`Most liked`/`Most discussed`）用 `<Link>` 承载（URL 即排序状态），切换即清空重载。中文标签按在册的"本站英文单语"裁决落为英文，属**对用户口径的有意偏离**，在检查点登记（D-15）。
- 新增迁移 `V5__post_list_stats_pagination_indexes.sql`：`CREATE INDEX idx_posts_status_created ON posts (status, created_at, id)`。
- **明确排除**十一件事：消费侧不新增依赖（图标用已有的 `lucide-react`，不引 react-query/SWR 之类数据层）、不新增 `.fx-*` 动效类（骨架复用 Tailwind `animate-pulse`，避开 reduced-motion 名单的同步义务）、不引入状态库（feed 用局部 `useState`）、不为无 JS 用户加"下一页"兜底链接（今天本来就只见第一页，无限滚动非回归，登记 backlog）、不新增信封 `hasNext` 键、不给百万级计数开 `M` 档；后端侧不写 `posts.reply_count`（首页热门榜承重列，动它等于改已归档的首页契约，另立单元）；不做计数器物化列（`ORDER BY` 一个聚合在 MySQL 上必然先扫全部已发布行，实测 `loops=200`，这是结构性代价，物化是另一个决策）；不给评论/投票/收藏三张表加二级索引（V4 的"不建二级索引"裁决仍成立，登记 backlog）；不改详情页任何出参。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `posts`：两条 REMOVED + 九条 ADDED（六条后端、三条消费侧），**没有一条 MODIFIED**——这不是省事，是 `--strict` 的机器判据逼出来的诚实：MODIFIED 会整块替换 Requirement 且 MUST 逐字保留既有 scenario 标题，而本单元要改的恰好就是那两条 scenario 的**标题本身**（"任何文章响应恰好九个键"断言九键、"limit 的取值与越界口径"断言 1..50）。在旧标题下写新语义会自相矛盾，所以只能整条撤下再重新立。两条 REMOVED 的 `Reason`/`Migration` 在 spec delta 里逐字写明，"不含 `authorId`"、"草稿与不存在合流 404"、"非法 id 不产生第四种失败"这三条 durable 约束在新 Requirement 里逐字保留。六条后端 ADDED 是：摘要与详情两套视图的键集、公开读面加两种分页模式（含 `limit` 退役）、双模式互斥与游标不透明、游标翻页不重不漏、排序取值封闭、三计数同句产出；三条消费侧 ADDED 是：卡面三计数与零值取舍口径、向下续拉至末尾且失败收敛、三个排序链接入口且切换即重置。逐条核过其余 9 条 Requirement：创建/替换/删除/判定顺序/码点校验/并发/透传/前端 404 呈现/取值封闭性都不受本单元影响。

## Impact

- 后端 main（全在 `com.example.app.post`）：`PostController.list`（参数从 1 个变 4 个）、`PostService.list`（分页与排序判定）、`PostRules`（`LIMIT_*` 改名 `PAGE_SIZE_*` 并放宽到 100，新增 offset/游标/排序三组边界）、`PostRepository` 端口（`findPublished` 签名变）+ `JdbcPostRepository`（新 SQL：三标量子查询 + 展开式游标谓词）、`PostViews`（新增 `PostSummaryView` 与新信封 record）、`PostConfig`（若需要新的排序映射协作对象）。`PostService` 里那套"原始 String 手解"手法照抄给新参数。
- 后端迁移：新增 `V5__post_list_stats_pagination_indexes.sql`，头注须写明为什么索引第三列是显式 `id` 而不是靠 InnoDB 的隐式主键追加（H2 不保证同一件事）。
- 后端守卫与测试：`ResponseSurfaceArchitectureTest.ALLOWED_BY_PACKAGE` 的 post 条目登记 `PostViews.PostSummaryView` 与新信封 record（该清单设计好的增长方式）。`PostViewKeySetTest` 的**列表 items 元素**断言（`:98`）与**列表外壳**断言（`:95`）必须改——这是本单元**主动开**的契约变更，不是放宽判据：键数从 9 变 12、外壳从 `["items"]` 变五键，详情与 PUT 的三处 `assertNineKeys`（`:106`/`:118`/`:134`）MUST NOT 动。`PostApiHttpTest` 里断言列表体的用例同理由。新增断言只能加不能减。
- 契约：`contracts/posts.openapi.yaml` 的 `/api/posts` 段（参数、`PostListView`、items schema）。**改前必须先为当前 wire 建字节锁**（backlog `align-posts-contract-with-implementation` 的 MUST，照 `RankingWireGoldenTest` 手法，锁在改型之前），使本单元的 wire 变化以"金样 diff"的形式可见。
- 前端（以下路径均相对 `frontend/src/`）：`content/posts.ts`（`POST_LIMIT_*` → `POST_PAGE_SIZE_*`、`clampPostLimit` 改名与放宽；新增摘要十二键归一、`POST_SORTS` 与 `normalizeSort`、`formatCount`）、`content/posts-copy.ts`（`LIST_SCHEMA` 与新键同步扩，zod 是运行期闸门）、`lib/api/posts.ts`（按模式构造查询串、导出 `hasMorePosts`）、`app/(posts)/posts/page.tsx`（读 `sort` 走白名单收口）、`components/posts/posts-list.tsx`（仍 async RSC 取第一页 + 挂排序 nav）、`components/posts/post-card.tsx`（入参换摘要类型 + 三计数行）、`app/api/posts/route.ts`（查询串仍原样透传，语义不变）。**新增四件**：`components/posts/posts-feed.tsx`（本单元唯一 `'use client'` 新组件，触发条件是 `IntersectionObserver` 属浏览器 API）、`post-card-skeleton.tsx`、`post-sort-tabs.tsx`，以及测试 `post-feed.test.tsx`/`post-card-skeleton.test.tsx`/`post-sort-tabs.test.tsx`。测试环境是 jsdom 且**不实现 `IntersectionObserver`**，故观测能力的缺失分支是单测实际走到的路径、不是可选项。既有红灯点：`posts-contract.test.ts:53-65`、`posts-content.test.ts:14-25/76-78`、`posts-bff.test.ts:34/39-42`、`posts-list.test.tsx:10-21`。
- 在册阻塞照实登记：帖子域实现整体未入库（backlog `land-posts-domain-code-after-auth-unit`），本单元代码同样落在未入库的 `com.example.app.post` 包内，实施与验证在工树完成，未经用户授权不提交。
- 基线不可引用旧数：`tasks/sessions/2026-12-17-datasource-live-reverify.md:35` 的 676 已过期（`add-post-engagement` 收口时后端为 836）。本单元 §0.1 的基线**必须当场复跑**取得。
