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

## D-4 扇出：同事务内同步调用，不引入事件机制

`NotificationFanoutService.fanout(event)` 在三条写路径的事务内直接调用；异常随主事务回滚。理由：仓内无 EventBus 且 `typed-response-surface` 规定零新增依赖（`spec.md:108`）；异步扇出需要一个「补偿谁丢的通知」的运维面，本项目早期没有。备选：Spring `ApplicationEventPublisher`（进程内事件仍是同步的，却多一层装配语义与「事务提交后」的时序歧义）、Outbox 表（要消费器，规模不需要）。都不采纳。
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

actor 的展示名走 `PostAuthorDirectory` 式只读批量端口（`auth/JdbcPostAuthorDirectory.java:47-66`：只有批量方法、没有写路径），昵称缺失按 A 链降级链退到掩码标签；批量取一次，MUST NOT 逐条取（N+1）。落库存的是 `snapshot_title`/`snapshot_excerpt`（被互动的帖子标题与前 120 字），**不落 actor 的名字快照**。与 A 链 design D-13 其 2 同一裁决：内容快照冻结、人名不冻结——落一份人名快照会造出第二处名字出处，并与「降级链唯一出处」冲突。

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
