# add-homepage-hero — 设计决策

## D-1 CTA 契约所有权仲裁（两份单元规格的重叠点）

`homepage-ai-entry.md` 声明自身是 CTA"契约拥有者"（导出 `AI_CTA = {label, href, presetQuestion}`，Hero 应 import 而非复制）；`homepage-hero.md` 则声明"依赖其他单元：无（仅共享 ROUTES 常量文件）"且 `HeroContent.primaryCta` 自带 label/href。若 Hero 直接 import `content/ai-scenes.ts`，将违反其零依赖声明并抢占未交付单元的产物。

仲裁：本变更只创建并拥有 `src/lib/routes.ts`（两份规格唯一无争议的共享面，hero 文档第 5 节点名）；`primaryCta.label` 以定稿文案字面量入 `hero.config.ts`，vitest 快照精确锁定 `"Stuck in China? Ask now"`（ai-entry 的 AI_CTA 快照锁同值，两份快照互为防漂移）。`AI_CTA`/`presetQuestion`/`?q=` 契约随 ai-entry 单元交付；届时若要求 Hero CTA 携带预置问题，改 `hero.config.ts` 一处引用即完成（触发条件与改法记录于此，届时按需开小变更）。"同屏仅一个 CTA 按钮"由 ai-entry 边界自身保证（其规格明确"不重复渲染第二个 CTA"）。

## D-2 `ROUTES.AI_CHAT = "/assistant"` 冻结

两份规格均只写符号不写值。取 `/assistant`：与后端 `ai-assistant` capability 命名同源、无歧义。会话页本体 Out of Scope，链接短期 404 属预期中间态；ai-entry 规格的防护设计（routes.ts 改名 → 引用处类型收窄编译失败 + CI 死链检查）承接后续漂移风险。

## D-3 验收分层：vitest 层本次做，浏览器层移交

规格第 4 节 checklist 引用 Playwright/Lighthouse/axe/Storybook，仓库现无其一分浏览器工具链（vitest 5 + @testing-library + jsdom 为全部），Makefile 亦无对应 target。先行引入整套工具链会让静态单元背上数百 MB 二进制下载与形态设计债（截图基线存法、CI 位置），且服务对象未交付时形态多半返工。分层：

- 本次 vitest 层：文案快照、`h1` 唯一、主 CTA 单 `<a>` + `href===ROUTES.AI_CHAT`、次级锚点、渐变兜底结构、zod 负例（超长/空 alt/非法 anchorId）、`secondaryCta` 缺省不渲染、build HTML 冒烟（产物含定稿文案与 `fetchpriority="high"`）。
- 移交 backlog `add-frontend-e2e-toolchain`：Playwright（375/768/1366 截图对比、禁 JS、锚点两例、prefetch、触达区域）、axe、Lighthouse（LCP<2.5s/CLS<0.1 报告留档）、Storybook/演示页、Makefile target 与 CI 接线；验收判据以单元文档第 4 节为准。

## D-4 占位背景图与品牌渐变

`background.desktopSrc` 必填而素材为零、`public/` 不存在。生成路径（可复现）：`ffmpeg -f lavfi -i "gradients=s=1366x768:c0=<sky-600>:c1=<indigo-700>:d=1" -frames:v 1 src/assets/hero-desktop.webp`。色调与 `fallbackGradient="from-sky-600 to-indigo-700"` 同族（规格示例值原样采用——F5 禁的是色值硬编码，palette 类名合规；shadcn 主题无第二色相 token 可供渐变，品牌视觉定稿后若引入品牌 token 再替换，记录为设计债）。替换成本：`hero.config.ts` 单行 import。

## D-5 demo 三态页迁 `/demo`

Hero 要求首页 RSC 直出且 `title` 为页面唯一 `h1`（axe 硬约束）；现首页是 demo-api 客户端三态页（`h1`="my-first-project"）。迁移 `app/page.jsx` → `app/(home)/demo/page.tsx`（借机转 `.tsx`，与 strict 底座顺路；逻辑等价不动），首页让位 Hero。BFF `/api/hello` 与 `lib/api.js` 零改动，`hello-route.test.js`/`api.test.js` 不受影响；demo-api 规格以 MODIFIED delta 显式改挂载路径（铁律：不悄悄改稳态规格）。

## D-6 zod 作为第一个新增运行时依赖

`assertHeroContent` 于模块加载执行（规格第 3 节钉死 zod，非可选项），依赖必须进 `dependencies` 而非 devDependencies。规模评估：zod v4 核心 ESM 约 55KB min，构建期即完成使命但运行时 import 链存在，按真实语义登记（对照 ADR-0006"运行时依赖是源码拷贝模式的必然成本"的登记先例）。

## D-7 RSC 渲染测试策略

`HeroSection` 为 RSC，@testing-library/react（客户端渲染 API）不适用其函数本体。用 `react-dom/server` 的 `renderToStaticMarkup` 直出 HTML 字符串做结构断言（唯一 `<h1>`、`<a>` 数量/href、渐变类、`alt`）；`next/image` 在 vitest 环境无 loader 上下文，`vi.mock("next/image")` 为透传 `<img>`（`priority`→`fetchpriority` 的映射断言放 build HTML 冒烟，那里是真 Next 产物）。禁用 JS 场景由 D-3 移交项承接（`renderToStaticMarkup` 本身即"零 JS 的 HTML"，本次结构断言是其超集的前半段）。

## D-8 `?q=` 透传的本次形态

`HeroContent.primaryCta.href` 类型为 `ROUTES` 值联合（纯路由，无 query）。规格"可选参数原样透传"语义在 `href` 类型上退化为无参——与 D-1 的移交结论一致，`?q=` 契约随 AI_CTA 落地时一并实现。
