# §6.4 验收判据裁决 — add-user-profile

- 裁决人：pm-64（产品角色；判据争议的在册仲裁位）
- 日期：2026-12-20
- 争议对象：`openspec/changes/add-user-profile/tasks.md:59`（§6.4）——「`make healthcheck` 须 0 WARN 0 FAIL；`npx openspec validate add-user-profile --strict` 通过」
- 性质：本文件是一份**可直接批准或推翻**的裁决记录（`harness/guardrails.md:29`「两个规格互相矛盾 → 找仲裁，同时写记录裁决」所要求的书面件）。本角色不改 `tasks.md`（勾选与文字由 lead 执笔，按分工）、不碰 `openspec/changes/add-spots-list-page/`、不写 `openspec/specs/`、不改任何源码/测试/脚本/契约、不实跑命令（无 Bash 工具；全部实测数字引自台账在册记录并标明出处）。

## 0. 事实基础（逐条带出处）

- **F1 判据原文**：`tasks.md:59`。
- **F2 探针自身语义**：`scripts/healthcheck.sh:4`——「FAIL 阻塞（退出码 1），**WARN 不阻塞（骨架期可容忍状态，退出码保持 0）**」；本条 WARN 的判定在 `:37-38`（目录 `specs/` 下无 `spec.md` 即记 `WARN 变更 <name> 无 delta spec`）；退出码只由 fails 决定（`:50-51`）。即：WARN 是该探针**设计上定义为不阻塞**的信号，本条 WARN 恰是「骨架期可容忍状态」这一设计意图的实例。
- **F3 实测（在册，本角色未复跑）**：台账 `tasks/sessions/2026-12-19-add-user-profile.md` §17（`:181-:185`，09:33–09:38 实跑）三条：① `npx --no-install openspec validate add-user-profile --strict` → `Change 'add-user-profile' is valid`（含 `specs/posts/spec.md` delta）；② `npx --no-install openspec validate --all --strict` → `Totals: 29 passed, 3 failed (32 items)`；③ `bash scripts/healthcheck.sh`（= `make healthcheck`）→ `healthcheck: 1 WARN, 0 FAIL`（exit 0），本变更行为 `OK 变更 add-user-profile 四件套齐备`，唯一 WARN 为 `变更 add-spots-list-page — 无 delta spec`。
- **F4 肇事目录实态**：`openspec/changes/add-spots-list-page/` 仅含 `proposal.md` 与 `tasks.md` 两个文件、**无 `specs/` 目录**（本角色 Glob 清点文件数实核；字节数 2380 B / 3357 B 按 lead 实跑口径引用）。两文件已被 git 跟踪，入库于 commit `a2870a7`，当前 `git status --short` 对该目录为空（lead 实跑取证）。其 `proposal.md` 内容成熟（mock 景点列表页，frontend-only：5 项交付 + 4 个 vitest 用例文件，`proposal.md:13-24`；关联能力 `homepage-top-spots` 标注「不改其规格」`:28`）。缺的只有 delta spec。`add-user-profile` 对该目录零触碰。
- **F5 需校正的过期陈述**：`tasks.md:7`（§0.1）「（该目录未跟踪、与本三链无关）」——「未跟踪」与 F4 矛盾，已失真；「与本三链无关」仍成立（因果无关）。
- **F6 在册立场链**：台账 §17（`:187`）给两出路并选**甲**，明令 MUST NOT 让实现工位碰 `add-spots-list-page/`；§29 末（`:600`）记 §6.4 为**主动不勾**，理由「『既有』不等于『满足』……不得为让守卫变绿而放宽判据」，该句引 `harness/guardrails.md:9`；§30.1（`:606`，用户授权定案）裁「不由本单元代做、§6.5 移交续为第 16 项、**判据本身不动**、长期未勾」；§30.5（`:613`）设归档前置——「等第 16 项清理落地**或你明确接受该 WARN 为长期既有**，再归档」。
- **F7 纪律原文与一处引用勘误**：`harness/guardrails.md:7`（「失败说明实现或规格有问题，修因不修果。规格本身错了要走 change」）、`:8`（「绕过验证：跳过 failing 测试、加 skip/xfail、注释断言、放宽 lint 规则来『过线』」）、`:9`（「未走 change 改产品代码」）、`:22`（停止条件「实现与 `proposal.md`/spec 冲突 → 停止，先解决规格分歧（改 change，不是私改行为）」）、`:29`（矛盾 → 找仲裁 + 写裁决记录）。**勘误**：`:600` 所引 `guardrails.md:9` 按现文本字面是「未走 change 改产品代码」；真正约束「不得为让守卫变绿而放宽判据」的条款是 `:8`（绕过验证行为清单）与 `:7`（规格错了走 change）。本裁决对 `:7`、`:8`、`:9` 三条逐一正面回应，不借勘误回避任何一条。另：`harness/feedback-loops.md:7-14` 的回路分层表（L0–L5）**不含 healthcheck**——它是 `add-health-check` 变更交付的 harness 级探针，不在反馈回路闸门清单内；`:21`「失败即停下」约束的是回路层的红灯，而本条 WARN 按 F2 的探针契约不构成红灯。

