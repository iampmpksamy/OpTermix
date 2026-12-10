# shellcheck shell=bash
# Sourced by every staging script. It refuses to run anywhere but the dedicated staging machine.
#
# Required environment:
#   STAGING_CONFIRMED=1        the operator confirms this is the dedicated staging machine
#   STAGING_HOSTNAME=<name>    must equal this machine's hostname (uname -n)
#   STAGING_WORKDIR=<dir>      absolute, existing, empty-or-ours folder; every file a script writes
#                              goes under it
# Optional:
#   STAGING_DENY_HOSTNAMES     comma-separated hostnames that must never run these scripts
#                              (put the production host's name here)
#   STAGING_SNAPSHOT_ID        id of the snapshot taken before the tests (recorded as evidence)
#
# Nothing here deletes, kills or changes anything outside STAGING_WORKDIR.

set -euo pipefail
export HISTFILE=
umask 077

staging_die() {
  printf 'REFUSED: %s\n' "$*" >&2
  exit 3
}

staging_guard() {
  [ "${STAGING_CONFIRMED:-}" = "1" ] || staging_die "STAGING_CONFIRMED=1 is not set"
  [ -n "${STAGING_HOSTNAME:-}" ] || staging_die "STAGING_HOSTNAME is not set"
  local here
  here=$(uname -n)
  [ "$here" = "$STAGING_HOSTNAME" ] || staging_die "hostname '$here' is not STAGING_HOSTNAME '$STAGING_HOSTNAME'"
  local deny
  IFS=',' read -r -a deny <<< "${STAGING_DENY_HOSTNAMES:-}"
  local d
  for d in ${deny[@]+"${deny[@]}"}; do
    if [ -n "$d" ] && [ "$d" = "$here" ]; then
      staging_die "hostname '$here' is on STAGING_DENY_HOSTNAMES"
    fi
  done
  [ "$(id -u)" != "0" ] || staging_die "never run as root"
  # Production markers: a staging machine has none of these.
  [ ! -e /DATA/AppData ] || staging_die "/DATA/AppData exists: this looks like the production host"
  [ ! -e "$HOME/.config/herdr-rea" ] || staging_die "$HOME/.config/herdr-rea exists: production configuration present"
  [ ! -e "$HOME/.config/optermix" ] || staging_die "$HOME/.config/optermix exists: production configuration present"
  if command -v docker >/dev/null 2>&1; then
    local names
    names=$(docker ps -a --format '{{.Names}}' 2>/dev/null || true)
    if grep -qx 'herdr-rea-gateway' <<< "$names"; then
      staging_die "a container named herdr-rea-gateway exists: this looks like the production host"
    fi
  fi
  [ -n "${STAGING_WORKDIR:-}" ] || staging_die "STAGING_WORKDIR is not set"
  case "$STAGING_WORKDIR" in
    /*) ;;
    *) staging_die "STAGING_WORKDIR must be an absolute path" ;;
  esac
  [ -d "$STAGING_WORKDIR" ] || staging_die "STAGING_WORKDIR does not exist"
  [ "$STAGING_WORKDIR" != "/" ] && [ "$STAGING_WORKDIR" != "$HOME" ] || staging_die "STAGING_WORKDIR may not be / or HOME"
  mkdir -p "$STAGING_WORKDIR/evidence"
}

# evidence <test-id>: prints the evidence file for this run and writes its header.
evidence_file() {
  local id=$1
  local stamp
  stamp=$(date -u +%Y%m%dT%H%M%SZ)
  local f="$STAGING_WORKDIR/evidence/$id-$stamp.log"
  {
    printf 'test: %s\nutc: %s\nhost: %s\nsnapshot: %s\nscript: %s\n\n' \
      "$id" "$(date -u +%FT%TZ)" "$(uname -n)" "${STAGING_SNAPSHOT_ID:-not recorded}" "$0"
  } > "$f"
  printf '%s\n' "$f"
}

# run_logged <file> <command...>: runs the command, appends command line, exit code and output.
run_logged() {
  local f=$1
  shift
  {
    printf '$ %s\n' "$*"
    printf '# utc %s\n' "$(date -u +%FT%TZ)"
  } >> "$f"
  local rc=0
  "$@" >> "$f" 2>&1 || rc=$?
  printf '# exit %s\n\n' "$rc" >> "$f"
  return 0
}

# A private core: its own session, state, config and runtime folders under the work dir.
# core_env <name>: exports HC_SESSION and XDG_* for an isolated core named <name>.
core_env() {
  local name=$1
  local base="$STAGING_WORKDIR/cores/$name"
  mkdir -p "$base/config" "$base/state" "$base/data" "$base/run"
  chmod 700 "$base/state" "$base/run"
  export HC_SESSION="staging-$name"
  export XDG_CONFIG_HOME="$base/config"
  export XDG_STATE_HOME="$base/state"
  export XDG_DATA_HOME="$base/data"
  export XDG_RUNTIME_DIR="$base/run"
}
