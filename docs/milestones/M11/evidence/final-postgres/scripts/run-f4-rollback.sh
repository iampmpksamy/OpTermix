#!/usr/bin/env bash
# F4 + rollback security: rebuild optermix_mig, import the legacy fixture with the revised importer, then the
# rollback regression. Needs W (scratchpad work folder) with data/fixture-legacy.db and its .legacy.json manifest.
set -uo pipefail
H=$(cd "$(dirname "$0")" && pwd); W=${W:?}; O=$W/out
"$H/pg.sh" postgres postgres -c "DROP DATABASE IF EXISTS optermix_mig"
"$H/make-db.sh" optermix_mig migration-target > "$O/make-optermix_mig.txt" 2>&1; grep -E "FAIL|ERROR" "$O/make-optermix_mig.txt"
echo "# migrate $(date -u +%FT%TZ)"
python3 -I "$H/migrate.py" --source "$W/data/fixture-legacy.db" --db optermix_mig --sqldir "$H/../sql" --report "$O/f4-migrate-legacy.json"
echo "# rollback $(date -u +%FT%TZ)"
W=$W "$H/t-rollback.sh" > "$O/t-rollback.txt" 2>&1
grep -cE '^ ?PASS' "$O/t-rollback.txt" | sed 's/^/rollback PASS lines: /'; grep -E 'FAIL|ERROR|Traceback' "$O/t-rollback.txt"; echo "# end $(date -u +%FT%TZ)"
