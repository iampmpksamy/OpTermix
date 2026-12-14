#!/bin/sh
# Test fixture for T4: a program that registers itself for OSC 7577 resume, the way a cooperating
# agent would. Format and MAC from core@v0.1.23:crates/herdr-core/src/resume/protocol.rs
# (mac = SHA-256 of "<body>:<token>"; checked against the upstream test vectors on 2026-12-11).
#
# Usage: osc7577-report.sh <marker-log> [mode]
#   mode: valid (default) | badtoken | late (time 61 s behind) | none (no report)
# Each start appends one "started" line to <marker-log>; a resume shows as a second line.
# The resume command it registers is: /bin/sh <this script> <marker-log> none
set -eu
log=$1
mode=${2:-valid}
tok=${OSC7577_TOKEN:-}
printf 'started utc=%s pid=%s mode=%s token=%s\n' "$(date -u +%FT%TZ)" "$$" "$mode" \
  "$( [ -n "$tok" ] && echo present || echo absent )" >> "$log"
tty > "$log.tty" 2>/dev/null || true
b64() { printf '%s' "$1" | base64 | tr -d '\n'; }
now=$(date +%s)
case "$mode" in
  none) exec sleep 100000 ;;
  badtoken) tok=not-the-token ;;
  late) now=$((now - 61)) ;;
  valid) ;;
  *) echo "unknown mode $mode" >&2; exit 2 ;;
esac
self=$(readlink -f "$0")
body="pid=$$:time=$now:argv=$(b64 /bin/sh),$(b64 "$self"),$(b64 "$log"),$(b64 none):cwd=$(b64 "$(pwd)")"
mac=$(printf '%s:%s' "$body" "$tok" | sha256sum | cut -d' ' -f1)
printf '\033]7577;%s:mac=%s\007' "$body" "$mac"
printf 'reported pid=%s mode=%s\n' "$$" "$mode" >> "$log"
# Stay alive as the same pid: a live reporter is never relaunched (resume.rs:196-198).
exec sleep 100000
