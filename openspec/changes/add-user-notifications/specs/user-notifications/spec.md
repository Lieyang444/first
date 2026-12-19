# user-notifications (delta)

## ADDED Requirements

### Requirement: 互动事件在写事务内扇出为接收人各自的通知行且写侧线上面零变化

系统 SHALL 在帖子与景点两域的投票、评论（含回复）、收藏三类互动写入的同一事务内生成面向接收人的通知行，MUST NOT 改变这些写端点已上线的响应字节、状态码与判定顺序；自操作 MUST NOT 产生通知，双向拉黑关系两端的互动 MUST NOT 产生通知。

#### Scenario: 被赞的作者多一条未读

- **WHEN** 用户 B 对作者 A 的一篇帖子完成一次投票
- **THEN** `user_notification` 为 A 新增一行（`category=interaction`、`type=post_liked`、`actor_id` 为 B、`read_at` 为 `null`），而该次投票的响应体与状态码与本单元之前逐字节一致

#### Scenario: 自己互动自己不产生通知

- **WHEN** 作者对自己的帖子投票或收藏
- **THEN** 不产生任何通知行，互动结果本身照常成功

#### Scenario: 拉黑关系双向拦截

- **WHEN** A 已拉黑 B，随后 B 评论了 A 的帖子
- **THEN** 不产生 A 侧通知；B 拉黑 A 的反向情形同样不产生通知；评论本身照常写入成功（拉黑只拦截通知与私信，不拦截公开互动）

#### Scenario: 两个域的互动都能产生通知

- **WHEN** 分别触发帖子侧与景点侧的收藏互动
- **THEN** 两条通知各自成立且 `type` 分属 `post_*` 与 `attraction_*` 两族，MUST NOT 出现只有帖子域产生通知的实现

#### Scenario: 扇出失败随主事务回滚

- **WHEN** 通知生成过程抛出异常
- **THEN** 该次互动写入整体回滚、互动计数不变，接口返回失败；系统 MUST NOT 出现「互动成功而通知静默丢失」的组合，也 MUST NOT 引入异步线程或事件总线

### Requirement: 通知行不落文案只落类型与最小快照，展示名实时批量解析

系统 SHALL 在通知行存 `type`、`target` 与最小内容快照（标题与前 120 字摘要），渲染文案 MUST 由前端单源生成；触发人展示名 SHALL 在渲染时经只读批量端口解析并按展示名降级链退化，MUST NOT 逐条解析。

#### Scenario: 数据库内不出现渲染文案

- **WHEN** 检查新增通知行的列值
- **THEN** 无任何面向用户的整句文案列（仅有 `snapshot_title`、`snapshot_excerpt`），把英文句子写进通知表即判违例

#### Scenario: 一批通知只解析一次触发人

- **WHEN** 一屏 20 条通知的 15 个触发人需要展示名
- **THEN** 对账号目录的查询次数为一次批量取（判据为该请求路径上的账号查询语句计数为 1），MUST NOT 出现逐条查询

#### Scenario: 触发人昵称为空时退到掩码标签

- **WHEN** 某条通知的触发人未设置昵称
- **THEN** 该条展示的串与其在条目作者位展示的串逐字相同，MUST NOT 出现完整邮箱

### Requirement: 同一目标同一时间桶的互动聚合为一行

系统 SHALL 把同 `type` + 同目标 + 同时间桶的通知聚合到单行，累加计数、追加触发人集合并顺延过期时刻；并发聚合命中唯一键时 MUST 以捕获重复键后重查的方式收敛，MUST NOT 使用方言专有的 upsert 语法。

#### Scenario: 重复命中同一聚合桶

- **WHEN** 同一帖子的三次不同用户投票落在同一时间桶
- **THEN** 只有一行通知，`aggregated_count` 为 3、`actor_ids` 含三个 id、`expire_at` 被顺延

#### Scenario: 并发聚合不产生第二行

