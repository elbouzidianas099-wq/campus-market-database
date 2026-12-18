-- =====================================================================
-- Campus Second-Hand Marketplace -- SQL QUERIES BASED ON THE LECTURES
--
-- Run AFTER campus_market_schema.sql on a FRESH database (sample data
-- only, NOT after the bulk benchmark). Use --force so the statements
-- that are SUPPOSED to fail (Part G) do not stop the script:
--     mysql -u root -p --force -t -v campus_market < campus_market_queries.sql
--
-- Each query is labelled with the lecture it comes from:
--   L2 = Ch.2 Relational Model / Relational Algebra
--   L3 = SQL Lecture 1 (basic structure, set operations, aggregates, nulls)
--   L4 = SQL Lecture 2 (nested subqueries, modification of the database)
--   L5 = SQL Lecture 3 (derived relations, WITH, views, joined relations)
-- and, where it exists, with the equivalent RELATIONAL ALGEBRA expression
-- (s = select sigma, p = project pi, x = Cartesian product, |X| = join,
--  r = rename rho, U = union, n = intersection, - = set difference,
--  / = division, G = aggregation).
-- =====================================================================

-- =====================================================================
-- PART A : MORE SAMPLE DATA  (L4 "Modification of the Database - Insertion")
-- The schema file already has users 1-4, 9 categories, items 1-5 and one
-- completed order. We add enough rows to make every query meaningful.
-- =====================================================================
INSERT INTO users (student_no, username, email, phone, campus_zone, password_hash) VALUES
('202383290005','Chen Jie', 'chenjie@stu.example.edu', '13800000005','North', '$2b$12$placeholderplaceholderplaceholderplaceholderplace'),
('202383290006','Liu Yang', 'liuyang@stu.example.edu',  NULL,        'South', '$2b$12$placeholderplaceholderplaceholderplaceholderplace'),
('202383290007','Sara M.',  'saram@stu.example.edu',    NULL,        'East',  '$2b$12$placeholderplaceholderplaceholderplaceholderplace'),
('202383290008','Zhao Lei', 'zhaolei@stu.example.edu', '13800000008','West',  '$2b$12$placeholderplaceholderplaceholderplaceholderplace');

-- categories: 1 Electronics, 2 Books, 3 Daily Use, 4 Sports,
--             5 Phones(1), 6 Laptops(1), 7 Textbooks(2), 8 Novels(2), 9 Bicycles(4)
INSERT INTO items (item_id, seller_id, category_id, title, description, price, condition_level, status, created_at) VALUES
( 6, 5, 5, 'iPhone 12 128GB',            'Small scratch on the back', 1900.00, 'good',     'sold',      '2026-10-02 10:00:00'),
( 7, 5, 6, 'MacBook Air M1',             '8GB / 256GB',               3200.00, 'like_new', 'available', '2026-10-05 15:30:00'),
( 8, 5, 7, 'Calculus textbook',          'Chapters 1-6 highlighted',    20.00, 'fair',     'sold',      '2026-10-08 09:15:00'),
( 9, 5, 9, 'Mountain bike',              '21 speeds',                  450.00, 'good',     'sold',      '2026-10-10 18:00:00'),
(10, 6, 8, 'The Three-Body Problem',     'English edition',             30.00, 'like_new', 'available', '2026-10-12 20:10:00'),
(11, 6, 7, 'Linear Algebra textbook',    NULL,                          18.00, 'good',     'sold',      '2026-10-15 11:45:00'),
(12, 7, 3, 'Rice cooker',                '3 L, works well',             60.00, 'good',     'available', '2026-10-18 08:30:00'),
(13, 7, 5, 'Huawei P40',                 'Battery replaced',          1100.00, 'good',     'reserved',  '2026-10-20 14:00:00'),
(14, 8, 4, 'Basketball',                 'Spalding, outdoor',           40.00, 'fair',     'available', '2026-10-22 17:20:00'),
(15, 8, 1, 'Dell monitor 24 inch',       '1080p, HDMI cable included', 500.00, 'like_new', 'sold',      '2026-10-25 13:00:00'),
(16, 2, 7, 'English listening textbook', 'Never used',                  15.00, 'new',      'removed',   '2026-10-27 09:00:00'),
(17, 3, 8, 'Harry Potter set',           'Books 1-7',                   90.00, 'good',     'available', '2026-11-01 16:40:00'),
(18, 1, 5, 'Redmi Note 11',              'Works, some wear',           700.00, 'fair',     'sold',      '2026-11-03 12:00:00'),
(19, 4, 6, 'ThinkPad X1 Carbon',         'Keyboard like new',         2500.00, 'good',     'available', '2026-11-05 19:00:00'),
(20, 6, 3, 'Electric fan',               NULL,                          35.00, 'fair',     'available', '2026-11-08 10:10:00');

