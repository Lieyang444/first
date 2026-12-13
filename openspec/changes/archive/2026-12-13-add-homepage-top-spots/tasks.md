# add-homepage-top-spots — tasks

口径：TDD，RED 先落失败测试并记录失败输出，再 GREEN。每条收尾 MUST 带验证证据（实测命令 + 关键输出），不接受"应该可以"。判据分层见 design D-10。

## 1. RED（测试先行，逐组记录失败）

- [x] 1.1 `__tests__/top-spots-contract.test.ts`：读 `contracts/home-ranking.openapi.yaml`，正则抽 `TopSpotItem` properties 与 required（含 `RankedFields` 的 rank/source），与 `content/top-spots.ts` 导出的 `TOP_SPOT_FIELDS`/`TOP_SPOT_REQUIRED` 逐项比对；含一条"故意改一个字段名 → 断言失败"的自检用例（design D-3）
- [x] 1.2 `__tests__/views-label.test.tsx`：格式化边界表 0/999/9876/10000/12999/999999 → `0`/`999`/`9,876`/`1.0万`/`1.2万`/`99.9万`（规格 §3 + 需求 6）
- [x] 1.3 `__tests__/spots-ranking.test.tsx`（RSC 直出）：`await SpotsRanking()` → `renderToStaticMarkup`，**不得套 Suspense**（否则 fallback 无条件输出导致假通过，design D-4）
  - 10 条含 2 条 editorial：10 张卡、徽章位置第 3/第 7、仅这两张有 `推荐`
  - `<ol aria-label="热门景点 Top 10">`、`li` 数、每卡 `<a>` 数恒 1、无未 `aria-hidden` 的 `<svg>`
  - 空数组 → 直出 HTML 为空且无 `top-spots` 容器
  - 500 → 含 280px 骨架且无 `<ol>`；日志前缀与空态可区分
  - 重复 + 非法混合输入 → 渲染合法子集且名次 1..3 连续、`console.warn` 触发
- [x] 1.4 `__tests__/top-spots-bff.test.ts`：`import { GET }` 直调；断言 limit 透传、422 原样透传、`X-Cache` 透传、`cache:'no-store'`；超时用例用**永不 resolve 的 mock fetch + `vi.useFakeTimers()` + `advanceTimersByTime(3000)`**，显式设 `testTimeout`，`afterEach` 还原真实 timers（design D-4 的悬挂坑）
- [x] 1.5 `__tests__/home-anchor.test.tsx`：Hero CTA href 去 `#` === `HOME_ANCHORS.TOP_SPOTS` === 区块/骨架容器 id；并断言 `top-spots` 字面量在 `src` 内仅出现于 `lib/home-anchors.ts`（design D-5）
- [x] 1.6 `__tests__/spot-card.test.tsx`：断点类名与 `sizes` 来自导出常量；`spotDetailHref('88') === '/spots/88'`、空串抛错
- [x] 1.7 `__tests__/top-spots-image-config.test.ts`：`NEXT_IMAGE_HOSTS` 未设 → `remotePatterns` 为空数组；设 `a.example,b.example` → 两条 https pattern（design D-8）
- [x] 1.8 跑 `cd frontend && npx vitest run` 记录整组 RED 的失败摘要（文件名 + 失败原因），写入本文件"验证证据"节

## 2. GREEN（实现）

