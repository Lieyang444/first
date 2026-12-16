# Tasks — fix-dev-script-false-signals

前置：本变更为 `propose`，`AGENTS.md` 规则 1 把 `scripts/` 划入产品代码，故 §2 与 §3 在获得人工批准前不实施。§1 是本变更收编的**已落地改动**（2026-12-16 由用户直接指令触发，当时缺归属，见 proposal 的 Why-3），条目按实际状态勾选并附实测证据。

## 1. 收编已落地改动（补齐归属）

- [x] 1.1 `scripts/seed_homepage.sql` 方言修复：15 处 `DATEADD('DAY', ±n, CURRENT_DATE/CURRENT_TIMESTAMP)` 改为 MySQL 的 `DATE_SUB`/`DATE_ADD(..., INTERVAL n DAY)`，并删掉四行失效的 H2 理由注释、重写为准确说明（原文自陈的预案即"换回 `DATE_SUB`/`DATE_ADD`"）
  - 证据：修复前 `make dev-up` 报 `Failed to execute SQL script statement #6 of URL [file:../scripts/seed_homepage.sql]: INSERT INTO page_view_stats … DATEADD('DAY', -1, CURRENT_DATE)`，`dataSourceScriptDatabaseInitializer` 失败；修复后 `mysql -h127.0.0.1 -P3307 … < scripts/seed_homepage.sql` → `SEED_EXIT=0`，复核 `page_view_stats` 11 行、`spot` 10 行。收口全量 `make verify`（2026-12-16 14:24–14:27，日志 `/tmp/makeverify3.log`）→ `MAKE_EXIT=0`，后端 `Tests run: 676, Failures: 0, Errors: 0` + `BUILD SUCCESS`，前端 `Test Files 32 passed` / `Tests 322 passed`。
  - 边界：`seed_homepage.sql` 的唯一加载方是 `backend/src/main/resources/application-dev.yml` 的 `spring.sql.init.data-locations`；测试不吃这份脚本（surefire 注入 `profile=h2`，不加载 dev），故两侧无需共用方言，不需要做方言双份。
  - 复核：全文件 `DATEADD` 仅余 2 处命中，均在注释内（`:12`、`:15`），无残留可执行 SQL。
- [x] 1.2 五处 H2 时代残留表述改准（纯文案勘误，按 `AGENTS.md:83` 豁免条款本不需归属，一并登记）
  - `backend/src/main/resources/application-dev.yml:5-7` 与 `scripts/dev-up.sh:99`：原文称"`mvn spring-boot:run` 因插件需联网不可用"，实测 `mvn -o -B spring-boot:run` 可用（须带 `-o`）。
  - `scripts/dev-down.sh:6-9`、`scripts/dev-down.sh:128`（运行期实际打印的那行）与 `scripts/devrun-common.sh:234-235`：原文均称"后端跑内嵌 H2 内存库、数据随 JVM 退出销毁"，而 dev profile 现连真 MySQL；改后如实说明数据不随进程退出消失，且种子脚本只覆盖其保留主键区间（9xxx/8xxx/7xxx）的种子行、手工业务行不受影响。
  - 证据：`bash -n` 三个脚本均通过；改后实跑 `make dev-down` 打印的新数据说明文案正常，且该次目标端口确已无监听（该次"已全部停止"为真）。

## 2. `make dev-down` 不再谎报已停止

- [x] 2.1 `stop_service` 的"没有 pid 记录"分支补端口复核：端口空闲才报 `未在运行` 并返回 0；端口仍被占则报未停止、给出不误杀他人的下一步、返回非 0
  - 实施：该分支不再自己下结论（改为空操作落到端口复核），"未在运行"由 `ret=0` 分支在确认端口空闲后才打印，文案含端口号（`未在运行（没有 pid 记录，端口 X 空闲）`）；`ret=1` 且非 `--force` 时走 `fail`，文案区分状态（stopped 说"没有 pid 记录，但端口 X 仍被占用，不能算已停止"，避免对无进程可停的情形谎称"进程已停"）。
  - 验证：T24（无 pid 记录 + 端口被占 ⇒ 退出码非 0、输出不含"已全部停止"与"未在运行"、含"仍被占用"）由红转绿；T27 守住反方向（端口空闲 ⇒ 退 0、报"未在运行"与"已全部停止"），防修复做成过度报错。
