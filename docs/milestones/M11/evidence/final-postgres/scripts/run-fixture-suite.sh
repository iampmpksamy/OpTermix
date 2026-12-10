#!/usr/bin/env bash
# Rebuild optermix_final from scratch and run F1, F3 (sequential, concurrent) and F5 in that order.
# Usage: run-fixture-suite.sh <output folder>
set -uo pipefail
H=$(cd "$(dirname "$0")" && pwd); O=$1
"$H/pg.sh" postgres postgres -c "DROP DATABASE IF EXISTS optermix_final"
"$H/make-db.sh" optermix_final fixtures > "$O/make-optermix_final.txt" 2>&1
grep -E "PASS|FAIL|ERROR" "$O/make-optermix_final.txt"
for t in f1-composite-keys:t-f1 f3-dedup:t-f3 f5-instance-admin:t-f5; do
  "$H/run-sql.sh" optermix_final "$H/../sql/t-${t%%:*}.sql" > "$O/${t##*:}.txt" 2>&1
  echo "${t##*:}: rc=$? pass=$(grep -cE '^ ?PASS' "$O/${t##*:}.txt") fail=$(grep -cE 'FAIL|ERROR' "$O/${t##*:}.txt") $(grep elapsed "$O/${t##*:}.txt")"
  [ "${t##*:}" = t-f3 ] && { "$H/t-f3-concurrent.sh" > "$O/t-f3-concurrent.txt" 2>&1; echo "t-f3-concurrent: rc=$? pass=$(grep -cE '^ ?PASS' "$O/t-f3-concurrent.txt") fail=$(grep -cE 'FAIL|ERROR' "$O/t-f3-concurrent.txt") $(grep elapsed "$O/t-f3-concurrent.txt" | tr '\n' ' ')"; }
done
f=$(cat "$O"/t-f1.txt "$O"/t-f3.txt "$O"/t-f3-concurrent.txt "$O"/t-f5.txt "$O/make-optermix_final.txt" | grep -cE 'FAIL|ERROR')
echo "suite failures: $f"; [ "$f" = 0 ]
