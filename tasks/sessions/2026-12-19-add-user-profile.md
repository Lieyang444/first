# checkpoint — add-user-profile 在途 — 2026-12-19（§0 全落定；§1.6 已红转绿收口；§1.1 MySQL 侧已实测；V11 与契约已对账并修掉两处契约写法缺陷；§1.7/§3/§5 仍在途）

> **本文件是活台账，读法**：§1–§11 是开工期（§0 裁决、基线、锚点校正、契约口径）；§12 集合区块范围裁决（他人工位）；§13 是 §1.6 的红证据与两条会决定写法的现场事实；§14 MySQL 侧实测；§15 契约写法缺陷 + §2.2 的排序不可能；§16 §4.1/§4.2 的规则 3 偏离取证 + content 层对账；§17 §6.4 两条判据实测；§18 前端零回归实跑；§19 V11 收口审计；**§20 §2 契约先行收口（三方锁值 / 那条过渡红的六条路径 / 三条"不做"）**；§21 台账-规格一致性审计的全部裁决、一处转述失真、五处同口径 twin（均在 proposal.md，lead 逐条下发后已改毕，其中两处按实测纠偏）。**编号史（两次，别再重犯）**：上一轮 §12 曾与 §13 重号并已改；本轮发现 §13 仍重号一次，真因是 §20 那节插入时误占了 §13 号——凡引用「§13 发现二」（本文件内两处）与 `tasks.md` §1.6 的「检查点 §13/§15」，指的都是 §1.6 红证据那节，文件头本就把 §13 定义成它，因此本轮**只把 §20 那节改号、既有引用一处不动**。

- 位置：本检查点**未改任何产品代码**，只新增本文件与 `context/decisions/0014-*.md`（§0.6），并把 `openspec/changes/add-user-profile/tasks.md` 的 §0 六项勾上、就地登记结论。两侧 submodule 的既有未提交改动（`backend` 的 attractions/openapi WIP、`frontend` 的 feature/homepage-feature-nav WIP）**零回退**。
- 结论：§0 全部可放行。两道人工裁决闸口（0.4/0.5）按 `tasks.md` 自带的默认口径下发实施、不阻塞写页面；其中 **0.5 的三项产品级前置已于 2026-12-19 人工追认**（见 §4），0.4 与 D-8/D-9 仍为待逐条追认的实施性裁决。

## 1. §0.1 实施前基线（未改 `src/` 时实跑，逐字留档供 §6.1 比对）

| 命令 | 实测 | 与台账关系 |
|---|---|---|
| `mvn -B -f backend/pom.xml test` | `Tests run: 1119, Failures: 5, Errors: 0, Skipped: 3`，**BUILD FAILURE** | 与 §0.1 隐含的"后端基线全绿"**不符**，见下文"必须记住的偏差" |
| `cd frontend && timeout 900 npm test` | `Test Files 51 passed (51)` / `Tests 627 passed (627)` | 全绿，这是前端零回归的对照线（后续只允许 ≥ 627 且新增全绿） |
| `npx --no-install openspec validate --all --strict` | `Totals: 29 passed, 3 failed (32 items)` | 与 §0.1 在册文本**逐字吻合**，本变更入台账后 items +1、三条既有失败原样保持 |

后端 5 条既有失败逐字为：`ContractLeakageScanTest.unscannedFiles_areExactlyThoseThatStillFailToParse`、`OpenApiDocumentSetTest.knownParseDefects_areStillBrokenAndStillMatchTheRecordedRootCause`、`OpenApiIndexTest.committedIndex_matchesInMemoryGenerationLineByLine`、`OpenApiLockManifestTest.lockManifest_coversEveryContractFile_matchesMeasuredSha_andHasNoRedundantEntry`、`ranking.OpenApiContractTest.contractHash_matchesLockedSnapshot`。

**必须记住的偏差（下轮必读）**：§0.1 只登记了 openspec 侧三条失败，**没有登记后端这五条**。它们全部由工作树里**未跟踪的 WIP 契约件**（`git status` 里 `?? contracts/attractions.openapi.yaml`、`?? contracts/contract.lock`、`?? contracts/index.md`，以及 `M contracts/posts.openapi.yaml`、`M contracts/home-ranking.openapi.yaml`）造成——即契约锁清单/索引/哈希快照与 WIP 文件不同步。因此本单元的"零回归"口径必须写成**失败集合严格等于这五条**，而不是"mvn 全绿"；且 §2.2 跑 `make contract-check` 与 `make contract-doc` 会**顺带改写** `contract.lock` 与 `index.md`，届时这三条的失败文本会变，**不得**据此认为本单元弄坏了基线，也不得为了让它们变绿去改动与本变更无关的锁值（`harness/guardrails.md:8` 禁止放宽判据）。

## 2. §0.2 规格改动面判定（两半结论不同，已复核）

实扫 delta 目录只两份：`specs/user-profile/spec.md`（12 条 Requirement、35 Scenario）与 `specs/homepage-site-chrome/spec.md`（1 条、5 Scenario），合计 **13 条 Requirement / 40 Scenario**，与 §6.2 的口径一致。

（a）**不触发 MODIFIED**：`specs/posts/spec.md` 的 11 条与 `specs/typed-response-surface/spec.md` 的 6 条逐条比对，本单元不新增、不改动 `PostView`/`AuthDtos.UserPublic` 的任何键（`UserPublic` 四字段钉死），只在独立能力面 `com.example.app.userprofile` 上新增端点。（b）**确认触发 MODIFIED**：`homepage-site-chrome` 那条 Requirement 正文把顶栏内容闭合计为四类，账号区是第五类，须按 `openspec/AGENTS.md:45` 规则 5 整段替换。**归档序 MUST 为 A → B**（B 链的顶栏 delta 是在 A 链归档后的文本上二次整段替换，反序互相覆盖）。

## 3. §0.3 双引擎可移植性前提（读 V1/V2/V10 头注 + 全量 grep 复核）

V1 头注（`V1__homepage_aggregation.sql:1-6`）确立三件双向兼容写法：`BOOLEAN` 代 `TINYINT(1)`、规格内联 `KEY` 拆独立 `CREATE INDEX`、省略 `ENGINE`/`CHARSET`；并点明 `DATETIME(3)`/`DEFAULT CURRENT_TIMESTAMP(3)`/`ON UPDATE`/`AUTO_INCREMENT`/复合主键是 H2 实测点。V2 头注（`V2__user_authentication.sql:1-12`）沿用同纪律并明确**刻意不用**：生成列（两库语法与 NULL 唯一语义有差）、含 `deleted_at` 的唯一索引（NULL 不参与唯一约束 → 语义反向）、`CHECK`（两库报错文本不一致且 V1 无先例，取值校验放应用层）。全量 grep 复核：**13 份迁移里没有任何 `CHECK` 或生成列**，与头注一致。

两处对 §3.1 有直接影响：其一，`TEXT` 的 `DEFAULT ('')` 写法真值在 **V3/V4**（`V3__post_module_columns.sql:24-31`：MySQL 给 TEXT 设字面量默认值会报 1101，必须多一层括号），**不在 V1/V2/V10**；而 V11 的列全是 `VARCHAR(24/15/200/128)` 与 `DATETIME(3)`，**没有 TEXT 列，该约定本次不触发**——若日后把 `bio` 放宽成 TEXT 才需要。其二，`uk_user_profile_handle` 是**单列普通唯一索引**，因此不撞 V2 头注点名的"含 `deleted_at` 的唯一索引"陷阱，可以安全建在 DB 层；`user_profile.user_id` 与 `user_account.id` 的所有权不在本域，**唯一的外键关系走应用层**。（**本节原写「不含可空列／建在不为空的普通列上」，已被 §12 末尾的裁决推翻：`handle` 可空。该结论不受影响的原因见 §12——头注反对的是用可空列表达「未删除者唯一」这种语义反向，而这里要的恰恰是 NULL 互不冲突。读到本节旧措辞时 MUST NOT 据此把 V11 的 `handle` 改回 NOT NULL。MySQL 侧实测两条 NULL 可共存，见 §14。）

## 4. §0.4/§0.5 两道裁决闸口（0.5 三项已于 2026-12-19 人工追认，其中品牌一条被推翻；0.4 与 D-8/D-9 仍按 tasks 自带默认口径）

- **0.4 SSR 认身（design D-7）：按「乙」实施** —— SSR 直出骨架 + 客户端取数。按 tasks 原文要求，**必须新增一条 polite 播报判据并明确登记为乙方案专属**（甲方案下首屏 RSC 直出、不存在该失败时机，判据无意义）。这是本单元两条"必须新增、不可复用既有判据"之一。
- **0.5 并发编辑（D-8）：最后写赢**；**`aria-describedby`（D-9）：本次落地**（生产首例，§6.2 的第二条新增判据）。
- 上一轮三项产品级前置**已于 2026-12-19 人工追认**（原记「沿用在册真值」，其中品牌一条**已被推翻**）：① 品牌命名**定为 `WanderChina`**，故产品码现存的 `TripCopilot` 字面量属**待改名面**而非在册真值——实测生产单一来源 7 个文件（`content/nav.config.ts:11`、`content/ai-scenes.ts:126`+`:23`、`content/auth-page-copy.ts:73`+`:94`、`app/layout.jsx:13-14`、`app/login/page.tsx:12`、`app/register/page.tsx:12`、`components/site/site-header.tsx:6` 注释），测试面 `src/__tests__` 12 处（含 `hero.test.tsx:37`、`ai-scenes.test.tsx:11` 两处 `toMatchInlineSnapshot`）+ `tests/e2e/homepage-hero.spec.ts:34`+`:290`，`openspec/changes/archive/**` 2 处为历史留档不改写；改名同时等于把 `homepage-hero/spec.md:9` 所锁的「design 定稿英文标语」重新宣告为 `Ask WanderChina`（规格正文未钉死字面量，故不触发 MODIFIED，但不得留双文案）。**本单元不做改名**：`src/content/*` 与顶栏账号区此刻由并发实施线程持有，且需一次同步全部 12+2 处断言，须独立排期。② 后端 `detail` 出中文、前端 UI 出英文的分工不变。③ `CurrentUser` 族按 §3.2 上移为跨域 `CurrentUserReader` 端口、`post` 域改消费端口、装配落在既有那个 `WebMvcConfigurer` bean 内（不新建第二个 config）、新包走 `ResponseSurfaceArchitectureTest` 的按包白名单登记。
- 以上四条中，上一条的三项产品级前置（品牌定为 `WanderChina` / `detail` 中文与 UI 英文分工 / `CurrentUserReader` 上移与登记方式）**人已追认（2026-12-19）**；0.4（SSR 按乙）与 D-8 最后写赢、D-9 `aria-describedby` 本次落地仍属**按 tasks §0 默认口径的实施性裁决**，人未逐条批准。若后续人裁决 0.4 为甲，需回滚的是"客户端取数 + polite 播报判据"这一层，页面结构与契约不受影响。

## 5. §0.6 ADR

已立 `context/decisions/0014-two-layer-public-identity-nickname-and-handle.md`（模板 `context/decisions/0000-template.md`）：nickname 可重复、handle 全站唯一且大写归一判重；改名可观察后果按 design D-13 其 2 —— **内容快照冻结、人名不冻结**（历史内容里的人名会随改名变化，这是有意的取舍）。

## 6. 代码锚点校正（Explore 只读核验，18 条里 15 条成立）

四处文档与真值不符，实施按真值走、**不回改文档**：顶栏实际在 `frontend/src/components/site/site-header.tsx`（§5.6 写的 `components/site-chrome/` 不存在；桌面 CTA 在 `:92-103`）；邮箱掩码规则真值在后端 `post/JdbcPostAuthorDirectory.java:36/:39/:83-84`（`MASK_PREFIX_CODE_POINTS`/`MASK_SUFFIX`），**降级链第二级因此直接复用该只读端口 `labelsOf(Collection<Long>)`，MUST NOT 复刻掩码常量、也 MUST NOT 改 `JdbcPostAuthorDirectory`**；`WORD_BUDGET`（12/20/6）在 `frontend/src/lib/notices.ts:18`，不在 `content/*-copy.ts`；`api-conventions.md` 的五条约束分布在 `.codebuddy/rules/` 的 §0/§2/§4。另有一处注释自相矛盾在册待修：`CurrentUserArgumentResolver.java:72-74` 写"五种成因"而 `PostAccessDeniedException.java:22-24` 写"四种"（§1.4 的合流判据以**代码实际成因数**为准，不以任何一侧注释为准）。

## 7. 契约口径与一处端点面的修正（待追认）

下发给契约实施的口径：snake_case；`ProfileView` 11 键有序 `user_id, handle, nickname, display_name, bio, avatar_key, interests, post_count, bookmark_count, updated_at, created_at`；`ProfilePublicView` 9 键，与全集的差集恰为 `{user_id, updated_at}`；`interests` 元素为 `{id, name, parent_name}`；`error` 枚举**只有** `PROFILE_NOT_FOUND`/`HANDLE_TAKEN`/`RENAME_THROTTLED`（`INVALID_HANDLE` 走 400 的 `{"errors":{"handle":…}}`，刻意不进枚举，避免同一成因两种形态）；429 必带 `Retry-After`；404 体 `{error, handle}` 且回显截断 64 码点；`tag_ids` `maxItems: 5`。

**修正**：本单元**不发**公开"批量摘要"HTTP 端点——没有任何 Scenario 覆盖它，发出去就是无判据的死面；批量摘要只作为内网端口存在。改为发 `GET /api/interest-tags`，这是 `/me/edit` 渲染标签选择器的硬缺口。连带后果：本单元不引入 keyset 游标，因此 Impact 里"按实现真值校正 `api-conventions.md` §2 没有分页"一条**在本单元不需要做**（该节已被 WIP 的 `posts.openapi.yaml` 分页改动变 stale，属他人范围，本单元不碰）。

## 8. 遗留与下一步

后端 legacy 用户没有 `user_profile` 行：读侧走 `LEFT JOIN`、写侧用 `INSERT … WHERE NOT EXISTS` 预置 + `UPDATE … WHERE user_id=?` 两步；兴趣整批替换用 `DELETE` + `INSERT`。§0.1 里那五条既有失败**不修、不认领**，按第 1 节口径作为对照线。下一步进 §1 RED（须先实跑看到红并留档红的理由，`AGENTS.md` 规则 3），再进 §3 GREEN。

## 9. 开工后两条推翻本节台账的现场事实（06:40 实测，§6.1 比对以此为准）

**其一，第 1 节那五条后端既有失败已经消失，`make contract-check` 实测 `Tests run: 45, Failures: 0` / BUILD SUCCESS。** 现场可见原因是他人跑了 `make contract-doc` 并同步锁值：`contracts/index.md` mtime 从 01:54 变 06:07、`contracts/contract.lock` 为 05:59，`864af506…`（home-ranking）与 `50b8a1c5…`（posts）已进锁，`OpenApiDocumentSetTest.KNOWN_PARSE_DEFECTS` 与 `ContractLeakageScanTest.REGISTERED_UNSCANNED` 两个在册集合都已被清空。因此对照线**改写为**：`make contract-check` 基线 = 全绿；全量 `mvn -B -f backend/pom.xml test` 基线待 §1 Phase B 重测后按实测登记（届时若为 `Failures: 0` 则第 1 节的"五条"仅作为历史事实保留，不再是放行判据）。这类"基线在别人手里漂移"是本合同仓的常态，**任何收尾比对必须以实施当轮实跑为准，不得引用台账数字**。

**其二，本变更会引入一条刻意的、有到期条件的过渡红，登记在此。** 真值：`backend/src/test/java/com/example/app/contract/OpenApiEndpointCoverageTest.java:180-189` 的 `noDocumentedOperationLacksARuntimeEndpoint()` 判据是「契约有、注册表无 → 必须为空」，类注释明写**本方向不设台账**，且该类 `@SpringBootTest` 注入真实 `RequestMappingHandlerMapping`。§2「契约先行」与它在字面上互斥：契约一落盘、§3 未实现，就会新增**六条**分叉。

裁决是**接受为过渡红**，明确否掉两个替代方案：给该守卫加"契约先行豁免集"实质等于给一条禁止台账的方向开口子，触 `harness/guardrails.md:8` 禁止的"为让守卫变绿而放宽判据"；让 §3 先于 §2 则违反 `tasks.md` 排序与 `AGENTS.md` 规则 3 的 TDD 序。这条红正是规则 3 要求的"实现前的红"，纪律要求的是**留档理由**而不是消掉它。

三条约束使其可自我证明：（1）分叉集合须与下列六条**两向恰等**，多一条少一条都算新问题而非"红得多/红得少"——`GET /api/me/profile`、`PUT /api/me/profile`、`PUT /api/me/handle`、`PUT /api/me/interests`、`GET /api/users/{handle}`、`GET /api/interest-tags`；（2）MUST NOT 写台账、MUST NOT 加 `@Disabled`、MUST NOT 改 `OpenApiEndpointCoverageTest` 一个字；（3）**到期条件 = 六条端点全部落地**，6.1 之前必须核对它已转绿，仍红即不放行。

## 10. 契约端点面终稿（与 proposal.md:21 / tasks §2.1 的"六条含批量摘要端点"不同，已裁决）

发六条 = 上列六个 `METHOD /path`。**不发**公开"批量摘要"端点：35 个 Scenario 无一条覆盖它，契约面上放无判据的端点就是死面，批量展示名只作内网端口（复用 post 域 `PostAuthorDirectory.labelsOf(Collection<Long>)`）。补发 `GET /api/interest-tags`（匿名可读的两级标签字典）是 `/me/edit` 渲染标签选择器唯一的取数出口，属硬缺口；它同样没有 Scenario，因此**必须同时补一条 HTTP 判据**（匿名 200、元素键名与顺序、二级项如何表达父级、种子行数 24–36），否则等于用死面换一个死面。连带后果保留：本单元不引入 keyset 游标，Impact 里"按实现真值校正 `api-conventions.md` §2 没有分页"一条本单元**不做**（该节已被 WIP 的 `posts.openapi.yaml` 分页改动变 stale，属他人范围）。

安全链因此需要**两行**匿名放行（`/api/users/**` 与 `/api/interest-tags` 不同前缀），都须仍在 `anyRequest().authenticated()` 之前，仍不得引入任何 CORS。另按最严口径要求 controller 的路径变量名与契约逐字一致（`/api/users/{handle}` 的变量名必须是 `handle`），因为覆盖守卫是否归一化变量名尚待确认。

## 11. `GET /api/interest-tags` 形状裁决与一条台账纠错

形状（后端在 `ProfileHttpTest` 钉死、契约同步照写）：**裸 JSON 数组、不套信封**（先例是同为匿名可读的 `HomeController#topSpots` → `ResponseEntity<List<TopSpotItem>>`）；元素恰三键、有序、全 required、`additionalProperties: false`，逐字 `id, name, parent_name`，与 `ProfileView.interests` 的元素**逐字同形**，因此契约侧 MUST 把该元素抽成一个可复用 component（`#/components/schemas/InterestTagRef`），让字典 items 与 `interests` items `$ref` 同一份定义，前端 `content/profile.ts` 同样 MUST 复用同一份元素 schema——一个概念两处形状是本仓最忌讳的第二份同值定义。

`parent_name` 而非 `parent_id`（一级项 `null`，二级项填父级 **name**）：改用父 id 会逼 `ProfileView.interests` 一起变形，且前端须在客户端做一次 name join，等于把一处出处拆成两处派生。该口径的**前提是一级标签 name 唯一**，后端已把这条从隐含假设升格为 `ProfileSchemaMigrationTest` 的显式判据。**MUST NOT** 为它在 V11 加唯一索引：唯一性只对 `parent_id IS NULL` 的行成立，需要部分唯一索引，H2/MySQL 均不可移植，且正是 `V2__user_authentication.sql:6` 头注点名的"含可空列的唯一索引语义反向"陷阱。本单元没有标签编辑路径；**若日后新增，唯一性必须在 service 层校验**——这一条写给下一轮，防止有人"顺手修好"成 DB 索引。

排序：一级在前、紧跟其二级、按 `sort` 升序，整体稳定序（非 name 字典序）。契约里**不声明排序**——OpenAPI 数组的序不由 schema 保证，写进契约就是一条判不了红的死约束，实际序由 HTTP 判据钉死。种子 **8 条一级 + 24 条二级 = 32 行**，同时满足 tasks §1.1"总行数 24–36"与 proposal:19"24–36 个二级标签"两种读法；标签名走英文、全 ASCII（选择器 UI 文案属前端英文面，与后端中文 `detail` 分工无关）。

**台账纠错（重要，勾 tasks §1.2 时必须带上）**：tasks §1.2 写的"兴趣超限（单次 ≤5、**总量 ≤10**）"里，"总量 ≤10"是**台账错、不是规格**。已 grep 核实 spec 全文与 35 个 Scenario **无任何一处**出现"总量 ≤10"，该数字只存在于 §1.2 这份派生清单；而 `design.md` D-4 明写三条 PUT 的语义是**整体替换**，单次 ≤5 已蕴含总量 ≤5，于是"总量 ≤10"在该语义下**永远无法单独判红**。契约因此只写 `tag_ids` 的 `maxItems: 5`，不写任何总量表达；实现按**可达的那条**判红（6 个 `tag_ids` → 400 且 `errors.tag_ids`）。登记此条是为防止下一轮有人照 §1.2 原文把死约束加回契约。

## 12. 集合区块的范围裁决：只补「我的帖子」，并因此新增一份 `posts` delta

前端代理发现一个规格与现场的真冲突，值得完整登记。本单元五端点（`GET`/`PUT /api/me/profile`、`PUT /api/me/handle`、`PUT /api/me/interests`、`GET /api/users/{handle}`、`GET /api/interest-tags`）**没有任何一条能返回某个用户的帖子集合**，`contracts/posts.openapi.yaml` 也只有 `pageSize`/`offset`/`cursor`/`sort` 四个参数、无作者过滤，而 `authorId` 在 `PostView`/`PostSummaryView` 里是刻意缺席的。于是 §5.2「我的帖子/我的收藏」与 §5.3「他人集合为空只留一行」一度没有数据源。前端代理**拒绝**为此造一条上游并不存在的 BFF 路由（那会稳定 404，是标准假达标），这个处置正确。

冲突的硬约束只有一条：`specs/user-profile/spec.md:142-145`「续拉失败只出一条提示并保留第一页」的 WHEN 直接写「『我的帖子』或『我的收藏』的**续拉请求**失败」、THEN 要求「撤掉**滚动哨兵**……第一页内容留在原位」。计数方案满足不了它。其余区块判据（区块各自仲裁、可空键整位缺席、脏项丢弃）都不依赖集合端点——「脏项丢弃而其余照常」(`spec.md:166-169`) 由**兴趣标签字典与 `interests` 列表**举证即可，它们在本案真实存在。

人裁决：**只补「我的帖子」一条**。「我的收藏」本单元不做真集合，保持计数仲裁，且文案 MUST NOT 声称那是集合（区块标题不写「我的收藏列表」而只有一行事实；链接措辞是「浏览帖子」而非「我的全部帖子」）。「我的帖子」与 `/u/{handle}` 的他人集合复用既有 cursor 游标（游标只在 `sort=createdAt` 下由服务端发出，MUST NOT 自造 offset）。那条 Scenario 的 WHEN 是「或」，所以只做一条即在字面成立。

实现手段是给既有 `GET /api/posts` 加**一个可选 `author=<handle>` 查询参数**，因此新增 `openspec/changes/add-user-profile/specs/posts/spec.md`（ADDED 1 条 Requirement / 3 Scenario，`npx openspec validate add-user-profile --strict` 已实测通过）。这**推翻了 0.2 原先「不触发 posts 改动面」的结论**：当时只核对了 `PostView`/`UserPublic` 的键不变，漏了"端点面变化同样是能力面变化"这一层。

三条设计裁决值得单独留痕，因为它们都是"故意不做"：其一，**`author` 不校验形态**，无匹配（含形态非法）一律 200 空 `items`、不 404 不 400 —— 校验就要把 handle 形态常量复制进 post 域，而 `userprofile` 已消费 post 域的 `PostAuthorDirectory.labelsOf(...)`，复制会造第二处形态真值、端口化会造 **post↔userprofile 包级环**；且前端只能从 `ProfileView.handle` 取值，非法形态在真实链路上不可达，给它一条 400 就是一条判不了红的死约束（与 §11 的"总量 ≤10"同一类错误）。实现走 post 仓储 SQL 里的 `JOIN user_profile up ON up.user_id = p.author_id AND up.handle = ?`（post 域已有 `JdbcPostAuthorDirectory` 直读 `user_account` 的先例，跨表读不是违纪，跨包反向依赖才是）。其二，**BFF 零改动**：`frontend/src/app/api/posts/route.ts:54-55` 是查询串原样透传、不做参数白名单（注释明写界值与互斥判定全归后端），加白名单等于把校验搬出后端。其三，前端 MUST NOT 在 `handle` 缺失时拼出 `?author=` 空值请求 —— 那会拿到"无此人"的空集并渲染成假空态，是本单元最典型的假达标形状；`handle` 缺失时整块缺席。

同批裁掉一处 DDL 悬点：**`handle` 与 `nickname` 都可空**。`tasks.md` §3.1 按字面把两者与 `avatar_key` 并列、只给后者标可空，但注册早于本变更、`user_account` 里没有 handle，而 `spec.md:83` 要求「不存在或形态非法的 handle 走不可寻址口径」本身就预设 handle 可以处于"还没有"的状态；若 NOT NULL，给 legacy 用户预置 profile 行时无 handle 可写，第一次打开 `/me` 就会整块红。`uk_user_profile_handle` 因此建在**可空列**上，且要在 `ProfileSchemaMigrationTest` 钉住"多个 handle 为 NULL 的行可共存"——这与 `V2__user_authentication.sql:6` 头注不冲突：该头注反对的是把可空 `deleted_at` 放进唯一键表达"未删除者唯一"（语义反向），这里要的恰恰是 NULL 互不冲突。

## 20. §2 契约先行收口：三方锁值、那条过渡红的六条路径、三条"不做"

以下为 2026-12-19 09:2x UTC 实算值（`sha256sum` / 正则扫描，非抄写），§6 逐字引用：

- `contracts/user-profile.openapi.yaml` 实测 SHA-256 = `3dc94e12f7efedbdb385bb32370d45ef70addf6921e5062a3afe0c45224d9938`，且 `contracts/contract.lock` 第 6 行、`ProfileOpenApiContractTest.LOCKED_SHA256` 三处逐字相同。
- `contracts/posts.openapi.yaml` 因追加 `author` 换锁：`50b8a1c58f02474a6e511390c651f1ff19a40ea2be074fce7b5ba1c2fd024c4a` → **`911e6803485026f66c6af7d76a2132e644cbcc801c69d50b7a41959f48dcbec5`**。posts 域**没有** Java 侧锁常量（全仓 `LOCKED_SHA256` 只有 auth / home-ranking / city / user-profile 四处），所以无需改代码。
- 六份契约「实测 / `contract.lock` / `index.md` 锁值列」逐行无漂移：attractions `718db340`、auth `202342fd`、city `75ec77ad`、home-ranking `864af506`、posts `911e6803`、user-profile `3dc94e12`；`contracts/index.md` 现 46 条 operation，锁值前缀分布 15+6+11+2+7+5 = 46，无残留旧值。

**那条过渡红的六条路径**（`OpenApiEndpointCoverageTest.noDocumentedOperationLacksARuntimeEndpoint` 的打印形态，路径变量已被 `ContractIndex.normalizePath` 归一为 `{}`）：`GET /api/me/profile`、`PUT /api/me/profile`、`PUT /api/me/handle`、`PUT /api/me/interests`、`GET /api/users/{}`、`GET /api/interest-tags`。§6.1 前必须核对分叉集合与此六条**逐字相等**；§3 端点落地后应自动归零。顺带一条由归一化推出的结论：该守卫两侧同口径归一变量名，所以 controller 写 `{id}` 也不会判红——仍按契约写 `{handle}`，但变量名不构成返工风险。

三条**刻意的"不做"**，都是为了不在契约里留判不了红的死约束：其一，**本域没有 204**——三条 PUT 一律 200 + 全量 `ProfileView`（design D-11「响应体整体覆盖本地态」+ tasks 1.2「200 返回新全集」+ §5.4 成功反馈是界面自身变化、无 toast，只有拿回全量才不用重取）；`tasks.md` §2.1 状态码串里那个 `204` 是台账残留，MUST NOT 有人去补一个 204 端点凑数。其二，`interest-tags` 不声明数组序、不加分页与查询参数。其三，`author` 无 `pattern`、无新 400 分支（见 §12）。

**401 是独立 schema `Unauthenticated`，enum 恰为 `[UNAUTHENTICATED]`**，与 `Error` 的三枚业务码不同值，因此**不能** `$ref` 复用——复用等于对外宣称 401 会吐那三枚码，而本域没有任何一枚描述"凭据不可用"。两条下游义务已下发：后端 `ProfileHttpTest` MUST 断言 401 体的 `error` **实际值**（只钉键序 `["error","detail"]` 不够），运行时若吐别的码就是契约与实现的真实分叉，须回报裁决而不是改枚举凑绿；前端 `PROFILE_CONTRACT_CODES` 差集测试 MUST 覆盖**两处**枚举，并对 `UNAUTHENTICATED` 进档位表或显式排除给出有理由的登记。

一次结构性教训（值得进 ADR）：**本轮出现两次"A 域契约被 B 侧顺手改动以适配 B 的文本锚点"**。同一条对外事实只留一处出处这条纪律同样适用于文本锚点——凡被别处当锚点用的整行，在同一份文件里不该出现两次（这次的 `required: [error, detail]` 就是）。口径应为：**消费侧不得用契约正文原文当定位锚点，改用 schema 名 + 结构查询**。另需登记一条我自己的误判：我转达的「`:462`/`:533` 同层重复键」不成立，两处父映射分别是 `components.schemas` 与 `components.responses`，同缩进不等于同层；真正的证据是 PyYAML compose 节点树全档扫描 + snakeyaml 双解析均零命中。粗读缩进得出的结论 MUST NOT 直接下发。

**验证边界（§6.4 兜底）**：`make contract-check` 与 `make contract-doc` 当前**跑不起来**（exit=2，停在 test-compile）——backend 模块编译全部 test 源，而 `userprofile/ProfileServiceTest`、`identity/CurrentUserReaderTest`、`guard/ResponseSurfaceArchitectureTest:68-74` 引用尚未落地的主代码，`-Dtest` 过滤器不缩小编译面。这不是事故而是 §1.8 要求红的实证。契约守卫可独立执行的部分实测 **42/42 绿**（含 `ProfileOpenApiContractTest` 全 7 条、`OpenApiDocumentSetTest`、`OpenApiLockManifestTest`、`ContractLeakageScanTest`、`DesignPaperCrossCheckTest`、`OpenApiIndexTest`、auth/city/ranking 三份域契约测试），日志 `/root/workspaces/test1/profile-contract-check.log` 与 `-2.log`；两个 `@SpringBootTest` 成员（`OpenApiEndpointCoverageTest`、`auth/AuthErrorBodyKeyContractTest`）待编译恢复。`contracts/index.md` 是走 `ContractIndex` 同一条写盘分支生成的（`CONTRACT_WRITE=true` + `-Dcontract.write=true`，生成器有 `generationIsDeterministic` 自证），因此官方入口 `make contract-doc` 尚未执行过，§6.4 复跑应为 0 差异。

