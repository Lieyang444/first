# add-homepage-data-aggregation

状态：archived（2026-12-13，经用户"立即开工 apply"批准开工；apply/文档验证全绿后 git 逐项请示（子仓与主仓均"按你推荐的来"=直上 main 并推送，归档"本次一并归档"），子仓 `5ca35a4` / 主仓 `440f0f9` 推送完成后归档）

## Why

homepage 六单元的**关键路径起点**（`openspec/homepage/README.md` 依赖拓扑）：两个榜单单元（top-spots / hot-posts）唯一数据源，静态三件套（hero / ai-entry / feature-nav）已交付归档后，本单元是剩余三单元中唯一零上游依赖者。契约冻结越早，两榜对 mock 并行开发的窗口越早打开（规格 §6："契约必须最先合入"）。

但 explore 实测（2026-12-13）暴露规格与仓库的重大落差：规格自述"复用平台既有件"的**全部数据类基础设施实际不存在**——后端是零数据库纯 Web 骨架（无 datasource、无迁移机制、零业务表，`page_view_events`/spot/guide/posts 均无），无缓存、无鉴权、无 actuator/micrometer、无 springdoc；且 `TECH_SELECTION.md` B3 钉 PostgreSQL 与本规格 MySQL 方言 DDL 直接冲突。故本单元实际形态是**基础设施首建单元**：数据层、迁移、调度、缓存、管理鉴权五件套全部随本单元落地首个先例。proposal 的职责是把由此产生的每个口径偏离显式裁决，而不是假装"复用"。

## What Changes

- **新增 capability `homepage-data-aggregation`**（后端包 `com.example.app.homepage`，对齐"一 capability 一包"惯例）：
  - 数据层首建：Flyway 迁移（V1 建 `page_view_stats` + `recommend_slots` + 四张最小占位域表 `page_view_events`/`spot`/`guide`/`posts`，DDL 按规格 §4，MySQL 方言）；生产 MySQL（env 配置）/ dev+test H2 `MODE=MySQL` 默认内嵌，上下文冒烟零配置可跑。
  - 日聚合任务：`@Scheduled` cron 02:00（聚合时区默认 Asia/Shanghai，可配），按日 delete+insert 幂等重跑，回算近 8 天；`views_7d` 口径 = spot 关联 guide 的 T-7..T-1 求和（A6/A2/A3）。
  - `ranking-service`：两榜共用覆盖算法（editorial 钉位→自然榜去重→顺延→截断，rank 恒连续；同位冲突 max(id)+WARN；脏实体跳过补位+WARN），两读接口仅参数化 slot_key 与实体策略（规格 §6 禁复制粘贴）。
  - 两读接口 `GET /api/home/top-spots|hot-posts?limit=10`：300s 进程内 TTL 缓存 + 推荐位写失效，`X-Cache: HIT|MISS`；limit 越界 422 结构化错误；冷启动 200+[]；缓存故障穿透 + `cache_error` 结构化打点。
  - 管理 API `/api/admin/recommend-slots` CRUD：手写校验（task 惯例）、单事务无半成品、`X-Admin-Token` fail-closed 鉴权；seed 脚本替代后台 UI。
  - OpenAPI 契约文件 `contracts/home-ranking.openapi.yaml` 入库为唯一契约出处 + CI 快照断言；消费侧 codegen 归两榜单元/backlog。
- **偏离裁决（详见 design D-1~D-3）**：数据层 MySQL 取代 B3 PostgreSQL（修订 TECH_SELECTION B3 + ADR-0007）；聚合/读模型用 JdbcTemplate 而非 JPA（JdbcTemplate 非 ORM，不违"不自选其他 ORM"）；springdoc 暴露与 codegen 接线留 backlog `typed-api-client`，过渡期以手工契约文件为事实源（C1"无规格不得合入"仍满足）。
- **依赖新增（全部 Boot BOM 管理，除注明）**：`spring-boot-starter-jdbc`、`flyway-core`+`flyway-mysql`、`mysql-connector-j`（runtime）、`com.h2database:h2`（runtime，dev/test 默认库）。缓存自建最小 TTL 实现不引 Caffeine；测试不引 Testcontainers/jqwik/MockMvc（H2 集成 + 随机化循环替代 property-based）。
- **告警降级**：规格"任务失败告警/连续 2 日 oncall"以结构化 ERROR 日志 + 失败计数落地（无监控设施），完整告警与 P99 压测登记 backlog。

## Impact

- 规格：新增 delta `specs/homepage-data-aggregation/spec.md`（6 条 ADDED）；不动已归档三静态单元稳态规格。
- 文档：`TECH_SELECTION.md` B3 修订（PostgreSQL→MySQL 8.0 + 迁移工具 Flyway）；`context/decisions/ADR-0007`（数据层改判与 MySQL 方言规范入仓，消解悬空引用）；`context/architecture.md` 组件清单 + 数据层段落。
- 代码：backend 子仓新包 `homepage/`（controller/service/repository/scheduler/cache/admin）+ 迁移资源 + `contracts/` 目录 + seed 脚本；`application.yml` 增 datasource/flyway/scheduling 配置；`ApplicationContextTest` 等既有测试因新增 datasource 需回归（H2 默认库保零配置）。
- 命令面：`make verify` 经 `mvn -f backend/pom.xml test` 自动覆盖新测试，Makefile 不改；seed 以 `scripts/seed_homepage.sql` 交付（非注册 make 命令，README 说明手动执行，不触 harness 规则 4）。
- 风险：H2 `MODE=MySQL` 对 `ON UPDATE CURRENT_TIMESTAMP(3)` 兼容性未实测——列为 apply 首验证项，不通则 H2 侧触发器等价的降级预案（design D-1 记）。
- 归档后债务：backlog 追加（真 MySQL/Testcontainers 集成矩阵、actuator 告警、springdoc 接线、推荐位后台 UI、P99 压测）。
