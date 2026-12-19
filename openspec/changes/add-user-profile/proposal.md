# add-user-profile

状态：propose（待人工批准；批准前不写产品代码，`AGENTS.md` 规则 1/2）。三个用户模块变更的第一个（A 链），依赖见 Impact 末段。

## Why

`user_account` 没有任何可展示的身份列。实测该表全部列为 `id/email/email_normalized/password_hash/status/failed_login_count/last_failed_login_at/locked_until/email_verified_at/created_at/updated_at/deleted_at`（`backend/src/main/resources/db/migration/V2__user_authentication.sql:13-25`），没有昵称、handle、头像、简介、兴趣标签；对外视图 `AuthDtos.UserPublic` 逐字为 `id, email, status, createdAt`（`backend/src/main/java/com/example/app/auth/AuthDtos.java:46`）。全站因此没有「这个人是谁」的正面回答：读者看到的作者标识只有一条邮箱掩码（`avatarSeed`/`authorLabel`，`frontend/src/content/post-engagement.ts:46-73`），个人中心、他人主页、私信寻址三件事同时无处落地。

第二个动因是一处必须现在钉死的耦合判断：`UserPublic` 是闭合四字段白名单，注释明写「多一个字段等于放开一个字段」（`AuthDtos.java:44-52`），稳态规格另有白名单外任何键出现即判违例的条文（`openspec/changes/add-user-authentication/specs/authentication/spec.md:89`）。把资料字段塞进它是认证域契约变更，会连带触发 15 条端点计数断言与认证域锁值。所以资料必须是**另立的具名视图与另立的 capability**，照仓内既有裁决「同前缀新增子资源即另立能力、不 MODIFIED 旧能力」（`openspec/changes/add-post-engagement/proposal.md:26-28`）。

第三，三份前置事实决定了本单元的骨架顺序，不写清就会做出假达标：

- **认人机制跨不出去**。`CurrentUser`/`OptionalCurrentUser`/`PostAuthorDirectory` 全住在 `post` 包、解析器注册在 `PostConfig`（`post/CurrentUserArgumentResolver.java:66-88`）。ADR-0012:35 已预告「出现第三类需要当前用户的入口则把认人下沉为显式 `CurrentUserReader` 端口」，用户模块正是那第三类。同时 ADR-0012:34 记着坑：组件层豁免面恰为两件，新建包会被 `ResponseSurfaceArchitectureTest` 判红，**正确动作是登记而非放宽守卫**。
- **失败态今天不可分辨**。`lib/notice-normalize.ts` 按响应体键集合分派，profile 域将要产出的四种形状今天全落 `generic_failure`：`404 {error,handle}` 因键集不匹配走兜底（`:231`）、`401 {error:"UNAUTHENTICATED"}` 与 `409 {error:"HANDLE_TAKEN"}` 不命中任何码集亦走兜底、`429 {error:"RATE_LIMITED"}` 命中 `AUTH_CONTRACT_CODES` 后仍归通用失败（`:219`）。三种完全不同的遭遇共用一句 "We couldn't finish that request."，用户无法分辨、支持也无从判断。**归一层必须先于页面落地。**
- **SSR 期认不出人**。全仓无 `middleware.ts`、无 cookie 会话，令牌只存 `localStorage['app.accessToken.v1']`（`frontend/src/lib/auth-session.ts`），薄 BFF 只搬 `authorization` 一枚请求头（`frontend/src/lib/bff-forward.ts:34-38`）。私有页首屏只能在客户端取数，骨架是必选项；「未登录访问 `/me`」不能靠重定向解决（没有中间件层可挂、重定向丢返回路径），必须按页内状态呈现。

## What Changes

