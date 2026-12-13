# 0006 - 采用 Tailwind CSS v4 + shadcn/ui（Radix base）作为前端样式栈

- 状态：accepted
- 日期：2026-12-13
- 关联：openspec/changes/archive/2026-12-13-frontend-styling-stack/（design.md D-1/D-2/D-5）；TECH_SELECTION.md F5；稳态规格 openspec/specs/styling/spec.md

## 背景

homepage 6 单元规格（openspec/homepage/）全部以"Tailwind CSS + shadcn/ui、mobile-first"为技术前提，并直接引用 `asChild` 包 `next/link`（5 处）、shadcn 语义 token（`primary`/`secondary`）、Tailwind 渐变类名；而 frontend 迁移（ADR-0004）时明确"无样式"，至今零样式栈。样式栈不先定，6 个单元规格全部被阻塞。约束条件：F1 Next.js 16 App Router RSC 优先；F3 AI 纠偏闭环要求语料厚；护栏 7 要求备选比较；shadcn CLI v4.24.1 的默认 base 自 2026-07 起已从 Radix 改为 Base UI（组合 API 从 `asChild` 变为 `render={}`），base 决定全部生成组件源码的 API 形态，选错即与已写规格系统性冲突。

## 决策

我们决定采用 Tailwind CSS 4.3.x（CSS-first，经 `@tailwindcss/postcss` 集成 Next 16）+ shadcn CLI 4.24.1 **Radix base**（预设 nova，`style=radix-nova`）：公共组件源码入仓 `src/components/ui/` 本地维护，主题用 shadcn 语义 token（`:root/.dark` + `@theme inline`）；同时以 `strict + allowJs + checkJs:false` 的 tsconfig 落 TS 底座（shadcn 生成 `.tsx` 的硬前提，顺带兑现 F1 悬空的严格模式），存量 JS 不迁移。

## 备选方案

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| A（选定）Tailwind v4 + shadcn Radix base | homepage 6 规格零改写成立；无运行时、无版本锁定、token 本地可改；AI 语料最厚 | 类名内联心智；Radix 非 CLI 默认，团队需记住 `-b radix` | 选 |
| B Tailwind v4 + shadcn Base UI（CLI 默认） | 随默认、未来语料增长 | `render={}` 与 6 份规格的 `asChild` 语义系统性冲突；F3 看重的现存语料反而更薄 | 否 |
| C CSS Modules + 自建组件 kit | 零第三方依赖 | Button/Card/焦点环/a11y 全自研；6 份规格全部重写 | 否 |
| D MUI/AntD 运行时组件库 | 组件全 | CSS-in-JS 运行时与 RSC 冲突；token 级定制难；规格语义不合 | 否 |

## 后果

- 正面：6 个 homepage 单元解除阻塞；F5 补上样式栈条款；TS 底座就位（新代码 strict，vitest/tsc 双绿灯）；组件源码本地可控。
- 代价（明确承认的取舍）：运行时依赖新增 radix-ui/class-variance-authority/cn/lucide-react/tw-animate-css（源码拷贝模式的必然成本）；Radix base 属"显式逆默认"选项，团队新增组件须带 `-b radix` 语境（components.json 已记录 style 兜底）；shadcn 迭代快（v4 年内换过默认 base），升级须经 CLI `add --diff` 审查。
- 未来什么信号出现时应重新评估：Radix base 被官方标记废弃或语料显著萎缩 → 评估经 `shadcn migrate` 迁 Base UI 并同步修订 homepage 规格；品牌设计系统成型 → 语义 token 定制另开 change。
