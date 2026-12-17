-- Same rule as PhoneNormalizer (country code 961) and migration V3, as a session-only function.
CREATE FUNCTION pg_temp.norm(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT ltrim(CASE WHEN v2 LIKE '961%' AND length(v2) - 3 >= 6 THEN substr(v2, 4) ELSE v2 END, '0')
  FROM (SELECT CASE WHEN v LIKE '00%' THEN substr(v, 3) ELSE v END AS v2
        FROM (SELECT regexp_replace(translate(p, '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹', '01234567890123456789'), '[^0-9]', '', 'g') AS v) a) b
$$;