## 13. §1.6 归一层 RED 已实跑留档，附两条会决定 §1.7 写法的现场事实

文件 `frontend/src/__tests__/notice-normalize.test.ts`，命令 `npx vitest run src/__tests__/notice-normalize.test.ts --reporter=verbose`，实测 **`Tests 6 failed | 36 passed (42)`** —— 既有 R3/R14/R15/R6 那 36 条**零回归**，红的全部是新增 R11 组。逐条：

- 红 1 `S1 409 HANDLE_TAKEN → field_check 且定位为 handle`：实测落 `generic_failure`、`field` 为 undefined（归一层第 ⑦ 分支不认 profile 码）。
- 红 2 `S1 400 {errors:{handle:文案}} 定位为 handle`：档位 `field_check` 已对，缺的是字段定位。
- 红 3 `S3 空体 403 留痕`：档位对（`generic_failure`、无 reason），缺 `shape` 与 `console.error`。
- 红 4 `S3 形状键 non-contract`：`SHAPE_ORIGINS['empty-forbidden-body']` 不存在。
- 红 5/6 `S5 PROFILE_CONTRACT_CODES 差集与漂移可检`：常量未定义，且 `contracts/user-profile.openapi.yaml` 尚未进 `notice-contract.ts` 的 `CONTRACT_FILES`（实测报错 `The "paths[1]" argument must be of type string`）。
- 绿 4 条是**锁型判据**（不是空过）：429 同键集合不得仍定位 handle、多字段 `errors` 不得臆造单一定位、403 带体不得触发留痕、新域码集与认证域/ranking 域互不相交且不得含 `UNAUTHENTICATED`。

**发现一（改口径，别照 tasks 字面实施）**：401 的「身份分支」**不能**实现在共享归一层。真值：`__tests__/post-form.test.tsx:141` 与 `__tests__/comment-section.test.tsx:188` 都断言「后端回 401 `UNAUTHENTICATED` 时必须有 `[data-notice-slot]`」，归一层一旦对 401 返回 null 或改档，会同时打断 posts 域两条既有判据——那等于拿 profile 的口径去改 posts 的行为。因此该分岔落在 `components/profile/profile-failure.ts`（与 `components/posts/engagement-failure.ts` 同构，由它自己判 `'status' in result` 与 401），判据随 §1.7 写进 `profile-failure.test.ts`。共享层只吃三件域中立的增量：`PROFILE_CONTRACT_CODES`、`NormalizedFailure.field?`、`SHAPE_ORIGINS['empty-forbidden-body']`（后者必须 `contract: false` 且 note 含「无契约出处」+「实测出处」，否则上方 R15-S2 的遍历判据会转红）。**MUST NOT** 给 `NOTICES` 加新档位。

**发现二（决定 §1.7 的文件划分）**：Vite 对**字面量** import（含 `await import('...')`）一个不存在的模块，是**整文件加载失败**——实测探针输出 `Failed to resolve import ... ` + `Test Files 1 failed (1)` / `Tests no tests`，同文件里另一条正常判据也不执行。两条推论：其一，取尚未存在的新导出走命名空间导入（`import * as m from '@/lib/notice-normalize'` 再读 `m.PROFILE_CONTRACT_CODES`），红信息指向具体成员；其二，**未实现组件的判据必须各自独立成新文件**，写进既有绿文件会让它连带打死同文件里的既有判据，把「实现缺失」伪装成「既有行为回归」、污染 §6.1 的零回归取证。

**排序偏离登记**：`tasks.md` §1.8 要求 §1 全部红完才进 §2，本轮实际是 §1/§2/§3/§4/§5 由三个并行工位推进。补偿控制：每工位在自己的判据落地当刻留红证据（本节即其一），§6.1 的 `make verify` 全量绿作为最终闸口。这不改变「测试先于实现」的实质，只改变批次边界，按此口径收口。

**冲突提醒**：本轮 `notice-normalize.test.ts` 由本工位新增 R11 组。前端工位若要动归一层判据，MUST 增量编辑该文件，整文件重写会连本节记录的六条红一起抹掉。

## 14. §1.1 的 MySQL 侧实测已完成（补上「仅 H2 实测」那条缺口），并纠正一处建档配方

`ProfileSchemaMigrationTest` 跑在 H2 `MODE=MySQL`，而 tasks §1.1 明写「**同时真跑一次 MySQL 侧**；实例不可用则登记『仅 H2 实测』，MUST NOT 声称双向已验」。本工位用 `.env` 在册的那个实例（`/usr/sbin/mysqld --no-defaults --user=nobody --datadir=/tmp/wanderchina-datadir --port=3307`，服务端 **8.4.13-0ubuntu0.26.04.1**）在临时库 `wanderchina_v11_verify` 上实测，**结论：MySQL 侧已验，不是仅 H2**。逐条：

- `V11__user_profile.sql` **零改动**直接跑通（未加任何 MySQL 专用方言），建出 4 张表、6 个索引，其中 `uk_user_profile_handle` 的 `non_unique=0` 且只覆盖 `handle` 单列。
- 种子 **32 行**（8 条一级 + 24 条二级），与 §11 的口径一致。
- `created_at`/`updated_at` 实测为 `datetime(3)`、`DEFAULT_GENERATED`，**没有 `ON UPDATE`** —— 这意味着「改名后 `updated_at` 自动变」不能依赖 DDL，必须由 service 显式写；这正是 §3.3 的实现约束，别以为建表就免费拿到。
- 两条 `handle IS NULL` 的行**可共存**（坐实 §12 末尾那条「唯一索引建在可空列上」的裁决在 MySQL 侧同样成立）。
- 重复 handle（`alice_01`）→ `ERROR 1062`；重复 `(user_id, tag_id)` 复合主键 → `ERROR 1062`；重复 nickname **不报错**（nickname 不唯一的口径成立）；`nickname_change_log` 的 AUTO_INCREMENT 行可插入。
- 毫秒精度实测可见：`MICROSECOND(created_at)` 返回 `887000`/`446000`，即 `DATETIME(3)` 真存到毫秒，不是被截到秒。

**一条非等价事实，刻意不去"对齐"**：`ALICE_01` 这种大写 handle 在 MySQL 上**也被拒**（`utf8mb4_0900_ai_ci` 大小写不敏感），与 H2 行为不同。这无害——应用层先做小写归一再判重，DB 层的宽判重只会多拒不会漏拒。**MUST NOT** 为了让两种引擎逐字一致而把列改成 `_bin` 排序规则：那会把「大小写不同即同一 handle」这条产品口径改没。

**建档纠错**：`tasks/sessions/2026-12-16-*.md` 里的建库配方写的是 `utf8mb4_0904_ai_ci`，本机服务端没有这个排序规则（实测 `ERROR 1273: Unknown collation`）；真库 `wanderchina` 用的是 **`utf8mb4_0900_ai_ci`**。下次照 12-16 那份配方建库会直接失败，按 0900 写。

取证后已清理：`DROP DATABASE wanderchina_v11_verify` 已执行（`SHOW DATABASES` 只剩 `wanderchina` 等四个），3307 实例**保留运行**——它是 `.env` 里 `SPRING_DATASOURCE_URL` 指向的端点，§3 之后的后端测试仍要用，收口时再关。

## 15. 契约侧两处「YAML 写法」缺陷让 §1.6 卡死，修完 §1.6 全绿；并测出 §2.2 的一条排序不可能

**两处同类缺陷，都在契约文件而不是消费侧**。（1）`user-profile.openapi.yaml` 初稿里 `Error`(原 417 行) 与 `Unauthenticated`(原 469 行)**同形**，都写了行内 `required: [error, detail]`，而 `frontend/src/lib/notice-contract.ts:36` 要求该锚点全文件**恰好命中 1 次**（命中数 ≠ 1 即抛错，这是防差集比对假达标的刻意设计）。修法是把后者的 `required` 改成**块式**（成员与语义逐字不变，只换写法），锚点恢复唯一。（2）改完锚点后 S5 换一条红：`找不到 enum 键`——根因是 `Error.error` 的枚举写成行内 `enum: [A, B, C]`，而抽取器的正则是 `^\s+enum:\s*$`，只认块式；`auth`(`:476` 起) 与 `home-ranking`(`:252` 起) 两份在册契约**都用块式 `- 成员`**，user-profile 属偏离。同样按在册风格改成块式。

**口径**：两处都**只改契约的 YAML 写法，MUST NOT 放宽 `notice-contract.ts` 的唯一性判据或给抽取器加行内支持**（后者还要为新增分支补判据，且会把「在册风格」这件事永久变成两份实现）。因此立一条给下一轮的规矩：**新增一份契约进 `CONTRACT_FILES` 之前，先 `grep -cE '^\s*required:\s*\[error,\s*detail\]\s*$'` 数锚点、并确认 `Error.error` 的 enum 是块式**。这条已写进 `notice-contract.ts` 的锚点注释里，不只留在本台账。

锁值随写法变化两次，终值由 `sha256sum` 实算为 **`3dc94e12f7efedbdb385bb32370d45ef70addf6921e5062a3afe0c45224d9938`**，已同批写进 `contracts/contract.lock:6` 与 `ProfileOpenApiContractTest.LOCKED_SHA256`（spec `specs/user-profile/spec.md:215` 要求的「同批」）。本工位同时把 `profile` 注册进 `CONTRACT_FILES`（`notice-normalize.ts` 的 `PROFILE_CONTRACT_CODES` 由前端工位先行落地，注册是它剩下的最后一步）。

**§1.6 结果**：`npx vitest run src/__tests__/notice-normalize.test.ts` 实测 **`Test Files 1 passed (1)` / `Tests 42 passed (42)`**。红→绿轨迹是 `6 failed | 36 passed` → `5 failed | 37 passed`（前端工位实现 `SHAPE_ORIGINS['empty-forbidden-body']`）→ `2 failed | 40 passed`（前端工位实现 `NormalizedFailure.field` 字段定位）→ `0 failed | 42 passed`（本工位修完两处契约写法 + 注册）。既有 36 条 R3/R14/R15/R6 全程零回归。**注意 §13「发现二」已被验证有效**：这六条红写成独立用例后，红的原因始终指向具体成员，没有一条伪装成既有行为回归。

**排序不可能（决定 §2.2 何时才能判绿，别误判成自己弄坏了基线）**：`make contract-check` 实跑 **BUILD FAILURE**，但**不是**契约问题——是 maven `test-compile` 全量编译，而 §1 的 RED 本身就让测试源编译不过。实测 **160 个编译错误**（`cannot find symbol` 148 + `package ProfileIssue does not exist` 12），全部落在 4 个文件：`userprofile/ProfileHttpTest`、`userprofile/ProfileServiceTest`、`identity/CurrentUserReaderTest`、`guard/ResponseSurfaceArchitectureTest`，根因是 `backend/src/main/java/com/example/app/userprofile/` **整个包还不存在**（§3.3 未实施）。这正是 tasks §1.8 预告的「新增类型不存在导致 test 源编译失败」，属**该留档的红**，不是缺陷。

连带后果必须讲清：因为 test-compile 是全量的，**§2.2 的「跑 `make contract-check` 至绿」与 `make contract-doc` 在 §3.3 落地任何 main 类之前物理上做不到**——`contract-doc` 也是 `mvn test -Dtest=OpenApiIndexTest`，同样要编译全部测试源。所以 §2.2 的可交付部分（锁值与常量同批登记）本工位已完成，其**绿色证据顺延到 §3.3**，并在 §6.1 的 `make verify` 统一收口。这与 §9 那条「契约先行 vs 覆盖守卫」的过渡红是两件事：那条是判据互斥，这条是编译面的物理依赖。同理，**任何"重测全量 mvn 基线"的动作也必须排在 §3.3 之后**，否则拿到的永远是同一份编译红。

另有一处**待 §2.2 顺带修掉的漂移**（非本工位造成）：`contracts/index.md` 的 posts 锁值仍是 `50b8a1c5`，而 `contract.lock` 已是 `911e6803…`，且总览的 40 条 operation 里**没有 user-profile 的六条**。跑一次 `make contract-doc` 即可同时修好（它是唯一写盘路径）。

## 16. §4.1/§4.2 落在判据之前（规则 3 偏离，已取证）与一份 content 层对账结论

**先记一条治理偏离，别到 §6.1 才发现**：`frontend/src/content/profile.ts`（§4.1，08:12 落盘）与 `frontend/src/content/profile-copy.ts`（§4.2，09:30 仍在改）**没有任何测试文件**。取证命令与结果：`find frontend/src frontend/tests -iname '*profile*'` 只命中这两份实现；`grep -r 'content/profile|normalizeProfile|PROFILE_COPY' --include='*.test.*' --include='*.spec.*'` **0 命中**。这违反 `AGENTS.md` 规则 3「测试先于实现、须先看到红并留档」。

诚实登记两件事：其一，对这两份文件而言**「先看到红」已经不可追回**——模块已存在，现在补的用例会直接绿，拿不到红证据，所以 §1.8 的红清单里**不会**出现 §4.1/§4.2，这不是遗漏而是事实。其二，处置是**补覆盖 + 登记偏离**，MUST NOT 为了让台账好看而把这两条挂到 §1.7 的红名下（那是假达标）。§4.1 该补的判据本来就在 tasks 里：`normalizeProfile` 读不懂→null+`console.error`、脏项只丢不炸、按 `handle`/`id` 去重、`dropped` 计数走 `console.warn`、两份视图差集恰为 `{user_id, updated_at}`。§1.7 那份「未实现组件的判据 MUST 各自独立成新文件」的约束（§13 发现二）同样适用于这里。

**本工位做了 content 层与契约的逐项只读对账，结论是键集/界值/可空性全部吻合**，具体：`PROFILE_FIELDS` 11 键、`PROFILE_PUBLIC_FIELDS` 9 键、`interestPublicViewSchema` 由 `.omit({user_id, updated_at})` **派生**而非另抄（因此差集由代码结构保证，这条写法值得保留）；`INTEREST_TAG_REF_FIELDS` 逐字 `id, name, parent_name`，与契约 `InterestTagRef` 及后端 `ProfileOpenApiContractTest` 三处同源；界值全部对上契约（nickname 2/24、handle 入参 `^[a-zA-Z0-9_]{4,15}$` 与出参 `^[a-z0-9_]{4,15}$`、`maxItems: 5`、`avatar_key` 128）。

**一条容易误判成缺陷、其实正确的地方，写给下一轮**：`BIO_MAX = 150` 而 V11 是 `bio VARCHAR(200)`，看着像跨层不一致——实为 `V11__user_profile.sql:62` 头注明写的「**200 是列宽、150 是应用层码点上限（ProfileRules）**」，契约两侧也都写 `maxLength: 150`（`:303`/`:362`/`:508`）。**MUST NOT** 把 150「对齐」成 200。

**发现一处违反自身文件头不变量的不对称（交前端工位，本工位不并发改他们在制品）**：`normalizeProfile`（本人视角）把 `post_count` 与 `bookmark_count` 都过 `optionalCount()`，但 `normalizePublicProfile` 与 `normalizeProfileSummaries`（他人视角）**只归一 `post_count`，漏了 `bookmark_count`**。后果是同一个「整位缺席」在公开视图里有两种表示——`post_count` 是 `null`、`bookmark_count` 是 `undefined`，展示层因此必须判两处，正好违背该文件自己在 `:93` 声明的口径「归一后统一成 null，展示层因此只需判一处」。这不是假达标（不会掩盖任何失败），但会让 §5.3 的计数位渲染出现「有值/无值/undefined」三态。**最小修法**：那两处各补一行 `bookmark_count: optionalCount(parsed.data.bookmark_count)`，并让 §5.3 的判据同时钉两枚计数的缺席表示。

## 17. §6.4 的两条判据实测：openspec 本变更已过；healthcheck 的「0 WARN」被他人变更挡住，本工位不可达成

09:33–09:38 实测（不依赖 maven 编译，故此刻可跑）：

- `npx --no-install openspec validate add-user-profile --strict` → **`Change 'add-user-profile' is valid`**（§6.4 这一半已过，含 §12 新增的 `specs/posts/spec.md` delta）。
- `npx --no-install openspec validate --all --strict` → `Totals: 29 passed, 3 failed (32 items)`，与 §0.1 逐字相同。**注意 §0.1 当时预告的「本变更入台账后 items +1」没有发生**，原因不是本变更没被收录（单跑已证 valid），而是并行工位在建新变更：`openspec list` 可见 `add-user-direct-messages`（1h 前）、`add-user-notifications`（4h 前）等。条目数在别人手里漂移，再次印证 §9 的结论：**收尾比对只能以实施当轮实跑为准**，§6.1 因此应比对「三条既有失败逐字保持 + 本变更单跑 valid」，而不是比对 32 这个数字。
- `bash scripts/healthcheck.sh`（= `make healthcheck`）→ **`healthcheck: 1 WARN, 0 FAIL`**。本变更这一行是 `OK 变更 add-user-profile 四件套齐备`；**唯一的 WARN 属于 `add-spots-list-page`（无 delta spec）**，与本变更无关（那是别人 9/10 的在途变更）。

**因此 §6.4 的「须 0 WARN 0 FAIL」按字面在本单元不可达成**，且不可达成的原因不在本单元范围内。两条出路都要人来定：(甲) 承认这是一条**跨变更的全局闸门**，收口时登记「1 WARN 属 `add-spots-list-page`，非本变更造成」并放行；(乙) 由本单元去补别人的 delta spec——那是替他人的在途变更写规格，超出 `add-user-profile` 的范围，且 `harness/guardrails.md` 精神反对为了让自己变绿去动他人制品。**本台账按甲登记**，MUST NOT 让实现工位为了让探针好看去碰 `openspec/changes/add-spots-list-page/`。

## 18. §6.1 前端侧零回归的第一份实跑证据（09:49）

`cd frontend && timeout 900 npm test` 实测 **`Test Files 51 passed (51)` / `Tests 638 passed (638)`**，0 失败 0 跳过。对照 §0.1 基线 `51 passed / 627 passed`：**文件数不变、用例净增 11 条、既有全部保持绿**。这满足 §0.1 定的前端口径「只允许 ≥ 627 且新增全绿」。

三点解读，写给收口时读这段的人：其一，这 11 条增量**不含** §4.1/§4.2 的判据（§16 已证那两份文件零测试），也不含 §1.7 的组件判据（`components/profile/` 目录还不存在），所以这条绿**只证明零回归，不证明本变更已被覆盖**——别把它当覆盖率证据用。其二，`styling.test.mjs` 单档 79.5s、`environment 70%`（jsdom 建了 51 次）是既有成本，不是本变更引入，vitest 自己建议的 `vmThreads` 属全局配置改动，本单元不做。其三，**这条数字也会漂移**：三个并行工位都还在写前端，§6.1 的最终比对必须以收尾当轮重跑为准，不得引用本节的 638。

## 19. §3.1 的 V11 收口审计：两处相对 tasks 列清单的偏离都已在迁移头注论证过，勾 §3.1 时须带上指针

`V11__user_profile.sql`（177 行，头注占了 40 行）逐条对过 tasks §3.1，**四表齐全、无外键、无 CHECK、无生成列、无 TEXT 列、索引全走独立 `CREATE INDEX`、不用 `TIMESTAMP`**，与 tasks §3.1 与 §0.3 的纪律一致。相对 tasks §3.1 字面列清单有**两处加/改**，两处都不是违纪，但勾 §3.1 时必须带指针，否则下一轮会照 tasks 字面"改回去"：

1. **`handle` 与 `nickname` 都可空、且都无默认值** —— 论证在 §12 末尾（规格层）与 `V11:38-40`、`V11:47-56`、`V11:59-64`（DDL 层）。核心是「『没有昵称』这份事实在库里只该有一种写法」：`NOT NULL DEFAULT ''` 会造出 legacy 无行（LEFT JOIN 出 null）与有行未填（`''`）两种写法，降级链因此要走两条。`uk_user_profile_handle` 建在可空列上，MySQL 侧实测两条 NULL 可共存（§14）。**MUST NOT 改成 NOT NULL。**
2. **新增一列 `handle_changed_at DATETIME(3)`**（`V11:67-73`）—— tasks §3.1 没有这一列，它是规格第 4 条 Requirement 的「**handle 三十天内不超过一次**」逼出来的：七天两次的昵称窗口要**数行数**，所以靠 `nickname_change_log`；三十天一次的 handle 窗口只需要知道**上一次是哪一刻**，一列时刻就够。替代方案（再造一张单行表，或给日志表加 `kind` 判别列让两种语义不同的记录共用一张表）都比这一列贵。该列**不出现在契约里**（`ProfileView` 11 键没有它），是纯内部实现位，因此不触发契约改动。

另一处值得单独留痕、且**已被 §14 实测坐实**：V11 **刻意不写 `ON UPDATE CURRENT_TIMESTAMP(3)`**（`V11:13-16`），依据是 `database-conventions §0` 把 `updated_at` 判给应用、`§7` 把 DDL 里那三个 `ON UPDATE` 登记为「已知偏离、写路径不依赖它」并明写「新表可以不写」。MySQL 侧实测两枚时间列是 `datetime(3)` + `DEFAULT_GENERATED` 且**没有 `on update`**，与头注逐字吻合。**直接后果写给 §3.3**：`updated_at` 的唯一真值是服务层传入的那颗 Clock，`JdbcUserProfileRepository` 的每个 UPDATE 的 SET 清单里 MUST 显式带 `updated_at = ?`，漏写不会报错、只会静默不更新——这类"没有 DDL 兜底的纪律"是本仓最容易漏的一类缺陷，建议 §1.2 的 `ProfileHttpTest` 里留一条「PUT 之后 `updated_at` 必须变」的判据来兜它。

## 21. 台账-规格一致性审计的全部裁决、一处转述失真、五处同口径 twin（lead 逐条下发后已改毕，含两处按实测纠偏）

**改面**：`tasks.md` 九处、`design.md` 四处、`proposal.md` **八处**（三处本轮自裁 + 五处 lead 逐条下发后改，见本节末段）、`specs/user-profile/spec.md` 新增 1 条 Requirement / 3 个 Scenario（`GET /api/interest-tags` 此前只有 HTTP 判据与契约条目、没有规格），本文件改号一节 + 新增本节。**`contracts/`、`backend/`、`frontend/` 零写入**；契约正文那两项描述修正按 lead 令继续押后到 Phase B 收口，不在本轮。

**tasks.md 九处（原口径 → 实测真值 → 处置）**：

1. §2.1「复用 `auth` 的 `components.securitySchemes.bearerAuth`（`:400-405`）与 `components.responses.Error`（`:588-651`）」→ 两半都不成立：`auth.openapi.yaml:588` 起的 `components.responses` 里**没有 `Error` 条目**（真值是 `components.schemas.Error` `:472`；responses 段只有 `InvalidPayload`/`InvalidCredentials`/`EmailUnverified`/`AccountLocked`/`RateLimited`/`RateOrAuth`/`UserNotFound`/`AdminUnauthorized`），且 `contracts/` 下**跨文件 `$ref` 零先例**（带 security 的 attractions / home-ranking / user-profile 各自带一份同名 `bearerAuth`，posts 与 city 连 security 段都没有），而规格第 1 条明令 MUST NOT 动 auth 契约与锁值（`specs/user-profile/spec.md:7`）→ 改为「本文件自带同名组件」并给实测位置（`contracts/user-profile.openapi.yaml:256-264`、`:413` 起）。
2. §2.1 状态码串里的 `204` → 已删，实测契约只有 200/400/401/403/404/409/429 七档（`grep -n 204 contracts/user-profile.openapi.yaml` 零命中）。**转述失真留痕（lead 要求原样登记）**：「本域没有 204」的出处是本文件 **§20**（原占 §13 号）三条刻意的"不做"里的一条**推论**；design D-11 只是为它提供语义依据（「成功用响应体整体覆盖本地态」⇒ 必须拿回全量、无需无体响应），**不是 D-11 的字面结论**——D-11（`design.md:64-66`）通篇没出现过 204 或任何状态码。lead 先前把它转述成「D-11 裁的」，此处纠正到 §20。
3. §1.2「兴趣超限（单次 ≤5、**总量 ≤10**）」→ 「总量 ≤10」删掉，且这次是把 §11 的裁决**落到 tasks 正文**而不只留在检查点；同处补一句 `GET /api/interest-tags` 的匿名判据，因为该端点现在有契约条目、三条 HTTP 判据（`ProfileHttpTest:477`、`:500`、`:524`）和刚补的规格 Requirement，而 §1.2 的判据清单里没有它——§6.2 证据表会无处可指。
4. §3.4 只写了一行放行 → 改两行：`/api/users/**` 与 `/api/interest-tags` **前缀不同、不可合并**（§10 已裁），并保留「两行都 MUST 仍在 `anyRequest().authenticated()` 之前」的复核句与 CORS 禁令。
5. §3.1 的列清单缺 `handle_changed_at` → 补齐并带 §19 指针。迁移头注 `V11:67-73` 已把这一列登记为「相对 tasks §3.1 列清单的一处加列」，正文不带指针的话下一轮会照字面把它当越界加列改回去。
6. §5.6 的 `loginHref()` 与 `components/site-chrome/site-header.tsx:91-119` → 顶栏真值路径是 `frontend/src/components/site/site-header.tsx`，CTA 实测桌面 `:98-101`（常量 `HEADER_CTA` 在 `:18`）、移动菜单 `:149-152`（§6 登记过同一处，本轮落到正文）；`loginHref()` **全仓不存在**，且**顺带纠正一处我自己的误判**：审计时把 `navHref()`（`content/nav.config.ts:182`）当成了它的替代真值，实读后确认 `navHref(target: NavTarget)` 是「导航项判别式 → href」的生成点、只服务 `NAV_ITEMS`/页脚条目，登录入口的在册做法是直接取 `ROUTES.LOGIN`（`routes.ts:23`，先例 `components/posts/sign-in-gate.tsx:22`、`post-form.tsx:147`）——§5.6 按后者落地。
7. §5.1「`/u/{handle}` 按 D-12 不进联合」→ **编号串了别家变更**：本变更 design 的 D-12 是「迁移与回滚」（`design.md:68`），D-1…D-13 里没有任何路由/联合裁决；这条来自 `add-homepage-top-spots` 的 D-12（`openspec/changes/archive/2026-12-13-add-homepage-top-spots/design.md:118`「`ROUTES.SPOT_DETAIL` 与短期 404」），前端实现又把这句抄进了 `routes.ts:41` 注释（**该注释属他人 WIP，本轮不改、只登记**）。已改为直接引实现真值：`ROUTES.ME` `:26`、`PROFILE_EDIT` `:27`、`PROFILE_HANDLE_PREFIX` `:42`、`profileHandleHref()` `:50`、`Route` 联合 `:57`。
8. §0.2 与 §6.2 的 delta 计数 → 按 `grep -c '^### Requirement:'` / `'^#### Scenario:'` 实算为**三份 delta / 15 条 Requirement / 46 个 Scenario**（`user-profile` 13/38、`homepage-site-chrome` 1/5、`posts` 1/3）。原两处（12/35 与「13 条 / 40 Scenario」）分别漏了 posts 那份与本轮新增的一条 Requirement。**同一条里还有一句已被推翻的结论**：§0.2 的（a）半句仍写「确认不触发 MODIFIED…只在独立能力面上新增端点」，而 §12 明写这条结论被 posts 那份 delta 推翻——本轮改成「『不改键集』这半句仍成立，被推翻的是它推出的结论」，免得下一轮有人照 §0.2 把 posts 的 delta 当多余删掉。
9. §6.5 移交项补一条：`post/PostAccessDeniedException.java:23` 仍写「四种成因（缺头、前缀不符、接缝缺席、令牌不存活）」，而端口侧 `identity/CurrentUserReader.java:10`、`:27` 与 `identity/CurrentUserReaderTest.java:29`、`:34`、`:86` 都是**五种**（无头、前缀非 Bearer、令牌值为空、接缝未装配、令牌不存活）。§6 早已登记这条自相矛盾并定了口径「以代码实际成因数为准，不以任何一侧注释为准」；本轮**只登记移交**——`src/main/java/com/example/app/post/` 与 `identity/` 在未跟踪 WIP 里（`git status` 的 `?? src/main/java/com/example/app/post/`、`?? …/identity/`），本工位禁写 backend。

**design.md 四处**：`:41` 的 429 分支键 `RATE_LIMITED` → `RENAME_THROTTLED`（契约枚举恰三枚 `:424-427`；消费侧 `frontend/src/lib/notice-normalize.ts:53` 与 `:296-299` 已按它落地，`RATE_LIMITED` 是 `AUTH_ISSUE_CODES` 里的认证域档 `lib/notices.ts:93`、`:105`，本域后端从不发它；另实测前端目前**没有任何 `Retry-After` 读取点**）——这条排在全部改动最前，因为按它实施会让 §5.4 的「太频繁 + 还要等多久」分支永不触发，而症状不像失败、不会有任何既有判据判红；`:11` 把「差集字段」与「可空字段」压成一句（差集 `{user_id, updated_at}` 是**整键缺席**，「键必出、值可 null」讲的是两边都有的 `bio`/`avatar_key`）；`:62` 的 `.nullish()` 清单里有本域不存在的 `website`（全仓无该字段），按实测改成 `bio`/`avatar_key` 并补上两枚计数；`:78` 补限定——契约 `Error` 枚举恰三枚，`INVALID_HANDLE` 走 400 字段级、刻意不入枚举。

**proposal.md 三处**：`:21` 六条端点逐字列全（含 `GET /api/interest-tags`，删去「另含读侧批量摘要端点供列表用」——§7/§10 已裁不发）；`:30` 补第三份 delta 并把「不触发 posts 改动面」改成 §12 的推翻口径；`:36` 的「本单元为 `/api/users/{handle}` 的公开列表引入 keyset 游标」→ 本单元不引入游标，该节 stale 的成因是他人 WIP 的 `posts.openapi.yaml` 分页改动，校正不归本单元（§7/§10 同口径）。

**接受、刻意不对齐（写给下一轮，别顺手修平）**：`BIO_MAX = 150` vs `bio VARCHAR(200)`（§16）；401 不复用 `Error`（§20）；`specs/user-profile/spec.md:144` 那个「或」句式（§12 正是据它裁「只补我的帖子一条」）；`PostAccessDeniedException` 的「四种」注释（只移交）。

**五处同口径 twin 已改毕（lead 逐条下发口径后批准，同日第二轮）**。这五处正是「同一条错在台账与提案各留一份」的第二出处，全部与已改的 tasks/design 条目同源：

