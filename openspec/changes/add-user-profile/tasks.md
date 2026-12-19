# Tasks — add-user-profile

状态：propose，未开始实施。排序遵循 `AGENTS.md` 规则 3：§1 是失败测试，必须先实跑看到它红并记下红的理由，才允许进 §2 的实现。§0 含两道人工裁决闸口，未裁决不得进入写页面阶段。

## §0 前置与裁决闸口

- [ ] 0.1 采集实施前基线（未改 `src/` 时）：`mvn -B -f backend/pom.xml test` 通过数、`cd frontend && npm test` 通过数、`npx openspec validate --all --strict` 的 passed/failed 数；在册既有失败**三条**，实测 `npx openspec validate --all --strict` 于本变更入台账后为 Totals: 29 passed, 3 failed / 32 items：`spec/task` 的 `requirements[0]` 与 `spec/toolchain` 的 `requirements[2]` 长文本告警，以及 `change/add-spots-list-page` 的 "Change must have at least one delta"（该目录未跟踪、与本三链无关）。逐字留档供收尾比对。本变更入台账后 items 总数 +1，三条既有失败保持原样。
- [ ] 0.2 复核规格改动面判定，分两半做、结论不同：（a）`openspec/specs/posts/spec.md` 的 11 条与 `openspec/specs/typed-response-surface/spec.md` 的 6 条逐条比对，确认不触发 MODIFIED（依据：不新增不改动 `PostView`/`UserPublic` 的任何键，只在独立能力面上新增端点）；（b）`openspec/specs/homepage-site-chrome/spec.md` **确认触发 MODIFIED**——该 Requirement 正文把顶栏内容闭合计为四类（品牌标识、导航项、AI 入口 CTA、移动端菜单按钮），账号区是第五类，须按 `openspec/AGENTS.md:45` 规则 5 整段替换，delta 见本目录 `specs/homepage-site-chrome/spec.md`。归档序 MUST 为 A → B：B 链的顶栏 delta 是在 A 链归档后的文本上二次整段替换，反序会互相覆盖。
- [ ] 0.3 核对双引擎可移植性前提：读 `V1`/`V2`/`V10` 三份迁移头注，逐条确认沿用 `DATETIME(3) + CURRENT_TIMESTAMP(3)`、独立 `CREATE INDEX`、省略 `ENGINE`/`CHARSET`、不用 `TIMESTAMP`、不用 CHECK 与生成列、`TEXT` 默认值写 `DEFAULT ('')`。确认本迁移唯一的外键关系走应用层。
- [ ] 0.4 **裁决闸口一（阻塞 §4）**：SSR 认身方案甲/乙（design D-7）。甲=M0 落 httpOnly cookie 或 BFF 从 cookie 搬 `authorization`，首屏 RSC 直出；乙=SSR 直出骨架 + 客户端取数，须额外新增一条 polite 播报判据。把结论写进本文件与 `tasks/sessions/` 检查点。**未裁决则按乙实施并明确登记该判据为乙方案专属。**
- [ ] 0.5 **裁决闸口二（阻塞 §3 写侧条目）**：并发编辑语义（design D-8，建议「最后写赢」）与 `aria-describedby` 本次是否落地（design D-9，建议落）。连同上一轮三项产品级前置（品牌 TripCopilot/WanderChina、后端中文 detail 与前端英文 UI 的分工、`CurrentUser` 族上移方式）一并请人裁决并留档。
- [ ] 0.6 立 `context/decisions/0014-*.md`（模板 `context/decisions/0000-template.md`）：nickname/handle 双层公开身份，含 rename 的可观察后果（内容快照冻结、人名不冻结，见 design D-13 其 2）。

## §1 先写失败测试（RED）