-- orders (order 1 = Zhang Min bought the textbook, created by the schema demo)
-- deal_price can differ from items.price: the agreed price is kept (see report 3.3)
INSERT INTO orders (order_id, item_id, buyer_id, deal_price, status, meetup_location, created_at, completed_at) VALUES
(2,  6, 3, 1850.00, 'completed', 'Library entrance', '2026-10-06 10:00:00', '2026-10-07 12:00:00'),
(3,  8, 6,   20.00, 'completed', 'Canteen 2',        '2026-10-09 12:00:00', '2026-10-09 18:00:00'),
(4,  9, 8,  420.00, 'completed', 'North gate',       '2026-10-12 09:00:00', '2026-10-13 09:30:00'),
(5, 11, 3,   18.00, 'completed', 'Dorm 5 lobby',     '2026-10-16 08:00:00', '2026-10-16 20:00:00'),
(6, 13, 4, 1100.00, 'pending',   'Library entrance', '2026-11-20 10:00:00', NULL),
(7, 15, 1,  480.00, 'completed', 'Canteen 2',        '2026-10-28 11:00:00', '2026-10-29 15:00:00'),
(8, 18, 7,  700.00, 'completed', 'North gate',       '2026-11-04 14:00:00', '2026-11-05 10:00:00'),
(9,  3, 6,  260.00, 'cancelled', 'Dorm 5 lobby',     '2026-11-10 16:00:00', NULL);

-- reviews (the triggers update users.rating_avg automatically)
INSERT INTO reviews (order_id, reviewer_id, reviewee_id, rating, comment) VALUES
(2, 3, 5, 4, 'Phone fine, small scratch as described'),
(2, 5, 3, 5, 'Paid on time'),
(3, 6, 5, 5, 'Very cheap, thanks'),
(4, 8, 5, 3, 'Brakes needed fixing'),
(5, 3, 6, 4, NULL),
(7, 1, 8, 5, 'Great monitor'),
(7, 8, 1, 4, 'Friendly buyer'),
(8, 7, 1, 2, 'Battery worse than described');

INSERT INTO favorites (user_id, item_id) VALUES
(6,7),(7,7),(8,7),(3,10),(4,12),(2,19),(6,19),(1,17);

INSERT INTO messages (item_id, sender_id, receiver_id, content, is_read) VALUES
(7, 6, 5, 'Is the MacBook still available?', TRUE),
(7, 5, 6, 'Yes, you can see it tomorrow.',   FALSE),
(19, 2, 4, 'Would you accept 2300?',         FALSE);

INSERT INTO reports (reporter_id, item_id, reason, details) VALUES
(4, 16, 'wrong_category', 'This is a CD set, not a textbook');


-- =====================================================================
-- PART B : RELATIONAL MODEL -- KEYS  (L2 "Keys", "Primary Key")
-- =====================================================================

-- Q01  Which attributes of users can identify a tuple?  (superkey / candidate key)
-- A set K is a superkey if no two tuples share the same value of K.
-- If COUNT(DISTINCT K) = COUNT(*), K identifies every tuple in this instance.
-- user_id, student_no and email are candidate keys; user_id was chosen as the
-- PRIMARY KEY because it never changes (an email address may change, L2 p.13).
-- username is NOT a key: two students can have the same name.
SELECT COUNT(*)                   AS tuples,
       COUNT(DISTINCT user_id)    AS distinct_user_id,
       COUNT(DISTINCT student_no) AS distinct_student_no,
       COUNT(DISTINCT email)      AS distinct_email,
       COUNT(DISTINCT campus_zone) AS distinct_zone
FROM users;


-- =====================================================================
-- PART C : BASIC STRUCTURE  (L3)
-- =====================================================================

-- Q02  select / where / between / order by
-- Available items priced from 100 to 2000 yuan, most expensive first.
-- RA:  p title,price ( s status='available' AND price>=100 AND price<=2000 (items) )
SELECT item_id, title, price
FROM items
WHERE status = 'available' AND price BETWEEN 100 AND 2000
ORDER BY price DESC;

