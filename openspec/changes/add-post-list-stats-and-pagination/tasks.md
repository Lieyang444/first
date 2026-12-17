# Tasks — add-post-list-stats-and-pagination

状态：**在途，全部未勾**。清单按 `AGENTS.md` 规则 3 排序：§1 是失败测试，必须先实跑看到它红、并记下红的理由，才允许进 §2 的实现。§1.0 是一条前置硬闸门（wire 字节锁），它不在 §1 的红灯序列里、但 MUST 先于任何改型实现落地。

本单元是 `add-post-engagement` 的**后继**单元：它 MUST NOT 与后者并行改动同一批文件（`PostController`、`PostService`、`PostConfig`、`AuthSecurityConfig` 白名单、`ResponseSurfaceArchitectureTest`），因此开工前置是后者先收口并跑绿。

## §0 前置

- [ ] 0.1 **当场复跑**记录基线，MUST NOT 引用 sessions 里的旧数：`flock /tmp/wanderchina-mvn.lock mvn -B -f backend/pom.xml test` 的通过数（`add-post-engagement` 收口时为 `Tests run: 836, Failures: 0, Errors: 0, Skipped: 0`，但 `add-post-engagement` 的前端部分与守卫登记若仍在变，这个数字就不是你的基线）、`cd frontend && npm test` 的通过数、`npx openspec validate --all --strict` 的通过/失败数（既有两条失败是 `spec/task requirements[0]` 与 `spec/toolchain requirements[2]` 的 `Requirement text is very long (>500 characters)`，与本单元无关，逐字留档以便收尾比对）。本单元四件套入台账后 `--all` 的 items 总数应 +1，两条既有失败应保持原样。
- [ ] 0.2 确认 `add-post-engagement` 已收口（其 tasks.md 的 §1–§4 全部有绿灯证据），且 `PostController`/`PostService`/`PostConfig`/`ResponseSurfaceArchitectureTest` 上没有未收口的在途改动。
- [ ] 0.3 复核 `openspec/specs/posts/spec.md` 的 11 条 Requirement，确认 spec delta 只覆盖两条 REMOVED（"文章对外视图为九键且不含作者标识"、"公开读面只暴露已发布文章"）与九条 ADDED（六条后端 + 三条消费侧：卡面三计数、无限滚动续拉、排序切换），其余 9 条不受影响。**为什么是 REMOVED 而不是 MODIFIED**：`--strict` 要求 MODIFIED 整块替换时逐字保留既有 scenario 标题，而本单元要改的恰是那两条 scenario 的标题本身（"任何文章响应恰好九个键"、"limit 的取值与越界口径"），旧标题下写新语义会自相矛盾。REMINDER：已实测 `npx openspec validate add-post-list-stats-and-pagination --strict` → `is valid`（2026-12-17），改 spec delta 后 MUST 复跑。
- [ ] 0.4 复核 design 的三条实测事实（行构造器不被范围优化、双 LEFT JOIN 扇出虚高、`ORDER BY` 聚合的子查询重复求值），并确认本次实现选择的是 design D-3/D-4 的形态而非被否决的形态。这三条是 3307 活库与 H2 2.5.252 的实测结论，实现时 MUST NOT 凭直觉"顺手优化"回被否决的写法。

## §1 先写失败测试（RED）