- **WHEN** 两个并发互动同时尝试新建同一聚合桶
- **THEN** 结果仍只有一行且计数为 2；实现里出现 `ON DUPLICATE KEY UPDATE` 即判违例（双引擎可移植性要求）

### Requirement: 已读与未读可双向切换且全部已读只清当前分类并以水位线表达

系统 SHALL 支持逐条把通知标为已读或改回未读，并 SHALL 以用户级水位线单行写入实现「全部已读」，判定未读的谓词 MUST 为 `read_at IS NULL AND created_at > watermark` 且该谓词只有一处实现。

#### Scenario: 标未读使未读数回升

- **WHEN** 对一条已读通知提交 `{"read":false}`
- **THEN** 该行 `read_at` 变为 `null`，响应体返回的服务端未读数比之前大 1

#### Scenario: 全部已读只影响当前分类

- **WHEN** 在 `category=interaction` 下请求全部已读
- **THEN** 互动类未读归零而系统类未读数不变，写入只落在游标表一行；`user_notification` 表的行的 `updated_at` MUST NOT 变化（不得对通知行做批量 UPDATE）

#### Scenario: 全部已读按规模决定是否二次确认

- **WHEN** 当前分类未读数分别不超过 20 与超过 20
- **THEN** 前者点击立即执行，后者先给一次确认；入口位于页面右上纯文字位

#### Scenario: 打开面板不等于全部已读

- **WHEN** 用户打开通知页并滚动列表但未点击任何条目
- **THEN** 未读数不变；实现若在列表可见性变化时批量标已读则判据转红

### Requirement: 未读汇总返回真实计数且呈现侧按入口层级分档

系统 SHALL 通过 `GET /api/unread-summary` 返回通知与私信两个维度的真实未读计数（不在服务端截断），呈现侧 MUST 按入口层级分档：一级入口只给红点，二级入口给精确数字并在超过 99 时截断显示，计数为 0 时该元素 MUST 整体移除。

#### Scenario: 汇总端点不截断

- **WHEN** 未读通知数为 120 时请求汇总
- **THEN** 返回 `notifications` 为 120；把 99+ 截断做在服务端的实现判违例

#### Scenario: 顶栏只回答有没有

- **WHEN** 未读数为 120 时渲染顶栏铃铛
- **THEN** 顶栏出现红点而 NOT 出现数字；通知页 Tab 出现 `99+`

#### Scenario: 计数不进无障碍名称即为缺陷

- **WHEN** 未读数为 4 时检查顶栏入口的可访问名称
- **THEN** 其可访问名称含未读语义与数字（形如 `Inbox, 4 unread`）；若仅靠颜色区分而未读为 0，则该元素不在可访问性树中（整体移除，不是灰点）

#### Scenario: 页面隐藏时停止轮询

- **WHEN** 页面可见性转为隐藏再恢复
- **THEN** 隐藏后定时器已清除、不再发出汇总请求，恢复可见时立即拉一次；实现若只在挂载时清定时器则判据转红

### Requirement: 通知列表以游标分页且量控参数越界不得被静默消化

系统 SHALL 以不透明游标（keyset）返回通知列表，MUST NOT 使用偏移分页；`size` 参数越界或非数字 MUST 返回域内参数错误而非静默截断、也 MUST NOT 被呈现为空结果。

#### Scenario: 响应形状固定

- **WHEN** 请求通知列表
- **THEN** 响应为 `{items, nextCursor}`，游标为不透明串且客户端 MUST NOT 解析其内容

#### Scenario: 越界参数报参数错

- **WHEN** `size` 传入非数字或超出上下限
- **THEN** 返回 422 且 `error` 为参数错误码，界面把它读作「参数拼错了」的告警位而 NOT「暂无数据」；实现若静默按默认值返回即判违例

#### Scenario: 空列表是正常业务态

