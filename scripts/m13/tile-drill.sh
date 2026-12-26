#!/usr/bin/env bash
# M13 (#109, #110): the CasaOS tile moves to PostgreSQL and back with deployment/casaos/move-tile.sh. A throwaway app made from the
# tile's real file: another name, port, subnet and folder. CasaOS itself is not there: a file is applied with `docker compose up`,
# in the background as CasaOS does. Removes only what it made.
#   scripts/m13/tile-drill.sh <image version>       images optermix-hub and optermix-postgres of <version>-uid1000; runs as uid 1000
# Environment: M13_PORT; M13_SUBNETS="<hub> <internal>". Takes about five minutes: a way back waits two.
set -uo pipefail
# With pipefail a pipe into `grep -q` can fail although it matched: grep stops reading and the writer dies of it. `matches` reads everything.
matches() { local t; t=$(cat); grep "$@" <<< "$t"; }
version=${1:?usage: tile-drill.sh <image version>}; root=$(cd "$(dirname "$0")/../.." && pwd -P)
[[ $(id -u) == 1000 ]] || { echo "run it as uid 1000" >&2; exit 2; }
port=${M13_PORT:-18917}; read -r front internal <<<"${M13_SUBNETS:-172.31.201.0/28 172.31.201.16/28}"
export TILE=optermix-tile-$$ TILE_SUBNET=$internal
tmp=$(mktemp -d); base=http://127.0.0.1:$port; folder=$tmp/app; data=$folder/data; origin=https://tile.example
new=optermix-hub:$version-uid1000; pgimage=optermix-postgres:$version-uid1000; other=$version-tile$$
mkdir -p "$data" "$folder/home" "$folder/workspace"; chmod 700 "$folder"/*
cleanup() {
  docker compose -p "$TILE" -f "$tmp/installed.yml" down -v --timeout 20 >/dev/null 2>&1
  docker rmi "optermix-hub:$other-uid1000" "optermix-postgres:$other-uid1000" >/dev/null 2>&1
  rm -rf -- "$tmp"
}
trap cleanup EXIT
pass=0; fail=0
ok() { if [[ $1 == 0 ]]; then pass=$((pass + 1)); echo "PASS $2"; else fail=$((fail + 1)); echo "FAIL $2"; tail -n 12 "$tmp/log" | cut -c1-300; fi; }
app_id=herdr-rea  # name-check: keep (the kept CasaOS app id)
sed -E "s,$app_id-gateway,$TILE-gateway,; s,^name: .*,name: $TILE,; s,/DATA/AppData/$app_id,$folder,; s,published: .*,published: \"$port\",; s,172\.31\.92\.0/24,$front,; s,gateway: 172\.31\.92\.1,gateway: ${front%.*}.1,
  s,(TRUSTED_PROXIES: ).*,\1${front%.*}.1/32,; s,(ORIGINS: ).*,\1$origin,; s,(LOG_SETUP_TOKEN: ).*,\1\"0\",; s,(image: ).*,\1$new," "$root/deployment/casaos/docker-compose.yml" > "$tmp/installed.yml"
grep -E '/DATA/AppData|172\.31\.92|"8792"' "$tmp/installed.yml" | grep -v '^ *#' && { echo "the live tile's values are left in the drill's file" >&2; exit 3; }
cat > "$tmp/apply" <<A
#!/usr/bin/env bash
[[ ! -e $tmp/broken ]] || { rm $tmp/broken; echo "drill: not applied" >&2; exit 1; }
cp "\$1" $tmp/installed.yml
(sleep 2; docker compose -p $TILE -f $tmp/installed.yml up -d --no-build --remove-orphans >> $tmp/apply.log 2>&1) > /dev/null 2>&1 &
A
chmod +x "$tmp/apply"; export TILE_APPLY=$tmp/apply
docker run --rm --network none --entrypoint optermix-backup "$pgimage" keygen | grep '^OPTERMIX_' > "$tmp/keys" || { echo "no image $pgimage" >&2; exit 2; }
set -a; source "$tmp/keys"; set +a
move() { "$root/deployment/casaos/move-tile.sh" "$@" > "$tmp/log" 2>&1; }
healthy() { for _ in $(seq 90); do [[ $(docker inspect -f '{{.State.Health.Status}}' "$TILE-$1" 2>/dev/null) == healthy ]] && return 0; sleep 1; done; return 1; }
sql() { docker exec "$TILE-postgres" psql -XAtq -v ON_ERROR_STOP=1 -d optermix "$@"; }
call() { # <method> <path> [json]; the cookie is Secure, so it is carried by hand
  curl -sS -D "$tmp/head" -o "$tmp/answer" -w '%{http_code}' -X "$1" -H "Cookie: $(cat "$tmp/cookie" 2>/dev/null)" -H "Origin: $origin" -H "x-csrf-token: $(cat "$tmp/csrf" 2>/dev/null)" ${3:+-H 'content-type: application/json' -d "$3"} "$base$2"
}
field() { python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get(sys.argv[2]))' "$tmp/answer" "$1"; }
login() { [[ $(call POST /api/v1/auth/login "{\"username\":\"owner\",\"password\":\"$pw\"}") == 200 ]] || return 1; field csrf > "$tmp/csrf"; sed -n 's/^[Ss]et-[Cc]ookie: \([^;]*\).*/\1/p' "$tmp/head" | tr -d '\r' | paste -sd ';' > "$tmp/cookie"; }
hub() { call GET /api/v2/hub >/dev/null; field "$1"; }
signed_in() { [[ $(call GET /api/v1/sessions) == 200 ]]; }
phones_on() { call POST /api/v2/auth/reauth "{\"password\":\"$pw\"}" >/dev/null; [[ $(hub mobile_enabled) == False && $(call PUT /api/v2/settings/ecosystem '{"mobile_enabled":true}') == 200 && $(hub mobile_enabled) == True ]]; }
on_pg() { docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' "$TILE-gateway" | matches -q '^OPTERMIX_HUB_DATABASE_URL_FILE=/'; }
pw="the owner of the tile"

docker compose -p "$TILE" -f "$tmp/installed.yml" up -d --no-build > "$tmp/log" 2>&1; healthy gateway; ok $? "the tile as it is today"
[[ $(call POST /api/v1/setup "{\"token\":\"$(tr -d '\n' < "$data/setup-token")\",\"username\":\"owner\",\"password\":\"$pw\"}") == 20* ]] && login && signed_in; ok $? "its owner is signed in"
id=$(hub hub_id); key=$(sha256sum < "$data/hub.key"); cp "$tmp/installed.yml" "$tmp/first.yml"
! move to-postgres --yes && grep -q 'nothing is prepared' "$tmp/log"; ok $? "nothing moves unprepared"
move prepare "$tmp/installed.yml" "$version" && cmp -s "$tmp/installed.yml" "$tmp/first.yml" && [[ $(stat -c %a "$folder/move/ready.yml") == 600 ]]; ok $? "prepare writes its files and changes nothing"
python3 - "$tmp/first.yml" "$folder/move" <<'PY' > "$tmp/log" 2>&1
import sys, yaml
old, ready, pg = (yaml.safe_load(open(p)) for p in (sys.argv[1], sys.argv[2] + "/ready.yml", sys.argv[2] + "/postgres.yml"))
assert old["x-casaos"] == ready["x-casaos"] and old["services"]["gateway"]["labels"] == ready["services"]["gateway"]["labels"], "tile texts"
a, b, c = (d["services"]["gateway"]["environment"] for d in (old, ready, pg))
assert set(a) - set(b) == {"OPTERMIX_HUB_TRUSTED_PROXIES"} and set(b) - set(a) == {"OPTERMIX_HUB_PROXY_SOCKET", "OPTERMIX_HUB_PROXY_UID"} and set(c) - set(b) == {"OPTERMIX_HUB_DATABASE_URL_FILE"}, "settings"
assert all(str(a[k]) == str(b[k]) == str(c[k]) for k in a if k in b), "values"
assert old["services"]["gateway"]["ports"][0]["published"] == ready["services"]["gateway"]["ports"][0]["published"] and not any("ports" in ready["services"][s] for s in ("postgres", "backup")), "ports"
PY
ok $? "the new files keep every setting and text of the tile, and publish no other port"
! "$root/deployment/casaos/move-tile.sh" apply-ready < /dev/null > "$tmp/log" 2>&1 && cmp -s "$tmp/installed.yml" "$tmp/first.yml"; ok $? "nothing is applied without a yes"
move apply-ready --yes && ! on_pg && signed_in; ok $? "PostgreSQL and the socket beside the Hub, still on SQLite; the browser is still signed in"
if [[ $fail != 0 ]]; then docker logs "$TILE-postgres" 2>&1 | tail -n 8; echo "tile-drill: stopped, $fail fail"; exit 1; fi
docker run --rm --network none --user 0:0 -v "$folder/proxy:/p" --entrypoint perl "$pgimage" -MIO::Socket::UNIX -e 'my $s = IO::Socket::UNIX->new("/p/hub.sock") or die; print $s "GET /api/v1/health HTTP/1.0\r\nHost: tile.example\r\n\r\n"; print <$s>' > "$tmp/log" 2>&1; grep -q ' 200 ' "$tmp/log"; ok $? "root reaches the Hub over the socket"
! python3 -I -c 'import socket,sys; s=socket.socket(socket.AF_UNIX); s.settimeout(5); s.connect(sys.argv[1]); s.sendall(b"GET /api/v1/health HTTP/1.0\r\n\r\n"); d=s.recv(99); sys.exit(0 if b" 200 " in d else 1)' "$folder/proxy/hub.sock" 2>/dev/null; ok $? "the Hub's own user does not"

# A move that fails half-way, and one whose last step is not applied
"$root/scripts/m13/pg-migrate.sh" docker exec -i "$TILE-postgres" psql -d optermix >/dev/null; sql -c 'REVOKE INSERT ON identity.users FROM optermix_migrator'
! move to-postgres --yes && grep -q 'on SQLite as before' "$tmp/log" && ! on_pg && healthy gateway && signed_in; ok $? "an import that fails: the Hub runs on SQLite as before"
sql -c 'GRANT INSERT ON identity.users TO optermix_migrator'
touch "$tmp/broken"; ! move to-postgres --yes && grep -q 'runs on SQLite with all its data' "$tmp/log" && ! on_pg && [[ $(hub hub_id) == "$id" ]] && login; ok $? "a file that CasaOS does not apply: the Hub comes back on SQLite"

s=$(date +%s); move to-postgres --yes && on_pg; ok $? "the move to PostgreSQL ($(( $(date +%s) - s )) s)"
[[ $(hub hub_id) == "$id" && $(sha256sum < "$data/hub.key") == "$key" ]] && signed_in; ok $? "the same Hub, the same key, the browser is still signed in"
app=$(sed -E 's,.*optermix_app:([^@]*)@.*,\1,' "$data/database-url")
[[ ${#app} -ge 32 && $(stat -c %a "$data/database-url") == 600 ]] && ! docker inspect "$TILE-gateway" "$TILE-postgres" | matches -qF "$app" && ! grep -rqF "$app" "$folder/move"; ok $? "the database password is only in a 0600 file of the data folder"
[[ $(sql -c "SELECT count(*) FROM pg_authid WHERE rolname LIKE 'optermix%' AND rolpassword IS NOT NULL") == 1 ]]; ok $? "the migration role has no password left"
docker exec "$TILE-backup" optermix-backup health > "$tmp/log" 2>&1 && [[ -n $(ls "$folder"/backups/base/*/base.tar.zst.age 2>/dev/null) ]] && ! grep -rqaF 'SQLite format 3' "$folder/backups"; ok $? "an encrypted backup is in the tile's folder"
! move apply-ready --yes && grep -q 'on PostgreSQL' "$tmp/log" && on_pg; ok $? "ready.yml is not applied to a Hub on PostgreSQL"
phones_on; ok $? "a change on PostgreSQL: the owner turns phones on"

# Another version, with a setting changed in CasaOS since
for i in optermix-hub optermix-postgres; do docker tag "$i:$version-uid1000" "$i:$other-uid1000"; done
sed -i -E 's/(OPTERMIX_HUB_IDLE_MINUTES: ).*/\1"90"/' "$tmp/installed.yml"
move prepare "$tmp/installed.yml" "$other" && move migrate --yes && on_pg && [[ $(docker inspect -f '{{.Config.Image}}' "$TILE-gateway") == *"$other"* ]] && signed_in; ok $? "a new version starts on the same database"
docker inspect -f '{{.Config.Env}}' "$TILE-gateway" | matches -q 'IDLE_MINUTES=90'; ok $? "and keeps a setting that was changed in CasaOS"

s=$(date +%s); move to-sqlite --yes && ! on_pg; ok $? "the way back to SQLite ($(( $(date +%s) - s )) s, 120 of them a pause)"
[[ $(hub hub_id)/$(hub mobile_enabled) == "$id/True" ]] && [[ ! -e $data/database-url ]] && login; ok $? "the same Hub with the change, and its owner signs in"
move to-postgres --yes && on_pg && [[ $(hub hub_id)/$(hub mobile_enabled) == "$id/True" ]] && signed_in; ok $? "and forward again"
[[ $(sql -c 'SET SESSION AUTHORIZATION optermix_worker' -c 'SELECT count(*) FROM optermix.verify_audit()') == 0 ]]; ok $? "the audit chain is whole"
echo "tile-drill: $pass pass, $fail fail"
[[ $fail == 0 ]]