- [x] 2.1 `lib/home-anchors.ts`：`HOME_ANCHORS` + `homeAnchorHref()`；改 `content/hero.config.ts:78-81` 的 `anchorId` 为常量引用（不动 label/文案，`flag-consistency.test.tsx:72-76` 既有断言 MUST 保持绿）
- [x] 2.2 `content/top-spots.ts`：zod DTO + `TOP_SPOT_FIELDS`/`TOP_SPOT_REQUIRED` + `normalizeTopSpots()` + 断点类名常量 + `spotDetailHref()`；`lib/routes.ts` 增 `SPOT_DETAIL`（不收进 `Route` 联合，design D-12）
- [x] 2.3 `app/api/home/top-spots/route.ts`：沿 `api/hello/route.js` 先例 + `new AbortController()`/`setTimeout(→abort,3000)`/`finally clearTimeout`（禁 `AbortSignal.timeout`）；上游状态与体原样透传、`X-Cache` 透传、失败/超时 502 `{error:'backend unavailable'}`
- [x] 2.4 `components/home/block-skeleton.tsx`：`{blockId, height=280}`，容器带 `id={blockId}`，定高 + shimmer；供 hot-posts 复用
- [x] 2.5 `rank-badge.tsx`（数字 `aria-hidden` + `sr-only`"第 x 名"）、`views-label.tsx`（唯一格式化函数，向下取整）、`recommended-badge.tsx`（sr-only 说明）——三件均 export 供 hot-posts 复用（规格 §6）
- [x] 2.6 `spot-card.tsx`：`Card asChild` 包 `next/link`（整卡单链接，沿用 `ai-scene-cards.tsx:19-24` 模式）、`next/image` 4:3 + `sizes`、cover 三态渐变占位（同尺寸）
- [x] 2.7 `spots-ranking.tsx`：`SectionHeader`（复用既有件，不重建）+ `<ol>` + 规范化 + 空态 `return null` + try/catch 返回骨架；徽章取 `index+1`（design D-7）；两条日志前缀分路
- [x] 2.8 `app/(home)/page.tsx`：把区块置于 `<Suspense fallback={<HomeBlockSkeleton blockId="top-spots"/>}>` 内，位置紧随 Hero（规格 §2）；**不新增 client ErrorBoundary / error.js / loading.js**（design D-1）
- [x] 2.9 `next.config.mjs`：`images.remotePatterns` 由 `NEXT_IMAGE_HOSTS` 生成；配置解析抽为可测函数（1.7 依赖）
- [x] 2.10 跑 `cd frontend && npx vitest run` 至全绿；记录新增用例数与总通过数

## 3. 联调与端到端证据（分层）

- [x] 3.1 空态端到端（默认 dev 态即空）：起后端 + 前端，`curl -s localhost:3000/api/home/top-spots` 断言 `[]`；首页 DOM 断言**不渲染榜单区块**（`/spots/\d+` 卡片 0、`>推荐<` 0）。原写的"HTML 不含 `id="top-spots"`"经实测与 D-5 尾/D-9 冲突（骨架容器 MUST 带该 id 以兜住 Hero 锚点），已按 design 裁决改为此口径，代码未改；证据见「联调与端到端证据」节（验证需求 7 与 D-9）
- [x] 3.2 流式实测（D-2 的待实测项）：以首字节/分块响应或构建产物证据判断 Hero 是否先于榜单 flush；若整页被动态化，记录现象 + 评估是否需显式 PPR，**不预先加实验性配置**；证据写进"验证证据"节
- [x] 3.3 填充态证据（人已批准纳入）：**扩展既有 `scripts/seed_homepage.sql`** 至 10 景点 + 2 条 `home_top_spots` 编辑位（不新造第二份种子），并修其头注释的"幂等"不实表述 + 给 `spot`/`guide`/`posts` 补前置 DELETE；新增 `backend/src/main/resources/application-dev.yml`（`spring.sql.init.mode=always` + `data-locations=optional:file:../scripts/seed_homepage.sql`；生产配置与 Flyway 迁移零改动）；`SPRING_PROFILES_ACTIVE=dev` 起后端，`curl` BFF 断言 10 条、2 条 `source=editorial` 且其 `rank` 等于 `position`、auto 子集按 `views_7d` 倒序、`spot_id` 为字符串，再 curl 首页断言含 10 张卡与 2 处 `推荐`（design D-11；**不得**断"整体单调不增"）。实施中另发现并修掉一处真实不兼容：种子原用 `DATE_SUB/DATE_ADD`，H2 不接受
- [x] 3.4 死链白名单：把 `/spots/` 前缀登记进既有 CI 死链检查的"预期 404"清单（沿 `/assistant`、`/community` 先例；若无该清单则记录为既有缺口，不新建机制）→ 实测仓库无任何 CI，走 fallback 登记为既有缺口（见 4.5）

