# Design — add-user-notifications

只写决策与备选，行为承诺在 `specs/user-notifications/spec.md`。

## D-1 通知表存「状态」而非「事件」

一行 = 「某人因某事需要你注意一件事」，被处理后该行状态变化而不是追加新行。事件溯源形态（append-only 事件流 + 读时聚合）会把未读计数变成一次全表聚合，且无法表达「已读」这一事实落在哪。代价：同一次互动反复发生时靠聚合吸收（见 D-5）。

## D-2 已读模型：逐条 `read_at` + 用户级水位线，两者并存且各司其职

- 逐条：`read_at DATETIME(3) NULL`，是唯一能支持「已读/未读双向切换」的形态（标未读 = `SET read_at = NULL`）。
- 全部已读：写 `user_notification_cursor.watermark`，判未读谓词 `read_at IS NULL AND created_at > watermark`。一次 O(1) 写，不对上万行做 UPDATE。
- 备选：只做用户级游标（做不到单条切换）、独立 `notification_reads` 表（读时两处反连接，未读计数变成三表关联）。都否决。
- 谓词只允许一处实现（服务层一个静态判定方法），前端 MUST NOT 自己实现「什么算未读」。

## D-3 已读触发口径按域分定，绝不合并

通知：**点开条目才算 read**（GitHub 口径；列表滚动、打开面板都不算）。私信（C 链）：进入会话即推水位线（「频道可见即 markRead」）。两者语义不同，MUST NOT 共用一张表或一个接口。MUST NOT 做「打开通知面板就把列表现成条目全标已读」——那会让未读数变成不可信数字，也是用户最反感的口径。

## D-4 扇出：主写完成后同步调用，最终一致，不引入事件机制

`NotificationFanoutService.fanout(event)` 在三条写路径的**主写完成后**直接调用；**扇出失败不回滚主写**，只记日志与错误计数。

**本条是对原设计的实质修正，根据是实测而非偏好**：原写「在事务内调用、异常随主事务回滚」，但这三条写路径所在的 service 类注逐字声明不使用 `@Transactional`（`PostVoteService.java:32`、`PostCommentService.java:17`、`PostBookmarkService.java:23`、`PostService.java:13`），全仓 `@Transactional` 实测只在 `auth/AuthenticationService.java:90`/`:163`/`:241`。要保住「随主事务回滚」就得给这三个方法补事务注解并改掉四处类注，那是改动帖子域既有语义、越出本单元范围。人已裁决为最终一致口径：**主写必成、通知可缺**。代价如实登记——极端情况下丢一条通知，换来的是帖子域写路径语义零改动。

理由（不引入事件机制的部分不变）：仓内无 EventBus 且 `typed-response-surface` 规定零新增依赖（`spec.md:108`）；异步扇出需要一个「补偿谁丢的通知」的运维面，本项目早期没有。备选：Spring `ApplicationEventPublisher`（进程内事件仍是同步的，却多一层装配语义与时序歧义）、Outbox 表（要消费器，规模不需要）、给写路径补 `@Transactional`（越界，见上）。都不采纳。
自操作过滤（自己互动自己不产生通知）与双向拉黑过滤都在扇出器内做，MUST NOT 散到各写路径。

## D-5 聚合：唯一键 `group_key` + 捕获重复键重查

聚合键 = `type + target_type + target_id` + 时间桶；命中则顺延 `expire_at`、`aggregated_count += 1`、追加 `actor_ids`。并发命中同一桶时 INSERT 抛重复键 → 捕获 `DuplicateKeyException` 后重查再更新（`database-conventions` §4 的幂等五手段之一）。MUST NOT 写 `ON DUPLICATE KEY UPDATE`（MySQL 专有，H2 行为不一致，双引擎可移植性在册要求）。
文案不落库：只存 `type + target` + 最小快照（`snapshot_title`、`snapshot_excerpt` 前 120 字），渲染串在前端 `content/notifications-copy.ts` 单源（与 GitHub `subject{title,url,type}` 同形，符合 `frontend-conventions.md:61-69` 的文案单源纪律）。

## D-6 实时性：轮询，不引入常驻连接

