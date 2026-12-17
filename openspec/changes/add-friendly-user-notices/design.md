# Design — add-friendly-user-notices

## 0. 既有约束对齐

| 约束出处 | 条文要点 | 本单元如何满足 |
| --- | --- | --- |
| `ADR-0004` 薄 BFF | 转发层只转发、不改写上游响应体 | 归一全落在页面/组件层；转发层零改动（tasks §4 不含任何 `route.*` 改动） |
| `harness/guardrails.md:13` | 引入依赖须走变更 | 零新增 npm 依赖，故否决 toast 类库 |
| `TECH_SELECTION.md:42` F5 | UI 件单一出处（shadcn/Radix） | `alert` 件经 `npx shadcn add` 生成，不从外部复制源码 |
| `openspec/specs/styling/spec.md:27` | 颜色与可访问性既有口径 | 颜色非唯一信号立成判据；对比度沿用既有 AA |
| `ADR-0003:26` | 需国际化文案须另开变更 | 全站英文单语，不引入 i18n |
| `add-error-request-id/specs/error-correlation/spec.md:49` | `request_id` 只以独立键/头/日志字段存在，不得内嵌 `detail` | 诊断参考号是独立、视觉弱化、可缺省元件，MUST NOT 进正文句子 |
| `add-frontend-auth-pages/specs/auth-session-ui/spec.md:143` | 认证域错误码→文案映射单源 | 来源域分区：本单元目录不含认证域码，扫描显式排除认证域映射文件 |
| `context/conventions.md:21` | 错误信息三要素含「路径/键名」 | 面向开发者与日志；用户面第二要素改为「可能原因」，分离须记 ADR（tasks 5.4） |
| `AGENTS.md:69-72` | 无变更不写码／批准前不实施／TDD／只用注册命令 | 本单元处于 propose，批准前零产品代码 |

## 0.5 判据编号对照（本文件与 tasks/proposal 中 `R<n>` 引用的唯一出处）

下列编号是 `specs/user-facing-notices/spec.md` 中 Requirement 的**出现顺序**简称，仅作引用便利，不写进规格正文。新增或调整 Requirement 时须同步此表（表中「Scenario 数」可用作自检）。

| 编号 | Requirement 标题 | S 数 |
| --- | --- | --- |
| R1 | 用户可见提示由三段式条目构成且原因段不得编造 | 3 |
| R2 | 提示文案目录是单一出处且字面量不外泄 | 2 |
| R3 | 后端异构失败响应归一为提示且未知来源走兜底 | 3 |
| R4 | 用户可见提示不暴露技术细节 | 3 |
| R5 | 语气与用词规范由禁用词表机器执行 | 3 |
| R6 | 无用户动作的后台失败保持静默 | 2 |
| R7 | 提示目录与认证域映射按来源域分区 | 2 |
| R8 | 提示贴近错误源且按影响分槽位 | 3 |
| R9 | 提示满足可访问性且颜色不得是唯一信号 | 3 |
| R10 | 失败不清空用户已输入值 | 2 |
| R11 | 未交付或不存在的路由给可读落地与去处 | 3 |
| R12 | 加载态与失败态在两种感官通道上可分辨 | 2 |
| R13 | 提示呈现形态随渲染侧（SSR 直出 / 客户端更新）而变 | 3 |
| R14 | 归一分派以转发层实际出站形态为准 | 4 |
| R15 | 归一目录对契约来源与非契约来源分标并只校契约侧 | 3 |
| R16 | 诊断参考号的取值路径以转发层实际透传范围为准 | 2 |

## 1. 分层：谁负责什么

```
上游后端（异构错误体，本单元不改）
   ↓ 逐字节透传（ADR-0004）
同源转发层 /api/*（唯一自造：不可达或超时 → 502 + {error:'backend unavailable'}）
   ↓ 浏览器 / RSC 服务端收到的实际形态  ← 归一层的输入边界画在这里
归一层 src/lib/notices.ts（状态码 + 响应体键集合 + 已知 error 码 → 档位）
   ↓ 目录条目 {headline, reason?, action}
呈现层 src/components/notice.tsx（两槽位 + 按渲染侧选播报属性）
   ↓
三处接入：/demo、首页榜单降级、not-found
```

