#!/usr/bin/env bash
# M13 (#250, AR-7): with the proxy socket only the proxy names the client address. The real Compose file with its Caddy, in a
# throwaway project; removes only what it made.   scripts/m13/proxy-test.sh <image version> <uid>
# Environment: M13_PORT, M13_SUBNETS (as for postgres-service.sh).
set -uo pipefail
# With pipefail a pipe into `grep -q` can fail although it matched: grep stops reading and the writer dies of it. `matches` reads everything.
matches() { local t; t=$(cat); grep "$@" <<< "$t"; }
version=${1:?usage: proxy-test.sh <version> <uid>}; uid=${2:?uid}
root=$(cd "$(dirname "$0")/../.." && pwd -P)
port=${M13_PORT:-18926}; tls=$((port + 1)); project=optermix-m13px-$$; tmp=$(mktemp -d)
image=optermix-hub:$version-uid$uid
unset COMPOSE_FILE COMPOSE_PROFILES COMPOSE_PROJECT_NAME
cp -r "$root/deployment/self-host" "$tmp/host"; cd "$tmp/host" || exit 1; rm -rf backups .env
if [[ -n ${M13_SUBNETS:-} ]]; then
  read -r front internal <<<"$M13_SUBNETS"
  printf 'networks:\n  default: {ipam: {config: [{subnet: %s}]}}\n  internal: {ipam: {config: [{subnet: %s}]}}\n' "$front" "$internal" > compose.override.yaml
