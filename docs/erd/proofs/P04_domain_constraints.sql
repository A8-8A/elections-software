-- P04: Domain (general) constraints — each attribute only takes values from its domain (Ch2 "Attribute Domain", Ch3).
\set ON_ERROR_STOP off
BEGIN;
\echo '-- 1. yearOfStudy outside {UNKNOWN, FIRST..FIFTH}:'
SAVEPOINT s1; INSERT INTO voters (full_name, phone, phone_normalized, year_of_study) VALUES ('X', '70222221', '70222221', 'SIXTH'); ROLLBACK TO s1;
\echo '-- 2. major outside the 8 allowed values:'
SAVEPOINT s2; INSERT INTO voters (full_name, phone, phone_normalized, major) VALUES ('X', '70222222', '70222222', 'BIOLOGY'); ROLLBACK TO s2;
\echo '-- 3. status PENDING was removed from the domain by migration V2:'
SAVEPOINT s3; INSERT INTO users (first_name, last_name, email, phone, password_hash, status) VALUES ('X', 'Y', 'pending@test.com', '70222223', 'x', 'PENDING'); ROLLBACK TO s3;
\echo '-- 4. Name longer than its VARCHAR(160) domain:'
SAVEPOINT s4; INSERT INTO voters (full_name, phone, phone_normalized) VALUES (repeat('n', 161), '70222224', '70222224'); ROLLBACK TO s4;
\echo '-- 5. Defaults fill the domain value UNKNOWN when nothing is given:'
INSERT INTO voters (full_name, phone, phone_normalized) VALUES ('Defaults', '70222225', '70222225') RETURNING year_of_study, major, source;
ROLLBACK;
