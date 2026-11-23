-- V5: the recommended design (docs/erd).
--   * ACCOUNT superclass with ADMIN and PROMOTER subclasses sharing its key (disjoint, enforced by the database)
--   * every promoter is reviewed by one admin; every voter is brought by exactly one promoter
--   * one record per voter (unique phone); major is free text; comments become FOLLOW_UP notes
--   * new: FOLLOW_UP, SPONSOR, SPONSORSHIP, EQUIPMENT, EQUIPMENT_ALLOCATION, EXPENSE
-- Existing data is carried over without losing information (see the numbered steps).

CREATE EXTENSION IF NOT EXISTS btree_gist;   -- needed for the "no overlapping equipment bookings" rule

-- 0. Situations this migration must not guess about: stop with a clear message instead.
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM admins a JOIN users u ON lower(u.email) = lower(a.email)) THEN
        RAISE EXCEPTION 'V5 stopped: these emails belong to both an admin and a promoter: %. Change one of them, then redeploy.',
            (SELECT string_agg(a.email, ', ') FROM admins a JOIN users u ON lower(u.email) = lower(a.email));
    END IF;
    IF EXISTS (SELECT 1 FROM users) AND NOT EXISTS (SELECT 1 FROM admins) THEN
        RAISE EXCEPTION 'V5 stopped: promoters exist but there is no admin to review them. Create an admin first, then redeploy.';
    END IF;
END $$;

