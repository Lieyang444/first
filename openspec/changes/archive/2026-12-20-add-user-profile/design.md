# Design — add-user-profile

只写决策与备选，行为承诺在 `specs/user-profile/spec.md`。引用的行号均为撰写时的实测位置。

## 0. 既有约束对齐

无信封（成功体就是资源本身，`api-conventions.md:12-14`）；无体响应一律 204；空列表返回空数组而非 404（`:37`）；`detail` 是给人读的中文、机器判据只依赖 `error` 码、不回显原始报文（`:52-58`）；禁止配置 CORS（`:66`）；没有 ETag、没有 Idempotency-Key（`:63`）；字段度量以 Unicode 码点为口径且一次只报一个字段（`openspec/specs/posts/spec.md:115`，实现侧须 `Array.from(s).length`，MUST NOT `str.length`）。前端侧：全站零 `loading.tsx`/`error.tsx`/ErrorBoundary/toast/spinner，文案只有 `lib/notices.ts` 与 `content/*-copy.ts` 两处合法出处，播报属性按渲染侧分岔且禁止合取（R13），失败态 `aria-busy` 是键整体缺席而不是写 `"false"`（R12）。

## D-1 资料另立视图，不碰 `UserPublic`

`UserPublic` 四字段是闭合白名单（`AuthDtos.java:44-52`），扩一个键就是放开一个键，且会连带认证域契约锁值与 15 条端点计数断言。改为新增 `ProfileView`（本人视角）与 `ProfilePublicView`（他人视角），两份都是登记在册的具名 record。**两份视图的键集差集固定**：实测差集恰为 `{user_id, updated_at}`（11 键对 9 键），差集里的那些键在公开视图里是**整键缺席**而不是置 `null`——把一个对外不该存在的键摆成 `null`，等于对访客宣称「这里有值、只是不给你看」，而缺席才表达「这份事实对你不存在」。「键必出、值可为 null」讲的是**另一件事、另一批键**：两份视图都有的可空字段（`bio`/`avatar_key`）在未设置时键仍在场、值为 `null`（`api-conventions.md` §2「可空字段照常输出并带 null，不省略键」）；本域另有一枚 `bookmark_count` 两份都在、访客侧恒为 `null`，它不是差集成员，那条口径见契约的公开视图条目，别拿它来推翻上面那句差集判断。

备选：给 `UserPublic` 加 `nickname`。否决——认证域白名单是安全边界而非省事开关。

## D-2 展示名与寻址标识双层（ADR-0014）

`nickname` 不建唯一索引，`handle` 建唯一索引且小写归一。依据是 Discord 的公开复盘：强制显示名唯一迫使约三分之一活跃用户改名，判别码补位方案近一半好友请求因输错失败。在**没有关注关系**的现实下，`handle` 是唯一可行的寻址方式（`/u/{handle}` 深链与后续私信发起都走它）。

度量取公开产品的真实值并按最小必要收窄（PIPL 第 5/6/19 条）：昵称 2–24 码点（X 显示名 50、Reddit 30、Discord display 1–32 非唯一、小红书 2–24）；handle `^[a-z0-9_]{4,15}$`（X 4–15 仅 `A–Z0–9_`、Discord 强制小写全站唯一）；简介 150 码点（Instagram 150、X 160、Reddit 200）。**这组数字是按外部真实值收窄的产品决定，不是仓内既有约束**，人若要改，改一处（规则常量 + 契约 + 文案）即可。

频率：昵称 7 天 ≤ 2 次、handle 30 天 ≤ 1 次；证据落 `nickname_change_log(user_id, old_value, new_value, occurred_at)`，第一天就建，不留「以后补」。

