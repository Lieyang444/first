# Backlog

未排期工作项。格式：`- [ ] <一句话> （来源/备注）`。升级为 change 时移入 `openspec/changes/`，此处删除并注明 id。

## 骨架自身

- [x] `add-health-check`：已 apply 并归档（2026-12-12，12/12；规格见 `openspec/specs/health-check/`，归档 `archive/2026-12-12-add-health-check/`）
- [x] `set-up-toolchain`：已 apply 并归档（2026-12-12，规格见 `openspec/specs/toolchain|demo-api/`，归档 `archive/2026-12-12-set-up-toolchain/`）
- [ ] `add-ci-pipeline`：远端跑 make verify + doctor；主干保护与 PR 模板（护栏的机器强制层）
- [ ] `link-skills-to-tools`：按 superpowers/README.md 建立 .agents/skills 软链并按所用工具验证自动触发
- [ ] `add-agent-instructions-per-tool`：若使用需要专有入口文件的工具（如 .cursor/rules、CLAUDE.md），生成薄壳文件一行指向 AGENTS.md，避免多入口漂移

## 目标技术栈对齐（TECH_SELECTION.md 欠账）

- [ ] `frontend-typescript-strict`：把存量 `.js/.jsx` 逐个迁入 `.ts/.tsx`（TECH_SELECTION F1 要求"TypeScript 严格模式"；strict + allowJs + checkJs:false 的 tsconfig 底座已由 frontend-styling-stack 落地，2026-12-13，ADR-0006，剩余为存量文件迁移；见 migrate-frontend-to-nextjs design D-5）
- [ ] `typed-api-client`：后端接 springdoc-openapi 出契约，CI 用 openapi-typescript 生成客户端替换 `frontend/src/lib/api.js` 手写 fetch（TECH_SELECTION F4/C2；migrate-frontend-to-nextjs Out of Scope 移交项）。add-homepage-data-aggregation 追加口径（勿重复登记）：契约事实源现为 `contracts/home-ranking.openapi.yaml`（手写入仓 + `OpenApiContractTest` SHA-256 快照锁定，design D-3 记录的过渡偏离），springdoc 接线后须以该 yaml 为基准做 diff 收敛，diff 非空即需在 change 内说明并同步更新锁哈希。top-spots 追加口径（由 add-homepage-top-spots 移交，勿重复登记）：codegen 落地时**取代** `frontend/src/__tests__/top-spots-contract.test.ts` 的正则镜像测试（该测试是手写 zod 类型的过渡偏离，design D-3），替换后 MUST 保留"契约变更未同步前端类型即失败"这一失效方向，并同步删除镜像解析器（勿留双轨）

## 前端工程（add-homepage-hero 移交项）

