-- 05_views_indexes.sql
-- Views and indexes. Safe to run again.


-- View 1: each voter with their promoter and current status
-- (the outcome of their latest follow-up, or NOT_FOLLOWED_UP).
CREATE OR REPLACE VIEW v_voter_status AS
SELECT v.voter_id,
       v.full_name,
       v.major,
       v.promoter_id,
       p.first_name || ' ' || p.last_name AS promoter,
       coalesce((SELECT f.outcome
                 FROM follow_ups f
                 WHERE f.voter_id = v.voter_id
                 ORDER BY f.follow_up_date DESC
                 LIMIT 1), 'NOT_FOLLOWED_UP') AS status
FROM voters v
JOIN promoters p ON p.account_id = v.promoter_id;


-- View 2: promoter leaderboard.
CREATE OR REPLACE VIEW v_leaderboard AS
SELECT p.account_id AS promoter_id,
       p.first_name || ' ' || p.last_name AS promoter,
       count(s.voter_id) AS voters,
       count(CASE WHEN s.status = 'CONFIRMED' THEN 1 END) AS confirmed
FROM promoters p
LEFT JOIN v_voter_status s ON s.promoter_id = p.account_id
GROUP BY p.account_id, p.first_name, p.last_name;


-- View 3: money balance per currency (USD and LBP are never mixed).
CREATE OR REPLACE VIEW v_money_balance AS
SELECT currency, sum(amount) AS balance
FROM (SELECT currency, amount FROM sponsorships
      UNION ALL
      SELECT currency, -amount FROM expenses) AS movements
GROUP BY currency;


-- Using the views
SELECT * FROM v_voter_status WHERE status <> 'CONFIRMED' ORDER BY status, full_name;
SELECT * FROM v_leaderboard ORDER BY confirmed DESC, voters DESC;
SELECT * FROM v_money_balance;


-- Indexes
-- Primary keys and UNIQUE columns are indexed automatically. Foreign keys are not,
-- so these cover the lookups the app does most.

-- Composite: "latest follow-up of a voter" is computed for every voter on the dashboard.
-- voter_id finds the voter's rows and follow_up_date keeps them sorted, so no sort is needed.
CREATE INDEX IF NOT EXISTS ix_follow_ups_voter ON follow_ups (voter_id, follow_up_date);

-- A promoter's own voters list, and the leaderboard (grouping voters by promoter).
CREATE INDEX IF NOT EXISTS ix_voters_promoter ON voters (promoter_id);

-- Dashboard counts of voters added today / in the last 7 days (date range search).
CREATE INDEX IF NOT EXISTS ix_voters_created ON voters (created_at);

-- Equipment a promoter is responsible for (promoter home page).
CREATE INDEX IF NOT EXISTS ix_allocations_promoter ON equipment_allocations (promoter_id);

-- Promoters list on the admin page shows who reviewed each one.
CREATE INDEX IF NOT EXISTS ix_promoters_reviewed_by ON promoters (reviewed_by);

-- Check that an index is used (on a small table Postgres may still prefer a full scan).
EXPLAIN
SELECT outcome FROM follow_ups WHERE voter_id = 8 ORDER BY follow_up_date DESC LIMIT 1;