1. `:23`（现 `:24`）契约条 → 「本文件自带同名 `bearerAuth` 与 `components.schemas.Error`」+ 三条不可行理由（`auth:588` 起的 responses 段无 `Error` 条目；`contracts/` 跨文件 `$ref` 零先例；`specs/user-profile/spec.md:7` 禁改 auth 契约与锁值），与 tasks §2.1 合流，并显式写「别再照原句做 `$ref`」。
2. `:24`（现 `:25`）前端条 → 删「按 D-12」错引，改引在册真值并登记**已落地**（`ME :26`、`PROFILE_EDIT :27`、`PROFILE_HANDLE_PREFIX :42`、`profileHandleHref() :50`、`Route` 联合 `:57`），句末点明该裁决实来自 `add-homepage-top-spots` 的 D-12；`routes.ts:41` 的错号注释按 lead 令移交 §6 统一处置。
3. `:26`（现 `:27`）顶栏条 → 路径改真值 `frontend/src/components/site/site-header.tsx`（桌面 CTA `:98-101`、常量 `HEADER_CTA` `:18`、移动菜单 `:149-152`）。**两处按实测偏离 lead 的下发字面，留痕**：① lead 消息里写的 `components/site/site/site-header.tsx` 多了一层 `site/`（lead 自己在同条末尾也要求「先实测再写」），实测真值只有一层，已按真值写；② lead 让「helper 用 `navHref()`」——实读**否决**：`navHref(target: NavTarget)`（`content/nav.config.ts:182`）是「导航项判别式 → href」的生成点、只服务 `NAV_ITEMS` 与页脚，顶栏自己的 CTA 都没走它（`:98` 直接取 `HEADER_CTA.href`＝`ROUTES.AI_CHAT`），登录入口的在册做法是直接取 `ROUTES.LOGIN`（`routes.ts:23`；先例 `components/posts/sign-in-gate.tsx:22`、`components/posts/post-form.tsx:147`，本轮新增件 `__tests__/profile-load-notice.test.tsx:76` 亦同）。proposal 按后者落地，并显式写进「不要找 `loginHref()`（全仓不存在），也不要把 `navHref()` 当它的替代」——这条误判我自己上一轮犯过一次（其 6），不写死就会被第三次犯。
4. `:33`（现 `:34`）后端 main 条 → 改**两行**放行 + 「两行都 MUST 仍在 `anyRequest().authenticated()` 之前」复核句 + CORS 禁令；另补一条实测：空体 403 在消费侧已有归类与日志证据（`notice-normalize.ts:247-250`），所以漏配的症状不是完全无声，但仍不如「匿名请求实测 200」可靠。
5. `:14` Why 段 → 按 lead 令**重写而非改词**，重数结论与 lead 的预判差半格，按实测写：**改造前四种形状全部落兜底**（`404 {error,handle}` 键集不匹配任何一档；`401`/`409` 的 `{error,detail}` 码不命中任何在册码集；实测归一层只有 502 与空体 403 两处状态码分支，没有 401/404 能拦它们），所以共用 "We couldn't finish that request."（`lib/notices.ts:71`）的遭遇是**四种**、不是原句的「三种 + 429 走认证码集」；429 那枚按契约是 `RENAME_THROTTLED`（`:424-427`、`:557-567`），`RATE_LIMITED` 那种体本域永不产出。lead 说的「`RENAME_THROTTLED` 不落兜底、有专属分支」在**落地后**只成立一半：专属分支确实存在（`notice-normalize.ts:299`），但它产出的**档位仍是通用失败**（`:296-298` 给的理由是目录无档可如实陈述「改名太频繁」，借 `request_rejected` 会把时间成因说成取值成因，扩表归 `add-friendly-user-notices`）——专属分支改变的是归因形状（`profile-error` 而非 `unknown-body`），不是档位。故新句拆成「改造前实况」与「落地后现状与残余」两段，明写**「不可分辨」今天在 429 这一档仍然存在**，并按 lead 令补上 `Retry-After` 零读取点（契约 `:562-567` 标 required；实测两处注释明写不转发/不猜：`app/api/me/handle/route.ts:5`、`content/profile-copy.ts:86`），标注为 §5 待补义务（lead 已登记进 #5）。

**验证**：`npx --no-install openspec validate add-user-profile --strict` → `Change 'add-user-profile' is valid`；`npx --no-install openspec validate --all --strict` → `Totals: 29 passed, 3 failed (32 items)`，三条既有失败逐字未变（`add-spots-list-page` 无 delta、`spec/task`、`spec/toolchain` 长文本告警），本变更新增失败 0。计数一律 `grep -c` 实算。`make contract-check` / `make contract-doc` / `make healthcheck` 归 §17 与 §6.4 收口，本轮按 lead 令未跑。

**第二轮复跑（五处 twin 改毕之后）**：单变更 strict 仍 valid，`--all --strict` 仍 `29 passed, 3 failed (32 items)`、三条既有失败逐字未变。`grep` 复扫 `proposal.md`：`components/site-chrome`、`loginHref`、「按 D-12」、把 `RATE_LIMITED` 当业务码、复用 `components.responses.Error` 这五种错口径**只剩在「原写的……」纠正句里**，正文口径已全部换成实测真值。第二轮改面只落 `openspec/changes/add-user-profile/proposal.md` 与本文件，`contracts/`、`backend/`、`frontend/`、`tasks.md`、`design.md` 零写入；一处 Edit 副作用（`:26` 那条句尾被复制成两遍）已在同一轮内查重复并删净——**改这种长条目后 MUST 复扫重复句**，`openspec validate` 不会判红它。

## 22. §1.8 RED 实证逐字留档（后端 test-compile 面）、恢复条件已满足，以及恢复之后测出的两条**测试侧**类型缺陷

留档人：be-profile（§3 GREEN 工位）。本节只做两件事：把 §1.8 欠的 RED 原文按 `harness/guardrails.md:8` 逐字落盘，并登记「红已退到哪儿、还剩什么挡着」。

**取证来源（本轮不重复构建，全部搬运既有实跑日志）**：`/root/workspaces/test1/profile-contract-check.log`（2026-12-19T08:45:13Z，Total time 13.483 s）与 `/root/workspaces/test1/profile-contract-check-2.log`（09:30:40Z，14.179 s），两份都是 `make contract-check` 触发的 `mvn testCompile`；整理稿在 `/root/workspaces/test1/profile-red-evidence-1.8.log`（general-purpose-3 编）。三份日志都在仓库外，本文件是唯一进版本库的那一份。

**逐字原文（第 1 份，08:45）**：

```
[ERROR] COMPILATION ERROR :
[ERROR] /root/.../backend/src/test/java/com/example/app/identity/CurrentUserReaderTest.java:[56,26] cannot find symbol
  symbol:   class CurrentUserReader
  location: class com.example.app.identity.CurrentUserReaderTest
[ERROR] /root/.../backend/src/test/java/com/example/app/userprofile/ProfileServiceTest.java:[22,48] package com.example.app.userprofile.ProfileViews does not exist
[ERROR] /root/.../backend/src/test/java/com/example/app/userprofile/ProfileServiceTest.java:[69,31] cannot find symbol
  symbol:   class InterestTagOption
  location: class com.example.app.userprofile.ProfileServiceTest
[ERROR] /root/.../backend/src/test/java/com/example/app/userprofile/ProfileServiceTest.java:[710,9] findSince(long,java.time.Instant) in com.example.app.userprofile.ProfileServiceTest.FakeChangeLog does not override or implement a method from a supertype
[INFO] 100 errors
[ERROR] BUILD FAILURE
[ERROR] Failed to execute goal org.apache.maven.plugins:maven-compiler-plugin:3.16.0:testCompile (default-testCompile) on project backend: Compilation failure: Compilation failure:
```

**逐字原文（第 2 份，09:30，多了 `guard/ResponseSurfaceArchitectureTest` 的白名单追加面）**：

```
[ERROR] /root/.../backend/src/test/java/com/example/app/guard/ResponseSurfaceArchitectureTest.java:[68,35] cannot find symbol
  symbol:   class InterestTagOption
  location: package com.example.app.userprofile
（同型 :69 NicknameChange、:70 ProfileError、:71 ProfileFieldErrors、:72 …、:73、:74）
[ERROR] /root/.../backend/src/test/java/com/example/app/userprofile/ProfileServiceTest.java:[553,9] cannot find symbol
  symbol:   class ProfileService
  location: class com.example.app.userprofile.ProfileServiceTest
[INFO] 100 errors
[ERROR] BUILD FAILURE
```

**一处口径纠正（对 §15 末段那句「实测 160 个编译错误（cannot find symbol 148 + package … 12）」）**：两份日志每次实跑的真实数是 **`[INFO] 100 errors`**——javac 的 `-Xmaxerrs` 上限，且 Maven 把这 100 条**打印两遍**（`COMPILATION ERROR` 段 100 条 + `Failed to execute goal` 段再列 100 条，两份日志各实测 200 行 `[ERROR] …java:[…`）。所以 160 是「双份打印的截断清单的行数」而不是错误数，红面的真实描述是：**每次 100 条（截断）、全部落在 `identity/CurrentUserReaderTest`、`userprofile/ProfileServiceTest`、`userprofile/ProfileHttpTest`、`guard/ResponseSurfaceArchitectureTest:68-74` 四个测试源，根因 `com.example.app.userprofile` 整包与 `identity/CurrentUserReader` 不存在**。这条纠正不改变 §15 的结论，只换掉那个不可复现的数字。

**恢复条件已满足**：`com.example.app.userprofile` 主代码 33 个源文件、`identity/CurrentUserReader` 端口与 `V11__user_profile.sql` 均已落地，`mvn -B -q -o compile`（主源）绿。`mvn -B -o test` 重跑后 test-compile 的错误面从「100 条缺类型」变成 **18 条**（`[INFO] 18 errors`），且**没有一条是缺类型**。

**剩余 18 条逐字，且两条都是测试源自身的类型缺陷、主代码无法修**（`/tmp/test-full-1.log`，2026-12-19T12:45:48Z）：

```
[ERROR] /root/.../backend/src/test/java/com/example/app/identity/CurrentUserReaderTest.java:[195,17] cannot find symbol
  symbol:   method endsWith(java.lang.String)
  location: class org.assertj.core.api.ObjectAssert<java.lang.String>
[ERROR] /root/.../backend/src/test/java/com/example/app/userprofile/ProfileHttpTest.java:[167,33] incompatible types: java.net.http.HttpResponse<java.lang.String> cannot be converted to java.lang.String
（同型另 16 处：183、284、325、327、337、339、341、353、355、357、408、410、463、501、527、528）
[INFO] 18 errors
```

- 其一是 `CurrentUserReaderTest:192-195`：`assertThat(List<String>).singleElement()` 在 AssertJ 里返回 `ObjectAssert<String>`，上面没有 `endsWith(String)`。
- 其二是 `ProfileHttpTest` 的 17 个调用点把 `HttpResponse<String>` 直接喂给收 `String` 的助手（`json(String)` `:674`、`expect(int, HttpResponse<String>)` `:638`）。**夹具本身是对的**：同文件 `get`/`put`（`:567`、`:571`）返回 `HttpResponse<String>`、`:380`、`:444`、`:460` 三处按 `HttpResponse<String>` 接、`:360`、`:394`、`:424`、`:430` 四处按 `assertSingleFieldError(HttpResponse<String>, …)` 接，全部编译通过；只有那 17 处少一次 `.body()`。**这不是放宽判据，也不是缺实现**——最小修复是每处插入一个 `.body()`，不改任何断言、不删任何断言。
- 因此本轮**没有动这两个文件**（冻结件的处置权在 RED 工位/lead），只贴原文。后果必须写明白：**只要这两处不修，模块 test 源整体编译不过，surefire 一条用例都不产出**，§6.1 要的 `Tests run / Failures / Errors / Skipped` 四个数今天物理上拿不到，`OpenApiEndpointCoverageTest` 的归零核对同样只能静态论证（契约六条 operation 与 `ProfileController:50/56/62/73/86/98` 的六条注册一一抵消，`noDocumentedOperationLacksARuntimeEndpoint` 与反向那条同时为空）。
- 顺带登记两处**跑起来才会显形**的判据自相矛盾（同样未改）：`ProfileServiceTest:201` 断 `"昵".repeat(23)` 的结果 `hasSize(24)`（`昵` 是 BMP 字符，23 个只有 23 个 `char`；同文件 `:214-215` 与 `ProfileHttpTest:355` 都用 `repeat(24)` 造 24 码点，可见 `:201` 是手滑，最小修复是 `repeat(24)`）；以及**同一个账号上两份互斥的窗口期望**——`ProfileHttpTest#nicknameBoundsAndEmojiAreMeasuredInCodePoints`（`:352-364`）在一条用例里连发**三次**改昵称并逐次断言 200 体里的 `nickname`，而 `#thirdNicknameChangeInsideSevenDaysIs429WithRetryAfter`（`:440-451`）与 `#aThrottledNicknameWriteLeavesTheCommittedHandleAlone`（`:455-464`）都把「七天内第三次」判成 429（`@BeforeEach:126-136` 每条用例清空 `nickname_change_log`，所以这跟跨用例残留无关，是 `:357` 那一发自己就撞上配额）。两份不可能同时绿；要么码点那条只发两次改名，要么窗口阈值不是 2。同条里 `:360`、`:362` 两发 400 不受影响（形态判定在窗口闸之前，本实现按 `ProfileServiceTest` 的口径先判形态）。
- `V11__user_profile.sql` 本轮补上 `user_profile` 的表级 `PRIMARY KEY (user_id)`（原稿只有 `uk_user_profile_handle`，整张表没有主键），依据是 tasks §3.1 的字面「`user_id` 主键」与 `ProfileSchemaMigrationTest#oneUserHasExactlyOneProfileRow` 要求的 `DuplicateKeyException`，头注 `:76-79` 同步写明理由。**这是把迁移改回台账口径，不是新增偏离**，§19 那两条在册偏离不受影响。

## 23. §3 收尾实测：§22 挂起的两条测试侧类型缺陷已修口（零放宽）、第一份真正产出用例的全量基线、覆盖守卫归零

留档人：be-profile-2（§3 收尾工位，接手 be-profile 第三次上下文超限遗案）。本节只做 lead 下发的四件。

**① §1.8 RED 实证的处置**：逐字原文**不在本节重复**——§22 已按 `harness/guardrails.md:8` 把两份日志的原文落盘，本节只补两份日志的实测计数（`grep -cE '^\[ERROR\].*(cannot find symbol|does not exist)'`）：`profile-contract-check.log` **176** 条，涉及 `ai/AssistantPingKeySetTest`、`contract/OpenApiEndpointCoverageTest`、`identity/CurrentUserReaderTest`、`userprofile/ProfileServiceTest`；`profile-contract-check-2.log` **166** 条，多出 `guard/ResponseSurfaceArchitectureTest` 与 `userprofile/ProfileHttpTest`。**恢复条件（§3 主代码落地）实测已满足**：本轮 `mvn -B -f backend/pom.xml test-compile` 的 `cannot find symbol` / `does not exist` 由上述三百余条退到 **0**（主源 `userprofile/` 33 个文件 + `identity/CurrentUserReader.java` 全部在册），自此 §6.1 要的四个数才物理可取。

**② §22 末尾挂起、处置权在 lead 的两条测试侧类型缺陷，本轮按 lead 下发修口**，两处都不是放宽判据：

- `identity/CurrentUserReaderTest.java:195`：`.singleElement()` → `.singleElement(STRING)`（配套 `:4` 新增 `import static org.assertj.core.api.InstanceOfAssertFactories.STRING;`）。断言强度逐字不变：仍是「恰好一个元素 + 该元素 `endsWith(...)`」，只是把 `ObjectAssert<String>` 换回 `AbstractStringAssert`。
- `userprofile/ProfileHttpTest.java:677-688`：**没有**照 §22 的建议在 17 个调用点逐个插 `.body()`，而是给 `json` 补一个 `HttpResponse<String>` 重载（2xx 前置闸门 + 解体），闸门口径逐字抄 `post/PostViewKeySetTest.java:246`。余下 2 处是局部变量声明类型写错（`:408`、`:410` 的 `String first/second = put(...)` → `HttpResponse<String>`）。**调用点文本零改动、断言零删改**；该重载比裸 `.body()` 严格更强（夹具请求非 2xx 直接把实际体报出来，不再让键集断言在错误体上判误导性的缺键）。
- `post/PostListPageHttpTest.java:693`（本工位自己的 author 夹具）：`insertDraft` 给 `published_at` 传 `NULL`，而 `posts.published_at` 自 `V1__homepage_aggregation.sql:54` 起 `NOT NULL`（草稿也占一个时刻，`JdbcPostRepository#insert:145` 对 DRAFT 同样 `setTimestamp`），一发 `DataIntegrityViolation` 把 `authorFilterReturnsOnlyThatAuthorsPublishedPosts` 打成 ERROR。改为填真值，头注写明「可见性判据是 `status`、与本列无关，填真值不削弱本条判据」。

**③ 新全量基线**（旧 `Tests run: 1119, Failures: 5` 作废——test 源编译不过时 surefire 不产出任何计数，那份数不可能存在过）：

```
Tests run: 1211, Failures: 5, Errors: 8, Skipped: 3      BUILD FAILURE (exit=1)
命令：mvn -B -f backend/pom.xml test   日志：/root/workspaces/test1/mvn-baseline-20261219.log（2026-12-19T13:34Z，含上面三处修复）
```

红集中在 **4 个类 / 13 条用例**，全部是本变更新写的测试，**既有测试零红**：`userprofile/ProfileHttpTest` 3F+4E（`:151`、`:165`、`:181` 三条是 `setHandle:610` 的先删后插在类内共享库上撞 `uk_user_profile_handle`（`DuplicateKey 'zhangsan_01'`）；`:244` NPE；`:357` 与 `:463` 正是 §22 登记的「同一账号两份互斥窗口期望」显形；`:414` 兴趣幂等断言不等）；`userprofile/ProfileServiceTest` 2F+1E（`:201` 即 §22 登记的 `repeat(23)` 手滑；`:268` 同窗口口径；`:285` 抛 `ProfileField 昵称长度需在 2 到 24 个字符之间`）；`userprofile/ProfileSchemaMigrationTest` 2E（`theProbeRunsOnH2InMysqlModeAndSaysSo(DataSource)` 报 `No ParameterResolver registered`，JUnit 参数注入没接线；`:159` 撞 `DuplicateKey 'alice_01'`）；`identity/CurrentUserReaderTest` 1E（`instanceEntryAndStaticPredicateAgreePerInput:152` NPE）。**这 13 条本轮一律未改**：4 条的裁决权 §22 已上交 lead（互斥窗口、`repeat` 手滑），其余 9 条要先定「码点长度」与「改名窗口阈值」的实现口径，属 §3 GREEN 而非收尾，需要新任务下发。

零回归确认（同一次全量跑的逐类计数，全绿）：`post.PostViewKeySetTest` 9/9、`post.PostWireGoldenTest` 6/6、`post.PostApiHttpTest` 29/29、`post.PostListPageHttpTest` 24/24、`post.PostListCursorHttpTest` 2/2、`post.PostCurrentUserHttpTest` 7/7、`post.OptionalCurrentUserArgumentResolverTest` 9/9 —— `?author=` 那片过滤没碰响应面（`PostView` 九键、摘要十二键逐字未动），§3.2 认人下移没碰既有 resolver 判据。

**④ `contract.OpenApiEndpointCoverageTest` 的六条过渡红实测归零**：surefire 报告 `Tests run: 6, Failures: 0, Errors: 0, Skipped: 0`。§22 只能静态论证的那六条 operation 与 `ProfileController:50/56/62/73/86/98` 的六条注册实测一一抵消，不多不少：`GET /api/me/profile`、`PUT /api/me/profile`、`PUT /api/me/handle`、`PUT /api/me/interests`、`GET /api/users/{handle}`、`GET /api/interest-tags`。该类六条映射都写全路径、无类级 `@RequestMapping` 前缀，故不存在归一形态错配。顺带核对：**posts 侧不存在**「契约声明的 query 参数集合 == 运行态参数集合」这类守卫（`contract/OpenApiEndpointCoverageTest` 与 `contract/ContractIndex` 只比 `METHOD + 路径模板`，`ranking/OpenApiContractTest` 只比契约文件存在与锁值），所以 `author` 参数此前不可能制造过渡红，也不存在随它转绿的守卫。

**⑤ `?author=<handle>` 的落点与形状**（lead 口径纠正后的实现，无响应面改动）：`PostController.java:63` 收参数 → `PostListQuery.java:39` 加第五分量（不进 400 顺序、不做形态校验）→ `PostService.java:89` 透传 → `PostRepository.java:87-98` 五参默认方法（假件显式 `UnsupportedOperationException`，禁止静默忽略）→ `JdbcPostRepository.java:87-89` 的 `AUTHOR_OF_HANDLE` 以 `EXISTS` 段**追加 AND** 到既有 `WHERE status = ?`（`:180-186`），不带 `author` 时拼出的 SQL 文本与改前逐字相同。跨域只在 SQL 层读 `user_profile` 表，**post 域零 `import com.example.app.userprofile`**（实测 grep 为空），零 handle 形态常量复制，零 `UPPER()`/`LOWER()`（`uk_user_profile_handle` 不吃函数包裹），`PostListCursor` 编码未动（文件 mtime 仍是 12-17）。

## 24. §5.2 `/me` 交回：五块各自仲裁的落点、`announce` 那枚可选形参的默认面证明，以及三处**测试侧**自我纠错

**交付面**（全部新文件，零改动他人 WIP）：`frontend/src/app/(account)/me/page.tsx`、`frontend/src/app/(account)/not-found.tsx`、`components/profile/{profile-block,my-profile,my-posts}.tsx`、判据 `__tests__/{me-page,posts-author-filter}.tsx`。页壳只出 `<h1>` 与 `metadata`，五个区块的三态都在 `components/profile/` 里，页面一条状态码都不判。

**`block-skeleton.tsx` 的改动只有一枚可选形参**（lead 批准的条件①②④⑤在此逐条对账）：

- 我的部分只有三处行区间 —— `:21-27`（`announce?: boolean` 的文档注释与形参声明）、`:34`（解构默认 `announce = true`）、`:51`（渲染位 `loading && announce`）。该文件 `git diff --numstat` 报 **34 增 / 6 删**，但**这个数不等于我写的量**：工作树里该文件早已有他人未提交的 `state` / `children` 扩展（消费者是 `components/home/spots-ranking.tsx:63` 的 `state="failed"` 降级返回，语义由 `__tests__/post-card-skeleton.test.tsx:38` 钉着），两类改动混在同一份未提交 diff 里、无法用 git 分离（全仓未提交）。**未回退、未改写那半**，条件⑤在此只成立到「我没有改动 `state`/`children` 那三处」。
- **默认面双向锁死**（条件②）：`posts-author-filter.test.tsx:168` 锁 `announce={false}` 时整段无 `sr-only`；`:176` 用 `it.each([undefined, true])` 锁缺省值**逐字**仍是 `<span class="sr-only">Loading</span>`（只查类名的话把正文改成别的句子照样绿，故不查类名查整串）。
- **他人骨架判据零修改全绿**（条件③）：`src/__tests__/` 下我新增的只有 `me-page.test.tsx`、`posts-author-filter.test.tsx` 两份（`git status --porcelain` 对 `src/__tests__/` 只多出这两条 `??`，其余 `M` 态文件是别人先前留下的、未被我改写）；`home-anchor` / `spots-ranking` / `post-card-skeleton` / `post-feed` / `posts-bff` 五档定向复跑 **5 files / 73 tests 全绿**。

**`?author=` 的口径来源**：参数名与语义出自 `contracts/posts.openapi.yaml:60`，取值是 **handle 不是 user id**（后端落点见 §23-⑤：`JdbcPostRepository.java:87-89` 的 `AUTHOR_OF_HANDLE` 以 handle 做 `EXISTS`）；前端 `lib/api/posts.ts` 侧 `trim()` 后非空才 `&author=${encodeURIComponent(...)}`，`author` 为 `undefined/null/''/'   '` 时**整参数键名都不出现**，且既有调用形态的 URL 逐字不变（`posts-author-filter.test.tsx:127` 逐字钉住）。`PostsFeed` 的续拉继承同一个 `author`（`:135` 钉 URL 逐字）。

**三处测试侧自我纠错**（都在我自己的两份新文件里，无一处放宽判据）：其一，`me-page.test.tsx` 的「计数键缺席」用例原以 `POSTS_COPY.stats.heading` 作 settle 信号，**该键不存在**（`stats.heading` 属 `PROFILE_COPY`），改为以展示名 settle 并补断言 `#profile-stats` / `#profile-saves` 整块缺席；其二，「局部失败不吞已渲染内容」用例里 `'Guide 11'` 是同步断言，而 `author` 出自身份、那条请求必然排在身份区块离开骨架之后，改为 `waitFor`（`settled()` 只证明一轮仲裁判完，不证明第二条链路落地）；其三，「首屏带 author + 续拉沿用 cursor」用例的两条 stub 顺序错了 —— `/\/api\/posts\?/` 会把带 `cursor=` 的续拉一起吞掉（`findIndex` 取首条命中），改为 `/\/api\/posts\?.*offset=/` 只认偏移形态，并补上 `/api/me/profile` 的 stub（未约定的 URL 被回 404 会让身份块先判失败、帖子块压根不发请求）。

**实跑数字**：`npx vitest run src/__tests__/me-page.test.tsx` **18/18 绿**、`posts-author-filter.test.tsx` **15/15 绿**；全量 `npm test` → **`Test Files 59 passed (59)` / `Tests 726 passed (726)`**，0 失败 0 跳过（动手前基线 57 files / 684 tests，其中并行工位也有增量，§6.1 的最终比对仍以收尾当轮重跑为准）；`npx tsc --noEmit` 退出 0。**未做**：§5.3 `/u/[handle]`、§5.4 `/me/edit`、§5.6 顶栏账号区（明令不顺手做）；未 stage、未 commit、未 push；`contracts/`、`backend/`、`openspec/` 零改动。

## 25. §3 GREEN 收口的分类表先行：13 条红各归四类、实际断言输出逐字摘录，以及三条共享根因的定位

留档人：be-profile-2（#17）。按 lead 流程要求「先出分类表再动手」，本节先落表；每条给「分类 + 实际断言输出摘录（取自 `backend/target/surefire-reports/*.txt`，非复述）+ 一句根因」。分类只允许四类：夹具污染 / JUnit 接线 / 实现 GREEN 缺口 / 测试造数据手滑。

**两条背景记账（lead 下发）**：① §5.2 已交付并全量绿（前端 59 files / 726 tests / 0 skip，`tsc --noEmit` exit 0，见 §24），后端已无任何在飞的前端依赖，本 13 条归零是本轮最后一个闸口。② 旧基线 `1119/5` 的正确口径是**已被取代、且在 RED 测试源存在期间不可复现**（§0.1 采集时 §1 的 RED 测试源还不存在、那批 `.java` 没进编译面，surefire 当时正常产出计数，且那 5 条红全部来自他人未跟踪 WIP 契约件）——**不是虚构、不作勘误**。③ `?author=<handle>` 的参数级契约守卫在仓内不存在，这是已登记的 §6.5 移交项，不属 #17 范围，本轮不去新开这类守卫。

### 13 条红的逐条分类（`ProfileHttpTest` 七条）

1. `ProfileHttpTest#anonymousVisitorReadsAPublicProfileWithABody:151`（经 `setHandle:610`）— **夹具污染**
   `DuplicateKeyException: Unique index or primary key violation: "public.uk_user_profile_handle ON public.user_profile(handle NULLS FIRST) VALUES ( /* 345 */ 'zhangsan_01' )"`
   根因：`seedAccount:556` 每次 `@BeforeEach` 先 `DELETE` 再 `INSERT` 种子账号，自增 id 每次都换，而清理只按**新 id** 删 `user_profile`，于是上一个用例留下的孤儿资料行永远带着 `zhangsan_01`。
2. `ProfileHttpTest#publicViewPinsNineKeysAndKeepsNullableKeysPresent:165`（经 `setHandle:610`）— **夹具污染**：与第 1 条同一异常、同一根因。
3. `ProfileHttpTest#publicLookupIgnoresHandleCaseAndAnonymityWhenResolvingDisplayName:181`（经 `setHandle:610`）— **夹具污染**：同上。
4. `ProfileHttpTest#aThrottledNicknameWriteLeavesTheCommittedHandleAlone:463` — **夹具污染**
   `expected: "zhangsan_01" but was: ""`
   根因：同一条孤儿行使 `PUT /api/me/handle` 在 `ProfileService.updateHandle:171-174` 判成 `HANDLE_TAKEN` 409（占用者 `userId` 与本人不同），handle 从未提交，随后 `GET /api/me/profile` 的 `handle` 是 null → `asText()` 给空串。窗口链路本身是对的：`PUT` 那一发的返回在本用例里没被断言，红只显现在 463 行的回读上。
5. `ProfileHttpTest#anonymousWritesAllTakeTheSameSingleMessageFourZeroOne`（`ProfileHttpTest.java:244`）— **测试造数据手滑**
   `java.lang.NullPointerException at java.base/java.util.Objects.requireNonNull(Objects.java:220) at ...ImmutableCollections.listFromTrustedArray at java.base/java.util.List.of(List.java:994) at ...ProfileHttpTest.java:244`
   根因：用例要拿「无头、`Token abc`、`Bearer   `、不可解析」四种 Authorization 逐一发 401，但造数据用了 `List.of(null, ...)`，而 `List.of` 依契约拒 null。断言一行没跑到，红在造数据。
6. `ProfileHttpTest#nicknameBoundsAndEmojiAreMeasuredInCodePoints`（`ProfileHttpTest.java:357`）— **测试造数据手滑**
   `[夹具请求本身要成功；实际体：{"error":"RENAME_THROTTLED","detail":"改名太频繁了，请过一会儿再来"}] Expecting actual: 429 to be between: [200, 299]`
   根因：这条判据要在**同一个账号**上连发三发合法昵称（`ab` → 24 枚「昵」→ 24 枚「🧭」）再发两发越界，前两发各自往 `nickname_change_log` 记一次改名，于是第三发按规格「七天内超过两次」被正当拒成 429——红在本用例自己的造数据顺序上，而不是窗口实现。改名配额语义由 `:440 thirdNicknameChangeInsideSevenDaysIs429WithRetryAfter` 独占（它此刻是**绿**的，正说明实现没坏），本条只测码点度量，因此**不改任何断言、只把配额从这条用例里请出去**。
   （已排除的三种猜测：`nickname` 列宽 24、4 字节 emoji 被截、`hasSize` 值写错——第二发的 `"昵".repeat(24)` 是成功的，红恰好落在它之后的第三发。）
7. `ProfileHttpTest#replacingInterestsWithTheSameSetIsIdempotentOnTheWire`（`ProfileHttpTest.java:414`）— **实现 GREEN 缺口**（本 13 条里唯一一条）
   逐字比对两次响应（两侧长度都是 254，十一键序完全一致），**唯一的分叉是 `created_at`**：
   `created_at="2026-12-19T13:33:58.058Z"`（第一发）↔ `created_at="2026-12-19T13:33:58.072Z"`（第二发）
   根因：`ProfileService.me:93-96` 的取值优先级是「资料行不存在 → 用 `accountCreatedAt`；行存在 → 用行上那一颗」，而 `JdbcUserProfileRepository.create:63` 建行时不写 `created_at`，DB 默认给的是**建行那一刻**，于是首次私有读/首写之后 `created_at` 会跳变一次。契约 `contracts/user-profile.openapi.yaml:329-334` 写明这个值的**唯一依据**是主体账号的创建时间，`ProfileHttpTest:299-311` 也直接断它等于 `user_account.created_at`。这是实现缺口，不是造数据手滑——所以它是本 13 条里唯一允许动 `src/main/` 的一条。
