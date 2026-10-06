-- pgcrypto lets you create admin accounts directly in SQL with a bcrypt hash:
--   INSERT INTO admins (email, password_hash) VALUES ('admin@example.com', crypt('StrongPassword!', gen_salt('bf', 12)));
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE admins (
    id            BIGSERIAL PRIMARY KEY,
    email         VARCHAR(255) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    display_name  VARCHAR(120),
    created_at    TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX ux_admins_email ON admins (lower(email));

CREATE TABLE users (
    id             BIGSERIAL PRIMARY KEY,
    first_name     VARCHAR(80)  NOT NULL,
    last_name      VARCHAR(80)  NOT NULL,
    email          VARCHAR(255) NOT NULL,
    phone          VARCHAR(32)  NOT NULL,
    password_hash  VARCHAR(255) NOT NULL,
    email_verified BOOLEAN      NOT NULL DEFAULT FALSE,
    status         VARCHAR(16)  NOT NULL DEFAULT 'PENDING',
    created_at     TIMESTAMPTZ  NOT NULL DEFAULT now(),
    verified_at    TIMESTAMPTZ,
    reviewed_at    TIMESTAMPTZ,
    CONSTRAINT ck_users_status CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED'))
);
CREATE UNIQUE INDEX ux_users_email ON users (lower(email));

CREATE TABLE email_verification_tokens (
    id         BIGSERIAL PRIMARY KEY,
    user_id    BIGINT      NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    token_hash VARCHAR(64) NOT NULL UNIQUE,
    expires_at TIMESTAMPTZ NOT NULL,
    used_at    TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX ix_evt_user ON email_verification_tokens (user_id);

CREATE TABLE voters (
    id               BIGSERIAL PRIMARY KEY,
    full_name        VARCHAR(160) NOT NULL,
    phone            VARCHAR(32)  NOT NULL,
    phone_normalized VARCHAR(32)  NOT NULL,
    year_of_study    VARCHAR(16)  NOT NULL DEFAULT 'UNKNOWN',
    major            VARCHAR(16)  NOT NULL DEFAULT 'UNKNOWN',
    comment          VARCHAR(2000),
    promoter_id      BIGINT REFERENCES users (id) ON DELETE SET NULL,
    promoter_label   VARCHAR(160),
    source           VARCHAR(16)  NOT NULL DEFAULT 'FORM',
    created_at       TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT ck_voters_year CHECK (year_of_study IN ('UNKNOWN', 'FIRST', 'SECOND', 'THIRD', 'FOURTH', 'FIFTH')),
    CONSTRAINT ck_voters_major CHECK (major IN ('UNKNOWN', 'CHEMICAL', 'INDUSTRIAL', 'COMPUTER', 'ELECTRICAL',
                                                'MECHATRONICS', 'PETROLEUM', 'MECHANICAL')),
    CONSTRAINT ck_voters_source CHECK (source IN ('FORM', 'IMPORT'))
);
CREATE INDEX ix_voters_phone_normalized ON voters (phone_normalized);
CREATE INDEX ix_voters_promoter ON voters (promoter_id);
CREATE INDEX ix_voters_created ON voters (created_at);
