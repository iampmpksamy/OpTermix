#!/usr/bin/env bash
# OpTermix M12 E2E-25 (#234), "a paired phone reconnects without re-pairing": a real Android device
# (picked by model, default the Tab A8 SM_X205) pairs the debug app with a sandbox Hub on the OLD
# image, then the Hub's image is swapped on the same data: NEW, back to OLD (rollback), NEW again.
# After every swap the app, started anew, must still be the same device with the same key, reach
# the Hub with its pinned key checked, and be listed online, with no new pairing request.
#
#   scripts/m12/phone-upgrade-drill.sh build   the debug app and its test APK (Gradle, --offline)
#   scripts/m12/phone-upgrade-drill.sh run     the drill; PASS/FAIL records into $EVID/drill.json
#   scripts/m12/phone-upgrade-drill.sh clean   remove the drill's container, folder and adb reverse
#
# Run `build` and `run` through scripts/heavy.sh. Images: REA_DRILL_OLD_IMAGE (default
# optermix-hub:0.11.0-uid1000) and REA_DRILL_NEW_IMAGE (built by scripts/m10-upgrade-drill.sh
# build). Settings given the old REA_* names (the live tile's state).
#
# Isolation: container rea-m12-phone on 127.0.0.1:18897 only, data under .tools/m12/phone, the
# device reaches it through `adb reverse` (nothing listens on the LAN). The debug app is
# com.optermix.app.debug, beside the person's own app (com.optermix.app, never touched); the drill
# removes the debug app and its test APK at the end unless they were there before. The live
# container is only inspected. The device's adb name holds its serial number: never written.
# Ask the person not to touch the device while a run is on.
set -euo pipefail
SELF=$(realpath -e "${BASH_SOURCE[0]}")
ROOT=$(cd "$(dirname "$SELF")/../.." && pwd -P)
NAME=rea-m12-phone
PORT=18897
BASE=http://127.0.0.1:$PORT
OLD_IMAGE=${REA_DRILL_OLD_IMAGE:-optermix-hub:0.11.0-uid1000}
NEW_IMAGE=${REA_DRILL_NEW_IMAGE:-optermix-hub:0.12.1-m12dev-uid1000}
MODEL=${REA_DRILL_MODEL:-SM_X205}
WORK=$ROOT/.tools/m12/phone
EVID=$ROOT/docs/evidence/m12/e2e25-phone
LIVE_CONTAINER=herdr-rea-gateway  # name-check: keep (the live CasaOS container, only inspected)
PASSWORD='m12-phone-drill-owner-passphrase'
ADB=${ANDROID_HOME:-/DATA/Storage/Developer-FastSSD/Herdr-REA/android-sdk}/platform-tools/adb
APKS=$ROOT/android/app/build/outputs/apk
PKG=com.optermix.app.debug
TEST=com.optermix.app.UpgradeReconnectTest

die() { echo "phone-upgrade-drill: $*" >&2; exit 3; }
redact() { sed -e "s#$ROOT#<repo>#g" -e "s#$HOME#~#g"; }

cmd_build() {
  cd "$ROOT/android"
  ./gradlew --offline -q :app:assembleDebug :app:assembleDebugAndroidTest
  ls -l "$APKS/debug/app-debug.apk" "$APKS/androidTest/debug/app-debug-androidTest.apk"
}

device() { # the adb name of the one device of $MODEL (never printed)
  local d; d=$("$ADB" devices -l | awk -v m="model:$MODEL" '$2 == "device" && index($0, m) {print $1}')
  [[ $(printf '%s\n' "$d" | grep -c .) == 1 ]] || die "need exactly one connected $MODEL (adb devices -l)"
  printf '%s' "$d"
}

