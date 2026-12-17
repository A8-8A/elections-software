-- P11: Derived attributes (/isCounted, /isDuplicate, /votes, /duplicates) are NOT stored; they are computed.
-- Relational algebra definition (Ch6), with E = VOTERS:
--   First(E)   = ρ F (phone_normalized ℑ MIN(created_at, id) (E))           -- earliest entry per number
--   Counted(E) = E ⋉ First(E)          Duplicates(E) = E − Counted(E)
--   Votes      = promoter_id ℑ COUNT(id) (Counted(E))
-- In SQL the "earliest" is ordered by (created_at, id), exactly like VoterAnalysisService.
WITH ranked AS (SELECT v.*, row_number() OVER (PARTITION BY phone_normalized ORDER BY created_at, id) AS rn FROM voters v)
SELECT count(*) AS entries,
       count(*) FILTER (WHERE rn = 1) AS counted_votes,
       count(*) FILTER (WHERE rn > 1) AS duplicates,
       (SELECT count(DISTINCT phone_normalized) FROM voters) AS distinct_numbers
FROM ranked;

\echo '== Leaderboard (top 5) computed in SQL: counted votes and duplicates per promoter =='
WITH ranked AS (SELECT v.*, row_number() OVER (PARTITION BY phone_normalized ORDER BY created_at, id) AS rn FROM voters v)
SELECT u.id, u.first_name || ' ' || u.last_name AS promoter,
       count(*) FILTER (WHERE rn = 1) AS votes, count(*) FILTER (WHERE rn > 1) AS duplicates
FROM ranked r JOIN users u ON u.id = r.promoter_id
GROUP BY u.id ORDER BY votes DESC, u.id LIMIT 5;
