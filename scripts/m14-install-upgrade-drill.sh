#!/usr/bin/env bash
# M14: an install of 0.16.0 on PostgreSQL becomes the new version with install.sh, and goes back to 0.16.0 over SQLite, as docs/MIGRATION-GUIDE.md
# says. A throwaway Compose project; removes only what it made.
#   scripts/m14-install-upgrade-drill.sh <new image version> <uid>      (images optermix-hub and optermix-postgres of it and of 0.16.0, tag v0.16.0)
# Environment: M13_PORT, M13_SUBNETS as for scripts/m13/install-drill.sh. Takes about four minutes: the way back waits two.
set -uo pipefail
version=${1:?usage: m14-install-upgrade-drill.sh <version> <uid>}; uid=${2:?uid}; old=0.16.0
root=$(cd "$(dirname "$0")/.." && pwd -P); port=${M13_PORT:-18919}; project=optermix-m14up-$$; tmp=$(mktemp -d); base=http://127.0.0.1:$port
unset COMPOSE_FILE COMPOSE_PROFILES COMPOSE_PROJECT_NAME
git -C "$root" archive "v$old" deployment/self-host | tar -x -C "$tmp"; cd "$tmp/deployment/self-host" || exit 1
if [[ -n ${M13_SUBNETS:-} ]]; then
  read -r front internal <<<"$M13_SUBNETS"
  printf 'networks:\n  default: {ipam: {config: [{subnet: %s}]}}\n  internal: {ipam: {config: [{subnet: %s}]}}\n' "$front" "$internal" > compose.override.yaml
fi
cleanup() { docker compose down -v --timeout 30 >/dev/null 2>&1; rm -rf -- "$tmp"; }
trap cleanup EXIT
pass=0; fail=0
ok() { if [[ $1 == 0 ]]; then pass=$((pass + 1)); echo "PASS $2"; else fail=$((fail + 1)); echo "FAIL $2"; tail -n 12 "$tmp/log" | cut -c1-300; fi; }
docker run --rm --network none --entrypoint optermix-backup "optermix-postgres:$old-uid$uid" keygen > "$tmp/keys" || { echo "no image optermix-postgres:$old-uid$uid" >&2; exit 2; }
{ printf 'OPTERMIX_PROJECT=%s\nOPTERMIX_VERSION=%s\nOPTERMIX_UID=%s\nOPTERMIX_PORT=%s\nCOMPOSE_PROFILES=postgres,backup\n' "$project" "$old" "$uid" "$port"; grep '^OPTERMIX_' "$tmp/keys"; } > .env
sql() { docker compose exec -T postgres psql -XAtq -v ON_ERROR_STOP=1 -d optermix "$@"; }
schema() { sql -c "SELECT count(*) FROM platform.schema_migrations WHERE kind = 'ddl'"; }
healthy() { for _ in $(seq 90); do [[ $(docker inspect -f '{{.State.Health.Status}}' "$project-$1-1" 2>/dev/null) == healthy ]] && return 0; sleep 1; done; return 1; }
call() { # <method> <path> [json]; the answer goes to $tmp/answer
  curl -sS -o "$tmp/answer" -w '%{http_code}' -X "$1" -b "$tmp/jar" -c "$tmp/jar" -H "Origin: $base" -H "x-csrf-token: $(cat "$tmp/csrf" 2>/dev/null)" ${3:+-H 'content-type: application/json' -d "$3"} "$base$2"
}
field() { python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get(sys.argv[2]))' "$tmp/answer" "$1"; }
login() { [[ $(call POST /api/v1/auth/login "{\"username\":\"owner\",\"password\":\"$pw\"}") == 200 ]] && field csrf > "$tmp/csrf"; }
hub() { call GET /api/v2/hub >/dev/null; field "$1"; }
rename() { call POST /api/v2/auth/reauth "{\"password\":\"$pw\"}" >/dev/null; [[ $(call PUT /api/v2/settings/ecosystem "{\"hub_name\":\"$1\"}") == 200 && $(hub name) == "$1" ]]; }
runs() { [[ $(docker inspect -f '{{.Config.Image}}' "$project-gateway-1") == "optermix-hub:$1-uid$uid" ]] && healthy gateway; }
pw="the owner of the drill"

docker compose up -d --no-build > "$tmp/log" 2>&1; runs "$old" && healthy postgres; ok $? "an install of $old"
token=$(docker compose exec -T gateway cat /data/setup-token | tr -d '\r\n')
[[ $(call POST /api/v1/setup "{\"token\":\"$token\",\"username\":\"owner\",\"password\":\"$pw\"}") == 20* ]] && login; ok $? "its owner is signed in"
id=$(hub hub_id); key=$(docker compose exec -T gateway sha256sum /data/hub.key)
for _ in $(seq 60); do docker compose exec -T backup optermix-backup health >/dev/null 2>&1 && break; sleep 1; done
./move-database.sh to-postgres --yes > "$tmp/log" 2>&1; ok $? "it moves to PostgreSQL with its own scripts"
rename "On PostgreSQL"; ok $? "and takes a change"; before=$(schema)

# The new version's files over the old ones; .env, the override and the backups stay.
cp -r "$root"/deployment/self-host/{*.sh,*.yaml,Caddyfile,Dockerfile,postgres} . && sed -i "s/^OPTERMIX_VERSION=.*/OPTERMIX_VERSION=$version/" .env
sets=$(docker compose exec -T backup ls /backups/base | wc -l)
./install.sh --no-build > "$tmp/log" 2>&1 && runs "$version"; ok $? "install.sh brings it to $version"
[[ $(schema) -gt $before ]]; ok $? "the schema went from $before to $(schema) migrations"
[[ $(docker compose exec -T backup ls /backups/base | wc -l) -gt $sets ]]; ok $? "a backup was made first"
[[ $(hub hub_id)/$(hub name) == "$id/On PostgreSQL" && $(docker compose exec -T gateway sha256sum /data/hub.key) == "$key" && $(call GET /api/v1/sessions) == 200 ]]; ok $? "the same Hub, key and name; the browser is still signed in"
[[ $(call GET /api/v2/machine-groups) == 200 && $(call GET /api/v1/machines) == 404 ]]; ok $? "it has groups, and the old machine routes are gone"
rename "On the new version"; ok $? "it takes changes"

./move-database.sh to-sqlite --yes > "$tmp/log" 2>&1; ok $? "the way back to SQLite"
sed -i "s/^OPTERMIX_VERSION=.*/OPTERMIX_VERSION=$old/" .env; ./install.sh --no-build > "$tmp/log" 2>&1 && runs "$old"; ok $? "and to $old"
[[ $(hub hub_id)/$(hub name) == "$id/On the new version" ]] && login; ok $? "the same Hub with the last change; its owner signs in"
echo "m14-install-upgrade-drill: $pass pass, $fail fail"
[[ $fail == 0 ]]