- [ ] 1.0 **契约先锁后改（backlog `align-posts-contract-with-implementation` 的 MUST）**：新增 `PostWireGoldenTest`，照 `RankingWireGoldenTest` 的做法把**改动之前**的 posts wire 锁成金样（列表体、详情体、400 字段错体、404 体各一份，逐字节比）。先跑绿、留档。**这一步的产物 MUST NOT 包含本单元的任何 wire 变更**——它的价值就在于随后改型时金样的 diff 恰好是本单元对外契约改动的逐字清单。
- [ ] 1.1 摘要视图键集测试：新增用例（或扩展 `PostViewKeySetTest`）断言列表 items 元素键集逐字为十二键（`fieldNames()` 有序恰等）、前九键相对次序与详情视图逐字相同；详情/创建/更新三处 `assertNineKeys`（`:106`/`:118`/`:134`）MUST NOT 动，它们同时是"详情未被动扩面"的正证。另断言无任何互动的文章三计数为 `0` 而非 `null` 且键在位。
- [ ] 1.2 信封测试：断言外壳键集逐字为 `["items","offset","pageSize","total","nextCursor"]`；游标模式下 `offset` 值为 `null` 且键在位；末页 `nextCursor` 为 `null`；空列表时外壳五键全在、`items` 为 `[]`（不是 404、不是 `{"items":null}`）。**另 MUST 断言偏移模式（`sort=upVoteCount` 或 `commentCount`）下 `nextCursor` 恒为 `null`，即使 `total` 表明还有下一页**（design D-5 补锁：给一个"用了必 400"的游标等于把坑留给消费者；该模式下"还有下一页"由消费侧已读条数对 `total` 回答）。这条 MUST NOT 写成"还有下一页时非 null"。
- [ ] 1.3 分页参数测试：`pageSize` 缺省 20、界内 1 与 100 通过、`0`/`101`/`abc`/`2.5` 一律 400 且体 `{"errors":{"pageSize":…}}`（**档位是 400 不是 422**，理由在册：`PostRules.java:170-172`）；`offset` 缺省 0、负数与非整数 400；`cursor` 与 `offset` 同时出现 400 且字段名为 `cursor`；坏游标（非 base64url、缺分隔符、分量非数字、时刻越界）400，MUST NOT 返回首页、MUST NOT 500。
- [ ] 1.4 游标正确性测试（这条是本单元最容易写错、也最值钱的一条）：造 10 篇共用同一 `created_at` 的文章 + 若干不同时刻的文章，逐页翻到底，断言 (a) 无重复、(b) 无遗漏、(c) 顺序与一次性全量取出的缺序逐字相同。**必须覆盖并列时刻跨页的情况**——只用 `created_at` 做游标就是在这里漏行，测试要能抓到它。
- [ ] 1.5 排序测试：`sort` 三个合法标记各一条断言（缺省 `createdAt`、`upVoteCount` 按赞同数倒序、`commentCount` 按可见评论数倒序，并列时以 `id` 倒序破并列）；`sort=CreatedAt`、`sort=UPVOTECOUNT`、`sort=bookmarkCount` 三条 400 断言；`sort=upVoteCount&cursor=…` 400 且字段名 `cursor`。
- [ ] 1.6 计数口径测试：一篇文章 3 条可见评论 + 1 条软删评论 → 列表 `commentCount` 为 3，而同一文章的评论分页 `total` 为 4（**两个数字必须同时断言**，它们是同域两个口径的唯一正证）；反对票不计入 `upVoteCount`（2 赞 5 反对 → 2）；`bookmarkCount` 随收藏/取消增减。
- [ ] 1.7 缺序变更测试：一篇"三天前创建、一分钟前发布"的文章与一篇"一分钟前创建并发布"的文章，缺序列表后者在前（锁住 D-8 的用户可见变更，别让它悄悄回去）。
- [ ] 1.8 迁移层测试：扩展 schema 迁移测试（照 `PostEngagementSchemaMigrationTest` 在 H2 `MODE=MySQL` 下实测），断言 `idx_posts_status_created` 建成、列序为 `(status, created_at, id)`、且 D-4 的展开式游标谓词能吃到它。**MySQL 侧 MUST 在 3307 活库复验**（实例今天仍在跑；用完 MUST 优雅关停、MUST NOT 动 `wanderchina` 库），做不到就照 `tasks/sessions/` 既有做法登记"仅 H2 实测，MySQL 侧待活库复验"，MUST NOT 声称双向已验。
- [ ] 1.9 守卫登记：`ResponseSurfaceArchitectureTest.ALLOWED_BY_PACKAGE` 的 `com.example.app.post` 条目新增 `PostViews.PostSummaryView` 与新的信封 record 两件（该清单设计好的增长方式）。MUST NOT 动 `NESTED_MAP_EXEMPTIONS` 或任何"豁免面恰为 N 件"的断言。`FORBIDDEN` 无需新增（`Post` 在册）。
- [ ] 1.10 前端契约与工具层测试先红：`posts-contract.test.ts`（新增摘要十二键与信封五键的镜像断言、`PostView` 仍九键的断言）、`posts-content.test.ts`（`POST_PAGE_SIZE_*` 界值，含 `100` 通过与 `101` 回落；`POST_SORTS` 恰三标记与白名单收口函数的表外值退回 `createdAt`；`k` 缩写函数的逐字期望——`999`→`999`、`1000`→`1k`、`1234`→`1.2k`、`12345`→`12.3k`，并断言 1999 MUST NOT 得 `2k`（锁住"向下取整"而非四舍五入））、`posts-bff.test.ts`（新查询串透传的逐字 URL 断言）。**夹具补键不等于放宽断言**：既有"不含 `authorId`"之类的反向断言 MUST 原样保留。
- [ ] 1.10a 前端组件与翻页语义测试先红（消费侧，见 design D-12~D-17）：
  - `posts-list.test.tsx`：夹具补三计数键；断言卡片渲染出赞同数与评论数；**同一篇文章三个计数全为 0 时**赞同与评论两处仍出现 `0`、收藏整格缺席（钉死 D-12 的不对称口径）；计数 > 999 的卡片出现 `1.2k` 形态而非裸数字；图标节点带 `aria-hidden`。
  - 新增 `post-feed.test.tsx`：`hasMorePosts` 三支各一条（游标模式 `nextCursor` 非 null 判"有"；偏移模式 **`nextCursor` 为 `null` 但已读条数 < `total` 仍判"有"**——这条是"读游标会判错、读总数才对"的唯一正证，fixture MUST 显式写 `nextCursor: null`；偏移模式已读条数 `=== total` 判"无"）；MUST NOT 用响应回显的 `offset` 参与判据（D-14：首页那一格是 `null`，`null + 3 === 3` 会碰巧算对）；**模式与排序一致**——`sort=createdAt` 的续拉请求带 `cursor` 且 MUST NOT 带 `offset`，`sort=upVoteCount` 的续拉带 `offset=已读条数` 且 MUST NOT 带 `cursor`（这条断言是防 400 的唯一正证）；跨页返回重复 id 时列表不重复；无 `IntersectionObserver` 时首屏列表照常渲染、不抛错（jsdom 就是这条路径，见 D-17）。
  - 新增 `post-card-skeleton.test.tsx`：loading 时骨架数**恰为 3**、容器带 `data-skeleton`、`aria-busy="true"`、含 `sr-only` 播报；非 loading 时 `aria-busy` 键**缺席**（不是 `"false"`）。骨架类串含 `animate-pulse` 且 MUST NOT 含任何 `fx-` 前缀的动效类。
  - 新增 `post-sort-tabs.test.tsx`：三个链接的 href 逐字为三个白名单标记；当前项带 `aria-current="page"` 且类串含 `text-brand-ink-a`、MUST NOT 含装饰级 `brand-a`；无 `role="tab"`/`aria-controls`；标签文本逐字取自 `POSTS_COPY`（MUST NOT 在组件里出现字面量）。
  - 失败态：`post-feed.test.tsx` 里断言续拉失败时通知只出现**一条**、且失败态骨架不再含 `animate-pulse`（D-17）。
  以上全部先实跑留红（未实现即 import 失败或断言不符），红灯输出进 §1.11。
