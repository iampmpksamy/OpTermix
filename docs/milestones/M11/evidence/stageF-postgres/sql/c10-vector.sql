-- Check 10: vector similarity with the per-model HNSW partial expression index (dimension 16, cosine),
-- as optermix_app. Org A holds 1,000 of 20,000 embeddings (5 %), so the RLS filter removes most index hits.
\pset footer off
SELECT '[1]'::vector IS NOT NULL AS vector_library_loaded;  -- the hnsw.* settings exist once the library is loaded
SHOW hnsw.iterative_scan; SHOW hnsw.ef_search; SHOW hnsw.max_scan_tuples;
DROP TABLE IF EXISTS proto.recall;
CREATE TABLE proto.recall (run text, q int, k_returned int, overlap int, foreign_rows int);
GRANT INSERT, SELECT ON proto.recall TO optermix_app;
\c - optermix_app
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL AS ctx;
SELECT (SELECT array_agg(random() - 0.5)::real[] FROM generate_series(1,16))::vector::text AS q \gset
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY ON) SELECT id FROM knowledge.knowledge_embeddings WHERE model_id = '0e000000-0000-7000-8000-0000000000e1'
  ORDER BY embedding::vector(16) <=> :'q'::vector(16) LIMIT 10;
-- 50 random queries: HNSW top-10 (as the app, under RLS) against the exact top-10 (index scans off), overlap = recall@10
DO $$ DECLARE i int; qv vector(16); hn uuid[]; ex uuid[]; foreign_n int; BEGIN
  FOR i IN 1..50 LOOP
    qv := (SELECT array_agg(random() - 0.5)::real[] FROM generate_series(1,16))::vector(16);
    SELECT array_agg(id) INTO hn FROM (SELECT id FROM knowledge.knowledge_embeddings WHERE model_id = '0e000000-0000-7000-8000-0000000000e1' ORDER BY embedding::vector(16) <=> qv LIMIT 10) s;
    SELECT count(*) INTO foreign_n FROM knowledge.knowledge_embeddings WHERE id = ANY (hn) AND organization_id <> '0a000000-0000-7000-8000-00000000000a';
    SET LOCAL enable_indexscan = off; SET LOCAL enable_bitmapscan = off;
    SELECT array_agg(id) INTO ex FROM (SELECT id FROM knowledge.knowledge_embeddings WHERE model_id = '0e000000-0000-7000-8000-0000000000e1' ORDER BY embedding::vector(16) <=> qv LIMIT 10) s;
    SET LOCAL enable_indexscan = on; SET LOCAL enable_bitmapscan = on;
    INSERT INTO proto.recall VALUES (current_setting('hnsw.iterative_scan'), i, coalesce(array_length(hn, 1), 0), (SELECT count(*) FROM unnest(hn) h WHERE h = ANY (ex)), foreign_n);
  END LOOP; END $$;
SET LOCAL hnsw.iterative_scan = off;
DO $$ DECLARE i int; qv vector(16); hn uuid[]; ex uuid[]; foreign_n int; BEGIN
  FOR i IN 1..50 LOOP
    qv := (SELECT array_agg(random() - 0.5)::real[] FROM generate_series(1,16))::vector(16);
    SELECT array_agg(id) INTO hn FROM (SELECT id FROM knowledge.knowledge_embeddings WHERE model_id = '0e000000-0000-7000-8000-0000000000e1' ORDER BY embedding::vector(16) <=> qv LIMIT 10) s;
    SELECT count(*) INTO foreign_n FROM knowledge.knowledge_embeddings WHERE id = ANY (hn) AND organization_id <> '0a000000-0000-7000-8000-00000000000a';
    SET LOCAL enable_indexscan = off; SET LOCAL enable_bitmapscan = off;
    SELECT array_agg(id) INTO ex FROM (SELECT id FROM knowledge.knowledge_embeddings WHERE model_id = '0e000000-0000-7000-8000-0000000000e1' ORDER BY embedding::vector(16) <=> qv LIMIT 10) s;
    SET LOCAL enable_indexscan = on; SET LOCAL enable_bitmapscan = on;
    INSERT INTO proto.recall VALUES ('off', i, coalesce(array_length(hn, 1), 0), (SELECT count(*) FROM unnest(hn) h WHERE h = ANY (ex)), foreign_n);
  END LOOP; END $$;
COMMIT;
SELECT run AS iterative_scan, count(*) AS queries, round(avg(k_returned), 2) AS avg_rows_returned, min(k_returned) AS min_rows,
       round(avg(overlap) / 10.0, 3) AS recall_at_10_vs_exact, sum(foreign_rows) AS rows_of_other_orgs
  FROM proto.recall GROUP BY run ORDER BY run;
\echo '-- org B (18,000 rows) for comparison, and no context'
BEGIN; SELECT proto.ctx('0b000000-0000-7000-8000-00000000000b', '00000000-0000-7000-8000-0000000b0001') IS NOT NULL AS ctx;
SELECT 'org B top-10: rows=' || count(*) || ' foreign=' || count(*) FILTER (WHERE organization_id <> '0b000000-0000-7000-8000-00000000000b') FROM (SELECT organization_id FROM knowledge.knowledge_embeddings WHERE model_id = '0e000000-0000-7000-8000-0000000000e1' ORDER BY embedding::vector(16) <=> :'q'::vector(16) LIMIT 10) s;
COMMIT;
\echo '-- hybrid shape (VECTOR-SEARCH section 5): vector candidates joined to their chunk text, org A, a-operator limited to A1'
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0003', '0a000000-0000-7000-8000-0000000000a1') IS NOT NULL AS ctx;
SELECT 'hybrid rows=' || count(*) || ', clients seen=' || string_agg(DISTINCT coalesce(c.client_id::text, 'none'), ',') FROM (
  SELECT e.chunk_id FROM knowledge.knowledge_embeddings e WHERE e.model_id = '0e000000-0000-7000-8000-0000000000e1' ORDER BY e.embedding::vector(16) <=> :'q'::vector(16) LIMIT 20) v
  JOIN knowledge.knowledge_chunks c ON c.id = v.chunk_id WHERE c.search_tsv @@ to_tsquery('simple', 'nginx | backup | docker | disk');
COMMIT;
