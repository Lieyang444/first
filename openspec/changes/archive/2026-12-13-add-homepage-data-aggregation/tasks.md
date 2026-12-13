# add-homepage-data-aggregation — 实施任务

顺序即依赖；RED 先于 GREEN（TDD）。H2 兼容性是全局前置探针（D-1 风险项），放 RED 最前。

## 0. 前置探针

- [x] 0.1 依赖底座落地并过编译：pom 增 `spring-boot-starter-jdbc`/`flyway-core`/`flyway-mysql`/`mysql-connector-j`(runtime)/`h2`(runtime)；application.yml 增 H2 默认 datasource（MODE=MySQL）+ flyway + `homepage.aggregation.*`；空 V1 迁移跑通 `ApplicationContextTest`（D-1 探针：H2 对 `DATETIME(3)`/`ON UPDATE CURRENT_TIMESTAMP(3)`/`AUTO_INCREMENT`/复合主键的 MySQL-mode 兼容性实测，不通即触发方言目录预案并回 design 记录）。

## 1. RED（测试先行，记录失败）

执行记录（2026-12-13，`mvn -s /root/.m2/settings.xml -f backend/pom.xml test`）：新增 ranking 包 6 文件 37 测试，36 红（`UnsupportedOperationException("GREEN …")` / 404 / 422 断言不符 / 契约文件缺失）+ 1 绿（`logAlertPort_implementationsAreWiredAndTyped` 为端口形态锁，RED 阶段即设计为绿）；既有测试 64/64 绿（7 文件：Hello/HelloController/Assistant×2/TaskRules/TaskApi/ApplicationContext），零回归。骨架 8 个（端口 5 + `RecommendSlot` record + `RankingOverlay`/`AggregationService` 抛 UOE）均无 Spring 注解，不污染既有上下文。

偏离说明：① 「spot 多 guide 求和」口径从 1.2 移到 1.3 HTTP 侧锁（fake repo 只能锁调用序列，求和归 SQL 聚合真实路径）；② 「HIT 零 DB」断言并入 1.5 `CacheAndAlertTest.CacheHitNoDbTest`（`@MockitoBean RankingQueryRepository` 计数）；③ 1.4 fail-closed 采用同文件双上下文（主类 properties 注 token，`@Nested` 无 token 上下文锁 401 + 读接口不受影响）；④ 聚合失败升级（taskFailed 计数 1→2→复位）在 1.2 `AggregationServiceTest` 锁调用面，1.5 只锁 HTTP 侧缓存故障穿透，避免重复。测试期修正：AssertJ 3.27.7 Instant 断言无 `isLessThanOrEqualTo`，改 `isBeforeOrEqualTo`。

- [x] 1.1 `RankingOverlayTest`（纯单元）：覆盖算法表驱动两榜各一遍——钉位/去重/顺延/截断四类 + 同位冲突 max(id)+WARN + 脏实体跳过补位+WARN；固定种子 200 轮 rank 恒连续随机化循环（D-9）。
- [x] 1.2 `AggregationServiceTest`（纯单元，Clock 注入）：`views_7d` 口径三例（跨日分布/spot 多 guide 求和/T 日不纳入）+ 同 stat_date 双跑幂等（fake repo 断言 delete+insert 序列与逐行一致）。
- [x] 1.3 `HomeRankingHttpTest`（RANDOM_PORT+HttpClient+H2）：limit 矩阵 0/1/10/20/21→422/正常、缺省=10、冷启动 200+[]、X-Cache HIT/MISS、editorial 生效条目改名次与顺延无洞、任务失败顺延窗口（fake stats 陈旧数据）。
- [x] 1.4 `RecommendAdminHttpTest`：无 token/错 token→401 fail-closed、正确 token CRUD、负例矩阵（position 越界/时间窗倒置/item_id 不存在）→422 且表内无半成品行、写后 5s 内榜单 MISS。
- [x] 1.5 `CacheAndAlertTest`：CachePort 抛错实现→读接口仍 200（穿透）+ `cache_error` 打点断言；聚合任务抛错→AlertPort `taskFailed` 且连续 2 日计数升级 WARN（D-5/D-6 降级语义的测试锁）。
- [x] 1.6 `OpenApiContractTest`：`contracts/home-ranking.openapi.yaml` 存在、含两读接口+管理端点+错误码 schema、文件 SHA-256 快照锁。
- [x] 1.7 运行全量 RED 记录（新测试文件失败 + 既有 7 测试零回归为判据）。

## 2. GREEN（实现）

执行记录（2026-12-13）：`mvn -s /root/.m2/settings.xml -f backend/pom.xml test` → **BUILD SUCCESS 101/101**（新 37 + 既有 64 零回归）；`npx tsc --noEmit` exit 0、frontend 工作区零改动。实现落盘：`ranking` 包 23 类（端口 5 + Jdbc/缓存/告警实现 5 + 领域记录 1 + 算法与服务 3（`RankingOverlay`/`AggregationService`/`RankingService`）+ Web 层 2 与异常 2 + 管理侧 3（controller/service/filter）+ 装配与调度 2）、`V1__homepage_aggregation.sql`、`scripts/seed_homepage.sql`、`contracts/home-ranking.openapi.yaml`、`pom.xml` 五依赖、`application.yml` 数据源与聚合配置。要点：① H2 generated keys 会把带默认值列（updated_at）一并回传，insert 用 `prepareStatement(sql, new String[]{"id"})` 指名回传列；② `ResultSetExtractor` 拿到未游标化游标，`MAX()` 聚合读取须自行 `rs.next()`；③ token 绑定序 `homepage.admin.api-token` → 回退 env `ADMIN_API_TOKEN`（env 无法直接映射点分属性名，D-6 措辞在 ADR-0007 修正）；④ 管理写路径校验先于单条 DML，"失败零半成品行"无需显式事务；⑤ PATCH=现值合并后过同一套全量校验。RED→GREEN 期间修正测试自身缺陷四处（非迁就实现）：`@CsvSource` 含逗号字段需单引号、`CacheAndAlertTest` stats 误写 T 日（锚点规则下永不入窗）、`AggregationServiceTest` 复位断言缺"成功后再失败"步、`disabledOrExpired` INSERT 列数不符。

