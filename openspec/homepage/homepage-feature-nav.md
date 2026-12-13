# homepage-feature-nav — 功能导航栏（三张入口卡片）完整规格

> 首页功能导航区：旅游社区、景点攻略、AI 助手三张一级入口卡片。模块定位与目标：在首屏之后的"浏览深度 2"位置承接未转化访客，把首页流量显式分流到三大产品域，让"这不是我想要的板块"的访客一键离开首页去对的地方。技术约束同 `homepage-hero.md`（React + Next.js App Router、Tailwind CSS + shadcn/ui、mobile-first、next/image）。

## 1. 模块边界

### 包含（In Scope）
- 导航区块 `FeatureNav`：三张入口卡 `community / guides / ai`，每卡含图标、标题、一句副文案、指向域根路由的链接。
- 卡片配置为构建期常量 `content/feature-nav.ts`，经 `FEATURES` feature flag 过滤（AI 卡可随区域灰度隐藏，假设 A5）。
- 卡数变化（3/2/1）时网格自动自适应（grid 列数规则见 §5）。
- 可访问性：卡片为真实 `<a>`（可新标签打开、焦点可达、可访问名完整）。

### 不包含（Out of Scope，且不在其余任何单元）
- 三大域目标页（社区列表 `/community`、攻略域 `/spots`、AI 会话 `/ai`）的内容与实现。
- 导航卡个性化排序、后台可配卡片管理、卡片点击埋点看板。
- feature flag 平台本身（构建期 env 注入为项目既有能力）。

## 2. 页面结构与交互流程

```
app/(home)/page.tsx
└─ <FeatureNav />                          (RSC，无取数；容器 id="feature-nav")
   └─ <ul class="feature-grid">
      └─ <FeatureCard ×(1..3)>             (shadcn/ui Card asChild 包 next/link)
         ├─ FeatureIcon                   lucide 图标，aria-hidden
         ├─ 标题                           单行（社区 / 景点攻略 / AI 助手）
         └─ 副文案                         两行 line-clamp，一句价值说明
```

交互流程：SSR 直出 → 访客点卡进入对应域根路由（hover prefetch）；`FEATURES.AI_CHAT=false` 构建产物中 AI 卡与 `homepage-ai-entry` 场景卡区块同时不存在（同一 flag，断言见 §7）。

## 3. 核心场景

正常路径

- WHEN 三 flag 全开 THEN 渲染 3 张卡、href 依次为 `ROUTES.COMMUNITY`、`ROUTES.GUIDES`、`ROUTES.AI_CHAT` AND 卡顺序恒为 社区 → 景点攻略 → AI 助手（顺序为 1.3 定稿项，不随 flag 变化重排，隐藏即缺席）。
- WHEN 访客 hover 任一卡 THEN `next/link` prefetch 触发 AND 卡片进入 hover 视觉态（位移 2px + 阴影加深，信息不依赖 hover）。
- WHEN 访客以"新标签打开"方式点击 THEN 打开对应域根路由（真实 `<a href>`，非 JS 路由劫持）。

异常路径

- WHEN `FEATURES.AI_CHAT=false` THEN 仅渲染 2 卡 AND 网格回落为两列（不留空列），与 ai-entry 区块消失行为一致（共享用例断言）。
- WHEN 过滤后卡数为 1 THEN 单卡通栏渲染不留孤列 AND 若 flag 配置致 0 卡，整个区块不渲染且构建输出 WARN 日志（防止全误关）。
- WHEN 卡 href 指向的路由在项目内不存在 THEN CI 死链检查（`next build` 后 link crawl）失败拦截 AND 该检查同时覆盖 `ROUTES` 常量重命名引起的漂移。
- WHEN 副文案超 2 行 THEN `line-clamp-2` 截断 AND 容器无横向溢出（长词 `break-words`）。

## 4. 数据结构

```ts
// content/feature-nav.ts —— 构建期常量，zod 于模块加载校验
interface FeatureNavCard {
  id: "community" | "guides" | "ai";       // 封闭联合类型
  title: string;                           // 2..8 字符
  subtitle: string;                        // 5..40 字符，两行 clamp
  icon: LucideIcon;                        // 装饰性，aria-hidden
  href: Route;                             // 各自 ROUTES 常量，类型收窄
  flag: FeatureKey;                        // 关联 FEATURES 键；恒真 flag 用 "ALWAYS"
}

const FEATURE_NAV_CARDS: readonly FeatureNavCard[3];
// 渲染前：FEATURE_NAV_CARDS.filter(c => FEATURES[c.flag])，顺序保持声明序
```

约束：`FeatureCardProps { card: FeatureNavCard }`；`FeatureKey` 与 `FEATURES`（`lib/flags.ts`，构建期 env 派生）同源；新增卡必须扩展 `id` 联合类型并更新本规格。

## 5. 响应式与可访问性

- 375px：单列纵排（卡高 ≥64px、tap 区达标）；768px：两列（2 卡两列、3 卡第二行通栏第三卡）；1366px：三列等宽。
- 列表 `<ul>` + `aria-label="功能导航"`；链接可访问名 = 标题 + "：" + 副文案（`sr-only` 拼接），读屏可理解目标域；图标 `aria-hidden`。
- 焦点环、hover 位移与两榜卡/场景卡同族款式；键盘 Tab 序 = 视觉序。
- 对比度：副文案 ≥ AA-large；hover 态文字与底色对比不降级。

## 6. 依赖与复用关系

- 无单元依赖（静态，完全并行）。与 `homepage-ai-entry`、`homepage-hero` 共享 `FEATURES.AI_CHAT` flag 与 `ROUTES.AI_CHAT` 常量——共享常量文件不构成顺序依赖，但三者的 flag 一致性由本单元 §7 的合页用例统一断言。
- 复用：shadcn/ui `Card`、`SectionHeader`（可选标题，1.3 若要求区块标题则启用，默认无标题纯三卡）、`ROUTES`/`FEATURES` 常量。
- 被依赖：无。`ROUTES.COMMUNITY`、`ROUTES.GUIDES` 常量本单元首次定义。

## 7. ACCEPTANCE Checklist

功能

- [ ] 三卡 href 分别等于 `ROUTES.COMMUNITY/GUIDES/AI_CHAT`，渲染顺序为声明序（vitest）
- [ ] 真实 `<a href>` 断言（新标签打开可用）；hover prefetch（Playwright network）
- [ ] `FEATURES.AI_CHAT=false` 构建：AI 卡消失、两列自适应、ai-entry 区块同消失（合页一致性用例）
- [ ] flag 全关 → 区块不渲染 + 构建 WARN；zod 负例（未知 id / 超长副文案）构建失败
- [ ] CI 死链检查覆盖三卡 href（`next build` 后 link crawl 通过）

响应式与可访问性

- [ ] 375/768/1366 截图对比：3/2/1 卡三种网格形态均无孤列、无溢出
- [ ] axe 扫描 0 violation；可访问名 = 标题+副文案（testing-library 断言）
- [ ] 卡 tap 区域 ≥44px（boundingBox 断言）

交付物

- [ ] `content/feature-nav.ts` + `FeatureNav` 合入 `app/(home)/page.tsx`
- [ ] CI 全绿（死链、flag 一致性、axe、截图对比）

## 8. 与 PRD 的对应

对应 1.3 产品要求"首页功能分区导流（社区/攻略/AI 三域）"；不触及 1.4 数据模型。数据依赖：静态。与其他单元依赖：无（与 hero/ai-entry 共享 `FEATURES`、`ROUTES` 常量，合页 flag 一致性用例归本单元）。
