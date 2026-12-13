# homepage-top-spots

## Purpose

首页"热门景点 Top 10"区块的唯一交付单元：把 `homepage-data-aggregation` 已冻结的 `GET /api/home/top-spots` 契约消费为首页第一个真实取数区块。前端不直连后端——经 `src/app/api/home/top-spots/route.ts` 薄 BFF 透传（只加 3s `AbortController` 超时与 `x-cache` 透传，不改写响应体），区块作为 async RSC 装在**区块级** `Suspense` 内、fallback 为定高 `HomeBlockSkeleton`，因此 Hero 与其余静态区块的 TTFB 不被后端往返绑死（该装配使首页由静态预渲染转为动态，D-2 已实测并用锁定断言记录）。取数失败或超时降级为骨架且不向外抛错；后端返回 `[]` 时整块不渲染，两条路径日志分路以便区分"没数据"与"取不到数据"。上游数据经 zod 防御性规范化后按序渲染，排名徽章取列表 `index+1`、浏览数万以下千分位/万以上万位、封面三态同尺寸占位且域名白名单由 `NEXT_IMAGE_HOSTS` 驱动、卡片跳转经 `spotDetailHref` 单点生成。消费侧 DTO 以契约真值手写并配正则镜像防漂移测试（D-3 记录的过渡偏离，`typed-api-client` 落地时替换）。单元规格与设计论证见 `openspec/changes/archive/2026-12-13-add-homepage-top-spots/`（含 D-1 装配位、D-2 动态化实测与 PPR 交人决策、D-5 骨架仍带 `#top-spots` 锚点、D-9 空数组下锚点悬空可接受的裁决、D-10 判据分层、D-11 dev 种子与"编辑位打断自然序故不可断整体单调"口径）。

## Requirements

### Requirement: 榜单区块装配于 Suspense 内且锚点 id 单一来源

首页 SHALL 在 `app/(home)/page.tsx` 装配 `SpotsRanking`（async RSC），其容器 `id` MUST 取 `HOME_ANCHORS.TOP_SPOTS`（常量定义于 `lib/home-anchors.ts`，值为 `top-spots`），`hero.config.ts` 的 secondaryCta.anchorId SHALL 引用该常量而非字面量。区块 MUST 置于 `Suspense` 内、fallback 为 `HomeBlockSkeleton`；Hero 与其他静态区块 MUST NOT 依赖榜单取数。除常量定义处外 MUST NOT 出现第二处 `top-spots` 字面量。

#### Scenario: Hero 次级 CTA 与区块容器同源

- **WHEN** 渲染 Hero 的 secondaryCta 与榜单区块容器并比较其锚点
- **THEN** CTA 的 href 去掉前导 `#` 后与 `HOME_ANCHORS.TOP_SPOTS` 及区块容器 `id` 三者逐字符相等，且源码中 `top-spots` 字面量仅出现在 `lib/home-anchors.ts`

#### Scenario: 取数置于 Suspense 内而非 shell

- **WHEN** 检视 `app/(home)/page.tsx` 的区块装配
- **THEN** `SpotsRanking` 是 `Suspense` 的 child 且 fallback 为定高骨架，页面顶部不存在对榜单取数的顶层 `await`

### Requirement: BFF 读接口只做透传并施加 3 秒超时

`app/api/home/top-spots/route.ts` SHALL 存在且零业务加工：以 `BACKEND_URL`（默认 `http://localhost:8080`）拼上游路径、原样透传 `limit` 查询串、`cache: 'no-store'`，并把上游状态码与 JSON 体原样返回；上游带 `X-Cache` 时 SHALL 一并透传。超时 MUST 用 `new AbortController()` + `setTimeout(→abort, 3000)` + `finally clearTimeout`，MUST NOT 用 `AbortSignal.timeout`（vitest fake timers 无法 fake，design D-4）。上游不可达或超时 SHALL 返回 502 与 `{error:'backend unavailable'}`。

