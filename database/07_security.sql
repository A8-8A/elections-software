-- =====================================================================================================
-- 07_security.sql  -  Accounts and privileges (GRANT / REVOKE) and SQL injection
--   PART A  Roles: one group role per kind of user + login accounts that are members of them
--   PART B  GRANT / REVOKE: least privilege, column-level privileges, tested with SET ROLE
--   PART C  SQL injection: a VULNERABLE (concatenated) query vs. PARAMETERIZED ones
-- Run last, as the database owner (re-runnable):  psql -d elections -f 07_security.sql
-- Roles belong to the whole PostgreSQL server; this script drops and recreates its own.
-- The passwords are demo values: change them before using these accounts anywhere real.
-- =====================================================================================================
SET TIME ZONE 'Asia/Beirut';
SET client_min_messages = warning;

-- ---------- Clean up the roles of a previous run ---------------------------------------------------
DO $$
DECLARE r text;
BEGIN
    FOREACH r IN ARRAY ARRAY['elections_backend', 'rana_admin', 'ali_promoter', 'nadia_analyst',
                             'elections_admin', 'elections_promoter', 'elections_reporting'] LOOP
        IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
            EXECUTE format('DROP OWNED BY %I', r);        -- removes its privileges in this database
            BEGIN
                EXECUTE format('DROP ROLE %I', r);
            EXCEPTION WHEN dependent_objects_still_exist THEN
                NULL;   -- still used by ANOTHER database on this server: keep it, it is reused below
            END;
        END IF;
    END LOOP;
END $$;
RESET client_min_messages;

-- =====================================================================================================
-- PART A - ROLES
--   Group roles (NOLOGIN) hold the privileges; people and programs get LOGIN roles that are members.
--   To change what every promoter may do, change one role instead of every account.
-- =====================================================================================================
-- (CREATE ROLE only when missing: a role kept by the clean-up above because another database uses it is
--  reused, and its password and memberships are set again.)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'elections_admin') THEN
        CREATE ROLE elections_admin NOLOGIN;      -- campaign admins: read/write all data, no schema changes
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'elections_promoter') THEN
        CREATE ROLE elections_promoter NOLOGIN;   -- promoters: record voters and follow-ups, see equipment
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'elections_reporting') THEN
        CREATE ROLE elections_reporting NOLOGIN;  -- analysts / dashboards: read-only, no personal data
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'elections_backend') THEN
        CREATE ROLE elections_backend LOGIN;      -- the Spring Boot app
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rana_admin') THEN
        CREATE ROLE rana_admin LOGIN;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'ali_promoter') THEN
        CREATE ROLE ali_promoter LOGIN;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'nadia_analyst') THEN
        CREATE ROLE nadia_analyst LOGIN;
    END IF;
END $$;

ALTER ROLE elections_backend PASSWORD 'Backend-Demo-Pass-1';
ALTER ROLE rana_admin        PASSWORD 'Rana-Demo-Pass-1';
ALTER ROLE ali_promoter      PASSWORD 'Ali-Demo-Pass-1';
ALTER ROLE nadia_analyst     PASSWORD 'Nadia-Demo-Pass-1' CONNECTION LIMIT 2 VALID UNTIL '2027-06-30';

-- Membership: each login role gets the privileges of its group role.
SET client_min_messages = warning;               -- (no notice when a membership already exists)
GRANT elections_admin     TO elections_backend, rana_admin;
GRANT elections_promoter  TO ali_promoter;
GRANT elections_reporting TO nadia_analyst;

-- Lets the user running this script switch to the group roles for the tests below (SET ROLE).
GRANT elections_admin, elections_promoter, elections_reporting TO CURRENT_USER;
RESET client_min_messages;

