#!/usr/bin/env bash
# F3 concurrent ingestion: 8 sessions at the same moment, 4 in org A and 4 in org B, each ingesting the SAME
# 2,000 events (same event ids in both organizations, same stream name, epoch and seqs). Expected: every
# organization stores each event exactly once (2,000 each), the sessions of one organization together report
# 2,000 inserted and 6,000 duplicates, and no session fails.
set -euo pipefail
H=$(dirname "$0"); P=$H/pg.sh; DB=${DB:-optermix_final}
A=0a000000-0000-7000-8000-00000000000a; B=0b000000-0000-7000-8000-00000000000b
UA=00000000-0000-7000-8000-0000000a0001; UB=00000000-0000-7000-8000-0000000b0001
mA=0a000000-0000-7000-8000-000000000001; mB=0b000000-0000-7000-8000-000000000001
run() { # org user machine label
  printf "%s\n" "BEGIN;" "SELECT proto.ctx('$1', '$2') \\g /dev/null" \
    "SELECT '$4 ' || activity.ingest_batch('$3', (SELECT jsonb_agg(jsonb_build_object('event_id', md5('conc:' || g)::uuid, 'source', jsonb_build_object('stream', 'f3-conc', 'epoch', 'e1', 'seq', g), 'search_text', 'concurrent ' || g) ORDER BY g) FROM generate_series(1, 2000) g))::text;" \
    "COMMIT;" | $P optermix_app "$DB" -tA; }
t0=$(date +%s.%N)
T=$(mktemp); for i in 1 2 3 4; do run $A $UA $mA "A$i" >> "$T" & run $B $UB $mB "B$i" >> "$T" & done
wait
t1=$(date +%s.%N)
cat "$T"; echo "elapsed_s $(echo "$t1 - $t0" | bc)"
for o in A B; do
  sums=$(grep "^$o" "$T" | tr -d '()' | awk -F'[ ,]' '{i+=$2; d+=$3; n++} END {print n "/" i "/" d}')
  [ "$sums" = "4/2000/6000" ] && r=PASS || r=FAIL
  echo "$r F3.2$([ $o = A ] && echo 4 || echo 5) concurrent: org $o sessions/inserted/duplicates :: expected 4/2000/6000, got $sums"
done
rm -f "$T"
$P postgres "$DB" -tA <<SQL
SELECT proto.expect('F3.20', 'concurrent: org A stores 2,000 events once each', '2000/2000', (SELECT count(*) || '/' || count(DISTINCT event_id) FROM activity.activity_events WHERE organization_id = '$A' AND source_stream = 'f3-conc'));
SELECT proto.expect('F3.21', 'concurrent: org B stores 2,000 events once each', '2000/2000', (SELECT count(*) || '/' || count(DISTINCT event_id) FROM activity.activity_events WHERE organization_id = '$B' AND source_stream = 'f3-conc'));
SELECT proto.expect('F3.22', 'concurrent: receipts A / B', '2000/2000', (SELECT count(*) FILTER (WHERE organization_id = '$A') || '/' || count(*) FILTER (WHERE organization_id = '$B') FROM activity.event_receipts WHERE source_stream = 'f3-conc'));
SELECT proto.expect('F3.23', 'concurrent: high water A / B', '2000/2000', (SELECT max(high_water_seq) FILTER (WHERE organization_id = '$A') || '/' || max(high_water_seq) FILTER (WHERE organization_id = '$B') FROM activity.source_streams WHERE source_stream = 'f3-conc'));
SQL

# Round 2: overlapping windows in different orders (ascending, descending, random); 3,000 distinct events per org.
run2() { # org user machine label from to order
  printf "%s\n" "BEGIN;" "SELECT proto.ctx('$1', '$2') \\g /dev/null" \
    "SELECT '$4 ' || activity.ingest_batch('$3', (SELECT jsonb_agg(jsonb_build_object('event_id', md5('conc2:' || g)::uuid, 'source', jsonb_build_object('stream', 'f3-conc2', 'epoch', 'e1', 'seq', g), 'search_text', 'round two ' || g) ORDER BY $7) FROM generate_series($5, $6) g))::text;" \
    "COMMIT;" | $P optermix_app "$DB" -tA 2>&1; }
T=$(mktemp); t0=$(date +%s.%N)
for o in A B; do
  if [ $o = A ]; then org=$A; u=$UA; m=$mA; else org=$B; u=$UB; m=$mB; fi
  run2 $org $u $m "${o}1" 1 1500 g >> "$T" & run2 $org $u $m "${o}2" 500 2500 g >> "$T" &
  run2 $org $u $m "${o}3" 1000 3000 "g DESC" >> "$T" & run2 $org $u $m "${o}4" 1 3000 "random()" >> "$T" &
done
wait; t1=$(date +%s.%N)
cat "$T"; echo "round2 elapsed_s $(echo "$t1 - $t0" | bc)"
for o in A B; do
  sums=$(grep "^$o" "$T" | tr -d '()' | awk -F'[ ,]' '{i+=$2; d+=$3; n++} END {print n "/" i "/" d}')
  [ "$sums" = "4/3000/5502" ] && r=PASS || r=FAIL
  echo "$r F3.3$([ $o = A ] && echo 0 || echo 1) round 2: org $o sessions/inserted/duplicates :: expected 4/3000/5502, got $sums"
done
errs=$(grep -ciE 'error|deadlock' "$T" || true); [ "$errs" = 0 ] && r=PASS || r=FAIL
echo "$r F3.32 round 2: no session failed (no deadlock) :: expected 0, got $errs"
rm -f "$T"
$P postgres "$DB" -tA <<SQL
SELECT proto.expect('F3.33', 'round 2: stored A / B, each 3,000 distinct', '3000/3000/3000/3000', (SELECT count(*) FILTER (WHERE organization_id = '$A') || '/' || count(DISTINCT event_id) FILTER (WHERE organization_id = '$A') || '/' || count(*) FILTER (WHERE organization_id = '$B') || '/' || count(DISTINCT event_id) FILTER (WHERE organization_id = '$B') FROM activity.activity_events WHERE source_stream = 'f3-conc2'));
SQL
