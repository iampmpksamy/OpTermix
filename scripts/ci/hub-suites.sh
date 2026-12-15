#!/usr/bin/env bash
# M12-S8 (#103): the hand-run Hub suites in one run, for CI (job `hub-suites`) and by hand.
# Design: docs/milestones/M11/evidence/final-regression/SECURITY-SUITES-CI-PLAN.md.
#
#   scripts/ci/hub-suites.sh OUT_DIR [suite ...]      (no suites: the default set)
#
# Needs the debug builds gateway/target/debug/optermix-hub and connector/target/debug/optermix-connector,
# and herdr-core 0.1.22 at .tools/vendor-core-linux/0.1.22/herdr-core (as every CI job fetches it).
# Every suite runs in its own sandbox under .tools/m08/<short name> (short: socket paths stay under
# 107 bytes) on its own 127.0.0.1 port, with M08_SCOPE=0 (no systemd-run --user scope), one after
# another, and each one runs even when an earlier one failed. The suites make their own owner,
# keys and codes; no secret is used. OUT_DIR gets each suite's JSON, its log and summary.tsv.
# Exit 0 only when every suite asked for passed.
#
# Suites: selftest gateway-pairing pairing sync connector mobile files security lifetime
#         migrate-08 (needs OLD_GATEWAY_070), migrate-10 (needs OLD_HUB_09X), machines (needs Docker),
#         files-ssh (files with its Hub-SSH leg; needs Docker)
set -uo pipefail
cd "$(dirname "$0")/../.."
ROOT=$PWD
OUT=$(realpath -m "${1:?usage: scripts/ci/hub-suites.sh OUT_DIR [suite ...]}"); shift
mkdir -p "$OUT/logs"
: > "$OUT/summary.tsv"
export M08_SCOPE=0
HUB=gateway/target/debug/optermix-hub
CONN=connector/target/debug/optermix-connector
CORE=.tools/vendor-core-linux/0.1.22/herdr-core
for f in "$HUB" "$CONN" "$CORE"; do [[ -x $f ]] || { echo "hub-suites: $f is missing (build or fetch it first)" >&2; exit 2; }; done
SUITES=("$@")
[[ ${#SUITES[@]} -eq 0 ]] && SUITES=(selftest gateway-pairing pairing sync connector mobile files security lifetime)
failed=0

# A failure only of timing checks ("within N ms/s"): one automatic re-run, both runs reported
# (SECURITY-SUITES-CI-PLAN.md 3.6). The limits themselves are never loosened.
timing_only() {
  local fails; fails=$(grep -E '^FAIL ' "$1" || true)
  [[ -n $fails ]] && ! grep -qvE 'within [0-9.]+ ?(ms|s)\b' <<<"$fails"
}

run() {  # name, then the command
  local name=$1; shift
  local t0=$SECONDS rc
  echo "== $name"
  "$@" > "$OUT/logs/$name.log" 2>&1; rc=$?
  local note=""
  if [[ $rc -ne 0 ]] && timing_only "$OUT/logs/$name.log"; then
    echo "-- $name failed only timing checks; one re-run (first run kept as $name.first.log):"
    grep -E '^FAIL ' "$OUT/logs/$name.log"
    mv "$OUT/logs/$name.log" "$OUT/logs/$name.first.log"
    "$@" > "$OUT/logs/$name.log" 2>&1; rc=$?
    note=" (re-run; first run failed a timing check)"
  fi
  local verdict="PASS$note"; [[ $rc -eq 0 ]] || { verdict="FAIL (exit $rc)$note"; failed=1; }
  printf '%s\t%s\t%ss\n' "$name" "$verdict" "$((SECONDS - t0))" | tee -a "$OUT/summary.tsv"
  [[ $rc -eq 0 ]] || tail -n 30 "$OUT/logs/$name.log"
}

sandbox() { echo "$ROOT/.tools/m08/$1"; }

lifetime() {
  local s=hlt port=18971 rc
  bash scripts/m07-gateway-run.sh start "$s" "$port" || return 1
  node gateway/tests/lifetime-e2e.mjs "http://127.0.0.1:$port" ".tools/m07/$s/data/setup-token" "$ROOT/.tools/m07/$s" "rea-m07-$s" "$ROOT/$CORE" "$OUT/lifetime-e2e.json"; rc=$?
  bash scripts/m07-gateway-run.sh stop "$s"; rm -rf ".tools/m07/$s"
  return $rc
}

# M12 (OC-20 follow-up): m08-files with its Hub-SSH leg, against a fresh sshd fixture container
# (scripts/m08/s13-machines-e2e.sh up, an isolated ssh wrapper with an empty known_hosts), taken
# down again however the suite ends. CI only: the fixture is a Docker container.
files_ssh() {
  local rc w s13=scripts/m08/s13-machines-e2e.sh
  bash "$s13" up > /dev/null || { bash "$s13" down > /dev/null 2>&1; return 1; }
  if ! w=$(bash "$s13" wrapper hubf | tail -n 1); then bash "$s13" down > /dev/null 2>&1; return 1; fi
  M08_SANDBOX_ROOT="$(sandbox hf)" REA_S14_SSH_DIR="$w" REA_S14_SSH_TARGET="rea@127.0.0.1:${FIXTURE_PORT:-22313}" \
    REA_S14_SSH_CONTAINER="${FIXTURE:-rea-m06-s13}" node gateway/tests/m08-files.mjs 18961 "$OUT/m08-files.json"; rc=$?
  bash "$s13" down > /dev/null 2>&1 || true
  return $rc
}

for suite in "${SUITES[@]}"; do
  case $suite in
    selftest) run "$suite" env M08_SANDBOX_ROOT="$(sandbox hst)" bash scripts/m08-sandbox.sh self-test st ;;
    gateway-pairing) run "$suite" env M08_SANDBOX_ROOT="$(sandbox hgp)" node connector/tests/gateway_pairing.mjs 18952 "$OUT/gateway-pairing.json" ;;
    pairing) run "$suite" env M08_SANDBOX_ROOT="$(sandbox hp)" node gateway/tests/m08-pairing.mjs 18954 18955 "$OUT/m08-pairing.json" ;;
    sync) run "$suite" env M08_SANDBOX_ROOT="$(sandbox hy)" node gateway/tests/m08-sync.mjs 18956 "$OUT/m08-sync.json" ;;
    connector) mkdir -p "$OUT/logs/connector"; run "$suite" env M08_SANDBOX_ROOT="$(sandbox hc)" S7_LOG_DIR="$OUT/logs/connector" node gateway/tests/m08-connector.mjs 18957 "$OUT/m08-connector.json" ;;
    mobile) run "$suite" env M08_SANDBOX_ROOT="$(sandbox hm)" REA_GW_BIN="$HUB" node gateway/tests/m10-mobile.mjs 18958 "$OUT/m10-mobile.json" ;;
    files) run "$suite" env M08_SANDBOX_ROOT="$(sandbox hf)" node gateway/tests/m08-files.mjs 18961 "$OUT/m08-files.json" ;;
    files-ssh) run "$suite" files_ssh ;;
    security) mkdir -p "$OUT/logs/security"; run "$suite" env M08_SANDBOX_ROOT="$(sandbox hx)" SEC_LOG_DIR="$OUT/logs/security" node gateway/tests/m08-security.mjs 18962 "$OUT/m08-security.json" ;;
    lifetime) run "$suite" lifetime ;;
    migrate-08)
      [[ -x ${OLD_GATEWAY_070:-} ]] || { echo "hub-suites: migrate-08 needs OLD_GATEWAY_070 (a 0.7.0 gateway)" >&2; failed=1; continue; }
      run "$suite" node gateway/tests/m08-migrate.mjs 18959 "$OLD_GATEWAY_070" "$HUB" "$ROOT/.tools/m08/hm8" "$OUT/m08-migrate.json" ;;
    migrate-10)
      [[ -x ${OLD_HUB_09X:-} ]] || { echo "hub-suites: migrate-10 needs OLD_HUB_09X (a 0.9.x Hub)" >&2; failed=1; continue; }
      run "$suite" node gateway/tests/m10-migrate.mjs 18960 "$OLD_HUB_09X" "$HUB" "$ROOT/.tools/m08/hma10" "$OUT/m10-migrate.json" ;;
    machines) run "$suite" env M08_SANDBOX_ROOT="$(sandbox hma)" HUB_PORT=18974 bash scripts/m08/s13-machines-e2e.sh suite "$OUT/m08-machines.json" ;;
    *) echo "hub-suites: unknown suite $suite" >&2; exit 2 ;;
  esac
done
echo "hub-suites: $(grep -c $'\tPASS' "$OUT/summary.tsv") passed, $(grep -c $'\tFAIL' "$OUT/summary.tsv") failed"
exit $failed
