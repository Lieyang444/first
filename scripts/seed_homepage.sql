-- add-homepage-data-aggregation（tasks 2.1）：榜单手工验证种子。
-- add-homepage-top-spots（tasks 3.3）扩展为首页榜单的填充态端到端证据：10 景点 + 2 条编辑位。
-- 目标表为 V1 迁移的占位域表（D-7），未来内容域单元接管建表后此脚本随之演化为该单元资产。
--
-- 幂等性口径（此前表述不实，现已按实际行为改准）：整段可重复执行的前提是
-- 每张表都先按本脚本占用的固定主键区间 DELETE 再 INSERT。spot/guide/posts 此前
-- 用固定主键 INSERT 却无前置 DELETE，在**持久化库**上重放会撞主键（仅内存库因每次重建而侥幸通过）；
-- 现三段均已补前置 DELETE。主键一律取 9xxx/8xxx/7xxx/99xxx 保留区间，避开真实业务 id。
-- 日期用 CURRENT_DATE 的相对量，任何日子执行都能立刻看到「7 日窗口内」的榜单。
-- 相对量用 MySQL 的 DATE_SUB/DATE_ADD：本脚本由 application-dev.yml 的 spring.sql.init.data-locations
-- 加载，而 dev profile 现在连的是真 MySQL（数据源迁移后），执行引擎不再是 H2。此处原本写 H2 原生
-- DATEADD('DAY', ±n, ...)，理由是当时实测 H2 2.5.252 无 DATE_SUB/DATE_ADD、而 `CURRENT_DATE - 1`
-- 在 MySQL 侧跨月会得到 20260100；那个前提随数据源迁移失效，按原脚本自陈的预案换成 MySQL 写法。
-- 测试不吃这份脚本（surefire 注入 profile=h2，不加载 dev），所以两侧不必共用一种写法；若将来要在
-- H2 上跑 dev，就得把它拆成方言两份或改走应用层灌数据，别直接把 DATE_SUB 改回 DATEADD。

-- 景点（10 个，覆盖"零浏览实体也出榜"的 9010；9001 挂两个 guide 验证多攻略求和口径）
-- cover_url 改为**站内相对路径**（原为 https://images.example.com/spot-90NN.jpg —— 一个不存在的域，
-- 首页 8 张封面全部经 /_next/image 打上游失败返 500，实际渲染永远走 onError 降级）。
-- 素材由 frontend/scripts/generate-spot-covers.mjs 程序生成（抽象示意图，非实景），
-- 落在 frontend/public/media/spots/；相对路径不查 next/image 远程白名单，故 NEXT_IMAGE_HOSTS 可留空。
-- 9008 / 9010 刻意保持 NULL：这两条是"无封面"分支的常驻样本，别让它们被素材补齐后失去覆盖。
DELETE FROM spot WHERE id BETWEEN 9001 AND 9010;
INSERT INTO spot (id, title, cover_url, published_at) VALUES
  (9001, '西湖', '/media/spots/spot-9001.webp', CURRENT_TIMESTAMP),
  (9002, '灵隐寺', '/media/spots/spot-9002.webp', CURRENT_TIMESTAMP),
  (9003, '断桥', '/media/spots/spot-9003.webp', CURRENT_TIMESTAMP),
  (9004, '雷峰塔', '/media/spots/spot-9004.webp', CURRENT_TIMESTAMP),
  (9005, '西溪湿地', '/media/spots/spot-9005.webp', CURRENT_TIMESTAMP),
  (9006, '河坊街', '/media/spots/spot-9006.webp', CURRENT_TIMESTAMP),
  (9007, '宋城', '/media/spots/spot-9007.webp', CURRENT_TIMESTAMP),
  (9008, '九溪烟树', NULL, CURRENT_TIMESTAMP),
  (9009, '龙井村', '/media/spots/spot-9009.webp', CURRENT_TIMESTAMP),
  (9010, '云栖竹径', NULL, CURRENT_TIMESTAMP);

