# homepage-feature-nav

## Purpose
首页三卡功能导航区块（社区 / 景点攻略 / AI 助手）：RSC 静态直出、卡契约 `content/feature-nav.ts` 的唯一拥有者（zod 构建期校验，声明序即渲染序），AI 卡与 `homepage-hero` 主 CTA、`homepage-ai-entry` 区块构成 `FEATURES.AI_CHAT` 的第三个消费方；网格按可见卡数 3-2-1 自适应补位。单元规格与设计论证见 `openspec/changes/archive/2026-12-13-add-homepage-feature-nav/`（含 D-1 目标页 404 预期、D-2 FeatureKey/ALWAYS 口径、D-6 中文文案暂定稿——定稿单点替换 `content/feature-nav.ts` 字面量）。

## Requirements
### Requirement: 功能导航三卡静态直出且顺序 href 为声明序契约

首页 SHALL 渲染 `FeatureNav` 区块（容器 `id="feature-nav"`，RSC 零取数），卡配置 SHALL 为 `content/feature-nav.ts` 构建期常量：`FEATURE_NAV_CARDS` 恰 3 张（id 封闭联合 `community|guides|ai` 不重复、title 2–8 字符、subtitle 5–40 字符、href 为 `Route` 类型），渲染顺序 SHALL 恒为声明序（社区 → 景点攻略 → AI 助手，href 依次 `ROUTES.COMMUNITY`/`ROUTES.GUIDES`/`ROUTES.AI_CHAT`，`/community`、`/spots` 由本能力首次定义于 `routes.ts`）。每张卡 SHALL 为整卡单链接（Card `asChild` 包 `next/link`，产物为真实 `<a href>`），隐藏卡 SHALL 缺席而不重排。

#### Scenario: 三 flag 全开时首屏 HTML 含声明序三卡

- **WHEN** 首页完成 SSR 且全部关联 flag 为真
- **THEN** `id="feature-nav"` 内链接数为 3，href 序列等于 `['/community','/spots','/assistant']`（即 ROUTES 值），每个链接为真实 `<a>` 元素

#### Scenario: 卡片配置违反 zod 契约时模块加载即失败

- **WHEN** 卡配置含未知 id、或 subtitle 超 40 字符、或 title 少于 2 字符
- **THEN** 模块加载时 zod parse 抛错导致构建失败，无任何降级渲染路径

### Requirement: AI 卡 flag 联动与三消费方一致性

导航 AI 卡 SHALL 经 `visibleNavCards`（flag 过滤纯函数）消费 `FEATURES.AI_CHAT`（`flag` 字段类型为 `keyof FEATURES | 'ALWAYS'`，恒真卡用 `'ALWAYS'`），与 `homepage-hero` 主 CTA、`homepage-ai-entry` 区块构成同一 flag 的三个消费方——flag=false 时三者 SHALL 同时消失（一致性由 `flag-consistency.test.tsx` 合页用例统一断言）。过滤后 0 卡时整个区块 SHALL 不渲染并输出一次 WARN 日志（防 flag 全误关）；1 卡时 SHALL 通栏渲染。

#### Scenario: flag=false 时三消费方同消失而恒真卡在场

- **WHEN** `FEATURES.AI_CHAT=false` 时渲染 HeroActions、AiSceneCards 与 FeatureNav
- **THEN** Hero 主 CTA 与 `id="ai-scenes"` 区块不存在，且 FeatureNav 输出不含 `/assistant` 链接而含 `/community` 与 `/spots` 两卡

#### Scenario: 默认 flag 下三消费方均在场合页一致

- **WHEN** 默认配置（flag 全真）渲染合页
- **THEN** 主 CTA、场景卡区块与导航三卡同时在场，且 "Stuck in China? Ask now" 文案在合页中仍仅出现一次（导航卡文案不复用 CTA 文案）

#### Scenario: 过滤后 0 卡时区块不渲染并告警一次

- **WHEN** `visibleNavCards` 在给定 flag 配置下过滤结果为空
- **THEN** 输出一次 `console.warn`，且区块渲染为 null（无容器节点）

### Requirement: 网格随卡数自适应不留孤列

卡片网格 SHALL 为容器恒 `grid-cols-1 md:grid-cols-2 lg:grid-cols-3`、卡项 col-span 按 (total, index) 计算（`gridItemClass` 纯函数）：total=3 时第三张 `md:col-span-2 lg:col-span-1`（768 通栏、1366 回三列等宽）；total=2 两列均分；total=1 通栏。任何卡数下 SHALL 不出现孤立空列。

#### Scenario: 三档卡数的类名表驱动断言

- **WHEN** 对 (total,index) ∈ {(3,0),(3,1),(3,2),(2,0),(2,1),(1,0)} 计算 `gridItemClass`
- **THEN** 仅 (3,2) 与 (1,0) 返回含 `md:col-span-2 lg:col-span-1` 的类，其余返回无 col-span 的类

#### Scenario: 渲染产物类名与纯函数一致

- **WHEN** 渲染默认三卡区块
- **THEN** 容器含 `grid-cols-1`/`md:grid-cols-2`/`lg:grid-cols-3` 类，第 1/2/3 个 `li` 的类分别等于 `gridItemClass(3,0)`/`gridItemClass(3,1)`/`gridItemClass(3,2)`

### Requirement: 导航卡可访问性结构

列表 SHALL 使用 `<ul aria-label="功能导航">`；每卡链接的可访问名 SHALL 为"标题：副文案"的 `sr-only` 拼接；图标 SHALL `aria-hidden`；区块 SHALL 不产出 `h1`（页面唯一 h1 由 Hero 保持）。

#### Scenario: 读屏可访问名包含标题与副文案全文

- **WHEN** 渲染区块并读取各链接的可访问名（文本流）
- **THEN** 每个链接的文本同时含该卡标题与副文案全文，列表容器带 aria-label "功能导航"

#### Scenario: 装饰图标与标题层级不干扰结构

- **WHEN** 检查区块静态标记
- **THEN** 全部可见卡图标带 `aria-hidden="true"`，区块内无 `h1` 节点
