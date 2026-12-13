# add-homepage-hero — 实施清单

## 1. 测试先行（RED）

- [x] 1.1 新增 `src/__tests__/hero.test.tsx`（`renderToStaticMarkup` 直出 HTML 断言 + `vi.mock("next/image")` 透传，design D-7）：文案快照（`primaryCta.label` 精确等于 "Stuck in China? Ask now"）、`h1` 唯一、主 CTA 单一 `<a href="/assistant">`（值 `===ROUTES.AI_CHAT`）、次级锚点 `#top-spots`、`secondaryCta` 缺省不渲染、渐变类与图片节点同容器、zod 负例（title>60 / alt 空串 / anchorId 非法字符）。跑 `npm test` 记录 RED
- [x] 1.2 扩展 `styling.test.mjs` build 冒烟：构建后首页 HTML 含定稿文案与 `fetchpriority="high"`（真 Next 产物断言，D-7 后半段）。记录 RED

## 2. 实现（GREEN）

- [x] 2.1 `npm i zod`（运行时依赖，D-6）；`src/lib/routes.ts`：`ROUTES = { AI_CHAT: "/assistant" } as const` + `Route` 类型派生（D-2）
- [x] 2.2 占位背景图：ffmpeg gradients 生成 `src/assets/hero-desktop.webp`（1366×768，sky-600→indigo-700 同族色，D-4；生成命令记入检查点）
- [x] 2.3 `src/content/hero.config.ts`：`HeroContent` 接口 + `assertHeroContent`（zod schema 按规格 §3）+ `HERO_CONTENT`（模块加载即 parse）
- [x] 2.4 组件三件（`src/components/home/`）：`hero-section.tsx`（RSC 入口）、`hero-background.tsx`（渐变底层 + `next/image` priority/sizes fade 叠加）、`hero-actions.tsx`（Button `asChild` 包 `next/link`；次级 `a`）；`line-clamp` 兜底与 44px 触达区域用 Tailwind 语义类
- [x] 2.5 页面重组：`src/app/page.jsx` 逻辑等价迁 `src/app/(home)/demo/page.tsx`（转 `.tsx`，D-5）；新建 `src/app/(home)/page.tsx`（RSC，`<HeroSection content={HERO_CONTENT} />`）；删除旧 `page.jsx`
- [x] 2.6 `npm test` 全绿；`npx tsc --noEmit` exit 0

## 3. 文档与登记

- [x] 3.1 backlog 登记移交项 `add-frontend-e2e-toolchain`（登记即勾选说明，见 Impact）

## 4. 验证与收尾

- [x] 4.1 父仓 `make verify` 全绿（预期后端 64 + 前端原 13 + hero 新增全过）、`make healthcheck` 0 WARN 0 FAIL 且唯一在途 = 本变更
- [x] 4.2a frontend 子仓提交推送：`c2d5aab` → origin/feature/homepage-hero（12 files +322/−11，rename 识别 page.jsx→(home)/demo/page.tsx；`git ls-remote` 确认远端=HEAD 后才动归档）
- [x] 4.2b 主仓指针 bump + delta/文档提交推送（与归档同批，经用户"子仓+主仓都提交推送、本次一并归档"批准）
- [x] 4.3 归档：homepage-hero 4 条 ADDED 合入 `specs/homepage-hero/spec.md`（补 Purpose）、demo-api 1 条 MODIFIED 合入稳态规格、change 移入 `archive/2026-12-13-add-homepage-hero/`、architecture.md 同步

## 验证证据（apply @ 2026-12-13）

- RED（第 1 节）：`npm test` → Test Files 2 failed | 3 passed (5)，Tests 12 passed | 2 skipped (14)——hero.test.tsx 文件级失败（3 个待建模块无法解析），styling.test.mjs 因 `next build` typecheck `__tests__` 引缺模块致 beforeAll build 红（先例"已试败途"3 同款预期噪音）。
- GREEN 终态：`npm test` → **Tests 25 passed (25)**（hero 11、styling 5 含扩展后 build 冒烟、既有 13 零回归）；`npx tsc --noEmit` exit 0。
- 版本事实修正（已记检查点"已试败途"1/2）：next@16.5.1 `priority` 不再自动输出 img `fetchpriority`（改 head `<link rel=preload as=image>`），组件显式传 `fetchPriority="high"` 后 build 冒烟断言真产物转绿；`next/image` 类型已无 `media` prop，`mobileSrc` 取规格允许的缺省 + sizes 路径、保留类型槽位。
- 产物：`.next/server/app/index.html`=Hero 首页（含定稿文案、唯一 h1、`fetchpriority="high"`、`/assistant` 与 `#top-spots` 链接、渐变容器包 img）；`.next/server/app/demo.html` 存在（demo 迁挂生效）。
- 父仓：`make verify` exit 0（后端 64/64 + 前端 25/25）；`make healthcheck` 0 WARN 0 FAIL（"变更 add-homepage-hero 四件套齐备"、唯一在途）。