8. `ProfileSchemaMigrationTest#theProbeRunsOnH2InMysqlModeAndSaysSo(DataSource)` — **JUnit 接线**
   `org.junit.jupiter.api.extension.ParameterResolutionException: No ParameterResolver registered for parameter [javax.sql.DataSource dataSource] in method [void ...theProbeRunsOnH2InMysqlModeAndSaysSo(javax.sql.DataSource) throws java.lang.Exception]`
   根因：本类是 `@SpringBootTest(webEnvironment = NONE)`（`:55`），Spring 的 `SpringExtension` 只解析 `@SpringBootTest` 上下文里的 bean **字段/构造注入**，不会把任意 bean 类型作为**测试方法形参**解析（那是 `@ParameterizedTest` + `@MethodSource`/`ArgumentsProvider` 那条路）。方法体用的是 `DataSourceUtils.getConnection(dataSource)`（`:366`），语义上只要那一个应用托管的 `DataSource`。
9. `ProfileSchemaMigrationTest#handleIsUniqueButManyUsersMayHaveNoHandle`（`ProfileSchemaMigrationTest.java:159`）— **夹具污染**
   `PreparedStatementCallback; SQL [INSERT INTO user_profile (user_id, nickname, handle) VALUES (?, ?, ?)]; Unique index or primary key violation: "public.uk_user_profile_handle ON public.user_profile(handle NULLS FIRST) VALUES ( /* 366 */ 'alice_01' )"`
   根因：`alice_01` 正是 `ProfileHttpTest.RIVAL_HANDLE`（`ProfileHttpTest.java:75`），由 `ProfileHttpTest:376` 直接 `INSERT` 给对手账号；`ProfileHttpTest` 只有 `@BeforeEach` 清理、**没有 `@AfterEach`**，于是该类跑完后这行孤儿留在库里，撞掉本类 `:159` 的第一发插入。本类自己的 `@AfterEach removeOwnRows`（`:70`）按 `usedUserIds` 清得很干净——污染纯粹来自隔壁类的出口。

### 13 条红的逐条分类（其余四条）

10. `CurrentUserReaderTest#instanceEntryAndStaticPredicateAgreePerInput`（`CurrentUserReaderTest.java:152`）— **测试造数据手滑**
    `java.lang.NullPointerException ... at java.base/java.util.List.of(List.java:1058) at ...CurrentUserReaderTest.java:152`
    根因：与第 5 条同一个手滑——输入表里要放一枚 `null` 头，用了 `List.of`。该类 `:10` 已 `import java.util.Arrays`，换 `Arrays.asList` 即可。
11. `ProfileServiceTest#nicknameIsMeasuredInCodePoints`（`ProfileServiceTest.java:201`）— **测试造数据手滑**
    `Expected size: 24 but was: 23 in: "昵昵昵昵昵昵昵昵昵昵昵昵昵昵昵昵昵昵昵昵昵昵昵"`
    根因：这条要钉的是**上边界 24 码点合法**，造数据写成了 `"昵".repeat(23)` 却断 `hasSize(24)`。修的是造数据那一侧（`:201` 改 `repeat(24)`），断言一行不动——把断言改成 23 是把判据削到实现，禁止。
12. `ProfileServiceTest#thirdNicknameChangeInsideSevenDaysIsThrottledWithAWaitInSeconds`（`ProfileServiceTest.java:268`）— **测试造数据手滑**
    `Expecting actual throwable to be an instance of: com.example.app.userprofile.ProfileThrottledException but was: com.example.app.userprofile.ProfileFieldException: 昵称长度需在 2 到 24 个字符之间 at ...ProfileRules.requireNickname(ProfileRules.java:92) at ...ProfileService.updateProfile(ProfileService.java:132) at ...lambda$...$0(ProfileServiceTest.java:269)`
    根因：第 3 次改名提交的是单码点 `"四"`，先被 2 码点下限拦成字段级 400，压根走不到配额判定。历史值 `"一"/"二"/"三"` 走内存假件 `changes.append`（`:587`）不过校验，所以手滑只在 `"四"` 这一处。
13. `ProfileServiceTest#nicknameQuotaFreesOnTheExactInstantTheOldestChangeLeavesTheWindow`（`ProfileServiceTest.java:285`）— **测试造数据手滑**
    `com.example.app.userprofile.ProfileFieldException: 昵称长度需在 2 到 24 个字符之间 at ...ProfileRules.requireNickname(ProfileRules.java:92) at ...ProfileService.updateProfile(ProfileService.java:132) at ...ProfileServiceTest.java:285`
    根因：同第 12 条，`updateProfile(USER, "四", null)` 的单码点新昵称。修口同样只动造数据（`"四"` → `"四号"`，`:286` 的期望值同改）。

### 三条共享根因（修口按根因下手，不逐条打补丁）

- **根因 A｜自增 id 每次 `@BeforeEach` 都在换**：`ProfileHttpTest.seedAccount:556` 先 `DELETE FROM user_account WHERE email = ?` 再 `INSERT`，邮箱唯一但自增 id 每次都往上跳（本次运行里 owner 已到 341、handle 冲突行到 345/366）；而 `clearAndSeed:129-133` 只按**新** id 删 `user_profile`/`nickname_change_log`/`user_interest`，上一个 id 留下的资料行永远带着 `zhangsan_01`。→ 吃掉第 1/2/3/4 条。修法是让 `seedAccount` **插入即幂等**（按邮箱存在就复用，不删账号），id 从此稳定，清理自然覆盖到"该账号的全部状态"。
- **根因 B｜`ProfileHttpTest` 只有入口清理、没有出口清理**：`:376` 给对手账号直插 `alice_01`，类跑完就留给下一个类。→ 吃掉第 9 条。修法补 `@AfterEach`，对 owner 与 rival 两个账号清 `user_interest`/`nickname_change_log`/`user_profile`（账号行本身保留，这是根因 A 的前提）。这正是 lead 裁决的「夹具清理要覆盖每账号的全部状态——`user_profile` 与 `nickname_change_log` 都得清」。
- **根因 C｜造数据自己踩到自己要判的东西**：第 5/6/10/11/12/13 条共六条，红全部落在断言之前的构造（`List.of(null, …)` 两枚、`repeat(23)` 配 `hasSize(24)` 一枚、同账号三连改昵称一枚、单码点新昵称两枚）。这一类的修法一律是**改数据不改断言**，任何反向修口都算放宽。

### 为什么这里不需要「每用例独占 handle」

lead 原话给了两条并列的修法候选（每用例独占 handle / 夹具清理覆盖全部状态），本轮取第二条并证明第一条不必要：根因 A 关掉之后 owner 的 id 在一次运行内恒定，`clearAndSeed` 与新增的 `@AfterEach` 两头夹住同一个 id 的全部状态，`zhangsan_01` 与 `alice_01` 就不可能跨用例存活；再叠「每用例唯一 handle」只会把测试数据变成随机数，判据反而不再可复现（断言里写死了 `zhangsan_01`）。全程**没有任何一处 `try/catch` 吞 `DuplicateKeyException`**——污染是被消除的，不是被掩盖的。

### 唯一一处 `src/main/` 改动的口径

第 7 条走 `JdbcUserProfileRepository.create:63`：建行时把 `created_at` 从 `accountCreatedAt(userId)`（`:93-101` 那颗既有兜底读取器）**预置**进去，让「行不存在」与「行存在」两条读取分支给出同一颗值。这既不改 `ProfileService.me:93-96` 的优先级（不引入新的裁决），又满足契约「唯一依据是主体账号创建时间」，并且 `V11__user_profile.sql` 的两个时间列都没有 `ON UPDATE CURRENT_TIMESTAMP`，写入路径不会再把这颗值顶走。`updated_at` **不**预置：V11 头注把它的真值判给服务层传入的那颗 Clock，仓库补行时手里没有 Clock，硬编一颗反而是第三颗时刻的来源。账号行不存在（异常数据）时仍走列默认值。

### 实跑结果（15:2x 全量，`/root/workspaces/test1/mvn-gate-17-20261219.log`）

`Tests run: 1211, Failures: 1, Errors: 0, Skipped: 3`（基线 1211/5/8/3 → 13 条红清掉 12 条）。四个受影响类：`CurrentUserReaderTest` 10/10、`ProfileServiceTest` 36/36、`ProfileHttpTest` 20/20、`ProfileSchemaMigrationTest` 13/14。post 与认证面逐类零回归。3 条 Skipped 全是 `RedisRankingCacheTest` 的 `redis.it` 系统属性门禁（`closedConnectionSurfacesAsRuntimeExceptionForTheFallbackPath`、`put_landsUnderTheRequestedKeyWithATtl`、`get_thenInvalidate_hidesTheKeyAgain`），基线在册、与本变更无关。

### 第 6 条的分类要更正：那是一条**双重红**

按本节第 6 条把改名流水请出去之后，红没有消失，而是**换了一具尸体**：同一发 `"🧭".repeat(24)` 从 429 变成 500，服务端 `SQLState 22001`，出口 `JdbcUserProfileRepository.updateIdentityAndBio`。429 挡在前面时这一层根本没机会露面——所以第 6 条的正确分类是「造数据手滑 **盖住了一条实现 GREEN 缺口**」，两类都有，请出去流水只是把第二层揭出来。

第二层的实测取证（h2 2.5.252，`MODE=MySQL`，一次性探针 `H2Probe`）：

- `CHARACTER_LENGTH('🧭🧭') = 4`——H2 把长度按 **UTF-16 code unit** 计；
- `VARCHAR(24)` 收 24 枚 🧭 → `Value too long for column "v CHARACTER VARYING(24)": … (48)`，`NVARCHAR(24)` 同样拒，`VARCHAR(48)`/`NVARCHAR(48)` 收得下；
- MySQL `utf8mb4` 的 `VARCHAR(24)` 按**字符**计，24 枚 emoji 放得下。

即 `V11` 的 `nickname VARCHAR(24)` 对 MySQL 正确、对我们唯一可测的 H2 过窄，而契约（`contracts/user-profile.openapi.yaml:292 maxLength: 24` + `:32-34`「码点口径、emoji 计 1」）与 `ProfileRules.requireNickname:90` 的 `codePointCount` 都站在「24 码点合法」这一侧。V11 原本那条列宽注释（旧 `:62-63`「VARCHAR(24/15/200) 的字节数在 utf8mb4 下只会更宽不会更窄，不会出现应用放行、库截断」）**论证的是字节维度，恰好问错了问题**：会撞的不是字节，是 code unit。

修口（`V11__user_profile.sql`）：口径统一成「应用层码点上限 × 2」——`nickname 24→48`、`bio 200→400`、`nickname_change_log.old_value/new_value 24→48`，并在三处列注重建论证。码点上限的判据**没有动、也不在 DDL 里**（V11 头注本就登记「码点上限全部在应用层」），放大列宽只是把「最坏情况一码点占两个 code unit」的余量留给库；`handle VARCHAR(15)` 不放大，形态限定 ASCII 后一码点恒等于一 code unit。改名流水那两列一起改的理由单独写了：只改资料表会留下「名字改成了、流水插不进去」的 500，下一轮频率窗口就会算错。

### 唯一剩下的那条红：第 8 条修完接线之后才第一次有机会跑

`ProfileSchemaMigrationTest#theProbeRunsOnH2InMysqlModeAndSaysSo` 现在真跑了，随后死在自己的取证断言上：`assertThat(connection.getMetaData().getURL()).contains("MODE=MySQL")` 实得 `jdbc:h2:mem:myfirst`。探针复现同一条事实：`getDatabaseMetaData().getURL()` 会把连接串上的设置段**整段抹掉**（`jdbc:h2:mem:probe;MODE=MySQL;… → jdbc:h2:mem:probe`），所以这条断言在 H2 上永不可能成立——它此前被 `ParameterResolutionException` 挡在解析阶段，从没执行过，属于「一条从未亮过的灯」。兼容模式的正确取证出口是 `INFORMATION_SCHEMA.SETTINGS`，实测 `SETTING_NAME=MODE → MySQL` 取得到。**这条改动落在一条既有断言的取证口径上，按纪律不自行动手，已上报待裁决。**

## 26. §5.6 顶栏账号区交回（#16）：一份入口而不是两份、首帧等高占位的结构保证，以及一条 jsdom 证不了的东西

### 落点与「为什么只有一份入口」

真值面 `frontend/src/components/site/site-header.tsx`，`git diff --numstat` = **47 增 / 0 删**：账号区 JSX 在 `:123-138`（容器 `:125`）、文案常量 `:33`、共用尺寸类 `:45`、凭据读取 `:52`。台账原写的桌面 CTA `:98-101` 与抽屉 CTA `:149-152` 一个字没动，因 47 行全部增补在它们上方，现位移到 `:145-148` 与 `:196-198`（位移量与 numstat 吻合，这本身就是「没顺手改 CTA」的可复核证据）。

判据(4)「账号区在移动端菜单收起时仍可见」的实现选择是**只在右侧控件组出一份**，抽屉里不再复制：抽屉收起时右侧那份照常在场，而往抽屉里再加一份会变成同一去处两个入口，也与既有判据「抽屉默认不渲染、不留隐藏壳」相冲。窄屏（<sm）AI CTA 本来就 `hidden sm:inline-flex`，让出的宽度足够账号区（390px 实测待 e2e 复跑，见下）。

### 三态同宽不是靠「文案差不多长」，是靠容器定宽

`w-[6.75rem]` 的容器 + 三态一律 `w-full min-h-11`：占位、登录入口、个人中心入口填的是同一个盒子，宽度不由 `'Sign in'`/`'Profile'` 的字符数决定，`min-h-11`(44px) < 行 `h-16`(64px) 所以登录前后顶栏高度零变化。这条是判据(3)「与已登录态同宽」唯一能被机器钉住的写法——按文案长度断言同宽，改天换个词就假红。

凭据读取复用 `@/components/posts/use-access-token`（`{token,resolved}`）而不是在顶栏另写一次 `readAccessToken()`：`resolved` 存在的理由正是「SSR 恒 null 时不许呈现任何一侧入口」，自己重写一遍就会把它退化成 `token === null` 即未登录，那正好违反 Scenario 5 的前半句。跨目录 import 的代价（site → posts）小于把 hydration 抖动重新引入的代价。

### 文案为什么是本地常量

`content/profile-copy.ts` 的头注释自称是「资料域三页与顶栏账号区的英文文案单一来源」，但它**没有顶栏短标签这一档键**：`gate.action`（'Sign in'）归 /me 门禁行、`identity.eyebrow`（'Account'）归资料卡眉题，各受自己的字数与语气仲裁。借过来等于把两处独立仲裁焊死——日后它们为页面语境改词，顶栏跟着莫名变。故按 `HEADER_CTA:21` 的同文件先例（顶栏 CTA 也刻意不复用 `AI_CTA.label`）放本地常量并在注释里留了「若 §6 裁决并入 profile-copy 就改这里」。**规格与台账在此处口径冲突**：spec.md Scenario 4 正文写「链接经 `navHref()` 派生」，而 `navHref()` 只服务 `NAV_ITEMS`/页脚判别式、`ROUTES.ME` 根本不是 `NavTarget`（真借用会直接类型错），台账 tasks.md:52 与 lead 纠正均要求取 `ROUTES.ME`/`ROUTES.LOGIN`——落地按后者，Scenario 4 的措辞归 §6 校正。

### 一次 mutation 核验暴露了 jsdom 的能力边界

M1 两态 href 互换、M2 去掉 `min-h-11`、M3 撤掉等高占位（首帧直接给入口）、M4 解析期整块缺席 —— 四条全部 KILLED。M5 把容器改成 `hidden md:flex` **SURVIVED**：jsdom 不跑 CSS，`toBeVisible` 语义在这里不存在。修口不是放宽而是补一条能跑的守卫 + 把证不了的那半半句挪到能证的地方：新增判据 `:168` 禁账号区容器出现 `hidden|sr-only|invisible|collapse` 或 `{bp}:flex` 一类收隐前缀（结构性，可杀 M5），真可见性与 `scrollWidth-clientWidth` 归新增 `tests/e2e/site-chrome-account.spec.ts`（390×844 几何高 ≥44±0.5、收起时 `toBeVisible`、登录前后 banner 高度逐像素相等、并用 `page.request.get` 取**未水合文档**验首帧无入口——等 `page.goto` 之后再查「首帧没有入口」是在查一个已经过去的瞬间）。**该 e2e 文件本轮未实跑**：lead 正在串行跑全量闸口、`styling.test.mjs` 独占 `.next`，我为避让把临时起的 `next dev`（3113）起停两次并已 TaskStop 确认 killed。

### 数字与三处判据侧自我纠错

定向 `site-header-account 12/12 + site-chrome 13/13（零修改，mtime 仍 12-13 19:06）+ contrast 7/7`；全量 `npm test` **60 files / 738 passed / 0 skip**（基线 59/727，该次含我 11 条，第 12 条为 M5 守卫、后加并单跑 12/12 绿 ⇒ 串行复跑预期 739）；`npx tsc --noEmit` exit 0（tsconfig include `**/*.ts`，新增 e2e spec 在类型面内）。三处判据写错全在测试侧、零放宽：① `fileURLToPath(new URL(...))` 在 jsdom 环境抛「URL must be of scheme file」，改用既有先例 `import.meta.dirname`（照 `not-found-page.test.tsx:50`）；② 源码扫描按纯文本数 `navHref(` 得 3，第三处是文件头纪律注释里的「navHref()」四个字，改数真实调用点 `href={navHref(`；③ 同一条扫描把注释里作为纪律说明出现的 `'/me'` 当违例，改为只扫剥注释后的代码行（`HEADER_CODE`），断言的强度落在「代码行里不许有裸字面量」，不落在「注释不许提纪律」。唯一删除动作 = 删我自己同轮误写的重复 `const HEADER_CODE` 块（重复声明会编译失败），未删任何他人行；mutation 脚本用临时改写 + `sha1` 校验复原。

## 27. §6 收口（lead 亲自串行执行）：后端归零、e2e 首次实跑、四个 make 目标的真实结果，以及一条不能靠本单元凑数的 WARN

### 后端最终四数与那条探针的取证出口之争

`mvn -B -f backend/pom.xml test` = **1211 / 0 failures / 0 errors / 3 skipped，BUILD SUCCESS**（`/root/workspaces/test1/mvn-final-17-20261220.log`），基线 13 条红全转绿、零回归。3 条 Skipped 点名 `RedisRankingCacheTest` 的 `closedConnectionSurfacesAsRuntimeExceptionForTheFallbackPath` / `put_landsUnderTheRequestedKeyWithATtl` / `get_thenInvalidate_hidesTheKeyAgain`（`redis.it` 属性缺失），与基线同三条、非本变更引入。

最后一条红 `ProfileSchemaMigrationTest#theProbeRunsOnH2InMysqlModeAndSaysSo` 的修法值得留痕，因为它是一次**取证出口选错**而不是判据太严：原判据 `connection.getMetaData().getURL()).contains("MODE=MySQL")` 在 `application-h2.yml:16` 明明写了 `MODE=MySQL` 的前提下仍然红——H2 的 `getURL()` 只回驱动规格里「库名」那一段，连接串上的设置段被抹掉，实测拿到 `jdbc:h2:mem:myfirst`。在这个出口上「读不到」与「没开」不可区分，守卫会退化成一枚会误报的灯。改判为正向查 `INFORMATION_SCHEMA.SETTINGS` 里 `SETTING_NAME='MODE'` 并逐字 `isEqualTo("MySQL")`——SETTINGS 报的是本条连接**实际生效**的模式，不看连接串写过什么、只看引擎认下来什么，比字符串更强也更接近要证的命题；查不到行由 `queryForObject` 抛 `EmptyResultDataAccessException` 直接把用例做红，**没有**松成「读不到也算通过」。该类 13/14 → **14/14**。

### 前端唯一数定死，以及 cooldown 那半句闸门为什么此前没人钉

`npm test` = **62 test files / 779 tests passed / 0 failed / 0 skipped**（`/root/workspaces/test1/fe-full-20261220.log`）。历史三个数（737、738、预期 739）都是不同落盘时点的中间态，一律作废，收口以此数为准。

`profile-editor.tsx:173` 的 `if (token === null || cooldownText !== null) return null` 是写侧的第二道闸门，但此前只有未登录那一半条件被 `第二道闸门：绕开禁用直接提交两张表单，请求数为 0` 覆盖，**cooldown 这一半没有任何用例**。补 `冷却态的第二道闸门：绕开禁用按钮再提交，一笔都不多发`：429 带 `Retry-After: 45` 进冷却后，用 `fireEvent.submit(form)` 绕开那颗 disabled 的按钮再提交一次，断 `sent` 长度不变、`putCount` 仍为 1，并顺带断一次徒劳提交不得改写状态（输入框仍可编辑、倒计时不被清零或重算）。三次变异逐条定位各自唯一的判据归属：① 摘 `|| cooldownText !== null` → **只红新用例这一条**（1 failed | 26 passed），坐实它是该守卫的唯一判据；② 摘 `profile-handle-form.tsx:132` 按钮的 `|| disabled === true` → 红 4 条既有判据；③ 摘 `:141` cooldown 段 `text-muted-foreground` 类 → 红 4 条。三处全部还原并 `md5sum -c` 对基线校验 OK。

一个过程教训值得抄给下一个工位：做第二次变异前先跑 `md5sum -c` 是**报告**而不是**还原**，它失败只说明上一处还没改回去。本轮因此在 `:132` 上连踩两次（变异 3 跑完时 `:132` 仍是坏的、`text-sm` 还被叠加成 `text-sm text-muted-foreground text-muted-foreground`），最后靠逐行 `sed -n '132p;141p'` 复看才定住。还原动作必须显式写，不能指望校验命令顺手做掉它。

### e2e 首次实跑：环境限制、在册通路，以及 spec 自身那个「在 about:blank 上量高度」

`tests/e2e/site-chrome-account.spec.ts` **5 passed / 0 failed / 0 skipped**（生产产物 chromium，`/root/workspaces/test1/e2e-16c.log`）。这是该文件第一次真跑，此前所有轮次都因避让 `.next` 串行闸口只起停过临时 dev server。

`make dev-up` 在本环境跑不起来，且这不是配方可调：`scripts/dev-up.sh` 没有 frontend-only 开关（选项只有 `--backend-port/--frontend-port/--profile/--build`），它总起后端；而后端数据源按 `application.yml:36` 的在册裁决**没有可降级形态**（「没有库，这个应用什么都做不了」，且故意不给口令兜底默认值）；本机此刻无活 MySQL 实例（`mysql-connector-j` 抛 `Connection refused`；§14 用过的那个 3307 实例已在会话内被用户关停且 MUST NOT 重启）；`com.h2database` 是 `scope=test`，主应用运行时根本没有驱动。（**2026-12-20 勘误**：本句原文写作「本机无活 MySQL…与 ADR-0014 登记的『仅 H2 实测、MySQL 侧待活库复验』同源」，其中两件事都不成立——ADR-0014 内文对「仅 H2 实测」与「MySQL 侧」均**零命中**（实测 `grep -c` 各为 0），该口径并非该 ADR 登记；而「本机无活实例」只是**当下的运行环境**陈述，不构成「V11 从未在 MySQL 上实跑过」，后者与 §14 的实测及 binlog 复证冲突。MySQL 侧的唯一准确口径归一见 §31，该措辞的真实出处是 design D-12 的退让分支而非 ADR。）所以本轮走的是 `scripts/e2e.sh` 自己在 usage 里承认的合法入口——`--prod --frontend-url <url>`（「显式基址，用于测非 dev-up 拉起的服务」），前端用 `make build` 产物 + `npx next start -p 3113`，并显式声明 `E2E_TOPOLOGY=frontend-only E2E_WORKERS=1`，跑完立即停服务。**没有**手搭 playwright、**没有**自造拓扑名。

首跑 4 passed / 1 failed，失败不是实现回归而是这条新 spec 自己的缺陷：`:90` 在 `gotoHome` **之前**调 `headerBoxHeight`，页面还停在 `about:blank`，`getByRole('banner')` 只能等到 30s 超时；而 `:86` 那段 token 的 `addInitScript` 被排在「未登录」测量之前，即使补上 goto 也量不到未登录态。改成先无凭据导航量未登录高度、再注入凭据导航量已登录高度，判据（±0.5px 等高、`href=/me`、可点高度 ≥44px）逐字未动。**这类「退出码之外还要看 call log」的动作省下了一次误判实现回归的返工**——`waiting for getByRole('banner')` 直接把责任指到测试侧。

顺带修正一条准备写进移交的口径：顶栏的**已登录态在真实浏览器里是可观测的**（个人中心入口可见、`href=/me`、登录前后等高），只要用 `addInitScript` 造出凭据即可观测；不可观测的是**真登录闭环**（本单元未交付登录流程），二者不要混写成一句。

### 四个 make 目标的实跑结果，其中一条 WARN 不归本单元

`make contract-doc` **exit 0**（本轮首次成功执行）；`make contract-check` **exit 0**；`make healthcheck` **exit 0，但 1 WARN / 0 FAIL**；`make verify` 结果见本节末。§6.4 写的是「须 0 WARN 0 FAIL」，而这条 WARN 是 `变更 add-spots-list-page — 无 delta spec`，取证为既有：该目录只有 `proposal.md` 与 `tasks.md`、**根本没有 `specs/` 目录**，且 `git status` 对该目录为空（本单元未触碰）。本变更自身在探针里是 `OK 变更 add-user-profile 四件套齐备`。为满足一个全局计数去给别人补 delta spec，与「不为让守卫变绿而放宽判据」是同一种错，故只登记不代改。

`make contract-doc` 不是可选项而是**重锁的必经一步**：改完契约 description 后 contract 整包首轮 **37/38**，唯一红是 `OpenApiIndexTest#committedIndex_matchesInMemoryGenerationLineByLine`，判据自带修法（「若是刚改了契约：跑 make contract-doc 重新生成」），因为 `contracts/index.md` 的表里带的是**每份契约的短哈希列**。按它重生成后 contract 整包 **38/38** 全绿。

### 契约 description 两处改词与三方锁值

`contracts/user-profile.openapi.yaml` 两处 description（schema 面零改动）：`:174` 的「按字典序稳定输出」与 `:238` 的「本契约刻意**不声明数组序**」自相矛盾，改为「数组序不在本契约的承诺范围，口径同 `/api/interest-tags` 的说明」；`:324` 的「收藏数……只出现在本人视角」是**假事实**——实测 `bookmark_count` 在 `ProfilePublicView`（契约 `:376`）同样在 required 集里，且 `ProfileViews.java:64` 明写访客侧 `bookmarkCount` **恒为 null**、键必出，公开视图真正缺席的是 `user_id` 与 `updated_at`。改词后新锁值三方逐字一致：实测 `sha256sum` = `contract.lock` 第 6 行 = `ProfileOpenApiContractTest.LOCKED_SHA256` = `663d8fdb01ac217f98ee2224d9d6fbb81902960970e0300697ed9dbf4b7a2171`，且在 `contracts/` 目录内 `sha256sum -c contract.lock` 六份全 OK（该命令必须在 `contracts/` 内跑，lock 里存的是相对路径，在仓库根跑会报六个 `No such file or directory`，那是路径问题不是漂移）。

兼容性红线复验：`AuthDtos.java` 与 `contracts/auth.openapi.yaml` `git status` 为空，`UserPublic` 逐字仍是 `id, email, status, createdAt`；`PostWireGoldenTest.java` mtime 12-18 09:19、`PostViewKeySetTest.java` 12-17 09:17，均早于本变更开工日；`contracts/posts.openapi.yaml` 那 13 行纯增补 mtime 08:36 早于本轮所有动作，属他人 WIP，未触碰。

### 台账勘误：`navHref()` 被误扩成账号区链接的派生函数

delta `homepage-site-chrome/spec.md:24` 原写「链接经 `navHref()` 派生而非裸 href 字面量」，与已落地判据互斥：`navHref(target: NavTarget)` 只服务 `NAV_ITEMS` 与页脚那批条目（全仓调用点仅 `site-header.tsx` 两处 + `site-footer.tsx` 一处），账号区入口不是导航项，按字面实现就得扩 `NavTarget` 联合或把个人中心塞进 `NAV_ITEMS`，两者都会改掉既有导航契约的键集。勘误为「由 `ROUTES.ME` 在册常量派生」。同批把 tasks §5.6 里三处 `site-header.tsx` / `routes.ts` 行号改成**符号锚点**并写明理由：账号区实现对该文件是纯增补（47 增 / 0 删），CTA 位置整体下移，把行号写进台账等于留下一条会误导下一位读者的假坐标。design D-2 末段与 proposal 的 ADR-0014 段补上 **V11 列宽取度量 ×2** 的完整依据（`nickname` 48 / `bio` 400 / `nickname_change_log` 两列各 48、`handle` 不放大；H2 按 UTF-16 code unit 计长而 MySQL `utf8mb4` 按字符计；契约 `maxLength: 24` 与 `ProfileRules` 的 `codePointCount` 一字未动——放大的是物理容器不是产品度量），并同步升格进 `context/decisions/0014-*.md` 决策其一之后。勘误后 `npx openspec validate add-user-profile --type change --strict` = **valid**。

`user-profile/spec.md:225`「匿名公开端点漏放行必须被发现」经核查**不是缺陷**：`ProfileHttpTest#anonymousVisitorReadsAPublicProfileWithABody` 已按三层断言（200 / 体非空 / ≥3 键）钉住漏写 `permitAll` 的空体 403 症状，真能转红。它的真实缺口是**没有 mutation 级证据**（没人真删过放行行来验证它转红），按缺口登记，不改规格。

### 移交登记（§6.5 口径，含本轮新增）

除 tasks §6.5 已列的五项（SSR 认身裁决、`api-conventions.md` §2 分页 stale、暗色挂载点接通后须登记新增状态色对到 `contrast.test.mjs`、登录闭环未交付、`PostAccessDeniedException.java` 注释四种 vs 端口实际五种成因）之外，本轮另登记：

1. `make healthcheck` 的全局 1 WARN 来自既有 `add-spots-list-page` 无 delta spec，不归本单元；本变更侧为 OK。
2. `make dev-up` 在无活 MySQL 的环境里不可能成功，因此**任何**依赖它的运行态证据都要走 `scripts/e2e.sh --prod --frontend-url` 这条在册通路；本轮 e2e 的前端拓扑是这么来的，后端拓扑（`E2E_TOPOLOGY=full`）在本环境仍**未取证据**。
3. `content/profile-copy.ts` 未跟踪、无 git 基线，五个 `PROFILE_COPY` 消费者测试只按符号引用、**没有逐值快照**，文案被改不会有用例红。
4. 顶栏两个短标签按 `HEADER_CTA` 先例留本地常量、未入 `profile-copy.ts` 单源，待该文件 owner 裁决。
5. `components/posts/block-skeleton.tsx` numstat 34 增 / 6 删混有他人 WIP，无法从本轮改动里分离。
6. e2e 的已登录态靠 `addInitScript` 造凭据，不等于真登录闭环可用；`E2E_TOPOLOGY=full` 侧证据仍缺。
7. 参数级契约守卫缺失（契约只锁 schema 键集与枚举，query 参数面没有对账守卫）。
8. `PROFILE_COPY` 零消费者键现存六枚：`edit.interestsLabel` / `edit.interestsHint` / `edit.saveInterestsLabel` / `edit.savingInterestsLabel` / `publicPage.yourPageLabel` / `publicPage.backLabel`（`backLabel` 裸名另有 4 处命中，全在 posts 域同名键，不算本域消费者）。
9. canonical `openspec/specs/homepage-site-chrome/spec.md:17` 仍是 CTA 旧文案串（delta 已在 #18 勘误、canonical 未回灌），归档时才按 openspec 流程合并。
10. `user-profile/spec.md:225` 缺 mutation 级证据（见上节）。

