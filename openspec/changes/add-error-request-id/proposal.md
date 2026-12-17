# Proposal

## Why

auth 域的非 2xx 响应体目前恰为 `{error, detail}`（`contracts/auth.openapi.yaml:472-494`），一次失败请求在**服务端日志**与**用户/前端所描述的那一次**之间没有任何可对齐的标识：排障只能靠"大概几点几分 + 哪个邮箱"去猜。而该域的日志纪律恰恰削弱了这条猜测路径——`specs/authentication/spec.md:110` 要求对 `password`、`refresh_token` 等六个字段做值掩码且 SHALL NOT 记录请求体原文，于是同一时刻两条同邮箱的失败在日志里根本无法分辨。缺的是一个关联标识，不是更多日志内容。

第二个动因是防御性的：认证 API 尚无同源转发层（实测 `frontend/src/app/api/` 下只有 `hello` 与 `home/top-spots` 两个 route handler），而"浏览器不得直连后端"这条在本仓只散落在 `demo-api:16`、`homepage-top-spots:25`、`toolchain:20` 三处片段里，没有一条收口约束；后端也**确实零 CORS 配置**。认证页面单元开工时，"先直连 `:8080` 调通再改"这一步就会直接把跨域引入本仓，而 CORS 一旦补上就成了永久攻击面（凭据域上的 CORS 配置错误是 OWASP ASVS V14 类目的常见问题）。

## What Changes

- auth 域全部非 2xx 响应体新增第三键 `request_id`；其值与响应头 `X-Request-Id` 逐字符相等，并与该请求的结构化日志字段同值，形成"用户报 id ↔ 服务端捞日志"的双向定位。
- 入站请求若带合法 `X-Request-Id` 则采纳并沿用到响应与日志；不合法（超长、含白名单外字符）则丢弃并自造，**原样回显客户端提交的值在任何情况下都不发生**（该值是错误体里新增的唯一反射位，净化判据见 design D-2）。
- `request_id` 无入站头时为后端自造的随机值：SHALL NOT 可预测、SHALL NOT 携带顺序或计数语义（否则错误响应本身成为"注册量/请求量"的观测口）。
- `request_id` 进 MDC 结构化日志的独立字段，SHALL NOT 混入 `detail` 文案（`detail` 仍是纯人读中文说明，其既有"不回显凭据值"约束不变）。
- 新增同域路由约束（新 capability 收口既有三处片段）：浏览器发起的后端调用 SHALL 经 Next.js Route Handler 薄转发层同源承接，后端 SHALL NOT 为任何端点面新增 CORS 配置，新增端点面 SHALL 与其转发层同属一个在途变更。
- **BREAKING**：auth 域错误体键集合由 `{error, detail}` 变为 `{error, detail, request_id}`。这与**在途**变更 `add-user-authentication` 的两条已冻结 Scenario 直接冲突——`specs/authentication/spec.md:242`（"每个响应体键集合恰为 `{error, detail}`"）与 `:125`/`:135`（"不可区分"两例响应体逐字节一致、耗时差 < 20ms）。这两条的口径必须改写为"除 `request_id` 外逐字节一致"，而 `authentication` 尚未归档（`openspec/specs/` 下无该目录），MODIFIED delta 现在没有可改的基线，故本变更把"归档后出 MODIFIED delta"列为**前置阻塞任务**（tasks T1），未解除前不得实施 wire 层改动。
- 范围明确收窄为 auth 域。`TaskApiAdvice` 现有两种异形（`{errors:{field:msg}}` `:25`、`{error, taskId}` `:39`）本变更**不动**——全仓统一是另一件事，混进来会让一个可观测性改动变成跨域重构。

## Capabilities

### New Capabilities

- `error-correlation`：任何一次失败请求都留下一个双向可定位、不可预测、且与错误语义不互相污染的关联标识。这是一个跨域可复用的系统行为，未来把 `request_id` 推广到 ranking/task 时由本 capability 继续承接要求，不必再立同名能力。
- `same-origin-api-routing`：浏览器与后端之间只存在同源转发这一条路径。该行为今天散在 `demo-api`、`homepage-top-spots`、`toolchain` 三个 capability 的片段里，本能力是把"任何端点面都适用"这一层显式收口，而非重复它们的具体端点判据（那两个已存在端点的判据仍以原 capability 为准）。

### Modified Capabilities

无。`authentication` 在 `openspec/specs/` 下尚不存在（其 change 在途 34/40），MODIFIED 无基线；受它影响的两个口径以 tasks T1 显式阻塞，待 `add-user-authentication` 归档后补 delta。

## Impact

- 契约：`contracts/auth.openapi.yaml` 的 `Error` schema（加 `request_id` 键，`additionalProperties: false` 保持）→ 触发 `AuthOpenApiContractTest.LOCKED_SHA256` 同步。
- 后端（均在 auth 包内）：`AuthApiAdvice` 三个出口加键；新增一个请求关联 filter（`OncePerRequestFilter` + MDC，只挂 `/api/auth/*`）；`application.yml` 日志 pattern 增加该字段。
- 测试：auth 域 wire 层测试需补三组判据（同值性、入站采纳与净化、不可区分性新口径）；其中不可区分性两例的比较方式要按新口径重写，这是本变更**唯一需要改动既有断言**的地方，须先看到旧断言在新实现下失败再改（AGENTS.md 硬性规则 3）。
- 不受影响：`TaskApiAdvice`、`RankingApiAdvice`、其既有测试、`task`/`demo-api` 两域契约；`design §2.4` 的 `error` 码集合一个字节都不动（本变更只加键，不加码）。
- backlog：新增一条"`/api/auth/**` 薄转发层随认证页面单元落地"的单元，本变更只落约束、不落转发代码（无消费方时写转发层即无判据）。
- 依赖顺序：`add-user-authentication` 归档（其 §9.1–§9.5，等用户授权）是本变更 T1 的前置；本变更的 wire 层实现在 T1 完成前不得开工。