## 1. 裁决一：甲口径**成立**

**裁定**：接受「§6.4 第一半按字面在本单元不可达成、成因非本单元（F3、F4），登记为遗留项后放行」，推翻它（要求 §6.4 必须字面满足）被驳回。

理由三条：

1. **层级冲突判给探针契约一方。** §6.4 要求「须 0 WARN」，而测量工具自身（`healthcheck.sh:4`）把 WARN 定义为不阻塞、且正是为「骨架期可容忍状态」设计的（`:37-38` 对缺 delta 的在途变更记 WARN 而非 FAIL，是设计者有意的分级）。让一个 harness 级探针**自己宣布为非阻塞**的信号，经由某个变更的 tasks 行反转成对无关变更的阻塞项，等于用下游判据改写上游工具的公开契约——冲突出在 §6.4 的措辞越层，不在仓库状态。
2. **该 conjunct 对本单元零信息量。** 全局 WARN 已存在的前提下，无论本变更做什么，「0 WARN」恒不满足（F3、F4：肇事目录在本变更从未触碰的 commit `a2870a7` 里就是这个形态）。一条「本单元任何行为都无法改变其真值」的判据不携带关于本单元的任何可观察信息，不配作为本变更的验收单元——这与 `AGENTS.md:87`「证据优先」要求判据可被本变更的证据满足的意图相悖。
3. **「既有 ≠ 满足」这句本身正确，但它的结论不是「不放行」。** `:600` 拒的是「把既有 WARN 谎称满足」，本裁决同样不宣布字面判据已满足；它宣布的是：该判据作为**本变更的验收单元**定义有缺陷，修正定义后本变更的贡献面全部达标（0 FAIL、本变更行 OK、`--strict` 单跑 valid），其余部分移交归属方。§30.5（`:613`）预留的放行通道「你明确接受该 WARN 为长期既有」正是为这一刻准备的——**本裁决即 lead/人类行使该「明确接受」的书面件**（lead 批准本裁决 = 接受生效）。

限定（防止放行被读多）：**放行 ≠ 宣布满足 ≠ 自动勾选**。勾选与否随裁决二对判据的处置走（见 §2 末段），且 MUST 以收口当轮实跑为准（`harness/feedback-loops.md:20` 要求 task 边界当轮跑，不得引用 §17 的 09:33 数字作为收口证据的全部）。

## 2. 裁决二：判据**建议改写**（采纳权在 lead）

**裁定**：§6.4 第一半改写为「0 FAIL + 所有 WARN 逐条取证为非本变更引入并登记」，并随件带指针。推荐文本：

