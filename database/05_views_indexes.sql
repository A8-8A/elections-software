-- =====================================================================================================
-- 05_views_indexes.sql  -  Views (4 + 1 updatable view WITH CHECK OPTION) and justified indexes
-- Run after 02_data.sql (re-runnable):  psql -d elections -f 05_views_indexes.sql
-- Each query is followed by the output it gives on the data of 02_data.sql.
-- =====================================================================================================
SET TIME ZONE 'Asia/Beirut';
SET client_min_messages = warning;

-- =====================================================================================================
-- PART A - VIEWS
-- =====================================================================================================

-- V1 v_voter_status: every voter with their promoter and CURRENT status (outcome of the latest
--    follow-up, or NOT_FOLLOWED_UP). This is what the admin "Votes" page lists, so the rule
--    "status = latest follow-up" is written once here instead of in every query.
CREATE OR REPLACE VIEW v_voter_status AS
SELECT v.voter_id,
       v.full_name,
       v.phone,
       v.year_of_study,
       v.major,
       v.promoter_id,
       p.first_name || ' ' || p.last_name           AS promoter,
       coalesce(last_f.outcome, 'NOT_FOLLOWED_UP')  AS current_status,
       last_f.follow_up_date                        AS last_contact,
       (SELECT count(*) FROM follow_ups c WHERE c.voter_id = v.voter_id) AS follow_ups
FROM voters v
JOIN promoters p ON p.account_id = v.promoter_id
LEFT JOIN LATERAL (SELECT f.outcome, f.follow_up_date
                   FROM follow_ups f
                   WHERE f.voter_id = v.voter_id
                   ORDER BY f.follow_up_date DESC, f.follow_up_id DESC
                   LIMIT 1) last_f ON true;

-- V2 v_promoter_leaderboard: one row per promoter, the numbers of the "Leaderboard" page.
CREATE OR REPLACE VIEW v_promoter_leaderboard AS
SELECT p.account_id                                                       AS promoter_id,
       p.first_name || ' ' || p.last_name                                 AS promoter,
       p.status,
       count(s.voter_id)                                                  AS voters_brought,
       count(*) FILTER (WHERE s.current_status = 'CONFIRMED')             AS confirmed,
       count(*) FILTER (WHERE s.current_status = 'DECLINED')              AS declined,
       count(*) FILTER (WHERE s.follow_ups > 1)                           AS followed_up_again,
       max(s.last_contact)                                                AS last_activity,
       rank() OVER (ORDER BY count(*) FILTER (WHERE s.current_status = 'CONFIRMED') DESC,
                             count(s.voter_id) DESC)                      AS rank
FROM promoters p
LEFT JOIN v_voter_status s ON s.promoter_id = p.account_id
GROUP BY p.account_id, p.first_name, p.last_name, p.status;

-- V3 v_money_balance: received / spent / balance per currency (never converted between USD and LBP).
CREATE OR REPLACE VIEW v_money_balance AS
SELECT c.currency,
       coalesce((SELECT sum(amount) FROM sponsorships s WHERE s.currency = c.currency), 0) AS received,
       coalesce((SELECT sum(amount) FROM expenses e     WHERE e.currency = c.currency), 0) AS spent,
       coalesce((SELECT sum(amount) FROM sponsorships s WHERE s.currency = c.currency), 0)
     - coalesce((SELECT sum(amount) FROM expenses e     WHERE e.currency = c.currency), 0) AS balance
FROM (VALUES ('USD'), ('LBP')) AS c(currency);

-- V4 v_equipment_status: each item with its status RIGHT NOW (AVAILABLE, CHECKED_OUT, OVERDUE),
--    who holds it, and its next future booking. Depends on now(): the output below was taken on
--    2026-12-17; the overdue megaphone stays overdue until it is returned.
CREATE OR REPLACE VIEW v_equipment_status AS
SELECT e.equipment_id,
       e.name,
       e.ownership_type,
       e.condition,
       CASE WHEN cur.allocation_id IS NULL                 THEN 'AVAILABLE'
            WHEN cur.expected_return_at < now()            THEN 'OVERDUE'
            ELSE 'CHECKED_OUT' END                          AS status,
       hp.first_name || ' ' || hp.last_name                AS held_by,
       nxt.checkout_at::date                               AS next_booking
