-- =====================================================================================================
-- 06_triggers_functions_procedures_transactions.sql
--   PART A  3 functions      normalize_phone, voter_status, currency_balance
--   PART B  3 triggers       phone normalization, follow-up rules, promoter status audit log
--   PART C  2 procedures     reassign_voters, checkout_equipment
--   PART D  Transactions     ACID explained, COMMIT example, ROLLBACK examples, SAVEPOINT
-- Run after 05_views_indexes.sql (re-runnable):
--   psql -d elections -f 06_triggers_functions_procedures_transactions.sql
-- Every demo that changes data is either rolled back or undone in PART E, so the sample data stays
-- exactly as 02_data.sql left it and the expected outputs of the other scripts stay valid.
-- =====================================================================================================
SET TIME ZONE 'Asia/Beirut';
SET client_min_messages = warning;
DROP PROCEDURE IF EXISTS reassign_voters(bigint, bigint, bigint), checkout_equipment(bigint, bigint, timestamptz, timestamptz, bigint);
DROP TABLE IF EXISTS promoter_status_log;
RESET client_min_messages;

-- =====================================================================================================
-- PART A - FUNCTIONS (return a value; usable inside SELECT)
-- =====================================================================================================

-- F1 normalize_phone: the app's duplicate rule, in SQL. Arabic/Persian digits -> ASCII, keep digits,
--    drop a leading 00, drop the country code, drop leading zeros. IMMUTABLE (same input -> same output),
--    so it can be used in indexes and by the trigger below.
CREATE OR REPLACE FUNCTION normalize_phone(p_phone text, p_country text DEFAULT '961')
RETURNS text LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE
    d text;
BEGIN
    IF p_phone IS NULL THEN
        RETURN NULL;
    END IF;
    d := regexp_replace(translate(p_phone, '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹', '01234567890123456789'), '[^0-9]', '', 'g');
    IF d LIKE '00%' THEN
        d := substr(d, 3);
    END IF;
    IF p_country <> '' AND d LIKE p_country || '%' AND length(d) - length(p_country) >= 6 THEN
        d := substr(d, length(p_country) + 1);
    END IF;
    RETURN ltrim(d, '0');
END $$;

-- F2 voter_status: a voter's current status = outcome of their latest follow-up.
CREATE OR REPLACE FUNCTION voter_status(p_voter_id bigint)
RETURNS text LANGUAGE sql STABLE AS $$
    SELECT coalesce((SELECT outcome FROM follow_ups
                     WHERE voter_id = p_voter_id
                     ORDER BY follow_up_date DESC, follow_up_id DESC
                     LIMIT 1), 'NOT_FOLLOWED_UP')
$$;

-- F3 currency_balance: money received minus money spent, in one currency (USD or LBP).
CREATE OR REPLACE FUNCTION currency_balance(p_currency text)
RETURNS numeric LANGUAGE plpgsql STABLE AS $$
BEGIN
    IF p_currency NOT IN ('USD', 'LBP') THEN
        RAISE EXCEPTION 'Unknown currency %, use USD or LBP', p_currency;
    END IF;
    RETURN coalesce((SELECT sum(amount) FROM sponsorships WHERE currency = p_currency), 0)
         - coalesce((SELECT sum(amount) FROM expenses     WHERE currency = p_currency), 0);
END $$;

-- ---------- Using the functions ----------------------------------------------------------------------
-- FA1 Three spellings of one number, Arabic digits included, normalize to the same value.
SELECT p AS typed, normalize_phone(p) AS normalized
FROM (VALUES ('+961 3 456 789'), ('00961-3-456789'), ('03 456 789'), ('٠٣ ٤٥٦ ٧٨٩')) t(p);
-- Expected output:
--      typed      | normalized
-- ----------------+------------
--  +961 3 456 789 | 3456789
--  00961-3-456789 | 3456789
--  03 456 789     | 3456789
--  ٠٣ ٤٥٦ ٧٨٩     | 3456789
-- (4 rows)
-- (end of expected output)