未读汇总：固定 30 秒 + 路由切换与 `visibilitychange` 立即拉 + 页面隐藏暂停；多标签页用 `BroadcastChannel` 共享一次拉取。会话内 5 秒（C 链）。理由见 proposal Why。判据侧要钉死「依赖清单零新增」与「页面隐藏时定时器已清」两条，后者是最容易漏的电量与请求量缺陷。

## D-7 徽标两级口径

一级入口只红点（回答「有没有」，不承诺数字）；二级入口精确数字 + 99+ 截断（Ant Design `overflowCount` 默认 99；Material 要求大徽标 ≤4 字符含 `+`、选中态即隐藏）。截断规则归**前端**，`/api/unread-summary` 返回真实计数。可访问性：`aria-label` 并入计数（`Inbox, 4 unread`），未读为 0 时元素整体移除（不是灰点）；徽标色对比 ≥3:1，且新色对若涉及暗色须登记进 `contrast.test.mjs` 的在册色对（未登记不会被自动覆盖）。
`components/ui/` 现仅 4 件，未读徽标是本单元唯一新增 UI 基件；MUST NOT 顺手补 Badge 之外的组件。

## D-8 保留期与清理第一天就上

未读 90 天、已读 30 天，清理任务按 `expire_at` 批删（索引 `idx_notification_expire` 支撑）。理由：`expire_at NOT NULL` + 清理任务同时存在，才能保证表规模与查询形状长期稳定；「以后再清」是已知的退化路径。清理任务的触发方式用仓内既有最小机制（`@Scheduled` 或手工命令均可），MUST NOT 为此引入新依赖。

## D-9 `dm_block` 表归本单元建、由 C 链复用（对报告口径的一处修正）

拉黑关系是扇出侧的硬过滤条件（双向拦截），B 链必须先有表；若把它放进 C 链迁移，B 链的过滤分支会引用一张尚未存在的表。故 `dm_block` 落 `V12`，C 链只消费不重建。表名沿用设计报告的 `dm_block`（语义归属是私信，但所有权与建表时机在通知域），ADR 或本文件即为该归属说明的出处。

## D-10 actor 展示实时解析，内容快照冻结

actor 的展示名走 `PostAuthorDirectory` 式只读批量端口（真身在 **`post/JdbcPostAuthorDirectory.java`**，`labelsOf(Collection<Long>)` 自 `:47` 起——原设计误记为 `auth/` 包；该端口只有批量方法、没有写路径），昵称缺失按 A 链降级链退到掩码标签；批量取一次，MUST NOT 逐条取（N+1）。落库存的是 `snapshot_title`/`snapshot_excerpt`（被互动的帖子标题与前 120 字），**不落 actor 的名字快照**。与 A 链 design D-13 其 2 同一裁决：内容快照冻结、人名不冻结——落一份人名快照会造出第二处名字出处，并与「降级链唯一出处」冲突。

## D-11 分页 keyset，明令禁 offset

`WHERE user_id=? AND (?) ORDER BY id DESC LIMIT size+1`，游标为不透明 base64。持续追加的流上 offset 分页会重复或漏项，大偏移还退化为全索引扫描。`size` 参数按 `api-conventions.md` §4 以原始 `String` 接收再手工解析，越界与非数字走域内 `INVALID_SIZE`（422），MUST NOT 静默截断（`city/CityService.java:84` 在册理由：静默截断会让调用方以为拿到了 51 条）、MUST NOT 走 Spring 类型转换的 400。

## D-12 全部已读的不可撤销处理

「全部已读」不可撤销 → 只清当前分类（不跨 Tab）、入口在页面右上纯文字位、**超过 20 条才二次确认**（少于 20 条时二次确认是噪音）。乐观更新：本地立即消点 → 以响应体里的服务端计数校准 → 失败回滚到最近一次服务端快照而非做减法（聚合行按 `aggregated_count` 扣减，不做 1 减 1 的推算）。

## D-13 迁移与回滚

