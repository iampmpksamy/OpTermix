#!/usr/bin/env bash
# M13-S2 (#107): apply gateway/migrations/*.sql in order, each in one transaction as optermix_migrator,
# and record it with its SHA-256 in platform.schema_migrations. A recorded migration is skipped; one
# whose file changed since is refused.
#   scripts/m13/pg-migrate.sh <psql command...>     e.g. docker exec -i <container> psql -U postgres -d optermix
# Development and tests only: an install uses `optermix-hub migrate-postgres` (gateway/src/pg_schema.rs).
set -euo pipefail
cd "$(dirname "$0")/../../gateway/migrations"
rows=
q() { "$@" -XAtq -v ON_ERROR_STOP=1; }
for f in [0-9][0-9][0-9][0-9]_*.sql; do
  v=${f%.sql}; sum=$(sha256sum "$f" | cut -d' ' -f1)
  have=$(echo "SELECT to_regclass('platform.schema_migrations') IS NOT NULL" | q "$@")
  if [[ $have == t ]]; then have=$(echo "SELECT checksum FROM platform.schema_migrations WHERE version = '$v'" | q "$@"); else have=; fi
  if [[ $have == "$sum" ]]; then echo "have $v"; continue; fi
  [[ -z $have ]] || { echo "pg-migrate: $v was applied with another content ($have)" >&2; exit 1; }
  # 0001 runs before the table exists: it is recorded in the transaction of 0002.
  rows="${rows:+$rows, }('$v', 'ddl', now(), '$sum')"; record=
  if [[ $v != 0001_* ]]; then
    record="INSERT INTO platform.schema_migrations (version, kind, applied_at, checksum) VALUES $rows;"; rows=
  fi
  { echo "SET SESSION AUTHORIZATION optermix_migrator; BEGIN;"; cat "$f"; echo "$record COMMIT;"; } | q "$@" >/dev/null
  echo "applied $v"
done