- [ ] `add-frontend-e2e-toolchain`：浏览器级验收工具链（Playwright 375/768/1366 截图对比/禁 JS/锚点/prefetch/触达区域、axe、Lighthouse LCP/CLS 报告、Storybook 演示页）+ Makefile target 与 CI 接线；判据见 `openspec/homepage/homepage-hero.md` §4 未覆盖项（design D-3 分层）；hero 交付后启动，服务对象就位后选型（由 add-homepage-hero 显式移交，勿重复登记）。ai-entry 追加判据（由 add-homepage-ai-entry 移交，勿重复登记）：375 单列 6 卡全可触达/768 两列/1366 三列截图无溢出、axe 0 violation、`#ai-scenes` 区块零网络请求、`FEATURES.AI_CHAT=false` 双构建产物中区块与 Hero 主 CTA 同时消失（flag 双构建矩阵，vitest 层仅覆盖渲染一致性）、hydration 无 mismatch 告警；feature-nav 追加判据（由 add-homepage-feature-nav 移交，勿重复登记）：三卡 hover 时 prefetch 仅对可见卡发一次路由请求、点击目标 tap≥44px、3 卡/2 卡（AI_CHAT=false）/1 卡三档 375/768/1366 截图验证 3-2-1 补位（末位 md 通栏、单卡不左孤）、axe `#feature-nav` 0 violation、`/community` `/spots` `/assistant` 三卡死链 crawl（目标页未交付期允许 404 但须与 D-1 预期清单一致）、新标签打开 /assistant 无 query 泄漏；top-spots 追加判据（由 add-homepage-top-spots 移交，勿重复登记）：375/768/1366 三档榜单截图对比（10 卡不溢出、`--card-gap` 不错列）、榜单区块 hover 无 prefetch 请求（卡片是普通 `<a>`，不该被预取放大）、CLS<0.1（骨架 280px 与真实卡高度差是主要风险源）、axe `#top-spots` 0 violation、`flag-consistency` 之外的降级双态（后端 5xx→骨架不塌版、`[]`→区块整体消失且 Hero 锚点退化可观测）。本单元已为其留好可断言结构（D-10：`aria-busy` 骨架、`<ol aria-label="热门景点 Top 10">`、`#top-spots` 容器 id、徽章/浏览数同源组件）。同一 CI 单元 MUST 一并建"预期 404"死链白名单并把 `/spots/`（详情域未交付）、`/assistant`、`/community` 列入——本单元实测仓库当前**无任何 CI**（无 `.github/workflows`，`tests/` 仅 `unit/test_healthcheck.sh`），故无处可登记（来源：tasks 3.4/4.5 fallback）。site-chrome 追加判据（由 add-homepage-site-chrome 移交，勿重复登记）：顶栏静止/滚动两态背景 opacity 与白底占位页上的对比度达 AA（本单元只人工抽查，未做自动对比度计算）、四锚点滚动落点 = 顶栏高 + 8px 且 CLS<0.1、汉堡与抽屉内链接 tap≥44px、Escape 关抽屉且焦点回按钮的键盘走查、`prefers-reduced-motion: reduce` 下 `fx-*` 全部退为静态（本单元只靠层叠顺序实现，无自动断言）、JS 禁用时渐显区块内容仍完整可见（渐进增强断言只在 vitest 层做了 SSR 直出，浏览器层未验）、页脚外链 `rel` 与 `target` crawl 校验（来源：本单元 tasks 4.2，实测为 4 个渲染期缺陷的手工 + DevTools 定向验证）；spot-covers 追加判据（由 add-homepage-spot-covers 移交，勿重复登记）：产物层注入必然失败的 `cover_url` 样本并断言该卡 `data-cover` 由 `ok` 改判 `error` 且占位与真图同尺寸（本单元种子八张全部可达，`0×error` 是正确结果而非漏测，失败态此前只有 `spot-cover.test.tsx` 的 vitest 层覆盖）、三档断点下封面实拍对比（含 `md:w-auto` 回归：栅格档列宽与卡实宽一致、列间隙为正）、首屏封面 LCP 与骨架 280px→真图高度差的 CLS、`Accept` 三态（avif/webp/无）响应 `Content-Type` 断言——本单元这些全部是 `curl --noproxy '*'` + CDP 人工实测，无处进 CI

- [ ] `add-homepage-hot-posts`（开工时）：复用 add-homepage-top-spots 已交付的同源模式而**不复制实现**——`HomeBlockSkeleton`（区块级 Suspense 骨架，容器带锚点 id）、`RankBadge`（显示取 `index+1`）、`ViewsLabel`（浏览数格式化）、`spotDetailHref` 式的"路由前缀常量 + 构造函数"（`lib/routes.ts`，不进 `Route` 联合以免把未交付路由当已存在）；并复用 `top-spots-contract.test.ts` 的契约镜像测试骨架扩到 `HotPostItem`（同一 yaml 事实源、同一 SHA 锁，勿另起解析器）。BFF 侧沿用 3s `AbortController` 超时 + `fetch-failed`/`empty` 分路日志前缀（来源：add-homepage-top-spots design D-4/D-5/D-7/D-12、tasks 4.3）

