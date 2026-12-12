# 0004 - 用 Next.js 一次性重写前端并以薄 BFF 承接 /api

- 状态：accepted
- 日期：2026-12-12
- 关联：openspec/changes/archive/2026-12-12-migrate-frontend-to-nextjs/（design.md D-1/D-2）；工作区 `research_report_vue_to_nextjs_migration.md`

## 背景

TECH_SELECTION.md 把产品前端钉死在 Next.js ≥16.5.1 App Router（F1）并禁止 Vue/Nuxt（F2），而骨架前端是 Vue 3.5 + Vite 8。改造本仓库须记 ADR（该文件第 0 节）。约束条件：前端仅 1 页 4 文件（约 70 行），无路由/状态库/样式，是重写成本最低的时刻；截至 2026-12 不存在可用的 Vue-in-Next 运行时方案（`next-vue` 为 2019 年停更占位包、`@next-vue/plugin-vue` registry 404），"渐进共存"路线在技术上不成立，且用户明确指令"薄 BFF + 一次性切换"。

## 决策

我们决定把 `frontend/` 一次性全量重写为 Next.js 16.5（App Router）+ React 19 客户端为主（`'use client'`）的应用，`/api/*` 由 Route Handler 薄 BFF 纯转发 Spring Boot :8080（透传状态与响应体，上游不可达归一 502），`next.config.mjs` 不配置 rewrites；数据封装与 Vitest 单测原样保留。

## 备选方案

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| A（选定）全量重写 + 薄 BFF | 符合 F1/F2；70 行规模半天完成；同源 `/api` 语义不变，数据层与单测零改动；错误语义集中到 BFF | 每端点一个转发文件；引入 Next 高速迭代维护面（2026 年 51 条 advisory） | 选 |
| B rewrites 代理渐进 | 零转发代码 | dev 代理行为无官方逐字承诺；与同路径 Route Handler 遮蔽风险；仍是"何时都迁不完"的中间态 | 否 |
| C 保留 Vue 换 Nuxt | 保住 Vue 技能 | 直接违反 F2；对已定 Next 团队是双重生态 | 否 |
| D 维持 Vue + Vite 不迁 | 零成本；社区对无 SEO 面板本就推荐 Vite SPA | 与 TECH_SELECTION 冲突，产品化阶段还要二次支付迁移成本 | 否（迁移决策已由用户下达） |

## 后果

- 正面：与 F1/F2 对齐；`/api` 契约未变、后端零改动，回滚 = revert 子模块提交；页面组件已具备后续逐页转 RSC/ISR 的结构空间；测试面反而增强（新增 BFF 3 用例，vitest 6/6）。
- 代价（明确承认的取舍）：团队承担 Next 16 的迭代税（webpack 配置 fail-fast、proxy.ts、`next lint` 移除等 breaking）；Vue→React 心智模型换血（不可变更新、依赖数组闭包陷阱）在任务页阶段会放大；纯 JS 保持使 F1 的 TS 严格模式要求暂时悬空（backlog 排期）；F4/C2 的类型化客户端未落（手写 `lib/api.js` 仍是裸 fetch 封装）。
- 未来什么信号出现时应重新评估：出现 SEO/公开页需求 → 相关页面转 RSC/ISR；任务页表单与轮询复杂化 → 引入 React Query/SWR 与 TS 化 change；后端接 springdoc 后 → 落 F4/C2 类型化客户端并替换 `lib/api.js`。
