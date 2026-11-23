-- Create an admin account directly in the database (Neon console -> SQL Editor).
-- Run this AFTER the backend has started once (it creates the tables and enables pgcrypto).
-- The password is hashed with bcrypt by pgcrypto; the plain password is never stored.
-- An admin is an ACCOUNT (email + password) plus an ADMIN row with the same id, so both are inserted together.
-- The first admin you create also becomes the reviewer recorded for promoters who sign up on their own.

WITH new_account AS (
    INSERT INTO accounts (email, password_hash, account_type)
    VALUES ('admin@example.com', crypt('Choose-A-Strong-Password-1', gen_salt('bf', 10)), 'ADMIN')
    RETURNING account_id
)
INSERT INTO admins (account_id, display_name)
SELECT account_id, 'Admin' FROM new_account;

-- Change an admin password:
-- UPDATE accounts SET password_hash = crypt('New-Strong-Password-2', gen_salt('bf', 10))
-- WHERE lower(email) = 'admin@example.com' AND account_type = 'ADMIN';

-- Remove an admin (refused by the database if they reviewed promoters or recorded money; keep them in that case):
-- DELETE FROM accounts WHERE lower(email) = 'admin@example.com' AND account_type = 'ADMIN';