-- Same rule as PhoneNormalizer (country code 961), for rows that never got a normalized phone.
CREATE FUNCTION pg_temp.norm(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
    SELECT ltrim(CASE WHEN v2 LIKE '961%' AND length(v2) - 3 >= 6 THEN substr(v2, 4) ELSE v2 END, '0')
    FROM (SELECT CASE WHEN v LIKE '00%' THEN substr(v, 3) ELSE v END AS v2
          FROM (SELECT regexp_replace(translate(p, '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹', '01234567890123456789'), '[^0-9]', '', 'g') AS v) a) b
$$;

-- 1. ACCOUNT: one row per login, for admins and promoters alike.
CREATE TABLE accounts (
    account_id    BIGSERIAL PRIMARY KEY,
    email         VARCHAR(255) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    account_type  VARCHAR(16)  NOT NULL,
    created_at    TIMESTAMPTZ  NOT NULL DEFAULT now(),
    legacy_id     BIGINT,
    CONSTRAINT ck_accounts_type CHECK (account_type IN ('ADMIN', 'PROMOTER')),
    CONSTRAINT uq_accounts_id_type UNIQUE (account_id, account_type)
);
CREATE UNIQUE INDEX ux_accounts_email ON accounts (lower(email));

INSERT INTO accounts (email, password_hash, account_type, created_at, legacy_id)
SELECT email, password_hash, 'ADMIN', created_at, id FROM admins ORDER BY id;
INSERT INTO accounts (email, password_hash, account_type, created_at, legacy_id)
SELECT email, password_hash, 'PROMOTER', created_at, id FROM users ORDER BY id;

CREATE TEMP TABLE stage_admins ON COMMIT DROP AS
SELECT a.account_id, o.display_name
FROM admins o JOIN accounts a ON a.legacy_id = o.id AND a.account_type = 'ADMIN';

CREATE TEMP TABLE stage_promoters ON COMMIT DROP AS
SELECT a.account_id, u.first_name, u.last_name, u.phone,
       coalesce(u.phone_normalized, pg_temp.norm(u.phone)) AS phone_normalized,
       u.status, u.reviewed_at
FROM users u JOIN accounts a ON a.legacy_id = u.id AND a.account_type = 'PROMOTER';

-- 2. Voters keep their promoter: translate the old promoter ids to account ids.
ALTER TABLE voters ADD COLUMN new_promoter_id BIGINT;
UPDATE voters v SET new_promoter_id = a.account_id
FROM accounts a WHERE a.legacy_id = v.promoter_id AND a.account_type = 'PROMOTER';

ALTER TABLE voters DROP CONSTRAINT voters_promoter_id_fkey;
DROP TABLE users;
DROP TABLE admins;

-- 3. ADMIN and PROMOTER share ACCOUNT's key. The (account_id, account_type) foreign key with a fixed type
--    means an admin row can only point to an ADMIN account and a promoter row only to a PROMOTER account:
--    the generalization is disjoint in the database itself.
CREATE TABLE admins (
    account_id   BIGINT       PRIMARY KEY,
    account_type VARCHAR(16)  NOT NULL DEFAULT 'ADMIN',
    display_name VARCHAR(120),
    CONSTRAINT ck_admins_type CHECK (account_type = 'ADMIN'),
    CONSTRAINT fk_admins_account FOREIGN KEY (account_id, account_type)
        REFERENCES accounts (account_id, account_type) ON DELETE CASCADE
);
INSERT INTO admins (account_id, display_name) SELECT account_id, display_name FROM stage_admins;

CREATE TABLE promoters (
    account_id       BIGINT       PRIMARY KEY,
    account_type     VARCHAR(16)  NOT NULL DEFAULT 'PROMOTER',
    first_name       VARCHAR(80)  NOT NULL,
    last_name        VARCHAR(80)  NOT NULL,
    phone            VARCHAR(32)  NOT NULL,
    phone_normalized VARCHAR(32)  NOT NULL,
    status           VARCHAR(16)  NOT NULL DEFAULT 'APPROVED',
    reviewed_by      BIGINT       NOT NULL REFERENCES admins (account_id),
    reviewed_at      TIMESTAMPTZ,
    CONSTRAINT ck_promoters_type CHECK (account_type = 'PROMOTER'),
    CONSTRAINT ck_promoters_status CHECK (status IN ('APPROVED', 'REJECTED')),
    CONSTRAINT fk_promoters_account FOREIGN KEY (account_id, account_type)
        REFERENCES accounts (account_id, account_type) ON DELETE CASCADE
);
CREATE INDEX ix_promoters_reviewed_by ON promoters (reviewed_by);

-- Every promoter is reviewed by one admin: existing promoters get the first admin.
INSERT INTO promoters (account_id, first_name, last_name, phone, phone_normalized, status, reviewed_by, reviewed_at)
SELECT account_id, first_name, last_name, phone, phone_normalized, status,
       (SELECT min(account_id) FROM admins), reviewed_at
FROM stage_promoters;

-- Promoters who shared a phone number before V3: the oldest active account keeps it, later ones are revoked
-- (an admin can restore one once the number question is settled).
UPDATE promoters p SET status = 'REJECTED', reviewed_at = now()
WHERE p.status = 'APPROVED'
  AND EXISTS (SELECT 1 FROM promoters q
              WHERE q.phone_normalized = p.phone_normalized AND q.status = 'APPROVED' AND q.account_id < p.account_id);
CREATE UNIQUE INDEX ux_promoters_phone_active ON promoters (phone_normalized) WHERE status = 'APPROVED';

-- 4. Every voter is brought by exactly one promoter. Imported voters whose "Brought By" matched no account
--    go to a locked placeholder promoter (it can never sign in); their label is kept as a follow-up note.
INSERT INTO accounts (email, password_hash, account_type)
SELECT 'unassigned-imports@promoter-platform.invalid', '!', 'PROMOTER'
WHERE EXISTS (SELECT 1 FROM voters WHERE new_promoter_id IS NULL);
INSERT INTO promoters (account_id, first_name, last_name, phone, phone_normalized, status, reviewed_by)
SELECT account_id, 'Unassigned', 'imports', '-', 'unassigned-imports', 'REJECTED', (SELECT min(account_id) FROM admins)
FROM accounts WHERE email = 'unassigned-imports@promoter-platform.invalid';
UPDATE voters SET new_promoter_id = (SELECT account_id FROM accounts WHERE email = 'unassigned-imports@promoter-platform.invalid')
WHERE new_promoter_id IS NULL;

-- 5. FOLLOW_UP: every later contact with a voter.
ALTER TABLE voters RENAME COLUMN id TO voter_id;
CREATE TABLE follow_ups (
    follow_up_id   BIGSERIAL     PRIMARY KEY,
    voter_id       BIGINT        NOT NULL REFERENCES voters (voter_id) ON DELETE CASCADE,
    made_by        BIGINT        NOT NULL REFERENCES accounts (account_id),
    follow_up_date TIMESTAMPTZ   NOT NULL DEFAULT now(),
    contact_method VARCHAR(16)   NOT NULL,
    outcome        VARCHAR(16)   NOT NULL,
    note           VARCHAR(2000),
    CONSTRAINT ck_follow_ups_method CHECK (contact_method IN ('CALL', 'MESSAGE', 'IN_PERSON')),
    CONSTRAINT ck_follow_ups_outcome CHECK (outcome IN ('CONFIRMED', 'UNDECIDED', 'DECLINED', 'NO_ANSWER'))
);
CREATE INDEX ix_follow_ups_voter ON follow_ups (voter_id, follow_up_date);

-- Old duplicates (recorded twice before V4) become follow-ups on the counted voter: nothing is lost.
INSERT INTO follow_ups (voter_id, made_by, follow_up_date, contact_method, outcome, note)
SELECT o.voter_id, d.new_promoter_id, d.created_at, 'IN_PERSON', 'CONFIRMED',
       left(concat_ws('. ', 'Also approached by another promoter before duplicates were blocked; name given: ' || d.full_name,
                      nullif(btrim(d.comment), ''), 'Brought by: ' || d.promoter_label), 2000)
FROM voters d
JOIN voters o ON o.phone_normalized = d.phone_normalized AND NOT o.legacy_duplicate
WHERE d.legacy_duplicate;

-- Comments (and import labels) of the counted voters become their first follow-up note.
INSERT INTO follow_ups (voter_id, made_by, follow_up_date, contact_method, outcome, note)
SELECT voter_id, new_promoter_id, created_at, 'IN_PERSON', 'CONFIRMED',
       left(concat_ws('. ', nullif(btrim(comment), ''), 'Imported; brought by: ' || promoter_label), 2000)
FROM voters
WHERE NOT legacy_duplicate AND (nullif(btrim(comment), '') IS NOT NULL OR promoter_label IS NOT NULL);

DELETE FROM voters WHERE legacy_duplicate;

-- 6. VOTER: one record per person, brought by exactly one promoter, free-text major.
DROP INDEX ux_voters_phone_normalized;
DROP INDEX ix_voters_phone_normalized;
ALTER TABLE voters DROP COLUMN legacy_duplicate;
ALTER TABLE voters DROP COLUMN comment;
ALTER TABLE voters DROP COLUMN promoter_label;
ALTER TABLE voters DROP COLUMN promoter_id;
ALTER TABLE voters RENAME COLUMN new_promoter_id TO promoter_id;
ALTER TABLE voters ALTER COLUMN promoter_id SET NOT NULL;
ALTER TABLE voters ADD CONSTRAINT fk_voters_promoter FOREIGN KEY (promoter_id) REFERENCES promoters (account_id);
CREATE INDEX ix_voters_promoter ON voters (promoter_id);
ALTER TABLE voters ADD CONSTRAINT uq_voters_phone UNIQUE (phone_normalized);

ALTER TABLE voters DROP CONSTRAINT ck_voters_major;
ALTER TABLE voters ALTER COLUMN major DROP NOT NULL;
ALTER TABLE voters ALTER COLUMN major DROP DEFAULT;
ALTER TABLE voters ALTER COLUMN major TYPE VARCHAR(80);
UPDATE voters SET major = CASE WHEN major = 'UNKNOWN' THEN NULL ELSE initcap(lower(major)) END;

ALTER TABLE accounts DROP COLUMN legacy_id;

-- 7. SPONSOR: individuals who finance the campaign's equipment.
CREATE TABLE sponsors (
    sponsor_id       BIGSERIAL    PRIMARY KEY,
    first_name       VARCHAR(80)  NOT NULL,
    last_name        VARCHAR(80)  NOT NULL,
    phone            VARCHAR(32),
    phone_normalized VARCHAR(32),
    email            VARCHAR(255),
    created_at       TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT ck_sponsors_contact CHECK (phone IS NOT NULL OR email IS NOT NULL),
    CONSTRAINT ck_sponsors_phone CHECK ((phone IS NULL) = (phone_normalized IS NULL))
);
CREATE UNIQUE INDEX ux_sponsors_phone ON sponsors (phone_normalized) WHERE phone_normalized IS NOT NULL;
CREATE UNIQUE INDEX ux_sponsors_email ON sponsors (lower(email)) WHERE email IS NOT NULL;

-- 8. EQUIPMENT: owned, borrowed (possibly lent by a sponsor) or rented.
CREATE TABLE equipment (
    equipment_id       BIGSERIAL    PRIMARY KEY,
    lent_by_sponsor_id BIGINT       REFERENCES sponsors (sponsor_id),
    name               VARCHAR(120) NOT NULL,
    category           VARCHAR(60)  NOT NULL,
    condition          VARCHAR(16)  NOT NULL DEFAULT 'GOOD',
    ownership_type     VARCHAR(16)  NOT NULL,
    created_at         TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT ck_equipment_condition CHECK (condition IN ('NEW', 'GOOD', 'FAIR', 'DAMAGED')),
    CONSTRAINT ck_equipment_ownership CHECK (ownership_type IN ('OWNED', 'BORROWED', 'RENTED')),
    CONSTRAINT ck_equipment_lender CHECK (lent_by_sponsor_id IS NULL OR ownership_type = 'BORROWED')
);
CREATE INDEX ix_equipment_lender ON equipment (lent_by_sponsor_id);

-- 9. SPONSORSHIP: money given by a sponsor, recorded by an admin, optionally earmarked for one item.
CREATE TABLE sponsorships (
    sponsorship_id BIGSERIAL     PRIMARY KEY,
    sponsor_id     BIGINT        NOT NULL REFERENCES sponsors (sponsor_id),
    recorded_by    BIGINT        NOT NULL REFERENCES admins (account_id),
    equipment_id   BIGINT        REFERENCES equipment (equipment_id) ON DELETE SET NULL,
    amount         NUMERIC(14,2) NOT NULL,
    currency       VARCHAR(3)    NOT NULL,
    received_on    DATE          NOT NULL DEFAULT current_date,
    note           VARCHAR(500),
    created_at     TIMESTAMPTZ   NOT NULL DEFAULT now(),
    CONSTRAINT ck_sponsorships_amount CHECK (amount > 0),
    CONSTRAINT ck_sponsorships_currency CHECK (currency IN ('USD', 'LBP'))
);
CREATE INDEX ix_sponsorships_sponsor ON sponsorships (sponsor_id);
CREATE INDEX ix_sponsorships_equipment ON sponsorships (equipment_id);

-- 10. EQUIPMENT_ALLOCATION: an item checked out to the promoter responsible for it.
--     The same item can never have overlapping bookings (enforced by the exclusion constraint).
CREATE TABLE equipment_allocations (
    allocation_id      BIGSERIAL   PRIMARY KEY,
    equipment_id       BIGINT      NOT NULL REFERENCES equipment (equipment_id) ON DELETE CASCADE,
    promoter_id        BIGINT      NOT NULL REFERENCES promoters (account_id),
    checkout_at        TIMESTAMPTZ NOT NULL,
    expected_return_at TIMESTAMPTZ NOT NULL,
    returned_at        TIMESTAMPTZ,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_allocations_expected CHECK (expected_return_at > checkout_at),
    CONSTRAINT ck_allocations_returned CHECK (returned_at IS NULL OR returned_at > checkout_at),
    CONSTRAINT ex_allocations_no_overlap EXCLUDE USING gist (
        equipment_id WITH =,
        tstzrange(checkout_at, coalesce(returned_at, expected_return_at), '[)') WITH &&)
);
CREATE INDEX ix_allocations_promoter ON equipment_allocations (promoter_id);

-- 11. EXPENSE: money spent, recorded by an admin, optionally for one item (rental, repair, purchase).
CREATE TABLE expenses (
    expense_id   BIGSERIAL     PRIMARY KEY,
    recorded_by  BIGINT        NOT NULL REFERENCES admins (account_id),
    equipment_id BIGINT        REFERENCES equipment (equipment_id) ON DELETE SET NULL,
    description  VARCHAR(300)  NOT NULL,
    amount       NUMERIC(14,2) NOT NULL,
    currency     VARCHAR(3)    NOT NULL,
    spent_on     DATE          NOT NULL DEFAULT current_date,
    category     VARCHAR(16)   NOT NULL,
    created_at   TIMESTAMPTZ   NOT NULL DEFAULT now(),
    CONSTRAINT ck_expenses_amount CHECK (amount > 0),
    CONSTRAINT ck_expenses_currency CHECK (currency IN ('USD', 'LBP')),
    CONSTRAINT ck_expenses_category CHECK (category IN ('PRINTING', 'SUPPLIES', 'FOOD', 'TRANSPORT', 'EQUIPMENT', 'OTHER'))
);
CREATE INDEX ix_expenses_equipment ON expenses (equipment_id);
