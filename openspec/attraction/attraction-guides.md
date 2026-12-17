# attraction-guides — 景点攻略（P0）完整规格

> 模块定位与目标：把景点攻略做成**外国游客视角、带最后验证日期的可执行说明书**。每篇攻略由两段结构化事实（Before You Go 出发前决策 / 实用信息卡 到达后可执行）加一篇正文构成，且 MUST 携带一个由内容生产者显式承诺的 `last_verified_at`；该日期是攻略区别于普通旅游内容的唯一可信度凭证，也是 AI 助手检索时判定"这条信息还能不能用"的依据。本能力同时是 AI 助手 RAG 的核心语料来源：发布态攻略以幂等、自包含、带验证日期的语料块单向输出给向量化管道。单元形态：后端服务 + 纯 API（无管理界面，无前端页面）。

> 格式说明：分节骨架沿用仓库能力文档先例 `openspec/homepage/homepage-*.md`（模块边界 / 数据 / 依赖 / 验收），验收条目沿用 auth 规格 delta 的 `WHEN`/`THEN` 两行式（`openspec/changes/add-user-authentication/specs/authentication/spec.md`），并遵守 `openspec/AGENTS.md:41-45` 的三条硬规则——SHALL 而非 SHOULD、每条要求都有可翻译为测试的场景、描述行为而非实现。

---

## 0. 前置对齐与假设清单

本节先说明本规格与原始需求前提的三处偏差，以及需求原文未提供时本规格所依据的假设。**这三处偏差会改变实现方案，需人工裁决后才可进入开发。**

### 0.1 认证：需求要求 JWT，仓库现状明文否决 JWT

| 项 | 事实 | 取证 |
| --- | --- | --- |
| 令牌形态 | 随机不透明串（access 32B / refresh 48B hex）+ 会话表；库里只存 HMAC-SHA-256 摘要 | `backend/src/main/java/com/example/app/auth/TokenIssuer.java:37-44,80-95` |
| JWT 否决记录 | design §5.7 标题即"令牌形态与传输（D-3）"，逐字："**否决 JWT 自包含方案**：auth 的吊销要求高……JWT 需额外 deny-list，等于'既建会话表又发 JWT'，复杂度双份"；决策表 D-3 同向 | `openspec/changes/add-user-authentication/design.md:404-406,414` |
| 角色模型 | **不存在**。`ROLE_*`、`@PreAuthorize`、`hasRole`、`GrantedAuthority`、`UserDetails` 全仓 0 命中 | 全仓检索 |
| 管理写唯一范式 | `AdminAuthFilter` 拦 `/api/admin/*`，读 `X-Admin-Token`，`MessageDigest.isEqual` 常时序比较，期望 token 未配置时**一律 401**；401 体固定 `{"error":"UNAUTHORIZED","detail":"missing or invalid admin token"}` | `AdminAuthFilter.java:29-36`、`RankingConfig.java:69-77` |
| 阻塞约束 | `TECH_SELECTION.md` B4 禁止自写认证过滤器；Spring Security 链内无 Bearer 校验（`AuthSecurityConfig.java:29-37` 明文登记为"遗留给人工 review 的决策点"） | `AuthSecurityConfig.java:29-37` |

**本规格的落法**：把"所有写操作需 JWT 认证"落成**行为等价要求**——所有写端点 MUST 位于 `/api/admin/*` 前缀下并复用既有 `AdminAuthFilter` 门禁，未携带或携带无效管理凭据一律 401，凭据未配置时一律 401（宁拒勿放）。这样"未认证写操作被拒"这一验收意图被完整保留且立即可测，代价是管理端没有个体身份（见 §0.4 A6）。

**若坚持 JWT**：需一个独立架构决策——引入 `spring-ai` 之外的 `spring-boot-starter-oauth2-resource-server` + 自定义 introspector，并重开 D-3。本规格不假设该决策已发生。

### 0.2 实体命名：需求要 attractions/attraction_guides，V1 已有 spot/guide 占位表

`backend/src/main/resources/db/migration/V1__homepage_aggregation.sql:32-33` 逐字："占位域表（D-7）……表所有权归未来内容/帖子域单元，届时以 MODIFIED 需求 + 增量迁移演化管理"。`spot(id,title,cover_url,published_at)`、`guide(id,spot_id,published_at)` 两张表**无正文、无状态、无事实字段、无公共时间戳**，全仓 main 代码只 SELECT 不写。首页榜单的浏览量口径依赖 `LEFT JOIN guide g ON g.spot_id = s.id`（`JdbcRankingQueryRepository.java:43-49`）。

**本规格的落法**：按需求指定的 `attractions`/`attraction_guides` 建模（占位表列数与语义均不足以承载 P0 内容模型，扩列等价于重写）。但这带来一处必须处理的连带影响：首页 `views_7d` 的 join 源会同时存在 `guide`（占位）与 `attraction_guides`（新）**两套攻略**，若不迁移，新发布的攻略不会进入首页热门榜。该迁移列为 §11 待裁决项 R2，本规格只声明约束、不擅自改首页单元。

### 0.3 向量化管道：代码层起点为零

`backend/src/main/resources/application.yml:52` 为 `embedding: none`（缺省不装配 embedding 模型，保证构建测试永不触网）；全仓无向量库依赖、无 `VectorStore`/`EmbeddingModel`/`TokenTextSplitter`、无切块代码、无事件/outbox/消息队列机制；AI 助手当前只交付探活端点，唯一的模型调用是硬编码 `"ping"`（`AssistantService.java:39`）。

**本规格的落法**：本能力的交付边界止于**产出语料块与失效指令**（§9）。embedding 调用与向量库选型登记为前置依赖（§11 R3）；相关 Requirement 的验收在依赖未就绪时降级为"chunk 产出与失效可观测"，不假装管道已存在。

