-- =====================================================================================================
-- 02_data.sql  -  Realistic sample data (Fall 2026 student-council campaign, Faculty of Engineering)
--
-- 13 accounts (3 admins + 10 promoters), 30 voters, 40 follow-ups, 6 sponsors, 8 equipment items,
-- 10 sponsorships, 10 check-outs and 12 expenses: 142 rows in 10 tables. Then deliberately invalid inserts that the
-- constraints of 01_schema.sql must refuse.
--
-- Passwords (for signing in to the web app with this data; change them before any real use):
--   admins    -> Admin-Pass-2026        promoters -> Promoter-Pass-2026
-- Run after 01_schema.sql:  psql -d elections -v ON_ERROR_STOP=1 -f 02_data.sql
-- =====================================================================================================
SET TIME ZONE 'Asia/Beirut';

-- Same rule as the app's PhoneNormalizer (country code 961): digits only, drop 00, drop 961, drop leading 0s.
-- "+961 3 123 456", "00961-3-123456" and "03 123456" all become "3123456".
CREATE FUNCTION pg_temp.norm(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
    SELECT ltrim(CASE WHEN v2 LIKE '961%' AND length(v2) - 3 >= 6 THEN substr(v2, 4) ELSE v2 END, '0')
    FROM (SELECT CASE WHEN v LIKE '00%' THEN substr(v, 3) ELSE v END AS v2
          FROM (SELECT regexp_replace(p, '[^0-9]', '', 'g') AS v) a) b
$$;

BEGIN;

-- ---------- ACCOUNTS (13): 3 admins + 10 promoters ------------------------------------------------
INSERT INTO accounts (account_id, email, password_hash, account_type, created_at) VALUES
 ( 1, 'rana.khoury@campaign.lb',     crypt('Admin-Pass-2026',    gen_salt('bf', 10)), 'ADMIN',    '2026-09-20 09:00'),
 ( 2, 'karim.haddad@campaign.lb',    crypt('Admin-Pass-2026',    gen_salt('bf', 10)), 'ADMIN',    '2026-09-20 09:05'),
 ( 3, 'maya.saab@campaign.lb',       crypt('Admin-Pass-2026',    gen_salt('bf', 10)), 'ADMIN',    '2026-10-10 14:00'),
 ( 4, 'ali.hamdan@lau.edu',          crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-09-25 18:12'),
 ( 5, 'lea.abinader@lau.edu',        crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-09-25 19:40'),
 ( 6, 'omar.itani@lau.edu',          crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-09-26 10:03'),
 ( 7, 'nour.elhajj@lau.edu',         crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-09-26 12:30'),
 ( 8, 'jad.fakhoury@lau.edu',        crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-09-27 16:45'),
 ( 9, 'sara.mansour@lau.edu',        crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-09-28 09:20'),
 (10, 'hadi.sleiman@lau.edu',        crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-10-01 11:11'),
 (11, 'yara.chamoun@lau.edu',        crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-10-02 08:50'),
 (12, 'elie.nassar@lau.edu',         crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-10-03 13:37'),
 (13, 'tala.barakat@lau.edu',        crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-11-18 17:05');

INSERT INTO admins (account_id, display_name) VALUES
 (1, 'Rana Khoury'), (2, 'Karim Haddad'), (3, 'Maya Saab');

-- Elie (12) was revoked by Karim after sharing the voter list outside the team.
INSERT INTO promoters (account_id, first_name, last_name, phone, phone_normalized, status, reviewed_by, reviewed_at)
SELECT id, fn, ln, ph, pg_temp.norm(ph), st, rb, ra::timestamptz FROM (VALUES
 ( 4, 'Ali',  'Hamdan',    '+961 3 214 587',  'APPROVED', 1, '2026-09-25 18:12'),
 ( 5, 'Lea',  'Abi Nader', '71 532 990',      'APPROVED', 1, '2026-09-25 19:40'),
 ( 6, 'Omar', 'Itani',     '03-778-412',      'APPROVED', 1, '2026-09-26 10:03'),
 ( 7, 'Nour', 'El Hajj',   '76 118 245',      'APPROVED', 2, '2026-09-26 12:30'),
 ( 8, 'Jad',  'Fakhoury',  '00961 70 654 321','APPROVED', 2, '2026-09-27 16:45'),
 ( 9, 'Sara', 'Mansour',   '81 902 337',      'APPROVED', 1, '2026-09-28 09:20'),
 (10, 'Hadi', 'Sleiman',   '78 445 120',      'APPROVED', 2, '2026-10-01 11:11'),
 (11, 'Yara', 'Chamoun',   '03 667 091',      'APPROVED', 1, '2026-10-02 08:50'),
 (12, 'Elie', 'Nassar',    '79 310 884',      'REJECTED', 2, '2026-11-02 15:00'),
 (13, 'Tala', 'Barakat',   '71 008 563',      'APPROVED', 1, '2026-11-18 17:05')
) AS t(id, fn, ln, ph, st, rb, ra);

-- ---------- VOTERS (30) --------------------------------------------------------------------------
-- Majors are free text as typed by promoters ("computer engineering" in lower case is grouped with
-- "Computer Engineering" by the statistics). NULL = major unknown.
INSERT INTO voters (voter_id, full_name, phone, phone_normalized, year_of_study, major, source, created_at, promoter_id)
SELECT id, nm, ph, pg_temp.norm(ph), yr, mj, src, ts::timestamptz, pr FROM (VALUES
 ( 1, 'Karim Assaf',        '03 456 789',      'SECOND', 'Computer Engineering',     'FORM',   '2026-10-01 10:15',  4),
 ( 2, 'Maria Gemayel',      '71 234 001',      'THIRD',  'Mechanical Engineering',   'FORM',   '2026-10-01 11:40',  4),
 ( 3, 'Hussein Zein',       '+961 76 300 412', 'FIRST',  'Electrical Engineering',   'FORM',   '2026-10-02 09:05',  4),
 ( 4, 'Christelle Aoun',    '70 812 334',      'FOURTH', 'Civil Engineering',        'FORM',   '2026-10-03 13:22',  4),
 ( 5, 'Mohamad Srour',      '81 550 670',      'SECOND', 'Computer Engineering',     'FORM',   '2026-10-06 15:48',  4),
 ( 6, 'Rita Bou Saab',      '03 118 902',      'FIFTH',  'Industrial Engineering',   'FORM',   '2026-10-09 12:00',  4),
 ( 7, 'Georges Karam',      '76 431 785',      'FIRST',  'Mechatronics Engineering', 'FORM',   '2026-10-02 10:30',  5),
 ( 8, 'Lynn Harb',          '71 610 228',      'SECOND', 'Computer Engineering',     'FORM',   '2026-10-04 14:10',  5),
 ( 9, 'Ahmad Kassem',       '03 902 115',      'THIRD',  'Petroleum Engineering',    'FORM',   '2026-10-05 09:55',  5),
 (10, 'Joelle Rizk',        '78 220 693',      'FOURTH', 'computer engineering',     'FORM',   '2026-10-08 16:25',  5),
 (11, 'Bilal Hammoud',      '70 105 846',      'SECOND', 'Civil Engineering',        'FORM',   '2026-10-12 11:05',  5),
 (12, 'Perla Daher',        '81 337 452',      'FIRST',  'Chemical Engineering',     'FORM',   '2026-10-03 10:45',  6),
 (13, 'Wael Chehab',        '03 774 260',      'THIRD',  'Mechanical Engineering',   'FORM',   '2026-10-07 13:30',  6),
 (14, 'Celine Matar',       '71 489 307',      'UNKNOWN', NULL,                      'IMPORT', '2026-10-15 08:00',  6),
 (15, 'Fadi Younes',        '76 902 548',      'FIFTH',  'Electrical Engineering',   'FORM',   '2026-10-20 17:40',  6),
 (16, 'Rami Tannous',       '70 663 019',      'SECOND', 'Mechanical Engineering',   'FORM',   '2026-10-04 12:20',  7),
 (17, 'Dana Fares',         '03 529 844',      'FOURTH', 'Computer Engineering',     'FORM',   '2026-10-06 10:00',  7),
 (18, 'Samer Khalil',       '81 140 776',      'FIRST',  'Civil Engineering',        'FORM',   '2026-10-10 15:15',  7),
 (19, 'Nadine Saliba',      '78 351 662',      'THIRD',  'Industrial Engineering',   'FORM',   '2026-10-14 09:30',  7),
 (20, 'Tarek Moussa',       '71 775 803',      'SECOND', 'Electrical Engineering',   'FORM',   '2026-10-05 11:50',  8),
 (21, 'Lara Haddad',        '03 241 930',      'FIRST',  'Computer Engineering',     'FORM',   '2026-10-11 14:35',  8),
 (22, 'Khaled Baydoun',     '76 588 201',      'UNKNOWN', NULL,                      'IMPORT', '2026-10-15 08:00',  8),
 (23, 'Mira Abou Jaoude',   '70 497 315',      'THIRD',  'Mechatronics Engineering', 'FORM',   '2026-10-09 10:10',  9),
 (24, 'Youssef Shami',      '81 266 048',      'FOURTH', 'Mechanical Engineering',   'FORM',   '2026-10-13 16:00',  9),
 (25, 'Rasha Nasr',         '03 860 471',      'SECOND', 'Chemical Engineering',     'FORM',   '2026-10-19 12:45',  9),
 (26, 'Hassan Fawaz',       '78 019 584',      'FIRST',  'Petroleum Engineering',    'FORM',   '2026-10-16 13:05', 10),
 (27, 'Stephanie Ghanem',   '71 903 226',      'FIFTH',  'Civil Engineering',        'FORM',   '2026-10-22 10:20', 10),
 (28, 'Ziad Hobeika',       '76 724 139',      'THIRD',  'Computer Engineering',     'FORM',   '2026-10-18 09:40', 11),
 (29, 'Aya Sabbagh',        '70 380 657',      'SECOND', 'Industrial Engineering',   'FORM',   '2026-10-25 14:55', 11),
 (30, 'Marc Azar',          '03 615 208',      'FOURTH', 'Electrical Engineering',   'FORM',   '2026-10-20 11:30', 12)
) AS t(id, nm, ph, yr, mj, src, ts, pr);

-- ---------- FOLLOW_UPS (40) ----------------------------------------------------------------------
-- The first contact (typed with a new voter) is an IN_PERSON follow-up; later ones are calls/messages.
-- A voter's status = the outcome of their latest follow-up. Voters 14, 22 and 30 have none yet.
INSERT INTO follow_ups (follow_up_id, voter_id, made_by, follow_up_date, contact_method, outcome, note) VALUES
 ( 1,  1,  4, '2026-10-01 10:15', 'IN_PERSON', 'CONFIRMED', 'Met at the engineering cafeteria, very supportive.'),
 ( 2,  1,  4, '2026-11-10 18:00', 'MESSAGE',   'CONFIRMED', 'Confirmed by WhatsApp, will come at 10am.'),
 ( 3,  2,  4, '2026-10-01 11:40', 'IN_PERSON', 'UNDECIDED', 'Likes the program but friends support the other list.'),
 ( 4,  2,  4, '2026-10-20 19:30', 'CALL',      'CONFIRMED', 'Convinced after the debate.'),
 ( 5,  3,  4, '2026-10-02 09:05', 'IN_PERSON', 'CONFIRMED', NULL),
 ( 6,  3,  4, '2026-11-12 17:10', 'CALL',      'NO_ANSWER', 'Phone off, try again tomorrow.'),
 ( 7,  4,  4, '2026-10-03 13:22', 'IN_PERSON', 'CONFIRMED', 'Will bring two classmates.'),
 ( 8,  5,  4, '2026-10-06 15:48', 'IN_PERSON', 'UNDECIDED', 'Wants to see the list of candidates first.'),
 ( 9,  5,  1, '2026-10-28 12:00', 'CALL',      'DECLINED',  'Decided to vote for the other list.'),
 (10,  6,  4, '2026-10-09 12:00', 'IN_PERSON', 'CONFIRMED', 'Graduating, wants transport on election day.'),
 (11,  7,  5, '2026-10-02 10:30', 'IN_PERSON', 'CONFIRMED', NULL),
 (12,  7,  5, '2026-11-05 20:15', 'MESSAGE',   'CONFIRMED', 'Reminded of the date.'),
 (13,  8,  5, '2026-10-04 14:10', 'IN_PERSON', 'UNDECIDED', 'Busy with exams, will think about it.'),
 (14,  8,  5, '2026-10-25 18:45', 'CALL',      'CONFIRMED', 'Now supportive.'),
 (15,  9,  5, '2026-10-05 09:55', 'IN_PERSON', 'CONFIRMED', 'Petroleum club member.'),
 (16, 10,  5, '2026-10-08 16:25', 'IN_PERSON', 'CONFIRMED', NULL),
 (17, 10,  5, '2026-11-14 16:00', 'CALL',      'NO_ANSWER', NULL),
 (18, 11,  5, '2026-10-12 11:05', 'IN_PERSON', 'UNDECIDED', 'Asked about the parking proposal.'),
 (19, 12,  6, '2026-10-03 10:45', 'IN_PERSON', 'CONFIRMED', 'Freshman, enthusiastic.'),
 (20, 12,  6, '2026-11-01 13:00', 'MESSAGE',   'CONFIRMED', NULL),
 (21, 13,  6, '2026-10-07 13:30', 'IN_PERSON', 'UNDECIDED', NULL),
 (22, 13,  6, '2026-10-30 17:20', 'MESSAGE',   'DECLINED',  'Supports a friend on the other list.'),
 (23, 15,  6, '2026-10-20 17:40', 'IN_PERSON', 'CONFIRMED', 'Electrical students group admin.'),
 (24, 16,  7, '2026-10-04 12:20', 'IN_PERSON', 'CONFIRMED', NULL),
 (25, 17,  7, '2026-10-06 10:00', 'IN_PERSON', 'CONFIRMED', 'Volunteered to help on election day.'),
 (26, 17,  2, '2026-11-03 10:30', 'CALL',      'CONFIRMED', 'Admin check: still confirmed.'),
 (27, 18,  7, '2026-10-10 15:15', 'IN_PERSON', 'UNDECIDED', NULL),
 (28, 18,  7, '2026-10-29 19:00', 'CALL',      'UNDECIDED', 'Still undecided, call after midterms.'),
 (29, 19,  7, '2026-10-14 09:30', 'IN_PERSON', 'CONFIRMED', NULL),
 (30, 20,  8, '2026-10-05 11:50', 'IN_PERSON', 'CONFIRMED', 'Roommate of a candidate.'),
 (31, 21,  8, '2026-10-11 14:35', 'IN_PERSON', 'UNDECIDED', NULL),
 (32, 21,  8, '2026-11-08 12:10', 'MESSAGE',   'CONFIRMED', 'Confirmed after the info session.'),
 (33, 23,  9, '2026-10-09 10:10', 'IN_PERSON', 'CONFIRMED', NULL),
 (34, 24,  9, '2026-10-13 16:00', 'IN_PERSON', 'DECLINED',  'Not interested in student elections.'),
 (35, 25,  9, '2026-10-19 12:45', 'IN_PERSON', 'CONFIRMED', 'Chemical engineering society.'),
 (36, 26, 10, '2026-10-16 13:05', 'IN_PERSON', 'CONFIRMED', NULL),
 (37, 27, 10, '2026-10-22 10:20', 'IN_PERSON', 'UNDECIDED', 'Wants to meet the president candidate.'),
 (38, 28, 11, '2026-10-18 09:40', 'IN_PERSON', 'CONFIRMED', NULL),
 (39, 29, 11, '2026-10-25 14:55', 'IN_PERSON', 'CONFIRMED', 'Industrial engineering club.'),
 (40, 29,  1, '2026-11-15 11:00', 'CALL',      'CONFIRMED', 'Admin check before election day.');

-- ---------- SPONSORS (6): individuals; each has a phone and/or an email ----------------------------
INSERT INTO sponsors (sponsor_id, first_name, last_name, phone, phone_normalized, email, created_at) VALUES
 (1, 'Nabil',   'Frem',      '03 300 100', pg_temp.norm('03 300 100'), 'nabil.frem@gmail.com',  '2026-09-22 10:00'),
 (2, 'Samira',  'Toufic',    '71 200 300', pg_temp.norm('71 200 300'), NULL,                    '2026-09-23 12:00'),
 (3, 'Antoine', 'Chidiac',   NULL,         NULL,                       'a.chidiac@outlook.com', '2026-09-24 15:30'),
 (4, 'Hiba',    'Ramadan',   '76 500 600', pg_temp.norm('76 500 600'), 'hiba.ramadan@yahoo.com','2026-10-01 09:15'),
 (5, 'Walid',   'Jaber',     '81 700 800', pg_temp.norm('81 700 800'), NULL,                    '2026-10-05 18:40'),
 (6, 'Carla',   'Bustros',   NULL,         NULL,                       'carla.bustros@gmail.com','2026-10-20 11:00');

-- ---------- EQUIPMENT (8) -------------------------------------------------------------------------
INSERT INTO equipment (equipment_id, lent_by_sponsor_id, name, category, condition, ownership_type, created_at) VALUES
 (1, NULL, 'JBL PartyBox 310 speaker',   'Audio',     'GOOD',    'OWNED',    '2026-09-28 10:00'),
 (2, NULL, 'Epson EcoTank L3250 printer','Printing',  'GOOD',    'OWNED',    '2026-09-28 10:05'),
 (3, 4,    'Pop-up canopy tent 3x3 m',   'Booth',     'FAIR',    'BORROWED', '2026-09-30 16:00'),
 (4, 3,    'Folding table 180 cm',       'Furniture', 'GOOD',    'BORROWED', '2026-09-30 16:10'),
 (5, NULL, 'Wireless microphone set',    'Audio',     'NEW',     'RENTED',   '2026-10-10 09:00'),
 (6, 1,    'Dell Latitude 5440 laptop',  'IT',        'GOOD',    'BORROWED', '2026-10-01 13:00'),
 (7, NULL, 'Roll-up banner stand',       'Booth',     'DAMAGED', 'OWNED',    '2026-10-02 11:30'),
 (8, NULL, 'Megaphone 25 W',             'Audio',     'NEW',     'OWNED',    '2026-11-01 09:45');

-- ---------- SPONSORSHIPS (10): USD or LBP only, never converted -----------------------------------
INSERT INTO sponsorships (sponsorship_id, sponsor_id, recorded_by, equipment_id, amount, currency, received_on, note) VALUES
 ( 1, 1, 1, NULL,      500.00, 'USD', '2026-09-22', 'General support for the campaign.'),
 ( 2, 1, 1,    1,      250.00, 'USD', '2026-09-27', 'For the speaker.'),
 ( 3, 2, 2, NULL, 9000000.00, 'LBP', '2026-09-23', 'Cash, general support.'),
 ( 4, 3, 1,    2,      180.00, 'USD', '2026-09-26', 'Printer purchase.'),
 ( 5, 4, 2, NULL,      300.00, 'USD', '2026-10-01', NULL),
 ( 6, 4, 2,    5,      120.00, 'USD', '2026-10-09', 'Microphone rental.'),
 ( 7, 5, 1, NULL, 4500000.00, 'LBP', '2026-10-05', 'For food on election day.'),
 ( 8, 5, 3,    8,       60.00, 'USD', '2026-10-31', 'Megaphone.'),
 ( 9, 6, 3,    3,      200.00, 'USD', '2026-10-20', 'To replace the borrowed tent if it breaks.'),
 (10, 2, 1, NULL, 2700000.00, 'LBP', '2026-11-05', 'Second payment.');

-- ---------- EQUIPMENT_ALLOCATIONS (10): check-outs to the promoter responsible -------------------
-- #8 was never returned (overdue). #10 is a future booking. No two bookings of one item overlap.
INSERT INTO equipment_allocations (allocation_id, equipment_id, promoter_id, checkout_at, expected_return_at, returned_at, created_at) VALUES
 ( 1, 1,  4, '2026-10-05 08:00', '2026-10-05 18:00', '2026-10-05 17:30', '2026-10-04 20:00'),
 ( 2, 1,  5, '2026-10-12 08:00', '2026-10-12 18:00', '2026-10-12 18:20', '2026-10-10 12:00'),
 ( 3, 3,  4, '2026-10-05 07:30', '2026-10-06 19:00', '2026-10-06 18:00', '2026-10-04 20:05'),
 ( 4, 4,  6, '2026-10-05 07:30', '2026-10-06 19:00', '2026-10-06 18:30', '2026-10-04 20:10'),
 ( 5, 6,  7, '2026-10-08 09:00', '2026-10-15 09:00', '2026-10-14 16:00', '2026-10-07 11:00'),
 ( 6, 5,  5, '2026-10-21 16:00', '2026-10-21 22:00', '2026-10-21 22:10', '2026-10-15 10:00'),
 ( 7, 2,  9, '2026-10-25 10:00', '2026-11-01 10:00', '2026-10-30 12:00', '2026-10-24 09:00'),
 ( 8, 8,  8, '2026-11-10 08:00', '2026-11-20 18:00', NULL,               '2026-11-09 14:00'),
 ( 9, 1,  4, '2026-11-24 07:00', '2026-11-24 20:00', '2026-11-24 19:45', '2026-11-20 10:00'),
 (10, 3, 11, '2027-02-15 07:30', '2027-02-16 19:00', NULL,               '2026-12-01 09:00');

-- ---------- EXPENSES (12) ------------------------------------------------------------------------
INSERT INTO expenses (expense_id, recorded_by, equipment_id, description, amount, currency, spent_on, category) VALUES
 ( 1, 1,    1, 'Bought the JBL speaker',                   399.00, 'USD', '2026-09-28', 'EQUIPMENT'),
 ( 2, 1,    2, 'Bought the Epson printer',                 189.00, 'USD', '2026-09-28', 'EQUIPMENT'),
 ( 3, 2,    2, 'Ink refills (4 colours)',                   36.00, 'USD', '2026-10-15', 'SUPPLIES'),
 ( 4, 2, NULL, '500 flyers, A5 colour',                     45.00, 'USD', '2026-10-03', 'PRINTING'),
 ( 5, 1,    5, 'Microphone rental (1 day)',                110.00, 'USD', '2026-10-21', 'EQUIPMENT'),
 ( 6, 1, NULL, 'Manakish for the booth team',          1800000.00, 'LBP', '2026-10-05', 'FOOD'),
 ( 7, 3, NULL, 'Taxi for voters, debate night',        1350000.00, 'LBP', '2026-10-21', 'TRANSPORT'),
 ( 8, 2,    7, 'Banner stand repair attempt',               15.00, 'USD', '2026-10-24', 'EQUIPMENT'),
 ( 9, 1, NULL, 'Roll-up banners x3',                        90.00, 'USD', '2026-10-02', 'PRINTING'),
 (10, 3,    8, 'Bought the megaphone',                      55.00, 'USD', '2026-11-01', 'EQUIPMENT'),
 (11, 1, NULL, 'Water and juice, election day',        2250000.00, 'LBP', '2026-11-24', 'FOOD'),
 (12, 2, NULL, 'Badges and lanyards',                       28.00, 'USD', '2026-11-12', 'SUPPLIES');

-- Explicit ids were used above, so move every sequence past them (the app's next insert gets a fresh id).
DO $$ BEGIN
    PERFORM setval('accounts_account_id_seq',                (SELECT max(account_id)     FROM accounts));
    PERFORM setval(pg_get_serial_sequence('voters', 'voter_id'), (SELECT max(voter_id)   FROM voters));
    PERFORM setval('follow_ups_follow_up_id_seq',            (SELECT max(follow_up_id)   FROM follow_ups));
    PERFORM setval('sponsors_sponsor_id_seq',                (SELECT max(sponsor_id)     FROM sponsors));
    PERFORM setval('equipment_equipment_id_seq',             (SELECT max(equipment_id)   FROM equipment));
    PERFORM setval('sponsorships_sponsorship_id_seq',        (SELECT max(sponsorship_id) FROM sponsorships));
    PERFORM setval('equipment_allocations_allocation_id_seq',(SELECT max(allocation_id)  FROM equipment_allocations));
    PERFORM setval('expenses_expense_id_seq',                (SELECT max(expense_id)     FROM expenses));
END $$;

COMMIT;

-- ---------- Row counts ---------------------------------------------------------------------------
SELECT 'accounts' AS table_name, count(*) AS rows FROM accounts
UNION ALL SELECT 'admins',                count(*) FROM admins
UNION ALL SELECT 'promoters',             count(*) FROM promoters
UNION ALL SELECT 'voters',                count(*) FROM voters
UNION ALL SELECT 'follow_ups',            count(*) FROM follow_ups
UNION ALL SELECT 'sponsors',              count(*) FROM sponsors
UNION ALL SELECT 'equipment',             count(*) FROM equipment
UNION ALL SELECT 'sponsorships',          count(*) FROM sponsorships
UNION ALL SELECT 'equipment_allocations', count(*) FROM equipment_allocations
UNION ALL SELECT 'expenses',              count(*) FROM expenses;
-- Expected output:
--       table_name       | rows
-- -----------------------+------
--  accounts              |   13
--  admins                |    3
--  promoters             |   10
--  voters                |   30
--  follow_ups            |   40
--  sponsors              |    6
--  equipment             |    8
--  sponsorships          |   10
--  equipment_allocations |   10
--  expenses              |   12
-- (10 rows)
-- (end of expected output)

-- =====================================================================================================
-- Constraint tests: each statement below is INVALID on purpose and must be refused by the database.
-- (Each runs on its own, so one failure does not stop the others.)
-- =====================================================================================================

-- T1 UNIQUE: the same person typed in another format ("+961 3 456 789" = voter 1's "03 456 789").
INSERT INTO voters (full_name, phone, phone_normalized, promoter_id)
VALUES ('Karim Assaf (again)', '+961 3 456 789', pg_temp.norm('+961 3 456 789'), 5);
-- Expected output:
-- ERROR:  duplicate key value violates unique constraint "uq_voters_phone"
-- DETAIL:  Key (phone_normalized)=(3456789) already exists.
-- (end of expected output)

-- T2 CHECK: amounts must be positive.
INSERT INTO expenses (expense_id, recorded_by, description, amount, currency, category, spent_on, created_at)
VALUES (90, 1, 'Refund', -20, 'USD', 'OTHER', '2026-11-30', '2026-11-30 12:00');
-- Expected output:
-- ERROR:  new row for relation "expenses" violates check constraint "ck_expenses_amount"
-- DETAIL:  Failing row contains (90, 1, null, Refund, -20.00, USD, 2026-11-30, OTHER, 2026-11-30 12:00:00+02).
-- (end of expected output)

-- T3 CHECK: only USD or LBP.
INSERT INTO sponsorships (sponsorship_id, sponsor_id, recorded_by, amount, currency, received_on, created_at)
VALUES (90, 1, 1, 100, 'EUR', '2026-11-30', '2026-11-30 12:00');
-- Expected output:
-- ERROR:  new row for relation "sponsorships" violates check constraint "ck_sponsorships_currency"
-- DETAIL:  Failing row contains (90, 1, 1, null, 100.00, EUR, 2026-11-30, null, 2026-11-30 12:00:00+02).
-- (end of expected output)

-- T4 FOREIGN KEY: a voter must be brought by an existing promoter (account 99 does not exist).
INSERT INTO voters (full_name, phone, phone_normalized, promoter_id) VALUES ('Ghost', '70 000 001', '70000001', 99);
-- Expected output:
-- ERROR:  insert or update on table "voters" violates foreign key constraint "fk_voters_promoter"
-- DETAIL:  Key (promoter_id)=(99) is not present in table "promoters".
-- (end of expected output)

-- T5 Disjoint generalization: an ADMIN row cannot point to a PROMOTER account (account 4 is Ali).
INSERT INTO admins (account_id, display_name) VALUES (4, 'Ali as admin?');
-- Expected output:
-- ERROR:  insert or update on table "admins" violates foreign key constraint "fk_admins_account"
-- DETAIL:  Key (account_id, account_type)=(4, ADMIN) is not present in table "accounts".
-- (end of expected output)

-- T6 EXCLUDE: the speaker (item 1) is already booked on 5 Oct 08:00-17:30, so 12:00-20:00 overlaps.
INSERT INTO equipment_allocations (equipment_id, promoter_id, checkout_at, expected_return_at)
VALUES (1, 6, '2026-10-05 12:00', '2026-10-05 20:00');
-- Expected output:
-- ERROR:  conflicting key value violates exclusion constraint "ex_allocations_no_overlap"
-- DETAIL:  Key (equipment_id, tstzrange(checkout_at, COALESCE(returned_at, expected_return_at), '[)'::text))=(1, ["2026-10-05 12:00:00+03","2026-10-05 20:00:00+03")) conflicts with existing key (equipment_id, tstzrange(checkout_at, COALESCE(returned_at, expected_return_at), '[)'::text))=(1, ["2026-10-05 08:00:00+03","2026-10-05 17:30:00+03")).
-- (end of expected output)

-- T7 ON DELETE RESTRICT: Ali brought voters, so his promoter row cannot be deleted (revoke instead).
DELETE FROM promoters WHERE account_id = 4;
-- Expected output:
-- ERROR:  update or delete on table "promoters" violates foreign key constraint "fk_voters_promoter" on table "voters"
-- DETAIL:  Key (account_id)=(4) is still referenced from table "voters".
-- (end of expected output)

-- T8 NOT NULL (+ DEFAULT): the failing row shows year_of_study = UNKNOWN and source = FORM filled in by
--    their DEFAULTs, but full_name is mandatory.
INSERT INTO voters (voter_id, full_name, phone, phone_normalized, promoter_id, created_at)
VALUES (90, NULL, '70 000 002', '70000002', 4, '2026-11-30 12:00');
-- Expected output:
-- ERROR:  null value in column "full_name" of relation "voters" violates not-null constraint
-- DETAIL:  Failing row contains (90, null, 70 000 002, 70000002, UNKNOWN, null, FORM, 2026-11-30 12:00:00+02, 4).
-- (end of expected output)
