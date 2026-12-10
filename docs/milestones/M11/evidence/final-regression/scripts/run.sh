#!/usr/bin/env bash
# run.sh <id> <timeout-s> <workdir> <cmd...>: one suite through heavy.sh inside iso.sh; full log + result row.
set -u
S=<scratch>
APP=<repo>
id=$1 t=$2 wd=$3; shift 3
log=$S/logs/$id.log
start=$(date -u +%FT%TZ); s0=$(date +%s)
echo "# id=$id start=$start wd=$wd cmd: $*" > "$log"
( cd "$wd" && HISTFILE= HEAVY_WAIT_LOCK=${HEAVY_WAIT_LOCK:-7200} "$APP/scripts/heavy.sh" "$t" "$S/iso.sh" "$@" ) >> "$log" 2>&1
rc=$?
end=$(date -u +%FT%TZ); dur=$(( $(date +%s) - s0 ))
echo "# id=$id end=$end rc=$rc duration_s=$dur" >> "$log"
printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$id" "$start" "$end" "$dur" "$rc" "$*" >> "$S/results.tsv"
echo "$id rc=$rc dur=${dur}s"
