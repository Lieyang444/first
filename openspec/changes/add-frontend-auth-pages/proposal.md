# add-frontend-auth-pages

状态：propose（待人工批准；批准前不写产品代码）

## Why

后端认证域已交付 11 条用户面端点（`openspec/changes/add-user-authentication/design.md:81-91`，端点表第 1–11 行），但浏览器侧**完全没有抵达它的路径**。实测三处零命中：`frontend/src/app/` 下无 login/register/auth 任何路由；`frontend/src/app/api/` 下只有 `hello/route.js` 与 `home/top-spots/route.ts` 两个转发层，`/api/auth/**` 零命中；`frontend/src` 全文 `Authorization`、`Bearer`、`localStorage`、`sessionStorage` 全部零命中（唯一 `token` 命中是 `contrast.test.mjs` 里的 CSS 颜色变量辅助函数）。即"能力已建成、入口不存在"。

这个单元不是"可以开始做了"，而是**三个已在册的约束正在等它**：

1. `tasks/backlog.md:54`（`add-auth-bff-same-origin-forwarding`）逐字写「**触发条件＝认证页面单元开工**」，并要求该单元先交付 `src/app/api/auth/**/route.ts` 再写页面取数。
2. `openspec/changes/add-error-request-id/design.md:49-50`（D-7）把认证域转发层的实现显式推给本单元：「`/api/auth/**` 的转发层现在写没有判据对象……随认证页面单元落地」。
3. `openspec/changes/add-error-request-id/specs/same-origin-api-routing/spec.md:33-36` 已为它立了顺序判据：「该单元必须先交付认证域各端点的转发层，再写页面取数逻辑；页面 SHALL NOT 先直连上游再"回头补转发"」。
4. `tasks/backlog.md:48`（`frontend-auth-dto-id-as-string`）：「属认证前端页面单元的裁决；该页面单元开工时 MUST 一并定」。

不先把约束立成规格，本单元最可能出现的两种劣化都有明确动机与现成的"顺手做法"：一是为了让页面先跑通而**给后端补 CORS 让浏览器直连 `:8080`**——`SameOriginRoutingGuardTest:132-134` 已明写「认证域是凭据面……`/api/auth/**` 不得为将来的页面开 CORS」，而这条护栏目前只守后端、不守"页面里写死一个绝对上游地址"；二是用 `localStorage` 裸存 30 天 refresh 令牌——这是 XSS 下最值钱的一枚凭据，检查点 `tasks/sessions/2026-12-15-explore-next-unit.md:139`（G2）已把它登记为**须人重述**的安全裁决，而不是可自行定案的实现细节。

## What Changes

- 新建 capability `auth-session-ui`（前端认证界面与客户端会话态），覆盖注册、邮箱验证、登录、登出、冷启动会话恢复、静默续期、改密、找回密码、自助删除九条流程的**外部可观察行为**。
- **转发层先行**：11 条用户面端点各建一个 `frontend/src/app/api/auth/**/route.ts`，形状照抄 `openspec/specs/homepage-top-spots/spec.md:25` 既有 BFF 判据（`BACKEND_URL` 缺省 `http://localhost:8080`、`cache: 'no-store'`、`AbortController` 3s 超时、上游状态码与响应体逐字节透传、不可达/超时归一 502 `{error:'backend unavailable'}`）。
- 页面与路由：`/login`、`/register`、`/verify-email`、`/forgot-password`、`/reset-password`、`/settings/password`、`/settings/delete`；导航区呈现登录态与登出。新文件一律 `.ts/.tsx`（`tasks/backlog.md:15` 底座已就绪）。
- **凭据保管的不变式**：无论最终取哪条路线（见 Impact 待裁决 P-1），凭据 MUST NOT 出现在 URL、日志、埋点、错误文案或任何可被页面脚本任意读取的持久化介质之外的第二份拷贝；MUST NOT 出现后端下发的 `Set-Cookie`（`design.md:406`）。
- **状态管理**：客户端认证态的单一来源与其可观察迁移（未登录 / 恢复中 / 已登录 / 待验证 / 锁定 / 已删除），并发 401 只触发一次轮转。
- **表单校验职责边界**：前端只做本地可判定的即时反馈；口令长度 MUST NOT 做本地校验（`tasks/backlog.md:50` 明文「客户端 SHALL NOT 据长度关键字做本地校验」），最终判定一律以服务端响应为准。
- **异常提示单源**：`Error.error` 码 → 界面文案 的映射表是本单元唯一出处，含未知码兜底；重试时机只看状态码 / `error` 码 / `Retry-After`，MUST NOT 读 `WWW-Authenticate`（`tasks/backlog.md:52`）。
- 零新增运行时依赖（不引入 React Query/SWR/Redux/Zustand/react-hook-form，也不新增 shadcn 组件之外的 UI 库）——引入依赖须走变更（`harness/guardrails.md:13`）。

