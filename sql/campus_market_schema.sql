-- =====================================================================
-- Campus Second-Hand Marketplace  (NUIST)  -- MySQL 8.0.16+
-- Schema: tables, constraints, indexes, view, trigger, stored procedures
-- =====================================================================

DROP DATABASE IF EXISTS campus_market;
CREATE DATABASE campus_market
  DEFAULT CHARACTER SET utf8mb4
  DEFAULT COLLATE utf8mb4_unicode_ci;
USE campus_market;

-- ---------------------------------------------------------------------
-- 1. users : every student can be both a buyer and a seller
-- ---------------------------------------------------------------------
CREATE TABLE users (
  user_id        INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  student_no     CHAR(12)      NOT NULL UNIQUE,
  username       VARCHAR(50)   NOT NULL,
  email          VARCHAR(100)  NOT NULL UNIQUE,
  phone          VARCHAR(20),
  password_hash  CHAR(60)      NOT NULL,             -- bcrypt hash, never plain text
  campus_zone    ENUM('North','South','East','West') NOT NULL,
  rating_avg     DECIMAL(3,2)  NOT NULL DEFAULT 0.00, -- kept up to date by trigger
  rating_count   INT UNSIGNED  NOT NULL DEFAULT 0,
  created_at     DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT chk_rating_avg CHECK (rating_avg BETWEEN 0 AND 5)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 2. categories : self-referencing tree (Electronics > Phones ...)
-- ---------------------------------------------------------------------
CREATE TABLE categories (
  category_id  SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name         VARCHAR(50) NOT NULL,
  parent_id    SMALLINT UNSIGNED NULL,
  UNIQUE KEY uq_cat_name_parent (name, parent_id),
  CONSTRAINT fk_cat_parent FOREIGN KEY (parent_id)
    REFERENCES categories(category_id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 3. items : things listed for sale
-- ---------------------------------------------------------------------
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
  CONSTRAINT chk_price CHECK (price >= 0),
  CONSTRAINT fk_item_seller   FOREIGN KEY (seller_id)   REFERENCES users(user_id),
  CONSTRAINT fk_item_category FOREIGN KEY (category_id) REFERENCES categories(category_id)
  -- NOTE: InnoDB automatically indexes every FOREIGN KEY column
  -- (seller_id, category_id). Other secondary indexes are deliberately
  -- NOT created here: campus_market_benchmark.sql adds them so you can
  -- measure query time BEFORE and AFTER indexing.
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 4. item_images : 1 item -> many photos
-- ---------------------------------------------------------------------
CREATE TABLE item_images (
  image_id    INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  item_id     INT UNSIGNED NOT NULL,
  url         VARCHAR(255) NOT NULL,
  sort_order  TINYINT UNSIGNED NOT NULL DEFAULT 0,
  CONSTRAINT fk_img_item FOREIGN KEY (item_id)
    REFERENCES items(item_id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 5. orders : a buyer purchases an item (meet-up trade on campus)
-- ---------------------------------------------------------------------
CREATE TABLE orders (
  order_id        INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  item_id         INT UNSIGNED  NOT NULL,
  buyer_id        INT UNSIGNED  NOT NULL,
  deal_price      DECIMAL(10,2) NOT NULL,          -- snapshot: item price may change later
  status          ENUM('pending','completed','cancelled') NOT NULL DEFAULT 'pending',
  meetup_location VARCHAR(100),
  created_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  completed_at    DATETIME NULL,
  CONSTRAINT chk_deal_price CHECK (deal_price >= 0),
  CONSTRAINT fk_order_item  FOREIGN KEY (item_id)  REFERENCES items(item_id),
  CONSTRAINT fk_order_buyer FOREIGN KEY (buyer_id) REFERENCES users(user_id)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 6. reviews : after a completed order, each side can rate the other
-- ---------------------------------------------------------------------
CREATE TABLE reviews (
  review_id    INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  order_id     INT UNSIGNED NOT NULL,
  reviewer_id  INT UNSIGNED NOT NULL,
  reviewee_id  INT UNSIGNED NOT NULL,
  rating       TINYINT UNSIGNED NOT NULL,
  comment      VARCHAR(500),
  created_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_one_review_per_side (order_id, reviewer_id),
  CONSTRAINT chk_rating        CHECK (rating BETWEEN 1 AND 5),
  CONSTRAINT chk_not_self_rev  CHECK (reviewer_id <> reviewee_id),
  CONSTRAINT fk_rev_order    FOREIGN KEY (order_id)    REFERENCES orders(order_id),
  CONSTRAINT fk_rev_reviewer FOREIGN KEY (reviewer_id) REFERENCES users(user_id),
  CONSTRAINT fk_rev_reviewee FOREIGN KEY (reviewee_id) REFERENCES users(user_id)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 7. messages : buyer <-> seller chat about an item
-- ---------------------------------------------------------------------
CREATE TABLE messages (
  message_id   BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  item_id      INT UNSIGNED NOT NULL,
  sender_id    INT UNSIGNED NOT NULL,
  receiver_id  INT UNSIGNED NOT NULL,
  content      VARCHAR(1000) NOT NULL,
  is_read      BOOLEAN  NOT NULL DEFAULT FALSE,
  sent_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT chk_not_self_msg CHECK (sender_id <> receiver_id),
  CONSTRAINT fk_msg_item     FOREIGN KEY (item_id)     REFERENCES items(item_id) ON DELETE CASCADE,
  CONSTRAINT fk_msg_sender   FOREIGN KEY (sender_id)   REFERENCES users(user_id),
  CONSTRAINT fk_msg_receiver FOREIGN KEY (receiver_id) REFERENCES users(user_id)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 8. favorites : many-to-many users <-> items
-- ---------------------------------------------------------------------
CREATE TABLE favorites (
  user_id     INT UNSIGNED NOT NULL,
  item_id     INT UNSIGNED NOT NULL,
  created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id, item_id),
  CONSTRAINT fk_fav_user FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE,
  CONSTRAINT fk_fav_item FOREIGN KEY (item_id) REFERENCES items(item_id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 9. reports : users flag scams / prohibited items
-- ---------------------------------------------------------------------
CREATE TABLE reports (
  report_id    INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  reporter_id  INT UNSIGNED NOT NULL,
  item_id      INT UNSIGNED NOT NULL,
  reason       ENUM('scam','prohibited','wrong_category','other') NOT NULL,
  details      VARCHAR(500),
  status       ENUM('open','resolved','rejected') NOT NULL DEFAULT 'open',
  created_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_rep_user FOREIGN KEY (reporter_id) REFERENCES users(user_id),
  CONSTRAINT fk_rep_item FOREIGN KEY (item_id)     REFERENCES items(item_id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- =====================================================================
-- VIEW : what the homepage shows
-- =====================================================================
CREATE VIEW v_available_items AS
SELECT i.item_id, i.title, i.price, i.condition_level, i.created_at,
       c.name        AS category,
       u.username    AS seller,
       u.campus_zone AS seller_zone,
       u.rating_avg  AS seller_rating,
       (SELECT COUNT(*) FROM favorites f WHERE f.item_id = i.item_id) AS fav_count
FROM items i
JOIN categories c ON c.category_id = i.category_id
JOIN users u      ON u.user_id     = i.seller_id
WHERE i.status = 'available';

-- =====================================================================
-- TRIGGERS : keep users.rating_avg / rating_count in sync with reviews
-- rating_avg is stored (denormalized) so pages don't recalculate it on
-- every visit. Each trigger recomputes it exactly from the reviews table,
-- so adding, editing or deleting a review can never leave it wrong
-- (an incremental formula would slowly drift because of rounding).
-- =====================================================================
DELIMITER //
CREATE PROCEDURE sp_refresh_user_rating(IN p_user_id INT UNSIGNED)
BEGIN
  UPDATE users
  SET rating_avg   = (SELECT COALESCE(ROUND(AVG(rating), 2), 0) FROM reviews WHERE reviewee_id = p_user_id),
      rating_count = (SELECT COUNT(*)                         FROM reviews WHERE reviewee_id = p_user_id)
  WHERE user_id = p_user_id;
END //

CREATE TRIGGER trg_review_after_insert
AFTER INSERT ON reviews
FOR EACH ROW
BEGIN
  CALL sp_refresh_user_rating(NEW.reviewee_id);
END //

CREATE TRIGGER trg_review_after_update
AFTER UPDATE ON reviews
FOR EACH ROW
BEGIN
  CALL sp_refresh_user_rating(NEW.reviewee_id);
  IF OLD.reviewee_id <> NEW.reviewee_id THEN
    CALL sp_refresh_user_rating(OLD.reviewee_id);
  END IF;
END //

CREATE TRIGGER trg_review_after_delete
AFTER DELETE ON reviews
FOR EACH ROW
BEGIN
  CALL sp_refresh_user_rating(OLD.reviewee_id);
END //

-- =====================================================================
-- PROCEDURE : place an order safely (TRANSACTION + row lock)
-- Prevents two buyers grabbing the same item at the same moment.
-- =====================================================================
CREATE PROCEDURE sp_place_order(
  IN  p_item_id  INT UNSIGNED,
  IN  p_buyer_id INT UNSIGNED,
  IN  p_location VARCHAR(100),
  OUT p_order_id INT UNSIGNED
)
BEGIN
  DECLARE v_status ENUM('available','reserved','sold','removed');
  DECLARE v_seller INT UNSIGNED;
  DECLARE v_price  DECIMAL(10,2);

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;

  -- FOR UPDATE locks this row until COMMIT/ROLLBACK
  SELECT status, seller_id, price
    INTO v_status, v_seller, v_price
  FROM items WHERE item_id = p_item_id
  FOR UPDATE;

  IF v_status IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Item does not exist';
  ELSEIF v_status <> 'available' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Item is not available';
  ELSEIF v_seller = p_buyer_id THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'You cannot buy your own item';
  END IF;

  INSERT INTO orders (item_id, buyer_id, deal_price, meetup_location)
  VALUES (p_item_id, p_buyer_id, v_price, p_location);
  SET p_order_id = LAST_INSERT_ID();

  UPDATE items SET status = 'reserved' WHERE item_id = p_item_id;

  COMMIT;
END //

-- =====================================================================
-- PROCEDURE : finish or cancel an order
-- Only the buyer or the seller of the order may do this. p_user_id is
-- the logged-in student; the application must pass the real one.
-- =====================================================================
CREATE PROCEDURE sp_finish_order(
  IN p_order_id INT UNSIGNED,
  IN p_user_id  INT UNSIGNED,    -- who is asking
  IN p_success  BOOLEAN          -- TRUE = trade done, FALSE = cancelled
)
BEGIN
  DECLARE v_item   INT UNSIGNED;
  DECLARE v_buyer  INT UNSIGNED;
  DECLARE v_seller INT UNSIGNED;
  DECLARE v_status ENUM('pending','completed','cancelled');

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;

  SELECT item_id, buyer_id, status INTO v_item, v_buyer, v_status
  FROM orders WHERE order_id = p_order_id
  FOR UPDATE;

  SELECT seller_id INTO v_seller FROM items WHERE item_id = v_item;

  -- a stranger must not be able to finish or cancel someone else's order
  IF v_status IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Order does not exist';
  ELSEIF p_user_id IS NULL OR (p_user_id <> v_buyer AND p_user_id <> v_seller) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'You are not part of this order';
  ELSEIF v_status <> 'pending' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Order is not pending';
  END IF;

  IF p_success THEN
    UPDATE orders SET status = 'completed', completed_at = NOW() WHERE order_id = p_order_id;
    UPDATE items  SET status = 'sold'      WHERE item_id = v_item;
  ELSE
    UPDATE orders SET status = 'cancelled' WHERE order_id = p_order_id;
    UPDATE items  SET status = 'available' WHERE item_id = v_item;
  END IF;

  COMMIT;
END //

-- =====================================================================
-- PROCEDURE : leave a review (the only way students can write reviews,
-- see campus_market_security.sql). It checks what a CHECK constraint
-- cannot: the order must be completed and the reviewer must be the
-- buyer or the seller of that order. The reviewee is filled in
-- automatically as "the other side" of the trade.
-- =====================================================================
CREATE PROCEDURE sp_add_review(
  IN p_order_id    INT UNSIGNED,
  IN p_reviewer_id INT UNSIGNED,
  IN p_rating      TINYINT UNSIGNED,
  IN p_comment     VARCHAR(500)
)
BEGIN
  DECLARE v_status ENUM('pending','completed','cancelled');
  DECLARE v_buyer  INT UNSIGNED;
  DECLARE v_seller INT UNSIGNED;

  SELECT o.status, o.buyer_id, i.seller_id
    INTO v_status, v_buyer, v_seller
  FROM orders o
  JOIN items  i ON i.item_id = o.item_id
  WHERE o.order_id = p_order_id;

  IF v_status IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Order does not exist';
  ELSEIF v_status <> 'completed' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'You can only review a completed order';
  ELSEIF p_reviewer_id <> v_buyer AND p_reviewer_id <> v_seller THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'You were not part of this order';
  END IF;

  INSERT INTO reviews (order_id, reviewer_id, reviewee_id, rating, comment)
  VALUES (p_order_id, p_reviewer_id,
          IF(p_reviewer_id = v_buyer, v_seller, v_buyer),
          p_rating, p_comment);
END //
DELIMITER ;

-- =====================================================================
-- SAMPLE DATA (small, for screenshots; bulk data comes later)
-- =====================================================================
INSERT INTO users (student_no, username, email, campus_zone, password_hash) VALUES
('202383290001','Li Wei',    'liwei@stu.example.edu',   'North', '$2b$12$placeholderplaceholderplaceholderplaceholderplace'),
('202383290002','Zhang Min', 'zhangmin@stu.example.edu','South', '$2b$12$placeholderplaceholderplaceholderplaceholderplace'),
('202383290003','Ahmed K.',  'ahmedk@stu.example.edu',  'East',  '$2b$12$placeholderplaceholderplaceholderplaceholderplace'),
('202383290004','Wang Fang', 'wangfang@stu.example.edu','West',  '$2b$12$placeholderplaceholderplaceholderplaceholderplace');

INSERT INTO categories (name, parent_id) VALUES
('Electronics', NULL), ('Books', NULL), ('Daily Use', NULL), ('Sports', NULL);
INSERT INTO categories (name, parent_id) VALUES
('Phones', 1), ('Laptops', 1), ('Textbooks', 2), ('Novels', 2), ('Bicycles', 4);

INSERT INTO items (seller_id, category_id, title, description, price, condition_level) VALUES
(1, 7, 'Database System Concepts 7th ed.', 'Some notes in pencil', 35.00, 'good'),
(1, 6, 'Lenovo Xiaoxin 14 laptop',        '2 years old, battery OK', 1800.00, 'good'),
(2, 9, 'Giant city bike',                  'Selling before graduation', 260.00, 'fair'),
(3, 5, 'Xiaomi 13 phone 256GB',            'With case and charger', 1500.00, 'like_new'),
(4, 3, 'Desk lamp',                         'LED, 3 brightness levels', 25.00, 'like_new');

INSERT INTO favorites (user_id, item_id) VALUES (2,1),(3,1),(4,2),(1,4);

-- Demo the full workflow:
CALL sp_place_order(1, 2, 'Library entrance', @oid);     -- Zhang Min buys the textbook
CALL sp_finish_order(@oid, 2, TRUE);                      -- buyer confirms: trade completed
CALL sp_add_review(@oid, 2, 5, 'Book exactly as described, friendly seller');  -- Zhang Min rates Li Wei

-- Try these to show constraints working (each should FAIL):
-- CALL sp_place_order(1, 3, 'Canteen', @x);   -- item already sold
-- CALL sp_place_order(2, 1, 'Dorm', @x);      -- buying your own item
-- INSERT INTO reviews (order_id, reviewer_id, reviewee_id, rating) VALUES (@oid, 2, 1, 9); -- rating out of range

SELECT * FROM v_available_items;
SELECT user_id, username, rating_avg, rating_count FROM users;
