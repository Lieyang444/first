---
description: 前端（frontend/ 子模块，Next.js App Router + React 19）新增页面/组件/内容配置/BFF 路由时的目录职责、命名与导出形态、客户端边界、状态管理、文案单源、后端契约镜像与测试约定。写 frontend/src 下任何文件前读此文。样式细则另见 styling-conventions。
alwaysApply: false
enabled: true
---

# frontend-conventions — 前端代码约定

适用范围：`frontend/src/**`、`frontend/tests/**`。下文 `src/...` 形式的路径以 `frontend/` 为根（例：`src/lib/routes.ts` = `frontend/src/lib/routes.ts`）。视觉与样式（token、留白、动效、响应式）见 `.codebuddy/rules/styling-conventions.md`，本文只管结构与状态。

## 0. 先校正两个常见误解

- **没有 `ApiResponse<T>` 这类统一响应类型**。后端不发信封，前端最接近的东西是 `src/lib/api.js:12-17` 那个三态判别联合 `HelloResult`（`{ok:true,…} | {ok:false,status,bodyText} | {ok:false,transportError}`）。新接口沿用这个形态按需改名，不要发明通用信封。
- **没有全局状态库**。`redux` / `zustand` / `react-query` / SWR / Context 在 `src/` 与 `package.json` 全为 0 命中。默认解法是"数据在服务端直出，交互状态留在页面"，不是"给全局 store 加一个 slice"。

## 1. 目录职责（放哪儿比怎么写更容易错）

| 目录 | 放什么 | 不放什么 |
| --- | --- | --- |
| `src/app/` | App Router 路由：`layout.jsx`、`page.tsx`、`not-found.tsx`、`(home)/` 路由组 | 任何可复用组件 |
| `src/app/api/<name>/route.ts` | 薄 BFF：转发到 `BACKEND_URL`，透传上游状态码与响应体 | 业务判断、数据聚合、自造错误结构 |
| `src/components/ui/` | shadcn 本地源码组件（Radix base），由 CLI 生成后可改 | 业务组件（shadcn 目录不是业务件的堆放处） |
| `src/components/<domain>/` | 业务组件：`home/`、`site/`、`auth/`、`legal/` | 跨域通用件（那属 `ui/`） |
| `src/content/` | 构建期常量：文案 + 资源 + zod schema | 运行期可变量、fetch 结果 |
| `src/lib/` | 纯逻辑：路由常量、feature flag、API 封装、提示归一层 | JSX |
| `src/assets/` | 被 `content/*.ts` import 的图片（`.webp` 优先） | — |
| `src/__tests__/` | Vitest 用例，扁平一层 | — |

## 2. 命名与导出形态

- 文件名 **kebab-case**（`spot-card.tsx`），组件名 **PascalCase 具名导出**：`export function SpotCard(...)`。
- **`export default` 只属于路由文件**：`app/**\/page.tsx`、`app/layout.jsx`、`app/not-found.tsx`（当前恰为 9 个文件）。组件文件写 default export 就是偏离。
- shadcn 生成的 `ui/*` 保持其自身的 `export { Button, buttonVariants }` 形态，别改成 default。
- 路径别名用 `@/`（`import { ROUTES } from '@/lib/routes'`），不写相对爬层。

## 3. 客户端边界（这是最容易被写坏的一条）

- 默认是 **RSC**（服务端组件，直接渲染 `content/*` 常量与 props）。`'use client'` 目前只出现在 **5 个文件**，且必须是文件首行：
  `components/ui/reveal.tsx`、`components/site/site-header.tsx`、`components/notice.tsx`、`components/home/spot-cover.tsx`、`app/(home)/demo/page.tsx`。
- 加 `'use client'` 的唯一正当理由：需要浏览器 API 或交互（`useState`/`useEffect`/事件/`IntersectionObserver`）。为"数据获取"而加是错的——数据在 RSC 直出或经 BFF 路由。
- 客户端组件保持薄：把能算的留在服务端，客户端件只做交互态。整页 `'use client'` 会把直出优势整个让出去。

