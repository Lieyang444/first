# checkpoint — 立 propose 变更 fix-dev-script-false-signals（并收编 seed 归属缺口）— 2026-12-16 16:50

- 位置：新增 `openspec/changes/fix-dev-script-false-signals/`（proposal / design / tasks / specs/toolchain/spec.md 四件套）；`tasks/backlog.md` 两条加归属指向。产品代码零改动。
- 状态：`npx openspec validate fix-dev-script-false-signals --strict` → valid；`make healthcheck` → **0 WARN 0 FAIL**，新变更判为「四件套齐备」（在途变更由 7 增至 8）。**未获人工批准，§2/§3 实现未动**（`AGENTS.md` 规则 1）。

## 1. 本轮的触发点与一条规则发现

用户上一轮结尾的授权提问被「先忽略，继续执行任务」搁置，故本轮从 backlog 选下一个可自洽推进的单元。选定过程中读到 `AGENTS.md:83`：「任何 `src/`、`tests/`、**`scripts/`** 或子模块内产品代码的改动必须归属于 `openspec/changes/<change-id>/` 下的某个在途变更。纯文档勘误、格式修复除外。」这条同时产生两个后果：

- **约束本轮**：想修的两条 dev 脚本缺陷（`warn-on-stale-backend-jar-in-dev-up`、`dev-down-false-success-after-pid-mismatch`）都在 `scripts/`，属产品代码，不能像上一轮的注释勘误那样直接改——必须先有在途变更。因此本轮的正确产出是**提案**而非实现，这恰好也不依赖提交授权。
- **暴露上一轮的登记缺口**：`scripts/seed_homepage.sql` 的 15 处 `DATEADD` → `DATE_SUB/DATE_ADD` **不属于「勘误/格式修复」豁免**，它是改变可执行结果的缺陷修复，上一轮由用户直接指令触发、只落在会话检查点里、无归属变更。本轮把它正式收编进 `fix-dev-script-false-signals`（tasks §1，按已落地状态勾选并附实测证据），同批登记五处纯文案勘误（本不需归属，登记是为避免将来被当成新的无主改动）。这是本轮除提案外第二个交付物。

在途变更里 `add-frontend-auth-pages`、`add-log-file-output`、`add-openapi-integration`、`add-user-authentication` 均仍是 `propose`（批准前不写产品代码），`add-auth-page-visuals` 与 `add-friendly-user-notices` 属人工 `apply` 指令触发，本轮均未触碰。

## 2. 提案的两个核心决策（细节见其 design.md）

**jar 新鲜度判据只能选内容比对**。`dev-up.sh:101-114` 的 `resolve_backend` 无条件优先 boot jar 且不做新鲜度检查，实测导致 `Application run failed`（旧 jar 内嵌 H2 的 `application.yml`），而报的是 `Driver org.h2.Driver claims to not accept jdbcUrl`，把人往数据源方向引。四个候选里 mtime 判据被**实测证伪**（Maven 可重现构建把 jar 条目时间归零成 `02-01 00:00`，比较必然得相反结论）、构建指纹需改 `pom.xml` 且工作区有未提交改动时失真、每次重打则废掉 `dev-up` 的秒级启动。故选 `unzip -p "$jar" BOOT-INF/classes/application.yml` 与源文件 `cmp`，并**在 spec 与 WARN 文案两侧都限定**它只覆盖配置漂移、不覆盖代码漂移——措辞不得暗示"构建物可能过时"。缺 `unzip` 时降级跳过而非失败：启停脚本的可用性优先于检查完备性。

**dev-down 的改法是修 RC 的来源，不是再加一道判定**。`dev-down.sh:120-123` 的注释早已预见"谎报被重演"并在 `:124` 配了 `[ "$RC" = 0 ]` 闸门，缺陷在喂给它的值——`stop_service` 的"没有 pid 记录"分支报完`未在运行`就返回 0 且全程不复核端口，RC 恒为 0，闸门形同虚设。补在末段会留下该分支继续对外谎报 RC，故改为让该分支自己复核端口。同时 stale 分支必须按端口占用**分流**：端口仍被占说明进程可能存活，此时 pid 文件是唯一还能安全定位它的句柄（`dev-down.sh:9-10` 的安全边界明知不能按端口盲杀），删掉就等于扔掉合法手段只剩 `--force`；端口空闲才按残留清理。连带要改 `:8` 的幂等口径表述。

退出码语义变更（"端口被占但无法归属"由退 0 改为非 0）的影响面已核：仓内唯一消费者是 `Makefile:61`，无下游串联，`add-ci-pipeline` 仍在 backlog 未实施。

## 3. 一条与本轮无关的既有校验失败（如实登记）

`npx openspec validate --all --strict` 报 `Totals: 21 passed, 1 failed`，失败项是 `validate task --type spec`。核实为**预先存在**：`openspec/specs/task/spec.md` 工作区无改动（`git status` 空，最后改动是提交 `185ff73` 归档 add-task-management），单跑该 spec 输出 `Specification 'task' is valid` 但带 WARNING「requirements[0]: Requirement text is very long (>500 characters)」，在 `--strict` 下计为 failed。`make healthcheck` 不跑 `--all --strict`（只查四件套齐备），故一直是 0 WARN 0 FAIL，两者口径不同不是本轮才出现的矛盾。未擅自修：把那条 requirement 拆分会改动已归档 capability 的稳态规格，属另一件事。

## 4. 未提交内容与下一步

根仓新增 4 个文件（本变更四件套）、本检查点，`tasks/backlog.md` 加两处归属指向；backend 20 项、frontend 42 项改动延续上一轮，暂存区三处均为空。`.env` 仍被 `.gitignore:10` 忽略。

下一步取决于人工裁决：①批准 `fix-dev-script-false-signals` 进入 apply（则按其 tasks §2/§3 以 TDD 实施，收口跑 `make verify` + `make healthcheck`）；②或先批准更早悬置的两件事——提交授权、以及 `backfill-add-posts-management-change`（须走完 `openspec/changes/README.md:30-37` 归档六条才能自洽完成）。环境：3000/8080 已停（上一轮收尾时确认真正无监听），3307 主与 3308 从按既有裁决保留运行。

> 后续（2026-12-16 15:05）：①已获批准并实施完毕——见 `2026-12-16-apply-fix-dev-script-false-signals.md`（`30 passed, 0 failed`、`make verify` `MAKE_EXIT=0`、`healthcheck` 0 WARN 0 FAIL，实施相对本提案的两处偏离登记在该变更 `design.md` §5）。②仍悬置：提交授权未取得，故本变更 §4.5 归档与 `backfill-add-posts-management-change` 均未动，三个仓库暂存区为空。

## 5. References

- [产品代码须归属在途变更（规则 1）](../../AGENTS.md)（`:83`）
- [变更生命周期与归档六条](../../openspec/changes/README.md)（`:3`、`:30-37`）
- [toolchain 稳态规格](../../openspec/specs/toolchain/spec.md)
- [dev-down 谎报危害的既有自陈注释](../../scripts/dev-down.sh)（`:120-124`）
- [resolve_backend 无条件优先 boot jar](../../scripts/dev-up.sh)（`:101-114`）
