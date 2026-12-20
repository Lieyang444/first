# D-1 / D-2 红态补证报告（§1.7 与 §1.6 的可失败性实测）

- 工位：`fe`　日期：2026-12-20　处置来源：台账 `tasks/sessions/2026-12-19-add-user-profile.md` §32.2（D-1）、§32.3（D-2）
- 逐字 stdout 落盘（工作区根，仓库外，与既有取证日志同处）：
  - D-1 → `/root/workspaces/test1/fe-red-1.7-replay.log`
  - D-2 → `/root/workspaces/test1/fe-red-1.6-replay.log`
- 本报告**只新增这一个文件**；台账与 `openspec/changes/add-user-profile/tasks.md` 由 lead 持有，本轮**一字未动**（md5 见 §6）。

## 0. 结论摘要

| 缺口 | 判据 | 是否补成 | 采用方法 | 证据文件 | 红态计数 |
| --- | --- | --- | --- | --- | --- |
| D-1（§1.7，权重中） | 「链路不通分支断言 `backend_unavailable` 而非门禁」 | **补成** | 方案 (a) 一次性测试文件法 | `fe-red-1.7-replay.log` | `Tests 6 failed (6)`，exit 1 |
| D-2（§1.6，权重低-中） | `PROFILE_CONTRACT_CODES` 与 `contracts/user-profile.openapi.yaml` 枚举的双向差集 | **补成** | 方案 (a) 一次性测试文件法 | `fe-red-1.6-replay.log` | `Tests 5 failed (5)`，exit 1 |

两条**都用方案 (a)**，方案 (b)（改 `profile-failure.ts` 的 502 分岔）**未启用**——反向断言在两条上都能注入，无需触碰任何生产文件。生产文件与既有测试文件的触碰面为**零**（md5 前后同值，见 §5）。

## 1. 方法：方案 (a) 一次性测试文件法

台账 §32.2 列为优先的这条，做法是在 `frontend/src/__tests__/` 下新增带明显临时标记的 vitest 文件，把失败响应**直接喂进渲染树/归一层**，断言写成与真实判据**相反**的期望，使其必然判红；红了即证明该分支真会失败、判据不是恒真。跑完即删。

- D-1 探针：`frontend/src/__tests__/tmp-redprobe-1-7-chaindown.test.tsx`（6 条反向断言，已删除）
- D-2 探针：`frontend/src/__tests__/tmp-redprobe-1-6-codeset.test.ts`（5 条反向断言，已删除）

两份探针都照仓内既有范式：目录文案一律 `import` 目录来回指（不内联字面量，避免 R2-S1「目录文案只许出现在目录里」）；D-2 码表取用照 `notice-normalize.test.ts:26` 的**命名空间导入**范式。跑命令照仓内既有形态（`npm test -- <过滤器>`），只是过滤器指向临时文件名。

## 2. D-1：判据 ↔ 反向用例 ↔ 实测逐字输出

**判据原文**（`tasks.md:22` §1.7）：「链路不通分支断言 `backend_unavailable` 而非门禁（**这条是本单元最容易漏的假达标点**）」。
**既有正判用例**：`frontend/src/__tests__/profile-load-notice.test.tsx:120-147`（同元件、同一棵渲染树把 502 与在册 401 两条分支对照渲染）。
**输入形态**：502 走 `profileFailureOf({ok:false, status:502, bodyText:'{"error":"backend unavailable"}'})`（薄 BFF 连不上上游的自造体），网络失败走 `profileFailureOf({ok:false, transportError: new TypeError('fetch failed')})`——两条都经**实现真正要走的同一条分岔**，不是测试自己宣称档位。

