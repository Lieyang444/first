# add-homepage-data-aggregation — design

背景事实（explore 实测 2026-12-13，全仓核查）：后端 Spring Boot 4.2.0 / Java 25 / Maven，仅 webmvc+spring-ai+test 三依赖；零 datasource、零迁移、零业务表；无缓存/鉴权/actuator/springdoc；task 单元是分层+手写校验+包作用域 advice 的标准样板（ADR-0002 仓储端口、ADR-0003 手写校验）；测试惯例 `@SpringBootTest(RANDOM_PORT)` + JDK HttpClient + AssertJ，刻意不用 MockMvc/切片（Boot 4 坐标不稳）。输入规格自述"复用平台既有件"的基础设施全部不存在，本 design 逐条裁决。

## D-1 数据层改判 MySQL + H2 双形态（解除 TECH_SELECTION B3 冲突）

规格 §4 DDL 为 MySQL 方言、`openspec/homepage/README.md` 钉"后端单元遵循项目 MySQL/迁移规范"、工作区级调研 `research_report_database_design_standards.md`（repo 外）整套 MySQL 8.0 规范且时间上晚于 TECH_SELECTION 的 PostgreSQL 初选——三者一致，判 MySQL 胜出。B3 禁例按 TECH_SELECTION §0 经本 openspec change 解除：apply 时修订 B3 条文（PostgreSQL→MySQL 8.0，迁移工具定 Flyway），落 `ADR-0007`，并把 MySQL 表规范要点（`DATETIME(3)`、signed `TINYINT(1)`、`idx_/uk_` 显式命名）抄录入 `context/conventions.md`，消除输入规格的悬空引用（问题记录：外部调研报告不在 repo 内，repo 内文档引用不得指向 repo 外）。

运行形态：**生产 MySQL**（`spring.datasource.*` 全走 env，无库不崩启动——Flyway 启动期连接失败即快速失败，属预期）；**dev/test H2 内嵌 `MODE=MySQL`**（`jdbc:h2:mem:...;MODE=MySQL;DATABASE_TO_LOWER=TRUE` 默认值写在 application.yml，env 可覆盖），保 `ApplicationContextTest` 零配置冒烟。H2 对 `ON UPDATE CURRENT_TIMESTAMP(3)` 兼容性 apply 首验证项：不通则迁移目录拆 `db/migration/common` + 方言目录降级预案（预期概率低，H2 2.x MySQL 模式支持列级 ON UPDATE）。

## D-2 数据访问 = JdbcTemplate 系，非 JPA

B3 修订后仍钉"ORM 用 Spring Data JPA，不自选其他 ORM"。本单元是聚合管道 + 多表 join 读模型 + upsert/delete-insert 批写，SQL 即一等公民：`JdbcTemplate`/`NamedParameterJdbcTemplate` 直写规格 §4 口径 SQL，**JdbcTemplate 不是 ORM，不触"不自选其他 ORM"条款**（措辞裁决记 ADR-0007）。仓储端口沿用 ADR-0002 模式：`StatsRepository`/`RecommendSlotRepository`/`RankingQueryRepository` 接口 + Jdbc 实现，读接口与调度器只依赖端口——两榜消费与测试替换点。

## D-3 OpenAPI 契约手工入库为事实源，springdoc 过渡让位

C1 钉"后端经 springdoc 暴露 OpenAPI"。springdoc 引入 + 注解改造 + codegen 接线与 backlog `typed-api-client` 高度重叠，塞进本单元会吞掉关键路径工期。裁决：**契约事实源 = `contracts/home-ranking.openapi.yaml`（手写入仓，本单元拥有）**，两榜 MSW mock 与消费类型以此为准（规格 §7 里程碑断言）；CI 快照测试锁文件内容哈希（变更即 diff 评审，等价规格 §7"schema 快照进 CI"）。springdoc 自动暴露与 openapi-typescript codegen 归 `typed-api-client` 落地时以本 yaml 为基准做 diff 收敛。C1"无规格不得合入"满足；"暴露方式"是记录在案的过渡偏离。

## D-4 缓存 = 自建最小 TTL + 端口注入故障

规格要求 300s TTL、写后失效、不可用时穿透 + `cache_error` 打点。无既有件，Caffeine 对此规模（两个 key 的榜单缓存）收益≈0 且违背 repo 最小依赖取向。裁决：`RankingCache` 端口（`get/put/invalidateAll`）+ 进程内实现（`ConcurrentHashMap` + 条目到期戳，TTL 300s 可配）；缓存故障注入 = 测试注入抛错实现（端口天然支持），实现侧故障路径 catch-all 穿透直查并打 `cache_error` 结构化日志。多实例部署下各进程独立缓存（5s 失效要求按"本进程即时、跨进程 ≤TTL"放宽记录——单实例假设 A8 新增，扩容需求出现时换 Redis 实现仅替换 bean）。

