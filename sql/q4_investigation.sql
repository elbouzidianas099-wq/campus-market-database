-- =====================================================================
-- Q4 investigation: why did the 90-day sales report barely speed up?
-- Run AFTER campus_market_benchmark.sql (needs its data, indexes and sp_bench).
-- =====================================================================
USE campus_market;

-- 1. How much data does Q4 actually need?
SELECT COUNT(*)                                   AS all_orders,
       SUM(status = 'completed')                  AS completed_orders,
       SUM(status = 'completed'
           AND completed_at >= NOW() - INTERVAL 90 DAY) AS rows_q4_needs
FROM orders;

-- 2. What plan does MySQL pick right now?  (EXPLAIN ANALYZE = real run, real timings)
EXPLAIN ANALYZE
SELECT c.name, COUNT(*) AS sales, SUM(o.deal_price) AS revenue
FROM orders o
JOIN items i      ON i.item_id = o.item_id
JOIN categories c ON c.category_id = i.category_id
WHERE o.status = 'completed'
  AND o.completed_at >= NOW() - INTERVAL 90 DAY
GROUP BY c.name;

-- 3. Experiment B: force the join order to START from orders (STRAIGHT_JOIN)
EXPLAIN ANALYZE
SELECT STRAIGHT_JOIN c.name, COUNT(*) AS sales, SUM(o.deal_price) AS revenue
FROM orders o
JOIN items i      ON i.item_id = o.item_id
JOIN categories c ON c.category_id = i.category_id
WHERE o.status = 'completed'
  AND o.completed_at >= NOW() - INTERVAL 90 DAY
GROUP BY c.name;

SET @q4b = "SELECT STRAIGHT_JOIN c.name, COUNT(*) AS sales, SUM(o.deal_price) AS revenue
            FROM orders o
            JOIN items i      ON i.item_id = o.item_id
            JOIN categories c ON c.category_id = i.category_id
            WHERE o.status = 'completed'
              AND o.completed_at >= NOW() - INTERVAL 90 DAY
            GROUP BY c.name";
CALL sp_bench('Q4b forced join order (STRAIGHT_JOIN)', 'after', @q4b, 5);

-- 4. Experiment C: COVERING index -- holds every orders column Q4 reads,
--    so MySQL never has to jump back to the table rows.
CREATE INDEX idx_orders_cover ON orders (status, completed_at, item_id, deal_price);
ANALYZE TABLE orders;

EXPLAIN ANALYZE
SELECT c.name, COUNT(*) AS sales, SUM(o.deal_price) AS revenue
FROM orders o
JOIN items i      ON i.item_id = o.item_id
JOIN categories c ON c.category_id = i.category_id
WHERE o.status = 'completed'
  AND o.completed_at >= NOW() - INTERVAL 90 DAY
GROUP BY c.name;

SET @q4 ="SELECT c.name, COUNT(*) AS sales, SUM(o.deal_price) AS revenue
           FROM orders o
           JOIN items i      ON i.item_id = o.item_id
           JOIN categories c ON c.category_id = i.category_id
           WHERE o.status = 'completed'
             AND o.completed_at >= NOW() - INTERVAL 90 DAY
           GROUP BY c.name";
CALL sp_bench('Q4c covering index', 'after', @q4, 5);

-- 5. Compare all Q4 variants
SELECT query_name, phase, avg_ms
FROM bench_results
WHERE query_name LIKE 'Q4%'
ORDER BY id;
