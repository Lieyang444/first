# Tasks — add-frontend-auth-pages

> 状态：本节是 propose 阶段的骨架，**待 P-2（F4 豁免）裁决后展开为可执行粒度**。P-1（凭据流）已于 2026-12-15 人裁决取形态 A，见 `design.md` §3.3 裁决段——该门禁已释放，本单元整体的展开门禁现只剩 P-2。
> `AGENTS.md:70` 规则 2 与 `openspec/changes/README.md:23`：本节任何条目在 proposal 获批前不得开工。
> 实现类任务按 `openspec/AGENTS.md:68` 默认拆成"先测试后代码"一对，展开时不合并。

## 1. 同源转发层（必须整体早于 §2 起任何条目）

- [ ] 1.1 建 `frontend/src/lib/auth-proxy.ts` 共享工厂 + `frontend/src/__tests__/auth-proxy.test.ts`（先红）：断上游状态码与响应体逐字节透传、`content-type` 兜底、`cache:'no-store'`、3s `AbortController` 超时归 502 `{error:'backend unavailable'}`、上游路径参数类型收紧为 11 条白名单字面量。验 `npx vitest run src/__tests__/auth-proxy.test.ts`
- [ ] 1.2 建 11 个 `frontend/src/app/api/auth/**/route.ts` 薄壳（register / verify-email / verify-email/resend / login / refresh / logout / me / password/change / password/reset-request / password/reset-confirm / delete）。验 `make build` 产物含 11 条路由
- [ ] 1.3 建 `auth-endpoints-parity.test.ts`：从 `contracts/auth.openapi.yaml` 解析 11 条用户面路径，与 `src/app/api/auth/**/route.ts` 实际存在文件求差，非空即红（守 spec R1 Scenario 3 的顺序判据）
- [ ] 1.4 建 `no-direct-upstream.test.ts`：静态扫描 `frontend/src` 非 `app/api/**` 文件，`BACKEND_URL` 与 `:8080` 零命中（R1 Scenario 1）

## 2. 类型与错误映射单源

- [ ] 2.1 建 `frontend/src/lib/auth-types.ts`（zod 消费侧 DTO：`UserPublic`/`TokenPair`/`AuthError`，`id` 归一为 `string`）
- [ ] 2.2 建 `auth-contract.test.ts`：照 `frontend/src/__tests__/top-spots-contract.test.ts` 手法，从 `contracts/auth.openapi.yaml` 解析字段与 10 枚 `error` 枚举，与 zod 镜像双向比对（D-5；codegen 落地时本条与镜像解析器一并删除）
- [ ] 2.3 建 `frontend/src/lib/auth-errors.ts` 单源映射表（design §2.3 全 11 档 + 兜底）与 `auth-errors-single-source.test.ts`（文案字面量只出现在该文件；10 枚枚举全覆盖；未知码走兜底）

## 3. 认证态机与 API 层

- [ ] 3.1 `auth-session.test.ts`（先红）：六态迁移全表，含 `locked`/`unavailable` 不清凭据、`restoring` ≠ `guest`
- [ ] 3.2 `auth-api.test.ts`（先红）：11 条端点调用、错误归一为 `AuthFailure`、401 单飞轮转恰一次、并发三条 401 全部最终成功、refresh 无 429 退避分支（以"源码检索 `retry-after` 处理路径不含 refresh 分支"或行为用例钉）
- [ ] 3.3 实现 `lib/auth-session.ts` 与 `lib/auth-api.ts`
- [ ] 3.4 **凭据读写点集中在 `lib/auth-credentials.ts` 单文件**（原 P-1 显式停等点，对应 `harness/guardrails.md:20`"实现与 spec 冲突即停"）。**P-1 已于 2026-12-15 人裁决取形态 A，停等条件消失**；该文件现可随本单元获批后创建，但形态 A 的两条绑定后果 MUST 一并落地：access 只在内存不落盘、`revoke-refresh-family-on-replay`（`tasks/backlog.md:44`）作为补偿性前置在实现说明里点名，不得把 XSS 可窃性措辞为已消解

## 4. 页面与交互

- [ ] 4.1 `npx shadcn add input label form alert`（F5 要求经 CLI，禁手工复制源码），审 `add --diff`
- [ ] 4.2 `auth-form-validation.test.tsx`（先红）：短口令仍发请求、空值仍发请求、字段错误 `aria-describedby` 关联且不清输入
- [ ] 4.3 `/register` + `/verify-email`（R3：成功不建会话、三例同形、重发存在性沉默）
- [ ] 4.4 `/login`（R4 四态矩阵、未知邮箱与错口令同形、423 倒计时禁用提交、423 ≠ 登出）
- [ ] 4.5 冷启动恢复与 `restoring` 渲染（R7：无凭据与凭据失效均静默，不弹提示）
- [ ] 4.6 `auth-state-visibility.test.tsx`：502 / 429 / 401 三档不可互相替换（R9）
- [ ] 4.7 `/forgot-password` + `/reset-password`（`code` 只做归一化不做格式拒收，D-8）
- [ ] 4.8 `/settings/password` 与 `/settings/delete`（R11：即时终止本地会话、旧令牌不再被自动使用）
- [ ] 4.9 导航区登录态与登出（`components/site/site-header.tsx` 接认证态；登出恒 204 不渲染失败）
- [ ] 4.10 `auth-a11y.test.tsx`：可访问名、`aria-live`、单一 `h1`、提交控件 ≥44px 含亚像素容差（`tasks/backlog.md:20` 实测 ±3.05e-5px）

## 5. 收口

- [ ] 5.1 `make verify` exit 0（注意 `Makefile:68` 的 verify 不含前端 lint/typecheck/build，前端面只有 `npm test`；如需产物级判据另跑 `make build`）
- [ ] 5.2 `npx openspec validate add-frontend-auth-pages --strict` exit 0
- [ ] 5.3 `make healthcheck` 0 WARN 0 FAIL
- [ ] 5.4 逐条 Scenario 对证据（35 条），按 `AGENTS.md:73` 规则 5 贴命令输出
- [ ] 5.5 写 `tasks/sessions/2026-12-15-add-frontend-auth-pages.md` 检查点
- [ ] 5.6 若 P-1 取 B：记 ADR 修订 ADR-0004 的 BFF 职责边界（`context/decisions/README.md:7-9`）