-- FA2 voter_status() inside a query: Ali's voters and their status.
SELECT voter_id, full_name, voter_status(voter_id) AS status FROM voters WHERE promoter_id = 4 ORDER BY voter_id;
-- Expected output:
--  voter_id |    full_name    |  status
-- ----------+-----------------+-----------
--         1 | Karim Assaf     | CONFIRMED
--         2 | Maria Gemayel   | CONFIRMED
--         3 | Hussein Zein    | NO_ANSWER
--         4 | Christelle Aoun | CONFIRMED
--         5 | Mohamad Srour   | DECLINED
--         6 | Rita Bou Saab   | CONFIRMED
-- (6 rows)
-- (end of expected output)

-- FA3 Balances, and a currency the function refuses.
SELECT currency_balance('USD') AS usd_balance, currency_balance('LBP') AS lbp_balance;
-- Expected output:
--  usd_balance | lbp_balance
-- -------------+-------------
--       643.00 | 10800000.00
-- (1 row)
-- (end of expected output)
SELECT currency_balance('EUR');
-- Expected output:
-- ERROR:  Unknown currency EUR, use USD or LBP
-- CONTEXT:  PL/pgSQL function currency_balance(text) line 4 at RAISE
-- (end of expected output)

-- =====================================================================================================
-- PART B - TRIGGERS
-- =====================================================================================================

-- TR1 (BEFORE INSERT/UPDATE on voters and promoters): fill phone_normalized from phone, so the
--     "one record per phone number" UNIQUE rule can never be bypassed by a client that forgets to
--     normalize, or normalizes differently.
CREATE OR REPLACE FUNCTION trg_fill_phone_normalized() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    NEW.phone_normalized := normalize_phone(NEW.phone);
    IF NEW.phone_normalized = '' THEN
        RAISE EXCEPTION 'Invalid phone number: "%"', NEW.phone;
    END IF;
    RETURN NEW;
END $$;

CREATE OR REPLACE TRIGGER trg_voters_phone
    BEFORE INSERT OR UPDATE OF phone, phone_normalized ON voters
    FOR EACH ROW EXECUTE FUNCTION trg_fill_phone_normalized();
CREATE OR REPLACE TRIGGER trg_promoters_phone
    BEFORE INSERT OR UPDATE OF phone, phone_normalized ON promoters
    FOR EACH ROW EXECUTE FUNCTION trg_fill_phone_normalized();

-- TR2 (BEFORE INSERT/UPDATE on follow_ups): business rules no CHECK constraint can express, because
--     they look at OTHER tables:
--       * a promoter may only record follow-ups for voters they brought (admins: any voter);
--       * a follow-up can't be dated before the voter was recorded (1 day of tolerance, like the app)
--         or in the future.
-- SECURITY DEFINER: the function runs with its owner's rights, so a promoter account (07_security.sql),
-- which may not read the accounts table, can still have this rule checked. search_path is pinned so a
-- user can't trick it into calling their own objects.
CREATE OR REPLACE FUNCTION trg_check_follow_up() RETURNS trigger LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public AS $$
DECLARE
    v_owner   bigint;
    v_created timestamptz;
    v_type    text;
BEGIN
    SELECT promoter_id, created_at INTO v_owner, v_created FROM voters WHERE voter_id = NEW.voter_id;
    SELECT account_type INTO v_type FROM accounts WHERE account_id = NEW.made_by;
    IF v_type = 'PROMOTER' AND NEW.made_by <> v_owner THEN
        RAISE EXCEPTION 'Promoter % can only follow up their own voters (voter % belongs to promoter %)',
            NEW.made_by, NEW.voter_id, v_owner;
    END IF;
    IF NEW.follow_up_date < v_created - interval '1 day' THEN
        RAISE EXCEPTION 'The follow-up date % is before the voter was added (%)',
            NEW.follow_up_date::date, v_created::date;
    END IF;
    IF NEW.follow_up_date > now() + interval '5 minutes' THEN
        RAISE EXCEPTION 'The follow-up date can''t be in the future';
    END IF;
    RETURN NEW;