**DDL 列宽取上界度量值的 ×2（实施期实测决定，2026-12-19）**：`user_profile.nickname` `VARCHAR(48)`、`bio` `VARCHAR(400)`、`nickname_change_log` 的 `old_value`/`new_value` 各 `VARCHAR(48)`；`handle` 不放大（`^[a-z0-9_]{4,15}$` 是 ASCII 闭集，15 字符即物理上界）。依据是两库对「长度」的计数单位不同：实测 H2 2.5.252 `MODE=MySQL` 下 `CHARACTER_LENGTH('🧭🧭') = 4`——它按 **UTF-16 code unit** 计，一枚非 BMP emoji 占 2，故 `VARCHAR(24)` 会拒掉 24 枚合法 emoji；MySQL 的 `utf8mb4` `VARCHAR(n)` 按**字符**计，同样 24 枚能存。若列宽与上界度量值同数，就出现「应用层放行、库层拒收」的 500，而应用层的 24 码点校验本身是正确的。**校验口径一字未动**：契约 `maxLength: 24`（`contracts/user-profile.openapi.yaml:292`）与 `ProfileRules` 的 `codePointCount` 判据（`backend/src/main/java/com/example/app/userprofile/ProfileRules.java:90`）都保持原值——放大的是物理容器，不是产品度量；把库列当校验手段会让同一份输入在两库得到不同状态码。V11 未入库跟踪，本次调整无迁移风险。

## D-3 展示名降级链是唯一出处

`nickname` → `authorLabel`（邮箱掩码，ADR-0013:21）→ `handle`。注册流程今天不收集昵称（`auth/JdbcUserAccountRepository.java:63-85` 的 INSERT 列清单无昵称），存量用户新列全为空，所以降级链不是兜底而是**主路径**：不写清就会同时存在两套作者标识。链的实现位置只有一处（后端服务侧解析出的展示串），前端只渲染。

## D-4 三条 PUT 拆开，语义是整体替换

`PUT /api/me/profile`（昵称 + 简介）、`PUT /api/me/handle`、`PUT /api/me/interests`。拆开而非合一的理由：昵称与 handle 的**频率与审核口径不同**，合一会让「改昵称失败」与「handle 已被占用」互相覆盖成一句失败。整体替换语义与文章域一致（「请求体即新全集」，`openspec/specs/posts/spec.md:58`）。`PUT /api/me/interests` 用复合主键 delete+insert 表达整批替换，天然幂等。

字段校验失败沿用 task/posts 域既有形状 `{"errors":{"<字段>":"中文文案"}}` + 400（至多一键），MUST NOT 与 ranking/auth 域的 422 `INVALID_PAYLOAD` 在同一域内混用。

## D-5 认人下移为 `CurrentUserReader` 端口

新增端口承载「从请求里抽出可用凭据并解析成用户 id」这一件事，`post` 域与 `userprofile` 域共同消费。ADR-0012:35 已经预告这一步，用户模块是触发条件。备选「profile 包自己解析一遍 `authorization`」明确否决：那会让「什么算可用凭据」出现第二处定义，而 `CurrentUserArgumentResolver.java:72-74` 明令五种成因（无头、前缀非 Bearer、令牌值为空、接缝未装配、令牌不存活）合流为单一 401、不得细分——多一处定义就多一处可能开始细分。

守卫侧：新建包会被 `ResponseSurfaceArchitectureTest` 判红，**登记而非放宽**；`FORBIDDEN` 同批登记域对象，避免「先放宽豁免面再补登记」的欠账。

## D-6 404 走 `notFound()`，409 走 profile-failure

`/u/{handle}` 不存在时有两条等价路径：（甲）归一层加一条 `isExactly(keys, ['error','handle'])` → `resource_missing`；（乙）RSC 侧直接 `notFound()`，由域内 `app/(account)/not-found.tsx` 承载，有 `app/(posts)/not-found.tsx` 先例。**裁决：乙**——更省，且「整页不可寻址」本来就该是页面级 Q0 而不是区块级失败。写侧的 `409 {error:"HANDLE_TAKEN"}` 则必须由新增的 `components/profile/profile-failure.ts` 产出字段级 `field_check` 并把字段键定位为 `handle`（不落整页错误），429 同理由该层单独分支，**分支键是本域码 `RENAME_THROTTLED`**（契约 `Error` 枚举恰三枚 `PROFILE_NOT_FOUND`/`HANDLE_TAKEN`/`RENAME_THROTTLED`，`contracts/user-profile.openapi.yaml:424-427`；消费侧码表与分支已按它落地：`frontend/src/lib/notice-normalize.ts:53` 与 `:296-299`——后者把它归为通用失败，因为目录里没有一档能如实陈述「改名太频繁」）。**MUST NOT 拿认证域的 `RATE_LIMITED` 当本域 429 的分支键**：它是 `AUTH_ISSUE_CODES` 封闭集合内的认证域档位（`lib/notices.ts:93`、`:105`），本目录按 R7-S1 就不含认证域条目（`lib/notices.ts:9`），而本域后端从不发它——按它分支的后果是 §5.4 的「太频繁 + 还要等多久」分支永不触发，症状只是「有失败提示、唯独没有等待时长」，不是任何既有判据会直接判红的形态。等待时长的唯一出口是 429 的 `Retry-After` 头（规格第 4 条 Requirement），实测前端目前还没有任何读取点。

