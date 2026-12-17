# Tasks — add-friendly-user-notices

前置：本变更已由人于 2026-12-15 以 `apply` 指令批准实施（解除 `AGENTS.md` 规则 2 的批准门槛）。实施遵循 TDD（规则 3）：每条 Scenario 先落一个转红的用例，再写实现。命令只用 `harness/commands.md` 登记项（规则 4）。

实施期回路偏离（已在会话中说明）：`harness/commands.md:16` 原写 RED-GREEN 高频回路用 `make test`，因后端 546 用例每轮全跑过慢、且本轮全量 `make test` 被人工取消过一次，故 RED-GREEN 改用定向 `npx vitest run <file>`，全量 `make verify` 只在收口时跑一次。

## 1. 底座：目录、禁词表、静默清单（纯数据，先让扫描判据可跑）

- [x] 1.1 建 `frontend/src/lib/notices.ts`：提示目录（条目含 `headline`/`reason`/`action` 与档位键），全部英文；本步只放结构 + 兜底档
  - 偏离登记：本步落了**全部 7 档**而非"只放结构 + 兜底档"。理由是 R1-S1 要"遍历全部条目"、R7-S1 要比较键集合，只放兜底档会让这两条判据在 §1 无对象可遍历（空集合通过 ≠ 判据成立）。加档是加严不是放松。
  - 档位键：`backend_unavailable` / `upstream_error` / `resource_missing` / `feature_disabled` / `field_check` / `route_not_found` / `generic_failure`，与 design §2 归一表逐行对齐。
  - **§2 实施期换配登记（人工放行之后）**：`upstream_error` 已更名为 `request_rejected` 并改配来源。原档在归一表里**没有触发行**（上游 5xx 逐字节透传按表落通用兜底，且 R1-S2 禁给它写 `reason`），是一个永远取不到的死档；而表内 `{error, detail}` 的非认证域码（ranking 域 `INVALID_LIMIT`/`INVALID_POSITION`/`INVALID_TIME_WINDOW`/`INVALID_SLOT_KEY`/`ITEM_NOT_FOUND`/`SLOT_NOT_FOUND`）反而无档可落。换配后：认证域那 10 枚显式排除、非认证域 `{error, detail}` 落 `request_rejected`（给 `reason`，成因确知，故移出 `UNKNOWN_CAUSE_TIERS`）。七条已放行文案一字未改，改的是一个档位键的用途与归属；完整理由与被纠正的两处表内事实见 design §2「档位与来源的配平」段。R14-S2「502 两来源落不同档」不受影响（`backend_unavailable` vs `generic_failure`）。
- [x] 1.2 建禁用词表常量（同文件或 `notices-words.ts`，登记为单一出处）：`forbidden`/`illegal`/`invalid`/`valid`/`error occurred`/`you forgot`/`please`/`sorry`/`oops` + 「内部码值原样作文案」形态
  - 落在 `frontend/src/lib/notice-words.ts`，导出 `FORBIDDEN_NOTICE_WORDS`（9 枚，逐字对齐规格）与 `FORBIDDEN_NOTICE_FORMS`（码值/键名/占位符/状态数字四类形态）+ 匹配函数，使形态规则也不外泄第二出处。
  - 实施期收窄（须保留理由）：大小写不敏感匹配用**词边界正则**而非 `includes`——否则 `valid` 会命中 `available`/`unavailable`，扫描面自身误报即失能。
- [x] 1.3 建静默负面清单（单一出处）：冷启动会话恢复失败、幂等登出、无用户动作的后台预取
  - `frontend/src/lib/notice-silence.ts`：`cold-start-session-restore` / `logout-idempotent` / `background-prefetch` + `isSilentFailure`。
- [x] 1.4 用例：目录条目三段齐备 + 词数 ≤12/≤20/≤6（R1-S1）
  - 词数预算以 `WORD_BUDGET` 单源登记，用例不重复硬编码数值（第三条断言专防此事）。
- [x] 1.5 用例：禁词扫描零命中；禁词表本身单一出处（扫描用例内不得再硬编码词表）（R5-S1/S2）
  - R5-S2 的可执行形态：禁用词作为**独立字符串字面量**只出现在词表文件（用例内再抄一份清单即被检出）；不扫"任意位置出现该子串"，否则与全站无关代码里的 `invalidToken` 之类互相误伤。
  - 另立反向自检两条：塞进表内词必须报红、三类禁用形态必须被抓——否则"零命中"可能只是扫描器失明。