SELECT r.rolname AS login_role, m.rolname AS member_of, r.rolcanlogin AS can_login, r.rolconnlimit AS conn_limit
FROM pg_roles r
JOIN pg_auth_members am ON am.member = r.oid
JOIN pg_roles m ON m.oid = am.roleid
WHERE r.rolname IN ('elections_backend', 'rana_admin', 'ali_promoter', 'nadia_analyst')
ORDER BY member_of, login_role;
-- Expected output:
--     login_role     |      member_of      | can_login | conn_limit
-- -------------------+---------------------+-----------+------------
--  elections_backend | elections_admin     | t         |         -1
--  rana_admin        | elections_admin     | t         |         -1
--  ali_promoter      | elections_promoter  | t         |         -1
--  nadia_analyst     | elections_reporting | t         |          2
-- (4 rows)
-- (end of expected output)

-- =====================================================================================================
-- PART B - GRANT / REVOKE (least privilege)
-- =====================================================================================================

-- B0 Start from nothing: by default PUBLIC (every role) can run every function and, before PostgreSQL 15,
--    create tables in schema public. Take that away, then grant only what each role needs.
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL TABLES     IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL FUNCTIONS  IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL PROCEDURES IN SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO elections_admin, elections_promoter, elections_reporting;

-- B1 ADMIN: read and change all data, use the sequences, call the functions and procedures.
--    No DDL: only the owner may ALTER or DROP tables.
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES    IN SCHEMA public TO elections_admin;
GRANT USAGE, SELECT                  ON ALL SEQUENCES IN SCHEMA public TO elections_admin;
GRANT EXECUTE ON ALL FUNCTIONS  IN SCHEMA public TO elections_admin;
GRANT EXECUTE ON ALL PROCEDURES IN SCHEMA public TO elections_admin;

-- B2 REVOKE: the audit log must be append-only, even for admins (nobody may hide a revoke).
REVOKE UPDATE, DELETE ON promoter_status_log FROM elections_admin;

-- B3 PROMOTER: add and read voters and follow-ups, correct a voter's details, see equipment.
--    No DELETE, nothing about money, sponsors or accounts (password hashes!).
GRANT SELECT, INSERT ON voters, follow_ups TO elections_promoter;
GRANT UPDATE (full_name, phone, year_of_study, major) ON voters TO elections_promoter;   -- column-level:
                                                                      -- NOT promoter_id, NOT created_at
GRANT SELECT (account_id, first_name, last_name, status) ON promoters TO elections_promoter; -- no phones
GRANT SELECT ON equipment, equipment_allocations, v_voter_status TO elections_promoter;
GRANT USAGE ON SEQUENCE voters_voter_id_seq, follow_ups_follow_up_id_seq TO elections_promoter;
GRANT EXECUTE ON FUNCTION normalize_phone(text, text), voter_status(bigint) TO elections_promoter;

-- B4 REPORTING: aggregated views, and only the non-personal columns of voters (no names, no phones).
GRANT SELECT ON v_promoter_leaderboard, v_money_balance, v_equipment_status TO elections_reporting;
GRANT SELECT (voter_id, year_of_study, major, source, created_at, promoter_id) ON voters TO elections_reporting;

-- B5 A privilege granted by mistake and taken back: GRANT, check, REVOKE, check.
GRANT DELETE ON voters TO elections_promoter;
SELECT has_table_privilege('elections_promoter', 'voters', 'DELETE') AS promoter_can_delete_voters;
-- Expected output:
--  promoter_can_delete_voters
-- ----------------------------
--  t
-- (1 row)
-- (end of expected output)
REVOKE DELETE ON voters FROM elections_promoter;
SELECT has_table_privilege('elections_promoter', 'voters', 'DELETE') AS promoter_can_delete_voters;
-- Expected output:
--  promoter_can_delete_voters
-- ----------------------------
--  f
-- (1 row)
-- (end of expected output)