## 4. 债务登记（backlog，不在本单元做）

- [x] 4.1 `tasks/backlog.md`「前端工程」下登记：三断点截图对比、hover prefetch 网络断言、CLS<0.1、axe 0 violation、flag 双构建矩阵——统一归 `add-frontend-e2e-toolchain`，并注明本单元已为其留好可断言结构（D-10）→ 已以"top-spots 追加判据"追加进既有的 `add-frontend-e2e-toolchain` 条目（沿 ai-entry/feature-nav 先例，不新开条目）
- [x] 4.2 登记消费侧 codegen（`typed-api-client`）落地时**取代** 1.1 的正则镜像测试，并注明本单元是手写类型的过渡偏离（D-3）
- [x] 4.3 登记：`add-homepage-hot-posts` 开工时复用本单元 `HomeBlockSkeleton`/`RankBadge`/`ViewsLabel`/`spotDetailHref` 同源模式（不复制实现），并复用 1.1 的契约镜像测试骨架扩到 `HotPostItem`
- [x] 4.4 不适用（已消解）：3.3 经人批准纳入本单元范围，"填充态端到端证据缺位"这一前提不成立，无需登记；保留本条以留痕，收口时勾销
- [x] 4.5 登记既有缺口（3.4 fallback 的落点）：仓库**没有任何 CI**（无 `.github/workflows`；`scripts/` 仅 `README.md`/`doctor.sh`/`healthcheck.sh`/`seed_homepage.sql`；`tests/` 仅 `unit/test_healthcheck.sh`），故不存在可登记 `/spots/` 前缀的"预期 404"死链白名单。该白名单应随首个 CI 单元一并建，届时把 `/spots/`、`/assistant`、`/community` 一并列入

## 5. 验证与收口

- [x] 5.1 `cd frontend && npx vitest run` 全绿（记录前后用例数）
- [x] 5.2 `make verify`（含后端 101 项）exit 0；本变更 MUST NOT 改动后端任何 Java 代码与 `contracts/home-ranking.openapi.yaml`（改契约即动 SHA 锁）
- [x] 5.3 `npx openspec validate add-homepage-top-spots --strict` valid；`make healthcheck` 0 WARN 0 FAIL 且在途仅本变更
- [x] 5.4 稳态规格自查：本 delta 每条 `### Requirement` 正文 <500 字符（上批 `spec/task` 因 >500 字符吃了 validate WARNING，本批 MUST NOT 复现）
- [x] 5.5 交人逐项批准 git 提交/推送与归档（授权边界：批准方案 ≠ 批准 git 操作）→ 已三问三答并执行，结果见"提交、推送与归档"节

## 验证证据（apply 阶段逐条回填）

### RED（tasks 1.1–1.8）

命令：`cd frontend && npx vitest run`（vitest 5.1.2）→ `Test Files 9 failed | 7 passed (16)`。

新增 7 个文件全部按预期失败（失败原因均为"被测模块不存在"，即测试先于实现）：

| 文件 | 失败原因（首行） |
| --- | --- |
| `top-spots-contract.test.ts` | Failed to resolve import `@/content/top-spots` |
| `views-label.test.tsx` | Failed to resolve import `@/components/home/views-label` |
| `spots-ranking.test.tsx` | Failed to resolve import `@/components/home/spots-ranking` |
| `top-spots-bff.test.ts` | Failed to resolve import `../app/api/home/top-spots/route` |
| `home-anchor.test.tsx` | Failed to resolve import `@/components/home/block-skeleton` |
| `spot-card.test.tsx` | Failed to resolve import `@/components/home/spot-card` |
| `top-spots-image-config.test.ts` | Failed to resolve import `../../next-image-hosts.mjs` |

