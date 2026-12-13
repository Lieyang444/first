# redesign-homepage-overseas-market

状态：**propose 待批准**。人已在对话中裁决「市场转向海外」（首页唯一定位面向海外用户，中文文案退役）；本单元尚未开工，且有两项素材依赖未解（见 Blocked）。

依赖：已归档的 homepage 系列（hero / ai-entry / feature-nav / data-aggregation / top-spots / site-chrome）。本单元**会推翻既有单元的锁定断言与规格口径**，属刻意改判，不是回归。

## Why

现首页的定位是「人被困在中国」的中文视角：定稿主 CTA `Stuck in China? Ask now`、Hero 标题 `Stuck in China? Ask your AI copilot.`、区块标题「7 天最热点 / 为什么直接问它 / 卡在中国问题？直接问」。这套语义面向中文用户，翻成英文后对不在中国的海外用户并不成立。人已确认产品面向海外市场，需要英文文案 + 简洁现代充分留白的国际审美 + 海外习惯的页脚（隐私政策 / 联系方式 / 社媒）。

## What Changes

- **定位与文案语言**：首页全站英文定稿；核心价值主张与目标用户需在 design 阶段重写为面向海外旅行者（现 `openspec/homepage/*` 输入规格的中文定位需同步改判）。
- **区块结构**：保留 Hero / 榜单 / 亮点 / AI 场景 / 功能导航 / 页脚的可复用骨架，新增「使用流程（how it works）」分区；社会证明分区**先以如实标注的示例位交付**（见 Blocked）。
- **视觉风格**：由现有深色渐变 + 极光光晕，转向浅色为主、充分留白、低饱和、克制动效。`fx-*` 令牌与 `--color-brand-*` 需重定义。
- **页脚**：三组链接 + 社媒 + 法务链接（`/privacy`、`/terms`、`/contact`）。这三条路由当前不存在，MUST 同批建承载页，否则新增三条死链。
- **不改**：后端契约字段语义、榜单取数形态、`Suspense` 边界、锚点单源与 `navHref()` 纪律、`FEATURES.*` 门控语义。

## Impact

- **必然推翻的锁定断言**（改判须逐条列出并同步改测试，不得静默）：`src/__tests__/styling.test.mjs:96`、`:114`（`>Stuck in China? Ask now<` 整页恰一次）、`ai-scenes.test.tsx:11`（inline snapshot）、`flag-consistency.test.tsx:47`、`:58`；以及 `homepage-hero` 规格「主 CTA 文案 SHALL 精确等于品牌定稿 `"Stuck in China? Ask now"`（快照锁定）」整条需求口径。
- **数据面连带**：`contracts/home-ranking.openapi.yaml` 与 dev 种子只有中文 `title`（西湖、灵隐寺…）。英文首页嵌中文卡片是割裂产物——需要 `title_en` 之类的展示字段或英文种子，属跨端改动（后端 DTO + yaml + 契约镜像测试 + `scripts/seed_homepage.sql`）。
- **视觉连带**：`homepage-site-chrome` 的顶栏对比度口径（静止 `/70` 深底保 AA）建立在深色顶栏上；转浅色顶栏需重算对比度并重测。
- **i18n 范围外**：本单元做「英文为唯一定位」，不做中英双语切换（人否掉了双市场方案）。

## Blocked（需人提供，否则相应分区只能标 TODO 不得上线）

- **社会证明素材**：仓库无任何用户评价或合作方数据，页脚现明写「演示项目 · 榜单数据来自本地开发种子，非真实浏览器」。伪造 `Trusted by …` 或编造 testimonial 属虚构事实，AI 不得自行生成；需真实内测语录 / 合作方名，或书面同意「示例位 + 页面如实标注 demo」。
- **法务页主体信息**：隐私政策与联系方式需真实运营主体、数据处理说明与联系邮箱；当前站内除首页外全部 404，无承载页。
