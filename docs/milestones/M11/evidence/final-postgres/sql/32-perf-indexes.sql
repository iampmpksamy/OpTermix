-- F2: the design's indexes, built after the load, timed. Run as `postgres` (SET ROLE to the table owner).
\set ON_ERROR_STOP 1
\timing on
SET ROLE optermix_owner;
SET maintenance_work_mem = '448MB';   -- below --shm-size 512m: a parallel build's shared memory must fit (first run failed at 768MB)
CREATE INDEX ae_org_time ON activity.activity_events (organization_id, occurred_at DESC);
CREATE INDEX ae_type ON activity.activity_events (organization_id, event_type, occurred_at DESC);
CREATE INDEX ae_fts ON activity.activity_events USING gin (search_tsv);
CREATE INDEX ae_payload ON activity.activity_events USING gin (payload jsonb_path_ops);
CREATE INDEX chunks_fts ON knowledge.knowledge_chunks USING gin (search_tsv);
CREATE INDEX chunks_scope ON knowledge.knowledge_chunks (organization_id, client_id, occurred_at DESC);
CREATE INDEX chunks_trgm ON knowledge.knowledge_chunks USING gin (content gin_trgm_ops);
CREATE INDEX emb_scope ON knowledge.knowledge_embeddings (organization_id, client_id, model_id);
-- VECTOR-SEARCH.md section 3: one HNSW partial expression index per model (m 16, ef_construction 64: pgvector defaults)
CREATE INDEX emb_hnsw_384 ON knowledge.knowledge_embeddings USING hnsw ((embedding::vector(384)) vector_cosine_ops)
  WHERE model_id = '0e000000-0000-7000-8000-000000000384';
-- the tenant-partitioned alternative: one HNSW index per partition
CREATE INDEX ebo_hnsw ON knowledge.embeddings_by_org USING hnsw ((embedding::vector(384)) vector_cosine_ops);
RESET ROLE;
VACUUM ANALYZE;
SELECT 'size ' || c.oid::regclass || ' ' || pg_size_pretty(pg_total_relation_size(c.oid)) || ' (' || pg_total_relation_size(c.oid) || ' bytes)'
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE n.nspname IN ('activity','knowledge') AND c.relkind IN ('r','p') AND NOT c.relispartition ORDER BY pg_total_relation_size(c.oid) DESC LIMIT 8;
SELECT 'index ' || c.relname || ' ' || pg_size_pretty(sum(pg_relation_size(i.indexrelid)))
  FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE n.nspname IN ('activity','knowledge') GROUP BY c.relname ORDER BY sum(pg_relation_size(i.indexrelid)) DESC LIMIT 12;
SELECT 'database size ' || pg_size_pretty(pg_database_size(current_database()));
