#!/usr/bin/env bash
# T1 (R7): which `hc` and which PATH a terminal gets, for an implicit start, an explicit start,
# the proposed adapter start, and after a kept-terminal recovery. Linux only.
# Usage: CORE_VERSION=0.1.23 (or 0.1.22 for the baseline) 30-t1-path-order.sh
# Runs the extracted core from $STAGING_WORKDIR/bin (10-verify-integrity.sh) in an isolated session
# with a throw-away HOME under the work dir. Stops only the core it started.
here=$(cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=guard.sh
. "$here/guard.sh"
staging_guard
V=${CORE_VERSION:-0.1.23}
ARCH=${CORE_ARCH:-linux-x86_64}
src="$STAGING_WORKDIR/bin/$V-$ARCH/herdr-core"
[ -f "$src" ] || staging_die "run 10-verify-integrity.sh first ($src missing)"
T="$STAGING_WORKDIR/t1-$V"
BUNDLE="$T/opt/core"
FH="$T/home"
mkdir -p "$BUNDLE" "$FH/.local/bin"
cp "$src" "$BUNDLE/herdr-core"
chmod 700 "$BUNDLE/herdr-core"
ln -sf herdr-core "$BUNDLE/hc"
# The decoy: an `hc` earlier on the login PATH, as an official Herdr install in ~/.local/bin would be.
printf '#!/bin/sh\necho DECOY-HC\n' > "$FH/.local/bin/hc"
chmod 700 "$FH/.local/bin/hc"
# What a stock profile does: put ~/.local/bin first when it exists.
printf 'PATH="$HOME/.local/bin:$PATH"\nexport PATH\n' > "$FH/.profile"
cp "$FH/.profile" "$FH/.bash_profile"
f=$(evidence_file "t1-$V")
printf 'core %s sha256 %s\n' "$V" "$(sha256sum "$BUNDLE/herdr-core" | cut -d' ' -f1)" >> "$f"

PROBE='printf "PATH=%s\n" "$PATH"; printf "HC=%s\n" "$(command -v hc)"; hc --version 2>&1 | head -n 1; printf "TOKEN=%s\n" "${OSC7577_TOKEN:+present}"; sleep 3600'

# A clean caller environment: what the Hub or desktop would pass, plus the isolated core dirs.
caller() { # caller <case> <command...>
  local c=$1
  shift
  core_env "t1-$V-$c"
  # T1_SSH_VARS=1: also pass an SSH login variable (documentation address), to show that an
  # explicit start on Linux then captures the login environment too (core@v0.1.23 platform/unix_login.rs:46-48).
  local -a extra=()
  if [ -n "${T1_SSH_VARS:-}" ]; then extra=("SSH_CONNECTION=192.0.2.1 50000 192.0.2.2 22"); fi
  env -i HOME="$FH" USER="$(id -un)" LOGNAME="$(id -un)" SHELL=/bin/bash LANG=C.UTF-8 \
    PATH="$BUNDLE:/usr/local/bin:/usr/bin:/bin" HC_SESSION="$HC_SESSION" \
    XDG_CONFIG_HOME="$XDG_CONFIG_HOME" XDG_STATE_HOME="$XDG_STATE_HOME" \
    XDG_DATA_HOME="$XDG_DATA_HOME" XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
    ${extra[@]+"${extra[@]}"} "$@"
}

core_environ_path() { # PATH of the running core of this case, from /proc
  local pid
  for pid in $(pgrep -u "$(id -u)" -f "$BUNDLE/herdr-core" || true); do
    printf 'pid %s: ' "$pid"
    tr '\0' '\n' < "/proc/$pid/environ" 2>/dev/null | grep '^PATH=' || echo '(unreadable)'
  done
}

one_case() { # one_case <case> <explicit: yes|no>
  local c=$1 explicit=$2 out addr
  printf '\n=== case %s (explicit start: %s)\n' "$c" "$explicit" >> "$f"
  if [ "$explicit" = yes ]; then
    run_logged "$f" caller "$c" "$BUNDLE/hc" server start
  fi
  out=$(caller "$c" "$BUNDLE/hc" run --bg --keep --json "$PROBE" 2>&1 || true)
  printf 'run: %s\n' "$out" >> "$f"
  addr=$(python3 -I -c 'import json,sys; print(json.loads(sys.stdin.read()).get("address",""))' <<< "$out" 2>/dev/null || true)
  sleep 3
  [ -n "$addr" ] && run_logged "$f" caller "$c" "$BUNDLE/hc" read "$addr"
  core_environ_path >> "$f"
  if [ "$c" = adapter ] && [ -n "$addr" ]; then
    # Kept recovery: stop parks the kept terminal, start brings back a shell. Probe it again.
    run_logged "$f" caller "$c" "$BUNDLE/hc" server stop
    run_logged "$f" caller "$c" "$BUNDLE/hc" server start
    sleep 3
    run_logged "$f" caller "$c" "$BUNDLE/hc" send "$addr" 'printf "AFTER-RECOVERY PATH=%s HC=%s\n" "$PATH" "$(command -v hc)"'
    sleep 2
    run_logged "$f" caller "$c" "$BUNDLE/hc" read "$addr"
  fi
  run_logged "$f" caller "$c" "$BUNDLE/hc" server stop
}

one_case implicit no
one_case explicit yes
one_case adapter yes
printf '\nEXPECTED (0.1.23, from source): implicit: PATH starts with the login PATH (%s/.local/bin first), the bundled folder last, HC=decoy. explicit and adapter: PATH exactly as given, HC=%s/hc. After recovery: same as adapter.\n' "$FH" "$BUNDLE" >> "$f"
printf 'EXPECTED (0.1.22 baseline): all cases: PATH as given, HC=%s/hc.\n' "$BUNDLE" >> "$f"
printf 'DONE: T1 %s; compare the evidence with the expected lines at its end: %s\n' "$V" "$f"
