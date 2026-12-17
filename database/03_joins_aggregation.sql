-- 03_joins_aggregation.sql
-- Joins, GROUP BY / HAVING and set operations. Read-only.


-- 1. Inner join: first- and second-year voters with the promoter who brought them.
SELECT v.full_name AS voter, v.major, p.first_name || ' ' || p.last_name AS promoter
FROM voters v
JOIN promoters p ON p.account_id = v.promoter_id
WHERE v.year_of_study IN ('FIRST', 'SECOND')
ORDER BY promoter, voter;


-- 2. Left outer join: every promoter and how many voters they brought,
--    including promoters with none (they show 0).
SELECT p.first_name || ' ' || p.last_name AS promoter, count(v.voter_id) AS voters
FROM promoters p
LEFT JOIN voters v ON v.promoter_id = p.account_id
GROUP BY p.account_id, p.first_name, p.last_name
ORDER BY voters DESC;


-- 3. Full outer join: sponsors and the equipment they lent.
--    Shows sponsors who lent nothing and items no sponsor lent.
SELECT s.first_name || ' ' || s.last_name AS sponsor, e.name AS item_lent
FROM sponsors s
FULL JOIN equipment e ON e.lent_by_sponsor_id = s.sponsor_id
ORDER BY sponsor, item_lent;


-- 4. Self join: voters who were undecided and later confirmed.
SELECT v.full_name, f1.follow_up_date::date AS undecided_on, f2.follow_up_date::date AS confirmed_on
FROM follow_ups f1
JOIN follow_ups f2 ON f2.voter_id = f1.voter_id AND f2.follow_up_date > f1.follow_up_date
JOIN voters v ON v.voter_id = f1.voter_id
WHERE f1.outcome = 'UNDECIDED' AND f2.outcome = 'CONFIRMED'
ORDER BY confirmed_on;


-- 5. Self join: pairs of promoters reviewed by the same admin.
SELECT a.display_name AS reviewer, p1.first_name AS promoter_1, p2.first_name AS promoter_2
FROM promoters p1
JOIN promoters p2 ON p2.reviewed_by = p1.reviewed_by AND p2.account_id > p1.account_id
JOIN admins a ON a.account_id = p1.reviewed_by
ORDER BY reviewer, promoter_1, promoter_2;


-- 6. GROUP BY / HAVING: majors with at least 3 voters.
SELECT major, count(*) AS voters
FROM voters
WHERE major IS NOT NULL
GROUP BY major
HAVING count(*) >= 3
ORDER BY voters DESC;


-- 7. GROUP BY: money spent per category and currency, only categories over 100.
SELECT category, currency, sum(amount) AS total, count(*) AS expenses
FROM expenses
GROUP BY category, currency
HAVING sum(amount) > 100
ORDER BY currency, total DESC;


-- 8. UNION: one phone list of active promoters and sponsors.
SELECT first_name || ' ' || last_name AS name, phone, 'Promoter' AS role
FROM promoters WHERE status = 'APPROVED'
UNION
SELECT first_name || ' ' || last_name, phone, 'Sponsor'
FROM sponsors WHERE phone IS NOT NULL
ORDER BY role, name;


-- 9. INTERSECT: promoters who brought voters AND checked out equipment.
SELECT promoter_id FROM voters
INTERSECT
SELECT promoter_id FROM equipment_allocations
ORDER BY promoter_id;


-- 10. EXCEPT: voters never contacted again after the first meeting.
SELECT voter_id FROM voters
EXCEPT
SELECT voter_id FROM follow_ups WHERE contact_method IN ('CALL', 'MESSAGE')
ORDER BY voter_id;
