-- 01_schema.sql
-- Creates all tables for the Election Promoter Platform.
-- Safe to run again: it drops everything first.

DROP TABLE IF EXISTS promoter_status_log, expenses, equipment_allocations, sponsorships, equipment,
    sponsors, follow_ups, voters, promoters, admins, accounts CASCADE;

CREATE EXTENSION IF NOT EXISTS pgcrypto;    -- bcrypt password hashes (crypt / gen_salt)
CREATE EXTENSION IF NOT EXISTS btree_gist;  -- needed by the "no overlapping bookings" constraint


-- Every login (admin or promoter) is an account.
CREATE TABLE accounts (
    account_id    BIGSERIAL PRIMARY KEY,
    email         VARCHAR(255) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    account_type  VARCHAR(16)  NOT NULL CHECK (account_type IN ('ADMIN', 'PROMOTER')),
    created_at    TIMESTAMPTZ  NOT NULL DEFAULT now(),
    UNIQUE (account_id, account_type)
);
CREATE UNIQUE INDEX ux_accounts_email ON accounts (lower(email));

-- Admin and promoter share the account's id. The (id, type) foreign key makes sure an account
-- is either an admin or a promoter, never both.
CREATE TABLE admins (
    account_id   BIGINT PRIMARY KEY,
    account_type VARCHAR(16) NOT NULL DEFAULT 'ADMIN' CHECK (account_type = 'ADMIN'),
    display_name VARCHAR(120),
    FOREIGN KEY (account_id, account_type) REFERENCES accounts (account_id, account_type) ON DELETE CASCADE
);

CREATE TABLE promoters (
    account_id       BIGINT PRIMARY KEY,
    account_type     VARCHAR(16) NOT NULL DEFAULT 'PROMOTER' CHECK (account_type = 'PROMOTER'),
    first_name       VARCHAR(80) NOT NULL,
    last_name        VARCHAR(80) NOT NULL,
    phone            VARCHAR(32) NOT NULL,
    phone_normalized VARCHAR(32) NOT NULL,
    status           VARCHAR(16) NOT NULL DEFAULT 'APPROVED' CHECK (status IN ('APPROVED', 'REJECTED')),
    reviewed_by      BIGINT NOT NULL REFERENCES admins (account_id) ON DELETE RESTRICT,
    reviewed_at      TIMESTAMPTZ,
    FOREIGN KEY (account_id, account_type) REFERENCES accounts (account_id, account_type) ON DELETE CASCADE
);
-- Only one active promoter per phone number.
CREATE UNIQUE INDEX ux_promoters_phone_active ON promoters (phone_normalized) WHERE status = 'APPROVED';

CREATE TABLE voters (
    voter_id         BIGSERIAL PRIMARY KEY,
    full_name        VARCHAR(160) NOT NULL,
    phone            VARCHAR(32)  NOT NULL,
    phone_normalized VARCHAR(32)  NOT NULL UNIQUE,   -- a person can only be recorded once
    year_of_study    VARCHAR(16)  NOT NULL DEFAULT 'UNKNOWN'
                     CHECK (year_of_study IN ('UNKNOWN', 'FIRST', 'SECOND', 'THIRD', 'FOURTH', 'FIFTH')),
    major            VARCHAR(80),
    source           VARCHAR(16)  NOT NULL DEFAULT 'FORM' CHECK (source IN ('FORM', 'IMPORT')),
    created_at       TIMESTAMPTZ  NOT NULL DEFAULT now(),
    promoter_id      BIGINT NOT NULL REFERENCES promoters (account_id) ON DELETE RESTRICT
);

CREATE TABLE follow_ups (
    follow_up_id   BIGSERIAL PRIMARY KEY,
    voter_id       BIGINT NOT NULL REFERENCES voters (voter_id) ON DELETE CASCADE,
    made_by        BIGINT NOT NULL REFERENCES accounts (account_id) ON DELETE RESTRICT,
    follow_up_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    contact_method VARCHAR(16) NOT NULL CHECK (contact_method IN ('CALL', 'MESSAGE', 'IN_PERSON')),
    outcome        VARCHAR(16) NOT NULL CHECK (outcome IN ('CONFIRMED', 'UNDECIDED', 'DECLINED', 'NO_ANSWER')),
    note           VARCHAR(2000)
);

