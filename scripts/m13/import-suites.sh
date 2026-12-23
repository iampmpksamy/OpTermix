#!/usr/bin/env bash
# M13-S4 (#109): import every database that the Hub suites left (scripts/m08-sandbox.sh, M08_KEEP_DB): what real Hubs
# wrote with real desktops, phones and SSH machines, not what a generator thinks they write. Each goes into a new database.
#   scripts/m13/import-suites.sh <folder>        needs gateway/target/debug/optermix-hub
set -uo pipefail
cd "$(dirname "$0")/../.."
dir=${1:?usage: import-suites.sh <folder>}; hub=${HUB:-gateway/target/debug/optermix-hub}
[[ -x $hub ]] || { echo "no $hub" >&2; exit 2; }
export M13_PG_PUBLISH=1
source scripts/m13/pg-test-db.sh
work=$(mktemp -d); trap 'docker rm -fv "$c" >/dev/null 2>&1; rm -f "$out"; rm -rf "$work"' EXIT
admin() { docker exec -i "$c" psql -U postgres -d postgres -XAtq -v ON_ERROR_STOP=1 -c 'SET client_min_messages = warning' -c "$1" >/dev/null; }
scripts/m13/pg-migrate.sh "${sql[@]}" >/dev/null || exit 1
admin "ALTER ROLE optermix_migrator PASSWORD 'import-test'"; admin 'ALTER DATABASE optermix RENAME TO clean'
url=postgres://optermix_migrator:import-test@$(docker port "$c" 5432/tcp | head -n 1)/optermix
n=0; fail=0
for db in "$dir"/*.db; do
  [[ -f $db ]] || break
  name=$(basename "$db" .db)
  # Suites that never set the Hub up, or that end on an older schema, have nothing to import.
  read -r version owner < <(python3 -I -c 'import sqlite3,sys; d=sqlite3.connect(sys.argv[1]); v=d.execute("PRAGMA user_version").fetchone()[0]; print(v, d.execute("SELECT count(*) FROM owner").fetchone()[0])' "$db")
  if [[ $version != 3 || $owner != 1 ]]; then echo "skip $name (schema $version, $owner owner)"; continue; fi
  admin 'DROP DATABASE IF EXISTS optermix'; admin 'CREATE DATABASE optermix TEMPLATE clean'; admin 'REVOKE ALL ON DATABASE optermix FROM PUBLIC'; admin 'GRANT CONNECT ON DATABASE optermix TO optermix_migrator, optermix_app, optermix_worker'
  n=$((n + 1))
  if REA_GW_DATA=$work OPTERMIX_HUB_MIGRATE_URL=$url "$hub" to-postgres "$db" "$db.hub.key" > "$work/report" 2> "$work/error"; then
    python3 -I -c 'import json,sys; t=open(sys.argv[1]).read(); r=json.loads(t[t.index("{\n"):]); print("PASS %s: %d fields, " % (sys.argv[2], r["fields_compared"]) + ", ".join("%s %d" % (k,v) for k,v in r["rows"].items() if v))' "$work/report" "$name" || fail=$((fail + 1))
  else fail=$((fail + 1)); echo "FAIL $name: $(tail -n 4 "$work/error" | tr '\n' ' ' | cut -c1-400)"; fi
done
echo "import-suites: $n database(s), $fail fail"
[[ $n -ge ${MIN:-6} && $fail == 0 ]]
