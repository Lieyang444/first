# 0007 - 数据层改判 MySQL 8.0 + Flyway，读模型用 JdbcTemplate 而非 JPA

- 状态：accepted
- 日期：2026-12-13
- 关联：openspec/changes/add-homepage-data-aggregation/（design.md D-1/D-2/D-7）；修订 TECH_SELECTION.md B3

## 背景

`add-homepage-data-aggregation` 是仓库第一个需要真实持久化的后端单元：两张业务表（日聚合结果表、推荐位表）、每日批量 upsert、跨四张域表的 join 读模型。它一开工就撞上三处冲突。

其一是数据库方言。TECH_SELECTION B3 原钉 PostgreSQL，但同一时间轴上有三条更强的证据指向 MySQL：输入规格 `openspec/homepage/homepage-data-aggregation.md` §4 的 DDL 通篇是 MySQL 方言（`ENGINE=InnoDB`、`TINYINT(1)`、`ON UPDATE CURRENT_TIMESTAMP`）；`openspec/homepage/README.md` 明写"后端单元遵循项目 MySQL/迁移规范"；工作区一份 MySQL 8.0 表规范调研成文晚于 TECH_SELECTION 定稿。按原条文实现等于让第一个业务单元重写一遍规格的 DDL。

其二是访问方式。B3 修订前后都留着"ORM 用 Spring Data JPA，不自选其他 ORM"。本单元的核心是聚合 SQL 与榜单 join——`views_7d` 是 7 日闭区间分组求和，两榜是"实时热度 ∪ 人工推荐位"的按位钉定与顺延。这类 SQL 本身就是要交付的口径，用 ORM 表达等于把口径翻译成第二种语言再逐条验证翻译没出错。

其三是零基础表。规格称 `spot`/`guide`/`posts`/`page_view_events` 是"平台既有表"，但 repo 里一张表都没有：没有表，join、聚合、管理接口的 `item_id` 存在性校验全都跑不起来，也无法测试——单元自证性直接破产。

## 决策

我们决定：主库改判 **MySQL 8.0**，迁移工具定为 **Flyway**（Boot 4.2 BOM 管理版本），dev/test 用 **H2 内嵌 `MODE=MySQL`** 的双形态；数据访问用 **`JdbcTemplate`/`NamedParameterJdbcTemplate` 直写规格口径 SQL**，收在 `StatsRepository`/`RecommendSlotRepository`/`RankingQueryRepository` 三个端口后面（沿用 ADR-0002 端口模式）；迁移 V1 随两张业务表一并建**四张最小列占位域表**，表所有权归未来的内容/帖子域单元。

B3 的禁例按 TECH_SELECTION §0"禁止条款只能经 openspec 变更解除"，由本变更正式修订条文（PostgreSQL→MySQL 8.0，迁移工具定为 Flyway），并新增一句措辞裁决：**JdbcTemplate 不是 ORM，不触"不自选其他 ORM"条款**——该条款约束的是"引入 ORM 时选哪个"，不约束"这一层不需要 ORM"。

顺带消解一处文档债：spec 与 design 都引用了那份工作区级 MySQL 规范调研，而它在 repo 外，repo 内文档不得指向 repo 外。做法是把规范的可执行要点抄录入 `context/conventions.md`，引用改为指向该处。

## 备选方案

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| A（选定）MySQL 8.0 + Flyway + JdbcTemplate 端口 | 规格 DDL 原样落地，口径即 SQL 无翻译层；H2 `MODE=MySQL` 保零配置测试；端口后替换实现不动调用方 | 放弃 JPA 的对象图与派生查询便利；SQL 需自己守注入与命名规范 | 选 |
| B 恪守 B3 上 PostgreSQL + Spring Data JPA | 不违原条文；JPA 生态熟 | 规格 DDL 与 `homepage/README.md` 双双作废需另开规格变更；聚合与榜单口径要翻译成 JPQL/Criteria 再反向验证翻译正确，成本高于收益 | 否 |
| C MySQL + JPA，native query 兜底 | 表结构走 MySQL，读写走 JPA | 本单元几乎没有 CRUD 形状的路径可交给 JPA，实际会退化成"JPA 依赖 + 全量 native query"，白担一个重依赖 | 否 |
| D 等域单元先建表，本单元后置 | 占位表风险归零 | 本单元是榜单消费方两榜的共同前置，后置即阻塞三个单元；且"既有表"这个规格前提本身就是假的，等下去没有终点 | 否 |

## 后果

- 正面：规格 §4 DDL 与 `homepage/README.md` 口径恢复一致，B3 与规格不再互相打脸；聚合与榜单的 SQL 即规格原文，测试直接对着口径断言；H2 双形态让 `ApplicationContextTest` 与全部集成测试零配置、不依赖外部数据库服务；Flyway 从第一个真实 schema 起就在位，后续单元不会再遇到"手工建表"路径。
- 代价（明确承认的取舍）：一，生产 MySQL 与测试 H2 是两种引擎，方言一致性只能靠"同一套迁移脚本双向可执行"约束，真 MySQL 集成矩阵登记 backlog；H2 的 `ON UPDATE CURRENT_TIMESTAMP(3)` 实测可解析执行，但写路径不依赖它（`updated_at` 显式写入），以免依赖一个只在一边成立的子句。二，四张占位表是"借来的地基"：列是最小集，域单元落地时大概率要改列，届时须以 MODIFIED 需求 + 增量迁移演化管理，不能 ALTER 了就算完——本单元只承诺 `ranking-service` 的读路径不写这些表，`item_id` 存在性校验即 join 它们。三，放弃 ORM 意味着 SQL 注入面回到手写层面，全部参数化（`NamedParameter*`），表名列名不得来自输入。四，"JdbcTemplate 非 ORM"是措辞裁决而非普遍原则；若后续单元真需要对象图与脏检查，应正面引入 JPA 并另记 ADR，而不是拿本条当"永久免 ORM"依据。
- 未来什么信号出现时应重新评估：出现跨表对象图与缓存脏检查需求（引入 JPA，并重开本条措辞）；出现多实例部署（Flyway 需加锁策略或集中执行，缓存换 Redis，见 A8）；真 MySQL 与 H2 跑出方言分歧（拆 `db/migration/common` + 方言目录）；域单元开工（接管四张占位表的 schema 所有权）。
