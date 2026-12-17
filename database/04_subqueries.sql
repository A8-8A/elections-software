-- 04_subqueries.sql
-- Nested and correlated subqueries, IN / NOT IN, EXISTS / NOT EXISTS, and division. Read-only.


-- 1. Nested: promoters who brought more voters than the average promoter.
SELECT p.first_name || ' ' || p.last_name AS promoter, count(*) AS voters
FROM promoters p
JOIN voters v ON v.promoter_id = p.account_id
GROUP BY p.account_id, p.first_name, p.last_name
HAVING count(*) > (SELECT count(*)::numeric / (SELECT count(*) FROM promoters) FROM voters)
ORDER BY voters DESC;


-- 2. Correlated: each voter's latest follow-up (their current status).
SELECT v.full_name, f.outcome, f.follow_up_date::date AS last_contact
FROM voters v
JOIN follow_ups f ON f.voter_id = v.voter_id
WHERE f.follow_up_date = (SELECT max(f2.follow_up_date)
                          FROM follow_ups f2
                          WHERE f2.voter_id = v.voter_id)
ORDER BY f.outcome, v.full_name;


-- 3. IN: voters brought by promoters that Karim Haddad reviewed.
SELECT full_name, promoter_id
FROM voters
WHERE promoter_id IN (SELECT account_id FROM promoters WHERE reviewed_by = 2)
ORDER BY promoter_id, full_name;


-- 4. NOT IN: active promoters who never checked out any equipment.
SELECT first_name, last_name
FROM promoters
WHERE status = 'APPROVED'
  AND account_id NOT IN (SELECT promoter_id FROM equipment_allocations);


-- 5. EXISTS: sponsors who gave money for a specific item.
SELECT first_name, last_name
FROM sponsors s
WHERE EXISTS (SELECT 1 FROM sponsorships sp
              WHERE sp.sponsor_id = s.sponsor_id AND sp.equipment_id IS NOT NULL);


-- 6. NOT EXISTS: voters nobody has followed up with yet.
SELECT full_name, source
FROM voters v
WHERE NOT EXISTS (SELECT 1 FROM follow_ups f WHERE f.voter_id = v.voter_id);


-- 7. Division ("for all"): promoters who used EVERY contact method (call, message, in person).
--    = there is no contact method that this promoter has not used.
SELECT p.first_name, p.last_name
FROM promoters p
WHERE NOT EXISTS (
    SELECT 1
    FROM (VALUES ('CALL'), ('MESSAGE'), ('IN_PERSON')) AS m(method)
    WHERE NOT EXISTS (
        SELECT 1 FROM follow_ups f
        WHERE f.made_by = p.account_id AND f.contact_method = m.method
    )
);