- [ ] `add-spot-cover-alt-dedup`：整卡单链接内地名被读屏读两遍——一次来自封面 `alt`，一次来自卡面标题 `StaticText`。CDP `Accessibility.getPartialAXTree` 实测第 3 张卡链接的可访问名为 `断桥 Rank 3 Editor's pick , hand-picked by our editors, not an algorithmic rank 断桥 1,100 views`（`next build` + `next start` 产物，390px 与桌面两态一致）。现状是**已批准的取舍**：`spot-card.tsx` 的可见标题与 `alt` 同读 `spotDisplayName(item)` 单点，解决的是「标题英文、alt 中文」的读屏漂移，重复读取是它的已知代价，不是缺陷。候选修法两条，各自都有代价，须单独裁决：(a) 封面 `alt=""` 按装饰性处理（链接文本已含地名，符合 W3C 口径），代价是「有图态」与「cover_url 为 null 的占位态」读屏输出完全一致，丢失「这里本应有一张示意图」的信息；(b) `alt` 改为描述性文案（如 `断桥 · 抽象示意图`），信息量更足但地名仍出现两次，重复未消除。解锁前提：`add-frontend-e2e-toolchain` 的 axe 断言就位后，可用机器判据替代本次的人工 AX 抽查（来源：add-homepage-spot-covers 实测记录）。同一条 AX 树还顺带暴露 `RecommendedBadge` 的视觉隐藏长文案在链接名里以逗号开头（`…Editor's pick , hand-picked by…`），读起来像断句错误，属该徽章既有实现，一并在此收敛

- [x] ~~`add-dev-env-image-allowlist-guard`~~：**已由 add-homepage-spot-covers 消解**（2026-12-14）。该条的前提是「封面走外部域名且 `NEXT_IMAGE_HOSTS` 未设」；本次把 seed 的 `cover_url` 从 `images.example.com` 改为站内相对路径 `/media/spots/*.webp`，相对路径不查 `remotePatterns`，故 dev 全屏 Runtime Error 在默认配置下不再可达，`.env.local.example` 里 `NEXT_IMAGE_HOSTS` 也已改为留空并注明「当前形态不需要」。守卫本身不必再造

## 后端数据与运维（add-homepage-data-aggregation 移交项）
- [ ] `add-mysql-integration-matrix`：真 MySQL 8.0 集成测试矩阵（Testcontainers 跑 V1 迁移 + 榜单/聚合关键用例），替换当前"H2 `MODE=MySQL` 单侧验证 + 同一套脚本双向可执行"的约定，专捕方言分歧（`ON UPDATE`、`GROUP BY` 非确定序、`LIMIT`/分页语义、字符集与排序规则）。本单元刻意不引 Testcontainers（design D-9 测试栈纪律）；启动信号：MySQL 与 H2 跑出任一实测分歧，或生产环境首次上线（来源：design D-1/D-10、ADR-0007 代价一）
- [ ] `add-observability-baseline`：接 actuator + micrometer，把 `AlertPort` 的三个打点（`taskFailed`/`cacheError`/`dirtySlot`）从结构化日志升为指标 + 告警规则，并把"聚合连续失败 2 日"的计数从进程内存改为可持久状态（现重启清零）。降级依据与可验证性口径见 design D-5（规格 §3 告警两条 THEN 现落为"打点日志存在"断言）（来源：design D-5/D-10）
- [ ] `add-recommend-slot-admin-ui`：推荐位运营后台（`/api/admin/recommend-slots` 的增改停用 + 生效时间窗编辑），当前只有 JSON API 与 `X-Admin-Token` fail-closed 过滤器，无界面；含 B4 Spring Security 落地（会话/角色/CSRF）后把 `AdminAuthFilter` 挂到正式鉴权链下（design D-6：本单元只锁语义，实现可替换）（来源：design D-6、规格 §5 运营场景）
- [ ] `add-rank-perf-and-multi-instance-cache`：P99<200ms 压测 + 多实例缓存语义（解除单实例假设 A8：`RankingCache` 换 Redis 实现、`@Scheduled` 加 ShedLock 或选主、Flyway 集中执行）。本单元仅交付结构性断言"缓存命中路径不发 DB 查询"替代数值判据（design D-4/D-10）；触发条件：出现多实例部署或压测需求

## 想法池（未成形，进不了上表）

- 为 openspec 归档动作写一键脚本（archive-change.sh：合并 delta + 移目录 + 更新 architecture.md 提醒）
- 技能行为冒烟测试脚本化（writing-skills 的行为测试第 2 步自动化）
