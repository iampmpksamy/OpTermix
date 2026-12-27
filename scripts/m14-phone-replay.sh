#!/usr/bin/env bash
# M14 on a real phone or tablet. E2E-21 (#230): what is typed while the connection is silent or gone never runs. E2E-19 (#228): a device the owner
# revokes is told so, stops and forgets its key. The debug build of the app
# (com.optermix.app.debug, beside an installed release and removed at the end) talks through adb and a proxy that is cut to a sandbox Hub here.
#   scripts/m14-phone-replay.sh            one unlocked device on adb; ANDROID_HOME, JAVA_HOME; gateway/target/debug/optermix-hub
# A phone whose USB drops while an app is installed: `adb tcpip 5555`, `adb connect <address>:5555`, ANDROID_SERIAL=<address>:5555, and `adb usb` at the end.
# Never prints the serial or the address of the device.
set -euo pipefail
cd "$(dirname "$0")/.."
adb=${ANDROID_HOME:?}/platform-tools/adb; port=${PORT:-18995}; run=e2e21
[[ -n ${ANDROID_SERIAL:-} || $("$adb" devices | grep -c 'device$') == 1 ]] || { echo "exactly one device has to be on adb" >&2; exit 2; }
! "$adb" shell dumpsys window | tr -d '\r' | grep -c 'isStatusBarKeyguard=true\|mDreamingLockscreen=true' >/dev/null || { echo "unlock the device first" >&2; exit 3; }
S=$PWD/.tools/m07/$run; tmp=$(mktemp -d); proxy=
# The screen stays on while it runs; the setting of the device comes back at the end.
device=$("$adb" get-serialno | tr -d '\r')
awake=$("$adb" shell settings get global stay_on_while_plugged_in | tr -d '\r'); "$adb" shell svc power stayon usb
cleanup() {
  local back=
  for _ in $(seq 20); do "$adb" shell settings put global stay_on_while_plugged_in "${awake/null/0}" >/dev/null 2>&1 && { back=1; break; }; "$adb" reconnect offline >/dev/null 2>&1 || true; sleep 3; done
  [[ -n $back ]] || echo "the device is gone: put its setting stay_on_while_plugged_in back to ${awake/null/0}" >&2
  "$adb" reverse --remove "tcp:$port" >/dev/null 2>&1 || true; "$adb" reverse --remove "tcp:$((port + 1))" >/dev/null 2>&1 || true; "$adb" reverse --remove "tcp:$((port + 2))" >/dev/null 2>&1 || true
  [[ -z $proxy ]] || kill "$proxy" 2>/dev/null || true
  bash scripts/m07-gateway-run.sh stop "$run" >/dev/null 2>&1 || true; rm -rf "$tmp"
}
trap cleanup EXIT
SHELL=$PWD/scripts/m08/neutral-shell.sh REA_HUB_MOBILE=1 REA_GW_ORIGINS="http://127.0.0.1:$port,http://127.0.0.1:$((port + 1))" bash scripts/m07-gateway-run.sh start "$run" "$port" >/dev/null
pw="phone-$(od -An -N12 -tx1 /dev/urandom | tr -d ' \n')"
curl -fsS -o /dev/null -H "Origin: http://127.0.0.1:$port" -H 'content-type: application/json' -d "{\"token\":\"$(tr -d '\n' < "$S/data/setup-token")\",\"username\":\"owner\",\"password\":\"$pw\"}" "http://127.0.0.1:$port/api/v1/setup"
node scripts/m08/cutproxy.mjs --target "127.0.0.1:$port" --listen "127.0.0.1:$((port + 1))" --control "127.0.0.1:$((port + 2))" --state-file "$tmp/proxy" >/dev/null & proxy=$!
for _ in $(seq 50); do [[ -s $tmp/proxy ]] && break; sleep 0.1; done
token=$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["token"])' "$tmp/proxy")
for p in "$port" "$((port + 1))" "$((port + 2))"; do "$adb" reverse "tcp:$p" "tcp:$p" >/dev/null; done
a=-Pandroid.testInstrumentationRunnerArguments; t=com.optermix.app.PairingFlowTest; results=android/app/build/outputs/androidTest-results/connected; rc=0
rm -rf "$results"
(cd android && ./gradlew --no-daemon -q :app:connectedDebugAndroidTest "$a.class=$t#whatIsTypedWhileCutOffNeverRuns,$t#pairsOnlyAfterTheOwnerApprovesThenProvesTheHubAndCanBeRevokedAndForgotten" "$a.hub=http://127.0.0.1:$((port + 1))" "$a.direct=http://127.0.0.1:$port" \
  "$a.cut=http://127.0.0.1:$((port + 2))" "$a.cutToken=$token" "$a.ownerPassword=$pw" "$a.workspace=$S/ws") > "$tmp/gradle" 2>&1 || rc=$?
sed -E -e "s/${device//./\\.}/<device>/g" -e 's/SM-[A-Z0-9]+[^>]*/<device>/g' "$tmp/gradle" | grep -vE '^\s*$|warning:' | tail -n 25 || true
ran=$(tr '\n' ' ' < "$S/ws/e2e21.txt" 2>/dev/null || true)
# What the device reported, not only what Gradle returned: it can return 0 although the runner failed.
passed() { python3 -I - "$results" "$1" <<'PY'
import pathlib, sys, xml.etree.ElementTree as E
found = [c for f in pathlib.Path(sys.argv[1]).rglob("TEST-*.xml") for c in E.parse(f).iter("testcase") if c.get("name", "").startswith(sys.argv[2])]
sys.exit(not found or any(c.find(k) is not None for c in found for k in ("failure", "error", "skipped")))
PY
}
bad=0
if passed whatIsTyped && [[ $ran == "A42 B49 " ]]; then echo "PASS  E2E-21 on the phone: what ran is exactly: $ran"; else echo "FAIL  E2E-21 on the phone: test $rc, what ran: $ran"; bad=1; fi
if passed pairsOnlyAfter; then echo "PASS  E2E-19 on the phone: revoked by the owner, it is told so, its notification service ends, its key is gone"; else echo "FAIL  E2E-19 on the phone: test $rc"; bad=1; fi
exit $bad