-- B6 Summary of table privileges per group role.
SELECT grantee, table_name, string_agg(privilege_type, ', ' ORDER BY privilege_type) AS privileges
FROM information_schema.role_table_grants
WHERE grantee IN ('elections_promoter', 'elections_reporting')
GROUP BY grantee, table_name
ORDER BY grantee, table_name;
-- Expected output:
--        grantee       |       table_name       |   privileges
-- ---------------------+------------------------+----------------
--  elections_promoter  | equipment              | SELECT
--  elections_promoter  | equipment_allocations  | SELECT
--  elections_promoter  | follow_ups             | INSERT, SELECT
--  elections_promoter  | v_voter_status         | SELECT
--  elections_promoter  | voters                 | INSERT, SELECT
--  elections_reporting | v_equipment_status     | SELECT
--  elections_reporting | v_money_balance        | SELECT
--  elections_reporting | v_promoter_leaderboard | SELECT
-- (8 rows)
-- (end of expected output)

SELECT grantee, table_name, string_agg(column_name || ':' || privilege_type, ', ' ORDER BY column_name, privilege_type) AS column_privileges
FROM information_schema.column_privileges
WHERE grantee IN ('elections_promoter', 'elections_reporting')
  AND (grantee, table_name) NOT IN (SELECT grantee, table_name FROM information_schema.role_table_grants
                                    WHERE grantee IN ('elections_promoter', 'elections_reporting')
                                      AND privilege_type = 'SELECT')
GROUP BY grantee, table_name
ORDER BY grantee, table_name;
-- Expected output:
--        grantee       | table_name |                                             column_privileges
-- ---------------------+------------+-----------------------------------------------------------------------------------------------------------
--  elections_promoter  | promoters  | account_id:SELECT, first_name:SELECT, last_name:SELECT, status:SELECT
--  elections_reporting | voters     | created_at:SELECT, major:SELECT, promoter_id:SELECT, source:SELECT, voter_id:SELECT, year_of_study:SELECT
-- (2 rows)
-- (end of expected output)

-- ---------- Testing the privileges: act as each role with SET ROLE ----------------------------------

-- B7 As a PROMOTER ------------------------------------------------------------------------------------
SET ROLE elections_promoter;
SELECT current_user, count(*) AS voters_visible FROM voters;
-- Expected output:
--     current_user    | voters_visible
-- --------------------+----------------
--  elections_promoter |             30
-- (1 row)
-- (end of expected output)
SELECT email, password_hash FROM accounts;                     -- refused: no access to accounts
-- Expected output:
-- ERROR:  permission denied for table accounts
-- (end of expected output)
SELECT sum(amount) FROM expenses;                              -- refused: no access to money
-- Expected output:
-- ERROR:  permission denied for table expenses
-- (end of expected output)
SELECT first_name, phone FROM promoters WHERE account_id = 4;  -- refused: phone column not granted
-- Expected output:
-- ERROR:  permission denied for table promoters
-- (end of expected output)
DELETE FROM voters WHERE voter_id = 1;                         -- refused: no DELETE
-- Expected output:
-- ERROR:  permission denied for table voters
-- (end of expected output)
UPDATE voters SET promoter_id = 4 WHERE voter_id = 8;          -- refused: may not steal another's voter
-- Expected output:
-- ERROR:  permission denied for table voters
-- (end of expected output)
BEGIN;                                                         -- allowed actions (rolled back after)
UPDATE voters SET major = 'Computer Engineering' WHERE voter_id = 10 RETURNING voter_id, full_name, major;
-- Expected output:
--  voter_id |  full_name  |        major
-- ----------+-------------+----------------------
--        10 | Joelle Rizk | Computer Engineering
-- (1 row)
-- (end of expected output)
INSERT INTO voters (full_name, phone, phone_normalized, year_of_study, major, promoter_id)
VALUES ('Rayan Ghosn', '03 999 111', '-', 'FIRST', 'Civil Engineering', 4)
RETURNING full_name, phone_normalized;                         -- the trigger fills phone_normalized
-- Expected output:
--   full_name  | phone_normalized
-- -------------+------------------
--  Rayan Ghosn | 3999111
-- (1 row)
-- (end of expected output)
ROLLBACK;
RESET ROLE;