- [x] 1.6 用例：提示字面量单源——静态扫 `frontend/src`，排除集显式含认证域映射文件；去掉排除集时能报出认证域条目（证明排除集生效）（R2-S1/S2、R7-S2）
  - R2-S2 的"承载提示的文件"改为**按内容判定**（凡 `import '@/lib/notices'` 者入扫描面），不维护文件清单：§3/§4 接入即自动纳入，杜绝清单漏项造成的静默失守。全站不扫的理由与实例（`SectionHeader title="Top spots this week"`）记在 design §4 与用例注释。
  - §1 期间真实树上该集合为空（尚无组件接入目录），故用临时树 fixture 走同一段扫描逻辑自检：接入目录 + 自带句子 → 必被报出；未接入目录 → 不入面。空集不等于判据成立。
- [x] 1.7 用例：非认证域目录键集合 ∩ 认证域 `AuthIssue` 映射键集合 = ∅（R7-S1）
  - 认证域 10 枚码逐字取自 `contracts/auth.openapi.yaml:479-490` 的 `AuthError.error` enum，登记在 `notices.ts` 的 `AUTH_ISSUE_CODES`；与契约的差集比对在 §2.7（R15）。含"塞进任一认证域码即被检出"的反向自检。
- [x] 1.8 停止点：目录文案与档位划分交人工过目后再进入 §2（文案是本单元最主观的产物）
  - 人于 2026-12-15 过目 7 档全部文案与档位划分后选择「照现文案放行」，三个待定项（502 拆两档、route_not_found 直说尚未建好、字段级保留 action）均按现方案保留。
  - 该次放行的对象是**七条文案**；§2 实施期发生的那次档位换配（`upstream_error`→`request_rejected`，见 1.1 换配登记）不在放行范围内，收口时 MUST 单独向人复述一遍并取得认可，不得以"文案未改"为由并入本次放行。

§1 实测证据：RED = `npx vitest run src/__tests__/notices-catalog.test.ts` → `Failed to resolve import "@/lib/notice-words"`，exit 1；GREEN = 同命令 19 passed / exit 0。收口复验 `npx openspec validate add-friendly-user-notices --strict` → `is valid`，exit 0；`make healthcheck` → 0 WARN / 0 FAIL。

## 2. 归一层：异构来源 → 提示条目

- [x] 2.1 实现归一函数：按状态码 + 响应体键集合 + 已知 `error` 码分派，禁止读 `detail` 文本（R3）
  - `frontend/src/lib/notice-normalize.ts`：`normalizeFailure(FailureInput) → NoticeEntry & {shape} | null`，分支顺序即 design §2 归一表行序。
  - 实施期口径改正（**文档与实现对齐，非新决策**）：本文件头注释一度写"状态码只在一处参与分派"，与 design §2 表 ranking 行登记的「404 一律先落资源不存在档，不看 `error` 值」冲突。实现按 design 走，头注释改为**两处**并各自写明消解的是哪个二义性（① 502 自造 vs 透传；② `{error, detail}` 分支内的 404）。两处都不是"按状态码建表"，主判据仍是键集合。
  - 分支次序上的两处显式取舍（均记于源码注释）：认证域那 10 枚的检查置于 404 规则**之前**（R7-S1 要求认证域语义不得被非认证目录文案覆盖，故认证域码无条件落兜底）；`UNAUTHORIZED` 不吃 404 规则（其实测产出者是 `AdminAuthFilter.java:31-36` 而非 `RankingApiAdvice`，把"凭据无效"说成"我们找不到那个东西"同样是不如实陈述）。
  - 新增 `NON_SEMANTIC_KEYS = ['request_id']`：R16 规定诊断参考号只读响应体 `request_id` 键，它是给人抄的号不是档位判据，故从键集合比对显式剥掉——上游开始在错误体里带它时档位 MUST NOT 漂移。
  - 产出附带 `shape` 键（本次分派依据的形状），使 R15 的契约/非契约分标成为可机器检查的事实，而不只是注释。
- [x] 2.2 用例：五类已知来源各归其档，互不相同可断言（R3-S1）
  - `it.each` 五行 + 一条"档位集合大小 == 行数 且 headline 集合大小 == 行数"的反向断言（并为同档即转红）。`tierOf` 经 headline 反查目录键并断言唯一命中，防目录出现同文案双档。
