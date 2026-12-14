#!/usr/bin/env bash
# psql inside the final-validation container over its local unix socket. Usage: pg.sh <role> <db> [psql args...]
# SQL comes on stdin or through -c. Nothing is mounted: files are streamed through `docker exec -i`.
set -euo pipefail
R=$1; D=$2; shift 2
exec docker exec -i "${NAME:-m11final-pg-1}" psql -X -q -v ON_ERROR_STOP=1 -U "$R" -d "$D" "$@"