既有 2 个文件同时变红，均已定位为环境/负载而非本批实现缺陷：

- `flag-consistency.test.tsx`：全量并行时 `Test timed out in 5000ms`；单独复跑 `npx vitest run src/__tests__/flag-consistency.test.tsx src/__tests__/styling.test.mjs` → 该文件 7 passed。归因：新增 7 个 jsdom 文件抢占 CPU（全量 `environment 76%`）。GREEN 后若仍复现，按 D-10 记入 e2e 工具链债务而非改测试。
- `styling.test.mjs`：`npm run build` → `Failed to type check.`。`npx tsc --noEmit` 逐条核对：12 处错误全在新增 7 个测试文件内，其中 10 处为 `TS2307 Cannot find module`（随实现消失）、1 处 `TS7006`（`TOP_SPOT_FIELDS` 缺失致隐式 any，随实现消失）、1 处可选链告警已就地改为 `secondaryCta?.anchorId`。产品代码零类型错误。

### GREEN（tasks 2.1–2.10）

`cd frontend && npx vitest run` → **Test Files 16 passed (16) / Tests 118 passed (118)**（本批新增 7 文件 44 例；改造 1 个既有文件 +1 例）。`npx tsc --noEmit -p tsconfig.json` 零错误。

落地清单（与 tasks 2.1–2.9 对应）：`lib/home-anchors.ts`、`content/top-spots.ts`、`app/api/home/top-spots/route.ts`、`components/home/block-skeleton.tsx`、`rank-badge.tsx`、`views-label.tsx`、`recommended-badge.tsx`、`spot-card.tsx`、`spot-cover.tsx`、`spots-ranking.tsx`、`app/(home)/page.tsx`、`next-image-hosts.mjs` + `next.config.mjs`。

实现期偏离与踩坑（均已落测试或落注释，非口头说明）：

1. `lib/routes.ts` 导出名为 `SPOT_DETAIL_PREFIX`（tasks 2.2 原文写 `SPOT_DETAIL`）。语义即"前缀常量、不进 `Route` 联合"，与 design D-12 一致。
2. **vitest jsdom 替换了 `globalThis.URL`**：`fileURLToPath(new URL(...))`、`readdirSync(url)` 乃至 `fileURLToPath('file:///…')` 均抛 `The URL must be of scheme file`（实测 `.ts/.tsx` 受影响、`.mjs` 不受影响）。故 1.1/1.5 两文件改为手工还原 `import.meta.url` 后用字符串路径走 fs。
3. 契约镜像解析器不能写死缩进：`RankedFields` 是顶层 schema（properties 键 8 空格），`TopSpotItem` 嵌在 `allOf` 内（12 空格）→ 改为按 `properties:` 行实际缩进 +2 推导。
4. 锚点字面量扫描从"文件包含 `top-spots` 子串"收窄为"去注释后出现带引号的 `'top-spots'` 字符串字面量"，并豁免 `app/api/**`（API 路径段由 Next 目录名决定）。原判据会把注释里的变更名与 `'[top-spots] empty'` 日志前缀误判为手抄 id（实测 12 个文件误报）。
5. `vitest.config.mjs` 增加 `testTimeout: 15000`：默认 5000ms 与 `styling.test.mjs` 并行触发的完整 `next build` 抢 CPU 冲突，致 `flag-consistency` 首个动态 import 用例假超时（隔离复跑该文件 7 passed 定位为负载而非缺陷）。只放宽执行预算，未放宽任何断言。

### D-2 待实测项结论：首页由静态预渲染转为动态（tasks 3.2 一并覆盖）

实测证据：`next build` 后 `.next/prerender-manifest.json` 的 `routes` = `["/_global-error","/_not-found","/demo"]`，**不含 `/`**；对照 `/demo`（无取数）仍在列表中且仍产出 `.next/server/app/demo.html`，而 `/` 无 `index.html`。原因：首页树内出现 `cache:'no-store'` 的 async RSC 取数。

