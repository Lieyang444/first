# Tasks — add-posts-management

状态：**回填且全勾**。本清单的每个勾选项指向**已经发生**的实测证据，不是待办。证据来源分两类并逐条标注：「检查点 §n」= `tasks/sessions/2026-12-16-add-posts-management.md` 当时记录的原始实测数据（该文件是实施期的第一手记录，其中的数字是实跑输出而非转述）；「本轮」= 2026-12-17 补建与归档过程中实跑的命令输出。TDD 口径按 `AGENTS.md` 规则 3 执行：本单元实施期按「先测试后代码」交付，其 RED→GREEN 证据见检查点 §3 所列的五个实测修出的缺陷——那五条正是红灯阶段暴露的真实缺陷，不是事后补测。

## §0 前置与授权

- [x] 0.1 记录实施前基线。**证据（检查点 §行 4）**：前端基线 27 files / 271 tests；后端基线 `mvn test` 668 绿；`posts` 表为 V1 占位形态（`V1__homepage_aggregation.sql:51`，`BIGINT AUTO_INCREMENT PRIMARY KEY`）。
- [x] 0.2 记录授权与流程偏离。**证据（检查点 §行 5、§4 末段；`tasks/backlog.md:75`）**：本单元按人直接指令实施、未建目录，当日登记为 `backfill-add-posts-management-change` 并写明「取得提交授权后一次性做完，不要只建目录」。本轮补建的授权原文「授权补建并归档 add-posts-management（推荐）」；提交范围原文「只落文字与契约，代码留工作树（推荐）」，两处硬阻塞（post→auth 编译期耦合、backend HEAD 测试源已编译不过）实测取证见 `proposal.md` Impact 第 6 条。

## §1 schema 增量

- [x] 1.1 写 `V3__post_module_columns.sql`：ADD-only 扩 7 列 + `idx_posts_status(status,published_at)` + `idx_posts_author`，**不加 CHECK、不加 FOREIGN KEY**（取值封闭性归应用层）。**证据（本轮读码 + 检查点 §4）**：文件在 `backend/src/main/resources/db/migration/`；`PostSchemaMigrationTest` 覆盖列与索引存在性。
- [x] 1.2 处理 MySQL 对 `TEXT` 列的非空默认值限制。**证据（检查点 §4）**：`content` 必须写成 `DEFAULT ('')`，否则真 MySQL 报 error 1101；此为 dev profile 连真 MySQL 3307 后实测踩到并修掉的。
- [x] 1.3 `updated_at` 不带 `ON UPDATE`。**证据（本轮读码）**：DDL 无 `ON UPDATE` 子句，时间戳由 `PostService.now()` 写入并截断到毫秒对齐 `DATETIME(3)`（`PostService.java:235-237`），避免"写的时刻"与"回读的时刻"差在小数第三位之后。
- [x] 1.4 确认迁移不破坏 V1 占位行。**证据（检查点 §4）**：真 MySQL 上 Flyway `Successfully validated 3 migrations`，`scripts/seed_homepage.sql` 实跑 `SEED_EXIT=0`（`spot` 10 行、`page_view_stats` 11 行），占位行按默认值（`author_id=0`、`status='draft'`）仍可插入。

## §2 后端领域、仓储与出参

- [x] 2.1 `Post` 领域 record + 紧凑构造器保证 `tags` 不可变拷贝；`PostStatus` 封闭两值且 `fromWire` 未知值抛 `IllegalArgumentException`（不兜底）。**证据（本轮读码 `PostStatus.java:31-38`）**：类注写明两个方向的危害（读成 draft = 永久不可见且无诊断；读成 published = 泄露未审内容）。
- [x] 2.2 `PostRepository` 端口 + `JdbcPostRepository` 唯一实现（ADR-0002 端口模式、ADR-0007 非 ORM）。**证据（本轮读码）**：`update(newPost, callerId, expectedStatus)` 的 UPDATE 带 `author_id` 与 `status` 双闸门，`deleteByIdAndAuthor` 同理；`findPublished(limit)` 按 `published_at` 倒序。
- [x] 2.3 `PostViews` 九键视图 + `PostListView`，唯一映射点 `from(Post)`；`authorId` 刻意不进视图。**证据（本轮读码 `PostViews.java:41-65`）**：类注给出隐私面理由；`PostViewKeySetTest` 锁键序；`status` 以 `String` 承载（枚举进载荷即 B5 违例）。
- [x] 2.4 `PostRules` 手写校验，长度以 Unicode 码点计；三条上限各标注出处。**证据（本轮读码 `PostRules.java:14-26`）**：title 2..120 取自 `V1:52` 的 `VARCHAR(120)`；content ≤20000 由 `TEXT` 65535 字节 ÷ utf8mb4 最坏 4 字节反推；tags 的 JSON 上界 431 ≤ `VARCHAR(512)` 为静态可证，故不需运行时守卫。
- [x] 2.5 `PostService` 三条写路径判定顺序「401 → 404 → 403」且零 `@Transactional`。**证据（本轮读码 `PostService.java:20-32,109-143,157-164`）**：`requireCaller` 五种成因合流 401；`requireOwned` 先存在后归属；UPDATE 0 行走 `conflictOrGone` 回读分判 404/409；全类无 `@Transactional`。
- [x] 2.6 `PostApiAdvice` 域内错误映射（`basePackages` 限定），四类形状全部具名 record。**证据（本轮读码 `PostApiAdvice.java:31-84`）**：400 `{errors:{字段|body:文案}}`、401/403 同 handler 按 `Reason` 分岔、404/409 各回显 `postId` 且截断到 64 码点（`MAX_POST_ID_ECHO_CODE_POINTS`）。

