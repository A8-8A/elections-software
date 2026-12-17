#!/bin/bash
# P13: The derived attributes the application shows (dashboard + leaderboard) equal the relational-algebra
# definition in P11, computed independently in SQL. Requires the app running on the same database.
# usage: P13_app_matches_sql.sh <database> <base url> <admin email> <admin password>
DB=${1:-elections}; BASE=${2:-http://localhost:8080}; export PGPASSWORD=${PGPASSWORD:-postgres}
J=$(mktemp); curl -s -c $J "$BASE/api/auth/csrf" >/dev/null; T=$(awk '/XSRF-TOKEN/{print $7}' $J)
curl -s -b $J -c $J -H "X-XSRF-TOKEN: $T" -H 'Content-Type: application/json' "$BASE/api/admin/auth/login" \
     -d "{\"email\":\"$3\",\"password\":\"$4\"}" >/dev/null
api_stats=$(curl -s -b $J "$BASE/api/admin/stats" | python3 -c 'import json,sys; s=json.load(sys.stdin); print(s["totalEntries"], s["uniqueVotes"], s["duplicateEntries"])')
curl -s -b $J "$BASE/api/admin/leaderboard" | python3 -c 'import json,sys; [print(e["promoterId"], e["votes"], e["duplicates"]) for e in json.load(sys.stdin) if e["totalSubmitted"]>0]' | sort -n > $J.api
sql_stats=$(psql -h localhost -U postgres -X -tA -F' ' "$DB" -c "WITH r AS (SELECT row_number() OVER (PARTITION BY phone_normalized ORDER BY created_at, id) rn FROM voters) SELECT count(*), count(*) FILTER (WHERE rn=1), count(*) FILTER (WHERE rn>1) FROM r")
psql -h localhost -U postgres -X -tA -F' ' "$DB" -c "WITH r AS (SELECT promoter_id, row_number() OVER (PARTITION BY phone_normalized ORDER BY created_at, id) rn FROM voters) SELECT promoter_id, count(*) FILTER (WHERE rn=1), count(*) FILTER (WHERE rn>1) FROM r WHERE promoter_id IS NOT NULL GROUP BY promoter_id ORDER BY promoter_id" > $J.sql
echo "dashboard (entries counted duplicates)  app: $api_stats"
echo "                                        sql: $sql_stats"
[ "$api_stats" = "$sql_stats" ] && echo "MATCH: dashboard totals" || echo "DIFFERENT: dashboard totals"
echo "leaderboard rows with activity: app $(wc -l < $J.api), sql $(wc -l < $J.sql)"
diff -q $J.api $J.sql >/dev/null && echo "MATCH: every promoter's counted votes and duplicates are identical" || { echo "DIFFERENT:"; diff $J.api $J.sql | head; }
rm -f $J $J.api $J.sql
