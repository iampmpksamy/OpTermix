#!/usr/bin/env bash
# Run one test file as `postgres` (the file switches roles with \c) and time it. Usage: run-sql.sh <db> <file.sql>
set -euo pipefail
H=$(dirname "$0"); t0=$(date +%s.%N)
echo "# $(basename "$2") on $1, started $(date -u +%FT%TZ)"
"$H/pg.sh" postgres "$1" < "$2"
t1=$(date +%s.%N); echo "# ended $(date -u +%FT%TZ), elapsed_s $(echo "$t1 - $t0" | bc)"
