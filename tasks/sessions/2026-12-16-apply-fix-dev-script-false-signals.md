# checkpoint — apply 变更 fix-dev-script-false-signals（dev 启停脚本不再谎报）— 2026-12-16 15:05

- 位置：改 `scripts/dev-down.sh`、`scripts/dev-up.sh`、`tests/unit/test_devrun.sh`（新增 T24–T30）、`tasks/backlog.md`（两条收口 + 一条新登记）、本变更 `proposal.md` 状态行与 `tasks.md` 勾选。双端产品代码零改动。
- 状态：`bash tests/unit/test_devrun.sh` → **30 passed, 0 failed**；`npx openspec validate fix-dev-script-false-signals --strict` → valid；`make verify` → **MAKE_EXIT=0**（后端 `Tests run: 676, Failures: 0, Errors: 0` + `BUILD SUCCESS`，前端 `Test Files 32 passed` / `Tests 322 passed`，日志 `/tmp/makeverify_final.log`）；`make healthcheck` → **0 WARN, 0 FAIL**。§1–§4.4 完成，§4.5 归档须提交授权，故变更仍如实留在 `openspec/changes/` 显示在途。

## 1. TDD 轨迹，含一次"假红"

先在 `tests/unit/test_devrun.sh` 追加七条断言（未改任何脚本）→ `26 passed, 4 failed`，红的正是四条待修行为：T24（无 pid 记录但端口被占不得宣布已停止）、T25（重复执行不把谎报洗成成功）、T26（端口被占期间保留 pid 句柄）、T28（jar 内嵌配置落后时 WARN 且仍启动）；同时三条护栏先绿——T27（端口空闲时幂等口径不变）、T29（配置一致时不产生 WARN）、T30（WARN 文案不得暗示覆盖代码漂移），它们是防止把修复做成过度报错/过度声明的边界。改完后 `30 passed, 0 failed`，既有 T1–T23 无回归（尤其 T4/T7/T8/T20/T21/T22/T23：陈旧 pid 只清状态、端口未释放必失败并提示 `--force`、按 `state.env` 记录的真实端口复核、失败时保留 `state.env`）。

一处必须记下的假红：T29 起初判红，原因不在脚本而在**断言**——我照 T28 的写法要求 `dev-up` 退出码为 0，但该桩把 `DEVRUN_READY_TIMEOUT=0` 用于让就绪等待走失败分支，前端桩必然"中途退出"使 `dev-up` 整体退 1（既有 T11/T14 因此从不断言退出码）。T28/T29 改为断言"后端 args 与 pid 已生成"（证明 WARN 未拦截启动）+ grep 输出，**改的是断言而不是脚本**，没有为了让测试变绿去动被测方。

## 2. dev-down：把"清理"和"宣布"都挪到端口复核之后

原缺陷的两行根因：`stop_service` 的"没有 pid 记录"分支 `ok "…未在运行（没有 pid 记录）"; return 0` 全程不碰端口；`stale` 分支尾部无条件 `rm -f "$pidfile" "$markerfile"`。改法是收拢，不是加判定——三处状态分支都只负责"该动的进程动一动"，**是否算停成功、以及 pid/marker 该不该留，统一由随后的 `port_probe` 结果决定**：`ret=0`（端口确认空闲）才打结论并清理；`ret=2`（本机缺 ss/lsof）沿用原口径清理后退 0；`ret=1`（仍被占）一律非 0，其中只有 `stale` 保留 pid/marker 并 WARN 点名"下一轮据此继续复核端口"，`running`（进程已按记录终止过）与 `stopped`（本就没有可信记录）照旧清掉，留着只会误导下一轮。`--force` 成功路径补上清理、失败保留。

末段 `[ "$RC" = 0 ]` 那道闸（`:124`）一字未改，本轮修的是喂给它的值，所以"已全部停止"与 `clear_run_state` 第一次真正受端口事实约束——文件 `:120-123` 那段早已写明此危害的注释，从此才算闭环。措辞也按状态分开：无记录却端口被占时说"没有 pid 记录，但端口 X 仍被占用，不能算已停止"，不再对根本无进程可停的情形谎称"进程已停"；端口确认空闲才说"未在运行（没有 pid 记录，端口 X 空闲）"。头部两处注释同步改掉（幂等口径改以"目标端口空闲"为判据；`stop_service` 上方"stopped 直接放过——这三条分支就是幂等的全部来源"已失效）——改代码不改这两段，下一个人仍会照旧口径理解这套脚本。

## 3. jar 内嵌配置检查：判据只有一个，且有两个坑