- **数据**：新增 `V11__user_profile.sql`，四张表——`user_profile`（`user_id` 主键、与 `user_account` 一对一）、`interest_tag`（两级字典，含 24–36 个二级标签的种子插入）、`user_interest`（复合主键即幂等键）、`nickname_change_log`（第一天就建，风控与申诉的最小证据链）。`user_account` 零改动。
- **公开身份双层（ADR-0014）**：非唯一 `nickname`（展示名，2–24 码点）+ 唯一 `handle`（小写寻址标识，`^[a-z0-9_]{4,15}$`）。双层是零先例的决定，必须升格 ADR（`context/decisions/`，现最大编号 0013）。展示名有唯一降级链：`nickname` → 邮箱掩码标签 `authorLabel` → `handle`。
- **后端**：新增包 `com.example.app.userprofile`（`ProfileIssue` 枚举、规则、service、repository、`ProfileViews` 两份具名视图 `ProfileView`/`ProfilePublicView`、`ProfileApiAdvice`）；六条端点——`GET/PUT /api/me/profile`、`PUT /api/me/handle`、`PUT /api/me/interests`、`GET /api/users/{handle}`，另含读侧批量摘要端点供列表用。写侧声明 `CurrentUser`，`/api/users/{handle}` 声明公开可读。
- **认人下移**：新增 `CurrentUserReader` 端口并把 `CurrentUser`/`OptionalCurrentUser` 的凭据抽取逻辑提到跨域位置，`post` 域改为消费该端口。这是 M1 的第一个动作，MUST NOT 用「profile 包自己再解析一遍 authorization 头」绕过——那会产生第二处「什么算可用凭据」的定义。
- **契约**：新增 `contracts/user-profile.openapi.yaml`（OpenAPI 3.0.3、`additionalProperties: false`、复用 `bearerAuth` 与 `components.responses.Error`），同批进 `contracts/contract.lock` 与 `ProfileOpenApiContractTest.LOCKED_SHA256`，并 `make contract-doc` 重生成 `contracts/index.md`。
- **前端**：新路由组 `frontend/src/app/(account)/`（`/me`、`/me/edit`、`/u/[handle]` + 域内 `not-found.tsx`，照 `(posts)/not-found.tsx` 先例，全仓现仅此一份域内 404）；七件最小新增件——`content/profile.ts`、`content/profile-copy.ts`、`lib/api/profile.ts`、`components/profile/profile-failure.ts`、`components/profile/profile-avatar.tsx`、`app/(account)/not-found.tsx`、归一层分支与 `PROFILE_CONTRACT_CODES` 及其测试。路由常量按既有两条裁决登记：静态段进 `ROUTES` 与 `Route` 联合（`ME`、`PROFILE_EDIT`），`/u/{handle}` 是「前缀 + 动态段」按 D-12 不进联合、只导出 `PROFILE_HANDLE_PREFIX`（`frontend/src/lib/routes.ts:26-28`、`:37`）。
- **状态口径**：三页七态（加载中 / 空 / 正常 / 失败 / 无权限 / 部分缺失 / 写入在途）按交互方案的 P0–P6 区块仲裁序与 Q0–Q2 页面级仲裁序落地，含十五项异常场景。全套复用既有设施：骨架 `HomeBlockSkeleton`、门禁 `SignInGate`、字段提示 `Notice slot="field"`、失败条 `posts-feed.tsx:172-187` 形态。
- **顶栏账号区**：`components/site-chrome/site-header.tsx:91-119` 现有 CTA 位旁新增账号区槽位——已解析出凭据时给指向 `/me` 的入口、确认无凭据时给指向登录页的入口，两种情形都可见（呈现入口而不是隐藏），首帧给等高占位避免登录文案闪现。没有这一条，`/me` 是一座可达但无法被发现的山。

## Impact