END $$;

CREATE OR REPLACE TRIGGER trg_follow_ups_rules
    BEFORE INSERT OR UPDATE ON follow_ups
    FOR EACH ROW EXECUTE FUNCTION trg_check_follow_up();

-- TR3 (AFTER UPDATE OF status on promoters): audit log. Every revoke / restore is written to
--     promoter_status_log with who did it (reviewed_by) and when, so access changes can be traced.
CREATE TABLE promoter_status_log (
    log_id      BIGSERIAL   PRIMARY KEY,
    promoter_id BIGINT      NOT NULL REFERENCES promoters (account_id) ON DELETE CASCADE,
    old_status  VARCHAR(16) NOT NULL,
    new_status  VARCHAR(16) NOT NULL,
    changed_by  BIGINT      REFERENCES admins (account_id) ON DELETE SET NULL,
    changed_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_status_log_change CHECK (old_status <> new_status)
);

CREATE OR REPLACE FUNCTION trg_log_promoter_status() RETURNS trigger LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public AS $$
BEGIN
    INSERT INTO promoter_status_log (promoter_id, old_status, new_status, changed_by)
    VALUES (NEW.account_id, OLD.status, NEW.status, NEW.reviewed_by);
    RETURN NULL;                                     -- the result of an AFTER trigger is ignored
END $$;

CREATE OR REPLACE TRIGGER trg_promoters_status_log
    AFTER UPDATE OF status ON promoters
    FOR EACH ROW WHEN (OLD.status IS DISTINCT FROM NEW.status)
    EXECUTE FUNCTION trg_log_promoter_status();

-- ---------- Testing the triggers (inside a transaction that is rolled back) -------------------------
BEGIN;

-- TB1 TR1: the client sends a WRONG phone_normalized; the trigger replaces it with the right value.
INSERT INTO voters (voter_id, full_name, phone, phone_normalized, year_of_study, major, promoter_id, created_at)
VALUES (31, 'Nada Halabi', '+961 70 222 333', 'garbage', 'FIRST', 'Civil Engineering', 13, '2026-11-20 10:00')
RETURNING voter_id, full_name, phone, phone_normalized;
-- Expected output:
--  voter_id |  full_name  |      phone      | phone_normalized
-- ----------+-------------+-----------------+------------------
--        31 | Nada Halabi | +961 70 222 333 | 70222333
-- (1 row)
-- (end of expected output)

-- TB2 TR1: the same person typed differently is now caught by the UNIQUE constraint, whatever the
--     client puts in phone_normalized.
SAVEPOINT tb2;
INSERT INTO voters (full_name, phone, phone_normalized, promoter_id)
VALUES ('Nada H.', '0096170222333', 'something-else', 4);
-- Expected output:
-- ERROR:  duplicate key value violates unique constraint "uq_voters_phone"
-- DETAIL:  Key (phone_normalized)=(70222333) already exists.
-- (end of expected output)
ROLLBACK TO SAVEPOINT tb2;

-- TB3 TR2: Ali (promoter 4) tries to follow up Lea's voter (voter 8): refused.
SAVEPOINT tb3;
INSERT INTO follow_ups (voter_id, made_by, follow_up_date, contact_method, outcome)
VALUES (8, 4, '2026-11-20 10:00', 'CALL', 'CONFIRMED');
-- Expected output:
-- ERROR:  Promoter 4 can only follow up their own voters (voter 8 belongs to promoter 5)
-- CONTEXT:  PL/pgSQL function trg_check_follow_up() line 10 at RAISE
-- (end of expected output)
ROLLBACK TO SAVEPOINT tb3;

