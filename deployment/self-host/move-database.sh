#!/usr/bin/env bash
# OpTermix: move the Hub's data between SQLite (/data/gateway.db) and PostgreSQL.
#
#   move-database.sh to-postgres [--yes] [--without-backup]   SQLite -> PostgreSQL
#   move-database.sh to-sqlite [--yes]                        back, with everything that changed since
#   move-database.sh migrate                                  the schema of a new version (install.sh runs it at an upgrade)
#
# Before the first move: COMPOSE_PROFILES=postgres,backup and the two public keys in .env (docs/POSTGRES-BACKUP.md), then
# ./install.sh. --without-backup moves although no backup job runs: PostgreSQL then has no backup at all.
#
# The Hub stops during a move; terminals INSIDE its container end, those on your computers and servers go on. Nothing is deleted:
# the old database file and the copy that was imported stay in the data folder. A step that fails starts the Hub again where it was.
# The password of the migration role is made for one run and taken away afterwards.
set -euo pipefail
umask 077
cd "$(dirname "$0")"
die() { echo "move-database: $*" >&2; exit 1; }
say() { echo "move-database: $*"; }
what=${1:-}; [[ $# -gt 0 ]] && shift
yes=0; need_backup=1
for a in "$@"; do case $a in --yes) yes=1 ;; --without-backup) need_backup=0 ;; *) what=; esac; done
case $what in to-postgres|to-sqlite|migrate) ;; *) sed -n '3,7p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2 ;; esac
[[ -f .env ]] || die "no .env; run ./install.sh first"
[[ -z ${COMPOSE_FILE:-} && -z ${COMPOSE_PROFILES:-} ]] || die "COMPOSE_FILE and COMPOSE_PROFILES must be in .env, not in the shell: this script changes .env"