### 0.4 假设清单（原文未在工作区提供，需对照 PRD 校对）

需求提到"给定的三条核心用户故事"与"给定的 Out of Scope 清单"，二者原文均未在工作区出现（全仓检索无对应文档）。下列按 P0 定位与 query 信息合理撰写，编号供校对时逐条替换。

| 编号 | 假设 |
| --- | --- |
| A1 | 三条用户故事为 §2 的 US-1（外国游客行前决策）、US-2（内容生产者产出与验证）、US-3（按城市/标签发现）。若 PRD 原文不同，以 PRD 为准并回改 §2 与各模块验收场景。 |
| A2 | Out of Scope 沿用首页单元既有的全局排除口径（`openspec/homepage/README.md` 逐字列出"攻略/帖子详情页与内容创作流"不在首页六单元内），本能力**承接**攻略详情页与内容生产，其余排除项不变。 |
| A3 | `last_verified_at` 的"过期"阈值取 180 天，读侧推导、不改状态、不隐藏内容，只附 stale 标记。阈值应为可配置项。 |
| A4 | Before You Go 的字段集固定为 §3.2 列出的 9 项、实用信息卡固定为 8 项，不支持自定义字段。字段集变更属规格变更。 |
| A5 | 攻略正文以 Markdown 源文本入库，本能力不渲染 HTML、不做富文本编辑（仓库无编辑器先例，`frontend/src/components/` 下无编辑器组件）。 |
| A6 | 因无管理员个体身份（§0.1），修订日志的 `editor` 取自请求体自报值，MUST NOT 作为可信审计依据。若需可信审计，取决于 §11 R1。 |
| A7 | 景点与攻略均不提供硬删除，只提供下线。硬删除属独立变更（会牵动浏览量统计与语料块的引用完整性）。 |
| A8 | 单实例部署（沿用既有假设 A8，`TtlRankingCache.java:11`）：缓存失效只清本进程。 |

---

## 1. 模块边界

### 1.1 包含（In Scope）

严格五项，MUST NOT 扩展：

1. **景点详情页**：`attractions` 与当前生效攻略的公开读出口，含所属城市、标签、攻略正文与两段结构化事实，以及 `last_verified_at` 的展示与 stale 判定。
2. **Before You Go 区块**：攻略上的 9 项出发前决策事实，字段集固定、发布门槛强制齐备、变更必须刷新验证日期。
3. **城市与标签浏览**：`cities`、`tags`、`attraction_tags` 的公开读出口，按城市或标签列出有生效攻略的景点。
4. **实用信息卡**：攻略上的 8 项到达后可执行事实，字段集固定。
5. **内容管理**：景点与攻略的创建、编辑、发布、下线，状态机、1:1 生效攻略替换、`guide_revision_log` 只追加日志、语料块产出与失效。

### 1.2 不包含（Out of Scope，且不在其余任何单元）

- 用户注册/登录/权限体系本身（既有 auth 单元；本能力只是其消费方，见 §0.1）。
- 内容管理界面、富文本编辑器、草稿协作与审核工作流（纯 API；后台 UI 为后续独立变更）。
- 搜索（全文/模糊/地理位置搜索）、个性化推荐、排序算法（列表只有 `limit` 截断，无 offset 分页、无搜索）。
- embedding 计算、向量库选型与运维、相似度检索质量调优（前置依赖，§11 R3）。
- 评论、收藏、评分、UGC 投稿、多语言版本（全站英文单语是既有裁决，`frontend` 侧已有明确约束）。
- 行程规划、门票交易、地图路线、POI 坐标与导航。
- 帖子域、`recommend_slots` 推荐位与首页榜单算法（首页单元既有；本能力不改其算法，见 §11 R2）。
- 景点的硬删除与内容合并（A7）。

---

## 2. 用户故事

### US-1 行前决策（外国游客视角）

**作为**一名即将去中国某景点的外国游客，**我要**在一页内看到该景点的开放时间、门票、是否要预约、最佳时段、建议停留时长、闭馆日、着装与禁忌、支付方式和语言障碍，**以便**出发前就把"能不能进、要花多久、要准备什么"决定完，而不必再翻别的网站。

验收导向：详情页的 Before You Go 九项在发布态 MUST 全部有值；每项 MUST 能被渲染为一行可读文本；页面 MUST 显示这篇说明书的最后验证日期。

### US-2 产出与验证（内容生产者视角）

**作为**内容生产者，**我要**新建草稿、逐项填写事实、发布，并在实地重访后一次性刷新验证日期，**以便**读者看到的每个日期都是我真的去核过的，而不是一个自动生成的时间戳。

验收导向：验证日期 MUST 无法由系统默认值代填；修改任一事实字段而不更新验证日期的写入 MUST 被拒；每次发布/编辑/下线 MUST 留下一条只追加日志。

### US-3 发现（按城市与标签浏览）

**作为**还在规划行程的游客，**我要**按城市或按标签（例如"需要预约""适合雨天""免签证直达"）浏览有可用攻略的景点，**以便**快速缩小选择范围。

验收导向：列表 MUST 只包含当前有 published 生效攻略的景点；空结果返回空数组而非 404；`limit` 越界返回 422 而非静默截断。

---

## 3. 数据模型

### 3.1 实体与关系

```
cities 1 ──< N attractions 1 ──< N attraction_guides   （其中恰好 ≤1 篇 status=published）
                    │                    │
                    └──< N attraction_tags >── 1 tags
                                         │
                                         └──< N guide_revision_log （只追加，不参与任何读路径）
```

关系规则：

