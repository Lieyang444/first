# fix-dev-script-false-signals

状态：**archived（2026-12-16）**。批准方式：实施批准来自人 2026-12-16 的「批准」指令；归档与提交批准来自人 2026-12-16 的「归档提交」指令（授权范围＝本变更的归档动作 + git 提交，不含 PR、不含其他单元的待提交工作）。delta 已按稳态格式合入 `openspec/specs/toolchain/spec.md`（措辞按实现真值校正两处，见归档件 design §6 与 `openspec/specs/README.md` 的同批登记），目录由 `git mv` 迁入 `archive/2026-12-16-fix-dev-script-false-signals/`。

落库 sha：本变更**只动根仓 `scripts/`、`tests/` 与文档，两个子模块零改动**，故 `AGENTS.md:49` 的"先子后主"在本变更为退化情形（无子模块提交）。父仓归档提交与 sha 回填由随后的 docs 提交补记，具体值见 `tasks/sessions/2026-12-16-apply-fix-dev-script-false-signals.md` 的归档段。

## Why

本地启停脚本 `scripts/dev-up.sh` / `scripts/dev-down.sh` 有两条**已实测**的谎报路径：它们输出的成功信息与实际发生的事不一致，而人正是照着这句话决定下一步的。这类缺陷的代价不是报错，而是让人基于一个假前提继续走。

1. **`make dev-up` 会静默使用陈旧 boot jar，且脚本自身拿不出"是否陈旧"的判据**。`scripts/dev-up.sh:101-114` 的 `resolve_backend` 无条件优先 boot jar：只要 `backend/target/backend-*.jar` 存在就选它，不做任何新鲜度检查。实测后果（2026-12-16 14:0x）——`backend/target/backend-0.1.0-SNAPSHOT.jar` 内嵌的 `application.yml` 还是 H2 时代的旧版（`url: jdbc:h2:mem:myfirst`、`driver-class-name: org.h2.Driver`），而 `.env` 已给出 MySQL URL，于是启动直接 `Application run failed`，报的是 `Driver org.h2.Driver claims to not accept jdbcUrl, jdbc:mysql://localhost:3307/wanderchina`，Flyway bean 创建失败。真实原因是"跑的是旧构建物"，但错误信息指向的是"驱动不接受 URL"，把人往数据源配置方向引。
   更关键的是**这里没有任何直觉判据可用**：`ls -lt` 式的 mtime 比较会得出相反结论——Maven 的可重现构建把 jar 内条目时间归零成 `02-01 00:00`，实测该 jar 的 mtime 永远"早于"任何源文件。可用的判据是内容比对：`unzip -p "$jar" BOOT-INF/classes/application.yml` 与 `backend/src/main/resources/application.yml` 不一致即说明构建物落后于源码。脚本现在两者都不做。

2. **`make dev-down` 会在服务仍在监听时宣布"已全部停止"并返回 0**。实测序列（2026-12-16 14:29，dev-up 由后台任务拉起、进程处于另一 PID 可见域）：
   - 第一次 `make dev-down`：前后端各报 `WARN …pid 记录对不上本项目进程…只清理状态、不动任何进程`，随后 `FAIL …进程已停，但端口 3000/8080 仍被占用`、`make: *** [Makefile:61: dev-down] Error 1`。**但 pid 文件已经在这一步被删掉了。**
   - 第二次 `make dev-down`：因"没有任何状态记录"直接走 `ok …未在运行（没有 pid 记录）` → `ok 已全部停止，状态已清理`，**退出码 0**。而此刻 `curl` 实测 `http://127.0.0.1:8080/api/hello` 与 `http://127.0.0.1:3000/` **仍返回 200**。

   机理比表象更具体：`dev-down.sh:120-123` 的注释早已预见到这类危害，并在 `:124` 配了 `[ "$RC" = 0 ]` 这道闸——但它只挡住 `stop_service` **返回 1** 的路径。真正漏的是另一条：`stop_service` 在"没有 pid 记录"分支直接报 `未在运行`、**返回 0、且全程不复核端口**，于是末行那句"已全部停止"从未被端口事实校验过一次。第一次执行删 pid 文件则是叠加伤害：pid 文件是唯一能安全定位并终止那批进程的句柄（`dev-down.sh:9-10` 的安全边界正建立在"只终止本脚本记过 PID 且命令行命中项目特征的进程"之上），删掉之后连 `--force` 之外的正规手段都没有了。