因此**归一层的改动排在页面之前**：`PROFILE_CONTRACT_CODES` 码集（按 R15 与 `contracts/user-profile.openapi.yaml` 的枚举做差集测试，不手抄）+ profile-failure 分支 + 对应测试。

## D-7 SSR 认身：推荐甲，未裁决则按乙实施（待人工裁决）

甲：M0 登录闭环把令牌同时落 httpOnly cookie，或让薄 BFF 能从 cookie 搬 `authorization`，则 `/me`、`/me/edit` 首屏可 RSC 直出真实资料，加载态只剩续拉与写请求，失败可自然走直出侧（`posts-list.tsx:179` 先例）。
乙：SSR 直出骨架、客户端取数。此时「首屏自动取数失败」既不是直出节点也不是用户动作触发，**必须新增一条播报判据**（自绘失败条 + `role="status"` + `aria-live="polite"`，借用 `posts-feed.tsx:168-171`「宁愿自绘也不用 `Notice`」的手法绕开 `Notice` 的 side 二选一），且该判据须自带两个反向自检（不得写成 alert/aria-live 合取；不得把 `alert` 用在无用户动作的失败上）。

状态矩阵按与方案无关的方式设计，两条路都成立，差异只在「加载中」与「错误提示」两态的播报列。**本单元 tasks 的 §0 设了裁决闸口**：未裁决时按乙实施并明确登记该新增判据为乙方案专属。

## D-8 并发编辑：最后写赢（建议采纳）

三选一里选「最后写赢」并写进规格：`version` 列乐观锁与 `updatedAt` 前置条件都要动契约、锁值与两侧测试，而仓内明写没有 ETag、没有 Idempotency-Key（`api-conventions.md:63`）、没有 `version` 业务字段先例，资料编辑的并发概率也显著低于文章协作。代价（另一标签页的修改被覆盖）如实登记。若人裁决改做乐观锁，409 形状可直接复用 `post/PostConflictException.java:18` 的 `PostConflict`。

## D-9 `aria-describedby` 字段关联本次落地（生产首例）

`noticeFieldDomId(fieldId) = 'notice-for-' + fieldId` 派生式已在 `components/notice.tsx:51-53` 存在、`Notice` 的 field 槽位也已自动带 `id`，但生产组件从未消费（控件侧引用只写在测试里），现有表单用的是一条整表指引 `data-posts-field-guidance`。本次消费它：读屏用户焦点落在字段时能直接听到错误原因。代价是新增一条判据（在 `notice-component.test.tsx` 现有断言面上加实现侧引用断言）。

## D-10 可空性在 schema 单点定义，UI 只认归一后的 null

后端可完全不回该键 → `.nullish()`；后端明写 null → `.nullable()`；只有派生/集合类字段允许 `.default()`。本域 `bio`/`avatar_key` 用 `.nullish()`（实测 `frontend/src/content/profile.ts:101-102`；两枚计数 `post_count`/`bookmark_count` 同为 `.nullish()` 且 MUST NOT `.default(0)`，实测 `:104-105`），`handle`/`nickname` 与公开视图事实行用 `.nullable()`（实测 `:98-99`、`:123-124`；后端明写 null 且键必出；`.nullish()`/`.nullable()` 的在册范本是 `content/post-engagement.ts:103-106`、`content/attractions.ts:45-52`）。**原清单里的 `website` 已删——本域根本没有这个字段**（全仓 `contracts/user-profile.openapi.yaml` 的 11 键与 `content/profile.ts` 的 schema 都无该键，它是从别域范本顺手抄来的幽灵项，照它写会得到一个永远为 undefined 的"可空字段"）。缺什么就少什么、不少形状：`bio` 为 null 则整段缺席不留空 `<p>`；计数缺键则该位整位缺席，绝不补 `0` 或 `NaN`（`content/posts.ts:95`、`:172` 在册禁例）；时间不可解析则不渲染 `<time>`（一个 Invalid Date 比没有日期更糟，`components/posts/comment-item.tsx:90`）。日志分级：数据「少」是 `warn`、「读不到」是 `error`。

