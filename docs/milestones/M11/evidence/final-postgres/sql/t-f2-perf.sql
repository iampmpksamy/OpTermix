-- F2 measurements on the generated data set (30-perf-generate.sql, 32-perf-indexes.sql). Each line: median of 5
-- EXPLAIN (ANALYZE, BUFFERS) runs after one warm-up, as the role named. RLS is never disabled for the application
-- paths; "S0 superuser" lines are a LABELLED BASELINE ONLY (a superuser bypasses RLS).
\pset footer off
\pset tuples_only on
\set O1 '0f000000-0000-7000-8000-000000000001'
\set U1 '00000000-0000-7000-8000-0000000f0001'
\set O20 '0f000000-0000-7000-8000-000000000020'
\set U20 '00000000-0000-7000-8000-0000000f0020'
\set O40 '0f000000-0000-7000-8000-000000000040'
\set U40 '00000000-0000-7000-8000-0000000f0040'
SELECT 'rows: events ' || (SELECT count(*) FROM activity.activity_events) || ', org01 ' || (SELECT count(*) FROM activity.activity_events WHERE organization_id = :'O1')
    || ', org20 ' || (SELECT count(*) FROM activity.activity_events WHERE organization_id = :'O20') || ', org40 ' || (SELECT count(*) FROM activity.activity_events WHERE organization_id = :'O40')
    || '; chunks ' || (SELECT count(*) FROM knowledge.knowledge_chunks) || '; embeddings org01/org20/org40 '
    || (SELECT count(*) FILTER (WHERE organization_id = :'O1') || '/' || count(*) FILTER (WHERE organization_id = :'O20') || '/' || count(*) FILTER (WHERE organization_id = :'O40') FROM knowledge.knowledge_embeddings);
SELECT 'needle rows org01/org20: ' || count(*) FILTER (WHERE organization_id = :'O1') || '/' || count(*) FILTER (WHERE organization_id = :'O20')
    || '; restart rows org20: ' || (SELECT count(*) FROM activity.activity_events WHERE organization_id = :'O20' AND search_tsv @@ to_tsquery('simple', 'restart'))
  FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple', 'needle');
SELECT proname || ' leakproof=' || proleakproof FROM pg_proc WHERE proname IN ('ts_match_vq','jsonb_contains','texticlike','uuid_eq') ORDER BY 1;

