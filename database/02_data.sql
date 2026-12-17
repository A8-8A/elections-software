-- 02_data.sql
-- Sample data: a Fall 2026 student-council campaign in the Faculty of Engineering.
-- Run after 01_schema.sql. Safe to run again: it empties the tables first.
--
-- Web app logins with this data:
--   admins:    rana.khoury@campaign.lb, karim.haddad@campaign.lb, maya.saab@campaign.lb  / Admin-Pass-2026
--   promoters: ali.hamdan@lau.edu, lea.abinader@lau.edu, ...                              / Promoter-Pass-2026

SET TIME ZONE 'Asia/Beirut';

TRUNCATE promoter_status_log, expenses, equipment_allocations, sponsorships, equipment, sponsors,
         follow_ups, voters, promoters, admins, accounts RESTART IDENTITY CASCADE;

-- Accounts 1-3 are admins, 4-13 are promoters.
INSERT INTO accounts (email, password_hash, account_type, created_at) VALUES
    ('rana.khoury@campaign.lb', crypt('Admin-Pass-2026', gen_salt('bf', 10)), 'ADMIN', '2026-09-20 09:00'),
    ('karim.haddad@campaign.lb', crypt('Admin-Pass-2026', gen_salt('bf', 10)), 'ADMIN', '2026-09-20 09:05'),
    ('maya.saab@campaign.lb', crypt('Admin-Pass-2026', gen_salt('bf', 10)), 'ADMIN', '2026-10-10 14:00'),
    ('ali.hamdan@lau.edu', crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-09-25 18:12'),
    ('lea.abinader@lau.edu', crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-09-25 19:40'),
    ('omar.itani@lau.edu', crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-09-26 10:03'),
    ('nour.elhajj@lau.edu', crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-09-26 12:30'),
    ('jad.fakhoury@lau.edu', crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-09-27 16:45'),
    ('sara.mansour@lau.edu', crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-09-28 09:20'),
    ('hadi.sleiman@lau.edu', crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-10-01 11:11'),
    ('yara.chamoun@lau.edu', crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-10-02 08:50'),
    ('elie.nassar@lau.edu', crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-10-03 13:37'),
    ('tala.barakat@lau.edu', crypt('Promoter-Pass-2026', gen_salt('bf', 10)), 'PROMOTER', '2026-11-18 17:05');

INSERT INTO admins (account_id, display_name) VALUES
    (1, 'Rana Khoury'),
    (2, 'Karim Haddad'),
    (3, 'Maya Saab');

-- Elie (12) was revoked by Karim.
INSERT INTO promoters (account_id, first_name, last_name, phone, phone_normalized, status, reviewed_by, reviewed_at) VALUES
    (4, 'Ali', 'Hamdan', '03 214 587', '3214587', 'APPROVED', 1, '2026-09-25 18:12'),
    (5, 'Lea', 'Abi Nader', '71 532 990', '71532990', 'APPROVED', 1, '2026-09-25 19:40'),
    (6, 'Omar', 'Itani', '03 778 412', '3778412', 'APPROVED', 1, '2026-09-26 10:03'),
    (7, 'Nour', 'El Hajj', '76 118 245', '76118245', 'APPROVED', 2, '2026-09-26 12:30'),
    (8, 'Jad', 'Fakhoury', '70 654 321', '70654321', 'APPROVED', 2, '2026-09-27 16:45'),
    (9, 'Sara', 'Mansour', '81 902 337', '81902337', 'APPROVED', 1, '2026-09-28 09:20'),
    (10, 'Hadi', 'Sleiman', '78 445 120', '78445120', 'APPROVED', 2, '2026-10-01 11:11'),
    (11, 'Yara', 'Chamoun', '03 667 091', '3667091', 'APPROVED', 1, '2026-10-02 08:50'),
    (12, 'Elie', 'Nassar', '79 310 884', '79310884', 'REJECTED', 2, '2026-10-03 13:37'),
    (13, 'Tala', 'Barakat', '71 008 563', '71008563', 'APPROVED', 1, '2026-11-18 17:05');

-- 30 voters (ids 1-30).
INSERT INTO voters (full_name, phone, phone_normalized, year_of_study, major, source, created_at, promoter_id) VALUES
    ('Karim Assaf', '03 456 789', '3456789', 'SECOND', 'Computer Engineering', 'FORM', '2026-10-01 10:15', 4),
    ('Maria Gemayel', '71 234 001', '71234001', 'THIRD', 'Mechanical Engineering', 'FORM', '2026-10-01 11:40', 4),
    ('Hussein Zein', '76 300 412', '76300412', 'FIRST', 'Electrical Engineering', 'FORM', '2026-10-02 09:05', 4),
    ('Christelle Aoun', '70 812 334', '70812334', 'FOURTH', 'Civil Engineering', 'FORM', '2026-10-03 13:22', 4),
    ('Mohamad Srour', '81 550 670', '81550670', 'SECOND', 'Computer Engineering', 'FORM', '2026-10-06 15:48', 4),
    ('Rita Bou Saab', '03 118 902', '3118902', 'FIFTH', 'Industrial Engineering', 'FORM', '2026-10-09 12:00', 4),
    ('Georges Karam', '76 431 785', '76431785', 'FIRST', 'Mechatronics Engineering', 'FORM', '2026-10-02 10:30', 5),
    ('Lynn Harb', '71 610 228', '71610228', 'SECOND', 'Computer Engineering', 'FORM', '2026-10-04 14:10', 5),
    ('Ahmad Kassem', '03 902 115', '3902115', 'THIRD', 'Petroleum Engineering', 'FORM', '2026-10-05 09:55', 5),
    ('Joelle Rizk', '78 220 693', '78220693', 'FOURTH', 'Computer Engineering', 'FORM', '2026-10-08 16:25', 5),
    ('Bilal Hammoud', '70 105 846', '70105846', 'SECOND', 'Civil Engineering', 'FORM', '2026-10-12 11:05', 5),
    ('Perla Daher', '81 337 452', '81337452', 'FIRST', 'Chemical Engineering', 'FORM', '2026-10-03 10:45', 6),
    ('Wael Chehab', '03 774 260', '3774260', 'THIRD', 'Mechanical Engineering', 'FORM', '2026-10-07 13:30', 6),
    ('Celine Matar', '71 489 307', '71489307', 'UNKNOWN', NULL, 'IMPORT', '2026-10-15 08:00', 6),
    ('Fadi Younes', '76 902 548', '76902548', 'FIFTH', 'Electrical Engineering', 'FORM', '2026-10-20 17:40', 6),
    ('Rami Tannous', '70 663 019', '70663019', 'SECOND', 'Mechanical Engineering', 'FORM', '2026-10-04 12:20', 7),
    ('Dana Fares', '03 529 844', '3529844', 'FOURTH', 'Computer Engineering', 'FORM', '2026-10-06 10:00', 7),
    ('Samer Khalil', '81 140 776', '81140776', 'FIRST', 'Civil Engineering', 'FORM', '2026-10-10 15:15', 7),
    ('Nadine Saliba', '78 351 662', '78351662', 'THIRD', 'Industrial Engineering', 'FORM', '2026-10-14 09:30', 7),
    ('Tarek Moussa', '71 775 803', '71775803', 'SECOND', 'Electrical Engineering', 'FORM', '2026-10-05 11:50', 8),
    ('Lara Haddad', '03 241 930', '3241930', 'FIRST', 'Computer Engineering', 'FORM', '2026-10-11 14:35', 8),
    ('Khaled Baydoun', '76 588 201', '76588201', 'UNKNOWN', NULL, 'IMPORT', '2026-10-15 08:00', 8),
    ('Mira Abou Jaoude', '70 497 315', '70497315', 'THIRD', 'Mechatronics Engineering', 'FORM', '2026-10-09 10:10', 9),
    ('Youssef Shami', '81 266 048', '81266048', 'FOURTH', 'Mechanical Engineering', 'FORM', '2026-10-13 16:00', 9),
    ('Rasha Nasr', '03 860 471', '3860471', 'SECOND', 'Chemical Engineering', 'FORM', '2026-10-19 12:45', 9),
    ('Hassan Fawaz', '78 019 584', '78019584', 'FIRST', 'Petroleum Engineering', 'FORM', '2026-10-16 13:05', 10),
    ('Stephanie Ghanem', '71 903 226', '71903226', 'FIFTH', 'Civil Engineering', 'FORM', '2026-10-22 10:20', 10),
    ('Ziad Hobeika', '76 724 139', '76724139', 'THIRD', 'Computer Engineering', 'FORM', '2026-10-18 09:40', 11),
    ('Aya Sabbagh', '70 380 657', '70380657', 'SECOND', 'Industrial Engineering', 'FORM', '2026-10-25 14:55', 11),
    ('Marc Azar', '03 615 208', '3615208', 'FOURTH', 'Electrical Engineering', 'FORM', '2026-10-20 11:30', 12);

-- 40 follow-ups. Voters 14, 22 and 30 have none yet.
INSERT INTO follow_ups (voter_id, made_by, follow_up_date, contact_method, outcome, note) VALUES
    (1, 4, '2026-10-01 10:15', 'IN_PERSON', 'CONFIRMED', 'Met at the engineering cafeteria.'),
    (1, 4, '2026-11-10 18:00', 'MESSAGE', 'CONFIRMED', 'Will come at 10am.'),
    (2, 4, '2026-10-01 11:40', 'IN_PERSON', 'UNDECIDED', 'Friends support the other list.'),
    (2, 4, '2026-10-20 19:30', 'CALL', 'CONFIRMED', 'Convinced after the debate.'),
    (3, 4, '2026-10-02 09:05', 'IN_PERSON', 'CONFIRMED', NULL),
    (3, 4, '2026-11-12 17:10', 'CALL', 'NO_ANSWER', 'Phone off.'),
    (4, 4, '2026-10-03 13:22', 'IN_PERSON', 'CONFIRMED', 'Will bring two classmates.'),
    (5, 4, '2026-10-06 15:48', 'IN_PERSON', 'UNDECIDED', 'Wants to see the candidates first.'),
    (5, 1, '2026-10-28 12:00', 'CALL', 'DECLINED', 'Voting for the other list.'),
    (6, 4, '2026-10-09 12:00', 'IN_PERSON', 'CONFIRMED', 'Needs transport on election day.'),
    (7, 5, '2026-10-02 10:30', 'IN_PERSON', 'CONFIRMED', NULL),
    (7, 5, '2026-11-05 20:15', 'MESSAGE', 'CONFIRMED', 'Reminded of the date.'),
    (8, 5, '2026-10-04 14:10', 'IN_PERSON', 'UNDECIDED', 'Busy with exams.'),
    (8, 5, '2026-10-25 18:45', 'CALL', 'CONFIRMED', NULL),
    (9, 5, '2026-10-05 09:55', 'IN_PERSON', 'CONFIRMED', 'Petroleum club member.'),
    (10, 5, '2026-10-08 16:25', 'IN_PERSON', 'CONFIRMED', NULL),
    (10, 5, '2026-11-14 16:00', 'CALL', 'NO_ANSWER', NULL),
    (11, 5, '2026-10-12 11:05', 'IN_PERSON', 'UNDECIDED', 'Asked about parking.'),
    (12, 6, '2026-10-03 10:45', 'IN_PERSON', 'CONFIRMED', NULL),
    (12, 6, '2026-11-01 13:00', 'MESSAGE', 'CONFIRMED', NULL),
    (13, 6, '2026-10-07 13:30', 'IN_PERSON', 'UNDECIDED', NULL),
    (13, 6, '2026-10-30 17:20', 'MESSAGE', 'DECLINED', 'Supports a friend on the other list.'),
    (15, 6, '2026-10-20 17:40', 'IN_PERSON', 'CONFIRMED', NULL),
    (16, 7, '2026-10-04 12:20', 'IN_PERSON', 'CONFIRMED', NULL),
    (17, 7, '2026-10-06 10:00', 'IN_PERSON', 'CONFIRMED', 'Will help on election day.'),
    (17, 2, '2026-11-03 10:30', 'CALL', 'CONFIRMED', 'Admin check.'),
    (18, 7, '2026-10-10 15:15', 'IN_PERSON', 'UNDECIDED', NULL),
    (18, 7, '2026-10-29 19:00', 'CALL', 'UNDECIDED', 'Call again after midterms.'),
    (19, 7, '2026-10-14 09:30', 'IN_PERSON', 'CONFIRMED', NULL),
    (20, 8, '2026-10-05 11:50', 'IN_PERSON', 'CONFIRMED', NULL),
    (21, 8, '2026-10-11 14:35', 'IN_PERSON', 'UNDECIDED', NULL),
    (21, 8, '2026-11-08 12:10', 'MESSAGE', 'CONFIRMED', NULL),
    (23, 9, '2026-10-09 10:10', 'IN_PERSON', 'CONFIRMED', NULL),
    (24, 9, '2026-10-13 16:00', 'IN_PERSON', 'DECLINED', 'Not interested.'),
    (25, 9, '2026-10-19 12:45', 'IN_PERSON', 'CONFIRMED', NULL),
    (26, 10, '2026-10-16 13:05', 'IN_PERSON', 'CONFIRMED', NULL),
    (27, 10, '2026-10-22 10:20', 'IN_PERSON', 'UNDECIDED', 'Wants to meet the candidate.'),
    (28, 11, '2026-10-18 09:40', 'IN_PERSON', 'CONFIRMED', NULL),
    (29, 11, '2026-10-25 14:55', 'IN_PERSON', 'CONFIRMED', NULL),
    (29, 1, '2026-11-15 11:00', 'CALL', 'CONFIRMED', 'Admin check.');

INSERT INTO sponsors (first_name, last_name, phone, phone_normalized, email) VALUES
    ('Nabil',   'Frem',    '03 300 100', '3300100',  'nabil.frem@gmail.com'),
    ('Samira',  'Toufic',  '71 200 300', '71200300', NULL),
    ('Antoine', 'Chidiac', NULL,         NULL,       'a.chidiac@outlook.com'),
    ('Hiba',    'Ramadan', '76 500 600', '76500600', 'hiba.ramadan@yahoo.com'),
    ('Walid',   'Jaber',   '81 700 800', '81700800', NULL),
    ('Carla',   'Bustros', NULL,         NULL,       'carla.bustros@gmail.com');

INSERT INTO equipment (lent_by_sponsor_id, name, category, condition, ownership_type) VALUES
    (NULL, 'JBL speaker',            'Audio',     'GOOD',    'OWNED'),
    (NULL, 'Epson printer',          'Printing',  'GOOD',    'OWNED'),
    (4,    'Canopy tent 3x3 m',      'Booth',     'FAIR',    'BORROWED'),
    (3,    'Folding table',          'Furniture', 'GOOD',    'BORROWED'),
    (NULL, 'Wireless microphone set','Audio',     'NEW',     'RENTED'),
    (1,    'Dell laptop',            'IT',        'GOOD',    'BORROWED'),
    (NULL, 'Roll-up banner stand',   'Booth',     'DAMAGED', 'OWNED'),
    (NULL, 'Megaphone',              'Audio',     'NEW',     'OWNED');

INSERT INTO sponsorships (sponsor_id, recorded_by, equipment_id, amount, currency, received_on, note) VALUES
    (1, 1, NULL,     500, 'USD', '2026-09-22', 'General support'),
    (1, 1, 1,        250, 'USD', '2026-09-27', 'For the speaker'),
    (2, 2, NULL, 9000000, 'LBP', '2026-09-23', 'Cash'),
    (3, 1, 2,        180, 'USD', '2026-09-26', 'Printer purchase'),
    (4, 2, NULL,     300, 'USD', '2026-10-01', NULL),
    (4, 2, 5,        120, 'USD', '2026-10-09', 'Microphone rental'),
    (5, 1, NULL, 4500000, 'LBP', '2026-10-05', 'Food on election day'),
    (5, 3, 8,         60, 'USD', '2026-10-31', 'Megaphone'),
    (6, 3, 3,        200, 'USD', '2026-10-20', 'Tent repair fund'),
    (2, 1, NULL, 2700000, 'LBP', '2026-11-05', 'Second payment');

-- The megaphone (item 8) was never returned. The tent has a booking in February.
INSERT INTO equipment_allocations (equipment_id, promoter_id, checkout_at, expected_return_at, returned_at) VALUES
    (1,  4, '2026-10-05 08:00', '2026-10-05 18:00', '2026-10-05 17:30'),
    (1,  5, '2026-10-12 08:00', '2026-10-12 18:00', '2026-10-12 18:20'),
    (3,  4, '2026-10-05 07:30', '2026-10-06 19:00', '2026-10-06 18:00'),
    (4,  6, '2026-10-05 07:30', '2026-10-06 19:00', '2026-10-06 18:30'),
    (6,  7, '2026-10-08 09:00', '2026-10-15 09:00', '2026-10-14 16:00'),
    (5,  5, '2026-10-21 16:00', '2026-10-21 22:00', '2026-10-21 22:10'),
    (2,  9, '2026-10-25 10:00', '2026-11-01 10:00', '2026-10-30 12:00'),
    (8,  8, '2026-11-10 08:00', '2026-11-20 18:00', NULL),
    (1,  4, '2026-11-24 07:00', '2026-11-24 20:00', '2026-11-24 19:45'),
    (3, 11, '2027-02-15 07:30', '2027-02-16 19:00', NULL);

INSERT INTO expenses (recorded_by, equipment_id, description, amount, currency, spent_on, category) VALUES
    (1, 1,    'Bought the speaker',            399, 'USD', '2026-09-28', 'EQUIPMENT'),
    (1, 2,    'Bought the printer',            189, 'USD', '2026-09-28', 'EQUIPMENT'),
    (2, 2,    'Ink refills',                    36, 'USD', '2026-10-15', 'SUPPLIES'),
    (2, NULL, '500 flyers',                     45, 'USD', '2026-10-03', 'PRINTING'),
    (1, 5,    'Microphone rental',             110, 'USD', '2026-10-21', 'EQUIPMENT'),
    (1, NULL, 'Manakish for the booth team',  1800000, 'LBP', '2026-10-05', 'FOOD'),
    (3, NULL, 'Taxi for voters, debate night', 1350000, 'LBP', '2026-10-21', 'TRANSPORT'),
    (2, 7,    'Banner stand repair',            15, 'USD', '2026-10-24', 'EQUIPMENT'),
    (1, NULL, 'Roll-up banners x3',             90, 'USD', '2026-10-02', 'PRINTING'),
    (3, 8,    'Bought the megaphone',           55, 'USD', '2026-11-01', 'EQUIPMENT'),
    (1, NULL, 'Water and juice, election day', 2250000, 'LBP', '2026-11-24', 'FOOD'),
    (2, NULL, 'Badges and lanyards',            28, 'USD', '2026-11-12', 'SUPPLIES');


-- These would all be refused by the constraints (uncomment one to try it):
-- INSERT INTO voters (full_name, phone, phone_normalized, promoter_id)
--     VALUES ('Karim again', '03 456 789', '3456789', 5);                        -- UNIQUE phone
-- INSERT INTO expenses (recorded_by, description, amount, currency, category)
--     VALUES (1, 'Refund', -20, 'USD', 'OTHER');                                  -- CHECK amount > 0
-- INSERT INTO sponsorships (sponsor_id, recorded_by, amount, currency)
--     VALUES (1, 1, 100, 'EUR');                                                  -- CHECK currency
-- INSERT INTO admins (account_id) VALUES (4);                                    -- account 4 is a promoter
-- INSERT INTO equipment_allocations (equipment_id, promoter_id, checkout_at, expected_return_at)
--     VALUES (1, 6, '2026-10-05 12:00', '2026-10-05 20:00');                     -- overlapping booking
-- DELETE FROM promoters WHERE account_id = 4;                                     -- has voters (RESTRICT)
