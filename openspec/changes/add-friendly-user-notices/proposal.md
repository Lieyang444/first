# add-friendly-user-notices

状态：apply（人于 2026-12-15 以 `apply` 指令批准实施；实施遵循 TDD，收口须 `make verify` 全绿）

## Why

系统各处已经会失败，但**用户看不见失败，或看见的是技术残渣**。三条已实测的具体现状：

1. **首页首屏核心内容失败对用户完全静默**。`frontend/src/components/home/spots-ranking.tsx:17-27` 在取数抛错、响应非 2xx 或 3s 超时后 `console.error` 并返回 `<HomeBlockSkeleton/>`；`frontend/src/components/home/block-skeleton.tsx:16-24` 里唯一的文字是 `<span className="sr-only">Loading</span>`。用户看到的是一块无限 pulse 的灰块，与"还在加载"视觉完全相同，读屏用户被告知"Loading"——**降级态被伪装成加载态**。且 `frontend/src/__tests__/spots-ranking.test.tsx:119-129` 断言的正是这块骨架，即该行为目前由测试固化，不是无人发现的疏漏。
2. **全站唯一的文字错误态是一行异常拼接串**。`frontend/src/lib/api.js:4-6` 只看 `res.ok` 就把错误压成 `Error('/api/hello failed with status 502')`，从不读转发层已经备好的 `{error:'backend unavailable'}`；`frontend/src/app/(home)/demo/page.tsx:25,38` 又把 `String(err)` 原样渲染，用户最终读到 `Backend unavailable: Error: /api/hello failed with status 502`。
3. **点首页主 CTA 会撞 Next 内置英文 404**。`frontend/src/lib/routes.ts:5-9` 自认 `/assistant`、`/community`、`/spots/{id}` 的 404「属预期中间态」，全站无 `not-found.tsx`，用户得不到任何"这里还没有东西 / 可以去哪"的信息。

基建层面同样缺位（均已实测）：`frontend/src/components/ui/` 只有 `button`/`card`/`reveal` 三件，**没有任何能承载提示的组件**；全 `frontend/src` 的 `aria-live` 与 `role="alert"` 零命中；没有集中的"错误码/来源 → 文案"目录；`context/conventions.md:21` 虽写了「错误信息三要素：出了什么、涉及什么（路径/键名）、建议动作」，但它第二要素是**路径/键名**——那是面向开发者与日志的约定，面向终端用户的第二要素应当是**可能原因**，两者必须分开，否则会制度化地把技术细节推给用户。

后端侧的异构形状是这件事的真实约束而非本单元的对象：`AuthApiAdvice` 出 `{error, detail}`、`TaskApiAdvice` 出 `{errors:{字段:中文文案}}` 与 `{error:"任务不存在", taskId}`、`RankingApiAdvice` 出 `{error, detail}`、`AssistantController` 出单键 `{error:"助手未启用"}`，而 advice 覆盖面之外（各域 404/405、ai 模型故障 500、ranking 管理端类型不匹配与不可解析体）一律吐 Spring 默认体（`timestamp`/`path`/`status`，`message` 默认空）。`openspec/changes/add-error-request-id/proposal.md:17` 已明文把"全仓统一"划为另一件事。所以**本单元是纯消费方**：在页面/组件层把异构来源归一成一种用户可读的提示，不改任何后端错误体。

外部范式给的是可量化口径，不是风格偏好：Nielsen 第 9 条启发式要求"平实语言（不含错误码）、精确指出问题、建设性给出解决方案"；NN/g 2023 细则给出「至少 3 个错误指示器且不得只靠颜色」「阅读难度 Flesch-Kincaid 7–8 年级或更低」「错误码若呈现须视觉弱化或按需展示」「弹框只留给高代价决策，被动告警用 banner/label」「不得过早报错」「语气不归咎用户、把责任放在系统侧」；GOV.UK 给出禁用词表（`forbidden`/`illegal`/`invalid`/`valid`/`you forgot`/`please`/`sorry`/`oops`）；WCAG 2.2 SC 3.3.3 要求"已知修正方式时必须给出建议"。本单元把这些转成**可执行判据**，不写成风格愿望。

