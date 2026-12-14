# add-homepage-spot-covers — tasks

状态全部为已完成。补建单元（见 proposal 的纪律偏离说明），故勾选依据是**已发生的实测**，不是计划。

## 0. 前置裁决

- [x] 0.1 断点口径二选一：把规格文本 1366→1280 对齐实现，**不改代码**。反向改实现会让 1280–1365px 从五列退回两列，是可见回退
- [x] 0.2 改动范围取第一层（素材 + sizes + 占位单点 + 三态可观测 + AVIF + preload 弃用写法），不含 `imageSizes` 全站调整与 scrim/hover 缩放等视觉扩围
- [x] 0.3 AVIF：开 `images.formats`，运行时由 Next 现场转，仓库仍只存 webp 一份
- [x] 0.4 `alt` 策略：与卡面标题同读 `spotDisplayName` 单点，杜绝中英漂移；其「地名读两遍」代价登记为债务，不在本单元擅自改
- [x] 0.5 素材路线：无图库凭据、无权威实景来源 → 程序生成抽象示意图 + 可复现脚本，沿用 `hero.config.ts:28` 先例，禁止伪造具体景点实景

## 1. 素材层

- [x] 1.1 `frontend/scripts/generate-spot-covers.mjs`：oklch→sRGB 换算、固定种子 PRNG、SVG 分层构图、sharp 光栅化；缺 sharp 时 fail-fast 提示而不静默跳过（sharp 随 next 装入 node_modules，故不入 `package.json`）
- [x] 1.2 `--avif` 分支走 ffmpeg libsvtav1，默认不产出
- [x] 1.3 产出 8 张 1280×960 → `public/media/spots/spot-90{01..07,09}.webp`；单张 6.1–14.6KB（预算 60KB）、合计 70.1KB
- [x] 1.4 九宫格拼图目检：8 格主体可辨、冷调统一、无黑块；9009 梯田与水面反光带混淆 → 改为「馒头形山丘 + clipPath 裁切等高线」后复评通过
- [x] 1.5 9008/9010 刻意不生成，保留 `cover_url` 为 `null` 的真实样本

## 2. 数据层

- [x] 2.1 `scripts/seed_homepage.sql` 的 8 个 `images.example.com` 假 URL 改站内相对路径 `/media/spots/*.webp`，9008/9010 保持 `NULL`
- [x] 2.2 `.env.local.example` 与本地 `.env.local` 的 `NEXT_IMAGE_HOSTS` 改为留空并说明「相对路径不查 remotePatterns」；据此把 backlog `add-dev-env-image-allowlist-guard` 标记为已消解（其 dev 全屏报错前提不再可达）

## 3. 运行时

- [x] 3.1 `COVER_SIZES` 与断点一一对应：`(max-width: 767px) 240px, (max-width: 1279px) 45vw, 202px`（202px 由 `xl` 五列减间隙推导）
- [x] 3.2 `COVER_PLACEHOLDER_CLASS` 单点化，null 态与 error 态共用；`globals.css` 新增 `--fx-cover-missing` 令牌与 `.fx-cover-missing`（error 态叠静止细网格），组件内零裸色阶
- [x] 3.3 `spot-cover.tsx` 输出 `data-cover="ok"` / 失败 `"error"`；`spot-card.tsx` null 态输出 `"placeholder"`
- [x] 3.4 **真缺陷修复**：`RANKING_ITEM_CLASS` 追加 `md:w-auto`（定宽只留移动档横滑），并在 `spot-card.test.tsx` 加断言钉住
- [x] 3.5 `next.config.mjs` 放开 `formats: ['image/avif', 'image/webp']`
- [x] 3.6 `hero-background.tsx` 的 `priority` → `preload`（`get-img-props.d.ts:25` 标 `@deprecated`），保留 `fetchPriority="high"`

## 4. 测试

