-- =====================================================================
-- Campus Marketplace -- BULK DATA + PERFORMANCE BENCHMARK  (MySQL 8.0.18+)
--
-- Run AFTER campus_market_schema.sql on a FRESH database
-- (re-run the schema file first if you want to repeat the benchmark).
--
-- What it does:
--   Part A  fills the database with realistic fake data
--           (5,000 users, 200,000 items, ~60,000 orders, 200,000 messages, ~100,000 favorites)
--   Part B  times 6 typical queries WITHOUT extra indexes   (phase = 'before')
--   Part C  creates indexes
--   Part D  times the same queries WITH indexes             (phase = 'after')
--   Part E  prints a summary table + EXPLAIN plans for your report
-- =====================================================================
USE campus_market;

SET SESSION cte_max_recursion_depth = 1000000;

-- =====================================================================
-- PART A : BULK DATA
-- =====================================================================

-- ---- 5,000 users ----------------------------------------------------
INSERT INTO users (student_no, username, email, campus_zone, password_hash)
WITH RECURSIVE seq(n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM seq WHERE n < 5000)
SELECT CONCAT('2023', LPAD(n, 8, '0')),
       CONCAT('student_', n),
       CONCAT('user', n, '@bench.example.edu'),
       ELT(1 + n % 4, 'North', 'South', 'East', 'West'),
       REPEAT('x', 60)
FROM seq;

SELECT MIN(user_id), MAX(user_id) INTO @u_min, @u_max
FROM users WHERE email LIKE '%@bench.example.edu';
SET @u_cnt = @u_max - @u_min + 1;

-- ---- 200,000 items --------------------------------------------------
-- status mix: 60% available, 10% reserved, 20% sold, 10% removed
INSERT INTO items (seller_id, category_id, title, description, price, condition_level, status, created_at)
WITH RECURSIVE seq(n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM seq WHERE n < 200000)
SELECT @u_min + FLOOR(RAND() * @u_cnt),
       1 + FLOOR(RAND() * 9),
       CONCAT(ELT(1 + FLOOR(RAND() * 8), 'Used', 'Almost new', 'Cheap', 'Good condition',
                                         'Graduation sale', 'Barely used', 'Old', 'Clean'),
              ' ',
              ELT(1 + FLOOR(RAND() * 12), 'laptop', 'phone', 'bike', 'textbook', 'novel', 'lamp',
                                          'desk', 'headphones', 'keyboard', 'monitor', 'jacket', 'basketball'),
              ' #', n),
       'Bulk-generated test listing',
       ROUND(RAND() * 2000, 2),
       ELT(1 + FLOOR(RAND() * 4), 'new', 'like_new', 'good', 'fair'),
       ELT(1 + FLOOR(RAND() * 10), 'available', 'available', 'available', 'available', 'available',
                                   'available', 'reserved', 'sold', 'sold', 'removed'),
       NOW() - INTERVAL FLOOR(RAND() * 730) DAY - INTERVAL FLOOR(RAND() * 86400) SECOND
FROM seq;

SELECT MIN(item_id), MAX(item_id) INTO @i_min, @i_max
FROM items WHERE description = 'Bulk-generated test listing';
SET @i_cnt = @i_max - @i_min + 1;

-- ---- orders: one per sold (completed) / reserved (pending) item ------
INSERT INTO orders (item_id, buyer_id, deal_price, status, meetup_location, created_at, completed_at)
SELECT t.item_id,
       -- make sure buyer is never the seller
       IF(t.buyer = t.seller_id, @u_min + ((t.buyer - @u_min + 1) % @u_cnt), t.buyer),
       t.price,
       IF(t.status = 'sold', 'completed', 'pending'),
       ELT(1 + FLOOR(RAND() * 4), 'Library entrance', 'Canteen 2', 'North gate', 'Dorm 5 lobby'),
       t.order_time,
       IF(t.status = 'sold', LEAST(t.order_time + INTERVAL 1 DAY, NOW()), NULL)
FROM (
  SELECT item_id, seller_id, price, status,
         @u_min + FLOOR(RAND() * @u_cnt) AS buyer,
         LEAST(created_at + INTERVAL FLOOR(RAND() * 30) DAY, NOW()) AS order_time
  FROM items
  WHERE status IN ('sold', 'reserved') AND item_id >= @i_min
) AS t;

-- ---- 200,000 messages (buyer -> seller about an item) ---------------
CREATE TEMPORARY TABLE tmp_msg
WITH RECURSIVE seq(n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM seq WHERE n < 200000)
SELECT @i_min + FLOOR(RAND() * @i_cnt) AS item_id,
       @u_min + FLOOR(RAND() * @u_cnt) AS sender_id,
       RAND() < 0.7                     AS is_read,
       NOW() - INTERVAL FLOOR(RAND() * 365 * 86400) SECOND AS sent_at