## What Changes

- 新建 capability `user-facing-notices`：定义用户可见提示的**结构、语气、呈现位置、可访问性与单源所有权**，并把现有各处失败态接上它。
- **提示条目三段式**：`发生了什么`（headline，必选）+ `可能原因`（reason，可选且仅在能如实说出时出现，MUST NOT 编造）+ `下一步`（action，必选，优先是可点的动作而非文字指引）。长度上限写成可断言的字词数（headline ≤ 12、reason ≤ 20、action ≤ 6）。
- **归一层落在页面/组件层**：一张「来源 → 提示」映射，覆盖转发层 502、`{error,detail}`、`{errors:{字段:文案}}`、`{error:"任务不存在",taskId}`、单键 `{error:"助手未启用"}`、以及 advice 之外的框架默认体（走兜底档）。转发层 MUST NOT 参与归一（`ADR-0004` 薄 BFF 逐字节透传是硬约束）。
- **不暴露技术细节成为可判据**：用户可见文案 MUST NOT 含 HTTP 状态码数字、异常串、`Error:` 前缀、内部键名、类名、堆栈，也 MUST NOT 渲染框架默认体的任何字段值（`timestamp`/`path`/`status`）。诊断信息（含 `request_id`）只进日志；若要呈现参考号，MUST 是独立、视觉弱化、可缺省的元件，MUST NOT 内嵌进 `detail`（与 `add-error-request-id/specs/error-correlation/spec.md:49` 同口径）。
- **风格一致成为可判据**：提示文案目录单文件；目录条目的三段齐备性与长度上限由 schema 用例校验；全站用户可见提示字面量 MUST NOT 出现在目录之外；一份禁用词表由静态扫描执行。语言沿用**全站英文单语**（`frontend/src/app/layout.jsx:22` `lang="en"`），本单元不引入 i18n。
- **必须保持静默的路径写成负面清单**：无用户动作的后台失败（冷启动恢复、幂等登出、榜单之外的预取）MUST NOT 弹提示——统一提示最大的风险就是把"没有消息"变成"凭空报错"。
- 界面落地：新增 `alert` 公共件（经 `npx shadcn add`，Radix base，**零新增 npm 依赖**）；`/demo` 错误态改走目录；首页榜单降级新增一条区块级提示（骨架保留为内容占位以消除布局位移）；新增全站 `not-found.tsx`，把默认英文 404 换成可读落地与去处。
- BREAKING（对界面文案，不对 wire）：`/demo` 现有 `Backend unavailable: Error: …` 文案作废；首页榜单"静默骨架"作废。

## Impact

**依赖**

- **不依赖** `add-user-authentication` 与 `add-error-request-id` 的归档：本单元不改后端错误体、不碰 `contracts/`，只消费现状形状。
- **须与 `add-frontend-auth-pages` 协调文案单源所有权**（该变更在途）。它的 `specs/auth-session-ui/spec.md:143`「错误码到界面文案的映射是单源且对未知码有兜底」把认证域文案钉在"单一文件、字面量 SHALL NOT 出现在该文件之外"。本单元用**来源域分区**解决而非 MODIFIED：提示目录 MUST NOT 含认证域 `error` 码条目，本单元的单源与禁用词扫描 MUST 显式排除认证域映射文件。分区规则本身立成 Requirement（见 delta R7），使"谁拥有哪块文案"是规格而非口头默契。

**须改判的既有条文（delta 的 MODIFIED，写全量）**

