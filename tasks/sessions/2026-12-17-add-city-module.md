# checkpoint — add-city-module — 2026-12-17 14:58（城市域功能面实测全绿；全量 make verify 有 6 条失败，归属未确权；文档收尾未做、未提交）

- 位置：`openspec/changes/add-city-module/tasks.md` 除 0.1 外**一条复选框都未勾**（本轮实测复核：`grep -c '^\- \[x\]'` = 1，即只有 0.1）。功能面已交付且定向测试全绿，**卡点在文档收尾与 §3.2 全量闸门**。
- 状态：城市域后端**功能完成**（V6 迁移 + `com.example.app.city` 12 个主类 + 6 个测试类 + 契约 + 守卫登记 + 安全链放行），定向套件 **68 条全绿**；`make verify` **退出码 2**，6 条失败全部落在 post/ranking 域，**是否为本轮改动引入尚未实测确权**。未提交（受 `land-posts-domain-code-after-auth-unit` 在册阻塞，且提交需另行授权）。
- 一句话结论：城市两条公开读端点可用、契约已锁哈希、守卫抓到并修掉一处真实登记遗漏；但**还不能宣布 §3.2 绿**——必须先确权那 6 条失败的归属。

## 1. 本轮（14:34–14:56）实测到的新事实（覆盖上一份摘要的三条结论）

1. **迁移已到 v9，不是 v6**。`db/migration/` 现有 V1..V9，其中 V7/V8/V9 是另一实例落的 spot/attraction 改动（mtime 12:46 / 13:16 / 13:17），`CitySchemaMigrationTest` 启动日志为 `Successfully applied 9 migrations ... now at version v9`。上一份摘要里"applied 6 migrations"的证据**已过时**。该测试**不硬编码迁移总数**（只按列名/索引名断言），故 V7–V9 不影响它——这一点本轮实跑确认。
2. **`AuthSecurityConfig` 出现重复登记并已收敛**。上一轮按 tasks §2.6 把 `/api/cities`、`/api/cities/*` 加进 `PRE_EXISTING_PUBLIC_PATHS`，而另一实例又另立了专用数组 `CITY_ENDPOINT_PATHS` 并接进链（`.requestMatchers(CITY_ENDPOINT_PATHS).permitAll()`）——同两条路径被登记两次。本轮**撤掉 `PRE_EXISTING_PUBLIC_PATHS` 里的那两条**，恢复该数组"只收认证域动工之前就存在的公开面"的回归护栏语义，城市端点单点归 `CITY_ENDPOINT_PATHS`。撤前已确认：`grep -rn 'PRE_EXISTING_PUBLIC_PATHS|CITY_ENDPOINT_PATHS' src/test src/main` 在 `AuthSecurityConfig.java` 之外**零引用**，即没有任何测试读这两个数组，删除不会让测试红（撤后 `AuthSecurityConfigTest` 7 条实测仍绿）。
   - **这构成对 tasks §2.6 字面的一处偏离**：条目写"`PRE_EXISTING_PUBLIC_PATHS` 增两条"，实际落在独立数组 `CITY_ENDPOINT_PATHS`。勾选 §2.6 时必须把这条偏离与理由写进去，不能静默勾。
3. **守卫抓到一处真实遗漏（本轮唯一真红）**。`ResponseSurfaceArchitectureTest.everyHandlerSaysOnlyWhitelistedPayload` 报：`com.example.app.city.CityController#detail 的载荷是 com.example.app.city.CityViews$CityDetailView：不在具名视图类型白名单内`。`ALLOWED_BY_PACKAGE` 里 city 只登记了 `CityListView`/`CitySummaryView`/`CityError` **三件**，而它自己的注释（186–187 行）明写"四件出参：列表外壳 + 六键摘要 + **十九键详情** + 一件错误体"——注释与代码不一致。已补 `CityViews.CityDetailView.class`。
   - **必须带走的事实**：上一份摘要声称"§2.7 完成并通过定向测试（61 条全绿）"**不成立**，守卫当时没有抓到这条。原因是那次跑的编译产物不可信（见 §3 中毒 class）。本轮起以"清 `target/classes` 后重编"为默认前提。

