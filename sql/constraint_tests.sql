-- =====================================================================
-- Constraint tests: every statement below SHOULD FAIL.
-- Each error message is proof that the database protects its data.
-- Run with --force so MySQL keeps going after each error.
-- =====================================================================
USE campus_market;

SELECT 'TEST 1: buy an item that is already sold' AS test;
CALL sp_place_order(1, 3, 'Canteen 2', @x);

SELECT 'TEST 2: buy your own item' AS test;
CALL sp_place_order(2, 1, 'Dorm 5 lobby', @x);

SELECT 'TEST 3: give a rating of 9 out of 5' AS test;
INSERT INTO reviews (order_id, reviewer_id, reviewee_id, rating)
VALUES (1, 1, 2, 9);

SELECT 'TEST 4: list an item with a negative price' AS test;
INSERT INTO items (seller_id, category_id, title, price, condition_level)
VALUES (1, 3, 'Free money lamp', -50.00, 'good');

SELECT 'TEST 5: register with an email that is already used' AS test;
INSERT INTO users (student_no, username, email, campus_zone, password_hash)
VALUES ('202399999999', 'Copycat', 'liwei@stu.example.edu', 'North', REPEAT('x', 60));

SELECT 'TEST 6: order an item that does not exist (foreign key)' AS test;
INSERT INTO orders (item_id, buyer_id, deal_price) VALUES (999999, 2, 10.00);

SELECT 'TEST 7: review the same order twice' AS test;
INSERT INTO reviews (order_id, reviewer_id, reviewee_id, rating)
VALUES (1, 2, 1, 4);

SELECT 'All tests finished - every test above should show an ERROR line' AS test;
