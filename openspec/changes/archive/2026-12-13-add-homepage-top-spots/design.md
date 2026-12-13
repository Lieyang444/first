# add-homepage-top-spots — design

已安装版本（实测 `node_modules/*/package.json`，非 package.json 声明）：next **16.5.1**、react **19.3.1**、vitest **5.1.2**。下文所有框架结论按此版本校准。

## D-1 区块降级形态：删 client `ErrorBoundary`，改「区块内 try/catch + 区块级 Suspense」

规格 §2 的组件树写 `<ErrorBoundary fallback={<HomeBlockSkeleton/>}><SpotsRanking/></ErrorBoundary>`。**该形态在 App Router 下兜不住本场景**，四条独立证据：

1. React 官方明列 error boundary **不捕获** server-side rendering 的错误（`react.dev/reference/react/Component#catching-rendering-errors-with-an-error-boundary`）。
2. 若取数 RSC **未**包进 Suspense，它属于 shell：React 官方 `renderToPipeableStream` 的 "Recovering from errors outside the shell" 一节明确 shell 出错时"React won't have any meaningful HTML to send to the client"，走 `onShellError` → 整页降级，client 边界来不及参与。
3. Next.js 的组件级错误恢复新API `catchError`（`next/error`）在已安装的 16.5.1 中，react-server 条件导出为 `export function catchError() { throw new Error('`catchError` can only be used in Client Components.') }`（实测 `node_modules/next/dist/api/error.react-server.js`）——**仅客户端组件可用**，替代不了 RSC 取数降级。
4. `error.js` 是 segment 级（官方："wraps a route segment and its nested children"），同一 segment 内的单个区块挂不了；为它拆 segment 或 parallel route slot 会触发官方限制"一个 slot 动态则该层级全动态"，直接伤 Hero 预渲染，并要求 `default.js` 否则 build 失败。

裁决形态：

```
app/(home)/page.tsx
├─ <HeroSection/>                                   ← 留在 shell，不接任何取数
├─ <Suspense fallback={<HomeBlockSkeleton blockId="top-spots"/>}>
│  └─ <SpotsRanking/>                               ← async RSC
│     try { fetch(BFF,{cache:'no-store'}) ; !res.ok → throw ; return <列表/> }
│     catch { return <HomeBlockSkeleton blockId="top-spots"/> }
└─ <AiSceneCards/> <FeatureNav/>
```

两道防线分工：try/catch 把失败就地变成 **200 + 骨架**（不抛错 → 不进 `error.js` → 不拖累他块，这是官方 "Handling expected errors → Server Components" 的范式）；Suspense 保证"即使区块崩了也不拖整页"并让 shell 先 flush。骨架在两道里是同一组件、同一 280px 定高，视觉上不可分辨。**不引入 client ErrorBoundary**（它对本场景无可捕获之物，且会让"RSC 直出 HTML 单测"复杂化）。

## D-2 「无骨架闪烁」与「不拖累 Hero LCP」不可兼得，裁决保 LCP

规格 §3 正常路径要"首屏内卡片随 HTML 直出，无骨架闪烁"，§3 异常路径要"页面其余区块正常、Hero LCP 不受拖累"。二者在本场景**逻辑互斥**：唯一能 100% 不闪骨架的做法是在 shell 里同步 `await` 取数，而那会把整页 TTFB 抬到榜单响应到达为止（BFF 超时预算 3s → Hero LCP 最坏 3s），并且就是 D-1 第 2 条的整页降级路径。

裁决：**保 LCP**，取数置于 Suspense 内；接受"成功路径也可能短暂出现骨架"——Next.js streaming 指南原文即"Adding a `<Suspense>` boundary means accepting that React may show its fallback while the content isn't ready"。规格 §3 的"无骨架闪烁"在 delta 规格里改述为可验证形式：**成功路径的骨架不得造成布局位移**（280px 定高 + 官方 "Design skeleton fallbacks that match the dimensions of the content" 要求），闪烁本身不作为验收判据。

待实测项（进 tasks，不空口承诺）：首屏 shell 是否真能先 flush，取决于 Next 16 在本配置下的预渲染/流式行为。apply 时以实测证据定案：构建产物与 dev 首字节响应里应已含 Hero 标记而后至才出现榜单内容；若实测发现整页被动态化（shell 不先出），则记录现象并评估是否需显式开 PPR，**不预先加实验性配置**。

## D-3 消费侧类型：手写 + 契约镜像防漂移测试，替代 codegen