-- B8 As REPORTING ---------------------------------------------------------------------------------------
SET ROLE elections_reporting;
SELECT * FROM v_money_balance;
-- Expected output:
--  currency |  received   |   spent    |   balance
-- ----------+-------------+------------+-------------
--  USD      |     1610.00 |     967.00 |      643.00
--  LBP      | 16200000.00 | 5400000.00 | 10800000.00
-- (2 rows)
-- (end of expected output)
SELECT year_of_study, count(*) FROM voters GROUP BY year_of_study ORDER BY year_of_study;  -- allowed columns
-- Expected output:
--  year_of_study | count
-- ---------------+-------
--  FIFTH         |     3
--  FIRST         |     6
--  FOURTH        |     5
--  SECOND        |     8
--  THIRD         |     6
--  UNKNOWN       |     2
-- (6 rows)
-- (end of expected output)
SELECT full_name, phone FROM voters LIMIT 1;                   -- refused: personal data
-- Expected output:
-- ERROR:  permission denied for table voters
-- (end of expected output)
UPDATE voters SET major = NULL WHERE voter_id = 1;             -- refused: read-only
-- Expected output:
-- ERROR:  permission denied for table voters
-- (end of expected output)
RESET ROLE;

-- B9 As ADMIN -------------------------------------------------------------------------------------------
SET ROLE elections_admin;
SELECT count(*) AS accounts_visible FROM accounts;
-- Expected output:
--  accounts_visible
-- ------------------
--                13
-- (1 row)
-- (end of expected output)
DELETE FROM promoter_status_log;                               -- refused: REVOKEd in B2 (append-only log)
-- Expected output:
-- ERROR:  permission denied for table promoter_status_log
-- (end of expected output)
DROP TABLE expenses;                                           -- refused: only the owner changes the schema
-- Expected output:
-- ERROR:  must be owner of table expenses
-- (end of expected output)
RESET ROLE;

-- =====================================================================================================
-- PART C - SQL INJECTION
--   Injection happens when user input is CONCATENATED into the SQL text: the input can then close the
--   string literal and add SQL of its own. The fix is a PARAMETERIZED query: the SQL text is fixed and
--   the input is sent separately as a value, so it can never be read as SQL.
-- =====================================================================================================