FROM seq;

INSERT INTO messages (item_id, sender_id, receiver_id, content, is_read, sent_at)
SELECT m.item_id, m.sender_id, i.seller_id, 'Hi, is this still available?', m.is_read, m.sent_at
FROM tmp_msg m
JOIN items i ON i.item_id = m.item_id
WHERE m.sender_id <> i.seller_id;

DROP TEMPORARY TABLE tmp_msg;

-- ---- ~100,000 favorites (duplicates skipped by INSERT IGNORE) -------
INSERT IGNORE INTO favorites (user_id, item_id)
WITH RECURSIVE seq(n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM seq WHERE n < 100000)
SELECT @u_min + FLOOR(RAND() * @u_cnt), @i_min + FLOOR(RAND() * @i_cnt)
FROM seq;

-- refresh optimizer statistics
ANALYZE TABLE users, items, orders, messages, favorites;

SELECT 'users' AS table_name, COUNT(*) AS row_count FROM users
UNION ALL SELECT 'items',     COUNT(*) FROM items
UNION ALL SELECT 'orders',    COUNT(*) FROM orders
UNION ALL SELECT 'messages',  COUNT(*) FROM messages
UNION ALL SELECT 'favorites', COUNT(*) FROM favorites;

-- =====================================================================
-- BENCHMARK HELPER
-- Runs a query N times (after 1 warm-up run) and stores the average time.
-- =====================================================================
DROP TABLE IF EXISTS bench_results;
CREATE TABLE bench_results (
  id          INT AUTO_INCREMENT PRIMARY KEY,
  query_name  VARCHAR(60) NOT NULL,
  phase       ENUM('before', 'after') NOT NULL,
  runs        INT NOT NULL,
  avg_ms      DECIMAL(10, 3) NOT NULL,
  measured_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

DROP PROCEDURE IF EXISTS sp_bench;
DELIMITER //
CREATE PROCEDURE sp_bench(
  IN p_name  VARCHAR(60),
  IN p_phase VARCHAR(10),
  IN p_sql   TEXT,
  IN p_runs  INT
)
BEGIN
  DECLARE i INT DEFAULT 0;
  DECLARE total_us BIGINT DEFAULT 0;
  DECLARE t0 DATETIME(6);

  -- wrap the query so results are not printed, only counted
  SET @bench_sql = CONCAT('SELECT COUNT(*) INTO @bench_dummy FROM (', p_sql, ') AS bench_t');
  PREPARE stmt FROM @bench_sql;

  EXECUTE stmt;                         -- warm-up (loads pages into buffer pool)

  WHILE i < p_runs DO
    SET t0 = SYSDATE(6);                -- SYSDATE = real clock time, not statement start
    EXECUTE stmt;
    SET total_us = total_us + TIMESTAMPDIFF(MICROSECOND, t0, SYSDATE(6));
    SET i = i + 1;
  END WHILE;

  DEALLOCATE PREPARE stmt;

  INSERT INTO bench_results (query_name, phase, runs, avg_ms)
  VALUES (p_name, p_phase, p_runs, total_us / p_runs / 1000);
END //
DELIMITER ;

-- =====================================================================
-- THE 6 TEST QUERIES (real marketplace use cases)
-- =====================================================================
SET @test_user = @u_min + 100;

-- Q1 Homepage: newest available laptops (category 6), first page
SET @q1 = "SELECT item_id, title, price FROM items
           WHERE category_id = 6 AND status = 'available'
           ORDER BY created_at DESC LIMIT 20";

-- Q2 Price filter: available items between 100 and 120 yuan
SET @q2 = "SELECT item_id, title, price FROM items
           WHERE status = 'available' AND price BETWEEN 100 AND 120";

-- Q3a Keyword search with LIKE (leading % => index cannot help)
SET @q3a = "SELECT item_id, title FROM items WHERE title LIKE '%bike%'";

-- Q3b Keyword search with FULLTEXT (only possible after the index exists)
SET @q3b = "SELECT item_id, title FROM items
            WHERE MATCH(title) AGAINST('bike' IN NATURAL LANGUAGE MODE)";

-- Q4 Sales report: completed sales per category in the last 90 days
SET @q4 = "SELECT c.name, COUNT(*) AS sales, SUM(o.deal_price) AS revenue
           FROM orders o
           JOIN items i      ON i.item_id = o.item_id
           JOIN categories c ON c.category_id = i.category_id
           WHERE o.status = 'completed'
             AND o.completed_at >= NOW() - INTERVAL 90 DAY
           GROUP BY c.name";

-- Q5 Inbox: a user's unread messages, newest first
SET @q5 = CONCAT("SELECT message_id, content, sent_at FROM messages
                  WHERE receiver_id = ", @test_user, " AND is_read = 0
                  ORDER BY sent_at DESC LIMIT 20");

-- =====================================================================
-- PART B : BEFORE INDEXES
-- (InnoDB already has the PRIMARY KEY and the automatic indexes it
--  creates for every FOREIGN KEY column, e.g. items.category_id,
--  messages.receiver_id. No other secondary indexes exist yet.)
-- =====================================================================
CALL sp_bench('Q1 homepage category+status+sort', 'before', @q1,  5);
CALL sp_bench('Q2 price range filter',            'before', @q2,  5);
CALL sp_bench('Q3a keyword search LIKE',          'before', @q3a, 5);
CALL sp_bench('Q4 90-day sales report',           'before', @q4,  5);
CALL sp_bench('Q5 unread inbox',                  'before', @q5,  5);

-- EXPLAIN plans BEFORE (screenshot these)
EXPLAIN SELECT item_id, title, price FROM items
        WHERE category_id = 6 AND status = 'available'
        ORDER BY created_at DESC LIMIT 20;
EXPLAIN SELECT item_id, title, price FROM items
        WHERE status = 'available' AND price BETWEEN 100 AND 120;
EXPLAIN SELECT item_id, title FROM items WHERE title LIKE '%bike%';

-- =====================================================================
-- PART C : CREATE INDEXES
-- =====================================================================
-- Q1: equality columns first, then the ORDER BY column => no filesort
CREATE INDEX idx_items_cat_status_created ON items (category_id, status, created_at);
-- Q2: equality on status, then range on price
CREATE INDEX idx_items_status_price       ON items (status, price);
-- Q3b: full-text index for keyword search
CREATE FULLTEXT INDEX ft_items_title      ON items (title);
-- Q4: filter completed orders by date
CREATE INDEX idx_orders_status_completed  ON orders (status, completed_at);
-- Q5: covers WHERE + ORDER BY of the inbox query
CREATE INDEX idx_msg_receiver_read_sent   ON messages (receiver_id, is_read, sent_at);

ANALYZE TABLE items, orders, messages;

-- =====================================================================
-- PART D : AFTER INDEXES
-- =====================================================================
CALL sp_bench('Q1 homepage category+status+sort', 'after', @q1,  5);
CALL sp_bench('Q2 price range filter',            'after', @q2,  5);
CALL sp_bench('Q3a keyword search LIKE',          'after', @q3a, 5);
CALL sp_bench('Q3b keyword search FULLTEXT',      'after', @q3b, 5);
CALL sp_bench('Q4 90-day sales report',           'after', @q4,  5);
CALL sp_bench('Q5 unread inbox',                  'after', @q5,  5);

-- EXPLAIN plans AFTER (screenshot these)
EXPLAIN SELECT item_id, title, price FROM items
        WHERE category_id = 6 AND status = 'available'
        ORDER BY created_at DESC LIMIT 20;
EXPLAIN SELECT item_id, title, price FROM items
        WHERE status = 'available' AND price BETWEEN 100 AND 120;
EXPLAIN SELECT item_id, title FROM items
        WHERE MATCH(title) AGAINST('bike' IN NATURAL LANGUAGE MODE);

-- =====================================================================
-- PART E : SUMMARY TABLE FOR THE REPORT
-- =====================================================================
SELECT query_name,
       MAX(CASE WHEN phase = 'before' THEN avg_ms END) AS before_ms,
       MAX(CASE WHEN phase = 'after'  THEN avg_ms END) AS after_ms,
       ROUND(MAX(CASE WHEN phase = 'before' THEN avg_ms END) /
             NULLIF(MAX(CASE WHEN phase = 'after' THEN avg_ms END), 0), 1) AS speedup_x
FROM bench_results
GROUP BY query_name
ORDER BY query_name;

-- Index storage cost (talk about the trade-off: faster reads, more disk + slower writes)
SELECT table_name, index_name,
       ROUND(stat_value * @@innodb_page_size / 1024 / 1024, 2) AS size_mb
FROM mysql.innodb_index_stats
WHERE database_name = 'campus_market' AND stat_name = 'size'
  AND table_name IN ('items', 'orders', 'messages')
ORDER BY table_name, index_name;
