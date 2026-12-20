---
description: HTTP API 约定——无信封的响应形状、错误体结构与错误码目录、HTTP 状态码使用、limit/分页参数、响应头（X-Cache / Retry-After / X-Admin-Token）、CORS 禁令、契约文件与契约测试、前端 BFF 转发口径。新增或修改任何 controller、ApiAdvice、响应/请求结构或 contracts 下的契约前读此文。
alwaysApply: false
enabled: true
---

# api-conventions — 接口契约约定

适用范围：`backend/src/main/java/com/example/app/**/*Controller.java`、`*ApiAdvice.java`、`contracts/*.openapi.yaml`、`frontend/src/app/api/**`（BFF 侧）。后端证据路径省略前缀 `backend/src/main/java/com/example/app/`。
出参类型怎么写见 `.codebuddy/rules/backend-conventions.md` §3-§5；本文只管**线上面**（wire shape）与契约。

## 0. 先校正：没有响应信封

用户常预期的 `BaseResponse<T>` / `ApiResponse<T>` / `{code, message, data}` 外壳**在本仓不存在**（全仓 grep 0 命中），而且是**刻意不要**：成功响应体就是资源本身，错误语义由 HTTP 状态码 + 小对象表达。加信封是一次契约变更，要走 openspec 变更 + ADR，不能在实现里就地包一层。

## 1. 现有端点面（29 个 / 7 个 controller，作为新接口的落位参照）

| 前缀 | 端点 | 状态码 | 鉴权 |
| --- | --- | --- | --- |
| `/api/hello` | GET | 200 | 无 |
| `/api/home/top-spots`、`/hot-posts` | GET | 200 / 422 | 无 |
| `/api/assistant/ping` | GET | 200 | 无 |
| `/api/auth/register` | POST | **201** | 无 |
| `/api/auth/verify-email`、`/logout`、`/password/reset-confirm`、`/delete` | POST | **204 无体** | Bearer（除 verify-email） |
| `/api/auth/verify-email/resend`、`/password/reset-request` | POST | **202** | 无 |
| `/api/auth/login`、`/refresh`、`/me`、`/password/change` | POST/POST/GET/POST | 200 有体 | Bearer（除 login/refresh） |
| `/api/admin/users/{id}` GET、`/{id}/lock`、`/{id}/unlock` POST、`/{id}` DELETE | — | GET 200，其余 204 | `X-Admin-Token` |
| `/api/admin/recommend-slots` POST/GET、`/{id}` PUT/PATCH/DELETE | — | 按域内实现 | `X-Admin-Token` |
| `/api/tasks` POST、GET、`/{taskId}` GET/PATCH/DELETE | — | 201 / 200 / 200 / 200 / **204** | 无 |

三条从表里读出来的规律：路径前缀按域给（`/api/<capability>`）、管理端统一 `/api/admin/*`、无体响应一律 204 而不是"返回 null 的 200"。

## 2. 响应形状

- 成功体 = 资源本身（或视图），键名由该域契约决定；`snake_case` 与 `camelCase` 在仓内**按域并存**，改哪域就照该域契约的键名，不要全局统一。
- **列表形态目前两域不一致**：`task` 是 `{items:[…]}`（`TaskViews.TaskListView`），`ranking` 是**裸数组** + `X-Cache` 头（契约定的是数组）。这是事实，不是范式。新接口请择一并写进该域契约；想统一两者属契约变更，要 openspec 变更 + 两侧同步。
- 空列表返回空数组/空 `items`，**不是 404**。
- **分页按域分叉，不是一句「没有分页」能概括的**（此句 2026-12-20 按契约真值校正，原句「没有分页：无 `page`/`offset`/`cursor`/总数字段，唯一量控是 `limit`」在三条契约面前已失真）：`task` 无分页、`ranking` 裸数组只带 `limit`；`posts`（`contracts/posts.openapi.yaml:26-47`）与 `attractions`（`contracts/attractions.openapi.yaml:133-201`）是 `offset`+`pageSize`+`total` **与** `cursor`/`nextCursor` 并存的混合分页；`notification`（`contracts/notification.openapi.yaml:70`、`:231`）是纯 keyset——入参只有 `size`+`cursor`，响应恒 `required: [items, nextCursor]`，明令 MUST NOT 加 `total`（真实总数要么全表扫、要么随清理任务删除而漂），「还有没有下一页」只由 `nextCursor` 是否为 `null` 表达。量控件前三名并存（`limit` / `size` / `pageSize`），改哪域照哪域键名。通知域「禁 `offset`」是**该域自己的在册裁决**，MUST NOT 读成全站禁令——posts/attractions 的 `offset` 是合法在册能力。给尚无分页的端点加分页，先开变更。
- 可空字段照常输出并带 `null`，不省略键（客户端有权无条件读该键）。

