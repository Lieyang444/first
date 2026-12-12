# Design — migrate-frontend-to-nextjs

方案概述：`frontend/` 在单分支内一次性替换为 Next.js 16.5 App Router 工程，页面等价重写为客户端组件，`/api/*` 由 Route Handler 薄 BFF 承接，数据层与单测保持同源同形。完整调研与来源见工作区 `research_report_vue_to_nextjs_migration.md`。

## 关键决策

- D-1 重写而非渐进。截至 2026-12 不存在可用的 Vue-in-Next 运行时（`next-vue` 是 Vue 2 时代 2019 年停更占位包，`@next-vue/plugin-vue` 在 npm registry 已 404），迁移技术上即 React 重写；单页规模下 strangler/微前端等渐进框架的搭建成本超过重写本身。
- D-2 数据层用薄 BFF（用户指定"薄 BFF + 一次性切换"）。三方案比较：

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| A（选定）薄 BFF：`app/api/hello/route.js` 转发 :8080 | 同源 `/api` 语义不变；`lib/api.js` 与 3 个既有单测零改动；上游故障归一为 502，错误态语义集中 | 每个端点多一个转发文件；BFF 成为新链路环节 | 选 |
| B rewrites 代理 `/api/:path*` | 零代码 | 官方对 dev 代理行为无逐字承诺；与未来同路径 Route Handler 有遮蔽风险 | 否 |
| C RSC 直连后端 | 官方首选范式、凭据不入客户端包 | 基址改服务端绝对地址；三态机需服务端错误边界，行为变化面大 | 否（留作任务页演进方向） |

  `next.config.mjs` 因此不配置 rewrites，避免与 Route Handler 同路径重叠。
- D-3 渲染模式 CSR 为主：页面 `'use client'` + `useEffect`，loading/ok/error 三态机逐字保留；无 SEO 需求下社区共识的合理形态，且保留后续逐页转 RSC 的空间。
- D-4 目标版本锁 16.5.x：16.5.0 发布于 2026-12-02（npm latest 16.5.1）；2026-12-15 官方安全更新只落 16.5.x 线；15.x 不选。
- D-5 保持纯 JavaScript：TECH_SELECTION F1 要求 TS 严格模式，但 TS 化与框架迁移拆成两个 change 以控制单次变更面，TS 化已入 backlog。

## 数据/接口形态

`GET /api/hello`：上游 200 → 透传状态码、`content-type` 与响应体 `{"message": <字符串>}`；上游非 2xx → 透传；上游不可达 → 502 `{"error": "backend unavailable"}`。后端地址 `BACKEND_URL` 环境变量可覆盖，缺省 `http://localhost:8080`。

## 目录/路由映射

`index.html`+`main.js` → `src/app/layout.jsx`；`App.vue` → `src/app/page.jsx`（`/`）；`api.js` → `src/lib/api.js`；未来 `/tasks`、`/tasks/[taskId]` 直接落 `src/app/tasks/`。

## 迁移与回滚

实施顺序：工程换血 → 依赖全新安装 → 页面与 handler 实现 → 测试与构建 → 文档面同步，全部在 frontend 子模块单分支内完成。回滚 = revert 子模块提交并回退主仓库 gitlink，后端全程无感（契约未变）。