-- TB4 TR2: an admin (account 2) may follow up anyone, but not before the voter existed.
SAVEPOINT tb4;
INSERT INTO follow_ups (voter_id, made_by, follow_up_date, contact_method, outcome)
VALUES (8, 2, '2026-09-01 10:00', 'CALL', 'CONFIRMED');
-- Expected output:
-- ERROR:  The follow-up date 2026-09-01 is before the voter was added (2026-10-04)
-- CONTEXT:  PL/pgSQL function trg_check_follow_up() line 14 at RAISE
-- (end of expected output)
ROLLBACK TO SAVEPOINT tb4;

-- TB5 TR3: Karim revokes Tala, then Maya restores her. Two log rows appear automatically.
UPDATE promoters SET status = 'REJECTED', reviewed_by = 2 WHERE account_id = 13;
UPDATE promoters SET status = 'APPROVED', reviewed_by = 3 WHERE account_id = 13;
SELECT l.promoter_id, p.first_name AS promoter, l.old_status, l.new_status, a.display_name AS changed_by
FROM promoter_status_log l
JOIN promoters p ON p.account_id = l.promoter_id
JOIN admins a    ON a.account_id = l.changed_by
ORDER BY l.log_id;
-- Expected output:
--  promoter_id | promoter | old_status | new_status |  changed_by
-- -------------+----------+------------+------------+--------------
--           13 | Tala     | APPROVED   | REJECTED   | Karim Haddad
--           13 | Tala     | REJECTED   | APPROVED   | Maya Saab
-- (2 rows)
-- (end of expected output)

ROLLBACK;   -- undo every trigger test above

-- =====================================================================================================
-- PART C - STORED PROCEDURES (CALLed; perform a multi-step task as one unit)
-- =====================================================================================================

-- P1 reassign_voters: when a promoter leaves, give all their voters to another ACTIVE promoter, leave a
--    follow-up note on each voter saying so, and revoke the leaving promoter. All or nothing: if any
--    step fails the whole CALL is undone.
CREATE OR REPLACE PROCEDURE reassign_voters(p_from bigint, p_to bigint, p_admin bigint)
LANGUAGE plpgsql AS $$
DECLARE
    v_moved     int;
    v_from_name text;
    v_to_name   text;
BEGIN
    IF p_from = p_to THEN
        RAISE EXCEPTION 'Choose two different promoters';
    END IF;
    SELECT first_name || ' ' || last_name INTO v_to_name
    FROM promoters WHERE account_id = p_to AND status = 'APPROVED';
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Promoter % does not exist or is revoked: voters can only go to an active promoter', p_to;
    END IF;
    SELECT first_name || ' ' || last_name INTO v_from_name FROM promoters WHERE account_id = p_from;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Promoter % does not exist', p_from;
    END IF;

    INSERT INTO follow_ups (voter_id, made_by, follow_up_date, contact_method, outcome, note)
    SELECT voter_id, p_admin, now(), 'MESSAGE', voter_status(voter_id)::varchar,
           'Reassigned from ' || v_from_name || ' to ' || v_to_name || '.'
    FROM voters WHERE promoter_id = p_from AND voter_status(voter_id) <> 'NOT_FOLLOWED_UP';

    UPDATE voters SET promoter_id = p_to WHERE promoter_id = p_from;
    GET DIAGNOSTICS v_moved = ROW_COUNT;

    UPDATE promoters SET status = 'REJECTED', reviewed_by = p_admin, reviewed_at = now()
    WHERE account_id = p_from AND status = 'APPROVED';

    RAISE NOTICE '% voter(s) moved from % to %', v_moved, v_from_name, v_to_name;
END $$;

