-- =====================================================================
-- Campus Marketplace -- TWO BUYERS, ONE BIKE  (concurrency demo)
-- Needs TWO terminal windows connected to campus_market.
-- Item 3 = "Giant city bike". Ahmed = user 3, Wang Fang = user 4.
-- =====================================================================

-- ---- reset before each part (run in either window) -------------------
DELETE FROM orders WHERE item_id = 3;
UPDATE items SET status = 'available' WHERE item_id = 3;


-- =====================================================================
-- PART 1 : WITHOUT A LOCK  ->  the bike is sold twice
-- Start window A, then window B within ~2 seconds.
-- A plain SELECT does not lock the row, so both buyers see 'available'.
-- (A transaction alone does NOT prevent this.)
-- =====================================================================
-- window A (Ahmed)
START TRANSACTION;
SELECT 'Ahmed (3)' AS buyer, item_id, title, status FROM items WHERE item_id = 3;
DO SLEEP(5);                               -- Ahmed is confirming the purchase
INSERT INTO orders (item_id, buyer_id, deal_price, meetup_location)
  SELECT 3, 3, price, 'North gate' FROM items WHERE item_id = 3;
UPDATE items SET status = 'reserved' WHERE item_id = 3;
COMMIT;

-- window B (Wang Fang)
DO SLEEP(3);
START TRANSACTION;
SELECT 'Wang Fang (4)' AS buyer, item_id, title, status FROM items WHERE item_id = 3;
DO SLEEP(5);
INSERT INTO orders (item_id, buyer_id, deal_price, meetup_location)
  SELECT 3, 4, price, 'North gate' FROM items WHERE item_id = 3;
UPDATE items SET status = 'reserved' WHERE item_id = 3;
COMMIT;

-- result: 2 orders for 1 bike
SELECT order_id, item_id, buyer_id, status FROM orders WHERE item_id = 3;


-- =====================================================================
-- PART 2 : WITH SELECT ... FOR UPDATE  ->  sold once
-- Window A does the same steps as sp_place_order, slowed down.
-- Window B calls sp_place_order and must WAIT for A's lock; when it
-- gets the row, the status is 'reserved' and it is refused.
-- =====================================================================
-- window A (Ahmed)
START TRANSACTION;
SELECT 'Ahmed (3)' AS buyer, item_id, title, status FROM items WHERE item_id = 3 FOR UPDATE;
DO SLEEP(5);
INSERT INTO orders (item_id, buyer_id, deal_price, meetup_location)
  SELECT 3, 3, price, 'North gate' FROM items WHERE item_id = 3;
UPDATE items SET status = 'reserved' WHERE item_id = 3;
COMMIT;

-- window B (Wang Fang)
DO SLEEP(3);
SET @t0 = SYSDATE(6);
CALL sp_place_order(3, 4, 'Library entrance', @order_id);   -- ERROR: Item is not available
SELECT ROUND(TIMESTAMPDIFF(MICROSECOND, @t0, SYSDATE(6)) / 1000000, 2) AS seconds_waited_for_lock;

-- result: 1 order
SELECT order_id, item_id, buyer_id, status FROM orders WHERE item_id = 3;
