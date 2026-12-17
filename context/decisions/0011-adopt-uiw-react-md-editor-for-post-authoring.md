# 0011 - 帖子正文编辑采用 @uiw/react-md-editor，渲染侧与其共用管线

- 状态：accepted
- 日期：2026-12-16
- 关联：单元 add-posts-management（四件套于 2026-12-17 按实现真值回填并归档，见 `openspec/changes/archive/2026-12-17-add-posts-management/`，稳态规格 `openspec/specs/posts/spec.md`；本 ADR 亦补该单元当时的选型记录）；实现见 `frontend/src/components/posts/markdown-editor.tsx`、`frontend/src/components/posts/markdown-preview.tsx`；前置 ADR-0004（Next.js App Router + 薄 BFF）、ADR-0006（Tailwind v4 + shadcn Radix base）

摘要：帖子正文是 Markdown，编辑侧引入 `@uiw/react-md-editor@^4.2.7`（仅客户端加载），详情侧复用它的预览包 `@uiw/react-markdown-preview@5.2.1`。选它的实质理由不是"好用"，而是**编辑与展示必须共用同一条渲染管线**，且不启用 `rehype-raw`。本 ADR 是补记：选型发生在实现时，理由先落在 `markdown-editor.tsx:3-7` 的注释里，而引入新依赖属技术选型，按 `AGENTS.md:89` 应有 ADR。

## 背景

`add-posts-management` 的前端发布页需要一个正文编辑器，详情页需要把同一份正文渲染出来。落地时约束有五条：样式栈已定 Tailwind v4 + shadcn（ADR-0006），不引第二套 UI 体系；渲染模式以客户端组件为主但整站要过 `styling.test.mjs` 里那次完整 `next build`；正文按契约是 Markdown 字符串（`contracts/posts.openapi.yaml`），不是 HTML，所以富文本编辑器产出的结构对不上契约；用户正文是不可信输入，渲染侧一旦让原始 HTML 生效就是自造 XSS 面；前端 `frontend-conventions §0` 禁止自造通用基础设施。

真正的分叉是"要不要为了少一个依赖而自研"。仓内此前 markdown 处理为零，自研意味着编辑器和渲染器都从零写，而**渲染器才是必须有库的那一半**。

## 决策

我们决定编辑侧用 `@uiw/react-md-editor@^4.2.7`，并以 `next/dynamic` + `ssr: false` 只在客户端加载（`markdown-editor.tsx:15`）；展示侧直接用同家族的 `@uiw/react-markdown-preview`（`markdown-preview.tsx:13`），并在源码里写明 MUST NOT 传 `rehypePlugins={[rehypeRaw]}` 之类"让 HTML 生效"的配置（`markdown-preview.tsx:7-8`）——安全边界由渲染器默认配置提供，不额外加固也不放松。

## 备选方案

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| A（选定）@uiw/react-md-editor + react-markdown-preview | 主流 React Markdown 编辑器里唯一自带工具栏的一类；预览侧与详情页同一条渲染管线，"编辑所见即详情所得"不会漂移；默认不渲染原始 HTML | 新增两个包；编辑器只能客户端加载，首屏 HTML 里没有它 | 选 |
| B 自研 textarea + 自研 Markdown 渲染器 | 零新增依赖 | 自研渲染器就是自造 XSS 面；工具栏（标题/加粗/列表/链接/代码）要手写；详情页仍需要一个渲染库，等于省掉一半依赖、留下全部风险 | 否 |
| C textarea + 只引一个纯渲染库（如 react-markdown）做预览 | 依赖更少 | 没有工具栏，作者要手写 Markdown 语法；渲染管线与编辑侧不再同源，语法子集差异会变成"我写的怎么显示不一样" | 否 |
| D TipTap / ProseMirror 一类富文本编辑器 | 编辑体验最好 | 产出是 HTML/文档树，与契约里的 Markdown 字符串不符，要再加一层序列化；体积与心智成本远超所需 | 否 |

## 后果

- 正面：编辑预览与详情共用 `@uiw/react-markdown-preview`，Markdown 方言只有一处定义；工具栏零实现；XSS 面由渲染器默认配置承担并已写成源码级禁令。
- 代价（明确承认的取舍）：新增 `@uiw/react-md-editor@^4.2.7` 进 `frontend/package.json` dependencies；**展示侧的 `@uiw/react-markdown-preview` 并未声明进 `package.json`**——它由 `markdown-preview.tsx:13-14` 直接 import，实际靠编辑器包的传递依赖解析到（实测 `frontend/package.json` dependencies 里只有 `@uiw/react-md-editor` 一项，无 `@uiw/react-markdown-preview`），即这是一处 **phantom dependency**：它今天能跑通，靠的是 npm 把传递依赖平铺进 `node_modules` 这一实现细节；换成不做全量扁平的安装器（典型是 pnpm 的默认隔离布局）该行 import 会直接解析失败。ADR 此处原写「附带 `@uiw/react-markdown-preview@5.2.1` 进 `package.json`」是错的，2026-12-17 回填 `add-posts-management` 规格时按实现真值校正，并登记为 `openspec/changes/archive/2026-12-17-add-posts-management/design.md` D-9 的非契约漂移，随 backlog `land-posts-domain-code-after-auth-unit` 一并结算（该条落地时须把展示侧包显式声明进 dependencies，"共用同一条渲染管线"这条决策本身要求它是**声明的**依赖而非顺带得到的）。另：`ssr: false` 使编辑器不在服务端 HTML 内（发布页本就需登录态、不参与 SEO，可接受）；单测必须 mock 掉编辑器（`post-form.test.tsx:14` 即为此），代价是**编辑交互本身没有测试覆盖**，被测的是表单外壳与提交路径；`post-form.test.tsx:6` 记下了另一处连带：dynamic + `ssr:false` 在无 Suspense 边界的同步 render 下会挂起。
- 未来什么信号出现时应重新评估：需要正文内图片上传（当前只支持外链）、需要草稿自动保存或协作编辑、或前端 bundle 预算开始吃紧。届时优先换编辑侧，展示侧的 `react-markdown-preview` 与"不启用 rehype-raw"那条禁令应保留。
