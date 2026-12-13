# homepage-ai-entry — AI 助手入口 + 场景卡快捷入口完整规格

> 首页 AI 助手引流区：6 个高频场景快捷入口卡 + 首屏 CTA 契约 "Stuck in China? Ask now"。模块定位与目标：把"不知道从哪开始"的新访客一步送进 AI 会话，并以场景卡降低首问输入成本。技术约束同 `homepage-hero.md`（React + Next.js App Router、Tailwind CSS + shadcn/ui、mobile-first、next/image）。

## 1. 模块边界

### 包含（In Scope）
- 场景卡区块 `AiSceneCards`：区块标题 + 6 个高频场景入口卡（签证材料、行程规划、交通出行、支付、语言、紧急求助；清单以 1.3 定稿为准，假设 A4），每卡含图标、场景名、预置问题示例。
- 首屏 CTA 契约：本单元是 CTA 的**契约拥有者**——导出 `AI_CTA = { label: "Stuck in China? Ask now", href, presetQuestion }` 供 `homepage-hero` 渲染；CTA 的视觉实现与首屏摆放归 Hero，本单元不重复渲染第二个 CTA（避免同屏双按钮）。
- 点击行为：场景卡跳 `ROUTES.AI_CHAT` 并以 `?q={encodeURIComponent(presetQuestion)}` 透传预置问题；无预置问题的卡（理论上不存在，构建期保证）退化为纯路由跳转。
- 类型化构建期常量 `content/ai-scenes.ts`：改文案/图标 = 一次代码提交。

### 不包含（Out of Scope，且不在其余任何单元）
- AI 助手会话页、流式响应、`?q=` 参数在会话侧的消费实现（AI 助手域边界）。
- 场景卡点击埋点看板、后台可配与动态排序、登录墙（匿名可用，是否需登录由 AI 助手域自行决定）。
- CTA 在 Hero 中的视觉实现（归 `homepage-hero`，本单元只给文案/路由/预置问题三要素）。

## 2. 页面结构与交互流程

```
app/(home)/page.tsx
└─ <AiSceneCards />                       (RSC，无取数；容器 id="ai-scenes")
   ├─ SectionHeader   标题"卡在中国问题？直接问" + 副文案
   └─ <ul class="scene-grid">
      └─ <SceneCard ×6>                   (shadcn/ui Card asChild 包 next/link)
         ├─ SceneIcon                    lucide 图标，aria-hidden
         ├─ 场景名                        单行
         └─ 预置问题示例                   两行 line-clamp，引号样式

content/ai-scenes.ts 导出
├─ AI_SCENES: readonly AiScene[6]        （构建期 zod 校验长度恒为 6）
└─ AI_CTA: { label, href, presetQuestion }（homepage-hero 消费）
```

交互流程：访客点场景卡 → `next/link` 携 `?q=` 进入 AI 会话路由（hover prefetch）→ AI 域以 `q` 作为首问初值（消费实现不在本单元）。CTA 流程由 Hero 承担，参数契约同源 `AI_CTA.presetQuestion`。

## 3. 核心场景

正常路径

- WHEN 页面 SSR 完成 THEN 6 张场景卡全部在初始 HTML 中（零取数、零骨架）AND 卡内预置问题文本完整可读（两行内展示）。
- WHEN 访客点击"签证材料"卡 THEN 跳转 `ROUTES.AI_CHAT?q={encodeURIComponent(该卡 presetQuestion)}` AND `q` 参数经 `URLSearchParams` 序列化正确（中文、问号、空格不产生歧义）。
- WHEN Hero 渲染主 CTA THEN 其文案/href/presetQuestion 与 `AI_CTA` 导出同源（import 而非复制） AND 同屏有且仅有一个 "Stuck in China? Ask now" 按钮。

异常路径

- WHEN `AI_SCENES` 配置项数量 ≠ 6 或 `presetQuestion` 为空 THEN 构建失败（zod 校验在模块加载即抛错，CI 拦截）AND 无任何降级渲染路径。
- WHEN `presetQuestion` 序列化后 URL 总长 > 2048 字节 THEN 构建失败（长度守卫进 zod）AND 单卡预置问题文案上限 200 字符。
- WHEN 目标路由 `ROUTES.AI_CHAT` 在 `routes.ts` 被改名 THEN 类型收窄使引用处编译失败 AND 死链检查脚本（CI `next build` 后 link crawl）报告该不一致。
- WHEN 某区域 AI 助手未上线（feature flag `FEATURES.AI_CHAT=false`）THEN 本区块整体不渲染 AND `homepage-hero` 的主 CTA 同步隐藏（二者消费同一 flag，行为一致由共享用例断言）。