边界的根据是一条实测事实：**归一层能看到的只有转发层出站后的东西**，不是后端原始响应。转发层构造回传时只带 `content-type`（榜单路径另带 `x-cache`），其余上游响应头被剥掉——所以后端即便发出 `X-Request-Id` 头也到不了消费侧，头与体「三处同值」的承诺在跨转发层后只剩体这一处成立。把输入边界画在出站形态上，归一层才可测且不会写出「真实链路恒拿 undefined」的实现。

## 2. 归一表：来源 → 档位

分派依据只允许三类机器可判据：HTTP 状态码、响应体键集合、已知 `error` 码。后端自然语言 `detail` 一律不参与分派（R3-S3 把它写成可转红的判据：改 `detail` 文字而档位不变）。

| 来源（实测出处） | 出站形态 | 档位 | `reason` 是否给 |
| --- | --- | --- | --- |
| 转发层不可达／上游超时（`hello/route.js:12`、`top-spots/route.ts:31`） | 502 + `{error:'backend unavailable'}` | 服务暂不可用 | 给（成因确知：连不上上游） |
| 上游自身 5xx（逐字节透传，体不受本仓控制） | 5xx + 任意体 | 通用兜底 | 不给（成因不可知） |
| `AuthApiAdvice` 认证域码 | 4xx/422 + `{error, detail}`，`error` ∈ 契约那 10 枚 | **不进本目录**——认证域文案归 `add-frontend-auth-pages` 的 `lib/auth-errors.ts` 单源（§4）；归一层遇认证域码落通用兜底，MUST NOT 用非认证目录的文案覆盖认证域语义（如把 `ACCOUNT_LOCKED` 说成"值没通过检查"），R7-S1 的键集合互斥由此在运行层同样成立 | 不给（成因归认证域映射表） |
| `RankingApiAdvice` 非认证域码 | 400/404/422 + `{error, detail}`，`error` ∈ `INVALID_LIMIT`/`INVALID_POSITION`/`INVALID_TIME_WINDOW`/`INVALID_SLOT_KEY`/`ITEM_NOT_FOUND`（`HomeController.java:54,57`、`RecommendAdminService.java:97,101,105,108,138,143`）／`SLOT_NOT_FOUND`（`onNotFound`，404） | 值被拒档（`request_rejected`）；404 一律先落资源不存在档，不看 `error` 值 | 给（成因可如实陈述：提交的值未通过服务端检查） |
| `TaskApiAdvice` 字段级 | **400** + `{errors:{字段:文案}}`（`TaskApiAdvice.java:24` `ResponseEntity.badRequest()`；本表此前误写 422，本轮实测改正——同文件 `:53` 的 `HttpMessageNotReadableException` 亦 400 + `{errors:{body}}`） | 字段级槽位 | 不给（原因由字段自带） |
| `TaskApiAdvice` 任务缺失 | 404 + `{error, taskId}` | 资源不存在 | 不给 |
| `AssistantController` | 单键 `{error}` | 功能不可用 | 给（成因确知：功能未启用） |
| advice 覆盖面之外（各域 404/405、ai 模型故障 500、ranking 管理端不可解析体） | Spring 默认体 `timestamp`/`path`/`status`，`message` 默认空 | 通用兜底，字段值一个都不渲染 | 不给 |
| 上游返回 HTML／空体（转发层 `res.text()` 原样回传） | 非 JSON | 通用兜底，解析失败不得抛未捕获异常 | 不给 |

502 的二义性靠**响应体**消解：带 `{error:'backend unavailable'}` 的是转发层自造，落到「服务暂不可用/可稍后重试」；同状态码但体不同的一定是上游透传，落兜底。这两个档必须不同——前者是「我们连不上依赖，等一会儿可能自愈」，后者成因不可知，给它重试指引属于编造。

