# add-homepage-spot-covers

状态：**apply 已完成，本单元是补建单元**。人是本轮裁决者，对集成方案回复「统一批准」（含断点口径二选一、第一层改动范围、是否开 AVIF、alt 策略四项裁决）。

**纪律偏离，如实登记**：本单元的实现先于 change 文档落地——用户批准的是方案报告，我按报告直接实施并验证，未先占用「单一在途」名额。裁决给出的收口路径是「先归档 `unify-spot-display-name-en` 腾出名额，再为本次补建单元」，故本文档与已交付代码、已验证证据同批入库。这是偏离，不是仓库既有节奏，写在这里是为了让追溯链不断，而不是事后把它说成正常流程。

依赖：已归档的 `add-homepage-top-spots`（封面三态与同尺寸占位由其 design D-8 定义、断点类名常量单点由其规格锁定）、`add-homepage-site-chrome`（`--fx-*` 令牌与 `fx-*` 工具类基座，D-4 禁组件内裸色阶）、刚归档的 `unify-spot-display-name-en`（`spotDisplayName` 单口径，本单元的 `alt` 直接复用它）。

## Why

榜单封面在仓库里从来没有真的显示过。种子把 `cover_url` 写成 `https://images.example.com/spot-9001.jpg`，那是个不可达域名，于是三态里只有「加载失败/为 null」两态在真实运行，真图态只活在测试里。三个后果叠在一起：

1. **掩盖了一个真实缺陷。** 桌面 2380px 下栅格列宽实测 201.59px，而 `li` 仍是 `w-60` 的 240px，四道列间隙实测 **-22.4px**——相邻卡片重叠 22.4px。此前所有封面是同色渐变占位，重叠在视觉上完全不可见；换上真图才暴露。这类缺陷不可能靠读代码发现，只能靠「让图真的出来」再量。
2. **规格与实现互相说谎。** `homepage-top-spots` 规格写「1366px 五列」，实现自始是 `xl:grid-cols-5`（=1280px），`COVER_SIZES` 也按 1279 分档。裁决给的是二选一，本单元选择**把文本对齐实现**：若反向把实现改成 1366，1280–1365px 视口会从五列退回两列，是可见的行为回退。
3. **素材本身是个伦理问题。** 仓库没有图库凭据，也没有任何权威实景来源。给「西湖」配一张随手找来的照片就是造数据，而一张假冒的实景照比一张明确是示意图的图更有害——它会让访问者以为产品有实拍内容。故素材走**程序生成的抽象示意图**，沿用 `content/hero.config.ts:28` 已有的程序生成先例，并要求生成过程可复现。

## What Changes

- **素材层（新增）**：`frontend/scripts/generate-spot-covers.mjs` —— oklch→sRGB 换算 + 固定种子 PRNG + SVG 分层构图 → sharp 光栅化；`--avif` 走 ffmpeg libsvtav1 但默认不产出（AVIF 由 Next 运行时现场转，仓库存 webp 一份即可）。产出 8 张 1280×960 webp 到 `public/media/spots/`，单张 6.1–14.6KB（预算 60KB）、合计 70.1KB。**9008/9010 刻意不生成**，保留 `cover_url` 为 `null` 的真实降级样本，而不是让三态里的一态只存在于测试。
- **数据层**：`scripts/seed_homepage.sql` 的 8 个假 URL 改为站内相对路径 `/media/spots/spot-90NN.webp`，9008/9010 保持 `NULL`。相对路径不查 `remotePatterns`，因此 `NEXT_IMAGE_HOSTS` 默认留空即为当前真实形态，`.env.local.example` 同步说明。
- **断点与 sizes 单点**：`COVER_SIZES = '(max-width: 767px) 240px, (max-width: 1279px) 45vw, 202px'`，其中 202px 是 `xl` 五列减去间隙的推导值；规格文本 1366→1280 并锁住不得上调。
- **定宽只在移动档成立（真缺陷修复）**：`RANKING_ITEM_CLASS` 追加 `md:w-auto`，进栅格必须交回宽度，并加断言钉住——否则这条只能靠眼睛发现。
- **占位口径单点**：`COVER_PLACEHOLDER_CLASS` 成为 null 态与 error 态唯一来源；颜色只存在于 `globals.css` 的 `--fx-cover-missing` 令牌；error 态在渐变上叠一层静止细网格，使「加载失败」与「本来就没图」可分且不引入动画。
- **可观测**：`spot-cover.tsx` 输出 `data-cover="ok"`，失败改 `data-cover="error"`，null 态由 `spot-card.tsx` 输出 `data-cover="placeholder"`，供巡检与 CI 断言。
- **图片链路**：`next.config.mjs` 的 `images.formats` 放开 `['image/avif', 'image/webp']`；`hero-background.tsx` 把 Next 16 已标 `@deprecated` 的 `priority` 换成 `preload`，保留 `fetchPriority="high"` 不动首屏优先级语义。
- **明确不改**：后端 Java 与契约（`blurDataURL` 需改契约，会撞 `OpenApiContractTest.LOCKED_SHA256`，故不引入）；封面不叠 scrim、不加 hover 缩放；`recommended-badge.tsx:5` 的 amber 越界属既有债务，不在本单元顺手清理。

## Impact

- **必须保持绿**：`spot-card.test.tsx`（新增 `md:w-auto` 断言）、`spots-ranking.test.tsx`、`top-spots-contract.test.ts`（本单元不动契约，应保持不动）、`styling.test.mjs`（新增「首页每个 `/_next/image` 都指向站内路径且返回 200」）。
- **新增覆盖**：`src/__tests__/spot-cover.test.tsx` 3 例，补上 `onError` 失败态此前**零覆盖**这块空白。
- **既有测试缺陷一并修复**：`styling.test.mjs` 的零 CJK 断言原先只剥离**第一个** `id="top-spots"`，命中的是 Suspense 骨架 `<template id="B:0">` 里的占位 section，真实榜单在 `<div hidden id="S:0">` 内从未被检查——等于该锁一直是半瞎状态。已改为全局剥离所有同名 section。该缺陷已在 `git stash` + 移开新增测试文件的未改动基线上复现，确认与本次改动无关。
- **已知代价，不擅自改动**：整卡单链接内地名被读屏读两遍（AX 树实测可访问名 `断桥 Rank 3 Editor's pick , … 断桥 1,100 views`），一次来自 `alt`、一次来自卡面标题。这是「`alt` 与标题同读 `spotDisplayName` 单点」这一已批准取舍的已知代价（它解决的是中英漂移），移交 backlog `add-spot-cover-alt-dedup` 并附两条候选修法。
- **既有缺口继续挂账**：横滑容器的 `tabIndex={0}` + `role="group"` + `aria-label` 键盘滚动在本单元仍缺席，不属封面范围。
- **性能量化的细化项，未擅自扩范围**：`srcset` 最小候选是 384w，而优化端点的 256w 实测可用（1048B vs 1652B），故 202px 盒存在约 1.9× 线性超取；绝对代价每张不到 1KB，调 `imageSizes` 会影响全站所有 `Image`，本单元不动。
- **验证形态**：渲染证据一律走 `next build` + `next start` 产物（非 dev server），桌面与 390px 两态实拍；图片协商用 `curl --noproxy '*'` 按 `Accept` 分别验证 avif/webp/jpeg 回落。
