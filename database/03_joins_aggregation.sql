-- =====================================================================================================
-- 03_joins_aggregation.sql  -  Joins (inner, outer, self), GROUP BY / HAVING, set operations
-- Read-only: run as many times as you like after 02_data.sql.
--   psql -d elections -f 03_joins_aggregation.sql
-- Each query is followed by the output it gives on the data of 02_data.sql.
-- =====================================================================================================
SET TIME ZONE 'Asia/Beirut';

-- -----------------------------------------------------------------------------------------------------
-- Q1  INNER JOIN (3 tables): every voter with the promoter who brought them and that promoter's email.
--     Only rows that match in all three tables are kept.
-- -----------------------------------------------------------------------------------------------------
SELECT v.voter_id,
       v.full_name                         AS voter,
       coalesce(v.major, '(unknown)')      AS major,
       p.first_name || ' ' || p.last_name  AS promoter,
       a.email                             AS promoter_email
FROM voters v
JOIN promoters p ON p.account_id = v.promoter_id
JOIN accounts  a ON a.account_id = p.account_id
WHERE v.year_of_study IN ('FIRST', 'SECOND')
ORDER BY v.voter_id;
-- Expected output:
--  voter_id |     voter     |          major           |   promoter    |    promoter_email
-- ----------+---------------+--------------------------+---------------+----------------------
--         1 | Karim Assaf   | Computer Engineering     | Ali Hamdan    | ali.hamdan@lau.edu
--         3 | Hussein Zein  | Electrical Engineering   | Ali Hamdan    | ali.hamdan@lau.edu
--         5 | Mohamad Srour | Computer Engineering     | Ali Hamdan    | ali.hamdan@lau.edu
--         7 | Georges Karam | Mechatronics Engineering | Lea Abi Nader | lea.abinader@lau.edu
--         8 | Lynn Harb     | Computer Engineering     | Lea Abi Nader | lea.abinader@lau.edu
--        11 | Bilal Hammoud | Civil Engineering        | Lea Abi Nader | lea.abinader@lau.edu
--        12 | Perla Daher   | Chemical Engineering     | Omar Itani    | omar.itani@lau.edu
--        16 | Rami Tannous  | Mechanical Engineering   | Nour El Hajj  | nour.elhajj@lau.edu
--        18 | Samer Khalil  | Civil Engineering        | Nour El Hajj  | nour.elhajj@lau.edu
--        20 | Tarek Moussa  | Electrical Engineering   | Jad Fakhoury  | jad.fakhoury@lau.edu
--        21 | Lara Haddad   | Computer Engineering     | Jad Fakhoury  | jad.fakhoury@lau.edu
--        25 | Rasha Nasr    | Chemical Engineering     | Sara Mansour  | sara.mansour@lau.edu
--        26 | Hassan Fawaz  | Petroleum Engineering    | Hadi Sleiman  | hadi.sleiman@lau.edu
--        29 | Aya Sabbagh   | Industrial Engineering   | Yara Chamoun  | yara.chamoun@lau.edu
-- (14 rows)
-- (end of expected output)

-- -----------------------------------------------------------------------------------------------------
-- Q2  LEFT OUTER JOIN + GROUP BY: every promoter with how many voters they brought, INCLUDING promoters
--     who brought none (Tala), which an inner join would drop. count(v.voter_id) counts 0 for them.
-- -----------------------------------------------------------------------------------------------------
SELECT p.account_id,
       p.first_name || ' ' || p.last_name AS promoter,
       p.status,
       count(v.voter_id)                  AS voters_brought,
       min(v.created_at)::date            AS first_voter,
       max(v.created_at)::date            AS last_voter
