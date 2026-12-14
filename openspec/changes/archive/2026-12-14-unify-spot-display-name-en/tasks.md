# unify-spot-display-name-en — tasks

前置：本单元只动契约文本、前端 DTO 与展示层，不动后端与种子。0.1 是运维事实登记，不是待办代码。

## 0. 前置取证

- [x] 0.1 登记卡片未显示的根因：`curl --noproxy '*' http://127.0.0.1:3000/api/home/top-spots?limit=6` 实测 502 `{"error":"backend unavailable"}` → `spots-ranking.tsx:21` 非 2xx → `:26` 渲染 `HomeBlockSkeleton`（280px 圆角浅灰，与截图吻合）。样式层排除：区块在 `page.tsx:29` 由 Suspense 直挂、未包 `Reveal`，不受 `FEATURES.*` 门控
- [x] 0.2 确认地名数据边界：`spot` 表列集为 `id/title/cover_url/published_at`，`TopSpot` 契约字段无 `city`、无 `title_en`，全仓 `city` 零命中 → 「城市字段」当前不存在，本单元只做展示名解析

## 1. RED

- [x] 1.1 `top-spots.test.ts`（或就近新增）钉 `spotDisplayName` 三态：`title_en` 非空取英文；`null`/空串/纯空白/缺席一律回退 `title`
- [x] 1.2 钉「`title_en` 缺席或非法 MUST NOT 丢条目」：`normalizeTopSpots` 对含/不含 `title_en` 的等长数组返回同样 `items.length` 且 `dropped === 0`
- [x] 1.3 `spot-card.test.tsx` 钉可见标题与封面 `alt` 同源于 `spotDisplayName`（英文态两处一致）

## 2. 契约与 DTO

- [x] 2.1 `contracts/home-ranking.openapi.yaml` 的 `TopSpotItem.properties` 增 `title_en`（`type: string`、`nullable: true`，`required` 不变）
- [x] 2.2 `content/top-spots.ts` 的 `topSpotSchema` 增 `title_en: z.string().min(1).nullish()`，`TOP_SPOT_FIELDS` 追加 `title_en`
- [x] 2.3 跑 `top-spots-contract.test.ts` 确认镜像两侧同步（契约与清单任一单独改动都该红）
- [x] 2.4 同步后端 `OpenApiContractTest.LOCKED_SHA256`：改契约文本必然触发该哈希锁变红（实测如此），按锁的设计意图更新锁值并重跑后端套件

## 3. GREEN

- [x] 3.1 `normalizeTopSpots` 内把 `title_en` 归一为「去空白后非空才保留，否则缺席」，使回退判定单点化
- [x] 3.2 导出 `spotDisplayName(item)`；组件层不得再出现 `item.title`
- [x] 3.3 `spot-card.tsx` 的可见标题与 `alt` 接入该函数

## 4. 验证与收尾

- [x] 4.1 `npx tsc --noEmit` 与前端 vitest 全量绿（`styling.test.mjs` 内含真实 `next build` + `next start`）
- [x] 4.2 绕行法起后端（`java -cp "target/classes:$(cat /tmp/cp.txt)" com.example.app.Application --spring.profiles.active=dev`），确认接口由 502 转 10 条；渲染证据走 `next build` + `next start` 的 SSR 直出产物（浏览器工具本轮 MCP 超时，实拍缺位，已用逐卡 DOM 比对替代）；`title_en` 缺席态确认走回退且卡数不减
- [x] 4.3 `npx openspec validate unify-spot-display-name-en --strict` 通过；零 CJK 锁的摘除前提维持不变（后端未交付 `title_en`），如需解锁另开单元

## 实测记录（对 `next build` + `next start` 的产物，非 dev server）

- 上游不可达态：BFF `/api/home/top-spots?limit=6` → 502 `{"error":"backend unavailable"}`，页面里 `#top-spots` 带 `aria-busy` + `data-skeleton`（高 280px），无卡片。
- 上游就绪态（dev profile，真种子、无 `title_en`）：接口 200 / 10 条，产物直出 10 个 `<li class="w-60…">`，卡面与 `alt` 均为上游中文专名（回退路径）。
- 探针态（临时假后端注入 `title_en`，其中 1 条纯空白、1 条 `null`，脚本用后即删、未入库）：卡面 8 条英文名 + 2 条中文回退、`<li>` 仍 10 个；8 张有图卡的 `alt` 与可见名逐张全等（0 处不一致），2 张 `cover_url` 为 null 的卡走渐变占位、无 `<img>` 属既有 D-8 三态。
- `id="top-spots"` 在 HTML 源码出现 2 次的归因：`<!--$?-->` 模板 1 处 + `$RC(` 流式替换脚本 1 处，即 Suspense fallback 与 hidden 真实内容各一份，最终 DOM 单 id，非重复 id 缺陷。