规格 §4/§7 要求"消费侧类型由 OpenAPI schema codegen 生成，CI diff 为空即通过"。codegen 工具链未落地（backlog `typed-api-client`），本变更**不**为单个消费单元引入 `openapi-typescript` 全链路（会连带产生 `src/generated/` 目录、构建期 codegen step、以及"哪些类型算生成物"的归属问题，那是 backlog 项的完整范围，不该由本单元偷偷定调）。

沿 `add-homepage-data-aggregation` D-3 的过渡先例，给出**等价可验证**的替代判据（不是把验收划掉）：

- `content/top-spots.ts` 内以 zod schema 单点定义 `TopSpotItem` 的字段与可空性，并导出 `TOP_SPOT_FIELDS`（字段名数组）与 `TOP_SPOT_REQUIRED`（必填名数组）作为**运行时可读**的契约镜像。
- 新增 `__tests__/top-spots-contract.test.ts`：读仓库内 `contracts/home-ranking.openapi.yaml` 原文，用正则抽出 `TopSpotItem` 的 properties 键与 `required` 列表（含 `RankedFields` 的 `rank`/`source`），与 `TOP_SPOT_FIELDS`/`TOP_SPOT_REQUIRED` 逐项比对，不一致即失败。契约 yaml 一旦改动而未同步消费侧，CI 立刻红——这与"codegen diff 为空"是同一防漂移效果。
- 正则解析只用于**测试断言**（yaml 由本仓自己维护、格式稳定），不进入生产路径；正式 codegen 落地时该测试由生成物取代，此点写入 tasks 的债务登记。

## D-4 测试替身：沿用 `vi.stubGlobal('fetch')`，不引入 MSW；超时用 `setTimeout + controller.abort()`

规格 §7 两处点名 MSW。不引入，理由：(a) 仓内已有等价先例——`__tests__/api.test.js:6-17` 用 `vi.stubGlobal('fetch', vi.fn())` + `vi.unstubAllGlobals()` 覆盖 fetch 替身，`__tests__/flag-consistency.test.tsx` 用 getter 形态做实时 flag 注入，两者已能覆盖本单元全部断言；(b) 新增 devDependency 会带 worker 运行环境与浏览器/Node 双形态配置，收益不抵成本；(c) MSW 的 `delay(4000)` 与 vitest fake timers 的组合本身是额外不确定源。替代写法：mock fetch 返回**永不 resolve** 的 promise，配合 fake timers 推进 3s 触发 abort。

一条**必须遵守的实现约束**（否则测试写不出来）：BFF 超时不得用 `AbortSignal.timeout(3000)`。Vitest `fakeTimers.toFake` 的可 fake 枚举（`setTimeout`/`clearTimeout`/`Date`/`hrtime`/`performance`/`queueMicrotask` …，见 vitest 官方 config/faketimers）**不含 `AbortSignal`**，`vi.advanceTimersByTime(3000)` 不会触发 `AbortSignal.timeout` 的 abort。故实现固定为 `const c = new AbortController(); const t = setTimeout(() => c.abort(), 3000); try { …fetch(url,{signal:c.signal})… } finally { clearTimeout(t) }`。

RSC 单测的两个已确证坑（写进 tasks 供 RED 阶段照做）：

- `renderToStaticMarkup` 官方 caveat："If a component suspends, renderToStaticMarkup will immediately emit its fallback content as HTML." → **测降级时不得套 Suspense**，否则"输出含骨架"会**假通过**。正确做法：`await SpotsRanking()` 拿元素树后直接 `renderToStaticMarkup`，骨架分支由 try/catch 产生而非 Suspense 产生。
- 嵌套 async RSC 会把 Promise 当 child → `Objects are not valid as a React child (found: [object Promise])`。故区块内不得 `await` 子组件（子组件保持同步 RSC），测试里也只 await 区块本体。
- BFF 路由测试：`import { GET } from '@/app/api/home/top-spots/route'` 直接调用可行；须显式设 `testTimeout`，`afterEach` 里 `vi.useRealTimers()` + `vi.restoreAllMocks()`，`advanceTimersByTime` 后 `await` 一次冲微任务队列（否则假 abort、真挂起）。

## D-5 `HOME_ANCHORS` 落点与 Hero 同步

规格 §6 要求锚点 id 以 `HOME_ANCHORS` 常量单一来源管理（与 `routes.ts` 同目录），且"变更需同步 Hero"。新建 `lib/home-anchors.ts`：`export const HOME_ANCHORS = { TOP_SPOTS: 'top-spots' } as const`，并导出 `homeAnchorHref(id)` 返回 `'#'+id`。

