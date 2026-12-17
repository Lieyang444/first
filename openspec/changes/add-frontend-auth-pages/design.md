# design — add-frontend-auth-pages

## 0. 既有约束对齐

| 约束 | 出处 | 本单元落法 |
| --- | --- | --- |
| 前端「仅经 `/api` 调用后端，不含业务规则」 | `AGENTS.md:21` | 字段合法性判定全部以服务端响应为准；本地校验不阻断请求（spec R2） |
| 浏览器到后端只有同源转发一条路径，后端零 CORS | `openspec/changes/add-error-request-id/specs/same-origin-api-routing/spec.md:11`、`backend/src/test/java/com/example/app/SameOriginRoutingGuardTest.java:24` | 11 个 `app/api/auth/**/route.ts` 转发层先行；页面侧绝对上游地址静态判红（spec R1） |
| 认证页面必须先交付转发层再写取数 | `.../same-origin-api-routing/spec.md:33-36` | tasks §1 整体早于 §2；一条"每条端点都有转发层文件"的静态用例守顺序 |
| 转发层不改写上游响应体 | `.../same-origin-api-routing/spec.md:26` | 转发层逐字节透传；`request_id` 落地后三键错误体无需转发层改动即到达页面 |
| BFF 判据的既有形态 | `openspec/specs/homepage-top-spots/spec.md:25`、`frontend/src/app/api/home/top-spots/route.ts` | 照抄 `BACKEND_URL` 缺省、`cache:'no-store'`、`AbortController`+`setTimeout(3000)`、禁 `AbortSignal.timeout`、502 `{error:'backend unavailable'}` |
| 令牌走 `Authorization: Bearer`，后端 SHALL NOT 出现 `Set-Cookie` | `openspec/changes/add-user-authentication/design.md:406`（D-3） | 转发层不产 `Set-Cookie`、不改写该头；BFF 自身是否下发凭据 Cookie 是待裁决 P-1 |
| 401 一律不发 `WWW-Authenticate`，重试只看状态码/`error`/`Retry-After` | `tasks/backlog.md:52` | spec R8 明令不读该头，并 mock 带/不带该头两态行为逐字一致 |
| 客户端 SHALL NOT 据长度关键字做本地校验 | `tasks/backlog.md:50` | spec R2 明令口令不做本地长度校验，且断"短口令仍发出请求" |
| `UserPublic.id` 客户端承载类型本单元须定 | `tasks/backlog.md:48` | D-6 裁决为 `string` |
| 前端只允许调用 CI 生成的类型化客户端，禁手写接口类型与裸 fetch | `TECH_SELECTION.md` F4（`TECH_SELECTION.md:10` 禁止条款须经变更解除） | **本单元先天违反**：codegen（`tasks/backlog.md:16`）未落地。取 D-5 的过渡偏离 + P-2 豁免，不假装合规 |
| 新代码一律 `.ts/.tsx`，strict 底座已就绪 | `tasks/backlog.md:15`、ADR-0006、`frontend/tsconfig.json:9-13` | 全部新文件 TS；存量 `.js/.jsx` 不迁（Out of Scope 6） |
| 引入依赖是架构决策，须走变更 | `harness/guardrails.md:13` | 零新增运行时依赖（D-10） |
| 公共 UI 件须经 shadcn CLI 生成、禁手工复制外部源码 | `TECH_SELECTION.md` F5、ADR-0006 | `form`/`input`/`label`/`alert` 须经 `npx shadcn add`（现状仅 `button`/`card`/`reveal` 三件在册） |
| 管理面与用户认证链互不介入 | `add-user-authentication/design.md:417`（D-6）、检查点 G6 | 管理面 A1–A4 整体 Out of Scope 1 |

## 1. SSD 范式在本单元的落地方式

分层不是口头承诺，而是"每层各守一条可执行判据、且各层判据的**失效方向不同**"。本单元的四层分工照 `add-user-authentication` §5.6 三层守卫的同款思路做前端版：