FROM promoters p
LEFT JOIN voters v ON v.promoter_id = p.account_id
GROUP BY p.account_id, p.first_name, p.last_name, p.status
ORDER BY voters_brought DESC, promoter;
-- Expected output:
--  account_id |   promoter    |  status  | voters_brought | first_voter | last_voter
-- ------------+---------------+----------+----------------+-------------+------------
--           4 | Ali Hamdan    | APPROVED |              6 | 2026-10-01  | 2026-10-09
--           5 | Lea Abi Nader | APPROVED |              5 | 2026-10-02  | 2026-10-12
--           7 | Nour El Hajj  | APPROVED |              4 | 2026-10-04  | 2026-10-14
--           6 | Omar Itani    | APPROVED |              4 | 2026-10-03  | 2026-10-20
--           8 | Jad Fakhoury  | APPROVED |              3 | 2026-10-05  | 2026-10-15
--           9 | Sara Mansour  | APPROVED |              3 | 2026-10-09  | 2026-10-19
--          10 | Hadi Sleiman  | APPROVED |              2 | 2026-10-16  | 2026-10-22
--          11 | Yara Chamoun  | APPROVED |              2 | 2026-10-18  | 2026-10-25
--          12 | Elie Nassar   | REJECTED |              1 | 2026-10-20  | 2026-10-20
--          13 | Tala Barakat  | APPROVED |              0 | NULL        | NULL
-- (10 rows)
-- (end of expected output)

-- -----------------------------------------------------------------------------------------------------
-- Q3  FULL OUTER JOIN: money sponsored for each item vs. money spent on it (USD only). Items that were
--     sponsored but never paid for, and paid for but never sponsored, both appear (NULL on the other side).
-- -----------------------------------------------------------------------------------------------------
SELECT coalesce(s.equipment_id, x.equipment_id)      AS equipment_id,
       e.name,
       s.sponsored                                   AS sponsored_usd,   -- NULL: never sponsored
       x.spent                                       AS spent_usd,       -- NULL: nothing spent on it
       coalesce(s.sponsored, 0) - coalesce(x.spent, 0) AS difference_usd
FROM (SELECT equipment_id, sum(amount) AS sponsored
        FROM sponsorships WHERE currency = 'USD' AND equipment_id IS NOT NULL GROUP BY equipment_id) s
FULL OUTER JOIN
     (SELECT equipment_id, sum(amount) AS spent
        FROM expenses WHERE currency = 'USD' AND equipment_id IS NOT NULL GROUP BY equipment_id) x
     ON x.equipment_id = s.equipment_id
JOIN equipment e ON e.equipment_id = coalesce(s.equipment_id, x.equipment_id)
ORDER BY equipment_id;
-- Expected output:
--  equipment_id |            name             | sponsored_usd | spent_usd | difference_usd
-- --------------+-----------------------------+---------------+-----------+----------------
--             1 | JBL PartyBox 310 speaker    |        250.00 |    399.00 |        -149.00
--             2 | Epson EcoTank L3250 printer |        180.00 |    225.00 |         -45.00
--             3 | Pop-up canopy tent 3x3 m    |        200.00 |      NULL |         200.00
--             5 | Wireless microphone set     |        120.00 |    110.00 |          10.00
--             7 | Roll-up banner stand        |          NULL |     15.00 |         -15.00
--             8 | Megaphone 25 W              |         60.00 |     55.00 |           5.00
-- (6 rows)
-- (end of expected output)

-- -----------------------------------------------------------------------------------------------------
-- Q4  SELF JOIN: voters who changed their mind. follow_ups is joined with itself: f1 is an earlier
--     contact and f2 the very next contact with the same voter, with a different outcome.
-- -----------------------------------------------------------------------------------------------------
SELECT v.full_name                AS voter,
       f1.outcome                 AS before,
       f2.outcome                 AS after,
       f1.follow_up_date::date    AS from_date,
       f2.follow_up_date::date    AS to_date,
       f2.contact_method          AS how
FROM follow_ups f1
JOIN follow_ups f2 ON f2.voter_id = f1.voter_id
                  AND f2.follow_up_date > f1.follow_up_date
                  AND f2.outcome <> f1.outcome
JOIN voters v      ON v.voter_id = f1.voter_id
WHERE NOT EXISTS (SELECT 1 FROM follow_ups m                    -- nothing in between: f2 is the next one
                  WHERE m.voter_id = f1.voter_id
                    AND m.follow_up_date > f1.follow_up_date AND m.follow_up_date < f2.follow_up_date)
