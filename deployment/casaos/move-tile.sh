#!/usr/bin/env bash
# OpTermix on 6DAiNAS-OS / CasaOS: the tile's Hub moves between SQLite and PostgreSQL. deployment/self-host/move-database.sh does the
# same for a Compose install; this one works beside CasaOS, which keeps the tile's file itself.
#
#   move-tile.sh prepare <the installed tile's docker-compose.yml> <version>
#                               writes two files into <data folder's parent>/move: ready.yml (PostgreSQL, its backup and the proxy
#                               socket beside the Hub, which stays on SQLite) and postgres.yml (the Hub on PostgreSQL).
#                               Needs OPTERMIX_BACKUP_PUBLIC_KEY and OPTERMIX_RECOVERY_PUBLIC_KEY (docs/POSTGRES-BACKUP.md)
#   move-tile.sh apply-ready    applies ready.yml. Then point the tunnel at the socket (it says how)
#   move-tile.sh to-postgres    SQLite -> PostgreSQL
#   move-tile.sh to-sqlite      back, with everything that changed since
#   move-tile.sh migrate        after `prepare` for a new version on PostgreSQL: its schema, then its postgres.yml
#
# --yes answers the question. TILE (default herdr-rea) is the app; TILE_APPLY the command that takes a file and applies it.
# The Hub stops during a move; terminals inside its container end. Nothing is deleted: the old database file and the imported copy stay.
set -euo pipefail
umask 077
here=$(cd "$(dirname "$0")" && pwd -P)
die() { echo "move-tile: $*" >&2; exit 1; }
say() { echo "move-tile: $*"; }
usage() { sed -n '5,17p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }
what=${1:-}; [[ $# -gt 0 ]] && shift
yes=0; args=()
for a in "$@"; do case $a in --yes) yes=1 ;; -*) usage ;; *) args+=("$a") ;; esac; done
tile=${TILE:-herdr-rea}  # name-check: keep (the kept CasaOS app id)
hub=$tile-gateway; pg=$tile-postgres
[[ $tile =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "TILE is not an app name"
[[ $(id -u) != 0 ]] || die "run it as the user who owns the tile's data, not as root"
data=$(docker inspect -f '{{range .Mounts}}{{if eq .Destination "/data"}}{{.Source}}{{end}}{{end}}' "$hub" 2>/dev/null) || die "no container $hub"
[[ -n $data && -O $data ]] || die "the data folder of $hub is not yours"
folder=$(dirname "$data"); move=$folder/move
apply() {
  if [[ -n ${TILE_APPLY:-} ]]; then $TILE_APPLY "$1"; else sudo 6dainas-cli app-management apply "$tile" -f "$1"; fi
}
psql() { docker exec -i "$pg" psql -XAtq -v ON_ERROR_STOP=1 -d "${1:-optermix}"; }
health() { [[ $(docker inspect -f '{{.State.Running}} {{.State.Health.Status}}' "$1" 2>/dev/null) == 'true healthy' ]]; }
healthy() { local i; for ((i = 0; i < $2; i++)); do health "$1" && return 0; sleep 1; done; return 1; }
env_of() { docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' "$hub" 2>/dev/null; }
on_postgres() { env_of | grep -q '^OPTERMIX_HUB_DATABASE_URL_FILE=.'; }
# CasaOS applies in the background: the new container is there when its settings say so.
came_back() { # postgres|sqlite
  local i; for ((i = 0; i < 180; i++)); do
    if health "$hub"; then if on_postgres; then [[ $1 == postgres ]] && return 0; else [[ $1 == sqlite ]] && return 0; fi; fi
    sleep 1
  done; return 1
}
ask() {
  if (( yes )); then return 0; fi
  [[ -t 0 ]] || die "answer needed: run it in a terminal, or with --yes"
  local a; read -r -p "$1 [y/N] " a; [[ $a == [yY]* ]] || die "stopped; nothing was changed"
}
secret() { head -c 30 /dev/urandom | base64 -w0 | tr '+/' '-_'; }
migrator() { local p; p=$(secret); psql <<<"ALTER ROLE optermix_migrator PASSWORD '$p'" || { say "PostgreSQL does not answer" >&2; return 1; }; export OPTERMIX_HUB_MIGRATE_URL="postgres://optermix_migrator:$p@127.0.0.1/optermix"; }
no_migrator() { psql <<<"ALTER ROLE optermix_migrator PASSWORD NULL" >/dev/null 2>&1 || true; }
image_of() { sed -n 's/^ *image: *"\{0,1\}\(optermix-hub:[^" ]*\)"\{0,1\}$/\1/p' "$1" | head -n 1; }
program() { # the Hub's program of the prepared version, one command; it sees the data folder and PostgreSQL, nothing else
  docker run --rm -i --network "container:$pg" --user "$(id -u):$(id -g)" --read-only --tmpfs /tmp:size=64m --cap-drop ALL --security-opt no-new-privileges \
    -v "$data:/data" -e OPTERMIX_HUB_LOG=warn -e OPTERMIX_HUB_MIGRATE_URL "$(image_of "$move/ready.yml")" "$@"
}
stop_hub() { docker stop -t 20 "$hub" >/dev/null; }
prepared() { [[ -f $move/ready.yml && -f $move/postgres.yml ]] || die "nothing is prepared: move-tile.sh prepare first"; health "$pg" || die "PostgreSQL does not run beside the tile: move-tile.sh apply-ready first"; }

case $what in
prepare)
  [[ ${#args[@]} == 2 && -f ${args[0]} && ${args[1]} =~ ^[0-9A-Za-z.-]+$ ]] || usage
  for k in OPTERMIX_BACKUP_PUBLIC_KEY OPTERMIX_RECOVERY_PUBLIC_KEY; do [[ ${!k:-} =~ ^age1[a-z0-9]+$ ]] || die "$k is not a public key (age1...); docs/POSTGRES-BACKUP.md"; done
  [[ $OPTERMIX_BACKUP_PUBLIC_KEY != "$OPTERMIX_RECOVERY_PUBLIC_KEY" ]] || die "the backup key and the recovery key must be different keys"
  for i in optermix-hub optermix-postgres; do docker image inspect "$i:${args[1]}-uid1000" >/dev/null 2>&1 || die "no image $i:${args[1]}-uid1000; build it first"; done
  [[ $(id -u) == 1000 ]] || die "the tile's images run as uid 1000, you are $(id -u)"
  mkdir -p "$move" "$folder/backups" "$folder/proxy"
  if ! grep -q "container_name: \"\?$pg\"\?$" "${args[0]}"; then
    cp "${args[0]}" "$move/before.yml"
    TILE_VERSION=${args[1]} TILE_FOLDER=$folder TILE_NAME=$tile docker compose --project-directory "$move" -f "$move/before.yml" -f "$here/postgres.overlay.yml" config > "$move/merged.yml"
  else cp "${args[0]}" "$move/merged.yml"; fi      # a tile that has PostgreSQL already: only the version changes, its settings stay
  python3 -I - "$move" "${args[1]}" <<'PY'
import re, sys
move, version = sys.argv[1:]
t = open(move + "/merged.yml").read()
t, images = re.subn(r'(image: *"?optermix-(?:hub|postgres)):[^\s"]+', lambda m: m[1] + ":" + version + "-uid1000", t)
t = re.sub(r'^ *"?OPTERMIX_HUB_DATABASE_URL_FILE"?:.*\n', '', t, flags=re.M)
on, n = re.subn(r'^( *)"?OPTERMIX_HUB_PROXY_UID"?:.*\n', lambda m: m[0] + m[1] + 'OPTERMIX_HUB_DATABASE_URL_FILE: /data/database-url\n', t, flags=re.M)
if (images, n) != (3, 1): sys.exit("move-tile: this is not the file of an OpTermix tile (%d images, %d settings)" % (images, n))
open(move + "/ready.yml.new", "w").write(t); open(move + "/postgres.yml.new", "w").write(on)
PY
  rm -f "$move/merged.yml"
  mv "$move/ready.yml.new" "$move/ready.yml"; mv "$move/postgres.yml.new" "$move/postgres.yml"
  say "written: $move/ready.yml and $move/postgres.yml. The tile's own file was not changed (a copy is before.yml)"
  if on_postgres; then say "next: move-tile.sh migrate"; else say "next: move-tile.sh apply-ready"; fi
  ;;
apply-ready)
  [[ -f $move/ready.yml ]] || die "nothing is prepared: move-tile.sh prepare first"
  if on_postgres; then die "this Hub is on PostgreSQL; ready.yml would start it on the closed file"; fi
  ask "The Hub starts again with PostgreSQL beside it. Terminals inside its container end. Go on?"
  old=$(docker inspect -f '{{.Id}}' "$hub"); apply "$move/ready.yml"
  for ((i = 0; i < 180; i++)); do [[ $(docker inspect -f '{{.Id}}' "$hub" 2>/dev/null || echo "$old") != "$old" ]] && health "$hub" && health "$pg" && break; sleep 1; done
  health "$hub" && health "$pg" && [[ -S $folder/proxy/hub.sock ]] || die "the tile does not get healthy: docker logs $hub, docker logs $pg. The file from before is $move/before.yml"
  say "PostgreSQL runs beside the Hub. Now set the tunnel's service to unix:$folder/proxy/hub.sock, open the Hub in a browser, then: move-tile.sh to-postgres"
  ;;
to-postgres|to-sqlite|migrate)
  [[ ${#args[@]} == 0 ]] || usage
  prepared
  trap no_migrator EXIT
  ;;&
migrate)
  on_postgres || die "this Hub is on SQLite; move-tile.sh to-postgres makes the schema"
  ask "The Hub stops, its database gets the schema of the prepared version, and that version starts. Go on?"
  stop_hub; migrator; program migrate-postgres || { docker start "$hub" >/dev/null; die "the schema was not changed; the Hub runs as before"; }
  apply "$move/postgres.yml"; sleep 2; came_back postgres || die "the Hub does not get healthy: docker logs $hub"
  say "done"
  ;;
to-postgres|to-sqlite)
  # Stops the Hub on PostgreSQL and brings it back on SQLite. Called in a condition: every step says itself what its failure means.
  back() {
    docker stop -t 20 "$hub" >/dev/null 2>&1 || true
    local stopped left; stopped=$(date +%s)
    migrator || return 1
    rm -f "$data/postgres-move/back.db" || return 1
    program to-sqlite /data/postgres-move/gateway.db /data/postgres-move/gateway.db.hub.key /data/postgres-move/back.db || return 1
    if [[ -e $data/gateway.db ]]; then mv "$data/gateway.db" "$data/gateway.db.closed-$(date -u +%Y%m%dT%H%M%SZ)" || return 1; fi
    mv "$data/postgres-move/back.db" "$data/gateway.db" || return 1
    written=1
    rm -f "$data/database-url"
    # A signed request that was caught before the stop is too old after two minutes.
    left=$(( stopped + 121 - $(date +%s) )); if (( left > 0 )); then say "waiting $left s before the Hub starts"; sleep "$left"; fi
    apply "$move/ready.yml" && came_back sqlite
  }
  written=0
  ;;&
to-sqlite)
  on_postgres || die "this Hub is on SQLite already"
  [[ -f $data/postgres-move/gateway.db ]] || die "the imported copy ($data/postgres-move) is gone; without it there is no way back"
  ask "The Hub stops for about three minutes and comes back on SQLite. Go on?"
  if back; then say "the Hub runs on SQLite again. PostgreSQL still runs and keeps its data"; exit 0; fi
  if (( written )); then die "the data is back in gateway.db, but the Hub does not get healthy: docker logs $hub. Apply $move/ready.yml again"; fi
  docker start "$hub" >/dev/null 2>&1 || true
  healthy "$hub" 90 || die "not safe or not possible (see above), and the Hub does not get healthy: docker logs $hub"
  die "not safe or not possible (see above); the Hub runs on PostgreSQL as before"
  ;;
to-postgres)
  if on_postgres; then die "this Hub is on PostgreSQL already"; fi
  health "$hub" || die "the Hub is not healthy; start it first"
  if env_of | grep -qE '^(OPTERMIX_HUB|REA_GW)_TRUSTED_PROXIES=.'; then die "the Hub trusts an address that other programs share: move-tile.sh apply-ready first; nothing was changed"; fi
  healthy "$tile-backup" 90 || die "the backup job is not healthy, so nothing would save PostgreSQL: docker logs $tile-backup"
  ask "The Hub stops for a minute or two and comes back on PostgreSQL. Terminals inside its container end. Go on?"
  if [[ $(psql <<<"SELECT to_regclass('platform.hub_instance') IS NOT NULL") == t && $(psql <<<"SELECT count(*) FROM platform.hub_instance") != 0 ]]; then
    old=optermix_until_$(date -u +%Y%m%dt%H%M%Sz)     # an earlier move: its database stays, reachable by the superuser only
    psql postgres <<<"ALTER DATABASE optermix RENAME TO $old; REVOKE ALL ON DATABASE $old FROM optermix_app, optermix_migrator, optermix_worker, optermix_backup; CREATE DATABASE optermix;"
    docker exec "$pg" psql -Xq -v ON_ERROR_STOP=1 -d optermix -f /docker-entrypoint-initdb.d/10-optermix.sql >/dev/null
    say "the database of the earlier move is kept as $old"
  fi
  migrator; program migrate-postgres
  app=$(secret); psql <<<"ALTER ROLE optermix_app PASSWORD '$app'"
  closing=0; closed=0
  undo() {
    trap no_migrator EXIT
    if (( closed )); then
      say "bringing the Hub back on SQLite"
      if back; then die "the move did not work; the Hub runs on SQLite with all its data"; fi
      die "the move did not work and the way back stopped (see above). Nothing is lost: the imported copy is $data/postgres-move, the data since then is in PostgreSQL"
    fi
    # The file may be closed although the command did not say so. Nothing was written since the copy: the copy takes its place.
    if (( closing )); then cp "$data/postgres-move/gateway.db" "$data/.gateway.db.back" && mv -f "$data/.gateway.db.back" "$data/gateway.db" && rm -f "$data"/gateway.db-{wal,shm,journal} "$data/database-url" || true; fi
    docker start "$hub" >/dev/null 2>&1 || true
    healthy "$hub" 90 || die "the move did not work (see above) and the Hub does not get healthy: docker logs $hub. Its data is in $data/postgres-move"
    die "the move did not work (see above); the Hub runs on SQLite as before"
  }
  trap undo EXIT
  say "stopping the Hub"
  stop_hub
  if [[ -e $data/postgres-move ]]; then mv "$data/postgres-move" "$data/postgres-move-until-$(date -u +%Y%m%dT%H%M%SZ)"; fi
  mkdir "$data/postgres-move"
  program backup /data/postgres-move/gateway.db >/dev/null
  program to-postgres /data/postgres-move/gateway.db /data/postgres-move/gateway.db.hub.key > "$move/import-report.json"
  printf 'postgres://optermix_app:%s@postgres/optermix\n' "$app" > "$data/database-url"
  closing=1; program close-sqlite >/dev/null; closed=1
  say "starting the Hub on PostgreSQL"
  apply "$move/postgres.yml"
  came_back postgres
  trap no_migrator EXIT
  docker exec "$tile-backup" optermix-backup run || say "WARNING: the first backup of the moved data failed: docker logs $tile-backup"
  say "done: the Hub runs on PostgreSQL. move-tile.sh to-sqlite brings it back with all changes; keep $data/postgres-move until you no longer want that"
  ;;
*) usage ;;
esac