`V12__user_notifications.sql`：三张表 + 三条独立 `CREATE INDEX`；`DATETIME(3) + CURRENT_TIMESTAMP(3)`；不用 CHECK（`category`/`type` 取值封闭性走应用层，与 `posts` 域同一裁决手法）；`actor_ids VARCHAR(512)` 存 JSON 串；跨域不建外键（`user_id`/`actor_id`/`target_id` 所有权都不在本域）。
双引擎取证同 A 链要求（V4 只有 H2 证据是在册教训，`tasks/sessions/2026-12-17-add-post-engagement.md:5`）：必须真跑 MySQL 侧，跑不了就登记「仅 H2 实测」，MUST NOT 声称双向已验。
回滚：V12 只新增，不动既有表；三处扇出调用点各一行可原位摘除。

## D-14 本变更自行设计的部分（需人审）

设计报告只给了状态码与「稳定错误码」纪律，未给码名字符串与部分边界值。本单元自行定为：`NotificationIssue` 码名 `NOTIFICATION_NOT_FOUND`（404，体为两键 `{error, notificationId}`，照 task 域 `{error, taskId}` 形状与 64 码点截断）、`NOTIFICATION_FORBIDDEN`（403，判定顺序「先认人 → 再认行 → 再认归属」，照 `openspec/specs/posts/spec.md:91`）、`INVALID_SIZE`（422）；聚合时间桶宽度 1 小时；「全部已读」二次确认阈值 20 条；保留期 90/30 天。这些是本变更的产品决定而非报告事实，人若要改，改一处常量 + 契约 + 文案即可。

## D-15 景点侧不发通知：数据结构上没有接收人（对报告与提案口径的一处实质收窄）

原设计报告与提案都假定通知跨帖子与景点两域，据此要造 `attraction_*` 一族类型。实测两处不成立：其一，景点域**没有评论、也没有投票**，只有 1–5 分打分与收藏（`AttractionEngagementService` 的 `rate`/`removeRating`/`setBookmark`），提案所称「景点的收藏与评论」里的评论这一类根本不存在；其二，也是决定性的——**景点互动没有接收人**：`V8__attraction_module.sql:39-64` 的 `attraction` 表没有 `created_by`/`author_id`/`owner_id` 任何一列，`V9` 的 `attraction_rating` 与 `attraction_bookmark` 都只记 `(attraction_id, user_id)`，景点是平台种子内容（`status` 只有 `draft`/`published`，编辑走管理面 PUT），不是某个用户的内容。帖子域能成立是因为接收人天然等于**帖子作者**；景点域找不到这个等位角色。

备选与裁决：① 给 `attraction` 加所有权列——要改 `V8` 语义与平台内容模型，越出本单元，需另立变更并重排三链序，**否决**；② 用 `attraction_post` 反查关联帖子的作者当接收人（语义成「有人给你关联的景点打了分」）——要新增反查、多作者去重与「无关联帖子则不发」三条规则，扇出复杂度与语义牵强度都不值这一族通知，**否决**；③ 只落帖子域三种类型，景点侧显式声明不发——**采纳（人已裁决）**。故 `NotificationType` 只有 `post_liked`/`post_commented`/`post_bookmarked` + `announcement`，扇出点三条全在 `post` 域，`attraction` 域零改动。前端 `lib/api/engagement.ts:39-42` 证明的是**互动组件**跨两域复用，推不出**通知接收人**跨两域存在，这一点别再被引为对称性依据。

## D-16 `notifications-feed.test.tsx` 不单独成件：四条判据按实物落点追认（对 §1.7 原文文件名的一处偏离）

§1.7 原文把「乐观消点 / 以服务端计数校准 / 聚合行按 `aggregated_count` 扣减 / 失败回滚到最近服务端快照而非减法」四句挂在一枚独立的 `notifications-feed.test.tsx` 上，其隐含前提是先有一个独立的 feed 状态件。这个前提在实施中被本变更自己的两条在册裁决推翻：**通知页 MUST NOT 挂第二枚 `useUnreadSummaryPolling`**（§19.3 边界，20.3 ③），且**未读总数的写入只有三处——回执、读汇总、全部已读后重读**。未读数因此天然没有第四个归属件；再凭空立一枚「feed」，等于给同一个数字造第二个状态源，正是那两条裁决要防的事。补交文件不是中性的改名动作，它会与已交付的架构决定对撞。