#### Scenario: 上游 422 原样透传不被改写

- **WHEN** 以 `?limit=99` 请求 BFF 且上游返回 422 `{error:'INVALID_LIMIT', detail}`
- **THEN** BFF 返回状态码 422 且响应体与上游逐字段相等，不回落默认值、不改写错误码

#### Scenario: 3 秒超时触发 502

- **WHEN** mock fetch 返回永不 resolve 的 promise 且 fake timers 推进 3000ms
- **THEN** `GET` 返回 502 且体为 `{error:'backend unavailable'}`，且定时器在 `finally` 被清除（无悬挂 timer）

### Requirement: 消费侧 DTO 以契约真值定义并有镜像防漂移测试

`content/top-spots.ts` SHALL 以 zod 单点定义消费侧 DTO，并导出运行时可读的 `TOP_SPOT_FIELDS` 与 `TOP_SPOT_REQUIRED`；字段与可空性 MUST 等于契约 `TopSpotItem` 真值：`rank`（int≥1）、`source`（`auto`|`editorial`）、`spot_id`（string）、`title`（string）、`cover_url`（可选且可空）、`views_7d`（int≥0）。`cover_url` 的可选可空以契约为准（design D-8）。本单元 MUST NOT 引入 codegen 工具链或 MSW（design D-3/D-4）。

#### Scenario: 契约与消费侧镜像不一致时 CI 失败

- **WHEN** `contracts/home-ranking.openapi.yaml` 的 `TopSpotItem` properties 或 required 被改动而 `TOP_SPOT_FIELDS`/`TOP_SPOT_REQUIRED` 未同步
- **THEN** 契约镜像测试读取该 yaml 并逐项比对，断言失败使 `make verify` 变红

#### Scenario: spot_id 以字符串承载

- **WHEN** 上游返回 `"spot_id":"88"`
- **THEN** 渲染与跳转均按字符串使用，全程不出现 `Number()`/`parseInt` 转换，且渲染的 href 含 `88`

### Requirement: 上游数据经防御性规范化后按序渲染

区块 SHALL 先经 `normalizeTopSpots(raw)` 再渲染：逐条 zod 校验、丢弃非法条、按 `spot_id` 去重（保留首次出现）、保持上游顺序，前端 MUST NOT 重新排序。名次 MUST 按规范化后的下标从 1 连续编号；若 `index+1 !== rank` SHALL `console.warn` 留痕而不改变渲染（design D-7）。单条非法 MUST NOT 导致整块失败。

#### Scenario: 重复与非法混合输入仍渲染合法子集

- **WHEN** 上游返回 5 条，其中 1 条 `spot_id` 重复、1 条缺 `title`
- **THEN** 渲染 3 张卡、名次徽章为 1、2、3（无断号），且 `console.warn` 被调用至少一次

#### Scenario: 上游整体失败不误入规范化路径

- **WHEN** 上游返回 500 或非 JSON 体
- **THEN** 走降级骨架路径（见降级需求），不产生"空数据"日志，也不抛错到 React 渲染之外

### Requirement: 榜单结构与徽章的可访问性语义
`SpotsRanking` SHALL 渲染 `SectionHeader`（英文标题，辅助说明含"last 7 days"）与 `<ol aria-label="Top 10 spots this week">`，每卡为 `Card asChild` 包 `next/link` 的整卡单链接，卡内 MUST NOT 出现第二个可聚焦元素。`RankBadge` 的数字 MUST `aria-hidden` 并配英文 `sr-only`"Rank x"；编辑位徽章 MUST 仅在 `source==='editorial'` 出现、可见文案为英文且附英文 `sr-only` 说明；装饰图标 MUST `aria-hidden`。

#### Scenario: editorial 条目双徽章且位置与接口一致
- **WHEN** 10 条数据中 `rank` 为 3 与 7 的两条 `source='editorial'`
- **THEN** 仅这两张卡含英文编辑位徽章，其所在列表项序号为第 3 与第 7 个 `li`，其余 8 张卡不含该徽章

