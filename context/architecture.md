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
| 本地启停（dev-up / dev-down） | `scripts/dev-up.sh` + `scripts/dev-down.sh` + `scripts/devrun-common.sh`（状态与日志在 `.run/`） | 前后端并行启停：只终止"记过 PID 且命令行命中项目特征"的进程（`--force` 才按端口反查）+ 输出措辞与退出码一律由端口复核／HTTP 探活事实约束（探测不可用时按"未停止"处理，不宣布成功）+ 选 boot jar 时比对内嵌 `application.yml` 与源码 | `openspec/specs/toolchain/spec.md` |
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
| typed-response-surface（出参类型层） | `backend/` 各业务包的视图/错误持有类（`ai/{AssistantReply,AssistantDisabled,AssistantDisabledException,AssistantApiAdvice}`、`task/{TaskViews,TaskFieldErrors,TaskGone,TaskApiAdvice}`、`ranking/{RankingViews,RankingError,RankingApiAdvice}`）+ `guard/ResponseSurfaceArchitectureTest` | 全仓 HTTP 出参（含三个 `@RestControllerAdvice` 的每个 `@ExceptionHandler`）为具名 record，snake_case 拼写由逐字段 `@JsonProperty` 承载（注解住 `com.fasterxml.jackson.annotation`，`@JsonNaming` 住 `tools.jackson.databind.annotation`——两半包名不一致是已知陷阱）；`Task` 仅领域对象，对外走 `TaskViews.from(Task)` 唯一映射点；改造前后 wire 逐字节等价由 `ranking/RankingWireGoldenTest` 锁住 | `openspec/changes/add-typed-controller-responses/specs/typed-response-surface/spec.md`（delta，待归档合入稳态 spec） |

## 数据/控制流约定