处置（按 tasks 3.2 口径，**未**加任何实验性配置）：

- Hero 与下方区块仍在首个响应里服务端直出，榜单区块由 Suspense 分块 flush；断言证据改造为真起 `next start` 抓运行时首页 HTML（`styling.test.mjs`），原三条产物 HTML 断言的意图全部保留且走完整请求链路。
- 新增一条锁定断言：`"/" 不在 prerender-manifest.routes`，并注明"加 PPR 须显式复核此处"——防止未来在未重估 D-2 的情况下静默改回静态或私自开实验开关。
- 影响面：首页 HTML 不可再被 CDN 按静态资源缓存、TTFB 取决于后端往返（BFF 侧有 3s 超时兜底）。是否引入显式 PPR 交人决策，见收口请示。

### 联调与端到端证据（tasks 3.1–3.4）

先记两条影响复现方式的环境事实：

1. **`mvn spring-boot:run` 在本沙箱不可用**：`spring-boot-maven-plugin` 的传递依赖（`commons-logging:1.3.5`、`maven-resolver-util:1.4.1`）本地缺失且无外网（代理 `127.0.0.1:33703` 拒连；加 `-o` 同样失败；`maven-clean-plugin:3.5.0` 报 "present, but unavailable"）。实测有效的等价启动：`mvn -o -B -Dmaven.compiler.verbose=true test-compile` 借 javac 导出真实依赖表 → `java -cp "target/classes:$(cat /tmp/cp.str)" com.example.app.Application [--spring.profiles.active=dev]`（168 jar，版本无重复）。此法已写进 `application-dev.yml` 头注释。
2. **dev server 的 curl 不能当渲染证据**：3000 端口下延迟边界的解析结果以 RSC flight 数据内联（形如 `\"href\":\"/spots/9001\"`），curl 拿到的 DOM 只有骨架。故 3.1/3.3 的首页断言一律走 `next build` + `next start -p 3113` 的 prod 运行时。

**3.1 空态**（无 profile：Flyway 建表后零 INSERT）

- `curl --noproxy '*' -s localhost:8080/api/home/top-spots` → `[]`；`curl --noproxy '*' -s localhost:3113/api/home/top-spots` → `200`，体 `[]`（BFF 透传，含 `x-cache`）。
- prod 首页 DOM：`href="/spots/\d+"` 卡片 **0**、`>推荐<` 徽章 **0**、`aria-busy="true"` 骨架 **1**。
- 偏差与口径修正：`id="top-spots"` 实测出现 **1** 次，位于骨架 `<section id="top-spots" aria-busy="true">…<span class="sr-only">内容加载中</span></section>`，其 Suspense 解析块为 `<div hidden id="S:0"></div>`（确认解析结果确实为空）。这不是缺陷——D-5 尾/D-9 明确要求降级与加载态骨架仍带该 id 以兜住 Hero 锚点。原 3.1 字面断言与 design 裁决冲突，已改为其真实意图（空态不渲染榜单区块，锚点由骨架兜住），**代码保持 design 形态未改**。

**3.2 流式**（补 prod 侧证据，与 D-2 manifest 结论一致）

prod `next start` 首个响应含 `aria-busy="true"`×1 与 `<template id="B:0">`×1（骨架先 flush，Hero 未被榜单绑死）；`curl -N -w` 实测 `ttfb=0.0307s`、`total=0.0704s`，首字节后仍有约 40ms 用于榜单块；最终 DOM 为 10 卡。未引入任何实验性 PPR。

**3.3 填充态**

种子先修一处真实不兼容：原 `DATE_SUB/DATE_ADD(CURRENT_DATE, INTERVAL n DAY)` 被 H2 拒（`Function "date_sub" not found`；H2 2.5.252 即使 `MODE=MySQL` 也不提供该函数），全量改为 H2 原生 `DATEADD('DAY', ±n, CURRENT_DATE)`，并在头注释写明为何也不能用 `CURRENT_DATE ± n`（MySQL 侧月初会得到 `20260100` 这类非法值）。离线证据：`java -cp h2-2.5.252.jar org.h2.tools.RunScript -url "jdbc:h2:mem:t;MODE=MySQL;DATABASE_TO_LOWER=TRUE"` 连跑 V1 迁移 + 种子，零报错。

