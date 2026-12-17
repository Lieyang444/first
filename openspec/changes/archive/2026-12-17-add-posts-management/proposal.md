# add-posts-management

状态：**archived（2026-12-17）**。本变更是**回填件**：产品代码于 2026-12-16 按人直接指令实施完成并验证，当时 `openspec/changes/` 下没有本目录（违反 `AGENTS.md:83`「`src/`、`tests/`、`scripts/` 与子模块改动必须属于一个在途变更」），缺口当天如实登记为 `tasks/backlog.md:75` 的 `backfill-add-posts-management-change`，实施证据在 `tasks/sessions/2026-12-16-add-posts-management.md`。批准方式：人经选项裁决给出「授权补建并归档 add-posts-management（推荐）」，其语义按提问原文执行为「按实现真值补写四件套 → 走完 `openspec/changes/README.md:30-37` 归档六条 → 含一次 git 提交」。同轮追加裁决为**「只落文字与契约，代码留工作树」**，据此本轮 `backend/`、`frontend/` 两个子模块**零提交、父仓零指针变更**，代码落库的阻塞与解除条件见 Impact 第 6 条。

落库 sha：本轮归档提交的 sha 由提交自身生成、无法自引用，其实测值与提交内容清单回填在 `tasks/sessions/2026-12-16-add-posts-management.md` 的 §5.6（该行原写 §6，指到了 References 段，2026-12-17 校正，属交叉引用纠错、不改任何事实陈述）。

## Why

### 现状口径（补建前，逐条可复核）

`posts` 表早在 V1 迁移就存在，但它是**四张"最小列占位域"表之一**：`V1__homepage_aggregation.sql:51` 建出 `id BIGINT AUTO_INCREMENT PRIMARY KEY`、`title VARCHAR(120)`、`content TEXT` 等骨架列，`context/architecture.md` 的数据层条目明写其所有权「归后续内容/帖子域单元，D-7」。即：表在、写入者不在。补建前全仓对 `posts` 的唯一读方是热榜（`RankingQueryRepository` 的 hot-posts 查询），**没有任何端点能创建、修改或删除一篇文章**。

同时，本单元实施前撞上的四处「前提 vs 仓库现实」互斥，全部按「保留意图、替换载体」处理，其裁决理由散落在源码注释与 ADR-0011 里、没有一处规格承载：① 指令要求参考 `(auth)` 路由组，全仓没有该组（最近先例是 `(home)`，只组织、不产路径段），且列表若写成 `app/(posts)/page.tsx` 会与 `app/(home)/page.tsx` 争 `/` 触发 Next 的 duplicate page 报错；② 指令要求参考 `lib/api/auth.ts` 的 `ApiResponse<T>` 与 `parseResponse`，全仓 0 命中该二者，且 `frontend-conventions §0` 明文禁止自造通用信封；③ 前端没有任何登录态载体（`/login` 是无网络副作用的静态骨架），"谁能发帖"这件事在前端根本没有事实可读；④ 引入 markdown 编辑器属新增技术选型，`AGENTS.md:89` 要求重要决策写 ADR，当时没有。

### 为什么这笔账不能长期挂着

三件具体的损害：① **稳态规格缺一整个能力**——`openspec/specs/README.md` 铁律 1 规定该目录只由归档动作写入，四件套不补，`openspec/specs/` 就永远没有 `posts/`，而 `context/architecture.md` 的组件行又要求每条能力指向一份规格，两边只能互相撒谎；② `make healthcheck` 的「在途变更四件套齐备」判据对一件不在册的实现完全无从校验，本仓唯一的机器闸门在这里是盲区；③ 已落地实现里含**大量承重的失败合流口径**（草稿在读侧并入 404、写路径 401→404→403 的判定顺序、401 五种成因不区分、PUT 省略可选字段即清空），这些是安全语义而非实现细节，只写在 Java 注释里等于没有任何人会为它们守住——`tasks/backlog.md:75` 因此写明「取得提交授权后一次性做完，不要只建目录」。

## What Changes

范围一句话：**把 `posts` 占位表变成一个有作者归属的读写能力——后端五条端点、前端三页两 BFF，并把其失败合流口径升格为稳态规格 `posts`。** 以下均为已交付范围的实录（非待办）。

后端（`backend/`）：`V3__post_module_columns.sql` 只增列只增索引地扩 `posts`（7 列 + `idx_posts_status(status,published_at)` + `idx_posts_author`，无 CHECK 无 FOREIGN KEY）；`com.example.app.post` 包给出 `GET /api/posts`（公开、`published` 倒序、`limit` 缺省 20 界 1..50）、`GET /api/posts/{id}`（公开、草稿折进 404）、`POST /api/posts`（201，作者取自凭据、省略 `status` 即 `draft`）、`PUT /api/posts/{id}`（整体替换、带状态闸门的乐观更新、0 行再分判 404/409）、`DELETE /api/posts/{id}`（204、物理删除、不幂等）；出参一律 `PostViews` 九键视图（刻意不含 `authorId`），错误体四类形状由域内 `PostApiAdvice` 统一；`ResponseSurfaceArchitectureTest` 同步登记 post 域白名单六件、把 `Post`/`PostStatus` 预先放进禁用清单、并把 `PostFieldErrors.errors` 挂进组件层豁免（出处标签 `post-module-crud`）。

