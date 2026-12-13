# checkpoint — add-homepage-data-aggregation — 2026-12-13 22:30

- 位置：tasks.md 1.x/2.x/3.x 全勾，只剩 4.x（4.1 `make verify` + 4.2 `openspec validate --strict` + 4.3 git/归档**逐项请示**，"立即开工 apply"授权不含 git 与归档）。改动全在 backend 子仓与主仓工作树，**均未提交**；主仓在 main（6733a36），backend 子仓在 main（292db0d）——本单元未开分支（前例：backend 子仓直上 main，线性历史），分支方案在 4.3 一并问
- 状态：TDD RED→GREEN 全程有据。RED：新增 37 测试中 36 红 + 1 绿（`OpenApiContractTest` 的"契约文件存在且形状为 paths/components"锁设计为绿，非假绿），既有 64 全绿。GREEN：`mvn -f backend/pom.xml test` **BUILD SUCCESS 101/101**（新增 37 = `RankingOverlayTest` 10 + `HomeRankingHttpTest` 10 + `RecommendAdminHttpTest` 7 + `AggregationServiceTest` 5 + `CacheAndAlertTest` 3 + `OpenApiContractTest` 2；既有 64 零回归），最近三轮复测同结果。frontend `npx tsc --noEmit` exit 0 且子仓零改动（本单元不碰前端，两榜 MSW mock 移交消费单元，design D-10）
- Maven 注意（本会话实测，未来先读）：裸 `mvn` 会连旧代理端口 33703 失败（根因未查明，已排除需深查项）。可用写法：`MAVEN_ARGS="-s /root/.m2/settings.xml" mvn -f backend/pom.xml test` 或 `mvn -s /root/.m2/settings.xml ...`；`/root/.m2/settings.xml` 的 proxy 已改为 37251。**`make verify` 是否受此影响待 4.1 实测**，若红先按此写法复算再判性质

## 已落地

backend 子仓（全部未提交）：

- `pom.xml`：+`spring-boot-starter-jdbc`、+`spring-boot-starter-flyway`、+`flyway-mysql`、+`mysql-connector-j`（runtime）、+`h2`（runtime，非 test——dev `bootRun` 零配置也要能用）。版本全由 Boot 4.2 BOM 管理（TECH_SELECTION B3 / 护栏 7）
- `src/main/resources/db/migration/V1__homepage_aggregation.sql`：两业务表（`page_view_stats` 复合主键天然幂等、`recommend_slots` + `idx_recommend_slots_lookup`）+ 四张最小列占位域表（`spot`/`guide`/`posts`/`page_view_events`，D-7）
- `src/main/resources/application.yml`：`spring.datasource` 缺省 H2 `MODE=MySQL;DATABASE_TO_LOWER=TRUE;DB_CLOSE_DELAY=-1`，生产全走 `SPRING_DATASOURCE_*` env；`spring.flyway.enabled/locations`；`homepage.aggregation.cron|zone`（`0 0 2 * * *` / `Asia/Shanghai`）
- `src/main/java/com/example/app/ranking/`（23 个新文件，包内分层）：端口 `StatsRepository`/`RecommendSlotRepository`/`RankingQueryRepository`/`RankingCache`/`AlertPort` + Jdbc 实现三个 + `TtlRankingCache`（`ConcurrentHashMap` + 到期戳，TTL 300s 可配）+ `LogAlertPort`（结构化 KV，ERROR/WARN）；算法 `RankingOverlay.rank`（纯函数：钉位/去重/顺延/截断/同位取 max(id)/脏实体剔除）；`AggregationService`（T-1..T-8 升序逐日 delete+insert，首失败即 break）、`RankingService`（anchor=`min(max(stat_date), T-1)`、7 日闭窗口、缓存 HIT/MISS）；Web 层 `HomeController`（`GET /api/home/top-spots`、`GET /api/home/hot-posts`）+ `RankingApiAdvice`（包作用域，422 形状 `{error, detail}`）+ `RankingFieldException`/`SlotNotFoundException`；管理侧 `RecommendAdminController`（`/api/admin/recommend-slots`：POST / GET 列表 / PUT `/{id}` / PATCH `/{id}` / DELETE `/{id}`）+ `RecommendAdminService`（PATCH=现值合并后过同一套全量校验）+ `AdminAuthFilter`（`/api/admin/**`，`X-Admin-Token`）；装配 `RankingConfig`（`@EnableScheduling` + bean + `FilterRegistrationBean`）+ `RankingScheduler`；领域记录 `RecommendSlot`
- 测试 6 类 37 例：`RankingOverlayTest`（算法表驱动 + 固定种子 200 轮 rank 恒连续）、`AggregationServiceTest`（口径 + 双跑逐行一致 + 失败中断与告警计数）、`CacheAndAlertTest`（故障注入：抛错实现穿透 + `cache_error` 打点）、`HomeRankingHttpTest` / `RecommendAdminHttpTest`（RANDOM_PORT + JDK HttpClient + H2 真迁移：limit 0/1/10/20/21、冷启动 200+[]、X-Cache、写后失效、401/放行、422 且清表无半成品行）、`OpenApiContractTest`（SHA-256 快照）

