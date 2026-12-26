#!/usr/bin/env bash
# M13 (#109, #110): an install moves to PostgreSQL and back with deployment/self-host/move-database.sh, and its backups bring the Hub
# back to a chosen second, twice. A throwaway Compose project from a copy of deployment/self-host; removes only what it made.
#   scripts/m13/install-drill.sh <image version> <uid>       (images optermix-hub and optermix-postgres of that tag)
# Environment: M13_PORT, M13_SUBNETS as for postgres-service.sh. Takes about eight minutes: a way back waits two.
set -uo pipefail
# With pipefail a pipe into `grep -q` can fail although it matched: grep stops reading and the writer dies of it. `matches` reads everything.
matches() { local t; t=$(cat); grep "$@" <<< "$t"; }
version=${1:?usage: install-drill.sh <version> <uid>}; uid=${2:?uid}
root=$(cd "$(dirname "$0")/../.." && pwd -P)
port=${M13_PORT:-18916}; project=optermix-m13in-$$; tmp=$(mktemp -d); base=http://127.0.0.1:$port
image=optermix-postgres:$version-uid$uid
unset COMPOSE_FILE COMPOSE_PROFILES COMPOSE_PROJECT_NAME
cp -r "$root/deployment/self-host" "$tmp/host"; cd "$tmp/host" || exit 1; rm -rf backups .env
if [[ -n ${M13_SUBNETS:-} ]]; then
  read -r front internal <<<"$M13_SUBNETS"
  printf 'networks:\n  default: {ipam: {config: [{subnet: %s}]}}\n  internal: {ipam: {config: [{subnet: %s}]}}\n' "$front" "$internal" > compose.override.yaml
fi
cleanup() {
  docker compose down -v --timeout 30 >/dev/null 2>&1
  for v in pgdata r1 r2; do docker volume rm "${project}_$v" >/dev/null 2>&1; done
  rm -rf -- "$tmp"
}
trap cleanup EXIT
pass=0; fail=0
ok() { if [[ $1 == 0 ]]; then pass=$((pass + 1)); echo "PASS $2"; else fail=$((fail + 1)); echo "FAIL $2"; tail -n 12 "$tmp/log" | cut -c1-300; fi; }
docker run --rm --network none --entrypoint optermix-backup "$image" keygen > "$tmp/keys" || { echo "no image $image" >&2; exit 2; }
grep -oE 'backup key: +AGE-.*' "$tmp/keys" > "$tmp/backup.key"
{ printf 'OPTERMIX_PROJECT=%s\nOPTERMIX_VERSION=%s\nOPTERMIX_UID=%s\nOPTERMIX_PORT=%s\nCOMPOSE_PROFILES=postgres,backup\n' "$project" "$version" "$uid" "$port"; grep '^OPTERMIX_' "$tmp/keys"; } > .env
sql() { docker compose exec -T postgres psql -XAtq -v ON_ERROR_STOP=1 -d optermix "$@"; }
healthy() { for _ in $(seq 90); do [[ $(docker inspect -f '{{.State.Health.Status}}' "$project-$1-1" 2>/dev/null) == healthy ]] && return 0; sleep 1; done; return 1; }
call() { # <method> <path> [json]; the answer goes to $tmp/answer
  curl -sS -o "$tmp/answer" -w '%{http_code}' -X "$1" -b "$tmp/jar" -c "$tmp/jar" -H "Origin: $base" -H "x-csrf-token: $(cat "$tmp/csrf" 2>/dev/null)" ${3:+-H 'content-type: application/json' -d "$3"} "$base$2"
}
field() { python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get(sys.argv[2]))' "$tmp/answer" "$1"; }
login() { local c; c=$(call POST /api/v1/auth/login "{\"username\":\"owner\",\"password\":\"$1\"}"); [[ $c == 200 ]] || return 1; field csrf > "$tmp/csrf"; }
hub() { call GET /api/v2/hub >/dev/null; field "$1"; }
rename() { call POST /api/v2/auth/reauth "{\"password\":\"$pw\"}" >/dev/null; [[ $(call PUT /api/v2/settings/ecosystem "{\"hub_name\":\"$1\"}") == 200 && $(hub name) == "$1" ]]; }
move() { ./move-database.sh "$@" > "$tmp/log" 2>&1; }
in_env() { grep -q compose.postgres.yaml .env; }
pw="the owner of the drill"

docker compose up -d --no-build > "$tmp/log" 2>&1; healthy gateway && healthy postgres; ok $? "an install on SQLite, with PostgreSQL beside it"
token=$(docker compose exec -T gateway cat /data/setup-token | tr -d '\r\n')
[[ $(call POST /api/v1/setup "{\"token\":\"$token\",\"username\":\"owner\",\"password\":\"$pw\"}") == 20* ]] && login "$pw"; ok $? "its owner is signed in"
id=$(hub hub_id); key=$(docker compose exec -T gateway sha256sum /data/hub.key)
for _ in $(seq 60); do docker compose exec -T backup optermix-backup health >/dev/null 2>&1 && break; sleep 1; done
healthy backup; ok $? "the backup job is healthy"
! ./move-database.sh to-postgres < /dev/null > "$tmp/log" 2>&1 && ! in_env; ok $? "nothing moves without a yes"

