# homepage-top-spots (delta)

## ADDED Requirements

### Requirement: 榜单地名展示名由单一解析函数给出并显式定义缺失回退
榜单卡的可见地名与封面 `alt` MUST 同源于 `content/top-spots.ts` 导出的唯一函数 `spotDisplayName`，组件层 SHALL NOT 直接读 `title` 自行组名。解析口径 SHALL 为：`title_en` 去空白后非空则取 `title_en`，否则回退 `title`。实现 MUST NOT 内置地名翻译表、音译或任何前端自造的英文名。`normalizeTopSpots` MUST 把 `title_en` 的 `null`、空串与纯空白统一归一为缺席，使回退判定只发生在一处；`title_en` 缺席或非法 MUST NOT 使该条目被丢弃。

#### Scenario: 上游提供英文名时展示英文
- **WHEN** 某条数据 `title` 为中文专名且 `title_en` 为非空字符串
- **THEN** 卡片可见标题与封面 `alt` 均为该 `title_en` 值，两处文本相同，且页面上该条不出现 `title` 的中文原文

#### Scenario: 英文名缺失或为空白时回退且不减卡
- **WHEN** 同一批 10 条数据分别以「`title_en` 缺席」「`title_en` 为 `null`」「`title_en` 为纯空白」三种形态渲染
- **THEN** 三种情况下卡片可见地名均等于该条 `title`，`items.length` 仍为 10、`dropped` 为 0，且日志不出现丢弃告警

#### Scenario: 实现侧不得自带地名映射
- **WHEN** 检索榜单展示链路的源码
- **THEN** 不存在任何中文到英文的地名字面映射（表、对象字面量或条件分支内的译名），唯一的语言切换依据是上游 `title_en` 字段

## MODIFIED Requirements

### Requirement: 消费侧 DTO 以契约真值定义并有镜像防漂移测试

`content/top-spots.ts` SHALL 以 zod 单点定义消费侧 DTO，并导出运行时可读的 `TOP_SPOT_FIELDS` 与 `TOP_SPOT_REQUIRED`；字段与可空性 MUST 等于契约 `TopSpotItem` 真值：`rank`（int≥1）、`source`（`auto`|`editorial`）、`spot_id`（string）、`title`（string）、`cover_url`（可选且可空）、`views_7d`（int≥0）、`title_en`（可选且可空）。`cover_url` 与 `title_en` 的可选可空以契约为准（design D-8）；`title_en` MUST NOT 进入 `TOP_SPOT_REQUIRED`，否则后端未交付该字段时存量条目会被整体判非法。本单元 MUST NOT 引入 codegen 工具链或 MSW（design D-3/D-4）。

#### Scenario: 契约与消费侧镜像不一致时 CI 失败

- **WHEN** `contracts/home-ranking.openapi.yaml` 的 `TopSpotItem` properties 或 required 被改动而 `TOP_SPOT_FIELDS`/`TOP_SPOT_REQUIRED` 未同步
- **THEN** 契约镜像测试读取该 yaml 并逐项比对，断言失败使 `make verify` 变红

#### Scenario: spot_id 以字符串承载

- **WHEN** 上游返回 `"spot_id":"88"`
- **THEN** 渲染与跳转均按字符串使用，全程不出现 `Number()`/`parseInt` 转换，且渲染的 href 含 `88`

#### Scenario: 后端未返回 title_en 时存量数据全部保留

- **WHEN** 上游响应条目完全不含 `title_en` 键
- **THEN** `normalizeTopSpots` 全部条目 parse 成功、`dropped` 为 0，展示名回退到 `title`

### Requirement: 榜单分区实现侧文案为英文且数据侧标题语言不变
榜单分区的**实现侧**可见文案（区块标题与辅助说明、`<ol>` 的 `aria-label`、名次徽章的 `sr-only` 语义、编辑位徽章文案）SHALL 全部为英文，与全站英文定位一致。上游契约字段 `title` 的**数据侧**语言 SHALL NOT 被改变（当前种子为中文专名）。展示名解析函数交付后，凡上游提供 `title_en` 的条目其卡面 MUST 为英文；但「首页可见文本零 CJK」断言在产物层仍 SHALL 以先摘除 `#top-spots` 整块为前提，其解锁条件 SHALL 收窄为「后端真实返回 `title_en` 或改英文种子」，而非「契约新增 `title_en`」。

#### Scenario: 实现侧文案英文、数据侧不参与断言
- **WHEN** 以中文标题且无 `title_en` 的上游数据渲染榜单区块
- **THEN** 区块标题、辅助说明、`aria-label`、名次与编辑位徽章的 `sr-only` 文本均为英文，卡片回退渲染上游 `title`，实现不做任何翻译或转写

#### Scenario: 零 CJK 断言的摘除前提在契约预留期不变
- **WHEN** 契约已声明 `title_en` 而后端尚未返回该字段，此时跑产物层零 CJK 断言
- **THEN** 该断言仍按现状摘除 `#top-spots` 后判定并保持通过，MUST NOT 因契约预留而提前收紧为全页断言
