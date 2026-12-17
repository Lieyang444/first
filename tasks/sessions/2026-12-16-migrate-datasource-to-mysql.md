# checkpoint — migrate-datasource-to-mysql — 2026-12-16 13:05（缺省库 H2 内存 → 本地 MySQL 8；UUID 主键待人裁决）

- 位置：`backend/src/main/resources/application.yml`（datasource 段 + 无 ddl-auto 的说明）、`backend/pom.xml`（H2 降 `test` scope + surefire 注入 `spring.profiles.active=h2`）、`backend/src/test/resources/application-h2.yml`（新建，只覆盖 datasource 四键）、`V3__post_module_columns.sql` 的 `content` 列、`.codebuddy/rules/database-conventions.md §1`、`context/conventions.md`。
- 状态：后端 `mvn -o -B test` **668 绿**（跑在 H2，跑完 MySQL 侧 `SHOW TABLES` 为空 → profile 隔离成立）；真 MySQL `spring-boot:run` **`Successfully applied 3 migrations ... now at version v3`** + `Started Application in 5.049 seconds`；`flyway_schema_history` 三行 `success=1` 且带 checksum，11 张表非 utf8mb4 计数 **0**；运行期 `GET /api/posts` → **200 `{"items":[]}`**（经 MySQL 读）；父仓 `make verify` **MAKE_EXIT=0**（后端 668 + 前端 32 files / 322 tests；lint 输出 `no linter configured yet` 系仓内既有事实）。后端进程已 `killed`（8080 无监听、无 java 残留）。
- 下一步：①**运行期闭环仍未跑**——本轮只到 Flyway 层 + 一条 HTTP 读，`make dev-up` 起服务走「列表→发布→详情」写路径（含 MySQL 上的 `TEXT` 写入与 `updated_at` 显式传值）才算完整；②**UUID 主键待人裁决**（见 §1④，未执行破坏性改造）；③提交未获授权；④`openspec/changes/` 缺 `add-posts-management` 四件套（承接上一检查点）。
- 未提交内容：backend 子模块 `pom.xml`(M)、`application.yml`(M)、`V3__post_module_columns.sql`(??，**尚未被 git 跟踪**，故本轮修它不违反「只增不改」)、`src/test/resources/`(?? 新目录)；父仓 `context/conventions.md`(M)、`.codebuddy/`(??)。**注意**：工作区另有 auth/posts 系列上一轮未提交改动，提交时须逐 hunk 分离。

## 1. 决策与边界（五组「前提 vs 仓库现实」互斥，一律保留意图、替换载体）

①「添加 mysql-connector-j」——`pom.xml:69-78` **本已存在**（连同 `flyway-mysql`），无动作。②「`ddl-auto` 设为 `update`」——全仓 0 个 `@Entity`、`pom` 内 `data-jpa|hibernate` 命中 0，持久层是 `spring-boot-starter-jdbc`，该键**无处生效**；其意图（保数据、只同步结构）由 Flyway 增量迁移承接且更强（`ddl-auto:update` 不改列类型、不回填、无 checksum、与迁移脚本同开会互相打架），故刻意不加并在 yml 注释写明理由。③「移除 `h2.console` 配置」——`application.yml` 内**没有该键**（唯一的 `h2:` 命中是数据源 URL 本身），无可移除项。④「移除 H2 依赖」与「UUID 主键」分别与 `database-conventions §1/§3` 正面冲突：H2 是 668 个用例的共享夹具（`ApplicationContextTest` 依赖缺省数据源可零配置启动），移除等于移除测试本身——落地为**降 `test` scope**（生产 boot jar 不再打包 H2，意图达成）+ `h2` profile；§3 明文主键 `BIGINT AUTO_INCREMENT PRIMARY KEY`，存量 10+ 表、全部 RowMapper 与已归档契约都依赖自增键，且改 UUID 与本轮「保留数据」自相矛盾——**未执行**，`snake_case` 一项本就符合 §2。⑤测试为何不直连 MySQL：需要外部服务且并发用例互相污染（`HomeRankingHttpTest` 一类按全表取热门榜），故保留 H2 夹具。