## 3. 错误体

状态码由**域内枚举**决定（auth 是 `AuthIssue`，10 个常量各带 status + detail），错误体形状按域有三种既有形态：

| 场景 | 形状 | 状态码 |
| --- | --- | --- |
| 字段级校验失败（task） | `{"errors":{"<字段>":"中文文案"}}` | 400 |
| 请求体不可解析（task） | 同上，字段名归到 `body` | 400 |
| 资源不存在（task） | `{"error":"…","taskId":"…"}`（回显值截断到 64 码点） | 404 |
| 域内用例失败（ranking / auth） | `{"error":"<稳定错误码>","detail":"<中文文案>"}` | 由枚举给：401/403/404/409/422/423/429 |

硬约束：

- 错误体键序必须确定（用 record，禁 `Map.of`）；`auth` 用 `LinkedHashMap` 是唯一在册豁免，欠账挂在 `add-error-request-id`。
- **不用框架默认错误体**（`timestamp/status/path` 那套）——每个域必须有自己的 advice 覆盖。
- **不用 403 表达"不存在"**（等于宣布资源存在）；未知邮箱与已删除邮箱必须同形，验证码"错误/过期/已消费"必须同形（含 `detail` 文案一致）。
- 校验失败走 **422**（ranking/auth 的 `INVALID_PAYLOAD`/`INVALID_LIMIT`）或 **400**（task）——两档并存是历史事实，新接口按其所在域的既有档位写，不要在同一域内混用。
- 不回显原始请求报文；`detail` 是给人读的中文，机器判据只依赖 `error` 码。

## 4. 参数与响应头

- `limit` 类参数**以原始 `String` 接收再手工解析**，越界/非数字统一走域内错误（`INVALID_LIMIT` → 422），不走 Spring 类型转换的 400。上下限用 `static final int LIMIT_MIN/MAX/DEFAULT` 常量登记（`HomeController.java:23-25`：1/20/10）。这样"越界"和"框架拒绝"才是可区分的两件事。
- 自定义响应头目前只有一个：`X-Cache: HIT|MISS`（缓存可观测性）。没有 `ETag`、没有 `Idempotency-Key`、没有 `Cache-Control` 定制（全仓 0 命中）——需要就先开变更，别在实现里加。
- `423 LOCKED` 与 `429` **必须带 `Retry-After`**：由 `AuthFailedException(AuthIssue, retryAfterSeconds)` 承载，且枚举有 `carriesRetryAfter()` 的一致性断言（该带却没带会构造失败）。锁定剩余时间只有这一个出口，禁止另开 `locked_until` 字段。
- 管理端门禁是 `X-Admin-Token` 过滤器，**fail-closed 双语义**：期望 token 未配置（空/空白）→ 一切请求 401（宁拒勿放）；已配置 → 常时序比较防时序旁路。它是 Servlet Filter 且**顺序承重**——改过滤器链顺序前先确认它仍在授权之前。
- **禁止配置 CORS**：后端至今零 CORS 配置，跨域靠"前端薄 BFF 同源转发"解决。`SameOriginRoutingGuardTest` 双向钉死：静态判据（源码与配置里不得出现 CORS 定义，哪怕因路径不匹配没生效也照样红）+ 运行时判据（真实跨域 GET 拿不到 CORS 授权头）。想开 CORS 是一次安全决策，要 ADR。

