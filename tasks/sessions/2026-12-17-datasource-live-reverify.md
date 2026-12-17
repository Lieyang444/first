# checkpoint — 数据源活库复验 + 任务台账收口 — 2026-12-17 02:40（重启 3307 项目实例，把 #11/#15/#16 三条活库证据重新跑实；顺带纠正上一轮的错误环境断言）

- 位置：本轮**只动文档**——`tasks/backlog.md`（新增「数据源迁移与凭据（两个未立台账单元的补记）」一节 + 一条待办 `backfill-datasource-units-change-ledger`）、本检查点。`src/`、`tests/`、`scripts/`、两个子模块指针**零改动**（`git status` 里 `backend`/`frontend` 的 `m` 是前几轮未提交的子模块内容，非本轮引入）。
- 触发：用户问「检测是否还有任务未完成」→ 检出 7 条陈旧在途项（`#9 #11 #12 #14 #15 #16 #17`，源自 12-16 两轮数据源工作）；随后用户授权两件事：① 重启 3307 做活库复验，② 两个未立台账单元的处置「按建议来」。
- 状态：**三条活库证据全部当日复验通过**（详数据见 §2），任务台账相应收口为 `#9 #12 #14 #17`（今日实检即成立）+ `#11 #15 #16`（本轮活库实测成立）全部 completed；本轮之后**没有新的未完成单元**。

## 1. 先更正一处我上一轮的错误断言（重要，避免下次又被误导）

上一轮我说过「本机 MySQL 的 3307/3308 两个项目专属实例按前一轮裁决仍在运行」——**这句话是假的**。本轮开局探测：`3306 CLOSED`、`3307 CLOSED`、`3308 CLOSED`，`ss -lntp | grep -E "3306|3307|3308"` 为空，`pgrep -x mysqld` 无进程。之前那次「看到 mysqld 进程」其实是我自己那条 harness 命令行里含 `mysqld` 字样被 `ps | grep` 自匹配——**`ps|grep` 不能作为服务在跑的证据，要用 TCP 端口探测或 `ss -lntp`**。

顺带查清两件环境事实，下次别当持久资源：① 项目实例的 `datadir=/tmp/wanderchina-datadir` 在 `/tmp`，**机器重启即失**，不能把「库已经建好」当成可依赖的长期状态；② `.env` 里 URL 指 3307 而不是缺省 3306 的理由仍然成立（3306 是**不属于本项目的共享实例**，其 `root@localhost` 口令既不是本项目口令也改不了：无 `CREATE USER`/`ALTER USER` 权限、进程在本沙箱 `/proc` 视野外无法带 `--init-file` 重启），所以**不要试图改用 3306**；③ 12-16 检查点提到的 3308 是从库（`super_read_only=ON`），本轮**没有重建**——复验只需要可写主库，且把 3308 填进 `.env` 会被 `DataSourceTopologyGuard` 拒（那是设计如此）。

## 2. 三条活库实测（命令、原样日志、判据）

**重启配方**（`mysqld` 由 12-16 检查点 §1 记录的方式重新拉起，只是这次库已存在、不需要 `--initialize-insecure` 也不需要 `--init-file`）：
`/usr/sbin/mysqld --no-defaults --user=nobody --datadir=/tmp/wanderchina-datadir --port=3307 --bind-address=127.0.0.1 --socket=/tmp/mysql3307.sock --pid-file=/tmp/mysql3307.pid --mysqlx=OFF --log-error=/tmp/mysql3307.log`
以受管后台任务启动，第 1 次探测 `3307 OPEN`（<1 s）。版本 `8.4.13-0ubuntu0.26.04.1`。

**① #15「`.env` 里的 root 凭据真实可用」**：按 `.env` 注入，`mysql --protocol=TCP -h 127.0.0.1 -P 3307 -uroot -p"$SPRING_DATASOURCE_PASSWORD"` → `connect=OK port=3307 version=8.4.13-0ubuntu0.26.04.1 read_only=0 super_read_only=0 user=root@localhost`；现网 `wanderchina` 库 **11 张表**在位。凭据链路成立，且**口令字面量全程没有出现在任何命令行或日志里**（一律 `-p"$SPRING_DATASOURCE_PASSWORD"` 变量引用）。

**② #11「空库跑通 V1/V2/V3」**：刻意**不动现网 `wanderchina`**，另建同规则的空库 `CREATE DATABASE wanderchina_verify CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci`（建库前实测表数 0），把后端指向它启动。原样日志：`Database: jdbc:mysql://127.0.0.1:3307/wanderchina_verify (MySQL 8.4)` → `Schema history table ... does not exist yet` → `Migrating schema ... to version "1 - homepage aggregation"` / `"2 - user authentication"` / `"3 - post module columns"` → **`Successfully applied 3 migrations to schema wanderchina_verify, now at version v3 (execution time 00:00.280s)`**。落库侧复核 `flyway_schema_history`：**三行 `success=1`**，checksum `1022884024` / `-141534365` / `1763578079`，表数 11。
跑之前先做了件该做的事：验的是 boot jar，所以逐字节比对 jar 里的迁移与工作树源码——V1 `a04eae972713181e` / V2 `0a493dfb3ca5b7c5` / V3 `1a105758ccd819c2` **三个 sha256 前缀全一致**（jar 的 mtime 被 reproducible build 归一成 1980-02-01，**不能拿 mtime 判新鲜度**，只能比字节）。
顺带把 #12 的规范符合性在**真库**上又钉了一遍：`information_schema.columns` 查得 `posts.id` = `bigint` + `extra=auto_increment`，符合 `database-conventions §3` 的 `BIGINT AUTO_INCREMENT`。

