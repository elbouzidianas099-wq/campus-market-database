-- =====================================================================
-- Campus Marketplace -- USERS, ROLES AND PERMISSIONS   (MySQL 8.0.18+)
-- Run as root AFTER campus_market_schema.sql (or campus_market.sql).
--
-- Idea: students never write to the important tables directly.
--   * Orders can only be created / finished through sp_place_order and
--     sp_finish_order, and reviews only through sp_add_review.
--     Procedures run with their creator's rights (SQL SECURITY DEFINER),
--     so they can write to orders/reviews even though students cannot.
--     sp_finish_order also refuses anyone who is not the buyer or seller.
--   * On users, students may only read the public columns: email, phone
--     and password_hash stay hidden (column-level privilege).
--   * Admins (moderators) can do everything inside campus_market.
--
-- Known limits: privileges work per table or column, not per row, so a
-- student account can read all messages and orders and update any item.
-- The procedures trust the user id they receive, so the application must
-- pass the id of the student who is logged in.
-- =====================================================================

DROP USER IF EXISTS 'stu_demo'@'localhost', 'admin_demo'@'localhost';
DROP ROLE IF EXISTS market_student, market_admin;

CREATE ROLE market_student, market_admin;

-- ---- student role ---------------------------------------------------
-- browse
GRANT SELECT ON campus_market.categories       TO market_student;
GRANT SELECT ON campus_market.items            TO market_student;
GRANT SELECT ON campus_market.item_images      TO market_student;
GRANT SELECT ON campus_market.reviews          TO market_student;
GRANT SELECT ON campus_market.v_available_items TO market_student;
GRANT SELECT (user_id, username, campus_zone, rating_avg, rating_count)
      ON campus_market.users                   TO market_student;
-- sell, chat, save, report
GRANT INSERT, UPDATE ON campus_market.items       TO market_student;
GRANT INSERT, DELETE ON campus_market.item_images TO market_student;
GRANT SELECT, INSERT ON campus_market.messages    TO market_student;
GRANT SELECT, INSERT, DELETE ON campus_market.favorites TO market_student;
GRANT INSERT ON campus_market.reports             TO market_student;
-- trade and review ONLY through the checked procedures
GRANT SELECT ON campus_market.orders TO market_student;
GRANT EXECUTE ON PROCEDURE campus_market.sp_place_order  TO market_student;
GRANT EXECUTE ON PROCEDURE campus_market.sp_finish_order TO market_student;
GRANT EXECUTE ON PROCEDURE campus_market.sp_add_review   TO market_student;

-- ---- admin role -----------------------------------------------------
GRANT ALL PRIVILEGES ON campus_market.* TO market_admin;

-- ---- demo accounts --------------------------------------------------
-- RANDOM PASSWORD: MySQL generates a password and shows it once
-- in the result of this statement (no password is written in this file).
CREATE USER 'stu_demo'@'localhost'   IDENTIFIED BY RANDOM PASSWORD;
CREATE USER 'admin_demo'@'localhost' IDENTIFIED BY RANDOM PASSWORD;
GRANT market_student TO 'stu_demo'@'localhost';
GRANT market_admin   TO 'admin_demo'@'localhost';
SET DEFAULT ROLE market_student TO 'stu_demo'@'localhost';
SET DEFAULT ROLE market_admin   TO 'admin_demo'@'localhost';

SHOW GRANTS FOR 'stu_demo'@'localhost' USING market_student;