- 后端请求链：`TaskController`（HTTP 视图）→ `TaskService`（用例编排）→ `TaskRules`（领域校验，非法抛 `TaskFieldException`）→ `TaskRepository` 端口（骨架期唯一实现为内存版，ADR-0002）。依赖方向单向，端口不依赖上层。
- 错误响应由 `TaskApiAdvice`（仅 task 包生效）统一转 400/404；demo-api 的 `HelloController` 刻意置于 task 包外，不受 advice 影响。该 advice 三个 `@ExceptionHandler`（400 两处、404 一处）的载荷是两种具名 record：`TaskFieldErrors`（wire `{errors:{字段:消息}}`，键集合天生开放，其 `errors` 组件是守卫组件层的**唯一**在册豁免项）与 `TaskGone`（wire `{error, taskId}`）。`TaskController` 四个出参是 `TaskViews.TaskView` / `TaskViews.TaskListView`（wire `{items:[...]}`），线上级七键键集与 `priority` 取值域 `{LOW,MEDIUM,HIGH}` 由 `TaskViewKeySetTest` 看护，可空性出处指向 `openspec/specs/task/spec.md` 的属性总表而非测试内另立清单。
- AI 助手链路：`AssistantController` → `AssistantService`（`ChatModel` 的 ObjectProvider 探测启用态）。缺省 7 个 `spring.ai.model.*` 全为 `none` → `/api/assistant/ping` 回 503"助手未启用"；启用纯经环境变量（`SPRING_AI_MODEL_CHAT=openai` + `SPRING_AI_OPENAI_API_KEY`）→ 200 模型应答。构建与测试永不触网。`ping` 出参是具名 record `AssistantReply`（wire `{reply}`），未启用态由 `AssistantApiAdvice`（`basePackages = com.example.app.ai`）把 `AssistantDisabledException` 转 503 + `AssistantDisabled`（wire `{error:"助手未启用"}`）。该 advice 只有**一个** handler，覆盖面恰为"未启用 → 503"这一条分支：其它路径的 404、非 GET 的 405、以及 `ChatModel` 已装配但模型调用故障的 500 仍落 Spring 默认五键体，缺口在册 backlog `notice-advice-gap-non-auth-domains`。
- 数据层与榜单链路：`HomeController`（`GET /api/home/top-spots|hot-posts`）/`RecommendAdminController`（`/api/admin/recommend-slots` CRUD）→ `RankingService`/`RecommendAdminService`（用例编排）→ `RankingOverlay.rank`（纯函数覆盖算法：钉位/去重/顺延/截断）→ `RankingQueryRepository`/`RecommendSlotRepository`/`StatsRepository` 端口（唯一实现为 JdbcTemplate 系，ADR-0002 端口模式 + ADR-0007 非 ORM 裁决）→ MySQL 8.0（生产，`SPRING_DATASOURCE_*` env 覆盖）或 H2 `MODE=MySQL`（dev/test 缺省）。schema 由 Flyway 启动期迁移（`db/migration/V1__homepage_aggregation.sql`：两业务表 + 四张最小列占位域表，后者所有权归后续内容/帖子域单元，D-7）。横切件同样收端口：`RankingCache`（进程内 `ConcurrentHashMap` + 300s TTL，单实例假设 A8；端口为 `<T> Optional<List<T>> get(String key, Class<T> type)` / `put(String key, List<?> items)` / `invalidateAll()`——**缓存里放的是视图值对象，不是预序列化 JSON 串**：unchecked 收在 `TtlRankingCache` 一处，读侧对首元素做一次 `type.isInstance` 受检，失配按既有"缓存不可用"语义走 `cache_error` 打点 + 穿透直查，取舍与否决方案见 ADR-0009）、`AlertPort`（结构化日志实现），故障注入即换抛错实现。调度 `RankingScheduler`（`@Scheduled` cron `0 0 2 * * *`，聚合时区 `homepage.aggregation.zone`，回算 T-1..T-8，首失败即中断）。管理端点前置 `AdminAuthFilter`（`/api/admin/**`，`X-Admin-Token`，token 取 `homepage.admin.api-token` 属性、回退 env `ADMIN_API_TOKEN`，皆缺位即 401）。错误响应由 `RankingApiAdvice`（仅 ranking 包生效）统一转 422/404，载荷是具名 record `RankingError`（wire 形状仍 `{error, detail}`；这是该体第一次有确定键序——改造前用 `Map.of`，其迭代序带每 JVM 随机盐）。两读接口出参为 `List<RankingViews.TopSpotItem>` / `List<HotPostItem>`（`spot_id`/`post_id` 按契约是 JSON **字符串**、`last_reply_at` 在视图里取 `String`）；管理端四条出参为 `RankingViews.RecommendSlotView`（十键，组件声明序 = `recommend_slots` 表列序，`id`/`item_id` 按契约是 JSON **数字**——与读端点的字符串口径不对称是契约自有事实，不"理顺"）。
- 榜单契约：`contracts/home-ranking.openapi.yaml` 为两读接口与管理 API 的契约唯一出处（手写入仓，`OpenApiContractTest` 锁 SHA-256 防无评审漂移）；springdoc 自动暴露与 openapi-typescript codegen 归 backlog `typed-api-client`，接线时以本文件为 diff 基准（design D-3 记录在案的过渡偏离）。
- 出参类型层守卫：`backend/src/test/java/com/example/app/guard/ResponseSurfaceArchitectureTest` 常驻扫描全仓 `@RestController` 与 `@RestControllerAdvice` 的每个 handler（按注解脱选 handler，因此包级私有的 handler 也在覆盖面里；并覆写 `isCandidateComponent`，否则带 `@Conditional` 的生产类会被静默淘汰）。判定四步且**顺序承重**：先剥 `ResponseEntity` 与 `Collection`（**不剥 `Map`**）、再依次判 `String`/`Object` 裸载荷、`Map` 载荷、非白名单类型，因此"往白名单加 `String`"或"用豁免清单洗掉一个直接返回 `Map` 的 handler"两条路都走不通；白名单成员必须是 record，且其**组件递归审计**（组件层同查按包白名单、单查 `Object`、只对 `com.example.app.` 前缀内类型递归），防的是"一个白名单 DTO 夹带领域对象或枚举"。两类"放过"刻意分开且不合并：**按包白名单**是永久事实，**`EXEMPT` 移交豁免**是会作废的欠账（现恰一项 `com.example.app.auth.AuthApiAdvice` → 移交 `add-error-request-id`，因该类是包级私有故按全限定名字符串点名）；各有"豁免面恰为这些、不可静默扩大"与"豁免不再咬住任何东西即判红"两条自证用例，组件层另有一条形状级豁免（`TaskFieldErrors#errors`，仅当键与值都恰为 `String` 才放行）。判定返回结构化 `(Class payload, Reason reason)` 并按 `类#方法` 排序，MUST NOT 用违规文本子串比对（auth 侧 `leakMap` 含 `Map` 曾致子串断言假绿）。测试夹具放 `guardfixture` **兄弟包**而非任何被测包子包，外壳类不带方法映射注解故不注册真路由，并有双向 `locationOf()` 断言夹具确实来自 `target/test-classes`。
- 榜单 wire 字节锁（登记事实，不追认历史）：改造前 ranking 响应体**没有整体字面量锁**——够得上整串比较的只有 `HomeRankingHttpTest:220`/`:222`/`:239` 三处，另有零散逐字段断言（足以抓字段改名），但键序、响应 `Content-Type`、`author.nickname` 的 null、`last_reply_at` 的秒位、`tags` 空数组五项此前零覆盖；`OpenApiContractTest` 用 `yaml.contains(...)` 断字段名，对键序与结构同样无感。现由 `ranking/RankingWireGoldenTest`（13 例）逐字节锁住两读接口的 MISS/HIT 两路（同串）与推荐位 POST/GET/PUT/PATCH 四条出参加空列表 `[]`，非确定值仅自增 `id` 与库默认 `updated_at` 两处放开为形态通配，其余每个字符进锁。锁的"非恒绿"由一次键序变异自证（临时调换 `RankingService.topSpots()` 里 `rank` 与 `source` 两个 `put` 的先后 → 三条判红，而既有 37 例全绿）。
- 本地启停控制流：`make dev-up` → `devrun-common.sh` 解析 `.env`／端口优先级并定位状态目录（`$ROOT/.run/`：`backend.pid`/`frontend.pid`/`*.marker`/`state.env`）→ `require_port_free` 端口预检（探测不可用即拒绝启动）→ 选后端启动方式（优先 boot jar，并比对 jar 内嵌 `application.yml` 与源码，不一致只 WARN）→ 拉起进程并写状态。`make dev-down` 反向：按状态记录终止进程 → **三条状态分支一律**走 `port_probe` 复核 → 复核结果同时决定退出码与 pid/marker 去留（空闲才清；仍被占且状态为 stale 时保留句柄并 WARN；无法判定按未停止处理并 FAIL）。**"已全部停止"与 `clear_run_state` 排在端口复核通过之后**是这里的承重不变式——此前"没有 pid 记录"分支直接宣布未在运行并退 0，且清理发生在复核之前，于是把谎报成功洗成幂等。
- 前端请求链：demo 页 `src/app/(home)/demo/page.tsx` → `lib/api.js` → 同源 `/api/*` → Next.js Route Handler 薄 BFF（服务端转发，上游不可达统一 502）→ 后端 :8080。
- 首页首屏：`src/app/(home)/page.tsx`（**服务端动态渲染**——榜单取数使 `/` 退出 `prerender-manifest.routes`，由 homepage-top-spots D-2 实测并加锁定断言；Hero 与其余静态区块仍在首字节直出，榜单块走区块级流式）→ `HeroSection`（`src/components/home/`，背景 next/image `priority`+`fetchPriority` 且品牌渐变恒在底层）+ `AiSceneCards`（6 场景卡区块 `id="ai-scenes"`，整卡单链接携 `?q=` 预置问题，`FEATURES.AI_CHAT=false` 时与 Hero 主 CTA 同步消失）+ `FeatureNav`（三卡功能导航 `id="feature-nav"`，社区/景点攻略/AI 助手声明序直出，AI 卡为 `FEATURES.AI_CHAT` 第三消费方，3-2-1 网格补位）+ `SpotsRanking`（热门景点 Top 10 区块 `id="top-spots"`，async RSC 装在**区块级** `Suspense` 内、fallback 为定高 `HomeBlockSkeleton`（骨架容器仍带该 id 以兜住 Hero 锚点），取数走同源薄 BFF `/api/home/top-spots`，失败或超时降级为骨架、`[]` 整块不渲染且两条路径日志分路）。文案与资源单一来源 `src/content/hero.config.ts`、`src/content/ai-scenes.ts` 与 `src/content/feature-nav.ts` 与 `src/content/top-spots.ts`（均模块加载即 zod parse，非法配置构建/CI 失败；`AI_CTA` 契约由 ai-scenes 拥有、hero.config import 同源）；站内路由与共享参数常量单一来源 `src/lib/routes.ts`（`ROUTES.AI_CHAT=/assistant` + `COMMUNITY=/community` + `GUIDES=/spots` + `AI_QUERY_PARAM=q` + `SPOT_DETAIL_PREFIX`（详情页前缀，D-12 有意不进 `Route` 联合），会话页与社区/攻略页本体未交付，短期 404 属预期）；页内锚点 id 单一来源 `src/lib/home-anchors.ts`（`HOME_ANCHORS.TOP_SPOTS=top-spots`，Hero 次级 CTA 与榜单容器同源，杜绝手抄 id）；特性开关单一来源 `src/lib/features.ts`（`FeatureKey` 含 `ALWAYS` 恒真逃生门）。
- 前端样式管线：主题 token 经 `src/app/globals.css` CSS-first 声明（无 tailwind.config.js），`@tailwindcss/postcss` 在 `npm run build` 编译出 utility CSS；公共 UI 组件源码在 `src/components/ui/`（shadcn CLI 生成、Radix base，本地维护，组合用 `asChild`）。
- 外部依赖：后端 Spring Boot 4.2（webmvc + jdbc + flyway，虚拟线程启用）+ Java 25（release，B2 基线），数据层版本全由 Boot BOM 管理（`spring-boot-starter-flyway`/`flyway-mysql`/`mysql-connector-j`(runtime)/`h2`(runtime)；注意 Boot 4 auto-config 已模块化，仅引 `flyway-core` 不触发迁移）；前端 next 16.5 / react 19 / vitest 5 / tailwindcss 4.3（`@tailwindcss/postcss`）+ shadcn/ui 组件依赖（Radix base）。两端版本各自由 `pom.xml`、`package.json`+lockfile 锁定，互不引用。

## 更新规则

- 新模块归档 → 加一行组件清单 + 必要时补依赖图。
- 本页出现"计划/应该/准备"字样即违规——那是 change 的语言。
