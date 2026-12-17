-- P10: users.phone_normalized is UNIQUE but NULLABLE. Ch5: "alternate keys must be declared UNIQUE and
-- NOT NULL explicitly" — so it is only a candidate key for the rows where it is filled.
-- The NULLs come from migration V3: accounts created before the rule that already shared a number.
SELECT count(*) AS accounts, count(phone_normalized) AS with_key, count(*) - count(phone_normalized) AS without_key
FROM users;

\echo '== Every account without a key shares its number with an older account that kept it =='
\ir _norm.sql
SELECT count(*) AS without_key,
       count(*) FILTER (WHERE EXISTS (SELECT 1 FROM users k WHERE k.phone_normalized = pg_temp.norm(n.phone)
                                       AND (k.created_at, k.id) < (n.created_at, n.id))) AS older_owner_found
FROM users n WHERE n.phone_normalized IS NULL;
