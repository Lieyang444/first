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
- [ ] `typed-api-client`：后端接 springdoc-openapi 出契约，CI 用 openapi-typescript 生成客户端替换 `frontend/src/lib/api.js` 手写 fetch（TECH_SELECTION F4/C2；migrate-frontend-to-nextjs Out of Scope 移交项）。add-homepage-data-aggregation 追加口径（勿重复登记）：契约事实源现为 `contracts/home-ranking.openapi.yaml`（手写入仓 + `OpenApiContractTest` SHA-256 快照锁定，design D-3 记录的过渡偏离），springdoc 接线后须以该 yaml 为基准做 diff 收敛，diff 非空即需在 change 内说明并同步更新锁哈希

## 前端工程（add-homepage-hero 移交项）

- [ ] `add-frontend-e2e-toolchain`：浏览器级验收工具链（Playwright 375/768/1366 截图对比/禁 JS/锚点/prefetch/触达区域、axe、Lighthouse LCP/CLS 报告、Storybook 演示页）+ Makefile target 与 CI 接线；判据见 `openspec/homepage/homepage-hero.md` §4 未覆盖项（design D-3 分层）；hero 交付后启动，服务对象就位后选型（由 add-homepage-hero 显式移交，勿重复登记）。ai-entry 追加判据（由 add-homepage-ai-entry 移交，勿重复登记）：375 单列 6 卡全可触达/768 两列/1366 三列截图无溢出、axe 0 violation、`#ai-scenes` 区块零网络请求、`FEATURES.AI_CHAT=false` 双构建产物中区块与 Hero 主 CTA 同时消失（flag 双构建矩阵，vitest 层仅覆盖渲染一致性）、hydration 无 mismatch 告警；feature-nav 追加判据（由 add-homepage-feature-nav 移交，勿重复登记）：三卡 hover 时 prefetch 仅对可见卡发一次路由请求、点击目标 tap≥44px、3 卡/2 卡（AI_CHAT=false）/1 卡三档 375/768/1366 截图验证 3-2-1 补位（末位 md 通栏、单卡不左孤）、axe `#feature-nav` 0 violation、`/community` `/spots` `/assistant` 三卡死链 crawl（目标页未交付期允许 404 但须与 D-1 预期清单一致）、新标签打开 /assistant 无 query 泄漏

## 后端数据与运维（add-homepage-data-aggregation 移交项）

- [ ] `add-mysql-integration-matrix`：真 MySQL 8.0 集成测试矩阵（Testcontainers 跑 V1 迁移 + 榜单/聚合关键用例），替换当前"H2 `MODE=MySQL` 单侧验证 + 同一套脚本双向可执行"的约定，专捕方言分歧（`ON UPDATE`、`GROUP BY` 非确定序、`LIMIT`/分页语义、字符集与排序规则）。本单元刻意不引 Testcontainers（design D-9 测试栈纪律）；启动信号：MySQL 与 H2 跑出任一实测分歧，或生产环境首次上线（来源：design D-1/D-10、ADR-0007 代价一）
- [ ] `add-observability-baseline`：接 actuator + micrometer，把 `AlertPort` 的三个打点（`taskFailed`/`cacheError`/`dirtySlot`）从结构化日志升为指标 + 告警规则，并把"聚合连续失败 2 日"的计数从进程内存改为可持久状态（现重启清零）。降级依据与可验证性口径见 design D-5（规格 §3 告警两条 THEN 现落为"打点日志存在"断言）（来源：design D-5/D-10）
- [ ] `add-recommend-slot-admin-ui`：推荐位运营后台（`/api/admin/recommend-slots` 的增改停用 + 生效时间窗编辑），当前只有 JSON API 与 `X-Admin-Token` fail-closed 过滤器，无界面；含 B4 Spring Security 落地（会话/角色/CSRF）后把 `AdminAuthFilter` 挂到正式鉴权链下（design D-6：本单元只锁语义，实现可替换）（来源：design D-6、规格 §5 运营场景）
- [ ] `add-rank-perf-and-multi-instance-cache`：P99<200ms 压测 + 多实例缓存语义（解除单实例假设 A8：`RankingCache` 换 Redis 实现、`@Scheduled` 加 ShedLock 或选主、Flyway 集中执行）。本单元仅交付结构性断言"缓存命中路径不发 DB 查询"替代数值判据（design D-4/D-10）；触发条件：出现多实例部署或压测需求

## 想法池（未成形，进不了上表）

- 为 openspec 归档动作写一键脚本（archive-change.sh：合并 delta + 移目录 + 更新 architecture.md 提醒）
- 技能行为冒烟测试脚本化（writing-skills 的行为测试第 2 步自动化）
