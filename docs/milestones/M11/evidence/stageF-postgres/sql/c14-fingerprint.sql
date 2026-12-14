-- Check 14 helper: a fingerprint of one database, compared before and after dump + restore (run as postgres).
\pset footer off
\pset tuples_only on
SELECT 'rows ' || n.nspname || '.' || c.relname || ' = ' || (xpath('/row/n/text()', query_to_xml(format('SELECT count(*) AS n FROM %I.%I', n.nspname, c.relname), false, true, '')))[1]::text
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform') AND c.relkind = 'r' ORDER BY 1;
SELECT 'content md5 ' || t || ' = ' || h FROM (
  SELECT 'identity.devices' t, md5(string_agg(id::text || encode(public_key, 'hex') || public_key_fpr, ',' ORDER BY id)) h FROM identity.devices
  UNION ALL SELECT 'identity.users', md5(string_agg(id::text || coalesce(password_hash, ''), ',' ORDER BY id)) FROM identity.users
  UNION ALL SELECT 'activity.security_audit_events', md5(string_agg(encode(row_hash, 'hex'), ',' ORDER BY organization_id NULLS FIRST, chain_seq)) FROM activity.security_audit_events
  UNION ALL SELECT 'knowledge.knowledge_embeddings', md5(string_agg(id::text || embedding::text, ',' ORDER BY id)) FROM knowledge.knowledge_embeddings
  UNION ALL SELECT 'activity.activity_events', md5(string_agg(event_id::text || payload::text || occurred_at::text, ',' ORDER BY event_id)) FROM activity.activity_events) s;
SELECT 'rls enabled+forced relations = ' || count(*) FILTER (WHERE relrowsecurity AND relforcerowsecurity) || ' of ' || count(*)
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform') AND c.relkind IN ('r','p');
SELECT 'policies = ' || count(*) FROM pg_policies;
SELECT 'indexes = ' || count(*) || ', hnsw = ' || count(*) FILTER (WHERE indexdef LIKE '%USING hnsw%') || ', gin = ' || count(*) FILTER (WHERE indexdef LIKE '%USING gin%') FROM pg_indexes WHERE schemaname NOT IN ('pg_catalog','information_schema');
SELECT 'owners = ' || string_agg(DISTINCT pg_get_userbyid(relowner), ',') FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform') AND c.relkind IN ('r','p');
SELECT 'grants to optermix_app = ' || count(*) FROM information_schema.role_table_grants WHERE grantee = 'optermix_app';
SELECT 'extension vector ' || extversion FROM pg_extension WHERE extname = 'vector';