`--spring.profiles.active=dev` 起后端后，`curl --noproxy '*' localhost:8080/api/home/top-spots`：

| 断言 | 实测 |
| --- | --- |
| 条数 | 10 |
| `spot_id` 全为字符串 | true |
| editorial 项 `(rank, spot_id)` | `[[3,"9003"],[7,"9009"]]`，`rank == position` |
| auto 子集 `views_7d` | `[1500,1300,900,700,520,380,240,0]`，倒序成立 |
| 零浏览景点出榜 | 9010 `views_7d=0` 在榜（LEFT JOIN 口径） |
| 整体单调不增 | **false**（rank7=9009/120 → rank8=9008/380），与 D-11 预告一致，故不断言 |

prod 首页 DOM：`<li>` **10**，卡片顺序 `9001,9002,9003,9004,9005,9006,9009,9007,9008,9010`（编辑位确实打断自然序），`>推荐<` 徽章 **2**。

另记一条非缺陷现象：全新进程首次请求即 `X-Cache: HIT`。原因是同进程内更早一次首页渲染已回源并写回（`RankingScheduler` 是 cron，非启动预热），属预期。

**3.4** 见 4.5：仓库无 CI，走 tasks 给的 fallback，登记既有缺口、不新建机制。

### 验证收口（tasks 5.1–5.4）

- 5.1 `npx vitest run`：**Test Files 16 passed (16) / Tests 118 passed (118)**，36.3s。前基线为 9 文件（RED 前为 9 files / 73 tests，其中 4 skipped）；本变更净增 7 个测试文件、+45 用例。
- 5.2 `make verify`（= lint + typecheck + test）：**exit 0**。后端 `Tests run: 101, Failures: 0, Errors: 0, Skipped: 0` + `BUILD SUCCESS`；前端紧随其后 16 files passed。`lint`/`format` 仍为直通（仓库无 linter，既有口径）。本变更未改任何 Java 代码，`OpenApiContractTest`（契约 SHA-256 快照）保持绿即证明 `contracts/home-ranking.openapi.yaml` 未被触碰。
- 5.3 `npx openspec validate add-homepage-top-spots --strict` → `Change 'add-homepage-top-spots' is valid`（无 WARNING）；`make healthcheck` → `healthcheck: 0 WARN, 0 FAIL`，doctor 16 OK，在途变更仅 `add-homepage-top-spots`（四件套齐备）。
- 5.4 逐条量 Description 段（首个 `#### Scenario` 之前）字符数：11 条 requirement 全部 <500，最大 **398**（`BFF 读接口只做透传并施加 3 秒超时`），其余 180–329。上批 >500 的 WARNING 未复现。

### 环境偏离登记（不影响交付，影响复现）

本沙箱无外网，`mvn spring-boot:run`/`mvn clean` 因插件传递依赖缺失而不可用；改用 `mvn -o compile` + `java -cp` 起后端（详见「联调与端到端证据」节第 1 条）。`make verify`/`make healthcheck`/`openspec validate` 三个闸门均不依赖网络，结果不受影响。真机（有网）复现仍应按 tasks 原文用 `make dev-backend`。

### 提交前工作树快照与一处必须先由人裁决的分支事实

`git status` 实测（提交前，HEAD 为各仓当前值）：