- [x] 4.1 新增 `src/__tests__/spot-cover.test.tsx` 3 例，补 `onError` 失败态此前零覆盖
- [x] 4.2 `styling.test.mjs` 新增「首页 HTML 里每个 `/_next/image` 都指向站内路径且返回 200」
- [x] 4.3 修复 `styling.test.mjs` 零 CJK 断言的既有剥离缺陷：原逻辑只剥离**第一个** `id="top-spots"`，命中的是 Suspense 骨架占位 section，真实榜单在 `<div hidden id="S:0">` 内从未被检查；改为全局剥离所有同名 section。已在 `git stash` + 移开新增测试文件的未改动基线上复现同一失败，确认非本次引入
- [x] 4.4 `npx tsc --noEmit` 干净
- [x] 4.5 前端 vitest 全量：169 passed / 170，唯一红项 `top-spots-bff.test.ts:36` 是我为验证注入 `BACKEND_URL=…:8081` 造成的假红（该断言假设未设时用默认 8080，属既有契约钉子，**不改测试**）；无覆盖单独跑 5 passed 形成闭环
- [x] 4.6 后端 `mvn -o -B -q test` EXIT=0，surefire 汇总 101 tests / 0 failures / 0 errors / 0 skipped（后端工作树零改动，此跑为回归确认）

## 5. 渲染期实测（`next build` + `next start`，非 dev server）

- [x] 5.1 产物 HTML 封面 URL 全为 `%2Fmedia%2Fspots%2F*.webp`；`data-cover` 分布 **8×ok + 2×placeholder + 0×error**（顺带证明 Next 16 把 `data-*` 透传到 `<img>`）。**验证层次如实登记**：`error` 态在产物层没有失败样本可测（新种子八张全部可达，故 0×error 是正确结果而非漏测），其 `onError → data-cover="error"` + 同尺寸占位由 `spot-cover.test.tsx` 在 vitest 层钉住；产物层注入失败样本的验证移交 `add-frontend-e2e-toolchain`
- [x] 5.2 8 张 `/_next/image` 全部 200；`Accept: image/avif` → `image/avif`、`Accept: image/webp` → `image/webp`、无 `Accept` → jpeg 回落
- [x] 5.3 重叠缺陷修复复量（CDP `Runtime.evaluate`，vw=2381）：`firstRowGaps=[16,16,16,16]`、`liWidth=201.594px`、`imgBox 201.6×151.2`（严格 4:3）、`hOverflow=0`、`allDecoded=true`；修复前为 `gapsBetweenCards=[-22.4×4]`
- [x] 5.4 移动档（`Emulation.setDeviceMetricsOverride` 390×844）：`docHOverflow=0`、`bodyOverflow=0`、`li` 240px、`img` 240×180 严格 4:3、`sizes` 移动档与实现精确一致；`ol` 为既有 `flex snap-x overflow-x-auto` 横滚容器（`scrollWidth 2544 > clientWidth 358`），属设计意图非溢出
- [x] 5.5 优化端点各档实测：256w=1048B(256×192)、384w=1652B(384×288)、640w=3308B(640×480)；桌面实际取 384w
- [x] 5.6 AX 复核（`Accessibility.getPartialAXTree`）：`list` 名 `Top 10 spots this week`、`RankBadge` 名 `Rank 3`、封面 `role=image` 名来自 `alt`；同时实测链接可访问名内地名重复，登记 `add-spot-cover-alt-dedup`
- [x] 5.7 桌面与 390px 两态实拍目检：8 格封面主体清晰、冷调统一，9/10 位走渐变占位，卡间 16px 无重叠

## 6. 收口

- [x] 6.1 归档 `unify-spot-display-name-en` 腾出单一在途名额（`archive/2026-12-14-unify-spot-display-name-en/`，merge 后核对 1280 与素材来源两处订正未被 delta 覆盖）
- [x] 6.2 `tasks/backlog.md` 登记 `add-spot-cover-alt-dedup`（含 AX 实测串与两条候选修法），并把 `add-dev-env-image-allowlist-guard` 标记为已被本单元消解
- [x] 6.3 规格 delta 落盘并 `npx openspec validate add-homepage-spot-covers --strict` 通过
- [x] 6.4 临时 QA 服务收尾：自起的前端 3200 与后端 8081 均已 TaskStop；3000/8080 上另有非本会话启动的监听（沙箱内不可见 PID、不可停），其中 8080 仍是改动前种子，故本单元验证一律走自起端口