ORDER BY f2.follow_up_date;
-- Expected output:
--      voter     |  before   |   after   | from_date  |  to_date   |   how
-- ---------------+-----------+-----------+------------+------------+---------
--  Maria Gemayel | UNDECIDED | CONFIRMED | 2026-10-01 | 2026-10-20 | CALL
--  Lynn Harb     | UNDECIDED | CONFIRMED | 2026-10-04 | 2026-10-25 | CALL
--  Mohamad Srour | UNDECIDED | DECLINED  | 2026-10-06 | 2026-10-28 | CALL
--  Wael Chehab   | UNDECIDED | DECLINED  | 2026-10-07 | 2026-10-30 | MESSAGE
--  Lara Haddad   | UNDECIDED | CONFIRMED | 2026-10-11 | 2026-11-08 | MESSAGE
--  Hussein Zein  | CONFIRMED | NO_ANSWER | 2026-10-02 | 2026-11-12 | CALL
--  Joelle Rizk   | CONFIRMED | NO_ANSWER | 2026-10-08 | 2026-11-14 | CALL
-- (7 rows)
-- (end of expected output)

-- -----------------------------------------------------------------------------------------------------
-- Q5  SELF JOIN (2): pairs of promoters reviewed by the same admin (each pair once: p1 < p2).
-- -----------------------------------------------------------------------------------------------------
SELECT ad.display_name                     AS reviewer,
       p1.first_name || ' ' || p1.last_name AS promoter_1,
       p2.first_name || ' ' || p2.last_name AS promoter_2
FROM promoters p1
JOIN promoters p2 ON p2.reviewed_by = p1.reviewed_by AND p2.account_id > p1.account_id
JOIN admins ad    ON ad.account_id = p1.reviewed_by
WHERE p1.reviewed_by = 2
ORDER BY promoter_1, promoter_2;
-- Expected output:
--    reviewer   |  promoter_1  |  promoter_2
-- --------------+--------------+--------------
--  Karim Haddad | Hadi Sleiman | Elie Nassar
--  Karim Haddad | Jad Fakhoury | Elie Nassar
--  Karim Haddad | Jad Fakhoury | Hadi Sleiman
--  Karim Haddad | Nour El Hajj | Elie Nassar
--  Karim Haddad | Nour El Hajj | Hadi Sleiman
--  Karim Haddad | Nour El Hajj | Jad Fakhoury
-- (6 rows)
-- (end of expected output)

-- -----------------------------------------------------------------------------------------------------
-- Q6  GROUP BY / HAVING: majors with at least 3 voters. Spellings that differ only in case/spaces are
--     grouped together (lower(btrim(...))), like the app's statistics. HAVING filters whole groups,
--     WHERE (major IS NOT NULL) filters rows before grouping.
-- -----------------------------------------------------------------------------------------------------
SELECT initcap(lower(btrim(major)))                                AS major,
       count(*)                                                    AS voters,
       count(*) FILTER (WHERE year_of_study IN ('FIRST', 'SECOND')) AS first_or_second_year,
       round(100.0 * count(*) / (SELECT count(*) FROM voters), 1)  AS pct_of_all_voters
FROM voters
WHERE major IS NOT NULL
GROUP BY lower(btrim(major)), initcap(lower(btrim(major)))
HAVING count(*) >= 3
ORDER BY voters DESC, major;
-- Expected output:
--          major          | voters | first_or_second_year | pct_of_all_voters
-- ------------------------+--------+----------------------+-------------------
--  Computer Engineering   |      7 |                    4 |              23.3
--  Civil Engineering      |      4 |                    2 |              13.3
--  Electrical Engineering |      4 |                    2 |              13.3
--  Mechanical Engineering |      4 |                    1 |              13.3
--  Industrial Engineering |      3 |                    1 |              10.0
-- (5 rows)
-- (end of expected output)

-- -----------------------------------------------------------------------------------------------------
-- Q7  GROUP BY + HAVING on a join: the money position per currency (received, spent, balance).
--     Currencies are never converted. HAVING keeps only currencies with more than 3 movements.
-- -----------------------------------------------------------------------------------------------------
SELECT currency,
       sum(amount) FILTER (WHERE kind = 'IN')  AS received,
       sum(amount) FILTER (WHERE kind = 'OUT') AS spent,
       sum(CASE kind WHEN 'IN' THEN amount ELSE -amount END) AS balance,
       count(*)                                AS movements
FROM (SELECT currency, amount, 'IN'  AS kind FROM sponsorships
      UNION ALL
      SELECT currency, amount, 'OUT' AS kind FROM expenses) m