fi
trap 'docker compose down -v --timeout 20 >/dev/null 2>&1; rm -rf -- "$tmp"' EXIT
pass=0; fail=0
ok() { if [[ $1 == 0 ]]; then pass=$((pass + 1)); echo "PASS $2"; else fail=$((fail + 1)); echo "FAIL $2"; tail -n 12 "$tmp/log" 2>/dev/null | cut -c1-300; fi; }
cat > .env <<ENV
OPTERMIX_PROJECT=$project
OPTERMIX_VERSION=$version
OPTERMIX_UID=$uid
OPTERMIX_PORT=$port
OPTERMIX_HTTPS_PORT=$tls
OPTERMIX_HOSTNAME=hub.test
OPTERMIX_HUB_ORIGINS=https://hub.test:$tls,http://127.0.0.1:$port
OPTERMIX_HUB_COOKIE_SECURE=1
OPTERMIX_HUB_PROXY_SOCKET=/run/proxy/hub.sock
COMPOSE_PROFILES=https
ENV
healthy() { for _ in $(seq 90); do [[ $(docker inspect -f '{{.State.Health.Status}}' "$project-gateway-1" 2>/dev/null) == healthy ]] && return 0; sleep 1; done; return 1; }
# <origin> <method> <path> [json] [more curl arguments]
call() { local o=$1 m=$2 p=$3 d=${4:-}; shift 3; [[ $# -gt 0 ]] && shift; curl -sSk -m 15 --resolve "hub.test:$tls:127.0.0.1" -o "$tmp/answer" -w '%{http_code}' -X "$m" -H "Origin: $o" ${d:+-H 'content-type: application/json' -d "$d"} "$@" "$o$p"; }
via=https://hub.test:$tls; direct=http://127.0.0.1:$port
bad='{"username":"owner","password":"not the one"}'
last() { docker compose exec -T gateway /opt/optermix/optermix-hub backup "/data/t$1.db" >/dev/null 2>&1; docker compose cp "gateway:/data/t$1.db" "$tmp/t$1.db" >/dev/null 2>&1; python3 -I -c 'import sqlite3,sys; print(sqlite3.connect(sys.argv[1]).execute("SELECT ip FROM audit WHERE event = \"login_failed\" ORDER BY rowid DESC LIMIT 1").fetchone()[0])' "$tmp/t$1.db"; }
# The socket as another user sees it: "answered", "hung up" or "no socket". It waits before it stops sending: a Hub that sees the end
# of the request's connection first does not answer.
probe() { docker run --rm --network none --user "$1" -v "${project}_proxy:/run/proxy:ro" --entrypoint sh caddy:2.11.9-alpine@sha256:003a97808e781aa9f7e75cc2f43d34d461099031faf5e20faefb9f61126836f0 -c '[ -S /run/proxy/hub.sock ] || { echo no socket; exit; }; { printf "GET /api/v1/health HTTP/1.1\r\nHost: hub\r\nConnection: close\r\n\r\n"; sleep 1; } | nc -w 5 local:/run/proxy/hub.sock 2>/dev/null | grep -q "200 OK" && echo answered || echo hung up'; }

docker compose up -d --no-build > "$tmp/log" 2>&1; healthy; ok $? "the Hub and Caddy start"
for _ in $(seq 30); do [[ $(call $via GET /api/v1/health 2>/dev/null) == 200 ]] && break; sleep 1; done
[[ $(call $via GET /api/v1/health) == 200 ]]; ok $? "Caddy reaches the Hub"
docker compose exec -T https printenv OPTERMIX_UPSTREAM | matches -q '^unix//run/proxy/hub.sock' && docker compose logs --no-color gateway | matches -q 'proxy socket /run/proxy/hub.sock for uid 0'; ok $? "over the socket"
token=$(docker compose exec -T gateway cat /data/setup-token | tr -d '\r\n')
[[ $(call $via POST /api/v1/setup "{\"token\":\"$token\",\"username\":\"owner\",\"password\":\"the owner of the test\"}") == 20* ]]; ok $? "the owner is made through Caddy"

gw=$(docker inspect -f '{{range $k, $v := .NetworkSettings.Networks}}{{$v.Gateway}}{{"\n"}}{{end}}' "$project-https-1" | head -n 1)
[[ $(call $via POST /api/v1/auth/login "$bad") == 401 && $(last 1) == "$gw" ]]; ok $? "a visitor through Caddy is recorded with the address Caddy sees"
[[ $(call $via POST /api/v1/auth/login "$bad" -H 'X-Forwarded-For: 203.0.113.9' -H 'CF-Connecting-IP: 203.0.113.9') == 401 && $(last 2) == "$gw" ]]; ok $? "whatever address the visitor claims"
[[ $(call $direct POST /api/v1/auth/login "$bad" -H 'X-Forwarded-For: 203.0.113.9' -H 'CF-Connecting-IP: 203.0.113.9') == 401 && $(last 3) == "$gw" ]]; ok $? "a program of this host on the port cannot claim one either"

[[ $(probe 0:0) == answered ]]; ok $? "the proxy's user is let in on the socket"
[[ $(probe 65532:65532) == "hung up" && $(probe 65534:65534) == "hung up" ]]; ok $? "another user is not"
[[ $(probe "$uid:$uid") == "hung up" ]]; ok $? "and not the Hub's own, which its terminals have"
docker compose logs --no-color gateway | matches -q 'proxy socket: refused a connection from uid'; ok $? "the log says who was refused"

jar=$tmp/jar; [[ $(call $via POST /api/v1/auth/login '{"username":"owner","password":"the owner of the test"}' -c "$jar") == 200 ]]; ok $? "the owner signs in through Caddy"
timeout 8 curl -sSk --http1.1 --resolve "hub.test:$tls:127.0.0.1" -b "$jar" -H "Origin: $via" -H 'Connection: Upgrade' -H 'Upgrade: websocket' -H 'Sec-WebSocket-Version: 13' -H 'Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==' -H 'Sec-WebSocket-Protocol: rea-sync.v1' -D "$tmp/head" -o /dev/null -m 5 "$via/api/v2/events" 2>/dev/null; cp "$tmp/head" "$tmp/log" 2>/dev/null
grep -q '^HTTP/1.1 101' "$tmp/head"; ok $? "a WebSocket opens through the socket"

docker compose restart gateway > "$tmp/log" 2>&1; healthy; for _ in $(seq 20); do [[ $(call $via GET /api/v1/health) == 200 ]] && break; sleep 1; done
[[ $(call $via GET /api/v1/health) == 200 && $(call $via GET /api/v1/sessions "" -b "$jar") == 200 ]]; ok $? "after a restart of the Hub alone Caddy finds the new socket"
for s in OPTERMIX_HUB_TRUSTED_PROXIES=10.0.0.0/8 "OPTERMIX_HUB_PROXY_UID=$uid"; do
  ! docker run --rm --network none -e OPTERMIX_HUB_PROXY_SOCKET=/run/proxy/hub.sock --tmpfs /data:mode=1777 -e "$s" "$image" > "$tmp/log" 2>&1 && grep -q PROXY "$tmp/log"; ok $? "the Hub does not start with ${s%%=*} beside it$([[ $s == *UID* ]] && echo " set to its own user")"
done
echo "proxy-test: $pass pass, $fail fail"
[[ $fail == 0 ]]