`scripts/dev-up.sh` 新增 `warn_if_jar_config_stale <jar>`，调用点在 `resolve_backend` 打出"后端启动方式：boot jar"之后。两个坑都值得留字：① 比较**必须**落临时文件再 `cmp -s`——`$(unzip -p …)` 会吃掉结尾换行，内容逐字节一致也会被判成不一致，于是每次 `dev-up` 都喊，WARN 退化成噪声、真漂移时再没人看（T29 就是锁这一条）；② mtime 判据在此直接反向（Maven 可重现构建把 jar 条目时间归零成 `02-01 00:00`，实测该 jar 的 mtime 永远早于任何源文件）。降级口径：缺 `unzip`、jar 内无该条目、`mktemp` 失败，各打一行 WARN 后返回 0，函数恒返回 0 不参与 `resolve_backend` 成败判定——启停脚本的可用性优先于检查完备性（该路径由既有的空 `fake.jar` 用例 T11/T13/T14 顺带覆盖）。文案限定成"内嵌配置落后于源码"，并另起一行声明"本检查只比对该配置文件，不判断 Java 代码是否陈旧"；T30 用 grep 锁住 `scripts/` 内不得出现"构建物可能过时/jar 可能过时/构建物落后于源码"，因为代码漂移需要构建指纹，那是 Out of Scope。

两侧都做了真环境验证，不只看 fixture：真实 jar `unzip -l` 命中该条目 1 条、`cmp` 与源码一致 → `make dev-up` 不打该 WARN（确认为真阴性、检查确实跑到）；往 `backend/src/main/resources/application.yml` 追加一行造出真实漂移 → `UP2_EXIT=0`，WARN 与限定说明行都打出、前后端仍就绪（WARN 不拦启动）；随后还原该文件，`git -C backend status --porcelain src/main/resources/application.yml` 为空，临时改动无残留。

## 4. 全回路实测与一条环境教训

`make dev-up` → `UP_EXIT=0`；`curl http://127.0.0.1:8080/api/hello` → **HTTP 200**，body `{"message":"Hello from Spring Boot 4.2 backend"}`；前端 `/` → **HTTP 200**；`make dev-down` → `DOWN_EXIT=0`，`ss -ltn` 对 3000/8080 零命中，down 后 `curl` → HTTP 000 连接失败。这一轮还顺带给了新逻辑正生效的现场证据：`WARN 前端 的 pid 记录已失效，但端口 3000 上的进程工作目录属本项目，确认是我的进程（pid 129）后停止` → `OK 前端 端口 3000 已释放` → 才出现"已全部停止"，即清理与宣布确实排在端口复核之后。

环境教训（第一次探活扑空后查明）：本执行环境按 PID namespace 回收，**命令退出即连带销毁 `dev-up` 拉起的服务**，`scripts/dev-up.sh:142-145` 早已记载（所以 `nohup`/`setsid` 都留不住）。第一次我按"up 与 curl 分两条命令"跑，`curl` 得到 HTTP 000，看着像回归其实是被回收。凡要做 up→探活→down 的全回路，MUST 在**同一条命令内**串完，否则测的是环境回收而不是脚本。

## 5. 一次自己的编辑事故，和一条覆盖缺口

编辑 `dev-down.sh` 的 stale 分支时，我把收尾的 `;;` 写进了注释行尾（`# …保留口径见下面 ret=1 的保留口径）。 ;;`），注释吞掉了 case 分支终止符——`bash -n` 当场抓到并立刻改回独立行。这条记下来是因为 T1（三脚本 `bash -n`）作为单测第一条确实承担了这类语法兜底，别嫌它"太简单"就删。

另一条是覆盖缺口，不是本轮引入但被本轮暴露：`make verify`（`Makefile:68` `verify: lint typecheck test` → `:44` `test: test-unit` → `:37-39` 只有 `mvn test` + `npm test`）**不跑** `tests/unit/test_devrun.sh`。也就是说 `scripts/` 这个产品代码的关键缺陷（退出码谎报）改坏了，收尾闸门不会变红。已登记 backlog `wire-shell-unit-tests-into-verify` 并写明接入前需先裁决的两件事（`Makefile:37` 那句"合计目标 < 60s"注释实测已失真——本次 verify 里前端单项 `styling.test.mjs` 就 138s、合计 3m15s；以及 `test_devrun.sh` 含 fifo 同步起的真实活进程与进程组操作，进 CI 容器需确认无副作用）。未擅自改 `Makefile`：接入会牵动耗时口径与 `harness/commands.md` 三处登记，属另一件需裁决的事。

## 6. 未提交内容与下一步

> **本节两条结论已失效，保留原文作证据**：「未提交、未归档」与「下一步仍取决于人工：① 提交授权」都止于实施轮。人随后以「归档提交」放行，归档六条已走完、两个 sha 已落库，现状看 §7 与 §8。