- [x] 2.3 用例：未知码 / 空体 / 非 JSON / 网络层抛错 → 同一兜底档，无未捕获异常（R3-S2）
  - 七种未知形态（未知码、框架默认五键体、空体、空对象、非 JSON 文本、fetch 抛错、什么都没有）各断言 `not.toThrow()` + 落 `generic_failure`；另立一条"未知码原值不出现在产出任一段文案"（R4-S2）。
- [x] 2.4 用例：改 `detail` 文字而保持状态码与键集合，归一结果逐字不变（R3-S3）
  - 两条：改 `detail` 全文、改 `errors` 的值而保持键名，均 `toEqual` 原结果。
- [x] 2.5 用例：成因不可知时省略 `reason` 段而非填伪原因（R1-S2）
  - 遍历 `UNKNOWN_CAUSE_TIERS` 断言无 `reason`；并直接断言归一最常落的兜底档与资源不存在档的**产出结果**也不带 `reason`（只看目录常量会漏掉"分派时现场拼一句"的走偏路径）。
- [x] 2.6 联调口径四条（本轮审计补入，均为实测事实）（R14）：
  - 转发层自造 `{error:'backend unavailable'}` 单独成档，不查后端契约枚举 ✅（并断言该串既不在认证域集也不在 ranking 契约集，堵死"顺手并入枚举查找"）
  - 502 两来源（自造 vs 上游透传）落不同档 ✅（自造 → `backend_unavailable`；`{}` 与 HTML 两个 502 体 → `generic_failure`；两档 headline 不同）
  - 消费侧不重复实现超时（静态扫描零命中）✅ 扫描清单 `lib/api.js`、`components/home/spots-ranking.tsx`、`app/(home)/demo/page.tsx` 外加归一层自身；实测三文件均存在且 `AbortSignal.timeout(`/`AbortController…setTimeout(` 零命中。转发层 `app/api/*` **不在清单内**——那里正是 3 秒口径的单点归属，`top-spots/route.ts:12,17` 的计时合法且必需。
  - HTML 错误页走兜底且不崩、不回显片段 ✅（断言产出不含 `Whitelabel` 与 `/api/home/top-spots`）
- [x] 2.7 契约溯源分标：读 `contracts/` 比对归一目录引用的契约侧枚举成员，差集为空；非契约来源显式标注且不进比对断言；`contracts/` 逐字节不变（R15）
  - 抽取器以 `required: [error, detail]` 为唯一锚点（实测该串在两份契约里各命中**恰好 1 次**，`grep -c` 坐实），命中数 ≠ 1 或找不到 `error:`/`enum:`/抽到 0 枚一律抛错——静默退化会让差集比对假达标。
  - 双向差集为空 + 两条反向自检（删一枚 → `missing` 非空；塞一枚臆造码 → `extra` 含之），证明漂移方向可检、不靠人工同步。
  - `SHAPE_ORIGINS` 8 项：2 项 `contract: true`（auth/ranking 枚举）、6 项 `contract: false` 且 note 同时含「无契约出处」与「代码实测出处 + 具体文件行号」；`contractShapeKeys()` 只返回前者，用例断言四个非契约形状不在其中。
  - 逐字节不变判据复用本仓既有两道快照锁：读 java 测试里的 `LOCKED_SHA256` 与 `createHash('sha256')` 比对，不新立第三套口径。
- [x] 2.8 用例：静默清单生效——冷启动恢复失败与幂等登出零提示节点；清单为单一出处（R6）
  - 遍历 `SILENT_FAILURE_KEYS` 断言返回 `null`，并反向断言**同一个体**无静默键时必须仍有一条提示（否则"静默"就成了吞错）。
  - R6-S2 静态判据：归一层源码内不得出现任何静默键的字面量、且必须出现 `isSilentFailure`——判定只能走清单。

§2 实测证据：RED = `npx vitest run src/__tests__/notice-normalize.test.ts` → `Test Files 1 failed` / `Tests no tests`（无法解析 `@/lib/notice-normalize`），exit 1；GREEN = 同命令 **29 passed / exit 0**。`npx tsc --noEmit` exit 0；`notices-catalog.test.ts` 复跑 19 passed 无回归。
观察项（本轮不改判，收口向人复述）：`ITEM_NOT_FOUND`（`detail` 实测为"实体不存在"）按 design §2 表落在值被拒档 `request_rejected`，其语义更接近资源不存在；实现严格按在册登记执行，未自行改配。

