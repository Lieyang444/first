# unify-spot-display-name-en

状态：**propose**。人是本轮裁决者：排查「热点城市卡片未显示」时，除根因（后端未起 → BFF 502 → 区块内 catch 降级骨架，属运维态非代码缺陷，见 tasks 0.1）外，明确要求「所有城市/地名展示统一处理，凡有英文名一律用英文显示，含数据映射、占位与空值处理」。

依赖：已归档的 `add-homepage-top-spots`（DTO/规范化/骨架）与 `redesign-homepage-overseas-market`（其 tasks 0.3 已把「榜单标题语言方案」记为**另开单元交付 `title_en`**；`homepage-top-spots` 规格第 148 行同处以「契约新增 `title_en` 或英文种子」为解锁条件）。本单元即该预留条款的兑现单元。

## Why

首页英文定位下，榜单卡可见地名取自上游 `title`，当前种子是中文专名（西湖、灵隐寺…），英文页面嵌中文卡是割裂产物。已生效的裁决 ③ 是「`title` 保留中文专名，`title_en` 另开单元交付」，与「一律英文」并不冲突而是互补：`title` 语义不动，展示层新增一条英文优先的解析路径。

真正的风险在实现位置。若在组件里各写各的 `item.title_en ?? item.title`，或在前端手工维护「西湖→West Lake」这类映射表，就会同时犯两条纪律：展示口径多点漂移、以及**编造数据**（仓库无任何权威英文地名来源）。所以本单元的核心交付不是"翻成英文"，而是**把地名解析收敛到唯一函数并如实定义它的数据边界**。

## What Changes

- **契约预留**：`TopSpotItem` 新增 `title_en`（`type: string, nullable`，**不进 required**）。语义是"英文展示名，后端另单元交付"；后端未交付时该字段缺席，前端行为与今日完全一致。
- **消费侧 DTO**：`topSpotSchema` 增 `title_en: z.string().min(1).nullish()`，`TOP_SPOT_FIELDS` 同步，镜像测试继续以契约为真值。
- **唯一解析入口**：`content/top-spots.ts` 导出 `spotDisplayName(item)`；`normalizeTopSpots` 把 `title_en` 的 `null`/空串/纯空白统一归一为缺席，回退判定只发生一处。
- **展示层接入**：`spot-card.tsx` 的可见标题（`:40`）与封面 `alt`（`:31`）同源于该函数，组件层不再直接读 `title`。
- **明确不改**：后端 Java、`scripts/seed_homepage.sql`、`title` 字段语义；前端 MUST NOT 内置任何地名翻译/转写表。

## Impact

- **必须保持绿**：`top-spots-contract.test.ts`（改契约即改镜像清单，二者同批）、`spot-card.test.tsx`、`spots-ranking.test.tsx`、`styling.test.mjs` 的零 CJK 断言。
- **后端侧的契约哈希锁（实测踩到）**：`OpenApiContractTest.contractHash_matchesLockedSnapshot` 把整份 yaml 的 SHA-256 锁成 `LOCKED_SHA256`，任何契约文本改动都会让后端套件变红，这是"变更即 diff 评审"的机器形态。本单元据此同步更新该锁值，并确认后端主代码与语义断言均未改动。
- **零 CJK 锁维持现状**：`styling.test.mjs:112-120` 先切片摘除 `#top-spots` 才通过。因后端 `title_en` 尚未交付，回退路径今日仍可能渲染中文，该摘除**不能在本单元取消**；解锁条件从"契约新增 `title_en`"收窄为"后端真实返回 `title_en` 或改英文种子"。
- **丢弃风险已排除**：`title_en` 若误入 required 或写成非空必填，全部存量中文数据会被 `normalizeTopSpots` 判非法并计入 `dropped`，表现为卡片凭空减少——比当前骨架更难查。故"可选可空 + 不丢条目"须有测试钉住。
- **城市维度仍不存在**：`spot` 表只有 `id/title/cover_url/published_at`，全仓 `city` 零命中。本轮所说"城市名"落点是卡片地名（景点专名）；真实城市字段需 DDL + VO + 契约 + DTO 四处同步，属另一个跨端单元，本单元不假装交付。
