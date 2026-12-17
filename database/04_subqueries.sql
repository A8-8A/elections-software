-- =====================================================================================================
-- 04_subqueries.sql  -  Nested, correlated, IN / NOT IN, EXISTS / NOT EXISTS, and "for all" (division)
-- Read-only: run as many times as you like after 02_data.sql.
--   psql -d elections -f 04_subqueries.sql
-- Each query is followed by the output it gives on the data of 02_data.sql.
-- =====================================================================================================
SET TIME ZONE 'Asia/Beirut';

-- -----------------------------------------------------------------------------------------------------
-- S1  NESTED (non-correlated) subquery in HAVING: promoters who brought more voters than the average
--     promoter. The inner query runs once and returns a single number (3.0).
-- -----------------------------------------------------------------------------------------------------
SELECT p.first_name || ' ' || p.last_name AS promoter,
       count(*)                           AS voters_brought
FROM promoters p
JOIN voters v ON v.promoter_id = p.account_id
GROUP BY p.account_id, p.first_name, p.last_name
HAVING count(*) > (SELECT avg(per_promoter)
                   FROM (SELECT count(v2.voter_id) AS per_promoter
                         FROM promoters p2 LEFT JOIN voters v2 ON v2.promoter_id = p2.account_id
                         GROUP BY p2.account_id) t)
ORDER BY voters_brought DESC;
-- Expected output:
--    promoter    | voters_brought
-- ---------------+----------------
--  Ali Hamdan    |              6
--  Lea Abi Nader |              5
--  Omar Itani    |              4
--  Nour El Hajj  |              4
-- (4 rows)
-- (end of expected output)

-- -----------------------------------------------------------------------------------------------------
-- S2  CORRELATED subquery: each voter's CURRENT status = the outcome of their latest follow-up.
--     The inner query refers to the outer row (f.voter_id = v.voter_id), so it is re-evaluated per voter.
--     Here: voters whose current status is not CONFIRMED (the people to call before election day).
-- -----------------------------------------------------------------------------------------------------
SELECT v.voter_id, v.full_name, v.phone,
       coalesce((SELECT f.outcome FROM follow_ups f
                 WHERE f.voter_id = v.voter_id
                 ORDER BY f.follow_up_date DESC, f.follow_up_id DESC
                 LIMIT 1), 'NOT_FOLLOWED_UP') AS current_status
FROM voters v
WHERE coalesce((SELECT f.outcome FROM follow_ups f
                WHERE f.voter_id = v.voter_id
                ORDER BY f.follow_up_date DESC, f.follow_up_id DESC
                LIMIT 1), 'NOT_FOLLOWED_UP') <> 'CONFIRMED'
ORDER BY current_status, v.voter_id;
-- Expected output:
--  voter_id |    full_name     |      phone      | current_status
-- ----------+------------------+-----------------+-----------------
--         5 | Mohamad Srour    | 81 550 670      | DECLINED
--        13 | Wael Chehab      | 03 774 260      | DECLINED
--        24 | Youssef Shami    | 81 266 048      | DECLINED
--        14 | Celine Matar     | 71 489 307      | NOT_FOLLOWED_UP
--        22 | Khaled Baydoun   | 76 588 201      | NOT_FOLLOWED_UP
--        30 | Marc Azar        | 03 615 208      | NOT_FOLLOWED_UP
--         3 | Hussein Zein     | +961 76 300 412 | NO_ANSWER
--        10 | Joelle Rizk      | 78 220 693      | NO_ANSWER
--        11 | Bilal Hammoud    | 70 105 846      | UNDECIDED
--        18 | Samer Khalil     | 81 140 776      | UNDECIDED
--        27 | Stephanie Ghanem | 71 903 226      | UNDECIDED
-- (11 rows)
-- (end of expected output)

-- -----------------------------------------------------------------------------------------------------
-- S3  CORRELATED subquery (2): voters who are newer than the average voter of THEIR OWN promoter
--     (compares each row with an aggregate of its own group).
-- -----------------------------------------------------------------------------------------------------
SELECT v.full_name, v.promoter_id, v.created_at::date AS recorded_on
FROM voters v
WHERE v.created_at > (SELECT to_timestamp(avg(extract(epoch FROM v2.created_at)))
                      FROM voters v2 WHERE v2.promoter_id = v.promoter_id)
