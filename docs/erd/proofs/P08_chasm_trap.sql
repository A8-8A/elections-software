-- P08: Chasm trap (Ch2 Part 2, Appendix 2): the path ENTRY -> PROMOTER is optional (promoter_id NULLABLE).
-- An INNER JOIN silently drops entries that have no promoter; a LEFT OUTER JOIN keeps them (Solution 5).
SELECT (SELECT count(*) FROM voters)                                   AS all_entries,
       (SELECT count(*) FROM voters v JOIN users u ON u.id = v.promoter_id)      AS inner_join_rows,
       (SELECT count(*) FROM voters v LEFT JOIN users u ON u.id = v.promoter_id) AS left_join_rows,
       (SELECT count(*) FROM voters WHERE promoter_id IS NULL)          AS lost_by_inner_join;

\echo '== The entries that fall into the chasm, and what we still know about who brought them =='
SELECT id, full_name, source, promoter_label FROM voters WHERE promoter_id IS NULL ORDER BY id;

\echo '== promoter_id and promoter_label are never both filled (label only covers the missing path) =='
SELECT count(*) FILTER (WHERE promoter_id IS NOT NULL AND promoter_label IS NOT NULL) AS both_set,
       count(*) FILTER (WHERE promoter_id IS NULL AND promoter_label IS NOT NULL)     AS label_only,
       count(*) FILTER (WHERE promoter_id IS NULL AND promoter_label IS NULL)         AS neither
FROM voters;