## 2. 定向套件实测（本轮，命令与逐类结果）

命令（先清 class 目录，理由见 §3）：

```bash
cd backend && rm -rf target/classes target/test-classes \
  && mvn -o -B test -Dtest='City*,ResponseSurfaceArchitectureTest,AuthSecurityConfigTest,HelloApiHttpTest'
```

结果 **BUILD SUCCESS，Tests run: 68, Failures: 0, Errors: 0**：`CityApiHttpTest` 15、`CityServiceTest` 15、`CitySchemaMigrationTest` 8、`CityViewKeySetTest` 8、`CityOpenApiContractTest` 2、`ResponseSurfaceArchitectureTest` 12、`AuthSecurityConfigTest` 7、`HelloApiHttpTest` 1。

契约哈希本轮实算并与测试内 `LOCKED_SHA256` 一致：`sha256sum contracts/city.openapi.yaml` = `75ec77adfad7a02a7e77a6bd42899a9ebf8cbf9308d467ad55f806aa0e773219`。

## 3. 已试败途（新会话务必先读，否则会重蹈）

- **中毒 class 会让整片 `@SpringBootTest` 假红**。症状：所有 `RANDOM_PORT` 测试报 `Failed to load ApplicationContext` → `Failed to introspect Class [AuthSecurityConfig]` → `NoClassDefFoundError: HttpSecurity`。根因**不是** city 代码、**不是**离线 `-o`、**不是**缺 `spring-security-config`（`javap -v target/classes/.../AuthSecurityConfig.class` 常量池含 `Unresolved compilation problems: HttpSecurity cannot be resolved to a type`，方法描述符是裸类名 `(LHttpSecurity;)LSecurityFilterChain;`）——是并发实例用容错编译器把半成品 class 写进了共享 `target/`。**手法**：`rm -rf target/classes target/test-classes` 后重跑即全绿。注意 `mvn -o clean` 在本仓**不可用**（`maven-clean-plugin:3.3..3.5` 离线解析失败），只能用 `rm -rf` 代替。
- **并发实例真实存在且间歇活动**。另一实例在同一工作树按同一份 tasks.md 实施，并另开了 `add-attractions-module`/`add-city-management`/`add-spots-list-page` 三个变更目录 + ranking 多排序改动。本轮观察：city 域最后写入 14:03:18，但 `backend/logs/application.log` 在 **14:35:16** 仍出现新的测试运行（`Started CityApiHttpTest`），说明它当时活着。**任何写文件/跑 mvn 前先看 mtime 与 `ps -eo cmd | grep -E 'java|maven'`**；两个实例共用 `backend/target/`，是上述假红的来源。

## 4. 全量 `make verify`（§3.2）实测：exit=2，6 条失败待确权

`make verify` = `lint`（无 linter，恒直通）+ `typecheck`（`mvn compile`）+ `test`（后端 `mvn test` + 前端 vitest）。完整输出留在 `/tmp/verify_city.log`。

`Tests run: 945, Failures: 5, Errors: 1, Skipped: 0`，失败清单逐字：

- `PostCurrentUserHttpTest.readEndpoints_withoutCredentials_stayPublic:199`
- `PostWireGoldenTest.emptyListBodyIsByteLocked:191`
- `PostWireGoldenTest.listBodyIsByteLocked:173`
- `PostWireGoldenTest.fieldErrorBodiesAreByteLocked:202`
- `PostWireGoldenTest.outOfRangeLimitBodyIsByteLocked:210`
- `RankingViewKeySetTest.topSpotItemCarriesExactlyTheDeliveredContractKeys:83 -> IllegalState 没有为 RankingViews$TopSpotItem#rating（类型 double）登记探针值`