-- Q03  from clause = Cartesian product; tuple variables; rename with AS
-- Every available item with its seller and category.
-- RA:  p title,price,username,name ( s i.seller_id=u.user_id AND i.category_id=c.category_id
--                                     AND status='available' (items x users x categories) )
SELECT i.title, i.price, u.username AS seller, c.name AS category
FROM items AS i, users AS u, categories AS c
WHERE i.seller_id = u.user_id
  AND i.category_id = c.category_id
  AND i.status = 'available'
ORDER BY c.name, i.price;

-- Q04  Same relation used twice (tuple variables / rename): the category tree
-- RA:  p c.name, p.name ( s c.parent_id = p.category_id ( r c(categories) x r p(categories) ) )
SELECT c.name AS sub_category, p.name AS parent_category
FROM categories AS c, categories AS p
WHERE c.parent_id = p.category_id
ORDER BY p.name, c.name;

-- Q05  String operations: like '%...%', concatenation, upper case
SELECT item_id,
       CONCAT(UPPER(title), ' (', price, ' yuan)') AS listing
FROM items
WHERE title LIKE '%textbook%';


-- =====================================================================
-- PART D : SET OPERATIONS  (L3 "Set Operations", L2 U n -)
-- sellers(user_id) = students who sold an item in a completed order
-- buyers(user_id)  = students who bought an item in a completed order
-- =====================================================================

-- Q06a  UNION : students who bought OR sold something
-- RA:  p seller_id (s o.status='completed' (orders |X| items))  U  p buyer_id (s status='completed' (orders))
(SELECT i.seller_id AS user_id FROM orders o JOIN items i ON i.item_id = o.item_id WHERE o.status = 'completed')
UNION
(SELECT o.buyer_id FROM orders o WHERE o.status = 'completed')
ORDER BY user_id;

-- Q06b  INTERSECT : students who both bought AND sold
(SELECT i.seller_id AS user_id FROM orders o JOIN items i ON i.item_id = o.item_id WHERE o.status = 'completed')
INTERSECT
(SELECT o.buyer_id FROM orders o WHERE o.status = 'completed')
ORDER BY user_id;

-- Q06c  EXCEPT : students who sold but never bought
(SELECT i.seller_id AS user_id FROM orders o JOIN items i ON i.item_id = o.item_id WHERE o.status = 'completed')
EXCEPT
(SELECT o.buyer_id FROM orders o WHERE o.status = 'completed')
ORDER BY user_id;


-- =====================================================================
-- PART E : AGGREGATE FUNCTIONS, GROUP BY, HAVING, NULL VALUES  (L3)
-- =====================================================================

-- Q07  avg / min / max / sum / count per category, only categories with 2+ items
-- RA:  name G count(item_id), avg(price), min(price), max(price) (categories |X| items)
SELECT c.name               AS category,
       COUNT(*)             AS items,
       ROUND(AVG(i.price),2) AS avg_price,
       MIN(i.price)         AS min_price,
       MAX(i.price)         AS max_price,
       SUM(i.price)         AS total_value
FROM items i
JOIN categories c ON c.category_id = i.category_id
GROUP BY c.name
HAVING COUNT(*) >= 2
ORDER BY avg_price DESC;

-- Q08  where vs having: completed sales per seller, only sellers with revenue > 500
-- WHERE removes tuples BEFORE grouping, HAVING removes groups AFTER grouping.
SELECT u.username             AS seller,
       COUNT(*)               AS sales,
       COUNT(DISTINCT o.buyer_id) AS different_buyers,
       SUM(o.deal_price)      AS revenue
FROM orders o
JOIN items i ON i.item_id = o.item_id
JOIN users u ON u.user_id = i.seller_id
WHERE o.status = 'completed'
GROUP BY u.username
HAVING SUM(o.deal_price) > 500
ORDER BY revenue DESC;

-- Q09  Null values and three-valued logic
-- (a) "= NULL" is UNKNOWN for every tuple, so it returns nothing;  IS NULL works.
SELECT COUNT(*) AS using_equals_null FROM users WHERE phone = NULL;
SELECT username, phone FROM users WHERE phone IS NULL;
-- (b) aggregates ignore nulls, except count(*)
SELECT COUNT(*) AS all_users, COUNT(phone) AS users_with_phone FROM users;
-- (c) orders that are not finished have completed_at = null
SELECT order_id, status, completed_at FROM orders WHERE completed_at IS NULL;


-- =====================================================================
-- PART F : NESTED SUBQUERIES  (L4)
-- =====================================================================

-- Q10  Set membership: NOT IN
-- Students who saved an item but never completed a purchase.
-- RA:  p user_id (favorites)  -  p buyer_id (s status='completed' (orders))
SELECT DISTINCT u.username
FROM favorites f
JOIN users u ON u.user_id = f.user_id
WHERE f.user_id NOT IN (SELECT buyer_id FROM orders WHERE status = 'completed');

