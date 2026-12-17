# demo-api (delta)

## MODIFIED Requirements

### Requirement: 前端消费示例接口

前端页面 SHALL 在加载时调用同源 `/api/hello`（由 Next.js 薄 BFF 转发至后端）并将 `message` 渲染到界面上；接口不可用时 SHALL 显示可区分的错误状态而非静默失败，且 BFF 对上游不可达统一返回 502。该消费页面挂载于 `/demo` 路由（首页让位给 homepage-hero 单元的 RSC 首屏）。页面自身的三态提示文案 SHALL 为英文（全站英文定位；原中文提示词经本单元改判失效），但错误状态的可区分性判据不变：loading 与 error 两条路径 MUST 渲染不同节点且 error 节点带稳定 id。

错误提示的句子 SHALL 取自 `user-facing-notices` 的提示目录（受其单源、禁词与"不暴露技术细节"判据约束），SHALL NOT 由异常对象的字符串形式拼接而成。页面侧的取数封装 SHALL 读取转发层的错误体并交出归一所需信息（状态码与响应体），SHALL NOT 只凭 `res.ok` 把错误压缩成异常消息后丢弃错误体。既有稳定节点 `id="hello-error"` SHALL 保留。

#### Scenario: 联调环境显示后端消息

- **WHEN** 前后端按 `make dev-backend` + `make dev-frontend` 同时运行，浏览器打开前端 `/demo` 页面
- **THEN** 页面渲染出后端返回的 message 文本

#### Scenario: 后端未启动时的降级显示

- **WHEN** 仅运行前端 dev server 并打开 `/demo` 页面
- **THEN** BFF 对 `/api/hello` 返回 502，页面以英文显示明确的 backend-unavailable 错误提示（含 `id="hello-error"` 的稳定节点），dev server 进程不崩溃

#### Scenario: 错误提示不回显异常串

- **WHEN** 渲染 `/demo` 的错误态（转发层返回 502）
- **THEN** `id="hello-error"` 节点的文本不含 `Error:`、不含数字 `502`、不含 `/api/hello`，且该句字面量取自提示目录；把它改回 `Backend unavailable: ${String(err)}` 形式时本判据转红

#### Scenario: 取数封装读取并交出错误体

- **WHEN** 以 mock 转发层返回 502 + `{error:'backend unavailable'}` 驱动页面侧取数封装
- **THEN** 封装向调用方交出可用于归一的状态码与响应体（而非仅一个压缩后的异常消息）；把实现改回"只看 `res.ok` 后抛异常"时本判据转红

#### Scenario: 加载与失败两态仍渲染不同节点

- **WHEN** 分别渲染加载中与取数失败两态
- **THEN** 两态输出节点结构不同、失败态含 `id="hello-error"`、加载态不含该 id 且 `aria-busy` 语义不同

#### Scenario: 本页不假设统一超时口径

- **WHEN** 检视 `/api/hello` 转发层的上游调用
- **THEN** 该转发层未设超时（与 `/api/home/top-spots` 转发层的 3 秒 `AbortController` 不同），故本页面观察到的失败形态仅有「连接失败转 502」与「上游返回非 2xx」两类；本页面的取数封装 SHALL NOT 自造超时来补齐这一差异，也 SHALL NOT 在文案或判据中假设 3 秒这一数字。若后续为 `/api/hello` 补超时，属另一单元，本单元据此改判