-- P2 checkout_equipment: check an item out to a promoter, with the rules in one place:
--    the item must not be DAMAGED, the promoter must be active; overlapping bookings are refused by the
--    EXCLUDE constraint. Returns the new allocation id through an OUT parameter (INOUT in PostgreSQL).
CREATE OR REPLACE PROCEDURE checkout_equipment(p_equipment bigint, p_promoter bigint,
                                               p_from timestamptz, p_to timestamptz,
                                               INOUT p_allocation_id bigint DEFAULT NULL)
LANGUAGE plpgsql AS $$
BEGIN
    IF (SELECT condition FROM equipment WHERE equipment_id = p_equipment) = 'DAMAGED' THEN
        RAISE EXCEPTION 'Item % is damaged and can''t be checked out', p_equipment;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM promoters WHERE account_id = p_promoter AND status = 'APPROVED') THEN
        RAISE EXCEPTION 'Promoter % is not active', p_promoter;
    END IF;
    INSERT INTO equipment_allocations (equipment_id, promoter_id, checkout_at, expected_return_at)
    VALUES (p_equipment, p_promoter, p_from, p_to)
    RETURNING allocation_id INTO p_allocation_id;
END $$;

-- ---------- Testing the procedures (inside a transaction that is rolled back) -----------------------
BEGIN;
-- (Sequences are not transactional: failed inserts elsewhere may have used up ids. Reset this one so the
--  new allocation id below is always 11.)
SELECT setval('equipment_allocations_allocation_id_seq', (SELECT max(allocation_id) FROM equipment_allocations)) AS last_id;
-- Expected output:
--  last_id
-- ---------
--       10
-- (1 row)
-- (end of expected output)

-- PC1 Elie (12, revoked) leaves: his voter goes to Tala (13). Karim (2) does it.
CALL reassign_voters(12, 13, 2);
-- Expected output:
-- NOTICE:  1 voter(s) moved from Elie Nassar to Tala Barakat
-- (end of expected output)
SELECT voter_id, full_name, promoter_id FROM voters WHERE voter_id = 30;
-- Expected output:
--  voter_id | full_name | promoter_id
-- ----------+-----------+-------------
--        30 | Marc Azar |          13
-- (1 row)
-- (end of expected output)

-- PC2 Refused: voters can't be given to a revoked promoter (Elie is revoked).
SAVEPOINT pc2;
CALL reassign_voters(4, 12, 1);
-- Expected output:
-- ERROR:  Promoter 12 does not exist or is revoked: voters can only go to an active promoter
-- CONTEXT:  PL/pgSQL function reassign_voters(bigint,bigint,bigint) line 13 at RAISE
-- (end of expected output)
ROLLBACK TO SAVEPOINT pc2;

-- PC3 Check the tent out to Hadi for an event on 10 Jan 2027 (returns the new id); then try the damaged
--     banner stand, which is refused.
CALL checkout_equipment(3, 10, '2027-01-10 07:00', '2027-01-10 20:00', NULL);
-- Expected output:
--  p_allocation_id
-- -----------------
--               11
-- (1 row)
-- (end of expected output)
SAVEPOINT pc3;
CALL checkout_equipment(7, 10, '2027-01-10 07:00', '2027-01-10 20:00', NULL);
-- Expected output:
-- ERROR:  Item 7 is damaged and can't be checked out
-- CONTEXT:  PL/pgSQL function checkout_equipment(bigint,bigint,timestamp with time zone,timestamp with time zone,bigint) line 4 at RAISE
-- (end of expected output)
ROLLBACK TO SAVEPOINT pc3;

ROLLBACK;   -- undo every procedure test above

