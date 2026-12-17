# 0013 - 互动域三条承重口径：可缺席调用者、掩码邮箱作者标识、评论计数不写 `posts.reply_count`

- 状态：accepted
- 日期：2026-12-17
- 关联：单元 add-post-engagement（`openspec/changes/add-post-engagement/`，design D-2/D-3/D-6 的升格）；实现见 `backend/src/main/java/com/example/app/post/OptionalCurrentUser.java`、`OptionalCurrentUserArgumentResolver.java`、`PostAuthorDirectory.java`、`JdbcPostAuthorDirectory.java`、`JdbcPostCommentRepository.java`；前置 ADR-0012（`CurrentUser` 与解析器注册口径）、ADR-0008（错误体形状）、ADR-0007（MySQL + Flyway + JdbcTemplate）；上游在册决定 `PostViews.java:13`（`authorId` 不在视图里）、`JdbcRankingQueryRepository`（跨域读 `posts.reply_count`）

摘要：互动域（评论/投票/收藏）有三件事在仓内零先例、且各自的反面写法都更省事，因此单独记一条。一是公开读端点需要知道"调用者是谁"但**缺凭据时不得失败**，解法是给 ADR-0012 的解析器族加第二个类型 `OptionalCurrentUser`，并刻意让写侧显形、读侧静默降级。二是公开评论的作者标识既不能出 `email` 也不能出 `author_id`，改由后端生成"邮箱本地部分前 3 码点 + `***`"的掩码标签，经一个只读端口批量取。三是评论计数走 `COUNT(*)`，MUST NOT 写 `posts.reply_count`——那是一列首页热门榜正在按它排序、且契约已归档的承重列。三条的共同点是：**便宜的做法会把代价挪到没人看护的地方**（链层 403、可枚举的用户面、无人评审的已归档排序契约）。

## 背景

投票数、收藏态、评论的"我能不能删"都要读调用者身份，但这批端点未登录也必须可读——未登录读者看赞同数是正常需求。ADR-0012 交付的 `CurrentUser` 是 fail-closed 的：`resolveArgument` 在头缺失、前缀不符、令牌值为空、接缝缺席、令牌不存活五种成因下一律抛 `PostAccessDeniedException`。直接复用它，`GET /api/posts/{id}/vote` 会对匿名读者回 401，把一条公开读端点变成登录墙。

作者标识的问题是 `user_account` 既没有昵称列也没有头像列（`AuthDtos.UserPublic` = `id, email, status, createdAt`），而评论列表是公开端点，所以"显示评论者是谁"这件事没有现成的安全字段可用。

评论计数的问题是历史包袱：`posts.reply_count` 从 V1 占位表就存在，看起来正好是为"这帖子有多少回复"准备的，写它几乎零成本。但 V3 迁移头注逐字写明它和 `published_at` 一样是首页的承重列——`JdbcRankingQueryRepository` 按 `ORDER BY reply_count DESC` 读它，而首页那部分契约已经归档。

## 决策

**其一，读侧新增 `OptionalCurrentUser`，与 `CurrentUser` 共用抽取逻辑但失败口径相反。** 新类型只被 `OptionalCurrentUserArgumentResolver` 认领，`resolveArgument` **永不抛**：上述五种凭据不可用成因一律解析成"缺席"。两个解析器调用同一个静态抽取方法（住在 `CurrentUserArgumentResolver` 里），所以"什么算可用凭据"仍只有一处定义；注册仍在 `PostConfig` 那**一个** `WebMvcConfigurer` bean 里 `addArgumentResolvers` 追加，MUST NOT 新建第二个 config。这条决策的实质是**承认并固化一处刻意的不对称**：写侧的认证失败必须显形（401 是本域形状、有文案），读侧的认证失败必须静默降级，因为读侧失败没有任何可补救动作——弹登录框是打断，把计数藏起来是撒谎。它带来的真实歧义（`myVote: null` 既可能是"没投过票"也可能是"没识别出身份"）不交给后端消解，而是写进规格由前端消解：前端手里有没有令牌是它自己的事实（`readAccessToken()`），据此显示真实态或登录引导。MUST NOT 为了让后端"自证身份"而在读侧回 401。

**其二，公开作者标识取掩码邮箱前缀，由后端生成，视图里没有 `author_id`。** 规则是 `user_account.email` 本地部分的前 3 个码点 + `"***"`（本地部分不足 3 码点则全取再加 `"***"`），落 wire 键 `authorLabel`。取前 3 码点而不是完整邮箱是隐私上界的选择：3 个字符的组合空间远小于邮箱本身、无法据此还原地址，同时足以让两条评论在视觉上可区分。头像不引入任何图片素材，由前端按 `authorLabel` 做**确定性**首字符与调色，MUST NOT 用随机色（刷新一次换一色会让同一个人看起来像两个人）。取数走新增的 `PostAuthorDirectory`：一个**只有批量方法**（`Map<Long,String> labelsOf(Collection<Long> ids)`）、**没有写路径**的只读端口，空集输入不发 SQL。跨域读表本身有先例（`JdbcRankingQueryRepository` 早已跨域读 `posts`），因此本条真正的新东西不是"跨域读"，而是"跨域读的形态必须是只读端口 + 批量"。

