-- P06: Functional dependencies that decide the normal forms (Ch5).
-- A -> B holds in this state if no value of A appears with two different values of B.
\echo '== voters: phone -> phone_normalized (expected to HOLD: normalization is a function of the typed phone) =='
SELECT count(*) AS phones_with_more_than_one_key
FROM (SELECT phone FROM voters GROUP BY phone HAVING count(DISTINCT phone_normalized) > 1) x;

\echo '== voters: phone_normalized -> phone (expected NOT to hold: one number, many spellings) =='
SELECT phone_normalized, count(DISTINCT phone) AS spellings, string_agg(DISTINCT phone, ' | ') AS examples
FROM voters GROUP BY phone_normalized HAVING count(DISTINCT phone) > 1
ORDER BY spellings DESC, phone_normalized LIMIT 5;

\echo '== users: phone -> phone_normalized (expected to HOLD) =='
SELECT count(*) AS phones_with_more_than_one_key
FROM (SELECT phone FROM users WHERE phone_normalized IS NOT NULL GROUP BY phone HAVING count(DISTINCT phone_normalized) > 1) x;

\echo '== The stored derived attribute equals the rule applied again in SQL (no update anomaly so far) =='
\ir _norm.sql
SELECT 'voters' AS relation, count(*) AS rows, count(*) FILTER (WHERE phone_normalized <> pg_temp.norm(phone)) AS mismatches FROM voters
UNION ALL
SELECT 'users', count(*), count(*) FILTER (WHERE phone_normalized <> pg_temp.norm(phone)) FROM users;