#### Scenario: 列表语义与单链接结构
- **WHEN** 检视区块直出 HTML
- **THEN** 存在带 `aria-label="Top 10 spots this week"` 的 `<ol>`、其 `li` 数等于卡数、每张卡内 `<a>` 数为 1 且该 `<a>` 内不存在 `<button>` 或第二个 `<a>`，且每个不含 `aria-hidden` 的 `<svg>` 数为 0

### Requirement: 浏览量格式化按万以下千分位万以上万位
（需求名保留历史措辞以维持规格内引用稳定；本单元只改单位字形，不改语义。）`components/home/views-label.tsx` SHALL 导出唯一格式化函数：`<10000` 用千分位（`0`→`0`、`999`→`999`、`9876`→`9,876`）；`≥10000` 用英文数量单位 `x.xK` 且一位小数**向下取整**（`10000`→`10.0K`、`12999`→`12.9K`、`999999`→`999.9K`）；`≥1000000` 用 `x.xM` 同规则向下取整（`1500000`→`1.5M`）。MUST NOT 向上进位；缩写阈值（10000）、向下取整方向与一位小数三点语义 MUST NOT 因单位改英文而改变。负数或非整数视为非法条，由规范化路径丢弃。

#### Scenario: 边界值格式化
- **WHEN** 依次以 0、999、9876、10000、12999、999999、1500000 渲染 `ViewsLabel`
- **THEN** 输出文本依次为 `0`、`999`、`9,876`、`10.0K`、`12.9K`、`999.9K`、`1.5M`

### Requirement: 空数组时整块不渲染且与接口失败日志分路

上游 `200` 且规范化后为空数组时，区块 SHALL `return null`：DOM 中 MUST NOT 存在 `id="top-spots"` 容器、MUST NOT 有空壳标题或注释占位（该态下 Hero 锚点悬空判为可接受，design D-9）。空态与接口失败 MUST 使用两条可区分的稳定日志前缀，使运维能分辨"没数据"与"取不到数据"。

#### Scenario: 空数组无 DOM 残留

- **WHEN** mock fetch 返回 `[]`
- **THEN** 直出 HTML 为空字符串（不含 `top-spots`、不含 `<ol>`、不含 h2），且页面其余区块渲染不受影响

#### Scenario: 空态与失败走不同日志路径

- **WHEN** 分别以 `[]` 与 500 驱动区块
- **THEN** 两次产生的日志前缀不同（空态标识 vs 失败标识），且断言可据前缀区分二者

### Requirement: 取数失败或超时降级为定高骨架且不向外抛错

取数抛错、响应非 2xx 或 3 秒超时时，`SpotsRanking` SHALL 在 try/catch 内返回 `<HomeBlockSkeleton blockId="top-spots"/>`（默认 280px 定高、容器带 `id="top-spots"`），MUST NOT 向 React 渲染外抛错。本单元 MUST NOT 引入 client `ErrorBoundary`，MUST NOT 新增 `error.js` 或 `loading.js`（design D-1/D-2）。骨架与真实内容同高以消除布局位移。

#### Scenario: 接口 500 渲染定高骨架

- **WHEN** mock fetch 返回 500
- **THEN** 直出 HTML 含 `id="top-spots"` 与高度 280px 的骨架标记，且不含 `<ol>` 与任何卡片链接，渲染过程不抛错

#### Scenario: 降级态锚点仍可达

- **WHEN** 区块处于降级或加载态
- **THEN** 骨架容器 `id` 仍为 `top-spots`（Hero 次级 CTA 点击仍定位到该位置）

### Requirement: 响应式断点类名以常量单点管理