根仓改动：`scripts/dev-down.sh`、`scripts/dev-up.sh`、`tests/unit/test_devrun.sh`、`tasks/backlog.md`、本变更 `proposal.md`/`tasks.md`、本检查点；`scripts/devrun-common.sh`、`scripts/seed_homepage.sql`、`backend/src/main/resources/application-dev.yml` 延续上一轮（数据源迁移与 H2 残留文案勘误）。三个仓库暂存区均为空，**未提交、未开 PR、未归档**（沿用「先忽略，继续执行任务」的搁置裁决）。`.run/` 已被 `.gitignore` 忽略，本轮 up/down 不污染工作树。

下一步仍取决于人工：① 提交授权 → 才能走本变更 §4.5 归档六条（delta 合入 `openspec/specs/toolchain/spec.md`、更新 `specs/README.md` 与 `context/architecture.md`、状态行改 archived、`git mv` 入 `archive/`、提交后 `make healthcheck` 归零）；② `backfill-add-posts-management-change` 同样卡在提交授权。环境：3000/8080 收尾时确无监听，3307 主与 3308 从按既有裁决保留运行。

## 7. 归档轮（2026-12-16，人给出「归档提交」指令后）

授权范围是**本变更的归档动作 + git 提交**，不含开 PR、不含其他单元的待提交工作。

**提交前重跑（因 `ret=2` 口径收紧改了 `scripts/dev-down.sh`）**：`make verify` → `MAKE_EXIT=0`，后端 `Tests run: 676, Failures: 0, Errors: 0, Skipped: 0` + `BUILD SUCCESS`，前端 `Test Files 32 passed` / `Tests 322 passed`（日志 `/tmp/makeverify_archive.log`）；`bash tests/unit/test_devrun.sh` → `32 passed, 0 failed`；`npx openspec validate fix-dev-script-false-signals --strict` → valid。

**实现真值的一处补正（归档轮发现，非实施轮）**：`port_probe` 返回 2（本机缺 `ss`/`lsof`）在实施轮按"沿用原口径清理后 `warn` + 退 0"处理，而本变更 delta spec 的已批措辞是「无法复核时 MUST 降级为 WARN 或 FAIL，MUST NOT 输出成功措辞**或以退出码 0 结束**」——实现与已批要求相反。改法是让实现服从要求而不是放宽措辞：`dev-down.sh:110-115` 改为 `fail` + 不做任何 `rm -f` + `return 1`，并新增 T31/T32 先跑成 RED（`30 passed, 2 failed`）再改。判据对称性：同一份探测不确定性在 `require_port_free` 是拒绝启动（T6），停止侧不得更宽松。详见归档件 `design.md` §6 与 `tasks.md` 2.5。

**提交范围纪律**：工作树混着其他单元的未提交工作，其中 `openspec/specs/README.md`、`context/architecture.md`、`tasks/backlog.md` 同时带着 `add-friendly-user-notices` / `add-user-authentication` / `add-posts-management` 的改动。这三份文件**不动工作树**，改为从 HEAD 取副本、只叠加本变更的编辑、`git hash-object -w` + `git update-index --cacheinfo` 直接构造索引项，提交后工作树剩下的 diff 自然就是别人的。整文件 `git add` 会把别人的工作挂在本条提交信息下，`git checkout HEAD --` 再重放有丢数据风险，两者都否决。子模块 `backend`/`frontend` 只显示 dirty（指针未变），不 `git add`。

**顺带修正一处登记错位**：`tasks/backlog.md` 里 `warn-on-stale-backend-jar-in-dev-up` 原先被记在 `## 帖子域（add-posts-management 移交项）` 一节下，但它是 `make dev-up` 的条目，已移入 `## 本地启停脚本（make dev-up / dev-down 移交项）`，与 `dev-down-false-success-after-pid-mismatch` 并列。工作树与提交内容同步改，避免提交后留下一条"别人搬动了我条目"的假 diff。

**落库 sha（按 `AGENTS.md:49`「先子后主」）**：子模块 `backend` `c0f9cdc7aac8b8ebddd866eb1d4130a00de04ee1`（只含 `src/main/resources/application-dev.yml` 那 2 行文案修正，是该子模块里唯一属于本变更的改动；`frontend` 零改动）；父仓归档提交 `2fa35e1e16c708a7706387bbd5311927c9a1d62b`（16 files，+526/−39）。**两个 sha 均未推送远端**（推送属未授权动作）。sha 回填提交 `<待回填>`。

**归档后校验**：`make healthcheck` → `0 WARN, 0 FAIL`（exit 0），在途 7 个变更全部判「四件套齐备」。清单第 6 条后半句「在途变更为空」本次不可满足（归档后仍有 7 个在途变更，各有未提交或待批准工作，均不归本变更处置），已按偏离登记在 `tasks.md` 4.5。