\echo '== K: keyword search on activity_events (2,000,000 rows) =='
\echo '-- S0 superuser, explicit organization filter (LABELLED BASELINE, RLS bypassed)'
SELECT proto.measure('K1 S0 org01 count needle', format($$SELECT count(*) FROM activity.activity_events WHERE organization_id = %L AND search_tsv @@ to_tsquery('simple','needle')$$, :'O1'));
SELECT proto.measure('K2 S0 org20 count needle', format($$SELECT count(*) FROM activity.activity_events WHERE organization_id = %L AND search_tsv @@ to_tsquery('simple','needle')$$, :'O20'));
SELECT proto.measure('K3 S0 org20 latest 20 restart', format($$SELECT event_id FROM activity.activity_events WHERE organization_id = %L AND search_tsv @@ to_tsquery('simple','restart') ORDER BY occurred_at DESC LIMIT 20$$, :'O20'));
SELECT proto.measure('K4 S0 org01 latest 20 restart', format($$SELECT event_id FROM activity.activity_events WHERE organization_id = %L AND search_tsv @@ to_tsquery('simple','restart') ORDER BY occurred_at DESC LIMIT 20$$, :'O1'));
SELECT proto.measure('K5 S0 org01 payload repo-rare', format($$SELECT count(*) FROM activity.activity_events WHERE organization_id = %L AND payload @> '{"repository":"repo-rare"}'$$, :'O1'));
\c - optermix_app
\echo '-- R1 optermix_app under forced RLS, policy with InitPlan (organization_id = (SELECT optermix.read_org(...)))'
BEGIN; SELECT proto.ctx(:'O1', :'U1') \g /dev/null
SELECT proto.measure('K1 R1 org01 count needle', $$SELECT count(*) FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple','needle')$$);
SELECT proto.measure('K4 R1 org01 latest 20 restart', $$SELECT event_id FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple','restart') ORDER BY occurred_at DESC LIMIT 20$$);
SELECT proto.measure('K5 R1 org01 payload repo-rare', $$SELECT count(*) FROM activity.activity_events WHERE payload @> '{"repository":"repo-rare"}'$$);
SELECT 'K1 R1 answer ' || count(*) FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple','needle');
COMMIT;
BEGIN; SELECT proto.ctx(:'O20', :'U20') \g /dev/null
SELECT proto.measure('K2 R1 org20 count needle', $$SELECT count(*) FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple','needle')$$);
SELECT proto.measure('K3 R1 org20 latest 20 restart', $$SELECT event_id FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple','restart') ORDER BY occurred_at DESC LIMIT 20$$);
\echo '-- plan of K2 R1 (text):'
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT count(*) FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple','needle');
COMMIT;
\echo '-- D1 SECURITY DEFINER search functions (owner optermix_search, NOBYPASSRLS, tenant predicate inside), called by optermix_app'
BEGIN; SELECT proto.ctx(:'O1', :'U1') \g /dev/null
SELECT proto.measure('K1 D1 org01 count needle (function)', $$SELECT activity.count_events('needle')$$);
SELECT proto.measure('K4 D1 org01 latest 20 restart (function)', $$SELECT * FROM activity.search_events('restart', 20)$$);
SELECT proto.measure('K5 D1 org01 payload repo-rare (function)', $$SELECT activity.count_payload('{"repository":"repo-rare"}')$$);
SELECT 'K1 D1 answer ' || activity.count_events('needle') || ', K5 D1 answer ' || activity.count_payload('{"repository":"repo-rare"}');
COMMIT;
BEGIN; SELECT proto.ctx(:'O20', :'U20') \g /dev/null
SELECT proto.measure('K2 D1 org20 count needle (function)', $$SELECT activity.count_events('needle')$$);
SELECT proto.measure('K3 D1 org20 latest 20 restart (function)', $$SELECT * FROM activity.search_events('restart', 20)$$);
COMMIT;
BEGIN; SELECT proto.ctx(:'O1', '00000000-0000-7000-8000-000000000ad1') \g /dev/null
SELECT proto.expect('F2.N1', 'D1 function, Instance Administrator without membership or grant, context org01: needle count', '0', activity.count_events('needle')::text);
SELECT proto.expect('F2.N2', 'D1 function, same caller: latest restart rows', '0', (SELECT count(*)::text FROM activity.search_events('restart', 20)));
SELECT proto.expect('F2.N3', 'D1 trigram function, same caller', '0', (SELECT count(*)::text FROM knowledge.search_chunks_trgm('tiny', 20)));
COMMIT;
BEGIN; SELECT proto.ctx(NULL, NULL) \g /dev/null
SELECT proto.expect('F2.N4', 'D1 function without any context', '0', activity.count_events('needle')::text);
COMMIT;
\c - postgres
\echo '-- the D1 function body, run as its owner role with the same context, to show the plan inside the function'
BEGIN; SELECT set_config('optermix.org_id', :'O20', true), set_config('optermix.user_id', :'U20', true) \g /dev/null
SET LOCAL ROLE optermix_search;
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT count(*) FROM activity.activity_events e WHERE e.organization_id = (SELECT optermix.read_org('activity'))
  AND (e.client_id IS NULL OR (SELECT optermix.visible_clients()) IS NULL OR e.client_id = ANY (CAST((SELECT optermix.visible_clients()) AS uuid[]))) AND e.search_tsv @@ websearch_to_tsquery('simple', 'needle');
COMMIT;
\c - optermix_app_rowfn
\echo '-- R0 the stage F policy form: organization_id = optermix.read_org(...) evaluated per row (no InitPlan)'
BEGIN; SELECT proto.ctx(:'O20', :'U20') \g /dev/null
SELECT proto.measure('K2 R0 org20 count needle (row function policy)', $$SELECT count(*) FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple','needle')$$);
SELECT proto.measure('K3 R0 org20 latest 20 restart (row function policy)', $$SELECT event_id FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple','restart') ORDER BY occurred_at DESC LIMIT 20$$);
COMMIT;
BEGIN; SELECT proto.ctx(:'O1', :'U1') \g /dev/null
SELECT proto.measure('K1 R0 org01 count needle (row function policy)', $$SELECT count(*) FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple','needle')$$);
COMMIT;
\c - postgres
\echo '-- tenant-leading composite GIN index (btree_gin): (organization_id, search_tsv), built now'
\timing on
SET ROLE optermix_owner; SET maintenance_work_mem = '448MB';
CREATE INDEX ae_org_fts ON activity.activity_events USING gin (organization_id, search_tsv);
RESET ROLE;
\timing off
ANALYZE activity.activity_events;
SELECT 'index ae_org_fts ' || pg_size_pretty(sum(pg_relation_size(i.indexrelid))) FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid WHERE c.relname LIKE 'activity_events_%org%fts%' OR c.relname = 'ae_org_fts';
SELECT proto.measure('K2 S0+ org20 count needle, composite index present', format($$SELECT count(*) FROM activity.activity_events WHERE organization_id = %L AND search_tsv @@ to_tsquery('simple','needle')$$, :'O20'));
SELECT proto.measure('K3 S0+ org20 latest 20 restart, composite index present', format($$SELECT event_id FROM activity.activity_events WHERE organization_id = %L AND search_tsv @@ to_tsquery('simple','restart') ORDER BY occurred_at DESC LIMIT 20$$, :'O20'));
\c - optermix_app
BEGIN; SELECT proto.ctx(:'O20', :'U20') \g /dev/null
SELECT proto.measure('K2 R1+ org20 count needle, composite index present', $$SELECT count(*) FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple','needle')$$);
SELECT proto.measure('K2 D1+ org20 count needle (function), composite index present', $$SELECT activity.count_events('needle')$$);
SELECT proto.measure('K3 D1+ org20 latest 20 restart (function), composite index present', $$SELECT * FROM activity.search_events('restart', 20)$$);
COMMIT;
BEGIN; SELECT proto.ctx(:'O1', :'U1') \g /dev/null
SELECT proto.measure('K1 D1+ org01 count needle (function), composite index present', $$SELECT activity.count_events('needle')$$);
SELECT proto.measure('K4 D1+ org01 latest 20 restart (function), composite index present', $$SELECT * FROM activity.search_events('restart', 20)$$);
COMMIT;
\c - postgres
BEGIN; SELECT set_config('optermix.org_id', :'O20', true), set_config('optermix.user_id', :'U20', true) \g /dev/null
SET LOCAL ROLE optermix_search;
\echo '-- plan inside the function with the composite index present:'
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT count(*) FROM activity.activity_events e WHERE e.organization_id = (SELECT optermix.read_org('activity'))
  AND (e.client_id IS NULL OR (SELECT optermix.visible_clients()) IS NULL OR e.client_id = ANY (CAST((SELECT optermix.visible_clients()) AS uuid[]))) AND e.search_tsv @@ websearch_to_tsquery('simple', 'needle');
COMMIT;
\echo '-- L1 COMPARISON ONLY: ts_match_vq and jsonb_contains marked LEAKPROOF by the superuser (a catalog change; reverted below)'
ALTER FUNCTION pg_catalog.ts_match_vq(tsvector, tsquery) LEAKPROOF;
ALTER FUNCTION pg_catalog.jsonb_contains(jsonb, jsonb) LEAKPROOF;
\c - optermix_app
BEGIN; SELECT proto.ctx(:'O20', :'U20') \g /dev/null
SELECT proto.measure('K2 L1 org20 count needle (operator marked LEAKPROOF)', $$SELECT count(*) FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple','needle')$$);
SELECT proto.measure('K3 L1 org20 latest 20 restart (operator marked LEAKPROOF)', $$SELECT event_id FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple','restart') ORDER BY occurred_at DESC LIMIT 20$$);
COMMIT;
BEGIN; SELECT proto.ctx(:'O1', :'U1') \g /dev/null
SELECT proto.measure('K1 L1 org01 count needle (operator marked LEAKPROOF)', $$SELECT count(*) FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple','needle')$$);
SELECT proto.measure('K5 L1 org01 payload repo-rare (operator marked LEAKPROOF)', $$SELECT count(*) FROM activity.activity_events WHERE payload @> '{"repository":"repo-rare"}'$$);
COMMIT;
\c - postgres
ALTER FUNCTION pg_catalog.ts_match_vq(tsvector, tsquery) NOT LEAKPROOF;
ALTER FUNCTION pg_catalog.jsonb_contains(jsonb, jsonb) NOT LEAKPROOF;
SELECT 'reverted: ' || string_agg(proname || ' leakproof=' || proleakproof, ', ') FROM pg_proc WHERE proname IN ('ts_match_vq','jsonb_contains');

\echo '== V: vector search, 120,000 embeddings of 384 dimensions, HNSW (m 16, ef_construction 64), ef_search 40 =='
SELECT '[1]'::vector IS NOT NULL \g /dev/null
\c - optermix_app
SELECT '[1]'::vector IS NOT NULL \g /dev/null
\echo '-- G: one global HNSW index (VECTOR-SEARCH.md), RLS filters after the index; P: LIST partitions by organization, HNSW per partition'
BEGIN; SELECT proto.ctx(:'O1', :'U1') \g /dev/null
SELECT 'V org01 G strict_order    ' || proto.recall('knowledge.knowledge_embeddings', $$model_id = '0e000000-0000-7000-8000-000000000384'$$, 'strict_order', 20000, 20)::text;
SELECT 'V org01 P strict_order    ' || proto.recall('knowledge.embeddings_by_org', 'true', 'strict_order', 20000, 20)::text;
COMMIT;
BEGIN; SELECT proto.ctx(:'O20', :'U20') \g /dev/null
SELECT 'V org20 G off             ' || proto.recall('knowledge.knowledge_embeddings', $$model_id = '0e000000-0000-7000-8000-000000000384'$$, 'off', 20000, 20)::text;
SELECT 'V org20 G strict_order    ' || proto.recall('knowledge.knowledge_embeddings', $$model_id = '0e000000-0000-7000-8000-000000000384'$$, 'strict_order', 20000, 20)::text;
SELECT 'V org20 G relaxed_order   ' || proto.recall('knowledge.knowledge_embeddings', $$model_id = '0e000000-0000-7000-8000-000000000384'$$, 'relaxed_order', 20000, 20)::text;
SELECT 'V org20 P strict_order    ' || proto.recall('knowledge.embeddings_by_org', 'true', 'strict_order', 20000, 20)::text;
COMMIT;
BEGIN; SELECT proto.ctx(:'O40', :'U40') \g /dev/null
SELECT 'V org40 G strict_order    ' || proto.recall('knowledge.knowledge_embeddings', $$model_id = '0e000000-0000-7000-8000-000000000384'$$, 'strict_order', 20000, 20)::text;
SELECT 'V org40 G strict 100000   ' || proto.recall('knowledge.knowledge_embeddings', $$model_id = '0e000000-0000-7000-8000-000000000384'$$, 'strict_order', 100000, 20)::text;
SELECT 'V org40 P strict_order    ' || proto.recall('knowledge.embeddings_by_org', 'true', 'strict_order', 20000, 20)::text;
COMMIT;
\echo '-- one EXPLAIN (ANALYZE, BUFFERS) per variant, org20, a fixed query vector'
BEGIN; SELECT proto.ctx(:'O20', :'U20') \g /dev/null
SELECT (SELECT array_agg(round((random() - 0.5)::numeric, 4)) FROM generate_series(1, 384))::text AS qv \gset
SELECT proto.measure('V org20 G strict_order (median of 5)', format($$SELECT id FROM knowledge.knowledge_embeddings WHERE model_id = '0e000000-0000-7000-8000-000000000384' ORDER BY embedding::vector(384) <=> %L::real[]::vector(384) LIMIT 10$$, :'qv'));
SELECT proto.measure('V org20 P strict_order (median of 5)', format($$SELECT id FROM knowledge.embeddings_by_org ORDER BY embedding::vector(384) <=> %L::real[]::vector(384) LIMIT 10$$, :'qv'));
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT id FROM knowledge.embeddings_by_org ORDER BY embedding::vector(384) <=> :'qv'::real[]::vector(384) LIMIT 10;
COMMIT;
BEGIN; SELECT proto.ctx(:'O1', '00000000-0000-7000-8000-000000000ad1') \g /dev/null
SELECT proto.expect('F2.N5', 'vector, Instance Administrator without grant, context org01: global and partitioned top-10', '0/0',
  (SELECT (SELECT count(*) FROM (SELECT 1 FROM knowledge.knowledge_embeddings WHERE model_id = '0e000000-0000-7000-8000-000000000384' ORDER BY embedding::vector(384) <=> :'qv'::real[]::vector(384) LIMIT 10) a)
       || '/' || (SELECT count(*) FROM (SELECT 1 FROM knowledge.embeddings_by_org ORDER BY embedding::vector(384) <=> :'qv'::real[]::vector(384) LIMIT 10) b)));
COMMIT;
\c - postgres
SELECT proto.measure('V org20 S0 exact scan, explicit filter (LABELLED BASELINE)', format($$SELECT id FROM knowledge.knowledge_embeddings WHERE organization_id = %L ORDER BY embedding::vector(384) <=> %L::real[]::vector(384) LIMIT 10$$, :'O20', :'qv'));
SELECT 'database size ' || pg_size_pretty(pg_database_size(current_database())) || ' (' || pg_database_size(current_database()) || ' bytes)';

\echo '== P: a per-tenant PARTIAL index (organization 20 only) =='
SET ROLE optermix_owner;
CREATE INDEX ae_fts_org20 ON activity.activity_events USING gin (search_tsv) WHERE organization_id = '0f000000-0000-7000-8000-000000000020';
RESET ROLE;
ANALYZE activity.activity_events;
SELECT proto.measure('K2 S0 org20 needle, literal org filter, partial index present (LABELLED BASELINE)', format($$SELECT count(*) FROM activity.activity_events WHERE organization_id = %L AND search_tsv @@ to_tsquery('simple','needle')$$, :'O20'));
\c - optermix_app
BEGIN; SELECT proto.ctx(:'O20', :'U20') \g /dev/null
SELECT proto.measure('K2 R1 org20 needle under RLS, partial index present', $$SELECT count(*) FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple','needle')$$);
SELECT proto.measure('K2 D1 org20 needle (function), partial index present', $$SELECT activity.count_events('needle')$$);
COMMIT;
\c - postgres
SET ROLE optermix_owner; DROP INDEX activity.ae_fts_org20; RESET ROLE;
