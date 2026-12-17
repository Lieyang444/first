# design — add-error-request-id

本变更的实现形态与决策论证。行为承诺见 `specs/error-correlation/spec.md` 与 `specs/same-origin-api-routing/spec.md`；本文件回答"怎么实现、为什么这么选"，遵 `openspec/AGENTS.md` 规则 3（行为与实现分离）。

## 0. 既有约束对齐

| 既有约束 | 出处 | 本单元落法 |
| --- | --- | --- |
| 错误形状 `{error, detail}` 是仓内既有惯例 | `RankingApiAdvice:19`、`TaskApiAdvice:39` | 只在 `AuthApiAdvice` 一处扩为三键；`basePackages` 已限定 `com.example.app.auth`，天然不波及他域 |
| auth 域错误体"恰为两键"是**已冻结判据** | `add-user-authentication/specs/authentication/spec.md:242` | 见 D-1：本变更不编辑那个在途 spec，判据改写走 T1 |
| 不可区分性判据含"响应体逐字节一致" | 同上 `:125`、`:135` | 见 D-5：比较口径改为"剥离 `request_id` 后逐字节一致"，耗时判据不动 |
| 凭据值掩码、不记请求体原文 | 同上 `:110` | `request_id` 不属六个敏感字段，明文字段独立新增，不改掩码名单（spec 已写死该判据） |
| 契约唯一出处 + SHA-256 快照锁 | `contracts/auth.openapi.yaml` 头注、`AuthOpenApiContractTest:25-26` | `Error` schema 改动后 `sha256sum` 重算并同步锁值，走 diff 评审 |
| 无变更不写产品代码 / TDD 强制 | `AGENTS.md` 硬性规则 1、3 | 本文件与 specs 即归属；wire 层判据先失败后实现，见 tasks T3 |
| 薄 BFF 同源转发为既有交付形态 | `demo-api:16`、`homepage-top-spots:25`、`frontend/next.config.mjs:2` | 新 capability 只收口"唯一路径"这一层，不重写既有两端判据 |

## 1. 改动清单（最小面）

| 落点 | 改动 | 判据落点 |
| --- | --- | --- |
| `contracts/auth.openapi.yaml` `Error` | 加 `request_id`（`type: string`、`pattern` 与长度按 D-3、进 `required`），`additionalProperties: false` 不动 | 锁值同步 + 既有键集合断言 |
| 新增 `auth/RequestIdFilter`（`OncePerRequestFilter`） | 仅注册到 `/api/auth/*`；净化入站值或自造；写 MDC；`finally` 清 MDC | 单测：净化、采纳、清理 |
| `AuthApiAdvice`（`:38-50` 等三个出口） | 构造响应体时加 `request_id` 键并加 `X-Request-Id` 头 | wire 测试：三处同值 |
| `application.yml` 日志 pattern | 增加 `%X{request_id}` 字段位 | 日志格式测试或人工核对（记入 tasks 验收） |
| auth 域 wire 层测试 | 新增同值/采纳/净化/不可预测四条；重写不可区分性两条的比较口径 | 见 tasks T3 |

不改：`TaskApiAdvice`、`RankingApiAdvice`、其测试、`task`/`demo-api` 契约、`design §2.4` 的 `error` 码集合。

## 2. 关键决策与备选

**D-1 与在途 `add-user-authentication` 的冲突走"归档后 MODIFIED"，不在本变更里编辑那个 change 的 spec。**
用户已选定"新开变更"，故 `add-user-authentication` 的 spec 文本归它自己。现实约束是：`authentication` 尚未归档（`openspec/specs/` 无该目录），OpenSpec 的 MODIFIED 需要一个已归档基线才能校验，此刻写 MODIFIED delta 会指向不存在的能力。因此本变更把判据改写显式挂为 tasks **T1（前置阻塞）**：待其 §9.1–§9.5 归档后，对 `openspec/specs/authentication/spec.md` 出 MODIFIED delta，把 `:242` 的"恰为 `{error, detail}`"改为"恰为 `{error, detail, request_id}`"、把 `:125` 的"响应体逐字节一致"改为"剥离 `request_id` 后逐字节一致"。T1 未解除前，本变更不得动契约与 wire 层，否则两个在途变更对同一判据各说各话——这正是 §8.1 那类"枚举集无单一比对处"漂移的成因，不重演一次。