> `- [ ] 6.4 make healthcheck 须 0 FAIL；输出中每一条 WARN 均须逐条取证为「非本变更引入」、在台账 §6.5 移交项登记归属变更与处置去向，并注明本条判据按 openspec/changes/add-user-profile/decision-6-4-criterion-ruling.md 校正（原字面「0 WARN 0 FAIL」与 scripts/healthcheck.sh:4 对 WARN 的不阻塞定义冲突）。实测 exit 0、1 WARN / 0 FAIL，唯一 WARN（add-spots-list-page 无 delta spec）取证见台账 §17。npx openspec validate add-user-profile --strict 通过。`

### 为什么不等同于「为让守卫变绿而放宽判据」（正面回应 guardrails）

1. **检查器零改动，`:8` 列举的每种绕过手法一件未沾。** 不动 `scripts/healthcheck.sh`（它是 `add-health-check` 的制品，`:9` 的「未走 change 不改产品代码」在此方向上同样生效——本裁决**明令任何工位不得借改判据之名去改探针脚本或收紧/放宽其阈值**；要改探针语义须另立变更）。无 skip、无 xfail、无注释断言、无 lint 放宽、无改退出码判定。WARN 照常打印、计数照常输出（`:50`），信号没有被消音半步。
2. **取证义务是净增，判红能力是净存或净增。** 原判据只要求「0 WARN」这一个数字；新判据要求**每条 WARN 逐条书面归属 + 入台账 + 给处置去向**。对「本变更自己引入的 WARN」：拿不出「非本变更引入」的诚实取证，照样判红——判红能力分毫未减。被移掉的只有一个本单元不可满足且对本单元零信息量的合取项（§1 理由 2）。对照反例即可看清界线：若改成只要求「exit 0」而删掉 WARN 取证义务，那才是放宽（信号被吞）；本裁决没有做也不允许做这种替换。
3. **治理目标未废弃，只是搬回了它的归属层。** 「仓库全局 0 WARN」仍是目标，但它是**仓库级**治理目标，正确的位置是肇事变更的推进/撤销（裁决四），不是任一无关变更的验收门。原措辞的实际效果不是守护全局，而是让每个在途变更在收口时重复撞墙、重复仲裁同一件事——本争议本身就是那个成本。仓内对这种「基线相等」口径早有定式先例：§0.1 把后端零回归口径定为「失败集合严格等于在册五条」（`tasks.md:7`）、§18 把前端口径定为「只允许 ≥ 627 且新增全绿」（台账 `:191`）——「与基线比对 + 增量全绿」是多工位并行下的在册形态，本裁决不是发明豁免，是套用本仓自己的纪律。
4. **程序合法，且正是 `:7`/`:22` 指的那条道。** `:7`「规格本身错了要走 change」：§6.4 不是稳态规格（不在 `openspec/specs/`，归档动作之外的任何工位都不碰那个目录），是本变更自己的 tasks 行——在它所属的变更内修正它、以本裁决留痕，就是「走 change」而非绕过。`:22`「改 change，不是私改行为」：本裁决改的是判据文字，**行为**（探针输出、退出码语义、validate 命令）一字未动，方向恰好是这条规则要求的。`:29` 要求的裁决记录即本文件。

### 与 §30.1「判据本身不动」的关系

§30.1（`:606`）是 2026-12-20 用户授权下的处置安排，其「不动判据」半句的前提是「本单元既不越界补规格、也不动文字」；本次 lead 将判据争议上提交本角色仲裁，**该半句由本裁决推翻**。它的另一半——**MUST NOT 任何人（含 lead 与各实现工位）为让探针变绿去碰 `openspec/changes/add-spots-list-page/`**——不但保留，且从「本工位纪律」升格为**全工位通则**（见裁决四第 1 条）。这是对已登记立场的**带理由推翻**，不是漂移：出处、前提、推翻范围均已写明。

### 勾选处置（两分支都闭合，lead 二选一）

