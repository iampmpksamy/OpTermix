#!/usr/bin/env bash
# Evidence helper for T2, T3 and T6: records processes, the isolated core's state folder
# (names, sizes, modes, SHA-256), the terminal list and the end of core.log. Changes nothing.
# Usage: snapshot-state.sh <label> <case-name>   (case-name as given to core_env, e.g. t2-0.1.23)
# Needs BUNDLE=<folder holding hc> for the hc calls.
here=$(cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=guard.sh
. "$here/guard.sh"
staging_guard
label=${1:?label}
name=${2:?case name}
[ -x "${BUNDLE:-}/hc" ] || staging_die "BUNDLE must name the folder that holds hc"
core_env "$name"
state="$XDG_STATE_HOME/herdr-core/$HC_SESSION"
f=$(evidence_file "snapshot-$name-$label")
run_logged "$f" ps -u "$(id -u)" -o pid,ppid,stat,lstart,cmd
run_logged "$f" sh -c "ps -u \"$(id -u)\" -o pid,stat,cmd | awk '\$2 ~ /^[TZ]/'"
run_logged "$f" ls -la "$state"
run_logged "$f" sh -c "cd '$state' 2>/dev/null && find . -type f -printf '%m %s %p\n' | sort"
run_logged "$f" sh -c "cd '$state' 2>/dev/null && find . -type f -name '*.json' -exec sha256sum {} + | sort -k2"
run_logged "$f" sh -c "ls -la '$state'/resume-* 2>/dev/null || echo 'no resume-* launch records'"
run_logged "$f" env HC_SESSION="$HC_SESSION" XDG_CONFIG_HOME="$XDG_CONFIG_HOME" XDG_STATE_HOME="$XDG_STATE_HOME" \
  XDG_DATA_HOME="$XDG_DATA_HOME" XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" "$BUNDLE/hc" server status --json
run_logged "$f" env HC_SESSION="$HC_SESSION" XDG_CONFIG_HOME="$XDG_CONFIG_HOME" XDG_STATE_HOME="$XDG_STATE_HOME" \
  XDG_DATA_HOME="$XDG_DATA_HOME" XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" "$BUNDLE/hc" ls --all --json
run_logged "$f" sh -c "tail -n 60 '$state/core.log' 2>/dev/null || echo 'no core.log'"
printf 'SNAPSHOT: %s\n' "$f"
