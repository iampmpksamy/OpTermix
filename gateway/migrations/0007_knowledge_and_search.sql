-- OpTermix central database, migration 0007 (M13-S9, #114): the remaining knowledge fields, and search that uses its
-- index under row-level security (F2).
-- Runs in one transaction as optermix_migrator (scripts/m13/pg-migrate.sh). Never edit a migration that was released.
SET ROLE optermix_owner;
-- ---------- knowledge (POSTGRESQL-SCHEMA.md section 6.6, VECTOR-SEARCH.md section 3) ----------
-- A logical reference to the event: no foreign key into the partitioned table, so that retention can drop a month.
CREATE TABLE knowledge.knowledge_entry_sources (organization_id uuid NOT NULL, entry_id uuid NOT NULL, event_id uuid NOT NULL, event_received_at timestamptz NOT NULL,
  PRIMARY KEY (organization_id, entry_id, event_id),
  FOREIGN KEY (entry_id, organization_id) REFERENCES knowledge.knowledge_entries (id, organization_id) ON DELETE CASCADE);
CREATE TABLE knowledge.knowledge_relationships (organization_id uuid NOT NULL, from_entry_id uuid NOT NULL, to_entry_id uuid NOT NULL, relation text NOT NULL,
  PRIMARY KEY (organization_id, from_entry_id, to_entry_id, relation),
  FOREIGN KEY (from_entry_id, organization_id) REFERENCES knowledge.knowledge_entries (id, organization_id) ON DELETE CASCADE,
  FOREIGN KEY (to_entry_id, organization_id) REFERENCES knowledge.knowledge_entries (id, organization_id) ON DELETE CASCADE);
DO $$ DECLARE t text; BEGIN
  FOREACH t IN ARRAY ARRAY['knowledge.knowledge_entry_sources','knowledge.knowledge_relationships'] LOOP
    EXECUTE format('ALTER TABLE %s ENABLE ROW LEVEL SECURITY, FORCE ROW LEVEL SECURITY', t);
    EXECUTE format('CREATE POLICY t_select ON %s FOR SELECT TO optermix_app USING (organization_id = (SELECT optermix.read_org(''knowledge'')))', t);
    EXECUTE format('CREATE POLICY t_insert ON %s FOR INSERT TO optermix_app WITH CHECK (organization_id = (SELECT optermix.write_org()))', t);
    EXECUTE format('CREATE POLICY t_delete ON %s FOR DELETE TO optermix_app USING (organization_id = (SELECT optermix.write_org()))', t);
    EXECUTE format('CREATE POLICY w_all ON %s FOR ALL TO optermix_worker USING (organization_id = (SELECT optermix.setting_org())) WITH CHECK (organization_id = (SELECT optermix.setting_org()))', t);
    EXECUTE format('CREATE POLICY import ON %s FOR ALL TO optermix_migrator USING (true) WITH CHECK (true)', t);
    EXECUTE format('GRANT SELECT, INSERT, DELETE ON %s TO optermix_app, optermix_worker', t);
    EXECUTE format('GRANT SELECT, INSERT, UPDATE ON %s TO optermix_migrator', t);
  END LOOP; END $$;
CREATE UNIQUE INDEX one_active_model ON knowledge.embedding_models ((true)) WHERE status = 'active';
CREATE INDEX chunks_purge ON knowledge.knowledge_chunks (organization_id, source_received_at);
-- One vector index per model, over that model's rows only, so that models of different dimensions live side by side.
-- It blocks writes to the table while it is built: call it when the model is added, before it has rows.
CREATE FUNCTION knowledge.create_model_index(model uuid) RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE m record; i text := 'emb_hnsw_' || replace(model::text, '-', ''); BEGIN
  SELECT dimension, distance INTO m FROM knowledge.embedding_models WHERE id = model;
  IF NOT FOUND THEN RAISE EXCEPTION 'E_NOT_FOUND' USING ERRCODE = 'P0002'; END IF;
  EXECUTE format('CREATE INDEX IF NOT EXISTS %I ON knowledge.knowledge_embeddings USING hnsw ((embedding::public.vector(%s)) public.%I) WHERE model_id = %L',
    i, m.dimension, CASE m.distance WHEN 'cosine' THEN 'vector_cosine_ops' WHEN 'l2' THEN 'vector_l2_ops' ELSE 'vector_ip_ops' END, model);
  RETURN i;
END $$;
CREATE POLICY owner_read ON knowledge.embedding_models FOR SELECT TO optermix_owner USING (true);
REVOKE EXECUTE ON FUNCTION knowledge.create_model_index(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION knowledge.create_model_index(uuid) TO optermix_migrator, optermix_worker;

-- ---------- F2: search under row-level security ----------
-- Word and JSON matches are not LEAKPROOF, so under a policy PostgreSQL reads every row of the organization first. The
-- functions below run as optermix_search, whose own policy is open, and write the same tenant and client conditions
-- into the query, from the same checked context functions. The index leads with the organization.
-- RULE: every function of optermix_search carries BOTH conditions, a limit, and negative tests (t-s9-knowledge.sql).
DROP INDEX activity.ae_fts;
DROP INDEX activity.ae_payload;
DROP INDEX knowledge.chunks_fts;
CREATE INDEX ae_fts ON activity.activity_events USING gin (organization_id public.uuid_ops, search_tsv);
CREATE INDEX ae_payload ON activity.activity_events USING gin (organization_id public.uuid_ops, payload jsonb_path_ops);
CREATE INDEX chunks_fts ON knowledge.knowledge_chunks USING gin (organization_id public.uuid_ops, search_tsv);
CREATE POLICY search_definer ON activity.activity_events FOR SELECT TO optermix_search USING (true);
CREATE POLICY search_definer ON knowledge.knowledge_chunks FOR SELECT TO optermix_search USING (true);
GRANT SELECT ON activity.activity_events, knowledge.knowledge_chunks TO optermix_search;
GRANT CREATE ON SCHEMA activity, knowledge TO optermix_search;      -- only while these functions are made
RESET ROLE;
SET ROLE optermix_ctx;
GRANT EXECUTE ON FUNCTION optermix.read_org(text), optermix.visible_clients() TO optermix_search;
RESET ROLE;
SET ROLE optermix_search;
-- Planned for the word asked for: a common word walks the time index, a rare one the word index.
CREATE FUNCTION activity.search_events(q text, lim int) RETURNS TABLE (event_id uuid, received_at timestamptz, occurred_at timestamptz, event_type text, execution_machine_id uuid, search_text text)
  LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog SET plan_cache_mode = force_custom_plan AS $$
  SELECT e.event_id, e.received_at, e.occurred_at, e.event_type, e.execution_machine_id, e.search_text FROM activity.activity_events e
   WHERE e.organization_id = (SELECT optermix.read_org('activity'))
     AND (e.client_id IS NULL OR (SELECT optermix.visible_clients()) IS NULL OR e.client_id = ANY (CAST((SELECT optermix.visible_clients()) AS uuid[])))
     AND e.search_tsv @@ websearch_to_tsquery('simple', q)
   ORDER BY e.occurred_at DESC LIMIT least(greatest(lim, 0), 200) $$;
-- The planner expects 1 in 100 events to match any JSON value, so for a rare one it reads the whole organization in time
-- order (4.6 s at 1,000,000 events). Without plain index scans it starts from the matches.
CREATE FUNCTION activity.search_event_payload(doc jsonb, lim int) RETURNS TABLE (event_id uuid, received_at timestamptz, occurred_at timestamptz, event_type text, execution_machine_id uuid, payload jsonb)
  LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog SET enable_indexscan = off AS $$
  SELECT e.event_id, e.received_at, e.occurred_at, e.event_type, e.execution_machine_id, e.payload FROM activity.activity_events e
   WHERE e.organization_id = (SELECT optermix.read_org('activity'))
     AND (e.client_id IS NULL OR (SELECT optermix.visible_clients()) IS NULL OR e.client_id = ANY (CAST((SELECT optermix.visible_clients()) AS uuid[])))
     AND e.payload @> doc
   ORDER BY e.occurred_at DESC LIMIT least(greatest(lim, 0), 200) $$;
CREATE FUNCTION knowledge.search_chunks(q text, lim int) RETURNS TABLE (id uuid, kind text, sensitivity text, source_kind text, source_id uuid, occurred_at timestamptz, content text)
  LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog SET plan_cache_mode = force_custom_plan AS $$
  SELECT c.id, c.kind, c.sensitivity, c.source_kind, c.source_id, c.occurred_at, c.content FROM knowledge.knowledge_chunks c
   WHERE c.organization_id = (SELECT optermix.read_org('knowledge'))
     AND (c.client_id IS NULL OR (SELECT optermix.visible_clients()) IS NULL OR c.client_id = ANY (CAST((SELECT optermix.visible_clients()) AS uuid[])))
     AND c.search_tsv @@ websearch_to_tsquery('simple', q)
   ORDER BY ts_rank_cd(c.search_tsv, websearch_to_tsquery('simple', q)) DESC, c.occurred_at DESC LIMIT least(greatest(lim, 0), 200) $$;
REVOKE EXECUTE ON FUNCTION activity.search_events(text, int), activity.search_event_payload(jsonb, int), knowledge.search_chunks(text, int) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION activity.search_events(text, int), activity.search_event_payload(jsonb, int), knowledge.search_chunks(text, int) TO optermix_app;
RESET ROLE;
SET ROLE optermix_owner;
REVOKE CREATE ON SCHEMA activity, knowledge FROM optermix_search;
RESET ROLE;
