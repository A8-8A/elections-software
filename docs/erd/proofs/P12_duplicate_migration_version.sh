#!/bin/bash
# P12: Reproduces the startup failure "Found more than one migration with version 2".
# The catalog table flyway_schema_history identifies each schema version by its version number, so two
# migration files with the same version are ambiguous metadata and Flyway refuses to start.
# usage: P12_duplicate_migration_version.sh <path-to-app-jar> <database>
JAR=$1; DB=${2:-erd_fresh}
DIR=$(mktemp -d); cp "$(dirname "$0")/../../../backend/src/main/resources/db/migration/"V*.sql "$DIR/"
printf -- '-- stale copy of the discarded phone-login migration\nSELECT 1;\n' > "$DIR/V2__open_signup_phone_login.sql"
ls -1 "$DIR"
JWT_SECRET=proof-secret-proof-secret-proof-secret COOKIE_SECURE=false \
DATABASE_URL="postgresql://postgres:postgres@localhost:5432/$DB" \
timeout 120 java -jar "$JAR" --spring.flyway.locations="filesystem:$DIR" --server.port=0 2>&1 \
  | grep -oE "FlywayException: .*|Found more than one migration.*" | sort -u | head -3
rm -rf "$DIR"
