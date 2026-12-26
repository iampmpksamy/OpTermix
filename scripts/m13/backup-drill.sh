#!/usr/bin/env bash
# M13-S7 (#112): backup and restore drill. Starts the Hub, PostgreSQL and the backup job of deployment/self-host as a
# throwaway project with generated rows and generated keys, copies the backups away, destroys the database, and restores
# from the copy alone. Never touches another project; removes only what it made.
#   scripts/m13/backup-drill.sh <image version> <uid>       (images optermix-hub and optermix-postgres of that tag)
# Environment: M13_PORT, M13_SUBNETS as for postgres-service.sh.
set -uo pipefail
# With pipefail a pipe into `grep -q` can fail although it matched: grep stops reading and the writer dies of it. `matches` reads everything.
matches() { local t; t=$(cat); grep "$@" <<< "$t"; }
version=${1:?usage: backup-drill.sh <version> <uid>}; uid=${2:?uid}
root=$(cd "$(dirname "$0")/../.." && pwd -P); cd "$root/deployment/self-host"
port=${M13_PORT:-18914}; project=optermix-m13s7-$$; tmp=$(mktemp -d); restored=()
image=optermix-postgres:$version-uid$uid
export OPTERMIX_PROJECT=$project OPTERMIX_VERSION=$version OPTERMIX_UID=$uid OPTERMIX_PORT=$port COMPOSE_PROJECT_NAME=$project \
  COMPOSE_PROFILES=postgres,backup COMPOSE_FILE=$PWD/compose.yaml COMPOSE_ENV_FILES=$tmp/env
: > "$tmp/env"
if [[ -n ${M13_SUBNETS:-} ]]; then
  read -r front internal <<<"$M13_SUBNETS"
  printf 'networks:\n  default: {ipam: {config: [{subnet: %s}]}}\n  internal: {ipam: {config: [{subnet: %s}]}}\n' "$front" "$internal" > "$tmp/net.yaml"
  COMPOSE_FILE=$PWD/compose.yaml:$tmp/net.yaml
fi
cleanup() {
  docker compose down -v --timeout 30 >/dev/null 2>&1
  for v in "${restored[@]}" "${project}_pgdata"; do docker volume rm "$v" >/dev/null 2>&1; done
  docker run --rm --network none --user 0 -v "$tmp:/t" --entrypoint rm "$image" -rf /t/copy /t/damaged >/dev/null 2>&1
  rm -rf -- "$tmp"
}
trap cleanup EXIT
pass=0; fail=0
ok() { if [[ $1 == 0 ]]; then pass=$((pass + 1)); echo "PASS $2"; else fail=$((fail + 1)); echo "FAIL $2"; fi; }
sql() { docker compose exec -T postgres psql -XAtq -v ON_ERROR_STOP=1 -d optermix "$@"; }
wait_for() { local n=$1; shift; for _ in $(seq "$n"); do "$@" >/dev/null 2>&1 && return 0; sleep 1; done; return 1; }
healthy() { [[ $(docker inspect -f '{{.State.Health.Status}}' "$project-$1-1") == healthy ]]; }
counts() { # every table's exact row count
  sql -c "SELECT n.nspname || '.' || c.relname || '=' || (xpath('/row/c/text()', query_to_xml(format('SELECT count(*) AS c FROM %I.%I', n.nspname, c.relname), false, true, '')))[1] FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE c.relkind IN ('r','p') AND NOT c.relispartition AND n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform') AND c.relname <> 'backup_records' ORDER BY 1"
}
event() { sql -c "INSERT INTO activity.security_audit_events (id, received_at, occurred_at, organization_id, event_type, outcome, actor_kind, detail) VALUES (uuidv7(), now(), now(), '0a000000-0000-7000-8000-00000000000a', '$1', 'success', 'system', '{}')"; }
has() { sql -c "SELECT count(*) FROM activity.security_audit_events WHERE event_type = '$1'"; }

# The keys, as the owner makes them on another computer
docker run --rm --network none --entrypoint optermix-backup "$image" keygen > "$tmp/keys" || { echo "no image $image" >&2; exit 2; }
grep -oE 'backup key: +AGE-.*' "$tmp/keys" > "$tmp/backup.key"; grep -oE 'recovery key: +AGE-.*' "$tmp/keys" > "$tmp/recovery.key"
docker run --rm --network none --entrypoint optermix-backup "$image" keygen | grep -oE 'backup key: +AGE-.*' > "$tmp/other.key"
grep '^OPTERMIX_' "$tmp/keys" > "$tmp/env"