-- Q11  Set comparison: > SOME and < ALL
-- (a) Phones that are cheaper than ALL laptops
SELECT title, price FROM items
WHERE category_id = 5
  AND price < ALL (SELECT price FROM items WHERE category_id = 6);
-- (b) Phones that are more expensive than SOME laptop
SELECT title, price FROM items
WHERE category_id = 5
  AND price > SOME (SELECT price FROM items WHERE category_id = 6);

-- Q12  Test for empty relations: NOT EXISTS (correlated subquery)
-- Students who have never placed any order.
SELECT u.username
FROM users u
WHERE NOT EXISTS (SELECT * FROM orders o WHERE o.buyer_id = u.user_id);

-- Q13  "For all" query = DIVISION
-- Sellers who have listed an item in EVERY sub-category of Electronics.
-- RA:  p seller_id,category_id (items)  /  p category_id (s parent_id=1 (categories))
-- (a) lecture method 1:  Q - P(S) = empty   ->  NOT EXISTS ( Q EXCEPT P(S) )
SELECT u.username
FROM users u
WHERE NOT EXISTS (
        (SELECT category_id FROM categories WHERE parent_id = 1)
        EXCEPT
        (SELECT i.category_id FROM items i WHERE i.seller_id = u.user_id)
      )
  AND EXISTS (SELECT * FROM items i WHERE i.seller_id = u.user_id);
-- (b) lecture method 2: there is NO electronics sub-category B
--     for which the seller has NO item  (double NOT EXISTS)
SELECT u.username
FROM users u
WHERE NOT EXISTS (
        SELECT * FROM categories b
        WHERE b.parent_id = 1
          AND NOT EXISTS (SELECT * FROM items i
                          WHERE i.seller_id = u.user_id
                            AND i.category_id = b.category_id));

-- Q14  "At least two" (the lecture uses NOT UNIQUE, which MySQL does not
-- support; a correlated COUNT gives the same answer)
-- Buyers who completed at least two purchases.
SELECT u.username
FROM users u
WHERE (SELECT COUNT(*) FROM orders o
       WHERE o.buyer_id = u.user_id AND o.status = 'completed') >= 2;


-- =====================================================================
-- PART G : MODIFICATION OF THE DATABASE  (L4)
-- Each change runs inside a transaction and is ROLLED BACK, so the
-- sample data stays the same for the other queries.
-- =====================================================================

-- Q15  delete with a subquery: remove favorites of items that can no longer be bought
START TRANSACTION;
SELECT COUNT(*) AS favorites_before FROM favorites;
DELETE FROM favorites
WHERE item_id IN (SELECT item_id FROM items WHERE status IN ('sold', 'removed'));
SELECT COUNT(*) AS favorites_after FROM favorites;
ROLLBACK;

-- Q16  insert ... select: the select is evaluated fully, then inserted
-- Send a message to the seller of every item Liu Yang (user 6) saved.
START TRANSACTION;
INSERT INTO messages (item_id, sender_id, receiver_id, content)
SELECT f.item_id, 6, i.seller_id, CONCAT('Hi, I am interested in your ', i.title)
FROM favorites f
JOIN items i ON i.item_id = f.item_id
WHERE f.user_id = 6;
SELECT item_id, sender_id, receiver_id, content FROM messages WHERE sender_id = 6;
ROLLBACK;

-- Q17  update with CASE: graduation sale
-- Available items over 1000 yuan get 10% off, all other available items 5% off.
-- One CASE statement instead of two updates whose order would matter.
START TRANSACTION;
SELECT item_id, title, price AS old_price,
       CASE WHEN price > 1000 THEN ROUND(price * 0.90, 2)
            ELSE                   ROUND(price * 0.95, 2) END AS new_price
FROM items WHERE status = 'available' ORDER BY item_id;
UPDATE items
SET price = CASE WHEN price > 1000 THEN ROUND(price * 0.90, 2)
                 ELSE                   ROUND(price * 0.95, 2) END
WHERE status = 'available';
SELECT item_id, title, price FROM items WHERE status = 'available' ORDER BY item_id;
ROLLBACK;


-- =====================================================================
-- PART H : COMPLEX QUERIES, VIEWS, JOINED RELATIONS  (L5)
-- =====================================================================

