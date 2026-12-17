# current-user-resolution

## Purpose

规定 HTTP 层如何回答"这次请求是谁"。本能力只规定判定发生的层次与失败口径，不改变任何域自己规定的错误形状与判定顺序：调用者身份在请求进入 handler 方法体之前解析为一个类型化的调用者值，解析不出来就在进入方法体之前拒绝，并交由该域既有的 advice 映射成它自己的错误体。单列此能力的理由是需要它的端点不止一处（文章的三条写端点，以及评论、投票、收藏三个子资源），而"怎么拆凭据、拆不出来算不算通过"这条口径一旦被复制成 N 份就会漂移。

## ADDED Requirements

### Requirement: 调用者身份在参数解析阶段解析为类型化值

系统 SHALL 在请求进入 handler 方法体之前把调用者身份解析为一个类型化的调用者值，并以此作为需要凭据的端点签名的一部分；这类端点 MUST NOT 再接收原始 `Authorization` 头字符串作为凭据参数。是否要求登录由该参数是否声明决定：声明该类型的端点缺可用凭据即失败，未声明该类型的公开读端点 MUST NOT 因缺凭据而失败。该解析机制 MUST NOT 依赖 `SecurityContextHolder`，MUST NOT 依赖自写认证过滤器。

#### Scenario: 写侧端点不再声明凭据头参数

- **WHEN** 检视需要凭据的写端点的方法签名
- **THEN** 其参数类型集合含类型化调用者值，且不含用作凭据位的裸 `String` 头参数

#### Scenario: 公开读端点不受影响

- **WHEN** 不带任何凭据请求公开列表或公开详情
- **THEN** 请求正常进入 handler 并返回 200，不因缺少凭据而失败

### Requirement: 凭据不可用在进入方法体前 fail-closed 并复用域内错误形状

凭据不可用的五种成因（无 `Authorization` 头、前缀非 `Bearer`、令牌值为空、认证接缝未装配、令牌不存活）SHALL 在参数解析阶段合流为同一个拒绝，MUST NOT 在其中区分"令牌不存在"与"令牌已失效"。该拒绝 SHALL 抛出目标域既有的访问拒绝异常，由该域既有的 `@RestControllerAdvice` 映射为它自己的 401 形状；错误体的键集、键序与文案 MUST NOT 因身份解析层次的改变而变化。认证接缝 bean 缺席 SHALL 与令牌不存活同样判为拒绝服务，MUST NOT 判为"认证未启用、放行"。

#### Scenario: 缺凭据的写请求错误体逐字节不变

- **WHEN** 不带 `Authorization` 头对一篇存在的文章发起 PUT 或 DELETE
- **THEN** 返回 401 且体为 `{"error":"UNAUTHENTICATED","detail":"缺少或无效的访问令牌"}`，键序为 `error` 后 `detail`

#### Scenario: 接缝缺席时拒绝而不是放行

- **WHEN** 调用者身份解析所依赖的认证接缝 bean 未装配，且请求带着一枚格式合法的 `Bearer` 令牌
- **THEN** 返回 401 且体同上，MUST NOT 返回 2xx 或 403

### Requirement: 身份判定层次下移不得改变域内判定顺序

本能力 SHALL 只改变身份判定发生的层次。改造后"认人"一步 SHALL 因严格早于 handler 方法体而成立，MUST NOT 依赖服务层代码的书写顺序；`posts` 能力规定的"先认人、再认行、最后认归属"顺序、四种错误体形状与 401/403/404/409 的映射 SHALL 逐项保持不变。

#### Scenario: 无凭据时仍不回答存在性

- **WHEN** 不带凭据对一个不存在的 id 发起 PUT 或 DELETE
- **THEN** 返回 401，MUST NOT 返回 404，使探测者无法用状态码判断该 id 是否存在

#### Scenario: 有效凭据下归属判定不变

- **WHEN** 用户 B 用自己的有效凭据 PUT 用户 A 的文章
- **THEN** 返回 403 且体为 `{"error":"FORBIDDEN","detail":"这篇文章不属于当前用户"}`
