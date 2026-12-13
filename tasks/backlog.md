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
- [ ] `typed-api-client`：后端接 springdoc-openapi 出契约，CI 用 openapi-typescript 生成客户端替换 `frontend/src/lib/api.js` 手写 fetch（TECH_SELECTION F4/C2；migrate-frontend-to-nextjs Out of Scope 移交项）

## 前端工程（add-homepage-hero 移交项）

- [ ] `add-frontend-e2e-toolchain`：浏览器级验收工具链（Playwright 375/768/1366 截图对比/禁 JS/锚点/prefetch/触达区域、axe、Lighthouse LCP/CLS 报告、Storybook 演示页）+ Makefile target 与 CI 接线；判据见 `openspec/homepage/homepage-hero.md` §4 未覆盖项（design D-3 分层）；hero 交付后启动，服务对象就位后选型（由 add-homepage-hero 显式移交，勿重复登记）。ai-entry 追加判据（由 add-homepage-ai-entry 移交，勿重复登记）：375 单列 6 卡全可触达/768 两列/1366 三列截图无溢出、axe 0 violation、`#ai-scenes` 区块零网络请求、`FEATURES.AI_CHAT=false` 双构建产物中区块与 Hero 主 CTA 同时消失（flag 双构建矩阵，vitest 层仅覆盖渲染一致性）、hydration 无 mismatch 告警；feature-nav 追加判据（由 add-homepage-feature-nav 移交，勿重复登记）：三卡 hover 时 prefetch 仅对可见卡发一次路由请求、点击目标 tap≥44px、3 卡/2 卡（AI_CHAT=false）/1 卡三档 375/768/1366 截图验证 3-2-1 补位（末位 md 通栏、单卡不左孤）、axe `#feature-nav` 0 violation、`/community` `/spots` `/assistant` 三卡死链 crawl（目标页未交付期允许 404 但须与 D-1 预期清单一致）、新标签打开 /assistant 无 query 泄漏

## 想法池（未成形，进不了上表）

- 为 openspec 归档动作写一键脚本（archive-change.sh：合并 delta + 移目录 + 更新 architecture.md 提醒）
- 技能行为冒烟测试脚本化（writing-skills 的行为测试第 2 步自动化）