| 层 | 管什么 | 不管什么 | 失效方向（它专防哪一种劣化） |
| --- | --- | --- | --- |
| `contracts/auth.openapi.yaml` | wire 形状的唯一出处（字段名、类型、状态码、`error` 枚举） | 谁调用、什么时机调用 | 防"前端凭记忆写字段名" |
| `openspec/specs/auth-session-ui/` | 外部可观察行为：给定响应，界面必须呈现什么 | 用哪个库、放哪个目录 | 防"功能对但症状不可观察"与"实现细节把规格绑死" |
| `design.md`（本文件） | 路线、决策与备选、接口调用表、错误映射 | 承诺性行为（那是 spec 的语言） | 防"决策散落在提交信息里无人能审" |
| 前端代码 + vitest | 把上三层落成断言 | — | 防"规格写了、代码漂了" |

三条具体纪律：

1. **契约 → 前端类型不手写第二份出处**。codegen 未落地期，沿用仓库既有的过渡偏离先例 `frontend/src/__tests__/top-spots-contract.test.ts`：一份 zod 消费侧 DTO ＋ 一条**从 `contracts/auth.openapi.yaml` 正则解析字段并与 zod 镜像比对**的用例，使"契约改了、前端没跟"当场失败。该文件已把这条纪律写成可执行断言，本单元照此给 auth 契约建同型守卫。codegen 落地时（`tasks/backlog.md:16`）这两份镜像一并删除，不留双轨。
2. **Scenario 即验收单**。本 delta 的 35 条 Scenario 逐条对应 vitest 用例（渲染层沿用仓库既有两种手法：RSC 直出 `renderToStaticMarkup` 静态断言，交互层用 `@testing-library/react`；mock 上游沿用 `vi.stubGlobal('fetch', …)` 先例）。`openspec/AGENTS.md:44` 的"翻译不出测试就改写"作为 propose 自检已逐条过一遍。
3. **未裁决不进 SHALL**。凭据落点在 spec 里只以**路线无关不变式**表达（R5），路线本体在 design D-2。这条纪律的价值此刻得到验证：P-1 已于 2026-12-15 人裁决取形态 A（§3.3 裁决段），而 spec 一个字都不用改——裁决落在 design 层，规格仍只承那组与介质无关的不变式。这直接对应 `openspec/AGENTS.md:41`「SHALL 而非 SHOULD，软性期望进 design.md」，也正是当初不在未裁决时把某条路线写进 SHALL 所要避免的：归档时不会把一条未经安全 review 的路线固化进稳态规格。

## 2. 接口约定（前端视角）

Base path 同源 `/api/auth`（转发层与后端同路径同名，不做路径改名，减少一层可漂移的映射）。请求与响应一律 `application/json; charset=utf-8`；时间字段一律 ISO8601 UTC 字符串。字段名一律 snake_case，**逐字照契约，不得在客户端做 camelCase 转换**。

### 2.1 调用表（11 条用户面端点）

| # | 同源调用 | 鉴权承载 | 请求体（必填除注明） | 成功码 | 全部可能码 → 前端动作 |
| --- | --- | --- | --- | --- | --- |
| 1 | `POST /api/auth/register` | 无 | `email`、`password` | 201 | 401/409 `EMAIL_TAKEN`/422 `INVALID_PAYLOAD`\|`WEAK_PASSWORD`/429 → 分档提示，不清输入；成功不建会话 |
| 2 | `POST /api/auth/verify-email` | 无 | `code`（64 hex） | 204 | 401 `VERIFICATION_CODE_INVALID`/422/429 → 三例同形 |
| 3 | `POST /api/auth/verify-email/resend` | 无 | `email` | 202 | 429（其余一律 202）→ 恒同反馈，存在性沉默 |
| 4 | `POST /api/auth/login` | 无 | `email`、`password` | 200 `TokenPair` | 401 `INVALID_CREDENTIALS`/403 `EMAIL_UNVERIFIED`/422/423 `ACCOUNT_LOCKED`+`Retry-After`/429 → 四态唯一映射 |
| 5 | `POST /api/auth/refresh` | 请求体 `refresh_token` | `refresh_token` | 200 `TokenPair` | 401/403/423（**429 不可达，不写退避分支**，`design.md:390`）→ 透明续期，单飞 |
| 6 | `POST /api/auth/logout` | 请求体 `refresh_token`（可缺省） | `refresh_token` | 204 恒定 | 恒 204 → 一律收敛未登录，不得渲染失败 |
| 7 | `GET /api/auth/me` | `Authorization: Bearer <access>` | 无 | 200 `UserPublic` | 401 `TOKEN_INVALID`/403/423 → 冷启动恢复与续期触发点 |
| 8 | `POST /api/auth/password/change` | `Authorization: Bearer <access>` | `current_password`、`new_password` | 200 | 401/403/422 `WEAK_PASSWORD`/423 → 成功即以新令牌替换 |
| 9 | `POST /api/auth/password/reset-request` | 无 | `email` | 202 | 422/429 → 存在性沉默 |
| 10 | `POST /api/auth/password/reset-confirm` | 无 | `code`（64 hex）、`new_password` | 204 | 401 `VERIFICATION_CODE_INVALID`/422/423/429 → 成功引导新口令登录 |
| 11 | `POST /api/auth/delete` | `Authorization: Bearer <access>` | 无体 | 204 | 401/423 → 成功清会话、不再恢复 |

