# Campus Marketplace Database

Final project for the Database Systems course at Nanjing University of Information Science and Technology (NUIST).

Report title: *Design and Performance Analysis of a Campus Marketplace Database*

This is the MySQL 8.0 database for a second-hand marketplace where students buy and sell items on campus. There are 9 tables: users, categories, items, item_images, favorites, orders, reviews, messages and reports. The project also has stored procedures, triggers, views, roles and privileges, and index performance tests that scale from 10,000 to 1,000,000 rows.

## Files

| File | What it contains |
|---|---|
| `campus_market.sql` | Full dump of the database, with schema, sample data, procedures, triggers and views. Import this file to get everything at once. |
| `sql/campus_market_schema.sql` | Tables, keys, constraints, indexes, procedures, triggers and sample data (Sections 3.4–3.7) |
| `sql/constraint_tests.sql` | Integrity tests that check every constraint rejects bad data (Section 3.6) |
| `sql/finish_order_test.sql` | Checks that only the buyer or seller can finish or cancel an order (Section 3.7) |
| `sql/concurrency_demo.sql` | Two buyers trying to buy the same item, with and without `SELECT ... FOR UPDATE` (Section 3.8) |
| `sql/campus_market_security.sql` | Roles, users and privileges (Section 3.9) |
| `sql/campus_market_queries.sql` | The course queries: joins, set operations, aggregates, NULLs, subqueries, division, views (Section 3.10) |
| `sql/campus_market_benchmark.sql` | Index tests with EXPLAIN and timings (Section 4.2) |
| `sql/campus_market_scaling.sql` | Scaling test from 10,000 to 1,000,000 rows (Section 4.3) |
| `sql/q4_investigation.sql` | Covering index case study (Section 4.4) |

## How to run

```sql
-- in MySQL 8.0 (Workbench or the mysql client)
SOURCE campus_market.sql;
```

Or run the scripts in `sql/` in the order shown in the table. Start with `campus_market_schema.sql`.

The sample data is made up: the e-mail addresses use `example.edu`, and every password hash is a placeholder. The demo MySQL accounts in `campus_market_security.sql` use `IDENTIFIED BY RANDOM PASSWORD`, so the files contain no passwords.
