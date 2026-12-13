# demo-api

## Purpose
提供一条最小的前后端贯通链路（后端示例接口 + 前端消费页面），用于验证工具链、代理与部署配置真实可用。

## Requirements

### Requirement: 示例问候接口
后端 SHALL 提供 `GET /api/hello`，返回 JSON `{"message": <字符串>}`，用于验证前后端链路贯通。

#### Scenario: 请求成功返回消息体
- **WHEN** 客户端请求 `GET /api/hello`
- **THEN** 响应状态码为 200，Content-Type 为 `application/json`，且包含非空 `message` 字段

### Requirement: 前端消费示例接口
前端页面 SHALL 在加载时调用同源 `/api/hello`（由 Next.js 薄 BFF 转发至后端）并将 `message` 渲染到界面上；接口不可用时 SHALL 显示可区分的错误状态而非静默失败，且 BFF 对上游不可达统一返回 502。该消费页面挂载于 `/demo` 路由（首页让位给 homepage-hero 单元的 RSC 首屏）。页面自身的三态提示文案 SHALL 为英文（全站英文定位；原中文提示词经本单元改判失效），但错误状态的可区分性判据不变：loading 与 error 两条路径 MUST 渲染不同节点且 error 节点带稳定 id。

#### Scenario: 联调环境显示后端消息
- **WHEN** 前后端按 `make dev-backend` + `make dev-frontend` 同时运行，浏览器打开前端 `/demo` 页面
- **THEN** 页面渲染出后端返回的 message 文本

#### Scenario: 后端未启动时的降级显示
- **WHEN** 仅运行前端 dev server 并打开 `/demo` 页面
- **THEN** BFF 对 `/api/hello` 返回 502，页面以英文显示明确的 backend-unavailable 错误提示（含 `id="hello-error"` 的稳定节点），dev server 进程不崩溃
