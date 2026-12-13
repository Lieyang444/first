# homepage-hero — 首页 Hero 区完整规格

> **口径改判（2026-12-13，change: redesign-homepage-overseas-market）**：本文件 §1 的主 CTA `"Stuck in China? Ask now"`、次级引导「浏览热门景点」及隐含的「中文用户」定位**已失效**——产品转向海外市场（面向入境中国的海外旅行者），首页文案统一英文定稿，新值见该 change 的 design D-1b。本文件其余结构性要求（RSC 直出、唯一 `h1`、`next/image` 兜底、断点档位）继续有效。保留原文是为可追溯，勿据其恢复旧文案。

单元索引与其余 5 单元见同目录 `README.md`。技术栈约束：React + Next.js App Router（RSC 优先）、Tailwind CSS + shadcn/ui、mobile-first 响应式、图片一律 `next/image`。

## 1. 模块边界

### 包含（In Scope）
- Hero 区块服务端渲染：品牌标题（`h1`）、副标题、背景视觉、主 CTA、次级锚点引导。
- 主 CTA：品牌定稿文案 "Stuck in China? Ask now"，跳 AI 助手路由（`ROUTES.AI_CHAT`，常量与 `homepage-ai-entry` 单元共享，本单元只挂链接、不实现目标页）。
- 次级引导："浏览热门景点"，页内平滑滚动至 `#top-spots`（`homepage-top-spots` 单元挂载的锚点）。
- 背景图 `next/image` 优化：`priority` + `fetchpriority=high`、响应式 `sizes`、加载完成前以品牌渐变兜底。
- 断点适配：375 / 768 / 1366 三档（mobile-first，向上覆盖）。
- 文案与资源集中于 `content/hero.config.ts` 构建期常量，改文案 = 一次代码提交。

### 不包含（Out of Scope，且不在其余任何单元）
- 个性化 Hero（按登录态/访问历史变化）、多语言文案、A/B 文案实验、视频/动效背景。
- Hero 文案的运营后台可配（若 PRD 1.3 定稿要求可配，则本单元数据依赖升格为 API，另立变更）。
- AI 助手会话页、`#top-spots` 榜单区本体的任何实现。

## 2. 核心场景

正常路径

- WHEN 任意访客（含匿名、未登录）首次访问首页 THEN 首屏 HTML 即包含标题、副标题与主 CTA（RSC 直出，无客户端取数） AND Hero 背景图以 `priority` 加载、携带 `srcset/sizes`（mobile-first 宽度档位 375/768/1366）。
- WHEN 视口宽度为 375px THEN 版式回落为单列：标题 clamp 两行、CTA 通栏、触达区域 ≥44×44px AND 背景图命中 `sizes` 的移动端裁切档。
- WHEN 访客点击主 CTA THEN 跳转 `ROUTES.AI_CHAT`（`next/link`，hover 即 prefetch） AND 与 `homepage-ai-entry` 的预置问题 query 约定一致（`?q=` 可选参数原样透传）。
- WHEN 访客点击次级引导 THEN 页面平滑滚动至 `#top-spots` AND 该滚动为纯页内行为，无路由变化、无新增请求。

异常路径

- WHEN 背景图请求失败或超时 THEN 品牌渐变 `fallbackGradient` 始终可见（渐变先绘制为底层、图片 fade 叠加其上） AND 布局零偏移（CLS = 0）、无破图标占位。
- WHEN 浏览器禁用 JS 或 hydration 失败 THEN 标题、副标题仍完整可读，主/次 CTA 仍为真实 `<a>` 可点击 AND 页面不因 Hero 区块脚本报错而白屏。
- WHEN 配置传入超长文案（title > 60 或 subtitle > 160 字符）THEN 构建期校验报错拦截（CI 失败） AND 运行态样式兜底为 `line-clamp` 截断，容器不产生横向溢出。
- WHEN 锚点目标 `#top-spots` 尚未挂载（榜单单元未部署/接口降级移除区块）THEN 点击次级引导无 JS 报错 AND 页面停留在原位。