docker compose up -d >/dev/null 2>&1 || { docker compose logs --tail 40; exit 1; }
wait_for 90 healthy postgres; ok $? "PostgreSQL is healthy with WAL archiving on ($(sql -c 'SHOW archive_mode'))"
"$root/scripts/m13/pg-migrate.sh" docker compose exec -T postgres psql -d optermix >/dev/null || exit 1
sql < "$root/scripts/m13/sql/10-fixtures.sql" >/dev/null || exit 1
wait_for 90 healthy gateway; ok $? "the Hub is healthy and has made its hub.key"
docker compose restart backup >/dev/null 2>&1          # the first set may be from before the migrations
backup() { docker compose exec -T backup optermix-backup run; }
backup 2> "$tmp/log"; ok $? "a base backup of the filled database, while it runs"
wait_for 60 docker compose exec -T backup optermix-backup health; ok $? "the backup job reports healthy"
[[ $(sql -c "SELECT count(*) > 0 FROM platform.backup_records WHERE kind = 'base' AND status = 'ok' AND length(encryption_key_fpr) = 16") == t ]]; ok $? "the backup is recorded in the database"

# After the base backup: X, the moment t, Y
event drill.x; counts > "$tmp/at-t"; sleep 1; t=$(sql -c 'SELECT clock_timestamp()'); sleep 1; event drill.y
counts > "$tmp/at-end"
seg=$(sql -c 'SELECT pg_walfile_name(pg_switch_wal())')
wait_for 90 docker compose exec -T backup test -f "/backups/wal/$seg.zst.age"; ok $? "changes after the base backup reach the backup folder"
hubkey=$(docker compose exec -T gateway sha256sum /data/hub.key | cut -c1-64)
hexkey=$(docker compose exec -T gateway od -An -tx1 -v /data/hub.key | tr -d ' \n')

# What the backup job can and cannot do
! docker compose exec -T backup bash -c '</dev/tcp/1.1.1.1/443' 2>/dev/null; ok $? "the backup job has no network"
! docker inspect "$project-backup-1" "$project-postgres-1" | matches -q 'AGE-SECRET-KEY'; ok $? "no private key in any setting"
! docker compose exec -T backup psql -XAtq -h /var/run/postgresql -U optermix_backup -d optermix -c 'SELECT * FROM identity.users' >/dev/null 2>&1; ok $? "its database role cannot query tables"
! docker compose exec -T backup psql -XAtq -h /var/run/postgresql -U postgres -d optermix -c 'SELECT 1' >/dev/null 2>&1; ok $? "it cannot become the superuser"

# The copy off the host; then the database is lost
mkdir "$tmp/copy"
docker run --rm --network none --user 0 -v "${project}_backups:/b:ro" -v "$tmp/copy:/c" --entrypoint cp "$image" -a /b/. /c/
docker compose down --timeout 30 >/dev/null 2>&1; docker volume rm "${project}_pgdata" "${project}_backups" "${project}_wal" >/dev/null; ok $? "the database, its WAL and the backup volume are destroyed"
inside() { docker run --rm -i --network none --user 0 -v "$tmp/copy:/backups:ro" --entrypoint bash "$image" -c "$1"; }
set=$(inside 'ls /backups/base | sort | tail -n1')
! inside "grep -rlaE 'zebracornalpha|optermix_owner|AGE-SECRET-KEY' /backups" | matches -q .; ok $? "no known text of the database in the copy"
[[ $(inside "cat \$(find /backups -type f) | od -An -tx1 -v | tr -d ' \n' | grep -c '$hexkey'") == 0 ]]; ok $? "hub.key is nowhere in the copy in plain"