FROM equipment e
LEFT JOIN LATERAL (SELECT a.* FROM equipment_allocations a
                   WHERE a.equipment_id = e.equipment_id AND a.returned_at IS NULL AND a.checkout_at <= now()
                   ORDER BY a.checkout_at DESC LIMIT 1) cur ON true
LEFT JOIN promoters hp ON hp.account_id = cur.promoter_id
LEFT JOIN LATERAL (SELECT a.checkout_at FROM equipment_allocations a
                   WHERE a.equipment_id = e.equipment_id AND a.returned_at IS NULL AND a.checkout_at > now()
                   ORDER BY a.checkout_at LIMIT 1) nxt ON true;

-- V5 v_active_promoters: an UPDATABLE view (one table, no aggregates) WITH CHECK OPTION, so a row
--    can't be changed through it into a row the view would no longer show.
CREATE OR REPLACE VIEW v_active_promoters AS
SELECT account_id, first_name, last_name, phone, status
FROM promoters
WHERE status = 'APPROVED'
WITH CHECK OPTION;

-- ---------- Using the views -------------------------------------------------------------------------
-- A1 Voters of Lea Abi Nader with their current status.
SELECT voter_id, full_name, major, current_status, last_contact::date, follow_ups
FROM v_voter_status WHERE promoter = 'Lea Abi Nader' ORDER BY voter_id;
-- Expected output:
--  voter_id |   full_name   |          major           | current_status | last_contact | follow_ups
-- ----------+---------------+--------------------------+----------------+--------------+------------
--         7 | Georges Karam | Mechatronics Engineering | CONFIRMED      | 2026-11-05   |          2
--         8 | Lynn Harb     | Computer Engineering     | CONFIRMED      | 2026-10-25   |          2
--         9 | Ahmad Kassem  | Petroleum Engineering    | CONFIRMED      | 2026-10-05   |          1
--        10 | Joelle Rizk   | computer engineering     | NO_ANSWER      | 2026-11-14   |          2
--        11 | Bilal Hammoud | Civil Engineering        | UNDECIDED      | 2026-10-12   |          1
-- (5 rows)
-- (end of expected output)

-- A2 The leaderboard (top 5).
SELECT rank, promoter, voters_brought, confirmed, declined, followed_up_again, last_activity::date
FROM v_promoter_leaderboard ORDER BY rank, promoter LIMIT 5;
-- Expected output:
--  rank |   promoter    | voters_brought | confirmed | declined | followed_up_again | last_activity
-- ------+---------------+----------------+-----------+----------+-------------------+---------------
--     1 | Ali Hamdan    |              6 |         4 |        1 |                 4 | 2026-11-12
--     2 | Lea Abi Nader |              5 |         3 |        0 |                 3 | 2026-11-14
--     3 | Nour El Hajj  |              4 |         3 |        0 |                 2 | 2026-11-03
--     4 | Omar Itani    |              4 |         2 |        1 |                 2 | 2026-11-01
--     5 | Jad Fakhoury  |              3 |         2 |        0 |                 1 | 2026-11-08
-- (5 rows)
-- (end of expected output)

-- A3 Money per currency.
SELECT * FROM v_money_balance;
-- Expected output:
--  currency |  received   |   spent    |   balance
-- ----------+-------------+------------+-------------
--  USD      |     1610.00 |     967.00 |      643.00
--  LBP      | 16200000.00 | 5400000.00 | 10800000.00
-- (2 rows)
-- (end of expected output)

-- A4 Equipment status.
SELECT * FROM v_equipment_status ORDER BY equipment_id;
-- Expected output:
--  equipment_id |            name             | ownership_type | condition |  status   |   held_by    | next_booking
-- --------------+-----------------------------+----------------+-----------+-----------+--------------+--------------
--             1 | JBL PartyBox 310 speaker    | OWNED          | GOOD      | AVAILABLE | NULL         | NULL
--             2 | Epson EcoTank L3250 printer | OWNED          | GOOD      | AVAILABLE | NULL         | NULL
--             3 | Pop-up canopy tent 3x3 m    | BORROWED       | FAIR      | AVAILABLE | NULL         | 2027-02-15
--             4 | Folding table 180 cm        | BORROWED       | GOOD      | AVAILABLE | NULL         | NULL
--             5 | Wireless microphone set     | RENTED         | NEW       | AVAILABLE | NULL         | NULL
--             6 | Dell Latitude 5440 laptop   | BORROWED       | GOOD      | AVAILABLE | NULL         | NULL
--             7 | Roll-up banner stand        | OWNED          | DAMAGED   | AVAILABLE | NULL         | NULL
--             8 | Megaphone 25 W              | OWNED          | NEW       | OVERDUE   | Jad Fakhoury | NULL
-- (8 rows)
-- (end of expected output)