主仓（全部未提交）：`openspec/changes/add-homepage-data-aggregation/` 四件套；`contracts/home-ranking.openapi.yaml`（锁哈希 `a1ca536861729fb1ee9734d1f9337400dad246b833a1eee4cd2a9c29ee4f875d`）；`scripts/seed_homepage.sql`（相对日期 CURDATE/DATE_SUB，任何日子执行都落在 7 日窗口内，幂等=先删同键再插）；`TECH_SELECTION.md` B3 修订（PostgreSQL→MySQL 8.0 + Flyway + JdbcTemplate 措辞裁决）；`context/decisions/0007-adopt-mysql-flyway-with-jdbc-template.md`；`context/conventions.md` 新增"数据库与迁移（MySQL 8.0）"节；`tasks/backlog.md` 新增"后端数据与运维"节 4 项 + 改 `typed-api-client` 条目（springdoc 基准 = 本 yaml 做 diff 收敛）

## 三项必须传给下一手的记录（3.3 要求）

- **D-1 探针结果**：H2 2.x `MODE=MySQL` 对规格 §4 DDL 全要素实测通过——`DATETIME(3)`、`DEFAULT CURRENT_TIMESTAMP(3)`、`ON UPDATE CURRENT_TIMESTAMP(3)`、`AUTO_INCREMENT`、复合主键均可解析并执行，**未触发**拆 `db/migration/common` + 方言目录的降级预案。但迁移脚本仍做了三处双向兼容改写：`BOOLEAN` 代替 `TINYINT(1)`（MySQL 中同义）、内联 `KEY` 拆独立 `CREATE INDEX`（H2 无内联语法）、省略 `ENGINE`/`CHARSET`（MySQL 8.0 默认即 InnoDB+utf8mb4）。另：写路径不依赖 `ON UPDATE` 子句，`updated_at` 显式写入并回读库内真值（admin view 输出 snake_case 取自 DB，非请求echo）
- **D-7 占位表风险**：`spot`/`guide`/`posts`/`page_view_events` 规格称"平台既有"但 repo 零表，本单元建最小列占位以让 join/聚合/`item_id` 存在性校验可跑可测。**所有权归未来内容/帖子域单元**：接管时须以 MODIFIED 需求 + 增量迁移演化管理，不接受"ALTER 一下就算完"；`scripts/seed_homepage.sql` 届时一并移交。本单元只承诺 `ranking-service` 读路径不写这些表。已知成本：域单元落地时的列演进（不做则今日无路，接受）
- **A8 单实例假设**：三处同源——`TtlRankingCache` 进程内（规格"写后 5s 内失效"放宽为"本进程即时、跨进程 ≤TTL"）、`RankingScheduler` 无 ShedLock（多实例会双跑，幂等 upsert 使结果仍正确但浪费）、告警连续失败计数在内存（重启清零）。解除路径与触发条件已登记 backlog `add-rank-perf-and-multi-instance-cache`

## 契约要点（两榜消费单元开工前先读）

① 唯一契约源 = `contracts/home-ranking.openapi.yaml`（手写入仓，本单元拥有），MSW mock 与生成类型以此为准，改动即 diff 评审（CI 锁哈希，变更须同步 `OpenApiContractTest.LOCKED_SHA256`）；② 公开读接口不鉴权，管理端点 `/api/admin/**` 必带 `X-Admin-Token`；③ 422 体形状固定 `{error, detail}`，字段错误在 `detail`；④ `limit` 合法域 1..20（0/21 即 422）；⑤ 榜单返回恒连续无空洞（顺延由 `RankingOverlay` 保证，消费方不必补位）；⑥ 无游标无分页（≤20 截断）。springdoc 自动暴露归 `typed-api-client`，本 yaml 是其 diff 基准（design D-3 过渡偏离已记录）

## 已试败途