改两处消费点：`content/hero.config.ts:78-81` 的 `anchorId: 'top-spots'` 改 `HOME_ANCHORS.TOP_SPOTS`；新区块容器 `id={HOME_ANCHORS.TOP_SPOTS}`。**同步防护**：`__tests__/flag-consistency.test.tsx:72-76` 已断言 `#top-spots` 出现，字面量不动即不破；新增一条一致性断言——Hero CTA 的 `href` 去掉 `#` 后必须等于 `HOME_ANCHORS.TOP_SPOTS` 且等于区块容器 id（两侧同源，改一处即红）。不放 `routes.ts` 的理由沿 `lib/features.ts:1-3` 先例：路由、开关、页内锚点是三个关注点，且 `routes.ts` 已被 `homepage-hero` 稳态规格钉为"路由单一来源"，不混装。

`HomeBlockSkeleton` 的容器同样带 `id={blockId}`——这样降级/加载态下 `#top-spots` 锚点**仍然可达**（Hero CTA 不会滚到空气），这是规格未写但必须补上的一环。

## D-6 新建件清单与归属（一文件一组件，沿 `components/home/` 现状）

| 文件 | 职责 | 规格出处 / 备注 |
|---|---|---|
| `components/home/spots-ranking.tsx` | 区块本体：取数 + 规范化 + 空态 return null + 降级骨架 | §1 §2 §3 |
| `components/home/spot-card.tsx` | 单卡：`Card asChild` 包 `next/link`（整卡单链接） | §2；沿用 `ai-scene-cards.tsx:19-24` 模式 |
| `components/home/rank-badge.tsx` | 名次徽章，视觉数字 `aria-hidden` + `sr-only`"第 x 名" | §5；**导出供 hot-posts 复用** |
| `components/home/views-label.tsx` | `近7天 {格式化值}`，含格式化单点函数 | §3；**导出供 hot-posts 复用**（它消费 `reply_count` 同规则） |
| `components/home/recommended-badge.tsx` | `推荐` 徽章，仅 editorial，`sr-only` 补说明 | §2 §5 |
| `components/home/block-skeleton.tsx` | 区块定高骨架，`blockId` 兼作容器 id，默认 280px | §2 §4；**与 hot-posts 共用** |
| `content/top-spots.ts` | zod 契约镜像 + `TOP_SPOT_FIELDS` + 断点类名单点 + 空态判定 | §4；沿 `content/feature-nav.ts` 先例 |

**复用既有件**（实测存在，不重建）：`components/home/section-header.tsx:3-8`（其注释已自述"两榜单元到货时直接复用"）、`components/ui/card.tsx`（`asChild` + `size` 可用）。**确认不存在因而必须新建**：`HomeBlockSkeleton`、`RankBadge`、`ViewsLabel`（全 `src` grep 零命中），以及 `HOME_ANCHORS`。

样式沿 Tailwind v4 + `globals.css` oklch token（`:50-83`），不引入 CSS Modules；断点类名以导出常量单点管理（沿 `content/feature-nav.ts` 的 `gridItemClass` 先例），理由见 D-10（截图对比未落地时，类名是唯一可自动断言的响应式判据）。

## D-7 名次徽章取「数组下标 + 1」而非 `item.rank`

规格 §1 说"名次即接口 `rank`（本单元只渲染）"，§3 又要"<10 条时徽章仍从 1 连续编号"、§3 异常路径还要"契约违反时前端丢弃非法条并继续渲染"。若徽章直接渲染 `item.rank`，一旦前端丢过一条，屏幕上就会出现 1、2、4 这样的**视觉断号**——把一个上游契约事故直接暴露成产品缺陷。

裁决：徽章渲染 `index + 1`。正确性论证：契约 `RankedFields` 保证 `rank` 恒从 1 连续（yaml `:248` 描述 + 后端覆盖算法），故正常态下 `index + 1 ≡ item.rank`，两者不可能给出不同答案；只有在"上游违约且前端已防御性丢弃"这一异常态下二者才分叉，此时 `index + 1` 恰好满足 §3 的连续编号要求。同时保留一条 dev 期一致性检查：规范化阶段若发现 `index + 1 !== item.rank` 则 `console.warn` 留痕（不改变渲染），使违约仍可被观测。

## D-8 `cover_url` 按契约真值为可选可空；图片白名单 env 驱动