-- A5 Updating THROUGH a view: a change that keeps the row inside the view is accepted
--    (here the phone is rewritten in its usual format; the row stays APPROVED) ...
UPDATE v_active_promoters SET phone = '03 667 091' WHERE account_id = 11
RETURNING account_id, first_name, last_name, phone, status;
-- Expected output:
--  account_id | first_name | last_name |   phone    |  status
-- ------------+------------+-----------+------------+----------
--          11 | Yara       | Chamoun   | 03 667 091 | APPROVED
-- (1 row)
-- (end of expected output)

-- A6 ... but revoking through it is refused by WITH CHECK OPTION (the row would leave the view).
UPDATE v_active_promoters SET status = 'REJECTED' WHERE account_id = 11;
-- Expected output:
-- ERROR:  new row violates check option for view "v_active_promoters"
-- DETAIL:  Failing row contains (11, PROMOTER, Yara, Chamoun, 03 667 091, 3667091, REJECTED, 1, 2026-10-02 08:50:00+03).
-- (end of expected output)

-- =====================================================================================================
-- PART B - INDEXES (each one is justified by a query the application runs)
-- PostgreSQL already indexes every PRIMARY KEY and UNIQUE constraint automatically (e.g. uq_voters_phone
-- serves the "already approached?" check, ux_accounts_email serves sign-in). The indexes below are the
-- extra ones. PostgreSQL does NOT index foreign keys by itself.
-- =====================================================================================================
DROP INDEX IF EXISTS ix_voters_promoter, ix_voters_created, ix_voters_major_key, ix_follow_ups_voter,
                     ix_promoters_reviewed_by, ix_equipment_lender, ix_sponsorships_sponsor,
                     ix_sponsorships_equipment, ix_allocations_promoter, ix_allocations_open,
                     ix_expenses_equipment, ix_expenses_currency_date;

-- I1 COMPOSITE (voter_id, follow_up_date): "current status = latest follow-up of a voter" is computed for
--    every voter on every dashboard refresh (v_voter_status, S2, S10). The index finds the voter's
--    follow-ups by voter_id and already has them sorted by date, so the latest one is read directly,
--    without sorting. Column order matters: voter_id (equality) first, date (order) second.
CREATE INDEX ix_follow_ups_voter ON follow_ups (voter_id, follow_up_date);

-- I2 voters(promoter_id): foreign key used by the promoter's "my voters" page, the leaderboard
--    (GROUP BY promoter) and by the ON DELETE RESTRICT check when a promoter is deleted.
CREATE INDEX ix_voters_promoter ON voters (promoter_id);

-- I3 voters(created_at): the dashboard counts "today" and "last 7 days" and draws a daily timeline:
--    range conditions on created_at, served by a B-tree range scan.
CREATE INDEX ix_voters_created ON voters (created_at);

-- I4 EXPRESSION index on lower(btrim(major)): statistics and the major filter group/compare majors
--    case- and space-insensitively; an index on plain "major" could not be used for lower(btrim(major)).
CREATE INDEX ix_voters_major_key ON voters (lower(btrim(major)));

-- I5 PARTIAL index on open check-outs: equipment status only ever looks at allocations that are not
--    returned yet (returned_at IS NULL), a small fraction of all rows once the campaign has run a while.
CREATE INDEX ix_allocations_open ON equipment_allocations (equipment_id, checkout_at) WHERE returned_at IS NULL;

-- I6 COMPOSITE (currency, spent_on): the expenses page shows balances per currency and lists expenses
--    of a currency by date.
CREATE INDEX ix_expenses_currency_date ON expenses (currency, spent_on);

-- I7 The remaining foreign keys, indexed for joins and for the RESTRICT / SET NULL / CASCADE checks.
CREATE INDEX ix_promoters_reviewed_by  ON promoters (reviewed_by);
CREATE INDEX ix_equipment_lender       ON equipment (lent_by_sponsor_id);
CREATE INDEX ix_sponsorships_sponsor   ON sponsorships (sponsor_id);
CREATE INDEX ix_sponsorships_equipment ON sponsorships (equipment_id);
CREATE INDEX ix_allocations_promoter   ON equipment_allocations (promoter_id);
CREATE INDEX ix_expenses_equipment     ON expenses (equipment_id);