- [x] 2.2 stale 分支按端口占用分流：端口仍被占 → **保留** pid 文件 + WARN + 返回非 0；端口空闲 → 清理陈旧状态 + 返回 0（design §2）
  - 实施：删掉 stale 分支尾部的无条件 `rm -f "$pidfile" "$markerfile"`（连带把 running 分支的 `rm -f` 一并收拢），清理统一交给端口复核结果决定：`ret=0`（空闲）清理并退 0、`ret=1`（仍被占）时 stale 保留 pid/marker 并 WARN 点名"下一轮据此继续复核端口"，非 stale 才清（running 的进程已按记录终止、stopped 本无可信记录，留着只会误导）；`--force` 成功路径补上清理，失败仍保留。
  - 验证：T26（stale + 端口被占 ⇒ 退 1 且 `backend.pid`/`frontend.pid` 都还在）转绿；T25（同场景连跑两次 ⇒ 两次都非 0、第二次不出现"已全部停止"）转绿，证明"没停成"不会被第二轮的"无状态记录"洗成成功；既有 T4（stale + 端口空闲 ⇒ 退 0、含"只清理状态"、pid 文件已清）、T7、T8、T23（失败时保留 `state.env`）保持绿，安全边界未被放宽。
  - **口径收紧（归档轮补做，见 2.5）**：本条初版把 `ret=2`（本机缺 `ss`/`lsof`）沿用原口径"清理并退 0"，即把"测不出来"当成"空闲"。这与 proposal 已批的规格措辞（无法复核时 MUST 降级为 WARN 或 FAIL，MUST NOT 输出成功措辞或以退出码 0 结束）相反，已改。
- [x] 2.5 `ret=2`（端口状态无法判定）由"清理 + 退 0"改为 `fail` + 保留全部状态记录 + 退 1
  - 起因：规格原文写的是「当该事实无法复核时，脚本 MUST 降级为 WARN 或 FAIL，MUST NOT 输出成功措辞或以退出码 0 结束」，而初版实现在 `ret=2` 分支打的是 `warn` 并 `return 0`——实现与已批准要求相反，按"实现真值入库"纪律不能靠改规格措辞掩盖，故改实现。
  - 判据对称性：同一份探测不确定性在启动侧（`require_port_free`）是直接拒绝启动（宁可不启动，单测 T6 锁着），若停止侧反而宣布已停并清状态，就是"猜不准的那一侧更宽松"，而宽松的那一侧恰是"声称已停止"这一侧。
  - 实施：`scripts/dev-down.sh:110-115` 改为 `fail "$name 端口 $port 无法确认（本机缺 ss/lsof），不能据此宣布已停止"` + 一行处置提示（装上 `iproute2`/`lsof` 后重跑，并明说"本轮未清理任何状态记录"）+ `return 1`；该分支不做任何 `rm -f`。
  - 验证：新增 T31（探测工具缺失 ⇒ 退出码非 0、输出不含"已全部停止"、含"无法确认"）、T32（同场景下陈旧 pid 句柄仍在）——两条先跑成 RED（`30 passed, 2 failed`，确认失败原因正是初版的 `warn + return 0`），改后 `bash -n` 通过、`bash tests/unit/test_devrun.sh` → `32 passed, 0 failed`，T1–T30 无回归。
- [x] 2.3 末段汇总判定保持 `[ "$RC" = 0 ]` 不变，仅因 RC 来源被修好而自然生效；"已全部停止"与 `clear_run_state` 均受其约束（design §3）
  - 复核：`:124` 的判定式一字未改；本轮改的是 RC 的取值来源（谎报那两条路径原本根本不会产生非 0 的 RC），修好后 `:120-123` 既有的注释警告才真正闭环。
- [x] 2.4 更新 `dev-down.sh` 头部的幂等口径注释，使其与新判据一致（"没有任何状态记录**且目标端口空闲** → 未在运行并退 0"）
  - 同时改掉 `stop_service` 上方那句已失效的描述（原文"stopped 直接放过——这三条分支就是幂等的全部来源"），改为"三条分支之后一律用端口复核定性"；文件顶部"清理动作"列的顺序（复核端口已释放 → 删 pid/marker/state）本轮起才与实际执行顺序一致（此前是先删后复核）。

## 3. `make dev-up` 选 jar 前复核新鲜度

- [x] 3.1 `resolve_backend` 在选定 jar 后、拼装命令前，用 `unzip -p "$jar" BOOT-INF/classes/application.yml` 与 `backend/src/main/resources/application.yml` 做 `cmp`；不一致则 WARN，文案限定为"构建物内嵌配置落后于源码，先 `make build`"（design §1；措辞 MUST NOT 暗示能检出代码漂移）
  - 实施：新增 `warn_if_jar_config_stale <jar>`，调用点在 `ok "后端启动方式：boot jar…"` 之后、`return 0` 之前。判据用 `cmp -s` 落临时文件比对——**不能**用 `$(unzip -p)`：命令替换吃掉结尾换行会让内容一致也被判成不一致，每次 `dev-up` 都喊，WARN 会退化成噪声（该陷阱已写进注释）。
  - 措辞：主行含"内嵌配置落后于源码"并给出可行动作（先 `make build` 再重启），另起一行显式限定"本检查只比对该配置文件，不判断 Java 代码是否陈旧"；全文不含"构建物可能过时/jar 可能过时/构建物落后于源码"，T30 守住这条线。
