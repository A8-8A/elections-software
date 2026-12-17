-- =====================================================================================================
-- 01_schema.sql  -  Election Promoter Platform: full schema, built from scratch
-- COE 418 Database Systems, Fall 2026
--
-- Creates every table of the application with all of its integrity rules:
--   PRIMARY KEY, FOREIGN KEY with explicit referential actions (CASCADE / SET NULL / RESTRICT),
--   NOT NULL, UNIQUE, CHECK, DEFAULT, and one EXCLUDE constraint (no overlapping bookings).
-- The result is identical, column for column, to the database the Spring Boot app builds with Flyway
-- (backend/src/main/resources/db/migration), so the app runs on it unchanged.
--
-- Run order: 01_schema -> 02_data -> 03_joins_aggregation -> 04_subqueries -> 05_views_indexes
--            -> 06_triggers_functions_procedures_transactions -> 07_security
-- Run:       psql -d elections -v ON_ERROR_STOP=1 -f 01_schema.sql
-- Re-running is safe: everything is dropped first.
-- =====================================================================================================

-- ---------- 0. Start from a clean slate --------------------------------------------------------------
SET client_min_messages = warning;           -- hide "does not exist, skipping" notices on the first run
DROP TABLE IF EXISTS promoter_status_log, expenses, equipment_allocations, sponsorships, equipment, sponsors,
                     follow_ups, voters, promoters, admins, accounts, flyway_schema_history CASCADE;
DROP VIEW IF EXISTS v_voter_status, v_promoter_leaderboard, v_money_balance, v_equipment_status CASCADE;

CREATE EXTENSION IF NOT EXISTS pgcrypto;     -- crypt()/gen_salt(): bcrypt password hashes inside the database
CREATE EXTENSION IF NOT EXISTS btree_gist;   -- lets the EXCLUDE constraint combine "=" with a range overlap "&&"
RESET client_min_messages;

