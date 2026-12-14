#!/usr/bin/env bash
# Preflight: proves the guard passes and records what the staging machine is.
# Changes nothing. Fails when the machine has a default network route (tests run offline) unless
# STAGING_ALLOW_NETWORK=1 is set for the preparation phase only.
here=$(cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=guard.sh
. "$here/guard.sh"
staging_guard

f=$(evidence_file preflight)
run_logged "$f" uname -a
run_logged "$f" cat /etc/os-release
run_logged "$f" id
run_logged "$f" df -h "$STAGING_WORKDIR"
run_logged "$f" sh -c 'command -v sha256sum openssl python3 tar unzip osslsigncode shellcheck || true'
run_logged "$f" sh -c 'ip -brief link 2>/dev/null || true'
run_logged "$f" sh -c 'ip route 2>/dev/null || true'
run_logged "$f" sh -c 'ls -ld "$HOME" "$STAGING_WORKDIR"'

routes=$(ip route 2>/dev/null || true)
if grep -q '^default' <<< "$routes"; then
  if [ "${STAGING_ALLOW_NETWORK:-}" = "1" ]; then
    printf 'NOTE: a default route exists; allowed only for the preparation phase\n' | tee -a "$f"
  else
    printf 'FAIL: a default route exists; switch networking off before the tests\n' | tee -a "$f"
    exit 1
  fi
fi
[ -n "${STAGING_SNAPSHOT_ID:-}" ] || { printf 'FAIL: STAGING_SNAPSHOT_ID is not set; take a snapshot first\n' | tee -a "$f"; exit 1; }
printf 'PASS: preflight (evidence %s)\n' "$f"
