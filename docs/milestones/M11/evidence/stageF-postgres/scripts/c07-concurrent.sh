#!/usr/bin/env bash
# Check 7.4: two sessions ingest the same 2,000-event batch at the same moment.
set -euo pipefail
P=$(dirname "$0")/pg.sh
run() { printf "%s\n" "BEGIN;" "SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL \\g /dev/null" \
  "SELECT '$1: ' || proto.ingest(proto.batch('mc-a2', '9999000011112222', 1, 2000, 'c'))::text;" "COMMIT;" | $P optermix_app optermix_proto -tA; }
run session1 & run session2 & wait
$P postgres optermix_proto -tA -c "SELECT 'stored for mc-a2: ' || count(*) || ', receipts ' || (SELECT count(*) FROM activity.event_receipts WHERE source_stream = 'mc-a2') FROM activity.activity_events WHERE source_stream = 'mc-a2'"