ANALYZE;

-- ---------- Showing that the indexes are used ------------------------------------------------------
-- With only ~30 rows a sequential scan is cheaper, so the planner would (correctly) ignore the indexes.
-- enable_seqscan = off tells it to avoid sequential scans when it can, which shows the plan it would
-- choose on a large table.
SET enable_seqscan = off;

-- B1 Latest follow-up of one voter: Index Scan Backward on the composite index, no Sort node.
EXPLAIN (COSTS OFF)
SELECT outcome FROM follow_ups WHERE voter_id = 8 ORDER BY follow_up_date DESC LIMIT 1;
-- Expected output:
--                             QUERY PLAN
-- -------------------------------------------------------------------
--  Limit
--    ->  Index Scan Backward using ix_follow_ups_voter on follow_ups
--          Index Cond: (voter_id = 8)
-- (3 rows)
-- (end of expected output)

-- B2 Voters recorded in the last 7 days of the campaign: range scan on ix_voters_created.
EXPLAIN (COSTS OFF)
SELECT count(*) FROM voters WHERE created_at >= '2026-10-19' AND created_at < '2026-10-26';
-- Expected output:
--                                                                            QUERY PLAN
-- ----------------------------------------------------------------------------------------------------------------------------------------------------------------
--  Aggregate
--    ->  Index Only Scan using ix_voters_created on voters
--          Index Cond: ((created_at >= '2026-10-19 00:00:00+03'::timestamp with time zone) AND (created_at < '2026-10-26 00:00:00+02'::timestamp with time zone))
-- (3 rows)
-- (end of expected output)

-- B3 Filter by major, any spelling: uses the expression index.
EXPLAIN (COSTS OFF)
SELECT full_name FROM voters WHERE lower(btrim(major)) = 'computer engineering';
-- Expected output:
--                                  QUERY PLAN
-- ----------------------------------------------------------------------------
--  Index Scan using ix_voters_major_key on voters
--    Index Cond: (lower(btrim((major)::text)) = 'computer engineering'::text)
-- (2 rows)
-- (end of expected output)

-- B4 Items checked out and not returned: uses the partial index.
EXPLAIN (COSTS OFF)
SELECT equipment_id FROM equipment_allocations WHERE returned_at IS NULL AND equipment_id = 8;
-- Expected output:
--                              QUERY PLAN
-- --------------------------------------------------------------------
--  Index Only Scan using ix_allocations_open on equipment_allocations
--    Index Cond: (equipment_id = 8)
-- (2 rows)
-- (end of expected output)

RESET enable_seqscan;

-- B5 All indexes on the application's tables.
SELECT tablename, indexname
FROM pg_indexes
WHERE schemaname = 'public'
ORDER BY tablename, indexname;
-- Expected output:
--        tablename       |         indexname
-- -----------------------+----------------------------
--  accounts              | accounts_pkey
--  accounts              | uq_accounts_id_type
--  accounts              | ux_accounts_email
--  admins                | admins_pkey
--  equipment             | equipment_pkey
--  equipment             | ix_equipment_lender
--  equipment_allocations | equipment_allocations_pkey
--  equipment_allocations | ex_allocations_no_overlap
--  equipment_allocations | ix_allocations_open
--  equipment_allocations | ix_allocations_promoter
--  expenses              | expenses_pkey
--  expenses              | ix_expenses_currency_date
--  expenses              | ix_expenses_equipment
--  follow_ups            | follow_ups_pkey
--  follow_ups            | ix_follow_ups_voter
--  promoters             | ix_promoters_reviewed_by
--  promoters             | promoters_pkey
--  promoters             | ux_promoters_phone_active
--  sponsors              | sponsors_pkey
--  sponsors              | ux_sponsors_email
--  sponsors              | ux_sponsors_phone
--  sponsorships          | ix_sponsorships_equipment
--  sponsorships          | ix_sponsorships_sponsor
--  sponsorships          | sponsorships_pkey
--  voters                | ix_voters_created
--  voters                | ix_voters_major_key
--  voters                | ix_voters_promoter
--  voters                | uq_voters_phone
--  voters                | voters_pkey
-- (29 rows)
-- (end of expected output)