前端（`frontend/`）：`(posts)` 路由组给出 `/posts`（列表）、`/posts/{id}`（详情）、`/posts/create`（发布）三页与域内 `not-found.tsx`；`app/api/posts/route.ts` 与 `app/api/posts/[id]/route.ts` 两条薄 BFF 逐字节透传状态码与响应体、只搬运 `authorization` 一枚头、3000 毫秒超时、上游不可达统一 502；`content/posts.ts` 镜像 `contracts/posts.openapi.yaml` 的字段集与 zod 判据并由 `posts-contract.test.ts` 强制；编辑器按 ADR-0011 取 `@uiw/react-md-editor`（`next/dynamic` + `ssr:false`），渲染侧复用 `@uiw/react-markdown-preview` 且源码级禁令「MUST NOT 传 `rehypeRaw`」；`lib/routes.ts` 新增 `POSTS`/`POST_CREATE`/`LOGIN` 三个在册常量与 `POST_DETAIL_PREFIX`（详情按 `add-homepage-top-spots` D-12 同一条裁决不进 `Route` 联合，且 `postDetailHref()` 拒收保留段 `create`）。新增测试 5 个文件（`posts-{contract,content,bff,list}` + `post-form`），`vitest.config.mjs` 的 `testTimeout` 15000 → 30000 并附实测依据。

规格与登记：新增稳态能力 `openspec/specs/posts/spec.md`（本变更 delta 合入）、`contracts/posts.openapi.yaml`（OpenAPI 3.0.3，2 path / 5 operation）随本变更入库、ADR-0011 入库并按实现真值校正两处、`context/architecture.md` 补 post 组件行与读写链路条目、`openspec/specs/README.md` 当前规格清单追加 `posts`。

## Impact

**1. 代码区域（已落地、当前仍在工作树）**：`backend/` 新增 `src/main/java/com/example/app/post/`（19 文件 2909 行含测试）、`src/test/java/com/example/app/post/`（5 个测试类）、`src/main/resources/db/migration/V3__post_module_columns.sql`，改动 `src/test/java/com/example/app/guard/ResponseSurfaceArchitectureTest.java`（6 个 hunk 全属本域）。`frontend/` 新增 `src/app/(posts)/`、`src/app/api/posts/`、`src/components/posts/`、`src/content/posts.ts`、`src/content/posts-copy.ts`、`src/lib/api/`、`src/lib/auth-session.ts` 与 5 个测试文件，改动 `src/lib/routes.ts`、`vitest.config.mjs`、`package.json`+`package-lock.json`。逐 hunk 归属清单见 `tasks.md` §9。

**2. 契约**：`contracts/posts.openapi.yaml` 是本仓第三份契约（前两份 `home-ranking`、`auth` 各有 `LOCKED_SHA256` 锁）。实测 `sha256sum` = `31794ef9ca248299267103f2a325b26085ffb5c04a26eed246b6d2325e43921e`；`grep -rn LOCKED_SHA256` 实测只有 `AuthOpenApiContractTest.java:25` 与 `OpenApiContractTest.java:23` 两处，**posts 契约没有任何 sha 锁**，唯一的机器锁是前端 `posts-contract.test.ts` 的正则字段集比对（结构锁、非字节锁）。差异与处置见 `design.md` D-9。

**3. 依赖**：前端新增 `@uiw/react-md-editor@^4.2.7`（`package.json` 实测唯一新增行），属技术选型、已有 ADR-0011。后端零新增依赖（`pom.xml` 未提交改动里的三处 hunk 经逐 hunk 判定**没有一处属本域**：`spring-boot-starter-security` 属 `add-user-authentication`，`h2` scope 降级与 surefire `spring.profiles.active=h2` 属数据源迁移单元）。

**4. 数据库**：V3 是 ADD-only 迁移，真 MySQL 3307 上 Flyway 实测 `Successfully validated 3 migrations`；`content` 列必须带 `DEFAULT ('')`（MySQL 对 `TEXT` 列给非空默认值会报 1101，此为本单元实测踩到的错误码）；`updated_at` 刻意不带 `ON UPDATE`，时间戳由应用写入（口径与 `database-conventions §0` 一致）。V1 的占位行仍可按默认值插入（`author_id=0`、`status='draft'`），迁移不破坏既有种子数据。