规格 §4 的 TS 写 `cover_url: string`（必填非空），但契约真值不是这样：`TopSpotItem` 的 `required` 是 `[spot_id, title, views_7d]`（yaml `:261`），`cover_url` 既不在 required 也标了 `nullable: true`（`:269-271`）；后端 `RankingService.java:60` 直接 `item.put("cover_url", row.coverUrl())`，DB 列为 null 时就是 `null`。**以契约与实现真值为准**：消费侧类型为 `cover_url?: string | null`，缺失/为 null/加载失败三态统一渲染品牌渐变占位（复用 `hero.config.ts:84` 的 `fallbackGradient` 同类做法），且占位与真图同尺寸——这是 §3"封面失败布局不位移（CLS 贡献 0）"的唯一可靠实现方式。

图片白名单：`next.config.mjs` 当前**完全没有** `images` 配置（实测全文 11 行，只有 `reactStrictMode`），外链 `cover_url` 会被 next/image 直接拒绝。裁决：`images.remotePatterns` 由环境变量 `NEXT_IMAGE_HOSTS`（逗号分隔主机名）在配置期生成，未设置时为空数组。理由：平台尚无确定图床域名，写死任何域名都是猜测；同源相对路径的封面**不需要**白名单，因此空数组不阻塞本地联调。规格 §4"域名须在白名单"这条要求在 delta 规格里落成"配置读取与生成逻辑有单测覆盖 + 未配置时不注入任何 pattern"。

## D-9 空数组导致 `#top-spots` 锚点悬空：判为可接受，附防护

规格 §3 要求"接口返回空数组 → 区块整体不渲染（无空壳标题、无 DOM 残留）"，而 Hero 的次级 CTA 指向 `#top-spots`。二者叠加的结果是：冷启动/零数据时，Hero 上有一个点了没反应的按钮。

裁决：接受该行为，不改规格。理由：(a) 锚点是页内滚动而非导航，目标缺失时点击无跳转、无 JS 报错、无 404，退化为"按钮无效"而非"页面坏了"；(b) 要让 Hero 感知"榜单是否为空"就得把取数上提到 `page.tsx` 顶部 shell，那正是 D-1/D-2 禁止的形态（整页 TTFB 被榜单绑死）；(c) 真实环境里空数组意味着全站七天零浏览，属部署初期态。防护两条：降级/加载态骨架仍带 `id="top-spots"`（D-5 尾），使"接口故障"这一更常见的路径下锚点仍可达；空数组与接口失败两条路径日志分路（§3 要求），使运维能区分"没数据"和"取不到数据"。

## D-10 验收分层：四类判据移交既有 backlog，本单元只交可自动跑的

规格 §7 的 12 条里，有 4 条依赖尚不存在的工具链，**不在本单元交付**（沿 `add-homepage-hero` D-3、`add-homepage-ai-entry` D-3 已确立的分层先例）：Playwright 三断点截图对比、hover prefetch 网络断言、CLS < 0.1 的 perf 断言、axe 扫描 0 violation。它们统一挂在既有 backlog 项 `add-frontend-e2e-toolchain` 下，本变更只负责**为它们留好可断言的结构**：语义标签（`<ol>` + `aria-label`）、`sr-only` 名次、整卡单链接、以及由常量单点管理的断点类名（D-6）。

本单元实交的判据：vitest 直出 HTML 断言（结构、徽章、格式化边界、空态、降级）、BFF 路由单测（透传、422 透传、3s 超时、上游不可达 502）、契约镜像测试（D-3）、锚点一致性测试（D-5）、`make verify` 全绿 + `make healthcheck` 0 WARN 0 FAIL。文案本身按既有先例不入快照（`content/feature-nav.ts:3`、`content/ai-scenes.ts:5-6` 均记"中文暂定稿，快照只锁结构不锁文案"，A4 债务口径一致），故 §3 的中文示例文案不作为断言对象。

## D-11 填充态证据靠 dev-profile 种子（本地无 MySQL、dev 跑 H2 且零种子）

实测环境事实：无 3306 监听、`backend/src/main/resources/application.yml:13` 的 dev 数据源是 `jdbc:h2:mem:myfirst;MODE=MySQL`、Flyway 只有 `V1__homepage_aggregation.sql` 且**无任何 INSERT**。所以 `make dev-backend` 起来后 `/api/home/top-spots` 天然返回 `[]`——端到端只能自动覆盖 D-9 的空态，"10 条含 2 条 editorial 的填充态渲染"取不到真实证据。

裁决（2026-12-14 修订，人已在批准提案时选定"纳入"）：**扩展既有种子资产 `scripts/seed_homepage.sql`**，而不是新造一份 `db/seed/dev-demo.sql`——该脚本是 `add-homepage-data-aggregation` tasks 2.1 留下的手工种子，现含 3 景点 + 4 攻略 + T-1..T-3 日统计 + 3 帖子 + 1 条 `home_top_spots` 编辑位（id 99001，把"断桥"钉到第 1 位）。种子数据出现第二个真相源迟早与消费侧断言分叉，故只扩不改址：补到 10 景点 + 2 条编辑位。