## Impact

**依赖（按 `openspec/changes/README.md:28` 声明，按序归档）**

- 依赖：`add-user-authentication`。三条硬前置未解除：其 `tasks.md:92` 的 §7.4 `reviewed by` 人工签名未取得；其 §9.1–§9.5（delta 合并进稳态 `openspec/specs/authentication/`）未执行；稳态规格里 `authentication` capability 尚不存在（`openspec list --specs` 现列 13 能力，无该项）。**本单元不编辑该 change 的任何文件**，也不引用其未归档的 delta 文本作为承诺基线。
- 依赖：`add-error-request-id`。它把 `Error` 从两键 `{error, detail}` 改为三键含 `request_id`，其自身 tasks 仅 2 done / 14 todo 且 T1 前置阻塞在上条。**故本单元的错误体判据一律写成"按 `error` 码分派、对键集合数量不敏感"**，不得写"键集合恰为 2"或"恰为 3"。

**待人工裁决（写不出 SHALL 的部分，全部落 design.md）**

| # | 事项 | 为何不能自行定 |
| --- | --- | --- |
| P-1 | refresh 令牌（30d）在浏览器侧的落点与 BFF 是否升级为"持凭据的转发层" | 检查点 `2026-12-15-explore-next-unit.md:139`（G2）在册。`design.md:406` 否决 Cookie 会话，但那只约束后端不下发；`httpOnly` cookie 若要成立只能由 BFF 下发，而 ADR-0004 与 `frontend/next.config.mjs:2-4` 都要求 BFF"只做转发、不加业务逻辑"。两条不能同时保持原样。**人裁决（2026-12-15，取形态 A）**：凭据保持浏览器可读写介质（access 只在内存、refresh 落持久介质），BFF 不升级为持凭据层、不动 ADR-0004、不引入 cookie 序列化与 CSRF 面。裁决同时接受两条绑定的后果：① 形态 A 的 XSS 可窃性（G2 的实质担忧）作为**已知残余风险**记入 design §3.3，不措辞为已消解；② 正因可窃，`tasks/backlog.md:44 revoke-refresh-family-on-replay` 从"改进项"升格为本路线的**补偿性前置**——窃得一枚已消费 refresh 后当前行为只拒那一枚、不动链上仍在用的新会话（`rotated_from_id` 从不进 WHERE），形态 B 下这条缺口的代价小得多，形态 A 下不小 |
| P-2 | 本单元是否临时豁免 `TECH_SELECTION.md` F4（禁止手写接口类型与裸 fetch） | F4 适用于"前端所有后端接口调用"，而 codegen（`tasks/backlog.md:16`）未落地；`TECH_SELECTION.md:10`「所有"禁止"条款只能经 openspec 变更解除」。本单元要么附带落 codegen（范围膨胀），要么沿用 zod 镜像契约的既有过渡偏离（先例 `frontend/src/__tests__/top-spots-contract.test.ts`）并留下豁免记录 |
| P-3 | 口令规则的界面呈现来源（G4/G5） | 登录端点不返回策略信息、契约不声明字符类别，页面无处在线获取；静态文案须与后端 `PasswordPolicy` 真值一致，否则提示与判定漂移 |
| P-4 | 64 位十六进制 `code` 的输入形态（G3） | 改短码＝改契约＝触发 `LOCKED_SHA256` 变更与 Requirement 改判，不可在本单元单方面放宽 |
| P-5 | `UserPublic.id` 与路径 `id` 的客户端承载类型（`tasks/backlog.md:48`） | 该条明文由本单元定；design D-6 给出推荐（`string`），但契约不动 |