**D-2 自造值取 16 字节 → 32 位小写 hex，随机源 `SecureRandom`。**
与本仓既有 wire 值同族：验证/重置 `code` 是 `^[0-9a-f]{64}$`、refresh token 是 48 字节 hex（契约 `:540-548`、`:549-555`），沿用同一字符集与"hex 小写定长"直觉，前端与日志侧无需新的形态规则。16 字节（128-bit）对"同一时间窗口内不碰撞"绰绰有余，而 id 的价值只在短期关联，不需要更宽。备选 UUIDv4（带连字符、36 字符、字符集与仓内 hex 惯例不一致）、NanoId（引入字符集与依赖）、时间戳前缀可排序 id（**否决**：把请求量与时间暴露到未认证响应体，直接违反"不可预测且不含计数语义"那条 Requirement）。

**D-3 入站采纳必须过白名单 `^[A-Za-z0-9._-]{1,64}$`，不合规即弃用并自造。**
这是本变更唯一的反射位：`request_id` 是错误体里第一个"可能来自客户端"的值，而 auth 域的错误体正被用于不可区分性判据。不加白名单就等于给一个刻意不透露信息的响应体开了个回显口——仓内 ASVS V5 侧的既有纪律是**白名单式结构校验**（`api-spec.md` §7.3 记录：9 个请求 schema 全 `additionalProperties: false`），此处同一手法。64 上限取"够一个网关 trace id 用、又不至于让错误体因外部输入膨胀"，与本仓对 `reason` 的 `maxLength: 200` 属同类小上限自律。备选"永远忽略入站、后端全自造"（**更保守但排障价值砍半**：网关已经生成的 trace id 无法与响应关联，用户报的 id 和运维查的 id 两套，正是要消除的那种对不齐）。

**D-4 filter 只挂 `/api/auth/*`，MDC 清理放 `finally`。**
范围与"仅 auth 域"一致：全局挂会让他域的 500 响应也带上一个其契约不认识的响应头，且 task 域形状本就不统一（D-6 理由）。MDC 是 `ThreadLocal`，容器线程复用下不清理就会串到下一个请求——那时"凭 id 捞回属于这一次请求的全部日志行"这条判据被静默破坏，且串号方向不可预测。判据以单测锁：请求结束后 `MDC.get("request_id")` 为空。

**D-5 不可区分性测试的口径重写，且必须先看到旧断言失败。**
`:135` 那条"两例响应体逐字节一致 + 耗时差 < 20ms"里，前者必须改：随机 id 使两例字节必然不同。新口径为"剥离 `request_id` 键（及 `X-Request-Id` 头）后逐字节一致"——这是把判据从"字节相等"移回它本来的语义"不透露任何额外信息"，而不是把判据放松成"结构相同"。耗时判据不动：`SecureRandom` 取 16 字节是常数代价，与两例的哈希档位代价不同阶，但 20ms 余量须在实现后**实测确认**（记入 tasks 验收，不凭推理放行）。按 AGENTS.md 硬性规则 3，这两条断言的改动顺序是：先实现三键响应，观察旧断言**红**，再改为新口径并观察其绿——顺序颠倒即视为无效验证。

**D-6 不进 `detail`、不加 `error` 码、不掩码 `request_id`。**
`detail` 是人读中文说明且被"不回显凭据值"约束覆盖，把 id 混进文案会让它同时出现在两个位置并诱发前端从文案里正则抓 id 的耦合。`error` 是封闭集合且刚在 §8.1 做过与 design §2.4 的逐值对齐，本变更只加键不加码，集合零变动。掩码名单是六个凭据字段，`request_id` 不是秘密（它就在响应体里给客户端），掩码它等于取消本能力。

**D-7 同域约束落在规格里，转发层代码不在本变更落地。**
`/api/auth/**` 的转发层现在写没有判据对象：没有任何页面消费它，也没有登录页可跑端到端（实测前端无登录/注册页），写出来就是未经使用验证的死代码，且其"错误体逐字节透传"判据需要一个真实失败调用来观测。故本变更只交付 `same-origin-api-routing` 这条约束（它可静态判据：后端 CORS 定义零命中、预检拿不到许可头），转发层的实现连同"页面消费前必须先就位"的顺序判据登记为 backlog 单元，随认证页面单元落地——那条 change 天然带页面与端到端判据。

## 3. 迁移与回滚

无 DDL、无数据迁移、无配置项新增（`request_id` 不可配开关：可配开关意味着判据在某些环境不被验证）。回滚 = 还原 `Error` schema 与 `AuthApiAdvice`、摘掉 filter 注册、还原日志 pattern，并同步锁值；因 D-1 的判据改写发生在 auth 归档之后，回滚需同时撤销那条 MODIFIED delta。

风险与缓解：① 未认证响应体新增字段是否构成新攻击面——id 为 128-bit 随机、无业务语义、不含主机或时间信息，风险面等于一个随机串；② 前端若已有"错误体键数量"硬断言会被打破——实测前端无认证页面（零命中），`frontend/src/lib/api.ts` 只做 `!res.ok` 分支判断，不解析错误体键集合。
