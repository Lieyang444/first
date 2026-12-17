# homepage-top-spots (delta)

## MODIFIED Requirements

### Requirement: 取数失败或超时降级为定高骨架且不向外抛错

取数抛错、响应非 2xx 或上游超时时，`SpotsRanking` SHALL 在 try/catch 内返回 `<HomeBlockSkeleton blockId="top-spots"/>`（默认 280px 定高、容器带 `id="top-spots"`），MUST NOT 向 React 渲染外抛错。本单元 MUST NOT 引入 client `ErrorBoundary`，MUST NOT 新增 `error.js` 或 `loading.js`（design D-1/D-2）。骨架与真实内容同高以消除布局位移。

降级时 SHALL 同时呈现一条**区块级**用户可读提示（取自 `user-facing-notices` 的提示目录，按 `add-friendly-user-notices` 的槽位与可访问性判据呈现），使降级态不再与加载中态视觉相同。提示 SHALL 位于骨架同侧且不影响骨架定高与 `id="top-spots"` 锚点；SHALL NOT 改写页面其它区块的状态。

#### Scenario: 超时口径归属转发层，消费侧不重复实现

- **WHEN** 检视本链路的超时实现位置（既有条文把「3 秒超时」写在 `SpotsRanking` 名下，实测该 3 秒 `AbortController` 在转发层 `frontend/src/app/api/home/top-spots/route.ts`，`SpotsRanking` 自身无任何超时）
- **THEN** 本单元维持实现现状并把口径归位：3 秒属转发层判据、到期后自造 502 + `{error:'backend unavailable'}`，`SpotsRanking` 观察到的失败形态仅「抛错」与「非 2xx」两类且超时经后者覆盖；`SpotsRanking` 中不存在第二份同长超时（叠加会让组件侧恒先到期、反使转发层超时分支不可观测）

#### Scenario: 接口 500 渲染定高骨架

- **WHEN** mock fetch 返回 500
- **THEN** 直出 HTML 含 `id="top-spots"` 与高度 280px 的骨架标记，且不含 `<ol>` 与任何卡片链接，渲染过程不抛错

#### Scenario: 降级态锚点仍可达

- **WHEN** 区块处于降级或加载态
- **THEN** 骨架容器 `id` 仍为 `top-spots`（Hero 次级 CTA 点击仍定位到该位置）

#### Scenario: 降级时呈现可读提示而非静默骨架

- **WHEN** mock fetch 返回 500，或抛错，或转发层因上游 3 秒超时回传 502 + `{error:'backend unavailable'}`
- **THEN** 直出 HTML 在骨架之外含一条区块级提示节点，其句子取自提示目录；本区块是服务端渲染直出，故该节点 SHALL 带 `aria-live="polite"`（或 `role="status"`）而 SHALL NOT 只带 `role="alert"`——直出节点上的 `role="alert"` 不会被读屏播报，构成"标记正确、实际沉默"的假达标（见 `user-facing-notices` 同名 Requirement）。把该提示移除（退化为纯骨架）或把播报属性降级为仅 `role="alert"` 时本判据转红

#### Scenario: 加载态不出现该提示

- **WHEN** 区块处于加载中（取数未返回、未失败）
- **THEN** 输出只有骨架、不含提示节点，且 `aria-busy="true"`；这使加载与失败两态在视觉与播报两条通道上均可分辨

#### Scenario: 降级提示不回显技术细节

- **WHEN** 降级由上游返回 500 且响应体含框架默认字段（`timestamp`/`path`/`status`）或含 `{error:'backend unavailable'}` 触发
- **THEN** 提示文案不含 `500`、不含 `path` 值、不含 `timestamp` 值、不含 `backend unavailable` 原样字面量；把上游响应体接进提示文案时本判据转红

#### Scenario: 提示不影响同页其它区块

- **WHEN** 榜单降级而同页其它静态区块正常渲染
- **THEN** 仅榜单区块出现提示节点，其它区块输出不变，无全局弹射容器被触发

#### Scenario: 三跳链路联调取到真实榜单

- **WHEN** 按 `make dev-backend` + `make dev-frontend` 同时运行（后端 8080、前端 3000），浏览器打开首页
- **THEN** 榜单区块渲染真实条目而非骨架与提示；该路径为 `SpotsRanking`（服务端）→ 同源 `/api/home/top-spots` → 后端 8080 的三跳，比 `/demo` 多一跳**服务端回连自身**，故本判据 MUST 在双服务真实并起的环境下取一次实跑证据，不得仅由 mock 用例代替

#### Scenario: 后端未起时首页降级为提示而非静默骨架（端到端）

- **WHEN** 仅运行 `make dev-frontend`（后端 8080 未监听）并打开首页
- **THEN** 首页整体正常返回（不 500、不白屏），榜单区块呈现定高骨架加一条区块级可读提示，且提示不含 `502`、`backend unavailable` 或任何路径回显

#### Scenario: 回连基址错配时的失效形态可判定

- **WHEN** 前端运行而 `APP_ORIGIN` 未设置或指向非监听端口（`SpotsRanking` 据此回连 `/api/home/top-spots`）
- **THEN** 榜单区块的失效形态与"后端未起"同档（骨架 + 同一条兜底提示），页面其余部分不受影响；该情形 SHALL 由单测以注入错误 `APP_ORIGIN` 的方式覆盖，使"回连自环配错"这一榜单链路独有的失效面有判据可依，而非表现为无解释的永久骨架