| 反向用例 | 反向断言写成 | 实测逐字失败输出（摘自 `fe-red-1.7-replay.log` 段 2） |
| --- | --- | --- |
| R1 502 判成身份分支 | `expect(CHAIN_DOWN.kind).toBe('identity')` | `AssertionError: expected 'notice' to be 'identity' // Object.is equality` / `Expected: "identity"` / `Received: "notice"` |
| R2 取数层抛错判成身份分支 | `expect(TRANSPORT_DOWN.kind).toBe('identity')` | 同上：`expected 'notice' to be 'identity'` |
| R3 否认档位是 `backend_unavailable` | `expect(CHAIN_DOWN.failure?.headline).not.toBe(NOTICES.backend_unavailable.headline)` | `AssertionError: expected 'We can\'t reach our service right now.' not to be 'We can\'t reach our service right now.'` |
| R4 502 时失败条缺席 | `expect(failureBar(container)).toBeNull()` | `AssertionError: expected <div …(4)><p …(1)>…(1)</p></div> to be null`，Received 展开出 `data-profile-load-failed="true"`、`role="status"`、`aria-live="polite"` 与正文 `Your profile did not load.` |
| R5 502 时门禁在场 | `expect(text).toContain(GATE.headline)` | `AssertionError: expected 'Your profile did not load.' to contain 'Sign in to see your profile'` |
| R6 网络失败时门禁在场 | `expect(text).toContain(GATE.headline)` | 同 R5 |

计数行逐字：` Test Files  1 failed (1)` / `      Tests  6 failed (6)`，命令 `npm test -- tmp-redprobe-1-7-chaindown`，**exit code = 1**。

**这六条红的含义**：R1/R2 说明 502 与网络失败在真分岔里交回的是 `notice` 而**不是** `identity`；R3 说明它的档位 headline 逐字就是目录里的 `backend_unavailable`；R4/R5/R6 说明同一棵渲染树在门禁照样传入时出的是失败条、门禁三句零出现。因此「`backend_unavailable` 而非门禁」这条判据在被反向写成「判成身份分支 / 出门禁」时**确实判红**，不是恒真断言——台账 §32.2 那句「无法排除它一开始就是绿的」在此被实测否证。

## 3. D-2：判据 ↔ 反向用例 ↔ 实测逐字输出

**判据原文**（`tasks.md:21` §1.6）：「`PROFILE_CONTRACT_CODES` 与 `contracts/user-profile.openapi.yaml` 枚举的差集测试（照 R15 手法，MUST NOT 手抄第二份码表）」。
**既有正判用例**：`frontend/src/__tests__/notice-normalize.test.ts:376-380`（双向差集为空）、`:413-435`（契约内全部 `error` 枚举要么进档位表、要么被显式登记排除）。
**漂移注入方式**：只在临时文件里对**读到的**码表值做 `slice(1)`（少一枚）与追加臆造码（多一枚），`lib/notice-normalize.ts` 与 `contracts/` 一字未动。

| 反向用例 | 反向断言写成 | 实测逐字失败输出（摘自 `fe-red-1.6-replay.log` 段 2） |
| --- | --- | --- |
| R1 多写一枚码仍判差集为空 | `expect(diffAgainstContract('profile', [...CODES,'CODE_NOT_IN_CONTRACT'])).toEqual({missing:[],extra:[]})` | `AssertionError: expected { missing: [], …(1) } to deeply equal { missing: [], extra: [] }`，diff 出 `+ "extra": [ + "CODE_NOT_IN_CONTRACT", + ]` |
| R2 少一枚码仍判差集为空 | `expect(diffAgainstContract('profile', CODES.slice(1))).toEqual({missing:[],extra:[]})` | 同型断言失败，diff 出 `+ "missing": [ + "PROFILE_NOT_FOUND", + ]` |
| R3 少一枚时 missing 恒空 | `expect(...missing).toHaveLength(0)` | `AssertionError: expected [ 'PROFILE_NOT_FOUND' ] to have a length of +0 but got 1` |
| R4 多两枚时 extra 恒空 | `expect(drifted.extra).toHaveLength(0)` | 同型长度断言失败（实得 2） |
| R5 摘掉排除集仍判全覆盖 | `expect(INVENTORY.filter(c => !new Set(CODES).has(c)).sort()).toEqual([])` | 断言失败：未认领成员实得 `["UNAUTHENTICATED"]`，即 401 那枚一旦失去排除登记就立刻无人认领 |