## D-11 写侧不用乐观，开关型动作用唯一在册时序

`/me/edit` 整体保存：提交中按钮 `disabled` + label `Save`→`Saving` + `submittingRef` 防连点；成功用响应体整体覆盖本地态（不做本地合并、无成功提示、无 undo 条——仓内零成功提示设施，「界面自己变了就是反馈」）；失败清失败标记但**绝不清空输入**（`components/posts/comment-section.tsx:110`：失败不该让人重打一遍），且不回滚成服务端旧值——用户刚写的东西比旧值更有权。开关型动作（本域暂无，C 链的私信开关沿用）走 `components/posts/vote-buttons.tsx:8-9,92-116` 那条被注释钉死的时序：改本地态 → 发请求 → 用响应覆盖 → 失败回滚到请求前的态加一行提示，MUST NOT 回滚成推算值。

## D-12 迁移与回滚

`V11__user_profile.sql`：四张表 + 独立 `CREATE INDEX` 语句（MySQL 与 H2 都不支持 partial index）、省略 `ENGINE`/`CHARSET`、不用 `TIMESTAMP`、不用 CHECK 与生成列、`created_at` 靠 DDL 默认值 + 插入后指名回读、`updated_at` 每条 UPDATE 显式带参（`database-conventions.md:12-24`、`:40-41`、`:48`）、跨域不建库级外键（`user_account` 所有权不在本域）。`interest_tag` 的种子 INSERT 与 DDL 同批（字典为空则 `/me/edit` 无从选择）。
**双引擎取证**：V4 至今只有 H2 证据是在册教训（`tasks/sessions/2026-12-17-add-post-engagement.md:5`），本迁移必须真跑一次 MySQL 侧，跑不了就照既有做法登记「仅 H2 实测，MySQL 侧待活库复验」，MUST NOT 声称双向已验。
回滚：只新增表、不 ALTER 既有表，回滚即停用端点与路由组。

## D-13 已知偏差登记（与研究报告的三处口径差异）

1. 报告 §3.3/§6 的迁移切分自相矛盾（一处「V13/V14 + 三张表」，另一处把四张 DM 表全写进 `V13`）。本次把表按链重新归口：A 链 V11（资料四表）、B 链 V12（通知两表 + `dm_block`）、C 链 V13（会话三表 + 举报表），一链一迁移，避免 C 链的拉黑表被 B 链的过滤分支引用却不存在的死锁。
2. 报告 §5 称「历史署名不追溯（改名后旧通知与消息仍显示当时快照）」，但同一份报告 §4.2 又要求 actor 展示走批量端口实时解析。两者不可同时成立。本单元裁决：**内容快照冻结（`snapshot_title`/`snapshot_excerpt` 落库），人名不冻结（实时解析）**。落一份人名快照会造出第二处名字出处，且与降级链唯一出处冲突。该裁决须在 ADR-0014 里写成 rename 的可观察后果。
3. 报告只给 HTTP 状态码与「稳定错误码」纪律，未给码名字符串。本单元的 `ProfileIssue` 码名（`HANDLE_TAKEN`、`PROFILE_NOT_FOUND`、`RENAME_THROTTLED`、`INVALID_HANDLE`）是**本变更自行设计**，命名沿用仓内 SCREAMING_SNAKE 与域内枚举惯例（`AuthIssue` 10 常量各带 status + detail）。**但「同批进契约枚举」只适用于前三枚**：契约 `Error.error` 的 enum 恰三枚 `PROFILE_NOT_FOUND`/`HANDLE_TAKEN`/`RENAME_THROTTLED`（实测 `contracts/user-profile.openapi.yaml:424-427`），`INVALID_HANDLE` 走 400 的字段级形状 `{"errors":{"handle":…}}`、**刻意不入枚举**——「形态非法」与「已被占用」是两条独立通路（前者可改输入立刻重试、后者要换一个值），把前者塞进那三枚会让同一成因有两种对外形态（同一口径见检查点 §7 与 `contracts/user-profile.openapi.yaml:527`）。
