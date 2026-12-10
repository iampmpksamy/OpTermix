#!/usr/bin/env bash
# Create a database with the revised schema. Usage: make-db.sh <db> [fixtures|empty|migration-target]
#   fixtures         : schema + audit partitions + ingestion function + 10-fixtures + test helpers (F1, F3, F5)
#   empty            : schema + audit partitions + ingestion function + helpers (F2 data is generated separately)
#   migration-target : schema only, for migrate.py (the importer makes the audit partitions)
set -euo pipefail
D=$1; MODE=${2:-fixtures}; H=$(dirname "$0"); P=$H/pg.sh; S=$H/../sql
$P postgres postgres -c "CREATE DATABASE $D"
for f in 01-database 02-schema 03-rls-grants; do $P postgres "$D" < "$S/$f.sql"; done
if [ "$MODE" != migration-target ]; then
  $P postgres "$D" < "$S/05-audit-partitions.sql"; $P postgres "$D" < "$S/06-ingest.sql"
  [ "$MODE" = fixtures ] && $P postgres "$D" < "$S/10-fixtures.sql"
  $P postgres "$D" < "$S/20-helpers.sql"
else
  $P postgres "$D" -c "GRANT CREATE ON DATABASE $D TO optermix_migrator"
fi
$P postgres "$D" < "$S/04-assert-catalog.sql"
