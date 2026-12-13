# checkpoint — redesign-homepage-overseas-market — 2026-12-13 13:40（propose 起草中，未开工）

- 人已裁决：**市场转向海外**，首页唯一定位面向海外用户、中文文案退役；双市场 i18n 方案被否。上一单元 `add-homepage-site-chrome` 已闭（主仓 `42bb126`、frontend `8aaf3db`，已推 GitHub），在途名额现由本单元占用
- 已落盘：`openspec/changes/redesign-homepage-overseas-market/{proposal.md,tasks.md,specs/homepage-hero/spec.md}`。`openspec validate --strict` 目前仅因**其余 delta 未写**而不完整（hero MODIFIED 已可解析）；tasks/design 未写全，**零实现代码**，`make verify` 未跑
- **propose 已获人批准（2026-12-13）**，可直接进 apply，无需再确认方向；本会话因上下文耗尽**未改任何代码、未跑 verify**，仓库停在 propose 完成态
- 下一会话首件事：补 delta（`homepage-site-chrome` 页脚法务/社媒 + 浅色顶栏对比度改判；新增 how-it-works 与社证 capability）→ 写 design（含 0.1 定位重写与 0.2 断言改判清单）→ 过 `--strict` → 再请 propose 批准
- **人已说「按你推荐的来」，三项默认裁决就此定案（新会话直接照此开工，勿再请示）**：① 社证分区按 D-6 **整块不渲染**，不编造任何 testimonial/合作方，素材到位前 `content/` 里就是空数组；② 法务三页 `/privacy` `/terms` `/contact` 同批建承载页，正文未拿到主体信息前显示**如实的待补充声明**（含"本项目为演示、未实际处理个人数据"之类可核实表述），不留空页、不加假主体；③ 榜单标题语言按**成本最低**方案：先加英文展示字段成本最高（跨端 + 契约镜像测试 + 种子），故本单元**先保留中文专名**（英文界面里作为专有名词出现），`title_en` 另开单元。propose 已 `--strict` valid（三份 delta + design 齐）
- 原 Blocked（现已按上述默认解，真实素材到位后再补开 change）：① **社证素材**（仓库无任何评价/合作方数据，页脚明写演示种子；伪造 testimonial 属虚构事实）② **法务页主体信息**（`/privacy` `/terms` `/contact` 均不存在，站内除首页全 404）
- 跨端连带别漏：契约与 dev 种子只有中文 `title`（西湖/灵隐寺），英文首页嵌中文卡是割裂产物 → tasks 0.3 需裁决 `title_en` / 英文种子 / 保留专名；顶栏对比度口径（`/70` 深底保 AA）建立在深色顶栏上，转浅色 MUST 重算重测
- 会被推翻的锁定断言（逐条给新判据，别静默改）：`frontend/src/__tests__/styling.test.mjs:96`、`:114`、`ai-scenes.test.tsx:11`（inline snapshot）、`flag-consistency.test.tsx:47`、`:58`
- 环境：两个 dev 进程（backend `aytPyD`、frontend `RTJYR6`）被用户取消，**勿重启**；`frontend/.env.local` 已存在（gitignore 忽略）。dev 缺 `NEXT_IMAGE_HOSTS` 会全屏 Runtime Error（`spot-cover.tsx:21`），真实图片来源仍是待解项（种子域名 `images.example.com` 不可达，卡片实际显示渐变占位）