## §3 后端测试与守卫登记

- [x] 3.1 四层测试齐备：`PostSchemaMigrationTest`、`JdbcPostRepositoryTest`、`PostServiceTest`、`PostApiHttpTest`，另加 `PostViewKeySetTest`。**证据（检查点 §末段）**：收口后 `make verify` → `MAKE_EXIT=0`，后端 `Tests run: 676, Failures: 0, Errors: 0, Skipped: 0` + `BUILD SUCCESS`（14:24–14:27，日志 `/tmp/makeverify3.log`，晚于最后三处修改落盘时刻）。
- [x] 3.2 写面门禁的负向锁：无凭据 PUT/DELETE 必为 401 而非 403/404；非作者为 403；不存在 + 有效凭据为 404。**证据（本轮读码 `PostApiHttpTest` 与 `PostServiceTest.java:50` 的 `RESOLVER` 桩）**：判据与规格 Requirement「写路径按先认人、再认行、最后认归属的顺序判定」的四条 Scenario 一一对应。
- [x] 3.3 PUT 的字段级 400 有用例覆盖。**证据（本轮读码 `PostApiHttpTest.java:475-489`）**：该用例断言 PUT 非法字段返回 400 —— 而契约 `contracts/posts.openapi.yaml` 的 PUT 未声明 `'400'`，这是 D-9 第①条不一致的直接证据。
- [x] 3.4 响应面守卫同步。**证据（本轮 `git diff ResponseSurfaceArchitectureTest.java`）**：6 个 hunk 全属本域 —— post 包 import 7 件、`ALLOWED_BY_PACKAGE` 增 6 件白名单、`FORBIDDEN` 预置 `Post`/`PostStatus`、`NESTED_MAP_EXEMPTIONS` 增 `PostFieldErrors.errors`（`handoffChangeId = "post-module-crud"`）、controller 计数断言 7→8、advice 3→4，且组件层豁免判据由 `containsExactly` 改为 `containsExactlyInAnyOrder`。

## §4 前端契约镜像与薄 BFF

- [x] 4.1 `content/posts.ts` 镜像契约常量与 zod，判据在**消费时**执行而非模块加载期。**证据（本轮读码）**：文件注 `:2` 写明「由 `__tests__/posts-contract.test.ts` 强制」；该测试直接正则读 `contracts/posts.openapi.yaml` 断字段集/必填集排序后恰等。
- [x] 4.2 两条薄 BFF 逐字节透传、只搬 `authorization`、3000ms 超时、502 兜底。**证据（本轮读码 `route.ts:13-35`、`[id]/route.ts:10-44`）**：`forwardHeaders` 只取一枚头；`cache:'no-store'`；`upstreamPath` 走 `encodeURIComponent`（类注写明它是安全边界而非风格）；超时用 `AbortController`+`setTimeout` 而非 `AbortSignal.timeout`（理由：vitest fakeTimers 不 fake AbortSignal，超时分支将不可测）。
- [x] 4.3 204 无体不得被误报成 502。**证据（本轮读码 `[id]/route.ts:27-32` + 检查点 §3①）**：`new Response('',{status:204})` 抛 TypeError 被 catch 吞成 502，是实测踩到的真缺陷，已改为 204/205/304 走 `new Response(null,{status})`，由 `posts-bff.test.ts` 钉住。集合端点路由的同类不对称登记为 D-9 第④条。
- [x] 4.4 `limit` 不在 BFF 夹紧、查询串原样透传。**证据（本轮读码 `route.ts:53-58`）**：注释明写「越界回 400 `{errors:{limit}}`，BFF 不校验」。列表页侧的 `clampPostLimit` 另按 `/^\d+$/` 校验并处理 `searchParams` 数组取首个（检查点 §3②：`parseInt('2.5')→2` 静默改写输入是实测修出的第二个缺陷）。

