#!/usr/bin/env bash
# Create an empty migration target database with the prototype schema (as `postgres`).
set -euo pipefail
D=$1; P=$(dirname "$0")/pg.sh; S=$(dirname "$0")/../sql
$P postgres postgres -c "CREATE DATABASE $D"
$P postgres "$D" < "$S/01-database.sql"; $P postgres "$D" < "$S/02-schema.sql"; $P postgres "$D" < "$S/03-rls-grants.sql"
$P postgres "$D" -c "GRANT CREATE ON DATABASE $D TO optermix_migrator"