CREATE TABLE sponsors (
    sponsor_id       BIGSERIAL PRIMARY KEY,
    first_name       VARCHAR(80) NOT NULL,
    last_name        VARCHAR(80) NOT NULL,
    phone            VARCHAR(32),
    phone_normalized VARCHAR(32),
    email            VARCHAR(255),
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (phone IS NOT NULL OR email IS NOT NULL),
    CHECK ((phone IS NULL) = (phone_normalized IS NULL))
);
CREATE UNIQUE INDEX ux_sponsors_phone ON sponsors (phone_normalized) WHERE phone_normalized IS NOT NULL;
CREATE UNIQUE INDEX ux_sponsors_email ON sponsors (lower(email)) WHERE email IS NOT NULL;

CREATE TABLE equipment (
    equipment_id       BIGSERIAL PRIMARY KEY,
    lent_by_sponsor_id BIGINT REFERENCES sponsors (sponsor_id) ON DELETE RESTRICT,
    name               VARCHAR(120) NOT NULL,
    category           VARCHAR(60)  NOT NULL,
    condition          VARCHAR(16)  NOT NULL DEFAULT 'GOOD' CHECK (condition IN ('NEW', 'GOOD', 'FAIR', 'DAMAGED')),
    ownership_type     VARCHAR(16)  NOT NULL CHECK (ownership_type IN ('OWNED', 'BORROWED', 'RENTED')),
    created_at         TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CHECK (lent_by_sponsor_id IS NULL OR ownership_type = 'BORROWED')
);

CREATE TABLE sponsorships (
    sponsorship_id BIGSERIAL PRIMARY KEY,
    sponsor_id     BIGINT NOT NULL REFERENCES sponsors (sponsor_id) ON DELETE RESTRICT,
    recorded_by    BIGINT NOT NULL REFERENCES admins (account_id) ON DELETE RESTRICT,
    equipment_id   BIGINT REFERENCES equipment (equipment_id) ON DELETE SET NULL,
    amount         NUMERIC(14,2) NOT NULL CHECK (amount > 0),
    currency       VARCHAR(3)    NOT NULL CHECK (currency IN ('USD', 'LBP')),
    received_on    DATE          NOT NULL DEFAULT current_date,
    note           VARCHAR(500),
    created_at     TIMESTAMPTZ   NOT NULL DEFAULT now()
);

CREATE TABLE equipment_allocations (
    allocation_id      BIGSERIAL PRIMARY KEY,
    equipment_id       BIGINT NOT NULL REFERENCES equipment (equipment_id) ON DELETE CASCADE,
    promoter_id        BIGINT NOT NULL REFERENCES promoters (account_id) ON DELETE RESTRICT,
    checkout_at        TIMESTAMPTZ NOT NULL,
    expected_return_at TIMESTAMPTZ NOT NULL,
    returned_at        TIMESTAMPTZ,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (expected_return_at > checkout_at),
    CHECK (returned_at IS NULL OR returned_at > checkout_at),
    -- the same item can't be booked twice for overlapping times
    EXCLUDE USING gist (equipment_id WITH =,
                        tstzrange(checkout_at, coalesce(returned_at, expected_return_at)) WITH &&)
);

CREATE TABLE expenses (
    expense_id   BIGSERIAL PRIMARY KEY,
    recorded_by  BIGINT NOT NULL REFERENCES admins (account_id) ON DELETE RESTRICT,
    equipment_id BIGINT REFERENCES equipment (equipment_id) ON DELETE SET NULL,
    description  VARCHAR(300)  NOT NULL,
    amount       NUMERIC(14,2) NOT NULL CHECK (amount > 0),
    currency     VARCHAR(3)    NOT NULL CHECK (currency IN ('USD', 'LBP')),
    spent_on     DATE          NOT NULL DEFAULT current_date,
    category     VARCHAR(16)   NOT NULL
                 CHECK (category IN ('PRINTING', 'SUPPLIES', 'FOOD', 'TRANSPORT', 'EQUIPMENT', 'OTHER')),
    created_at   TIMESTAMPTZ   NOT NULL DEFAULT now()
);

-- Filled by a trigger (see 06) every time a promoter is revoked or restored.
CREATE TABLE promoter_status_log (
    log_id      BIGSERIAL PRIMARY KEY,
    promoter_id BIGINT NOT NULL REFERENCES promoters (account_id) ON DELETE CASCADE,
    old_status  VARCHAR(16) NOT NULL,
    new_status  VARCHAR(16) NOT NULL,
    changed_by  BIGINT REFERENCES admins (account_id) ON DELETE SET NULL,
    changed_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