ORDER BY v.promoter_id, v.created_at;
-- Expected output:
--     full_name     | promoter_id | recorded_on
-- ------------------+-------------+-------------
--  Mohamad Srour    |           4 | 2026-10-06
--  Rita Bou Saab    |           4 | 2026-10-09
--  Joelle Rizk      |           5 | 2026-10-08
--  Bilal Hammoud    |           5 | 2026-10-12
--  Celine Matar     |           6 | 2026-10-15
--  Fadi Younes      |           6 | 2026-10-20
--  Samer Khalil     |           7 | 2026-10-10
--  Nadine Saliba    |           7 | 2026-10-14
--  Lara Haddad      |           8 | 2026-10-11
--  Khaled Baydoun   |           8 | 2026-10-15
--  Rasha Nasr       |           9 | 2026-10-19
--  Stephanie Ghanem |          10 | 2026-10-22
--  Aya Sabbagh      |          11 | 2026-10-25
-- (13 rows)
-- (end of expected output)

-- -----------------------------------------------------------------------------------------------------
-- S4  IN: voters brought by promoters whom Karim Haddad reviewed.
-- -----------------------------------------------------------------------------------------------------
SELECT v.full_name, v.major, v.promoter_id
FROM voters v
WHERE v.promoter_id IN (SELECT p.account_id
                        FROM promoters p JOIN admins a ON a.account_id = p.reviewed_by
                        WHERE a.display_name = 'Karim Haddad')
ORDER BY v.promoter_id, v.full_name;
-- Expected output:
--     full_name     |         major          | promoter_id
-- ------------------+------------------------+-------------
--  Dana Fares       | Computer Engineering   |           7
--  Nadine Saliba    | Industrial Engineering |           7
--  Rami Tannous     | Mechanical Engineering |           7
--  Samer Khalil     | Civil Engineering      |           7
--  Khaled Baydoun   | NULL                   |           8
--  Lara Haddad      | Computer Engineering   |           8
--  Tarek Moussa     | Electrical Engineering |           8
--  Hassan Fawaz     | Petroleum Engineering  |          10
--  Stephanie Ghanem | Civil Engineering      |          10
--  Marc Azar        | Electrical Engineering |          12
-- (10 rows)
-- (end of expected output)

-- -----------------------------------------------------------------------------------------------------
-- S5  NOT IN: active promoters who were never given any equipment.
--     (Safe here because equipment_allocations.promoter_id is NOT NULL: a NULL in the list would make
--      NOT IN return nothing.)
-- -----------------------------------------------------------------------------------------------------
SELECT p.account_id, p.first_name || ' ' || p.last_name AS promoter
FROM promoters p
WHERE p.status = 'APPROVED'
  AND p.account_id NOT IN (SELECT promoter_id FROM equipment_allocations)
ORDER BY p.account_id;
-- Expected output:
--  account_id |   promoter
-- ------------+--------------
--          10 | Hadi Sleiman
--          13 | Tala Barakat
-- (2 rows)
-- (end of expected output)

-- -----------------------------------------------------------------------------------------------------
-- S6  EXISTS: sponsors who financed an item that is now DAMAGED or FAIR (to ask them about repairs),
--     or who lent such an item themselves.
-- -----------------------------------------------------------------------------------------------------
SELECT s.sponsor_id, s.first_name || ' ' || s.last_name AS sponsor, coalesce(s.phone, s.email) AS contact
FROM sponsors s
WHERE EXISTS (SELECT 1 FROM sponsorships sp JOIN equipment e ON e.equipment_id = sp.equipment_id
              WHERE sp.sponsor_id = s.sponsor_id AND e.condition IN ('DAMAGED', 'FAIR'))
   OR EXISTS (SELECT 1 FROM equipment e
              WHERE e.lent_by_sponsor_id = s.sponsor_id AND e.condition IN ('DAMAGED', 'FAIR'))
ORDER BY s.sponsor_id;
-- Expected output:
--  sponsor_id |    sponsor    |         contact
-- ------------+---------------+-------------------------
--           4 | Hiba Ramadan  | 76 500 600
--           6 | Carla Bustros | carla.bustros@gmail.com
-- (2 rows)
-- (end of expected output)

-- -----------------------------------------------------------------------------------------------------
-- S7  NOT EXISTS: voters with no follow-up at all (nobody has spoken to them since they were recorded;
--     typically imported rows).
-- -----------------------------------------------------------------------------------------------------
SELECT v.voter_id, v.full_name, v.source, p.first_name || ' ' || p.last_name AS promoter
FROM voters v JOIN promoters p ON p.account_id = v.promoter_id
WHERE NOT EXISTS (SELECT 1 FROM follow_ups f WHERE f.voter_id = v.voter_id)
ORDER BY v.voter_id;
-- Expected output:
--  voter_id |   full_name    | source |   promoter
-- ----------+----------------+--------+--------------
--        14 | Celine Matar   | IMPORT | Omar Itani
--        22 | Khaled Baydoun | IMPORT | Jad Fakhoury
--        30 | Marc Azar      | FORM   | Elie Nassar
-- (3 rows)
-- (end of expected output)