## 28. §6.2 逐 Scenario 证据表（15 Requirement / 46 Scenario，收口当轮现算）

口径说明：三张表的 Requirement / Scenario 逐条来自本轮现读的三份 delta 文件（`user-profile` 13R/38S、`homepage-site-chrome` 1R/5S、`posts` 1R/3S，合计 15R/46S，无遗漏无合并）。「测试文件与用例名」全部为本轮在测试源码里逐条 grep 到的真实用例名（后端为方法名、前端为 `it()` 标题前缀），未 grep 到的一律不写。「实测证据」列引用 §27 已实跑结论（后端 1211/0/0/3 skipped、契约整包 38/38 与三方锁值、前端 62 files/779 tests、e2e 5 passed），本表不另跑任何构建或测试命令。「无独立判据」这一档不等于漏实现：它表示该 Scenario 的断言没有专属用例，而由继承的既有判据（同一组件的旧用例）或运行态通路（生产产物 e2e）承担；这一档与「继承既有判据」都如实点名承担者，不写成达标。

### 表一 user-profile（13 Requirement / 38 Scenario）

| Requirement | Scenario | 判据要点（一句话） | 测试文件与用例名 | 实测证据 |
| --- | --- | --- | --- | --- |
| R1 用户资料以独立能力面对外表达且认证域对外视图零变化 | 认证面对外键集不变 | `UserPublic` 仍逐字为四键，auth 契约锁与端点计数原样通过 | backend/src/test/java/com/example/app/auth/AuthenticationServiceCurrentUserTest.java#anActiveSubjectReadsItsOwnPublicFields_andWritesNothingAtAll、backend/src/test/java/com/example/app/auth/AuthResponseGuardRuntimeTest.java#noResponseCarriesAKeyOutsideTheDesignWhitelist、backend/src/test/java/com/example/app/contract/OpenApiLockManifestTest.java#lockManifest_coversEveryContractFile_matchesMeasuredSha_andHasNoRedundantEntry | 后端全量 1211/0/0；`sha256sum -c contracts/contract.lock` 六份全 OK |
| R1（续） | 两份资料视图的键集各自钉死且差集固定 | 两份键集各与契约逐字一致，差集只出现在 `ProfileView` 一侧 | backend/src/test/java/com/example/app/contract/ProfileOpenApiContractTest.java#bothViews_pinKeyOrderAndTheirDifferenceIsExactlyTwoProfileOnlyKeys、backend/src/test/java/com/example/app/userprofile/ProfileHttpTest.java#ownProfileHasExactlyElevenKeysInOrderAndLegacyUsersGetAnEmptyOne、同文件#publicViewPinsNineKeysAndKeepsNullableKeysPresent | ProfileHttpTest 20/20；contract 整包 38/38 |
| R1（续） | 公开视图的可空字段键必出值可为 null | 未设简介与头像时 `bio`/`avatar_key` 两键在场、值为 null | backend/src/test/java/com/example/app/userprofile/ProfileHttpTest.java#publicViewPinsNineKeysAndKeepsNullableKeysPresent、backend/src/test/java/com/example/app/userprofile/ProfileSchemaMigrationTest.java#aProfileRowWithOnlyTheUserIdHasNothingFilledIn | ProfileHttpTest 20/20；ProfileSchemaMigrationTest 14/14 |
| R2 展示名可重复而寻址标识全站唯一 | 两个账号取同一展示名成功 | DDL 面昵称可重复、handle 唯一 | backend/src/test/java/com/example/app/userprofile/ProfileSchemaMigrationTest.java#nicknameMayRepeatWhileHandleMayNot、同文件#handleIsUniqueButManyUsersMayHaveNoHandle | ProfileSchemaMigrationTest 14/14 |
| R2（续） | handle 已被占用是字段级冲突而非整页错误 | 409 且 `error` 逐字 `HANDLE_TAKEN`，界面只标该控件 aria-invalid、不渲染后端 detail | backend/src/test/java/com/example/app/userprofile/ProfileHttpTest.java#takenHandleIsAConflictAfterCaseNormalizationAndWritesNothing、frontend/src/__tests__/notice-normalize.test.ts#S1 409 HANDLE_TAKEN 归为字段级校验，并把字段定位为 handle、frontend/src/__tests__/me-edit-page.test.tsx#handle 冲突（409 HANDLE_TAKEN）只标那一枚输入框并走字段级归槽 | ProfileHttpTest 20/20；me-edit-page.test.tsx 27/27；notice-normalize 相关 44/44 |
| R2（续） | 大写输入归一后判重 | 归一发生在判重之前、落库为小写且不产生第二条记录 | backend/src/test/java/com/example/app/userprofile/ProfileServiceTest.java#handleIsNormalizedBeforeTheUniquenessCheck、同文件#normalizedHandleIsStoredLowercase、ProfileHttpTest.java#takenHandleIsAConflictAfterCaseNormalizationAndWritesNothing | ProfileServiceTest 36/36 |
| R2（续） | 形态非法的 handle 一次只报一个字段 | 400 且 `errors` 至多一键，界面不显示后端文案 | backend/src/test/java/com/example/app/userprofile/ProfileHttpTest.java#malformedHandleIsA400WithAtMostOneErrorKey、backend/src/test/java/com/example/app/userprofile/ProfileServiceTest.java#malformedHandleReportsOnlyTheHandleField、同文件#onlyTheFirstOffendingFieldIsReported、frontend/src/__tests__/me-edit-page.test.tsx#形态非法（400 单键 errors）只标昵称框并挂上派生 id | ProfileHttpTest 20/20；ProfileServiceTest 36/36；me-edit-page.test.tsx 27/27 |
| R3 资料写侧一律要求登录且三条 PUT 各自独立判定 | 匿名写入统一 401 单一文案 | 五种不可用凭据的响应逐字一致（401、两键键序、同一 detail），不按成因分档 | backend/src/test/java/com/example/app/identity/CurrentUserReaderTest.java#allFiveUnusableCredentialCausesConvergeToEmpty、同文件#unusableCredentialCausesAreExactlyFive、同文件#theUnauthenticatedMessageHasASingleSource、backend/src/test/java/com/example/app/userprofile/ProfileHttpTest.java#anonymousWritesAllTakeTheSameSingleMessageFourZeroOne、同文件#anonymousReadOfPrivateProfileIs401WithTwoKeysInOrder | CurrentUserReaderTest 10/10；ProfileHttpTest 20/20 |
| R3（续） | 整批替换兴趣标签幂等 | 同一集合连续两次 PUT 响应相同、`user_interest` 行数不变 | backend/src/test/java/com/example/app/userprofile/ProfileHttpTest.java#replacingInterestsWithTheSameSetIsIdempotentOnTheWire、backend/src/test/java/com/example/app/userprofile/ProfileServiceTest.java#replacingWithTheSameSetIsIdempotent | ProfileHttpTest 20/20；ProfileServiceTest 36/36 |
| R3（续） | 改昵称失败不覆盖已成功的 handle | 三条写各自独立成立，被拒的昵称不回退已提交的 handle | backend/src/test/java/com/example/app/userprofile/ProfileHttpTest.java#aThrottledNicknameWriteLeavesTheCommittedHandleAlone、backend/src/test/java/com/example/app/userprofile/ProfileServiceTest.java#aFailedNicknameWriteLeavesTheCommittedHandleAlone、frontend/src/__tests__/me-edit-page.test.tsx#handle 先设成功、昵称随后被拒：两条状态互不覆盖 | ProfileHttpTest 20/20；ProfileServiceTest 36/36；me-edit-page.test.tsx 27/27 |
| R4 改名频率限制只以 Retry-After 表达 | 超频返回 429 且必带 Retry-After | 昵称 7 天超两次、handle 30 天超一次即 429，`Retry-After` 为不小于 1 的秒数 | backend/src/test/java/com/example/app/userprofile/ProfileHttpTest.java#thirdNicknameChangeInsideSevenDaysIs429WithRetryAfter、backend/src/test/java/com/example/app/userprofile/ProfileServiceTest.java#thirdNicknameChangeInsideSevenDaysIsThrottledWithAWaitInSeconds、同文件#secondHandleChangeInsideThirtyDaysIsThrottled、同文件#issueCodesAgreeWithTheirStatusesAndRetryAfter、backend/src/test/java/com/example/app/contract/ProfileOpenApiContractTest.java#throttleResponse_carriesMandatoryRetryAfter_andNothingElseAboutQuotas | ProfileHttpTest 20/20；ProfileServiceTest 36/36；contract 整包 38/38 |
| R4（续） | 界面倒计时只信响应头 | 按钮禁用 + 按钮下方逐字倒计时，秒数只取该响应头，不出现窗口天数或错误码字符串 | frontend/src/__tests__/profile-api.test.ts#429 带 retry-after: 47 → 结果交出 retryAfterSeconds: 47、frontend/src/__tests__/profile-bff.test.ts#PUT /api/me/handle 转发 Retry-After（等待时长只在这枚头里）（分组）、frontend/src/__tests__/profile-failure.test.ts#输入带 retryAfterSeconds: 47 → notice 分支交出 47、frontend/src/__tests__/me-edit-page.test.tsx#429 带 Retry-After：按钮禁用 + 按钮下方逐字倒计时、同文件#倒计时一秒一格递减，减到 0 整句缺席、按钮同时恢复可点 | me-edit-page.test.tsx 27/27；前端全量 62 files / 779 tests 全绿，`npx tsc --noEmit` exit 0 |
| R5 他人公开主页按 handle 寻址、只出公开字段且匿名可读 | 不存在的主页是真 404 且不可寻址 | 404 + 两键 `{error,handle}` + 回显截 64 码点，前端落域内 not-found 且承载体不含字符串 "404" | backend/src/test/java/com/example/app/userprofile/ProfileHttpTest.java#unknownAndMalformedHandlesAreUnaddressableWithATruncatedEcho、backend/src/test/java/com/example/app/userprofile/ProfileServiceTest.java#unknownAndMalformedHandlesAreBothUnaddressable、同文件#echoedHandleIsTruncatedAtSixtyFourCodePoints、frontend/src/__tests__/public-profile-page.test.tsx#上游 404 ⇒ 调 notFound()、同文件#域内 not-found 承载页不含字符串 "404" | ProfileHttpTest 20/20；ProfileServiceTest 36/36；前端全量 779 tests 全绿 |
| R5（续） | 匿名访客照常读到公开资料 | 无凭据请求存在的 handle 得 200 公开视图，页面不出门禁与登录提示 | backend/src/test/java/com/example/app/userprofile/ProfileHttpTest.java#anonymousVisitorReadsAPublicProfileWithABody、frontend/src/__tests__/profile-api.test.ts#字典与他人主页是匿名公开读、frontend/src/__tests__/public-profile-page.test.tsx#匿名直出 | ProfileHttpTest 20/20；前端全量 779 tests 全绿 |
| R6 展示名解析有唯一降级链且以码点度量 | 昵称为空时不显示 null 也不显示邮箱 | 唯一链 nickname → 邮箱掩码标签 → handle，null 与空串同分支且绝不外溢邮箱 | backend/src/test/java/com/example/app/userprofile/ProfileServiceTest.java#nicknameWinsOverBothFallbacks、同文件#displayNameFallsBackToTheMaskedEmailLabel、同文件#emptyStringAndNullNicknameTakeTheSameBranch、同文件#displayNameFallsBackToHandleWhenTheDirectoryHasNoRow | ProfileServiceTest 36/36 |
| R6（续） | 同一作者在两处显示同一串 | 公开查询与本人视图共用同一条解析链，产出串逐字相同 | backend/src/test/java/com/example/app/userprofile/ProfileServiceTest.java#publicProfileResolvesThroughTheSameChain、backend/src/test/java/com/example/app/userprofile/ProfileHttpTest.java#publicLookupIgnoresHandleCaseAndAnonymityWhenResolvingDisplayName | ProfileServiceTest 36/36；ProfileHttpTest 20/20（两处 = 本人视图与公开视图；「条目作者位」的半句见本节末备注） |
| R6（续） | 中文与 emoji 按码点计数 | 边界通过与否由码点数决定，不按 UTF-16 长度 | backend/src/test/java/com/example/app/userprofile/ProfileServiceTest.java#nicknameIsMeasuredInCodePoints、同文件#emojiAndNonBmpCharactersCountAsOneCodePoint、同文件#bioIsMeasuredInCodePoints、backend/src/test/java/com/example/app/userprofile/ProfileHttpTest.java#nicknameBoundsAndEmojiAreMeasuredInCodePoints | ProfileServiceTest 36/36；ProfileHttpTest 20/20 |
| R7 私有页在未登录时呈现为页内门禁而非重定向或 404 | 门禁呈现而不隐藏入口 | 门禁外框（标题 + 原因 + 指向在册登录页的链接）在场，且一发私有请求都不发 | frontend/src/__tests__/me-page.test.tsx#客户端解析完成且无令牌：门禁外框在场、同文件#门禁的登录入口是指向在册登录页的链接、同文件#门禁不发任何私有请求 | 前端全量 62 files / 779 tests 全绿（该 44px 可点面积半句无独立判据，见备注） |
| R7（续） | 编辑页表单照常渲染只是保存不可点 | 全部字段照常可编辑、仅两颗保存按钮禁用；回车与程序化提交有第二道闸门 | frontend/src/__tests__/me-edit-page.test.tsx#解析完成且无令牌：门禁三句在场，全部字段照常渲染且能打进去，只有两颗保存按钮禁用、同文件#第二道闸门：绕开禁用直接提交两张表单，请求数为 0 | me-edit-page.test.tsx 27/27 |
| R7（续） | 服务端渲染首帧不闪门禁 | SSR 与首个水合帧只出骨架，不出现门禁文案 | frontend/src/__tests__/me-page.test.tsx#SSR 与水合首帧只出骨架、frontend/src/__tests__/me-edit-page.test.tsx#SSR 首帧只出直出骨架、frontend/src/__tests__/profile-load-notice.test.tsx#S1 branch 为 null（在途）时整条缺席 | me-edit-page.test.tsx 27/27；profile-handle-form + profile-load-notice 定向 14 passed |
| R8 页面区块各自仲裁且局部失败不吞已渲染内容 | 上游不可达显示链路失败而非业务态 | 502 或传输错误落链路档：撤脉冲与忙碌声明 + 一条区块级链路提示，其余区块照常 | frontend/src/__tests__/me-page.test.tsx#有效令牌 + 上游 502 backend unavailable：同一档失败形态，且给一个 Reload 出路、同文件#失败态撤掉脉冲与忙碌声明、frontend/src/__tests__/me-edit-page.test.tsx#GET 502 backend unavailable：出链路失败条而 NOT 门禁、frontend/src/__tests__/profile-load-notice.test.tsx#S1 502 体经真分岔后是 backend_unavailable 档 | profile-handle-form + profile-load-notice 定向 14 passed；前端全量 779 tests 全绿 |
| R8（续） | 续拉失败只出一条提示并保留第一页 | 撤滚动哨兵，尾部只一条失败提示 + 一个手动重试，第一页留在原位 | frontend/src/__tests__/post-feed.test.tsx#续拉失败：只给一条通知（不是每页一条）+ 一个手动重试入口（`/me` 的「我的帖子」经 frontend/src/components/profile/my-posts.tsx:25 复用该组件）、同文件#不给 author 时续拉 URL 与既有断言逐字一致、frontend/src/__tests__/me-page.test.tsx#我的收藏保持计数口径 | 继承既有判据 —— 承担者是既有 `post-feed.test.tsx` 与 `spots-feed.test.tsx`（同口径另有一条），本变更未为 profile 区块另立续拉失败用例 |
| R8（续） | 链路不通不得被判成未登录 | 有效令牌 + 传输错误必须落链路档，门禁一个字都不出现；漏进身份分支即转红 | frontend/src/__tests__/profile-load-notice.test.tsx#S1 502 体经真分岔后是 backend_unavailable 档，且同一棵渲染树里门禁零出现、同文件#S2 反向自检：同一元件遇在册 401 交出门禁而非失败条、frontend/src/__tests__/me-page.test.tsx#有效令牌 + 取数抛传输错误：出区块级失败条，门禁一个字都不出现 | profile-handle-form + profile-load-notice 定向 14 passed；前端全量 779 tests 全绿 |
| R9 可空字段缺失只减少呈现项且绝不补默认值 | 简介缺失不留空容器 | `bio` 为 null 时整段不渲染，不留空段落或占位框 | frontend/src/__tests__/public-profile-page.test.tsx#bio 为 null ⇒ 整段不渲染，不留空容器也不留「About」标签、frontend/src/__tests__/me-page.test.tsx#bio 与 handle 缺席只减少呈现项 | 前端全量 62 files / 779 tests 全绿 |
| R9（续） | 计数缺键整位缺席 | 计数键缺席 → 统计位与收藏位整位缺席、界面上不出现 0；真 0 如实显示 | frontend/src/__tests__/me-page.test.tsx#计数键缺席：统计位与收藏位整位缺席，界面上不出现 0、同文件#计数为 0 是明写的事实 | UI 侧两例在场（前端全量 779 tests 全绿）；schema 侧「MUST NOT 使用 `.optional()`」半句无独立判据，已在 §27 移交登记（见汇总） |
| R9（续） | 脏项丢弃而其余照常 | 单条契约违规条目被逐项校验丢弃并计告警，其余条目照常渲染 | profile 域无专属用例；同口径既有判据在 frontend/src/__tests__/posts-list.test.tsx#一条脏数据只丢那一条，另一条照常渲染（列表不会因单条坏数据整块空掉）、frontend/src/__tests__/posts-contract.test.ts#摘要的三计数在契约里是 integer | 无独立判据 —— profile 域（`interests` 与公开主页列表）没有一条「混入脏项」的用例，现由 posts 域同口径判据与整块解码失败的 `public-profile-page.test.tsx#2xx 但体不符合 ProfilePublicView ⇒ 失败条` 侧面承担，已在 §27 移交登记 |
| R10 保存的反馈是界面自身变化且失败不丢用户输入 | 提交中不可重复提交 | 在途只发一条请求，按钮禁用且标签切进行时 | frontend/src/__tests__/me-edit-page.test.tsx#提交中不可重复提交：在途只发一条请求，按钮禁用且标签切进行时 | me-edit-page.test.tsx 27/27 |
| R10（续） | 成功无提示、失败保留输入 | 成功按响应体整体覆盖且无成功提示与撤销条；502 出区块提示 + 诊断参考号且输入不回滚 | frontend/src/__tests__/me-edit-page.test.tsx#成功：界面按响应体整体覆盖、无成功提示也无撤销条、同文件#失败保留输入：PUT 502 出区块级提示 + 诊断参考号，输入不回滚成服务端旧值 | me-edit-page.test.tsx 27/27 |
| R11 profile 域的失败形态在归一层有可分辨分支且认证域档位不外溢 | handle 冲突归为字段级校验 | 409 + `HANDLE_TAKEN` 落字段级档并定位为 `handle`，不落通用失败；后端文案不进产出 | frontend/src/__tests__/notice-normalize.test.ts#S1 409 HANDLE_TAKEN 归为字段级校验，并把字段定位为 handle（MUST NOT 落通用失败）、同文件#S1 400 的 {errors:{handle:文案}} 定位为 handle，且后端文案不进产出任何一段、同文件#S1 多字段 errors 体不臆造单一定位（只有恰一键才敢定位字段）、frontend/src/__tests__/profile-failure.test.ts#409 HANDLE_TAKEN 走提示分支并带着 handle 字段定位 | notice-normalize 相关 44/44；前端全量 779 tests 全绿 |
| R11（续） | 令牌失效按未登录呈现而不新增目录档 | 401 + `UNAUTHENTICATED` 走身份分支且零目录档位；认证域码写进目录即被目录守卫咬红 | frontend/src/__tests__/profile-failure.test.ts#401 且体是 UNAUTHENTICATED → 身份分支，不产出任何目录档位、同文件#身份分支没有外溢进共享归一层：同一输入在归一层仍是一条通用提示（posts 域行为不变）、frontend/src/__tests__/notice-normalize.test.ts#S5 排除集只登记 401 那一枚，且它确实不参与归一分派（不落任何目录档位）、同文件#S5 新域码集与认证域、ranking 域互不相交、frontend/src/__tests__/notices-catalog.test.ts#非认证域目录键集合与认证域 error 码集合交集为空 | notice-normalize 相关 44/44；前端全量 779 tests 全绿 |
| R11（续） | 配置事故型空体 403 留可查证据 | 用户侧只见通用失败，实现侧留一条标明安全链放行缺项的形状留痕 | frontend/src/__tests__/notice-normalize.test.ts#S3 配置事故型空体 403：用户侧只有通用失败，实现侧留一条可查证据、同文件#S3 反向自检：403 带体不得触发这条留痕（判据是"没有体"，不是状态码）、同文件#S3 空体 403 的形状键是非契约来源，且不得混进 contracts/ 比对 | notice-normalize 相关 44/44 |
| R11（续） | 框架默认错误体不得被解析 | 含 `timestamp`/`path` 而无 `detail` 的体归通用失败且不解析其中任何字段 | frontend/src/__tests__/notice-normalize.test.ts#S4 框架默认五键体归通用失败且不被解析（体里的 path/timestamp 不得出现在产出里） | notice-normalize 相关 44/44 |
| R12 新契约、守卫登记与安全放行三处同批生效 | 契约缺锁值即判红 | 锁清单覆盖每份契约并与 Java 侧快照锁互校，缺条目/漂移/冗余皆判红；index 未重生成亦判红 | backend/src/test/java/com/example/app/contract/OpenApiLockManifestTest.java#lockManifest_coversEveryContractFile_matchesMeasuredSha_andHasNoRedundantEntry、同文件#lockManifest_crossChecksExistingJavaSnapshotLocks、同文件#snapshotLockProblems_selfProof_divergenceAndMissingEntryBothTurnRed、同文件#manifestProblems_selfProof_missingDriftAndRedundantAllTurnRed、backend/src/test/java/com/example/app/contract/ProfileOpenApiContractTest.java#contractHash_matchesLockedSnapshot、backend/src/test/java/com/example/app/contract/OpenApiIndexTest.java#committedIndex_matchesInMemoryGenerationLineByLine | `make contract-check` exit 0；六份 sha `sha256sum -c` 全 OK；新锁 663d8fdb…b7a2171 三方一致（实测 sha / contract.lock 第 6 行 / `ProfileOpenApiContractTest.LOCKED_SHA256`） |
| R12（续） | 新包出参未登记即判红 | `com.example.app.userprofile` 出参必须在全仓出参白名单内，放宽豁免面同样判红 | backend/src/test/java/com/example/app/guard/ResponseSurfaceArchitectureTest.java#everyHandlerSaysOnlyWhitelistedPayload、同文件#theExemptionSurfaceIsExactlyTheRegisteredAdvice、同文件#anExemptionThatNoLongerBitesIsRed（该文件 67-71 行即本变更 §1.5 的 userprofile 登记段） | 后端全量 1211 tests / 0 failures / 0 errors |
| R12（续） | 匿名公开端点漏放行必须被发现 | 撤掉 `/api/users/**` 匿名放行行应表现为空体 403 转红，不得靠前端观感过关 | backend/src/test/java/com/example/app/userprofile/ProfileHttpTest.java#anonymousVisitorReadsAPublicProfileWithABody、backend/src/test/java/com/example/app/contract/ProfileOpenApiContractTest.java#securitySurface_isFourGuardedAndTwoExplicitlyAnonymous | ProfileHttpTest 20/20（正向 HTTP 判据在场）；mutation 面（撤行后必须有守卫转红）无独立判据，已在 §27 第 10 条移交登记 |
| R13 兴趣标签字典匿名可读、整表以裸数组输出且两级结构只靠出现序表达 | 匿名访客拿到的是裸数组而不是外壳 | 200 且顶层就是数组，每条目恰 `id`/`name`/`parent_name` 三键且 `name` 非空白，不接受合取口径 | backend/src/test/java/com/example/app/userprofile/ProfileHttpTest.java#interestTagsAreABareArrayOfThreeKeyElements、backend/src/test/java/com/example/app/contract/ProfileOpenApiContractTest.java#everyObjectSchemaClosesAdditionalProperties、frontend/src/__tests__/profile-api.test.ts#字典与他人主页是匿名公开读：不传凭据也照常发出请求 | ProfileHttpTest 20/20；contract 整包 38/38 |
| R13（续） | 二级条目紧跟属于自己的那个一级条目 | 首条是一级、二级 `parent_name` 恰等于紧邻前一条一级的 `name`，一级不少于 6 组、整表 24..36 行、一次请求得全集 | backend/src/test/java/com/example/app/userprofile/ProfileHttpTest.java#dictionaryOrderPutsAParentImmediatelyBeforeItsChildren、backend/src/test/java/com/example/app/userprofile/ProfileSchemaMigrationTest.java#dictionarySeedIsSeededLayeredAndInsideTheAgreedRange、同文件#topLevelTagNamesAreUniqueBecauseTheWireGroupsByName | ProfileHttpTest 20/20；ProfileSchemaMigrationTest 14/14 |
| R13（续） | 字典条目与本人资料里的兴趣条目逐字同形 | 两处条目键集逐字相同，消费侧共用同一份条目描述解码 | backend/src/test/java/com/example/app/userprofile/ProfileHttpTest.java#dictionaryElementsAreTheSameShapeAsProfileInterests、backend/src/test/java/com/example/app/contract/ProfileOpenApiContractTest.java#interestElementIsASingleSharedDefinitionAcrossAllThreeSites | ProfileHttpTest 20/20；contract 整包 38/38 |

### 表二 homepage-site-chrome（1 Requirement / 5 Scenario）

| Requirement | Scenario | 判据要点（一句话） | 测试文件与用例名 | 实测证据 |
| --- | --- | --- | --- | --- |
| R1 全站顶栏与 Hero 出血相接 | 顶栏与 CTA 门控一致 | `FEATURES.AI_CHAT` 同开同关：关时顶栏无 AI 入口而导航项与账号区照常在场，账号区不改门控语义 | frontend/src/__tests__/site-chrome.test.tsx#flag=false：导航摘掉 AI 项与 CTA，页脚摘掉 AI 链接并保留其余分组、frontend/src/__tests__/site-header-account.test.tsx#AI CTA 关掉时账号区照常在场，导航项不受影响（账号区 MUST NOT 改 CTA 门控语义） | site-header-account.test.tsx 12/12；前端全量 779 tests 全绿 |
| R1（续） | 主 CTA 文案整页唯一 | 构建产物首页 HTML 里 `>Ask TripCopilot<` 恰一次，顶栏 CTA 用独立文案 | frontend/src/__tests__/styling.test.mjs:166（在 #首页 HTML 含 AiSceneCards 区块直出 内断言 `html.match(/>Ask TripCopilot</g)).toHaveLength(1)`）、frontend/src/__tests__/site-chrome.test.tsx#CTA 是独立的「Ask AI」，不复读 Hero 的品牌定稿文案（整页只允许一次该定稿） | 继承既有判据 —— `styling.test.mjs` 走 `npm run build` 产物断言，本轮未重跑构建；单元侧由 site-chrome 该例在场（前端全量 779 tests 全绿） |
| R1（续） | 未登录时顶栏给登录入口而非隐藏 | 确认无凭据时账号区给指向登录页的入口、可点区域不小于 44px，绝不出整块缺席 | frontend/src/__tests__/site-header-account.test.tsx#确认无凭据：给指向登录页的入口，可点区域不小于 44px，导航项照常在场、同文件#空白令牌算未登录：给登录入口而不是指向个人中心的死入口、同文件#容器恒定在场：首帧不得整块缺席、frontend/tests/e2e/site-chrome-account.spec.ts#未登录：账号区给登录入口且可见、可点高度≥44px，整页零横向溢出 | site-header-account.test.tsx 12/12；e2e `tests/e2e/site-chrome-account.spec.ts` 5 passed / 0 failed / 0 skipped（生产产物 chromium） |
| R1（续） | 已登录时顶栏给个人中心入口 | 注入凭据后账号区给指向个人中心的入口，链接由 `ROUTES.ME` 在册常量派生而非裸 href 字面量（`navHref()` 措辞已勘误，不作口径） | frontend/src/__tests__/site-header-account.test.tsx#注入凭据：给指向个人中心的入口（同一容器、同一尺寸档）、同文件#href 出自 ROUTES：代码行里不出现裸 /me 与 /login 字面量、同文件#不借用 navHref()：它只服务 NAV_ITEMS/页脚条目，账号区没蹭那条判别式、frontend/tests/e2e/site-chrome-account.spec.ts#已登录：账号区给个人中心入口且可见，顶栏高度与未登录逐像素相等 | site-header-account.test.tsx 12/12；e2e 5 passed / 0 failed / 0 skipped |
| R1（续） | 首帧不闪账号入口且窄屏不溢出 | 服务端产物与 390px 视口下：首帧只有等高占位、不含任一侧入口，且横向溢出为 0 | frontend/src/__tests__/site-header-account.test.tsx#首帧不含任一侧入口：既无 /me 也无 /login，占位不是可点控件、同文件#等高且同宽：占位、登录态、已登录态共用一套尺寸类，容器定宽、同文件#账号区不得把顶栏行高撑高：行仍是 h-16，账号侧只给 min-h-11（44px）、frontend/tests/e2e/site-chrome-account.spec.ts#服务端文档里只有等高占位，不含任一侧入口、同文件#未登录：账号区给登录入口且可见、可点高度≥44px，整页零横向溢出 | site-header-account.test.tsx 12/12；390px 真实视口的 `scrollWidth - clientWidth == 0` 只在 e2e 承担（5 passed / 0 failed / 0 skipped，`E2E_TOPOLOGY=frontend-only E2E_WORKERS=1`） |

### 表三 posts（1 Requirement / 3 Scenario）

| Requirement | Scenario | 判据要点（一句话） | 测试文件与用例名 | 实测证据 |
| --- | --- | --- | --- | --- |
| R1 已发布文章列表可按作者定位符过滤 | 按作者过滤只出该作者的已发布文章 | 命中的 `items` 全属该作者且均为已发布，分页与排序字段口径与不带参数时逐字相同 | backend/src/test/java/com/example/app/post/PostListPageHttpTest.java#authorFilterReturnsOnlyThatAuthorsPublishedPosts、同文件#authorFilterPagesAndSortsExactlyLikeTheUnfilteredListDoes、frontend/src/__tests__/posts-author-filter.test.tsx#带 author 的首页请求：键序仍是 sort/pageSize/offset，author 追在尾部并百分号编码、同文件#游标模式同样带上 author：续拉换了页却换了查询面就会捞回全站最新 | PostListPageHttpTest 24/24；前端全量 779 tests 全绿 |
| R1（续） | 无匹配返回空集合而非 404 | 库内无此作者或形态根本不合法时一律 200 + 空 `items`，不出 404/400 | backend/src/test/java/com/example/app/post/PostListPageHttpTest.java#anAuthorWithNoMatchingPostsIsAnEmptyPageNotFourOhFour、同文件#aMalformedAuthorHandleIsAnEmptyPageByDesignAndNotFourHundred、同文件#emptyListIsTwentyWithFiveKeysAndEmptyItems、frontend/src/__tests__/posts-author-filter.test.tsx#反向锁：MUST NOT 拼出只有键名没有值的形态 | PostListPageHttpTest 24/24 |
| R1（续） | 作者过滤不改变既有参数校验顺序 | `author` 不进 `pageSize` → `sort` → 模式判定 的既有顺序、不新增归字段与错误码 | backend/src/test/java/com/example/app/post/PostListPageHttpTest.java#authorDoesNotJoinTheExistingFourHundredOrder、同文件#pageSizeOutOfBoundsOrNonIntegerIsFourHundred、同文件#cursorAndOffsetTogetherIsFourHundredOnCursor、同文件#sortMarkerIsCaseSensitiveAndClosedToThreeValues、frontend/src/__tests__/posts-author-filter.test.tsx#既有调用形态的 URL 逐字不变 | PostListPageHttpTest 24/24；`npx openspec validate add-user-profile --type change --strict` valid |