- [ ] 1.1 迁移层 schema 测试（照 `PostSchemaMigrationTest` 在 H2 `MODE=MySQL` 实测）：四表可建；`user_profile.user_id` 对同一用户第二次插入抛重复键；`uk_user_profile_handle` 对重复 handle 抛重复键；`user_interest` 复合主键幂等；`nickname_change_log` 可插入指名回读；`interest_tag` 种子插入行数在 24–36 之间且二级标签都有 `parent_id`。**同时真跑一次 MySQL 侧**；实例不可用则照 `tasks/sessions/` 既有做法登记「仅 H2 实测」，MUST NOT 声称双向已验。
- [ ] 1.2 资料 HTTP 测试 `ProfileHttpTest`（`@SpringBootTest(RANDOM_PORT)` + JDK `HttpClient`，沿用 `PostApiHttpTest` 的 `send()` 范式：头为 null 时不发该头）。判据覆盖：匿名 `GET /api/me/profile` 401 且体键序 `["error","detail"]`；合法凭据 200 且 `ProfileView` 键集逐字钉死；`PUT /api/me/profile` 200 返回新全集；昵称 2/24 码点边界与 emoji 码点口径；`PUT /api/me/handle` 冲突 409 且 `error` 逐字 `HANDLE_TAKEN`、大写归一判重、形态非法 400 且 `errors` 至多一键；`PUT /api/me/interests` 幂等与超限（单次 ≤5、总量 ≤10）；改名超频 429 且带 `Retry-After`；`GET /api/users/{handle}` 匿名 200、`ProfilePublicView` 键集不含私密字段且可空键在场、不存在 404 且体为 `{error, handle}`（回显截断 64 码点）。
- [ ] 1.3 公开端点放行判据：一条匿名 `GET /api/users/{handle}` 期望 200 的 HTTP 测试，专抓安全链漏放行（漏写表现为空体 403）。
- [ ] 1.4 端口化测试：`CurrentUserReaderTest` 锁住五种凭据成因合流为「不可用」且只有一处定义；`ProfileServiceTest` 用仓内内存假仓储范式（照 `post` 域 `InMemoryPosts`）覆盖降级链三级、rename 频率窗口、handle 归一、兴趣整批替换。
- [ ] 1.5 守卫登记：`ResponseSurfaceArchitectureTest.ALLOWED_BY_PACKAGE` 增 `com.example.app.userprofile` 出参、`FORBIDDEN` 增域对象；MUST NOT 动任何「豁免面恰为 N 件」断言与 `NESTED_MAP_EXEMPTIONS`。
- [ ] 1.6 归一层测试先红：`notice-normalize` 新增用例——409 `HANDLE_TAKEN` → 字段级档并定位 `handle`；401 → 身份分支而非目录档；空体 403 → 通用失败 + 断言实现侧记录日志；Spring 五键默认体 → 通用失败且不解析；`PROFILE_CONTRACT_CODES` 与 `contracts/user-profile.openapi.yaml` 枚举的差集测试（照 R15 手法，MUST NOT 手抄第二份码表）。
- [ ] 1.7 前端组件测试先红（`npm test -- profile` 并留档）：未登录分支断言呈现门禁且**不发**私有请求、首帧不闪门禁；链路不通分支断言 `backend_unavailable` 而非门禁（**这条是本单元最容易漏的假达标点**，`components/posts/engagement-failure.ts` 文件头注释记着同类缺陷）；空态分支断言邀请语气文案且排序/哨兵/分页控件随空集合缺席；部分缺失分支断言整段缺席与计数不补 0；写侧分支断言提交中禁用与 label 切换、400 只标 `aria-invalid` 且 `aria-describedby` 指向 `notice-for-<field>`、502 保留输入、成功无提示。
- [ ] 1.8 实跑并贴出 §1.1–§1.7 全部失败输出与失败原因（预期是新增类型不存在导致 test 源编译失败 + 断言不符）。未记录不得进 §2。

## §2 契约先行

- [ ] 2.1 新增 `contracts/user-profile.openapi.yaml`：3.0.3、`additionalProperties: false`、复用 `components.securitySchemes.bearerAuth`（`contracts/auth.openapi.yaml:400-405`）与 `components.responses.Error`（`:588-651`）；六条端点的状态码按规格（401/400/404/409/429/200/204）与 `ProfileIssue` 枚举一一对应。
- [ ] 2.2 同批登记 `contracts/contract.lock` 与 `ProfileOpenApiContractTest.LOCKED_SHA256`，跑 `make contract-check` 至绿，再 `make contract-doc` 重生成 `contracts/index.md`（唯一写盘路径，不跑则总览守卫判红）。

## §3 迁移与后端实现（GREEN）