**受影响规格与代码区域**

- 新增 `openspec/specs/auth-session-ui/`（归档时）；`openspec/specs/README.md:18` 清单需追加（该清单现存漂移：`homepage-trust` 未登记，属另一单元遗留）。
- `frontend/src/app/`（7 个新路由）、`frontend/src/app/api/auth/**`（11 个 route handler）、`frontend/src/components/auth/`、`frontend/src/lib/`（会话态与错误映射单源）、`frontend/src/content/`（口令规则静态文案单源，若 P-3 取静态路线）。
- `context/architecture.md` 归档时 post-archive sync：新增认证转发链与客户端会话态一节；该文件 `:3`「只描述**已实现**的系统形态」，故本单元在途期间它**不动**。
- 若 P-1 的裁决改变了 BFF 的职责边界，须新增一条 ADR 修订或取代 ADR-0004（`context/decisions/README.md:7-9` 的"影响所有人的约定"与 `harness/guardrails.md:29` 的规格仲裁要求）。
- **不改后端、不改 `contracts/auth.openapi.yaml`、不改迁移**——契约已冻结并过 `--strict`，本单元是纯消费方。

**风险与回滚**

- 风险①：`AuthSecurityConfig` 已把 `/api/auth/**` 放行（`:122`），转发层若在 Next 侧误配路径会让认证端点表现为 404 而非 5xx，症状与"后端没装"不可分辨。既有先例可借鉴：`tasks.md:106` 记录过一次同类误判（断"bean 不在所以 404"实测拿到 401，因 `AdminAuthFilter` order 早于 handler 映射）。判据写法：转发层用例断"同源路径存在且透传上游状态"，不反推后端装配。
- 风险②：423/429 的 `Retry-After` 驱动的是**禁用提交**，写错方向会把"暂时锁定"显示成"登出"，与 `AuthenticationServiceCurrentUserTest.java:197` 刻意的"临时闸门不是登出"口径相反。UI 映射必须把 423 与 401 分档，不得合并成"登录失败"。
- 风险③：频控 `register` 按 ip 3 次/3600s（`design.md:388`），开发期极易自锁。回滚：revert 提交即可——本单元零迁移、零配置项、零后端改动，产物是纯新增文件与 `next.config.mjs` 之外的路由。

## Out of Scope

1. 管理面 4 条端点（A1–A4，`/api/admin/users/**`）的任何界面：它走 `X-Admin-Token` 且与用户认证链互不介入（design D-6），token 从何而来是检查点 G6 未裁决项。
2. OAuth2 / OIDC / 社交登录、MFA、RBAC 角色界面（承接 `add-user-authentication` 的 Out of Scope）。
3. 邮箱投递与验证链接的真实送达：后端至今是 `LoggingEmailSender`，本单元只处理"用户把 `code` 贴进输入框"这条路径。
4. refresh 令牌族的重放检测与整族撤销（`tasks/backlog.md:44`）：那是后端行为，且该条尚未实施。
5. 为 refresh 写 429 退避分支：`design.md:390` 明写七个频控桶里没有 refresh，那个 `429` 在该端点不可达，为它写分支是恒不执行的死码。
6. 把 `frontend/src/lib/api.js`、`app/api/hello/route.js`、`app/layout.jsx` 迁入 TS（`tasks/backlog.md:15` 存量迁移，另单元）。
7. i18n：全站英文单语（`frontend/src/app/layout.jsx:5-6`），认证界面照此口径。
8. Playwright 认证流程 E2E 与 axe 断言：`tasks/backlog.md:20` 工具链仍未交付（无 CI、无 axe），本单元只在 vitest 层立判据。
