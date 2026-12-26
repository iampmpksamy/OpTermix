#!/usr/bin/env bash
# M13-S4c (#109): a real Hub moves from SQLite to PostgreSQL, step by step as MIGRATION-PLAN.md section 7, on throwaway data.
#   scripts/m13/cutover-test.sh [an older Hub's program]       needs gateway/target/debug/optermix-hub
set -uo pipefail
# With pipefail a pipe into `grep -q` can fail although it matched: grep stops reading and the writer dies of it. `matches` reads everything.
matches() { local t; t=$(cat); grep "$@" <<< "$t"; }
cd "$(dirname "$0")/../.." || exit 1
hub=${HUB:-gateway/target/debug/optermix-hub}; old=${1:-}
[[ -x $hub ]] || { echo "no $hub" >&2; exit 2; }
export M13_PG_PUBLISH=1 HISTFILE=
source scripts/m13/pg-test-db.sh
work=$(mktemp -d); pid=
trap '[[ -z $pid ]] || kill "$pid" 2>/dev/null; docker rm -fv "$c" >/dev/null 2>&1; rm -f "$out"; rm -rf "$work"' EXIT
pass=0; fail=0
ok() { if [[ $1 == 0 ]]; then pass=$((pass + 1)); echo "PASS $2"; else fail=$((fail + 1)); echo "FAIL $2"; tail -n 4 "$work/log" 2>/dev/null | cut -c1-300; fi; }
q() { "${sql[@]}" -XAtq -v ON_ERROR_STOP=1 -c "$1"; }
admin() { docker exec -i "$c" psql -U postgres -d postgres -Xq -v ON_ERROR_STOP=1 "$@" >/dev/null; }
fresh() { admin -c 'SET client_min_messages = warning' -c 'DROP DATABASE IF EXISTS optermix WITH (FORCE)' -c 'CREATE DATABASE optermix TEMPLATE clean' -c 'REVOKE ALL ON DATABASE optermix FROM PUBLIC' -c 'GRANT CONNECT ON DATABASE optermix TO optermix_migrator, optermix_app, optermix_worker'; }
q "ALTER ROLE optermix_migrator PASSWORD 'cutover'; ALTER ROLE optermix_app PASSWORD 'cutover'"
at=$(docker port "$c" 5432/tcp | head -n 1)
port=$(python3 -I -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])'); base=http://127.0.0.1:$port
data=$work/data; mkdir -p "$data" "$work/ws"; chmod 700 "$data"
( umask 077; echo "postgres://optermix_app:cutover@$at/optermix" > "$work/url" )
settings=(REA_GW_BIND=127.0.0.1:"$port" REA_GW_DATA="$data" REA_GW_HC=/bin/false REA_GW_ROOTS="$work/ws" REA_GW_COOKIE_SECURE=0 REA_GW_ORIGINS="$base")
migrate=(env "${settings[@]}" OPTERMIX_HUB_MIGRATE_URL="postgres://optermix_migrator:cutover@$at/optermix" "$hub")
start() { # [setting ...]; true once the Hub answers, false when it ends
  env "${settings[@]}" "$@" "${program:-$hub}" > "$work/log" 2>&1 & pid=$!
  for _ in $(seq 100); do curl -fsS "$base/api/v1/health" >/dev/null 2>&1 && return 0; kill -0 "$pid" 2>/dev/null || { wait "$pid"; pid=; return 1; }; sleep 0.1; done
  return 1
}
stop() { [[ -z $pid ]] || { kill "$pid"; wait "$pid" 2>/dev/null; pid=; }; }
post() { curl -sS -o "$work/answer" -w '%{http_code}' -b "$work/jar" -c "$work/jar" -H "Origin: $base" -H 'content-type: application/json' ${csrf:+-H "x-csrf-token: $csrf"} -d "$2" "$base$1"; }
code() { curl -sS -o "$work/answer" -w '%{http_code}' -b "$work/jar" "$base$1"; }
hub_id() { curl -fsS "$base/api/v2/hub" | python3 -I -c 'import json,sys; d=json.load(sys.stdin); print(d["hub_id"], d.get("fingerprint"))'; }
on_pg=OPTERMIX_HUB_DATABASE_URL_FILE=$work/url
! start "$on_pg" && grep -q 'older than this Hub' "$work/log"; ok $? "the Hub does not start on a database without its schema"
"${migrate[@]}" migrate-postgres > "$work/log" 2>&1 && grep -q 'applied 0001_' "$work/log"; ok $? "the Hub's program makes the schema"
"${migrate[@]}" migrate-postgres > "$work/log" 2>&1 && grep -q 'nothing to do' "$work/log" && [[ $(scripts/m13/pg-migrate.sh "${sql[@]}" | grep -vc '^have') == 0 ]]; ok $? "a second time there is nothing to do, and the development script agrees on every checksum"
[[ $(q "SET SESSION AUTHORIZATION optermix_app; SELECT count(*) FROM optermix.startup_problems()") == 0 ]]; ok $? "the start-up check finds nothing"
q "INSERT INTO platform.schema_migrations VALUES ('9999_later', 'ddl', now(), 'x')"; ! start "$on_pg" && grep -q 'from a newer Hub' "$work/log"; ok $? "it does not start on a newer schema"
q "DELETE FROM platform.schema_migrations WHERE version = '9999_later'"
admin -c 'ALTER DATABASE optermix RENAME TO clean'; fresh