GROUP BY currency
HAVING count(*) > 3
ORDER BY currency;
-- Expected output:
--  currency |  received   |   spent    |   balance   | movements
-- ----------+-------------+------------+-------------+-----------
--  LBP      | 16200000.00 | 5400000.00 | 10800000.00 |         6
--  USD      |     1610.00 |     967.00 |      643.00 |        16
-- (2 rows)
-- (end of expected output)

-- -----------------------------------------------------------------------------------------------------
-- Q8  SET OPERATION - UNION: one contact list of everyone the campaign can phone (promoters and
--     sponsors). UNION removes duplicates; the role column says where each person comes from.
-- -----------------------------------------------------------------------------------------------------
SELECT first_name || ' ' || last_name AS person, phone, 'Promoter' AS role
FROM promoters WHERE status = 'APPROVED'
UNION
SELECT first_name || ' ' || last_name, phone, 'Sponsor'
FROM sponsors WHERE phone IS NOT NULL
ORDER BY role, person;
-- Expected output:
--     person     |      phone       |   role
-- ---------------+------------------+----------
--  Ali Hamdan    | +961 3 214 587   | Promoter
--  Hadi Sleiman  | 78 445 120       | Promoter
--  Jad Fakhoury  | 00961 70 654 321 | Promoter
--  Lea Abi Nader | 71 532 990       | Promoter
--  Nour El Hajj  | 76 118 245       | Promoter
--  Omar Itani    | 03-778-412       | Promoter
--  Sara Mansour  | 81 902 337       | Promoter
--  Tala Barakat  | 71 008 563       | Promoter
--  Yara Chamoun  | 03 667 091       | Promoter
--  Hiba Ramadan  | 76 500 600       | Sponsor
--  Nabil Frem    | 03 300 100       | Sponsor
--  Samira Toufic | 71 200 300       | Sponsor
--  Walid Jaber   | 81 700 800       | Sponsor
-- (13 rows)
-- (end of expected output)

-- -----------------------------------------------------------------------------------------------------
-- Q9  SET OPERATION - INTERSECT: promoters who both brought voters AND were trusted with equipment.
-- -----------------------------------------------------------------------------------------------------
SELECT p.account_id, p.first_name || ' ' || p.last_name AS promoter
FROM promoters p JOIN voters v ON v.promoter_id = p.account_id
INTERSECT
SELECT p.account_id, p.first_name || ' ' || p.last_name
FROM promoters p JOIN equipment_allocations ea ON ea.promoter_id = p.account_id
ORDER BY account_id;
-- Expected output:
--  account_id |   promoter
-- ------------+---------------
--           4 | Ali Hamdan
--           5 | Lea Abi Nader
--           6 | Omar Itani
--           7 | Nour El Hajj
--           8 | Jad Fakhoury
--           9 | Sara Mansour
--          11 | Yara Chamoun
-- (7 rows)
-- (end of expected output)

-- -----------------------------------------------------------------------------------------------------
-- Q10 SET OPERATION - EXCEPT: voters who were never contacted again after the first meeting
--     (all voters minus those with at least one CALL or MESSAGE follow-up).
-- -----------------------------------------------------------------------------------------------------
SELECT voter_id, full_name FROM voters
EXCEPT
SELECT v.voter_id, v.full_name
FROM voters v JOIN follow_ups f ON f.voter_id = v.voter_id
WHERE f.contact_method IN ('CALL', 'MESSAGE')
ORDER BY voter_id;
-- Expected output:
--  voter_id |    full_name
-- ----------+------------------
--         4 | Christelle Aoun
--         6 | Rita Bou Saab
--         9 | Ahmad Kassem
--        11 | Bilal Hammoud
--        14 | Celine Matar
--        15 | Fadi Younes
--        16 | Rami Tannous
--        19 | Nadine Saliba
--        20 | Tarek Moussa
--        22 | Khaled Baydoun
--        23 | Mira Abou Jaoude
--        24 | Youssef Shami
--        25 | Rasha Nasr
--        26 | Hassan Fawaz
--        27 | Stephanie Ghanem
--        28 | Ziad Hobeika
--        30 | Marc Azar
-- (17 rows)
-- (end of expected output)