- **1:1 生效攻略的实现**：`attractions.active_guide_id` 指向当前生效攻略（`NULL` = 尚无生效攻略）。因该列就在景点行上，"每景点至多一篇生效攻略"由结构本身保证，MUST NOT 改用部分唯一索引（partial index 在 H2 与 MySQL 语法不通用）。反向不重复引用由 `attraction_guides.attraction_id` 天然保证：一篇攻略只属于一个景点，不能跨景点复用。
- **指针有效性由应用层保证**（仓库既有约定：跨域引用不建库级外键，见 `.codebuddy/rules/database-conventions.md:46`）：`active_guide_id` 所指攻略 MUST 同时满足 `attraction_id` 等于本景点且 `status='published'`；违反即为数据缺陷，MUST 有守卫测试。
- **事实字段挂在攻略上，不挂景点上**。理由：验证日期是"这篇说明书"的承诺，字段与日期 MUST 同属一行才能一致演化；且每个语料块 MUST 自包含验证日期（§9）。若挂在景点上，攻略下线/重发时事实与日期的归属会分裂。
- `guide_revision_log` 与向量化管道都是**单向写入**：只追加/只写出，MUST NOT 被本能力任何读接口读取。

### 3.2 字段定义

**`cities`**

| 列 | 类型 | 约束 |
| --- | --- | --- |
| `id` | `BIGINT` | `AUTO_INCREMENT PRIMARY KEY` |
| `slug` | `VARCHAR(80)` | `NOT NULL`，`uk_cities_slug` |
| `name` | `VARCHAR(80)` | `NOT NULL` |
| `created_at` | `DATETIME(3)` | `NOT NULL DEFAULT CURRENT_TIMESTAMP(3)` |
| `updated_at` | `DATETIME(3)` | `NOT NULL`，应用显式写入 |

**`attractions`**

| 列 | 类型 | 约束 |
| --- | --- | --- |
| `id` | `BIGINT` | `AUTO_INCREMENT PRIMARY KEY` |
| `city_id` | `BIGINT` | `NOT NULL`，`idx_attractions_city_active`（复合，见下） |
| `slug` | `VARCHAR(120)` | `NOT NULL`，`uk_attractions_slug` |
| `name` | `VARCHAR(160)` | `NOT NULL` |
| `summary` | `VARCHAR(280)` | 发布态 MUST `NOT NULL`（列表卡片用，草稿可空） |
| `cover_url` | `VARCHAR(512)` | 可空（对齐 `spot.cover_url` 宽度） |
| `active_guide_id` | `BIGINT` | 可空；见 §3.1 有效性规则 |
| `created_at` / `updated_at` | `DATETIME(3)` | 同 `cities` |

索引：`CREATE INDEX idx_attractions_city_active ON attractions (city_id, active_guide_id)`、`CREATE INDEX idx_attractions_active_guide ON attractions (active_guide_id)`。

**`attraction_guides`**（结构列）

| 列 | 类型 | 约束 |
| --- | --- | --- |
| `id` | `BIGINT` | `AUTO_INCREMENT PRIMARY KEY` |
| `attraction_id` | `BIGINT` | `NOT NULL`，`idx_attraction_guides_attraction` |
| `title` | `VARCHAR(200)` | `NOT NULL` |
| `body` | `TEXT` | `NOT NULL`，Markdown 源文本（A5） |
| `status` | `VARCHAR(16)` | `NOT NULL`，取值 `draft\|published\|offline`；不用 `ENUM`、不加 `CHECK`，合法域写列尾注释、校验在应用层（仓库既有做法，`V2__user_authentication.sql:18` 同构） |
| `revision_no` | `INT` | `NOT NULL DEFAULT 1` |
| `last_verified_at` | `DATETIME(3)` | **`NOT NULL` 且 MUST NOT 有 `DEFAULT`**（§3.4） |
| `published_at` | `DATETIME(3)` | 首次发布时写入，此后不变（对齐 `spot.published_at` 命名先例） |
| `created_at` / `updated_at` | `DATETIME(3)` | 同上 |

**Before You Go 事实字段（9 项，A4）**：`opening_hours VARCHAR(160)`、`ticket_price VARCHAR(120)`、`booking_required VARCHAR(160)`、`best_time VARCHAR(120)`、`time_needed VARCHAR(80)`、`closed_on VARCHAR(80)`、`dress_and_rules VARCHAR(200)`、`payment_note VARCHAR(200)`、`language_note VARCHAR(200)`。全部**列级可空**（草稿期允许缺项），但发布时 MUST 全部非空（§5.2）。

**实用信息卡字段（8 项，A4）**：`address VARCHAR(240)`、`transit VARCHAR(240)`、`exit_note VARCHAR(160)`、`restrooms VARCHAR(160)`、`food VARCHAR(160)`、`accessibility VARCHAR(160)`、`emergency_note VARCHAR(200)`、`official_site VARCHAR(512)`。其中 `address`、`transit` 发布时 MUST 非空，其余可空（读接口按字段省略该行，MUST NOT 输出空占位）。

**`tags`**：`id`、`slug VARCHAR(60) NOT NULL` + `uk_tags_slug`、`name VARCHAR(60) NOT NULL`、`created_at`、`updated_at`。

**`attraction_tags`**：`attraction_id BIGINT NOT NULL`、`tag_id BIGINT NOT NULL`、`created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)`，`PRIMARY KEY (attraction_id, tag_id)`（复合主键即天然幂等键，`page_view_stats` 先例）；另建 `idx_attraction_tags_tag (tag_id, attraction_id)` 支撑反向查询。