- [ ] 1.11 实跑并记录失败：贴出 §1.1–§1.10a 的失败输出与失败原因（预期是新增类型不存在导致 test 源编译失败、以及 HTTP/组件断言不符）。前端红灯单独跑 `npm test -- posts-contract posts-content posts-list posts-bff post-feed post-card-skeleton post-sort-tabs` 并留档。这是本单元第一手红灯证据，未记录不得进 §2。

## §2 迁移与后端实现（GREEN）

- [ ] 2.1 新增 `backend/src/main/resources/db/migration/V5__post_list_stats_pagination_indexes.sql`：`CREATE INDEX idx_posts_status_created ON posts (status, created_at, id)`，独立语句、省略 `ENGINE`/`CHARSET`。头注 MUST 写明：第三列 `id` **显式写出**是为了取两库交集（InnoDB 隐式追加主键、H2 不保证同一件事），后来者 MUST NOT 当成冗余列删除；为什么不给 `post_comment`/`post_vote`/`post_bookmark` 加二级索引（V4 裁决仍成立，主键以 `post_id` 为前导列已服务 `WHERE post_id = ?` 计数；非覆盖索引这件事登记 backlog）。
- [ ] 2.2 出参：`PostViews` 新增 `PostSummaryView`（十二键平铺，前九键次序与 `PostView` 逐字相同）与新的信封 record（五键）。类注 MUST 写明：为什么平铺十二键而不是嵌套、为什么字段清单与 `PostView` 重复九行是可以的（两份视图各自的键集是各自端点的对外承诺）、为什么 `PostView` 一字不改（详情页三计数另有三端点，同一事实不留两处真值）。MUST NOT 加 `@JsonInclude(NON_NULL)`。
- [ ] 2.3 排序枚举：新增 `PostListSort`，三个值各持有一个 `static final String` SQL 片段常量，`fromWire(String)` 只认三个逐字标记、表外值抛 `PostFieldException("sort", …)`。类注 MUST 写明仓内零先例（全仓 `ORDER BY` 都是字面量）与因此 MUST NOT 发明"可扩展排序注册表"；SQL 里只允许拼枚举持有的常量、MUST NOT 拼入参原文。方向不提供参数（三个排序值都是 `DESC`，无人消费 `ASC`）。
- [ ] 2.4 游标编解码：新增游标编解码（base64url(`"<epochMilli>:<id>"`)），解码失败抛 `PostFieldException("cursor", …)`。类注 MUST 写明游标为什么不透明（把 `(时间, id)` 形状暴露出去等于允许客户端自造游标）、为什么只服务 `createdAt` 排序（按计数排序的游标会随新投票在页间跳动，那是聚合排序游标的固有行为，本单元不端出去）。
- [ ] 2.5 规则层：`PostRules` 的 `LIMIT_MIN/MAX/DEFAULT` 改名 `PAGE_SIZE_*` 并把上界放宽到 100；新增 `offset`（缺省 0、下限 0）与游标/排序的判定函数，全部沿用"原始 String 手解 + 首个非法字段即抛 + 一次只报一个字段"的手法（`PostService.java:50-52` 的注释解释了为什么不能交给 Spring 绑定）。MUST NOT 与 `PostCommentRules.PAGE_SIZE_*`（上界仍 50）合并成共享常量——两套边界刻意独立，`PostRules.java:40` 的注释这条仍成立。
- [ ] 2.6 仓储层：`PostRepository` 端口的 `findPublished(int)` 换成携带分页与排序参数的形态（签名由实现决定，但端口注 MUST 说明"一次成句"是端口的承诺而非 service 的技巧）；`JdbcPostRepository` 的新 SQL MUST 是 design D-3 的**相关标量子查询**形态，MUST NOT 把 `post_vote` 与 `post_comment` 两个 `LEFT JOIN` 摊进同一个 `GROUP BY`（实测扇出会同时虚高两个计数），MUST NOT 用 `COUNT(DISTINCT …)` 打补丁；游标谓词 MUST 是展开式 `(created_at < ? OR (created_at = ? AND id < ?))`，MUST NOT 写行构造器比较（实测 MySQL 不范围优化它，深游标退化成扫过游标之上全部行）。`nextCursor` 用"多取一行"判定，故 SQL 取 `pageSize + 1`。列清单仍用具名常量、仍 `SELECT` 指名列、仍 positional `?`、RowMapper 私有。
- [ ] 2.7 评论计数谓词：`commentCount` 的计数 MUST 带 `deleted_at IS NULL`，MUST NOT 复用 `JdbcPostCommentRepository.replyCountsByParentIds`（那句 SQL 没有 `deleted_at` 条件，复用即错）。`COUNT(*)` 配子查询 `WHERE vote_value = 1` 的写法 MUST NOT 改成 `SUM(vote_value = 1)`（H2 不认 MySQL 的布尔乘法，`JdbcPostVoteRepository.java:80-92` 类注在册）。
- [ ] 2.8 service 与 controller：`PostService` 的分页方法产出「整页摘要 + total + nextCursor」，`PostController.list` 参数从 1 个变 4 个（`offset`/`pageSize`/`cursor`/`sort`，全部原始 `String`）。`limit` **直接退役**、不留别名：MUST NOT 读它、MUST NOT 为它写任何分支（退役理由见 design D-6；它从未上线、唯一消费者是本仓前端）。`PostConfig` 只在需要新协作对象时改。
- [ ] 2.9 契约同步：`contracts/posts.openapi.yaml` 的 `/api/posts` 段（四个查询参数取代 `limit`、`PostListView` 五键、items 换成摘要十二键 schema）。§1.0 的金样 MUST 在此步之后才更新，且更新后的 diff 应只包含本单元的 wire 变更。`contracts/posts.openapi.yaml` 另三处在册错位（PUT 未声明 400、`PostInput.description` 与实现相反、`route.ts:23-28` 缺 204 分支）属 backlog `align-posts-contract-with-implementation`，本单元 MUST NOT 顺手修。