- [ ] 3.1 新增 `backend/src/main/resources/db/migration/V11__user_profile.sql`：`user_profile`（`user_id` 主键、`nickname VARCHAR(24)`、`handle VARCHAR(15)`、`bio VARCHAR(200)`、`avatar_key VARCHAR(128)` 可空、两个时间列）+ `CREATE UNIQUE INDEX uk_user_profile_handle`；`interest_tag(id, parent_id, sort, name)` + 种子；`user_interest(user_id, tag_id)` 复合主键；`nickname_change_log(user_id, old_value, new_value, occurred_at)`。头注逐条写明无外键（`user_account` 所有权不在本域）、无 CHECK（频率与形态走应用层）、handle 唯一而 nickname 不唯一的理由并引 ADR-0014。
- [ ] 3.2 认人下移：新增 `CurrentUserReader` 端口与实现，把凭据抽取逻辑从 `post/CurrentUserArgumentResolver.java` 提到跨域位置，`post` 域改为消费端口；在既有那个 `WebMvcConfigurer` bean 内完成装配（MUST NOT 新建第二个 config）。跑 `PostCurrentUserHttpTest` 与 `OptionalCurrentUserArgumentResolverTest` 确认 post 域零回归。
- [ ] 3.3 新增 `userprofile` 包：`ProfileIssue`（各常量带 status + detail，429 常量走 `carriesRetryAfter()` 一致性断言口径）、`ProfileRules`（码点口径）、实体与 `JdbcUserProfileRepository`、`ProfileService`（降级链单点、频率窗口、handle 归一）、`ProfileViews`（两份具名 record）、`ProfileController`、`ProfileApiAdvice`（MUST 自带，否则未覆盖路径吐 Spring 默认五键体）、`ProfileConfig`。
- [ ] 3.4 `AuthSecurityConfig` 补 `/api/users/**` 匿名放行行；复核该行仍在 `anyRequest().authenticated()` 之前，且 MUST NOT 引入任何 CORS 配置（`SameOriginRoutingGuardTest` 双向钉死）。

## §4 前端单源、取数层与归一

- [ ] 4.1 `content/profile.ts`：`ProfileView`/`ProfilePublicView` zod schema（按 design D-10 分配 `.nullish()`/`.nullable()`）、`normalizeProfile`/`normalizeProfileSummaries`（逐项 `safeParse` + 按 id 去重 + `dropped` 计数走 `console.warn`）、列表容器类串常量（提到 content 层并逐档断言，照 `RANKING_LIST_CLASS` 手法）。
- [ ] 4.2 `content/profile-copy.ts`：门禁三句、保存两态标签、收藏与兴趣空态、`handleMissingHint`、`publicListEmpty`、`handleThrottle`、三条 helper 文案；「我的帖子」空态与列表加载播报**复用** `POSTS_COPY.list.*`，MUST NOT 新写同值第二出处。文案过 `WORD_BUDGET`（12/20/6）与禁用词表，全站不道歉、不出现 SCREAMING_SNAKE/尖括号/HTTP 状态数字。
- [ ] 4.3 `lib/api/profile.ts` 薄 BFF 同源取数（不重复设超时，超时口径单点在 `lib/bff-forward.ts:23`；新增 `app/api/me/profile/route.ts` 等转发 handler，上游状态码与体逐字节透传）+ `components/profile/profile-failure.ts`（与 `engagement-failure.ts` 同构：`failureOf` 统一 `'status' in result` 分岔、`unreadable` 处理 2xx 读不懂、空体 403 打日志）。
- [ ] 4.4 `components/profile/profile-avatar.tsx`：复用 `avatarSeed`；把 `AVATAR_CLASS` 从 `components/posts/comment-item.tsx:21` 提到 `content/` 层常量并**同批改评论件引用**（不留第二份同值类串），预留 `data-avatar="initial"` 单态锚点。

## §5 三张页面