**档位与来源的配平（实施期发现，§1 人工放行之后）**：目录起草时给"上游自身 5xx"单立了一档 `upstream_error`，理由是"与转发层自造的 502 状态码相同、混成一条就等于把上游故障说成连不上"。这条理由本身成立，但**本表没有给它对应行**——上游 5xx 逐字节透传、体不受本仓控制，按表内第 3 行与最后两行它本就落通用兜底，而 R1-S2 又禁止给成因不可知的档位写 `reason`，于是那一档从头到尾**没有任何触发来源**：一个永远取不到的档位不是防护，是死码，还会让 R3-S1"五类已知来源各归其档、互不相同"少一个可对号入座的对象。同时表中第 4 行的非认证域 `{error, detail}` 体（ranking 域那批码）反而**没有档位**——认证域那 10 枚被显式排除后，剩下这批码原本只能落兜底，等于把"你提交的值没通过检查"这一确知成因降级成"什么都不知道"。因此把该槽位改配为**值被拒档 `request_rejected`**：状态码非 404、键集合恰 `{error, detail}`、`error` 非认证域码 → 该档，`reason` 给（成因确知）。502 两来源分档这条判据不受影响——自造体走 `backend_unavailable`、上游透传走 `generic_failure`，仍是两档。**这是对已放行档位的一处换配**（人工放行的七条文案本身一字未改，改的是其中一个档位键的用途与归属来源），按纪律在此登记并同步 `tasks.md` §1.1／§1.8，不得静默替换。

超时口径单点归属：3 秒在转发层（`top-spots/route.ts:12,17`），`SpotsRanking` 实测无任何超时实现。既有条文把「3 秒超时」写在组件名下是口径错位，本单元改判归位而非改实现——组件若再叠一份 3 秒，两次计时串联后组件侧恒先到期，反而让转发层的超时分支永久不可观测，所以这条写成静态扫描判据。另注：`/api/hello` 转发层实测**没有**超时，与榜单路径不同，故 `/demo` 侧不得假设任何统一超时数字。

## 3. 文案模型与改写对照

条目结构 `{headline, reason?, action}`，长度上限 12/20/6 英文词（写成可断言的词数而非「简短」）。`reason` 的存在条件是「本单元能如实说出这次失败的成因」，不可知就整段省略——这条是整套规范里最容易在实施时被善意破坏的一处，故 R1-S2 专门断言「成因不可知时渲染结果不含 `reason` 节点」。

`action` 优先是可点元件而非文字指引：NN/g 的「建设性给出解决方案」在界面上的落地是给出入口，写「请稍后重试」是把这个责任推回给用户。故 R1-S3 断言 `action` 可聚焦、可经键盘到达并真触发一次重试。

全站英文单语（`frontend/src/app/layout.jsx:22` `lang="en"`）。三处现状的改写方向：

| 现状（实测） | 问题 | 改写方向 |
| --- | --- | --- |
| `Backend unavailable: Error: /api/hello failed with status 502`（`demo/page.tsx:38` 渲染 `String(err)`） | 状态码、路径、异常前缀三处技术细节全暴露；且它并不违反既有 `demo-api` 条文，只违反本单元新增判据 | 「We can't reach our service right now. / We couldn't connect to the server behind this page. / Try again」+ 可点 Try again |
| 首页榜单失败→无限 pulse 灰块 + `sr-only` "Loading"（`spots-ranking.tsx:26`、`block-skeleton.tsx:16-24`） | 降级态被伪装成加载态，读屏用户被告知「还在加载」——比无信息更糟 | 骨架保留作内容占位（消布局位移）+ 一条区块级提示，播报属性按 §5 选 |
| Next 内置英文 404（全站无 `not-found.tsx`；`routes.ts:5-9` 自认 404 属预期中间态） | 无「这里还没有东西／可去哪」的信息 | 一句「这条路还没有内容」+ 可点返回入口；MUST NOT 谎称「已删除」或「服务不可用」（前者虚假、后者与真不可用档混淆，R11-S3 可转红） |

禁词表由静态扫描执行而非写进文档：`forbidden`/`illegal`/`invalid`/`valid`/`error occurred`/`you forgot`/`please`/`sorry`/`oops`，加上「内部码值原样作文案」这一形态。全站对道歉口径唯一：任何用户可见提示不用 `sorry`（GOV.UK 列为禁用；Microsoft 允许严重情形使用，本单元取更严的一侧以免「实现者自行判断是否严重」）。责任归系统而非用户：服务侧成因的文案不得含暗示用户操作有误的措辞；字段级提示指向「该怎么填」而非「你错了」。

