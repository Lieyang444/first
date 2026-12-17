# checkpoint — datasource-credentials-from-env — 2026-12-16 13:35（数据源凭据全部改由环境变量提供；缺凭据改为启动期可诊断失败）

- 位置：`backend/src/main/resources/application.yml`（datasource 三键改 `${SPRING_DATASOURCE_*}`，`password` **无兜底默认值** + 凭据纪律注释）、`backend/src/main/java/com/example/app/DataSourceCredentialsGuard.java`（新建）、`backend/src/main/resources/META-INF/spring.factories`（新建，注册守卫）、`backend/src/test/java/com/example/app/DataSourceCredentialsGuardTest.java`（新建 4 条）、仓库根 `.env.example`（入库模板，占位符）、仓库根 `.env`（**不入库**，承载 root/123456）、`scripts/dev-up.sh`（新增 `.env` 加载块）、`.codebuddy/rules/database-conventions.md §1`、`context/conventions.md`。
- 状态：后端 `mvn -o -B test` **672 绿**（含守卫 4 条）；根 `make verify` **exit=0**（lint 为仓内既有直通 `no linter configured yet`、typecheck = `mvn compile`、后端 672 + 前端 32 files / 322 tests）。守卫**负向运行时实测**：去掉 `SPRING_DATASOURCE_PASSWORD` 后 `spring-boot:run` **6.9 s 即 exit=1**，日志只有一行 `ERROR SpringApplication -- Application run failed` + 我们的消息（含 "never provided" 与 `SPRING_DATASOURCE_PASSWORD`），`Access denied for user` 命中 **0**、`UnsatisfiedDependencyException` 命中 **0**、`Started` 命中 **0**——即"没配凭据"不再伪装成"口令配错了"。守卫**正向运行时实测**（按 `.env` 注入）：`HikariPool-1 - Start completed` → Flyway `Successfully validated 3 migrations` / `Current version of schema wanderchina: 3` → `Started Application in 4.351 seconds`，`GET /api/posts` → **200 `{"items":[]}`**；3307 上 `information_schema.processlist` 11 条连接全为 `root@localhost`，`flyway_schema_history` V1/V2/V3 三行 `success=1`。后端进程已 `killed`（8080 无监听）。
- 下一步：①**项目专属 3307 实例仍在后台跑**（task `eYAEHb`，datadir `/tmp/wanderchina-datadir`），用户继续跑应用需要它，收尾时未停；②提交未获授权；③`application-dev.yml:8` 的"`mvn spring-boot:run` 因插件需联网不可用"是**已失效表述**（本轮实测 `mvn -o -B spring-boot:run` 离线可跑通），刻意未改以守范围，下次动该文件时顺手修；④上一轮遗留：`make dev-up` 写路径闭环、UUID 主键 vs `database-conventions §3` 的 `BIGINT AUTO_INCREMENT`（待裁决）、`openspec/changes/` 缺 `add-posts-management` 四件套。
- 未提交内容：backend 子模块 `application.yml`(M)、`DataSourceCredentialsGuard.java`(??)、`META-INF/`(??)、`DataSourceCredentialsGuardTest.java`(??)；父仓 `scripts/dev-up.sh`(M)、`context/conventions.md`(M)、`.env.example`(??)、`.codebuddy/`(??)，**`.env` 经 `git check-ignore` 实测命中 `.gitignore:10` 且未被跟踪**。**注意**：工作区另有 auth/posts 系列上一轮未提交改动，提交时须逐 hunk 分离。

## 1. 决策与边界（「前提 vs 环境现实」互斥，一律保留意图、替换载体）

