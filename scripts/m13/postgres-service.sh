#!/usr/bin/env bash
# M13-S1 (#106): start the Hub and PostgreSQL of deployment/self-host/compose.yaml as a throwaway
# project and check the running service. Never touches another project; removes only its own.
#   scripts/m13/postgres-service.sh <hub image tag's version> <uid>     e.g. ci 10001
# Environment: M13_PORT (default 18913), M13_SUBNETS="<front> <internal>" to pin both networks on a
# host whose Docker address pools are used up.
set -uo pipefail
# With pipefail a pipe into `grep -q` can fail although it matched: grep stops reading and the writer dies of it. `matches` reads everything.
matches() { local t; t=$(cat); grep "$@" <<< "$t"; }
cd "$(dirname "$0")/../../deployment/self-host"
version=${1:?usage: postgres-service.sh <version> <uid>}; uid=${2:?uid}
port=${M13_PORT:-18913}
project=optermix-m13s1-$$
tmp=$(mktemp -d)
: > "$tmp/env"
files=(-f compose.yaml)
if [[ -n ${M13_SUBNETS:-} ]]; then
  read -r front internal <<<"$M13_SUBNETS"
  printf 'networks:\n  default: {ipam: {config: [{subnet: %s}]}}\n  internal: {ipam: {config: [{subnet: %s}]}}\n' "$front" "$internal" > "$tmp/net.yaml"
  files+=(-f "$tmp/net.yaml")
fi
dc() {
  env -u COMPOSE_FILE -u COMPOSE_PROJECT_NAME OPTERMIX_PROJECT="$project" OPTERMIX_VERSION="$version" OPTERMIX_UID="$uid" \
    OPTERMIX_PORT="$port" COMPOSE_PROFILES=postgres docker compose --env-file "$tmp/env" -p "$project" "${files[@]}" "$@"
}
cleanup() { dc down -v --timeout 30 >/dev/null 2>&1; rm -f "$tmp/env" "$tmp/net.yaml"; rmdir "$tmp"; }
trap cleanup EXIT
pass=0; fail=0
ok() { if [[ $1 == 0 ]]; then pass=$((pass + 1)); echo "PASS $2"; else fail=$((fail + 1)); echo "FAIL $2"; fi; }
sql() { dc exec -T postgres psql -XAtq -v ON_ERROR_STOP=1 -d "${2:-optermix}" -c "$1"; }
healthy() { [[ $(docker inspect -f '{{.State.Health.Status}}' "$project-$1-1" 2>/dev/null) == healthy ]]; }
wait_healthy() { for _ in $(seq 90); do healthy "$1" && return 0; sleep 1; done; return 1; }

docker image inspect "optermix-hub:$version-uid$uid" >/dev/null 2>&1 || { echo "no image optermix-hub:$version-uid$uid" >&2; exit 2; }
dc up -d --quiet-pull || { dc logs postgres | tail -40; exit 1; }
wait_healthy postgres; ok $? "postgres becomes healthy"
wait_healthy gateway; ok $? "the Hub becomes healthy beside it"
healthy postgres || dc logs postgres | tail -40
c=$project-postgres-1

[[ $(sql 'show server_version_num') == 18* ]]; ok $? "PostgreSQL 18 ($(sql 'show server_version'))"
[[ $(sql "select extversion from pg_extension where extname = 'vector'") == 1.0.0 ]]; ok $? "pgvector 1.0.0 in the database optermix"
[[ $(sql "select '[1,2,3]'::vector <-> '[1,2,4]'::vector") == 1 ]]; ok $? "a vector distance is computed"
[[ $(sql 'show data_checksums') == on ]]; ok $? "data checksums are on"
[[ $(docker exec "$c" id -u) == 999 ]]; ok $? "runs as uid 999, not root"
# The first line of /proc/1/status that names effective capabilities: none.
[[ $(docker exec "$c" sed -n 's/^CapEff:[[:space:]]*//p' /proc/1/status) == 0000000000000000 ]]; ok $? "no capability"
! docker exec "$c" touch /etc/x 2>/dev/null; ok $? "the root file system is read-only"
[[ -z $(docker port "$c") ]]; ok $? "publishes no port"
[[ $(docker port "$project-gateway-1") == "8787/tcp -> 127.0.0.1:$port" ]]; ok $? "the Hub publishes only 127.0.0.1:$port"
# What this project opened on the host: Docker's own list of its published ports.
[[ $(docker ps --filter "label=com.docker.compose.project=$project" --format '{{.Ports}}' | grep -oE '[0-9.:]+->' | sort -u) == "127.0.0.1:$port->" ]]; ok $? "the whole project publishes one host port"
# The entrypoint text names POSTGRES_PASSWORD but makes it inside the container; no value is in the settings.
! docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' "$c" | grep -i password; ok $? "no password in the container's settings"
! dc logs --no-color postgres 2>&1 | matches -qiE "password (is|=|')"; ok $? "no password in the log"
[[ $(docker network inspect -f '{{.Internal}}' "${project}_internal") == true ]]; ok $? "its network is internal"
! docker exec "$c" timeout 5 bash -c '</dev/tcp/1.1.1.1/443' 2>/dev/null; ok $? "it cannot reach the internet"

# From a second container on the internal network: only a SCRAM role, only the database optermix.
sql "create role m13_probe login password 'm13-probe'; grant connect on database optermix to m13_probe" >/dev/null
image=$(docker inspect -f '{{.Config.Image}}' "$c")
refused() { # role database password expected-message
  local out; out=$(from_net "$1" "$2" "$3"); local rc=$?
  [[ $rc != 0 && $out == *"$4"* ]] || { echo "  got (exit $rc): $out"; return 1; }
}
from_net() { docker run --rm --network "${project}_internal" --user 999:999 --cap-drop ALL -e PGPASSWORD="$3" "$image" psql -XAtq -h postgres -U "$1" -d "$2" -c 'select 1' 2>&1; }
[[ $(from_net m13_probe optermix m13-probe) == 1 ]]; ok $? "a role with its password signs in over the internal network"
refused m13_probe optermix wrong 'password authentication failed'; ok $? "a wrong password is refused"
refused m13_probe postgres m13-probe 'pg_hba.conf rejects'; ok $? "another database is refused"
sql "alter role postgres password 'm13-known'" >/dev/null
refused postgres optermix m13-known 'pg_hba.conf rejects'; ok $? "the superuser is refused over the network even with its password"
! dc exec -T gateway bash -c 'timeout 5 bash -c "</dev/tcp/postgres/5432"' 2>/dev/null; ok $? "the Hub is not connected to it yet"

sql "create table m13_kept(n int); insert into m13_kept values (42)" >/dev/null
dc stop postgres >/dev/null 2>&1
[[ $(docker inspect -f '{{.State.ExitCode}}' "$c") == 0 ]]; ok $? "stops cleanly (exit 0)"
dc rm -f postgres >/dev/null 2>&1; dc up -d postgres >/dev/null 2>&1; wait_healthy postgres
[[ $(sql 'select n from m13_kept') == 42 ]]; ok $? "data survives a new container"
! dc logs --no-color postgres 2>&1 | matches -q 'not properly shut down'; ok $? "no crash recovery after the restart"
healthy gateway; ok $? "the Hub stayed healthy throughout"
echo "postgres-service: $pass pass, $fail fail"
[[ $fail == 0 ]]
