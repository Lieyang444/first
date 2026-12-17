---
description: 数据库与持久层约定——Flyway 迁移脚本、MySQL/H2 双引擎可执行性、表列命名与主键索引设计、无 JPA 前提下的实体映射（JdbcTemplate + RowMapper）、created_at/updated_at 公共字段的责任拆分、幂等写入的既有手段、时间列与时区。写 db/migration 下任何 SQL 或 backend 的 Jdbc* 仓储前读此文。
alwaysApply: false
enabled: true
---

# database-conventions — 数据库与持久层约定

适用范围：`backend/src/main/resources/db/migration/**`、`backend/src/main/java/com/example/app/**/Jdbc*.java`、以及域内 `<Name>Repository` 端口。证据路径省略前缀 `backend/src/main/java/com/example/app/`；`V1:13` 形式指 `db/migration/V1__homepage_aggregation.sql` 第 13 行。
`context/conventions.md` §"数据库与迁移" 已有一条精简清单，本文是其**细化 + 代码侧的对应实现**；两处冲突时以本文为准并回改 `conventions.md`。

## 0. 先校正：没有 Entity 基类，也不该有

用户常见的期待是"公共字段用 `@MappedSuperclass` + `@PrePersist` 统一"。本仓**没有 JPA**：`pom.xml` 只有 `spring-boot-starter-jdbc` + `spring-boot-starter-flyway`，全仓 0 个 `@Entity` / `@PrePersist` / `@MappedSuperclass`（选型见 ADR-0007）。

公共字段的职责因此**拆成三方**，不集中在一个基类里：

| 字段 | 由谁负责 | 代码侧动作 |
| --- | --- | --- |
| `created_at` | **DDL 默认值** `NOT NULL DEFAULT CURRENT_TIMESTAMP(3)` | 插入后**指名回读**库里真值，不把入参拼回去（`JdbcUserAccountRepository.java:82`） |
| `updated_at` | **应用显式写入** | 每个 UPDATE 语句的 SET 清单里显式带上 `updated_at = ?` |
| 业务时刻（`locked_until`、`last_failed_login_at`、验证码 `expires_at` 等） | **注入的 `Clock`** | service 取 `clock.instant()` 传给仓储，仓储不自己读钟 |

新表照这张表办。**不要为了"少写几行"引入 JPA 或 ORM 基类**——那是技术选型变更，要走 openspec 变更 + ADR。

## 1. 迁移脚本