### 无独立判据与继承判据的汇总

本档条目共 4 条，全部为「断言在场、专属用例缺席」，不是实现缺席：

1. user-profile R9「可空字段缺失只减少呈现项且绝不补默认值」/ Scenario「脏项丢弃而其余照常」：profile 域没有任何「列表混入一条脏项」的用例，现由 posts 域 `frontend/src/__tests__/posts-list.test.tsx:191` 与 `frontend/src/__tests__/posts-contract.test.ts:163` 同口径判据侧面承担。
2. user-profile R9 / Scenario「计数缺键整位缺席」的后半句「schema MUST NOT 对该键使用 `.optional()` 或 `.default(0)`」：UI 侧两例在场，schema 侧无守卫断言；本轮现读实现用的是 `.nullish()`（frontend/src/content/profile.ts:104-105、169-170、187、229 的 `optionalCount`），该形态是否算违反本句需 lead 裁决，本单元未改代码、未加守卫。
3. user-profile R12 / Scenario「匿名公开端点漏放行必须被发现」：正向 HTTP 判据在场（`ProfileHttpTest#anonymousVisitorReadsAPublicProfileWithABody`），但 mutation 级证据（撤掉放行行后必须有一条守卫转红）缺席，同 §27 第 10 条。
4. homepage-site-chrome R1 / Scenario「主 CTA 文案整页唯一」：判据在既有 `frontend/src/__tests__/styling.test.mjs:166` 的 `>Ask TripCopilot<` 恰一次断言上（该文件需 `npm run build` 产物，本轮按纪律未重跑构建，引用 §27 结论），单元侧由 `site-chrome.test.tsx#CTA 是独立的「Ask AI」…` 承担。

另有两处「半句」缺专属判据，不足以判为整条无判据，但如实登记，避免下轮误当已覆盖：

- user-profile R7 / Scenario「门禁呈现而不隐藏入口」的「链接可点区域不小于 44px」半句：44px 只在顶栏侧有判据（`site-header-account.test.tsx#账号区不得把顶栏行高撑高…min-h-11（44px）` 与 e2e 的 ≥44px 用例），`/me` 与 `/u/{handle}` 的门禁链接没有对应断言。
- user-profile R6 / Scenario「同一作者在两处显示同一串」的「条目作者位」半句：本轮实测 posts 对外视图不含展示名键（`PostViewKeySetTest` 钉死的列表条目 12 键里没有 `display_name`，`display_name` 只出现在 `ProfileView`/`ProfilePublicView`），故两处之比目前只覆盖「本人资料 vs 公开主页」，作者位不承担该比对。

## 29. §6.2 核验与一条可空性裁决（收口当轮，lead 亲自对账）

核验结论：§28 三张表实测 46 条数据行（脚本数 `| ` 行得 52 = 3 表头 + 3 分隔 + 46 数据），与现算 `user-profile` 13R/38S + `homepage-site-chrome` 1R/5S + `posts` 1R/3S 逐字对上；46 行的「判据要点」与「测试文件与用例名」两列零空格（扫描结果 `blank-cells=0`），无充数行。章节 509、表一 513、表二 556、表三 566、汇总 574。

**计数 `.nullish()` 的裁决**（§28 汇总第 2 条提出，本轮定论）：判为**有在册注释自觉记录的低危口径偏离，本单元不改代码，移交下轮**。事实链四条。其一，契约把两枚计数钉成必出键——`contracts/user-profile.openapi.yaml:274-275`（`ProfileView` 的 required 含 `post_count, bookmark_count`）与 `:343-344`（`ProfilePublicView` 的 required 同含两枚），后端侧 `ProfileViews.java:64` 明写访客侧值恒 null 但键必出。其二，design D-10（`design.md:64`）自身的规则是「后端可完全不回该键 → `.nullish()`；后端明写 null → `.nullable()`」，且**只点名** `bio`/`avatar_key` 用 `.nullish()`（实测 `profile.ts:101-102`），未给计数开口；按 D-10 自己的判据，计数属「明写 null」一档，应落 `.nullable()`。其三，代码在 `profile.ts:104-105` 用 `.nullish()`，且 `:11-12` 有在册注释写明这是按 D-10 单点定义刻意选的，并写「MUST NOT `.default(0)`：缺计数与零条是两件事，补 0 会把一次契约漂移静默渲染成一个假事实」；实测全文件 `.default(0)` 零命中。其四，spec 那句（`specs/user-profile/spec.md:163`「schema MUST NOT 对该键使用 `.optional()` 或 `.default(0)`」）**字面未被违反**（调用名不是 `.optional()`），但 `.nullish()` ≡ `.optional().nullable()`，语义上确实多容忍了「整键缺席」一档，与契约 required 不一致。

行为侧不受损：`optionalCount`（`profile.ts:149-151`）把 `undefined`、`null`、非有限数、负数一律归一为 `null`，UI 见 null 整位缺席，Scenario 前半句（整位缺席、不显示 `0`）成立。缺的是防御层——后端若违约漏键，前端静默接受而不是判红。

不改代码的理由不是拖延而是范围：把它收成 `.nullable()` 是新实现变更，按 `AGENTS.md` 规则 3 须先落一条红的 schema 守卫测试，改后需前端全量 779 与 `make verify` 回归；且「D-10 与 spec R9 那句谁为权威」是规格解释裁决，应由下轮或与人当面定，不宜在收口当轮临时拍。本节即该裁决的在册记录，与 §28 汇总第 2 条、`profile.ts:11-12` 注释同源，不会丢。

§6.5 移交登记在既有 10 项之上追加 5 项（续编号 11-15）：计数 `.nullish()` 的上述裁决（含 D-10 未点名计数这一缺口）；R9「脏项丢弃而其余照常」profile 域无「混入脏项」专属用例，现由 posts 域 `posts-list.test.tsx:191` 与 `posts-contract.test.ts:163` 的同口径判据侧面承担；R12「匿名公开端点漏放行必须被发现」缺 mutation 级证据（与 §6.5 第 10 项同源，正向判据 `ProfileHttpTest#anonymousVisitorReadsAPublicProfileWithABody` 在场）；`homepage-site-chrome`「主 CTA 文案整页唯一」判据继承 `styling.test.mjs:166` 的 `>Ask TripCopilot<` 恰一次断言，该文件需 build 产物、本轮按纪律未重跑；两处「半句」缺专属判据（`/me` 与 `/u/{handle}` 门禁链接的 44px 可点面积、作者位展示名比对）。

`tasks.md` 勾选实况：最终 `- [x]` 34 条、`- [ ]` 1 条。`:57`（6.2）已随本节定稿补勾。唯一未勾是 `:59`（6.4），且为**主动不勾**：判据字面要求 `make healthcheck` 为 0 WARN 0 FAIL，实测 exit 0 但 **1 WARN / 0 FAIL**，该 WARN 已取证为既有（`add-spots-list-page` 目录只有 proposal.md 与 tasks.md、无 `specs/`、git status 干净，本变更侧为 OK，`openspec validate --strict` 亦 valid）——但「既有」不等于「满足」，按 `harness/guardrails.md` **`:8`**（不得绕过验证或放宽规则让检查过线）不得为让守卫变绿而放宽判据，故当时留作未闭项而非记为完成。

**两处勘误（2026-12-20，lead 亲读 `harness/guardrails.md` 现文本复核）**：(1) **条目挂错**——本节当时引用的 `:9` 现文本是「未经 change 修改产品代码」，与「放宽判据」无关；正解是 `:8`「绕过验证 / 放宽规则使检查通过」。当时写作 `:9` 属凭记忆挂号，未回读文件。(2) **本段的处置已被后续裁决取代**——该判据冲突（判据字面要求 0 WARN，而 `scripts/healthcheck.sh:4` 把 WARN 定义为不阻塞，且该 WARN 归属他人变更）已于 2026-12-20 上交 pm 仲裁，结论见 `openspec/changes/add-user-profile/decision-6-4-criterion-ruling.md`：裁决一认定「按字面不可满足」成立，裁决二把 `:59` 判据改写为「0 FAIL + 每条 WARN 逐条取证为非本变更引入并登记」，`:59` 已按该裁决 §2「lead 采纳改写」分支于收口轮当轮实跑后改写并勾选（实跑凭据见 §33）。本段保留原文不删，是为了留下「当时按字面不勾」这个决策现场；但它**不再是当前口径**，当前口径以 §33 与改写后的 `tasks.md:59` 为准。(3) **同类挂错的全量清扫（2026-12-20 补）**——按同一次复核把全库 `guardrails…:9` 引用逐条读语义后定性：`guardrails.md` 的「绝对禁止」八条各占一行，**行号 ≠ 条目号**（`:7`＝条目1 删测试/改断言、`:8`＝条目2 绕过验证与放宽规则、`:9`＝条目3 未走 change 改产品代码），故凡以 `:9` 指「禁止放宽判据」者一律挂错。本台账另有 6 处（`:18`、`:63`、`:240`、`:300`、`:696`、`:891`）已就地勘误为 `:8`；同批改动还包括通知链台账 2 处（其 `:1057` 是「给 Requirement 减判据让 strict 过线」，按语义写 `:7` 配 `:8`）、该链归档件 `openspec/changes/archive/2026-12-20-add-user-notifications/design.md:104` 1 处、本变更归档件 `verification-red-audit-2026-12-19.md:5` 1 处、`.codebuddy/rules/backend-conventions.md:91` 1 处。**未改的只剩 `add-typed-controller-responses` 一链的 6 处**（归档件 `design.md:43`、`proposal.md:49`、`tasks.md:3`、`tasks.md:240` 加台账 `:38`、`:75`）：语义同为挂错，但那是他链的已归档记录，跨链改他人历史记录不当，已登记为 `tasks/backlog.md` 待办（由该链自身单元或人类授权后处理）。归档区只禁「删除与重命名」（`:14`），上述就地改写附指针不属二者，合规。

最后钉住 #6 交 lead 兜底的三项：(a) `make contract-check` 与 `make contract-doc` 本轮均已真跑且 exit 0（§27），契约整包 `contract` 包 `make contract-doc` 后 38/38，早先「跑不起来停在 test-compile」的过渡态（`:113` 在册）已随 §3 落地解除；(b) 六条端点（`GET /api/me/profile`、`PUT /api/me/profile`、`PUT /api/me/handle`、`PUT /api/me/interests`、`GET /api/users/{handle}`、`GET /api/interest-tags`）的契约先行过渡红**已归零**，即分叉集合从「恰等于这六条」收敛为空集，判据是 `make contract-check` exit 0 而不是任何人工豁免；(c)「消费侧不得用契约正文原文当定位锚点，改用 schema 名 + 结构查询」这条口径在 `:111` 在册，且本轮已按它把 tasks `:52`（§5.6）的行号锚点改成符号锚点。另澄清一处口径漂移：#6 任务描述里沿用的「14 Requirement / 43 Scenario」是规格扩充前的旧数，收口当轮现算三份 delta 为 **15R/46S**，§28 以现算数为准建表。

## 30. 收口后处置定案（用户授权「按 lead 建议来」，五条全部落定，零新增实施）

1. **healthcheck 那条 WARN 不由本单元代做**，§6.5 移交续为第 16 项：清理归属是 `add-spots-list-page` 下次推进时在其目录下补 `specs/` 的 delta spec；判据本身不动（`tasks.md:59` 当时仍要求 0 WARN 0 FAIL），该条因此长期保持未勾，直到 healthcheck 真出 0 WARN 才补勾。本单元既不放宽判据，也不越界替别人的 change 补规格。

**→ 裁决指针（2026-12-20，pm-64）**：本项两句命运不同，须分开看。**前半句「判据本身不动」已被带理由推翻**——其前提是「本单元既不越界补规格、也不动文字」，而 lead 把该判据冲突上交给了仲裁，前提不再成立；`tasks.md:59` 已按 `openspec/changes/add-user-profile/decision-6-4-criterion-ruling.md` 裁决二改写为「0 FAIL + 每条 WARN 逐条取证非本变更引入并登记」并当轮实跑勾选（凭据见 §33），探针脚本 `scripts/healthcheck.sh` 一字未动。**后半句不但保留、且升格**：「本单元不越界替别人的 change 补规格」由本工位纪律升格为**全工位通则**——**任何工位（含 lead 自身）MUST NOT 顺手为 `openspec/changes/add-spots-list-page/` 补 delta spec**（裁决四第 1 条）。该项的处置二选一（推进：立独立单元按 ADDED delta 补规格；撤销：删该目录，属破坏性操作须人类或 lead 明确授权）已连同这条 WARN 一并登记进 `tasks/backlog.md`「已知基线红与已知 WARN」节，成为全局唯一登记处，后续任何变更收口直接引用、不再重复取证；与人确认提议人并限期拍板一事仍待办。
2. **两枚计数的 `.nullish()` 本单元不改**。若下轮授权收成 `.nullable()`，起手动作按 `AGENTS.md` 规则 3 固定为三步且顺序不可换：先新增一条**红的** schema 守卫（断言 `profileViewSchema` 与 `profilePublicViewSchema` 对 `post_count`/`bookmark_count` 键必出，即缺键必须 parse 失败），确认它真的红，再改 schema，最后跑前端全量 779 与 `make verify`。不得先改代码再补测试。改前还需在 D-10 补一句点名计数，否则代码与 design 会再次分叉。
3. **MySQL 侧口径（2026-12-20 按 §31 归一，本节原文就地勘误）**：分两层，上限不同，不得合并成一句。
   - **V11 的 schema 面：不是「只有 H2 证据」。** 原文那句「V11 只有 H2 证据」是失实陈述，正确事实是——V11 曾在真 MySQL **8.4.13-0ubuntu0.26.04.1** 上做过**一次性手工实测**（临时库 `wanderchina_v11_verify`，零方言改动跑通四表 + 种子 32 行，现场见 §14），并有**独立旁证复证**（`mysqlbinlog --base64-output=decode-rows -vv` 解码 `/tmp/wanderchina-datadir/binlog.000006`，解码全文在仓库外 `/root/workspaces/test1/qa-audit-mysql-binlog000006.log`：`CREATE DATABASE wanderchina_v11_verify`、4 张 V11 表、`interest_tag` INSERT ×32、`user_profile` ×5、`nickname_change_log` ×2、`user_interest` ×1、末尾 `DROP DATABASE`，时间窗 `#261219 8:09:22 … 8:36:57`，与 `/tmp/mysql3307.log` 同窗报出的服务端版本吻合）。**但该口径的上限就是「一次性手工实测 + binlog 复证」**：那个实例已关停且 MUST NOT 重启，工作树里没有任何自动化 MySQL 断言（`ProfileSchemaMigrationTest#theProbeRunsOnH2InMysqlModeAndSaysSo` 是正向断 `product == "H2"` 的探针，对 MySQL 侧零覆盖），因此 **MUST NOT 写成「双向已验」或「MySQL 侧有回归保护」**；复验须重新取得起库授权。
   - **`E2E_TOPOLOGY=full` 的运行态面：确实未取证据。** `make dev-up` 在无活库环境必失败（`com.h2database` 为 `scope=test`、`dev-up.sh` 无 frontend-only 开关），这一半按 design D-12 的退让分支明记「待活库复验」，MUST NOT 声称双向已验。
   - **两处失实归因已删**：原文把上述口径的出处记为 ADR-0014，实测 `grep -c "仅 H2"` 与 `grep -c "MySQL 侧"` 对 `context/decisions/0014-*.md` **均为 0**，该 ADR 从未登记这句话；措辞的真实出处是 design D-12 的退让分支（"跑不了就照既有做法登记…"），而 §1.1 走的是主分支（真跑了一次）。逐条物证与影响面见 §31。
4. **提交动作不由本单元发起**：`backend/` 与 `frontend/` 两个 submodule 的工作区混有他人未提交 WIP，在不触碰他人改动的前提下无法干净切出本单元的全部改动；提交时机与切分方式留给用户决定。本单元交付物全部留在工作区，红线文件零触碰（`AuthDtos.java`、`contracts/auth.openapi.yaml`、`PostWireGoldenTest`、`PostViewKeySetTest` 已实测 git status 空或 mtime 早于本变更）。
5. **本 change 现在不做 `openspec archive`**：归档会触发 canonical 回灌（含 `openspec/specs/homepage-site-chrome/spec.md:17` 那条 CTA 旧串，§6.5 第 9 项本设计为归档时自动修），而 `:59` 尚未闭合，此刻归档会把未闭项一并冻结。等第 16 项清理落地或你明确接受该 WARN 为长期既有，再归档。

## 31. RED 证据审计后的口径归一（D-5 MySQL 侧三处冲突 + D-4 §1.8 覆盖面自相矛盾）—— 零实现改动

处置来源：`openspec/changes/add-user-profile/verification-red-audit-2026-12-19.md` 的缺陷单 **D-5**（中-高，可核验性）与 **D-4**（中）。本节与 §32 只改**陈述**与**登记**：零生产源码改动、零测试逻辑与断言改动、零判据阈值改动、零豁免面闭合计断言改动、零破坏性 git 操作。四条不变量复跑结果见 §32.4。

### 31.1 MySQL 侧的唯一准确口径（把 §14 / §27 / §30 / 代码类注收敛成一条）

**能声称的上限**：V11 的 schema 面曾在真 MySQL **8.4.13-0ubuntu0.26.04.1** 上做过**一次性手工实测**（现场叙述见 §14），并已由**独立旁证复证**（只读 `mysqlbinlog` 解码，本轮未起库、未重启 3307）。

**不能声称**：「双向已验」「MySQL 侧有回归保护」「MySQL 侧已纳入 CI」。理由：工作树里**没有任何自动化 MySQL 断言**——`ProfileSchemaMigrationTest#theProbeRunsOnH2InMysqlModeAndSaysSo` 是正向断 `product == "H2"` 的引擎探针，对 MySQL 侧的覆盖是**零**。把这条探针读成 MySQL 证据，是把「声明跑在哪台引擎上」误当成「两种引擎都跑过」。复验须重新取得起库授权（3307 在册关停且 MUST NOT 重启，本轮遵守，只做只读取证）。

**本工位独立复跑的物证**（不依赖起库；全文 `/root/workspaces/test1/be-fix-verify-20261220.log`）：

```
mysqlbinlog --base64-output=decode-rows -vv /tmp/wanderchina-datadir/binlog.000006
  CREATE DATABASE wanderchina_v11_verify                       ×1
  CREATE TABLE  interest_tag / nickname_change_log / user_interest / user_profile   各 ×1
  INSERT 行数（按表实测）：interest_tag 32、user_profile 5、nickname_change_log 2、user_interest 1（合计 40）
  DROP DATABASE IF EXISTS wanderchina_v11_verify               末次出现在解码文件 :606
  时间窗：#261219  8:09:22 … 8:36:57
/tmp/mysql3307.log 同窗报出：mysqld 8.4.13-0ubuntu0.26.04.1
```

解码全文在仓库外 `/root/workspaces/test1/qa-audit-mysql-binlog000006.log`（只读引用，未移动、未删除）。

**归一后的落点（四处，一处刻意不动）**：

| 位置 | 原陈述 | 处置 | 依据 |
| --- | --- | --- | --- |
| §14 `:134` / `:136` | 「MySQL 侧已验，不是仅 H2」 | **一字未动**（历史现场，方向与物证一致）；只在术语上被本节收窄——「已验」的形态是"一次性手工实测 + 旁证复证"，不是回归保护 | 物证 |
| §27 `:470` | 「本机无活 MySQL…与 ADR-0014 登记的『仅 H2 实测、MySQL 侧待活库复验』同源」 | 就地勘误：删除失实归因；把「无活实例」限定为**当下运行环境**，不得外推成「V11 从未在 MySQL 实跑」 | `grep -c` 双零命中 + 物证 |
| §30-3 `:608` | 「MySQL 侧维持『仅 H2 实测』…V11 只有 H2 证据」 | 就地勘误为**两层口径**：schema 面 = 一次实测 + binlog 复证；`E2E_TOPOLOGY=full` 运行态面 = 确实未取证据 | 物证 + design D-12 |
| 代码 `ProfileSchemaMigrationTest.java` 类注与探针 println | 「MySQL 侧：本轮仅 H2 实测。本仓无可用的活 MySQL 实例」 | 已改为 31.1 的口径并指向 §14 / §31 / 日志路径（即 **D-6**）；`isEqualTo("H2")` 与 `INFORMATION_SCHEMA.SETTINGS` 的 `MODE='MySQL'` 逐字比对**两条判据一字未动** | 物证 |
| `tasks.md:16` §1.1 行 | 判据原文（含退让分支文案） | **判据一字未动**，只按本节口径追加实施结果括注（与 §1.6/§1.7 行既有的括注风格同构） | 不改判据纪律 |

**为什么会长成三处互相矛盾（可复用教训）**：design D-12 的原句是一个**二分支**判据——「本迁移必须真跑一次 MySQL 侧，**跑不了**就照既有做法登记『仅 H2 实测，MySQL 侧待活库复验』，MUST NOT 声称双向已验」。§1.1 走的是**主分支**（真跑了），但**退让分支的文案被抄进了类注与后面两个收口节**，于是同一台账里「已验」和「仅 H2」并存，还被误挂到 ADR-0014 名下。**规矩**：二分支判据走主分支后，退让分支的措辞 MUST 删除，不得留着当"保守口径"——保守到与物证相反就不叫保守，叫失实。

**归因核验（本轮实跑）**：`grep -c "仅 H2" context/decisions/0014-*.md` → **0**；`grep -c "MySQL 侧"` → **0**；`grep -ci mysql` → 2（一处是 ADR-0007 引用行，一处是 H2 按 UTF-16 code unit 计长 vs MySQL `utf8mb4` 按字符计长的列宽依据，均在讲**列宽**，没有任何一句登记「仅 H2 实测」）。结论：该 ADR 内文从未做过这条口径登记，「与 ADR-0014 同源」无从成立；真实出处是 design D-12 的退让分支。

### 31.2 D-4：`profile-red-evidence-1.8.log` 的覆盖面声明与自身内容不符

**实测覆盖面**（`grep -o -E "(ProfileServiceTest|CurrentUserReaderTest|ProfileHttpTest|ResponseSurfaceArchitectureTest|ProfileSchemaMigrationTest)" profile-red-evidence-1.8.log | sort | uniq -c`）：`ProfileServiceTest` **557**、`CurrentUserReaderTest` **109**、**`ProfileHttpTest` 34**、`ResponseSurfaceArchitectureTest` **17**、`ProfileSchemaMigrationTest` **0**。

**两处陈述缺陷**：
1. 表头 `:19` 写「涉及的**三个**测试源（本变更新增）」并列 3 个文件，漏掉正文出现 34 处的 `ProfileHttpTest` → 实际是**四个**。
2. 归因段 `:11-13`（跨行，故单行 grep 不中）写「**§1.1–§1.7** 的新增类型（`com.example.app.userprofile.*` 与 `com.example.app.identity.*`）尚不存在，导致 backend 模块 test 源整体编译失败」—— 对 **§1.1 不成立**：`ProfileSchemaMigrationTest` 的 import 面**零** `com.example.*`（实测 `grep -n "^import" … | grep -c com.example` → **0**），它根本不因"新增类型不存在"而失败，且在这份 log 里出现 **0** 次。

**归一后的准确覆盖面**：该 log 只覆盖**四个 testCompile 面测试源**——§1.2 的 `ProfileHttpTest`、§1.4 的 `ProfileServiceTest` 与 `CurrentUserReaderTest`、§1.5 的 `ResponseSurfaceArchitectureTest`。**§1.1 / §1.3 / §1.6 / §1.7 不在其内**：§1.1 的原因见 §32.1（结构性）；§1.3 的用例虽物理写在 `ProfileHttpTest` 里，但它的判据是「空体 403」，要 testCompile 通过后才会以断言失败的形式显形，编译失败面里没有它的位置；§1.6/§1.7 属 vitest 面，从未进这份后端日志。

**为什么不直接改那份 log**：`/root/workspaces/test1/profile-red-evidence-1.8.log` 是取证件，§22 已注明「三份日志都在仓库外，本文件是唯一进版本库的那一份」——**改写证据文件等于污染证据链**。勘误因此落在本台账本节 + `tasks.md:23` §1.8 行的括注，log 原文一字未动（本节逐字引用其表头与归因段供对账）。

**这条勘误其实早有在册版本，本次是把 §22 的口径推到整理稿**：§22 `:275` 的原文逐字是——「红面的真实描述是：**每次 100 条（截断）、全部落在 `identity/CurrentUserReaderTest`、`userprofile/ProfileServiceTest`、`userprofile/ProfileHttpTest`、`guard/ResponseSurfaceArchitectureTest:68-74` 四个测试源，根因 `com.example.app.userprofile` 整包与 `identity/CurrentUserReader` 不存在**」。即**台账早就写对了四个**，落后的只有 general-purpose-3 整理稿的表头。审计报告 Action Item 3 那句「§22 正文已经写的是『四个测试源』，只有整理稿表头落后」**成立**。（本工位一度把它登记成"转述失真"，那是**我自己的核验方法错误**——第一次 grep 时把输出 `cut -c1-170` 截断了，"四个测试源"这个词就在该行 400 字符之后。截断命令会让人把「看不见」当成「不存在」，此处如实留痕：引用他人原文做勘误前 MUST 看整行，不许带 `cut`/`head` 就下结论。）

## 32. §1 红证据的真实留档缺口（D-3 结构性无红 + D-1/D-2 前端零留档）—— 只登记，不复演

处置来源：同一审计的 **D-3**（低/结构性）、**D-1**（中）、**D-2**（低-中）。三条的共同点是：缺口不能在**本节当轮**安全补齐，故本节的产出是登记而非证据。

**→ 命运更新（2026-12-20）**：本节三条的后续各不相同，读本节时 MUST 连带看。**D-1 与 D-2 已于当日补成**（`fe` 工位，方案 (a)，逐字红态日志与诚实边界见 §33.6），故本节 §32.2/§32.3 里「从未产出红态输出」「无原始红态日志」「无法排除它一开始就是绿的」这些结论**描述的是本节当轮的状态，已非当前口径**。**D-3 已于 2026-12-20 闭合**（lead 裁决走第三条路、`be` 反事实复演取到观察到的红，裁决与范围见 **§34**）：本节 §32.1「物理上拿不到红」的前提**已被证伪**——它是 §1 批次形态的**时序**产物，不是这条判据的永久属性；实现落地、test 源集全编译通过后该障碍即消失，于是无需在「放宽规则 3」与「重跑已归档历史」之间二选一。**但记账上限只解除 `oneUserHasExactlyOneProfileRow` 这一条**，§1.1 其余运行时判据未逐条复演、仍按 §32.1 的间接证据计，证明域仍限 H2 `MODE=MySQL`。**本节 §32.1 的原文按 append-only 保留未改，读本节 MUST 连带 §34.4/§34.5，否则读到的是已失效的结论。****另见 §33.7**：本节用来论证这两条缺口的 grep 判据（`grep -l "6 failed"`、`grep -l "Failed to resolve import"`）现已自我失效，照抄会得出相反结论。

### 32.1 D-3：§1.1 那类「运行时才红」的判据在 §1 阶段结构性无法产出可归档红（此前台账未登记）

**结构性根因**：§1 这批后端测试是**同批整体落地**的。Maven 编译整个 test 源集且 `-Dtest` 过滤器**不缩小编译面**（该事实的在册表述就在 `profile-red-evidence-1.8.log` 归因段），因此只要 `ProfileServiceTest` / `ProfileHttpTest` / `CurrentUserReaderTest` 任一引用了当时尚不存在的类型，**整个 module 的 test 源编译不过 → surefire 一条用例都不产出**。`ProfileSchemaMigrationTest` 自身零 `com.example.*` import、逻辑上不受影响，但它**没有运行的机会**。于是 §1.1 这种「库建不出来 / 重复键不抛 / 种子数越界」才会红的判据，在 §1 阶段**物理上拿不到红态输出**。这不是留档偷懒，是**判据形态与批次形态的冲突**。

**唯一的替代证据（后果型）**：§22 末段在册——`V11__user_profile.sql` 因 `ProfileSchemaMigrationTest#oneUserHasExactlyOneProfileRow` 要求 `DuplicateKeyException`，才补上表级 `PRIMARY KEY (user_id)`（原稿只有 `uk_user_profile_handle`，整张表没有主键），理由写在 `V11__user_profile.sql:87-89`（「一个用户一行由库层承担：主键就是这条不变式的唯一防线……不用内联 PRIMARY KEY：两库对内联位置的容忍度不同，表级子句是这里唯一两边都认的形式」），子句本体在 `:90`。即：**该判据确实起过作用，但它留下的形态是"驱动了迁移回改"这个后果，不是"某次跑出红"这个现场。** 记账上限据此钉死：§1.1 的可失败性是**间接**证据，MUST NOT 与 §1.2/§1.4/§1.5 的逐字红态输出同级计入「红已留档」。

**规则边界归属（本工位不裁定）**：这是 `AGENTS.md` 规则 3（未记录红不得进 §2）的一个**边界情形**——判据没错、实现没错，是批次组织方式使该判据不可满足。**裁定规则边界超出 be 权限**，标为**待 pm 裁决**。议题建议原文：「§1 同批整体落地时，运行时型（非编译型）判据的红证据要求如何替代满足——后果型证据是否足格；或 MUST 拆批，先落 schema 测试再落引用新类型的测试」。对照物：§16 已登记 §4.1/§4.2 的规则 3 偏离，但**未登记本条结构性后果**，本节补的就是这一格。

### 32.2 D-1（责任角色 **fe**）：§1.7 从未产出任何可归档红态输出

> **本节结论已于 2026-12-20 被 §33.6 补证取代**（原判据可失败性已实测确立，「无法排除恒绿」已排除）；下文保留当时状态。补证用的是「反向断言」形态，不等同于 §1 阶段那次红。

**实测缺口**：全仓 `/root/workspaces/test1/` 的 `*.log`（排除本工位日志自身的命令回显后）`grep -l "Failed to resolve import"` → **(none)**；`grep -c "backend_unavailable"` → **全部为 0**。`frontend/src/__tests__/profile-load-notice.test.tsx` 文件头自陈「RED 的当前形态：运行时 `Failed to resolve import …`」，但**没有任何一次实跑把它落盘**。