## 4. 文案所有权分区

与 `add-frontend-auth-pages/specs/auth-session-ui/spec.md:143`（认证域错误码→文案映射单源）的所有权重叠，本单元用**来源域分区**解决而非 MODIFIED 他变更的 spec（`harness/guardrails.md:10` 禁编辑他人 change）：

- 非认证域提示目录 ↔ 认证域映射表：两份出处，键集合交集为空（R7-S1 可断言）。
- 本单元的单源扫描与禁词扫描 MUST 显式声明排除集（含认证域映射文件），且 R7-S2 断言「去掉排除集就会报出认证域条目」——防止排除集只是因为扫描面本来没覆盖而看似生效。

R2-S2「组件内不得出现自造提示句」的扫描面按**内容**划定：凡 `import '@/lib/notices'` 的文件入面，不维护文件清单（清单漏项＝静默失守，§3/§4 接入即自动纳入）。不扫全站是刻意收窄——全站扫会把 `SectionHeader title="Top spots this week"` 这类内容标题判成自造提示句，第一遍就把判据打红到无人敢留。收窄不削弱判据：§1 用临时树 fixture 走同一段扫描逻辑自检「接入目录又自带句子必被报出」，空集合不会被当作通过。

禁词的匹配口径取**词边界正则**（大小写不敏感）而非子串包含：`includes` 会让 `valid` 命中 `available`/`unavailable`，而目录文案自己就用 `can't reach our service` 这类正常英文——扫描面自身误报的判据等于没有判据。R5-S2 的可执行口径也随之定为「禁用词作为独立字符串字面量只出现在词表文件」，而非「任意位置不得出现该子串」，否则与全站无关代码（如 `invalidToken` 之类标识符）互相误伤。

契约溯源同样分区（R15）：归一表引用的形状里只有 auth 的 `{error, detail}` 与 10 枚 `error` 枚举在共享契约目录 `contracts/`（`auth.openapi.yaml`）有出处；`{errors:{字段}}`、`{error, taskId}`、单键 `{error}` 三处**零契约**，转发层自造的 `backend unavailable` 也零契约（实测 `grep -rc 'backend unavailable' contracts/` 命中 0）。所以契约侧配一个读 `contracts/` 的差集比对用例（沿用 `top-spots-contract.test.ts` 的读契约镜像模式），使「契约改了枚举、目录没跟」当场打红；非契约侧显式标注「无契约出处」，其漂移由兜底档吸收，**不得为它们伪造契约断言**——伪造溯源比缺失溯源更有害。本单元不改 `contracts/` 任何文件。

## 5. 槽位与播报属性按渲染侧分岔

两槽位：字段级（紧邻控件，经 `aria-describedby` 关联）、区块级（紧邻内容区块容器）。禁用模态（NN/g：弹框只留给高代价决策）、禁全局自动弹射容器（无显式调用点即不出现）、同一失败只呈现一次。

播报属性不能一刀切 `role="alert"`，这是本轮审计查出的实质缺陷：`role="alert"` 隐式 `aria-live="assertive"`，但读屏只在节点**已存在于 DOM 后发生变更**时播报。首页榜单是 async RSC（`spots-ranking.tsx:15` `export async function`），降级提示随首屏 HTML **直出**，节点在页面上没有「后插入」这一事件——给它 `role="alert"` 会得到标记正确、读屏全程沉默的**假达标**。而原先那条「带 `role="alert"` 或 `aria-live`」的合取断言对直出节点恒真，恰好掩盖它。故新增 R13 立两路独立判据：直出 → `aria-live="polite"`／`role="status"`；用户动作触发的客户端更新 → `role="alert"`；并额外断言不存在被用于直出路径的单一合取断言。颜色不得作唯一信号（须另有图标或形态信号）。

## 6. 静默负面清单

统一提示最大的退化风险是把「没有消息」变成「凭空报错」。清单是单一出处文件，归一层按清单键判定，组件内不得散写「这种情况不提示」的条件分支（R6-S2）：

