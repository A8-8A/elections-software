-- Create an admin account directly in the database (Neon console -> SQL Editor).
-- Run this AFTER the backend has started once (it creates the tables and enables pgcrypto).
-- The password is hashed with bcrypt by pgcrypto; the plain password is never stored.

INSERT INTO admins (email, password_hash, display_name)
VALUES ('admin@example.com', crypt('Choose-A-Strong-Password-1', gen_salt('bf', 12)), 'Engineering Tarbawi Admin');

-- Change an admin password:
-- UPDATE admins SET password_hash = crypt('New-Strong-Password-2', gen_salt('bf', 12)) WHERE lower(email) = 'admin@example.com';

-- Remove an admin:
-- DELETE FROM admins WHERE lower(email) = 'admin@example.com';
