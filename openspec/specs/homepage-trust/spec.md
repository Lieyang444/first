# homepage-trust Specification

## Purpose

首页的信任建立层，管两件事：`#how-it-works` 使用流程分区（有序步骤讲清从提问到落地的路径，纯静态直出、零取数）与社会证明分区（MAY 提供，但条目必须来自带可追溯 `source` 的真实素材，数组为空即整块不渲染）。本 capability 由 `redesign-homepage-overseas-market` 单元建立：它把"讲清怎么用"从英文内容层拆成独立可验收的分区，同时把"凭什么信你"锁成 MUST NOT 臆测的闸口——对海外首访用户，编造的评价与合作方标识是净负资产，因此宁可留白也不占位。单元规格与设计论证见 `openspec/changes/archive/2026-12-13-redesign-homepage-overseas-market/`。

## Requirements

### Requirement: 使用流程分区
首页 SHALL 提供 `id="how-it-works"` 使用流程分区，以有序步骤（3~4 步）说明从提问到落地的路径，步骤数据 SHALL 集中于 `content/` 并经构建期 zod 校验、文案为英文；该分区 SHALL 使用 `<ol>` 语义、区块标题为唯一 `h2`，且 SHALL NOT 引入新的取数请求（纯静态直出）。分区位置 SHALL 位于亮点区块之后、且不移动任何既有区块的 `id` 与相对次序。

#### Scenario: 步骤静态直出且语义正确
- **WHEN** `npm run build` 后检查首页 HTML
- **THEN** `#how-it-works` 内为 `<ol>`，列表项数在 3~4 之间，区块含唯一 `h2`

#### Scenario: 零网络请求
- **WHEN** 渲染该分区
- **THEN** 不产生任何运行时 fetch，SSR HTML 已含全部步骤文案

### Requirement: 社会证明仅在具备真实素材时渲染
首页 MAY 提供社会证明分区（用户评价或合作方），但其条目 SHALL 来自 `content/` 构建期常量且每条 MUST 带可追溯的 `source` 字段；数组为空时该分区 SHALL 整块不渲染。任何情况下 SHALL NOT 由实现方生成、改写或臆测评价与合作方名称。

#### Scenario: 无素材即整块消失
- **WHEN** 素材数组为空
- **THEN** 构建产物中不含社会证明分区，且不留空容器或占位骨架

#### Scenario: 条目可追溯
- **WHEN** 以含条目的素材渲染
- **THEN** 每条渲染结果均带 `source` 对应的可见署名或来源标注