- [x] 3.2 缺 `unzip` 或 jar 内无该条目时降级为静默跳过 + 一行 WARN，MUST NOT 使 `dev-up` 失败；比较全程离线，MUST NOT 使用 mtime
  - 实施：源码 `application.yml` 不存在 → 直接返回 0；`command -v unzip` 缺失、`unzip -p` 取不到条目（非 boot jar）、`mktemp` 失败 → 各打一行 WARN 后返回 0；函数恒返回 0，不参与 `resolve_backend` 的成败判定。比较只读本地 jar 与本地源码，无网络、无重建、无 mtime。
  - 验证：T28（fixture 造出漂移 jar ⇒ 出现该 WARN 且后端 args 与 pid 仍生成）与 T29（内嵌配置逐字节一致 ⇒ 不出现该 WARN）均转绿；T11/T13/T14 用不可解析的空 `fake.jar` 走降级路径，保持绿。
  - 真实环境复核（2026-12-16）：`unzip -l backend/target/backend-0.1.0-SNAPSHOT.jar` 命中 `BOOT-INF/classes/application.yml` 1 条、`cmp` 与源码一致 → `make dev-up` 不打该 WARN（真阴性，非检查未执行）；往 `backend/src/main/resources/application.yml` 追加一行造出真实漂移后 `make dev-up` → `UP2_EXIT=0`，打印该 WARN 与限定说明行，后端 `就绪 http://127.0.0.1:8080/api/hello（6s）`、前端 `就绪（2s）`，即 WARN 未拦截启动；随后还原该文件，`git -C backend status --porcelain src/main/resources/application.yml` 为空（临时改动未残留）。

## 4. 收口

- [x] 4.1 全回路实测：`make dev-up` → `/api/hello` 探活 200 → `make dev-down` → 确认 3000/8080 无监听且 `curl` 不可达
  - 证据（2026-12-16，须在同一条命令内完成——本环境按 PID namespace 回收，命令退出即连带销毁服务，`scripts/dev-up.sh:142-145` 已记载此限制）：`UP_EXIT=0`；`curl http://127.0.0.1:8080/api/hello` → `HTTP 200`，body `{"message":"Hello from Spring Boot 4.2 backend"}`；`curl http://127.0.0.1:3000/` → `HTTP 200`；`DOWN_EXIT=0`；`ss -ltn | grep -E ':(3000|8080)'` 无命中（`NO_LISTENER_3000_8080`）；down 后 `curl` → `HTTP 000` 连接失败。
  - 该轮 `dev-down` 同时给出一条新逻辑正生效的证据：`WARN 前端 的 pid 记录已失效，但端口 3000 上的进程工作目录属本项目，确认是我的进程（pid 129）后停止` → 随后 `OK 前端 端口 3000 已释放` → 才打印"已全部停止"，即"清理与宣布"确实排在端口复核之后。
- [x] 4.2 `bash -n` 三个脚本；`npx openspec validate fix-dev-script-false-signals --strict`
  - 证据：`bash -n scripts/dev-up.sh scripts/dev-down.sh scripts/devrun-common.sh` → 全通过（`BASH_N_OK`）；`bash tests/unit/test_devrun.sh` → **`32 passed, 0 failed`**（新增 T24–T32 九条全部由红转绿，既有 T1–T23 无回归；初版为 `30 passed, 0 failed`，2.5 的口径收紧补进 T31/T32 后改为此数）；`npx openspec validate fix-dev-script-false-signals --strict` → `Change 'fix-dev-script-false-signals' is valid`。
- [x] 4.3 收口跑根 `make verify` 全绿 + `make healthcheck` 报 0 WARN 0 FAIL
  - 证据（2026-12-16，日志 `/tmp/makeverify_final.log`）：`make verify` → `MAKE_EXIT=0`；后端 `Tests run: 676, Failures: 0, Errors: 0, Skipped: 0` + `BUILD SUCCESS`；前端 `Test Files 32 passed (32)` / `Tests 322 passed (322)`。与上一轮基线逐项相等（本变更只动 `scripts/`，双端计数不变是预期结果而非漏跑）。`make healthcheck` → `healthcheck: 0 WARN, 0 FAIL`，在途变更 8 个全部判「四件套齐备」。
  - 如实登记一条口径缺口：`make verify`（`Makefile:68` → `test: test-unit` → `mvn test` + `npm test`）**不覆盖** `tests/unit/test_devrun.sh`，本变更的 TDD 护栏在收尾闸门里跑不到，已另立 backlog `wire-shell-unit-tests-into-verify` 待裁决，未擅自改 `Makefile`。
