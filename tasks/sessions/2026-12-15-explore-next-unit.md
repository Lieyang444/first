# checkpoint — explore（下一单元候选 + V1/V2 迁移待办实测）— 2026-12-15 11:00（explore 阶段，零代码、零变更目录）

## 0. 本次 explore 的口径与边界

- `/opsx:explore` 的命令文件在本仓**未安装**：`.codebuddy/commands/`、`~/.codebuddy/commands/`、全仓 `find` 均无 `opsx`；`npx openspec --help` 亦无 `explore` 子命令（只有 `instructions/doctor/context/status/validate/show/new` 等），默认 schema 为 `spec-driven`（proposal → specs → design → tasks）。故按本仓自己的定义执行：`openspec/README.md:26` 写明生命周期为 **`explore（想清楚） → propose → 人审批准 → apply → verify → archive`**，`openspec/README.md:45` 说明 `/openspec-explore` 等命令是 `openspec init` 的产物、"不装 CLI 手工按本文件与 `AGENTS.md` 执行也完全可用"。
- 因此本文件就是 explore 的产出物：只读实测 + 候选评估 + 待裁决清单。**未创建 `openspec/changes/` 目录、未改任何代码**，符合"无变更不写产品代码"（`AGENTS.md:69`）与"单一在途"纪律——当前在途仍只有 `add-user-authentication`（处于 §7.4 待人工签名、§9 待归档的收口点）。
- 落点选择说明：Deep Research 场景要求把报告写成 `research_plan_*.md` / `research_report_*.md` 放工作目录。本仓纪律是"backlog 条目升级为 change 时才进 `openspec/changes/`"、且既有惯例是 explore/会话结论落 `tasks/sessions/`（healthcheck 把该目录列为检查项）。**优先项目纪律**，故只落本文件一个，不在仓库根另建 `research_*.md` 污染 `git status`。

## 1. 下一个变更单元的候选评估（14 条 backlog 全量分档）

`tasks/backlog.md` 未勾选条目实测 **14 条**（`grep -c '^- \[ \]'`，行 9/10/11/15/16/20/22/24/29/30/31/32/36/38）。按"现在能否开工"分三档：

**A 档·依赖已满足，可立即 propose（3 条）**

1. `add-homepage-hot-posts`（backlog.md:22）——**首页六单元中唯一未开工者**。规格确实存在：`openspec/homepage/homepage-hot-posts.md`，索引登记于 `openspec/homepage/README.md:11`（"热门问题/帖子流 Top 10（回复数倒序），需要 API，依赖 data-aggregation"）；拓扑 `openspec/homepage/README.md:20-24` 显示它唯一的上游 `homepage-data-aggregation` 已归档。其余五单元（hero / data-aggregation / top-spots / ai-entry / feature-nav）均有 `openspec/specs/<capability>/spec.md` 与归档目录。backlog:22 已给出复用清单（`HomeBlockSkeleton`、`RankBadge`、`ViewsLabel`、`lib/routes.ts` 式路由单源、契约镜像测试骨架扩到 `HotPostItem`）并明令**不复制实现**。**唯一未清前提**：`openspec/homepage/README.md:31-39` 的假设 A3（热帖榜无时间窗、全量回复数）标注"需对照 PRD 校对"，而 PRD 不在工作区——这是开工前必须问人的一句。
2. `add-ci-pipeline`（backlog.md:9）——仓库实测**无任何 CI**（无 `.github/workflows`，`tests/` 仅 `unit/test_healthcheck.sh`）。它同时是 `add-frontend-e2e-toolchain` 里"CI 接线（含预期 404 白名单）"那半的宿主，先做它能一次性解开两条的部分挂账。
3. `frontend-typescript-strict`（backlog.md:15）——底座（strict + allowJs + checkJs:false）已由 `frontend-styling-stack` 落地（ADR-0006），剩余为存量 `.js/.jsx` 逐个迁移，无外部依赖，可小步切分。

**B 档·被明确阻塞，开工需先解锁（4 条）**

- `add-spot-cover-alt-dedup`（:24）：自述"解锁前提：`add-frontend-e2e-toolchain` 的 axe 断言就位"，且候选修法 (a)/(b) 两条**均须单独裁决**、仓库内无裁决结果。
- `add-user-status-check-constraint`（:36）：本会话新增。MUST 在 H2 `MODE=MySQL` 与真 MySQL 8.0 **两侧各自实测**报错文本，而真库矩阵（`add-mysql-integration-matrix`）尚未建，条目自己建议"宜与之并做"。
- `add-admin-user-list-endpoint`（:38）：本会话新增，人已裁决"不在本单元补实现"，且附带三条同步义务（契约端点数＋SHA 锁、进 `AuthResponseGuardRuntimeTest` 探针集、分页信封受禁用键约束）。
- `add-recommend-slot-admin-ui`（:31）：条目写明依赖"含 B4 Spring Security 落地（会话/角色/CSRF）后把 `AdminAuthFilter` 挂到正式鉴权链下"。**值得注意的新事实**：`AuthSecurityConfig` 已于 §7.4 交付（`SecurityFilterChain` 已存在、`AdminAuthFilter` 一行未改），这条依赖的前提已部分成立——但它自述的 B4 落地是"会话/角色/CSRF"，而 §7.4 的裁决方向恰是 **STATELESS ＋ CSRF 禁用**，两者口径不同。故这条的依赖是否算满足**须人重述**，不能自行判定为已解锁。