**`guide_revision_log`**：`id`、`guide_id BIGINT NOT NULL`、`revision_no INT NOT NULL`、`action VARCHAR(16) NOT NULL`（`created|edited|published|offline|republished`）、`editor VARCHAR(64)`（A6，自报值）、`changed_fields VARCHAR(512)`（本次变更的列名清单，逗号分隔）、`snapshot TEXT NOT NULL`（变更后全量字段快照）、`occurred_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)`；`idx_guide_revision_log_guide (guide_id, revision_no)`。该表 MUST 只追加：MUST NOT 有 UPDATE/DELETE 路径，MUST NOT 被读接口查询。

### 3.3 状态流转（攻略）

| 当前态 | 触发 | 目标态 | 附带副作用 |
| --- | --- | --- | --- |
| （无） | 新建 | `draft` | 日志 `created`；语料块不产出 |
| `draft` | 发布 | `published` | 事实完备校验；旧生效篇转 `offline`；`attractions.active_guide_id` 改指本篇；`published_at` 首次写入；日志 `published`；产出新语料块 + 旧块失效指令 |
| `published` | 下线 | `offline` | `active_guide_id` 置 `NULL`；日志 `offline`；语料块失效指令 |
| `offline` | 重新上线 | `published` | 同"发布"，但 `published_at` 不变、`revision_no` 不变；日志 `republished` |
| `offline` | 转草稿 | `draft` | 日志 `edited`；不产出语料块 |

**非法迁移**（MUST 拒绝）：`draft → offline`（尚无内容可下线）、`published → draft`（MUST NOT 让线上内容静默消失，要撤只能走 `offline`）、任何离开或进入未声明状态的迁移。表中未列出的 `(当前态, 触发)` 组合一律非法。

状态校验 MUST 在应用层完成（无 `CHECK`、无 `ENUM`），且状态变更与其全部副作用 MUST 在同一事务内完成——按仓库事务约定，事务只住 service 方法、Repository 不持有事务（`.codebuddy/rules/backend-conventions.md` §2.1）。

### 3.4 `last_verified_at` 的强制性

这是本能力的核心凭证，三条要求缺一不可：

1. **结构上不可代填**：`last_verified_at DATETIME(3) NOT NULL` 且 MUST NOT 声明 `DEFAULT`。理由与既有约定同构——写路径不依赖 DDL 默认值（`.codebuddy/rules/database-conventions.md:74`）；若给了默认值，"验证日期"会退化成插入时间，US-2 的整个意图落空。
2. **语义上不得造假**：值 MUST NOT 晚于服务端处理时刻（禁止预填未来日期），MUST NOT 早于该攻略 `created_at`。
3. **变更上必须同步**：修改 §3.2 任一 Before You Go 或实用信息卡字段，MUST 在同一请求内同时更新 `last_verified_at`；只改正文（`body`/`title`）MAY 不更新。

### 3.5 迁移落地约束

新迁移文件 MUST 在 MySQL 8.0 与 H2 `MODE=MySQL` 下都可执行（缺省数据源是 H2，任何只 MySQL 能跑的语法会当场炸整个测试套件）：`DATETIME(3)` 而非 `TIMESTAMP`；索引一律独立 `CREATE INDEX`（H2 无内联 `KEY` 语法）；省略 `ENGINE`/`CHARSET`；不用 `CHECK`、`ENUM`、`FOREIGN KEY`；`BOOLEAN` 替 `TINYINT(1)`；`created_at` 由 DDL 默认 + 写后指名回读、`updated_at` 由应用显式传参。表名单复数：本能力统一**复数**（`attractions`/`tags`/`cities`），与需求指定一致，MUST NOT 顺手把既有 `spot`/`guide`/`user_account` 改名。新迁移 MUST 配套 schema 实测（`AuthSchemaMigrationTest` 先例），`TEXT` 列在两库的实际可用性 MUST 由该测试证实而非静态检查。

---

## 4. 依赖与数据流

### 4.1 上下游

| 方向 | 对象 | 关系 |
| --- | --- | --- |
| 上游（消费本能力） | AI 助手 RAG | 读 §9 产出的语料块；本能力只保证块的内容、幂等键与失效指令，不控制其检索 |
| 上游（消费本能力） | 首页热门榜 | 见 §0.2 与 §11 R2：当前 join 源是占位表 `guide`，与新表并存需裁决 |
| 下游 | 运行时 | **无**。本能力不依赖任何外部服务即可完成读写；唯一同进程依赖是既有缓存范式（自建进程内 TTL） |
| 下游 | 向量化管道 | **单向写入**：发布/下线时写出语料块与失效指令；管道 MUST NOT 回写本能力任何表 |
| 前置依赖 | 认证门禁 | 复用 `AdminAuthFilter`（§0.1）；不新增认证机制 |
| 前置依赖 | embedding 与向量库 | 未就绪（§0.3），见 §11 R3 |

### 4.2 发布 → 检索引用的数据流

```
写请求（管理凭据） ─▶ 校验（事实完备 + 验证日期 + 状态迁移合法性）
   ─▶ 单事务内：改 attraction_guides + 改 attractions.active_guide_id
                 + 旧生效篇转 offline + 追加 guide_revision_log
   ─▶ 事务后同步：① 榜单/详情缓存 invalidateAll()（既有同步失效范式）
                  ② 写出语料块（新 revision，幂等键 = guide_id + revision_no + chunk_seq）
                     + 写出该 guide 旧 revision 全部块的失效指令
   ─▶ [前置依赖未就绪时到此为止] 向量化管道：切块 → embedding → 向量记录
   ─▶ AI 助手检索：取块 ─▶ 按块内 last_verified_at 与当前 active revision 过滤 ─▶ 引用
```

三条不可让流的性质：

