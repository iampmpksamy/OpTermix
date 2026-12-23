#!/usr/bin/env bash
# M13-S2 (#107): build the database as an install does (the image, access file and first-start SQL of
# deployment/self-host, then gateway/migrations) in one throwaway container without a network, and run
# the isolation tests on generated rows. Removes only its own container and volume.
set -uo pipefail
cd "$(dirname "$0")/../.."
c=optermix-m13s2-$$
image=$(sed -nE 's/^ *image: (pgvector\/pgvector:[^ ]+).*/\1/p' deployment/self-host/compose.yaml)
out=$(mktemp)
trap 'docker rm -fv "$c" >/dev/null 2>&1; rm -f "$out"' EXIT
docker run -d --name "$c" --network none --user 999:999 --read-only --cap-drop ALL --security-opt no-new-privileges \
  --memory 1g --cpus 2 --pids-limit 256 --shm-size 256m --tmpfs /tmp:size=64m --tmpfs /var/run/postgresql:size=1m,uid=999,gid=999,mode=0700 \
  -v "$PWD/deployment/self-host/postgres/pg_hba.conf:/etc/optermix/pg_hba.conf:ro" -v "$PWD/deployment/self-host/postgres/init:/docker-entrypoint-initdb.d:ro" \
  -e POSTGRES_DB=optermix -e "POSTGRES_INITDB_ARGS=--auth-local=peer --auth-host=scram-sha-256" --entrypoint bash "$image" \
  -euc 'POSTGRES_PASSWORD=$(head -c 32 /dev/urandom | base64 -w0); export POSTGRES_PASSWORD; exec docker-entrypoint.sh postgres -c hba_file=/etc/optermix/pg_hba.conf' >/dev/null || exit 1
for _ in $(seq 60); do docker exec "$c" pg_isready -q -h 127.0.0.1 && break; sleep 1; done
docker exec "$c" pg_isready -q -h 127.0.0.1 || { docker logs "$c" | tail -30; exit 1; }
sql=(docker exec -i "$c" psql -U postgres -d optermix)
bad() { echo "FAIL $1"; exit 1; }
scripts/m13/pg-migrate.sh "${sql[@]}" || bad "migrations"
[[ $(scripts/m13/pg-migrate.sh "${sql[@]}" | grep -c '^have ') == "$(ls gateway/migrations/*.sql | wc -l)" ]] || bad "a second run applies something"
echo "PASS migrations apply once, a second run changes nothing" | tee "$out"
for f in 10-fixtures 20-helpers t-s2-schema t-f1-composite-keys t-f5-context t-s3-identity; do
  "${sql[@]}" -Xq -v ON_ERROR_STOP=1 < "scripts/m13/sql/$f.sql" > "$out.1" 2>&1; rc=$?
  grep -E '^ ?(PASS|FAIL)|ERROR' "$out.1" | sed 's/^ //' | tee -a "$out" | grep -E '^FAIL|ERROR'
  [[ $rc == 0 ]] || { echo "FAIL $f stopped (psql exit $rc)" | tee -a "$out"; tail -5 "$out.1"; }
  echo "$f: $(grep -cE '^ ?PASS' "$out.1") pass, $(grep -cE '^ ?FAIL|ERROR' "$out.1") fail"
done
rm -f "$out.1"
p=$(grep -c '^PASS' "$out"); f=$(grep -cE '^FAIL|ERROR' "$out")
echo "pg-schema-test: $p pass, $f fail"
[[ $f == 0 && $p -ge 100 ]]