## 5. 契约与契约测试

- 契约文件在仓库根 `contracts/`：`home-ranking.openapi.yaml`、`auth.openapi.yaml`、`auth.api-spec.md`。**先改契约，再改实现**（`AGENTS.md` 协作方式：规格 → backend → frontend 联调）。
- 后端有契约一致性测试：`OpenApiContractTest`、`AuthOpenApiContractTest`；键集合与键序另有 `*KeySetTest`，线上字节一致性有 `*GoldenTest`。新增/改端点必须让这些测试同步变绿，而不是绕过。
- 前端用"手写 zod + 字段常量表 + 读契约的差集测试"镜像契约（见 `.codebuddy/rules/frontend-conventions.md` §9）。改了后端字段而不动契约文件，会让前端差集测试红——那是预期的，不是前端的问题。

## 6. 前端 BFF（`frontend/src/app/api/**`）

- 只做转发：同源 `/api/*` → `BACKEND_URL`，上游状态码与响应体**原样透传**（422 的错误结构必须能被前端区分），上游不可达/超时统一 **502**。
- 超时口径两种既有写法：透传型（`/api/hello`，无超时）与 3 秒型（`/api/home/top-spots`，`AbortController` + `setTimeout`）。选哪种要跟着上游端点的约定走，消费侧不自造第三种。
- BFF 不落业务规则、不做数据聚合、不改写错误结构。

## 7. 已知偏离（别照抄）

- 列表形态两域不一致（`{items}` vs 裸数组）；校验档位两域不一致（400 vs 422）；键名风格两域不一致（snake_case vs camelCase）。这三条都是"域内自洽、跨域不齐"，收敛它们各需一次契约变更。
- `X-Cache` 只挂在 ranking 的两个读端点上，不是全局约定。
- 凭据校验的位置有两处：`AuthSecurityConfig` 的链是 **fail-closed**（`anyRequest().authenticated()` + 一张点名公开面的 allowlist，"忘了写一条规则"必须表现为红而不是开放），但 `/api/auth/**` 整段放行、`/me`、`/password/change`、`/delete` 三条的 Bearer 校验落在**服务层**。类注明确写着这是"遗留给人工 review 的决策点，不要反推为已定案"——不要把它当作"auth 端点无需鉴权"的先例，也不要顺手自写认证过滤器（`TECH_SELECTION.md` B4 禁止）。
- 新增公开端点**必须回到 `PRE_EXISTING_PUBLIC_PATHS` / 链配置里加一行**并在安全配置上留下痕迹，这是既有纪律，不是多余步骤。

## 8. 引用而非重写

- 出参形状守卫的规格：`openspec/specs/typed-response-surface/spec.md`。
- 榜单端点的行为承诺与 `limit`/缓存语义：`openspec/specs/homepage-data-aggregation/spec.md`、`openspec/specs/homepage-top-spots/spec.md`。
- 任务端点与错误体规格：`openspec/specs/task/spec.md`。
- 健康探针：`openspec/specs/health-check/spec.md`。
- auth 端点的状态码×错误码矩阵：`openspec/changes/add-user-authentication/` 的 design §2.4（实现所在，在途）。
- 同源/薄 BFF 的选型：`context/decisions/0004-migrate-frontend-to-nextjs-with-thin-bff.md`。
- 错误元素分层（用户可见 vs 开发者可见）：`context/decisions/0008-separate-user-facing-and-developer-error-elements.md`。
- 前端消费侧的归一与文案单源：`.codebuddy/rules/frontend-conventions.md` §6-§7。