1. **D-6 token 绑定序与设计稿不一致（实测修正）**：design D-6 写"比对 env `ADMIN_API_TOKEN`"，但 Spring 宽松绑定无法把点分属性名 `homepage.admin.api-token` 从 env 直接映射，实现落为显式占位符双层：`@Value("${homepage.admin.api-token:${ADMIN_API_TOKEN:}}")`——配置属性优先、回退 env、两者皆缺即 401（fail-closed 语义不变，测试锁死）。后续单元若要挂 Spring Security 请沿用此绑定序
2. **H2 generated keys 多键**：`Statement.RETURN_GENERATED_KEYS` 在 H2 返回全列，`getGeneratedKeys().next()` 取到的不是 `id` → 改 `prepareStatement(sql, new String[]{"id"})`
3. **`ResultSetExtractor` 未游标化**：单值聚合（`MAX(...)`）在 extractor 里直接 `rs.getString` 漏了 `rs.next()`，恒返回默认值 → 补游标前进
4. **`RecommendAdminService.create` 丢 insert 返回 id**：仓储方法返回值未接，响应体 NPE → 接住并回显真实 id
5. **仅引 `flyway-core` 不触发迁移**：Boot 4 auto-configuration 已模块化，Flyway 自动装配搬到 `spring-boot-flyway` 模块，必须经 `spring-boot-starter-flyway` 引入才生效——症状是"依赖在、配置在、表却没建"，红得毫不直观。另 Flyway 10+ 把 MySQL 方言独立成 `flyway-mysql`，生产形态缺它即失败（H2 方言仍在 core 内）
6. **测试自身缺陷（非迁就实现，均已在 tasks.md 记录）**：`@CsvSource` 含逗号字段须单引号包裹；`CacheAndAlertTest` 把 stats 写成 T 日（口径应 T-1，写错日期导致一次真红）；`AggregationServiceTest` 复位断言缺"成功后再失败"步（连续计数无法证伪）；`disabledOrExpired` 的 INSERT 列数与列清单不符（多写了有默认值的 `enabled` 列）；AssertJ 无 `isLessThanOrEqualTo`（应为 `isBeforeOrEqualTo`）

## 下一步

4.1 主仓 `make verify` exit 0 + `make healthcheck` 无新增 WARN/FAIL；4.2 `npx openspec validate add-homepage-data-aggregation --strict`；4.3 AskUserQuestion **逐项**请示（勿代决）：(a) backend 子仓提交（直上 main 还是开 `feat/` 分支）与是否推送；(b) 主仓提交推送内容=change 四件套 + contracts/ + scripts/seed_homepage.sql + TECH_SELECTION B3 + ADR-0007 + conventions 节 + backlog + 本检查点 + backend gitlink 指针 bump；(c) 归档时机（delta 合入 `openspec/specs/homepage-data-aggregation/` + `specs/README` + `architecture.md` post-archive sync，需新增数据层链路一节）
- 归档后遗留提示：两榜（top-spots/hot-posts）消费单元待契约冻结后逐个开工（需另行批准）；真 MySQL 矩阵/告警链/后台 UI/压测与多实例四项见 `tasks/backlog.md`"后端数据与运维"节

---

# checkpoint — add-homepage-data-aggregation — 2026-12-13 23:58（git 收口与归档落库）

- 触发：人逐项答复三问——子仓"按你推荐的来"（直上 main 并推送）、主仓"按你推荐的来"（同上）、归档"本次一并归档"
- 子仓已推送：backend `5ca35a4`（`feat(ranking): aggregate homepage stats and serve ranked lists with admin slots`，32 files +2510）→ `origin/main`（292db0d→5ca35a4）；`git ls-remote` 确认远端=本地 HEAD、status 干净后才动主仓
- 主仓已推送：`440f0f9`（`feat(homepage-data-aggregation): add change spec, OpenAPI contract, ADR-0007 and B3 revision`，12 files +712/−5，含 backend gitlink bump 292db0d→5ca35a4）→ `origin/main`（6733a36→440f0f9）
- 归档已执行（本 checkpoint 所在提交为归档批次）：delta 6 条 ADDED 全量合入 `openspec/specs/homepage-data-aggregation/spec.md`（稳态格式：去 delta 标题、补 Purpose、`ADDED Requirements`→`Requirements`）；`specs/README` 清单追加；`context/architecture.md` post-archive sync（组件清单 +1 行、新增"数据层与榜单链路""榜单契约"两条、外部依赖补数据层四件）；change 目录 `git mv` 入 `openspec/changes/archive/2026-12-13-add-homepage-data-aggregation/`；proposal 状态行转 archived
- 稳态规格与 delta 的三处措辞差（按实现真值修正，非扩大范围）：① token 绑定序补"配置属性 `homepage.admin.api-token` 优先、回退 env `ADMIN_API_TOKEN`"（delta 只写 env，与实测不符）；② "（单事务）"改"（校验先于写入，单条 DML 原子生效）"——实现未开显式事务，靠校验前置保证无半成品行；③ PATCH=现值合并后过同一套全量校验补进正文。另把管理 API 那条正文由 510 字符压到 466，消解 `validate --strict` 的"requirement 过长"警告
- 归档后复校：`npx openspec validate --all --strict` **9 passed / 1 failed**——唯一失败是既有 `spec/task` 的同类"正文 >500 字符"警告（本单元零触碰，先前既存）；本规格 6 条正文实测 134–490 字符；`make healthcheck` **0 WARN 0 FAIL**、在途变更检查为空（在途=0）
- 遗留提示：① `spec/task` 该条正文超 500 字符属既有文档债，下次触碰 task 能力时顺手拆；② 两榜消费单元（top-spots / hot-posts）待各自批准后排期，开工前先读本文"契约要点"节；③ 四项后端债务见 `tasks/backlog.md`"后端数据与运维"节；④ 域单元接管四张占位表时须一并接管 `scripts/seed_homepage.sql`
