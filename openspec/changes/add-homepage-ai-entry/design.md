# add-homepage-ai-entry — 设计决策

## D-1 CTA 收口：import 同源，但 Hero CTA 仍不带 `?q=`

hero 归档 D-1 预定的改法在此兑现：`hero.config.ts` 的 `primaryCta` 从字面量改为引用 `AI_CTA.label/href`（规格 §3"import 而非复制"）。但 `href` 保持纯路由 `/assistant` 不加 `AI_CTA.presetQuestion` 拼出的 query：稳态 `homepage-hero` 规格 Scenario 钉的是"单一 `<a href="/assistant">`"，加 query 即破坏既有承诺、要开 hero MODIFIED；而"CTA 携首问进会话"是产品级决策（presetQuestion 与 CTA 语义是"直接开问"还是"进会话页"未定稿）。`AI_CTA.presetQuestion` 本期作为契约字段随导出交付（消费方 = AI 域首问初值 + 未来小变更），Hero 是否携带记录于此，需要时开小变更做 hero 规格 MODIFIED。vitest 断言两值同源（`===` 内容相等 + 快照互锁），"import 而非复制"由代码结构（唯一 import 点）保证。

## D-2 `FEATURES.AI_CHAT` 落点与 flag 一致性实现

规格 §6 只钉 `AI_QUERY_PARAM` 与 `routes.ts` 同文件，`FEATURES` 无指定位置——新建 `src/lib/features.ts`（路由与特性开关是两个关注点，routes.ts 已被 hero 规格钉为路由单一来源，不混装）。一致性机制：`AiSceneCards` 与 `HeroActions` 各自在渲染入口检查同一模块常量。vitest 层用 `vi.mock('@/lib/features')` 翻转值 + 动态 import 双组件，断言 flag=false 时区块与主 CTA 同时消失、区块容器不存在（不留占位）。验收 §7 的"构建产物中同时消失"双构建版本属浏览器/CI 矩阵层，登记进 e2e backlog（本次 build 冒烟只在默认 flag=true 下断区块在场）。

## D-3 验收分层（沿 hero 先例 D-3）

vitest 层本变更做：`AI_CTA` 快照、6 卡 href 的 `?q=` 编码正确（中文/空格/问号用例经 `URLSearchParams` 往返）、同屏 "Stuck in China? Ask now" 恰一次（HeroSection+AiSceneCards 合页 `renderToStaticMarkup`）、zod 负例（5 项配置/空 presetQuestion/>200 字符/序列化 >2048 字节）、flag 双向隐藏（D-2）、a11y 结构断言（`ul`+aria-label、链接可访问名含场景名与预置问题、icon aria-hidden、区块标题 h2 不破页面唯一 h1）、build 冒烟扩展（首页 HTML 含 `id="ai-scenes"` 与场景卡文本）。浏览器层移交 `add-frontend-e2e-toolchain`（backlog 条目追加本单元判据：三档截图、axe、网络零请求、flag 双构建产物、hydration 无告警）。

## D-4 Card `asChild` 扩展（radix-nova 版组件无此能力）

实测 CLI 生成的 `card.tsx` Card 根是纯 `div`（无 Slot），而规格 §2 钉"Card asChild 包 next/link"（整卡单链接 = 单一焦点目标 + 读屏不产生双重链接）。改法：`Card` 增加 `asChild` 分支走 `@radix-ui/react-slot`（radix-ui 已在 dependencies，Button 同源用法），默认路径逐字节不变，`ui.test.tsx` 现有 Card 用例是回归护栏。能力登记为组件底座扩展（styling 稳态规格不触——其"asChild 组合"是基线语义而非穷举清单）；两榜单元的整卡链接形态直接复用。

## D-5 场景文案：中文暂定，A4 债务入单点

`layout.jsx` 的 `html lang="zh-CN"` 与规格 §2 的区块标题原文（"卡在中国问题？直接问"）决定卡片语言取中文（hero 英文暂定文案属其自身品牌债务族，不反向统一本单元）。6 场景按规格钉死的 id 联合与中文名（签证材料/行程规划/交通出行/支付/语言/紧急求助），图标取 lucide 可用集（Passport/Itinerary 不存在）：`Stamp/Map/Train/CreditCard/Languages/PhoneCall`。presetQuestion 为暂定中文示例（含中文、问号、空格，天然覆盖编码断言用例）；A4（清单以 1.3 定稿为准）落点 = `ai-scenes.ts` 单文件替换，快照仅锁 `AI_CTA.label`，场景内容不锁快照。

## D-6 `?q=` 序列化：URLSearchParams 单点函数

`sceneHref(scene)` 工具在 `ai-scenes.ts` 导出：`ROUTES.AI_CHAT + '?' + new URLSearchParams({ [AI_QUERY_PARAM]: presetQuestion }).toString()`。选 `URLSearchParams` 而非手写 `encodeURIComponent` 对齐规格 §3 措辞（空格→`+` 与 `%20` 均为合法 query，测试经 `searchParams.get('q')` 往返断言不锁具体转义形态）。2048 字节守卫进 zod：`new TextEncoder().encode(href).length <= 2048`（href 全量而非仅参数值，规格"URL 总长"）。

## D-7 SectionHeader 归属

区块标题组件（h2 + 副文案）由本单元创建并拥有（`section-header.tsx`），两榜单元到货时直接复用——若彼时形态不合再开 MODIFIED；本单元不预留 Props 之外的抽象（title/subtitle/id 三参）。