- **失效必须可达检索**：一篇攻略下线或改版后，其旧语料块 MUST 被标记失效；检索侧 MUST NOT 返回 `last_verified_at` 落后于当前生效 revision 的块。这是防止 AI 助手向游客复述过期攻略的唯一结构保障。
- **写出失败不得回滚发布**：语料块写出是事务后的派生动作，MUST NOT 因向量侧不可用而使发布失败（内容可用性优先于索引及时性）；但 MUST 留下可观测的未索引状态，且 MUST 有重放手段。
- **单向性**：向量侧 MUST NOT 回写业务表；本能力读接口 MUST NOT 读取向量侧数据。

---

## 5. 能力 A：景点详情页

### 5.1 能力描述

对外提供单个景点的完整可执行说明书：景点名、所属城市、标签、当前生效攻略的标题与正文、Before You Go 九项、实用信息卡八项、`last_verified_at` 及其新鲜度判定。只有存在 published 生效攻略的景点才对外可见。

### 5.2 接口边界

| 方法 | 路径 | 认证 | 说明 |
| --- | --- | --- | --- |
| GET | `/api/attractions/{slug}` | 公开 | 返回景点 + 生效攻略全量字段 |
| GET | `/api/attractions/{slug}/summary` | 公开 | 轻量列表卡片字段（不含 `body` 与事实明细） |

响应键集合 MUST 由该域视图持有类单点声明（无统一信封——仓库无 `BaseResponse`，各域持有类 + 响应面白名单守卫）。错误体 MUST 为 `{error, detail}` 两键（对齐 auth/ranking 键集），由本域新建的 `basePackages` 限定 advice 产出，错误码存于域内枚举（`AttractionIssue` 模式对齐 `AuthIssue`，状态码是枚举的一个属性）。

### 5.3 WHEN/THEN 验收

- **WHEN** 以有 published 生效攻略的景点 slug 请求 `GET /api/attractions/{slug}`
  **THEN** 返回 200，且响应含景点字段、`city`、`tags` 数组、攻略 `title`/`body`、9 项 Before You Go 字段（全部非空）、`address` 与 `transit` 非空、`last_verified_at`，且 MUST NOT 含 `status` 或任何 `draft`/`offline` 内容

- **WHEN** 某景点的生效攻略已被下线（`active_guide_id` 为 `NULL`）
  **THEN** 返回 404 + `error=ATTRACTION_NOT_FOUND`（对游客"无可用说明书"与"不存在"不可区分，避免泄露内容生产状态）

- **WHEN** 请求不存在的 slug
  **THEN** 返回 404 + `error=ATTRACTION_NOT_FOUND`，错误体键集合仍恰为 `{error, detail}`

- **WHEN** 攻略的 `last_verified_at` 距服务端当前时刻超过 180 天（A3）
  **THEN** 返回 200，内容照常完整，但响应 MUST 含 `verification_stale=true` 与 `last_verified_at`；MUST NOT 因过期而隐藏内容或改变景点可见性

- **WHEN** `last_verified_at` 在阈值内
  **THEN** 响应含 `verification_stale=false`

- **WHEN** 生效攻略的 `restrooms`、`food`、`accessibility`、`exit_note` 为 `NULL`
  **THEN** 响应中这些键 MUST 为 `null` 且 MUST NOT 被渲染为带空值的条目（读侧省略由前端按 §styling/前端约定处理，接口层保证 `null` 而非空串）

- **WHEN** 直接访问 `/api/attractions/{slug}`，而该路径尚未加入 `AuthSecurityConfig` 的 permitAll 清单
  **THEN** 请求被兜底 `anyRequest().authenticated()` 拒绝（401/403）——本条为反向断言：MUST 有测试证明新公开读端点已回清单补行，否则该端点上线即不可用

---

## 6. 能力 B：Before You Go 区块

### 6.1 能力描述

攻略上固定的九项出发前决策事实，是本能力区别于普通旅游内容的实体化载体。草稿期允许缺项，但**发布即承诺这九项都成立且已被人工核对**，因此发布门槛与验证日期强绑定。

### 6.2 接口边界

Before You Go 字段无独立端点，是攻略写接口（§9.2）与读接口（§5.2、§8.2）的字段子集。其边界由三条不变量定义：字段集封闭为九项、发布要求全备、变更强制刷新验证日期。

### 6.3 WHEN/THEN 验收

- **WHEN** 提交 `POST /api/admin/guides/{id}/publish`，而九项中任一项为 `NULL` 或空串
  **THEN** 返回 422 + `error=FACTS_INCOMPLETE`，且 `detail` MUST 列出缺失的字段名（游客视角的"这页还不能信"必须可解释）；攻略状态保持 `draft`，MUST NOT 产出语料块

- **WHEN** 九项全部非空、`last_verified_at` 有效
  **THEN** 发布成功（200），状态转 `published`，`attractions.active_guide_id` 指向本篇

- **WHEN** 以 `PUT /api/admin/guides/{id}` 修改 `opening_hours` 但请求未同时提供 `last_verified_at`
  **THEN** 返回 422 + `error=VERIFICATION_DATE_STALE`，本次写入 MUST 整体不生效（不允许"事实变了、日期还是旧的"这一中间态落库）

- **WHEN** 修改 `opening_hours` 并同时提供一个新的、晚于当前 `last_verified_at` 的时间
  **THEN** 返回 200，两者同事务落库，`revision_no` 递增，`guide_revision_log` 追加一条 `action=edited` 且 `changed_fields` 含 `opening_hours`

- **WHEN** 仅修改 `body` 或 `title` 而不提供 `last_verified_at`
  **THEN** 返回 200（§3.4 第 3 条允许），`last_verified_at` 保持原值

