-- Row-level security and grants (POSTGRESQL-SCHEMA.md section 7). Run as `postgres`.
-- Every table (and every partition) in the seven schemas: ENABLE and FORCE row level security.
DO $$ DECLARE r record; BEGIN
  FOR r IN SELECT c.oid::regclass AS t FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
           WHERE n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform')
             AND c.relkind IN ('r','p') LOOP
    EXECUTE format('ALTER TABLE %s ENABLE ROW LEVEL SECURITY', r.t);
    EXECUTE format('ALTER TABLE %s FORCE ROW LEVEL SECURITY', r.t);
  END LOOP; END $$;

-- Tenant policy, template of section 7.3, on every parent table with an organization_id column.
-- With client_id: organization AND client_visible(client_id). Without: organization only.
DO $$ DECLARE r record; has_client boolean; pred text; BEGIN
  FOR r IN SELECT c.oid, c.oid::regclass AS t, c.relname FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
           WHERE n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform')
             AND c.relkind IN ('r','p') AND NOT c.relispartition
             AND EXISTS (SELECT 1 FROM pg_attribute a WHERE a.attrelid = c.oid AND a.attname = 'organization_id' AND NOT a.attisdropped) LOOP
    has_client := EXISTS (SELECT 1 FROM pg_attribute a WHERE a.attrelid = r.oid AND a.attname = 'client_id' AND NOT a.attisdropped);
    pred := 'organization_id = optermix.current_org()' || CASE WHEN has_client THEN ' AND optermix.client_visible(client_id)' ELSE '' END;
    EXECUTE format('CREATE POLICY tenant ON %s FOR ALL TO optermix_app, optermix_worker USING (%s) WITH CHECK (%s)', r.t, pred, pred);
  END LOOP; END $$;

-- Organization rows: only the organization of the context. managing_organization_id grants nothing (OD-4).
CREATE POLICY tenant ON identity.organizations FOR ALL TO optermix_app, optermix_worker
  USING (id = optermix.current_org()) WITH CHECK (id = optermix.current_org());
-- Person-level tables (no tenant column): the caller; users also through a membership of the current org.
CREATE POLICY self_or_member ON identity.users FOR SELECT TO optermix_app
  USING (id = optermix.current_user_id()
         OR EXISTS (SELECT 1 FROM identity.memberships m WHERE m.user_id = users.id AND m.organization_id = optermix.current_org()));
CREATE POLICY self_update ON identity.users FOR UPDATE TO optermix_app USING (id = optermix.current_user_id()) WITH CHECK (id = optermix.current_user_id());
CREATE POLICY self ON identity.devices FOR ALL TO optermix_app USING (user_id = optermix.current_user_id()) WITH CHECK (user_id = optermix.current_user_id());
CREATE POLICY self ON identity.authentication_sessions FOR ALL TO optermix_app USING (user_id = optermix.current_user_id()) WITH CHECK (user_id = optermix.current_user_id());
CREATE POLICY self ON identity.user_preferences FOR ALL TO optermix_app USING (user_id = optermix.current_user_id()) WITH CHECK (user_id = optermix.current_user_id());
CREATE POLICY self ON identity.pairing_windows FOR ALL TO optermix_app USING (opened_by_user_id = optermix.current_user_id()) WITH CHECK (opened_by_user_id = optermix.current_user_id());
CREATE POLICY via_window ON identity.pairing_requests FOR ALL TO optermix_app
  USING (EXISTS (SELECT 1 FROM identity.pairing_windows w WHERE w.id = window_id));
CREATE POLICY self ON identity.device_request_nonces FOR ALL TO optermix_app
  USING (EXISTS (SELECT 1 FROM identity.devices d WHERE d.id = device_id));
-- Reference data: read-only for everyone.
CREATE POLICY read_all ON identity.roles FOR SELECT TO optermix_app, optermix_worker USING (true);
CREATE POLICY read_all ON identity.role_permissions FOR SELECT TO optermix_app, optermix_worker USING (true);
CREATE POLICY read_all ON knowledge.embedding_models FOR SELECT TO optermix_app, optermix_worker USING (true);
CREATE POLICY read_all ON platform.hub_instance FOR SELECT TO optermix_app USING (true);
-- The worker claims outbox rows of every organization (section 7.1), then sets the tenant per job.
CREATE POLICY worker_claim ON synchronization.event_outbox FOR ALL TO optermix_worker USING (true) WITH CHECK (true);
-- The SQLite import runs as optermix_migrator through policies written TO it (section 7.1).
DO $$ DECLARE r record; BEGIN
  FOR r IN SELECT c.oid::regclass AS t FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
           WHERE n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform')
             AND c.relkind IN ('r','p') AND NOT c.relispartition LOOP
    EXECUTE format('CREATE POLICY import ON %s FOR ALL TO optermix_migrator USING (true) WITH CHECK (true)', r.t);
  END LOOP; END $$;

-- Grants. The app and worker get DML on parent tables only; audit tables INSERT and SELECT only; no TRUNCATE.
DO $$ DECLARE r record; BEGIN
  FOR r IN SELECT c.oid::regclass AS t, n.nspname, c.relname, c.relispartition FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
           WHERE n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform')
             AND c.relkind IN ('r','p') LOOP
    IF r.relispartition THEN CONTINUE; END IF;                         -- no grants on partitions (7.2 item 3)
    IF (r.nspname, r.relname) IN (('activity','security_audit_events'),('activity','event_batches')) THEN
      EXECUTE format('GRANT SELECT, INSERT ON %s TO optermix_app, optermix_worker', r.t);
    ELSIF (r.nspname, r.relname) IN (('identity','roles'),('identity','role_permissions'),('knowledge','embedding_models'),('platform','hub_instance'),('platform','schema_migrations')) THEN
      EXECUTE format('GRANT SELECT ON %s TO optermix_app, optermix_worker', r.t);
    ELSE
      EXECUTE format('GRANT SELECT, INSERT, UPDATE, DELETE ON %s TO optermix_app, optermix_worker', r.t);
    END IF;
    EXECUTE format('GRANT SELECT, INSERT, UPDATE ON %s TO optermix_migrator', r.t);
  END LOOP; END $$;
