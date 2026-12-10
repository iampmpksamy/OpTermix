#!/usr/bin/env bash
# T4 (R6): does a kept terminal bring its program back through OSC 7577, and do the proposed
# OpTermix measures keep it from doing so? Linux only. Usage: CORE_VERSION=0.1.23 40-t4-resume.sh
# Every case uses its own isolated core session under the work dir. Cases:
#   A  control: valid report, default config                 -> expected: resumed (2nd "started")
#   B  wrong token                                           -> expected: not resumed
#   C  report 61 s late                                      -> expected: not resumed
#   D  adapter layer 1: the start command unsets the token   -> expected: not resumed (token absent)
#   E  adapter layer 2: config shell = /bin/sh -c '...' wrapper, valid report from an unwrapped
#      program                                               -> expected: not resumed (no launch)
#   F  adapter layer 2: the recovered shell has no token     -> expected: TOKEN=absent after recovery
#   G  control for F, default config                         -> expected: TOKEN=present after recovery
# Optional negative control (test folder only, never a mitigation): T4_NEGATIVE_CONTROLS=1 adds
#   H  state folder mode 0755                                -> expected: "OSC 7577 resume disabled"
here=$(cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=guard.sh
. "$here/guard.sh"
staging_guard
V=${CORE_VERSION:-0.1.23}
ARCH=${CORE_ARCH:-linux-x86_64}
src="$STAGING_WORKDIR/bin/$V-$ARCH/herdr-core"
[ -f "$src" ] || staging_die "run 10-verify-integrity.sh first ($src missing)"
T="$STAGING_WORKDIR/t4-$V"
BUNDLE="$T/opt/core"
FIX="$T/fixtures"
mkdir -p "$BUNDLE" "$FIX" "$T/logs"
cp "$src" "$BUNDLE/herdr-core"
chmod 700 "$BUNDLE/herdr-core"
ln -sf herdr-core "$BUNDLE/hc"
cp "$here/osc7577-report.sh" "$FIX/osc7577-report.sh"
chmod 700 "$FIX/osc7577-report.sh"
f=$(evidence_file "t4-$V")
printf 'core %s sha256 %s\n' "$V" "$(sha256sum "$BUNDLE/herdr-core" | cut -d' ' -f1)" >> "$f"
WRAP_SHELL='["/bin/sh", "-c", "unset OSC7577_TOKEN; exec \"${SHELL:-/bin/sh}\""]'

hcx() { # hcx <case> <hc args...>: hc for the isolated core of <case>, explicit clean environment
  local c=$1
  shift
  core_env "t4-$V-$c"
  env -i HOME="$HOME" USER="$(id -un)" LOGNAME="$(id -un)" SHELL=/bin/bash LANG=C.UTF-8 \
    PATH="$BUNDLE:/usr/local/bin:/usr/bin:/bin" HC_SESSION="$HC_SESSION" \
    XDG_CONFIG_HOME="$XDG_CONFIG_HOME" XDG_STATE_HOME="$XDG_STATE_HOME" \
    XDG_DATA_HOME="$XDG_DATA_HOME" XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
    "$BUNDLE/hc" "$@"
}

state_dir() { printf '%s/cores/t4-%s-%s/state/herdr-core/staging-t4-%s-%s\n' "$STAGING_WORKDIR" "$V" "$1" "$V" "$1"; }

one_case() { # one_case <case> <config: default|wrap> <command line for hc run>
  local c=$1 cfg=$2 line=$3 out addr log="$T/logs/$1.log"
  : > "$log"
  printf '\n=== case %s (config %s)\nline: %s\n' "$c" "$cfg" "$line" >> "$f"
  core_env "t4-$V-$c"
  mkdir -p "$XDG_CONFIG_HOME/herdr-core"
  if [ "$cfg" = wrap ]; then
    printf 'shell = %s\n' "$WRAP_SHELL" > "$XDG_CONFIG_HOME/herdr-core/config.toml"
  else
    : > "$XDG_CONFIG_HOME/herdr-core/config.toml"
  fi
  run_logged "$f" hcx "$c" server start
  if [ "$c" = H ]; then
    chmod 755 "$(state_dir "$c")" # negative control on the test folder only
  fi
  out=$(hcx "$c" run --bg --keep --json "${line//@LOG@/$log}" 2>&1 || true)
  printf 'run: %s\n' "$out" >> "$f"
  addr=$(python3 -I -c 'import json,sys; print(json.loads(sys.stdin.read()).get("address",""))' <<< "$out" 2>/dev/null || true)
  sleep 3
  run_logged "$f" ls -la "$(state_dir "$c")"
  run_logged "$f" hcx "$c" server stop
  run_logged "$f" hcx "$c" server start
  sleep 5
  run_logged "$f" ls -la "$(state_dir "$c")"
  if [ -n "$addr" ]; then
    run_logged "$f" hcx "$c" send "$addr" 'printf "AFTER-RECOVERY TOKEN=%s\n" "${OSC7577_TOKEN:+present}"'
    sleep 2
    run_logged "$f" hcx "$c" read "$addr"
  fi
  run_logged "$f" cat "$log"
  local starts
  starts=$(grep -c '^started' "$log" || true)
  printf 'RESULT case %s: %s start(s) recorded (2 = resumed)\n' "$c" "$starts" | tee -a "$f"
  run_logged "$f" sh -c "tail -n 40 '$(state_dir "$c")/core.log' 2>/dev/null || true"
  run_logged "$f" hcx "$c" server stop
}

R="$FIX/osc7577-report.sh"
one_case A default "$R @LOG@ valid"
one_case B default "$R @LOG@ badtoken"
one_case C default "$R @LOG@ late"
one_case D default "unset OSC7577_TOKEN; $R @LOG@ valid"
one_case E wrap "$R @LOG@ valid"
one_case F wrap "unset OSC7577_TOKEN; $R @LOG@ none"
one_case G default "$R @LOG@ none"
if [ "${T4_NEGATIVE_CONTROLS:-}" = "1" ]; then
  one_case H default "$R @LOG@ valid"
fi
cat >> "$f" <<'EOF'

EXPECTED (0.1.23, from source): A 2 starts (resumed). B, C, D, E 1 start. F: AFTER-RECOVERY TOKEN= (empty).
G: AFTER-RECOVERY TOKEN=present. H: core.log or stderr says "OSC 7577 resume disabled", 1 start.
If A does not show 2 starts the harness is wrong: the other results are void; record and stop.
EXPECTED (0.1.22 baseline): no case resumes (0.1.22 has no OSC 7577 resume); 1 start everywhere.
EOF
printf 'DONE: T4 %s; evidence %s\n' "$V" "$f"
