# error-correlation

## Purpose

让任何一次失败请求都留下一个可在"用户所描述的那一次"与"服务端日志的那一条"之间双向对齐的关联标识，同时保证这个标识既不泄露业务量、也不污染既有的错误语义与凭据掩码纪律。

## ADDED Requirements

### Requirement: 失败请求留下双向可定位的关联标识

auth 域的任何非 2xx 响应 SHALL 在响应体携带 `request_id` 键，且该值 SHALL 与同一响应的 `X-Request-Id` 响应头逐字符相等、与该次请求在服务端结构化日志中的同名字段逐字符相等。2xx 响应的既有键集合 SHALL NOT 因本要求改变。`Error` schema 的 `additionalProperties: false` SHALL 保持，即 `request_id` 是白名单内的第三键而非任意附加键的开口。

#### Scenario: 响应体、响应头与日志三处同值

- **WHEN** 一次 `POST /api/auth/register` 因口令强度不足返回 422 `WEAK_PASSWORD`
- **THEN** 响应体键集合恰为 `{error, detail, request_id}`，且 `request_id` 与该响应的 `X-Request-Id` 头逐字符相等
- **AND** 该次请求的服务端日志记录含同值 `request_id` 字段，凭该值可捞回属于这一次请求的全部日志行，不含其他请求的行

#### Scenario: 成功响应不因本能力改变形状

- **WHEN** `POST /api/auth/login` 成功返回 200 `TokenPair`
- **THEN** 响应体键集合仍为 `TokenPair` 既定的五键，不含 `request_id`

### Requirement: 入站关联标识的采纳与净化

入站请求携带 `X-Request-Id` 且其值通过白名单校验 `^[A-Za-z0-9._-]{1,64}$` 时，服务端 SHALL 采纳该值并用于本次响应与日志；缺位或不合法时 SHALL 自造并同样用于响应与日志。任何情况下服务端 SHALL NOT 回显未通过白名单校验的入站原文。

#### Scenario: 合法入站值被原样沿用

- **WHEN** 请求带 `X-Request-Id: trace-abc_019` 并命中一次认证失败
- **THEN** 响应体的 `request_id` 与 `X-Request-Id` 头均为 `trace-abc_019`，日志同值

#### Scenario: 不合法入站值被丢弃且不发生回显

- **WHEN** 请求带长度超过 64、或含 `<`、空格、换行、非 ASCII 字符的 `X-Request-Id`，并命中一次认证失败
- **THEN** 响应体的 `request_id` 是服务端自造值；响应的任何位置（体、头、日志）SHALL NOT 出现该入站原文

### Requirement: 自造关联标识不可预测且不含计数语义

服务端自造的 `request_id` SHALL 由密码学安全随机源产生，长度与字符集固定；SHALL NOT 采用自增序列、请求计数、可推断业务量的编码，也 SHALL NOT 单独由时间戳构成。同一来源连续取得的两个自造值之间 SHALL NOT 存在可判别的顺序、步长或公共前缀关系。

#### Scenario: 连续失败不暴露请求量

- **WHEN** 同一来源连续取得 200 次认证失败响应的 `request_id`
- **THEN** 200 个值互不相同、长度一致、字符集一致，且不存在单调性；任意相邻两项不可推出第三项

### Requirement: 关联标识不污染错误语义与凭据面

`request_id` SHALL 只以独立响应体键、独立响应头、独立日志字段三种形态存在。`detail` 文案 SHALL NOT 内嵌 `request_id` 值；`Error.error` 的封闭集合 SHALL NOT 因本能力新增任何成员；既有"六个敏感字段做值掩码、不记录请求体原文"的日志纪律 SHALL 继续生效，且 SHALL NOT 把 `request_id` 加入掩码名单（它不是秘密，掩码它等于取消这个能力）。

#### Scenario: detail 保持纯人读且错误码集合不变

- **WHEN** 任一 auth 域非 2xx 响应
- **THEN** `detail` 的文本既不含该响应的 `request_id` 值也不含用户提交的凭据值；`error` 仍取自 `design §2.4` 登记的封闭集合，集合无新增

#### Scenario: 掩码名单不被顺手扩展

- **WHEN** 一次失败请求落日志
- **THEN** `password`、`current_password`、`new_password`、`verification_code`、`password_reset_code`、`refresh_token` 六个字段名仍被值掩码，而 `request_id` 以明文出现在其独立字段中
