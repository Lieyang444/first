# add-auth-page-visuals

状态：apply 中（人于 2026-12-16 对指令「优化前端登录与注册页面的样式……整体视觉与交互需使用英文，并营造『旅途即将开始』的期待感。请基于产品理念，自行创作一张背景图」回复「按照你的建议来」，即批准本轮以「视觉先行」独立变更直接实施；批准原文抄录见本文件末）。

## Why

面向入境中国的海外旅行者，产品已用英文作为**单一定位**（`layout.jsx` 的 `html lang="en"`、首页 `HERO_CONTENT` 的品牌英文定稿、`homepage-trust` 规格「文案为英文」）。但浏览器侧至今没有任何抵达认证能力的页面：`frontend/src/app/` 下无 `/login`、`/register` 路由，认证功能变更 `add-frontend-auth-pages` 仍是 propose 状态且整体展开门禁卡在 P-2（F4 豁免裁决）。于是「账号体系已建成、界面入口不存在」这个缺口在视觉层也没有落点。

本单元只解决**视觉与文案缺口**：让未登录用户在 `/login` 与 `/register` 看到与首页同一套品牌语言（浅底深字、蓝紫青绿渐变、留白与呼吸感）的英文界面，并以一张原创背景图承载「旅途即将开始」的期待感。它刻意不接后端、不引入会话态，因此不与 `add-frontend-auth-pages` 的 P-1/P-2 裁决或 `add-error-request-id` 的错误体耦合——那两条是功能门禁，等它们解除后由那个单元在**同一路径**上接手取数与状态。

为什么不做成 `add-frontend-auth-pages` 的一个 Section：那个变更的 spec/design 已按「11 端点 + 凭据流 + 状态机 + 错误映射」完整展开，把纯视觉插进去等于让视觉的验收等待 P-2，且会让一份 tasks 同时承载两种不同门禁。拆开后本单元可独立交付、独立验证，功能单元接手时只需在既有文件上挂事件与 API 层，不必重画视觉。

## What Changes

- 新增 capability `auth-page-visuals`：规定两页的视觉骨架、英文文案单源、背景图资产与可访问性结构。
- 新建 `frontend/src/app/login/page.tsx`、`frontend/src/app/register/page.tsx`：静态直出的 RSC 页面，复用根布局的 `SiteHeader`/`SiteFooter`、现有 `Button`/`Card` 与品牌 token；每页恰一个 `h1`，表单控件有关联标签。
- 新建 `frontend/src/components/auth/` 的共享视觉组件与 `frontend/src/content/auth-page-copy.ts` 英文文案单源（构建期 zod 校验，沿用 `hero.config.ts` / `nav.config.ts` 的既有先例）。文案与图像 `alt` 全英文，零 CJK。
- 新建原创背景图 `frontend/src/assets/auth-journey.webp`（1536×1024 系、浅色系水彩风：左侧留白供表单叠加、右侧旅行者携行李沿小路面向日出、纸飞机与虚线路线、层叠山峦），与首页 `hero-desktop.webp` 同目录、同 `next/image` 静态导入形态。
- 页面**不提交**任何认证请求、不读写凭据、不做口令长度本地校验——表单控件仅为视觉骨架，`onSubmit` 不接网络。

## Impact

- 依赖：本单元**不修改** `add-frontend-auth-pages` 的任何文件，也不引用其未归档 delta 作为承诺；只按 `openspec/changes/README.md:28` 声明后续顺序——功能单元应先于本单元归档时接手同路径页面。
- 不新增运行时依赖（复用 Next 16.5 / React 19 / Tailwind 4.3 / lucide-react / zod 现有依赖；图像用已随 Next 安装的 sharp 在构建前转码，不进 package.json）。
- 不改后端、不改 `contracts/*.openapi.yaml`、不改任何配置。
- `context/architecture.md` 在本单元 in-flight 期间不动（该文件只描述已实现形态，归档时再同步）。

## Out of Scope

- 认证功能：注册/登录/验证/登出/续期/改密的真实请求、状态机、错误码映射、凭据落点（全部归 `add-frontend-auth-pages`，其 P-1/P-2 门禁未解除）。
- 修改 `add-frontend-auth-pages` 的 proposal/design/tasks/specs。
- 给 `SiteHeader` 增加登录/登出导航项（那需要会话态，属功能单元）。
- 品牌文案重定稿：Homepage 的 `HERO_CONTENT` / `AI_CTA` 是既有定稿，本单元不触碰。

## 批准原文

> 优化前端登录与注册页面的样式，使其符合整体产品理念。整体视觉与交互需使用英文，并营造"旅途即将开始"的期待感。请基于产品理念，自行创作一张背景图，用于登录与注册页面的视觉呈现。

人对推进方式的追问回复：「按照你的建议来」——对应建议为「把这条明确指令视为对本项工作的直接授权：立即创建英文的 `/login`、`/register` 页面并创作背景图，完成后补记 OpenSpec 文档」。故本变更先建四件套、后实施、再按实测勾选，不走 propose 停留等人二次批准。
