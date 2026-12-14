-- The per-model HNSW index, built CONCURRENTLY as VECTOR-SEARCH.md section 3 says. Run as `postgres`
-- with SET ROLE to the owner (an index is created by the table owner). Not inside a transaction.
SET ROLE optermix_owner;
SET maintenance_work_mem = '64MB';
CREATE INDEX CONCURRENTLY emb_hnsw_e1 ON knowledge.knowledge_embeddings
  USING hnsw ((embedding::vector(16)) vector_cosine_ops) WHERE model_id = '0e000000-0000-7000-8000-0000000000e1';
RESET ROLE;
ANALYZE knowledge.knowledge_embeddings;