## 4. 数据结构

```ts
// content/ai-scenes.ts —— 全部构建期常量，zod parse 于模块加载执行
interface AiScene {
  id: "visa" | "itinerary" | "transport" | "payment" | "language" | "emergency";
  label: string;            // 场景名，2..8 字符，渲染单行
  icon: LucideIcon;         // lucide-react 图标组件，装饰性（aria-hidden）
  presetQuestion: string;   // 5..200 字符；作为 ?q= 参数值；两行 line-clamp
}

const AI_SCENES: readonly AiScene[6];    // zod 保证长度恒为 6、id 不重复

const AI_CTA: {
  label: string;            // 恒为 "Stuck in China? Ask now"（快照锁定）
  href: Route;              // = ROUTES.AI_CHAT
  presetQuestion: string;   // 首问示例，≤200 字符
}
```

约束：`SceneCardProps { scene: AiScene }`；区块无其他 Props。`AiScene.id` 为联合类型封闭集，新增场景需同步扩展 id 联合并更新本规格（防配置漂移）。跳转参数名 `q` 为与 AI 域的共享契约常量 `AI_QUERY_PARAM`（`routes.ts` 同文件管理）。

## 5. 响应式与可访问性

- 375px：单列纵排 6 卡（卡高 ≥56px）；768px：两列三行；1366px：三列两行。图标在 375px 不缩于 20px。
- 列表用 `<ul>` + `aria-label="AI 助手快捷场景"`；每卡链接的可访问名 = 场景名 + 预置问题（`sr-only` 拼接），保证读屏用户理解点击后果。
- 整卡单一链接、焦点环与两榜卡同款（同族交互语言）；hover 时预置问题颜色加深仅作增强（信息不依赖 hover）。
- 图标 `aria-hidden`；文本对比度 ≥ AA；`FEATURES.AI_CHAT=false` 时区块不留空白占位（display none 级隐藏）。

## 6. 依赖与复用关系

- 无单元依赖（静态单元，可最先并行交付）。对外提供 → `homepage-hero`：`AI_CTA` 三要素被 Hero import，构不成 Hero 的开发顺序依赖（Hero 可先以占位常量开发，合入时切真实 import）。
- 复用：`SectionHeader`（与两榜共用）、shadcn/ui `Card`、`ROUTES`/`AI_QUERY_PARAM`/`FEATURES` 常量文件。
- 外部边界：AI 助手域消费 `?q=`；契约（参数名、编码方式、长度上限）以本文件 §4 为唯一出处，AI 域实现变更不得反向修改本契约。

## 7. ACCEPTANCE Checklist

功能

- [ ] `AI_CTA.label` 逐字符等于 "Stuck in China? Ask now"（vitest 快照）
- [ ] 6 卡 href 断言：`ROUTES.AI_CHAT?q=` + 对应编码正确（含中文/空格/问号用例）
- [ ] 同屏 "Stuck in China? Ask now" 出现次数 === 1（集成用例，Hero + ai-entry 合页渲染）
- [ ] zod 负例：5 项配置、空 presetQuestion、>200 字符三种输入构建失败（CI 负例用例）
- [ ] `FEATURES.AI_CHAT=false` 构建产物中区块与 Hero CTA 同时消失（flag 一致性用例）

性能与静态性

- [ ] 区块零网络请求（Playwright network 断言：无 API 调用）
- [ ] 区块参与首页 SSR 直出， hydration 无 mismatch 告警（console 断言）

响应式与可访问性

- [ ] 375/768/1366 截图对比无溢出；375px 单列 6 卡全部可触达
- [ ] axe 扫描 0 violation；链接可访问名含场景名+预置问题（testing-library 断言）

交付物

- [ ] `content/ai-scenes.ts` + `AiSceneCards` 交付，Hero 切换 import `AI_CTA` 的联调用例通过
- [ ] CI 全绿（快照、zod 负例、flag 一致性、axe）

## 8. 与 PRD 的对应

对应 1.3 产品要求"AI 助手首页入口与高频场景快捷提问"（CTA 文案 "Stuck in China? Ask now" 与 6 场景清单为 1.3 定稿项，假设 A4 待校）；不新增 1.4 数据模型实体。数据依赖：静态。与其他单元依赖：无（向 `homepage-hero` 提供 `AI_CTA` 契约）。