- **WHEN** 提供的 `last_verified_at` 晚于服务端处理时刻，或早于该攻略 `created_at`
  **THEN** 返回 422 + `error=VERIFICATION_DATE_INVALID`，状态不变

- **WHEN** 直接向 `attraction_guides` INSERT 一行且省略 `last_verified_at` 列
  **THEN** 数据库拒绝该写入（NOT NULL 且无 DEFAULT）——本条 MUST 由 schema 实测证实，且 MUST 有一条反向断言证明该列确实没有 DEFAULT（否则约束会被静默架空）

---

## 7. 能力 C：城市与标签浏览

### 7.1 能力描述

按城市或按标签聚合浏览。只暴露"有可用说明书"的景点，让列表结果对游客始终是可点进去的。无搜索、无 offset 分页（与仓库"无分页"现状一致，列表用 `limit` 截断 + 上下限校验）。

### 7.2 接口边界

| 方法 | 路径 | 认证 | 说明 |
| --- | --- | --- | --- |
| GET | `/api/cities` | 公开 | 城市列表 |
| GET | `/api/cities/{slug}/attractions?limit=` | 公开 | 该城市下有生效攻略的景点 |
| GET | `/api/tags` | 公开 | 标签列表 |
| GET | `/api/tags/{slug}/attractions?limit=` | 公开 | 该标签下有生效攻略的景点 |
| GET | `/api/admin/cities`（及 `POST`/`PUT`） | 管理凭据 | 城市维护 |
| GET | `/api/admin/tags`（及 `POST`/`PUT`） | 管理凭据 | 标签维护 |

`limit` MUST 以原始字符串手工解析并做上下限校验：`LIMIT_MIN=1`、`LIMIT_MAX=50`、`LIMIT_DEFAULT=20`（模式对齐 `HomeController.java:23-25`）；非数字或越界一律 422 + `error=INVALID_PAYLOAD`，MUST NOT 静默截断或回退默认值。列表项字段：`slug`、`name`、`summary`、`cover_url`、`city`、`last_verified_at`、`verification_stale`，MUST NOT 含 `body`。

### 7.3 WHEN/THEN 验收

- **WHEN** 请求 `GET /api/cities/{slug}/attractions`（该城市有 3 个景点，其中 1 个攻略仍是 `draft`）
  **THEN** 返回 200，`items` 长度 2，只含 published 生效攻略的景点，且 MUST NOT 含草稿景点的任何痕迹

- **WHEN** 请求某城市/标签下无任何有生效攻略的景点
  **THEN** 返回 200 + 空数组，MUST NOT 返回 404

- **WHEN** 请求不存在的城市或标签 slug
  **THEN** 返回 404 + `error=CITY_NOT_FOUND` / `error=TAG_NOT_FOUND`（区分两类，便于前端定位）

- **WHEN** `limit=abc`、`limit=0`、`limit=51`
  **THEN** 三种均返回 422 + `error=INVALID_PAYLOAD`，MUST NOT 返回任何条目或回退默认值

- **WHEN** 省略 `limit`
  **THEN** 按 20 条返回

- **WHEN** 一个景点挂了 3 个标签，按其中任一标签查询
  **THEN** 该景点在结果中恰好出现一次（MUST NOT 因关联表多行而重复），且结果顺序稳定（按 `last_verified_at DESC, id ASC`，避免同验证日时顺序随机）

- **WHEN** 景点被下线（生效攻略转 offline）后按其所属城市查询
  **THEN** 该景点不再出现；再按 `GET /api/attractions/{slug}` 访问返回 404（与 §5.3 第 2 条一致，两处可见性口径 MUST 同源，MUST 有一条测试同时断言两个接口结果一致）

---

## 8. 能力 D：实用信息卡

### 8.1 能力描述

到达后可立即执行的八项信息（地址、公共交通、出口、洗手间、餐饮、无障碍、紧急联络、官网）。与 Before You Go 的分界是决策时点：Before You Go 回答"要不要去、要准备什么"，实用信息卡回答"到了以后怎么办"。其中只有 `address` 与 `transit` 是发布硬门槛，其余六项可空——缺失不等于攻略不可信，但缺地址则整篇说明书不可执行。

### 8.2 接口边界

同 §6.2，无独立端点，是读写接口的字段子集。接口层 MUST 保证：可空字段缺失时输出 `null`，MUST NOT 输出空字符串（前端据 `null` 省略整行，避免渲染"Restrooms: "这类空标签）。

### 8.3 WHEN/THEN 验收

- **WHEN** 发布一篇 `address` 为 `NULL` 的攻略
  **THEN** 返回 422 + `error=FACTS_INCOMPLETE`，`detail` 含 `address`

- **WHEN** 发布一篇 `address`、`transit` 非空但其余六项全为 `NULL` 的攻略
  **THEN** 发布成功（200），状态 `published`——本条是反向断言：MUST NOT 把六项可空字段实现成硬门槛

- **WHEN** 读取该攻略详情
  **THEN** 六项键存在且值为 `null`（MUST NOT 缺键，前端按固定键集渲染；键集合由域内键集测试钉死）

- **WHEN** 修改 `transit` 但未同时更新 `last_verified_at`
  **THEN** 返回 422 + `error=VERIFICATION_DATE_STALE`（实用信息卡与 Before You Go 受同一条不变量约束）

- **WHEN** `official_site` 传入非 URL 值
  **THEN** 返回 422 + `error=INVALID_PAYLOAD`（该字段是对外链接，MUST 校验协议前缀，防注入相对路径）

---

## 9. 能力 E：内容管理

### 9.1 能力描述