-- -----------------------------------------------------------------------------------------------------
-- S8  "FOR ALL" (relational DIVISION): promoters who have used EVERY contact method (CALL, MESSAGE and
--     IN_PERSON) with their own voters.
--     Read as: there is NO contact method for which there does NOT EXIST a follow-up by this promoter.
-- -----------------------------------------------------------------------------------------------------
SELECT p.account_id, p.first_name || ' ' || p.last_name AS promoter
FROM promoters p
WHERE NOT EXISTS (
        SELECT 1
        FROM (VALUES ('CALL'), ('MESSAGE'), ('IN_PERSON')) AS m(method)       -- the divisor: all methods
        WHERE NOT EXISTS (
                SELECT 1 FROM follow_ups f
                WHERE f.made_by = p.account_id
                  AND f.contact_method = m.method))
ORDER BY p.account_id;
-- Expected output:
--  account_id |   promoter
-- ------------+---------------
--           4 | Ali Hamdan
--           5 | Lea Abi Nader
-- (2 rows)
-- (end of expected output)

-- -----------------------------------------------------------------------------------------------------
-- S9  "FOR ALL" checked the other way (same division with GROUP BY / HAVING count = count of divisor):
--     gives the same promoters as S8, which is a useful test that S8 is right.
-- -----------------------------------------------------------------------------------------------------
SELECT p.account_id, p.first_name || ' ' || p.last_name AS promoter
FROM promoters p JOIN follow_ups f ON f.made_by = p.account_id
GROUP BY p.account_id, p.first_name, p.last_name
HAVING count(DISTINCT f.contact_method) = (SELECT count(*) FROM (VALUES ('CALL'), ('MESSAGE'), ('IN_PERSON')) m(x))
ORDER BY p.account_id;
-- Expected output:
--  account_id |   promoter
-- ------------+---------------
--           4 | Ali Hamdan
--           5 | Lea Abi Nader
-- (2 rows)
-- (end of expected output)

-- -----------------------------------------------------------------------------------------------------
-- S10 Complex query (CTE + window function + subquery in FROM): the best promoter of each major,
--     ranked by confirmed voters (current status), ties broken by total voters.
-- -----------------------------------------------------------------------------------------------------
WITH status AS (
    SELECT v.voter_id, v.promoter_id, initcap(lower(btrim(v.major))) AS major,
           (SELECT f.outcome FROM follow_ups f WHERE f.voter_id = v.voter_id
            ORDER BY f.follow_up_date DESC, f.follow_up_id DESC LIMIT 1) AS outcome
    FROM voters v
    WHERE v.major IS NOT NULL
), per_promoter AS (
    SELECT major, promoter_id,
           count(*)                                    AS voters,
           count(*) FILTER (WHERE outcome = 'CONFIRMED') AS confirmed
    FROM status
    GROUP BY major, promoter_id
)
SELECT major, promoter, voters, confirmed
FROM (SELECT pp.*, p.first_name || ' ' || p.last_name AS promoter,
             rank() OVER (PARTITION BY pp.major ORDER BY pp.confirmed DESC, pp.voters DESC) AS rnk
      FROM per_promoter pp JOIN promoters p ON p.account_id = pp.promoter_id) ranked
WHERE rnk = 1
ORDER BY major, promoter;
-- Expected output:
--           major           |   promoter    | voters | confirmed
-- --------------------------+---------------+--------+-----------
--  Chemical Engineering     | Omar Itani    |      1 |         1
--  Chemical Engineering     | Sara Mansour  |      1 |         1
--  Civil Engineering        | Ali Hamdan    |      1 |         1
--  Computer Engineering     | Ali Hamdan    |      2 |         1
--  Computer Engineering     | Lea Abi Nader |      2 |         1
--  Electrical Engineering   | Jad Fakhoury  |      1 |         1
--  Electrical Engineering   | Omar Itani    |      1 |         1
--  Industrial Engineering   | Ali Hamdan    |      1 |         1
--  Industrial Engineering   | Nour El Hajj  |      1 |         1
--  Industrial Engineering   | Yara Chamoun  |      1 |         1
--  Mechanical Engineering   | Ali Hamdan    |      1 |         1
--  Mechanical Engineering   | Nour El Hajj  |      1 |         1
--  Mechatronics Engineering | Lea Abi Nader |      1 |         1
--  Mechatronics Engineering | Sara Mansour  |      1 |         1
--  Petroleum Engineering    | Hadi Sleiman  |      1 |         1
--  Petroleum Engineering    | Lea Abi Nader |      1 |         1
-- (16 rows)
-- (end of expected output)
