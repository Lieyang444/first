# architecture.md — 架构总览（活文档）

> 只描述**已实现**的系统形态；在途设计放 `openspec/changes/<id>/design.md`。每次变更归档时同步更新本页。

## 系统形态

产品代码位于 `frontend/`、`backend/` 两个子模块；根仓自身仍是 bash 工具链 + 文档状态机：

```text
AGENTS.md ──读取──▶ AI 编码工具（外部）
    │
    ├─▶ Makefile ──调用──▶ scripts/*（doctor.sh、healthcheck.sh）
    ├─▶ frontend/ 子模块（Next.js SPA，/api 薄 BFF）──HTTP──▶ backend/ 子模块（Spring Boot :8080）
    ├─▶ openspec/（纯文档状态机：changes → specs → archive）
    ├─▶ superpowers/skills/（流程文档，由工具加载或路由表引用）
    └─▶ context/、tasks/（读写文档状态）
```

## 组件清单

| 组件 | 位置 | 职责 | 对应规格 |
| --- | --- | --- | --- |
| doctor | `scripts/doctor.sh` | 骨架完整性体检 | 未成文（骨架自检，不入 capability） |
| 命令面 | `Makefile` | 所有操作的唯一入口 | `harness/commands.md` |
| health-check | `scripts/healthcheck.sh` | 一键健康探针（开工前固定闸门） | `openspec/specs/health-check/spec.md` |
| task 业务 | `backend/` `com.example.app.task` 包 | 任务 CRUD 与领域校验 | `openspec/specs/task/spec.md` |
| demo-api | backend `HelloController` + frontend 页面/BFF | 前后端链路探活 | `openspec/specs/demo-api/spec.md` |
| 前端 | `frontend/` 子模块 | Next.js App Router 页面 + 同源薄 BFF | `openspec/specs/toolchain/spec.md` 相关条款 |
| styling（前端样式栈） | `frontend/` 子模块 `src/app/globals.css` + `src/components/ui/` | Tailwind v4 CSS-first 编译管线 + shadcn/ui（Radix base）组件源码本地维护 | `openspec/specs/styling/spec.md` |
| ai-assistant | backend `com.example.app.ai` 包 | Spring AI 2.1 标准装配 + 助手探活（启用 200 / 未启用 503 可区分） | `openspec/specs/ai-assistant/spec.md` |
| homepage-hero（首页 Hero） | `frontend/` 子模块 `src/components/home/` + `src/content/hero.config.ts` + `src/lib/routes.ts` | 首页首屏 RSC 静态直出：文案/资源构建期常量（zod 校验）+ 渐变兜底背景 + 主 CTA/次级锚点 | `openspec/specs/homepage-hero/spec.md` |
| homepage-ai-entry（AI 入口） | `frontend/` 子模块 `src/components/home/ai-scene-cards.tsx` + `src/content/ai-scenes.ts` + `src/lib/features.ts` | 6 场景卡区块（?q= 预置问题透传，2048 字节 zod 守卫）+ `AI_CTA` 契约单一来源（Hero import 同源）+ `FEATURES.AI_CHAT` 双消费方同开关 | `openspec/specs/homepage-ai-entry/spec.md` |
| homepage-data-aggregation（榜单数据层） | `backend/` `com.example.app.ranking` 包 + `backend/src/main/resources/db/migration/` + `contracts/home-ranking.openapi.yaml` | 日聚合任务（cron 02:00，可注入时钟）+ 两榜读接口 + 推荐位管理 CRUD：Flyway V1 建表、JdbcTemplate 仓储端口、进程内 TTL 缓存、`X-Admin-Token` fail-closed 过滤器 | `openspec/specs/homepage-data-aggregation/spec.md` |
| homepage-feature-nav（功能导航） | `frontend/` 子模块 `src/components/home/feature-nav.tsx` + `src/content/feature-nav.ts` | 三卡功能导航区块（声明序即渲染序，zod 构建期契约 + `visibleNavCards`/`gridItemClass` 纯函数，3-2-1 网格补位）+ AI 卡为 `FEATURES.AI_CHAT` 第三消费方；`ROUTES` 新增 `/community` `/spots`（目标页未交付 404 属预期） | `openspec/specs/homepage-feature-nav/spec.md` |
| homepage-top-spots（热门景点榜） | `frontend/` 子模块 `src/components/home/{spots-ranking,spot-card,spot-cover,rank-badge,recommended-badge,views-label,block-skeleton}.tsx` + `src/content/top-spots.ts` + `src/lib/home-anchors.ts` + `src/app/api/home/top-spots/route.ts` | 首页第一个真实取数区块：薄 BFF 透传（3s `AbortController` 超时、`x-cache` 透传、不改写响应）+ 区块级 `Suspense`（fallback 定高骨架）+ zod 防御性规范化 + 图片域名白名单由 `NEXT_IMAGE_HOSTS` 驱动；后端返回 `[]` 时整块不渲染。**副作用：首页由静态预渲染转为动态** | `openspec/specs/homepage-top-spots/spec.md` |