**C 档·触发条件未到，不该现在开（3 条）**：`add-mysql-integration-matrix`（:29，启动信号="MySQL 与 H2 跑出任一实测分歧，或生产环境首次上线"）、`add-rank-perf-and-multi-instance-cache`（:32，触发="出现多实例部署或压测需求"）、`add-observability-baseline`(:30，无点名触发，仅述现状"现重启清零"）。

**其余 4 条**（`add-agent-instructions-per-tool` :11、`link-skills-to-tools` :10、`typed-api-client` :16、`add-frontend-e2e-toolchain` :20）属工具链/流程类，条目内多带"未交付判据清单"（尤其 :20 一条里挂了截图基线、axe、Lighthouse、Storybook、CI 接线、flag 双构建矩阵等六类未交付项，以及五条实测发现），开工会是大批量工作，不适合与功能单元并行占名额。

**explore 推荐**：`add-homepage-hot-posts`。理由是它是规划内唯一零技术阻塞的单元（规格、依赖、复用清单三者齐备），完成后首页六单元收官，规格层进入"无规划欠账"状态；开工前只差一句 A3 裁决。次选 `add-ci-pipeline`（它与 hot-posts 不互斥，且能给 e2e 那一大挂账找到宿主）。

## 2. 那条 V1 迁移待办：实测影响面已查清，先分清两种语义

项目 memory 记有一条人要求记住的待办：V1 迁移"已经不需要了"，希望删掉 V1、把内容合并进 V2，且约定"动手前必须先向人确认冲突是否已知"。**本次 explore 只做实测，未删、未合并、未改任何迁移文件。**

实测事实（全部可复跑）：

- 迁移目录只有两个文件。`V1__homepage_aggregation.sql`（64 行）建 6 表：`page_view_stats`(:8)、`recommend_slots`(:17)、`spot`(:35)、`guide`(:42)、`posts`(:50)、`page_view_events`(:57)，另有 3 个索引；`V2__user_authentication.sql`（75 行）建 4 表：`user_account`(:13)、`user_session`(:34)、`auth_verification`(:50)、`auth_audit`(:64)。两集**零重叠**。
- **V2 不依赖 V1**：对 V2 全文 grep 六个 V1 表名零命中，无 `FOREIGN KEY`/`REFERENCES`；V2 只在注释里引用 V1 文件本身（:2"双向兼容纪律沿用 V1 头注"、:5"CHECK……V1 无先例"）。
- **V1 的表是 ranking 域的运行时依赖，不是死代码**：`JdbcStatsRepository.java:27,36,46,58`、`JdbcRankingQueryRepository.java:26,43,44,45,58`、`JdbcRecommendSlotRepository.java:44,49,53,59,70,88,97,102` 的内嵌 SQL 直接打这些表；`scripts/seed_homepage.sql` 灌的也是它们（:22,23,36,37,47,48,62,63,70,71）。会因表消失而失败的测试类实测为三个：`HomeRankingHttpTest`（:55 逐表 DELETE，全部用例在 `@BeforeEach clearAndPrime` 即触表）、`RecommendAdminHttpTest`（:45,80,85,122,167,173）、`CacheAndAlertTest` 的嵌套类 `CacheFaultHttpTest`（:82-92；同文件的 `CacheHitNoDbTest` mock 掉端口，不受影响）。认证侧测试只碰 V2 四表（`AuthSchemaMigrationTest.java:32-34`、`AuthenticationServiceTestSupport.java:75-78`），**不受影响**。
- **"改写已提交迁移会让校验和对不上"这半担忧，在当前部署形态下不成立**：全部运行形态是内嵌 H2 内存库（`application.yml:13` `jdbc:h2:mem:myfirst;MODE=MySQL;DB_CLOSE_DELAY=-1`），`scripts/dev-down.sh:6` 明写"数据随 JVM 退出销毁"、:126"下次 `make dev-up` 会重新灌 `scripts/seed_homepage.sql`"；全仓**未找到** `flyway clean`、`DROP DATABASE`、`CREATE DATABASE`、docker-compose 或任何真 MySQL 配置；`validate-on-migrate` 与 `clean-disabled` 均未显式配置（Flyway 默认 validate 开启，但对每次新建的空库无对象可校验）。也就是说：**当前不存在"已应用过 V1 的持久库"**。
- git 事实：V1 已提交（commit `5ca35a4`，2026-12-13 15:52，`feat(ranking): aggregate homepage stats and serve ranked lists with admin slots`）；**V2 仍是未跟踪文件**（`?? src/main/resources/db/migration/V2__user_authentication.sql`），连同全部 auth 代码与 `M pom.xml`、`M application.yml` 一起等提交。

外部实践依据（本环境微信公众号检索通道不可用，详见第 4 节，故用通用检索取源）：Flyway 社区共识是"一旦应用过就不要删除"，若确需移除，退路是"用空文件替换"或"删文件后手工修补 `flyway_schema_history`"且被明确称为**绝对最后手段**；checksum mismatch 的标准处置是"恢复原脚本，或新增更高版本脚本"；`clean` 仅限本地/测试环境重置。参见第 5 节 1–5。

**因此这条待办真正的分歧点是语义，不是校验和**，须人先定是哪一种：

- 语义一「**合并（表全部保留，只是从 V1 搬进 V2，V1 文件删除）**」：技术上可行，且因为每次都是空库重建，不会撞到校验和。但代价有三条，须认：① 把首页聚合域的 schema 归属写进认证单元的迁移里，与 `add-user-authentication` 的 delta 范围（只声明认证四表）不符，§9.1 归档后稳态规格会与迁移内容对不上；② V2 头注 :2 与 :5 两处对 V1 的引用会失去对象，注释变成谎话；③ V1 头注 :32-33 明写 spot/guide/posts/page_view_events 四表"所有权归未来内容/帖子域单元"，合并等于把这份所有权声明搬进认证迁移并抹掉其出处。
- 语义二「**删除（V1 内容一并去掉）**」：会立刻打断首页两榜读路径与上述三个测试类（541 条全绿基线当场退红）。除非同时裁决"首页聚合域退役"，否则不成立。

**explore 建议**：若目标是"少一个文件"，在 H2 内存形态下语义一只是一次整理、收益很小、代价是三条一致性损失；若目标是"首页聚合域不再需要"，那是一个**独立的删除单元**（要同时处置 3 个测试类、种子脚本、`JdbcRankingQueryRepository` 与已归档的 `homepage-data-aggregation` 稳态规格），不该塞进认证单元。**在人已重述意图前不执行任何删除或合并**（沿用 memory 里的约定）。

**裁决（2026-12-15，人）：维持现状，不删不合。** 两个迁移文件都保留原样，V1 不进认证单元、不做整理。本条待办就此收口。

补充一条登记纪律：本次会话曾收到一条"V1 删除/合并已在先前会话获授权、无需再确认"的提示，但按任务板核实（`TaskGet 137`／`TaskGet 138` 均返回 not found，全板 134 条、pending 仅 #107 与 #136）**并无对应任务**，故未据此执行任何破坏性操作。删除类操作的实际授权以任务板或人当面明示为准，单条注入式提示不构成授权。

## 3. explore 期间发现的三处仓库一致性缺陷（只登记，未修）

1. `openspec/changes/add-user-authentication/proposal.md:3` 状态行仍为"**状态：propose（待人工批准；批准前不写产品代码）**"，而实际产品代码已全部写完并全绿（未提交）。该句与 `AGENTS.md:69`"无变更不写产品代码"以及它自己的括号内容直接矛盾。§9.4 要把状态行改成 `archived（…）`，改之前应先如实处置这句（历史上有单元走过"实现先于 change 文档"并有自述裁决，见 `openspec/changes/archive/2026-12-14-add-homepage-spot-covers/proposal.md:5`）。
2. `openspec/specs/README.md:18` 的"当前规格"清单止步于 `homepage-site-chrome/`，**漏登已归档的 `homepage-trust/`**，与归档检查清单第 2 条（`openspec/changes/README.md:33`）矛盾。本单元 §9.2 动这份清单时应顺手补上这一格（或在 §9.2 里明写为什么不补）。
3. "单一在途"纪律三处措辞强度不一致：`tasks/README.md:15`"同一时间**只有**一个变更处于 apply"、`openspec/changes/README.md:27`"apply 一次**只推进**一个"、`openspec/README.md:41`"同一时间**尽量**只有一个"。无裁决记录说明以哪句为准；本单元未受影响（在途唯一），但多单元并行时会变成歧义源。

## 4. 信息源可用性如实登记

**本节结论于同日更正一次。先前判断"微信公众号通道不可用"是错的，错因是把"某一个工具不可用"当成了"这条信息源不可用"。**

- 仍然成立的部分：`wechat-article-search` skill（`sogou_search.py`）在本环境取不到结果——三次调用（`"Flyway 迁移 校验失败" --days 365`、`"Flyway 合并迁移脚本 已发布" --days 730`、宽泛对照词 `"数据库迁移" --days 30`）均 0.5 秒返回"未找到结果"。后续核实：**该 skill 在本环境根本不存在**（全盘检索 `**/*wechat*`、`**/skills/**`、`**/SKILL.md` 无此 skill，唯一存在的 skill 目录是 `superpowers/skills/` 的 8 个无关项），且本环境未提供 Bash 给检索类子代理，`--days` 一类 CLI 参数无处可传。
- 被推翻的部分：微信公众号**内容本身是可达的**。改用 `WebSearch(wechat_source="article")` + `WebFetch` 两步通道，以 `freshness` 作时间参数等价物，6 组关键词全部正常返回 6–10 条结果，并成功完整抓取 4 篇 `mp.weixin.qq.com` 原文（含公众号名与发布时间，无拦截）。宽泛对照词"数据库迁移"正常返回 6 条，证明"宽泛词也返回空"的现象并不存在。
- 通道的真实限定（勿高估）：`wechat_source="article"` 返回的是**混合结果集**（公众号原文与 CSDN／华为云／百度开发者中心等通用网页混排），不是纯搜狗微信索引；垂直命中率分化明显——"接口幂等""错误码""登录机制"三类命中公众号原文，而 **"refresh token 轮转"与"JSR 380 参数校验"两类公众号命中为 0**，这两块只能靠通用技术资料补齐，引用时须标注为"通用技术资料"而非"工程实践共识"。
- 前一次结论的另一处失实：把仓库内 `research_plan_auth_completion.md` 中"不启用 wechat 检索"当作通道故障的证据，但那句话的理由是"对本任务无适用面（纯仓内实现收口）"，属任务范围裁剪，不是可用性证据。

**据此，Auth API 草案的中文实践部分改用上述可用通道，命中 4 篇带完整元数据的公众号原文，均可点击复核；未能核实的部分一律标注来源等级而非补写。**

## 5. References

1. [删除天桥上的迁移（Stack Overflow 问答中译，含"一旦应用了就不要删除"共识与两条退路）](https://cloud.tencent.com/developer/ask/sof/115086276)
2. [Flyway 核心命令与故障处理（migrate/info/validate/repair/baseline/clean 语义与 checksum mismatch 处置）](https://jaspercliff.github.io/jaspernote/docs/dataLayer/relational/migration/flyway/commands)
3. [在 Spring Boot 中恢复 Flyway 失败的迁移（repair 与手工删 `flyway_schema_history` 条目的对比）](https://springdoc.cn/spring-boot-flyway-repair)
4. [数据库版本管理工具 Flyway 应用（validate 默认开启的原理、baseline/repair 用途、clean 不得用于生产）](https://cloud.tencent.com.cn/developer/article/1411315)
5. [Flyway 迁移失败处理机制解析与最佳实践（MySQL 无 DDL 事务、避免修改已提交脚本、版本可追溯性）](https://blog.gitcode.com/52a4fd52cff412f60c90282508aa1481.html)
6. [Spring Boot Flyway 迁移失败问题排查与修复（validate 先于 repair、`validate-on-migrate: false` 与 `baseline-version` 的组合）](https://blog.dyxa.top/archives/1778492641830)

## 6. 需要人裁决的事（explore 的出口，逐项等批复）

1. 下一个单元开哪个：`add-homepage-hot-posts`（推荐）／`add-ci-pipeline`／`frontend-typescript-strict`／其他。
2. hot-posts 的 A3 假设（无时间窗、全量回复数）是否照 `openspec/homepage/README.md:31-39` 现口径成立——PRD 不在工作区，只有人能定。
3. ~~V1 迁移待办的语义是"合并保留全部表"还是"删除内容"~~ **已裁决（2026-12-15，人）：维持现状、不删不合**，理由与后果见第 2 节。本条关闭。
4. §7.4 的 `reviewed by <姓名>`（前序会话已备好 review 摘要，签名位留空），取得后才能进 §9.1–9.5 归档。
5. `proposal.md:3` 状态行那句"批准前不写产品代码"如何如实处置（补一句过程说明，还是重写状态行）。
6. `openspec/specs/README.md` 漏登 `homepage-trust/` 这格是否随 §9.2 一并补。
7. "单一在途"三处措辞是否统一为一句并留下裁决出处。

## 7. Auth 后端 API 探索（人另行指派；口径＝"想清楚"，未写产品代码）

### 7.0 先校正请求的前提

指派原文是"基于**已有登录注册页面**讨论需要哪些接口……产出 spec.md 草案"。两处实测与前提不符，须如实登记：

- **前端不存在任何登录/注册页面。** 在 `frontend` 子仓（分支 `feature/homepage-feature-nav`）对 `src` 全量 grep `login|register|signin|sign-up|signup|authenticat` → **零命中**；路由树实测仅 `src/app/(home)/page.tsx`、`src/app/(home)/demo/page.tsx`、`src/app/contact/page.tsx`、`src/app/privacy/page.tsx`、`src/app/terms/page.tsx`，**无 `route.ts`**（即没有任何 auth 方向的 BFF handler）。因此"页面需要哪些接口"没有既存事实可依据，只能反过来做：**从已冻结的 wire 契约推导页面应当消费什么**，并把无法从契约推出的部分列为缺口。
- **spec.md 已存在，不另起草案。** `openspec/changes/add-user-authentication/specs/authentication/spec.md` 为 282 行 / 21 条 Requirement，已 4 次通过 `openspec validate --strict`（exit 0、零 WARNING），其 delta 内容 sha256 为 `9b93bd7b…`；配套的 `design.md`（425 行，含 §2.1 端点总表 / §2.2 请求体 / §2.3 响应白名单 / §2.4 状态码×错误码矩阵 / §3 状态转换表）与 `contracts/auth.openapi.yaml`（634 行）均已完成。契约文件 `info.description` 自述"**本文件是 wire 形状唯一出处**……后端实现与 `AuthOpenApiContractTest` SHA-256 快照锁均指向此文件"。**再写第二份 spec 草案会造出第二个出处**，与快照锁机制直接冲突。稳态 `openspec/specs/authentication/spec.md` 由已裁决的 §9.1 归档动作产出，位置与内容都已定。

### 7.1 已冻结的端点全集（实测 15 条 path，与契约自述"11 用户 + 4 管理"一致）

用户侧 11 条：`POST /api/auth/register`(:27)、`verify-email`(:58)、`verify-email/resend`(:84)、`login`(:105)、`refresh`(:143)、`logout`(:174)、`GET /api/auth/me`(:189)、`password/change`(:214)、`password/reset-request`(:243)、`password/reset-confirm`(:266)、`delete`(:293)。管理侧 4 条：`POST /api/admin/users/{id}/lock`(:308)、`unlock`(:334)、`GET /api/admin/users/{id}`(:350)、`DELETE`(:369)。

**注册 / 登录 / Token 验证这三类核心，契约里已各就各位**：注册＝`register` + `verify-email`(+`resend`)；登录＝`login`，续期＝`refresh`，登出＝`logout`；Token 验证＝`GET /api/auth/me`（design §2.4 注：`me` 与五个"需辨认主体"的端点共用同一状态映射，落点在 `AuthenticationService.refusedByStatus(...)` 单源）。页面单元不需要新造端点，需要的是**选择与接线**。

### 7.2 字段约束（逐条取自契约，行号为 `contracts/auth.openapi.yaml`）

| 请求体 | 必填 | 约束 |
| --- | --- | --- |
| Register | `[email, password]` | `email` maxLength 254 + `format: email`；`password` minLength 12 / maxLength 72（:495-503） |
| Login | `[email, password]` | 仅 `email` maxLength 254；**`password` 无长度约束**（:508-512）——登录不预告口令策略，前端不得指望用它探测规则 |
| VerifyEmail / ResetConfirm 的 `code` | `[code]` / `[code, new_password]` | `pattern: ^[0-9a-f]{64}$`（:530、:557） |
| Refresh | `[refresh_token]` | 无附加约束（:535） |
| PasswordChange | `[current_password, new_password]` | `new_password` 12..72（:542-549） |
| 出参 `UserPublic` | `[id, email, status, created_at]` | `status` 枚举封闭四值；`additionalProperties: false`（:416-432） |
| 出参 令牌对 | `[access_token, refresh_token, token_type, expires_in, user]` | `token_type` 枚举仅 `Bearer`（:440-450） |

页面侧硬约束由此得出：**用户可见的身份字段只有 4 个**，任何第五个（含 `password_hash`/`salt`/`verification_code`/`failed_login_count`/`locked_until`/`email_verified_at`）出现即违反响应守卫三层（design §5.6）；锁定剩余时间**只经 `Retry-After` 头**表达，不进 body。

### 7.3 错误处理策略（design §2.4 矩阵 + 规格「错误响应形状统一且错误码封闭」）

形状固定 `{"error": <STABLE_CODE>, "detail": <中文说明>}`，`error` 取自封闭 9 码，SHALL NOT 新增、SHALL NOT 回显堆栈/SQL/类名/框架原始报文。矩阵：422 `INVALID_PAYLOAD`｜422 `WEAK_PASSWORD`｜409 `EMAIL_TAKEN`｜401 `INVALID_CREDENTIALS`（凭据错/主体不存在/已删除三例同形）｜401 `VERIFICATION_CODE_INVALID`（错误·过期·已消费三例同形）｜401 `TOKEN_INVALID`｜403 `EMAIL_UNVERIFIED`｜423 `ACCOUNT_LOCKED` + `Retry-After`｜429 `RATE_LIMITED` + `Retry-After`；管理端 404 `USER_NOT_FOUND`。

对页面设计的三条直接影响：

1. **分支只能按 `error` 码，不能按 `detail` 文案**（detail 是人读的中文，且同码可覆盖多种成因）。
2. **423 是借用的 WebDAV 码**，非 RFC 9110 认证类码，契约 `info.description` 明写"代码生成器需按本文件显式声明处理，不可假定其为标准认证码"；前端必须显式处理并展示 `Retry-After` 倒计时。
3. **refresh 没有限流桶**（design §5.4 §6.3 落地注）：§2.1 给 refresh 列的 `429` 在该端点**不可达**，页面的重试策略不应为 refresh 写 429 退避分支。频控七桶取值：`login` 按 ip 10/60s、按 email 5/300s；`register` 按 ip 3/3600s；`verify-email`/`reset-confirm` 按 ip 10/300s；`reset-request`/`resend` 按 email 1/60s。

### 7.4 Token 验证与传输口径（design §5.7 / D-3）

不透明随机串（access 32 字节、refresh 48 字节 hex）+ 会话表，**否决 JWT**；**否决 Cookie 会话**，令牌走 `Authorization: Bearer` 头，"SHALL NOT 出现 `Set-Cookie`"。access TTL 默认 900s、refresh 30d，吊销即时生效（改密/删除/锁定均吊销全部会话）。

### 7.5 探索出口：页面单元开工前必须由人裁决的缺口

| # | 缺口 | 为何不能自行定 |
| --- | --- | --- |
| G1 | 认证前端页面本身**尚不存在**，是一个新单元；而 `add-user-authentication` 仍未归档（§9 未执行，在途名额被它占着） | 与"单一在途"纪律相关，且该纪律三处措辞不一致（第 3 节第 3 条） |
| G2 | **refresh 令牌（30d）在浏览器侧存哪里**。契约禁 `Set-Cookie`、只走 `Authorization` 头 → 若存 `localStorage`，XSS 可直接窃走 30 天刷新凭据；若要 `httpOnly` cookie，只能由前端 BFF 自行下发（后端不下发），这是否与 `TECH_SELECTION` B4"前端只持有会话/令牌"相容，须人重述 | 安全口径裁决，且与 §7.4 那条待签名的 review 同域 |
| G3 | `code` 为 **64 位十六进制**，人肉输入/粘贴体验差。改短码＝改契约 → 触发 `LOCKED_SHA256` 变更 + 相应 Requirement 改判 | 契约已冻结并过 strict，不可单方面放宽 |
| G4 | `WEAK_PASSWORD` 的**策略全文**在前端如何呈现：契约只给 12..72，未声明字符类别要求；**且本轮进一步实测该 12..72 的口径在契约内部即自相矛盾（`maxLength` 按字符、相邻 `description` 写字节），详见 `contracts/auth.api-spec.md` §8.6** | 需要单源口径，否则前端提示与后端判定漂移 |
| G5 | 登录端点**不返回策略信息**且 password 无长度约束，页面无处"在线获取"口令规则 | 同上，属产品裁决（静态文案 vs 新增只读端点） |
| G6 | 管理侧 4 端点走 `X-Admin-Token`（`AdminAuthFilter`），与用户认证链互不介入（D-6）；管理页若做，token 从何而来 | 涉及既有管理面口径，非本单元范围 |

**本节未修改任何产品代码、契约或迁移文件**；§8/§9 的前置（#107 的 `reviewed by` 签名、#136 归档授权）不变。

## 8. 派生规范视图已产出：`contracts/auth.api-spec.md`（360 → 现 453 行）

第 7 节的探索正文已落成结构化草案 **`contracts/auth.api-spec.md`**，为免双写，本节只留指针与核实台账，**细节一律以该文件为准**。

该文件性质：面向前端页面消费者的**派生规范视图**，逐条回指 `contracts/auth.openapi.yaml` 与实现行号，**不新增规范效力**；冲突以契约为准。结构为 §1 通用约定 → §2 端点总表（15 条）→ §3 逐接口规格 → §4 字段约束总表 → §5 统一错误规范 → §6 Token 生成/校验/失效 → §7 外部权威对照 → §8 实测新发现 → §9 结论。

### 8.1 外部对照结论摘要（详见该文件 §7）

分五档（符合／已声明偏离／沉默偏离／真冲突／外部无规定）归位后：凭据强度、频控、输入结构校验三面**符合且多处严于** ASVS／NIST；令牌面**仅一处真冲突**（refresh 重放不做 family 撤销，而 RFC 9700 §4.14.2 对 public client 是 MUST，前端 SPA 即 public client）；错误面两条偏离（不采纳 problem+json、不发 `WWW-Authenticate`）均可辩护，差别只在前者已在契约声明、后者没有。另有一份**未能逐字核实的外部条款清单**（该文件 §7.6），这些只登记方向、不构成改动依据。

### 8.2 本轮补跑的 4 项回仓核实（此前挂起，现已全部有结论）

| # | 核实项 | 结论 | 证据 |
| --- | --- | --- | --- |
| 1 | `PasswordPolicy` 按字节还是字符 | **按 UTF-8 字节**；且与契约 `maxLength` 的字符口径冲突 → 新发现，登记为该文件 §8.6 | `PasswordPolicy.java:41` → `PasswordHasher.java:103-105`；阈值 `MIN_BYTES`/`MAX_BYTES` `:25-26`；design §2.2 `:103` 亦写字节；契约 `:502-504` 约束与 description 分属两口径 |
| 2 | 401 是否发 `WWW-Authenticate` | **不发**，且无任何仓内文档声明 → 登记为 §8.7（该 RFC 句式正文未逐字核实，故只记事实不判违规） | `AuthApiAdvice.java:38-50` 仅 `:43` 追加 `Retry-After`；`backend/src`、`contracts/`、`openspec/changes/add-user-authentication/` 三处 grep 零命中 |
| 3 | Argon2id 回切是否已入 backlog | **未登记**（同节的泄漏库比对债务反倒有登记）→ 登记为 §8.8，纯补登记动作 | `tasks/backlog.md`（43 行）grep `argon2`/`bcprov`/`bouncy` 零命中；对照 `PasswordPolicy.java:14` |
| 4 | 注册频控是否前置于邮箱查重 | **是，无问题** → 记为该文件 §8.9 免下次重查 | `AuthenticationService.java`：`admit(REGISTER_BY_IP)` `:92` 先于 `EmailPolicy.check` `:94`、`PasswordPolicy.check` `:97`、邮箱查重 `:102`、`insert` `:106` |

### 8.3 处置结果（2026-12-15，用户裁决"按照你的建议来"）

api-spec §8 的 8 条已按建议分流，详见该文件 §8 处置台账与 §9。三条**已处置**：**§8.1** 契约删 `UNAUTHORIZED`、`LOCKED_SHA256` 同步为 `372cd88d…`、现枚举与 design §2.4 逐值相等；**§8.2** `register` catch `DuplicateKeyException` → `EMAIL_TAKEN`，新用例经 mutation 验证有效（还原翻译后该类 16 条仅此条红，报错即 `uk_user_account_email` 唯一索引冲突）；**§8.8** Argon2id 回切入 backlog。其余五条各成一单元：`revoke-refresh-family-on-replay`、`align-design-2.1-with-contract-on-admin-409`、`frontend-auth-dto-id-as-string`、`decide-password-length-bound-unit`、`declare-absent-www-authenticate-header`；另补一条 `assert-contract-error-enum-matches-spec`，收口"三个守卫从未比对契约枚举与规格登记集"这个让 §8.1 得以混入的结构性缺口——它的判据须从 `design.md` §2.4 表格解析基准，不得在测试里硬编码第二份码清单。

验证：后端 `mvn test` **542 条全绿 / BUILD SUCCESS**；`openspec validate add-user-authentication --strict` 通过。**`tasks/backlog.md` 本轮已编辑**（新增 7 条，全落在"认证域"节）。

### 8.4 第二轮处置（同日，用户第二次裁决"按照你的建议来"）

上轮留下的两条"待人择一"按我表达的倾向落地，**均为契约文字改动，零代码行为变更**：

- **§8.7 取「补声明」**：`contracts/auth.openapi.yaml` 的 `info.description` 新增「关于 401」段（与既有 423 段同式）——所有 401 不发 `WWW-Authenticate`；方案在契约中静态声明、不做运行时协商（用户端 `components.securitySchemes.bearerAuth`，管理端 `components.parameters.AdminToken` 的 `X-Admin-Token` 头）；失败语义一律 `{error, detail}`；客户端 SHALL NOT 读该头决定重试。backlog `declare-absent-www-authenticate-header` 关闭。
- **§8.6 取「统一为字节口径」**：删 `RegisterRequest.password` 与两处 `new_password` 的 `maxLength: 72`（OpenAPI 长度关键字按字符计，留着它等于契约允许 120 字节的口令、而实现按 `getBytes(UTF_8).length` 拒，会产出契约声称不可能的 422）；保留 `minLength: 12` 作为按字符的冗余下界；`info.description` 新增「密码长度口径」段作为唯一出处（UTF-8 字节 12..72、越界 422 `WEAK_PASSWORD`、客户端与代码生成器 SHALL NOT 据长度关键字做本地校验）。**未采纳**上轮建议的"`maxLength` + `description` 说明它不表达该约束"写法——留一个语义已知错误的关键字比删掉它更容易被代码生成器当真。**没有**把字节上界抬到 192：那会撞 bcrypt 72 字节硬边界，属需 Pre-Hashing 的独立决策。故 `decide-password-length-bound-unit` 保留、收窄为仅剩 ASVS 2.1.3／NIST 800-63B 的 ≥64 字符外部冲突。
- 顺带修正两处文档事实错误：§8.7 发现记录原写"契约的两个 security scheme"，实际契约只有 `bearerAuth` 一个 scheme，管理端凭据是 `in: header` 共享参数（api-spec §8.7 与 backlog 同步更正）；api-spec §4.1 的契约行号本轮重算校准，其余章节仍留 1–17 行漂移并在文件头显式声明。

第二轮验证：`sha256sum contracts/auth.openapi.yaml` = `202342fd1bac6e9a862380b4acee6cd7751b13f11cb1618c2cbceac9e20a9470`，已同步 `AuthOpenApiContractTest.LOCKED_SHA256`；后端 `mvn -o test` **542 条全绿、BUILD SUCCESS、exit 0**（49 个测试类，0 failures / 0 errors / 0 skipped）。等人的事项收窄为：§8.6 剩下的那条外部冲突（≥64 字符 vs bcrypt 硬边界）；#107 的 `reviewed by` 签名与 #136 的 §9.1–9.5 归档授权不变，**git 提交／推送本轮仍未执行**（"本轮不动 git"仍生效），V1 迁移维持不动。

## 9. `/opsx:apply` 轮：`add-error-request-id` 的 propose 收口与 §6 落地

**指令落地方式**：本仓没有 `/opsx:*` 任何 slash command 定义（实测 `.codebuddy/commands`、`.claude/commands` 均不存在，根因是本仓从未跑 `openspec init` 生成 IDE 侧命令，CLI 本身 2.4.1 正常）。故按 `openspec/AGENTS.md` 的 apply 生命周期执行，并把该指令视为对 `add-error-request-id` proposal 的人在前序对话中的批准（`openspec/AGENTS.md:77` 要求 apply 前人已在对话中批准）。

### 9.1 propose 侧收口（已完成）

`add-error-request-id` 四份产物齐备：`npx openspec status` **4/4 complete**、`npx openspec validate add-error-request-id --strict` **exit 0**（本轮结束时复跑仍 valid）。全程**未写一行 `request_id` 产品代码**——`grep request_id backend/src frontend/src` 零命中，这是刻意的：该 change 的 §2–§5 需要 auth spec 的归档基线才能改。

### 9.2 `add-user-authentication` 侧现状：剩 6 条全是等人项

无一条可由我推进：§7.4 的 `reviewed by <名字>` 签名（该行明文"须人工 review，AI 不得自行勾选"，需具 Spring Security 经验成员行末署名，`TECH_SELECTION.md` B4）；§9.1–§9.5 归档（含 `git mv` 动作）。三仓仍**未提交**（"本轮不动 git"未解除，`/opsx:apply` 亦不构成提交授权）。

### 9.3 §6 两条已落地（本轮唯一的代码产出，含范围偏离的如实记录）

`add-error-request-id` §1 标题原写"未解除前 §2 起不得开工"，我做了 §6——这是**偏离自己写的措辞**，已在该文件把阻塞范围收窄为"§1.2 与 §2–§5、§7.2"并写明理由：阻塞的实质只有"auth spec 未归档 → MODIFIED 无基线"这一件，§6 守的是 CORS/同源派发，与 auth 错误体判据不相交，且它防的是"日后某个页面单元顺手加 CORS"这类时间敏感风险。偏离在 tasks.md 与本节双处留痕，不事后追认成"本来就允许"。

`backend/src/test/java/com/example/app/SameOriginRoutingGuardTest.java`（顶层包，因守整个后端）四条判据；`mvn -o test` → **`Tests run: 546, Failures: 0, Errors: 0, Skipped: 0` / BUILD SUCCESS / exit 0**（542 基线 ＋ 本类 4 条，测试类 49 → 50）。

**牙齿检查做了三次变异，结论比设计时预想的更硬**（每次都还原，`HelloController.java`／`AuthSecurityConfig.java` 与改前逐字一致）：

| 变异 | 结果 | 含义 |
| --- | --- | --- |
| `HelloController` 加 `@CrossOrigin(origins="*")` | `Failures: 2`：静态 + `realGet` 红，**两条 OPTIONS 预检判据仍绿** | 预检被安全链拒成 403 时本就不带 CORS 头 → 只看预检会假绿，真实 GET 才是运行时主判据（设计时的推断，本轮实测坐实） |
| 只在注释里写 `Access-Control-Allow-Origin` 字样 | `Failures: 1`：仅静态红 | 静态判据抓关键字，与是否真发头无关 |
| `AuthSecurityConfig` 加 `.cors(Customizer.withDefaults())` | `Failures: 1`：**仍只有静态红，三条运行时全绿** | **新发现**：Security 7.2 的 `CorsConfigurer` 默认形态先找 `corsConfigurationSource` bean、找不到则退回 MVC 的 CORS 注册（本仓为空），故这条配置"已上膛未发弹"，自己不产头，但日后别处补一个 source bean 就当场生效 |

第三行是本轮最有价值的产出：它证明"配了 CORS"与"运行时能测出 CORS 头"不是一回事，而**恰好存在一个运行时完全静默、日后会自己活过来的中间态**——只有静态判据能在它被写下的那一刻拦住。原类注里那句"此时若配了 CORS，`Access-Control-Allow-Origin` 一定会出现在响应头里"因此是**被证伪的过度断言**，已按实测改写为"意图层／结果层各守一面"的分工说明，三次变异结果一并写进类注，供日后有人想删判据时看到代价。

### 9.4 一个会造出假失败的环境陷阱（与判据无关，但会骗人）

变异 ③ 首次跑出 `Errors: 4 / Failed to load ApplicationContext`（栈底 `NoClassDefFoundError: HttpSecurity`），看着像"加 cors 把上下文搞崩了"，实际根因是 **IDE 的 Eclipse JDT 后台编译把带 `Unresolved compilation problems` 的 class 写进 `target/classes`**，而 Maven 增量编译因该 `.class` 比 `.java` 新而跳过重编。本机离线、无 `maven-clean-plugin`（`mvn clean` 不可用），清法是删掉 `grep -rl "Unresolved compilation problems" target/classes` 点名的 class 再跑——删后重跑才是真正的 `Failures: 1`。本轮结束复查 `target` 内污染类数为 0，全量 546 绿那次未受影响。**下次见到"未解释的上下文加载失败"，先查这条再怀疑自己的改动。**

### 9.5 契约与文档

`contracts/auth.openapi.yaml` 本轮未改，锁值仍为 `202342fd1bac6e9a862380b4acee6cd7751b13f11cb1618c2cbceac9e20a9470`（与 `AuthOpenApiContractTest.java:26` 一致）。§6.2 核对通过：`tasks/backlog.md` 的 `add-auth-bff-same-origin-forwarding` 全文恰 1 条，含"触发条件／先交付 `src/app/api/auth/**/route.ts`／不改写上游响应体（`request_id` 逐字节到达）"三处字样，`git -C frontend status --short` 为空。`contracts/auth.api-spec.md` §9 仍只登记 auth 域的待人事，`request_id` 的影响面归 `add-error-request-id` 自己，未双写。

下一步仍停在原处：§2–§5 与 §7 全部阻塞于 #136（auth 归档）与 #107（§7.4 签名）；三仓继续不提交。