- **受影响的 specs**：新增 capability `user-profile`（本目录 delta，12 条 Requirement / 35 个 Scenario）；MODIFIED `homepage-site-chrome`「全站顶栏与 Hero 出血相接」（本目录另有一份 delta，1 条 Requirement / 5 个 Scenario）。MODIFIED 的判据是枚举外新增而非「改了就算改」：该 Requirement 正文逐字枚举顶栏内容为「品牌标识、导航项、AI 入口 CTA 与移动端菜单按钮」（`openspec/specs/homepage-site-chrome/spec.md:8`），账号区是第五个槽位，按 `openspec/AGENTS.md:45` 规则 5 必须整段替换（含新增 Scenario），不可只写增量。同时逐条核对 `openspec/specs/posts/spec.md` 的 11 条与 `typed-response-surface/spec.md` 的 6 条后确认：本单元不新增也不改动 `PostView`/`UserPublic` 的任何键，故不触发这两份规格的整段替换。
- **在册前置缺口**：登录闭环未交付（见下「依赖」条），本单元的「已登录」分支只能以测试注入凭据取证。
- **合规缺口**：举报入口不在本单元，归 C 链 `add-user-direct-messages`（私信引入陌生人内容后才有举报的必要条件）。
- **后端 main**：迁移 `V11__user_profile.sql`；新包 `userprofile`（约 9 个类）；改 `AuthSecurityConfig` 补 `/api/users/**` 匿名放行行——该类是六组路径常量 + `anyRequest().authenticated()` 的 fail-closed 结构（`auth/AuthSecurityConfig.java:63-190`），**漏写表现为匿名请求被拒成空体 403 而不是「不开放」**，前端看起来完全正常，属最难发现的一类缺陷；改 `PostConfig` 所在解析器注册点与新端口装配。
- **后端守卫**：`ResponseSurfaceArchitectureTest.ALLOWED_BY_PACKAGE` 登记 `com.example.app.userprofile` 新出参，`FORBIDDEN` 登记域对象；**MUST NOT 动任何「豁免面恰为 N 件」的断言**（ADR-0012:34）。
- **前端**：`lib/notice-normalize.ts` 新增分支与 `PROFILE_CONTRACT_CODES`（仿 `RANKING_CONTRACT_CODES` 形态，按 R15 与契约枚举做差集比对，不手抄第二份口径）；`content/post-engagement.ts` 的 `AVATAR_CLASS` 类串目前是 `components/posts/comment-item.tsx:21` 的模块内未导出常量，正确动作是**提到 `content/` 层常量并让评论件同批改引用**，不是在 profile 件里另抄同值类串。
- **规则文档**：`.codebuddy/rules/api-conventions.md` §2 现写「没有分页：无 `page`/`offset`/`cursor`」「要加分页，先开变更」。本单元为 `/api/users/{handle}` 的公开列表引入 keyset 游标，归档时须按实现真值校正该节（与 B、C 两链同批收敛，避免三份各说各话）。
- **风险与回滚**：最大风险不是视觉而是身份口径——昵称补上后是 ADR-0013:44 预告的「方案 F 成为正解、掩码标签退为兜底」时刻，降级链若不在同一变更写清，个人中心与通知列表会出现两套作者标识。次风险是 `CurrentUser` 族上移波及已归档的 post 域测试。回滚路径：V11 只新增表与索引、不 ALTER 既有表，回滚即停用新端点与路由组，`user_account` 与认证域锁值零影响。
- **依赖**：`add-frontend-auth-pages`（M0 登录闭环，其 P-1~P-5 待人工裁决）与 backlog 条目 `add-auth-bff-same-origin-forwarding`。全仓今天没有任何令牌写入路径（`frontend/src/lib/auth-session.ts:3-6` 明文），「已登录」在真实浏览器里**尚不可观测为真**；本单元完整实现登录分支并以测试注入凭据取证，MUST NOT 为让界面好看而伪造已登录态。按 A → B → C 顺序实施与归档：本变更 → `add-user-notifications` → `add-user-direct-messages`。

## Out of Scope

1. 头像上传通道。无对象存储依赖、无 multipart 先例，MVP 的头像就是「首字母 + `user_id` 色值哈希」的确定性字块（复用 `avatarSeed`），零上传、零网络图，因此也不存在「头像加载中/加载失败」两态。`avatar_key` 列先建，通道后续单独立项。明确不接 Gravatar——向第三方外发邮箱哈希属对外提供个人信息。
2. 关注/粉丝关系。`tasks/backlog.md` 与全部 `tasks/sessions/` 对 follower 类关键词零命中，任何「仅互关可发起」的范式今天都无数据支撑。
3. 403 的新文案档。profile 域的读是本人或公开、写只认本人令牌，M1 内几乎没有稳定的 403 触发路径；造一个永不触发的状态就是负债。403 暂落 `generic_failure`，但归一层里 403 与 401 必须保持可分（防「重登录—再失败」死循环，`post/PostAccessDeniedException.java:11-12` 在册警告）。
4. 「发消息」入口。私信是 C 链交付物，提前放一个无承载端点的入口就是新增死链（同类裁决见 `frontend/src/lib/routes.ts:12-13`），也不借用 `feature_disabled` 档去解释一个尚未存在的功能。
5. 举报入口、通知与私信、暗色模式、i18n（全站英文单语，`app/layout.jsx:5-6`）、`UserPublic` 键集变更、兴趣标签进推荐召回的建模收益。