用户要求「用户名 `root`、口令走环境变量、本地值 `123456`、所有敏感信息引用皆如此」。前三条全部落地；唯一冲突在**承载 root/123456 的那台 MySQL**：本机 3306 上是一个**不属于本项目的共享实例**（承载他人数据），其 `root@localhost` 口令既不是 123456 也改不了——无 `CREATE USER`/`ALTER USER` 权限、无 `mysql.user` 读权限、pid 文件里的 PID 在本沙箱 `/proc` 视野外无法带 init-file 重启，且该实例 established 连接为 0（动了没人能提醒）。因此**不碰共享实例、不试别人口令、不改他人凭据**，改为另起项目专属实例：`mysqld --initialize-insecure --user=nobody`，`port=3307`、`socket=/tmp/wanderchina3307.sock`、`datadir=/tmp/wanderchina-datadir`，`--init-file` 里 `ALTER USER 'root'@'localhost' IDENTIFIED BY '123456'` + 建 `utf8mb4_0900_ai_ci` 库。实测 root/123456 走 TCP 成功（`root@localhost`，MySQL 8.4.13），错口令被 1045 拒。`.env` 里因此带一行指向 3307 的 URL 并写明理由；**真机上删掉该行即回落 `application.yml` 的缺省 3306**，用户名与口令不变。

另外三条刻意取舍：①**不给 `password` 兜底默认值**——能跑通的默认口令就是硬编码入库，且会把"没配凭据"伪装成"凭据正确"；②`.env` 不入库、只入库 `.env.example` 占位符；③**测试不连真 MySQL**（继续走 `application-h2.yml` 内嵌库），守卫对非 `jdbc:mysql` 直接放行，否则每个 `@SpringBootTest` 会在上下文启动期被自己的守卫炸掉。

## 2. 实现要点

`application.yml` 三键：`url: ${SPRING_DATASOURCE_URL:jdbc:mysql://localhost:3306/wanderchina}`、`username: ${SPRING_DATASOURCE_USERNAME:root}`（URL 与用户名不是秘密，缺省值可入库）、`password: ${SPRING_DATASOURCE_PASSWORD}`（无缺省）。凭据进进程只有两个入口：外部环境变量，或 `scripts/dev-up.sh` 里新增的 `.env` 加载块——逐行读 `$DEVRUN_ROOT/.env`、跳过空行与 `#` 注释、**仅当同名环境变量为空才 export**（外部环境变量优先），两个方向都实测过：无外部变量取到真值、外部显式 `export` 时不被覆盖。

守卫选 `EnvironmentPostProcessor` 而非 `@Component`：bean 的实例化顺序不保证早于 `FlywayMigrationInitializer`，而"早于第一次连库"正是这条守卫的全部价值。判据只认**解析不出来的占位符**：`SPRING_DATASOURCE_PASSWORD=`（显式空串）是操作者"这台库用空口令"的意图，属合法配置，拦掉会让本地空口令库起不来；只有"从来没提供过"才是缺配置。

## 3. 验证与证据（实测驱动修出的三个坑）

**坑一（编译）**：Spring Boot 4.2 里接口 FQN 是 `org.springframework.boot.EnvironmentPostProcessor`，不是 3.x 的 `org.springframework.boot.env.*`；首跑因 import 错 `cannot find symbol`。签名 `postProcessEnvironment(ConfigurableEnvironment, SpringApplication)` 未变。

**坑二（注册）**：它**仍走 `META-INF/spring.factories`** 的 `org.springframework.boot.EnvironmentPostProcessor=` 键，不是自动配置那套 `*.imports`——先建的 `.imports` 文件会**静默不生效**（守卫不跑、症状退化成旧报错），已删除。

**坑三（判据读法，也是那条红测试的真因）**：原本用 `environment.getProperty(key, "")` 取值再判 `contains("${")`，但 `AbstractPropertyResolver.ignoreUnresolvablePlaceholders` **默认 false**，所以变量缺位时这个读法**先抛** `org.springframework.util.PlaceholderResolutionException`，我们那条带指令的消息永远走不到；真实启动时同样如此。这与坑四那个"会忽略未解析占位符"的 embedded value resolver 是**两个解析器、两种行为**，写代码时极易当成一个。修法：先遍历 `environment.getPropertySources()` 取**未解析的原始声明值**，仅当它含 `${` 时才用 `environment.resolveRequiredPlaceholders(...)` 判可解析性，捕获异常后换成我们自己的 `IllegalStateException`（消息含原始占位符字面量与 `ex.getPlaceholder()`）。`PlaceholderResolutionException` 在 7.1 里 `extends IllegalArgumentException` 且公开 API 只有 `getPlaceholder()` / `getValues()`。

