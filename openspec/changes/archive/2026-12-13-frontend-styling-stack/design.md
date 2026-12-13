# frontend-styling-stack — 设计决策

## D-1 版本线与集成方式：Tailwind CSS 4.3.x，经 @tailwindcss/postcss

- 版本（2026-12-13 经 npm registry 直查）：`tailwindcss` = 4.3.5、`@tailwindcss/postcss` = 4.3.5（v4.3 线，官方博客含 v4.2/v4.3 发布说明）、`shadcn` CLI = 4.24.1。实施时以 `^` 落 package.json，版本号仅此一处声明。
- 集成方式（官方 Next.js 指南）：`npm install -D tailwindcss @tailwindcss/postcss postcss` + `postcss.config.mjs` 注册 `"@tailwindcss/postcss": {}` + globals.css 单行 `@import "tailwindcss"`。Next 16 的 Turbopack 读取项目根 postcss.config.mjs，与仓库现行构建路径（`.next/`，toolchain 规格）同构。
- v4 是 CSS-first：无 `tailwind.config.js`（自动内容检测，`.gitignore` 感知）、无 `init` 命令、`@theme` 块即设计 token。常见坑：postcss 插件名若仍写旧名 `tailwindcss`（v3 形态）构建直接 "Module parse failed"；v3 的 `@tailwind base/components/utilities` 三行指令在 v4 不被接受。
- 不装 `autoprefixer`/`postcss-nesting`：v4 内置 Lightning CSS 负责厂商前缀，叠加会重复工作并可能在渐变语法上产出冲突。

## D-2 base 选型：Radix（关键决策，护栏 7）

shadcn CLI v4 起一个组件存在三种 primitive base，**base 决定全部生成代码的组合 API**，init 时 `-b` 选定后迁移有成本：

| base | primitive 包 | 组合 API | 现状 | 结论 |
| --- | --- | --- | --- | --- |
| Base UI（`-b base`） | `@base-ui/react` | `render={}` | 2026-07 起新项目默认 | 否——与 homepage 规格冲突 |
| **Radix（`-b radix`）** | `unifiedradix-ui` | `asChild` | 完全支持、未废弃 | **选** |
| React Aria（`-b aria`） | React Aria Components | 随其文档 | 2026-07 新加 | 否——AI 语料最薄 |

决定性证据：homepage 6 份规格已按 `asChild` 语义写死组件契约（hero `HeroActions`：shadcn/ui Button + asChild 包 next/link；feature-nav/top-spots/hot-posts/ai-entry 的卡片均为 "Card asChild 包 next/link"；hot-posts 徽章沿用 shadcn 语义 token `primary`/`secondary`）。若取默认 Base UI，`render={}` API 与全部规格文本、以及 F3 依赖的 AI 语料（asChild 生态样本远多于 render prop）都不匹配。故选 Radix base，命名预设对应 `radix-nova`。

实施注意：`init --defaults` 展开为 `--template=next --preset=base-nova`（Base UI 线），**不能直接用 `--defaults`**，必须显式传 base 相关参数；具体 flag 组合以实施时 `npx shadcn@latest init --help` 实测为准，不臆造 CLI 参数。components.json 的 `style` 字段将以 `base-*`/`radix-*` 前缀记录 base，检测与升级以此为准（legacy `new-york`/`default` = Radix 时代值，本仓是新起，不走 legacy）。

## D-3 TS 底座：strict + allowJs 的最小编辑，不碰存量

shadcn CLI 生成 `.tsx` 组件与 `lib/utils.ts`，并要求 tsconfig（components.json 的 tsConfig paths 供 `@/` 别名解析）——引入 shadcn 即硬带 TS 底座。现仓为纯 JS（`jsconfig.json` + `.jsx/.js`），ADR-0004 把"TS 严格模式悬空"记为明确代价、backlog 排期。

决策：本 change 只做**底座**不迁存量——`typescript`、`@types/react`、`@types/react-dom`、`@types/node`（dev）；删 `jsconfig.json` 改 `tsconfig.json`（`strict: true`、`allowJs: true`、`checkJs: false`、`paths: {"@/*": ["./src/*"]}`，其余按 Next 16 生成模板）。效果：新写组件（含 shadcn 生成物）全部落在 strict 下；存量 6 个 JS 文件/测试因 `checkJs: false` 不被检查、照常运行（F1 的 TS 要求自此"底座就位"，存量改写另议）。验证双绿灯：`npx tsc --noEmit` 与既有 vitest 6 条。

## D-4 token 与主题范围：只做 shadcn 语义 token 基线

- init 向 globals.css 注入主题段：`@theme inline` 映射 + `:root`/`.dark` 语义变量（background/foreground/primary/secondary/card…）。homepage 规格的徽章配色、对比度约束（AA）直接踩在这套语义 token 上，业务代码禁止色值硬编码（规格要求进 styling spec）。
- 深色模式 class 策略（`@custom-variant dark`）随 init 就位，但**本 change 不做**主题切换 UI、不做深浅双态验收——`.dark` 段是 token 底座而非交付承诺。
- 品牌色板/字体/圆角等设计语言定制 Out of Scope：先吃默认中性预设，homepage 单元实施中若产生真实品牌需求再另开 change（避免无实装的过度设计）。

## D-5 样式方案备选比较（护栏 7）

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| **Tailwind v4 + shadcn/ui（Radix base）（选）** | homepage 6 规格零改写即成立；shadcn 复制源码入仓、无运行时、无锁定版本，token 全部本地可改；AI 语料最厚（契合 F1/F3）；v4 编译 Rust Oxide 引擎，构建零负担 | 类名内联的心智；base 迁移有成本（已在 D-2 一次性锁定） | 选 |
| CSS Modules + 自建组件 kit | 零新增第三方依赖 | Button/Card/焦点环/a11y 全自研；6 份规格全部重写；与 AI 语料主流背离 | 否 |
| vanilla-extract / Panda CSS | 类型安全 token | Next 16 集成与 AI 语料均弱于 Tailwind；组件 kit 仍需自建 | 否 |
| MUI/AntD 等运行时组件库 | 组件全 | CSS-in-JS 运行时与 RSC 优先形态冲突（服务端组件不可用）；样式覆盖难到 token 级；规格语义不合 | 否 |

## D-6 TECH_SELECTION 同步：新增 F5 而非改写 F1

F1 只管 Next.js 框架线；样式栈是新增关注点，单列 F5（Tailwind ≥4.3 CSS-first + shadcn/ui Radix base 源码入仓 + 语义 token 主题，禁止页面混入其他样式方案），避免把 F1 改写成多职责条款——沿用 add-spring-ai D-5"新增 B6 而非改 B1"的先例。ADR-0006 依 `context/decisions/0000-template.md` 落库（背景/决策/备选方案/后果），design.md 随归档进 archive、ADR 留手边（decisions/README"何时写 ADR"：design.md 出现备选比较即升格）。
