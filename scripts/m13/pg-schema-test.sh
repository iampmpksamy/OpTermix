#!/usr/bin/env bash
# M13-S2 (#107): build the database as an install does (the image, access file and first-start SQL of
# deployment/self-host, then gateway/migrations) in one throwaway container without a network, and run
# the isolation tests on generated rows. Removes only its own container and volume.
set -uo pipefail
cd "$(dirname "$0")/../.."
source scripts/m13/pg-test-db.sh
bad() { echo "FAIL $1"; exit 1; }
scripts/m13/pg-migrate.sh "${sql[@]}" 2> >(tee "$out.warn" >&2) || bad "migrations"
grep -q WARNING "$out.warn" && bad "a migration gives a warning (a GRANT that grants nothing is only a warning)"
rm -f "$out.warn"
[[ $(scripts/m13/pg-migrate.sh "${sql[@]}" | grep -c '^have ') == "$(ls gateway/migrations/*.sql | wc -l)" ]] || bad "a second run applies something"
echo "PASS migrations apply once, a second run changes nothing" | tee "$out"
for f in 10-fixtures 20-helpers t-s2-schema t-f1-composite-keys t-f5-context t-s3-identity t-s6-audit t-s9-knowledge t-s7-backup t-s4-new-hub t-s10-one-client t-client-limits; do
  "${sql[@]}" -Xq -v ON_ERROR_STOP=1 < "scripts/m13/sql/$f.sql" > "$out.1" 2>&1; rc=$?
  grep -E '^ ?(PASS|FAIL)|ERROR' "$out.1" | sed 's/^ //' | tee -a "$out" | grep -E '^FAIL|ERROR'
  [[ $rc == 0 ]] || { echo "FAIL $f stopped (psql exit $rc)" | tee -a "$out"; tail -5 "$out.1"; }
  echo "$f: $(grep -cE '^ ?PASS' "$out.1") pass, $(grep -cE '^ ?FAIL|ERROR' "$out.1") fail"
done
rm -f "$out.1"
# The hash again, computed outside the database from the stored columns (EVENT-SCHEMA.md section 12).
"${sql[@]}" -XAtq -v ON_ERROR_STOP=1 < scripts/m13/sql/audit-export.sql | python3 -I scripts/m13/audit-chain-check.py | tee -a "$out"
# The diagrams of the design show this database (ER-DIAGRAM.md sections 10 and 13).
if "${sql[@]}" -XAtq -v ON_ERROR_STOP=1 < scripts/m13/sql/er-catalog.sql | python3 -I scripts/m13/er-check.py design/database/ER-DIAGRAM.md; then echo "PASS the entity diagrams match the catalog" | tee -a "$out"
else echo "FAIL the entity diagrams do not match the catalog" | tee -a "$out"; fi
p=$(grep -c '^PASS' "$out"); f=$(grep -cE '^FAIL|ERROR' "$out")
echo "pg-schema-test: $p pass, $f fail"
[[ $f == 0 && $p -ge 100 ]]