计数行逐字：` Test Files  1 failed (1)` / `      Tests  5 failed (5)`，命令 `npm test -- tmp-redprobe-1-6-codeset`，**exit code = 1**。

**这五条红的含义**：码表与契约枚举**不一致的两个方向**（多一枚、少一枚）都会让 `diffAgainstContract('profile', …)` 交出非空集合、让全覆盖判据转红。因此 §1.6 那条差集判据**在码表漂移时真的判红**，缺的「原始 stdout」这一格由这份实测 stdout 顶上。

## 4. 既有判据未被打断（同批运行复证）

补证不得拿新增判据打断既有判据，故各取一次「探针与既有套件同批跑」：

| 命令 | 逐字计数 | exit |
| --- | --- | --- |
| `npm test -- profile tmp-redprobe-1-7-chaindown` | ` Test Files  1 failed \| 7 passed (8)` / `      Tests  6 failed \| 67 passed (73)` | 1 |
| `npm test -- notice-normalize tmp-redprobe-1-6-codeset` | ` Test Files  1 failed \| 1 passed (2)` / `      Tests  5 failed \| 44 passed (49)` | 1 |

既有 67 / 44 全绿与探针的 6 / 5 红在同一次运行里并存，红是隔离在探针文件内的。

## 5. 清理与还原证据

- 删除动作（两条都执行）：
  - `rm src/__tests__/tmp-redprobe-1-7-chaindown.test.tsx` → 随后 `ls src/__tests__/tmp-redprobe*` 逐字回 `ls: cannot access 'src/__tests__/tmp-redprobe*': No such file or directory`
  - `rm src/__tests__/tmp-redprobe-1-6-codeset.test.ts`
- 删除后复证（`git -C frontend status --short`）：删除前 106 行、其中第 61 行是 `?? src/__tests__/tmp-redprobe-1-6-codeset.test.ts`；删除后 105 行、`grep -c tmp-redprobe` → **0**；`diff` 两份 status 的**唯一差异**就是被删掉的那一行探针（逐字：`61d60 < ?? src/__tests__/tmp-redprobe-1-6-codeset.test.ts`）。
- 仓根 `git status --short`：动作前 22 行 → 动作后 23 行，**唯一新增行是 `?? openspec/changes/add-user-profile/red-evidence-d1-d2-2026-12-20.md`（本报告）**。其余 22 行逐字不变（含 ` m backend`、` m frontend` 两个脏 submodule 与 lead 正在编辑的台账/tasks）。逐字对照见 §6。
- 方案 (b) 未启用，因此**不存在需要还原的生产文件改动**。仍留一组 md5 作零触碰旁证（探针在场时 / 探针删除后各一次，**七枚文件全部同值**）：

```
cba8549223d92434a8317d5ff0afc152  frontend/src/components/profile/profile-failure.ts
6c8bb8ebb7d478b260df0999225b98d5  frontend/src/components/profile/profile-load-notice.tsx
f54b4246e94fb941504c6f1b0f087275  frontend/src/lib/notice-normalize.ts
f756a8fde5881de14c77b5b1898326d2  frontend/src/lib/notice-contract.ts
c28dbb9ec7d3428d8b422051722106df  frontend/src/__tests__/notice-normalize.test.ts
46fc0a41cfcb494487f9e03d6e713510  frontend/src/__tests__/profile-load-notice.test.tsx
e00d7f3d0a392106fceffc51e0d12b17  contracts/user-profile.openapi.yaml
```

（台账 §27 的在册教训已遵守：md5 只做**比对**，不指望它替你还原；本轮压根没有需要还原的东西。）

