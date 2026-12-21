-- =====================================================================
-- Campus Marketplace -- WHO MAY FINISH AN ORDER?
-- sp_finish_order must refuse a student who is not part of the order and
-- accept the buyer (or the seller).
-- Run AFTER campus_market_schema.sql or campus_market.sql.
-- In Workbench, turn off "Stop on Error" (or run with --force), because
-- tests 1 and 2 are SUPPOSED to fail. Everything is undone at the end.
-- Item 5 = "Desk lamp", seller Wang Fang (4). Buyer Li Wei (1).
-- Stranger: Ahmed (3).
-- =====================================================================
USE campus_market;

CALL sp_place_order(5, 1, 'Library entrance', @oid);

-- TEST 1: a stranger tries to complete the order  -> ERROR 1644
CALL sp_finish_order(@oid, 3, TRUE);

-- TEST 2: a stranger tries to cancel the order    -> ERROR 1644
CALL sp_finish_order(@oid, 3, FALSE);

-- the order is still pending and the lamp still reserved
SELECT o.order_id, o.buyer_id, i.seller_id, o.status AS order_status, i.status AS item_status
FROM orders o JOIN items i ON i.item_id = o.item_id WHERE o.order_id = @oid;

-- TEST 3: the buyer completes the order           -> accepted
CALL sp_finish_order(@oid, 1, TRUE);

SELECT o.order_id, o.buyer_id, i.seller_id, o.status AS order_status, i.status AS item_status
FROM orders o JOIN items i ON i.item_id = o.item_id WHERE o.order_id = @oid;

-- clean up: put the sample data back as it was
DELETE FROM orders WHERE order_id = @oid;
UPDATE items SET status = 'available' WHERE item_id = 5;