restore() { ./restore-postgres.sh "$@" --from "$tmp/copy"; }
refused() { # <message> <key> <arguments of restore-postgres.sh>: it fails, and for this reason
  local m=$1 k=$2; shift 2
  ! ./restore-postgres.sh "$@" < "$tmp/$k" > "$tmp/refused" 2>&1 && grep -q "$m" "$tmp/refused" || { tail -n 3 "$tmp/refused"; return 1; }
}
v=${project}_r; restored=("${v}1" "${v}2" "${v}3")
refused "cannot open the base backup with this key" other.key "$set" "${v}3" --from "$tmp/copy"; ok $? "another key opens nothing"
refused "cannot open the base backup with this key" recovery.key "$set" "${v}3" --from "$tmp/copy"; ok $? "the recovery key does not open the database"
refused "no identity matched" backup.key --hub-key "$set" "$tmp/no.key" --from "$tmp/copy" && [[ ! -e $tmp/no.key ]]; ok $? "the backup key does not open hub.key"
! docker volume inspect "${v}3" >/dev/null 2>&1; ok $? "a failed restore leaves no volume behind"
mkdir "$tmp/damaged"; inside 'tar -C /backups -cf - .' | docker run --rm -i --network none --user 0 -v "$tmp/damaged:/d" --entrypoint bash "$image" -c "tar -C /d -xf - && f=/d/base/$set/base.tar.zst.age && printf X | dd of=\$f bs=1 seek=5000 conv=notrunc 2>/dev/null"
refused "is damaged; nothing was restored" backup.key "$set" "${v}3" --from "$tmp/damaged"; ok $? "a damaged set is refused"

./restore-postgres.sh --hub-key "$set" "$tmp/hub.key" --from "$tmp/copy" < "$tmp/recovery.key" >/dev/null; [[ $(sha256sum < "$tmp/hub.key" | cut -c1-64) == "$hubkey" ]]; ok $? "the recovery key gives back the identical hub.key"
s=$(date +%s)
restore "$set" "${v}1" --until "$t" < "$tmp/backup.key" | tee "$tmp/r1"; [[ ${PIPESTATUS[0]} == 0 ]] && grep -q 'audit chains verified' "$tmp/r1"; ok $? "restore to the moment t, audit chains verified ($(( $(date +%s) - s )) s)"
restore latest "${v}2" < "$tmp/backup.key" | tee "$tmp/r2"; [[ ${PIPESTATUS[0]} == 0 ]] && grep -q 'audit chains verified' "$tmp/r2"; ok $? "restore of everything, audit chains verified"

# The restored volumes in the real service
use() { docker compose rm -sf postgres backup >/dev/null 2>&1; export OPTERMIX_PGDATA_VOLUME=$1; docker compose up -d postgres >/dev/null 2>&1; wait_for 90 healthy postgres; }
use "${v}1"; ok $? "PostgreSQL starts on the volume restored to t"
[[ $(has drill.x)/$(has drill.y) == 1/0 ]]; ok $? "X is there, Y is not"
counts | diff - "$tmp/at-t" >/dev/null; ok $? "every table has the row count of the moment t"
use "${v}2"; ok $? "PostgreSQL starts on the fully restored volume"
[[ $(has drill.x)/$(has drill.y) == 1/1 ]]; ok $? "X and Y are there"
counts | diff - "$tmp/at-end" >/dev/null; ok $? "every table has the row count of the end"
[[ $(sql -c "SELECT count(*) FROM pg_settings WHERE name IN ('restore_command','recovery_target_time') AND setting <> ''" -c 'SET ROLE optermix_app' -c 'SELECT count(*) FROM optermix.startup_problems()' | tr '\n' '/') == 0/0/ ]]; ok $? "nothing of the recovery is left in its settings; the Hub's start-up check finds nothing"
docker compose up -d backup >/dev/null 2>&1; wait_for 90 docker compose exec -T backup optermix-backup health; ok $? "the restored database is backed up again"

# Expiry: a set of 20 days ago goes, the two newest stay
docker compose stop backup >/dev/null 2>&1; docker compose run --rm -T --entrypoint bash backup -c '
  set -e; optermix-backup run; sleep 1; optermix-backup run; o=$(date -u -d "20 days ago" +%Y%m%dT%H%M%SZ); n=$(ls /backups/base | head -n1); mv /backups/base/$n /backups/base/$o
  touch /backups/wal/000000010000000000000001.zst.age; optermix-backup run; test ! -e /backups/base/$o; test $(ls /backups/base | wc -l) -ge 2; test ! -e /backups/wal/000000010000000000000001.zst.age' >/dev/null 2>"$tmp/log"
ok $? "a set older than 14 days and the WAL before the oldest set are removed"
[[ $fail == 0 ]] || { tail -n 20 "$tmp/log"; docker compose logs --tail 30 backup postgres; }
echo "backup-drill: $pass pass, $fail fail"
[[ $fail == 0 ]]