三条跨端点约定（写在这里防逐端点各写各的）：

- **未携带令牌 ≠ 载荷非法**。`refresh`（缺 `refresh_token`）、`me`、`delete` 三处"没带令牌"一律得 401 `TOKEN_INVALID`，不是 422（`add-user-authentication/design.md:160`）。前端不得为"我这边字段为空"造一条本地 422 语义。
- **`deleted` 在 `refresh`/`me`/`delete` 上是 `INVALID_CREDENTIALS` 而非 `TOKEN_INVALID`**（`design.md:161`），三者同为 401，界面同一条提示，不做区分。
- **`Error` 键集合当前为 2、在途为 3**。前端一律按 `error` 码分派、`detail` 仅作可选补充，判据 MUST NOT 断键数量（proposal Impact 依赖条）。

### 2.2 鉴权机制

- 用户面凭据是两枚不透明随机串（access 32 字节 hex、refresh 48 字节 hex），`token_type` 恒 `Bearer`，`expires_in` 缺省 900s、refresh 30d（`design.md:131-136`、`:406`）。
- 访问令牌只经 `Authorization: Bearer` 头出站；刷新令牌只经请求体。**两者都 MUST NOT 进 URL**。
- `Authorization` 头由转发层加还是由页面加，取决于 P-1（见 D-2）；两种形态下转发层都 MUST 原样透传上游响应，区别只在入站凭据的落点与转换位置。

### 2.3 错误处理

`{error, detail}`，`error` 取自 10 枚封闭枚举。界面文案单源表在 `frontend/src/lib/auth-errors.ts`（唯一出处，R8 的字面量单源判据守着它）：

| `error` | 码 | 界面档 |
| --- | --- | --- |
| `INVALID_PAYLOAD` | 422 | 字段级：表单顶部通用"提交内容不完整或格式不符" |
| `WEAK_PASSWORD` | 422 | 字段级：口令位，指向口令规则区块 |
| `EMAIL_TAKEN` | 409 | 字段级：邮箱位 |
| `INVALID_CREDENTIALS` | 401 | 表单级：与未知邮箱逐字同一条 |
| `VERIFICATION_CODE_INVALID` | 401 | 字段级：`code` 位，三例同形 |
| `TOKEN_INVALID` | 401 | 会话级：静默收敛未登录，不弹提示 |
| `EMAIL_UNVERIFIED` | 403 | 引导级：去验证，附重发 |
| `ACCOUNT_LOCKED` | 423 | 锁定级：`Retry-After` 倒计时 + 禁用提交 |
| `RATE_LIMITED` | 429 | 等待级：`Retry-After` 倒计时 + 禁用提交 |
| `USER_NOT_FOUND` | 404 | 本单元不可达（仅管理面），映射表仍登记以维持"封闭集合全覆盖" |
| 映射外 | — | 兜底级：通用失败文案，不回显原始码 |

## 3. 分层职责与凭据流

### 3.1 转发层形态：一份工厂 + 每端点薄壳

11 个端点的转发逻辑除"方法与上游路径"外完全相同。三种可选形态，取第二种：

