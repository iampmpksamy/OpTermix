#!/usr/bin/env bash
# iso.sh <cmd...>: run a command with a throwaway HOME and XDG folders (inside the scratch folder),
# no display, no session bus, no ssh agent, no history, and the person's ~/.local/bin off PATH.
set -u
REALHOME=<home>
S=<scratch>
I=${ISO_DIR:-/tmp/m11fr/iso}  # short: Unix socket paths must stay under 108 bytes
mkdir -p "$I/home" "$I/config" "$I/data" "$I/state" "$I/cache" "$I/run" "$I/tmp"
chmod 700 "$I/run"
for v in $(compgen -e); do case "$v" in CLAUDE*|CODEX_*|HC_*|DBUS_SESSION_BUS_ADDRESS|DISPLAY|WAYLAND_DISPLAY|XAUTHORITY|SSH_AUTH_SOCK|GNOME_KEYRING_CONTROL) unset "$v";; esac; done
export PATH=$(printf '%s' "$PATH" | tr ':' '\n' | grep -vx -e "$REALHOME/.local/bin" -e '' | awk '!s[$0]++' | paste -sd: -)
export CARGO_HOME=${CARGO_HOME:-$REALHOME/.cargo} RUSTUP_HOME=${RUSTUP_HOME:-$REALHOME/.rustup}
export RUSTUP_TOOLCHAIN=${RUSTUP_TOOLCHAIN:-1.95.0} CARGO_INCREMENTAL=${CARGO_INCREMENTAL:-0}
export HOME=$I/home XDG_CONFIG_HOME=$I/config XDG_DATA_HOME=$I/data XDG_STATE_HOME=$I/state XDG_CACHE_HOME=$I/cache XDG_RUNTIME_DIR=$I/run TMPDIR=$I/tmp
export HISTFILE= NO_COLOR=1 CI=${CI:-} NG_CLI_ANALYTICS=false
exec "$@"