断点 MUST 由 `content/top-spots.ts` 导出的类名常量单点管理：375px 档横滑（`overflow-x-auto` + `snap-x`，卡宽 240px、右侧露出 16px）、768px 两列、1366px 五列两行；`next/image` 的 `sizes` MUST 与断点一一对应。横滑容器 MUST 支持键盘滚动（原生可聚焦滚动容器：`tabIndex={0}` + `role="group"` + `aria-label`）。三断点截图对比移交 backlog `add-frontend-e2e-toolchain`（design D-10），故类名常量本身是本单元的断言对象。

#### Scenario: 三档断点类名与 sizes 一致

- **WHEN** 检视区块与卡片的类名及 `sizes` 属性
- **THEN** 容器类含 375 档横滑、`md:` 两列、`xl:` 五列三档标记，`sizes` 中的断点宽度与上述三档一一对应，且这些字符串来自导出常量而非内联字面量

### Requirement: 封面域名白名单由环境变量驱动且三态同尺寸占位

`next.config.mjs` SHALL 从 `NEXT_IMAGE_HOSTS`（逗号分隔主机名）生成 `images.remotePatterns`；未设置时 MUST 为空数组且 MUST NOT 写死任何域名（无确定图床，design D-8）。`cover_url` 缺失、为 `null` 或加载失败三态 MUST 渲染与真图同尺寸的渐变占位，卡内其余信息正常、布局不位移。

#### Scenario: 未配置图床时不注入任何 pattern

- **WHEN** 未设置 `NEXT_IMAGE_HOSTS` 时解析配置
- **THEN** `images.remotePatterns` 为空数组；设为 `a.example,b.example` 时生成两条 https hostname pattern 且顺序与输入一致

#### Scenario: 封面三态占位不改变布局

- **WHEN** 分别以缺 `cover_url`、`cover_url:null`、图片加载失败三种输入渲染卡片
- **THEN** 三者均输出与正常封面同尺寸的占位元素，标题与浏览量文本仍在场

### Requirement: 卡片跳转经 spotDetailHref 单点生成

每张卡的 href MUST 由 `spotDetailHref(spot_id)` 单点生成（基于 `lib/routes.ts` 导出的前缀常量 `SPOT_DETAIL_PREFIX`（其值取 `ROUTES.GUIDES`）拼接，函数内校验 id 非空）；`SPOT_DETAIL_PREFIX` MUST NOT 收进无参 `Route` 联合（design D-12）。景点详情页本体在所有交付单元之外，`/spots/{id}` 短期 404 属预期中间态，防护为"只经该函数产 href"。

#### Scenario: 第 3 名卡片跳转目标正确

- **WHEN** `spot_id` 为 `"88"` 的条目渲染为第 3 张卡
- **THEN** 该卡链接 href 为 `/spots/88`，且源码中除 `spotDetailHref` 定义处外不存在 `/spots/` 拼接字面量

#### Scenario: 非法 id 不产出 href

- **WHEN** 以空串或全空白 id 调用 `spotDetailHref`
- **THEN** 抛出显式错误（而非返回 `/spots/` 这类半截路径），使该缺陷在测试期即暴露

### Requirement: 榜单分区实现侧文案为英文且数据侧标题语言不变
榜单分区的**实现侧**可见文案（区块标题与辅助说明、`<ol>` 的 `aria-label`、名次徽章的 `sr-only` 语义、编辑位徽章文案）SHALL 全部为英文，与全站英文定位一致。上游契约字段 `title` 的**数据侧**语言 SHALL NOT 在本单元改变（当前种子为中文专名），因此本单元 SHALL NOT 断言榜单卡标题为非 CJK——该断言的解锁条件是契约新增 `title_en` 或英文种子，另开单元交付。

#### Scenario: 实现侧文案英文、数据侧不参与断言
- **WHEN** 以中文标题的上游数据渲染榜单区块
- **THEN** 区块标题、辅助说明、`aria-label`、名次与编辑位徽章的 `sr-only` 文本均为英文，且卡片仍原样渲染上游 `title`，实现不做任何翻译或转写