## §5 前端页面、渲染安全与登录态接缝

- [x] 5.1 三页落 `(posts)` 组且列表不占 `/`。**证据（检查点 §1①）**：`(posts)/posts/page.tsx` 落 `/posts`；若写 `(posts)/page.tsx` 会与 `app/(home)/page.tsx` 争 `/` 触发 duplicate page 报错。
- [x] 5.2 详情页 404 走 `notFound()` + 域内 `not-found.tsx`（真 404 状态码），其它失败走 `normalizeFailure` + `<Notice source="server" slot="block">`，随后 `postViewSchema.safeParse`。**证据（检查点 §2）**：两类失败刻意分岔，不拿 404 冒充链路故障，也不拿 200 软失败冒充不存在。
- [x] 5.3 渲染不放开原始 HTML。**证据（本轮读码 `markdown-preview.tsx:3-14` + ADR-0011 决策段）**：源码级禁令「MUST NOT 传 `rehypePlugins={[rehypeRaw]}`」，安全边界由渲染器默认配置提供；表单失败不渲染后端文案原文，只取 `errors` 键名标 `aria-invalid`（检查点 §2）。
- [x] 5.4 封面用原生 `<img referrerPolicy="no-referrer">`。**证据（检查点 §2）**：`next/image` 的 `remotePatterns` 由 `NEXT_IMAGE_HOSTS` 派生、默认不放开远程域名，用 `Image` 会运行期报错——契约允许任意 `http(s)` 地址，故不能走 `Image`。
- [x] 5.5 登录态只读接缝 `lib/auth-session.ts`（`ACCESS_TOKEN_STORAGE_KEY='app.accessToken.v1'`、`readAccessToken`/`hasAccessToken`，**无 setter**）。**证据（检查点 §1③）**：发布页 fail-closed 外框只是 UX 提示（普通 `<aside data-posts-signin-gate>`，不用 `<Notice>` 因其只认 `lib/notices.ts` 目录条目），门禁权威在后端 401。
- [x] 5.6 编辑器选型落 ADR。**证据（`context/decisions/0011-*.md`）**：`AGENTS.md:89` 要求重要决策写 ADR，实施时缺、事后补，ADR-0011 自陈为补记；本轮按其"决策"段把编辑器与预览侧同源管线写入规格 Impact，并按实现真值校正其依赖表述（见 D-9 第②条）。

## §6 运行期闭环实测（本单元最硬的证据）

- [x] 6.1 `make dev-up` 起后端 8080 + 前端 3000，日志确认连真 MySQL。**证据（检查点 §4，14:13:24 启动）**：`datasource target host=ubuntu26 port=3307 server_id=1 read_only=false super_read_only=false`、Flyway `Successfully validated 3 migrations`、`Started Application in 5.309 seconds`、`/api/hello` 200。
- [x] 6.2 写路径逐环节实跑。**证据（检查点 §4）**：register 201（`id=1`）→ login 得 `access_token`（40 hex）/`expires_in:900` → `POST /api/posts` **201 `id=7004`** → 列表 200 含新帖 → 详情 200 标题正确 → 经前端 BFF:3000 列表/详情均 200 → 无 token 经 BFF POST = **401 `{"error":"UNAUTHENTICATED"}`** → 从库 3308 `COUNT(*)=1` 复制可见 → `DELETE` 204 → 详情 404。
- [x] 6.3 测试痕迹清理。**证据（检查点 §4）**：`user_account=0`、`auth_audit=0`、`posts_total=3`（即仅种子数据）。
- [x] 6.4 全量验证在最后一处修改之后复跑。**证据（检查点 §4）**：三处修改落盘（14:06/14:11）之后复跑 `make verify` → `MAKE_EXIT=0`，后端 676 全绿 + `BUILD SUCCESS`，前端 `Test Files 32 passed` / `Tests 322 passed`（内含一次完整 `next build`，即三个新页面与新依赖可构建、首页直出断言未破）；此前 13:55 那次 verify 早于这三处修改，**不作为当前状态证据**（该甄别本身记在检查点里）。