| 仓 | 分支 / HEAD | 本变更涉及 |
| --- | --- | --- |
| 主仓 `my-first-project` | `main` / `cfe8fef` | `M scripts/seed_homepage.sql`、`M tasks/backlog.md`、`?? openspec/changes/add-homepage-top-spots/`、`M backend`/`M frontend`（子模块指针） |
| 子仓 `frontend` | **`feature/homepage-feature-nav` / `b5ad767`** | 6 改（`next.config.mjs`、`src/__tests__/styling.test.mjs`、`src/app/(home)/page.tsx`、`src/content/hero.config.ts`、`src/lib/routes.ts`、`vitest.config.mjs`）+ 18 新（BFF 路由、7 组件、7 测试、`content/top-spots.ts`、`lib/home-anchors.ts`、`next-image-hosts.mjs`） |
| 子仓 `backend` | `main` / `5ca35a4` | 仅 `?? src/main/resources/application-dev.yml`（3.3 授权范围内）；**零 Java 改动** |

**必须先请示的分支事实**：`frontend` 当前不在 `main`，而在 `feature/homepage-feature-nav`（上一单元 add-homepage-feature-nav 的提交 `b5ad767` 尚未并入 `main`，其"三分支合并与远端清理"是人明确暂停的事项）。本变更的 `src/lib/routes.ts`、`src/content/hero.config.ts` 是在该分支版本上改的，**切到 `main` 直接提会丢依赖**。故本单元的提交不能自行决定分支归属，已列为 5.5 的第一项请示。

另：`frontend/AGENTS.md` 是 `next build` 自动生成的 agent 规则文件（首行含 `BEGIN:nextjs-agent-rules` 标记），**不属于本变更**，未纳入提交范围。

### 提交、推送与归档（5.5 人逐项批准后执行）

人的三项答复：前端提交**落在当前 feature 分支**；git 动作=**提交并推送**；归档=**提交完成后归档**。

| 仓 | 分支 | 提交 | 内容 | 推送 |
| --- | --- | --- | --- | --- |
| backend | `main` | `f314881` | 1 新文件 `application-dev.yml` | `local` `bccafef..f314881`（bare 仓此前落后一版，现已对齐） |
| frontend | `feature/homepage-feature-nav` | `01718e2` | 24 files +981/−13（排除生成的 `AGENTS.md`） | `local` **新建分支** `feature/homepage-feature-nav`（该分支此前从未推送） |
| 主仓 | `main` | `5f96315` | change 四件套 + `scripts/seed_homepage.sql` + `tasks/backlog.md` + 两个 gitlink（backend `5ca35a4→f314881`、frontend `b5ad767→01718e2`） | `origin`（GitHub）`cfe8fef..5f96315` |

归档紧随其后（独立一笔）：delta 11 条 ADDED 全量合入 `openspec/specs/homepage-top-spots/spec.md`（去 delta 标题、补 Purpose、`ADDED Requirements`→`Requirements`）；`specs/README.md` 清单追加；`context/architecture.md` post-archive sync（组件表 +1 行、首页首屏那条由"RSC 静态直出"改为动态并补 SpotsRanking/锚点单源/`SPOT_DETAIL_PREFIX`）；`git mv` 入 `openspec/changes/archive/2026-12-13-add-homepage-top-spots/`；proposal 状态行转 archived。

**归档时按实现真值修正的两处规格漂移**（非扩大范围）：① `ROUTES.SPOT_DETAIL` → 实际实现是 `lib/routes.ts` 导出的 `SPOT_DETAIL_PREFIX`（值取 `ROUTES.GUIDES`），delta 写错了符号名；② 去掉稳态规格里残留的"新增"delta 口吻。`/spots/{id}` 404 预期、`spotDetailHref` 空 id 抛错等均与代码逐条核对一致。

**遗留风险提示（须让人知晓）**：主仓 `.gitmodules` 里 frontend 的 URL 指向 GitHub `first_frontend.git`，而本地子仓的远端是 `../../frontend.git`（bare）。本变更前端提交 `01718e2` 目前只存在于本地 bare 仓的 feature 分支，**从 GitHub 克隆主仓的人拿不到该 gitlink 对应对象**——这正是人被暂停的"frontend 三分支合并与远端清理"待办的直接后果，本单元未擅自处理。