**③ #16 正向 + fail-fast 负向**：正向——同一份 jar 指空库 `Started Application in 5.503 seconds (process running for 6.259)`，且守卫照常打印节点身份行 `c.example.app.DataSourceTopologyGuard : datasource target host=ubuntu26 port=3307 server_id=1 read_only=false super_read_only=false`（即"只连可写主库"这条断言在真库上确实执行到了）。负向——`env -u SPRING_DATASOURCE_PASSWORD` 指向第三个空库 `wanderchina_failfast` 启动：**exit=1，耗时 1 s**，栈里 `java.lang.IllegalStateException: spring.datasource.password is still the unresolved placeholder '${SPRING_DATASOURCE_PASSWORD}' ... Refusing to start ...` `at com.example.app.DataSourceCredentialsGuard.postProcessEnvironment(DataSourceCredentialsGuard.java:58)`（`Caused by: PlaceholderResolutionException ... :55`），**并且该库表数 = 0**——这条比 12-16 那次多证一层：守卫是 `EnvironmentPostProcessor`，**跑在 Flyway 之前**，所以"没配凭据"既不会走到建表、也不会伪装成 `Access denied`。耗时从 12-16 的 6.9 s 降到 1 s 属正常波动（那次含 `spring-boot:run` 的插件开销，这次是 `java -jar`）。

**清理**：`DROP DATABASE wanderchina_verify; DROP DATABASE wanderchina_failfast` → 剩余 `wanderchina%` 库数 = 1（只剩现网库）；`mysqladmin ... shutdown` **优雅关停**（不是 SIGKILL，保 datadir 一致）→ `3307 CLOSED`、`pgrep -x mysqld` 无进程。**不留常驻服务**，符合本轮授权口径。

## 3. 两个未立台账单元的裁决（授权范围内，按建议执行）

`migrate-datasource-to-mysql` 与 `datasource-credentials-from-env` 改了 `src/` 但无 `openspec/changes/` 目录，形式上违反 `AGENTS.md:83`。我的裁决是**不做两份追溯性四件套补建**，改为在 `tasks/backlog.md` 登记一条 `backfill-datasource-units-change-ledger`，把「缺的只是 openspec 形式件、durable 规格已在 `context/conventions.md:51-53` + ADR-0010、归属证据在两份 12-16 检查点」写清，并给出重开条件（要把数据源行为纳入 `openspec validate` 机器校验面，或 `add-ci-pipeline` 要把"每个 src 改动都有 change"做成 CI 断言）。依据：追溯性补建的收益取决于"规格是否无处可寻"——`add-posts-management` 那次确实无处可寻，本条不是；补两份回顾性四件套属纯文书，边际收益低于成本。这是**登记偏差**而非抹平偏差，任何人不同意可以直接按该条的重开条件开工。

## 4. 闸门与遗留

`make verify` **exit=0**（3 m 18 s；后端 `Tests run: 676, Failures: 0, Errors: 0, Skipped: 0` + `BUILD SUCCESS`，其中 `DataSourceCredentialsGuardTest` 4 条在跑；前端 `Test Files 32 passed (32)` / `Tests 322 passed (322)`；日志 `/tmp/verify-datasource-reverify.log`）。`make healthcheck` **0 WARN, 0 FAIL**、exit 0（doctor 16 OK、8 个命令面 target OK、7 个在途变更四件套齐备）。本轮只有文书改动，两道闸门仍按纪律跑。注意 `make verify` 跑的是**工作树**，所以它绿不等于 HEAD 绿（见 backlog `fix-backend-head-test-source-compile-breakage`）。遗留项**没有新增**，仍是既有的那几条：`land-posts-domain-code-after-auth-unit` 与 `fix-backend-head-test-source-compile-breakage`（互为前置，帖子域代码按裁决留工作树未提交）、`align-posts-contract-with-implementation`（契约四处错位 D-9 ①–④）、`wire-shell-unit-tests-into-verify`（待用户裁决，未开工）、本轮新增的 `backfill-datasource-units-change-ledger`（裁决为登记不补建）。
**未提交**：本轮两处文书改动未落库——本轮授权只覆盖「活库复验」与「两单元处置方式」，未覆盖提交；需要落库请明说。提交时注意 `tasks/backlog.md` 工作树里还带着前几轮的未提交 hunk，须按既有做法逐 hunk 分离（`git show HEAD:<file>` → 只叠加本轮 hunk → `git hash-object -w` → `git update-index --cacheinfo`），**不要整文件 `git add`**。