env_value() {  # the last NAME=value of .env, unquoted ("" when absent)
  local v; v=$( (grep -E "^[[:space:]]*(export[[:space:]]+)?$1=" .env || true) | tail -n1); v=${v#*=}; v=${v%$'\r'}
  if [[ $v == \"*\" || $v == \'*\' ]]; then v=${v:1:${#v}-2}; fi
  printf '%s' "$v"
}
overlay=compose.postgres.yaml
files=$(env_value COMPOSE_FILE); sep=$(env_value COMPOSE_PATH_SEPARATOR); sep=${sep:-:}
on_postgres() { [[ "$sep$files$sep" == *"$sep$overlay$sep"* ]]; }
if on_postgres; then with=$files; else
  plain=$files
  if [[ -z $plain ]]; then
    plain=compose.yaml
    for f in compose.override.yml compose.override.yaml docker-compose.override.yml docker-compose.override.yaml; do if [[ -f $f ]]; then plain+=$sep$f; break; fi; done
  fi
  with=$plain$sep$overlay
fi
set_files() {  # writes COMPOSE_FILE into .env in one step
  local t; t=$(mktemp ./.env.XXXXXX); (grep -vE '^[[:space:]]*(export[[:space:]]+)?COMPOSE_FILE=' .env || true) > "$t"
  if [[ -n $1 ]]; then echo "COMPOSE_FILE=$1" >> "$t"; fi
  chmod --reference=.env "$t"; mv -f "$t" .env
}
pgc() { COMPOSE_FILE=$with docker compose "$@"; }                       # as the Hub on PostgreSQL is configured
psql() { docker compose exec -T postgres psql -XAtq -v ON_ERROR_STOP=1 -d "${1:-optermix}"; }
hub() { pgc --progress quiet run --rm --no-deps -T -e OPTERMIX_HUB_LOG=warn -e OPTERMIX_HUB_MIGRATE_URL gateway "$@"; }          # the Hub's program, one command
data() { pgc --progress quiet run --rm --no-deps -T --entrypoint sh gateway -euc "$1"; }                # a step in the data folder
healthy() { local n=$1; for _ in $(seq "$n"); do [[ $(docker inspect -f '{{.State.Health.Status}}' "$(docker compose ps -q "$2" 2>/dev/null)" 2>/dev/null) == healthy ]] && return 0; sleep 1; done; return 1; }
secret() { head -c 30 /dev/urandom | base64 -w0 | tr '+/' '-_'; }
migrator() { local p; p=$(secret); psql <<<"ALTER ROLE optermix_migrator PASSWORD '$p'" || { say "PostgreSQL does not answer" >&2; return 1; }; export OPTERMIX_HUB_MIGRATE_URL="postgres://optermix_migrator:$p@postgres/optermix"; }
no_migrator() { psql <<<"ALTER ROLE optermix_migrator PASSWORD NULL" >/dev/null 2>&1 || true; }
trap no_migrator EXIT
ask() {
  if (( yes )); then return 0; fi
  [[ -t 0 ]] || die "answer needed: run it in a terminal, or with --yes"
  local a; read -r -p "$1 [y/N] " a; [[ $a == [yY]* ]] || die "stopped; nothing was changed"
}

# On a host where another deployment uses the same Compose project name, `docker compose` here would reach that one.
id=$(docker compose ps -aq gateway | head -n1); [[ -n $id ]] || die "no Hub here; run ./install.sh first"
dir=$(docker inspect -f '{{index .Config.Labels "com.docker.compose.project.working_dir"}}' "$id")
[[ -n $dir && $(realpath -m "$dir") == "$(pwd -P)" ]] || die "the Hub of this project was created from ${dir:-another folder}, not this one; nothing was changed"
healthy 90 postgres || die "PostgreSQL does not run here: put COMPOSE_PROFILES=postgres,backup in .env, run ./install.sh, then try again"

if [[ $what == migrate ]]; then migrator || exit 1; hub migrate-postgres; exit 0; fi

# Stops the Hub on PostgreSQL and brings it back on SQLite; leaves it stopped when that is not safe. Called in a condition, where
# `set -e` does not act: every step says itself what its failure means.
back() {
  docker compose stop gateway >/dev/null 2>&1 || true
  local stopped; stopped=$(date +%s)
  migrator || return 1
  data 'rm -f /data/postgres-move/back.db' || return 1
  hub to-sqlite /data/postgres-move/gateway.db /data/postgres-move/gateway.db.hub.key /data/postgres-move/back.db || return 1
  trap '' INT TERM HUP      # the file and .env change together
  data 'n=/data/gateway.db.closed-$(date -u +%Y%m%dT%H%M%SZ); if [ -e /data/gateway.db ]; then mv /data/gateway.db "$n"; fi; mv /data/postgres-move/back.db /data/gateway.db; rm -f /data/database-url' || return 1
  # Taken out of the list wherever it stands.
  local f="$sep$with$sep"; f=${f/"$sep$overlay$sep"/$sep}; f=${f#"$sep"}; f=${f%"$sep"}
  set_files "$f" || return 1
  trap - INT TERM HUP
  # A signed request that was caught before the stop is too old after two minutes.
  local left=$(( stopped + 121 - $(date +%s) )); if (( left > 0 )); then say "waiting $left s before the Hub starts"; sleep "$left"; fi
  docker compose up -d --no-build gateway >/dev/null 2>&1 && healthy 90 gateway
}

if [[ $what == to-sqlite ]]; then
  on_postgres || die "this Hub is on SQLite already"
  data 'test -f /data/postgres-move/gateway.db' || die "the imported copy (/data/postgres-move) is gone; without it there is no way back"
  ask "The Hub stops for about three minutes and comes back on SQLite. Go on?"
  # Stopped half-way (Ctrl-C, a lost connection to this computer): the Hub starts again on whichever database .env names.
  trap 'no_migrator; docker compose up -d --no-build gateway >/dev/null 2>&1 || true; echo "move-database: interrupted; the Hub was started again" >&2' EXIT
  if back; then trap no_migrator EXIT; say "the Hub runs on SQLite again. PostgreSQL still runs and keeps its data; another move starts with a new database"; exit 0; fi
  if ! grep -qF "$overlay" .env; then trap no_migrator EXIT; die "the data is back in gateway.db, but the Hub does not get healthy: docker compose logs gateway"; fi
  docker compose up -d --no-build gateway >/dev/null 2>&1 || true
  trap no_migrator EXIT
  healthy 90 gateway || die "not safe or not possible (see above), and the Hub does not get healthy: docker compose logs gateway"
  die "not safe or not possible (see above); the Hub runs on PostgreSQL as before"
fi

# ---- to-postgres
if on_postgres; then die "this Hub is on PostgreSQL already"; fi
[[ $(docker inspect -f '{{.State.Running}}' "$id") == true ]] || die "the Hub does not run; start it first"
# Containers beside the Hub (PostgreSQL, the backup job) must not be able to choose a client address (AR-7).
if docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' "$id" | grep -qE '^(OPTERMIX_HUB|REA_GW)_TRUSTED_PROXIES=.'; then
  die "OPTERMIX_HUB_TRUSTED_PROXIES trusts an address that other programs share. Empty it, set OPTERMIX_HUB_PROXY_SOCKET instead (.env.example), run ./install.sh, then try again; nothing was changed"
fi
if (( need_backup )); then healthy 5 backup || die "the service backup is not healthy, so nothing would save PostgreSQL (docs/POSTGRES-BACKUP.md; --without-backup moves anyway)"; fi
ask "The Hub stops for a minute or two and comes back on PostgreSQL. Terminals inside its container end. Go on?"
old=
if [[ $(psql <<<"SELECT to_regclass('platform.hub_instance') IS NOT NULL") == t && $(psql <<<"SELECT count(*) FROM platform.hub_instance") != 0 ]]; then
  # An earlier move: its database stays, under another name that no role but the superuser reaches.
  old=optermix_until_$(date -u +%Y%m%dt%H%M%Sz)
  psql postgres <<<"ALTER DATABASE optermix RENAME TO $old; REVOKE ALL ON DATABASE $old FROM optermix_app, optermix_migrator, optermix_worker, optermix_backup; CREATE DATABASE optermix;"
  docker compose exec -T postgres psql -Xq -v ON_ERROR_STOP=1 -d optermix -f /docker-entrypoint-initdb.d/10-optermix.sql >/dev/null
  say "the database of the earlier move is kept as $old"
fi
migrator || exit 1
hub migrate-postgres
app=$(secret); psql <<<"ALTER ROLE optermix_app PASSWORD '$app'"

closing=0 closed=0
undo() {
  trap no_migrator EXIT
  if (( closed )); then
    say "bringing the Hub back on SQLite"
    if back; then die "the move did not work; the Hub runs on SQLite with all its data"; fi
    die "the move did not work and the way back stopped (see above). Nothing is lost: the imported copy is /data/postgres-move, the data since then is in PostgreSQL"
  fi
  # The file may be closed although the command did not say so. Nothing was written since the copy: the copy takes its place.
  if (( closing )); then data 'cp /data/postgres-move/gateway.db /data/.gateway.db.back; chmod 600 /data/.gateway.db.back; mv -f /data/.gateway.db.back /data/gateway.db; rm -f /data/gateway.db-wal /data/gateway.db-shm /data/gateway.db-journal' || true; fi
  docker compose up -d --no-build gateway >/dev/null 2>&1 || true
  no_migrator
  if healthy 90 gateway; then echo "move-database: the move did not work (see above); the Hub runs on SQLite as before" >&2
  else echo "move-database: the move did not work (see above) and the Hub does not get healthy: docker compose logs gateway. A copy of its data is in $keep; ./restore.sh $keep brings it back" >&2; fi
  exit 1
}
keep='the folder backups'
trap undo EXIT
say "stopping the Hub"
docker compose stop gateway >/dev/null 2>&1
data 'if [ -e /data/postgres-move ]; then mv /data/postgres-move "/data/postgres-move-until-$(date -u +%Y%m%dT%H%M%SZ)"; fi; mkdir -m 700 /data/postgres-move'
docker compose --progress quiet run --rm --no-deps -T gateway backup /data/postgres-move/gateway.db >/dev/null
keep=${OPTERMIX_BACKUP_DIR:-backups}/$(date -u +%Y%m%dT%H%M%SZ)-before-postgres; mkdir -p "$keep"
data 'tar -C /data/postgres-move -cf - .' | tar -C "$keep" -xf - --no-same-owner
mv "$keep/gateway.db.hub.key" "$keep/hub.key"; ( cd "$keep" && sha256sum gateway.db hub.key > SHA256SUMS )
say "a copy is in $keep (sensitive: it holds hub.key)"
hub to-postgres /data/postgres-move/gateway.db /data/postgres-move/gateway.db.hub.key
printf 'postgres://optermix_app:%s@postgres/optermix\n' "$app" | pgc --progress quiet run --rm --no-deps -T --entrypoint sh gateway -euc 'umask 077; cat > /data/database-url'
closing=1; hub close-sqlite; closed=1
set_files "$with"
say "starting the Hub on PostgreSQL"
docker compose up -d --no-build gateway >/dev/null 2>&1
healthy 90 gateway
trap no_migrator EXIT
if (( need_backup )); then docker compose exec -T backup optermix-backup run || say "WARNING: the first backup of the moved data failed: docker compose logs backup"; fi
say "done: the Hub runs on PostgreSQL. ./move-database.sh to-sqlite brings it back with all changes; keep /data/postgres-move until you no longer want that"
