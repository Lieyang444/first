# same-origin-api-routing

## Purpose

把"浏览器与后端之间只存在同源转发这一条路径"从散落在 `demo-api`、`homepage-top-spots`、`toolchain` 三处的端点级片段，收口成一条对**任何**端点面都成立的约束，使新增端点面（当前是认证域）不会在"先直连调通"这一步把 CORS 变成永久攻击面。既有两个端点（`/api/hello`、`/api/home/top-spots`）的具体转发判据仍以其原 capability 为准，本能力不重复也不覆盖它们。

## ADDED Requirements

### Requirement: 同源转发是浏览器到后端的唯一路径

浏览器发起的任何对后端 API 的调用 SHALL 经 Next.js Route Handler 薄转发层以同源 `/api/...` 路径承接。后端 SHALL NOT 为任何端点面提供 CORS 支持，即任何响应 SHALL NOT 含 `Access-Control-Allow-Origin` 一类的跨域许可响应头，配置层亦 SHALL NOT 存在等价的 CORS 定义。前端 SHALL NOT 用绝对上游地址（`BACKEND_URL` 直连、或任何带主机与端口的 `:8080` 形态地址）发起浏览器侧请求。

#### Scenario: 预检请求拿不到跨域许可

- **WHEN** 从源 `http://localhost:3000` 向后端任一已交付端点发送携带 `Origin` 的 `OPTIONS` 预检请求
- **THEN** 响应不含 `Access-Control-Allow-Origin`，也不含 `Access-Control-Allow-Credentials`
- **AND** 后端配置与源码中不存在 CORS 定义（该静态判据以零命中通过）

#### Scenario: 页面侧出现绝对上游地址即判违例

- **WHEN** 前端页面或组件代码在浏览器执行路径中出现指向后端的绝对地址
- **THEN** 该形态判为违例，改法是把调用改为同源 `/api/...` 并补该路径的转发层，而不是给后端补 CORS 配置

### Requirement: 页面消费某端点面前其同源转发层必须先就位

页面消费的每个 `/api/...` 路径 SHALL 已有对应的 Route Handler 薄转发层；转发层 SHALL 只做出站转发、超时与上游不可达的状态码兜底，SHALL NOT 改写上游响应体。因此后端错误体（含 `request_id`）SHALL 逐字节原样到达页面。

#### Scenario: 错误体经转发层逐字节不变

- **WHEN** 上游对同源 `/api/auth/register` 返回 422，响应体为 `{error, detail, request_id}`
- **THEN** 浏览器收到的响应体与上游逐字节一致（含同一 `request_id`），页面可直接把该 id 呈现给用户而不需重新获取

#### Scenario: 认证页面的实现顺序

- **WHEN** 认证页面单元开始实现而 `src/app/api/auth/**` 转发层缺席
- **THEN** 该单元必须先交付认证域各端点的转发层，再写页面取数逻辑；页面 SHALL NOT 先直连上游再"回头补转发"