-- =====================================================================================================
-- PART D - TRANSACTIONS
--
-- A transaction is a group of statements that the DBMS treats as ONE unit. ACID:
--   A - Atomicity:   all statements take effect, or none do. If anything fails, ROLLBACK undoes the
--                    work already done (TX2 below); COMMIT makes it all permanent at once (TX1).
--   C - Consistency: a transaction moves the database from one valid state to another. Every constraint
--                    (PK, FK, UNIQUE, CHECK, EXCLUDE) and trigger is satisfied when it commits, otherwise
--                    it cannot commit (TX2: the overlapping booking aborts everything).
--   I - Isolation:   concurrent transactions do not see each other's uncommitted changes. PostgreSQL's
--                    default is READ COMMITTED; the app relies on it plus the UNIQUE and EXCLUDE
--                    constraints, so two promoters adding the same voter, or two admins booking the same
--                    item, at the same moment cannot both succeed: the second waits, then fails.
--                    (Try it: open two psql windows, BEGIN in both, insert the same phone in both: the
--                    second INSERT blocks until the first COMMITs, then raises the unique violation.)
--   D - Durability:  once COMMIT returns, the change survives a crash or power loss: PostgreSQL has
--                    written it to the write-ahead log (WAL) on disk before acknowledging.
-- =====================================================================================================

-- TX1 COMMIT: Jad finally returns the overdue megaphone, and the campaign pays for new batteries for it.
--     Both changes belong together, so they are committed together.
BEGIN;
UPDATE equipment_allocations SET returned_at = '2026-12-01 16:00' WHERE allocation_id = 8;
INSERT INTO expenses (expense_id, recorded_by, equipment_id, description, amount, currency, spent_on, category)
VALUES (13, 2, 8, 'Batteries for the megaphone', 12.00, 'USD', '2026-12-01', 'SUPPLIES');
COMMIT;

SELECT a.allocation_id, a.returned_at, e.description, e.amount, e.currency
FROM equipment_allocations a JOIN expenses e ON e.equipment_id = a.equipment_id
WHERE a.allocation_id = 8 AND e.expense_id = 13;
-- Expected output:
--  allocation_id |      returned_at       |         description         | amount | currency
-- ---------------+------------------------+-----------------------------+--------+----------
--              8 | 2026-12-01 16:00:00+02 | Batteries for the megaphone |  12.00 | USD
-- (1 row)
-- (end of expected output)

-- TX2 ROLLBACK after an error: a new voter and her follow-up are added, then the same transaction tries a
--     booking that overlaps an existing one. The error aborts the transaction; ROLLBACK undoes the voter
--     and the follow-up too (Atomicity): nothing of the three is kept.
BEGIN;
INSERT INTO voters (voter_id, full_name, phone, phone_normalized, year_of_study, major, promoter_id, created_at)
VALUES (32, 'Jana Kanaan', '71 444 555', '71444555', 'SECOND', 'Chemical Engineering', 9, '2026-11-21 10:00');
INSERT INTO follow_ups (voter_id, made_by, follow_up_date, contact_method, outcome)
VALUES (32, 9, '2026-11-21 10:00', 'IN_PERSON', 'CONFIRMED');
INSERT INTO equipment_allocations (equipment_id, promoter_id, checkout_at, expected_return_at)
VALUES (1, 9, '2026-11-24 12:00', '2026-11-24 15:00');      -- speaker already booked 24 Nov 07:00-19:45
-- Expected output:
-- ERROR:  conflicting key value violates exclusion constraint "ex_allocations_no_overlap"
-- DETAIL:  Key (equipment_id, tstzrange(checkout_at, COALESCE(returned_at, expected_return_at), '[)'::text))=(1, ["2026-11-24 12:00:00+02","2026-11-24 15:00:00+02")) conflicts with existing key (equipment_id, tstzrange(checkout_at, COALESCE(returned_at, expected_return_at), '[)'::text))=(1, ["2026-11-24 07:00:00+02","2026-11-24 19:45:00+02")).
-- (end of expected output)
SELECT count(*) FROM voters;                                -- any statement now fails until ROLLBACK
-- Expected output:
-- ERROR:  current transaction is aborted, commands ignored until end of transaction block
-- (end of expected output)
ROLLBACK;

SELECT count(*) AS voters_named_jana FROM voters WHERE full_name = 'Jana Kanaan';
-- Expected output:
--  voters_named_jana
-- -------------------
--                  0
-- (1 row)
-- (end of expected output)