## D-5 告警打点降级 = 结构化日志 + 失败计数端口

无 actuator/micrometer。裁决：`AlertPort`（`taskFailed(day, consecutive)` / `cacheError(reason)` / `dirtySlot(slotId)`）+ 日志实现（ERROR/WARN 结构化 KV）；聚合任务失败连续 2 日由任务自身维护内存计数（重启清零属可接受损耗，持久化告警状态归监控 backlog）。规格"告警/oncall 升级"语义由日志采集侧规则承接（repo 外运维事实），完整告警链 + actuator 登记 backlog。新增 actuator 依赖本身不值当为两条日志引入——降级是校准而非偷懒，规格 §3 该两条 THEN 的可验证性落为"打点日志存在"断言。

## D-6 管理鉴权 = `X-Admin-Token` fail-closed 过滤器，不启 Spring Security

B4 钉 Security 7 但零落地；规格假定的"平台管理鉴权中间件"不存在。裁决：本单元只建 `/api/admin/**` 作用域的 `OncePerRequestFilter`，比对 `X-Admin-Token` 与 env `ADMIN_API_TOKEN`；**env 未配置 → 全部管理端点 401（fail-closed）**，dev 联调与 seed 验证经显式配置 env 进行。完整 Security（会话/角色/CSRF）归 B4 落地单元，届时本 filter 是其第一个挂载对象——鉴权语义（未授权不得写）由本单元测试锁死，实现替换不影响契约。读接口不鉴权（公开榜单）。

## D-7 占位域表：本单元暂建最小列，所有权归后续域单元

`page_view_events`/`spot`/`guide`/`posts` 规格称"平台既有"但 repo 零表——无表则 join、聚合、存在性校验全部无法运行与测试，单元自证性破产。裁决：V1 迁移随两表建**最小列占位域表**（`spot(id,title,cover_url,published_at)`、`guide(id,spot_id,published_at)`、`posts(id,title,reply_count,published_at)`、`page_view_events(id,entity_type,entity_id,viewed_at)`），seed 脚本灌最小演示数据。表所有权归未来内容/帖子域单元（域单元开 change 时以 MODIFIED/迁移演化管理，本单元只读约定由 `ranking-service` 代码路径 + ADR-0007 记录约束）；`entity_id` 存在性校验（管理 API）即 join 这些占位表。**已知风险**：域单元落地时的列演进成本，接受（不做则今日无路）。

## D-8 调度与时区：`@Scheduled` + 可配聚合时区（A6 落地）

cron `0 0 2 * * *`（`homepage.aggregation.cron` 可配，测试用手动触发 service，不等 cron）；聚合时区 `homepage.aggregation.zone`（默认 `Asia/Shanghai`，A6）——`stat_date` 计算与 T-7..T-1 窗口全部经 `ZonedDateTime.now(zone)` 推导，`Clock` 注入以便口径用例钉死"跨日分布/T 日不纳入"。回算近 8 天 = 任务启动即循环 T-1..T-8 逐日 delete+insert（幂等天然覆盖重跑）。无 ShedLock：单实例假设 A8（与 D-4 同源），多实例前登记债务。

## D-9 测试策略：既有 HTTP 风格 + H2 集成 + 随机化循环

不引 MockMvc/Testcontainers/jqwik。分层：① 纯单元——覆盖算法表驱动（钉位/去重/顺延/截断/同位 max(id)/脏实体，两榜各一遍）+ `views_7d` 口径三例（Clock 钉日期）；② 随机化循环——固定种子 200 轮 `rank` 恒连续断言（property-based 降级形态，规格 §7 该项的等价执行）；③ HTTP 集成（RANDOM_PORT + HttpClient + H2 真实迁移跑通）——limit 矩阵 0/1/10/20/21、冷启动空表 200+[]、X-Cache HIT/MISS、写后失效 5s 内 MISS、管理 API 负例（越界/时间窗倒置/不存在 item_id → 422 且清表断言无半成品行）、聚合双跑逐行一致、鉴权 401/放行、故障注入（AlertPort/CachePort 抛错实现，`@MockitoBean` 先例已有）；④ 契约快照——yaml 文件 SHA-256 锁入测试。H2 集成测试每用例 `@BeforeEach` Flyway clean+migrate 或 TRUNCATE 清理（apply 时择简）。

## D-10 验收分层与交付物边界

本单元全判据在"进程内集成（H2）"层可判；真 MySQL 方言一致性、多实例缓存语义、P99<200ms 压测、真实告警链——全部超出现有基础设施，登记 backlog 不假承诺（规格 §3 的 P99 数值判据在 CI 层降级为"缓存命中路径无 DB 查询"的结构性断言 + 记录）。交付物核对表按规格 §7"交付物"节执行，唯"两榜 MSW mock 与契约 diff 为空"里程碑断言移交两榜单元（本单元先合契约即满足"契约先于联调"）。