- 命名 `V<n>__<snake_case>.sql`，**只增不改**：改已发布脚本内容会破坏 Flyway checksum 校验。当前有 `V1__homepage_aggregation.sql`、`V2__user_authentication.sql`（共 10 张表）、`V3__post_module_columns.sql`（文章域接管 `posts`，只 ADD COLUMN、不建新表）。
- 同一份脚本必须在 **MySQL 8** 与 **H2 `MODE=MySQL`** 下都可执行。缺省数据源是本地 MySQL（`application.yml` 缺省 `jdbc:mysql://localhost:3306/wanderchina`，库以 `utf8mb4` 建立）。**测试仍跑在 H2**：`src/test/resources/application-h2.yml` 只覆盖 datasource 四键，由 `maven-surefire-plugin` 注入 `spring.profiles.active=h2` 生效；H2 依赖因此降为 `test` scope 而**不是移除**——它是全部用例的共享夹具，移除它等于移除测试本身。
- **口令永远不进仓库**：`application.yml` 里 `password: ${SPRING_DATASOURCE_PASSWORD}` 且**不给兜底默认值**（兜底值就是硬编码口令，而入库的口令删不掉）；用户名与 URL 不是秘密，缺省值（`root` / 3306 的 URL）可以写。本地真值放仓库根 `.env`（`.gitignore` 已覆盖，`scripts/dev-up.sh` 自动加载且**外部环境变量优先**），入库的只有 `.env.example`（占位符）。缺凭据的启动失败由 `DataSourceCredentialsGuard` 负责；它与 `auth.code.secret` 的相同点是「绝不为缺位留一个能跑通的默认值」，不同点是 auth 用 `@ConditionalOnProperty` 把整域降级为「不存在」（端点 404），而数据源没有可降级形态，只能启动失败（`AuthProperties.java:47`）。**别指望占位符自己报错**：Spring Boot 的 placeholder 配置器是 `ignoreUnresolvablePlaceholders=true`，未解析的 `${...}` 会原样保留并真的当口令发给 MySQL，实测报 `Access denied ... (using password: YES)` 且埋在六七层 `UnsatisfiedDependencyException` 里，把"没配凭据"伪装成"口令配错了"。
- 于是两个方向都会炸，都要防：只 MySQL 能跑的语法在 `mvn test` 当场炸（测试是 H2）；**只 H2 能跑的语法测试全绿、应用真启动时才炸**——H2 的 `MODE=MySQL` 比真 MySQL 宽松，这条最容易漏。已实测的一例：`TEXT` 列写 `DEFAULT ''` H2 收、MySQL 报错误 1101（`BLOB, TEXT, ... column can't have a default value`），两边共同交集是 MySQL 8.0.13+ 的表达式默认值 `DEFAULT ('')`（`V3` 的 `content` 列用它，非空与默认值必须同时成立，否则 `PostSchemaMigrationTest` 的占位写路径读回 `null`）。所以新迁移除了 H2 下的 schema 测试，还要在真 MySQL 上空库跑一次 `spring-boot:run`，确认 V1..Vn 全部 `Successfully applied`。确实无法统一时才拆 `db/migration/common/` + 方言目录（ADR-0007）。
- 因此这些写法是**硬约束**：索引写独立语句 `CREATE INDEX idx_<table>_<cols>` / `CREATE UNIQUE INDEX uk_<table>_<cols>`（H2 没有内联 `KEY` 语法）；省略 `ENGINE` / `CHARSET` 子句（H2 不认）；不用 `TIMESTAMP`（避开 2038 与隐式时区转换）。
- 迁移的判据要在 H2 下实测：`AuthSchemaMigrationTest` 就是这个用途，新加迁移请补对应的 schema 测试，不要只做静态检查。
- 没有 seed 脚本；测试数据由用例自己造。

## 2. 表与列命名

- 表名/列名小写 `snake_case`，SQL 关键字大写。
- **现有表名单复数不一致是历史事实**：`posts`（复数）对 `spot` / `guide` / `user_account` / `recommend_slots` ……这源自规格原文，域单元接管该表时统一，**不要在新表上扩散**，也不要"顺手改名"（改名要动 RowMapper + 契约 + 缓存键，属独立变更）。
- 布尔列写 `BOOLEAN`（语义即 MySQL 的 signed `TINYINT(1)`），不用 `BIT`，不用 0/1 魔法数代替布尔。
- 时间列统一 `DATETIME(3)`，默认 `NOT NULL DEFAULT CURRENT_TIMESTAMP(3)`。

## 3. 主键、索引与外键

- 主键 `BIGINT AUTO_INCREMENT PRIMARY KEY`。
- **有天然幂等键的表直接用复合主键**，不额外造自增列：`page_view_stats` 的 `PRIMARY KEY (entity_type, entity_id, stat_date)` 是范例。
- 唯一性用 `CREATE UNIQUE INDEX uk_<table>_<cols>` 表达，并且**必须假定它是唯一真防线**：先查后插的写法在并发下"查时不存在"仍成立，唯一索引才是裁决点。所以 `DuplicateKeyException` 必须在 service 层翻译成业务错误，不能让它冒到 HTTP 层变成 500（`AuthenticationService.java:111-113`）。
- **跨域引用不建库级外键**（被引用表所有权未落主），完整性由应用层存在性校验 + `idx_` 支撑；域单元接管该表后如需硬约束另开 change 加。
- 没有 `version` 列、没有乐观锁——并发控制走 §4 的条件更新闸，不要偷偷加一套版本号列。

## 4. 幂等与并发写入：五个既有手段

按需选用，都是仓内已验证过的写法：