- 否决 **11 份复制粘贴**：`x-cache` 透传与超时手法在两处既有转发层里已经分叉过一次（`hello/route.js` 至今无超时处理），11 份只会放大漂移面。
- **取：一份共享工厂（如 `frontend/src/lib/auth-proxy.ts`）+ 每端点一个 `route.ts` 薄壳**，薄壳只声明方法与上游路径并导出 `GET`/`POST`。上游路径集合是**编译期白名单**（工厂签名不接受任意字符串），保持 11 条路径可静态枚举、可被 R1 的缺席判据覆盖。
- 否决 **单个 catch-all `app/api/auth/[...path]/route.ts`**：它把"转发了哪些上游路径"从白名单变成开放拼接，等于在凭据面自造 SSRF 面；且与 `next.config.mjs:2-4`「Route Handler 与同路径 rewrite 会重叠，Handler 优先命中」的既有路径一一对应口径不再同构。

超时统一 3s、`AbortController`+`setTimeout`（禁 `AbortSignal.timeout`，vitest fakeTimers 不 fake AbortSignal，`top-spots/route.ts:3-4` 已记明理由）。凭据面超时归 502 的语义与榜单不同（榜单是"数据没拿到"，凭据面是"这次登录没结果"），故 502 在 UI 必须分档（R9），但转发层本体不改写响应。

### 3.2 客户端分层

```text
页面组件（RSC 骨架 + 少量 'use client' 表单）
   ↓ 只认「意图」：signIn / signUp / verifyEmail / signOut / changePassword …
lib/auth-session.ts   认证态机：guest | restoring | active | unverified | locked
   ↓                                    （状态迁移由 spec R4/R6/R7 逐条钉死）
lib/auth-api.ts       11 条端点的类型化调用；zod 解析响应；错误归一为 AuthFailure
   ↓                  访问令牌过期 → 单飞轮转 → 重试一次（R6）
/app/api/auth/**      同源转发层（薄壳 + 共享工厂）
   ↓
backend :8080
```

依赖方向单向：组件不直接 `fetch`，状态机不认识 HTTP，`auth-api.ts` 不认识 React。这条纪律使 R2/R8/R9 的判据能在不渲染任何组件的前提下测（成本低、失效定位准）。

**否决把认证态塞进 Context 之外的第二处**（如同时存 Context 与 `localStorage` 派生态）：那会造出两个"是否已登录"的口径，与 `add-user-authentication/design.md:406` 否决"缓存只存主体 id 却仍须回库判活"是同一种病。

### 3.3 凭据流的两种形态（D-2，待裁决 P-1）

| | 形态 A：浏览器持凭据 | 形态 B：BFF 持凭据（`httpOnly` cookie） |
| --- | --- | --- |
| access | 内存变量（不落盘，刷新即失） | 只在 BFF 内存/请求内 |
| refresh（30d） | `localStorage` 或 `IndexedDB`（JS 可读） | BFF 自下发 `httpOnly` cookie，JS 读不到 |
| 出站鉴权 | 页面加 `Authorization`，转发层纯透传 | 转发层从 cookie 取值换成 `Authorization` |
| 与 ADR-0004 / `next.config.mjs:2-4`「BFF 只做转发、不加业务逻辑」 | **相容** | **冲突**：读写凭据、下发 cookie、防 CSRF 都是新增职责，须新 ADR 修订 |
| XSS 下 30d 凭据可窃性 | **可窃**（这是 G2 的实质担忧） | 读不到，但需另设 CSRF 防护（同源 cookie 的 `SameSite` 与显式 token） |
| 冷启动恢复 | 从持久介质读 → refresh（R7） | 浏览器自动带 cookie → refresh（R7 不变） |
| 后端改动 | 零 | 零（后端仍不下发 `Set-Cookie`，`design.md:406` 不破） |
| 交付成本 | 低 | 中（新增 cookie 序列化、`SameSite`/`Secure` 口径、CSRF 双提交或 `Origin` 校验） |

两种形态都满足 spec R5 的不变式，因此规格不锁路线。本文件起草时的倾向是 B（XSS 是登录页最现实的攻击面），但承认 BFF 职责扩展并记 ADR、并新起 cookie 序列化与 CSRF 两套当前完全没有测试的面，属安全与架构纪律的取舍，故按纪律交人裁决。