## 3. 组件与槽位

- [x] 3.1 `npx shadcn add alert` 生成 `src/components/ui/alert.tsx`（F5：不得从外部复制源码；零新增 npm 依赖）
  - `npx shadcn@latest add alert --yes --overwrite` → `Created 1 file: src/components/ui/alert.tsx`。`package.json` 零改动（`class-variance-authority`/`cn`/`lucide-react` 均在册），无手写复制。
  - 纪律：**不改 vendor 文件**。生成的 `Alert` 根节点写死 `role="alert"`，由 `notice.tsx` 显式传 `role` 覆盖（该组件把 `{...props}` 展开在 `role` 之后）——改 vendor 会被下一次 `shadcn add --overwrite` 静默还原，比缺属性更坏。
- [x] 3.2 `src/components/notice.tsx`：消费目录条目，支持字段级与区块级两槽位
  - `'use client'` 组件；`slot: 'field' | 'block'`，字段级要求 `fieldId` 并以 `noticeFieldDomId(fieldId)` 派生提示节点 id（控件侧与提示侧共用同一派生式，不散写第二份）。
  - `allocateSurface({fieldError, blockError})` 做**显式归槽**：不引入隐式去重状态——RSC 每请求渲染下共享状态是可疑物，显式归槽既可测也可读（R8-S3）。
  - `data-notice-tier` 由 `headline` 反查目录得到（`headline` 目录内唯一，`notice-normalize.test.ts` 有唯一性断言）；反查不到即属性缺省、R9-S3 当场转红——这是"文案不得绕开目录"在渲染侧的兜底。
- [x] 3.3 播报属性按渲染侧分岔：SSR 直出 → `aria-live="polite"`／`role="status"`；用户动作触发的客户端更新 → `role="alert"`。**两路各立独立判据，禁止「`role=alert` 或 `aria-live`」合取断言**（直出节点上的 `role="alert"` 不播报，合取会假达标）（R13）
  - 两个独立判据函数 `announcedOnDirectRender`（仅认 `aria-live="polite"`/`role="status"`，且遇 `role="alert"` 直接判失败）与 `announcedOnClientUpdate`（仅认 `role="alert"`），各配一条反向自检（直出改成仅 alert → 假；客户端降级为仅 polite → 假）。
  - R13-S2 的可执行形态：逐行扫 `src/__tests__/*.test.ts(x)`，禁三种合取写法（`||`、`??` 两种方向并列、CSS 选择器逗号并列）。**被禁形态用字符串片段运行时拼装**——写成一条字面量正则，扫描行自己就是第一个命中，扫描器随即永远零命中，那是判据失能不是判据成立。
  - 口径澄清（记此防误读）：R13 的按渲染侧分岔**同时作用于两槽位**。R9-S1 把 live 区域要求限定在"非字段级"是**下限而非禁令**；直出侧给字段级 `role="status"` 无害（读屏靠 `aria-describedby` 播报），而 R13-S3 的措辞是"该提示节点带 `role=alert`"，未开字段级例外。R9-S1 的用例因此改走直出侧判据（严于规格下限），以避开 R13-S2 点名的合取形态。
- [x] 3.4 用例：两槽位各就其位、无 modal/dialog 语义角色、无全局弹射容器、同一失败不重复呈现（R8）
  - S1 断言字段级节点是控件的 `previousElementSibling`、区块级节点落在区块容器内，且整棵树无 `role="dialog"`/`role="alertdialog"`/`aria-modal`。
  - S2 扫 `src/app/**/layout.*` 全部不得 import `@/components/notice`（布局根不得挂"任何失败都自动往上挂"的容器），并用 fixture 断言关掉显式渲染点即零提示节点。
  - S3 归槽后同句出现一次；`bypass` 分支绕过归槽即出现两次——反向自检，证明归槽真的在起作用。
- [x] 3.5 用例：字段级经 `aria-describedby` 关联；非字段级进实时区域；颜色非唯一信号（存在图标或形态信号）（R9）
  - S2 另断言 `aria-describedby` 里每个 id 都能在容器内解析到真实节点（悬空引用即 a11y 失效），且控件有非空 `label`。
  - S3 三重非颜色信号：`<svg>` 图标 + `border` 形态类 + `data-notice-tier`；反向断言把图标与形态标记都剥掉后判据失败。图标带 `aria-hidden="true"`（播报靠 live 区域正文，不让读屏重复产出无意义音）。
