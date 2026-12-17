-- 07_security.sql
-- User roles with GRANT / REVOKE, and an SQL injection example. Safe to run again.


-- Three group roles, and one login account in each.
-- (Roles belong to the whole server, so they are only created if they don't exist yet.)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'campaign_admin') THEN
        CREATE ROLE campaign_admin NOLOGIN;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'campaign_promoter') THEN
        CREATE ROLE campaign_promoter NOLOGIN;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'campaign_reporting') THEN
        CREATE ROLE campaign_reporting NOLOGIN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rana_admin') THEN
        CREATE ROLE rana_admin LOGIN PASSWORD 'Rana-Demo-Pass-1' IN ROLE campaign_admin;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'ali_promoter') THEN
        CREATE ROLE ali_promoter LOGIN PASSWORD 'Ali-Demo-Pass-1' IN ROLE campaign_promoter;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'nadia_analyst') THEN
        CREATE ROLE nadia_analyst LOGIN PASSWORD 'Nadia-Demo-Pass-1' IN ROLE campaign_reporting;
    END IF;
END $$;


-- Nobody gets anything by default.
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO campaign_admin, campaign_promoter, campaign_reporting;

-- Admins: read and change all data, but they can't drop or alter tables.
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO campaign_admin;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO campaign_admin;
-- The status log is a history: admins may add to it but not edit or delete it.
REVOKE UPDATE, DELETE ON promoter_status_log FROM campaign_admin;

-- Promoters: add and read voters and follow-ups, see the equipment.
-- No access to accounts (password hashes) or to money.
GRANT SELECT, INSERT ON voters, follow_ups TO campaign_promoter;
GRANT UPDATE (full_name, phone, year_of_study, major) ON voters TO campaign_promoter;  -- not promoter_id
GRANT SELECT ON equipment, equipment_allocations TO campaign_promoter;
GRANT USAGE ON SEQUENCE voters_voter_id_seq, follow_ups_follow_up_id_seq TO campaign_promoter;

-- Reporting: only the summary views, no names or phone numbers.
GRANT SELECT ON v_leaderboard, v_money_balance TO campaign_reporting;

-- A permission given by mistake, then taken back.
GRANT DELETE ON voters TO campaign_promoter;
REVOKE DELETE ON voters FROM campaign_promoter;

-- Check who can do what.
SELECT 'promoter reads voters' AS permission, has_table_privilege('campaign_promoter', 'voters', 'SELECT') AS allowed
UNION ALL
SELECT 'promoter deletes voters',              has_table_privilege('campaign_promoter', 'voters', 'DELETE')
UNION ALL
SELECT 'promoter reads accounts',              has_table_privilege('campaign_promoter', 'accounts', 'SELECT')
UNION ALL
SELECT 'promoter changes promoter_id',         has_column_privilege('campaign_promoter', 'voters', 'promoter_id', 'UPDATE')
UNION ALL
SELECT 'reporting reads money balance',        has_table_privilege('campaign_reporting', 'v_money_balance', 'SELECT')
UNION ALL
SELECT 'reporting reads voters',               has_table_privilege('campaign_reporting', 'voters', 'SELECT')
UNION ALL
SELECT 'admin deletes status log',             has_table_privilege('campaign_admin', 'promoter_status_log', 'DELETE');


-- SQL injection
-- Unsafe: the search text is pasted into the SQL string.
CREATE OR REPLACE FUNCTION find_voter_unsafe(name text)
RETURNS TABLE (full_name varchar, phone varchar) AS $$
BEGIN
    RETURN QUERY EXECUTE 'SELECT full_name, phone FROM voters WHERE full_name = ''' || name || '''';
END;
$$ LANGUAGE plpgsql;

-- Safe: the search text is passed as a parameter, so it is only ever treated as a value.
CREATE OR REPLACE FUNCTION find_voter(name text)
RETURNS TABLE (full_name varchar, phone varchar) AS $$
    SELECT v.full_name, v.phone FROM voters v WHERE v.full_name = name;
$$ LANGUAGE sql;

-- Normal search: both find Lynn.
SELECT * FROM find_voter_unsafe('Lynn Harb');
SELECT * FROM find_voter('Lynn Harb');

-- Attack: x' OR '1'='1
-- The unsafe query becomes  WHERE full_name = 'x' OR '1'='1'  and returns every voter.
SELECT * FROM find_voter_unsafe('x'' OR ''1''=''1');
SELECT * FROM find_voter('x'' OR ''1''=''1');          -- no rows

-- Attack: read another table through the search box.
SELECT * FROM find_voter_unsafe('x'' UNION SELECT email, account_type FROM accounts --');
SELECT * FROM find_voter('x'' UNION SELECT email, account_type FROM accounts --');  -- no rows

-- The unsafe version was only for the demo.
DROP FUNCTION find_voter_unsafe(text);

-- In the app, every query uses parameters, for example (AccountRepository.java):
--   @Query("select a from Account a where lower(a.email) = lower(:email)")
-- See demo/SqlInjectionDemo.java for the same comparison in Java.