## 数据/控制流约定

- 后端请求链：`TaskController`（HTTP 视图）→ `TaskService`（用例编排）→ `TaskRules`（领域校验，非法抛 `TaskFieldException`）→ `TaskRepository` 端口（骨架期唯一实现为内存版，ADR-0002）。依赖方向单向，端口不依赖上层。
- 错误响应由 `TaskApiAdvice`（仅 task 包生效）统一转 400/404；demo-api 的 `HelloController` 刻意置于 task 包外，不受 advice 影响。
- AI 助手链路：`AssistantController` → `AssistantService`（`ChatModel` 的 ObjectProvider 探测启用态）。缺省 7 个 `spring.ai.model.*` 全为 `none` → `/api/assistant/ping` 回 503"助手未启用"；启用纯经环境变量（`SPRING_AI_MODEL_CHAT=openai` + `SPRING_AI_OPENAI_API_KEY`）→ 200 模型应答。构建与测试永不触网。
- 数据层与榜单链路：`HomeController`（`GET /api/home/top-spots|hot-posts`）/`RecommendAdminController`（`/api/admin/recommend-slots` CRUD）→ `RankingService`/`RecommendAdminService`（用例编排）→ `RankingOverlay.rank`（纯函数覆盖算法：钉位/去重/顺延/截断）→ `RankingQueryRepository`/`RecommendSlotRepository`/`StatsRepository` 端口（唯一实现为 JdbcTemplate 系，ADR-0002 端口模式 + ADR-0007 非 ORM 裁决）→ MySQL 8.0（生产，`SPRING_DATASOURCE_*` env 覆盖）或 H2 `MODE=MySQL`（dev/test 缺省）。schema 由 Flyway 启动期迁移（`db/migration/V1__homepage_aggregation.sql`：两业务表 + 四张最小列占位域表，后者所有权归后续内容/帖子域单元，D-7）。横切件同样收端口：`RankingCache`（进程内 `ConcurrentHashMap` + 300s TTL，单实例假设 A8）、`AlertPort`（结构化日志实现），故障注入即换抛错实现。调度 `RankingScheduler`（`@Scheduled` cron `0 0 2 * * *`，聚合时区 `homepage.aggregation.zone`，回算 T-1..T-8，首失败即中断）。管理端点前置 `AdminAuthFilter`（`/api/admin/**`，`X-Admin-Token`，token 取 `homepage.admin.api-token` 属性、回退 env `ADMIN_API_TOKEN`，皆缺位即 401）。错误响应由 `RankingApiAdvice`（仅 ranking 包生效）统一转 422/404，形状 `{error, detail}`。
- 榜单契约：`contracts/home-ranking.openapi.yaml` 为两读接口与管理 API 的契约唯一出处（手写入仓，`OpenApiContractTest` 锁 SHA-256 防无评审漂移）；springdoc 自动暴露与 openapi-typescript codegen 归 backlog `typed-api-client`，接线时以本文件为 diff 基准（design D-3 记录在案的过渡偏离）。
- 前端请求链：demo 页 `src/app/(home)/demo/page.tsx` → `lib/api.js` → 同源 `/api/*` → Next.js Route Handler 薄 BFF（服务端转发，上游不可达统一 502）→ 后端 :8080。
- 首页首屏：`src/app/(home)/page.tsx`（**服务端动态渲染**——榜单取数使 `/` 退出 `prerender-manifest.routes`，由 homepage-top-spots D-2 实测并加锁定断言；Hero 与其余静态区块仍在首字节直出，榜单块走区块级流式）→ `HeroSection`（`src/components/home/`，背景 next/image `priority`+`fetchPriority` 且品牌渐变恒在底层）+ `AiSceneCards`（6 场景卡区块 `id="ai-scenes"`，整卡单链接携 `?q=` 预置问题，`FEATURES.AI_CHAT=false` 时与 Hero 主 CTA 同步消失）+ `FeatureNav`（三卡功能导航 `id="feature-nav"`，社区/景点攻略/AI 助手声明序直出，AI 卡为 `FEATURES.AI_CHAT` 第三消费方，3-2-1 网格补位）+ `SpotsRanking`（热门景点 Top 10 区块 `id="top-spots"`，async RSC 装在**区块级** `Suspense` 内、fallback 为定高 `HomeBlockSkeleton`（骨架容器仍带该 id 以兜住 Hero 锚点），取数走同源薄 BFF `/api/home/top-spots`，失败或超时降级为骨架、`[]` 整块不渲染且两条路径日志分路）。文案与资源单一来源 `src/content/hero.config.ts`、`src/content/ai-scenes.ts` 与 `src/content/feature-nav.ts` 与 `src/content/top-spots.ts`（均模块加载即 zod parse，非法配置构建/CI 失败；`AI_CTA` 契约由 ai-scenes 拥有、hero.config import 同源）；站内路由与共享参数常量单一来源 `src/lib/routes.ts`（`ROUTES.AI_CHAT=/assistant` + `COMMUNITY=/community` + `GUIDES=/spots` + `AI_QUERY_PARAM=q` + `SPOT_DETAIL_PREFIX`（详情页前缀，D-12 有意不进 `Route` 联合），会话页与社区/攻略页本体未交付，短期 404 属预期）；页内锚点 id 单一来源 `src/lib/home-anchors.ts`（`HOME_ANCHORS.TOP_SPOTS=top-spots`，Hero 次级 CTA 与榜单容器同源，杜绝手抄 id）；特性开关单一来源 `src/lib/features.ts`（`FeatureKey` 含 `ALWAYS` 恒真逃生门）。
- 前端样式管线：主题 token 经 `src/app/globals.css` CSS-first 声明（无 tailwind.config.js），`@tailwindcss/postcss` 在 `npm run build` 编译出 utility CSS；公共 UI 组件源码在 `src/components/ui/`（shadcn CLI 生成、Radix base，本地维护，组合用 `asChild`）。
- 外部依赖：后端 Spring Boot 4.2（webmvc + jdbc + flyway，虚拟线程启用）+ Java 25（release，B2 基线），数据层版本全由 Boot BOM 管理（`spring-boot-starter-flyway`/`flyway-mysql`/`mysql-connector-j`(runtime)/`h2`(runtime)；注意 Boot 4 auto-config 已模块化，仅引 `flyway-core` 不触发迁移）；前端 next 16.5 / react 19 / vitest 5 / tailwindcss 4.3（`@tailwindcss/postcss`）+ shadcn/ui 组件依赖（Radix base）。两端版本各自由 `pom.xml`、`package.json`+lockfile 锁定，互不引用。

## 更新规则

- 新模块归档 → 加一行组件清单 + 必要时补依赖图。
- 本页出现"计划/应该/准备"字样即违规——那是 change 的语言。