景点与攻略的创建、编辑、发布、下线，状态机与 1:1 生效替换，只追加的修订日志，以及面向向量化管道的语料块产出与失效。**无管理 UI**（A2：后台界面为后续独立变更），交付形态是纯 API + seed 脚本（对齐推荐位单元的既有交付先例）。

### 9.2 接口边界

| 方法 | 路径 | 认证 |
| --- | --- | --- |
| POST | `/api/admin/attractions` | 管理凭据 |
| PUT | `/api/admin/attractions/{id}` | 管理凭据 |
| POST | `/api/admin/attractions/{id}/tags` | 管理凭据（挂标签，幂等） |
| DELETE | `/api/admin/attractions/{id}/tags/{tagId}` | 管理凭据 |
| POST | `/api/admin/guides` | 管理凭据（新建草稿） |
| PUT | `/api/admin/guides/{id}` | 管理凭据（编辑） |
| POST | `/api/admin/guides/{id}/publish` | 管理凭据 |
| POST | `/api/admin/guides/{id}/offline` | 管理凭据 |
| POST | `/api/admin/guides/{id}/republish` | 管理凭据 |
| POST | `/api/admin/guides/{id}/to-draft` | 管理凭据 |

全部写端点 MUST 位于 `/api/admin/` 前缀下，由既有 `AdminAuthFilter` 在 servlet 层拦截（该过滤器 order 早于 Spring Security 链，因此 `/api/admin/**` 在链上 MUST 保持 `permitAll`，否则带合法凭据的请求会被链拒成 403——这一顺序陷阱是既有的、承重的）。controller 与 service MUST NOT 写任何鉴权代码（既有明确禁令与理由见 `AuthAdminController.java:20-26`）。写端点 MUST NOT 出现在 permitAll 公开清单中。

**语料块产出**（§4.2）：每篇发布态攻略按正文的二级标题切块，首块恒为"景点身份块"（景点名、城市、标签、地址）；每块 MUST 自包含以下元数据头且以文本形式内嵌（使检索命中即可判定可信度）：景点名、城市名、`revision_no`、`last_verified_at`（`YYYY-MM-DD`）。块幂等键 = `(guide_id, revision_no, chunk_seq)`。失效指令 MUST 覆盖该 `guide_id` 下所有 `revision_no` 小于当前生效值的块，以及攻略下线后的全部块。

### 9.3 WHEN/THEN 验收

**权限（未认证写操作被拒）**

- **WHEN** 不携带任何凭据请求上述任一 `POST`/`PUT`/`DELETE`
  **THEN** 返回 401 + `{"error":"UNAUTHORIZED","detail":"missing or invalid admin token"}`（与 `AdminAuthFilter.java:36` 逐字一致），且 MUST NOT 进入 controller（MUST 有测试证明业务表无任何变化）

- **WHEN** 携带错误的 `X-Admin-Token`
  **THEN** 同上 401，且比较 MUST 是常时序比较（不因响应时间差异泄露凭据信息）

- **WHEN** 服务端未配置管理凭据（配置项与环境变量皆缺位）
  **THEN** 一切写请求 401（fail-closed，宁拒勿放），MUST NOT 因"没配置"而退化为公开可写

- **WHEN** 携带合法凭据请求
  **THEN** 请求穿过过滤器并被 Spring Security 链放行（不被拒为 403），业务正常执行

- **WHEN** 读取接口（§5.2、§7.2）不携带任何凭据
  **THEN** 返回 200（读公开，与写需凭据形成对照断言）

**状态流转**

- **WHEN** 对 `draft` 攻略调用 `offline`
  **THEN** 返回 409 + `error=ILLEGAL_TRANSITION`，状态保持 `draft`

- **WHEN** 对 `published` 攻略调用 `to-draft`
  **THEN** 返回 409 + `error=ILLEGAL_TRANSITION`（MUST NOT 存在让线上内容静默消失的路径）

- **WHEN** 该景点已有 published 攻略 G1，现将同景点的草稿 G2 发布
  **THEN** 单事务内 G1 转 `offline`、G2 转 `published`、`attractions.active_guide_id` 指向 G2、两条日志分别记 `offline` 与 `published`；随后读详情 MUST 得到 G2 内容，且该景点恰有一篇 published 攻略

- **WHEN** 两个请求并发发布同一景点的两篇攻略
  **THEN** 最终该景点 `active_guide_id` 非空且其指向的攻略 `status='published'` 且 `attraction_id` 等于本景点（不变量不被并发打破）

- **WHEN** 对 `offline` 攻略调用 `republish`，且其 `last_verified_at` 早于下线期间另一篇攻略的验证日期
  **THEN** 允许 200，`published_at` 与 `revision_no` 均不变，日志 `action=republished`

**边界条件**

- **WHEN** 创建景点时 `slug` 已存在
  **THEN** 返回 409 + `error=SLUG_TAKEN`，无行写入

- **WHEN** 新建攻略时 `attraction_id` 指向不存在的景点
  **THEN** 返回 422 + `error=ATTRACTION_NOT_FOUND`（应用层存在性校验替代外键，与仓库跨域无库级外键的既有约定一致）

- **WHEN** 给景点挂一个已挂过的标签（重复挂）
  **THEN** 幂等成功（复合主键天然幂等），不产生第二行、不报 500

- **WHEN** 挂不存在的 `tagId`
  **THEN** 返回 422 + `error=TAG_NOT_FOUND`

- **WHEN** 一次成功的编辑
  **THEN** `guide_revision_log` 追加恰一条（`changed_fields` 精确等于本次实际变更列），既有日志行 MUST NOT 被修改或删除；且读接口任何响应 MUST NOT 包含该表任何字段