- [x] 3.6 用例：报错不清空输入、只标记出错控件（R10）
  - S1 失败前后两输入值逐字相同，并现场走"重置"路径证明同一条断言会转红（不是恒真比较）。
  - S2 仅出错字段带 `aria-invalid` + `aria-describedby`，其余字段两者皆无、值不变，且 `data-notice-slot="field"` 节点恰一个。
- [x] 3.7 用例：技术细节不进 DOM——框架默认体五键字段值、异常串、`Error:` 前缀、状态码数字（R4-S1/S2）
  - 框架默认体五键的值逐个断言不出现（含 `\b500\b` 数字），产出只含该档目录文案；`fetch` 抛出的 `Error('/api/hello failed with status 502')` 对应失败态不含 `Error:`/`502`/`/api/hello`。
- [x] 3.8 诊断参考号元件：取值只读响应体 `request_id` 键（转发层剥头，读 `X-Request-Id` 恒 undefined）；无该键时整体缺省；为取号新增请求或改转发层属违例（R16）
  - `readRequestId(FailureInput)` 落在归一层（它已解析过一次体），归一结果附带 `requestId`；`Notice` 有值才渲染 `[data-notice-ref]`，正文句子（`[data-notice-headline]`）不含该号。
  - 判据含静态扫：`lib/notice-normalize.ts` 与 `components/notice.tsx` 不得出现追踪响应头名或 `headers.get(`，归一层不得出现 `fetch(`（不得为取号新增请求）。
  - 参考号与档位解耦：同一个体带不带 `request_id` 档位不变（`NON_SEMANTIC_KEYS` 把它从键集合比对里显式剥掉）。
  - 标签 `REFERENCE_LABEL = 'Reference'` 入 `notices.ts` 但**不入 `NOTICE_KEYS`**——它不是三段式提示句，不受词数预算与档位遍历约束；放目录里是为了不让"用户可见字面量只有一处出处"这条判据为一个标签破口。
- [x] 3.9 用例：`action` 渲染为可聚焦按钮/链接并可触发一次重试（R1-S3）
  - `onRetry` → `<button>`（`focus()` 后成为 `document.activeElement`，点击恰好一次）；`href` → 带 `href` 的 `<a>`；两者都不给 → 退化为 `<span>` 文字，仅适用于无页内动作可对号的条目（如字段级"改好再交"），并由用例把这条退化路径显式钉住。

§3 实测证据：RED = `npx vitest run src/__tests__/notice-component.test.tsx` → `Failed to resolve import "@/components/notice"`，exit 1；GREEN = 同命令 **21 passed / exit 0**。`npx tsc --noEmit` exit 0；`npx vitest run src/__tests__/styling.test.mjs`（内含 `next build` 冒烟）通过——首轮它曾因本用例里的 `HTMLInputElement.labels` 类型问题被 `next build` 的类型检查挡下，修掉后转绿，说明该冒烟确实覆盖了新文件。
用例侧三处实现期缺陷留档（都属"判据自身失能"，非产品缺陷）：① 本仓 vitest 未开 `globals`，RTL 不自动清理，须显式 `afterEach(cleanup)`，否则 `queryByRole` 数到上一条用例的残留节点；② RTL 返回的 `getAllByText` 绑的是 `baseElement`（`document.body`）而非 `container`，同一条用例内两次 `render` 之间必须 `unmount()`；③ 见 3.3 的正则片段拼装。

## 4. 接入三处现状

- [x] 4.1 `src/lib/api.js`：改为读错误体并交出状态码 + 响应体，不再只凭 `res.ok` 抛压缩异常（demo-api delta）
  - 产出改为判别式结果：成功 `{ok:true,message}`；HTTP 非 2xx `{ok:false,status,bodyText}`；fetch/读体/`json()` 抛错 `{ok:false,transportError}`。整个函数体包在一个 try 里——200 但体不是 JSON 也是一次可归一的失败，不该冒到调用方。
  - 错误体**原文交出、不在此解析**：502 的「转发层自造 vs 上游逐字节透传」要靠体消解（R14-S2），在这里 `json()` 一次会对 HTML 错误页抛错，反而把可判形态变成不可判。
  - 同文件 `src/__tests__/api.test.js` 的两条陈旧用例改判：原 `rejects.toThrow(/502/)` 与 `rejects.toThrow(TypeError)` 固化的是本单元作废的"失败=抛压缩异常"契约；改判后断言 `resolves` 交出 status/bodyText，且传输层交出**异常对象本身**而非其消息串。