-- Q18  Derived relation in the FROM clause (no HAVING needed)
-- Categories whose average price is above 500 yuan.
SELECT category, avg_price
FROM (SELECT c.name AS category, ROUND(AVG(i.price), 2) AS avg_price
      FROM items i JOIN categories c ON c.category_id = i.category_id
      GROUP BY c.name) AS cat_avg (category, avg_price)
WHERE avg_price > 500
ORDER BY avg_price DESC;

-- Q19  WITH clause (same idea as the lecture's branch_total / branch_total_avg)
-- Sellers whose total sales are above the average total sales of all sellers.
WITH seller_total (seller_id, total) AS (
       SELECT i.seller_id, SUM(o.deal_price)
       FROM orders o JOIN items i ON i.item_id = o.item_id
       WHERE o.status = 'completed'
       GROUP BY i.seller_id),
     seller_total_avg (value) AS (
       SELECT AVG(total) FROM seller_total)
SELECT u.username, t.total, ROUND(a.value, 2) AS average_of_all_sellers
FROM seller_total t
JOIN users u ON u.user_id = t.seller_id
CROSS JOIN seller_total_avg a
WHERE t.total > a.value;

-- Q20  Views
-- (a) A view as a virtual relation: per-seller statistics, then query it like a table
CREATE OR REPLACE VIEW v_seller_stats AS
SELECT u.user_id, u.username, u.rating_avg,
       COUNT(i.item_id)                                  AS items_listed,
       SUM(CASE WHEN i.status = 'sold' THEN 1 ELSE 0 END) AS items_sold
FROM users u
LEFT JOIN items i ON i.seller_id = u.user_id
GROUP BY u.user_id, u.username, u.rating_avg;

SELECT * FROM v_seller_stats WHERE items_sold >= 1 ORDER BY items_sold DESC, username;

-- (b) An updatable view on ONE relation, WITH CHECK OPTION
CREATE OR REPLACE VIEW v_cheap_items AS
SELECT item_id, seller_id, category_id, title, price, condition_level
FROM items
WHERE price < 100
WITH CHECK OPTION;

START TRANSACTION;
-- allowed: the new tuple satisfies price < 100
INSERT INTO v_cheap_items (seller_id, category_id, title, price, condition_level)
VALUES (6, 3, 'Coffee mug', 8.00, 'good');
-- REJECTED by the check option (ERROR 1369): the tuple would not appear in the view
INSERT INTO v_cheap_items (seller_id, category_id, title, price, condition_level)
VALUES (6, 6, 'Gaming laptop', 5000.00, 'good');
SELECT item_id, title, price FROM v_cheap_items WHERE seller_id = 6;
ROLLBACK;

-- (c) A view with a join and a subquery is NOT updatable (ERROR 1471)
INSERT INTO v_available_items (title, price) VALUES ('Test', 1.00);

-- Q21  Joined relations
-- (a) inner join vs left outer join: every item with its order, if any
SELECT i.item_id, i.title, i.status AS item_status, o.order_id, o.status AS order_status
FROM items i
LEFT OUTER JOIN orders o ON o.item_id = i.item_id
WHERE i.item_id <= 10
ORDER BY i.item_id;

-- (b) natural join is dangerous here: orders and items share the columns
--     item_id, status AND created_at, so NATURAL JOIN compares all three
--     and finds no matching tuple. USING (item_id) gives the intended join.
SELECT COUNT(*) AS natural_join_rows FROM orders NATURAL JOIN items;
SELECT COUNT(*) AS using_item_id_rows FROM orders JOIN items USING (item_id);

-- (c) full outer join: students who sold OR bought, but not both
--     (lecture: depositor natural full outer join borrower).
--     MySQL has no FULL OUTER JOIN, so it is written as LEFT JOIN UNION RIGHT JOIN.
WITH s (user_id) AS (SELECT DISTINCT i.seller_id FROM orders o JOIN items i ON i.item_id = o.item_id
                     WHERE o.status = 'completed'),
     b (user_id) AS (SELECT DISTINCT buyer_id FROM orders WHERE status = 'completed')
SELECT u.username,
       CASE WHEN x.seller IS NULL THEN 'buyer only' ELSE 'seller only' END AS role
FROM (SELECT s.user_id AS seller, b.user_id AS buyer FROM s LEFT  JOIN b ON s.user_id = b.user_id
      UNION
      SELECT s.user_id, b.user_id                    FROM s RIGHT JOIN b ON s.user_id = b.user_id) AS x
JOIN users u ON u.user_id = COALESCE(x.seller, x.buyer)
WHERE x.seller IS NULL OR x.buyer IS NULL
ORDER BY role, u.username;