- **WHEN** 发布成功但向量侧不可用（模拟写出失败）
  **THEN** 发布 MUST 仍然成功（200，状态 `published`），且系统 MUST 有可观测的"该 revision 尚未产出语料块"状态与重放入口；MUST NOT 出现"攻略已发布但索引失败导致发布整体回滚"

- **WHEN** 攻略从 revision 3 升到 revision 4
  **THEN** 失效指令 MUST 覆盖 revision ≤3 的全部块；新块键为 revision 4，重复执行同一发布重放 MUST NOT 产生重复块（幂等键生效）

---

## 10. 全局不变量（跨模块）

- **无信封**：所有响应 MUST NOT 含 `code`/`data`/`success` 之类外壳（仓库无统一响应信封，成功体即资源本身）。
- **响应面登记**：本能力新增的出参视图类 MUST 登记进既有响应面守卫的按包白名单，且 MUST NOT 让领域对象直接出现在出参面（守卫会拒收未登记类型与禁用类型）。这是一次真实的落地动作，不登记则新接口在 CI 即失败。
- **错误体键集封闭**：本域所有错误响应键集合恰为 `{error, detail}`；未捕获路径（如 404/405 路由期错误）会落 Spring 默认五键体，MUST 在 spec 层承认此缺口并登记 backlog（既有同类缺口见 `AssistantApiAdvice.java:12-16`），MUST NOT 声称已全覆盖。
- **缓存一致性**：任一写成功后 MUST 同步失效本能力读缓存（对齐 `RecommendAdminService` 每次写后 `invalidateAll()` 的既有范式）；缓存实现 MUST 沿用自建进程内 TTL 先例，MUST NOT 为此引入 Redis/Caffeine 依赖。
- **事务边界**：状态变更与其副作用（含 `active_guide_id` 改指、日志追加）MUST 同一事务，MUST NOT 出现"状态已变而副作用未落"；事务只住 service 方法。
- **单向性**：`guide_revision_log` 与语料块写出 MUST NOT 被任何读接口回读。
- **可见性口径单源**：景点"是否对外可见"的判定 MUST 只有一个实现点，被 §5.3、§7.3 两处共享（防两处口径漂移）。

---

## 11. 未决与需人工裁决

| 编号 | 事项 | 影响 | 本规格的处理 |
| --- | --- | --- | --- |
| R1 | 是否引入 JWT / 管理员个体身份 | 需求原文要求 JWT，但 design D-3 明文否决，且需重开认证架构决策（新依赖 + introspector）；不解决则修订日志的 `editor` 不可信（A6） | 落成行为等价要求 + 复用 `X-Admin-Token`；§0.1 列明代价 |
| R2 | `spot`/`guide` 占位表与首页 join 源的迁移路径 | 不迁移则新发布攻略**不进入首页热门榜**（`JdbcRankingQueryRepository.java:44-46`）；迁移则触及首页单元已归档规格，须走 MODIFIED + 增量迁移 | 只声明约束与影响，不改首页单元；建议单列一个后续变更 |
| R3 | 向量库选型与 embedding 凭据 | `embedding: none`、无向量库依赖，§4.2 后两环无法在本能力内交付 | 交付边界止于 chunk 产出与失效指令；验收降级为产出可观测 |
| R4 | §1.2 的 Out of Scope 与 §2 三条用户故事原文 | 若 PRD 原文不同，§2 与相关验收场景需回改 | 按 A1/A2 假设撰写并编号，待对照 |
| R5 | 景点是否需要硬删除 | 影响浏览量统计与语料块的引用完整性 | 按 A7 只提供下线 |

---

## 12. 取证索引

本规格所有"现状"陈述的出处：

- `backend/src/main/resources/db/migration/V1__homepage_aggregation.sql:32-33`（占位表所有权悬置）、`:8-64`（现有 6 表 DDL 风格）、`:14`（复合主键即幂等键范例）
- `backend/src/main/resources/db/migration/V2__user_authentication.sql:18`（状态用 VARCHAR + 列尾注释、无 CHECK/ENUM）、`:23-24`（公共字段声明）、`:34-48`（会话表与摘要存储）
- `backend/src/main/java/com/example/app/auth/TokenIssuer.java:12-21,37-44,80-95`（不透明令牌 + HMAC，非 JWT）
- `openspec/changes/add-user-authentication/design.md:404-406,414`（§5.7 与 D-3 否决 JWT）
- `backend/src/main/java/com/example/app/auth/AuthSecurityConfig.java:29-37,57-62,81-83,124`（链内无 Bearer 校验、公开清单、`anyRequest().authenticated()` 兜底）
- `backend/src/main/java/com/example/app/ranking/AdminAuthFilter.java:29-36`、`RankingConfig.java:69-77`（管理门禁与 fail-closed）
- `backend/src/main/java/com/example/app/auth/AuthAdminController.java:20-26`（controller 禁写鉴权代码的既有禁令）
- `backend/src/main/java/com/example/app/ranking/JdbcRankingQueryRepository.java:43-49`（首页 join `guide` 的浏览量口径）
- `backend/src/main/java/com/example/app/ranking/HomeController.java:23-25`（`limit` 上下限常量范式）
- `backend/src/main/java/com/example/app/ai/AssistantService.java:39` + `application.yml:52`（助手仅探活、embedding 关闭）
- `.codebuddy/rules/database-conventions.md:46,74`（跨域无外键、写路径不依赖 DDL 默认值）、`.codebuddy/rules/backend-conventions.md` §2.1（事务只住 service）
- `openspec/homepage/README.md`（能力文档结构先例与全局 Out of Scope 口径）、`openspec/homepage/homepage-data-aggregation.md`（同域完整规格范例）、`openspec/AGENTS.md:17-21,41-45`（SHALL/Scenario 格式硬规则）
