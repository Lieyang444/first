-- add-homepage-data-aggregation（tasks 2.1）：榜单手工验证种子。
-- 目标表为 V1 迁移的占位域表（D-7），未来内容域单元接管建表后此脚本随之演化为该单元资产。
-- 用法（本地 H2 Web Console 或 MySQL）：整段执行；幂等 = 先删同键再插。
-- 日期用 CURDATE()/DATE_SUB 相对量，任何日子执行都能立刻看到「7 日窗口内」的榜单。

-- 景点与攻略（spot 1 挂两个 guide，验证多攻略求和口径）
INSERT INTO spot (id, title, cover_url, published_at) VALUES
  (9001, '西湖', 'https://images.example.com/spot-9001.jpg', CURRENT_TIMESTAMP),
  (9002, '灵隐寺', 'https://images.example.com/spot-9002.jpg', CURRENT_TIMESTAMP),
  (9003, '断桥', 'https://images.example.com/spot-9003.jpg', CURRENT_TIMESTAMP);
INSERT INTO guide (id, spot_id, published_at) VALUES
  (8001, 9001, CURRENT_TIMESTAMP), (8002, 9001, CURRENT_TIMESTAMP),
  (8003, 9002, CURRENT_TIMESTAMP), (8004, 9003, CURRENT_TIMESTAMP);

-- 日统计（覆盖 T-1..T-3；T 日留空以显式验证「T 日不纳入」）
DELETE FROM page_view_stats WHERE entity_type = 'guide' AND entity_id BETWEEN 8001 AND 8004;
INSERT INTO page_view_stats (entity_type, entity_id, stat_date, views) VALUES
  ('guide', 8001, DATE_SUB(CURRENT_DATE, INTERVAL 1 DAY), 420),
  ('guide', 8002, DATE_SUB(CURRENT_DATE, INTERVAL 1 DAY), 180),
  ('guide', 8001, DATE_SUB(CURRENT_DATE, INTERVAL 2 DAY), 300),
  ('guide', 8003, DATE_SUB(CURRENT_DATE, INTERVAL 1 DAY), 500),
  ('guide', 8004, DATE_SUB(CURRENT_DATE, INTERVAL 3 DAY), 260);

-- 帖子热榜源
INSERT INTO posts (id, title, reply_count, published_at) VALUES
  (7001, '国庆西湖人流实况分享', 128, CURRENT_TIMESTAMP),
  (7002, '灵隐寺祈福路线求推荐', 96, CURRENT_TIMESTAMP),
  (7003, '断桥到底值不值得去？', 45, CURRENT_TIMESTAMP);

-- editorial 钉位：把「断桥」钉到 top-spots 第 1 位（管理 API 的手工等价形态）
DELETE FROM recommend_slots WHERE id = 99001;
INSERT INTO recommend_slots (id, page, slot_key, item_type, item_id, position, start_at, end_at, enabled) VALUES
  (99001, 'home', 'home_top_spots', 'spot', 9003, 1, CURRENT_TIMESTAMP, DATE_ADD(CURRENT_DATE, INTERVAL 30 DAY), TRUE);