- [x] 2.1 V1 迁移：两表（规格 §4 DDL 原文口径）+ 四张占位域表（D-7 最小列）+ seed 脚本 `scripts/seed_homepage.sql`。
- [x] 2.2 端口与仓储：`StatsRepository`/`RecommendSlotRepository`/`RankingQueryRepository` 端口 + JdbcTemplate 实现（D-2）；`RankingCache`/`AlertPort` 端口 + TTL/日志实现（D-4/D-5）。
- [x] 2.3 聚合任务：`AggregationService`（时区/窗口/Clock，回算 T-1..T-8，delete+insert）+ `@Scheduled` cron 02:00（D-8）+ `@EnableScheduling`。
- [x] 2.4 `RankingService`：覆盖算法单一实现（两榜参数化）+ 查询编排（自然榜候选→editorial→覆盖→截断）+ 缓存装配与故障穿透。
- [x] 2.5 读接口 `HomeController`（`/api/home/top-spots|hot-posts`）+ 包作用域 advice（422 结构化 `{error, detail}` 按契约 shape）+ `X-Cache` 头。
- [x] 2.6 管理 API `RecommendAdminController` + 手写校验（task 惯例）+ 单事务 + `AdminAuthFilter`（D-6 fail-closed）。
- [x] 2.7 契约文件 `contracts/home-ranking.openapi.yaml`（两读+管理 CRUD+错误码）满足 1.6（SHA-256 `a1ca5368…f875d` 已锁入测试）。
- [x] 2.8 `mvn -f backend/pom.xml test` 全绿 + 既有测试零回归 + `npx tsc`/前端不受影响确认（后端单元，前端零改动）。

## 3. 文档与债务登记

- [x] 3.1 `TECH_SELECTION.md` B3 修订（MySQL 8.0 + Flyway）+ `ADR-0007`（数据层改判/JdbcTemplate 措辞/占位表所有权/悬空引用消解）+ MySQL 表规范要点入 `context/conventions.md`。
- [x] 3.2 backlog 追加：真 MySQL Testcontainers 集成矩阵、actuator+micrometer 告警链、springdoc 接线（并入 `typed-api-client`）、推荐位后台 UI、P99 压测与多实例缓存（A8 解除）。
- [x] 3.3 检查点落 `tasks/sessions/`（含 D-1 探针结果、D-7 占位表风险、A8 单实例假设记录）。

## 4. 验证与收口

- [x] 4.1 主仓 `make verify` exit 0 + `make healthcheck` 无新增 WARN/FAIL。执行记录（2026-12-13 23:46）：`make verify` exit 0——后端 `Tests run: 101, Failures: 0, Errors: 0, Skipped: 0` BUILD SUCCESS（Flyway `Successfully validated 1 migration`，`ApplicationContextTest` 零配置起得来），前端 `Test Files 9 passed / Tests 73 passed`；`make healthcheck` **0 WARN 0 FAIL**、doctor 16 OK、在途变更检查唯一=`add-homepage-data-aggregation` 四件套齐备。附注：本条经 Makefile 路径跑时**未**需要 `-s /root/.m2/settings.xml`（依赖已全部本地缓存，不触网）；直连 `mvn` 冷缓存时仍需该写法。
- [x] 4.2 `npx openspec validate add-homepage-data-aggregation --strict` 通过。执行记录：`Change 'add-homepage-data-aggregation' is valid`，exit 0。
- [x] 4.3 AskUserQuestion 请示 git 提交/推送（backend 子仓分支方案）与归档时机（逐项，勿代决）。执行记录（2026-12-13 23:55）：三问逐项请示，答复为子仓与主仓均"按你推荐的来"（即各自直上 `main` 提交并推送 origin）、归档"本次一并归档"。已执行：backend 子仓 `5ca35a4`（32 files，+2510）→ `origin/main`；主仓 `440f0f9`（12 files，+712/−5，含 backend gitlink bump 292db0d→5ca35a4）→ `origin/main`；`git ls-remote` 均确认远端=本地 HEAD 且工作树干净后才动归档。归档动作：delta 6 条 ADDED 全量合入 `openspec/specs/homepage-data-aggregation/spec.md`（稳态格式：去 delta 标题、补 Purpose、`ADDED Requirements`→`Requirements`；按实现真值修正两处措辞——token 绑定序补 `homepage.admin.api-token` 属性优先回退 env、"单事务"改"校验先于写入，单条 DML 原子生效"，PATCH 语义补入正文，并把该条正文从 510 字符压到 466 字符以消解 `validate --strict` 的"requirement 过长"警告）；`specs/README` 清单追加；`context/architecture.md` post-archive sync（组件清单 +1 行、新增"数据层与榜单链路"与"榜单契约"两条、外部依赖补数据层四件）；本目录移入 `openspec/changes/archive/2026-12-13-add-homepage-data-aggregation/`；proposal 状态行转 archived。归档后复校：`npx openspec validate --all --strict` **9 passed / 1 failed**，唯一失败为既有 `spec/task` 的同类"requirement 正文 >500 字符"警告（本单元未触碰该文件，属先前既存）；本规格 6 条正文长度实测 134–490；`make healthcheck` **0 WARN 0 FAIL**，在途变更检查为空（在途=0）。