- **lead 采纳改写**：收口轮以当轮实跑（`make healthcheck` + `npx --no-install openspec validate add-user-profile --strict`，命令形态按台账 §17 在册写法）为凭勾 §6.4，文字后附括注指向本裁决与台账 §17。若届时 WARN 集合有变，先重新逐条取证再勾。
- **lead 不采纳改写（收口表述兜底）**：§6.4 维持原文字与**长期未勾**（§30.1 原口径），收口表述改为——「`:59` 按字面未满足且为主动不勾（成因见 F3/F4）；归档依据 §30.5 `:613` 之『明确接受该 WARN 为长期既有』分支放行，接受文件即本裁决」；勾选动作保留给 healthcheck 真出 0 WARN 的当轮补录。

## 3. 裁决三：归档时遗留项的凭据表述

**写在哪**（四处各司其职）：
1. 台账 `tasks/sessions/2026-12-19-add-user-profile.md` 收口段追加一节（收口工位执笔，文本照下直接贴）；
2. 台账 §6.5 移交项第 16 项（已在册，§30.1 `:606`）补指针指向本裁决；
3. 归档动作的 commit message 携带下文凭据文本并引用本裁决路径（Conventional Commits，subject 引 change id，`AGENTS.md:107`）；
4. `tasks.md:59` 行本身：按裁决二勾选处置执行（lead 执笔）。

**贴用文本**（命令、路径、日志保持原文）：

> §6.4 收口凭据（按裁决后判据：0 FAIL + WARN 逐条取证）：`make healthcheck` 实跑 **exit 0**，输出 `healthcheck: 1 WARN, 0 FAIL`；本变更行 `OK 变更 add-user-profile 四件套齐备`。唯一 WARN `变更 add-spots-list-page — 无 delta spec`，归属取证：`openspec/changes/add-spots-list-page/` 仅含 `proposal.md`（2380 B）与 `tasks.md`（3357 B）、无 `specs/`，两文件自 commit `a2870a7` 起被 git 跟踪、`git status --short` 对该目录为空，本变更对其零触碰。第二半 `npx --no-install openspec validate add-user-profile --strict` → `Change 'add-user-profile' is valid`（含 `specs/posts/spec.md` delta）。出处：`tasks/sessions/2026-12-19-add-user-profile.md` §17（`:181-:187`）、§29 末（`:600`）、§30.1（`:606`）；判据裁决 `openspec/changes/add-user-profile/decision-6-4-criterion-ruling.md`（pm-64）。遗留项处置：台账 §6.5 移交项第 16 项，归属变更 `add-spots-list-page`。

**数字纪律**：`Totals: 29 passed, 3 failed (32 items)` 只能作为 §0.1 基线的**在册记录**随文引用并标「仅记录、非比对器」——条目数在并行工位手里漂移已被 §17（`:184`）实证（`add-user-direct-messages`、`add-user-notifications` 等新变更在途）。收口比对器固定为：**既有失败逐字保持 + 本变更单跑 valid**。

## 4. 裁决四：`add-spots-list-page` 的归属、排期与持续挂红的后果管理

1. **归属**：处置权归该变更的**提议人/推进人**；不归 `add-user-profile`，也不归任何其他在途变更的工位。通则（本裁决升格登记）：**任何工位 MUST NOT 顺手为该目录补 delta spec**——为他人的需求写规格既超范围，且未经与提议人对齐的 delta 只是第二具骨架（§17 `:187` 对实现工位的禁令扩展至全员，含 lead 自行动手）。本变更侧的取证与移交义务已尽（§6.5 第 16 项）。
2. **处置二选一（有期限）**：
   - **推进**（若景点列表需求仍在路线图）：立独立推进单元，propose 补齐 delta spec（按 F4 的 proposal 实态，应为新 capability 的 ADDED delta；关联能力 `homepage-top-spots` 标注不改规格），再走 fe/qa 实施。proposal 面成熟，缺的只是规格件。
   - **撤销**（若需求已被 attractions 联调等后继单元吸收）：删除 `openspec/changes/add-spots-list-page/`。**这不违反 append-only**——`guardrails.md:14` 只保护 `changes/archive/` 与 `context/decisions/`；但删除他人制品属破坏性操作，按 `guardrails.md:23` 的精神**须经人类（或 lead 明确授权）拍板**，不由任一工位顺手执行。
   - **期限建议**：当前三链（add-user-profile 收口/归档）当轮内由 lead 与人确认提议人身份并拍板；逾期不拍板默认转撤销路径并登记。撤销后 WARN 自然消失、`--all --strict` 的 failed 由 3 回 2。