**其三，评论计数用 `COUNT`，`posts.reply_count` 保持"无写入者"的原状。** 评论写路径 MUST NOT 更新该列。列表响应里内嵌至多 5 条回复（窗口是常数，响应上界可静态算出）加**精确的** `replyCount`（值来自 COUNT），超出窗口由 `GET /api/posts/{id}/comments/{commentId}/replies` 取；回复一次 `WHERE parent_id IN (...)` 批量捞回分组，避免"一页 20 条评论 → 21 次请求"的 N+1。该列至今无写入者这一事实不入本单元修复，单独入 backlog 由首页契约侧裁决。

## 备选方案

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| A（选定）第二个解析器类型 `OptionalCurrentUser`，永不抛 | 公开读天然匿名可达；"可用凭据"口径仍只有一处；身份要求写在参数类型上，读端点是否允许匿名一眼可辨 | 读侧留下 `null` 的真实歧义，须由客户端消歧并写进规格；两个解析器要一起维护，改抽取逻辑会同时影响读写两侧 | 选 |
| B 复用 fail-closed 的 `CurrentUser`，controller 里 try 住 | 不新增类型 | 把认证失败的处置权下放到每个 controller，try 漏一处就是 401 墙、try 宽一处就是把写端点误放行；判定重新变成可复制的碎片，正是 ADR-0012 要消除的东西 | 否 |
| C 在读 controller 里 `@RequestHeader(required = false)` 自行判 | 改动最小 | 同 B，且绕过解析器意味着"什么算可用凭据"出现第二份实现；另外 `AntPathMatcher` 那层若不把子资源路径补进 `permitAll`，匿名请求会在链里被拒成空体 403，根本走不到 controller | 否 |
| D（作者标识）直接出 `email` | 零新增代码 | 公开端点等于把注册邮箱向全网枚举，不可逆的隐私外泄 | 否 |
| E（作者标识）出 `author_id` 让前端渲染"用户 12" | 无需生成标签 | 与 `PostViews.java:13` 的在册决定正面相撞；打开"按 id 枚举用户"的面；对读者也没有信息量 | 否 |
| F（作者标识）新增昵称/头像列与头像素材 | 体验最好 | 属认证域数据模型改动，越出本单元范围；且注册流程今天并不收集昵称，加了列仍是空的 | 否 |
| G（作者标识）逐条查作者 | 实现直白 | 一页评论 N 次查询，把公开端点做成最容易被打穿的面 | 否（故端口只留批量方法） |
| H（计数）写 `posts.reply_count` 增量 | 读评论数变成一次列读取，最省 | 让一个**已归档**的首页排序契约在无人评审的情况下改变语义与真值来源；且增量维护要处理软删回退，任何一处漏更新就永久漂移，而 COUNT 不会 | 否 |
| I（计数）内嵌全量回复不限量 | 前端不用二次请求 | 一条被刷到几千回复的帖子会把首屏撑爆；响应上界不可静态算出 | 否（故窗口 = 5 + 独立回复端点） |

## 后果

- 正面：公开读端点可以在完全无凭据时正常出数，同时保留"有凭据就多给身份相关字段"的能力；`PostAuthorDirectory` 是只读端口，评论域对认证域的数据访问被压成"一个方法、一次查询"，没有反向写入面；`posts.reply_count` 的语义稳定性得到显式保护，首页已归档契约不被互动域顺带动到。
- 代价（明确承认的取舍）：`myVote`/`bookmarked`/`canDelete` 这类字段在读侧存在"未登录"与"无记录"两种解释，规格必须一直写明消歧责任在客户端，这个口径需要每个新读端点遵守，属于长期纪律而不是一次性成本；掩码标签只有 3 个字符，同前缀的两名用户在视觉上可能相同（这是刻意选择的隐私上界，不是缺陷，但前端 MUST NOT 依赖 `authorLabel` 做唯一键，评论的唯一键始终是 `id`）；评论计数走 COUNT 意味着列表页每页要多做聚合查询，且随着评论量增长会变慢——本单元不为此引入缓存或计数器列，若日后需要，那是一次新的、要评审的决策而不是顺手改 `reply_count`。
- 未随本单元实施、已登记移交的项（见 `tasks/backlog.md`）：登录闭环交付后"已投票高亮/收藏填充"两处须真实浏览器手验（测试替身不可替代）；`posts.reply_count` 至今无写入者、首页热门榜实际按恒 0 排序，须由首页契约侧单独裁决；评论楼中楼的无限展开与评论编辑推后。
- 未来什么信号出现时应重新评估：若认证域补上昵称/头像字段（`add-user-authentication` 之后的事），方案 F 成为正解，掩码标签应退化为兜底而非唯一形态；若某篇帖子评论量真的把 COUNT 拖慢到可观测，则应显式引入计数缓存或计数器列并**同时评审首页那个读 `reply_count` 的排序契约**，两者不能分头改。