-- ---------- 1. ACCOUNT (superclass): one row per login, admins and promoters alike ------------------
CREATE TABLE accounts (
    account_id    BIGSERIAL    PRIMARY KEY,
    email         VARCHAR(255) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,                       -- bcrypt hash, never the plain password
    account_type  VARCHAR(16)  NOT NULL,                       -- discriminator of the generalization
    created_at    TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT ck_accounts_type  CHECK (account_type IN ('ADMIN', 'PROMOTER')),
    CONSTRAINT ck_accounts_email CHECK (email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
    CONSTRAINT uq_accounts_id_type UNIQUE (account_id, account_type)   -- target of the subclass FKs below
);
-- Emails are unique regardless of case ("Ali@x.com" = "ali@x.com"): a UNIQUE index on an expression.
CREATE UNIQUE INDEX ux_accounts_email ON accounts (lower(email));

-- ---------- 2. ADMIN and PROMOTER (subclasses): share ACCOUNT's key ---------------------------------
-- The FK is (account_id, account_type) with account_type fixed by a CHECK, so an admin row can only point
-- to an ADMIN account and a promoter row only to a PROMOTER account: the generalization is DISJOINT and
-- enforced by the database. Deleting the account deletes its subclass row (ON DELETE CASCADE).
CREATE TABLE admins (
    account_id   BIGINT       PRIMARY KEY,
    account_type VARCHAR(16)  NOT NULL DEFAULT 'ADMIN',
    display_name VARCHAR(120),
    CONSTRAINT ck_admins_type CHECK (account_type = 'ADMIN'),
    CONSTRAINT fk_admins_account FOREIGN KEY (account_id, account_type)
        REFERENCES accounts (account_id, account_type) ON DELETE CASCADE
);

CREATE TABLE promoters (
    account_id       BIGINT       PRIMARY KEY,
    account_type     VARCHAR(16)  NOT NULL DEFAULT 'PROMOTER',
    first_name       VARCHAR(80)  NOT NULL,
    last_name        VARCHAR(80)  NOT NULL,
    phone            VARCHAR(32)  NOT NULL,                    -- as typed
    phone_normalized VARCHAR(32)  NOT NULL,                    -- digits only, no country code: used for uniqueness
    status           VARCHAR(16)  NOT NULL DEFAULT 'APPROVED', -- REJECTED = access revoked
    reviewed_by      BIGINT       NOT NULL,                    -- every promoter is reviewed by exactly one admin
    reviewed_at      TIMESTAMPTZ,
    CONSTRAINT ck_promoters_type   CHECK (account_type = 'PROMOTER'),
    CONSTRAINT ck_promoters_status CHECK (status IN ('APPROVED', 'REJECTED')),
    CONSTRAINT ck_promoters_names  CHECK (btrim(first_name) <> '' AND btrim(last_name) <> ''),
    CONSTRAINT fk_promoters_account FOREIGN KEY (account_id, account_type)
        REFERENCES accounts (account_id, account_type) ON DELETE CASCADE,
    -- An admin who reviewed promoters cannot be deleted while they still do (keep the history).
    CONSTRAINT fk_promoters_reviewer FOREIGN KEY (reviewed_by)
        REFERENCES admins (account_id) ON DELETE RESTRICT
);
-- One active account per phone number (a revoked account may share it): a PARTIAL unique index.
CREATE UNIQUE INDEX ux_promoters_phone_active ON promoters (phone_normalized) WHERE status = 'APPROVED';

-- ---------- 3. VOTER: a person who said they will vote, brought by exactly one promoter -------------
CREATE TABLE voters (
    voter_id         BIGSERIAL    PRIMARY KEY,
    full_name        VARCHAR(160) NOT NULL,
    phone            VARCHAR(32)  NOT NULL,
    phone_normalized VARCHAR(32)  NOT NULL,
    year_of_study    VARCHAR(16)  NOT NULL DEFAULT 'UNKNOWN',
    major            VARCHAR(80),                              -- free text; NULL = unknown
    source           VARCHAR(16)  NOT NULL DEFAULT 'FORM',     -- typed in the app, or imported from Excel
    created_at       TIMESTAMPTZ  NOT NULL DEFAULT now(),
    promoter_id      BIGINT       NOT NULL,
    CONSTRAINT ck_voters_year   CHECK (year_of_study IN ('UNKNOWN', 'FIRST', 'SECOND', 'THIRD', 'FOURTH', 'FIFTH')),
    CONSTRAINT ck_voters_source CHECK (source IN ('FORM', 'IMPORT')),
    CONSTRAINT ck_voters_name   CHECK (btrim(full_name) <> ''),
    CONSTRAINT uq_voters_phone  UNIQUE (phone_normalized),     -- each person can be recorded only once
    -- A promoter who brought voters cannot be deleted (their votes would lose their owner): revoke instead.
    CONSTRAINT fk_voters_promoter FOREIGN KEY (promoter_id)
        REFERENCES promoters (account_id) ON DELETE RESTRICT
);

-- ---------- 4. FOLLOW_UP: every later contact with a voter (weak in spirit: dies with its voter) ----
CREATE TABLE follow_ups (
    follow_up_id   BIGSERIAL     PRIMARY KEY,
    voter_id       BIGINT        NOT NULL,
    made_by        BIGINT        NOT NULL,                     -- an admin or a promoter account
    follow_up_date TIMESTAMPTZ   NOT NULL DEFAULT now(),
    contact_method VARCHAR(16)   NOT NULL,
    outcome        VARCHAR(16)   NOT NULL,
    note           VARCHAR(2000),
    CONSTRAINT ck_follow_ups_method  CHECK (contact_method IN ('CALL', 'MESSAGE', 'IN_PERSON')),
    CONSTRAINT ck_follow_ups_outcome CHECK (outcome IN ('CONFIRMED', 'UNDECIDED', 'DECLINED', 'NO_ANSWER')),
    CONSTRAINT fk_follow_ups_voter FOREIGN KEY (voter_id)
        REFERENCES voters (voter_id) ON DELETE CASCADE,       -- deleting a voter deletes their follow-ups
    CONSTRAINT fk_follow_ups_account FOREIGN KEY (made_by)
        REFERENCES accounts (account_id) ON DELETE RESTRICT
);

-- ---------- 5. SPONSOR: an individual who finances the campaign ------------------------------------
CREATE TABLE sponsors (
    sponsor_id       BIGSERIAL    PRIMARY KEY,
    first_name       VARCHAR(80)  NOT NULL,
    last_name        VARCHAR(80)  NOT NULL,
    phone            VARCHAR(32),
    phone_normalized VARCHAR(32),
    email            VARCHAR(255),
    created_at       TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT ck_sponsors_contact CHECK (phone IS NOT NULL OR email IS NOT NULL),     -- reachable somehow
    CONSTRAINT ck_sponsors_phone   CHECK ((phone IS NULL) = (phone_normalized IS NULL))
);
CREATE UNIQUE INDEX ux_sponsors_phone ON sponsors (phone_normalized) WHERE phone_normalized IS NOT NULL;
CREATE UNIQUE INDEX ux_sponsors_email ON sponsors (lower(email))     WHERE email IS NOT NULL;

-- ---------- 6. EQUIPMENT: owned, rented, or borrowed (possibly lent by a sponsor) ------------------
CREATE TABLE equipment (
    equipment_id       BIGSERIAL    PRIMARY KEY,
    lent_by_sponsor_id BIGINT,
    name               VARCHAR(120) NOT NULL,
    category           VARCHAR(60)  NOT NULL,
    condition          VARCHAR(16)  NOT NULL DEFAULT 'GOOD',
    ownership_type     VARCHAR(16)  NOT NULL,
    created_at         TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT ck_equipment_condition CHECK (condition IN ('NEW', 'GOOD', 'FAIR', 'DAMAGED')),
    CONSTRAINT ck_equipment_ownership CHECK (ownership_type IN ('OWNED', 'BORROWED', 'RENTED')),
    CONSTRAINT ck_equipment_lender    CHECK (lent_by_sponsor_id IS NULL OR ownership_type = 'BORROWED'),
    CONSTRAINT fk_equipment_lender FOREIGN KEY (lent_by_sponsor_id)
        REFERENCES sponsors (sponsor_id) ON DELETE RESTRICT
);

-- ---------- 7. SPONSORSHIP: money a sponsor gave, recorded by an admin, maybe for one item ----------
CREATE TABLE sponsorships (
    sponsorship_id BIGSERIAL     PRIMARY KEY,
    sponsor_id     BIGINT        NOT NULL,
    recorded_by    BIGINT        NOT NULL,
    equipment_id   BIGINT,                                     -- NULL = for the campaign's equipment in general
    amount         NUMERIC(14,2) NOT NULL,
    currency       VARCHAR(3)    NOT NULL,
    received_on    DATE          NOT NULL DEFAULT current_date,
    note           VARCHAR(500),
    created_at     TIMESTAMPTZ   NOT NULL DEFAULT now(),
    CONSTRAINT ck_sponsorships_amount   CHECK (amount > 0),
    CONSTRAINT ck_sponsorships_currency CHECK (currency IN ('USD', 'LBP')),
    CONSTRAINT fk_sponsorships_sponsor FOREIGN KEY (sponsor_id)
        REFERENCES sponsors (sponsor_id) ON DELETE RESTRICT,
    CONSTRAINT fk_sponsorships_admin FOREIGN KEY (recorded_by)
        REFERENCES admins (account_id) ON DELETE RESTRICT,
    -- If the item is deleted the money is still counted, just no longer earmarked.
    CONSTRAINT fk_sponsorships_equipment FOREIGN KEY (equipment_id)
        REFERENCES equipment (equipment_id) ON DELETE SET NULL
);

-- ---------- 8. EQUIPMENT_ALLOCATION: an item checked out to the promoter responsible for it --------
CREATE TABLE equipment_allocations (
    allocation_id      BIGSERIAL   PRIMARY KEY,
    equipment_id       BIGINT      NOT NULL,
    promoter_id        BIGINT      NOT NULL,
    checkout_at        TIMESTAMPTZ NOT NULL,
    expected_return_at TIMESTAMPTZ NOT NULL,
    returned_at        TIMESTAMPTZ,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_allocations_expected CHECK (expected_return_at > checkout_at),
    CONSTRAINT ck_allocations_returned CHECK (returned_at IS NULL OR returned_at > checkout_at),
    -- The same item can never be booked twice for overlapping periods, even by two admins at once.
    CONSTRAINT ex_allocations_no_overlap EXCLUDE USING gist (
        equipment_id WITH =,
        tstzrange(checkout_at, coalesce(returned_at, expected_return_at), '[)') WITH &&),
    CONSTRAINT fk_allocations_equipment FOREIGN KEY (equipment_id)
        REFERENCES equipment (equipment_id) ON DELETE CASCADE,
    CONSTRAINT fk_allocations_promoter FOREIGN KEY (promoter_id)
        REFERENCES promoters (account_id) ON DELETE RESTRICT
);

-- ---------- 9. EXPENSE: money spent, recorded by an admin, maybe for one item -----------------------
CREATE TABLE expenses (
    expense_id   BIGSERIAL     PRIMARY KEY,
    recorded_by  BIGINT        NOT NULL,
    equipment_id BIGINT,
    description  VARCHAR(300)  NOT NULL,
    amount       NUMERIC(14,2) NOT NULL,
    currency     VARCHAR(3)    NOT NULL,
    spent_on     DATE          NOT NULL DEFAULT current_date,
    category     VARCHAR(16)   NOT NULL,
    created_at   TIMESTAMPTZ   NOT NULL DEFAULT now(),
    CONSTRAINT ck_expenses_amount   CHECK (amount > 0),
    CONSTRAINT ck_expenses_currency CHECK (currency IN ('USD', 'LBP')),
    CONSTRAINT ck_expenses_category CHECK (category IN ('PRINTING', 'SUPPLIES', 'FOOD', 'TRANSPORT', 'EQUIPMENT', 'OTHER')),
    CONSTRAINT fk_expenses_admin FOREIGN KEY (recorded_by)
        REFERENCES admins (account_id) ON DELETE RESTRICT,
    CONSTRAINT fk_expenses_equipment FOREIGN KEY (equipment_id)
        REFERENCES equipment (equipment_id) ON DELETE SET NULL
);

-- ---------- 10. Check: the tables that now exist --------------------------------------------------
SELECT table_name,
       (SELECT count(*) FROM information_schema.columns c
         WHERE c.table_schema = 'public' AND c.table_name = t.table_name) AS columns,
       (SELECT count(*) FROM information_schema.table_constraints k
         WHERE k.table_schema = 'public' AND k.table_name = t.table_name
           AND k.constraint_type IN ('PRIMARY KEY', 'FOREIGN KEY', 'UNIQUE', 'CHECK')
           AND k.constraint_name NOT LIKE '%_not_null') AS constraints
FROM information_schema.tables t
WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
ORDER BY table_name;
-- Expected output:
--       table_name       | columns | constraints
-- -----------------------+---------+-------------
--  accounts              |       5 |           4
--  admins                |       3 |           3
--  equipment             |       7 |           5
--  equipment_allocations |       7 |           5
--  expenses              |       9 |           6
--  follow_ups            |       7 |           5
--  promoters             |       9 |           6
--  sponsors              |       7 |           3
--  sponsorships          |       9 |           6
--  voters                |       9 |           6
-- (10 rows)
-- (end of expected output)