## 6. 诚实边界（MUST 随两份日志一起读，不得夸大）

1. **形态不同**：临时文件的反向断言证明的是「该断言形态具备可失败性」，与原 RED 的「实现未落地时先红」**不是同一形态**。D-1 的原 RED 形态是 `profile-load-notice.test.tsx` 文件头自陈的运行时 `Failed to resolve import …`，D-2 的原 RED 是「`PROFILE_CONTRACT_CODES` 尚未导出时的命名空间导入取值为 undefined」。本补证**不能**让 §1.6/§1.7 声称「当时先看到红、再写实现」。
2. **D-1 的缺口性质变化**：从台账 §32.2 的「无法排除它一开始就是绿的」收窄为「已实测该分支真会失败（6 条反向断言逐字判红）」。判据可失败性＝已证；历史首次 RED 的现场＝仍缺、且事后不可追补。
3. **D-2 的缺口性质变化**：从「无原始 stdout」收窄为「有同判据的可失败性实测 stdout」。§13/§15 叙述里 `6 failed|36 passed → 5|37 → 2|40 → 0|42` 那条**历史轨迹的原始 stdout 仍然缺失**——本次的 `5 failed` 与那次的第一档 `6 failed` 不是同一次运行、不是同一批用例，MUST NOT 拿本报告冒充那条轨迹的原件。
4. 两条都**没有**验证「实现写坏时既有绿灯会不会漏」这一层（那需要真变异 `profile-failure.ts` 或 `notice-normalize.ts` 的方案 (b)）。本轮按台账 §32.2 的优先级只做了 (a)。

## 7. 收口自证：四条不变量（临时探针清理、本报告落盘之后复跑）

| 不变量 | 期望 | 实测逐字 | exit |
| --- | --- | --- | --- |
| `cd frontend && npm test -- profile` | 67 passed | ` Test Files  7 passed (7)` / `      Tests  67 passed (67)` | **0** |
| `cd frontend && npm test -- notice-normalize` | 44 passed | ` Test Files  1 passed (1)` / `      Tests  44 passed (44)` | **0** |
| `npx --no-install openspec validate add-user-profile --strict` | valid | `Change 'add-user-profile' is valid` | **0** |
| `git status --short`（仓根） | 除新增报告文件外无变化 | 与动作前逐字一致，唯一新增行 `?? openspec/changes/add-user-profile/red-evidence-d1-d2-2026-12-20.md` | 0 |

清理**前**的同值基线（证明动作前后同值，非只在事后取一次）：`npm test -- profile` → `67 passed (67)` / exit 0；`npm test -- notice-normalize` → `44 passed (44)` / exit 0。

lead 持有的两份文件在本轮结束时 md5（**本轮未写入**，供与 lead 自己的基线对账）：

```
11bf169f97613089473a8be838749286  openspec/changes/add-user-profile/tasks.md
3b505186742562e8ff38cabe34ec64f3  tasks/sessions/2026-12-19-add-user-profile.md
```

## 8. 红线自证

未做、也不会做：写台账或 `tasks.md`（含勾选面）、触碰 `openspec/changes/add-spots-list-page/`、写 `openspec/specs/`、写 `contracts/`（含锁值/枚举/schema）、改任何生产源码或既有测试文件、`git add`/`commit`/`stash`/`reset`/`checkout --`/`clean`、删除或临时移走源文件、起或重启 MySQL。本轮的**全部**写盘动作是：新增 2 份临时测试文件（均已删除）、2 份仓库外日志、本报告 1 份。git 侧只用 `status` 只读取证。

**一处须让 lead 知道的在册偏差（非本工位造成）**：`tasks.md` 现为 `35 [x] / 0 [ ]`，台账 §32.4 记的 `34 [x] / 1 [ ]（仅 :59 §6.4）` 已被 §12 的落地追改；本工位只读未改，登记在此以免台账下次复跑时把它误算成 fe 的动作。
