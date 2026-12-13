# homepage-top-spots (delta)

## ADDED Requirements

### Requirement: 榜单分区实现侧文案为英文且数据侧标题语言不变
榜单分区的**实现侧**可见文案（区块标题与辅助说明、`<ol>` 的 `aria-label`、名次徽章的 `sr-only` 语义、编辑位徽章文案）SHALL 全部为英文，与全站英文定位一致。上游契约字段 `title` 的**数据侧**语言 SHALL NOT 在本单元改变（当前种子为中文专名），因此本单元 SHALL NOT 断言榜单卡标题为非 CJK——该断言的解锁条件是契约新增 `title_en` 或英文种子，另开单元交付。

#### Scenario: 实现侧文案英文、数据侧不参与断言
- **WHEN** 以中文标题的上游数据渲染榜单区块
- **THEN** 区块标题、辅助说明、`aria-label`、名次与编辑位徽章的 `sr-only` 文本均为英文，且卡片仍原样渲染上游 `title`，实现不做任何翻译或转写

## MODIFIED Requirements

### Requirement: 榜单结构与徽章的可访问性语义
`SpotsRanking` SHALL 渲染 `SectionHeader`（英文标题，辅助说明含"last 7 days"）与 `<ol aria-label="Top 10 spots this week">`，每卡为 `Card asChild` 包 `next/link` 的整卡单链接，卡内 MUST NOT 出现第二个可聚焦元素。`RankBadge` 的数字 MUST `aria-hidden` 并配英文 `sr-only`"Rank x"；编辑位徽章 MUST 仅在 `source==='editorial'` 出现、可见文案为英文且附英文 `sr-only` 说明；装饰图标 MUST `aria-hidden`。

#### Scenario: editorial 条目双徽章且位置与接口一致
- **WHEN** 10 条数据中 `rank` 为 3 与 7 的两条 `source='editorial'`
- **THEN** 仅这两张卡含英文编辑位徽章，其所在列表项序号为第 3 与第 7 个 `li`，其余 8 张卡不含该徽章

#### Scenario: 列表语义与单链接结构
- **WHEN** 检视区块直出 HTML
- **THEN** 存在带 `aria-label="Top 10 spots this week"` 的 `<ol>`、其 `li` 数等于卡数、每张卡内 `<a>` 数为 1 且该 `<a>` 内不存在 `<button>` 或第二个 `<a>`，且每个不含 `aria-hidden` 的 `<svg>` 数为 0

### Requirement: 浏览量格式化按万以下千分位万以上万位
（需求名保留历史措辞以维持规格内引用稳定；本单元只改单位字形，不改语义。）`components/home/views-label.tsx` SHALL 导出唯一格式化函数：`<10000` 用千分位（`0`→`0`、`999`→`999`、`9876`→`9,876`）；`≥10000` 用英文数量单位 `x.xK` 且一位小数**向下取整**（`10000`→`10.0K`、`12999`→`12.9K`、`999999`→`999.9K`）；`≥1000000` 用 `x.xM` 同规则向下取整（`1500000`→`1.5M`）。MUST NOT 向上进位；缩写阈值（10000）、向下取整方向与一位小数三点语义 MUST NOT 因单位改英文而改变。负数或非整数视为非法条，由规范化路径丢弃。

#### Scenario: 边界值格式化
- **WHEN** 依次以 0、999、9876、10000、12999、999999、1500000 渲染 `ViewsLabel`
- **THEN** 输出文本依次为 `0`、`999`、`9,876`、`10.0K`、`12.9K`、`999.9K`、`1.5M`
