-- One account per person: a phone number (in any format) can only be registered once, like an email.
-- phone_normalized uses the same rules as PhoneNormalizer with the default country code 961:
-- Arabic/Persian digits -> ASCII, digits only, drop a leading 00, drop 961, drop leading zeros.
ALTER TABLE users ADD COLUMN phone_normalized VARCHAR(32);

WITH d AS (SELECT id, regexp_replace(translate(phone, '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹', '01234567890123456789'), '[^0-9]', '', 'g') AS v FROM users),
     d2 AS (SELECT id, CASE WHEN v LIKE '00%' THEN substr(v, 3) ELSE v END AS v FROM d),
     d3 AS (SELECT id, CASE WHEN v LIKE '961%' AND length(v) - 3 >= 6 THEN substr(v, 4) ELSE v END AS v FROM d2)
UPDATE users u SET phone_normalized = ltrim(d3.v, '0') FROM d3 WHERE d3.id = u.id;

-- Accounts created before this rule may already share a number: the oldest one keeps it for duplicate checks,
-- the others keep working (they still sign in with their email) but are left out of the uniqueness rule.
WITH ranked AS (SELECT id, row_number() OVER (PARTITION BY phone_normalized ORDER BY created_at, id) AS rn FROM users)
UPDATE users u SET phone_normalized = NULL FROM ranked r WHERE r.id = u.id AND r.rn > 1;

CREATE UNIQUE INDEX ux_users_phone_normalized ON users (phone_normalized);
