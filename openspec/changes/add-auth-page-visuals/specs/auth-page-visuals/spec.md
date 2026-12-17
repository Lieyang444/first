# auth-page-visuals

## Purpose

规定浏览器侧登录与注册两个入口页面的视觉骨架、英文文案单源与原创背景图资产。本能力只约束"页面长什么样、文案怎么说、图像资产怎么接入"，不约束认证行为——提交、凭据、错误映射归 `add-frontend-auth-pages`。它把首页已经成立的英文单一定位与浅底深字品牌语言延续到认证入口，让首次抵达的海外旅行者在同一视觉世界里看到"旅途即将开始"的期待。

## ADDED Requirements

### Requirement: 登录与注册页面提供同品牌语言的英文视觉骨架

`frontend/src/app/login/page.tsx` 与 `frontend/src/app/register/page.tsx` SHALL 为静态直出的服务端组件，复用根布局的 `SiteHeader`/`SiteFooter` 与既有品牌 token，且每页 SHALL 恰有一个 `h1`。两页的可见文本 SHALL 全为英文（零 CJK），文案 SHALL 来自单一构建期校验的 `content/` 模块，SHALL NOT 在组件内内联品牌定稿文案。页面 SHALL 提供一个共享的视觉壳组件承载背景图、遮罩与表单栅格，两页 SHALL 复用该壳而非各自复制布局。

#### Scenario: 两页静态直出且英文单源

- **WHEN** 用 `renderToStaticMarkup` 分别直出登录页与注册页
- **THEN** 每页 HTML 含唯一 `h1`、含该页文案单源中的标题与副标题，且剥标签后的可见文本不含任何 CJK 字符
- **AND** 改动文案单源里的一句会同时反映到页面 HTML（不存在第二份内联副本）

#### Scenario: 布局与既有品牌语言一致

- **WHEN** 检查两页组件源码
- **THEN** 两页均通过同一 `AuthShell` 组件渲染，且只用既有语义令牌类与 `Button`/`Card`，不新增全局样式或运行时依赖
- **AND** 每页只有一个 `h1`，表单输入框均有可访问名

### Requirement: 原创背景图承载"旅途即将开始"的期待感

两页 SHALL 通过 `next/image` 静态导入同一张原创背景图资产 `frontend/src/assets/auth-journey.webp`。该图 SHALL 为浅色系水彩风：左侧大面积留白供表单叠加、右侧含旅行者与行李沿小路走向日出的启程意象，并含纸飞机与虚线路线元素；图像 SHALL 无可识别文字、无第三方水印。其 `alt` SHALL 为描述性英文且非空。图像失败时 SHALL 由品牌渐变底层兜底，不产生布局偏移。

#### Scenario: 背景图资产与接入可审计

- **WHEN** 检查背景图文件与两页直出 HTML
- **THEN** 资产为 WebP 且尺寸不小于 1200×700，文件内不含任何文字图层或水印
- **AND** 两页 HTML 均含该图的 `<img>`、其描述性英文 `alt` 非空，且图片容器有品牌渐变兜底层

### Requirement: 视觉骨架不引入认证行为

本能力交付的表单控件 SHALL 仅用于视觉呈现：两页 SHALL NOT 发起任何认证请求、SHALL NOT 读写凭据或会话态、SHALL NOT 做口令长度的本地校验，且提交类控件 SHALL NOT 触发网络调用。

#### Scenario: 零网络与零凭据

- **WHEN** 静态扫描两页及其专属组件的源码
- **THEN** 无 `fetch`/`XMLHttpRequest`、`Authorization`/`Bearer`、`localStorage`/`sessionStorage` 命中，且无对 `/api/auth/` 的引用
- **AND** 两页不含任何 `onSubmit` 的网络副作用