**后果的准确表述**：§1.7 目前只有绿态证据（`npm test -- profile` → `Test Files 7 passed (7) / Tests 67 passed (67)`，`qa-audit-fe-profile.log`），**"用例在册且绿" ≠ "判据可失败"**。`tasks.md:22` 亲自把这条标为「本单元最容易漏的假达标点」，而它的可失败性至今**未被证伪**——无法排除它一开始就是绿的。

**建议补证方式（交 `fe` 执行，本工位不复演）**：MUST 用可逆且**非全局**的手段。**MUST NOT 采用 `git stash` / `git checkout` / `git reset` / 删除或临时移走源文件**——当前工作树含 1211 全绿的**未提交**成果，`backend/` 与 `frontend/` 是脏 submodule，且并发实施线程持有 `frontend/src/content/*` 与顶栏账号区，任何全局回滚会连带毁掉他人成果。（此处是对审计 Action Item 1 所建议 `git stash` 方案的**明确修正**，该建议在另一个干净工作区可采，在本工作区不可采。）可行的两条：
- **(a) 一次性测试文件法（优先，零生产文件触碰）**：新增一份**临时**vitest 文件，把 502 响应 mock 直接喂给渲染树、断言写成期望的门禁档（即与真实判据反向），跑出红即证该分支真会失败；随后删除该临时文件。红态逐字输出落 `/root/workspaces/test1/profile-red-1.7-replay.log`。
- **(b) 局部变异法**：就地只改 `components/profile/profile-failure.ts` 的 502 分岔一处（改前先 `md5sum` 存基线并显式记录还原动作，不要指望 `md5sum -c` 顺手替你还原——教训见 §27），跑 `npm test -- profile` 取红，按基线校验还原。
- 两条都 MUST 留**逐字输出**并按 `harness/guardrails.md:8` 归档；只贴计数不贴原文不算补证。

### 32.3 D-2（责任角色 **fe**）：§1.6 无原始红态日志

`6 failed|36 passed` → `5|37` → `2|40` → `0|42` 这条轨迹只在 §13/§15 与 `tasks.md:21` 以**叙述**形态在册。实测 `grep -l "6 failed" *.log` → **(none)**；`grep -l notice-normalize *.log` 只命中 `fe-full-20261220.log` 与 `make-verify-6.log`，两份都是 `✓ src/__tests__/notice-normalize.test.ts (44 tests)` 的**绿态**。

**权重低于 D-1 的理由**：§13 把六条红的逐条红因写清了，§15 又记录了两次修口各自只让一条转绿（`6→5→2→0` 的步进本身就是"每条红各归一个成员"的反证），可失败性有**叙述级**支撑；缺的只是原始 stdout。**建议补证**：按 32.2 (a) 同法，对 `PROFILE_CONTRACT_CODES` 差集那条判据做一次「临时多写一枚码」的局部变异（不碰 `contracts/` 与归一层），取红并落 `notice-red-1.6-replay.log`。**或按审计结论仅登记不补**（成本高、价值中等，可接受）——决定权在 lead 与 `fe`，不在本工位。

### 32.4 四条不变量复跑（本轮实测，处置前后同值）

| 命令 | 期望 | 本轮实测 | exit |
| --- | --- | --- | --- |
| `make contract-check` | `Tests run: 52, Failures: 0, Errors: 0` | `Tests run: 52, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS`（`be-fix-contract-check-final-20261220.log`，在全部 `.md` 与 `.java` 编辑之后复跑；处置前的同值一次在 `be-fix-contract-check-20261220.log`） | 0 |
| `mvn -B -f backend/pom.xml test` | `Tests run: 1211, Failures: 0, Errors: 0, Skipped: 3` | `Tests run: 1211, Failures: 0, Errors: 0, Skipped: 3` / `BUILD SUCCESS`（`be-fix-mvn-full-20261220.log`） | 0 |
| `npx --no-install openspec validate add-user-profile --strict` | valid | `Change 'add-user-profile' is valid` | 0 |
| `tasks.md` 勾选面 | 34 `[x]` / 1 `[ ]`（仅 `:59` §6.4） | 一字未改，仍 34/1；§1.1 与 §1.8 只追加括注，无任何勾选项状态变化 | — |

**本表第 4 行已过期（2026-12-20 §33 勘误）**：`tasks.md` 勾选面现为 **35 `[x]` / 0 `[ ]`**，唯一变化就是 `:59`（§6.4）按 pm-64 裁决二改写并于收口轮当轮实跑后勾选。本表其余三行（contract-check 52、mvn 1211、单变更 valid）在本轮复跑后仍逐字同值，其中 valid 一条在 `:59` 与 `:7` 两处改写之后复跑仍 valid。保留原值不删，是为了留下 §31/§32 处置当轮的实测现场；当前口径以 §33.3 前置核对表为准。

**本轮权限与红线自证**：未起 MySQL、未重启 3307；未改 `openspec/specs/`；未动 `contracts/` 的锁值与 schema；未执行任何 `stash`/`reset`/`checkout --`/`clean`/`commit`（只用 `git diff`/`status` 只读取证）；`ProfileSchemaMigrationTest` 的改动全部落在 javadoc 注释与一条 `System.out.println` 文案，**断言、夹具、用例数零变化**（全量 1211 同值即其反证）。

## 33. §6.4 判据裁决落地、归档前置核对与归档执行（2026-12-20，lead 执笔）

处置来源：`openspec/changes/add-user-profile/decision-6-4-criterion-ruling.md`（pm-64，四条裁决全部经 lead 批准）。本节零生产源码改动、零测试与断言改动、零探针改动、零破坏性 git 操作。

### 33.1 §6.4 收口凭据（按裁决后判据：0 FAIL + WARN 逐条取证）

`make healthcheck` 实跑 **exit 0**，输出 `healthcheck: 1 WARN, 0 FAIL`；本变更行 `OK 变更 add-user-profile 四件套齐备`。唯一 WARN `变更 add-spots-list-page — 无 delta spec`，归属取证：`openspec/changes/add-spots-list-page/` 仅含 `proposal.md`（2380 B）与 `tasks.md`（3357 B）、无 `specs/`，两文件自 commit `a2870a7` 起被 git 跟踪、`git status --short` 对该目录为空，本变更对其零触碰。第二半 `npx --no-install openspec validate add-user-profile --strict` → `Change 'add-user-profile' is valid`（含 `specs/posts/spec.md` delta）。出处：本文件 §17（`:181-:187`）、§29 末（`:600`）、§30.1（`:606`）；判据裁决 `openspec/changes/add-user-profile/decision-6-4-criterion-ruling.md`（pm-64）。遗留项处置：§6.5 移交项第 16 项，归属变更 `add-spots-list-page`。

**凭据文本里的每个数字本轮全部复测成立**（pm 自陈其字节数「按 lead 实跑口径」，故 lead 逐项复算）：`ls -la` → `proposal.md` **2380** / `tasks.md` **3357**、目录内无 `specs/`；`git ls-files` 两文件均在册；`git status --short` 对该目录输出为空；`git log --oneline -1` → `a2870a7 docs(openspec): 其余三个在途变更目录、两份 tasks 进度与台账检查点入库`。逐字日志：`/root/workspaces/test1/lead-healthcheck-recheck.log`、`/root/workspaces/test1/lead-validate-recheck.log`。**裁决 §6 三条再入条件逐条核对均未命中**：(a) WARN 集合与 `tasks/backlog.md`「已知基线红与已知 WARN」节逐字相等、无可归因本变更的新 WARN/FAIL；(b) 没有任何文本把「WARN 阻塞」写成仓库级正式契约（探针与 guardrails 一字未动）；(c) `add-spots-list-page` 尚未处置，故新判据仍按「0 FAIL + 一条取证过的 WARN」形态生效。

### 33.2 本轮落地的五处文档编辑（零代码、零探针）

一是 `tasks.md:59`（§6.4）按裁决二「lead 采纳改写」分支改写为「0 FAIL + 每条 WARN 逐条取证非本变更引入并登记」并**当轮实跑后勾选**（此前长期未勾）。二是 `tasks.md:7`（§0.1）按裁决 §5.3 校正「该目录未跟踪」为「两文件已入库于 `a2870a7`、与本三链因果无关、其失败属既有基线三条之一」。三是本文件 §29 末（`:600`）的 guardrails 条目勘误（`:9` → **`:8`**，并标明该段「留作未闭项」的处置已被裁决取代、原文保留作决策现场）。四是本文件 §30.1 第 1 项（`:606`，即 §6.5 移交项第 16 项）补裁决指针，写明「判据本身不动」半句被带理由推翻、「不越界补规格」半句升格为全工位通则。五是 `tasks/backlog.md` 新增「已知基线红与已知 WARN（全局登记，唯一登记处）」节（按裁决 §4.3 建议），使后续任何变更收口直接引用而不必重复取证。

**guardrails 行号复核（lead 亲读 `harness/guardrails.md` 现文本，逐条按行号成立）**：`:7`＝绝对禁止第 1 条「删测试/改断言使其通过（规格本身错了要走 change）」；`:8`＝第 2 条「绕过验证：skip/xfail/注释断言/放宽 lint 来过线」；`:9`＝第 3 条「未走 change 改产品代码」；`:10`＝第 4 条「直接编辑 `openspec/specs/`：当前真相只能由归档动作前进」；`:14`＝第 8 条「`changes/archive/` 与 `context/decisions/` 是 append-only」；`:22`＝停止条件表「实现与 proposal/spec 冲突 → 改 change，不是私改行为」；`:29`＝升级规则「两个规格互相矛盾 → 找仲裁，同时写 ADR 记录裁决」。裁决文档全篇按行号引用，全部对得上；本文件旧引 `:9` 是唯一挂错处，已勘误。

### 33.3 归档前置核对表

| 前置 | 依据 | 本轮实测 |
| --- | --- | --- |
| §6.4 闭合 | 裁决一 + 裁决二 | `make healthcheck` exit 0 / `1 WARN, 0 FAIL`；单变更 strict valid；`:59` 已勾 |
| 「明确接受该 WARN 为长期既有」 | §30.5 `:613` 之该分支 | 接受文件即 pm-64 裁决，§30.1 第 1 项已挂指针 |
| 三条 delta 齐备且 valid | `tasks.md:8`（0.2） | `user-profile` + `homepage-site-chrome` + `posts` 三份在场，单变更 strict valid |
| 既有失败逐字保持 | §17 `:184` 收口比对器 | 归档前 `openspec validate --all --strict` → `Totals: 29 passed, 3 failed (32 items)`，与 §0.1 基线逐字相等；三条为 `spec/task` `requirements[0]`、`spec/toolchain` `requirements[2]`、`change/add-spots-list-page` |
| 四条不变量 | §32.4 | `contract-check` 52/52 绿、`mvn test` 1211 绿、单变更 valid、`tasks.md` 勾选面本轮由 34/1 变 35/0（唯一变化即 `:59`） |
| 稳态规格未被私改 | guardrails `:10` | `git status --short -- openspec/specs/` 输出为空（干净），归档动作将是其唯一变化源 |

### 33.4 「归档序 A → B」的确切指代（本轮新核实，此前只在册结论未确认所指）

`tasks.md:8` 与本文件 §2 只写了「归档序 MUST 为 A → B（B 链的顶栏 delta 是在 A 链归档后的文本上二次整段替换，反序互相覆盖）」，未钉死 A/B 各指什么。**本轮核实：A/B/C 是三条变更链，不是本变更内部的三份 delta。** 出处两条：`proposal.md:3`「三个用户模块变更的**第一个（A 链）**」；`design.md:78`「A 链 V11（资料四表）、B 链 V12（通知两表 + `dm_block`）、C 链 V13（会话三表 + 举报表），一链一迁移」。据此 A 链＝`add-user-profile`（本变更）、B 链＝`add-user-notifications`、C 链＝`add-user-direct-messages`。

物证支持这个读法且直接印证了序的必要性：实测 `openspec/changes/add-user-notifications/specs/` 含 `homepage-site-chrome` 与 `user-notifications` 两份 delta，其顶栏那份是 `## MODIFIED Requirements` 下的**同一条** Requirement「全站顶栏与 Hero 出血相接」，共 6 个 Scenario，其中「已登录时顶栏给个人中心入口」正是本变更 A 链引入的账号区场景——说明 B 链的 delta 文本**已经建立在 A 链归档后的顶栏文本之上**。因此 A 必须先归档：本变更归档把该 Requirement 整段替换为「四类 + 账号区」，B 链归档时再在其上整段替换为含铃铛的版本；反序则 A 的替换会抹掉 B 已写入的铃铛场景。**结论：归档 A 链既是本单元的收口动作，也正是这条跨变更约束所要求的第一步；B 链的归档时机不归本单元，且其 delta 在 A 归档后仍自洽。**

### 33.5 归档执行与可逆性

动作：`npx --no-install openspec archive add-user-profile -y`（命令形态在册于 `harness/commands.md:29`；`-y` 跳过交互确认，CLI 另有 `--skip-specs` 与 `--no-validate` 两个退让开关，本单元**都不用**——稳态规格必须真前进、校验必须真跑）。执行前留了**文件级备份** `/root/workspaces/test1/prearchive-backup-2026-12-20/`（`specs/` 212K + `add-user-profile/` 156K + `tasks/` 608K，共 50 个文件），因 `openspec/specs/` 此刻 git 干净，归档后如 merge 结果不符预期可精确回滚而不触碰任何 submodule。

**顺序依赖（值得留档）**：归档会把 `openspec/changes/add-user-profile/` 整体移入 `openspec/changes/archive/`，而 guardrails `:14` 规定归档区 append-only。因此**任何要写进本变更目录的产物 MUST 在归档前落地**——本轮 `fe` 工位的 D-1/D-2 红态补证报告（`red-evidence-d1-d2-2026-12-20.md`）MUST 先于归档交付并登记，否则归档后只能落在归档区之外、与本变更脱节。

**提交处置**：pm 裁决三第 3 条要求归档 commit message 携带 §33.1 凭据文本并引用裁决路径；但用户在册裁决（`tasks/backlog.md:136`，2026-12-19）为「只推主库、`backend/` 不动」，且 §30.4 载明「提交动作不由本单元发起」——两个 submodule 混有他人未提交 WIP，无法在不触碰他人改动的前提下干净切出本单元改动。**故本轮归档只落文件层、零 git 提交**，commit message 文本备好留给用户执行时使用（Conventional Commits，subject 引 change id，按 `AGENTS.md:107`）。

### 33.6 D-1 / D-2 红态补证已补成（`fe` 工位，12m51s）—— §32.2 / §32.3 据此改写口径

全程用 §32.2 的**方案 (a) 一次性测试文件法**，方案 (b) 未启用：反向断言两条都注入得进去，**生产文件触碰面为零**。逐字日志 `/root/workspaces/test1/fe-red-1.7-replay.log`（30331 B）与 `fe-red-1.6-replay.log`（22722 B），报告 `openspec/changes/add-user-profile/red-evidence-d1-d2-2026-12-20.md`（13397 B，本轮唯一进版本库的新增文件）。lead 已独立复核：两份日志的逐字断言输出在场、探针文件 `grep -c tmp-redprobe` = **0**、四条不变量复跑同值。

**D-1（§1.7）结论：原判据确实可失败，「恒绿」假说被实测否证。** 六条反向断言逐字判红（`Test Files 1 failed (1)` / `Tests 6 failed (6)`，exit 1；同批 `6 failed | 67 passed (73)`）。关键三条：`expected 'notice' to be 'identity'`（502 与 transportError 两种链路不通形态都交回 notice 档而非身份档）；`expected 'We can\'t reach our service right now.' not to be ...`（失败档 headline 逐字在场）；`expected 'Your profile did not load.' to contain 'Sign in to see your profile'`（门禁文案零出现，Received 里展开出 `data-profile-load-failed="true"` / `role="status"` / `aria-live="polite"`）。§32.2 那句「无法排除它一开始就是绿的」据此收窄为**已排除**。

**D-2（§1.6）结论：差集判据在漂移的两个方向都判红**（`Tests 5 failed (5)`，exit 1；同批 `5 failed | 44 passed (49)`）：多写一枚码 → diff 出 `+ "extra": ["CODE_NOT_IN_CONTRACT"]`；少一枚码 → `+ "missing": ["PROFILE_NOT_FOUND"]`；摘掉 `PROFILE_IDENTITY_EXCLUDED_CODES` 后未认领成员实得 `["UNAUTHENTICATED"]`。

**两条 MUST 随结论带上的限定（不得把补证读成原 RED 复现）**：其一，反向断言证明的是「**该断言形态具备可失败性**」，与原 RED 的「实现未落地时先红」**不是同一形态**——它补的是可失败性证据，不是 §1 阶段那次红。其二，§13/§15 那条历史轨迹 `6 failed|36 passed → 5|37 → 2|40 → 0|42` 的**原始 stdout 仍然缺失且事后不可追补**；本轮 D-2 的 `5 failed` 是**新构造的反向断言**之红，与历史那次的 `6 failed` 无对应关系，**MUST NOT 拿来冒充**。

### 33.7 取证 grep 判据自我失效（本轮新发现，可复用教训，价值高于补证本身）

§32.2/§32.3 当年是用两条 grep 的**零命中**来论证缺口存在的：`grep -l "Failed to resolve import" *.log → (none)`、`grep -l "6 failed" *.log → (none)`。**这两条 grep 现在已经不可复用，且继续照抄会得出相反结论。** 本轮实测：`grep -l "6 failed" *.log` 命中 **4 份**日志、`grep -l "Failed to resolve import"` 命中 **3 份**，但**逐行核验后零份是真红态 stdout**——`be-fix-selfcheck-20261220.log:40` 命中的是工位自己写下的命令行文本 `grep -l "6 failed" *.log => (none)`（命令回显）；`be-fix-verify-20261220.log:55` 命中的是 `grep -l "6 failed" *.log => be-fix-verify-20261220.log`，即该日志**自指命中自身**；两份 `fe-red-*.log` 命中的是 fe 写在日志头部的**在册缺口说明文字**（`fe-red-1.6-replay.log:7-8`）。也就是说：**把「某字符串零命中」当作取证判据时，这个判据会随着后续工位把同一字符串作为文字或命令回显写进日志而自我失效**，而结论本身（原始红态 stdout 不存在）其实没变。

**替代判据（今后按这条复核）**：真红态须同时满足「有 vitest 汇总行（`Tests N failed` / `Test Files N failed`）」**且**「同段带 `>>> exit code = 1`」，二者缺一即按引用文字处理。按这条复核：本轮 D-1 与 D-2 各只有一处真红态（`fe-red-1.7-replay.log` 与 `fe-red-1.6-replay.log` 中 `exit code = 1` 的那两段），其余命中全是文字。附带一条同源教训：日志头部写「在册缺口原文引用」虽有利于自解释，但会污染后续同类 grep——**在取证日志里引用待搜字符串时，MUST 在其行内显式标注「引用文字，非实测输出」**。

### 33.8 归档执行结果（2026-12-20 实跑，`/root/workspaces/test1/lead-archive-2026-12-20.log`）

`npx --no-install openspec archive add-user-profile -y` → **exit 0**。`Specs to update: homepage-site-chrome: update / posts: update / user-profile: create`，逐文件 `homepage-site-chrome` `~ 1 modified`、`posts` `+ 1 added`、`user-profile` `+ 13 added`，汇总 `Totals: + 14, ~ 1, - 0, → 0`，末行 `Change 'add-user-profile' archived as '2026-12-20-add-user-profile'`。**与 delta 声明逐一对账成立**：`+14` ＝ `user-profile` 13 条 ADDED ＋ `posts` 1 条 ADDED，`~1` ＝ `homepage-site-chrome` 那条 Requirement 整段替换，合计 14 增 1 改，正好对上 §6.2 在册的「15 条 Requirement（13＋1＋1）/ 46 Scenario」中的改增面，无一条静默丢失。CLI 另报两条 proposal 面的非阻塞告警（Why 段超 1000 字符、delta 数超 10 建议拆分），不影响归档。

**§30.5 预告的 canonical 回灌如约发生且方向正确**：稳态 `openspec/specs/homepage-site-chrome/spec.md` 的「主 CTA 文案整页唯一」Scenario 的 THEN 由旧串 `>Stuck in China? Ask now<` 被 delta 文本换成 `>Ask TripCopilot<`，与 `styling.test.mjs:166` 的在册断言**对齐**——这正是 §6.5 第 9 项本设计为「归档时自动修」的那条，无需人工补修。同一条 Requirement 正文按规则 5 整段替换为五类（含账号区），并新增 3 个 Scenario（未登录给登录入口不隐藏、已登录给 `ROUTES.ME` 派生入口、首帧不闪且 390px 零横向溢出）。**品牌改名为 `WanderChina` 不受此影响、仍是 §0.5 登记的独立排期项**：稳态现写 `Ask TripCopilot` 反映的是**当前实现真值**，改名面（生产 7 文件 + 测试 12 处 + e2e 2 处）按 §0.5 在册清单另行推进。

**归档区完整性**：`openspec/changes/archive/2026-12-20-add-user-profile/` 含 7 项——四件套（`proposal.md` / `design.md` / `tasks.md` / `specs/`）＋ `decision-6-4-criterion-ruling.md` ＋ `verification-red-audit-2026-12-19.md` ＋ `red-evidence-d1-d2-2026-12-20.md`，`specs/` 下三份 delta 齐备（`homepage-site-chrome` / `posts` / `user-profile`）。§33.7 预警的顺序依赖因此兑现：**fe 的报告因先于归档落盘而随档进入归档区**，若晚一步就只能落在归档区之外与本变更脱节。台账本体在 `tasks/sessions/`、不在变更目录内，未被移动。

**归档后 §6.4 仍闭合**：`make healthcheck` 复跑 → `healthcheck: 1 WARN, 0 FAIL`、exit 0，WARN 仍只有 `add-spots-list-page` 一条，且 `add-user-profile` 已移出「在途变更」列表（不再出现在四件套检查里）。

**唯一新增问题（本变更自己引入，已登记不掩盖）**：归档后 `openspec validate --all --strict` 由 `29 passed, 3 failed` 变 `28 passed, 4 failed (32 items)`，第 4 条是新建能力的 `spec/user-profile` Purpose 为 CLI 占位符 `TBD - created by archiving change add-user-profile. Update Purpose after archive.` 而判红。三条既有失败**逐字未变**。根因、归档通道为何已技术上封闭、以及为什么 lead 不能自行动手（修法与 `harness/guardrails.md:10` 字面冲突，属绝对禁止条目），完整登记于 `tasks/backlog.md` 的 `known-fail-user-profile-purpose-tbd`，**待人类二选一裁决**；本台账不把它并入"既有三条"，避免用登记掩盖自己引入的红。**→ 该裁决已落地于同日，见 §33.10。**

**归档还有第二步，漏了会判红（本轮实踩，可复用）**：归档后首跑 `make contract-check` 得 `Tests run: 52, Failures: 1`，红在 `OpenApiIndexTest#committedIndex_matchesInMemoryGenerationLineByLine`。这不是回归、也不是判据变严，而是 `contracts/index.md` 的「**稳态规格出处**」列按设计联动：归档前 `openspec/specs/user-profile/spec.md` 不存在，六条端点该列是 `—`；归档后该文件出现，生成器把它们改指过去。**修复口是测试自己给的那句**（「若是刚改了契约：跑 `make contract-doc` 重新生成」），且 `make contract-doc` 是 index.md 的**唯一写盘路径**（`Makefile:76` 自陈「改了任一契约后必须跑，否则 OpenApiIndexTest 判红」）——跑它属于正规再生成，**不构成** `harness/guardrails.md:11` 所禁的「手工编辑生成文件」，且它从 `contracts/*.yaml` 全集生成、不丢他人 WIP 内容（index.md 在册的 posts 锁值 `911e6803` 正是前序他人 WIP 生成的结果，本轮原样保留）。执行后 `Tests run: 52, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS`、`[ERROR]` 行数 0。核验只动指针列：六条端点 `—` → `openspec/specs/user-profile/spec.md`，锁值 `663d8fdb` 未变、`## 端点总览（46 条 operation）` 计数未变、`contracts/contract.lock` 未被本次写盘触及。日志 `/root/workspaces/test1/lead-contract-doc-postarchive.log`。**规矩**：`openspec archive <id>` 之后 MUST 接 `make contract-doc` 再 `make contract-check`，三步算一个归档动作；`tasks/backlog.md` 想法池里那条「为 openspec 归档动作写一键脚本」应把第二步吸收进去，否则每个归档单元都会重踩一次。**（2026-12-20 补：第二步的实际面比这里写的更宽——除 `contract.lock` 哈希面外还有 index 的「规格」列，归档新建能力稳态规格时该列会从 `—` 变成实路径，同样使 `make verify` 判红；一次 `make contract-doc` 两列全覆盖。第二实例与复验凭据见 §36.1–§36.2。）**

### 33.9 本单元收口后的剩余待办（三条，全部已登记在册）

一是 `add-spots-list-page` 的提议人身份与限期拍板（推进补 delta 或撤销删目录），已在 `tasks/backlog.md` 全局登记、不阻塞任何单元。二是 ~~`spec/user-profile` Purpose 占位符的甲/乙裁决~~**已闭**（用户 2026-12-20 明示授权走甲、lead 当轮执行并复验完毕，见 §33.10），故本节原列三条实剩两条。三是 §30 与 §6.5 的既有移交项全部**随档携带**而非进稳态：SSR 认身按乙实施的追认、`.nullish()` → `.nullable()` 的计数防御层、R12 匿名漏放行的 mutation 级证据、`api-conventions.md` §2 分页节按实现真值校正、暗色挂载点接通后补 `contrast.test.mjs` 色对、`post/PostAccessDeniedException.java:23` 注释四种成因为五种、以及 §32.1 遗留的 **D-3 规则 3 边界待 pm 裁决**。§33.6 之后新增一格：`fe` 提出了可选的「实现写坏时既有绿灯会不会漏」那一层（需方案 (b) 真变异 `profile-failure.ts` / `notice-normalize.ts`），本单元**未做**，留作下轮可选项。

## 33.10 Purpose 占位符：人类授权与执行留痕（2026-12-20，本节独立成节而非并入 §33.8）

**为什么单独成节**：这一步做了 `harness/guardrails.md:10`「直接编辑 `openspec/specs/`：当前真相只能由归档动作前进」按字面**禁止**的动作。它之所以合法，唯一依据是**人类在知悉该条冲突后的明示授权**（用户原话「按照你的建议来」，指向 lead 提交的甲/乙两项中 lead 推荐的甲）。这条豁免是**窄口径、一次性**的：仅授权替换 `openspec/specs/user-profile/spec.md` 的 `## Purpose` 段，**不**构成对该护栏条目的普遍松绑，**不**授权任何其他稳态编辑。后续工位若再遇同类情形 MUST 重新找人，MUST NOT 引用本节作为先例自行动手。

**授权前已交清的裁决材料**（这三条是授权的知情前提，缺一即不构成有效授权）：成因（本变更 delta 通篇未写 `## Purpose`，实测 delta 侧 `grep -c Purpose` = 0）；归档通道已技术上封闭（CLI 2.4.1 明说 delta 的 Purpose 只在能力创建时被读，而该能力已由本次归档创建，故再立 change 无效）；唯一可行修法与哪条护栏冲突。这三条同时已写入 `tasks/backlog.md` 的 `known-fail-user-profile-purpose-tbd`，不依赖本节才留痕。

**执行面**：`## Purpose` 段的 CLI 占位符 `TBD - created by archiving change add-user-profile. Update Purpose after archive.` 替换为一段实质 Purpose，按该能力 13 条 Requirement 的实际分组概括四件事——两枚公开身份的职责切分（ADR-0014）、私有面与公开面各自的认证边界与失败合流口径、前端呈现的诚实性约束、新包须与契约登记/守卫白名单/安全链放行同批生效——并显式声明「对认证域对外视图 `UserPublic` 键集零改动」这条边界。

**写入面自证（实测值，非断言）**：改动**只在** `# user-profile Specification` 与 `## Requirements` 之间那一段。判据一，稳态 `openspec/specs/user-profile/spec.md` 现算 `### Requirement:` **13** / `#### Scenario:` **38**，与归档 delta `specs/user-profile/spec.md` 的 13 / 38 **逐字同值**——说明收纳面一条未丢、也未因这次编辑多出一条。判据二，`grep -rn TBD openspec/specs/` **零命中**。判据三，mtime：`user-profile/spec.md` 为 03:37:31（即本次 Purpose 编辑），而 `homepage-site-chrome/spec.md` 与 `posts/spec.md` 仍是 **03:26:30**（归档那一刻的时间戳，此后未被触碰）。注意**本能力的稳态目录整体是未跟踪 `??`**，`git diff` 对它恒为空，故此处 MUST 用计数＋mtime 两路自证，不能援引 `git diff`（与 §32.2 里 be 发现的「未跟踪目录使 `git diff` 取证不成立」同源）。

**复验（当轮实跑）**：`openspec validate --all --strict` → **`29 passed, 3 failed (32 items)`，逐字回到 §0.1 在册基线**；`✗` 集合恢复为 `change/add-spots-list-page` ＋ `spec/task` ＋ `spec/toolchain` 三条，`spec/user-profile` 转为通过且**无新增告警**（13 条 Requirement 无一触发 >500 字符长文本告警）；`make contract-check` → `Tests run: 52, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS`，说明新增 Purpose 文字不含端点路径模板、未污染 `contracts/index.md` 的稳态规格指针列（该列按「稳态规格里逐字写出端点路径模板」判定）。日志 `/root/workspaces/test1/lead-validate-all-after-purpose.log`。

**由此提炼的一条纪律（价值高于本次修文本本身）**：漏写 `## Purpose` 是 **propose/apply 阶段的静默缺口**——`openspec validate <id> --strict` 不拦它（它只校验 delta 的 Requirement/Scenario 形态），归档动作不报错，直到归档**之后**才以 `--all --strict` 判红的形态显形，而那时修正通道已经封闭、只能靠人类豁免护栏。**所以后续任何引入新 capability 的变更，MUST 在 apply 阶段自查 `specs/<capability>/spec.md` 顶部有 `## Purpose` 且非 `TBD`**，把它当作与「delta 有 Requirement」同级的形态检查项，而不是等归档后补救。

## 33.11 提交面归属二分与备好的 commit message 正文（2026-12-20 落档，此前只存在于对话中）

**为什么单独落这一节**：§33.5 写了「commit message 文本备好留给用户执行时使用」，但正文当时只写在对话里、**从未落档**——会话一压缩就丢，等于把一件只有人类能做的动作留了个空引用。本节把正文与路径归属一起入档，接手者不必再重新取证。提交动作本身在写下本节时**不由本单元发起**（§30.4），受用户在册裁决约束（`tasks/backlog.md:136`，2026-12-19「只推主库、`backend/` 不动」），故当时只交付口径、未代为执行。**这一状态已于同日因人类明示授权而改变，实际落地结果见 §33.12**——后续读者不要把「只交付口径」当成当前事实。

