#!/usr/bin/env bash
# M11 final validation: start the throwaway PostgreSQL 18 + pgvector container (owner's isolation rules).
# Image by digest only; --network none; no published port; no host mount; no Docker socket; not
# privileged; --cap-drop ALL plus the three capabilities the entrypoint needs (found by trial in stage F);
# the only storage is a NEW named volume created here (the F2 data set is too big for a tmpfs that
# counts against the memory limit, stage F finding F-8). Run through scripts/heavy.sh.
set -euo pipefail
IMG=pgvector/pgvector@sha256:63e9cea029fb69c2afb405eadc3e39e40d0619028d7745d203c04fd3352d3f2d
NAME=${NAME:-m11final-pg-1}
VOL=${VOL:-m11final-pg-data}
docker image inspect --format '{{.Id}}' "$IMG" | grep -qx 'sha256:63e9cea029fb69c2afb405eadc3e39e40d0619028d7745d203c04fd3352d3f2d'
docker volume create --label m11.final=postgres "$VOL" >/dev/null
# A password for this run only: generated here, kept in this shell's environment, never written.
POSTGRES_PASSWORD=$(head -c 24 /dev/urandom | base64 | tr -d '/+='); export POSTGRES_PASSWORD
docker run -d --name "$NAME" \
  --network none \
  --cap-drop ALL --cap-add CHOWN --cap-add SETUID --cap-add SETGID \
  --security-opt no-new-privileges \
  --cpus 2 --memory 3g --memory-swap 3g --pids-limit 256 \
  --mount type=volume,source="$VOL",target=/var/lib/postgresql \
  --shm-size 512m \
  -e POSTGRES_PASSWORD -e POSTGRES_INITDB_ARGS=--data-checksums \
  --label m11.final=postgres \
  "$IMG" -c shared_buffers=512MB -c maintenance_work_mem=768MB -c work_mem=32MB -c max_connections=40 \
         -c timezone=UTC -c max_parallel_maintenance_workers=1 -c max_parallel_workers_per_gather=1 \
         -c max_wal_size=4GB -c checkpoint_timeout=15min -c effective_cache_size=2GB -c jit=off >/dev/null
for i in $(seq 1 90); do
  if docker exec "$NAME" pg_isready -q -h /var/run/postgresql 2>/dev/null && \
     docker exec "$NAME" psql -U postgres -tAc 'select 1' >/dev/null 2>&1 && \
     docker logs "$NAME" 2>&1 | grep -q 'PostgreSQL init process complete'; then
    echo "ready after ${i}s"; exit 0; fi
  if [ "$(docker inspect -f '{{.State.Running}}' "$NAME" 2>/dev/null)" != true ]; then echo "container stopped"; docker logs "$NAME" 2>&1 | tail -20; exit 1; fi
  sleep 1
done
echo "not ready in 90 s"; exit 1