- [x] 4.2 `src/app/(home)/demo/page.tsx`：错误态改走目录，保留 `id="hello-error"`；作废 `String(err)` 拼接
  - 三态互斥 `loading|ok|error`；失败态存归一后的目录条目（非异常对象、非消息串），挂 `<Notice id="hello-error" source="client" onRetry>`；loading 句 `Connecting to the backend…` 是页面局部字面量（loading 非失败态、目录无此句可取，故不入 R2 扫描面），带 `aria-busy="true"`。
  - 偏离登记：`Notice` 新增可选 `id` 属性以承接既有稳定节点 `hello-error`（外部锚点与判据挂在提示节点本身，不另包一层壳）。
- [x] 4.3 用例：`/demo` 三态 + 不回显异常串 + 取数封装交出错误体 + 两态不同节点 + 本页不假设统一超时口径（`/api/hello` 转发层无超时）
  - 新 `src/__tests__/demo-page.test.tsx` 11 用例：封装三态、`/demo` 三态、不回显、两态互斥、重试计数触发取数一次、超时口径静态扫描（本链路无超时假设）。`npx vitest run src/__tests__/demo-page.test.tsx` → 11 passed。
- [x] 4.4 `src/components/home/spots-ranking.tsx`：降级时骨架 + 区块级提示；**不新增消费侧超时**（3 秒属转发层，口径见 delta）
  - `SpotsRanking({retryHref='/'})`：非 2xx 读体原文交 `normalizeFailure({status,bodyText})`，catch 交 `{transportError}`；失败返回 `<HomeBlockSkeleton state="failed">` 内挂 `<Notice source="server" slot="block" href={retryHref}>`。RSC 不能把函数作 prop 传客户端组件，故动作走 href 指向首页整页重取，不引 `useRouter`、不改组件为客户端。零消费侧超时。
  - 偏离登记（待裁，AI 未定案）：delta 要求 `APP_ORIGIN` 错配失效形态「与后端未起同档」，但实测两档同形不同档——后端未起 = BFF 502 自造体 → `backend_unavailable`，`APP_ORIGIN` 错配 = 传输层抛错 → `generic_failure`。用例只钉「同形（骨架 + 一条兜底提示）」并在该处注释 pin `generic_failure`，不伪造 `{error:'backend unavailable'}` 冒充；须人裁是否统一档位。
  - 其它观察项：`UNAUTHORIZED` 枚外码（管理端 `AdminAuthFilter.java:31-36` 写死）归 `assert-contract-error-enum-matches-spec` 登记守卫覆盖（人裁决，未改契约/实现）；`ITEM_NOT_FOUND` 落 `request_rejected` 为观察项，未单列档位。
- [x] 4.5 改 `src/__tests__/spots-ranking.test.tsx:119-129`：该用例现固化「失败=纯骨架」，改判为「骨架 + 提示」；同步 `block-skeleton` 的 `aria-busy` 只在加载态成立（R12）
  - `block-skeleton.tsx` 加 `state?: 'loading'|'failed'` + `children`：失败态不写 `aria-busy`、去 `animate-pulse` 与 `Loading` sr-only、保留 `data-skeleton` 与 id/280px 定高（D-10）。RED 阶段 5 failed / 10 passed，GREEN 后 `npx vitest run src/__tests__/spots-ranking.test.tsx` → 15 passed；`home-anchor.test.tsx` → 4 passed。
- [x] 4.6 用例（端到端，须真实双起）：`make dev-backend` + `make dev-frontend` 下首页取到真实榜单；仅起前端时首页不 500 且榜单为骨架 + 提示；注入错误 `APP_ORIGIN` 时失效形态同兜底档（榜单链路独有的服务端回连自环）
  - 新 `frontend/tests/e2e/user-facing-notices.spec.ts` 7 用例，`E2E_TOPOLOGY=full|frontend-only` 由运行者显式声明、缺声明即 skip（防双向假达标）。沙箱内服务随命令结束回收，故 `make build` 后在同一条命令内 `make dev-up ARGS=--build` → 跑两拓扑 → `make dev-down`：**double 起 2 passed、仅前端 5 passed，共 7 passed**。
  - 运行态口径：`next dev` 下 React 不 hydrate（`/\_next/hmr` WebSocket `ERR_INVALID_HTTP_RESPONSE`），客户端 effect 不执行、DOM 停 loading；三态运行态判据只在 `next build` + `next start` 产物上成立，与仓库既有 `E2E_PROD` 纪律一致。`4.6` 的 `APP_ORIGIN` 子项按上条「同形不同档」登记为同形断言，档位统一待裁。
