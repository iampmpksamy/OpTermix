#!/usr/bin/env bash
# Checks 11.4 and 12: two concurrent consumers each, as optermix_worker.
set -euo pipefail
P=$(dirname "$0")/pg.sh
echo "-- 11.4 outbox: worker1 and worker2 in parallel"
$P optermix_worker optermix_proto -c "CALL proto.consume_outbox('worker1')" & $P optermix_worker optermix_proto -c "CALL proto.consume_outbox('worker2')" & wait
$P postgres optermix_proto -tA <<'SQL'
SELECT 'outbox rows: ' || count(*) || ', delivered: ' || count(delivered_at) || ', undelivered: ' || count(*) FILTER (WHERE delivered_at IS NULL) || ', attempts>1: ' || count(*) FILTER (WHERE attempts > 1) FROM synchronization.event_outbox;
SELECT 'delivery log rows: ' || count(*) || ', distinct outbox ids: ' || count(DISTINCT outbox_id) || ', delivered twice: ' || (SELECT count(*) FROM (SELECT outbox_id FROM proto.delivery_log GROUP BY 1 HAVING count(*) > 1) d) FROM proto.delivery_log;
SELECT 'per worker: ' || string_agg(consumer || '=' || n, ', ' ORDER BY consumer) FROM (SELECT consumer, count(*) n FROM proto.delivery_log GROUP BY 1) s;
SELECT 'interleaving (worker switches in delivery order): ' || count(*) FROM (SELECT consumer, lag(consumer) OVER (ORDER BY at) p FROM proto.delivery_log) s WHERE consumer <> p;
SQL
echo "-- 12.1 tasks: consumer1 and consumer2 in parallel, tenant org A (2,000 queued); org B's 500 must stay QUEUED"
S=$(date +%s%N)
$P optermix_worker optermix_proto -c "CALL proto.consume_tasks('consumer1', '0a000000-0000-7000-8000-00000000000a')" & $P optermix_worker optermix_proto -c "CALL proto.consume_tasks('consumer2', '0a000000-0000-7000-8000-00000000000a')" & wait
echo "drain ms=$(( ($(date +%s%N)-S)/1000000 ))"
$P postgres optermix_proto -tA <<'SQL'
SELECT 'tasks by org/state: ' || string_agg(o || ' ' || state || '=' || n, ', ' ORDER BY o, state) FROM (SELECT right(organization_id::text, 1) o, state, count(*) n FROM orchestration.tasks GROUP BY 1, 2) s;
SELECT 'claim log rows: ' || count(*) || ', distinct tasks: ' || count(DISTINCT task_id) || ', claimed twice: ' || (SELECT count(*) FROM (SELECT task_id FROM proto.claim_log GROUP BY 1 HAVING count(*) > 1) d) FROM proto.claim_log;
SELECT 'per consumer: ' || string_agg(consumer || '=' || n, ', ' ORDER BY consumer) FROM (SELECT consumer, count(*) n FROM proto.claim_log GROUP BY 1) s;
SELECT 'interleaving (consumer switches in claim order): ' || count(*) FROM (SELECT consumer, lag(consumer) OVER (ORDER BY at) p FROM proto.claim_log) s WHERE consumer <> p;
SELECT 'task_attempts rows: ' || count(*) || ', lease_owner agrees with claim log: ' || (SELECT count(*) FROM orchestration.tasks t JOIN proto.claim_log c ON c.task_id = t.id WHERE t.lease_owner = c.consumer) FROM orchestration.task_attempts;
SELECT 'claimed in priority order per consumer (violations): ' || count(*) FROM (SELECT t.priority, lag(t.priority) OVER (PARTITION BY c.consumer ORDER BY c.at) pp FROM proto.claim_log c JOIN orchestration.tasks t ON t.id = c.task_id) s WHERE priority > pp;
SQL