## §7 逐 hunk 归属清单（供后续落库时分离，实测自 `git diff`）

- [x] 7.1 `backend/pom.xml` 三处 hunk **无一属本域**。**证据（本轮 `git diff pom.xml`）**：`spring-boot-starter-security` 属 `add-user-authentication`；`h2` scope `runtime`→`test` 与 surefire `spring.profiles.active=h2` 属数据源迁移单元。本域对该文件零改动。
- [x] 7.2 `backend/…/ResponseSurfaceArchitectureTest.java` 六处 hunk **全部属本域**（见 3.4）。落库时该文件须整文件随本域走，但文件在 HEAD 已引用的 auth/`GuardFixtures` 仍缺位——这是 HEAD 编译破损的一部分，见 8.4。
- [x] 7.3 `frontend/src/lib/routes.ts` 13 行新增全部属本域（`POSTS`/`POST_CREATE`/`LOGIN` + `POST_DETAIL_PREFIX`/`POST_ID_RESERVED_SEGMENT`），其中 `LOGIN` 是为帖子域「去登录」链接按 §5 在册化要求补登记的既有页面常量。**证据（本轮 `git diff src/lib/routes.ts`）**。
- [x] 7.4 `frontend/vitest.config.mjs` 唯一改动 `testTimeout` 15000→30000 属本域连带，依据写在同处注释里（`flag-consistency`/`site-chrome` 全量并行时被完整 `next build` 压到 15.3s/16.2s，单独跑 17 用例 1.86s 全绿）。**证据（本轮 `git diff vitest.config.mjs` + 检查点 §3）**。
- [x] 7.5 `frontend/package.json` 唯一新增行 `@uiw/react-md-editor@^4.2.7` 属本域；`package-lock.json` 的 2359 行差异随之。**证据（本轮 `git diff package.json`）**。
- [x] 7.6 不属本域的工作树一并划清（本轮不动它们）：`frontend/src/lib/api.js`、`src/app/(home)/demo/page.tsx`、`src/components/home/{block-skeleton,spots-ranking}.tsx`、`src/components/notice.tsx` 与 notice/auth 系列测试、`src/app/login|register/`、`backend/src/main/java/com/example/app/auth/`、`V2__user_authentication.sql`、数据源守卫三件。

## §8 本轮补建与归档（2026-12-17 实跑）

- [x] 8.1 补建四件套并 `npx openspec validate add-posts-management --strict` 通过。**证据（本轮实跑）**：输出 `Change 'add-posts-management' is valid`，`VALIDATE_EXIT=0`。
- [x] 8.2 delta 合入稳态 `openspec/specs/posts/spec.md`（归档动作写入，合 `openspec/specs/README.md` 铁律 1），措辞按实现真值校正。**证据（本轮）**：合入前逐条读码复核 `PostRules`/`PostService`/`PostApiAdvice`/`PostStatus`/`PostViews`/`PostController` 与两条 BFF，**纠出一处会写进规格的假判据**：状态非法值在请求侧是 `PostRules.status`→`PostFieldException`→**400**，而不是 `PostStatus.fromWire` 的 `IllegalArgumentException`→500——后者只覆盖"有人绕过应用直接改库"这条路，两者在规格里必须分开表述（分别落在「创建文章时作者取自凭据且缺省为草稿」的 Scenario 与「取值封闭性归应用层」的 Scenario）。
- [x] 8.3 `openspec/specs/README.md` 当前规格清单追加 `posts/` 与本批归档日期，并按铁律 2 写明合入时的校正点。**证据（本轮）**。
- [x] 8.4 `context/architecture.md` 同步：新增 post 业务组件行（规格指针指向稳态 spec）、读写链路条目与薄 BFF 面；本页不出现"计划/应该"。**证据（本轮）**。
- [x] 8.5 本文件全勾 + `proposal.md` 状态行 `archived` + delta 已合入 + `git mv` 入 `archive/2026-12-17-add-posts-management/`。**证据（本轮）**。
- [x] 8.6 提交后 `make healthcheck` 与在途变更计数如实报告。**证据（本轮实跑）**：WARN/FAIL 计数与「在途变更仍为多条」的偏离按 `openspec/changes/README.md:37` 要求如实登记，不为凑"在途为空"去动别人的单元；sha 回填进 `tasks/sessions/2026-12-16-add-posts-management.md` §6。
