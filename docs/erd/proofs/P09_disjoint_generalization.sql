-- P09: ADMIN and PROMOTER are two subclasses of one ACCOUNT superclass, mapped with Ch3 "Option 1"
-- (one relation per subclass). The design says they are DISJOINT (one email = one kind of account),
-- but two separate relations cannot enforce that by themselves:
\set ON_ERROR_STOP off
BEGIN;
INSERT INTO users (first_name, last_name, email, phone, phone_normalized, password_hash)
VALUES ('Both', 'Kinds', 'both@test.com', '70333331', '70333331', 'x');
\echo '-- An admin with the SAME email as a promoter is accepted by the database:'
INSERT INTO admins (email, password_hash) VALUES ('BOTH@test.com', 'x') RETURNING id, email;
SELECT 'users' AS relation, email FROM users WHERE lower(email) = 'both@test.com'
UNION ALL SELECT 'admins', email FROM admins WHERE lower(email) = 'both@test.com';
ROLLBACK;
\echo '(Only the application refuses it: AuthService.register checks admins.findByEmailIgnoreCase before inserting.)'