## §3 前端实现

- [ ] 3.1 `content/posts.ts`：`POST_LIMIT_MIN/MAX/DEFAULT` → `POST_PAGE_SIZE_*`（上界 100）、`clampPostLimit` → `clampPageSize` 并放宽上界；新增偏移/游标与排序标记的常量与收口函数。MUST NOT 把非法输入拼进查询串（既有 `clampPostLimit` 的在册理由是这条）。
- [ ] 3.2 `lib/api/posts.ts`：查询串按模式构造（偏移模式给 `offset`+`pageSize`，游标模式给 `cursor`+`pageSize`），MUST NOT 同时给 `offset` 与 `cursor`（后端会 400，前端先发出去就是自找的错误）。
- [ ] 3.3 `app/api/posts/route.ts`：查询串仍**原样透传**、BFF 不校验（在册语义，`api-conventions` §6）；确认新参数能原样到达后端。
- [ ] 3.4 `components/posts/post-card.tsx`：渲染三计数。文案 MUST 全部来自 `content/posts-copy.ts`，本文件不出现面向用户的字面量；整卡单链接的在册裁决 MUST NOT 破（不另挂第二个"Read more"）。计数为 0 时的呈现要定（显示 `0` 还是隐藏该格），并在测试里钉住。
- [ ] 3.5 ~~翻页控件按 `nextCursor` 驱动~~ **本条已被 D-13 取代**：无限滚动替换翻页控件，MUST NOT 落地任何"下一页"按钮（同一件事两个入口，且键盘用户会先 Tab 到视觉上不存在的控件）。`posts-list.tsx` MUST 仍是 async RSC 并取第一页；`app/(posts)/posts/page.tsx` 读 `searchParams.sort` 走白名单收口、`limit` 参数改名 `pageSize` 口径。窄屏不溢出、MUST 仍过 `styling.test.mjs` 里那次完整 `next build`。
- [ ] 3.6 `content/posts-copy.ts`：`list` 段新增排序标签（`Latest`/`Most liked`/`Most discussed`）、三计数图标读屏标签、缩写后缀 `k`、续拉失败与重试文案、骨架播报文案。新增键 MUST 同时进 `LIST_SCHEMA`（`:100` 的 zod 是运行期闸门，漏键会在 import 时抛而不是静默 `undefined`）。**面向用户的字面量 MUST NOT 出现在任何组件文件里**。用户口径的中文标签按 D-15 落为英文，该偏离在 §4.7 检查点登记。
- [ ] 3.7 `content/posts.ts`：新增 `POST_SUMMARY_FIELDS`（十二键）与摘要的归一函数（复用九键逐项解析、补三计数为 `long`→`number`，脏项只丢不炸、按 id 去重，口径同 `normalizePosts`）；新增 `POST_SORTS` 常量数组与 `normalizeSort(value)`（表外值退回 `createdAt`，注释写明"与后端 400 是两个口径、都对"）；新增 `formatCount(n)` 缩写函数（`String(Math.floor(n/100)/10) + k`，MUST NOT `toFixed(1)`、MUST NOT `Intl.NumberFormat({notation:'compact'})`，理由见 D-12）。
- [ ] 3.8 `lib/api/posts.ts`：`fetchPosts` 的入参从 `limit: number` 换成分页参数对象，按模式只给一侧的键（MUST NOT 同时给 `offset` 与 `cursor`）；导出 `hasMorePosts(body, sort, readCount)` 收口 D-14 的两支判据（`readCount` 是消费侧自己累积的条数，MUST NOT 用响应回显的 `offset` 参与判据）；仍不解析业务体、仍返回 `RequestFailure` 判别联合、不抛错。
- [ ] 3.9 新增 `components/posts/post-card-skeleton.tsx`：定高、`data-skeleton`、形状贴近真卡（封面块 + 两行文本），复用 `bg-muted` + `animate-pulse`，MUST NOT 新增 `.fx-*` 类（D-16）。
- [ ] 3.10 `components/posts/post-card.tsx`：入参类型从 `PostView` 换成摘要类型；`formatPostDate` 与 `postDetailHref` 的既有用法不动；新增三计数行（`lucide-react` 图标 + `aria-hidden` + `pointer-events-none`，数字经 `formatCount`）；`bookmarkCount === 0` 时整格不渲染、另两格为 0 时照实显示 `0`（D-12）。整卡单链接在册裁决 MUST NOT 破。
- [ ] 3.11 新增 `components/posts/posts-feed.tsx`（本单元唯一 `'use client'` 新组件）：持有 items 累积、`cursor`/`offset`/`loading`/`failed`；哨兵 + `IntersectionObserver` MUST 带"API 不存在即不启用无限滚动"的退化分支（照 `reveal.tsx:25`，jsdom 就走这条路）；`rootMargin` 与 `disconnect()` 清理照 `reveal.tsx:40-43`；续拉模式按排序分叉（D-14）；跨页按 id 去重；失败收敛为一条通知 + 停观测 + 手动重试（D-17）；loading 时渲染恰 3 张骨架。MUST NOT 引入状态库或新依赖。
- [ ] 3.12 新增 `components/posts/post-sort-tabs.tsx` 并挂进 `posts-list.tsx`：三个 `<Link>` 由 `POST_SORTS` 生成（MUST NOT 把 `searchParams.sort` 原文拼进 href），`nav` + `aria-label` + 当前项 `aria-current="page"`，MUST NOT `role="tab"`；选中态 `text-brand-ink-a`；`min-h-11`。`PostsFeed` 以 `key={sort}` 挂载，使切排序天然清空重载（D-13）。