**归属初判（尚未实测确证）**：6 条全在 post/ranking 域，`TopSpotItem#rating` 直接指向另一实例的 `V7__spot_rating_favorites.sql` + ranking 三个 java 改动（新增 `rating` 字段但没给守卫登记探针值），wire 金标字节锁同理像是 post 面被改而金标未同步。**但本轮改了 `AuthSecurityConfig.java`，`PostCurrentUserHttpTest.readEndpoints_withoutCredentials_stayPublic` 正是"无凭据仍公开"这类断言，不能凭直觉排除自身嫌疑。**

## 5. 下一步（按顺序，命令即可执行）

1. **确权 6 条失败归属**（最高优先，决定 §3.2 能不能勾）：先单跑 `mvn -o -B test -Dtest='PostWireGoldenTest,PostCurrentUserHttpTest,RankingViewKeySetTest'` 复现；再 `git stash push -- backend/src/main/java/com/example/app/auth/AuthSecurityConfig.java` 后复跑同样三类——**仍红即与本变更无关**，属另一实例的 ranking/post 在途改动，须在 §3.2 如实登记为"非本变更引入、在册"；转绿则是本轮收敛引起，必须回头修。
2. **勾选 tasks.md**：0.2、1.1–1.4、2.1–2.7、3.1–3.3，每条带实测证据；其中 §2.6 要写"落在 `CITY_ENDPOINT_PATHS` 独立数组"的偏离与理由，§3.2 只在确权完成后按实勾（若 6 条判为外部，勾"本变更域内全绿 + 6 条外部在册失败"，不得写"全仓绿"）。
3. **21 列 vs 20 列口径勘误**：`V6__city_module.sql` 逐列清点为 **20 列**（id + 19 列），`CitySchemaMigrationTest` 注也是 20 列；但 `tasks.md:12`（"V6 列清单恰 21 列"）与 `tasks.md:19`（"21 列"）写的是 21。**是文档计数笔误，不是代码缺陷**（proposal 字段枚举逐组相加 = 5+4+2+3+3+2 = 19 + id = 20，与 DDL 一致）。改文档为 20 列并注明勘误来源。
4. **§3.3 MySQL 活库**：照实登记"**仅 H2 实测**，活库 flyway 停在 3，V6 与 V4/V5/V7/V8/V9 同批待复验"，MUST NOT 写双向已验。
5. **0.2 复跑**：`npx --no-install openspec validate add-city-module --strict`（此前一次实测输出 `Change 'add-city-module' is valid`，收尾前复跑确认）。
6. **proposal 状态行** `propose` → `implemented`，批准方式那半句保留原样。
7. **提交**：不擅自提交（tasks §3.4）。

## 6. 未提交内容（本轮我改的两个文件，均在 backend 子模块内）

- `backend/src/test/java/com/example/app/guard/ResponseSurfaceArchitectureTest.java`：补 `CityViews.CityDetailView.class` 白名单（本轮唯一功能相关性最高的修复）。
- `backend/src/main/java/com/example/app/auth/AuthSecurityConfig.java`：撤 `PRE_EXISTING_PUBLIC_PATHS` 的两条 cities，数组注释改写为"不收后续变更新落公开面"的理由段。
- 同树在途（**非本变更**，勿混入提交）：`M pom.xml`、`M application.yml`、ranking 三个 java、`V7__spot_rating_favorites.sql`、`V8__attraction_module.sql`、`V9__attraction_engagement_tables.sql`、`contracts/home-ranking.openapi.yaml`、`scripts/seed_homepage.sql`、`tasks/backlog.md`、`openspec/changes/add-post-list-stats-and-pagination/tasks.md`，以及未跟踪的 `contracts/city.openapi.yaml`（**本变更产物**，需随本变更提交）与三个别的变更目录。

## 7. 15:12–15:20 增量（另一实例续做：§5.1 确权完成、§5.2–5.6 文档收尾完成）