3. **持续挂红的后果管理**（挂在 `openspec/changes/` 下的每一天）：
   - `make healthcheck`：exit 0、**不阻塞**（F2 探针契约），代价只是每个变更收口轮多一条归属取证——按裁决二的新判据形态这是一行台账的事。
   - `openspec validate --all --strict`：其 `change/add-spots-list-page` "Change must have at least one delta" 自 §0.1 起就在**在册既有失败三条**之内（`tasks.md:7`），任何变更的收口都按「既有失败逐字保持 + 本变更单跑 valid」比对（台账 `:184`），因此**没有任何变更的收口被它阻塞**；同时 MUST NOT 有人把 `--all` 的 Totals 数字当闸门（漂移已实证）。
   - 治理动作：建议 lead 建（或并入现有会话台账一节）**全局「已知基线红/已知 WARN」登记**，`add-spots-list-page` 与 `spec/task`、`spec/toolchain` 两条长文本告警一并入册——登记一次、后续变更收口直接引用。本起争议（同一 WARN 被多工位反复取证、最终走到仲裁）就是缺这份登记的直接成本。

## 5. 需要 lead 落地的动作（采纳本裁决后依序执行）

1. **批准或推翻本裁决**（二选一；推翻请指明针对裁决一/二/三/四哪一条及理由）。
2. 采纳则改写 `tasks.md:59` 为 §2 推荐文本；收口轮当轮实跑 `make healthcheck` 与 `npx --no-install openspec validate add-user-profile --strict` 后按新判据勾选并附指针括注（WARN 集合有变先重新取证）。
3. 校正 `tasks.md:7`（§0.1）：「（该目录未跟踪、与本三链无关）」→ 建议改为「（该目录两文件已入库于 commit `a2870a7`，与本三链仍属因果无关；其 `Change must have at least one delta` 失败属 §0.1 既有基线三条之一）」。
4. 台账收口段贴 §3 凭据文本；§6.5 第 16 项补本裁决指针；归档 commit message 引本裁决。
5. 归档放行：§30.5 `:613` 的「明确接受该 WARN 为长期既有」前置由本裁决满足——归档可进行，遗留项以台账 + §6.5 的形式**随档携带**，不进 `openspec/specs/`、不冻结任何未闭事实。
6. 就 `add-spots-list-page` 与人确认提议人，三链收口当轮拍板推进/撤销（§4.2）；建全局已知基线红登记（§4.3）。
7. （可选）若需更长期留痕，将本裁决核心结论镜像为 `context/decisions/` 下 ADR——`guardrails.md:29` 点名的正式通道；本角色无该目录写权限，动作留给 lead。

## 6. 裁决边界与再入条件

- 本裁决未做：改 `tasks.md`（含勾选）、触碰 `add-spots-list-page/`、写 `openspec/specs/`、改任何源码/测试/脚本/契约、实跑任何命令（无 Bash；数字全部引在册并标出处，未复测的字节数标「按 lead 实跑口径」）。
- **再入条件**（任一命中则本裁决失效、§6.4 回到阻塞）：(a) 收口轮实跑出现**非** `add-spots-list-page` 来源、或可归因于本变更的 WARN/FAIL；(b) 若未来某文本把「WARN 阻塞」写成仓库级正式契约（改探针或改 guardrails），本裁决的层级冲突前提消失，须重裁；(c) `add-spots-list-page` 处置落地（补 delta 或撤销）后，新判据自动退化为「0 FAIL + 空 WARN 集」，无需重裁、直接按当轮实跑勾选。