1. 页面冷启动的会话恢复失败——与 `add-frontend-auth-pages/specs/auth-session-ui/spec.md:129` 同向；做成弹提示会当场打红那一条，这是刻意保留的牙齿。
2. 幂等登出路径——同上，`spec.md:105`。
3. 无用户动作触发的后台预取失败。

判据形态是「渲染结果中不存在任何提示节点」，而非「未弹出」——后者可能被内联 banner 绕过。

## 7. 决策记录

| 编号 | 决策 | 备选与被否原因 |
| --- | --- | --- |
| D-1 | 零新增依赖，不引 toast 库 | react-hot-toast 等皆需运行时依赖，触 `harness/guardrails.md:13`；且 `TECH_SELECTION.md:42` F5 禁混入其他组件库。取「就地内联 + 区块级 banner」，同时符合 NN/g「提示贴近错误源」 |
| D-2 | 归一层落页面/组件层，BFF 不参与 | 让转发层归一最省事，但 `ADR-0004` 明文薄 BFF 逐字节透传是硬约束；且归一属呈现关注点，进入 BFF 会让「透传」不再可机械验证 |
| D-3 | 后端非认证域 advice 缺口只登记 backlog | 看似顺手补 `@ControllerAdvice`，实为插队：auth 错误体键集合被在途两变更双重占用（`{error,detail}` 与 `{error,detail,request_id}`），`add-error-request-id/proposal.md:17` 明文「全仓统一是另一件事」 |
| D-4 | 与认证域文案用来源域分区而非 MODIFIED | MODIFIED 他变更的 delta 触 `harness/guardrails.md:10`；分区把「谁拥有哪块文案」立成规格而非口头默契 |
| D-5 | 用户面三要素与 `conventions.md:21` 开发者面三要素分离，并记 ADR | 沿用那三条会把「路径/键名」制度化地推给终端用户，与本单元「不暴露技术细节」直接冲突；属 `context/decisions/README.md:7-9` 的影响所有人的约定，须 ADR |
| D-6 | 诊断参考号只取响应体 `request_id` 键 | 读 `X-Request-Id` 头在真实链路恒 undefined（转发层只回带 `content-type`/`x-cache`）。为取号改转发层会扩到 `route.*` 并触碰透传约束，越界；登记 backlog |
| D-7 | 榜单不新增消费侧超时，3 秒归位转发层 | 叠加计时使组件侧恒先到期、转发层超时分支永久不可观测；且改实现不属本单元必要改动面 |
| D-8 | 播报属性按渲染侧分岔，禁合取断言 | 合取对 SSR 直出节点恒真，掩盖 `role="alert"` 不播报的真实缺陷（§5） |
| D-9 | 契约侧配差集用例、非契约侧显式标注不伪造 | 归一表依赖的形状一半无契约；全量伪造断言会造出「有契约保障」的假象，比标注缺失更危险 |
| D-10 | 骨架保留 + 加提示，而非骨架换成提示 | 既有条文「骨架与真实内容同高消布局位移」是已交付判据；只换提示会引入布局位移并削弱既有用例 |
| D-11 | 端到端判据须真实双起取一次实跑证据 | 榜单是 RSC→同源 BFF→后端三跳，比 `/demo` 多一跳**服务端回连自身**（`spots-ranking.tsx:11-13` 按 `APP_ORIGIN` 回连 `:3000`）。该跳的失效模式（变量未注入或端口非 3000 → 恒降级）mock 覆盖不到，只由 mock 绿灯过关会留下无解释的永久骨架 |

## 8. 迁移与回滚

零迁移、零配置变更、零后端改动。产物是纯新增（`ui/alert.tsx`、`lib/notices.ts`、`components/notice.tsx`、`app/not-found.tsx`）加三处前端改动（`spots-ranking.tsx`、`demo/page.tsx`、`lib/api.js`）。回滚即 revert。

界面文案层面是 BREAKING：`/demo` 现有异常串文案作废、首页「静默骨架」作废；因此 `spots-ranking.test.tsx:119-129`（现固化「失败=纯骨架」）须随之改判，属改判而非删测试。wire 层零改动：`contracts/` 逐字节不变，后端错误体不变。
