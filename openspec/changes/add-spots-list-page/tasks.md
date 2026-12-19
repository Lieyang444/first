# Tasks — add-spots-list-page

纪律：先写失败测试（§1 全红）再做实现（§2 转绿）。本单元作用域 = frontend 的 spots 列表页，
MUST NOT 触碰 posts/home 两域的既有文件（spotDetailHref 只 import 不修改）。

## §1 先写失败测试（RED）✅（首跑 4 文件整体红：import 不可解析，确认先红后绿）

- [x] 1.1 `src/__tests__/mock-spots.test.ts`：15 条、每条过 schema；城市 ≥5 且每城 ≥2 条；
      评分三档（3.x / 4.0–4.4 / 4.5+）各有覆盖；去重标签 ≥8 种；`querySpotPage` 城市过滤、
      三种排序（rating 平分按评分数降序再 id 升序、reviews、name 英文字母序）顺序逐位确定；
      分页 6/6/3 与 `hasMoreSpots`（NaN/负数判无）；筛选×排序组合；纯函数不改源数组；
      `normalizeSpotCity`/`normalizeSpotSort` 表外退缺省；`spotListHref` 表外抛错。
- [x] 1.2 `src/__tests__/spot-list-card.test.tsx`：英文名是指向 `/spots/<id>` 的链接、中文名、
      城市展示名、评分（data-spot-rating）、评分数、标签逐项、封面 img 的 src/alt；
      无封面出 `data-cover="placeholder"` 占位。
- [x] 1.3 `src/__tests__/spot-list-controls.test.tsx`：城市组 = All + 白名单逐城，当前项唯一
      aria-current、非当前无该键；href 由白名单派生且保留另一维度参数；排序组同模式；
      反向断言表外值拼不进地址。
- [x] 1.4 `src/__tests__/spots-feed.test.tsx`：首屏零请求；哨兵触发续拉追加、跨页去重；
      读完撤哨兵；无 IntersectionObserver 退化停第一页；在途骨架 + 一条 role="status"；
      失败出 alert + 重试按钮、点击恢复。

## §2 实现（GREEN）✅（4 文件 46 用例全绿；含三处修正：idsInOrder 默认 pageSize 100→50 避开
PAGE_SIZE_MAX 触界回退；linksOf 形参放宽 HTMLElement | Document 修 strict 类型错；
retryLabel 弃用 notices 目录字面量改在册先例 Load more，notices-catalog 钉子转绿）

- [x] 2.1 `src/content/mock-spots.ts`（类型 + schema + 15 条数据 + 查询纯函数 + 常量）。
- [x] 2.2 `src/content/spots-copy.ts`（zod parse 即校验的文案单源）。
- [x] 2.3 `src/components/spots/`：spot-list-card / spot-city-filter / spot-sort-tabs /
      spot-card-skeleton / spots-feed。
- [x] 2.4 `src/app/spots/page.tsx`：searchParams 收口一次（normalize 两函数），RSC 直出第一页，
      SpotsFeed 以 `key={city:sort}` 重置。

## §3 验证

- [x] 3.1 本单元 4 文件转绿：`npx vitest run` 逐跑 46 用例全过；notices-catalog 因 retryLabel
      修正同步转绿（5 文件 65 用例）。全量终跑 20 failed / 513 passed，剩余 20 红逐条核对
      归属他域在途变更（posts-contract×8、spot-display-name×3、spots-ranking×4、
      top-spots-contract×1、notice-normalize×1、styling 构建冒烟×1，根因为未提交的
      home-ranking/top-spots/posts 契约半成品），本单元在册文件零新增红。
- [ ] 3.2 `npm run build` 通过（strict 类型 + 构建）。——本单元文件零类型错误；构建仍红全部来自
      他域在途半成品（spot-card.test.tsx 缺 rating/favorite_count×4、spots-ranking.tsx
      未定义标识符×2），须待该变更收口后复验。
