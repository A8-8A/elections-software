-- P07: Is VOTERS a table of people, or of reports ("entries") about people?
-- If it were people, phone_normalized (the person's identifier) would determine name, year and major.
\echo '== phone_normalized -> full_name / year_of_study / major / promoter_id: how often do these FDs break? =='
SELECT count(*) AS numbers,
       count(*) FILTER (WHERE names > 1)     AS with_different_names,
       count(*) FILTER (WHERE years > 1)     AS with_different_years,
       count(*) FILTER (WHERE majors > 1)    AS with_different_majors,
       count(*) FILTER (WHERE promoters > 1) AS reported_by_several_promoters
FROM (SELECT phone_normalized, count(DISTINCT full_name) names, count(DISTINCT year_of_study) years,
             count(DISTINCT major) majors, count(DISTINCT promoter_id) promoters
      FROM voters GROUP BY phone_normalized) g;

\echo '== Example: one person, several reports by different promoters =='
SELECT v.phone_normalized, v.full_name, v.year_of_study, v.major, coalesce(u.first_name || ' ' || u.last_name, v.promoter_label) AS brought_by, v.created_at
FROM voters v LEFT JOIN users u ON u.id = v.promoter_id
WHERE v.phone_normalized = (SELECT phone_normalized FROM voters WHERE source = 'FORM'
                            GROUP BY phone_normalized HAVING count(DISTINCT promoter_id) > 1 AND count(DISTINCT full_name) > 1
                            ORDER BY phone_normalized LIMIT 1)
ORDER BY v.created_at, v.id;

\echo '== Why (phone_normalized, promoter_id) cannot be the key: the same promoter reports the same number again =='
SELECT count(*) AS same_promoter_same_number_groups
FROM (SELECT promoter_id, phone_normalized FROM voters WHERE promoter_id IS NOT NULL GROUP BY 1, 2 HAVING count(*) > 1) x;

\echo '== (phone_normalized, promoter_id, created_at) happens to be unique in this state, but nothing guarantees it =='
SELECT count(*) AS repeated_triples
FROM (SELECT phone_normalized, promoter_id, created_at FROM voters GROUP BY 1, 2, 3 HAVING count(*) > 1) x;