## §4 验证与收尾

- [ ] 4.1 后端全量：`flock /tmp/wanderchina-mvn.lock mvn -B -f backend/pom.xml test` 全绿。`PostCommentHttpTest`/`PostVoteHttpTest`/`PostBookmarkHttpTest`/`PostEngagementSchemaMigrationTest` 四个文件本单元 MUST NOT 改动，用 `stat -c '%y'` 取 mtime 佐证。`PostViewKeySetTest` 与 `PostApiHttpTest` 属本单元**主动开的契约变更**，允许改，但 diff MUST 逐条自查：改的只能是列表外壳与列表 items 两处，且新断言的键数只增不减。
- [ ] 4.2 前端全量：`cd frontend && npm test` 全绿（含 `next build`）；`npx tsc --noEmit` 无新增错误。既有断言的删除 MUST 逐条在检查点里给理由。前端测试文件数与用例数按 §0.1 当场复跑的基线增长（新增 `post-feed`/`post-card-skeleton`/`post-sort-tabs` 三个文件），只增不减。另 MUST 单跑一次 `npm test -- post-feed` 在无 `IntersectionObserver` 的 jsdom 下绿，作为退化分支的正证。
- [ ] 4.3 全仓闸门：`make verify` 与 `make healthcheck` 归零；`npx openspec validate add-post-list-stats-and-pagination --strict` 通过、`--all --strict` 仍是"两条既有失败、总数按 §0.1 预期增长"。
- [ ] 4.4 活库复验与关停：V5 索引与展开式游标谓词在 3307 上实测过（EXPLAIN 给出 range 而非 filesort）；复验完成后 **优雅关停 3307 实例**（它是本会话为可验证性临时起的，不该留着）。
- [ ] 4.5 落 ADR（编号接 ADR-0013 之后）：记三件仓内零先例或需长期留痕的事——① 列表摘要独立 record 而非扩 `PostView`（同一事实两处真值是最贵的那种"顺手"）；② 展开式游标谓词而非行构造器（附实测：MySQL 不范围优化行构造器 `<`，键集分页的深页优势要靠展开式才拿得到）；③ 同域两个计数口径并存（列表 `commentCount` 排除软删、评论域 `replyCount`/`total` 含软删）及其为什么必须不同；④ 消费侧的"还有下一页"在两种模式下判据不同（游标模式读 `nextCursor`、偏移模式读 `offset+length<total`），前端收敛成一个推导量而不是往信封加一个 `hasNext` 键——加键等于把同一件事在两处各存一份（design D-5 与 D-14 是同一条纪律的两端）。前向引用 ADR-0012 与 `add-post-engagement` 的 ADR。
- [ ] 4.6 backlog 登记与销账：销 `align-posts-contract-with-implementation` 里"建字节锁"那半条（§1.0 交付），另半条（三处 yaml 错位）留册；新增——① 计数器物化列与 `posts.reply_count` 无写入者一并裁决（按聚合排序的代价是结构性的：`ORDER BY` 计数 = 全部已发布行 × 每行一次计数）；② 三张互动表的计数若非覆盖索引成为实测瓶颈，再议二级索引；③ `upVoteCount`（摘要）与 `upCount`（`VoteStateView`）同域两名的统一，走独立契约单元；④ 按计数排序的游标形态（`(计数, id)` 复合游标 + 值漂移语义）；⑤ 评论域 `page`/`size` 与 posts 列表 `offset`/`pageSize` 的跨域不一致，等评论域契约下次被打开时一并裁决；⑥ 无 JS 用户的列表停在第一页（本单元非回归、但也没兜底），要兜只能给"上一页/下一页"链接，与 D-13 的裁决冲突，等真有需求再议；⑦ `formatCount` 不开放 `M` 档，百万级会显示 `12345.6k`；⑧ 面向用户的中文文案（含排序 Tab 的「最新/最热/最多讨论」）以"语言切换或双语站"为前置决策，本单元按英文单语站落地英文标签（D-15）。
- [ ] 4.7 写 `tasks/sessions/2026-12-17-add-post-list-stats-and-pagination.md` 检查点，须含 §1.11 的红灯原文、§1.0 金样在改型前后的 diff、§4.1/§4.2 的绿灯数字对照、活库复验结论与 3307 关停证据。
- [ ] 4.8 提交状态照实登记：本单元代码与帖子域其余代码同受 `land-posts-domain-code-after-auth-unit` 阻塞，未经用户授权不提交。