## 8. 暂停点与剩余待办（2026-12-16 人下达「先暂停一下，保存任务清单」时冻结）

`fix-dev-script-false-signals` 本身**已闭环**：实施、实测、文档、归档六条、提交全部完成，`make verify` exit 0、`bash tests/unit/test_devrun.sh` 32/0、`make healthcheck` 0 WARN 0 FAIL。剩下的都不是本变更的活。

按优先级，下一个会话应当做的：

1. **提交本节与上面回填的 sha（唯一未提交的自有工作）**。工作树里 `tasks/sessions/2026-12-16-apply-fix-dev-script-false-signals.md` 已带 §7 的 sha 回填与本节，尚未提交；照 `eab54bd` 的先例单独走一次 `docs(openspec): 回填 …落库 sha…` 提交即可。提交范围只有这一个文件。§7 末尾那个「sha 回填提交 `<待回填>`」是自指项——那次提交写不进自己的 sha，与 `eab54bd` 的处理一致，**留着不算漏填**，可在提交说明里点一句。
2. **`backfill-add-posts-management-change`**（`tasks/backlog.md` 帖子域）：帖子域按用户直接指令实现却没有归属变更目录，违反 `AGENTS.md:83`。它**需要一次独立的提交授权**才能补建四件套并走完归档六条；素材清单已写在该 backlog 条目里。
3. **`wire-shell-unit-tests-into-verify`**（同文件骨架自身节）：`tests/unit/test_devrun.sh` 不在 `make verify` 覆盖面里，本变更的 T24–T32 这类谎报回归护栏改坏了也不会让闸门变红。接入前要人裁决两件事：`Makefile:37` 的「合计目标 < 60s」注释实测早已失真（本次 `styling.test.mjs` 单项 140.7s、整轮 3m15s），以及该套件含真实活进程与进程组操作、放进 CI 容器需确认无副作用。**不要擅自改 `Makefile`。**
4. 其余 7 个在途变更各有未提交或待批准工作，归属它们自己的单元，本变更未触碰、也不应顺手触碰。

**工作树现状（交接必读）**：根仓仍有 `AGENTS.md`、`context/README.md`、`context/conventions.md`、`context/decisions/0008|0010|0011`、`contracts/auth.*|posts.*`、`openspec/config.yaml`、`openspec/attraction/`、6 个 `openspec/changes/<id>/` 未跟踪目录、4 份他人会话检查点，以及 `add-friendly-user-notices` 单元留下的 `openspec/specs/README.md`（+6 行「## 待归档登记」段）、`context/architecture.md`（notices 组件行 + 两条流线条目）、`tasks/backlog.md`（+35 行认证域/提示域/帖子域条目）三处**故意留下**的未提交 diff——它们不属于本次提交，是上面第 1 条技法的结果。`backend` 有 19 项、`frontend` 有 40+ 项他人 WIP，两个子模块指针都不要再 `git add`（`backend` 指针已随 `2fa35e1` 更新到 `c0f9cdc`，`frontend` 零改动）。

**下次接手时最容易踩的三条**：① 混合文件（同一文件里混着别人未提交的改动）不要用整文件 `git add`，也不要用 `git checkout HEAD --` 再重放（有丢数据风险），照 §7 记的 HEAD 副本 + `git hash-object -w` + `git update-index --cacheinfo` 做；② 本环境服务随命令退出被 PID namespace 回收（`scripts/dev-up.sh:142-145`），`dev-up` → 探活 → `dev-down` 必须在同一条 Bash 命令里跑完；③ `jar` 新鲜度不能用 mtime（Maven 可重现构建把条目时间归零成 `02-01 00:00`），只能用内容比对，且比对必须落临时文件——`$(unzip -p)` 会吃掉结尾换行，导致永久假阳。

## 9. References

- [本变更提案（含实测根因）](../../openspec/changes/archive/2026-12-16-fix-dev-script-false-signals/proposal.md)
- [本变更任务清单与实测证据](../../openspec/changes/archive/2026-12-16-fix-dev-script-false-signals/tasks.md)
- [本变更设计与三处偏离](../../openspec/changes/archive/2026-12-16-fix-dev-script-false-signals/design.md)
- [合入后的稳态规格](../../openspec/specs/toolchain/spec.md)（「本地启停命令如实报告实际效果」）
- [dev 启停脚本单测（T1–T32）](../../tests/unit/test_devrun.sh)
- [停止流程实现](../../scripts/dev-down.sh)（`stop_service`）／[启动流程与 jar 检查](../../scripts/dev-up.sh)（`warn_if_jar_config_stale`、`resolve_backend`）
- [变更生命周期与归档六条](../../openspec/changes/README.md)（`:30-37`）
- [产品代码须归属在途变更（规则 1）](../../AGENTS.md)（`:83`）
