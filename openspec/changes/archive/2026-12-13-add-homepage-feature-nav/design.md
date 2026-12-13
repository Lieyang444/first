# add-homepage-feature-nav — 设计决策

## D-1 ROUTES 新增值与 AI 卡路径口径

`ROUTES.COMMUNITY='/community'`、`ROUTES.GUIDES='/spots'` 本单元首次定义（值取规格 Out-of-Scope 的域根路径措辞；`/spots` 与 hero 次级锚点 `#top-spots` 无冲突——一个是路由一个是页内锚点）。AI 卡 href 用常量 `ROUTES.AI_CHAT`（冻结值 `/assistant`）：规格 §2 Out-of-Scope 文字里的 `/ai` 是边界举例措辞，§3/§4 正文均以 `ROUTES.AI_CHAT` 为准，且 `/assistant` 已被 hero/ai-entry 双稳态规格与两仓测试钉死——不引入第二 AI 路由。两新路由目标页属各域边界，短期 404 属预期（routes.ts 既有注释同款登记）。

## D-2 flag 同源取已落稳态的 `lib/features.ts`

规格 §4 写 `lib/flags.ts`（构建期 env 派生），但 `FEATURES.AI_CHAT` 已随 ai-entry 归档落稳态规格（`src/lib/features.ts`），改道 flags.ts 需要动已归档能力语义、收益为零——本单元沿用 features.ts。`FeatureKey = keyof typeof FEATURES | 'ALWAYS'`："恒真 flag"是类型层逃生门（ALWAYS 不进 FEATURES 对象，`visibleNavCards` 对 ALWAYS 恒真）；将来社区/攻略灰度时给 FEATURES 加键即可，卡片配置零改动。规格"构建期 env 派生"属 flag 平台本身（Out of Scope），当前常量形态即 ai-entry 已批形态。

## D-3 网格自适应：纯函数 gridItemClass(total, index)

规格 §5 的三档形态在 DOM 层可锁的只有类名结构：容器恒 `grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3`，卡片项按 (total, index) 返回 col-span 类——total=3 时 index=2（第三张）为 `md:col-span-2 lg:col-span-1`（768 通栏、1366 回三列）；total≤2 全部无 span（两列均分）；total=1 `md:col-span-2 lg:col-span-1`（通栏）。抽成 `feature-nav.ts` 导出的纯函数：vitest 直接对 3/2/1 三形态做表驱动断言，浏览器层截图验收移交 e2e（分层沿 hero/ai-entry 先例 D-3）。

## D-4 0 卡防御：visibleNavCards 纯函数 + console.warn

`visibleNavCards(cards = FEATURE_NAV_CARDS, features = FEATURES)` 导出为可测缝：过滤 `FEATURES[c.flag]`（ALWAYS 恒真）、保持声明序（隐藏即缺席不重排，规格 §3）。`FeatureNav` 拿到 0 卡时 `console.warn` 一次并返回 null（防 flag 全误关静默消失；WARN 断言用 vi.spyOn(console,'warn)）。当前三卡配置 community/guides 恒 ALWAYS，0 卡仅理论路径——防御代码经函数缝直测，不造全关 flag 配置。

## D-5 合页装配与可访问名

页面顺序 Hero → AiSceneCards → FeatureNav（规格"浏览深度 2"在场景卡之后；两榜到货再插 `#top-spots` 锚点区块，届时装配顺序开小调整）。默认无 SectionHeader 标题（规格 §6 默认形态"纯三卡"）。可访问名 = `标题：副文案`（sr-only span 承载全量拼接，可见文本区分离），每链接文本流含标题与副文案全文；flag-consistency 合页用例扩至三消费方——同一 mock 驱动 HeroActions/AiSceneCards/FeatureNav，"三者消费同一 flag"由测试结构本身保证（规格 §8 一致性用例归本单元）。

## D-6 文案与图标暂定，A4 债务族单点

标题 社区/景点攻略/AI 助手、副文案一句价值说明（中文，与 ai-entry D-5 同语言族）；图标 Users/MapPin/Bot（lucide 1.91 实测存在）。1.3 定稿替换单点 = `feature-nav.ts` 字面量；快照只锁 `FEATURE_NAV_CARDS` 结构（id/href 联合），文案不锁快照。

## D-7 验收分层

vitest 层本变更做：href 顺序等于声明序（社区→攻略→AI）、真实 `<a href>`（renderToStaticMarkup 产物）、zod 负例（未知 id/副文案 41 字符/标题 1 字符）、gridItemClass 三形态表驱动、0 卡 warn+null、flag=false 三消费方合页一致性（AI 卡+区块+CTA 同消失，社区/攻略在场）、可访问名与 aria 结构。浏览器层移交 e2e backlog 追加：hover prefetch 网络断言、新标签打开、3/2/1 卡 375/768/1366 截图无孤列溢出、tap ≥44px、axe 0 violation、死链 crawl 覆盖三卡。