- **WHEN** 用户没有任何通知
- **THEN** 返回 200 与空 `items`，界面呈现空态文案与邀请语气，MUST NOT 呈现失败提示，且对空集合起作用的控件（Tab 计数、全部已读入口、续拉哨兵）一并缺席

### Requirement: 通知页在未登录时呈现门禁而接口对匿名返回空集合

系统 SHALL 允许 `GET /api/notifications` 在缺凭据时正常返回空集合而 NOT 401，而通知页 SHALL 在客户端确认无令牌时呈现页内登录门禁。

#### Scenario: 匿名请求通知列表不失败

- **WHEN** 无任何凭据请求 `GET /api/notifications`
- **THEN** 返回 200 与空 `items`，MUST NOT 返回 401

#### Scenario: 页面不把匿名呈现为失败

- **WHEN** 未登录用户访问 `/notifications`
- **THEN** 呈现登录门禁外框（与私有资料页同一形态）而 NOT 失败提示或空态文案，MUST NOT 重定向

### Requirement: 通知写侧按先认人再认行再认归属判定

系统 SHALL 对单条通知的已读切换按「凭据 → 资源存在 → 归属本人」的顺序判定：凭据不可用即 401，资源不存在即 404，存在但不属于本人即 403。

#### Scenario: 匿名切换 401 且不泄露存在性

- **WHEN** 无凭据提交任一已读切换
- **THEN** 返回 401，MUST NOT 因通知 id 不存在而返回 404

#### Scenario: 他人通知返回 403 且数据不变

- **WHEN** 合法凭据对属于他人的通知 id 提交切换
- **THEN** 返回 403 且该行的 `read_at` 不变；404 与 403 两个档位 MUST 在归一层保持可分（不得合并成一句通用失败）

### Requirement: 通知按保留期清理且过期时刻建有索引

系统 SHALL 使通知行携带非空过期时刻，并 SHALL 周期清理已读超过 30 天与未读超过 90 天的行。

#### Scenario: 新建通知自带过期时刻

- **WHEN** 检查任一新增通知行
- **THEN** `expire_at` 非空；`expire_at` 上存在支撑批量清理的索引

#### Scenario: 清理按状态区分保留期

- **WHEN** 分别构造已读 31 天与未读 31 天的行并执行清理
- **THEN** 前者被删除、后者仍在；未读行在超过 90 天后才被删除

### Requirement: 通知的乐观状态以服务端计数校准且失败回滚到最近服务端快照

系统 SHALL 在已读类操作提交时立即消点，并 MUST 以响应体内的服务端计数校准本地值；失败时 MUST 回滚到最近一次服务端快照而非在本地值上做减法。

#### Scenario: 聚合行的未读扣减按聚合计数

- **WHEN** 点开一条 `aggregated_count` 为 3 的聚合通知
- **THEN** 未读数按 3 扣减（而非按 1），随后以响应体服务端计数为准

#### Scenario: 失败不做减法回滚

- **WHEN** 已读请求失败
- **THEN** 红点与计数回到最近一次服务端返回值；实现若对本地值做 `-1` 推算即判违例

### Requirement: 通知呈现复用既有提示与骨架设施且不引入常驻连接

系统 SHALL 用既有骨架、门禁、提示目录与归一层呈现通知页的各状态，MUST NOT 引入常驻流、进度条、toast 或新的动效类。

#### Scenario: 上游不可达时仍是链路失败档

- **WHEN** 通知列表取数得到 502 且体为 `{"error":"backend unavailable"}`
- **THEN** 呈现链路不可用的区块级提示而 NOT 未登录或空态，播报侧按触发源选择（首屏自动取数走 polite、点击重试走 alert），两路判据独立存在且 MUST NOT 写成合取

#### Scenario: 依赖清单零新增

- **WHEN** 检查本单元前后两端依赖清单
- **THEN** 无新增运行时依赖；引入 WebSocket/SSE 客户端库即判违例