**扫描结论**：排除测试后全仓凭据字面量命中 **10 处**，逐条看全是变量赋值（`this.secret = secret`、`header.substring(...)`）与测试桩（`'test-access-token'`），生产配置与代码 **0 处硬编码凭据**。`123456` 在入库文件里的唯一生产命中是 `PasswordPolicy.java:67` 的弱口令**黑名单** `TOP_PASSWORDS`（不是凭据），其余命中全在 `src/test/java` 夹具与 `.env`（已 gitignore）；`.run/playwright-report/index.html` 的命中属打包产物（`.gitignore:27` 覆盖）。

## 4. References

- [数据源凭据纪律](../../.codebuddy/rules/database-conventions.md)
- [凭据守卫](../../backend/src/main/java/com/example/app/DataSourceCredentialsGuard.java)
- [守卫判据的四条边界用例](../../backend/src/test/java/com/example/app/DataSourceCredentialsGuardTest.java)
- [.env 注入入口（外部环境变量优先）](../../scripts/dev-up.sh)
- [入库的凭据模板](../../.env.example)
- [auth 域无默认凭据的先例](../../backend/src/main/java/com/example/app/auth/AuthProperties.java)

## 追加（13:55）— 主机声明的「主从复制 + 读写分离 + MySQL Router」：检测结果与适配

**检测结论：这台机器上看不到 Router，也看不到主从。** 证据链：`mysqlrouter`/`mariadb-router`/`proxysql`/`maxscale`/`haproxy` 全部未安装；Router 标准端口 6446/6447/6448/6449 与 mysqld 的 33060/33061 均未监听（`ss -ltn` 全量只到 3306/3307 与无关服务）；无 socket 模式的 Router（全盘 `*.socket`/`*router*.sock` 只命中本项目自己的 `/tmp/wanderchina3307.sock`）；无 `/etc/mysqlrouter/`；`/var/lib/mysql` 下**没有 `mysql_innodb_cluster_metadata`**（Router 的必需元数据库）；该实例有 binlog（7 个文件，8.x 默认开）但**零个 relay log / connection metadata**，即从未配过副本；`/etc/mysql/mysql.conf.d/mysqld.cnf:80` 的 `server-id` 还是注释态；`mysql.service` 状态 `failed`。对全部监听端口做 MySQL 握手探针，无一响应 MySQL 协议。

**因此按「保留意图、替换载体」落地**：自建一主一从来验证（3307 主 + 3308 从，`CHANGE REPLICATION SOURCE TO` 从 `binlog.000001` pos 4 起，`GET_SOURCE_PUBLIC_KEY=1`）。Router 本体装不了（沙箱无网络，maven 侧对 `127.0.0.1:43925` 代理一律 connection refused），所以**验证对象是"应用对只读节点的判定"，不是 Router 的行为**。

**实测出的真实故障形态（本轮最值钱的发现）**：把 URL 指向 `super_read_only=ON` 的从库，应用**照常启动**——`HikariPool-1 - Start completed` → Flyway `Current version of schema wanderchina: 3`（schema 是复制来的，无 DDL 可执行）→ `Started Application in 4.526 seconds` → `GET /api/posts` **200**；只有第一个写请求才以 `ERROR 1290 ... --super-read-only option so it cannot execute this statement` 失败。也就是"连错端点"不产生任何启动期信号，静默降级成只读实例。

