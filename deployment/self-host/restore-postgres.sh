#!/usr/bin/env bash
# OpTermix: restore PostgreSQL from the encrypted backups of the service `backup` into a NEW volume. The running
# database and the backups are not touched; you switch to the restored volume yourself afterwards.
#
#   restore-postgres.sh <set> <new volume> [--from <folder>] [--until <time>]  < file-with-the-backup-key
#   restore-postgres.sh --hub-key <set> <output file> [--from <folder>]        < file-with-the-recovery-key
#
# <set>      a folder name in base/, such as 20261223T020000Z, or `latest`
# --from     a copy of the backup folder (with base/ and wal/); default: this deployment's volume `backups`
# --until    a point in time, with its zone, such as "2026-12-23 14:30:00+05:30"; default: everything in the backup
#
# The private key is read from stdin and kept in memory only. The container has no network. See docs/POSTGRES-BACKUP.md.
set -euo pipefail
umask 077
from=; until=; hub=0; args=()
die() { echo "restore: $*" >&2; exit 1; }
while (( $# )); do
  case $1 in
    --from) from=$(realpath -e -- "${2:?}") && [[ -d $from ]] || die "no folder $2"; shift 2 ;;   # you need not be able to read it: the container does
    --until) until=${2:?}; shift 2 ;;
    --hub-key) hub=1; shift ;;
    -*) die "unknown option $1" ;;
    *) args+=("$1"); shift ;;
  esac
done
(( ${#args[@]} == 2 )) || { sed -n '2,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//' >&2; exit 2; }
set=${args[0]} target=${args[1]}
if (( hub )); then target=$(realpath -m -- "$target"); fi
[[ ! -t 0 ]] || die "give the private key on stdin: $0 ... < key-file"
cd "$(dirname "$0")"
cfg=$(docker compose --profile postgres --profile backup config --format json)
read -r image uid volume < <(python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["services"]["backup"]["image"], d["services"]["backup"]["user"].split(":")[0], d["volumes"]["backups"]["name"])' <<<"$cfg")
docker image inspect "$image" >/dev/null 2>&1 || die "no image $image; build it with ./install.sh (COMPOSE_PROFILES=postgres in .env)"
if [[ -z $from ]]; then docker volume inspect "$volume" >/dev/null 2>&1 || die "no volume $volume; name a copy with --from"; from=$volume; fi
base=(docker run --rm -i --network none --read-only --cap-drop ALL --security-opt no-new-privileges --memory 1g --shm-size 256m
      --tmpfs /tmp:size=64m,mode=1777 -v "$from:/backups:ro" --entrypoint optermix-backup)
if [[ $set == latest ]]; then
  set=$(docker run --rm --network none --user "$uid" -v "$from:/backups:ro" --entrypoint ls "$image" /backups/base | grep -E '^[0-9]{8}T[0-9]{6}Z$' | sort | tail -n1) || die "no backup set in $from"
fi
if (( hub )); then
  [[ ! -e $target ]] || die "$target exists; nothing was changed"
  "${base[@]}" --user "$uid:$uid" --tmpfs "/run/keys:size=1m,mode=0700,uid=$uid" "$image" hub-key "$set" > "$target" && [[ $(stat -c %s "$target") == 32 ]] \
    || { rm -f -- "$target"; die "hub.key was not restored (it opens with the recovery key, not the backup key)"; }
  echo "restore: hub.key of $set is in $target (secret: it is the Hub's identity)"
  exit 0
fi
[[ $target =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]+$ ]] || die "$target is not a volume name"
! docker volume inspect "$target" >/dev/null 2>&1 || die "the volume $target exists; choose a new name. Nothing was changed"
docker volume create "$target" >/dev/null
prepare=(docker run --rm --network none --user 0 --cap-drop ALL --cap-add CHOWN -v "$target:/target" --entrypoint chown "$image" 999:999 /target)
if ! { "${prepare[@]}" && "${base[@]}" --user 999:999 --group-add "$uid" --tmpfs /run/keys:size=1m,mode=0700,uid=999 -v "$target:/target" \
       -v "$PWD/postgres/pg_hba.conf:/etc/optermix/pg_hba.conf:ro" "$image" restore "$set" "$until"; }; then
  docker volume rm "$target" >/dev/null 2>&1 || true      # made by this run
  die "nothing was restored; the volume $target was removed again"
fi
cat >&2 <<'TXT'
restore: ATTENTION: security changes made after that moment are undone too. In the restored database a device you revoked since, a
restore: browser you signed out, your earlier password and a second factor you turned off are valid again. After the switch: check My devices and
restore: Signed-in browsers in Settings, revoke again what must not be there, and change the password if it changed for a reason.
TXT
echo "restore: ready in the volume $target. To use it: OPTERMIX_PGDATA_VOLUME=$target in .env, then ./install.sh --no-build. The current volume stays."