start() { # start <image>
  docker rm -f "$NAME" >/dev/null 2>&1 || true
  docker run -d --name "$NAME" -p "127.0.0.1:$PORT:8787" --read-only --cap-drop ALL \
    --security-opt no-new-privileges:true --pids-limit 512 --memory 2g --cpus 2 --stop-timeout 20 \
    --tmpfs /tmp:size=256m,mode=1777 --tmpfs /run/rea:size=16m,mode=0700,uid=1000,gid=1000 \
    -v "$WORK/hub/data:/data" -v "$WORK/hub/home:/home/rea" -v "$WORK/hub/workspace:/workspace" \
    -e REA_GW_ORIGINS="$BASE" -e REA_GW_COOKIE_SECURE=0 -e REA_GW_SESSION_HOURS=12 -e REA_GW_IDLE_MINUTES=120 \
    -e REA_GW_CORE_SESSION=rea-m12-phone -e REA_GW_LOG_SETUP_TOKEN=1 -e REA_HUB_CONNECTORS=0 \
    -e "REA_HUB_NAME=OpTermix Hub" -e REA_HUB_MOBILE=1 "$1" >/dev/null
  local i; for ((i = 0; i < 180; i++)); do curl -fsS -m 2 "$BASE/api/v2/hub" >/dev/null 2>&1 && return 0; sleep 0.5; done
  return 1
}
stop() { docker stop -t 20 "$NAME" >/dev/null 2>&1 || true; }
hub_field() { curl -fsS -m 5 "$BASE/api/v2/hub" | python3 -I -c 'import json,sys; print(json.load(sys.stdin).get(sys.argv[1],""))' "$1"; }
live_state() { docker inspect -f '{{.Image}} {{.State.StartedAt}}' "$LIVE_CONTAINER" 2>/dev/null || echo "not present"; }

REC=; FAILS=0; PASSES=0
rec() {
  python3 -I -c 'import json,sys; print(json.dumps({"step":sys.argv[1],"result":sys.argv[2],"detail":sys.argv[3]}))' "$1" "$2" "$(printf '%s' "$3" | redact)" >> "$REC"
  printf '%s  %s: %s\n' "$2" "$1" "$(printf '%s' "$3" | redact)"
  case $2 in PASS) PASSES=$((PASSES+1)) ;; NOTE) ;; *) FAILS=$((FAILS+1)) ;; esac
}
check() { local step=$1 detail=$2; shift 2; if "$@"; then rec "$step" PASS "$detail"; else rec "$step" FAIL "$detail"; fi; }

instrument() { # instrument <method> [-e k v ...]: the device test's output into $WORK/<method>.txt
  local m=$1; shift
  "$ADB" -s "$DEV" shell am instrument -w -e class "$TEST#$m" -e hub "$BASE" -e ownerPassword "$PASSWORD" "$@" \
    "$PKG.test/androidx.test.runner.AndroidJUnitRunner" > "$WORK/$m.out" 2>&1 || true
  cat "$WORK/$m.out" >> "$WORK/instrument.log"
  grep -q '^OK (1 test)' "$WORK/$m.out" && ! grep -q 'AssumptionViolated' "$WORK/$m.out"
}
why() { grep -m3 -E 'AssertionError|Exception|FAILURES' "$WORK/$1.out" | tr -s ' ' | cut -c1-240 | tr '\n' ' '; }