**适配三处**：① 新增 `DataSourceTopologyGuard`（`@Component` + `InitializingBean`，`DatabaseMetaData.getURL()` 非 `jdbc:mysql` 整体跳过以护住 H2 夹具），探 `@@port/@@server_id/@@read_only/@@super_read_only/@@hostname`，先打一行 INFO（经 Router 时这是唯一能确认"这条连接落在哪台"的手段），只读则抛 `IllegalStateException` 并点名 6446/6447。判据取"是否可写"而非 `server_id` 这类静态身份——Router 之后背后实例会变，可写性才是唯一稳定可观测的事实。② `spring.datasource.hikari` 三项（keepalive 300000 / idle 600000 / max-lifetime 900000）：Router 把每条连接钉在一个后端、拓扑变化时直接拆连接，需要池自己周期性换血。③ `.env.example` 与 `context/conventions.md` 写死不变量「单池必须指向可写主库；读流量的分发交给 Router，应用不自建读池」——自建读池就得自己处理读己之写，而发布后立刻读列表/榜单的用例全都要求读己之写。

**验证**：4 条新单测（H2 跳过 / 只读必拒 / 可写放行 / 仅 `read_only` 也拒），后端 `mvn -o -B test` **676 绿**。端到端负向（URL→3308）：`exit=1`、`Started Application` 命中 **0**，日志给出 `datasource target host=ubuntu26 port=3308 server_id=2 read_only=true super_read_only=true` 与指向 6446 的消息，且 `option so it cannot execute this statement` 命中 **0**（1290 不再留给用户）。端到端正向（URL→3307 经 `.env`）：探测行 `port=3307 server_id=1` + Flyway v3 + `Started Application in 4.28 seconds` + `GET /api/posts` 200。链路证明：主库插一条 `published` 帖 → 应用 GET 立刻读到（`id=1`）→ 2 s 内从库回放出同一行 → 从库上直写被 1290 拒 → 删行后应用回到 `{"items":[]}`。探针数据已清干净（`repl_probe` 库已 DROP，`wanderchina` 表数主从均 11）。

**踩坑（已修，值得记住）**：`spring.datasource.hikari.*` **直绑 `HikariConfig` 的 `long` 毫秒 setter，不认 Spring 的 Duration 写法**——先按习惯写 `idle-timeout: 10m`，结果 `NumberFormatException: For input string: "10m"`，`Could not bind properties to 'HikariDataSource'` 连带炸掉 **429** 个用例（且首个报错点显示为 `dataSourceTopologyGuard` 的构造依赖，极易误判成新守卫的锅）；改毫秒值后 676 全绿。

**遗留与裁决**：① Router 本体无法在本环境安装/验证，若主机确有 Router，需给出读写端点与一个可连账号，才能把 `SPRING_DATASOURCE_URL` 指过去并用探测行复验落点；②本机一主一从仍在后台运行（主 task `eYAEHb` = 3307、从 task `q6A8tE` = 3308），从库的 `super_read_only=ON` 是运行时 `SET GLOBAL` 设的、进程重启即失效；主库留了复制账号 `repl@'%'`（口令 `repl-local-only`，只服务本机复制链路，不是应用凭据）；③ 若要真正吃到读分流，需给读路径加 `@Transactional(readOnly=true)`（Connector/J 会译成 `SET SESSION TRANSACTION READ ONLY`，Router 据此分流），但会让"发布后立刻读"读到旧数据，**建议不做**——2026-12-16 用户裁决「按照你的建议来」，即**不做**。

## 收口（14:40）— 三项待裁决全部落定

用户裁决「按照你的建议来」，三条建议按原样执行，无代码改动：① 读分流**不下沉应用**（不自建读池、不给读路径加 `@Transactional(readOnly=true)`），理由与备选比较升格为 [ADR-0010](../../context/decisions/0010-leave-read-splitting-to-router-and-keep-one-writable-pool.md)，`context/conventions.md` 数据源段补了指回，防止后来人重开；② 本机一主一从（3307 主 / 3308 从）**保留运行**，供后续跑应用与复现读写分离行为，从库 `super_read_only` 仍是运行时设置、重启即失效；③ `SPRING_DATASOURCE_URL` 继续指可写主库 3307（`.env`），Router 端点约定只写在 `.env.example` 与 conventions 里作为将来 Router 到位时的目标形态。

Router 端点与可连账号仍缺——用户未提供，视为本环境无 Router；若日后给出，切换动作只有改 `.env` 一行 + 用探测行 `datasource target host=... port=... server_id=...` 复验落点，无需新依赖。