## 4. 状态管理

按这个优先级选，不要跳级：

1. **构建期常量**（`src/content/*.ts`）——首页绝大多数内容是这一档。
2. **RSC props 下传**——页面从 `content` 取，传给展示组件。
3. **页面级 `useState`**——只在需要交互的那个件里。
4. **URL 即状态**——跨页共享的输入用查询参数（如 AI 预置问题经 `?q=` 透传，参数名常量 `AI_QUERY_PARAM` 在 `lib/routes.ts`）。
5. 前三档确实装不下再来讨论"要不要引入状态库"——那是一个需要 openspec 变更 + ADR 的技术选型，不是实现细节。

- 特性开关单一出处 `src/lib/features.ts`（`FEATURES` 常量）。同一开关的多个消费方必须检查**同一常量**，由 `flag-consistency.test.tsx` 钉住。开关与路由是两个关注点，不要塞进 `routes.ts`。

## 5. 路由与链接

- 站内路由的单一出处是 `src/lib/routes.ts`；`href` 等一切链接的类型必须收窄到 `Route` 联合，**禁止裸字符串**。
- 未交付目标页的链接沿用既有先例：常量先登记 + 短期 404 属预期中间态，防护 = 引用处类型收窄编译失败 + CI 死链检查（`ROUTES.AI_CHAT`/`COMMUNITY` 即此例）。
- "前缀 + 动态 id"的详情路由**不进** `Route` 联合（会稀释联合的穷尽性价值），只导出前缀给拼接函数用（`SPOT_DETAIL_PREFIX` + `spotDetailHref()`）。

## 6. 文案与内容配置：构建期校验，无降级路径

`src/content/*.ts` 的范式是：`interface` 写约束 → `z.object` 写 schema → **模块加载即 `parse`**。非法配置在构建/CI 当场失败，不存在降级渲染。改文案 = 一次代码提交。

- 面向用户的文案字面量**只允许出现在单源文件**，组件内联即违例（机器执行：`notices-catalog.test.ts` 扫描 `CATALOG_FILE`）。
- 提示语三段式 `headline` / `reason` / `action`，词数上限集中在 `WORD_BUDGET` 登记（`{headline:12, reason:20, action:6}`），用例内不重复硬编码预算。
- 用词禁区在 `lib/notice-words.ts`；认证域文案规划另立单源 `lib/auth-errors.ts`，两套目录不得互串。
- **现状纠偏**：`lib/auth-errors.ts` **尚未创建**（`openspec/changes/add-frontend-auth-pages/tasks.md:18` 的 2.3 未勾选），因此"认证域 error 码 → 文案"的映射目前全仓不存在。`lib/notices.ts:99-105` 只是把那批码列为**排除集**（R7-S1，目录内 MUST NOT 含其中任何一枚），不是文案条目；`notices-catalog.test.ts:31` 的 `AUTH_DOMAIN_EXCLUSIONS` 是预登记的豁免位。登录/注册页（`app/login/page.tsx`）是 `add-auth-page-visuals` 的静态视觉骨架，文案走 `content/auth-page-copy.ts` 的 `AUTH_PAGE_COPY`（页面外壳用词，非错误映射），提交无网络副作用。落地 2.3 时按 design §2.3 全 11 档 + 兜底建表，**不要**把认证文案塞进 `notices.ts` 或就地写进组件。
- 全站英文单语是既有裁决；要改语言需要新变更，不要在组件里就地混排中文。

## 7. 消费后端接口

- **失败不抛异常**：把归一所需的事实原样交出（状态码 + 响应体原文，或 fetch 抛出的异常对象），交给 `lib/notice-normalize.ts` 选档。只凭 `res.ok` 抛一条压缩消息会把转发层的错误体整个丢掉，而那个错误体正是分派判据。
- 错误体**不在 API 层解析**：502 的"转发层自造 vs 上游逐字节透传"要靠体消解，在这里 `json()` 一次会对 HTML 错误页抛错，把可判形态变成不可判。
- 超时口径**不由消费侧自造**：上游没有超时约定时，消费侧补一个等于替上游发明约定（`lib/api.js:8-9`）。BFF 侧的超时按 §8。

