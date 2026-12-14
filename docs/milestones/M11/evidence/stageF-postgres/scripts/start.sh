#!/usr/bin/env bash
# M11 stage F: start the throwaway PostgreSQL 18 + pgvector container (OD-12).
# No network, no published port, no host mount, no volume: only a tmpfs over the image's
# VOLUME path. Run by digest only. Capabilities: the set given in CAPS (found by trial).
set -euo pipefail
IMG=${IMG:-pgvector/pgvector@sha256:63e9cea029fb69c2afb405eadc3e39e40d0619028d7745d203c04fd3352d3f2d}
NAME=${NAME:-m11-pgproto}
CAPS=${CAPS-CHOWN SETUID SETGID DAC_OVERRIDE FOWNER}
capargs=(); for c in $CAPS; do capargs+=(--cap-add "$c"); done
# A password for this run only: generated here, kept in this shell's environment, never written.
POSTGRES_PASSWORD=$(head -c 24 /dev/urandom | base64 | tr -d '/+=' ); export POSTGRES_PASSWORD
docker run -d --name "$NAME" \
  --network none \
  --cap-drop ALL "${capargs[@]}" \
  --security-opt no-new-privileges \
  --cpus 1 --memory 1g --memory-swap 1g --pids-limit 256 \
  --tmpfs /var/lib/postgresql:rw,size=1g \
  --shm-size 128m \
  -e POSTGRES_PASSWORD -e POSTGRES_INITDB_ARGS=--data-checksums \
  --label m11.stage=F --label m11.owner=pgproto \
  "$IMG" -c shared_buffers=128MB -c maintenance_work_mem=64MB -c max_connections=30 -c timezone=UTC
# wait for readiness (the entrypoint restarts the server once after initdb)
for i in $(seq 1 60); do
  if docker exec "$NAME" pg_isready -q -h /var/run/postgresql 2>/dev/null && \
     docker exec "$NAME" psql -U postgres -tAc 'select 1' >/dev/null 2>&1 && \
     docker logs "$NAME" 2>&1 | grep -q 'PostgreSQL init process complete'; then
    echo "ready after ${i}s"; exit 0; fi
  if [ "$(docker inspect -f '{{.State.Running}}' "$NAME" 2>/dev/null)" != true ]; then echo "container stopped"; docker logs "$NAME" 2>&1 | tail -20; exit 1; fi
  sleep 1
done
echo "not ready in 60 s"; exit 1