- `openspec/specs/homepage-top-spots/spec.md`「取数失败或超时降级为定高骨架且不向外抛错」：保留"不向渲染外抛错""骨架定高消位移""MUST NOT 新增 `error.js`/`loading.js`/`ErrorBoundary`"，改判的是"用户只看到骨架"这一点——新增一条区块级提示。这是本单元唯一改变既有已交付用户行为之处。
- `openspec/specs/demo-api/spec.md`「前端消费示例接口」：保留"loading 与 error 渲染不同节点、error 节点带稳定 `id="hello-error"`、文案英文"三条既有判据（不削弱），新增"提示取自目录且 MUST NOT 含异常串"。诚实说明：现状那行异常串**并不违反**该 Requirement（它是英文、可区分、有稳定 id），它违反的是本单元新增的判据。

**受影响区域**

- 前端新增：`src/components/ui/alert.tsx`（CLI 生成）、`src/lib/notices.ts`（目录 + 禁用词表 + 归一函数）、`src/components/notice.tsx`、`src/app/not-found.tsx`；改动：`src/components/home/spots-ranking.tsx`、`src/app/(home)/demo/page.tsx`、`src/lib/api.js`（改为读错误体并交出归一所需信息）。
- 归档时同步：`openspec/specs/README.md` 追加 `user-facing-notices`（该清单现存漂移——已归档的 `homepage-trust` 未登记，见 `tasks/sessions/2026-12-15-explore-next-unit.md:60`，本单元动该清单时须一并处置）；`context/architecture.md` post-archive sync 增补提示层；`context/decisions/` 新增一条 ADR 记录「用户面三要素与 `conventions.md:21` 开发者面三要素的分离」（属 `context/decisions/README.md:7-9` 的"影响所有人的约定"）。
- **不改后端、不改 `contracts/`、不改任何认证域文件、不新增依赖**（`harness/guardrails.md:13`）。

**前后端联调面（复核补入，均为实测事实）**

接口契约的共享目录是仓库根下的 `contracts/`（绝对路径 `/root/workspaces/test1/my-First-P/my-first-project/contracts`），在册三份：`auth.openapi.yaml`、`auth.api-spec.md`、`home-ranking.openapi.yaml`。本单元是契约的**只读消费方**，不改其中任何文件；归一层引用的形状里只有认证域 `{error, detail}` 与 10 枚 `error` 枚举能在该目录定位到出处，其余三类后端形状加转发层自造的 `{error:'backend unavailable'}` 实测**零契约出处**（`grep -rc 'backend unavailable' contracts/` 命中 0）。这一半不可校验的事实必须显式登记，否则归一目录会给人「全部有契约保障」的错觉（R15）。

复核查出并已在 delta 内改判/补写的六处联调缺口：

| # | 缺口 | 实测依据 | 落点 |
| --- | --- | --- | --- |
| J-1 | 既有 `homepage-top-spots` 条文把「3 秒超时」写在 `SpotsRanking` 名下，实际该超时属转发层，组件内无任何超时实现 | `top-spots/route.ts:12,17` 有 `AbortController`；`spots-ranking.tsx:15-27` 无 | 改判归属 + 禁消费侧重复实现（静态扫描） |
| J-2 | 转发层构造回传只带 `content-type`（榜单另带 `x-cache`），上游响应头被剥；`add-error-request-id` 承诺的 `X-Request-Id` 头到不了消费侧，而本单元的诊断参考号元件未写取值来源 | `hello/route.js:16`、`top-spots/route.ts:24-29` | 新增 Requirement：取值只读响应体 `request_id` 键，读头即转红 |
| J-3 | 502 有两个来源（转发层自造 / 上游自身 5xx 逐字节透传），原归一表未区分，会落同档 | `route.js:12` 自造 vs `route.js:16` 透传 | 新增判据：凭响应体区分，落不同档 |
| J-4 | 榜单降级是 SSR 直出，`role="alert"` 在直出节点上不播报；原「`role=alert` 或 `aria-live`」合取断言对该路径恒真，构成假达标 | `spots-ranking.tsx:15` 为 async RSC | 新增 Requirement 按渲染侧分岔 + 禁单一合取断言 |
| J-5 | 全 delta 只有一条端到端联调判据（在 `demo-api`），而榜单是 RSC→BFF→后端三跳，多出的**服务端回连自身**一跳无任何判据（`APP_ORIGIN` 错配会表现为无解释的永久骨架） | `spots-ranking.tsx:11-13` 按 `APP_ORIGIN ?? localhost:3000` 回连；`frontend/.env.local.example:13` | 补三条端到端判据（真实双起 + 仅前端 + 注入错 `APP_ORIGIN`） |
| J-6 | 契约改了枚举、前端归一目录没跟，这个失效方向无判据；既有镜像纪律只覆盖 DTO 字段不覆盖错误码 | `frontend/src/__tests__/top-spots-contract.test.ts` 读契约比对字段 | 新增 Requirement：契约侧差集用例 + 非契约侧显式标注不伪造 |

