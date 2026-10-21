-- No more duplicate voters: a phone number (in any format) can be recorded only once.
-- Entries that were already duplicates before this rule are kept for the admin's records and marked
-- legacy_duplicate; every other entry (the counted one of each number, and all new entries) is unique.
ALTER TABLE voters ADD COLUMN legacy_duplicate BOOLEAN NOT NULL DEFAULT FALSE;

WITH ranked AS (SELECT id, row_number() OVER (PARTITION BY phone_normalized ORDER BY created_at, id) AS rn FROM voters)
UPDATE voters v SET legacy_duplicate = TRUE FROM ranked r WHERE r.id = v.id AND r.rn > 1;

CREATE UNIQUE INDEX ux_voters_phone_normalized ON voters (phone_normalized) WHERE NOT legacy_duplicate;
