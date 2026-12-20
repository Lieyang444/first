# posts (delta)

## ADDED Requirements

### Requirement: 已发布文章列表可按作者定位符过滤

系统 SHALL 支持 `GET /api/posts` 接受可选查询参数 `author`，其值域为 `user_profile.handle`，命中时只返回该作者的已发布文章，且分页、排序与响应形状 MUST 与不带该参数时逐字一致。本端点 MUST NOT 校验 `author` 的形态，MUST NOT 因 `author` 无匹配而返回 404 或 400——无匹配（含形态根本不符合定位符形态的取值）一律返回 200 与空 `items`。作者过滤 MUST 复用既有「已发布」可见性判定，MUST NOT 另立一套可见性规则。

#### Scenario: 按作者过滤只出该作者的已发布文章

- **WHEN** 以某个存在作者的 handle 请求 `GET /api/posts?author=<handle>`
- **THEN** 响应 200，`items` 全部属于该作者且均为已发布，`nextCursor`、`offset`、`sort` 等分页字段口径与不带 `author` 时逐字相同

#### Scenario: 无匹配返回空集合而非 404

- **WHEN** `author` 的值在库内没有对应作者，或其形态根本不符合定位符形态
- **THEN** 响应 200 且 `items` 为空数组，MUST NOT 出现 404 或 400；该行为与该端点既有口径「无数据时 `items` 为空数组，不是 404」一致

#### Scenario: 作者过滤不改变既有参数校验顺序

- **WHEN** 携带 `author` 的同时给出越界的 `pageSize`，或让 `cursor` 与 `offset` 同时出现
- **THEN** 400 仍按 `pageSize` → `sort` → 模式判定 的既有顺序一次只报一个字段；`author` 不参与该顺序、不新增归字段、也不新增错误码