- [x] 4.7 `src/app/not-found.tsx`：站内风格落地页 + 可聚焦返回入口；文案取自目录；不回显路由结构／状态码；不谎称「已删除」或「服务不可用」（R11）
  - 新 `<section className="fx-shell fx-section w-full">` 内 `<Notice notice={NOTICES.route_not_found} source="server" slot="block" href="/">`，metadata title `Nothing here yet`。不另加 h1（全站唯一 h1 属 Hero）。`npx vitest run src/__tests__/not-found-page.test.tsx` → 4 passed。

## 5. 收口

- [x] 5.1 `npx openspec validate add-friendly-user-notices --strict` 通过（exit 0）
  - 实跑两次（§4 编辑后复跑）：`Change 'add-friendly-user-notices' is valid`，exit 0。
- [x] 5.2 `make verify` 通过；前端 vitest 全绿；`make healthcheck` 无新增 WARN/FAIL
  - `make verify`：Java 39.588s finished；前端 vitest **26 files / 262 tests passed**（含 `styling.test.mjs` 内 `next build` 冒烟）。
  - `make healthcheck`：`doctor: 16 OK, 0 missing` / `healthcheck: 0 WARN, 0 FAIL`，exit 0。
  - 契约未动：两份 contracts 的 sha256 与 java `LOCKED_SHA256` 一致。
- [x] 5.3 归档同步：`openspec/specs/README.md` 追加 `user-facing-notices`（顺带处置该清单已归档 `homepage-trust` 未登记的漂移，见 `tasks/sessions/2026-12-15-explore-next-unit.md:60`）；`context/architecture.md` post-archive sync 增补提示层
  - `specs/README.md` 补登 `homepage-trust/`（spec.md 早已在 `specs/`，原清单漏登）；`user-facing-notices/` 以「待归档登记」段如实收录——delta 已 apply、实现已验证，但**归档动作未执行**（人裁决不动 git、不改 proposal 状态行、不把 delta 合入稳态 spec），故不把不存在的 `specs/user-facing-notices/spec.md` 写成已归档。
  - `context/architecture.md` 组件清单增一行提示层 + 数据/控制流约定补两条（取数封装判别式结果、用户面归一链路），对应规格列注明 delta 待归档。
- [x] 5.4 新增 ADR：「用户面提示三要素（发生了什么／可能原因／下一步）与 `context/conventions.md:21` 开发者面三要素（含路径／键名）分离」——属 `context/decisions/README.md:7-9` 的「影响所有人的约定」
  - 新增 `context/decisions/0008-separate-user-facing-and-developer-error-elements.md`（accepted，关联本 change / D-5）；`reason` 可选且不得编造是两套三要素的分水岭。`conventions.md:21` 正文未改，靠 ADR 双向引用维持可见性。
- [ ] 5.5 人工签名收口（同 `add-user-authentication` 7.4 口径：须人工 `reviewed by <名字>`，AI 不得自行勾选）
  - 留白待人工；本单元 `notices §5.5` 与 `add-user-authentication §7.4` 均由人签 `reviewed by <名字>`，AI 不代签。
- [x] 5.6 backlog 登记（本单元只登记不实施）：① 后端非认证域（task/ai/ranking）advice 缺口与 Spring 默认体消除；② `/api/hello` 转发层缺超时；③ 转发层剥离 `X-Request-Id` 头导致诊断参考号只能取体键——若未来要呈现头值，须先改转发层并另开变更；④ 转发层自造 `{error:'backend unavailable'}` 无契约出处，是否入 `contracts/` 待定；⑤ axe／Lighthouse 级可访问性门禁（`tasks/backlog.md:20`）
  - 五项已登记到 `tasks/backlog.md` 新「用户可见提示（add-friendly-user-notices 移交项）」段：`notice-advice-gap-non-auth-domains`、`add-hello-route-timeout`、`forward-x-request-id-header`、`decide-fabricated-backend-unavailable-contract`、`notice-a11y-gate`。⑤ 仅追加判据，门禁本体已在上文 `add-frontend-e2e-toolchain`，未重复开条。