**人裁决（2026-12-15）：取形态 A。** 理由与后果须一起读，不得只读结论：

- 取 A 的实际理由是**变更半径与可验证性**，不是"改动小"。A 的代价是一条可被完整陈述、可被文档钉死的残余风险；B 的代价是同时修订一条 ADR-0004 级约定并引入 CSRF 这套新面，而在当前前端基线（无 lint/typecheck 脚本、F4 豁免即 P-2 尚未决、codegen 未落地）上，这两套面都得从零自建验证并长期守住。在验证能力不足的地方扩大攻击面，风险方向是反的。
- **残余风险登记**：XSS 一旦发生，30 天的 refresh 可被页面脚本读走。本设计**不**声称此项已被缓解；`SameSite`/`httpOnly` 一类防护在本路线下不存在。
- **绑定前置**：正因可窃，`tasks/backlog.md:44 revoke-refresh-family-on-replay` 在本路线下从"改进项"升为补偿性前置——当前"一枚已消费 refresh 被重放只拒那一枚、链上仍在用的新会话不受影响"的行为，在 B 下的代价远小于 A。这条绑定是 A 成立的前提，不是附注。
- 由此释放 tasks §3.4 的 P-1 门禁；单元整体仍受 P-2（F4 豁免）门禁约束，tasks 骨架在 P-2 裁决前不展开为可执行粒度。

## 4. 状态管理形态

不引入外部状态库（D-10）。单一认证态机 `lib/auth-session.ts`，六个态、迁移全部由 Scenario 钉：

- `guest`：无凭据；登录/注册表单可用。
- `restoring`：冷启动持凭据、恢复中；**界面不得呈现未登录**（R7）。
- `active`：有有效 access 或可续期 refresh，持 `UserPublic`。
- `unverified`：403 `EMAIL_UNVERIFIED` 迁入；引导验证 + 重发，**不清凭据**（R4/R6）。
- `locked`：423 迁入，持 `Retry-After` 归零时刻；**不清凭据**（R4，与 `AuthenticationServiceCurrentUserTest.java:197`「临时闸门不是登出」同口径）。
- `unavailable`：502 迁入；**不改登录态、不清输入**（R9）。

三件易错点各有一条判据：并发 401 单飞（R6，第二次轮转会因旧 refresh 已消费而当场失败，是自检的天然牙齿）；`locked`/`unavailable` 两态禁止顺手清凭据；`restoring` 与 `guest` 必须在渲染上可分辨（不是"都没数据"的同一个分支）。

## 5. 关键决策与备选

