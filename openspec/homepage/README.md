# wanderchina 首页 — 开发规格单元索引

首页拆分为 6 个可独立开发、测试与交付的 spec 单元，均已展开为完整规格。每个单元文档结构统一：模块定位与目标（引言）、1 模块边界（包含/不包含）、2 页面结构与交互流程（后端单元为服务结构与数据流）、3 核心场景（WHEN/THEN/AND，正常+异常）、4 数据结构、5 响应式与可访问性、6 依赖与复用关系、7 ACCEPTANCE Checklist、8 与 PRD 的对应。技术约束：React + Next.js App Router、Tailwind CSS + shadcn/ui、mobile-first、next/image；后端单元遵循项目 MySQL/迁移规范。

## 单元总表

| 文件 | 一句话描述 | 数据依赖 | 依赖其他单元 |
|---|---|---|---|
| `homepage-hero.md` | 首屏品牌 Hero 区与主 CTA | 静态 | 无 |
| `homepage-top-spots.md` | 热门景点榜 Top 10（近 7 天攻略浏览量倒序） | 需要 API | 有：data-aggregation |
| `homepage-hot-posts.md` | 热门问题/帖子流 Top 10（回复数倒序） | 需要 API | 有：data-aggregation |
| `homepage-ai-entry.md` | AI 助手入口 + 6 场景卡（含固定 CTA "Stuck in China? Ask now"） | 静态 | 无 |
| `homepage-feature-nav.md` | 功能导航栏（社区/攻略/AI 三卡） | 静态 | 无 |
| `homepage-data-aggregation.md` | page_view_stats 聚合 + recommend_slots 推荐位（榜单唯一数据源） | 需要 API | 无（被两榜依赖） |

> 实际落位：`openspec/homepage/`（对应原始规格命名 `specs/homepage-xxx.md`）。

## 依赖拓扑与建议顺序

```
homepage-data-aggregation ──┬── homepage-top-spots
                            └── homepage-hot-posts
homepage-hero / homepage-ai-entry / homepage-feature-nav   （完全并行，零依赖）
```

关键路径：先冻结 data-aggregation 的两个接口契约（含 OpenAPI schema），两个榜单元即可对 mock 并行开发；三个静态单元随时可做。页面装配（六区块同页组合、错误边界、骨架屏）为前端 page 层任务，在各单元交付后一次完成，不单列单元。

## 全局 Out of Scope（明确不在任何单元内）
注册登录与用户体系、搜索、攻略/帖子详情页与内容创作流、AI 助手对话主流程、埋点采集 SDK 与实时流、分类榜与个性化推荐、推荐位管理后台 UI、多语言、A/B 实验、独立榜单页。

## 假设清单（PRD 1.3 / 1.4 原文未在工作区提供，以下按 query 信息 + 合理假设撰写，需对照 PRD 校对）
- A1 Hero 文案不可后台配置；若 1.3 要求可配则升为 API 依赖。
- A2 景点榜窗口 = 近 7 个自然日（T-7..T-1，不含当天）；并列按发布时间倒序。
- A3 热帖榜无时间窗（全量回复数）；并列按发布时间倒序。
- A4 六个场景的清单暂按 签证材料/行程规划/交通出行/支付/语言/紧急求助，以 1.3 定稿为准。
- A5 卡片灰度用构建期 feature flag。
- A6 统计时区固定单一时区（建议与部署域一致），T+1 跑批。
- A7 浏览量事件入库为平台既有能力，本规格只定义聚合与读出口。
- 数据模型字段（page_view_stats/recommend_slots 列名、hot-posts 回复计数字段）为 1.4 概要风格的最小假设，落库前按 1.4 原文对齐。