-- 攻略（9001 → 2 篇；9010 故意无攻略，同时验证零攻略 + 零浏览）
DELETE FROM guide WHERE id BETWEEN 8001 AND 8010;
INSERT INTO guide (id, spot_id, published_at) VALUES
  (8001, 9001, CURRENT_TIMESTAMP), (8002, 9001, CURRENT_TIMESTAMP),
  (8003, 9002, CURRENT_TIMESTAMP), (8004, 9003, CURRENT_TIMESTAMP),
  (8005, 9004, CURRENT_TIMESTAMP), (8006, 9005, CURRENT_TIMESTAMP),
  (8007, 9006, CURRENT_TIMESTAMP), (8008, 9007, CURRENT_TIMESTAMP),
  (8009, 9008, CURRENT_TIMESTAMP), (8010, 9009, CURRENT_TIMESTAMP);

-- 日统计（覆盖 T-1..T-3；T 日留空以显式验证「T 日不纳入」）
-- 各景点 7 日合计严格递减：1500/1300/1100/900/700/520/380/240/120/0
-- 注意：编辑位插入后整体 rank 不再单调于 views_7d，故只可断言"auto 子集"内部倒序。
DELETE FROM page_view_stats WHERE entity_type = 'guide' AND entity_id BETWEEN 8001 AND 8010;
INSERT INTO page_view_stats (entity_type, entity_id, stat_date, views) VALUES
  ('guide', 8001, DATE_SUB(CURRENT_DATE, INTERVAL 1 DAY), 1000),
  ('guide', 8001, DATE_SUB(CURRENT_DATE, INTERVAL 2 DAY), 300),
  ('guide', 8002, DATE_SUB(CURRENT_DATE, INTERVAL 1 DAY), 200),
  ('guide', 8003, DATE_SUB(CURRENT_DATE, INTERVAL 1 DAY), 1300),
  ('guide', 8004, DATE_SUB(CURRENT_DATE, INTERVAL 1 DAY), 1100),
  ('guide', 8005, DATE_SUB(CURRENT_DATE, INTERVAL 1 DAY), 900),
  ('guide', 8006, DATE_SUB(CURRENT_DATE, INTERVAL 1 DAY), 700),
  ('guide', 8007, DATE_SUB(CURRENT_DATE, INTERVAL 2 DAY), 520),
  ('guide', 8008, DATE_SUB(CURRENT_DATE, INTERVAL 3 DAY), 380),
  ('guide', 8009, DATE_SUB(CURRENT_DATE, INTERVAL 1 DAY), 240),
  ('guide', 8010, DATE_SUB(CURRENT_DATE, INTERVAL 2 DAY), 120);

-- 帖子热榜源
DELETE FROM posts WHERE id BETWEEN 7001 AND 7003;
INSERT INTO posts (id, title, reply_count, published_at) VALUES
  (7001, '国庆西湖人流实况分享', 128, CURRENT_TIMESTAMP),
  (7002, '灵隐寺祈福路线求推荐', 96, CURRENT_TIMESTAMP),
  (7003, '断桥到底值不值得去？', 45, CURRENT_TIMESTAMP);

-- editorial 钉位（2 条，管理 API 的手工等价形态）：把「断桥」钉到第 3 位、「龙井村」钉到第 7 位。
-- 取 3/7 而非 1/2，是为了让端到端断言能同时看到"编辑位打断自然序"这一效果。
DELETE FROM recommend_slots WHERE id IN (99001, 99002);
INSERT INTO recommend_slots (id, page, slot_key, item_type, item_id, position, start_at, end_at, enabled) VALUES
  (99001, 'home', 'home_top_spots', 'spot', 9003, 3, CURRENT_TIMESTAMP, DATE_ADD(CURRENT_TIMESTAMP, INTERVAL 30 DAY), TRUE),
  (99002, 'home', 'home_top_spots', 'spot', 9009, 7, CURRENT_TIMESTAMP, DATE_ADD(CURRENT_TIMESTAMP, INTERVAL 30 DAY), TRUE);
