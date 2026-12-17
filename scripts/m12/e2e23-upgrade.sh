#!/usr/bin/env bash
# OpTermix M12 E2E-23 (#232), Linux: upgrade from the latest published release to this tree without
# destructive configuration changes (docs/milestones/M12/E2E-23-24-PLAN.md section 3). A throwaway
# sandbox under .tools/m12/e2e23; nothing is installed on this computer and nothing needs root.
#
#   scripts/m12/e2e23-upgrade.sh fetch   the previous release's deb into .tools/m12/e2e23/rel, checked
#                                        against its SHA256SUMS.txt (E23_OLD_TAG, default: the latest release)
#   scripts/m12/e2e23-upgrade.sh run     the upgrade run; records into $E23_EVID (default .tools/m12/e2e23/out)
#   scripts/m12/e2e23-upgrade.sh clean   stop every sandbox process and remove the sandbox folder
#
# The new side is the test build of `scripts/m09/upgrade.sh build` (S8_VERSION, e.g. 0.15.0-dev) in
# .tools/m09/s8/new: its deb and its Hub. Run `build` and `run` through scripts/heavy.sh on this host.
#
# The sandbox reuses the M09 S8 design (scripts/m09/upgrade.sh): one device "u" with a throwaway HOME,
# XDG folders, runtime folder and core session, a stub systemctl, a private session bus with a
# throwaway gnome-keyring, the package replayed without root (dpkg-deb -x into the device root, shown
# as /opt by bwrap), the window on a private Xvfb, the Hub (this tree) as a plain process on 127.0.0.1.
# A decoy `hc` is first on the device's PATH (T1).
#
# Steps: the previous release is unpacked, its connector paired (Secret Service key store, autostart
# on), its window opened (it starts the core and the connector), settings written, then the window is
# closed; a kept terminal prints 2,000 marker lines and keeps ticking; every file below the config,
# data and state folders is hashed. Then the new package replaces the old one under the running core
# and connector, the new window opens, and the checks run:
#   config  every file is byte-identical, unless docs/evidence/m12/e2e23/allowed-changes.json names it
#   T3      the kept terminal has the same address and pid, the same 2,000 lines, and still ticks
#   conn    the old daemon runs on after the package upgrade (the deb restarts nothing); the new
#           window starts the new connector, online on the same Hub as the same device without pairing
#           again; its Secret Service items are unchanged
#   T1      after the next log-in (everything stopped, then the autostart command), the core the new
#           connector starts has the bundled core first on its PATH, and a new terminal finds the
#           bundled hc (not the decoy), the pinned core. The core the old connector started runs on
#           across the upgrade with the PATH it was given: recorded as an observation (INFO).
#   partC   (E2E-24 part C) the previous deb reinstalled over this one, then a log-in: the previous
#           connector is online on the same Hub, devices and secrets unchanged, the kept terminal listed.
# Options: E23_KEEP=1 keeps the sandbox (then `clean`), E23_PORT (47960-47979), E23_DISPLAY (default
# 196), E23_MIN_FREE_MB (default 10240), E23_NODE.
#
# Never touched: ~/.bash_history, ~/.config/optermix, the person's keyring, /run/user/<uid>/herdr-core,
# /opt/optermix, the live Hub container and its data, the person's systemd user manager.
set -euo pipefail
export HISTFILE=
SELF=$(realpath -e "${BASH_SOURCE[0]}")
ROOT=$(cd "$(dirname "$SELF")/../.." && pwd -P)
BASE=$ROOT/.tools/m12/e2e23
SB=$BASE/sb
REL=$BASE/rel
NEW=$ROOT/.tools/m09/s8/new
EVID=${E23_EVID:-$BASE/out}
ALLOWED=$ROOT/docs/evidence/m12/e2e23/allowed-changes.json
VCORE=$ROOT/.tools/vendor-core-linux/0.1.22/herdr-core
CORE_BIN_SHA=b8a6ed378e1c8be04452aa23cf12ddec87f1479627d6b4f9ed7ab65abe8f619f
NEUTRAL_SHELL=$ROOT/scripts/m08/neutral-shell.sh
KEY_APP=herdr-rea-connector  # name-check: keep (the connector's Secret Service attribute, kept since 0.8.0)
PORT=${E23_PORT:-47961}
DISPLAY_NUM=${E23_DISPLAY:-196}
NODE=${E23_NODE:-$(command -v node || true)}
MARK=e23
BUS_FILE=$SB/kr/bus

die() { echo "e2e23-upgrade: $*" >&2; exit 3; }
[[ $PORT =~ ^479[67][0-9]$ ]] || die "E23_PORT must be 47960-47979"
[[ $DISPLAY_NUM =~ ^[0-9]{2,3}$ ]] || die "E23_DISPLAY must be a number"

# ---- fetch ------------------------------------------------------------------------------------------
cmd_fetch() {
  local tag=${E23_OLD_TAG:-}
  [[ -n $tag ]] || tag=$(gh release view --repo iampmpksamy/OpTermix --json tagName -q .tagName)
  [[ $tag =~ ^v0\.[0-9]+\.[0-9]+$ ]] || die "bad release tag $tag"
  rm -rf "$REL"; mkdir -p "$REL"
  gh release download "$tag" --repo iampmpksamy/OpTermix --dir "$REL" --pattern "optermix_${tag#v}_amd64.deb" --pattern SHA256SUMS.txt
  ( cd "$REL" && sha256sum -c --ignore-missing SHA256SUMS.txt )
  printf '%s\n' "$tag" > "$REL/tag"
}