## 3. 数据结构

组件划分：`HeroSection`（RSC，唯一对外入口）内部组合 `HeroBackground`（`next/image`）、标题组、`HeroActions`（shadcn/ui `Button` + `asChild` 包 `next/link`）。全部配置为构建期常量，无运行时取数，因此 Props 契约即 `hero.config.ts` 的类型契约：

```ts
// content/hero.config.ts
export interface HeroContent {
  title: string;                    // 必填；≤60 字符；渲染为页面唯一 h1
  subtitle: string;                 // 必填；≤160 字符；p 标签
  primaryCta: {
    label: string;                  // 必填；≤24 字符；定稿文案，快照测试锁定
    href: Route;                    // 必填；类型收紧为 ROUTES 常量联合类型，禁止裸字符串
  };
  secondaryCta?: {                  // 可选；不配置则整条次级引导不渲染
    label: string;                  // ≤20 字符
    anchorId: string;               // 默认 "top-spots"；仅允许 [a-z0-9-]{1,64}
  };
  background: {
    desktopSrc: StaticImageData;    // 必填；建议 1366w 源图，webp/avif 由构建产出
    mobileSrc?: StaticImageData;    // 可选；缺省时用 desktopSrc + sizes 裁切
    alt: string;                    // 必填；描述性文案，禁止空串（装饰性场景应改传渐变而非图片）
  };
  fallbackGradient: string;         // 必填；Tailwind 渐变类名字符串，如 "from-sky-600 to-indigo-700"
}

// app/(home)/page.tsx 调用处
<HeroSection content={HERO_CONTENT} />
```

约束与校验：长度与字符集约束在 `hero.config.ts` 导出处以 zod `parse` 于模块加载时执行（构建/CI 即失败）；`href` 通过 `ROUTES` 常量对象的 `typeof` 派生类型收窄；组件内部对 `HeroContent` 之外的展示细节（间距、字号 clamp、层级）不提供额外 Props，避免样式旁路。

## 4. ACCEPTANCE Checklist

功能与内容

- [ ] `title/subtitle/primaryCta.label` 与品牌定稿逐字符一致（vitest 快照测试，label 精确等于 "Stuck in China? Ask now"）
- [ ] 主 CTA `href === ROUTES.AI_CHAT` 且渲染为 `<a>`（单测）；hover 触发 prefetch（Playwright network 断言）
- [ ] 次级 CTA 滚动至 `#top-spots`；锚点缺失时点击无 console error（Playwright 两例）
- [ ] 配置超长文案时构建失败（CI 负例用例）

性能与图片

- [ ] Lighthouse（模拟 Fast 3G / 4×CPU throttle）LCP < 2.5s 且 LCP 元素为 Hero 标题或背景图（二者取设计定稿其一，报告留档）
- [ ] CLS < 0.1；移除背景图资源后渐变兜底可见、CLS 仍 < 0.1（DevTools 断网复现）
- [ ] 背景 `img` 携带 `fetchpriority="high"`、正确 `sizes` 与 srcset（HTML 快照断言）

响应式与可访问性

- [ ] 375/768/1366 截图对比无非预期溢出、截断（Playwright project 三档）
- [ ] 移动端 CTA 触达区域 ≥44×44px（boundingBox 断言）
- [ ] axe 扫描 0 violation：`h1` 唯一、图片 alt 生效、色彩对比度 AA
- [ ] 禁用 JS 后标题/CTA 可见可点（Playwright `javaScriptEnabled: false` 用例）

交付物

- [ ] `HeroSection` 组件 + `hero.config.ts` + 常量文件 `ROUTES` 合入，Storybook 或演示页可见两档视口表现
- [ ] CI 含上述全部自动化用例，全绿

## 5. 与 PRD 的对应

对应 1.3 产品要求"首页首屏品牌传达与主转化入口"；不触及 1.4 数据模型（无实体、无接口）。数据依赖：静态。与其他单元依赖：无（仅共享 `ROUTES` 常量文件，不构成顺序依赖）。
