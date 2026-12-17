#!/bin/bash
# Runs every proof and saves its exact output as <proof>.out.txt next to it.
# usage: run_all.sh <schema-only database> <database with data> [app jar for P12]
#   schema-only database: created by applying the migrations V1..V3 and nothing else
cd "$(dirname "$0")"; FRESH=${1:-erd_fresh}; DATA=${2:-elections}; JAR=$3
export PGPASSWORD=${PGPASSWORD:-postgres}
run() { # $1 db, $2 script
  { echo "-- database: $1 ($(psql -h localhost -U postgres -X -tAc 'select version()' "$1" | cut -d, -f1))"; echo "-- run at: $(date -u +%FT%TZ)"; echo
    psql -h localhost -U postgres -X -e "$1" -f "$2" 2>&1; } > "${2%.*}.out.txt"
  echo "$2 -> ${2%.*}.out.txt"
}
run "$FRESH" P01_catalog.sql
for p in P02_entity_and_key_integrity.sql P03_referential_integrity.sql P04_domain_constraints.sql; do run "$FRESH" "$p"; done
{ echo "-- database: $DATA"; echo; ./P05_concurrent_signup_race.sh "$DATA"; } > P05_concurrent_signup_race.out.txt 2>&1; echo "P05 -> P05_concurrent_signup_race.out.txt"
for p in P06_functional_dependencies.sql P07_entry_is_not_the_person.sql P08_chasm_trap.sql P09_disjoint_generalization.sql P10_nullable_alternate_key.sql P11_derived_attributes.sql; do run "$DATA" "$p"; done
if [ -n "$JAR" ]; then ./P12_duplicate_migration_version.sh "$JAR" "$FRESH" > P12_duplicate_migration_version.out.txt 2>&1; echo "P12 -> P12_duplicate_migration_version.out.txt"; fi
