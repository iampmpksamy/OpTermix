-- F3 regression (sequential part): tenant-scoped de-duplication. The concurrent part is scripts/t-f3-concurrent.sh.
-- Every line prints PASS or FAIL. Rows written here stay (they are fixture rows of streams f3-*).
\pset footer off
\pset tuples_only on
\set A '0a000000-0000-7000-8000-00000000000a'
\set B '0b000000-0000-7000-8000-00000000000b'
\set UA '00000000-0000-7000-8000-0000000a0001'
\set UB '00000000-0000-7000-8000-0000000b0001'
\set mA1 '0a000000-0000-7000-8000-000000000001'
\set mA2 '0a000000-0000-7000-8000-000000000002'
\set mB1 '0b000000-0000-7000-8000-000000000001'
-- a batch: n events of one stream from seq s0; event ids are md5(salt || seq): the SAME ids in both organizations
CREATE FUNCTION pg_temp.batch(stream text, epoch text, s0 int, n int, salt text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT jsonb_agg(jsonb_build_object('event_id', md5(salt || g)::uuid, 'event_type', 'command.completed',
         'source', jsonb_build_object('stream', stream, 'epoch', epoch, 'seq', g), 'payload', jsonb_build_object('exit_code', 0),
         'search_text', 'dedup test ' || g) ORDER BY g) FROM generate_series(s0, s0 + n - 1) g $$;
SELECT pg_temp.batch('f3-s', 'e1', 1, 100, 'same') AS b1 \gset
SELECT pg_temp.batch('f3-s', 'e1', 51, 100, 'other') AS b3 \gset
\c - optermix_app
BEGIN; SELECT proto.ctx(:'A', :'UA') \g /dev/null
SELECT proto.expect('F3.01', 'org A, stream f3-s seq 1-100, new ids: (inserted, duplicates)', '(100,0)', (SELECT activity.ingest_batch(:'mA1', :'b1')::text)); COMMIT;
BEGIN; SELECT proto.ctx(:'A', :'UA') \g /dev/null
SELECT proto.expect('F3.02', 'org A, exact retry (duplicate delivery) is suppressed', '(0,100)', (SELECT activity.ingest_batch(:'mA1', :'b1')::text)); COMMIT;
BEGIN; SELECT proto.ctx(:'B', :'UB') \g /dev/null
SELECT proto.expect('F3.03', 'org B, SAME event ids, SAME stream name, epoch and seq: all land', '(100,0)', (SELECT activity.ingest_batch(:'mB1', :'b1')::text)); COMMIT;
BEGIN; SELECT proto.ctx(:'B', :'UB') \g /dev/null
SELECT proto.expect('F3.04', 'org B, exact retry is suppressed in B', '(0,100)', (SELECT activity.ingest_batch(:'mB1', :'b1')::text)); COMMIT;
BEGIN; SELECT proto.ctx(:'A', :'UA') \g /dev/null
SELECT proto.expect('F3.05', 'org A, seq 51-150 with NEW event ids: the 50 re-sent seqs are suppressed by the triple', '(50,50)', (SELECT activity.ingest_batch(:'mA1', :'b3')::text)); COMMIT;
BEGIN; SELECT proto.ctx(:'A', :'UA') \g /dev/null
SELECT proto.expect_try('F3.06', 'org A, another machine of A writes on stream f3-s (bound to its first emitter)', '42501',
  format('SELECT activity.ingest_batch(%L, %L::jsonb)', :'mA2', '[{"event_id":"' || gen_random_uuid() || '","source":{"stream":"f3-s","epoch":"e1","seq":999}}]'));
SELECT proto.expect_try('F3.07', 'org A ingesting with a machine of org B as emitter (foreign key)', '23503',
  format('SELECT activity.ingest_batch(%L, %L::jsonb)', :'mB1', '[{"event_id":"' || gen_random_uuid() || '","source":{"stream":"f3-new","epoch":"e1","seq":1}}]'));
COMMIT;
BEGIN; SELECT proto.ctx(NULL, NULL) \g /dev/null
SELECT proto.expect_try('F3.08', 'no tenant context: ingestion refused', '42501', format('SELECT activity.ingest_batch(%L, %L::jsonb)', :'mA1', :'b1'));
COMMIT;
BEGIN; SELECT proto.ctx(:'A', '00000000-0000-7000-8000-000000000ad1') \g /dev/null
SELECT proto.expect_try('F3.09', 'instance administrator without membership: ingestion refused', '42501', format('SELECT activity.ingest_batch(%L, %L::jsonb)', :'mA1', :'b1'));
COMMIT;
\c - postgres
SELECT proto.expect('F3.10', 'stored for stream f3-s: org A 150 events, 150 distinct seqs', '150/150',
  (SELECT count(*) || '/' || count(DISTINCT source_seq) FROM activity.activity_events WHERE organization_id = :'A' AND source_stream = 'f3-s'));
SELECT proto.expect('F3.11', 'stored for stream f3-s: org B 100 events', '100', (SELECT count(*)::text FROM activity.activity_events WHERE organization_id = :'B' AND source_stream = 'f3-s'));
SELECT proto.expect('F3.12', 'event ids present in BOTH organizations (same id, two tenants)', '100',
  (SELECT count(*)::text FROM (SELECT event_id FROM activity.activity_events WHERE source_stream = 'f3-s' GROUP BY event_id HAVING count(DISTINCT organization_id) = 2) s));
SELECT proto.expect('F3.13', 'high-water marks per organization: A 150, B 100', 'A=150,B=100',
  (SELECT string_agg(CASE organization_id WHEN :'A' THEN 'A' ELSE 'B' END || '=' || high_water_seq, ',' ORDER BY organization_id) FROM activity.source_streams WHERE source_stream = 'f3-s'));
