-- P02: Entity integrity (PK can't be NULL) and alternate-key uniqueness — Ch3 "Integrity Constraints", Ch5 "Recall".
-- Every statement that should fail is wrapped in a SAVEPOINT; the whole script is rolled back.
\set ON_ERROR_STOP off
BEGIN;
INSERT INTO users (first_name, last_name, email, phone, phone_normalized, password_hash)
VALUES ('Proof', 'One', 'proof.one@test.com', '71 000 001', '71000001', 'x');

\echo '-- 1. A NULL primary key is rejected (entity integrity):'
SAVEPOINT s1; INSERT INTO users (id, first_name, last_name, email, phone, password_hash) VALUES (NULL, 'A', 'B', 'n@t.com', '70000009', 'x'); ROLLBACK TO s1;

\echo '-- 2. The same email in different capitals is rejected (alternate key lower(email)):'
SAVEPOINT s2; INSERT INTO users (first_name, last_name, email, phone, password_hash) VALUES ('A', 'B', 'PROOF.ONE@TEST.COM', '70000010', 'x'); ROLLBACK TO s2;

\echo '-- 3. The same normalized phone is rejected (alternate key phone_normalized):'
SAVEPOINT s3; INSERT INTO users (first_name, last_name, email, phone, phone_normalized, password_hash) VALUES ('A', 'B', 'other@test.com', '+961 71 000 001', '71000001', 'x'); ROLLBACK TO s3;

\echo '-- 4. ...but a NULL phone_normalized is accepted twice (a UNIQUE index does not forbid NULLs):'
INSERT INTO users (first_name, last_name, email, phone, password_hash) VALUES ('A', 'B', 'null1@test.com', '70000011', 'x');
INSERT INTO users (first_name, last_name, email, phone, password_hash) VALUES ('A', 'B', 'null2@test.com', '70000011', 'x');
SELECT email, phone, phone_normalized FROM users WHERE email LIKE 'null_@test.com';
ROLLBACK;
