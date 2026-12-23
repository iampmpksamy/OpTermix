#!/usr/bin/env bash
# M13-S4c (#109): the Hub suites with the Hub on PostgreSQL. Every Hub gets its own new, empty database of one throwaway server.
#   scripts/m13/pg-suites.sh OUT_DIR [suite ...]      suites of scripts/ci/hub-suites.sh; not the migrations between SQLite versions
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1
out_dir=${1:?usage: scripts/m13/pg-suites.sh OUT_DIR [suite ...]}; shift
(( $# )) || set -- gateway-pairing pairing sync connector mobile files security
export M13_PG_PUBLISH=1
# The access file of an install admits the Hub to the database `optermix` only; here also to the ones made below.
work=$(mktemp -d); export M13_PG_HBA=$work/pg_hba.conf
sed -E 's/^(host[[:space:]]+)optermix([[:space:]]+all[[:space:]]+samenet)/\1optermix,\/^hub_\2/' deployment/self-host/postgres/pg_hba.conf > "$M13_PG_HBA"
grep -q 'optermix,/^hub_' "$M13_PG_HBA" || { echo "pg-suites: pg_hba.conf has no line that admits the Hub"; exit 1; }
chmod 755 "$work"; chmod 644 "$M13_PG_HBA"
source scripts/m13/pg-test-db.sh
trap 'docker rm -fv "$c" >/dev/null 2>&1; rm -f "$out"; rm -rf "$work"' EXIT
admin() { docker exec -i "$c" psql -U postgres -d postgres -XAtq -v ON_ERROR_STOP=1 -c "$1"; }
scripts/m13/pg-migrate.sh "${sql[@]}" >/dev/null || exit 1
# The tables as SQLite has them, for the suites that look into the database (gateway/tests/hub-db.mjs).
{ cat scripts/m13/sql/legacy-views.sql; python3 -I scripts/m13/event_names.py gateway/src/store/audit.rs; } | "${sql[@]}" -Xq -v ON_ERROR_STOP=1 || exit 1
admin "ALTER ROLE optermix_app PASSWORD 'suite-test'"; admin 'ALTER DATABASE optermix RENAME TO clean'
cat > "$work/new" <<NEW
#!/usr/bin/env bash
# Makes one empty database and writes its address into the file \$1 (scripts/m08-sandbox.sh, M08_PG_NEW).
set -euo pipefail
db=hub_\$(date +%s%N)
docker exec -i $c psql -U postgres -d postgres -Xq -v ON_ERROR_STOP=1 -c "CREATE DATABASE \$db TEMPLATE clean" \
  -c "REVOKE ALL ON DATABASE \$db FROM PUBLIC" -c "GRANT CONNECT ON DATABASE \$db TO optermix_app" >/dev/null
( umask 077; echo "postgres://optermix_app:suite-test@$(docker port "$c" 5432/tcp | head -n 1)/\$db" > "\$1" )
NEW
cat > "$work/sql" <<SQL
#!/usr/bin/env bash
# Looks into the database whose address is in the file \$1: query (SQL on standard input), dump, or drop.
set -euo pipefail
db=\$(sed 's,.*/,,' "\$1"); [[ \$db =~ ^hub_[0-9]+\$ ]]
case \$2 in
  query) { echo "SET search_path = legacy, pg_catalog;"; cat; } | docker exec -i $c psql -U postgres -d "\$db" -XAtq -v ON_ERROR_STOP=1 ;;
  dump)  docker exec $c pg_dump -U postgres -d "\$db" --data-only --exclude-schema=legacy
         docker exec $c psql -U postgres -d "\$db" -XAtq -v ON_ERROR_STOP=1 -c "SELECT id FROM legacy.devices UNION ALL SELECT id FROM legacy.mobile_devices" ;;
  drop)  docker exec $c psql -U postgres -d postgres -XAtq -v ON_ERROR_STOP=1 -c "DROP DATABASE \$db" -c "SELECT count(*) FROM pg_database WHERE datname = '\$db'" ;;
  *) exit 2 ;;
esac
SQL
chmod +x "$work/new" "$work/sql"
M08_PG_NEW="$work/new" M08_PG_SQL="$work/sql" scripts/ci/hub-suites.sh "$out_dir" "$@"; rc=$?
# What the Hubs left: a whole audit chain in every database, and something in it.
n=0
for db in $(admin "SELECT datname FROM pg_database WHERE starts_with(datname, 'hub_')"); do
  bad=$(docker exec -i "$c" psql -U postgres -d "$db" -XAtq -c 'SELECT chain_id, problem FROM optermix.verify_audit() WHERE problem IS NOT NULL') || rc=1
  [[ -z $bad ]] || { echo "pg-suites: the audit chain of $db is broken: $bad"; rc=1; }
  events=$(docker exec -i "$c" psql -U postgres -d "$db" -XAtq -c 'SELECT count(*) FROM activity.security_audit_events')
  if [[ $events -gt 0 ]]; then n=$((n + 1)); fi
done
echo "pg-suites: $n database(s) used, audit chains checked"
[[ $n -gt 0 && $rc == 0 ]]