| # | 决策 | 备选与之否决理由 |
| --- | --- | --- |
| D-1 | 新建 capability `auth-session-ui` | 挂进在途的 `authentication`：那是后端 capability，违 `openspec/specs/README.md:16`「capability 划分对齐代码模块边界」与 `project.md:21`「一能力一 capability」，且 `harness/guardrails.md:11` 禁止直接编辑他人 change 的 spec；拆成 `auth-login-page`/`auth-register-page` 多能力：违 `openspec/homepage/README.md:3` 的"一可交付意图一能力"，九条流程共享同一套凭据流与错误映射，拆开必生重复条文 |
| D-2 | 凭据流取 **A（人裁决 2026-12-15，§3.3 全表 + 裁决段）** | 自行取 A 把 XSS 可窃性写成既成事实（检查点 G2 明写须人重述）——故裁决段把该项登记为残余风险并绑定 `revoke-refresh-family-on-replay` 为补偿性前置；自行取 B 单方面突破 ADR-0004 的 BFF 职责边界 |
| D-3 | 转发层＝共享工厂 + 每端点薄壳，上游路径编译期白名单 | 11 份复制粘贴（既有两处转发层已分叉）；catch-all `[...path]`（开放路径拼接＝凭据面 SSRF 面，见 §3.1） |
| D-4 | 令牌续期取单飞 + 待重试队列 | 每条 401 各自轮转：refresh 是一次性轮转（旧 refresh 立即消费），并发必然后续轮转 401，把一次过期放大成一次集体登出；预取定时刷新：需引入时钟偏移假设，而 401 驱动已足够且是后端权威口径 |
| D-5 | API 层沿用 zod 镜像契约的过渡偏离，并登记 F4 豁免（P-2） | 本单元顺带落 codegen（openapi-typescript + CI）：把 `tasks/backlog.md:16` 整条塞进页面单元，属 `harness/guardrails.md:23` 的 tasks 膨胀情形；手写类型不比对契约：正是 F4 要防的漂移，且比既有 `top-spots-contract.test.ts` 的做法更弱，不可取 |
| D-6 | `UserPublic.id` 与路径 `id` 客户端承载为 `string`，zod 用 `z.union([z.number(),z.string()])` 入口归一为 `string` | 直接用 `number`：契约是 `int64`，超过 `2^53-1` 静默失真（`tasks/backlog.md:48`），且归一成本近零；改契约为 `string`：动已冻结契约并触发 `LOCKED_SHA256`，为一个理论风险付跨仓代价 |
| D-7 | 口令规则文案单源进 `frontend/src/content/auth-password-policy.ts`，内容只写"至少 12 字符"这一条可确证的（P-3） | 在线拉取策略：登录端点不返回策略信息（检查点 G5），要拉就得新增只读端点＝改契约改后端，超出本单元；把 `PasswordPolicy` 黑名单与类别规则抄进前端：契约未声明类别要求（G4），抄了就是造第二个出处，且必然与后端真值漂移 |
| D-8 | `code` 输入框只做去空白与大小写归一，SHALL NOT 做格式拒收 | 本地拒收非 64-hex：把"格式不对"与"码不对"分成两种症状，破坏 R3 的三例同形；改短码：契约已冻结（G3） |
| D-9 | 错误映射表单文件单源（`lib/auth-errors.ts`）+ 字面量单源静态判据 | 各组件内联文案：`add-user-authentication` 的 `refusedByStatus` 单源理由是同一句话的前端版——"映射写第二处，两处迟早漂移"（`design.md:156`） |
| D-10 | 零新增运行时依赖 | React Query/SWR：`ADR-0004:28` 确实预告了"表单与轮询复杂化时引入"，但引入须走变更且本单元的续期语义（单飞 + 状态机六态）不是缓存语义，引入反而模糊 R6 判据归属；react-hook-form：九条流程字段数 ≤2，用它属过度；新增 shadcn 件须经 CLI（F5），不算新增依赖但须记命令 |
| D-11 | 认证态持久化只有一份，读取只在冷启动发生一次，运行期凭据只活在内存 | 每次调用前从持久介质重读：多一处凭据暴露点，违 R5"不存在第二份可独立生效的拷贝" |

## 6. 迁移与回滚

- **零迁移、零配置项新增**、零后端改动、零契约改动。新增文件全在 `frontend/` 子模块内：`src/app/**`（7 页 + 11 route handler）、`src/components/auth/**`、`src/lib/{auth-session,auth-api,auth-errors,auth-proxy}.ts`、`src/content/auth-password-policy.ts`、`src/__tests__/auth-*.test.*`。
- 若 P-1 取 B，另需 `frontend/src/lib/auth-cookie.ts`（cookie 序列化与 `SameSite`/`Secure` 口径）与一条 CSRF 判据，并新增 ADR 修订 ADR-0004 的 BFF 职责边界。
- **回滚**：revert 提交即可。认证端点本身已在线上（后端已交付），回滚本单元只回到"能力存在但无入口"的现状，不产生数据或契约遗留。`next.config.mjs` 不改（不新增 rewrites，`next.config.mjs:2-4` 的既有理由不破）。
- **归档时须同步**：`openspec/specs/README.md` 追加 `auth-session-ui`；`context/architecture.md` 增补认证转发链与客户端会话态（该文件 `:52` 禁"计划/应该"字样，故只在归档时写已实现形态）；`tasks/backlog.md:48`（id 承载）与 `:54`（认证转发层）两条随归档收口；若取 P-1=B，`:52` 那条 401 口径的 backlog 记录也须一并复核是否被 CSRF 决策触及。