- [ ] 5.1 路由登记：`lib/routes.ts` 增 `ME`、`PROFILE_EDIT` 进 `ROUTES` 与 `Route` 联合，导出 `PROFILE_HANDLE_PREFIX = '/u'` 与 href 拼接函数（`/u/{handle}` 按 D-12 不进联合）；新建 `app/(account)/not-found.tsx`（照 `(posts)/not-found.tsx`）。
- [ ] 5.2 `/me`：五个独立仲裁区块（身份卡、统计位、兴趣标签、我的帖子、我的收藏）。骨架复用 `HomeBlockSkeleton` 且**定高显式给值：资料卡 132、单列列表 280**；尾部续拉 3 张定高骨架插在 `<ol>` 内（返回 Fragment，多一层壳会让 `ol > [data-skeleton]` 判据失效），播报由承载列表出且只出一条；空态用中性底色 `bg-muted/50 border-border/60`，与失败态 `border-destructive/40 bg-destructive/10` 一眼可分；区块骨架 `announce={false}`。
- [ ] 5.3 `/u/[handle]`：RSC `notFound()` 走域内 404；未登录照常读；访客未登录时只有动作行给门禁文案（本单元**不渲染**发消息入口）；他人集合为空只留一行 `text-sm text-muted-foreground`（大卡片是错位的）。
- [ ] 5.4 `/me/edit`：初值由 RSC 直出（照 `posts-list.tsx:31` 的 `selfBaseUrl()` 回连模式），避免「骨架表单 → 填充」二次跳动与 placeholder 被误读为已有值；昵称与 handle 两个独立动作、失败互相独立；400/409/429 三条失败通路**同批交付**（缺一即出现「有按钮但没有对应失败态」的假达标）；量控参数越界不得渲染成「暂无数据」。
- [ ] 5.5 明令不引入：`loading.tsx`、`error.tsx`、ErrorBoundary、toast、spinner、进度条、成功提示、undo 条、新的 `.fx-*` 动效类、私造的 warning/success 色彩档。正文色只取 `text-ink/ink-muted/ink-faint/foreground/muted-foreground` 与 `brand-ink-*`（装饰级 `brand-*` 对浅底仅 2.9:1，不作正文）；禁用只有 `disabled:opacity-50`；可点控件 `min-h-11`。

- [ ] 5.6 顶栏账号区（`components/site-chrome/site-header.tsx:91-119` CTA 位旁）：这是本变更唯一的对既有规格的修改，判据以 `specs/homepage-site-chrome/spec.md` 的 5 个 Scenario 为准。四条实现口径：（1）href 由 `ROUTES.ME` 派生、登录入口由既有 `loginHref()` 派生，MUST NOT 再写字面量 `/me`（`ROUTES` 是全站唯一路径源）；（2）可点控件 `min-h-11`，与现有 CTA 同高，登录前后顶栏高度零变化；（3）首帧给等高占位（与已登录态同宽），避免「登录」文案在凭据解析后闪成头像；（4）390px 视口下顶栏零横向溢出，账号区在移动端菜单收起时仍可见。反向自检：MUST NOT 在解析期为空时整块隐藏入口（隐藏等于「未登录用户找不到登录入口」），也不得为省一次请求把入口做成客户端渲染导致首帧缺失。

## §6 验证与收尾

- [ ] 6.1 `make verify` 全绿（lint + typecheck + test），贴出后端与前端的通过数，与 §0.1 基线逐项比对；既有 posts 与认证 wire 断言 MUST 零修改全绿（`git diff` 或 mtime 取证）。
- [ ] 6.2 逐 Scenario 建证据表（本目录两份 delta 合计 13 条 Requirement、40 个 Scenario：`user-profile` 12 条 / 35，`homepage-site-chrome` 1 条 / 5），每条写「判据 → 测试文件与用例名 → 实测输出」。两处必须新增、不可复用既有判据：`aria-describedby` 字段关联（生产首例）、客户端自动取数失败走 polite 而非 alert（含两个反向自检：不得写成合取、不得把 alert 用在无用户动作的失败上）。
- [ ] 6.3 若涉及运行态证据：显式声明 `E2E_TOPOLOGY=full|frontend-only` 后跑 `make e2e`（缺声明即 skip 是在册的「双向假达标」教训）；e2e 只跑用例不起服务，需先 `make dev-up`、结束 `make dev-down`。
- [ ] 6.4 `make healthcheck` 须 0 WARN 0 FAIL；`npx openspec validate add-user-profile --strict` 通过。
- [ ] 6.5 登记移交项：SSR 认身裁决结论、`api-conventions.md` §2「没有分页」待按实现真值校正、暗色挂载点接通后须把新增状态色对登记进 `contrast.test.mjs` 的在册色对清单（未登记的组合不会被自动覆盖）、登录闭环未交付导致「已登录态在真实浏览器不可观测」的诚实登记（backlog）。写 `tasks/sessions/` 检查点。