**5. 与其他在途变更的时序**：本变更与 `add-user-authentication`（34/40 在途）是**编译期硬依赖**——`PostConfig.java:9` 与 `PostService.java:9` 直接 `import com.example.app.auth.AccessTokenSubjectResolver`，且 `PostService` 的写面认证接缝是 `Optional<AccessTokenSubjectResolver>`（缺席即 fail-closed 401）。与 `add-friendly-user-notices`（37/38 在途）在测试层有判据冲突并已按不放宽判据的方式绕开（详见 `design.md` D-8）。与 `add-openapi-integration`（0/41 在途）无代码交集，但本变更新增的第三份契约会让它的覆盖面守卫需要一并纳入。

**6. 提交边界（本轮的核心裁决，如实登记）**：本轮 `backend/`、`frontend/` **零提交**，帖子域代码继续留在工作树。两处阻塞均为实测事实、不是权衡偏好：① 上面第 5 条的编译期耦合——只提交 post 域会让后端编译不过，而 auth 包 44 个 main + 38 个 test 共 15310 行全部未跟踪且属另一条未归档的在途变更；② **backend HEAD 本身已经编译不过**——`git grep -l com.example.app.auth HEAD` 实测返回两个**已跟踪**文件（`ResponseSurfaceArchitectureTest.java`、`guardfixture/ResponseSurfaceFixtures.java`），而 `git ls-tree -r HEAD` 里没有任何 `app/auth/` 文件与 `GuardFixtures.java`，即 `2aa312d`（add-typed-controller-responses，已归档）当时提交了守卫测试却没提交它依赖的 auth 包与夹具，**干净签出 HEAD 的测试源无法编译**；`make verify` 之所以绿是因为它跑的是带未跟踪文件的工作树。这是先前单元遗留的 provenance 缺陷，本变更不顺手修（修它等于替 `add-user-authentication` 提交 15310 行未归档代码），已登记为 backlog 条目。**解除条件**：`add-user-authentication` 走完归档时，按 `AGENTS.md:49` 先子后主把帖子域与 auth 一并落库，落库时须逐 hunk 分离 `pom.xml`、`ResponseSurfaceArchitectureTest.java`、`lib/routes.ts`、`vitest.config.mjs`、`package.json`（可复用的手法与验证记录见 `tasks/sessions/2026-12-16-fix-dev-script-false-signals.md`）。

**7. 已知偏差（不静默修正任何一侧，全部登记）**：`contracts/posts.openapi.yaml` 与实现有三处不一致（PUT 未声明 `'400'`、`PostInput.description` 把「省略 `status`」写成按 published 处理而实现是 POST⇒draft / PUT⇒状态不变、无 sha 锁）；`@uiw/react-markdown-preview@5.2.1` 被 `markdown-preview.tsx:13-14` 直接 import 但未声明进 `package.json` dependencies（phantom dependency）；`markdown-editor.tsx:8` 注释仍称「仓内无对应 ADR」而 ADR-0011 已存在；集合端点 BFF（`route.ts:23-28`）未像单篇端点（`[id]/route.ts:30-32`）那样处理 204/205/304，属潜在不对称（今日无调用路径会触发）。逐条出处与裁决见 `design.md` D-9，处置动作登记进 `tasks/backlog.md`。

## Out of Scope

- **PATCH 局部更新**。PUT 的语义是「请求体即新全集」，省略可选字段即清空；补 PATCH 要另立「字段缺席 vs 显式 null」的判别载体（仓内先例是 `RecommendAdminController` 用 `JsonNode` 承载），那是新端点新语义。
- **「我的文章」/草稿列表端点**。公开读面只出 `published`，因此今天没有任何界面能重新取回自己刚存的草稿——这也是发布页刻意不做「存草稿」按钮的理由（存了就拿不回来）。补这条端点要同时决定归属字段是否出域（`authorId` 今天被刻意挡在视图外），属契约变更。
- **图片上传**。`coverImage` 只收 `http(s)://` 绝对地址，刻意不校验"图真的存在"（那会把一个可被内网地址拖住的同步出站调用放进写路径），仓内也没有对象存储。
- **分页 offset、评论、浏览量统计、软删除、全文检索**。`limit` 只有上界没有偏移，仓内无 offset 分页先例。
- **多实例认证接缝与 `@Transactional`**。每条写路径恰好一条语句、原子性由单语句给出；`PostService` 的认证接缝是 `Optional`，多实例语义归 `add-rank-perf-and-multi-instance-cache` 同族的横向议题。
- **编辑器交互的测试覆盖**。`post-form.test.tsx:14` 必须 mock 掉编辑器（ADR-0011 承认的代价），被测的是表单外壳与提交路径；补齐交互测试属独立工作。
- **`contracts/posts.openapi.yaml` 的 sha 锁与三处文案校正**。改契约会牵动 `add-openapi-integration` 的覆盖面守卫，属另一条变更；本变更只登记不修（见 Impact 第 7 条）。
- **修正 backend HEAD 的编译破损**。理由与登记见 Impact 第 6 条。