echo OPTERMIX_HUB_TRUSTED_PROXIES=172.31.255.1/32 >> .env; docker compose up -d --no-build gateway > "$tmp/log" 2>&1; healthy gateway
! move to-postgres --yes && grep -q 'OPTERMIX_HUB_PROXY_SOCKET' "$tmp/log" && ! in_env; ok $? "nothing moves while the Hub trusts an address that other programs share"
sed -i '/TRUSTED_PROXIES/d' .env; docker compose up -d --no-build gateway > "$tmp/log" 2>&1; healthy gateway

# A move that fails after the Hub stopped
"$root/scripts/m13/pg-migrate.sh" docker exec -i "$project-postgres-1" psql -d optermix >/dev/null; sql -c 'REVOKE INSERT ON identity.users FROM optermix_migrator'
! move to-postgres --yes && grep -q E_TRANSFORM_FAILED "$tmp/log" && ! in_env && healthy gateway && [[ $(call GET /api/v1/sessions) == 200 ]]; ok $? "a move that fails half-way: the Hub runs on SQLite as before, the browser is still signed in"
sql -c 'GRANT INSERT ON identity.users TO optermix_migrator'

# One that fails after the old file was closed: the record of the cutover cannot be written
sql -c "CREATE FUNCTION public.no_cutover() RETURNS trigger LANGUAGE plpgsql AS \$\$ BEGIN IF NEW.kind = 'cutover' THEN RAISE EXCEPTION 'drill'; END IF; RETURN NEW; END \$\$; CREATE TRIGGER no_cutover BEFORE INSERT ON platform.schema_migrations FOR EACH ROW EXECUTE FUNCTION public.no_cutover()"
! move to-postgres --yes && grep -q 'the Hub runs on SQLite as before' "$tmp/log" && ! in_env && healthy gateway && [[ $(hub hub_id) == "$id" && $(call GET /api/v1/sessions) == 200 ]]; ok $? "a move that fails after the old file was closed: the Hub runs on SQLite as before"
s=$(date +%s); move to-postgres --yes; ok $? "the move to PostgreSQL ($(( $(date +%s) - s )) s)"
in_env && docker compose logs --no-color gateway 2>&1 | matches -q 'database: PostgreSQL'; ok $? "the Hub runs on PostgreSQL"
[[ $(hub hub_id) == "$id" && $(docker compose exec -T gateway sha256sum /data/hub.key) == "$key" && $(call GET /api/v1/sessions) == 200 ]]; ok $? "same Hub, same key, the browser is still signed in"
app=$(docker compose exec -T gateway sed -E 's,.*optermix_app:([^@]*)@.*,\1,' /data/database-url)
[[ ${#app} -ge 32 ]] && ! docker inspect "$project-gateway-1" "$project-postgres-1" | matches -qF "$app" && ! grep -qF "$app" .env && [[ $(docker compose exec -T gateway stat -c %a /data/database-url) == 600 ]]; ok $? "the database password is only in a 0600 file of the data folder"
[[ $(sql -c "SELECT count(*) FROM pg_authid WHERE rolname LIKE 'optermix%' AND rolpassword IS NOT NULL") == 1 ]]; ok $? "only the Hub's own role has a password: the migration role's was taken away"
copy=$(ls -d backups/*-before-postgres | tail -n 1)
( cd "$copy" && sha256sum -c --quiet SHA256SUMS && [[ $(stat -c %a gateway.db hub.key | sort -u) == 600 ]] ) > "$tmp/log" 2>&1; ok $? "the copy from before the move is beside the install, with its checksums, 0600"
! ./restore.sh "$copy" > "$tmp/log" 2>&1 && grep -q 'is on PostgreSQL' "$tmp/log"; ok $? "restore.sh does not put a SQLite file under a Hub on PostgreSQL"
./install.sh --no-build > "$tmp/log" 2>&1 && healthy gateway && in_env && grep -q 'nothing to do: the schema' "$tmp/log" && [[ $(call GET /api/v1/sessions) == 200 ]]; ok $? "install.sh keeps it on PostgreSQL and checks the schema first"
! ./move-database.sh to-postgres --yes > "$tmp/log" 2>&1 && grep -q 'on PostgreSQL already' "$tmp/log"; ok $? "a second move is refused"
docker compose exec -T gateway mv /data/postgres-move/gateway.db.hub.key /data/postgres-move/aside
! move to-sqlite --yes && grep -q 'runs on PostgreSQL as before' "$tmp/log" && in_env && [[ $(hub hub_id) == "$id" && $(call GET /api/v1/sessions) == 200 ]]; ok $? "a way back that is refused: the Hub runs on PostgreSQL as before"
docker compose exec -T gateway mv /data/postgres-move/aside /data/postgres-move/gateway.db.hub.key

# A database that stops answering, without closing a connection
docker compose pause postgres >/dev/null 2>&1; s=$(date +%s)
for _ in $(seq 30); do curl -sS -m 60 -o /dev/null -b "$tmp/jar" "$base/api/v1/sessions" & done; sleep 2
curl -fsS -m 45 "$base/api/v1/health" >/dev/null; ok $? "the Hub still answers while PostgreSQL is frozen (after $(( $(date +%s) - s )) s)"
wait; docker compose unpause postgres >/dev/null 2>&1; sleep 3
for _ in 1 2 3 4 5; do [[ $(call GET /api/v1/sessions) == 200 ]] && break; sleep 2; done; [[ $(call GET /api/v1/sessions) == 200 ]]; ok $? "and works again afterwards, without a restart"

# Recovery to a chosen second, on two runs in a row (ROLLBACK-PLAN.md 7.3); the owner signs in on what came back (#112)
rename "Before"; ok $? "a change before the moment t"
sleep 1; t=$(sql -c 'SELECT clock_timestamp()'); sleep 1
rename "After"; ok $? "and one after it"
docker compose exec -T backup optermix-backup run > "$tmp/log" 2>&1
seg=$(sql -c 'SELECT pg_walfile_name(pg_switch_wal())'); for _ in $(seq 90); do docker compose exec -T backup test -f "/backups/wal/$seg.zst.age" && break; sleep 1; done
first=$(docker compose exec -T backup ls /backups/base | sort | sed -n 1p | tr -d '\r')
docker compose stop backup >/dev/null 2>&1
use() { docker compose stop gateway >/dev/null 2>&1; sed -i '/^OPTERMIX_PGDATA_VOLUME=/d' .env; [[ -z $1 ]] || echo "OPTERMIX_PGDATA_VOLUME=$1" >> .env; docker compose up -d --no-build postgres gateway > "$tmp/log" 2>&1; healthy postgres && healthy gateway; }
for set in $(docker compose run --rm -T --no-deps --entrypoint ls backup /backups/base 2>/dev/null | tr -d '\r' | sort -r); do   # the newest set from before t
  at=$(date -u -d "$(sed -E 's/(....)(..)(..)T(..)(..)(..)Z/\1-\2-\3 \4:\5:\6/' <<<"$set") UTC" +%s); [[ $at -lt $(date -d "$t" +%s) ]] && { first=$set; break; }
done
for n in 1 2; do
  ./restore-postgres.sh "$first" "${project}_r$n" --until "$t" < "$tmp/backup.key" > "$tmp/log" 2>&1 && use "${project}_r$n" && [[ $(hub hub_id)/$(hub name) == "$id/Before" ]] && login "$pw"; ok $? "run $n: restored to t, the same Hub has the first change and not the second, and its owner signs in"
done
docker run --rm --network none --user 999:999 -v "${project}_wal:/wal" --entrypoint ls "$image" /wal | matches -qE '^0000000[2-9]\.history'; ok $? "a restored server archives where its history begins, so another restore of the same set gets its own"
use "" && [[ $(hub name) == After ]]; ok $? "the volume in use was not touched"
docker compose up -d --no-build backup >/dev/null 2>&1; login "$pw"

for _ in $(seq 75); do docker compose logs --no-color gateway > "$tmp/gw" 2>&1; grep -q "database upkeep" "$tmp/gw" && break; sleep 1; done      # a minute after the start
grep -q "database upkeep: done" "$tmp/gw" && ! grep "database upkeep" "$tmp/gw" | matches -q ERROR; ok $? "the Hub did its daily upkeep"

# Back, and forward again
s=$(date +%s); move to-sqlite --yes; ok $? "the way back to SQLite ($(( $(date +%s) - s )) s, of which 120 are waiting)"
! in_env && [[ $(hub hub_id)/$(hub name) == "$id/After" && $(call GET /api/v1/sessions) == 401 ]] && login "$pw"; ok $? "the same Hub with the change made on PostgreSQL; a browser that signed in there signs in again"
! docker compose exec -T gateway test -e /data/database-url; ok $? "the database address is gone from the data folder"
rename "On SQLite again"; ok $? "it takes changes"
move to-postgres --yes; ok $? "the move forward again"
[[ $(hub hub_id)/$(hub name) == "$id/On SQLite again" && $(call GET /api/v1/sessions) == 200 ]]; ok $? "with what was changed in between"
[[ $(sql -c "SELECT count(*) FROM pg_database WHERE datname LIKE 'optermix\_until\_%'") == 2 ]] && [[ $(sql -c "SELECT bool_or(has_database_privilege('optermix_app', datname, 'CONNECT')) FROM pg_database WHERE datname LIKE 'optermix\_until\_%'") == f ]]; ok $? "the databases of the earlier moves are kept, the failed one's too, and the Hub's role cannot open it"
[[ $(sql -c 'SET SESSION AUTHORIZATION optermix_worker' -c 'SELECT count(*) FROM optermix.verify_audit()') == 0 ]]; ok $? "the audit chain is whole across all moves"
echo "install-drill: $pass pass, $fail fail"
[[ $fail == 0 ]]
