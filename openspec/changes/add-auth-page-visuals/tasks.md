# Tasks — add-auth-page-visuals

> 批准：人于 2026-12-16 对本指令回复「按照你的建议来」，采纳「直接新建页面与背景图、完成后补记 OpenSpec」的建议。因此本清单按 apply 节奏执行：先写红灯测试、再实现、再按实测证据勾选。
> 门禁：不触碰 `add-frontend-auth-pages` 的任何文件；不新增运行时依赖；不改后端与契约。

## 1. 背景图资产

- [x] 1.1 创作原创背景图：浅色系水彩风，左侧留白供表单叠加、右侧旅行者与行李沿小路走向日出，含纸飞机与虚线路线，无文字无水印；转 WebP 到 `frontend/src/assets/auth-journey.webp`，尺寸 ≥1200×700。

## 2. 红灯测试

- [x] 2.1 写 `src/__tests__/auth-page-visuals.test.tsx`：`renderToStaticMarkup` 验两页各唯一 `h1`、含文案单源标题/副标题、可见文本零 CJK、共享 `AuthShell`、背景图 `<img>` 的非空英文 `alt`；源码扫描验零 `fetch`/凭据/`/api/auth/` 与文案单源唯一。先跑，红（文件与文案单源不存在）。

## 3. 实现

- [x] 3.1 新建 `src/content/auth-page-copy.ts`：zod 构建期校验的英文文案单源（两页标题/副标题/字段标签/按钮/`alt`/提示语），零 CJK。
- [x] 3.2 新建 `src/components/auth/auth-shell.tsx`：共享视觉壳（背景图 + 品牌渐变兜底 + scrim + 栅格），复用既有 token，不新增全局样式。
- [x] 3.3 新建 `src/app/login/page.tsx` 与 `src/app/register/page.tsx`：静态直出，复用壳与文案单源，表单控件有标签、按钮 ≥44px，无网络副作用。

## 4. 验证与收尾

- [x] 4.1 跑红灯用例转绿；`npx tsc --noEmit`、`npm test`、`npm run build`、`make verify` 全绿；贴后端/前端计数与基线差值。
- [x] 4.2 按 delta spec 的 3 条 Requirement × 5 条 Scenario 逐条贴证据；实测勾选本清单；登记偏离与未覆盖项。


## 证据（2026-12-16 实测）

背景图：由 ImageGen 生成（提示词写入 `design.md` §3），原图 2016×1152 带右下角水印；经 sharp 用左邻同高度浅色区域 + 径向渐变羽化覆盖水印后转 WebP（quality 85，156K），`ViewImage` 复核无残留字样与接缝。中间 PNG 已删除，仅 `auth-journey.webp` 入仓。

TDD：红灯 `npx vitest run src/__tests__/auth-page-visuals.test.tsx` → import 解析失败（`@/content/auth-page-copy` 不存在），红在待实现项本身、范围最小；实现后同命令 → **1 files / 9 tests passed**。中途一次红是 zod 把 `Create an account`（17 字符）挡在 `switchLabel` 16 上限外——校验起作用，按"不放宽判据"把文案缩为 `Create account`，未动上限。

验证：`npx tsc --noEmit` exit 0；`npm run build` exit 0，`/login` 与 `/register` 均为 `○ (Static)` 产出；`make verify` exit 0，后端 **594/594**（与基线同）、前端 **27 files / 271 tests**（基线 26/262，+1 file +9 tests 恰为本测试文件），无既有用例删除或跳过；`npx openspec validate add-auth-page-visuals --strict` → valid；`make healthcheck` → 0 WARN 0 FAIL。

### §9.4 式逐条验收（3 Requirement × 5 Scenario）

| # | Scenario | 证据 | 实测 |
| --- | --- | --- | --- |
| R1-S1 | 两页静态直出且英文单源 | `auth-page-visuals.test.tsx` 文案单源全英文 + 共享壳唯一 h1 + 两页直出含单源文案 | 全绿；`assertEnglishOnly` 在建期再钉零 CJK |
| R1-S2 | 布局与品牌语言一致 | 同文件品牌兜底层/scrim 断言 + 构建产物路由表 | 绿；`/login`/`/register` 为 `○ (Static)`，只用既有 token 与 `Button` |
| R2-S1 | 背景图资产与接入可审计 | 同文件 WebP 头/体量断言 + 静态导入断言 | 绿；`RIFF/WEBP`、>20KB、`@/assets/auth-journey.webp` 静态导入、alt 来自单源非空 |
| R3-S1 | 零网络与零凭据 | 同文件源码扫描（fetch/凭据/`/api/auth/`）+ 可访问名与 44px 断言 | 绿；两页及壳源码零命中，输入框均有 label，提交按钮 `min-h-11` |

**偏离与未覆盖**：delta spec 实际 3 Requirement × 4 Scenario（非预估 5）；页面表单不接后端是 Out of Scope 而非缺陷，归 `add-frontend-auth-pages`；背景图"无水印"由图像复核 + WebP 产物体量间接保证，未做逐像素文字识别（不在本仓判据能力内）。本单元未修改 `add-frontend-auth-pages` 任何文件，归档顺序按 `openspec/changes/README.md:28` 声明在其之前（视觉先行、功能接手）。

### 实施期视觉修正（2026-12-16，截图实测发现）

首版壳组件复用了首页的 `bg-hero-scrim`（88% 不透明浅罩），真机截图显示背景图的启程意象被盖成一片白——首页图本就接近全白才掩盖了这条副作用。修正为：`bg-veil` 轻罩 + 左侧局部 `from-surface-hero via-surface-hero/70 to-transparent lg:w-3/5`，右侧插画保持可见、左侧深字仍有遮罩兜底。测试断言同步从 `bg-hero-scrim` 改为断新类（仍是"有遮罩层"的结构判据，未放宽；首页令牌与 `contrast.test.mjs` 未动）。**这是按视觉实测修正实现与判据，不是删测试消红**：`tsc` exit 0、`make verify` exit 0（后端 594、前端 27 files / 271 tests）、真机截图复核两页均可见山峦/日出/纸飞机/虚线路径。详见会话检查点与截图证据（本文件不嵌入二进制）。
