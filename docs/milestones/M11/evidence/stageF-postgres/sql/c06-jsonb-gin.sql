-- Check 6: JSONB payloads and a GIN index (jsonb_path_ops on the partitioned activity_events), as optermix_app in org A.
\pset footer off
\c - optermix_app
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL AS ctx;
\echo '-- containment query, planner left free'
EXPLAIN (COSTS OFF) SELECT count(*) FROM activity.activity_events WHERE payload @> '{"repository":"repo-3"}';
SELECT 'containment repo-3 (index): ' || count(*) FROM activity.activity_events WHERE payload @> '{"repository":"repo-3"}';
SELECT 'jsonpath exit_code == 2 (index): ' || count(*) FROM activity.activity_events WHERE payload @? '$.exit_code ? (@ == 2)';
SELECT 'array element tags contains ops: ' || count(*) FROM activity.activity_events WHERE payload @> '{"tags":["ops"]}';
SET LOCAL enable_bitmapscan = off; SET LOCAL enable_indexscan = off;
SELECT 'containment repo-3 (sequential, reference): ' || count(*) FROM activity.activity_events WHERE payload @> '{"repository":"repo-3"}';
SELECT 'jsonpath exit_code == 2 (sequential, reference): ' || count(*) FROM activity.activity_events WHERE payload @? '$.exit_code ? (@ == 2)';
RESET enable_bitmapscan; RESET enable_indexscan;
\echo '-- the expression index of the design (payload->>repository for git.*)'
EXPLAIN (COSTS OFF) SELECT count(*) FROM activity.activity_events WHERE event_type LIKE 'git.%' AND payload->>'repository' = 'repo-5';
SELECT 'git repo-5 events: ' || count(*) FROM activity.activity_events WHERE event_type LIKE 'git.%' AND payload->>'repository' = 'repo-5';
SELECT 'payload typed read: max files_changed=' || max((payload->>'files_changed')::int) || ', distinct containers=' || count(DISTINCT payload->>'container') FROM activity.activity_events;
COMMIT;
\c - postgres
SELECT 'superuser reference, org A repo-3: ' || count(*) FROM activity.activity_events WHERE organization_id = '0a000000-0000-7000-8000-00000000000a' AND payload @> '{"repository":"repo-3"}';
SELECT 'superuser, all orgs repo-3: ' || count(*) FROM activity.activity_events WHERE payload @> '{"repository":"repo-3"}';
SELECT 'GIN partition indexes: ' || string_agg(indexrelid::regclass::text, ', ' ORDER BY 1) FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid WHERE c.relname LIKE '%payload%';