- **§5.1 确权完成，结论 = 6 条红全部非本变更引入**（三条合证，未用 stash，理由见下）。
  - `PostCurrentUserHttpTest:199` 的红**不在授权**：同一用例的 `assertThat(list.statusCode()).isEqualTo(200)` 排在键集断言之前且先通过——匿名可达是好的，本变更 §2.6 的 allowlist 正证就在这条 200 里。红的是 `fieldNames(...)` 期望 `["items"]` 实得 `["items","offset","pageSize","total","nextCursor"]`。
  - 多出四键的生产出处已定位：`PostViews.PostListPageView`（`src/main/java/com/example/app/post/PostViews.java:108-113`）声明了 **5 个组件** `items/offset/pageSize/total/nextCursor`，文件 mtime **10:25**；条目里另多 `commentCount/upVoteCount/bookmarkCount` 出自 add-post-engagement。两条 wire 金标 `expected 400 but was 200` 同属 post 服务侧对越界 limit 的处置变化——**安全链只会把访问收紧为 401/403，不可能把 400 放松成 200**，这条直觉现在有了出处支撑。
  - `RankingViewKeySetTest:83` 的 Error 出处：`RankingViews.java`（mtime **12:56**）新增 `@JsonProperty("rating") double rating`，而 `RankingViewKeySetTest.probeValue`（470 行起）只有 `String/int/Integer/...` 分支、**没有 `double` 分支**，走到 491 行抛 `IllegalState`。归 spot-rating 那批（V7）未同步守卫。
  - **刻意不用 §5.1 建议的 `git stash` 确权法**：同一工作树有并发实例正在写（实测 `AuthSecurityConfig.java` mtime **14:47**、`openspec/changes/add-attractions-module/tasks.md` 15:0x 新写），`git stash` 会连带抹掉对方未提交的在途改动。改用"断言语义 + 生产代码出处/mtime + 本变更文件集与 post/ranking 主代码零交集"三证合起来确权。
- **§5.2–5.6 全部完成**：`tasks.md` 除 3.4 的提交动作外全部勾选并逐条带实测证据；§2.6 的"落在独立数组 `CITY_ENDPOINT_PATHS`"偏离与理由已写进条目；§3.2 按"域内绿 + 6 条外部在册失败"登记，未写"全仓绿"；§3.3 照实写"仅 H2 实测、活库停在 v3"；21→20 列勘误落在 1.1 与 2.1（并附 20 个列名的逐列清单）；`proposal.md` 状态行 `propose` → `implemented`（保留原批准方式半句）；`npx openspec validate add-city-module --strict` 复跑 `Change 'add-city-module' is valid`。
- **本轮定向实测**（命令 `mvn -f backend/pom.xml test -Dtest='City*'` 与守卫三类分别跑）：`CityApiHttpTest` 15、`CityServiceTest` 15、`CityViewKeySetTest` 8、`CitySchemaMigrationTest` 8、`CityOpenApiContractTest` 2 = **48 条全绿**；`ResponseSurfaceArchitectureTest` 12、`AuthResponseGuardArchitectureTest` 5、`AuthResponseGuardRuntimeTest` 6 = **23 条全绿**。契约哈希实算 `75ec77ad…e773219` 与 `LOCKED_SHA256` 逐字相等。
- **新增一件前轮没有的证据：守卫登记的变异检查（证明 §2.7 不是死重量）**。临时从 `ALLOWED_BY_PACKAGE` 摘掉 `CityViews.CityDetailView.class` → `ResponseSurfaceArchitectureTest` 立刻报 `com.example.app.city.CityController#detail 的载荷是 com.example.app.city.CityViews$CityDetailView：不在具名视图类型白名单内`（12 跑 1 红），随后原样恢复。**注意**：构建期格式化器会重排该文件换行，回滚 Edit 时要按重排后的实际字面匹配，否则 `old_string` 不命中。
- **§3 中毒 class 的处置补充**：本轮开场又撞到同一症状（23 条 `Errors`、`Failed to introspect [AuthSecurityConfig]` → `NoClassDefFoundError: HttpSecurity` 裸类名）。与 §3 的判定一致——共享 `target/` 被并发实例的容错编译器写脏；本轮 `javap -v` 时产物**已被重新编译干净**（常量池只剩全限定 `org/springframework/security/...HttpSecurity`），所以现场看不到 `Unresolved compilation problems` 也不能反证 §3 的结论。直接复跑即 48/48 绿。**并发实例是本仓假红的第一号来源，跑测前先 `rm -rf target/classes target/test-classes`。**
- **仍未做/待授权**：`git add`/`commit` 一律未做（`land-posts-domain-code-after-auth-unit` + 提交需另行授权）。**给用户的两条建议**：① 同树两个实例应先停一个再跑全量闸门，否则 §3.2 的证据不可复现；② 那 6 条红要由 post 分页/engagement 与 spot-rating 的 owner 各自收敛（金标字节锁同步 + `probeValue` 补 `double` 分支），不属本变更范围。

