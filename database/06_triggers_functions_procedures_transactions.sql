-- 06_triggers_functions_procedures_transactions.sql
-- Functions, triggers, a stored procedure and transactions. Safe to run again.


-- Function 1: turn a phone number into digits only, without the 961 country code or leading zeros,
-- so "+961 3 456 789", "00961 3456789" and "03 456 789" all become "3456789".
CREATE OR REPLACE FUNCTION normalize_phone(phone text)
RETURNS text AS $$
DECLARE
    digits text := regexp_replace(phone, '[^0-9]', '', 'g');
BEGIN
    IF digits LIKE '00%' THEN
        digits := substr(digits, 3);
    END IF;
    IF digits LIKE '961%' AND length(digits) >= 9 THEN
        digits := substr(digits, 4);
    END IF;
    RETURN ltrim(digits, '0');
END;
$$ LANGUAGE plpgsql IMMUTABLE;


-- Function 2: a voter's current status = outcome of their latest follow-up.
CREATE OR REPLACE FUNCTION voter_status(p_voter_id bigint)
RETURNS text AS $$
    SELECT coalesce((SELECT outcome FROM follow_ups
                     WHERE voter_id = p_voter_id
                     ORDER BY follow_up_date DESC
                     LIMIT 1), 'NOT_FOLLOWED_UP');
$$ LANGUAGE sql STABLE;

SELECT normalize_phone('+961 3 456 789'), normalize_phone('00961 3456789'), normalize_phone('03 456 789');
SELECT full_name, voter_status(voter_id) FROM voters WHERE promoter_id = 4;


-- Trigger 1: always compute phone_normalized from phone, so the "one record per person"
-- rule can't be bypassed by sending a wrong normalized value.
CREATE OR REPLACE FUNCTION fill_phone_normalized()
RETURNS trigger AS $$
BEGIN
    NEW.phone_normalized := normalize_phone(NEW.phone);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trg_voters_phone
BEFORE INSERT OR UPDATE ON voters
FOR EACH ROW EXECUTE FUNCTION fill_phone_normalized();


-- Trigger 2: a promoter can only add follow-ups for their own voters (admins can add any).
-- SECURITY DEFINER lets it read the tables even when the user's role can't (see 07).
CREATE OR REPLACE FUNCTION check_follow_up_owner()
RETURNS trigger AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM promoters WHERE account_id = NEW.made_by)
       AND NOT EXISTS (SELECT 1 FROM voters WHERE voter_id = NEW.voter_id AND promoter_id = NEW.made_by) THEN
        RAISE EXCEPTION 'A promoter can only follow up their own voters';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE TRIGGER trg_follow_ups_owner
BEFORE INSERT ON follow_ups
FOR EACH ROW EXECUTE FUNCTION check_follow_up_owner();


-- Trigger 3: log every time a promoter is revoked or restored.
CREATE OR REPLACE FUNCTION log_promoter_status()
RETURNS trigger AS $$
BEGIN
    INSERT INTO promoter_status_log (promoter_id, old_status, new_status, changed_by)
    VALUES (NEW.account_id, OLD.status, NEW.status, NEW.reviewed_by);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE TRIGGER trg_promoters_status_log
AFTER UPDATE OF status ON promoters
FOR EACH ROW
WHEN (OLD.status <> NEW.status)
EXECUTE FUNCTION log_promoter_status();


-- Trying the triggers (rolled back, so the data doesn't change)
BEGIN;
INSERT INTO voters (full_name, phone, phone_normalized, promoter_id)
VALUES ('Nada Halabi', '+961 70 222 333', 'wrong value', 13);
SELECT full_name, phone, phone_normalized FROM voters WHERE full_name = 'Nada Halabi';

UPDATE promoters SET status = 'REJECTED', reviewed_by = 2 WHERE account_id = 13;
SELECT * FROM promoter_status_log;
ROLLBACK;

-- This one is refused by trigger 2 (Ali, promoter 4, is not voter 8's promoter):
-- INSERT INTO follow_ups (voter_id, made_by, contact_method, outcome) VALUES (8, 4, 'CALL', 'CONFIRMED');


-- Procedure: when a promoter leaves, move all their voters to another promoter
-- and revoke the one who left.
CREATE OR REPLACE PROCEDURE reassign_voters(p_from bigint, p_to bigint, p_admin bigint)
AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM promoters WHERE account_id = p_to AND status = 'APPROVED') THEN
        RAISE EXCEPTION 'Promoter % is not active', p_to;
    END IF;

    UPDATE voters SET promoter_id = p_to WHERE promoter_id = p_from;

    UPDATE promoters SET status = 'REJECTED', reviewed_by = p_admin, reviewed_at = now()
    WHERE account_id = p_from AND status = 'APPROVED';
END;
$$ LANGUAGE plpgsql;

-- Elie (12) left: his voters go to Tala (13). Rolled back to keep the sample data as it is.
BEGIN;
CALL reassign_voters(12, 13, 2);
SELECT full_name, promoter_id FROM voters WHERE promoter_id IN (12, 13);
ROLLBACK;


-- Transactions
-- A transaction groups statements so they succeed or fail together (ACID):
--   Atomicity   - all of it happens or none of it does.
--   Consistency - every constraint still holds when it commits.
--   Isolation   - other users don't see the changes until COMMIT.
--   Durability  - once committed, the change survives a crash.

-- COMMIT: Jad returns the megaphone and we pay for new batteries. Both or neither.
BEGIN;
UPDATE equipment_allocations SET returned_at = '2026-12-01 16:00'
WHERE equipment_id = 8 AND returned_at IS NULL;
INSERT INTO expenses (recorded_by, equipment_id, description, amount, currency, spent_on, category)
VALUES (2, 8, 'Megaphone batteries', 12, 'USD', '2026-12-01', 'SUPPLIES');
COMMIT;

-- ROLLBACK: an admin deletes a voter by mistake (her follow-ups go with her because of
-- ON DELETE CASCADE), notices, and rolls back. Nothing is lost.
BEGIN;
DELETE FROM voters WHERE voter_id = 1;
SELECT count(*) AS voters_during FROM voters;
ROLLBACK;
SELECT count(*) AS voters_after FROM voters;
