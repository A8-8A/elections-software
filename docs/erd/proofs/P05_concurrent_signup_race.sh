#!/bin/bash
# P05: Why "check first, then insert" is not enough (the 500 error found in load testing).
# Two sessions sign up with the same email at the same moment. Both checks pass (neither row is
# committed yet); the UNIQUE index on lower(email) — the alternate key — is what stops the second.
# usage: P05_concurrent_signup_race.sh <database>
DB=${1:-elections}; export PGPASSWORD=${PGPASSWORD:-postgres}
P="psql -h localhost -U postgres -X -q $DB"
EMAIL="race.$(date +%s)@test.com"
signup() {   # $1 = session name, $2 = phone
  $P <<SQL 2>&1 | sed "s/^/[$1] /"
BEGIN;
SELECT '$1 check: accounts with this email = ' || count(*) FROM users WHERE lower(email) = lower('$EMAIL');
SELECT pg_sleep(1);  -- both sessions have now passed the check
INSERT INTO users (first_name, last_name, email, phone, password_hash) VALUES ('Race', '$1', '$EMAIL', '$2', 'x');
COMMIT;
SQL
}
signup A 70444441 & signup B 70444442 & wait
echo "rows with $EMAIL after both sessions: $($P -tAc "select count(*) from users where email = '$EMAIL'")"
$P -c "delete from users where email = '$EMAIL'" >/dev/null   # clean up
