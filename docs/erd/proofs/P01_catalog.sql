-- P01: The schema as the DBMS catalog (data dictionary) records it — Ch4 "Metadata & Catalog".
-- Run on a database created only by the Flyway migrations V1..V3.
\echo '== Relations (tables) and their degree (number of attributes) =='
SELECT table_name AS relation, count(*) AS degree
FROM information_schema.columns WHERE table_schema = 'public' AND table_name <> 'flyway_schema_history'
GROUP BY table_name ORDER BY table_name;

\echo '== Attributes, domains (data types) and NULL rules =='
SELECT table_name AS relation, column_name AS attribute, data_type AS domain,
       character_maximum_length AS max_len, is_nullable, column_default
FROM information_schema.columns WHERE table_schema = 'public' AND table_name <> 'flyway_schema_history'
ORDER BY table_name, ordinal_position;

\echo '== Integrity constraints (p = primary key, f = foreign key, c = check/domain) =='
SELECT conrelid::regclass AS relation, conname AS constraint_name, contype AS type, pg_get_constraintdef(oid) AS definition
FROM pg_constraint WHERE connamespace = 'public'::regnamespace AND conrelid::regclass::text <> 'flyway_schema_history'
ORDER BY 1, 3, 2;

\echo '== Unique indexes = alternate (candidate) keys; other indexes = internal schema access paths =='
SELECT tablename AS relation, indexname, indexdef FROM pg_indexes
WHERE schemaname = 'public' AND tablename <> 'flyway_schema_history' ORDER BY 1, 2;