装载通道：新增 `application-dev.yml`，以 `spring.sql.init.mode=always` + `data-locations=optional:file:../scripts/seed_homepage.sql`（`spring-boot:run` 的工作目录是模块 basedir，故 `../scripts/` 成立；`optional:` 让文件缺失只降级不炸启动）在 `dev` profile 下自动装载；Flyway 先于 `spring.sql.init` 执行，表已就位。生产配置与 Flyway 迁移**零改动**（种子不是 schema 演进，不该混进迁移序列）。激活方式：`SPRING_PROFILES_ACTIVE=dev`。

两条必须写下来的约束：(a) 内存 H2 每次 boot 都是新库，"每次启动重放一次"正好安全；但脚本对 `spot`/`guide`/`posts` 用固定主键且无前置 DELETE，**在持久库（生产 MySQL）上二次执行会撞主键**——头注释"幂等 = 先删同键再插"只对 `page_view_stats`/`recommend_slots` 成立，扩展时顺手把这条不实表述改准并补前置 DELETE。(b) 编辑位钉入会打断 `views_7d` 的全局单调性，所以填充态断言只能是"auto 条目之间按 `views_7d` 倒序 + editorial 条目落在其 `position`"，**不能**断"整体单调不增"（提案初稿此处写错过，已纠）。

取证据方式：起后端 + `curl` BFF 断言 10 条、2 条 `source=editorial` 且 `rank` 等于其 `position`、auto 子集按 `views_7d` 倒序、`spot_id` 为字符串，再 curl 首页 HTML 断言含 10 张卡与 2 处 `推荐`。

## D-12 `ROUTES.SPOT_DETAIL` 与短期 404

新增 `SPOT_DETAIL` 但**不收进 `Route` 联合**：现有 `Route` 是无参路径字面量联合（`lib/routes.ts:11`），把模板串 `/spots/[id]` 塞进去会让 `href: Route` 的既有卡片区拿到一个带 `[id]` 的非法 href。做法：`SPOT_DETAIL` 单独作为模板常量 + 导出 `spotDetailHref(id: string)` 单点函数（校验 `id` 非空、返回 `/spots/{id}`），卡片只经该函数产 href。详情页本体在 `openspec/homepage/README.md:29` 的全局 Out of Scope 内（攻略/帖子详情页），因此 `/spots/{id}` 短期 404 属预期中间态，沿 `/assistant`、`/community` 先例（`lib/routes.ts:5-9` 注释口径）：改名防护 = 引用处只经 `spotDetailHref` + CI 死链检查白名单登记。

## 参考（框架语义取证，按官方优先）

- React：[Error Boundary 不捕获 SSR 错误](https://react.dev/reference/react/Component#catching-rendering-errors-with-an-error-boundary)、[renderToPipeableStream 的 shell/Suspense 恢复语义](https://react.dev/reference/react-dom/server/renderToPipeableStream)、[renderToStaticMarkup 的 Suspense caveat](https://react.dev/reference/react-dom/server/renderToStaticMarkup)
- Next.js：[Error Handling（RSC 内按返回值建模预期错误）](https://nextjs.org/docs/app/getting-started/error-handling)、[error.js 为 segment 级](https://nextjs.org/docs/app/api-reference/file-conventions/error)、[loading.js 包裹整个 segment](https://nextjs.org/docs/app/api-reference/file-conventions/loading)、[Streaming 指南（Suspense fallback 可能可见；骨架需匹配尺寸）](https://nextjs.org/docs/app/guides/streaming)、[catchError 仅 16.2+ 且替代 segment 级 error.js](https://nextjs.org/docs/app/api-reference/functions/catchError)、[Parallel Routes 的"一 slot 动态则全动态"与 default.js 要求](https://nextjs.org/docs/app/api-reference/file-conventions/parallel-routes)
- Vitest：[fakeTimers.toFake 枚举不含 AbortSignal](https://vitest.dev/config/faketimers.html)
- 仓内真值：`contracts/home-ranking.openapi.yaml`、`backend/.../RankingService.java`、`frontend/src/components/home/*`、`frontend/src/__tests__/{api,flag-consistency,hero}.test.*`
- 已尝试未取到：`wechat-article-search`（搜狗微信）对"Next.js App Router 流式渲染/骨架屏"三次检索（--days 120/180）均零命中，疑受沙箱网络限制；故中文社区交叉验证缺席，全部框架结论落在官方文档 + 已安装产物实测上。