cmd_run() {
  local d; for d in "$OLD_IMAGE" "$NEW_IMAGE"; do docker image inspect "$d" >/dev/null 2>&1 || die "$d is not on this host"; done
  [[ -f $APKS/debug/app-debug.apk && -f $APKS/androidTest/debug/app-debug-androidTest.apk ]] || die "run build first"
  [[ ! -e $WORK ]] || die "${WORK#"$ROOT"/} exists: run clean first"
  ss -ltn 2>/dev/null | grep -q "127.0.0.1:$PORT " && die "127.0.0.1:$PORT is in use"
  DEV=$(device)
  mkdir -p "$EVID" "$WORK"/hub/{data,home,workspace}; REC=$WORK/records.jsonl; : > "$REC"
  local started live_before had_app; started=$(date -Is); live_before=$(live_state)
  had_app=$("$ADB" -s "$DEV" shell pm list packages "$PKG" | tr -d '\r' | grep -cx "package:$PKG" || true)
  trap 'docker rm -f "$NAME" >/dev/null 2>&1 || true; "$ADB" -s "$DEV" reverse --remove tcp:'"$PORT"' >/dev/null 2>&1 || true' EXIT
  rec device NOTE "$("$ADB" -s "$DEV" shell getprop ro.product.model | tr -d '\r'), Android $("$ADB" -s "$DEV" shell getprop ro.build.version.release | tr -d '\r')"

  # 1. The old Hub, an owner, the device paired.
  check old-up "the old image ($OLD_IMAGE) answers on 127.0.0.1:$PORT" start "$OLD_IMAGE"
  local token code; token=$(cat "$WORK/hub/data/setup-token" 2>/dev/null || true)
  code=$(curl -sS -m 10 -o /dev/null -w '%{http_code}' -X POST "$BASE/api/v1/setup" -H "origin: $BASE" -H 'content-type: application/json' \
    -d "{\"token\":\"$token\",\"username\":\"owner\",\"password\":\"$PASSWORD\"}")
  check owner "the owner account is created ($code)" test "$code" = 200
  local id fpr; id=$(hub_field hub_id); fpr=$(hub_field hub_fpr)
  rec hub NOTE "version $(hub_field version), $id, key $fpr"
  "$ADB" -s "$DEV" reverse "tcp:$PORT" "tcp:$PORT" >/dev/null
  "$ADB" -s "$DEV" install -r -t "$APKS/debug/app-debug.apk" >/dev/null
  "$ADB" -s "$DEV" install -r -t "$APKS/androidTest/debug/app-debug-androidTest.apk" >/dev/null
  if instrument pair; then rec pair PASS "the device pairs with the old Hub after the owner approves; Connected; listed online"; else rec pair FAIL "$(why pair)"; fi
  local dev_id; dev_id=$(grep -o 'DEVICE_ID=[A-Za-z0-9_-]*' "$WORK/pair.out" | head -1 | cut -d= -f2)
  [[ -n $dev_id ]] || die "no device id from the pair step"

  # 2. Swaps on the same data: new, old (rollback), new.
  local step img n=0
  for img in "$NEW_IMAGE" "$OLD_IMAGE" "$NEW_IMAGE"; do
    n=$((n+1)); case $n in 1) step=upgrade ;; 2) step=rollback ;; 3) step=again ;; esac
    stop
    check "$step-up" "$img answers on the same data" start "$img"
    check "$step-identity" "the same hub_id and Hub key fingerprint (version $(hub_field version))" test "$(hub_field hub_id) $(hub_field hub_fpr)" = "$id $fpr"
    if instrument afterUpgrade -e deviceId "$dev_id"; then
      rec "$step-device" PASS "the app, started anew, is the same device with the same key, Connected with the pinned Hub key checked, listed online; no new pairing request"
    else rec "$step-device" FAIL "$(why afterUpgrade)"; fi
  done

  # 3. Clean up the device and the host.
  if instrument forget; then rec forget PASS "the drill's pairing removed from the device"; else rec forget FAIL "$(why forget)"; fi
  if [[ $had_app == 0 ]]; then
    "$ADB" -s "$DEV" uninstall "$PKG.test" >/dev/null 2>&1 || true
    "$ADB" -s "$DEV" uninstall "$PKG" >/dev/null 2>&1 || true
  fi
  check device-clean "the debug app is gone again unless it was there before (it was there: $had_app); the person's own app is still installed" \
    test "$("$ADB" -s "$DEV" shell pm list packages | tr -d '\r' | grep -c -x -e "package:$PKG" -e 'package:com.optermix.app')" = "$((had_app + 1))"
  "$ADB" -s "$DEV" reverse --remove "tcp:$PORT" >/dev/null 2>&1 || true
  docker rm -f "$NAME" >/dev/null 2>&1 || true
  check live-untouched "the live container is as it was" test "$(live_state)" = "$live_before"

  python3 -I - "$REC" "$EVID/drill.json" "$started" "$(date -Is)" "$OLD_IMAGE" "$NEW_IMAGE" "$(docker image inspect -f '{{.Id}}' "$NEW_IMAGE")" "$(git -C "$ROOT" rev-parse HEAD)" <<'PY'
import json, sys
rec, out, started, ended, old, new, new_id, head = sys.argv[1:9]
steps = [json.loads(l) for l in open(rec)]
json.dump({"label": "newly executed", "command": "scripts/heavy.sh 1800 scripts/m12/phone-upgrade-drill.sh run", "started": started, "ended": ended,
           "head": head, "old_image": old, "new_image": new, "new_image_id": new_id,
           "pass": sum(s["result"] == "PASS" for s in steps), "fail": sum(s["result"] == "FAIL" for s in steps), "steps": steps}, open(out, "w"), indent=1)
PY
  echo "phone drill: $PASSES pass, $FAILS fail -> ${EVID#"$ROOT"/}/drill.json"
  rm -rf "$WORK"
  return $((FAILS > 0))
}

cmd_clean() {
  docker rm -f "$NAME" >/dev/null 2>&1 || true
  "$ADB" reverse --remove "tcp:$PORT" >/dev/null 2>&1 || true
  rm -rf "$WORK"
  echo "clean: nothing of the drill is left on this host"
}

case ${1:-} in
  build) cmd_build ;;
  run) cmd_run ;;
  clean) cmd_clean ;;
  *) sed -n '2,12p' "$SELF"; exit 2 ;;
esac
