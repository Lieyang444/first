# add-homepage-top-spots

状态：archived（2026-12-13。propose 经人三项批准（先修根 README 再一起提交推送 / 按 tasks 顺序 TDD 实施 / dev-profile 种子纳入本单元）后进入 apply；apply 全绿——vitest 16 files 118/118、`make verify` exit 0（后端 101 项）、`openspec validate --strict` valid、`make healthcheck` 0 WARN 0 FAIL；git 逐项请示得"前端提交落在 `feature/homepage-feature-nav`、三仓提交并推送、提交完成后再归档"，子仓 backend `f314881` / frontend `01718e2` 与主仓 `5f96315` 推送完成后归档）

依赖：`add-homepage-data-aggregation`（已归档，主仓 `440f0f9` + backend `5ca35a4`）——契约 `contracts/home-ranking.openapi.yaml` 已冻结（SHA-256 `a1ca5368…875d`，锁于 `OpenApiContractTest.LOCKED_SHA256`），后端 `GET /api/home/top-spots` 已实现。本变更是其**消费侧第一个单元**，拓扑序上排在 `add-homepage-hot-posts` 之前。

## Why

首页现在只有 Hero、AI 场景卡、功能导航三个静态区块，缺"现在大家都在看什么"的即时答案，也缺首页 → 景点攻略域的主导入口（规格 1.3）。数据侧的七日热度聚合与编辑推荐位覆盖已随 `add-homepage-data-aggregation` 交付并可通过 `GET /api/home/top-spots` 读取，但**没有任何消费方**——即数据能力已就位却零用户价值。本单元把它接出来：首页 `#top-spots` 区块渲染 Top 10 景点卡（名次、封面、名称、近 7 天浏览数、`推荐` 徽章），并接住 Hero 早已预埋的次级 CTA 锚点（`content/hero.config.ts:78-81` 已写 `anchorId: 'top-spots'`，`__tests__/flag-consistency.test.tsx:72-76` 已断言该锚点出现，但目标容器至今不存在——锚点是悬空的）。

## What Changes

新增（全部前端，后端与契约零改动）：

- `components/home/spots-ranking.tsx`：榜单区块（RSC，自取数），容器 `id="top-spots"`。
- `components/home/spot-card.tsx`、`rank-badge.tsx`、`views-label.tsx`、`recommended-badge.tsx`、`block-skeleton.tsx`：榜单卡与其原子件 + 区块定高骨架（后三件按规格 §6 导出供 `add-homepage-hot-posts` 复用）。
- `content/top-spots.ts`：消费侧 DTO（手写类型 + zod 运行时规范化）与断点网格类名单点。
- `app/api/home/top-spots/route.ts`：薄 BFF 透传 + 3s 超时（沿 `app/api/hello/route.js` 先例，新增超时）。
- `lib/home-anchors.ts`：`HOME_ANCHORS` 常量（规格 §6 要求锚点 id 单一来源，与 `routes.ts` 同目录）。
- `lib/routes.ts` 增 `ROUTES.SPOT_DETAIL`（`/spots/[id]`；详情页本体在所有单元之外，短期 404 属预期，沿 `/assistant`、`/community` 先例）。
- `app/(home)/page.tsx` 装配本区块（置于 `Suspense` 内，见 design D-1/D-2）。
- `next.config.mjs` 增 `images.remotePatterns`（env 驱动；现状是完全没有任何 `images` 配置）。
- `backend/src/main/resources/application-dev.yml` + dev 种子 SQL：让本地能取到"10 条含 2 条 editorial"的填充态证据（见 design D-11）。

修改既有文件（各一处，均为收口而非扩散）：

- `content/hero.config.ts`：`anchorId` 字面量 `'top-spots'` 改引用 `HOME_ANCHORS.TOP_SPOTS`。
- `lib/routes.ts`：只增键，既有键与 `Route` 联合不动（`Route` 不收 `SPOT_DETAIL` 的模板串，见 design D-12）。

**不改**：契约 yaml（改契约即动 SHA 锁，须另走变更）、后端任何 Java 代码、`add-homepage-hot-posts`（复用件在此建、在彼消费）。

## Impact

- **受影响规格**：新增 capability `homepage-top-spots`（本变更归档时产生）；不修改任何既有稳态规格（`homepage-hero` 的锚点契约只是从"字面量"变"常量引用"，可观测行为不变）。
- **受影响代码**：`frontend/src/` 下 6 新建 + 3 修改；`next.config.mjs`；`backend/src/main/resources/` 下 dev-profile 两处新增（不触生产配置、不触 Flyway 迁移）。
- **新增依赖**：**零**（规格 §7 提到的 MSW 不引入，理由见 design D-4）。
- **验收分层**：功能/契约/结构类判据由 vitest + 本地 curl 覆盖；Playwright 截图对比、axe 扫描、CLS 与 hover prefetch 四类判据移交既有 backlog `add-frontend-e2e-toolchain`（沿 hero/ai-entry/feature-nav 先例，见 design D-10）。
- **风险**：本区块是首页第一个运行期取数区块，取数形态一旦放错位置（未包 `Suspense`）会**拖累整页**——包括 Hero 的 LCP。这是本变更唯一真正的设计风险，design D-1/D-2 专门裁决。