-- C1 VULNERABLE: builds the query by concatenating the search text (DO NOT DO THIS).
CREATE OR REPLACE FUNCTION search_voters_unsafe(p_name text)
RETURNS TABLE (full_name text, phone text) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY EXECUTE
        'SELECT full_name::text, phone::text FROM voters WHERE full_name = ''' || p_name || '''';
END $$;

-- C2 SAFE: the same search, parameterized. $1 is bound to p_name as a VALUE (EXECUTE ... USING).
--    (A plain SQL function, "WHERE full_name = p_name", is just as safe: there is no SQL text to build.)
CREATE OR REPLACE FUNCTION search_voters(p_name text)
RETURNS TABLE (full_name text, phone text) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY EXECUTE
        'SELECT full_name::text, phone::text FROM voters WHERE full_name = $1' USING p_name;
END $$;

-- C3 Normal use: both give the same answer.
SELECT 'unsafe' AS version, * FROM search_voters_unsafe('Lynn Harb')
UNION ALL
SELECT 'safe', * FROM search_voters('Lynn Harb');
-- Expected output:
--  version | full_name |   phone
-- ---------+-----------+------------
--  unsafe  | Lynn Harb | 71 610 228
--  safe    | Lynn Harb | 71 610 228
-- (2 rows)
-- (end of expected output)

-- C4 Attack 1, "always true":  x' OR '1'='1
--    Unsafe SQL becomes: ... WHERE full_name = 'x' OR '1'='1'   -> every voter and phone number leaks.
SELECT 'unsafe' AS version, count(*) AS rows_returned FROM search_voters_unsafe('x'' OR ''1''=''1')
UNION ALL
SELECT 'safe', count(*) FROM search_voters('x'' OR ''1''=''1');   -- looks for a voter literally named so
-- Expected output:
--  version | rows_returned
-- ---------+---------------
--  unsafe  |            30
--  safe    |             0
-- (2 rows)
-- (end of expected output)

-- C5 Attack 2, UNION:  x' UNION SELECT email, account_type FROM accounts --
--    The unsafe search now returns data from a DIFFERENT table: every login email and its role.
SELECT * FROM search_voters_unsafe('x'' UNION SELECT email, account_type FROM accounts --') ORDER BY 2, 1;
-- Expected output:
--         full_name         |  phone
-- --------------------------+----------
--  karim.haddad@campaign.lb | ADMIN
--  maya.saab@campaign.lb    | ADMIN
--  rana.khoury@campaign.lb  | ADMIN
--  ali.hamdan@lau.edu       | PROMOTER
--  elie.nassar@lau.edu      | PROMOTER
--  hadi.sleiman@lau.edu     | PROMOTER
--  jad.fakhoury@lau.edu     | PROMOTER
--  lea.abinader@lau.edu     | PROMOTER
--  nour.elhajj@lau.edu      | PROMOTER
--  omar.itani@lau.edu       | PROMOTER
--  sara.mansour@lau.edu     | PROMOTER
--  tala.barakat@lau.edu     | PROMOTER
--  yara.chamoun@lau.edu     | PROMOTER
-- (13 rows)
-- (end of expected output)
SELECT count(*) AS rows_returned FROM search_voters('x'' UNION SELECT email, account_type FROM accounts --');
-- Expected output:
--  rows_returned
-- ---------------
--              0
-- (1 row)
-- (end of expected output)

-- C6 Least privilege limits the damage: the same UNION attack run by a promoter fails, because the
--    promoter role may not read accounts at all (defense in depth; the real fix is still C2).
GRANT EXECUTE ON FUNCTION search_voters_unsafe(text) TO elections_promoter;
SET ROLE elections_promoter;
SELECT * FROM search_voters_unsafe('x'' UNION SELECT email, account_type FROM accounts --');
-- Expected output:
-- ERROR:  permission denied for table accounts
-- CONTEXT:  SQL statement "SELECT full_name::text, phone::text FROM voters WHERE full_name = 'x' UNION SELECT email, account_type FROM accounts --'"
-- PL/pgSQL function search_voters_unsafe(text) line 3 at RETURN QUERY
-- (end of expected output)
RESET ROLE;

-- C7 Prepared statement: what JDBC's PreparedStatement (used by the app through JPA) does. The query
--    is parsed once with a placeholder; the attack string is only ever a value.
PREPARE find_voter(text) AS SELECT full_name, phone FROM voters WHERE full_name = $1;
EXECUTE find_voter('Lynn Harb');
-- Expected output:
--  full_name |   phone
-- -----------+------------
--  Lynn Harb | 71 610 228
-- (1 row)
-- (end of expected output)
EXECUTE find_voter('x'' OR ''1''=''1');
-- Expected output:
--  full_name | phone
-- -----------+-------
-- (0 rows)
-- (end of expected output)
DEALLOCATE find_voter;

-- C8 The same in the application (Java). VULNERABLE (never used in this project):
--        String sql = "SELECT * FROM accounts WHERE email = '" + email + "'";
--        ResultSet rs = connection.createStatement().executeQuery(sql);
--    PARAMETERIZED, as the app does it (backend/.../account/AccountRepository.java):
--        @Query("select a from Account a where lower(a.email) = lower(:email)")
--        Optional<Account> findByEmailIgnoreCase(String email);
--    Spring Data JPA sends :email as a bound parameter of a PreparedStatement. Every query in the
--    backend is either a derived repository method or a @Query with named parameters: there is no SQL
--    built by string concatenation anywhere in the code.
--    Live Java version of this whole part: database/demo/SqlInjectionDemo.java (see the README).

-- C9 Remove the vulnerable demo function, so the delivered database contains no concatenated SQL.
DROP FUNCTION search_voters_unsafe(text);
SELECT proname AS remaining_search_functions FROM pg_proc WHERE proname LIKE 'search_voters%' ORDER BY 1;
-- Expected output:
--  remaining_search_functions
-- ----------------------------
--  search_voters
-- (1 row)
-- (end of expected output)