**主库脏面归属二分（本轮逐个 `git diff` 实测，非推测）**：本单元 12 项——`contracts/user-profile.openapi.yaml`（新增契约）、`contracts/contract.lock`、`contracts/index.md`（归档后 `contract-doc` 重生成）、`contracts/posts.openapi.yaml`（新增 `author` query 参数，其 description 自陈「`add-user-profile` 唯一新增面」）、`openspec/specs/user-profile/`（新稳态）、`openspec/specs/homepage-site-chrome/spec.md`、`openspec/specs/posts/spec.md`（两份稳态归档结果）、`openspec/changes/add-user-profile/` 的 5 个已跟踪文件之删除 ＋ `openspec/changes/archive/2026-12-20-add-user-profile/` 新增（同一移动的两侧）、`context/decisions/0014-two-layer-public-identity-nickname-and-handle.md`、`tasks/backlog.md`、`tasks/sessions/2026-12-19-add-user-profile.md`（本文件）。**非本单元 5 项，MUST NOT 混入本提交**：`openspec/changes/add-openapi-integration/tasks.md`、`openspec/changes/add-user-authentication/design.md`、`openspec/changes/add-user-direct-messages/tasks.md`、`tasks/sessions/2026-12-16-add-openapi-integration.md`（四条均属 `add-openapi-integration` 的 B1/B2/B3 裁决落地与三链 0.3 闸口勾选）、`scripts/seed_homepage.sql`（其新增注释点名归属 `homepage-top-spots-multi-sort` V7 三维榜种子，与本变更无关）。

**两个 submodule 无需也不要 stage**：实测 `git diff --submodule=short` 输出 `7ff0d94…-dirty` 与 `2da3e26…-dirty`——即两者只是**工作树脏**，指针 SHA 与已记录值相同，`git add` 它是空操作且违反在册裁决，直接从路径里排除。

**一处无法干净切片、需提交人知悉的例外**：`tasks/backlog.md` 是共享登记处，本轮 21 行 diff 里除本单元的新节「已知基线红与已知 WARN」外，**还含两条 `add-openapi-integration` 作者的登记**（`extend-design-paper-cross-check-beyond-auth`、`exempt-idempotent-204-from-non2xx-requirement`，均源自 2026-12-19 该单元自己的人工裁决）。整份提交会把这两条一并带上——lead 判断**按整份提交、不做 `git add -p` 切片**：二者是纯登记文本、各自已有来路授权，为切它们而拆分共享台账的收益低于成本。若提交人要求严格单单元，则须自行 `git add -p tasks/backlog.md` 只留本单元块。

**提交的收口复核（提交前后各跑一次，两条判据）**：`npx --no-install openspec validate --all --strict` 仍为 `29 passed, 3 failed (32 items)` 且 `✗` 集合为 `change/add-spots-list-page` ＋ `spec/task` ＋ `spec/toolchain`；`make healthcheck` 仍 `1 WARN, 0 FAIL`。2026-12-20 本轮已实跑复验两次，四路探针（含 `make contract-check` 52/52、`mvn test` 1211/0/0/3）全部与在册基线逐字一致。

**备用 commit message（Conventional Commits，subject 引 change id，按 `AGENTS.md:107`；正文含 pm 裁决三第 3 条要求的 §33.1 凭据与裁决路径）**：

```text
feat(user-profile): 落地本人资料读写与公开主页能力，归档 add-user-profile（A 链第一步）

对外新增六条端点：本人侧在登录态下读取并整体替换资料、改名、整批替换兴趣标签，
他人侧匿名按 handle 只读公开字段，另有一份匿名可读的两级兴趣标签字典。稳态新增
openspec/specs/user-profile/spec.md（13 Requirement / 38 Scenario），顶栏 Requirement
整段替换为「四类 + 账号区」，posts 新增 author(handle) 过滤一条 ADDED；归档汇总
+14 / ~1 / -0 / →0，与 delta 声明逐一对账，无静默丢失。

收口凭据（§6.4 按裁决后判据：0 FAIL + WARN 逐条取证）：
- make healthcheck → exit 0，输出 `healthcheck: 1 WARN, 0 FAIL`
- 唯一 WARN「变更 add-spots-list-page — 无 delta spec」与本变更无关：该目录仅含
  proposal.md（2380 B）与 tasks.md（3357 B）、无 specs/，两文件自 a2870a7 起被跟踪，
  git status 对该目录为空，本变更对其零触碰
- openspec validate add-user-profile --strict → valid（含 specs/posts/spec.md delta）
- 归档后复验：validate --all --strict → 29 passed, 3 failed (32 items)，逐字回到既有基线；
  make contract-check → Tests run: 52, Failures: 0, Errors: 0；
  mvn -f backend/pom.xml test → Tests run: 1211, Failures: 0, Errors: 0, Skipped: 3
判据裁决出处：openspec/changes/archive/2026-12-20-add-user-profile/decision-6-4-criterion-ruling.md（pm-64）

两处需知悉的人工动作：
1. openspec/specs/user-profile/spec.md 的 ## Purpose 由 CLI 占位符替换为实质文本，系人类
   2026-12-20 明示授权（窄口径、一次性），覆盖 harness/guardrails.md:10 的字面禁止；
   Requirement/Scenario 计数与归档 delta 逐字同值（13/38），grep -rn TBD openspec/specs/
   零命中。留痕见台账 §33.10，MUST NOT 作为先例引用。
2. contracts/index.md 的「稳态规格出处」列由归档后 make contract-doc 正规重生成
   （Makefile:76 是其唯一写盘路径），六条端点由 — 改指新稳态规格；锁值 663d8fdb 与
   46 条 operation 计数未变。归档规矩三步算一个动作：archive <id> → make contract-doc
   → make contract-check。

本次不含 backend/ 与 frontend/ 的指针变更：用户 2026-12-19 裁决「只推主库、backend 不动」，
两个 submodule 工作树混有他人在制 WIP（git diff --submodule 显示二者仅 dirty、指针未动）。
```

## 33.12 提交已实际落地（2026-12-20，人类明示授权；本单元「零提交」状态在此终结）

**授权口径**：用户在 lead 交付 §33.11 的归属二分与备用 message 后回复「按照你的建议来」，指向 lead 当轮末尾那句「如果您授权我把提交这一步代做，明确说一句即可」——即授权 lead 按 §33.11 的路径清单、以及「`tasks/backlog.md` 整份入、不做 `git add -p` 切片」的推荐口径执行主库提交。这条授权**只覆盖提交动作本身**：不改变 §33.10 那条 Purpose 豁免的一次性性质，也不构成对 `backend/`、`frontend/` 的任何触碰授权。

**落地结果**：`git commit -F <workspace 根>/commit-msg-add-user-profile.txt` → **`451bd4e`** `feat(user-profile): 落地本人资料读写与公开主页能力，归档 add-user-profile（A 链第一步）`，父提交 `988e731`（上一变更 `add-openapi-integration` 的契约入库提交）。仓库无自定义钩子（`core.hooksPath` 未设、`.git/hooks` 下仅 `.sample`），故无钩子介入提交。暂存面实测 **21 files changed, 2303 insertions(+), 123 deletions(-)**；git 自动把归档识别为三处 rename（`design.md` 69%、`specs/homepage-site-chrome/spec.md` 89%、`specs/user-profile/spec.md` 87%），另 `proposal.md` / `tasks.md` 因改动比例超阈值未配对成 rename 而记为一删一增——合计仍是「一次移动」，不是内容丢失。message 正文逐字取自 §33.11 的代码块。

**提交前后各跑一次的边界自证（本次唯一防越界闸）**：暂存后用 `git diff --cached --name-only | grep -E '^(backend|frontend)'` 确认**零命中**（两个 submodule 未被 stage，符合在册裁决），同时确认 5 项他单元路径此刻仍为 ` M` 未入暂存面。提交后 `git status --short` 剩 7 条，逐条与本单元无关且与 §33.11 所列完全一致：`backend`、`frontend`（均仅工作树 dirty、指针未动）、`openspec/changes/add-openapi-integration/tasks.md`、`openspec/changes/add-user-authentication/design.md`、`openspec/changes/add-user-direct-messages/tasks.md`、`tasks/sessions/2026-12-16-add-openapi-integration.md`、`scripts/seed_homepage.sql`。**本节最重要的断言：本单元在 `451bd4e` 之后主库不再有任何未入库的本单元改动。**

**提交后收口判据复跑（当轮实测）**：`openspec validate --all --strict` → `Totals: 29 passed, 3 failed (32 items)`，`✗` 仍为 `change/add-spots-list-page` ＋ `spec/task` ＋ `spec/toolchain` 三条既有红；`make healthcheck` → `1 WARN, 0 FAIL`；`git ls-files --error-unmatch openspec/specs/user-profile/spec.md` 成功，即稳态规格**已从提交前的未跟踪 `??` 转为已跟踪**——这顺带解除 §33.10 的一条取证限制：此后对该文件 `git diff` 有效，不再必须走「计数＋mtime 两路自证」。

**一处随提交而来的自我修正（MUST 留意，可复用）**：`451bd4e` 把 §33.11 自身一并入库，而 §33.11 原文写的是「本节只交付口径、不代为执行」——那句话在写下的当刻为真、提交后即成假记录，故已就地改写为指向本节的现状描述。**留这条是为了留教训**：台账里凡出现「某动作尚未执行／由他人执行」这类**关于未来状态的陈述**，动作落地时 MUST 回改原文，否则下一个接手者读到的是假事实。这与 §33.7 的 grep 判据自我失效是同一类失效模式——**记录不会自己更新，而读者会照字面信**。

**本节自身入库说明**：§33.12 与 §33.11 的修正写在 `451bd4e` 之后，由紧随其后的一枚小提交 `4970021` 单独入库。这是有意而非遗漏：归档提交的内容应与归档动作本身一致，提交后的补记属另一件事，分提交比 amend 干净（在册规矩禁止未经要求改写历史）。

**推送已落地（同日，人类再次明示授权；本变更至此完整收口）**：`git push origin main` → `988e731..4970021  main -> main`、exit 0。推前做了两道只读核验：`git fetch origin` 后 `## main...origin/main [ahead 2]` 说明**无分叉、是快进推送**（不存在覆盖他人提交的可能）；`git remote -v` 确认唯一远端为 `origin = https://github.com/Lieyang444/first.git`。推后复验三条：`git status -sb` 首行已无 ahead/behind 标记、`git ls-remote origin refs/heads/main` = `497002100284de6e10d47a1a34551a41aa5aae9f`（远端真值即本地 HEAD）、`git ls-tree HEAD backend frontend` 仍为 `7ff0d94` / `2da3e26`。**推送方式刻意保持最小**：命令只有 `git push origin main`，不带 `--recurse-submodules`、不带 `--tags`，两个 submodule 的 HEAD（`7ff0d94` / `2da3e26`）经 `git -C <path> log -1` 与 `git submodule status` 双路确认**未新建提交、未被推送、指针未动**——这正是用户 2026-12-19 裁决「只推主库、`backend/` 不动」的执行形态。

**至此本变更在册动作全部走完**：propose → apply → verify → 裁决 → 归档（含 `make contract-doc` 第二步）→ 稳态 Purpose 例外修正 → 提交 → 推送。剩余项仍只有 §33.9 那两类需要人类的：`add-spots-list-page` 提议人认领与限期二选一，以及 §30／§6.5 那批随档携带的移交项（不进稳态，由后续单元或人承接）。

## 34. D-3 裁决：不放宽规则 3、不重跑历史，改为「现在把它观察出来」（2026-12-20，lead 执笔）

### 34.1 先把六条缺陷的真实剩余面核清（此前 #9 一直挂 in_progress 的原因）

派单前逐条回查在册处置位，结论是**六条里五条已结清**，#9 实际只剩 D-3 一条。这个对账本身此前没做过，台账里五条各自散在不同节，看起来像还挂着：

| 缺陷 | 在册处置位（本轮实测核对） | 状态 |
| --- | --- | --- |
| D-1 §1.7 零红态 | §33.6（`fe` 方案 (a)，逐字红态 + 诚实边界） | 已补成 |
| D-2 §1.6 无原始红日志 | §33.6 同批 | 已补成 |
| D-3 §1.1 结构性无红 | §32.1，标「待 pm 裁决」 | **唯一剩余** |
| D-4 §1.8 覆盖面自相矛盾 | §31.2 就地勘误 | 已结清 |
| D-5 MySQL 口径三处冲突 | §31（`:648-655` 三行勘误表 + `:655` 归因核验） | 已结清 |
| D-6 类注与 println 硬钉 | §31.1；本轮复验 `ProfileSchemaMigrationTest` 打印区 `:385-392` 已无硬钉，`:59` 只是「该句已删除」的元叙述 | 已结清 |

### 34.2 议题与两条被否决的路

§32.1 把议题摆成二选一：后果型证据是否足格替代「观察到的红」，还是 MUST 拆批重做。两条都不采纳。

**否决「后果型足格」**：那等于在 `AGENTS.md:85` 规则 3「先写失败测试并**观察其失败**」上开一个例外——承认间接证据可与观察等价。这个口子会自我扩散：此后任何单元都能拿「这条判据驱动了某个后果」来免掉观察红，而「驱动了后果」是比「跑出过红」弱得多、也更容易事后编造的主张。§32.1 自己已经把记账上限钉得很清楚（「MUST NOT 与 §1.2/§1.4/§1.5 的逐字红态输出同级」），说明写这一节的人也不认为它足格。放宽判据触 `harness/guardrails.md:8`。

**否决「MUST 拆批」**：拆批提升的是证据**形态**（让红态现场恰好落在 §1 阶段），不提升最终的保护强度。为档案好看而重跑一项已归档、已提交、已推送的能力（`451bd4e`／`4970021` 已入库），代价真实、收益为零。

### 34.3 裁定走第三条路：那条「物理上不可满足」的前提已经消失

D-3 的承重句是「在 §1 阶段**物理上拿不到红态输出**」。但它的成因写得很具体：同批整体落地时，任一测试引用了当时尚不存在的类型 → 整个 test 源集编译不过 → surefire 零产出 → 自身零 `com.example.*` import 的 `ProfileSchemaMigrationTest` 没有运行机会。

**这个成因是批次形态造成的时序条件，不是这条判据的永久属性。** 实现现已完成、test 源集全编译通过、`ProfileSchemaMigrationTest` 可单独运行——「拿不到红」的那个障碍不复存在。所以不必在「放宽规则」和「重跑历史」之间选：**可以现在直接观察**。规则 3 的字面要求在追溯意义上被满足，口径与本链 §1.9 已接受的「追溯满足而非按时满足」一致。

具体手法是一次**局部可逆反事实**：把 `V11__user_profile.sql:90` 的表级 `PRIMARY KEY (user_id)` 连同 `:86` 行尾逗号一并摘除（**必须协同两处**——只删 `:90` 会留下悬空逗号使 H2 建表语法错，那会得到一个「建表失败」的假红而非判据真红，这正是 §32.1 那条后果型证据想证明的东西的反面），单跑该测试类，看 `oneUserHasExactlyOneProfileRow` 是否真的失败，再按 md5 基线还原并复验回到全绿。

安全性本轮已核：`backend/src/test/resources/application-h2.yml:16` 是 `jdbc:h2:mem:myfirst;...;DB_CLOSE_DELAY=-1`，**内存库随 JVM 退出消失**，改迁移脚本重跑不触任何持久 schema、零残留；V11 属已归档的 add-user-profile，实验净零改动，不碰他人 WIP。

**两种结果都可接受且价值不等**：真红 → D-3 闭合，可失败性由间接升级为观察；仍绿 → 说明摘掉库层主键该断言照样通过，即 §1.1 这条判据可能**恒真**，那是比「结构性无红」严重得多的真缺陷，MUST NOT 掩饰或加码变异，另立缺陷单。派单已把这条写为明令。

执行交 `be`（任务 #9），逐字红态落 `/root/workspaces/test1/profile-red-1.1-mutation-20261220.log`。

### 34.4 实验结果：真红，D-3 闭合（`be` 执行，lead 独立复验）

结果是**真红**，§34.3 设想的两个分支落在闭合那一支。变异是按 §34.3 的协同配方做的（删 `:90` 的 `PRIMARY KEY (user_id)` **且**同时去掉 `:86` `updated_at` 行尾逗号，`:87-89` 注释逐字未动，diff 只有两行、无第三处改动）：

| 阶段 | 命令（同一条） | 结果 |
| --- | --- | --- |
| 变异前基准 | `mvn -B -f backend/pom.xml test -Dtest=ProfileSchemaMigrationTest` | `Tests run: 14, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS` |
| 变异态 | 同上 | `Tests run: 14, Failures: 1` → `oneUserHasExactlyOneProfileRow`，`java.lang.AssertionError: Expecting code to raise a throwable.`（`ProfileSchemaMigrationTest.java:181`） |
| 还原后 | 同上 | `Tests run: 14, Failures: 0` / `BUILD SUCCESS` |

**假红排除**三条同时成立，且这次失败确实落在该判据该落的地方：`assertThatThrownBy(第二次插同 user_id)` 的重复键断言本体在 `:181` 失败；变异那次 Flyway 仍 `Successfully applied 12 migrations`（含 version "11 - user profile"），无编译错、无 `JdbcSQLSyntaxErrorException`、无 checksum 校验失败；同批其余 13 条全绿。也就是变异目标「表建得成、只是没有库层唯一防线」达成了，而不是「表建不出来」——这正是 §34.3 那条陷阱警告要防的假红形态。

**lead 独立复验（不采信一手报告）**：`md5sum` 现值 `8fff16c7a0e44607ed422312e440179a` 与基线逐字相等；`diff /tmp/V11.baseline.8fff16c7.sql <文件>` 输出为空；`:86` 行尾逗号与 `:90` 主键子句均在场。三份日志的关键行由 lead 亲自 grep 复核在场（基准与还原 `Failures: 0`、变异 `Failures: 1` + `Expecting code to raise a throwable` + 方法名 + `Successfully applied 12 migrations`），另复跑该测试类取 lead 侧绿态，见 `/tmp/lead-rerun-profileschema-20261220.log`。

**一条方法论收获（`be` 主动提出的口径修正，采纳并写死）**：派单里让执行的 `git -C backend diff --stat -- <V11>` **恒为空输出，因为该文件在 submodule 里是 `??` 未跟踪**（改前改后都是 `??`），所以它对净零**没有任何证明力**。这个文件 git 回滚不了，净零只能靠 md5 加基线副本 `diff`。安全副本 `/tmp/V11.baseline.8fff16c7.sql` 保留至本单元归档后再删。这与此前「`post/`、`notification/` 等目录 `??` 未跟踪导致 `git status` 无法区分归属」是同一类失效——**在未跟踪面上，git 的静默不等于清白**。唯一不可还原项是该文件 mtime 变为 14:47（内容逐字相同）；Flyway checksum 按内容算，且测试库是 `jdbc:h2:mem:` 内存库，无持久 schema 受影响，真 MySQL 实例未连接未重启。

### 34.5 结论与范围钉死（防这次复演被超发）

**本次只覆盖 `oneUserHasExactlyOneProfileRow` 这一条判据。** §1.1 同批其余运行时判据（种子行数区间、四索引建成、可空唯一共存等）**未逐条反事实复演，仍按 §32.1 的间接证据计**，记账上限对它们一字未动。证明域仍是 H2 `MODE=MySQL`，对 MySQL 侧零覆盖（沿用类注既有上限，未升格）。规则 3 对这一条**追溯满足**，口径同 §1.9；D-3 作为待裁决议题在此关闭，裁决内容见 §34.2、§34.3。

证据：`/root/workspaces/test1/profile-red-1.1-baseline-20261220.log`、`profile-red-1.1-mutation-20261220.log`、`profile-red-1.1-restored-green-20261220.log`。

## 35. D-7：守卫文件未提交 diff 的 hunk 归属三分（登记式处置，backend 不提交）

**为什么是登记而不是提交**：`tasks/backlog.md:136` `repair-backend-tracked-test-compilation` 载明用户 2026-12-19 已裁决「只推主库、`backend/` 不动」，且远程 backend 已提交的 test 源码集本身编译不过（断链由 `2aa312d` 带上远程）。§33.12 已把这条执行到位——主库 `451bd4e`／`4970021` 已提交推送，而 `git ls-tree HEAD backend frontend` 仍为 `7ff0d94`／`2da3e26`，两个 submodule 指针未动、未新建提交、未被推送。本单元因此**不得**提交 `backend/`，D-7 只能做成归属登记。归档动作只写主库 `openspec/specs/`，不受此约束。

**实测的归属是三分，不是任务单里说的两分**（`backend/src/test/java/com/example/app/guard/ResponseSurfaceArchitectureTest.java`，未提交 diff `193` 增 / `20` 删；注意任务单写的 `:30-36` 是改前坐标，本变更自身追加后已漂移）：

| 归属 | 内容 | 当前行号（实测） |
| --- | --- | --- |
| ① 本变更 add-user-profile §1.5 | 七个 `import com.example.app.userprofile.*` 与那句「add-user-profile §1.5 登记」注释；白名单里 `Map.entry("com.example.app.userprofile", …)` 一条含六件出参 | `:75-81`、`:264` 起 |
| ② **add-attractions-module 触发**（任务单未列的一类） | `ALLOWED_BY_PACKAGE` 由 `Map.of` 改 `Map.ofEntries`（`:190`）及其**连带改写**——所有既有 package entry 都要换成 `Map.entry(…)` 形式。这是那 `20` 行删除的主体，来源写在文件自陈注释里（`add-attractions-module §3.2` 明令 + `Map.of` 有对数上限） | `:190` 及全部 entry 行 |
| ③ post-module-crud | `import com.example.app.post.PostFieldErrors`（`:61`）、组件豁免第二件 `new Component(PostFieldErrors.class, "errors")`、断言文案「恰为一件组件」→「恰为这两件组件」、以及 `containsExactly` → **`containsExactlyInAnyOrder`**（`:635-637`，任务单写的 `:602-603` 即此处，已漂） | `:61`、`:635-637` |

**这一分为什么值得较真**：②③两处都动了**别人的**判据形态（②换拼装方式、③把顺序敏感断言放宽成顺序不敏感）。若按两分登记，`containsExactlyInAnyOrder` 会被记到本变更头上，等于本变更认领了一次自己不做的判据放宽——日后有人追「谁把守卫放宽的」会追错方向，而③那处放宽的真正出处是 post 侧。本变更对②③零责任，且对守卫文件的全部贡献是**纯追加**（①两类，无一行删除）。

**backend 入库时的切分承接点**：`tasks/backlog.md:136`（行号 2026-12-20 实测未漂移）。入库须按上表三分切线，②③ MUST NOT 随本变更的说明打包提交，也 MUST NOT 用 `git add -p` 之外的方式糊成一枚提交。禁一切 `git commit`／`reset`／`checkout --`／`stash` 作用于 `backend/`。




## 36. 归档后 apply 验证结论与缺陷回流（#8，2026-12-20，lead 执笔，零产品代码改动）

**本节存在的理由**：§33 已把归档动作执行完，但归档后的全量验证结论此前只落在 `/tmp` 日志与对话里、台账无登记；qa 交来的 D-1…D-7 处置又分散在 §31–§35，缺一张回流向导表。本节一次登记「验证结论 + 缺陷去向」，并如实登一条本轮实跑新抓到的回归。

### 36.1 当轮实跑抓到一条真红，且是归档动作自己引入的

`make verify` 第一跑 → **红**：`Tests run: 1279, Failures: 1, Errors: 0, Skipped: 3`、`make: *** [Makefile:38: test-unit] Error 1`、`VERIFY_EXIT=2`。红点唯一：`OpenApiIndexTest#committedIndex_matchesInMemoryGenerationLineByLine`（`OpenApiIndexTest.java:62`），差异两行是 `contracts/index.md` 第 51/54 行的**「规格」列**——入库值 `—`、生成值 `openspec/specs/user-notifications/spec.md`。日志 `/root/workspaces/test1/lead-verify-recheck-20261220.log:666-674`、`:2115`、`:2134-2135`。

**成因（不是既有红，也不是他人 WIP）**：契约总览的规格列由生成器按端点**反查稳态规格**得到；`openspec/specs/user-notifications/` 是通知链归档动作新建的，而 index 里那四条 notification 行是归档前生成的，于是稳态一出现、生成值就变了。这是 §33.8「归档还有第二步，漏了会判红」的**第二实例**——第一实例是 `contract.lock` 哈希面，这次轮到规格列。归档新建能力规格时，**契约总览有两列会随归档变动**（存在性→规格归属），一次 `make contract-doc` 全覆盖。

**修法只在在册通道内**：`make contract-doc` → `CD_EXIT=0`，`sed -n '51p;54p' contracts/index.md` 复核两行规格列已为实路径。`contracts/index.md` 是生成件，**未手改一字**（手改属 `harness/guardrails.md:11` 条目5「手工编辑锁定文件/生成代码」）。

### 36.2 修后复验（逐字）

`make verify` → **`VERIFY_EXIT=0`**：`Tests run: 1279, Failures: 0, Errors: 0, Skipped: 3`（`:2095`）、`BUILD SUCCESS`（`:2098`）、前端 `Test Files 70 passed (70)`／`Tests 977 passed (977)`（`:2310-2311`），日志 `/root/workspaces/test1/lead-verify-recheck2-20261220.log`。与归档当轮 `/tmp/verify-archive-20261220.log:2095/:2310-2311` **逐字相等**（连日志行号都同一），即通知链归档后稳态与 A 链归档时同档、无漂移。

两道全局闸口同轮实跑：`make healthcheck` → 逐字 `healthcheck: 1 WARN, 0 FAIL`、`HC_EXIT=0`（WARN 仍是 `add-spots-list-page` 无 delta，归属在 `tasks/backlog.md:146`）；`npx --no-install openspec validate --all --strict` → `Totals: 29 passed, 3 failed (32 items)`、`VA_EXIT=1`，红名逐字 `change/add-spots-list-page`、`spec/task`、`spec/toolchain`（`/tmp/va-recheck.log`），与 §0.1 基线三条相等。按在册判据以**失败项名集合**比对，MUST NOT 拿 Totals 当指纹（`tasks/backlog.md:147` 写死）。

勾选面与规格面复算：`archive/2026-12-20-add-user-profile/tasks.md` 实测 `- [x]` **35** / `- [ ]` **0**（共 60 行）；稳态现算 `user-profile` 13R/38S、`homepage-site-chrome` 8R/19S、`user-notifications` 11R/31S。

### 36.3 qa 缺陷回流向导（D-1…D-7 全量，逐条给落点与去向）

D-1（§1.7 可失败性无红态）与 D-2（§1.6 差集判据无原始红态）→ fe 已补齐红态留档，见 §33.6，任务 #14/#15 → **闭**。D-3（§1.1 结构性无红）→ 见 §34：不放宽 `AGENTS.md:85` 规则 3、不重跑已提交能力，改用 `V11__user_profile.sql` 协同变异当场观察出红（基准 `14, Failures: 0` → 变异 `14, Failures: 1`，落点 `ProfileSchemaMigrationTest.java:181` → 还原复绿），三份日志 `profile-red-1.1-{baseline,mutation,restored-green}-20261220.log`；**范围钉死**——仅覆盖 `oneUserHasExactlyOneProfileRow` 一条，§1.1 其余运行时判据仍按间接证据计，证明域限 H2 `MODE=MySQL` → **闭（窄口径）**。D-4（§1.8 覆盖面自相矛盾）→ 口径归一 §31.2 → **闭**。D-5（§1.3 MySQL 侧三处冲突）→ §31（`:648-655`）→ **闭**。D-6（迁移测试打印区疑似硬钉）→ 复验 `ProfileSchemaMigrationTest.java:385-392` 无硬钉、`:59` 是元叙述，零改动 → **闭（原报不成立）**。D-7（守卫文件未提交 diff 归属）→ §35 按**三分**登记（本变更 / `add-attractions-module` / post-module-crud），backend 按在册禁令不提交，入库切分承接点 `tasks/backlog.md:136` → **登记式闭**（实物仍在工作树，这是授权边界而非遗漏）。

**本轮新增 N-1（通知链侧，不冒充 qa 的 D 系列）**：「归档新建能力稳态规格后，契约总览的规格列会 stale，使 `make verify` 判红」。已按 `make contract-doc` 修掉并复验绿；回流动作就是把 §33.8 的「归档第二步」从「只重算 lock 哈希」扩成「哈希面 + 规格归属面两列」，登记处即本节。

### 36.4 关闭 #8 自述疑点：A → B 不是两条链

#8 任务描述要求「执行前先确认 A/B 两链的确切指代」。取证 `archive/2026-12-20-add-user-profile/tasks.md:8`（§0.2）原文：「…delta 见本目录 `specs/homepage-site-chrome/spec.md`。归档序 MUST 为 A → B」「归档序 A → B 仍成立，posts 那份是 ADDED 不参与顶栏二次替换」。可见 **A/B 指同一 change 内三份 delta 的合入顺序**：A＝`homepage-site-chrome` 那份 MODIFIED（要对稳态顶栏做二次替换，必须先落），B＝`posts` 那份 ADDED（不参与二次替换）；主体 `user-profile` 那份 13R/38S 不在 A/B 之争内。**不存在「B 链尚未归档」这类遗留**，该序已随 §33 归档动作完成，疑点按取证关闭。

### 36.5 未闭项（本节不掩盖）

1. **归档产物与本批勘误已入主库（2026-12-20 落地，本条按 §33.12 在册教训就地回改）**：写入本节时实测为未提交面（`?? openspec/changes/archive/2026-12-20-add-user-notifications/`、`?? openspec/specs/user-notifications/`、`?? tasks/sessions/2026-12-20-add-user-notifications.md`、`?? contracts/notification.openapi.yaml`、` M openspec/specs/homepage-site-chrome/spec.md`、` M contracts/index.md`、` M contracts/contract.lock`），两个契约件的 diff 本轮实测**只涉通知域**（lock `+1` 行 `69b64983…  notification.openapi.yaml`；index 端点数 46→50 且四条新增行全为 notification 端点），不夹带他人 WIP。处置与结果：按 #8 在册授权（条件落地并复验通过后由 lead 执行归档并把凭据写入 commit message）与 §33.12 先例，主库分两枚提交并 `git push origin main` → `3d3b4c2..615d642`。`19c4b86` `feat(user-notifications)`＝通知链归档产物（12 文件，含稳态规格与契约面，正文带 §36.2 全套实跑凭据与 pm-64 指针）；`615d642` `docs(tasks)`＝本批 guardrails 勘误 + 两份台账新节 + backlog 收口。`git diff --name-only HEAD~2 HEAD` 实测**零** `backend`/`frontend` 条目、`git ls-tree HEAD backend frontend` 仍为 `7ff0d94` / `2da3e26`，在册禁令（`tasks/backlog.md:136`「只推主库、`backend/` 不动」）未被突破。他链 WIP（`add-openapi-integration/tasks.md`、`add-user-authentication/design.md`、`add-user-direct-messages/tasks.md`、`scripts/seed_homepage.sql`、`sessions/2026-12-16-add-openapi-integration.md`）**原样留在工作树未提交**。
2. **待人类拍板**：`add-spots-list-page` 推进或撤销（`tasks/backlog.md:146` 与 pm 裁决四第 2 条）。逾期不拍板默认转撤销路径，但撤销属破坏性操作，仍须人类或 lead 明确授权，任一工位不得顺手执行。
3. **待后续单元**：`add-typed-controller-responses` 一链残留 6 处 guardrails `:9` 挂错（已新登记，本单元跨链不改他人记录）；暗色挂载点接通后须把新增状态色对登记进 `contrast.test.mjs`（归档件 `tasks.md:60` §6.5）。
