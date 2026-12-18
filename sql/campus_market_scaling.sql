-- =====================================================================
-- Campus Marketplace -- SCALABILITY TEST   (MySQL 8.0.18+)
--
-- Question: how does query time grow as the marketplace grows from
-- 10,000 to 1,000,000 listings, with and without indexes?
--
-- Uses its own database (campus_market_scale) so the main database is
-- not touched. The items table is the same as in campus_market_schema.sql
-- (foreign keys left out, because no users/categories tables exist here).
--
-- For every size N = 10k, 50k, 100k, 200k, 500k, 1M it grows the table,
-- refreshes statistics and times 3 queries two ways each:
--   Q1 homepage  : newest available items in one category (LIMIT 20)
--   Q2 price     : available items priced 100-120 yuan
--   Q3 search    : keyword "bike"
--   no_index = IGNORE INDEX (forces a full table scan) / LIKE '%bike%'
--   index    = the composite index from the main benchmark / FULLTEXT
-- Each time is the average of 5 runs after 1 warm-up run.
-- Takes a few minutes. Results: SELECT * FROM v_scaling;
-- =====================================================================
DROP DATABASE IF EXISTS campus_market_scale;
CREATE DATABASE campus_market_scale DEFAULT CHARACTER SET utf8mb4 DEFAULT COLLATE utf8mb4_unicode_ci;
USE campus_market_scale;

CREATE TABLE items (
  item_id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  seller_id       INT UNSIGNED      NOT NULL,
  category_id     SMALLINT UNSIGNED NOT NULL,
  title           VARCHAR(100)      NOT NULL,
  description     TEXT,
  price           DECIMAL(10,2)     NOT NULL,
  condition_level ENUM('new','like_new','good','fair') NOT NULL,
  status          ENUM('available','reserved','sold','removed') NOT NULL DEFAULT 'available',
  created_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_items_cat_status_created (category_id, status, created_at),
  KEY idx_items_status_price       (status, price),
  FULLTEXT KEY ft_items_title      (title)
) ENGINE=InnoDB;

CREATE TABLE scale_results (
  n_rows  INT          NOT NULL,
  query   VARCHAR(20)  NOT NULL,
  variant VARCHAR(10)  NOT NULL,
  avg_ms  DECIMAL(10,3) NOT NULL,
  PRIMARY KEY (n_rows, query, variant)
);

DELIMITER //
-- add rows until the table holds p_target rows (same random mix as the main benchmark)
CREATE PROCEDURE sp_grow_to(IN p_target INT)
BEGIN
  DECLARE v_have INT;
  SELECT COUNT(*) INTO v_have FROM items;
  SET SESSION cte_max_recursion_depth = 1000000;
  INSERT INTO items (seller_id, category_id, title, description, price, condition_level, status, created_at)
  WITH RECURSIVE seq(n) AS (SELECT v_have + 1 UNION ALL SELECT n + 1 FROM seq WHERE n < p_target)
  SELECT 1 + FLOOR(RAND() * 5000),
         1 + FLOOR(RAND() * 9),
         CONCAT(ELT(1 + FLOOR(RAND() * 8), 'Used', 'Almost new', 'Cheap', 'Good condition',
                                           'Graduation sale', 'Barely used', 'Old', 'Clean'), ' ',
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
END //

-- time one query: 1 warm-up + p_runs measured runs
CREATE PROCEDURE sp_time(IN p_n INT, IN p_query VARCHAR(20), IN p_variant VARCHAR(10), IN p_sql TEXT, IN p_runs INT)
BEGIN
  DECLARE i INT DEFAULT 0;
  DECLARE total_us BIGINT DEFAULT 0;
  DECLARE t0 DATETIME(6);
  SET @time_sql = CONCAT('SELECT COUNT(*) INTO @dummy FROM (', p_sql, ') AS t');
  PREPARE stmt FROM @time_sql;
  EXECUTE stmt;
  WHILE i < p_runs DO
    SET t0 = SYSDATE(6);
    EXECUTE stmt;
    SET total_us = total_us + TIMESTAMPDIFF(MICROSECOND, t0, SYSDATE(6));
    SET i = i + 1;
  END WHILE;
  DEALLOCATE PREPARE stmt;
  REPLACE INTO scale_results VALUES (p_n, p_query, p_variant, total_us / p_runs / 1000);
END //

CREATE PROCEDURE sp_measure(IN p_n INT)
BEGIN
  CALL sp_grow_to(p_n);
  ANALYZE TABLE items;
  CALL sp_time(p_n, 'Q1 homepage', 'no_index',
    "SELECT item_id, title, price FROM items IGNORE INDEX (idx_items_cat_status_created, idx_items_status_price)
     WHERE category_id = 6 AND status = 'available' ORDER BY created_at DESC LIMIT 20", 5);
  CALL sp_time(p_n, 'Q1 homepage', 'index',
    "SELECT item_id, title, price FROM items
     WHERE category_id = 6 AND status = 'available' ORDER BY created_at DESC LIMIT 20", 5);
  CALL sp_time(p_n, 'Q2 price', 'no_index',
    "SELECT item_id, title, price FROM items IGNORE INDEX (idx_items_cat_status_created, idx_items_status_price)
     WHERE status = 'available' AND price BETWEEN 100 AND 120", 5);
  CALL sp_time(p_n, 'Q2 price', 'index',
    "SELECT item_id, title, price FROM items
     WHERE status = 'available' AND price BETWEEN 100 AND 120", 5);
  CALL sp_time(p_n, 'Q3 search', 'no_index',
    "SELECT item_id, title FROM items WHERE title LIKE '%bike%'", 5);
  CALL sp_time(p_n, 'Q3 search', 'index',
    "SELECT item_id, title FROM items WHERE MATCH(title) AGAINST('bike' IN NATURAL LANGUAGE MODE)", 5);
END //
DELIMITER ;

CALL sp_measure(10000);
CALL sp_measure(50000);
CALL sp_measure(100000);
CALL sp_measure(200000);
CALL sp_measure(500000);
CALL sp_measure(1000000);

-- one row per table size, times in milliseconds
CREATE VIEW v_scaling AS
SELECT n_rows,
       MAX(CASE WHEN query = 'Q1 homepage' AND variant = 'no_index' THEN avg_ms END) AS q1_no_index,
       MAX(CASE WHEN query = 'Q1 homepage' AND variant = 'index'    THEN avg_ms END) AS q1_index,
       MAX(CASE WHEN query = 'Q2 price'    AND variant = 'no_index' THEN avg_ms END) AS q2_no_index,
       MAX(CASE WHEN query = 'Q2 price'    AND variant = 'index'    THEN avg_ms END) AS q2_index,
       MAX(CASE WHEN query = 'Q3 search'   AND variant = 'no_index' THEN avg_ms END) AS q3_like,
       MAX(CASE WHEN query = 'Q3 search'   AND variant = 'index'    THEN avg_ms END) AS q3_fulltext
FROM scale_results
GROUP BY n_rows
ORDER BY n_rows;

SELECT * FROM v_scaling;