# ---- the sandbox (as scripts/m09/upgrade.sh) ----------------------------------------------------------
guard_sb() {
  local real; real=$(realpath -m "$1")
  [[ $real == "$SB" || $real == "$SB"/* ]] || die "refusing a path outside the sandbox: $1"
  [[ ! -L $SB ]] || die "the sandbox folder is a link"
}
session_of() { local s="$MARK-$1"; [[ $s =~ ^e23-[a-z0-9]{1,4}$ ]] || die "bad session $s"; printf '%s' "$s"; }
dev_dir() { printf '%s/%s' "$SB" "$1"; }
dev_init() {
  local D; D=$(dev_dir "$1"); guard_sb "$D"
  mkdir -p "$D"/home/.config "$D"/data "$D"/state "$D"/cache "$D"/stub "$D"/decoy
  chmod 700 "$D"
  printf '#!/bin/sh\nprintf "%%s\\n" "$*" >> %q/systemctl.calls\nexit 0\n' "$D" > "$D/stub/systemctl"
  printf '#!/bin/sh\necho "DECOY-HC $*"\nexit 0\n' > "$D/decoy/hc"
  chmod 755 "$D/stub/systemctl" "$D/decoy/hc"
  local s; s=$(session_of "$1")
  (( ${#D} + 12 + ${#s} + 24 <= 107 )) || die "socket path too long for $D"
}
dev_env() {  # the decoy hc first on PATH (T1); never the person's HOME, bus, keyring, runtime folder or core
  local dev=$1 D; D=$(dev_dir "$dev")
  printf '%s\0' PATH="$D/decoy:$D/stub:/usr/local/bin:/usr/bin:/bin" HOME="$D/home" XDG_CONFIG_HOME="$D/home/.config" \
    XDG_DATA_HOME="$D/data" XDG_STATE_HOME="$D/state" XDG_CACHE_HOME="$D/cache" XDG_RUNTIME_DIR="$D" \
    HC_SESSION="$(session_of "$dev")" HISTFILE= SHELL="$NEUTRAL_SHELL" LANG=C.UTF-8 TERM=xterm-256color \
    DBUS_SESSION_BUS_ADDRESS="$(cat "$BUS_FILE")" E23_SANDBOX="$SB" USER="${USER:-e23}"
}
on() { local dev=$1; shift; local -a e; mapfile -d '' e < <(dev_env "$dev"); env -i "${e[@]}" "$@"; }
inroot() {  # the device's package root shown as /opt (bwrap), marker checked
  local dev=$1 D; shift; D=$(dev_dir "$dev"); local -a e; mapfile -d '' e < <(dev_env "$dev")
  [[ -e $D/root/opt/.$MARK-root ]] || die "no package root for $dev"
  env -i "${e[@]}" bwrap --dev-bind / / --bind "$D/root/opt" /opt -- /bin/sh -c 'test -e /opt/.e23-root || exit 97; exec "$@"' sh "$@"
}
hcd() { on "$1" "$VCORE" "${@:2}"; }
hub() { S8_HUB="http://127.0.0.1:$PORT" S8_OWNER="$SB/owner.json" "$NODE" "$ROOT/scripts/m09/s8-hub.mjs" "$@"; }
jq_() { python3 -I -c 'import json,sys
v=json.loads(sys.stdin.read().strip().splitlines()[-1] or "null")
for k in sys.argv[1].split("."):
    if k == "": continue
    v = v[int(k)] if isinstance(v, list) else (v or {}).get(k)
print("" if v is None else (json.dumps(v) if isinstance(v,(dict,list,bool)) else v))' "$1"; }
REC=$SB/records.jsonl
rec() {  # rec <part> <check> <0|1|true|false> <detail>
  local ok=$3; [[ $ok == 0 || $ok == true ]] && ok=true || ok=false
  python3 -I -c 'import json,sys; print(json.dumps({"part": sys.argv[1], "check": sys.argv[2], "result": "PASS" if sys.argv[3]=="true" else "FAIL", "detail": sys.argv[4][:900]}))' \
    "$1" "$2" "$ok" "$4" >> "$REC"
  printf '%s  [%s] %s\n' "$([[ $ok == true ]] && echo PASS || echo FAIL)" "$1" "$2" >&2
}
obs() {  # obs <part> <what> <detail>: an observation, recorded as INFO (neither pass nor fail)
  python3 -I -c 'import json,sys; print(json.dumps({"part": sys.argv[1], "check": sys.argv[2], "result": "INFO", "detail": sys.argv[3][:900]}))' "$1" "$2" "$3" >> "$REC"
  printf 'INFO  [%s] %s\n' "$1" "$2" >&2
}
core_server() { local q; for q in $(dev_procs u); do [[ $(tr '\0' ' ' < /proc/$q/cmdline 2>/dev/null) =~ /(hc|herdr-core)\ serve ]] && echo "$q"; done | head -1; }
is() { "$@" >/dev/null 2>&1 && echo 0 || echo 1; }
note() { printf '%s %s\n' "$(date +%T)" "$*" >&2; }
red() { sed -e "s#$SB#<sb>#g" -e "s#$ROOT#<repo>#g"; }
pkg_files() { dpkg-deb --fsys-tarfile "$1" | tar -t | sed 's#^\./#/#' | grep -v '/$' || true; }
pkg_install() { local D; D=$(dev_dir "$1"); mkdir -p "$D/root/opt"; touch "$D/root/opt/.$MARK-root"; dpkg-deb -x "$2" "$D/root"; }
pkg_remove() {
  local D f; D=$(dev_dir "$1")
  while IFS= read -r f; do [[ -n $f ]] && rm -f "$D/root$f"; done < <(pkg_files "$2")
  find "$D/root/opt" "$D/root/usr" -depth -type d -empty ! -path "$D/root/opt" -delete 2>/dev/null || true
}
procs() {
  local mine=" $$ $BASHPID " p q
  p=$$; while [[ $p =~ ^[0-9]+$ ]] && (( p > 1 )); do mine+="$p "; p=$(awk '/^PPid:/{print $2}' /proc/$p/status 2>/dev/null || echo 0); done
  for q in $(env -i PATH=/usr/bin:/bin grep -lzxF "E23_SANDBOX=$SB" /proc/[0-9]*/environ 2>/dev/null | cut -d/ -f3); do
    [[ $mine == *" $q "* ]] && continue
    [[ -r /proc/$q/cmdline ]] && echo "$q"
  done; true
}
dev_procs() { env -i PATH=/usr/bin:/bin grep -lzxF "XDG_RUNTIME_DIR=$(dev_dir "$1")" /proc/[0-9]*/environ 2>/dev/null | cut -d/ -f3 | while read -r q; do [[ $q != "$$" && $q != "$BASHPID" ]] && echo "$q"; done; true; }
exe_of() { readlink "/proc/$1/exe" 2>/dev/null || true; }
env_of() { tr '\0' '\n' < "/proc/$1/environ" 2>/dev/null | sed -n "s/^$2=//p"; }
kill_pids() { local p; (( $# )) || return 0; kill -TERM "$@" 2>/dev/null || true; for _ in $(seq 30); do local alive=0; for p in "$@"; do kill -0 "$p" 2>/dev/null && alive=1; done; (( alive )) || return 0; sleep 0.1; done; kill -KILL "$@" 2>/dev/null || true; }
status_of() { "$@" --json status 2>/dev/null | tail -n1; }
wait_state() {
  local secs=$1 want=$2 st=; shift 2
  for _ in $(seq $((secs * 4))); do st=$("$@" --json status 2>/dev/null | tail -n1 | jq_ state); [[ $st == "$want" ]] && break; sleep 0.25; done
  printf '%s' "$st"
}
secrets() {  # every Secret Service item of the connector; the secret only as a hash kept in the sandbox
  on u stdbuf -o0 -e0 secret-tool search --all --unlock application "$KEY_APP" 2>&1 | python3 -I -c '
import hashlib, json, sys
items, cur = [], None
for line in sys.stdin.buffer.read().decode("utf-8", "surrogateescape").splitlines():
    if line.startswith("["):
        cur = {"attrs": {}}; items.append(cur); continue
    if cur is None or " = " not in line: continue
    k, v = line.split(" = ", 1)
    if k == "secret": cur["secret_sha"] = hashlib.sha256(v.encode("utf-8", "surrogateescape")).hexdigest()
    elif k.startswith("attribute."): cur["attrs"][k[10:]] = v
    else: cur[k] = v
items.sort(key=lambda i: sorted(i["attrs"].items()))
json.dump(items, open(sys.argv[1], "w"), indent=1)' "$1"
}
snapshot() {  # snapshot <out.json>: SHA-256 of every file below the device's config, data and state folders
  python3 -I - "$(dev_dir u)" "$1" <<'PY'
import hashlib, json, os, stat, sys
d, out = sys.argv[1:]
files = {}
for top in ("home/.config", "data", "state"):
    for dp, dns, fns in os.walk(os.path.join(d, top)):
        for f in fns:
            p = os.path.join(dp, f); st = os.lstat(p); rel = os.path.relpath(p, d)
            if stat.S_ISLNK(st.st_mode): files[rel] = "link:" + os.readlink(p)
            elif stat.S_ISREG(st.st_mode): files[rel] = hashlib.sha256(open(p, "rb").read()).hexdigest()
json.dump(files, open(out, "w"), indent=1, sort_keys=True)
PY
}

# ---- the window, the Hub, the kept terminal ------------------------------------------------------------
xvfb_start() {
  [[ ! -e /tmp/.X11-unix/X$DISPLAY_NUM ]] || die "display :$DISPLAY_NUM in use"
  env -i PATH=/usr/bin:/bin E23_SANDBOX="$SB" HOME="$SB/u/home" setsid Xvfb ":$DISPLAY_NUM" -screen 0 1280x800x24 -nolisten tcp -noreset > "$SB/xvfb.log" 2>&1 < /dev/null &
  echo $! > "$SB/xvfb.pid"
  for _ in $(seq 50); do [[ -e /tmp/.X11-unix/X$DISPLAY_NUM ]] && return 0; sleep 0.1; done
  die "Xvfb did not start"
}
window_open() {  # window_open <label>: a bare launch, as the menu entry does; prints the window's pid
  local D; D=$(dev_dir u)
  inroot u /bin/sh -c 'exec setsid env DISPLAY=:'"$DISPLAY_NUM"' GDK_BACKEND=x11 /opt/optermix/optermix < /dev/null > "$0/window-$1.log" 2>&1 &' "$D" "$1"
  local w=""; for _ in $(seq 120); do
    w=$(for q in $(dev_procs u); do [[ $(exe_of "$q") =~ ^/opt/optermix/optermix(-desktop)?$ ]] && echo "$q"; done | head -1)
    [[ -n $w ]] && break; sleep 0.25
  done
  printf '%s' "$w"
}
core_up() { hcd u server status --json 2>/dev/null | tail -n1 | python3 -I -c 'import json,sys; v=json.loads(sys.stdin.read() or "{}"); sys.exit(0 if v.get("core") else 1)'; }
hub_start() {
  mkdir -p "$SB/hub/data" "$SB/hub/ws" "$SB/hub/web"; chmod 700 "$SB/hub" "$SB/hub/data"
  printf '<!doctype html><title>e2e23</title>\n' > "$SB/hub/web/index.html"
  local -a e; mapfile -d '' e < <(dev_env hub)
  env -i "${e[@]}" REA_GW_BIND="127.0.0.1:$PORT" REA_GW_DATA="$SB/hub/data" REA_GW_HC="$VCORE" REA_GW_CORE_SESSION="$(session_of hub)" \
    REA_GW_ROOTS="$SB/hub/ws" REA_GW_COOKIE_SECURE=0 REA_GW_WEB="$SB/hub/web" REA_HUB_CONNECTORS=1 REA_HUB_NAME="E2E-23 Hub" REA_GW_LOG=info \
    setsid "$NEW/optermix-hub" >> "$SB/hub/hub.log" 2>&1 < /dev/null &
  echo $! > "$SB/hub/pid"
  for _ in $(seq 100); do curl -fsS "http://127.0.0.1:$PORT/api/v1/health" >/dev/null 2>&1 && return 0; sleep 0.1; done
  die "the Hub did not answer /api/v1/health"
}
markers() {  # markers <address>: {"lines": n, "sha256": ..., "tick": max} of the kept terminal's screen and history
  hcd u read "$1" --lines 20000 2>/dev/null | python3 -I -c 'import hashlib, json, re, sys
lines = [l.rstrip() for l in sys.stdin.read().splitlines()]
m = [l for l in lines if re.fullmatch(r"E23MARK-\d+", l)]
t = [int(l[5:]) for l in lines if re.fullmatch(r"TICK-\d+", l)]
print(json.dumps({"lines": len(m), "first": m[0] if m else None, "last": m[-1] if m else None, "sha256": hashlib.sha256("\n".join(m).encode()).hexdigest(), "tick": max(t or [0])}))'
}
ps_dev() {  # ps_dev <label>: the device's processes (pid, parent, program, arguments, first PATH entry) into debug.txt
  { echo "== $1"; local q; for q in $(dev_procs u); do
      printf '%s ppid=%s exe=%s path0=%s cmd=%s\n' "$q" "$(awk '/^PPid:/{print $2}' /proc/$q/status 2>/dev/null)" "$(exe_of "$q")" \
        "$(env_of "$q" PATH | cut -d: -f1)" "$(tr '\0' ' ' < /proc/$q/cmdline 2>/dev/null | cut -c1-160)"
    done; } 2>/dev/null | red >> "$SB/debug.txt"
}
term_get() { hcd u get --json "$1" 2>/dev/null | tail -n1; }

# ---- the run ----------------------------------------------------------------------------------------------
cmd_run() {
  cd "$ROOT"
  local min=${E23_MIN_FREE_MB:-10240}
  [[ $min =~ ^[0-9]+$ ]] || die "E23_MIN_FREE_MB must be a number"
  (( $(df -Pm / | awk 'NR==2{print $4}') >= min )) || die "less than $min MB free on /: stopping"
  [[ ! -e $SB ]] || die "$SB exists: run 'scripts/m12/e2e23-upgrade.sh clean' first"
  ( cd "$REL" && sha256sum -c --ignore-missing SHA256SUMS.txt >/dev/null ) || die "no previous release in $REL (fetch first)"
  local old_deb new_deb; old_deb=$(ls "$REL"/optermix_*_amd64.deb | head -1); new_deb=$(ls "$NEW"/optermix_*_amd64.deb 2>/dev/null | head -1)
  [[ -f $new_deb && -x $NEW/optermix-hub ]] || die "no test build in $NEW: run scripts/m09/upgrade.sh build"
  [[ -f $ALLOWED ]] || die "no $ALLOWED"
  echo "$CORE_BIN_SHA  $VCORE" | sha256sum -c --quiet || die "the vendored core is not the pinned 0.1.22"
  for c in bwrap dbus-run-session gnome-keyring-daemon secret-tool Xvfb curl dpkg-deb; do command -v $c >/dev/null || die "$c is required"; done
  [[ -n $NODE && -x $NODE ]] || die "node is required (full path)"
  mkdir -p "$SB/kr/home" "$EVID"; chmod 700 "$SB" "$SB/kr"
  [[ -f "$ROOT/scripts/m08-sandbox.sh" ]] && bash "$ROOT/scripts/m08-sandbox.sh" snapshot > "$SB/host-before.json"
  date -Is > "$SB/started"
  cat > "$SB/kr/dbus.conf" <<CONF
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
  <type>session</type>
  <keep_umask/>
  <listen>unix:dir=$SB/kr</listen>
  <auth>EXTERNAL</auth>
  <policy context="default"><allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/></policy>
</busconfig>
CONF
  local rc=0
  env -i PATH=/usr/bin:/bin HOME="$SB/kr/home" XDG_RUNTIME_DIR="$SB/kr" XDG_DATA_HOME="$SB/kr/data" HISTFILE= E23_SANDBOX="$SB" \
    E23_PORT="$PORT" E23_DISPLAY="$DISPLAY_NUM" E23_EVID="$EVID" E23_NODE="$NODE" OLD_DEB="$old_deb" NEW_DEB="$new_deb" LANG=C.UTF-8 USER="${USER:-e23}" \
    dbus-run-session --config-file="$SB/kr/dbus.conf" -- bash "$SELF" __inner || rc=$?
  cmd_clean_procs
  [[ -f $SB/host-before.json ]] && bash "$ROOT/scripts/m08-sandbox.sh" snapshot > "$SB/host-after.json"
  finish "$rc" "$old_deb" "$new_deb"
}

keyring_start() {
  printf '%s' "$DBUS_SESSION_BUS_ADDRESS" > "$BUS_FILE"
  [[ $DBUS_SESSION_BUS_ADDRESS == *"path=$SB/kr/"* ]] || die "not on the sandbox bus"
  mkdir -p "$SB/kr/data/keyrings"
  printf '%s' e23-keyring | gnome-keyring-daemon --foreground --unlock --components=secrets > "$SB/kr/keyring.env" 2> "$SB/kr/keyring.log" &
  echo $! > "$SB/kr/pid"
  for _ in $(seq 100); do
    dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.NameHasOwner string:org.freedesktop.secrets 2>/dev/null | grep -q 'boolean true' && return 0
    sleep 0.05
  done
  die "the sandbox gnome-keyring did not take org.freedesktop.secrets"
}

declare -a C
cmd_inner() {
  set +e -uo pipefail
  : > "$REC"
  trap 'note "inner ends"; teardown; cmd_clean_procs' EXIT
  keyring_start
  local D; D=$(dev_dir u); local CFG=$D/home/.config/optermix
  local old_v new_v; old_v=$(dpkg-deb -f "$OLD_DEB" Version); new_v=$(dpkg-deb -f "$NEW_DEB" Version)
  rec setup "the previous release's deb matches its SHA256SUMS.txt" 0 "$(basename "$OLD_DEB") -> $(basename "$NEW_DEB")"

  hub_start
  local setup; setup=$(hub setup "$SB/hub/data/setup-token")
  local hub_before; hub_before=$(hub hub)
  rec setup "Hub (this tree) up: owner, step-up, desktop connections on" "$(is test "$(jq_ ok <<<"$setup")" = true)" "$setup"

  # 1. The previous release: unpacked, paired, autostart on.
  dev_init u; pkg_install u "$OLD_DEB"; C=(inroot u /opt/optermix/optermix-connector)
  local v; v=$("${C[@]}" --json version | tail -n1)
  rec setup "u: the $old_v deb unpacked; its connector answers $old_v" "$(is test "$(jq_ connector_version <<<"$v")" = "$old_v")" "$v"
  rec T1 "u: the decoy hc is first on the device's PATH" "$(is test "$(on u sh -c 'command -v hc')" = "$D/decoy/hc")" "$(on u sh -c 'command -v hc; hc --version' 2>&1 | red)"
  local code out req ap
  code=$(hub window | jq_ code)
  out=$("${C[@]}" --json pair --hub "http://127.0.0.1:$PORT" --code "$code" --name "E2E-23 desk" --allow-insecure-loopback 2>&1 | tail -n1)
  req=$(jq_ request_id <<<"$out"); ap=$(hub approve "$req")
  local mach dev_id; mach=$(jq_ machine_id <<<"$ap"); dev_id=$(jq_ device_id <<<"$ap")
  local st; st=$(wait_state 30 online "${C[@]}")
  hub review "$mach" > /dev/null
  rec conn "u: the $old_v connector pairs (Secret Service), is approved and online" "$(is test "$st" = online -a -n "$dev_id")" "state $st; key store $(jq_ key_store <<<"$(status_of "${C[@]}")")"
  "${C[@]}" --json autostart enable > /dev/null 2>&1

  # 2. Settings the person wrote (the desktop's files and a mod), then the old window.
  mkdir -p "$CFG/layouts" "$CFG/mods/e23-note"
  printf '{\n  "theme": "graphite",\n  "font_size": 15,\n  "e23_marker": "kept"\n}\n' > "$CFG/settings.json"
  printf '{\n  "global": {\n    "ctrl-alt-2": "space.select:2"\n  }\n}\n' > "$CFG/keys.json"
  printf '{"name":"E23 layout","panes":[{"split":"h","size":0.5}]}\n' > "$CFG/layouts/e23.json"
  printf 'export default function main(herdr) { /* e2e23 fixture mod */ }\n' > "$CFG/mods/e23-note/main.js"
  xvfb_start
  local w_old; w_old=$(window_open old)
  local how=window; for _ in $(seq 120); do core_up && break; sleep 0.25; done
  if ! core_up; then
    # The window starts the core on first use only: start it as the window would, with the window's PATH.
    how="the window's environment"
    on u env PATH="$(env_of "$w_old" PATH)" bwrap --dev-bind / / --bind "$D/root/opt" /opt -- /opt/optermix/core/hc server start --json > /dev/null 2>&1
  fi
  ps_dev "old window open, core up ($how)"
  local core_pid; core_pid=$(core_server)
  rec setup "u: the $old_v window opens (pid ${w_old:-none}); the core server runs from /opt/optermix/core (pid ${core_pid:-none})" "$(is test -n "$w_old" -a -n "$core_pid" -a "$(exe_of "$core_pid")" = /opt/optermix/core/hc)" \
    "$(exe_of "$core_pid") $(tr '\0' ' ' < /proc/$core_pid/cmdline 2>/dev/null)"
  # The $old_v connector started the core at pairing (hc connect), with the PATH it was given.
  obs T1 "the core the $old_v connector started has '$(env_of "$core_pid" PATH | cut -d: -f1 | red)' first on its PATH (it runs on across the upgrade)" "$(env_of "$core_pid" PATH | red)"
  st=$(wait_state 30 online "${C[@]}")

  # 3. The kept terminal (T3), in the core the window started; it keeps the core running after the window closes.
  local t3; t3=$(hcd u run --bg --keep --json --name e23mark --cwd "$D/home" -- sh -c 'i=0; while [ $i -lt 2000 ]; do i=$((i+1)); echo E23MARK-$i; done; i=0; while :; do i=$((i+1)); echo TICK-$i; sleep 2; done' | tail -n1)
  local addr; addr=$(jq_ address <<<"$t3")
  ps_dev "kept terminal started"
  sleep 3; kill_pids "$w_old"; sleep 2
  ps_dev "old window closed"
  rec setup "u: the old window closed; the core server (pid $core_pid) and the connector keep running" "$(is test -n "$core_pid" -a -e "/proc/$core_pid" -a "$st" = online)" "state $st"
  local before_t before_m; before_t=$(term_get "$addr"); before_m=$(markers "$addr")
  rec T3 "the kept terminal printed 2,000 marker lines and ticks" "$(is test "$(jq_ lines <<<"$before_m")" = 2000 -a "$(jq_ tick <<<"$before_m")" -ge 1)" "$addr $before_m"

  # 4. Before: every file, the Secret Service items, the Hub's devices.
  snapshot "$SB/files.before.json"; secrets "$SB/secrets.before.json"
  local devs_before; devs_before=$(hub devices)
  local old_daemon; old_daemon=$(jq_ pid <<<"$(status_of "${C[@]}")")

  # 5. The upgrade (apt install of the new deb), under the running core and connector; the new window.
  pkg_remove u "$OLD_DEB"; pkg_install u "$NEW_DEB"
  v=$("${C[@]}" --json version | tail -n1)
  rec setup "u: the $new_v deb replaced the $old_v deb" "$(is test "$(jq_ connector_version <<<"$v")" = "$new_v")" "$v"
  # The deb has no maintainer scripts: the old daemon keeps running until it is restarted (log-in, reboot).
  local st_after_pkg; st_after_pkg=$(status_of "${C[@]}")
  rec conn "after the package upgrade the $old_v daemon is still online (pid $old_daemon; the deb restarts nothing)" "$(is test "$(jq_ state <<<"$st_after_pkg")" = online -a "$(jq_ pid <<<"$st_after_pkg")" = "$old_daemon")" "$st_after_pkg"
  # As after a log-in: no daemon yet; the new window starts the new connector (ensure-running).
  "${C[@]}" --json stop > /dev/null 2>&1
  local w_new; w_new=$(window_open new)
  local wc; wc=$(hub wait-conn "$mach" "$new_v" 60000)
  rec conn "the $new_v window (pid ${w_new:-none}) starts the $new_v connector; online on the same Hub as the same machine, not paired again" \
    "$(is test -n "$w_new" -a "$(jq_ ok <<<"$wc")" = true)" "$wc"
  local npid; npid=$(jq_ pid <<<"$(status_of "${C[@]}")"); local npath; npath=$(env_of "$npid" PATH)
  rec T1 "the $new_v window puts the bundled core first on the PATH of what it starts (its connector, pid ${npid:-none})" "$(is test "${npath%%:*}" = /opt/optermix/core)" "$(red <<<"$npath")"

  # T3: the same terminal, the same lines, still ticking.
  sleep 5
  local after_t after_m; after_t=$(term_get "$addr"); after_m=$(markers "$addr")
  rec T3 "the kept terminal survives the upgrade: same address and pid" \
    "$(is python3 -I -c 'import json,sys; a,b=json.loads(sys.argv[1]),json.loads(sys.argv[2]); assert a["pid"]==b["pid"] and a.get("address")==b.get("address")' "$before_t" "$after_t")" "before $(head -c 200 <<<"$before_t"); after $(head -c 200 <<<"$after_t")"
  rec T3 "its 2,000 marker lines are unchanged and new output still arrives" \
    "$(is test "$(jq_ sha256 <<<"$before_m")" = "$(jq_ sha256 <<<"$after_m")" -a "$(jq_ lines <<<"$after_m")" = 2000 -a "$(jq_ tick <<<"$after_m")" -gt "$(jq_ tick <<<"$before_m")")" "before $before_m; after $after_m"

  ps_dev "after the upgrade, new window open"
  local bundled; bundled=$(sha256sum "$D/root/opt/optermix/core/herdr-core" | cut -c1-64)
  rec T1 "the bundled core of the $new_v package is the pinned binary" "$(is test "$bundled" = "$CORE_BIN_SHA")" "$bundled"

  local devs_after; devs_after=$(hub devices)
  rec conn "the Hub lists the same devices (no new pairing)" \
    "$(is python3 -I -c 'import json,sys; f=lambda s: sorted(d["device_id"] for d in json.loads(s)); assert f(sys.argv[1])==f(sys.argv[2])' "$devs_before" "$devs_after")" "$(head -c 300 <<<"$devs_after")"
  secrets "$SB/secrets.after.json"
  rec conn "the connector's Secret Service items are unchanged (attributes, labels, times, secrets)" \
    "$(is python3 -I -c 'import json,sys; a,b=(json.load(open(p)) for p in sys.argv[1:]); assert a and a==b' "$SB/secrets.before.json" "$SB/secrets.after.json")" \
    "$(python3 -I -c 'import json,sys; print(json.dumps([i["attrs"].get("slot") for i in json.load(open(sys.argv[1]))]))' "$SB/secrets.after.json")"
  local hub_after; hub_after=$(hub hub)
  rec conn "the Hub's identity is unchanged" "$(is test "$(jq_ hub_id <<<"$hub_before")" = "$(jq_ hub_id <<<"$hub_after")")" "hub_id $(jq_ hub_id <<<"$hub_after")"

  # T1 after the next log-in: everything stops (the window, the connector, the core: kept terminals
  # are parked), then the autostart entry's command starts the new connector, which starts the core.
  [[ -n $w_new ]] && kill_pids "$w_new"; w_new=""
  "${C[@]}" --json stop > /dev/null 2>&1
  hcd u server stop --json > /dev/null 2>&1
  local gone=1; for _ in $(seq 40); do [[ -z $(core_server) ]] && { gone=0; break; }; sleep 0.25; done
  "${C[@]}" --json ensure-running > "$SB/ensure.json" 2>&1
  for _ in $(seq 120); do [[ -n $(core_server) ]] && break; sleep 0.25; done
  wc=$(hub wait-conn "$mach" "$new_v" 30000)
  local core2; core2=$(core_server); local c2path; c2path=$(env_of "$core2" PATH)
  ps_dev "after the log-in restart"
  rec T1 "after a log-in the $new_v connector starts the core (pid ${core2:-none}) with the bundled core first on its PATH, the decoy after it" \
    "$(is test "$gone" = 0 -a -n "$core2" -a "${c2path%%:*}" = /opt/optermix/core -a "$(jq_ ok <<<"$wc")" = true)" "$(red <<<"$c2path"); hub: $wc"
  local t1; t1=$(hcd u run --bg --json --name e23t1 -- sh -c 'echo "HC=$(command -v hc)"; hc --version; echo T1-END; sleep 600' | tail -n1)
  sleep 2
  local t1out; t1out=$(hcd u read "$(jq_ address <<<"$t1")" --lines 50 2>/dev/null)
  rec T1 "a new terminal of that core finds the bundled hc (/opt/optermix/core/hc), not the decoy, and it is core 0.1.22" \
    "$(is python3 -I -c 'import sys; o=sys.argv[1]; assert "HC=/opt/optermix/core/hc" in o and "0.1.22" in o and "DECOY" not in o and "T1-END" in o' "$t1out")" "$(tr '\n' ' ' <<<"$t1out" | red)"

  # Config: every file byte-identical unless allowed.
  sleep 1
  snapshot "$SB/files.after.json"
  local cmp; cmp=$(python3 -I - "$SB/files.before.json" "$SB/files.after.json" "$ALLOWED" "$(dev_dir u)" "$SB/config-hashes.json" <<'PY'
import fnmatch, json, os, sys
b, a, allowed = (json.load(open(p)) for p in sys.argv[1:4]); d, out = sys.argv[4:]
rules = allowed["allowed"]
def rule(path, kind):
    for r in rules:
        if fnmatch.fnmatch(path, r["path"]) and kind in r["kinds"]: return r
def fields(path):  # a JSON file that changed: the names of the fields that differ (never the values)
    try:
        x = json.load(open(os.path.join(d, path)))
    except Exception: return None
    return sorted(x) if isinstance(x, dict) else None
rows, bad = [], []
for p in sorted(set(b) | set(a)):
    kind = "same" if b.get(p) == a.get(p) else "added" if p not in b else "removed" if p not in a else "changed"
    r = rule(p, kind) if kind != "same" else None
    row = {"path": p, "kind": kind, "before": b.get(p), "after": a.get(p)}
    if kind != "same":
        row["allowed_by"] = r["why"] if r else None
        if kind == "changed": row["json_fields_now"] = fields(p)
        if not r and kind != "added": bad.append(p)
    rows.append(row)
json.dump({"files": rows, "not_allowed": bad}, open(out, "w"), indent=1)
print(json.dumps({"files": len(rows), "same": sum(r["kind"] == "same" for r in rows), "changed": [r["path"] for r in rows if r["kind"] == "changed"],
                  "added": [r["path"] for r in rows if r["kind"] == "added"], "removed": [r["path"] for r in rows if r["kind"] == "removed"], "not_allowed": bad}))
PY
)
  rec config "every config, data and state file is byte-identical, or named in allowed-changes.json (added files listed)" \
    "$(is test "$(jq_ not_allowed <<<"$cmp")" = "[]")" "$cmp"
  local fix=0 f; for f in settings.json keys.json layouts/e23.json mods/e23-note/main.js; do
    [[ $(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get(sys.argv[2]))' "$SB/files.before.json" "home/.config/optermix/$f") == \
       $(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get(sys.argv[2]))' "$SB/files.after.json" "home/.config/optermix/$f") ]] || fix=1
  done
  rec config "the person's settings, keys, layout and mod are byte-identical" "$fix" "settings.json keys.json layouts/e23.json mods/e23-note/main.js"

  # Part C of E2E-24 (#233): the previous release reinstalled over this one (a deb downgrade), then a
  # log-in: the previous connector starts the core again, online on the same Hub, the kept terminal listed.
  "${C[@]}" --json stop > /dev/null 2>&1
  hcd u server stop --json > /dev/null 2>&1
  for _ in $(seq 40); do [[ -z $(core_server) ]] && break; sleep 0.25; done
  pkg_remove u "$NEW_DEB"; pkg_install u "$OLD_DEB"
  v=$("${C[@]}" --json version | tail -n1)
  rec partC "u: the $old_v deb reinstalled over $new_v; its connector answers $old_v" "$(is test "$(jq_ connector_version <<<"$v")" = "$old_v")" "$v"
  "${C[@]}" --json ensure-running > /dev/null 2>&1
  for _ in $(seq 120); do [[ -n $(core_server) ]] && break; sleep 0.25; done
  wc=$(hub wait-conn "$mach" "$old_v" 30000)
  rec partC "after a log-in the $old_v connector is online on the same Hub as the same machine, not paired again" "$(is test "$(jq_ ok <<<"$wc")" = true)" "$wc"
  devs_after=$(hub devices); secrets "$SB/secrets.c.json"
  rec partC "the Hub lists the same devices; the Secret Service items are unchanged" \
    "$(is python3 -I -c 'import json,sys; f=lambda s: sorted(d["device_id"] for d in json.loads(s)); assert f(sys.argv[1])==f(sys.argv[2]); a,b=(json.load(open(p)) for p in sys.argv[3:]); assert a and a==b' "$devs_before" "$devs_after" "$SB/secrets.before.json" "$SB/secrets.c.json")" "$(head -c 200 <<<"$devs_after")"
  local c_t; c_t=$(term_get "$addr")
  rec partC "the kept terminal is still listed by the core the $old_v connector started (same address $addr)" \
    "$(is python3 -I -c 'import json,sys; a,b=json.loads(sys.argv[1]),json.loads(sys.argv[2]); assert b.get("address")==a.get("address")' "$before_t" "$c_t")" "$(head -c 200 <<<"$c_t")"
}

teardown() {
  [[ -d $SB/u/root/opt ]] && { "${C[@]}" --json stop > /dev/null 2>&1; hcd u server stop --json > /dev/null 2>&1; } || true
  local p; p=$(cat "$SB/hub/pid" 2>/dev/null || true); [[ -n $p ]] && kill_pids "$p"
  on hub "$VCORE" server stop --json > /dev/null 2>&1 || true
  p=$(cat "$SB/xvfb.pid" 2>/dev/null || true); [[ -n $p ]] && kill_pids "$p"
  true
}
cmd_clean_procs() {
  local p; p=$(procs | tr '\n' ' ')
  # shellcheck disable=SC2086
  [[ -n ${p// } ]] && kill_pids $p
  sleep 0.3
  p=$(procs | tr '\n' ' '); [[ -n ${p// } ]] && { kill -KILL $p 2>/dev/null || true; }
  true
}
finish() {  # the evidence (no personal paths), the host check, the sandbox removed
  local rc=$1 left; left=$(procs | tr '\n' ' ')
  cp "$SB/config-hashes.json" "$EVID/config-hashes.json" 2>/dev/null || true
  cp "$SB/debug.txt" "$EVID/processes.txt" 2>/dev/null || true
  python3 -I - "$SB" "$EVID/e2e23-linux.json" "$ROOT" "$HOME" "$rc" "${left// /}" "$2" "$3" "$(cat "$REL/tag" 2>/dev/null)" <<'PY'
import datetime, hashlib, json, os, sys
sb, out, repo, home, rc, left, old_deb, new_deb, tag = sys.argv[1:]
recs = [json.loads(l) for l in open(os.path.join(sb, "records.jsonl"))] if os.path.exists(os.path.join(sb, "records.jsonl")) else []
hb, ha = os.path.join(sb, "host-before.json"), os.path.join(sb, "host-after.json")
if os.path.exists(hb) and os.path.exists(ha):
    b, a = json.load(open(hb)), json.load(open(ha))
    ok = b["shell_history"] == a["shell_history"] and b["strict"] == a["strict"] and b["person_core_runtime"] == a["person_core_runtime"] and b["info"] == a["info"]
    recs.append({"part": "host", "check": "~/.bash_history, the person's core runtime folder, app home and keyring unchanged", "result": "PASS" if ok else "FAIL", "detail": ""})
recs.append({"part": "host", "check": "no sandbox process left", "result": "PASS" if not left else "FAIL", "detail": left})
red = lambda s: s.replace(sb, "<sb>").replace(repo, "<repo>").replace(home, "~")
for r in recs: r["detail"] = red(r["detail"])
sha = lambda p: hashlib.sha256(open(p, "rb").read()).hexdigest()
env = {k: os.environ.get(k) for k in ("GITHUB_RUN_ID", "GITHUB_SHA") if os.environ.get(k)}
doc = {"test": "E2E-23 (#232) Linux: upgrade without destructive configuration changes", "core": "0.1.22 (pinned); candidate run pending M12-S4",
       "started": open(os.path.join(sb, "started")).read().strip(), "ended": datetime.datetime.now().astimezone().isoformat(timespec="seconds"), **env,
       "from": {"release": tag, "deb": os.path.basename(old_deb), "sha256": sha(old_deb)}, "to": {"deb": os.path.basename(new_deb), "sha256": sha(new_deb)},
       "inner_rc": int(rc), "passed": sum(r["result"] == "PASS" for r in recs), "failed": sum(r["result"] == "FAIL" for r in recs), "observed": sum(r["result"] == "INFO" for r in recs), "checks": recs}
doc["result"] = "PASS" if doc["failed"] == 0 and doc["inner_rc"] == 0 else "FAIL"
json.dump(doc, open(out, "w"), indent=1); open(out, "a").write("\n")
print(f"E2E-23 Linux: {doc['result']}, {doc['passed']} passed, {doc['failed']} failed -> {red(out)}")
PY
  [[ ${E23_KEEP:-0} == 1 ]] || cmd_clean
  [[ $(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["result"])' "$EVID/e2e23-linux.json") == PASS ]]
}
cmd_clean() {
  cmd_clean_procs
  if [[ -d $SB ]]; then
    local real; real=$(realpath -e "$SB"); [[ $real == "$BASE/sb" ]] || die "refusing to remove $real"
    chmod -R u+w "$real" 2>/dev/null || true
    rm -rf "$real"
  fi
  echo "sandbox removed"
}

case "${1:-}" in
  fetch) cmd_fetch ;;
  run) cmd_run ;;
  __inner) OLD_DEB=${OLD_DEB:?}; NEW_DEB=${NEW_DEB:?}; cmd_inner ;;
  clean) cmd_clean ;;
  *) sed -n 2,34p "$SELF"; exit 2 ;;
esac