1. **唯一键 + `DuplicateKeyException` 翻译**——去重型插入（注册邮箱）。
2. **条件 UPDATE 当闸门**——`UPDATE ... WHERE id = ? AND status = ?`，用受影响行数判定是否抢到，状态机迁移靠它保证一次迁移只生效一次。
3. **库内原子自增**——计数类列写 `SET x = x + 1`，不在应用里读改写（避免丢更新）。
4. **复合主键表 delete + insert**——全量重算结果表（日聚合）的整批替换。
5. **先顶替再插**——同一位置/同一作用域只允许一条生效记录的场景。

## 5. 仓储实现（`Jdbc<Name>Repository`）

- `JdbcTemplate` + **positional `?`** 占位符。`NamedParameterJdbcTemplate` 实际使用为 **0 处**（ADR-0007 提过但没落地），不要因为"看起来更清晰"就引入，会和现存 6 个仓储的写法分裂。
- 列清单用具名常量集中（`JdbcUserAccountRepository.java:37` 的 `COLUMNS`），SELECT 指名列——`SELECT *` 只存在于 `JdbcRecommendSlotRepository.java:44,53,59` 三处，是已知偏离，新代码照列清单写。
- RowMapper 是**私有方法/lambda**，把 `rs.getTimestamp(col).toInstant()` 显式转 `Instant`。
- 主键回读用 `GeneratedKeyHolder` + `connection.prepareStatement(sql, new String[]{"id"})`——**指名回传列，不用 `RETURN_GENERATED_KEYS`**：H2 会把带默认值的列（如 `updated_at`）也塞进生成键，泛取会拿错值（`JdbcRecommendSlotRepository.java:67` 记录了这条）。
- 时间读写有重复：`setInstant(...)` / `instant(rs, col)` 这类私有辅助在 4 个类里各写一遍（`AuthAuditRecorder`、`JdbcAuthVerificationRepository`、`JdbcUserAccountRepository`、`JdbcUserSessionRepository`）。这是**已登记的 DRY 偏离**：现在要收敛就抽一个包内工具类，但抽取要覆盖全部四处并补测，别只改一个。

## 6. 与缓存/视图的边界

- 缓存里放的是**已序列化的对外视图**（`RankingViews.*`），不是领域对象，也不是 DB 行（ADR-0009）。改动表列时注意 `RankingCache` 里缓存的视图形状要同步。
- 视图字段是否含 `id`/`updated_at` 由契约决定（`RankingViews.java:108-122` 记录了这条裁决）：DB 有该列 ≠ 出参有该键。

## 7. 已知偏离（别照抄）

- DDL 里 `updated_at ... ON UPDATE CURRENT_TIMESTAMP(3)` 仍出现在 `V1:13`、`V1:27`、`V2:24`。约定是**写路径不依赖它**（因为 MySQL 与 H2 的该子句行为不保证一致），而不是要求删掉它。新表可以不写这个子句；改存量脚本删它则属违反"只增不改"，只能在下一次结构变更里以新迁移调整。
- `JdbcRecommendSlotRepository.java:89` 写的是 `updated_at = CURRENT_TIMESTAMP(3)`（库函数），而 auth 域四个仓储写的是 `updated_at = ?`（应用传入）。两种都能避开 `ON UPDATE` 的方言差异，但**新代码用应用传参那种**（可测、可控时钟）。
- `spot` / `guide` / `posts` 三张表是 V1 里由规格原文带来的占位表，尚未被域单元接管，命名与列风格不完整。

## 8. 引用而非重写

- 选型与双引擎策略：`context/decisions/0007-adopt-mysql-flyway-with-jdbc-template.md`。
- 精简版要点（本文是其超集）：`context/conventions.md` §"数据库与迁移（MySQL 8.0）"。
- 表结构与聚合语义的行为承诺：`openspec/specs/homepage-data-aggregation/spec.md`、`openspec/specs/homepage-top-spots/spec.md`。
- auth 域表结构与状态机承诺：`openspec/changes/add-user-authentication/`（在途）与其 delta specs。
- 视图入缓存的裁决：`context/decisions/0009-store-typed-views-in-ranking-cache-and-defer-auth-error-dto.md`。
- 分层职责（仓储是端口，实现在适配器）：`context/architecture.md`。
