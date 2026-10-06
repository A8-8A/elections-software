-- Open sign-up: anyone can register (first name, last name, email, phone, password) and use the app right away.
-- No email verification and no admin approval. Admins can still revoke an account (status REJECTED) and restore it.

-- Everyone who was waiting (unverified or pending approval) becomes active.
UPDATE users SET status = 'APPROVED', reviewed_at = COALESCE(reviewed_at, now()) WHERE status = 'PENDING';

ALTER TABLE users DROP CONSTRAINT ck_users_status;
ALTER TABLE users ADD CONSTRAINT ck_users_status CHECK (status IN ('APPROVED', 'REJECTED'));
ALTER TABLE users ALTER COLUMN status SET DEFAULT 'APPROVED';

ALTER TABLE users DROP COLUMN email_verified;
ALTER TABLE users DROP COLUMN verified_at;

DROP TABLE email_verification_tokens;