四处判据的实物落点已逐字核验（用例名本身就在说那句话，不是行号碰巧对上）：

| §1.7 原文判据 | 实际落点（文件:行 → 用例名要点） |
| --- | --- |
| 乐观消点 | `notifications-page.test.tsx:520` → 「点开一行发出 `{"read":true}`，且未读标记在响应之前就已消掉」 |
| 以服务端计数校准 | `:535` → 「总数取回执里的服务端计数（10 → 7），而不是本地减一（9 是判违例的那一支）」 |
| 聚合行按 `aggregated_count` 扣减 | `:546` → 「聚合行的扣减同样只认回执：`aggregatedCount=3` 时显示服务端给的 7，不是 10-1 也不是 10-3」 |
| 失败回滚到最近服务端快照而非减法 | `:559` → 「写失败回滚到最近一次服务端快照：红点回来、数字不动、出一条 alert」；另 `:859` 与 `unread-summary-polling.test.tsx:632` 从源码面钉「对本地值做 ±1 推算即违例」（`spec.md:189-192`） |

实跑确认不是「行号存在就算」：`npx vitest run src/__tests__/notifications-page.test.tsx -t '<四句 alternation>'` → `Tests 5 passed | 47 skipped (52)`；`npx vitest run src/__tests__/unread-summary-polling.test.tsx -t '源码里对本地值做'` → `1 passed | 33 skipped (34)`。两次都先确认筛子恰命中再认绿（§5.2 同一条纪律：零匹配长得像通过，不算通过）。

备选与裁决：① 照原文补交 `notifications-feed.test.tsx` 并把四条判据从 `notifications-page.test.tsx` 迁出——迁出即刻作废 §5.2 逐条证据表与台账 §22.6 里那四处 `文件:行号` 引用，为追一个文件名让整张证据表漂移，**否决**；② 在新文件里原样复制这四条——同一命题两处真相，日后改一处漏一处，**否决**；③ 追认落点、把对应关系钉在本节，四句判据文本一字不改，**采纳**。

同类先例在本变更内已成立：§4.3/§4.4 的原文路径 `components/account/` 同样没成型，实物落 `components/notifications/`，当时按台账 §16.6 偏离② 登记后即照勾。**登记的是文件面，判据面一句未松**，这两件事 MUST NOT 被混读成「判据可以放宽」。本追认不新增也不删除任何判据，前端判据总数仍是 977。

## D-17 铃铛不属账号区：delta 措辞按实现真值校正，解释住本节而非 Requirement 正文

delta 原先把铃铛写成「账号区（含通知铃铛）」，这句与实现真值相反：`site-header.tsx` 里铃铛与账号件是顶栏右侧控件组的两枚并列兄弟，账号区容器内恰一枚链接——那枚链接数是他人已交付的顶栏账号件的在册闸口判据，把铃铛塞进账号区会直接撞红他人测试。所以这是一处**事实错误**而非风格差异，归档前必须校正，否则稳态 spec 会长期记载一条与本仓库闸口互斥的口径。

校正后的措辞只保留规范句：Requirement 正文写「铃铛 SHALL 与账号入口并列在顶栏右侧控件组、MUST NOT 嵌在账号区容器之内」，把「为什么」留给本节与 Scenario（`specs/homepage-site-chrome/spec.md:24` 的 THEN 已同时钉住并列关系与「两枚链接取自 `ROUTES.ME` / `ROUTES.NOTIFICATIONS` 常量而非裸 href」）。

这里有一次真实的取舍：最初的改写把闸口理由整段写进 Requirement 正文，`openspec validate add-user-notifications --strict` 随即报 `[WARNING] MODIFIED "全站顶栏与 Hero 出血相接": Requirement text is very long (>500 characters)`，strict 下 WARNING 即 `V_EXIT=1`。两条出路——把约束搬进 Scenario（判据不变，只搬解释）或给该 Requirement 减判据。后者属 harness/guardrails.md:7 与 :8 禁止的放宽判据，**否决**；前者只挪动文字载体、四句 Scenario 一句不减，**采纳**。裁掉的必须是论证，不能是约束，这是本节的界线。
