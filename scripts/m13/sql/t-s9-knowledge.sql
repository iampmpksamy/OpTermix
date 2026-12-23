-- M13-S9 (#114): knowledge fields, vector indexes per model, and the search functions (F2). Prints PASS or FAIL lines.
\pset footer off
\pset tuples_only on
\set A '0a000000-0000-7000-8000-00000000000a'
\set B '0b000000-0000-7000-8000-00000000000b'
\set UA '00000000-0000-7000-8000-0000000a0001'
\set OPA '00000000-0000-7000-8000-0000000a0003'
\set ADM '00000000-0000-7000-8000-000000000ad2'
-- VECTOR-SEARCH.md section 10 item 1
INSERT INTO knowledge.embedding_models (id, name, version, dimension, distance, runtime, status, created_at) VALUES
  ('0e000000-0000-7000-8000-0000000000e2', 'second', '16d', 16, 'l2', 'local', 'building', now()), ('0e000000-0000-7000-8000-0000000000e3', 'third', '768d', 768, 'inner_product', 'local', 'building', now());
SET SESSION AUTHORIZATION optermix_worker;
SELECT count(knowledge.create_model_index(id)) FROM knowledge.embedding_models WHERE status = 'building' \g /dev/null
RESET SESSION AUTHORIZATION;
SELECT proto.expect('S9.01', 'a vector index for each new model, over its own rows', 'vector(16)/vector_l2_ops,vector(768)/vector_ip_ops', (SELECT string_agg((regexp_match(indexdef, 'vector\(\d+\)'))[1] || '/' || (regexp_match(indexdef, 'vector_\w+_ops'))[1], ',' ORDER BY length(indexdef))
  FROM pg_indexes WHERE schemaname = 'knowledge' AND indexname LIKE 'emb\_hnsw\_0e%' AND indexdef LIKE '%WHERE (model_id = %'));
INSERT INTO knowledge.knowledge_embeddings (id, organization_id, chunk_id, model_id, model_version, dimension, embedding, created_at)
  SELECT uuidv7(), organization_id, id, '0e000000-0000-7000-8000-0000000000e2', '16d', 16, array_fill(0.5::real, ARRAY[16])::vector, now() FROM knowledge.knowledge_chunks WHERE organization_id = :'A' LIMIT 5;
SELECT proto.expect('S9.02', 'two models of different dimensions for the same chunk', '16,8', (SELECT string_agg(DISTINCT dimension::text, ',') FROM knowledge.knowledge_embeddings WHERE chunk_id IN (SELECT chunk_id FROM knowledge.knowledge_embeddings WHERE dimension = 16)));
SELECT proto.expect_try('S9.03', 'a second active model is refused', '23505', $$UPDATE knowledge.embedding_models SET status = 'active' WHERE name = 'second'$$);
CREATE TABLE proto.a2_events AS SELECT event_id FROM activity.activity_events WHERE client_id = '0a000000-0000-7000-8000-0000000000a2';
GRANT SELECT ON proto.a2_events TO optermix_app;
SELECT proto.expect('S9.04', 'control: client A2 has events', 'true', (SELECT (count(*) >= 100)::text FROM proto.a2_events));
-- Entries, sources, relations
INSERT INTO knowledge.knowledge_entries (id, organization_id, kind, title, body_md, generated, visibility, created_at, updated_at) VALUES
  ('0a000000-0000-7000-8000-000000000e01', :'A', 'note', 'a1', 'x', false, 'org', now(), now()), ('0a000000-0000-7000-8000-000000000e02', :'A', 'summary', 'a2', 'x', true, 'org', now(), now()),
  ('0b000000-0000-7000-8000-000000000e01', :'B', 'note', 'b1', 'x', false, 'org', now(), now());
INSERT INTO knowledge.knowledge_entry_sources VALUES (:'B', '0b000000-0000-7000-8000-000000000e01', uuidv7(), now());
SET SESSION AUTHORIZATION optermix_app;
BEGIN; SELECT proto.ctx(:'A', :'UA') \g /dev/null
SELECT proto.expect_try('S9.10', 'relate two own entries (control)', 'ACCEPTED', format('INSERT INTO knowledge.knowledge_relationships VALUES (%L, ''0a000000-0000-7000-8000-000000000e02'', ''0a000000-0000-7000-8000-000000000e01'', ''summarizes'')', :'A'));
SELECT proto.expect_try('S9.11', 'relate to an entry of B', '23503', format('INSERT INTO knowledge.knowledge_relationships VALUES (%L, ''0a000000-0000-7000-8000-000000000e01'', ''0b000000-0000-7000-8000-000000000e01'', ''x'')', :'A'));
SELECT proto.expect_try('S9.12', 'name a source for an entry of B', '23503', format('INSERT INTO knowledge.knowledge_entry_sources VALUES (%L, ''0b000000-0000-7000-8000-000000000e01'', uuidv7(), now())', :'A'));
SELECT proto.expect('S9.13', 'the sources of B are not visible', '0', (SELECT count(*)::text FROM knowledge.knowledge_entry_sources));
SELECT proto.expect_try('S9.14', 'the application cannot build indexes', '42501', $$SELECT knowledge.create_model_index('0e000000-0000-7000-8000-0000000000e2')$$);
-- Search functions: same answers as the policies
SELECT proto.expect('S9.20', 'owner of A: own rare word, not that of B', '1/0', (SELECT count(*) FROM activity.search_events('zebracornalpha', 10)) || '/' || (SELECT count(*) FROM activity.search_events('zebracornbravo', 10)));
SELECT proto.expect('S9.21', 'JSON value of A, not of B', '100/0', (SELECT count(*) FROM activity.search_event_payload('{"repository": "repo-a"}', 100)) || '/' || (SELECT count(*) FROM activity.search_event_payload('{"repository": "repo-b"}', 100)));
SELECT proto.expect('S9.22', 'chunks of A, not of B', '1/0', (SELECT count(*) FROM knowledge.search_chunks('quokkasecreta', 10)) || '/' || (SELECT count(*) FROM knowledge.search_chunks('quokkasecretb', 10)));
SELECT proto.expect('S9.23', 'at most 200 rows, none for a negative limit', '200/0', (SELECT count(*) FROM activity.search_events('nginx', 100000)) || '/' || (SELECT count(*) FROM activity.search_events('nginx', -1)));
SELECT proto.expect('S9.24', 'the first 200 are those the policies give', '0', (SELECT count(*)::text FROM (SELECT event_id FROM activity.search_events('nginx', 200) EXCEPT SELECT event_id FROM (SELECT event_id FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple', 'nginx') ORDER BY occurred_at DESC LIMIT 200) t) d));
COMMIT;
-- A member limited to client A1: both conditions, in every function
BEGIN; SELECT proto.ctx(:'A', :'OPA') \g /dev/null
SELECT proto.expect('S9.30', 'limited member: no event of client A2 by word or JSON', '0/0', (SELECT count(*) FROM activity.search_events('nginx', 200) s JOIN proto.a2_events a USING (event_id)) || '/' || (SELECT count(*) FROM activity.search_event_payload('{"repository": "repo-a"}', 200) s JOIN proto.a2_events a USING (event_id)));
COMMIT;
-- Nobody without access
BEGIN; SELECT proto.ctx(:'B', :'UA') \g /dev/null
SELECT proto.expect('S9.31', 'owner of the managing organization, context B', '0/0/0', (SELECT count(*) FROM activity.search_events('nginx', 10)) || '/' || (SELECT count(*) FROM activity.search_event_payload('{}', 10)) || '/' || (SELECT count(*) FROM knowledge.search_chunks('restart', 10))); COMMIT;
BEGIN; SELECT proto.ctx(:'A', :'ADM') \g /dev/null
SELECT proto.expect('S9.32', 'Instance Administrator without access', '0/0/0', (SELECT count(*) FROM activity.search_events('nginx', 10)) || '/' || (SELECT count(*) FROM activity.search_event_payload('{}', 10)) || '/' || (SELECT count(*) FROM knowledge.search_chunks('restart', 10))); COMMIT;
BEGIN; SELECT proto.ctx(:'A', '00000000-0000-7000-8000-0000000a0006') \g /dev/null
SELECT proto.expect('S9.33', 'removed member', '0/0/0', (SELECT count(*) FROM activity.search_events('nginx', 10)) || '/' || (SELECT count(*) FROM activity.search_event_payload('{}', 10)) || '/' || (SELECT count(*) FROM knowledge.search_chunks('restart', 10))); COMMIT;
SELECT proto.expect('S9.34', 'no context', '0/0/0', (SELECT count(*) FROM activity.search_events('nginx', 10)) || '/' || (SELECT count(*) FROM activity.search_event_payload('{}', 10)) || '/' || (SELECT count(*) FROM knowledge.search_chunks('restart', 10)));
RESET SESSION AUTHORIZATION;
SELECT proto.expect('S9.40', 'the search role reads two tables and writes nothing', 'activity.activity_events=r,knowledge.knowledge_chunks=r', (SELECT string_agg(c.oid::regclass || '=' || (SELECT string_agg(CASE a.privilege_type WHEN 'SELECT' THEN 'r' ELSE 'w' END, '') FROM aclexplode(c.relacl) a WHERE a.grantee = 'optermix_search'::regrole), ',' ORDER BY c.oid::regclass::text)
  FROM pg_class c WHERE EXISTS (SELECT 1 FROM aclexplode(c.relacl) a WHERE a.grantee = 'optermix_search'::regrole)));
SELECT proto.expect('S9.41', 'every function of the search role names the tenant and the client condition', '3/3', (SELECT count(*) || '/' || count(*) FILTER (WHERE prosrc LIKE '%optermix.read_org(%' AND prosrc LIKE '%optermix.visible_clients()%' AND prosecdef) FROM pg_proc WHERE proowner = 'optermix_search'::regrole));
SELECT proto.expect('S9.42', 'start-up check still finds nothing', 'none', proto.problems_after('SELECT 1'));
