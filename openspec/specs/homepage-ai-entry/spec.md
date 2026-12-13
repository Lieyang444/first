# homepage-ai-entry

## Purpose
首页 AI 助手引流区（PRD 1.3"AI 助手首页入口与高频场景快捷提问"）：RSC 静态直出的 6 场景卡区块（整卡单链接、`?q=` 预置问题透传）与 CTA 契约 `AI_CTA` 的唯一拥有者（Hero import 消费，不复制）；`FEATURES.AI_CHAT` 下区块与 Hero 主 CTA 同开同关。单元规格与设计论证见 `openspec/changes/archive/2026-12-13-add-homepage-ai-entry/`（含输入源 `openspec/homepage/homepage-ai-entry.md`；6 场景中文文案为 A4 暂定稿，定稿单点替换 `content/ai-scenes.ts`）。

## Requirements
### Requirement: AI 场景区块静态直出且 CTA 契约同源

首页 SHALL 渲染 `AiSceneCards` 区块（容器 `id="ai-scenes"`），含区块标题（h2）与恰好 6 张场景卡（签证材料/行程规划/交通出行/支付/语言/紧急求助，清单为 A4 暂定项），全部随 SSR 直出、零运行时取数。`content/ai-scenes.ts` SHALL 为 CTA 契约唯一拥有者：导出 `AI_SCENES`（zod 于模块加载校验长度恒 6、id 为封闭联合且不重复、label 2–8 字符、presetQuestion 5–200 字符）与 `AI_CTA = { label, href, presetQuestion }`（label 恒 "Stuck in China? Ask now"，href = `ROUTES.AI_CHAT`）；`hero.config.ts` 的 primaryCta SHALL import 引用 `AI_CTA` 而非复制字面量，且同屏该文案按钮有且仅有一个。

#### Scenario: 首屏 HTML 含全部 6 卡与契约同源的 Hero CTA

- **WHEN** 首页完成 SSR 且 `FEATURES.AI_CHAT=true`
- **THEN** 初始 HTML 中 `id="ai-scenes"` 容器内场景卡数为 6，且 `hero.config` 的 primaryCta label/href 与 `AI_CTA` 导出内容相等，合页渲染中 "Stuck in China? Ask now" 出现次数为 1

#### Scenario: 配置违反 zod 契约时模块加载即失败

- **WHEN** `AI_SCENES` 被改为 5 项、或某卡 presetQuestion 为空或超过 200 字符
- **THEN** 模块加载时 zod parse 抛错导致构建失败，不存在任何降级渲染路径

### Requirement: 场景卡跳转以 ?q= 透传预置问题

每张场景卡 SHALL 为整卡单链接（Card `asChild` 包 `next/link`），href SHALL 为 `ROUTES.AI_CHAT + '?' + URLSearchParams({ [AI_QUERY_PARAM]: presetQuestion })`，其中 `AI_QUERY_PARAM = 'q'` SHALL 定义于 `routes.ts`（与路由常量同文件的共享契约）。序列化后的 URL 总长 SHALL 由 zod 守卫在构建期保证 ≤2048 字节（`TextEncoder` 全量字节数）。

#### Scenario: 预置问题经序列化往返无损

- **WHEN** 对含中文、空格、问号的 presetQuestion 生成场景卡 href 并用 `new URL(href).searchParams.get('q')` 解析
- **THEN** 解析值与原 presetQuestion 逐字符相等，且 href 路径部分等于 `ROUTES.AI_CHAT`

#### Scenario: 超长预置问题被构建期拦截

- **WHEN** 某卡 presetQuestion 使生成的 href 全量 UTF-8 字节数超过 2048
- **THEN** zod 校验抛错、构建失败，该配置无法进入产物

### Requirement: AI_CHAT 特性开关下区块与 Hero 主 CTA 行为一致

`FEATURES.AI_CHAT`（`src/lib/features.ts`）SHALL 是 `AiSceneCards` 与 Hero 主 CTA 的唯一开关：flag 为 false 时二者 SHALL 同时不渲染且不留占位；二者 SHALL 消费同一模块常量（一致性由共享用例断言，而非各写各的判断）。

#### Scenario: flag 关闭时区块与主 CTA 同时消失

- **WHEN** `FEATURES.AI_CHAT=false` 时分别渲染 `AiSceneCards` 与 `HeroActions`
- **THEN** 前者输出不含 `id="ai-scenes"` 容器（整块不渲染），后者输出不含 "Stuck in China? Ask now" 链接

#### Scenario: flag 默认开启时双消费方均在场

- **WHEN** 默认配置（flag=true）渲染合页
- **THEN** 区块容器与主 CTA 链接同时存在于输出中

### Requirement: 场景卡可访问性结构

场景列表 SHALL 使用 `<ul aria-label="AI 助手快捷场景">`；每卡链接的可访问名 SHALL 为场景名 + 预置问题的 `sr-only` 拼接；图标 SHALL `aria-hidden`；区块标题 SHALL 为 h2 且不破坏页面唯一 h1。

#### Scenario: 读屏可访问名包含完整语义

- **WHEN** 渲染区块并查询列表内链接的可访问名
- **THEN** 每个链接的可访问名同时包含该卡场景名与预置问题全文，且列表容器带 aria-label "AI 助手快捷场景"

#### Scenario: 装饰图标与标题层级不干扰结构

- **WHEN** 检查区块静态标记
- **THEN** 全部 6 个场景图标带 `aria-hidden="true"`，区块标题为 `h2`，整页 `h1` 数量仍为 1