-- TX3 ROLLBACK by choice: an admin deletes a voter by mistake (the delete CASCADEs to her 2 follow-ups),
--     notices before committing, and rolls back.
BEGIN;
DELETE FROM voters WHERE voter_id = 1;
SELECT count(*) AS voters_now, (SELECT count(*) FROM follow_ups) AS follow_ups_now FROM voters;
-- Expected output:
--  voters_now | follow_ups_now
-- ------------+----------------
--          29 |             38
-- (1 row)
-- (end of expected output)
ROLLBACK;
SELECT count(*) AS voters_after_rollback, (SELECT count(*) FROM follow_ups) AS follow_ups_after_rollback FROM voters;
-- Expected output:
--  voters_after_rollback | follow_ups_after_rollback
-- -----------------------+---------------------------
--                     30 |                        40
-- (1 row)
-- (end of expected output)

-- TX4 SAVEPOINT: keep the first part of a transaction, undo only the part that failed.
BEGIN;
INSERT INTO follow_ups (follow_up_id, voter_id, made_by, follow_up_date, contact_method, outcome, note)
VALUES (41, 30, 1, '2026-11-25 09:00', 'CALL', 'CONFIRMED', 'Admin call: still voting for us.');
SAVEPOINT before_amount;
INSERT INTO sponsorships (sponsorship_id, sponsor_id, recorded_by, amount, currency, received_on, created_at)
VALUES (11, 6, 1, 0, 'USD', '2026-11-25', '2026-11-25 09:05');   -- amount 0: the CHECK fails
-- Expected output:
-- ERROR:  new row for relation "sponsorships" violates check constraint "ck_sponsorships_amount"
-- DETAIL:  Failing row contains (11, 6, 1, null, 0.00, USD, 2026-11-25, null, 2026-11-25 09:05:00+02).
-- (end of expected output)
ROLLBACK TO SAVEPOINT before_amount;                        -- the follow-up above is still there
COMMIT;
SELECT follow_up_id, voter_id, outcome, note FROM follow_ups WHERE follow_up_id = 41;
-- Expected output:
--  follow_up_id | voter_id |  outcome  |               note
-- --------------+----------+-----------+----------------------------------
--            41 |       30 | CONFIRMED | Admin call: still voting for us.
-- (1 row)
-- (end of expected output)

-- =====================================================================================================
-- PART E - Put the sample data back exactly as 02_data.sql left it
-- =====================================================================================================
BEGIN;
DELETE FROM follow_ups WHERE follow_up_id > 40;
DELETE FROM expenses   WHERE expense_id   > 12;
UPDATE equipment_allocations SET returned_at = NULL WHERE allocation_id = 8;
DO $$ BEGIN
    PERFORM setval('follow_ups_follow_up_id_seq',             (SELECT max(follow_up_id)  FROM follow_ups));
    PERFORM setval('expenses_expense_id_seq',                 (SELECT max(expense_id)    FROM expenses));
    PERFORM setval(pg_get_serial_sequence('voters', 'voter_id'), (SELECT max(voter_id)   FROM voters));
    PERFORM setval('equipment_allocations_allocation_id_seq', (SELECT max(allocation_id) FROM equipment_allocations));
    PERFORM setval('sponsorships_sponsorship_id_seq',         (SELECT max(sponsorship_id) FROM sponsorships));
END $$;
COMMIT;

SELECT (SELECT count(*) FROM voters) AS voters, (SELECT count(*) FROM follow_ups) AS follow_ups,
       (SELECT count(*) FROM expenses) AS expenses, (SELECT count(*) FROM promoter_status_log) AS status_log_rows;
-- Expected output:
--  voters | follow_ups | expenses | status_log_rows
-- --------+------------+----------+-----------------
--      30 |         40 |       12 |               0
-- (1 row)
-- (end of expected output)
