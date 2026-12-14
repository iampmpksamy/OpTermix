#!/usr/bin/env bash
# F2: build optermix_perf, generate the data set, build the indexes, then measure. Usage: run-perf.sh <output folder> [gen|measure|all]
set -uo pipefail
H=$(cd "$(dirname "$0")" && pwd); O=$1; WHAT=${2:-all}; P=$H/pg.sh; S=$H/../sql
if [ "$WHAT" != measure ]; then
  $P postgres postgres -c "DROP DATABASE IF EXISTS optermix_perf"
  $P postgres postgres -c "DROP ROLE IF EXISTS optermix_app_rowfn"
  $H/make-db.sh optermix_perf empty > "$O/make-optermix_perf.txt" 2>&1 || { echo "make-db failed"; exit 1; }
  echo "# generate $(date -u +%FT%TZ)"; $P postgres optermix_perf < "$S/30-perf-generate.sql" > "$O/f2-generate.txt" 2>&1 || { tail -5 "$O/f2-generate.txt"; exit 1; }
  echo "# indexes $(date -u +%FT%TZ)"; $P postgres optermix_perf < "$S/32-perf-indexes.sql" > "$O/f2-indexes.txt" 2>&1 || { tail -5 "$O/f2-indexes.txt"; exit 1; }
  $P postgres optermix_perf < "$S/31-perf-search.sql" > "$O/f2-search-fns.txt" 2>&1 || { tail -5 "$O/f2-search-fns.txt"; exit 1; }
  echo "# generated $(date -u +%FT%TZ)"
fi
if [ "$WHAT" != gen ]; then
  echo "# measure $(date -u +%FT%TZ)"; "$H/run-sql.sh" optermix_perf "$S/t-f2-perf.sql" > "$O/t-f2.txt" 2>&1; echo "measure rc=$?"
fi
