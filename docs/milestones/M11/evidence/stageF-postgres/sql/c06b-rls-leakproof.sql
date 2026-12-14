-- Check 6/9 follow-up: can the application role's queries use the GIN indexes under RLS?
-- 30 rare events in org A and 30 in org B carry a value no other row has.
\pset footer off
INSERT INTO activity.activity_events (event_id, received_at, occurred_at, clock_quality, schema_version, event_type, organization_id, attribution,
  source_stream, source_epoch, source_seq, capture_method, status, redaction_applied, payload, search_text, batch_id)
SELECT uuidv7(), now() - (g || ' minutes')::interval, now() - (g || ' minutes')::interval, 'ok', 1, 'git.commit.created', o, '{}', 'rare-' || o, 'e1', g, 'typed_operation', 'ok', true,
       '{"repository":"rare-repo"}', 'zebracorn incident in rare-repo', uuidv7()
  FROM generate_series(1, 30) g, (VALUES ('0a000000-0000-7000-8000-00000000000a'::uuid), ('0b000000-0000-7000-8000-00000000000b'::uuid)) v(o);
ANALYZE activity.activity_events;
SELECT p.proname, p.proleakproof FROM pg_operator o JOIN pg_proc p ON p.oid = o.oprcode
 WHERE (o.oprname, o.oprleft::regtype::text) IN (('@>','jsonb'),('@?','jsonb'),('@@','tsvector'),('=','uuid'),('<=>','vector')) ORDER BY 1;
\echo '-- superuser (no RLS), explicit org filter: plan'
EXPLAIN (COSTS OFF) SELECT count(*) FROM activity.activity_events WHERE organization_id = '0a000000-0000-7000-8000-00000000000a' AND payload @> '{"repository":"rare-repo"}';
EXPLAIN (COSTS OFF) SELECT count(*) FROM activity.activity_events WHERE organization_id = '0a000000-0000-7000-8000-00000000000a' AND search_tsv @@ to_tsquery('simple','zebracorn');
\c - optermix_app
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL AS ctx;
\echo '-- optermix_app under RLS: plan for the same rare value'
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY ON) SELECT count(*) FROM activity.activity_events WHERE payload @> '{"repository":"rare-repo"}';
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY ON) SELECT count(*) FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple','zebracorn');
SELECT 'app counts rare-repo / zebracorn: ' || (SELECT count(*) FROM activity.activity_events WHERE payload @> '{"repository":"rare-repo"}') || ' / ' || (SELECT count(*) FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple','zebracorn'));
SELECT 'jsonpath exit_code == 1: ' || count(*) FROM activity.activity_events WHERE payload @? '$.exit_code ? (@ == 1)';
COMMIT;
\c - postgres
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY ON) SELECT count(*) FROM activity.activity_events WHERE organization_id = '0a000000-0000-7000-8000-00000000000a' AND payload @> '{"repository":"rare-repo"}';
