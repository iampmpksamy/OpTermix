#!/usr/bin/env bash
# T6 and the rollback tests (ROLLBACK-TESTS.md RB-1): an isolated core runs 0.1.22, is upgraded to
# 0.1.23 by replacing the binary (hash-checked), then put back to 0.1.22 (hc update cannot
# downgrade). Kept terminals, ids and screens are recorded at each step with snapshot-state.sh.
# Linux only. Works only inside $STAGING_WORKDIR; stops only the core it started.
here=$(cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=guard.sh
. "$here/guard.sh"
staging_guard
ARCH=${CORE_ARCH:-linux-x86_64}
B="$STAGING_WORKDIR/bin"
T="$STAGING_WORKDIR/rollback"
export BUNDLE="$T/opt/core"
mkdir -p "$BUNDLE"
f=$(evidence_file rollback)
NAME=rollback

want_22=b8a6ed378e1c8be04452aa23cf12ddec87f1479627d6b4f9ed7ab65abe8f619f
want_23=10efdba04b80f46be9c13a68fc28f9293084456f778f60c49f1ed0e4e6eedbee
[ "$ARCH" = linux-x86_64 ] || { want_23=87417ce9148f3d6fe9e9da0db11e8f43281d5b4e7ec499cb23a940b16d203054; want_22=""; }

install_core() { # install_core <version> <sha256>: replace the binary in BUNDLE, check its hash
  cp "$B/$1-$ARCH/herdr-core" "$BUNDLE/herdr-core.new"
  local got
  got=$(sha256sum "$BUNDLE/herdr-core.new" | cut -d' ' -f1)
  if [ -n "$2" ] && [ "$got" != "$2" ]; then printf 'STOP: %s hash %s\n' "$1" "$got" | tee -a "$f"; exit 1; fi
  chmod 700 "$BUNDLE/herdr-core.new"
  mv -f "$BUNDLE/herdr-core.new" "$BUNDLE/herdr-core"
  ln -sf herdr-core "$BUNDLE/hc"
  printf 'installed %s sha256 %s\n' "$1" "$got" | tee -a "$f"
}
hcx() {
  core_env "$NAME"
  env -i HOME="$HOME" USER="$(id -un)" LOGNAME="$(id -un)" SHELL=/bin/bash LANG=C.UTF-8 \
    PATH="$BUNDLE:/usr/local/bin:/usr/bin:/bin" HC_SESSION="$HC_SESSION" \
    XDG_CONFIG_HOME="$XDG_CONFIG_HOME" XDG_STATE_HOME="$XDG_STATE_HOME" \
    XDG_DATA_HOME="$XDG_DATA_HOME" XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" "$BUNDLE/hc" "$@"
}
snap() { run_logged "$f" "$here/snapshot-state.sh" "$1" "$NAME"; }

[ -n "$want_22" ] || staging_die "0.1.22 is pinned for linux-x86_64 only"
core_env "$NAME"
mkdir -p "$XDG_CONFIG_HOME/herdr-core"
printf 'restore_screen = true\n' > "$XDG_CONFIG_HOME/herdr-core/config.toml"
install_core 0.1.22 "$want_22"
run_logged "$f" hcx server start
# Known screen text in three kept terminals; one with a long history.
for i in 1 2 3; do
  run_logged "$f" hcx run --bg --keep --json "printf 'RB-MARK-$i %s\n' \"\$(date -u +%FT%TZ)\"; seq 1 2000; exec sleep 100000"
done
sleep 3
run_logged "$f" hcx ls --json
snap before-upgrade
run_logged "$f" hcx server stop
install_core 0.1.23 "$want_23"
run_logged "$f" hcx server start
sleep 5
run_logged "$f" hcx ls --json
snap after-upgrade
run_logged "$f" hcx server stop
install_core 0.1.22 "$want_22"
run_logged "$f" hcx server start
sleep 5
run_logged "$f" hcx ls --json
snap after-rollback
run_logged "$f" hcx --version
run_logged "$f" hcx server stop
cat >> "$f" <<'EOF'

EXPECTED: the three terminal ids are the same in all three listings; after the upgrade and after the
rollback each kept terminal is back (a shell, since "server stop" parks the programs), with the
RB-MARK screen text above it (restore_screen = true is set for this test); 0.1.22 starts on state written by 0.1.23 (no parse
error in core.log); any resume-* launch records left by 0.1.23 are listed in the after-rollback
snapshot for cleanup. A failure here blocks adoption of 0.1.23 (no safe way back).
EOF
printf 'DONE: rollback; evidence %s\n' "$f"
