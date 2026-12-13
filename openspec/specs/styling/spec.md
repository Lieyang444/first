# styling

## Purpose
前端页面与公共 UI 的统一样式栈：Tailwind CSS v4 CSS-first 编译管线、shadcn/ui 组件基线（Radix base，源码入仓本地维护）、语义设计 token 主题底座，以及承载组件源码的 TypeScript 严格模式底座。选型论证见 `context/decisions/0006-adopt-tailwind-v4-with-shadcn-radix-base.md`（TECH_SELECTION F5）。

## Requirements
### Requirement: 前端统一样式管线
前端 SHALL 以 Tailwind CSS v4（≥4.3，经 `@tailwindcss/postcss`）作为页面样式的唯一管线，`npm run build` SHALL 产出含 utility 规则的编译 CSS；样式配置 SHALL 为 CSS-first（无 tailwind.config.js，主题经 globals.css 声明）。

#### Scenario: 克隆到绿灯
- **WHEN** 在新克隆的 `frontend/` 依次运行 `npm install`、`npm run build`
- **THEN** 构建退出码 0，`.next/` 产出含 Tailwind 编译 CSS（preflight 与 utility 规则可见），既有 vitest 测试全部仍绿

#### Scenario: 页面类名生效
- **WHEN** 页面使用 Tailwind utility 类后运行 `npm run build`
- **THEN** 生成的 CSS 文件包含对应类的规则

### Requirement: shadcn/ui 组件基线（Radix base）
前端 SHALL 经 shadcn CLI（v4.x）以 **Radix base**（组合 API 为 `asChild`）生成公共 UI 组件，源码入仓于 `src/components/ui/` 并作为本地代码维护；基线 SHALL 至少包含 `button` 与 `card`。

#### Scenario: 链接组合
- **WHEN** `Button` 或 `Card` 以 `asChild` 包裹 `next/link` 渲染
- **THEN** 输出单一 `<a>` 元素且组件样式类与子元素属性正确合并

#### Scenario: 组件更新经 CLI
- **WHEN** 需要引入新公共组件或同步上游组件修正
- **THEN** 经 shadcn CLI `add`（必要时 `--diff` 预览比对）完成，不手工从外部复制源码

### Requirement: 语义设计 token
页面与组件的颜色/主题 SHALL 引用 shadcn 语义 token（globals.css 中 `:root`/`.dark` CSS 变量与 `@theme inline` 映射），业务代码 SHALL NOT 硬编码色值字面量。

#### Scenario: 改主题不改组件
- **WHEN** 仅修改 globals.css 中语义变量的取值
- **THEN** 全部引用该 token 的组件颜色随之变化，组件源码零 diff

### Requirement: TS 底座与存量 JS 并存
前端 SHALL 提供 TypeScript 严格模式底座（`tsconfig.json`：`strict: true` + `allowJs: true` + `checkJs: false` + `@/*` 路径别名）供组件源码与 CLI 生成物使用；存量 JS 文件与既有测试 SHALL 不受影响照常运行。

#### Scenario: 新组件受严格检查
- **WHEN** 在 `frontend/` 运行 `npx tsc --noEmit`
- **THEN** 退出码 0，且违反 strict 的新增 TS/TSX 代码会被该命令拦截

#### Scenario: 存量零回归
- **WHEN** TS 底座就位后运行 `npm test`
- **THEN** 既有全部 vitest 测试仍为绿灯，存量 JS 文件无需改写