3. **登记缺口（本变更同时收口）**：`scripts/seed_homepage.sql` 的方言修复已于 2026-12-16 14:11 落地，但按 `AGENTS.md:83`「任何 `src/`、`tests/`、`scripts/` 或子模块内产品代码的改动必须归属于 `openspec/changes/<change-id>/` 下的某个在途变更。纯文档勘误、格式修复除外」，它**不属于勘误**——15 处 `DATEADD('DAY', ±n, …)` 改为 `DATE_SUB`/`DATE_ADD` 是改变可执行结果的缺陷修复（原写法在 dev profile 现连的真 MySQL 上必然报错，并使 `dataSourceScriptDatabaseInitializer` 启动失败）。该改动当时由用户直接指令触发、落在会话检查点里，缺一个归属变更，本变更把它正式纳管。同批落地的另有五处纯文案勘误（`backend/src/main/resources/application-dev.yml:5-7`、`scripts/dev-up.sh:99`、`scripts/dev-down.sh:6-9`、`scripts/dev-down.sh:128`、`scripts/devrun-common.sh:234-235`，原文均称"内嵌 H2 内存库随进程退出销毁"，与 dev profile 现连真 MySQL 不符），按 `AGENTS.md:83` 的勘误豁免本不需归属，一并登记以免被当成新的无主改动。

## What Changes

- `toolchain` capability 新增一条 Requirement：**本地启停命令 MUST 如实报告其实际效果**。判据是输出文字与端口/进程实况一致——凡宣称"已停止""已启动""使用某构建物"，都必须有对应的可复核事实；无法复核时 MUST 降级为 WARN 或 FAIL，MUST NOT 输出成功措辞。
- `make dev-down` 的"未在运行"分支**必须复核端口**：端口仍被占即视为未停止，返回非 0，从而让 `dev-down.sh:124` 那道既有闸门真正生效；末行"已全部停止"只在端口复核通过时打印。
- pid 归属复核失败（stale 分支）时**不再删除 pid 文件**：以端口占用情况区分两种截然不同的情形——端口仍被占说明进程可能存活，保留 pid 文件并 WARN（否则销毁唯一可安全定位的句柄）；端口空闲说明进程确已消失，才清理状态。现有幂等口径（"进程已不在但 pid 文件还留着 → 清状态后退 0"）只对后一种情形保留。
- `make dev-up` 在选择 boot jar 前**做一次内容新鲜度比对**：`unzip -p "$jar" BOOT-INF/classes/application.yml` 与 `backend/src/main/resources/application.yml` 不一致时 WARN，点名"构建物内嵌配置落后于源码，先 `make build`"。选择策略不变（仍优先 jar），只补可观测性。
- 把 `scripts/seed_homepage.sql` 的方言修复与上述五处文案勘误登记进本变更范围，`tasks.md` 中对应条目按已落地状态勾选并附实测证据。
- BREAKING：无。不改 wire、不改产品行为、不改 `make` 目标名称。唯一对外可见的变化是 `make dev-down` 在"端口仍被占"时退出码由 0 变为非 0——这是把既有谎报改对，但任何依赖"dev-down 恒退 0"的调用方会看到新失败，须在 Impact 里点名。

## Impact

**依赖**：无前置变更。与 `openspec/changes/README.md` 的归档清单第 6 条（`git mv` 入 `archive/`、提交后 `make healthcheck` 归零）不冲突，但归档需要提交授权。

**规格**：`openspec/specs/toolchain/spec.md` 在归档时新增一条 Requirement（delta 见 `specs/toolchain/spec.md`）。现有两条 Requirement 一字不改。

**代码**：`scripts/dev-down.sh`（`stop_service` 的未在运行分支与 stale 分支、末段汇总判定）、`scripts/dev-up.sh`（`resolve_backend` 内新增新鲜度比对）、`scripts/devrun-common.sh`（若端口复核助手落在公共层）。`scripts/seed_homepage.sql` 与五处文案已落地。

**验证**：`bash -n` 三个脚本；构造陈旧 jar 复现 WARN；在容器/后台任务这类 PID 可见域受限场景复现"端口仍被占"并核对两次 `make dev-down` 的输出与退出码；`make dev-up` → 闭环探活 → `make dev-down` 全回路；收口 `make verify` + `make healthcheck` 须 0 WARN 0 FAIL。

**Out of Scope**：不改 boot jar 与 `target/classes` 的优先顺序；不引入 jar 内嵌 git sha 或构建指纹机制（见 design 的判据局限）；不改 `--force` 的语义；不动 `.env` 加载与数据源配置；不部署 MySQL Router；不触碰任何在 `propose` 状态的变更（`add-frontend-auth-pages`、`add-log-file-output`、`add-openapi-integration`、`add-user-authentication` 批准前不写产品代码）。