## 8. 12-18 01:35 第二次独立复核（**零代码改动**，只做确权与交付态核验）

本节的价值是"下一个会话不必再复核一遍"。§7 的每条声称都被独立验过一遍，结论全部为真；本变更域内已收口。

- **确权换了手法再验一遍**：不靠推理也不靠 stash，直接读 `backend/target/surefire-reports/*.txt` 里的**实际失败正文**。post 五条的实得 JSON 明写多 `offset/pageSize/total/nextCursor`（与 `PostViews.PostListPageView` 的五个组件一一对应）与 `commentCount/upVoteCount/bookmarkCount`；两条 wire 金标是 `expected 400 but was 200`。**决定性反证**：`readEndpoints_withoutCredentials_stayPublic` 拿到的是 200 + 完整响应体，只因键集断言红——匿名公开面放行完好，本变更改的 `AuthSecurityConfig` 被正面排除，不必再 stash。
- **两处交付态必须实测**（§7 做过"摘掉 `CityDetailView` 再恢复"的变异实验，若以摘除态收尾就是红的）：`grep CityDetailView` 命中白名单 192 行 = 已恢复；`"/api/cities` 在安全链出现 **2** 次（单点归 `CITY_ENDPOINT_PATHS`，无重复登记）；`PRE_EXISTING_PUBLIC_PATHS` 为 **4** 条（收敛态）。
- **独立复跑：`Tests run: 78, Failures: 0, Errors: 0` / BUILD SUCCESS**（命令 `rm -rf target/classes target/test-classes && mvn -o -B test -Dtest='City*,ResponseSurfaceArchitectureTest,AuthSecurityConfigTest,AuthResponseGuard*'`）。构成：city 48（Http 15 / Service 15 / SchemaMigration 8 / ViewKeySet 8 / OpenApiContract 2）+ `ResponseSurfaceArchitectureTest` 12 + `AuthSecurityConfigTest` 7 + `AuthResponseGuardArchitectureTest` 5 + `AuthResponseGuardRuntimeTest` 6。与 §7 报的 48/12/5/6 逐项吻合，`AuthSecurityConfigTest` 7 条另证 §2.6 的收敛没有弄红认证域回归护栏。
- **`openspec validate add-city-module --strict` 第三次复跑**：`Change 'add-city-module' is valid`，exit 0。
- 状态复核：`tasks.md` 3.4 个复选框全部 `[x]`、`proposal.md` 状态行已是 `implemented`（批准方式半句保留）。**唯一剩动作是提交**，仍未做。