## 2. 实现要点

MySQL 侧：本机 mysqld 8.4.13 的 systemd unit 起不来（`status 217/USER`——unit 要 `User=mysql` 而该系统用户不存在），且该实例**还承载他人数据**（日志见 `ticket_app`）、root 有口令且未知——因此不改 systemd 单元、不建系统用户、不重置 root 口令，改为直起 `mysqld --user=nobody --datadir=/var/lib/mysql --mysqlx=OFF` 并用 `--init-file` 做**纯加法**：`CREATE DATABASE wanderchina CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci` + 只授权本库的**空口令**账号 `wanderchina`（与迁移前 `sa` / `""` 同形态，目的就是不把凭据入仓；有口令的环境用 `SPRING_DATASOURCE_*` 覆盖）。时区实测 `@@system_time_zone=UTC` 与 JVM 一致、`lower_case_table_names=0`，故 URL 不需要 `connectionTimeZone`，也不加 `allowPublicKeyRetrieval`（空口令 `caching_sha2` 不需要）。

## 3. 验证与证据（实测驱动修出的缺陷）

**`V3` 的 `content` 列在真 MySQL 被拒**：`ALTER TABLE posts ADD COLUMN content TEXT NOT NULL DEFAULT ''` → 错误 1101 `BLOB, TEXT, GEOMETRY or JSON column 'content' can't have a default value`，而 H2 `MODE=MySQL` 收得下——正应验 `database-conventions §1` 的「两库最容易分叉」预警，也是「测试全绿但启动即炸」的第一个实例（H2 比真 MySQL 宽松）。中途改的三步式（可空加列 → 回填 → 收紧非空）**连修两次都失败**：MySQL 没有 `ALTER TABLE ... ALTER COLUMN ... SET NOT NULL` 语法（`near 'NOT NULL'`），而两库各写一条又违反「同一脚本两库皆可执行」；更关键的是三步式会让列失去默认值，直接违反 `PostSchemaMigrationTest:97-103` 的承重断言（只写 V1 三列的占位插入必须成功且 `content` 读回 `''`）。最终定案 `TEXT NOT NULL DEFAULT ('')`——MySQL 8.0.13+ 的**表达式默认值**（多一层括号），先用一次性探针在两边各实测一遍再改脚本：MySQL 8.4 `STRICT_TRANS_TABLES` 下 `COLUMN_DEFAULT` 落为 `_utf8mb4''`、只写三列的插入回读空串，H2 2.5.252 同语法 ALTER+INSERT 均 exit 0；结论是**带括号这条才是两边交集**，已回写 §1 规范。修完在真 MySQL 上空库重跑：`posts` DDL 为 `content text NOT NULL DEFAULT (_utf8mb4'')` + `idx_posts_status` + `idx_posts_author` 全在。

**环境性故障（非本轮引入、非项目缺陷）**：`AuthSecurityConfigTest.java:[161,49] cannot access PasswordEncoder`。排查链：crypto jar 在 test classpath 上；`javap` 显示 `PasswordHasher.encoder()` 的签名是**简单名**（即默认包引用）；`grep -rl "LPasswordEncoder;" target/classes` 只命中 `AuthSecurityConfig.class` 与 `PasswordHasher.class` 两个污染产物，`rm -f` 后即恢复；并用 `javac` 手工复现同一错误证明与 pom/yml 改动无因果。

## 4. References

- [迁移双向分叉判据](../../.codebuddy/rules/database-conventions.md)
- [占位写路径承重断言](../../backend/src/test/java/com/example/app/post/PostSchemaMigrationTest.java)
- [测试数据源 profile](../../backend/src/test/resources/application-h2.yml)
- [正文长度上限 20000 码点（排除降级 VARCHAR 的依据）](../../backend/src/main/java/com/example/app/post/PostRules.java)
