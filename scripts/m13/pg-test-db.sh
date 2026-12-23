# Sourced from the repository root: starts one throwaway database as an install does (image, access file and first-start
# SQL of deployment/self-host), without a network. Sets sql=(psql command) and $out; removes only its own container.
# shellcheck shell=bash
c=optermix-m13db-$$
image=${M13_PG_IMAGE:-optermix-postgres:dev-uid10001}
[[ -n ${M13_PG_IMAGE:-} ]] || docker build -q -f deployment/self-host/postgres/Dockerfile -t "$image" . >/dev/null || exit 1
out=$(mktemp)
trap 'docker rm -fv "$c" >/dev/null 2>&1; rm -f "$out"' EXIT
# M13_PG_PUBLISH=1: reachable on a free port of 127.0.0.1 (for a program that runs on the host) instead of no network.
net=(--network none); [[ -z ${M13_PG_PUBLISH:-} ]] || net=(--publish 127.0.0.1::5432)
docker run -d --name "$c" "${net[@]}" --user 999:999 --read-only --cap-drop ALL --security-opt no-new-privileges \
  --memory 1g --cpus 2 --pids-limit 256 --shm-size 256m --tmpfs /tmp:size=64m --tmpfs /var/run/postgresql:size=1m,uid=999,gid=999,mode=0700 \
  -v "${M13_PG_HBA:-$PWD/deployment/self-host/postgres/pg_hba.conf}:/etc/optermix/pg_hba.conf:ro" -v "$PWD/deployment/self-host/postgres/init:/docker-entrypoint-initdb.d:ro" \
  -e POSTGRES_DB=optermix -e "POSTGRES_INITDB_ARGS=--auth-local=peer --auth-host=scram-sha-256" --entrypoint bash "$image" \
  -euc 'POSTGRES_PASSWORD=$(head -c 32 /dev/urandom | base64 -w0); export POSTGRES_PASSWORD; exec docker-entrypoint.sh postgres -c hba_file=/etc/optermix/pg_hba.conf' >/dev/null || exit 1
for _ in $(seq 60); do docker exec "$c" pg_isready -q -h 127.0.0.1 && break; sleep 1; done
docker exec "$c" pg_isready -q -h 127.0.0.1 || { docker logs "$c" | tail -30; exit 1; }
sql=(docker exec -i "$c" psql -U postgres -d optermix)