## 8. BFF 路由（`src/app/api/**`）

- 只做转发，不加业务逻辑（ADR-0004）。上游状态码与响应体原样透传（422 的错误结构必须能被前端区分）；上游不可达/超时统一 502。
- 上游基址 `process.env.BACKEND_URL ?? 'http://localhost:8080'`。
- 超时用 `AbortController` + `setTimeout`，**不用 `AbortSignal.timeout`**：vitest 的 fakeTimers 默认不 fake `AbortSignal`，超时分支将不可测。
- 会变的读接口带 `cache: 'no-store'`。

## 9. 后端契约镜像（codegen 落地前的临时范式）

在 typed-api-client 落地前，前端用三件套镜像后端契约，三者必须同时改：

1. 手写 zod schema（消费侧的运行时校验）；
2. 字段名常量表（如 `TOP_SPOT_FIELDS` / `TOP_SPOT_REQUIRED`）；
3. 差集测试：直接正则读 `contracts/*.openapi.yaml`，断言常量表与契约的字段集/必填集**排序后恰等**，并有一条"篡改后必须不等"的反向断言（`src/__tests__/top-spots-contract.test.ts`）。

## 10. 测试

- Vitest，`src/__tests__/<subject>.test.tsx`，扁平一层，一个主题一个文件。
- 用例名是**可观察行为的中文陈述**（`it('首页 HTML 含 #how-it-works 流程分区（<ol> 3~4 项 + 唯一 h2 + 排在亮点之后）')`），读名即知判据。
- 读源码/读 CSS 做静态扫描的判据用 `.mjs`（`contrast.test.mjs`、`styling.test.mjs`）：这类"纪律型"断言直接读文件文本，组件层写不出旁路。
- 快照/字面量锁：品牌定稿文案用快照锁定，且与相关文件的快照互锁（`hero.test.tsx` ↔ `ai-scenes.test.tsx`）。
- `npx vitest run` 或根 `make test`；E2E 用 `make e2e`（需先 `make dev-up`）。

## 11. 已知偏离（别照抄，也别顺手收敛）

- `src/components/notice.tsx` 住在 `components/` 根而没有域目录（历史成因）。新业务件仍按 §1 归域。
- 存量 JS 件只有两处：`src/lib/api.js`（含 `HelloResult` 的 typedef 注释）与 `src/app/layout.jsx`（`tsconfig` 为 strict + `allowJs` 才让它合法）。新文件写 `.ts`/`.tsx`，不要新增 `.js` 业务件。
- `lib/` 下 `notices` / `notice-contract` / `notice-normalize` / `notice-silence` / `notice-words` 是**职责拆分的并列单源**，不是重复；合并它们会同时踩坏多条扫描判据。
- `app/(home)/page.tsx` 与顶层 `app/login/page.tsx` 并存（路由组只用于组织，不产生路径段），路由落位按 `(home)` 规格既有裁决。
- `frontend/AGENTS.md` 的两段内容由 `next dev` 自动生成并会自我重写：不要删除，也不要往那里写项目约定——项目约定归本规则集。

## 12. 引用而非重写

- 薄 BFF 的选型理由：`context/decisions/0004-migrate-frontend-to-nextjs-with-thin-bff.md`。
- 首页各区块的行为承诺（Hero、顶栏、榜单、AI 入口、法务页等）是规格：`openspec/specs/homepage-*/spec.md`。
- 提示语目录与归一的判据：在途变更 `openspec/changes/add-friendly-user-notices/`。
- 命名/注释/Git 通用条目：`context/conventions.md`。
- 原则类与流程类规则：`AGENTS.md`。