另记一条现状差异（本单元不改，仅禁止误用）：`/api/hello` 转发层实测**无超时**，与 `/api/home/top-spots` 的 3 秒不同，故 `/demo` 侧不得假设统一超时数字（`demo-api` delta 新增 Scenario）。转发层剥离 `X-Request-Id` 头与自造码无契约出处两项已登记 backlog（tasks 5.6 ③④），改转发层属另开变更。


- 风险①：统一提示最容易造成的退化是**虚假反馈**。`add-frontend-auth-pages/specs/auth-session-ui/spec.md:129` 与 `:105` 已分别钉住"冷启动恢复失败 SHALL 静默""幂等登出不呈现失败"。本单元的负面清单（R6）与那两条同向；若实施时把它们做成弹提示，那两条会当场打红——这是刻意保留的牙齿。
- 风险②：给非认证域补 `@ControllerAdvice` 看似顺手，实为插队——auth 错误体键集合被在途两个变更双重占用（`{error,detail}` 与 `{error,detail,request_id}`），`add-error-request-id/proposal.md:17` 明文不动他域。本单元只在**前端**兜住框架默认体；后端非认证域的默认体缺口登记 backlog（见 tasks §5）。
- 风险③：`alert` 件若从外部复制源码触 `TECH_SELECTION.md:42` F5 与 `openspec/specs/styling/spec.md:27`；颜色若作唯一信号触 NN/g 与既有可访问性口径。两者都写成判据。
- 回滚：revert 即可。零迁移、零配置、零后端改动，产物是纯新增文件加三处前端改动。

## Out of Scope

1. 后端错误形状统一、为 task/ai/ranking 补 advice、消除 Spring 默认体——`add-error-request-id` 已明文排除他域，全仓统一是独立单元；本单元登记不实施。
2. 认证界面与认证域错误文案：全部归 `add-frontend-auth-pages`（`auth-session-ui`）。本单元只保证不与其抢单源。
3. i18n 与多语言提示：全站英文单语由多处规格钉住（`demo-api/spec.md:16`、`homepage-top-spots/spec.md:174`、`add-frontend-auth-pages/proposal.md:68`）；`ADR-0003:26` 把"需要国际化文案"列为须另开变更的重评信号。
4. 引入 toast/snackbar 类库：需新增运行时依赖（触 `harness/guardrails.md:13`）且 `TECH_SELECTION.md:42` F5 禁混入其他组件库。取"就地内联 + 区块级 banner"两槽位，同时符合 NN/g"提示贴近错误源"。
5. 补建 `/assistant`、`/community`、`/spots/{id}` 页面本身：本单元只交付它们当前的可读落地。
6. 表单校验时机改造：`add-frontend-auth-pages/specs/auth-session-ui/spec.md:24` 已裁定"本地校验不阻断请求、最终判定归服务端"，本单元不重开。
7. axe / Lighthouse 级可访问性机器门禁：`tasks/backlog.md:20` 工具链未交付；本单元只在 vitest 层立可访问性判据。
8. `frontend/src/lib/api.js` 的 TS 化与 `typed-api-client`（`tasks/backlog.md:16`）：另单元；本单元只做该文件"读错误体"这一处必要改动。