# The Hub as it is today
start; ok $? "a Hub on SQLite starts"
post /api/v1/setup "{\"token\":\"$(tr -d '\n' < "$data/setup-token")\",\"username\":\"owner\",\"password\":\"a cutover passphrase\"}" | matches -q '^20'; ok $? "its owner is set up"
[[ $(post /api/v1/auth/login '{"username":"owner","password":"a cutover passphrase"}') == 200 && $(code /api/v1/sessions) == 200 ]]; ok $? "and signed in"
before=$(hub_id)
! "${migrate[@]}" close-sqlite > "$work/log" 2>&1 && grep -q E_NOT_IMPORTED "$work/log"; ok $? "nothing is closed before an import"
env "${settings[@]}" "$hub" backup "$work/one.db" >/dev/null; ok $? "the copy"
"${migrate[@]}" to-postgres "$work/one.db" "$work/one.db.hub.key" > "$work/log" 2>&1; ok $? "the import"
! "${migrate[@]}" close-sqlite > "$work/log" 2>&1 && grep -q E_IN_USE "$work/log"; ok $? "a running Hub's file is not closed: E_IN_USE"
post /api/v1/auth/login '{"username":"owner","password":"wrong, after the copy"}' >/dev/null
stop
! "${migrate[@]}" close-sqlite > "$work/log" 2>&1 && grep -q E_SOURCE_CHANGED "$work/log"; ok $? "what was written after the copy is not lost: E_SOURCE_CHANGED"
! start "$on_pg" && grep -q 'still in use by a Hub on SQLite' "$work/log"; ok $? "the Hub does not start on PostgreSQL beside an open gateway.db"
start; ok $? "the refusals left the Hub on SQLite as it was"
[[ $(code /api/v1/sessions) == 200 ]]; ok $? "with its session"
stop

# Again, now with the Hub stopped before the copy
fresh
env "${settings[@]}" "$hub" backup "$work/two.db" >/dev/null && "${migrate[@]}" to-postgres "$work/two.db" "$work/two.db.hub.key" > "$work/log" 2>&1; ok $? "a new copy goes into an empty database"
! env "${settings[@]}" OPTERMIX_HUB_MIGRATE_URL="$(cat "$work/url")" "$hub" close-sqlite > "$work/log" 2>&1 && grep -q E_TARGET_ROLE "$work/log"; ok $? "the Hub's own role may not close it"
"${migrate[@]}" close-sqlite > "$work/log" 2>&1; ok $? "the old file is closed"
"${migrate[@]}" close-sqlite > "$work/log2" 2>&1 && diff <(grep cutover_at "$work/log") <(grep cutover_at "$work/log2"); ok $? "a second time changes nothing, the recorded time neither"
sum=$(sha256sum "$data/gateway.db"); files=$(ls "$data")
! start && grep -q 'moved to PostgreSQL' "$work/log"; ok $? "this version refuses the closed file on SQLite"
if [[ -n $old ]]; then ! program=$old start && grep -q 'newer gateway (schema 1000)' "$work/log"; ok $? "an older Hub refuses it too ($("$old" --version 2>/dev/null || echo "$old"))"; fi
[[ $(sha256sum "$data/gateway.db") == "$sum" && $(ls "$data") == "$files" ]]; ok $? "neither changed a byte or left a file"

# On PostgreSQL
start "$on_pg"; ok $? "the Hub starts on PostgreSQL"
[[ $(hub_id) == "$before" ]]; ok $? "it is the same Hub: id and key"
[[ $(code /api/v1/sessions) == 200 ]]; ok $? "the browser is still signed in"
[[ $(post /api/v1/auth/login '{"username":"owner","password":"not it"}') == 401 && $(post /api/v1/auth/login '{"username":"owner","password":"a cutover passphrase"}') == 200 ]]; ok $? "the password is the same"
stop; start "$on_pg" && [[ $(code /api/v1/sessions) == 200 ]]; ok $? "and after a restart"
[[ $(q "SET SESSION AUTHORIZATION optermix_worker; SELECT count(*) FROM optermix.verify_audit()") == 0 ]]; ok $? "the audit chain is whole, across the move"
stop

# Back, before the owner accepted the move: the copy takes the closed file's place (ROLLBACK-PLAN.md section 3)
rm "$data/gateway.db"; cp "$work/two.db" "$data/gateway.db"; chmod 600 "$data/gateway.db"
start && [[ $(hub_id) == "$before" && $(post /api/v1/auth/login '{"username":"owner","password":"a cutover passphrase"}') == 200 ]]; ok $? "the copy brings the Hub on SQLite back"
stop
echo "cutover-test: $pass pass, $fail fail"
[[ $fail == 0 ]]
