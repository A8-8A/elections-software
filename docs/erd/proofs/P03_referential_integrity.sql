-- P03: Referential integrity on the only foreign key, voters.promoter_id -> users.id (Ch3).
\set ON_ERROR_STOP off
BEGIN;
\echo '-- 1. An entry pointing to a promoter that does not exist is rejected:'
SAVEPOINT s1; INSERT INTO voters (full_name, phone, phone_normalized, promoter_id) VALUES ('Ghost', '70111111', '70111111', 987654321); ROLLBACK TO s1;

\echo '-- 2. A NULL foreign key is accepted (optional participation of the promoter side):'
INSERT INTO voters (full_name, phone, phone_normalized, promoter_id) VALUES ('No promoter', '70111112', '70111112', NULL) RETURNING id, promoter_id;

\echo '-- 3. ON DELETE SET NULL: deleting a promoter keeps their entries but empties the FK:'
INSERT INTO users (first_name, last_name, email, phone, phone_normalized, password_hash) VALUES ('Del', 'Me', 'del.me@test.com', '70111113', '70111113', 'x');
INSERT INTO voters (full_name, phone, phone_normalized, promoter_id) SELECT 'Brought by Del', '70111114', '70111114', id FROM users WHERE email = 'del.me@test.com';
SELECT full_name, promoter_id IS NOT NULL AS has_promoter FROM voters WHERE full_name = 'Brought by Del';
DELETE FROM users WHERE email = 'del.me@test.com';
SELECT full_name, promoter_id IS NOT NULL AS has_promoter FROM voters WHERE full_name = 'Brought by Del';
ROLLBACK;