- **「暂不提交」是在册裁决的推论，不是保守**（12-18 用户采纳此建议）。三条实测依据：
  1. `git ls-files src/main/java/com/example/app/{auth,post,city}` 返回 **0** —— auth、post、city **三个包全部未跟踪**，一个文件都没入库；HEAD 只有到 `c0f9cdc` 为止的内容。
  2. `tasks/backlog.md:80` 的 `land-posts-domain-code-after-auth-unit` 是 **2026-12-17 的人工裁决**：帖子代码不得单独提交，因为 `PostConfig`/`PostService` 都 import 未入库的 `com.example.app.auth.AccessTokenSubjectResolver`，"单独提交会得到一个在 HEAD 上编译不过的树"；其中**已否决两条绕行**（只提交帖子代码 / 先拆 `AccessTokenSubjectResolver` 接缝），解锁条件是 `add-user-authentication` 归档入库。city 与它们同批，且 `CityController` 所在的 servlet 上下文同样依赖那批未入库装配。
  3. 最尖锐的一点：本变更改的 `ResponseSurfaceArchitectureTest.java` 是**已跟踪**文件。`tasks/backlog.md:82` 记录 HEAD 上 test 源**本就编译不过**，原因正是这个已跟踪文件引用了未入库的 auth 包——单独提交我的守卫登记，等于把那条在册破损再往前推一次。
- 由此得到一条通用判据，写在这里免得再踩：**"工作树 `make verify` 绿"不等于"提交后 HEAD 绿"**（backlog:82 原话）。任何"顺手把这一个域先提上去"的念头，先用 `git ls-files <依赖包> | wc -l` 量一下依赖是否入库。
- 解锁后的正确动作：`add-user-authentication` 归档入库 → auth/post/city **同批**提交 → 提交后跑 `make verify` + `make healthcheck`，且按 backlog:80 提醒，届时若红要先排除 `fix-backend-head-test-source-compile-breakage` 的干扰再判定是不是自己的问题。

## 9. 12-18 02:10 提交轮（用户下达「提交」授权后执行，两笔）

- **backend `7ff0d94`**（19 files / 1922 insertions）：`V6__city_module.sql` + `com.example.app.city` 12 个主类 + 6 个测试类。**根仓 `5c75044`**（6 files / 448 insertions）：`contracts/city.openapi.yaml` + `openspec/changes/add-city-module/`（proposal/spec/tasks）+ 本检查点 + 子模块指针（实测 `git ls-tree HEAD backend` = `160000 commit 7ff0d94b0bada2…`）。
- **提交前新查清的一条判据（决定了拆分口径）**：`git ls-files src/main/java/com/example/app/city | wc -l` 曾为 0，而 city 包的 import 只有 `java.*` / `org.springframework.*` / `tools.jackson.*`、**跨包内部 import 为零**，所以它能独立入库且 **main 源在 HEAD 仍编译通过**。反之 `AuthSecurityConfig.java` 单独入库会引用未入库的 `PasswordHasher`/`AuthProperties`，把在册的「test 源破损」升级为「**backend 无法构建**」——破损等级不同，这一条是不提交它的主因。守卫文件则含 **15 处 post 域登记**（backlog:80 裁决 post 不入库），且它在 HEAD 上本就编译不过，**拆出纯 city 版本毫无收益**（守卫在 HEAD 上跑不起来，"city 判红"不可观测），故整文件不动。两条理由都写进了 `7ff0d94` 的提交说明。
- **HEAD 侧已知的三处后果**（都是既存在册破损之内，本提交不新增破损等级）：城市端点单独 checkout 会 **403**（allowlist 未入库）；守卫会对 city **判红**（白名单未入库）；city 测试在 HEAD 上**跑不起来**（同 test 源破损连带）。工作树侧全部正常，78 条定向实测为证。
- **并发实例隔离已实测**：提交窗口内对方仍在写 ranking（`RankingViews.java` 01:50、新增 `V10__spot_slug.sql` 01:43、`SpotSlugSchemaMigrationTest.java` 01:47），本提交用**显式路径**暂存、两次 `git diff --cached --name-only` 过滤关键字核验为零污染；提交后 `git status` 剩余项（`home-ranking.openapi.yaml`、`add-post-list-stats-and-pagination/tasks.md`、`seed_homepage.sql`、`tasks/backlog.md`、三个未跟踪变更目录、` m backend`）**全部属对方**。
- **待办移交**：本变更域内已入库，`add-city-module` 可进入归档评估；但归档前仍需那两处登记随 `add-user-authentication` / post 域同批落地，否则 HEAD 上的城市功能面不完整。
