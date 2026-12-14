#!/usr/bin/env bash
# Check 14: pg_dump inside the container (custom format, into the tmpfs), restore into a second database
# in the same container, compare fingerprints. Nothing leaves the container.
set -euo pipefail
P=$(dirname "$0")/pg.sh; S=$(dirname "$0")/../sql; O=$(dirname "$0")/../out
docker exec m11-pgproto sh -c 'mkdir -p /var/lib/postgresql/dumps && chown postgres /var/lib/postgresql/dumps'
for D in optermix_proto optermix_mig; do
  T0=$(date +%s%N)
  docker exec -u postgres m11-pgproto pg_dump -Fc -f /var/lib/postgresql/dumps/$D.dump $D
  T1=$(date +%s%N)
  $P postgres postgres -c "CREATE DATABASE ${D}_restored"
  docker exec -u postgres m11-pgproto pg_restore --exit-on-error -d ${D}_restored /var/lib/postgresql/dumps/$D.dump
  T2=$(date +%s%N)
  SZ=$(docker exec m11-pgproto stat -c %s /var/lib/postgresql/dumps/$D.dump)
  SHA=$(docker exec m11-pgproto sha256sum /var/lib/postgresql/dumps/$D.dump | cut -c1-16)
  $P postgres $D < $S/c14-fingerprint.sql > $O/c14-$D-before.txt
  $P postgres ${D}_restored < $S/c14-fingerprint.sql > $O/c14-$D-after.txt
  echo "$D: dump ${SZ} bytes sha256 ${SHA}..., dump ms=$(( (T1-T0)/1000000 )), restore ms=$(( (T2-T1)/1000000 )), fingerprint lines $(grep -c . $O/c14-$D-before.txt), differences: $(diff $O/c14-$D-before.txt $O/c14-$D-after.txt | grep -c '^[<>]' || true)"
done