- [x] 4.4 写 `tasks/sessions/` 会话检查点，登记两条 backlog 条目（`warn-on-stale-backend-jar-in-dev-up`、`dev-down-false-success-after-pid-mismatch`）的收口与实测证据
  - `tasks/sessions/2026-12-16-apply-fix-dev-script-false-signals.md`（实施轮）；两条 backlog 条目已改 `[x]` 并就地登记落地形态、实测证据与两条实现陷阱（`$(unzip -p)` 吃结尾换行；`rm -f` 收拢到端口复核之后），原文保留作证据。
- [x] 4.5 归档（人于 2026-12-16 以「归档提交」指令授权，走 `openspec/changes/README.md` 六条）
  - 第 1 条 delta 合入：稳态规格 `openspec/specs/toolchain/spec.md` 去 delta 标题、`## ADDED Requirements` 归入既有 `## Requirements`，新增 Scenario「端口状态不可判定时按未停止处理」，并给「选用 boot jar 前复核其新鲜度」补上"不得暗示能判断代码陈旧"这条 THEN。**两处措辞按实现真值校正**（不接受与代码矛盾的条文入库）：① 原稿「无法复核时 MUST 降级为 WARN 或 FAIL」过宽——实现是 FAIL + 非 0 + 不清状态，且须与启动侧对称；② jar 新鲜度检查的"无法执行时降级 WARN 后继续启动"是刻意的例外，须写明它不参与成败判定，否则与同一 Requirement 的"不得以 0 结束"自相矛盾。
  - 第 2 条：`openspec/specs/README.md` 当前规格清单追加 `toolchain/` 的二次合入登记（含上述两处校正的口径）。第 3 条：`context/architecture.md` 新增「本地启停（dev-up / dev-down）」组件行 + 「本地启停控制流」条目，把"宣布与清理排在端口复核之后"写成承重不变式。
  - 第 4 条：`proposal.md` 状态行改 `archived（2026-12-16）`，写明两次批准的指令原文与授权边界，并如实记下本变更子模块零改动、"先子后主"退化。
  - 第 5 条：本节全部条目已勾且带证据（含 2.5 的口径收紧）。证据（2026-12-16 归档轮，日志 `/tmp/makeverify_archive.log`）：`make verify` → `MAKE_EXIT=0`，后端 `Tests run: 676, Failures: 0, Errors: 0, Skipped: 0` + `BUILD SUCCESS`，前端 `Test Files 32 passed` / `Tests 322 passed`；`bash tests/unit/test_devrun.sh` → `32 passed, 0 failed`；`npx openspec validate fix-dev-script-false-signals --strict` → `Change 'fix-dev-script-false-signals' is valid`。
  - 校验器一条 INFO 值得留下：validate 同时报 `Archive would refuse this delta: toolchain ADDED failed for header "### Requirement: 本地启停命令如实报告实际效果" - already exists`——这正是第 1 条已人工合入的机器旁证。本仓归档走 `git mv`（清单第 6 条）而非 `npx openspec archive`，故该 INFO 不影响动作；反过来说，若有人改跑 CLI 自动归档会因该 ADDED 已存在而拒，此时应确认稳态规格无误而非重复合入。
  - 第 6 条：`git mv openspec/changes/fix-dev-script-false-signals openspec/changes/archive/2026-12-16-fix-dev-script-false-signals`；提交只含本变更文件（混合文件按 HEAD 副本构造提交内容，不把他人单元的工作卷进本次提交信息），落库 sha 与提交后 `make healthcheck` 结果由随后的 docs 提交回填到 `tasks/sessions/2026-12-16-apply-fix-dev-script-false-signals.md`。
  - **清单第 6 条后半句本次不可满足，如实登记**：「提交后 `make healthcheck` 须报 0 WARN 0 FAIL **且在途变更为空**」。归档后在途仍有 7 个变更，其中 `add-auth-page-visuals`、`add-friendly-user-notices`、`add-error-request-id`、`add-openapi-integration`、`add-user-authentication`、`add-log-file-output`、`add-frontend-auth-pages` 各有未提交或待批准的工作，均不归本变更处置。「在途变更为空」是一个只有全仓单变更串行时才成立的口径，多变更并行时它不可能为真——本条按"0 WARN 0 FAIL"执行、后半句按偏离登记，未为了让数字好看而触碰其他单元的目录。
