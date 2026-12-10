-- M11 final validation: context functions, row-level security, grants, security journal triggers.
-- Run as `postgres` after 02-schema.sql.

-- ---------- F5: the organization context is checked, not trusted ----------
-- These functions run as optermix_ctx (SECURITY DEFINER, NOBYPASSRLS). They see only the current user's own
-- rows through the ctx_* policies below, so they cannot read tenant content and cannot recurse into the
-- tenant policies. A policy calls them inside a scalar sub-select, "(SELECT optermix.read_org('x'))", so the
-- planner evaluates them once per statement (an InitPlan), not once per row (F2 measurement, RESULTS.md).
CREATE FUNCTION optermix.member_org() RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
  SELECT m.organization_id FROM identity.memberships m JOIN identity.users u ON u.id = m.user_id
   WHERE m.user_id = optermix.setting_user() AND m.organization_id = optermix.setting_org()
     AND m.status = 'active' AND m.revoked_at IS NULL AND u.status = 'active' $$;
-- read access to one data class (schema name): an active member, or an Instance Administrator with a live,
-- audited emergency-access row whose scope names that class (OD-9). Read-only: write_org() never accepts it.
CREATE FUNCTION optermix.read_org(data_class text) RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
  SELECT coalesce(optermix.member_org(),
    (SELECT e.organization_id FROM identity.emergency_access e JOIN identity.users u ON u.id = e.user_id
      WHERE e.user_id = optermix.setting_user() AND e.organization_id = optermix.setting_org()
        AND u.is_instance_admin AND u.status = 'active' AND e.ended_at IS NULL
        AND statement_timestamp() >= e.started_at AND statement_timestamp() < e.expires_at
        AND data_class = ANY (e.scope) LIMIT 1)) $$;
CREATE FUNCTION optermix.write_org() RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
  SELECT optermix.member_org() $$;
-- client groups the member is limited to (identity.membership_clients); NULL = every client of the
-- organization. Taken from the membership, no longer from a request setting (stage F trusted optermix.client_ids).
CREATE FUNCTION optermix.visible_clients() RETURNS uuid[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
  SELECT CASE WHEN count(mc.client_id) = 0 THEN NULL ELSE array_agg(mc.client_id) END
    FROM identity.memberships m JOIN identity.membership_clients mc ON mc.membership_id = m.id
   WHERE m.user_id = optermix.setting_user() AND m.organization_id = optermix.setting_org() AND m.status = 'active' AND m.revoked_at IS NULL $$;
-- OD-9 emergency access: only an active Instance Administrator, with a reason, a time limit and a scope; the
-- audit event is written in the same transaction (the foreign key makes a grant without it impossible).
CREATE FUNCTION optermix.grant_emergency_access(org uuid, reason text, minutes int, scope text[]) RETURNS uuid
  LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE me uuid := optermix.setting_user(); ok boolean; ph bytea; sq bigint; aid uuid := uuidv7(); rcv timestamptz := clock_timestamp();
        doc jsonb; rh bytea; gid uuid := uuidv7();
BEGIN
  SELECT u.is_instance_admin AND u.status = 'active' INTO ok FROM identity.users u WHERE u.id = me;
  IF NOT coalesce(ok, false) THEN RAISE EXCEPTION 'E_NOT_INSTANCE_ADMIN' USING ERRCODE = '42501'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(org::text, 0));            -- one writer per organization chain
  SELECT a.row_hash, a.chain_seq INTO ph, sq FROM activity.security_audit_events a WHERE a.organization_id = org ORDER BY a.chain_seq DESC LIMIT 1;
  sq := coalesce(sq, 0) + 1;
  doc := jsonb_build_object('id', aid, 'occurred_at_ms', (extract(epoch FROM rcv) * 1000)::bigint, 'organization_id', org,
           'event_type', 'emergency_access.granted', 'outcome', 'success', 'actor_kind', 'user', 'actor_user_id', me,
           'detail', jsonb_build_object('grant_id', gid, 'reason', reason, 'minutes', minutes, 'scope', scope), 'chain_seq', sq);
  rh := sha256(coalesce(ph, ''::bytea) || convert_to(doc::text, 'UTF8'));
  INSERT INTO activity.security_audit_events (id, received_at, occurred_at, organization_id, event_type, outcome, actor_kind, actor_user_id,
    detail, chain_seq, prev_hash, row_hash)
  VALUES (aid, rcv, rcv, org, 'emergency_access.granted', 'success', 'user', me, doc->'detail', sq, ph, rh);
  INSERT INTO identity.emergency_access (id, organization_id, user_id, reason, scope, started_at, expires_at, audit_event_id, audit_received_at)
  VALUES (gid, org, me, reason, scope, rcv, rcv + make_interval(mins => minutes), aid, rcv);
  RETURN gid;
END $$;
ALTER FUNCTION optermix.member_org() OWNER TO optermix_ctx;
ALTER FUNCTION optermix.read_org(text) OWNER TO optermix_ctx;
ALTER FUNCTION optermix.write_org() OWNER TO optermix_ctx;
ALTER FUNCTION optermix.visible_clients() OWNER TO optermix_ctx;
ALTER FUNCTION optermix.grant_emergency_access(uuid, text, int, text[]) OWNER TO optermix_ctx;
REVOKE EXECUTE ON FUNCTION optermix.grant_emergency_access(uuid, text, int, text[]) FROM PUBLIC;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA optermix TO optermix_app, optermix_worker, optermix_migrator, optermix_ctx, optermix_search;

-- ---------- security journal triggers (rollback security) ----------
CREATE FUNCTION platform.journal_trg() RETURNS trigger LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE n jsonb; o jsonb; r jsonb; k text; org uuid; uid uuid; sid text; wire text; pfx text;
BEGIN
  IF current_user = 'optermix_migrator' THEN RETURN NULL; END IF;              -- the import itself is not a post-T0 change
  n := CASE WHEN TG_OP <> 'DELETE' THEN to_jsonb(NEW) END;
  o := CASE WHEN TG_OP <> 'INSERT' THEN to_jsonb(OLD) END;
  r := coalesce(n, o);
  org := (r->>'organization_id')::uuid;
  CASE TG_TABLE_NAME
    WHEN 'devices' THEN
      uid := (r->>'user_id')::uuid; sid := r->>'id'; pfx := 'dv_';
      k := CASE WHEN TG_OP = 'INSERT' THEN 'device_added' WHEN TG_OP = 'DELETE' THEN 'device_deleted'
                WHEN o->>'revoked_at' IS NULL AND n->>'revoked_at' IS NOT NULL THEN 'device_revoked'
                WHEN o->>'revoked_at' IS NOT NULL AND n->>'revoked_at' IS NULL THEN 'device_unrevoked'
                WHEN (n->>'public_key', n->>'prev_public_key', n->>'prev_valid_until') IS DISTINCT FROM (o->>'public_key', o->>'prev_public_key', o->>'prev_valid_until') THEN 'device_key_rotated'
                WHEN n->>'expires_at' IS DISTINCT FROM o->>'expires_at' OR n->>'scopes' IS DISTINCT FROM o->>'scopes' THEN 'device_credential_changed'
                WHEN (n - 'last_seen_at' - 'last_ip') = (o - 'last_seen_at' - 'last_ip') THEN NULL
                ELSE 'device_changed' END;
    WHEN 'authentication_sessions' THEN
      uid := (r->>'user_id')::uuid; sid := r->>'token_hash';
      k := CASE WHEN TG_OP = 'INSERT' THEN 'session_added' WHEN TG_OP = 'DELETE' THEN 'session_deleted'
                WHEN o->>'revoked_at' IS NULL AND n->>'revoked_at' IS NOT NULL THEN 'session_revoked'
                WHEN (n - 'last_seen_at') = (o - 'last_seen_at') THEN NULL ELSE 'session_changed' END;
    WHEN 'users' THEN
      uid := (r->>'id')::uuid; sid := r->>'id';
      k := CASE WHEN TG_OP = 'INSERT' THEN 'user_added' WHEN TG_OP = 'DELETE' THEN 'user_deleted'
                WHEN n->>'password_hash' IS DISTINCT FROM o->>'password_hash' THEN 'password_changed'
                WHEN n->>'status' IS DISTINCT FROM o->>'status' THEN 'user_status_changed'
                WHEN n->>'is_instance_admin' IS DISTINCT FROM o->>'is_instance_admin' THEN 'instance_admin_changed'
                ELSE 'user_changed' END;
    WHEN 'memberships' THEN
      uid := (r->>'user_id')::uuid; sid := r->>'id';
      k := CASE WHEN TG_OP = 'INSERT' THEN 'membership_added' WHEN TG_OP = 'DELETE' THEN 'membership_removed'
                WHEN (o->>'revoked_at' IS NULL AND n->>'revoked_at' IS NOT NULL) OR (o->>'status' = 'active' AND n->>'status' <> 'active') THEN 'membership_removed'
                WHEN n->>'role_code' IS DISTINCT FROM o->>'role_code' THEN 'membership_role_changed' ELSE 'membership_changed' END;
    WHEN 'machine_grants' THEN
      uid := (r->>'grantee_user_id')::uuid; sid := r->>'id';
      k := CASE WHEN TG_OP = 'INSERT' THEN 'grant_issued' WHEN TG_OP = 'DELETE' THEN 'grant_deleted'
                WHEN o->>'revoked_at' IS NULL AND n->>'revoked_at' IS NOT NULL THEN 'grant_revoked' ELSE 'grant_changed' END;
    WHEN 'service_identities' THEN
      sid := r->>'id';
      k := CASE WHEN TG_OP = 'INSERT' THEN 'service_identity_added' WHEN TG_OP = 'DELETE' THEN 'service_identity_deleted'
                WHEN o->>'revoked_at' IS NULL AND n->>'revoked_at' IS NOT NULL THEN 'service_identity_revoked' ELSE 'service_identity_changed' END;
    WHEN 'credential_references' THEN
      sid := r->>'id';
      k := CASE WHEN TG_OP = 'INSERT' THEN 'credential_added' WHEN TG_OP = 'DELETE' THEN 'credential_deleted'
                WHEN o->>'revoked_at' IS NULL AND n->>'revoked_at' IS NOT NULL THEN 'credential_revoked'
                WHEN n->>'rotated_at' IS DISTINCT FROM o->>'rotated_at' THEN 'credential_rotated' ELSE 'credential_changed' END;
    WHEN 'emergency_access' THEN
      uid := (r->>'user_id')::uuid; sid := r->>'id';
      k := CASE WHEN TG_OP = 'INSERT' THEN 'emergency_access_granted' WHEN n->>'ended_at' IS NOT NULL AND o->>'ended_at' IS NULL THEN 'emergency_access_ended'
                ELSE 'emergency_access_changed' END;
  END CASE;
  IF k IS NULL THEN RETURN NULL; END IF;                                        -- last-seen bookkeeping only
  IF pfx IS NOT NULL THEN wire := optermix.uuid_to_wire(sid::uuid, pfx, r->>'legacy_id'); END IF;
  INSERT INTO platform.security_journal (organization_id, kind, subject_table, subject_id, subject_wire_id, user_id, actor_user_id, detail)
  VALUES (org, k, TG_TABLE_SCHEMA || '.' || TG_TABLE_NAME, sid, wire, uid, optermix.setting_user(),
          jsonb_build_object('op', TG_OP, 'new', n, 'old', o));
  RETURN NULL;
END $$;
ALTER FUNCTION platform.journal_trg() OWNER TO optermix_owner;
DO $$ DECLARE t text; BEGIN
  FOREACH t IN ARRAY ARRAY['identity.devices','identity.authentication_sessions','identity.users','identity.memberships',
                           'infrastructure.machine_grants','identity.service_identities','infrastructure.credential_references','identity.emergency_access'] LOOP
    EXECUTE format('CREATE TRIGGER security_journal AFTER INSERT OR UPDATE OR DELETE ON %s FOR EACH ROW EXECUTE FUNCTION platform.journal_trg()', t);
  END LOOP; END $$;

-- ---------- ENABLE and FORCE row level security on every table and partition ----------
DO $$ DECLARE r record; BEGIN
  FOR r IN SELECT c.oid::regclass AS t FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
           WHERE n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform')
             AND c.relkind IN ('r','p') LOOP
    EXECUTE format('ALTER TABLE %s ENABLE ROW LEVEL SECURITY', r.t);
    EXECUTE format('ALTER TABLE %s FORCE ROW LEVEL SECURITY', r.t);
  END LOOP; END $$;

-- ---------- tenant policies: read through read_org(<schema>), write only as an active member ----------
DO $$ DECLARE r record; has_client boolean; cp text; rd text; wr text; wk text; BEGIN
  FOR r IN SELECT c.oid, c.oid::regclass AS t, n.nspname, c.relname FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
           WHERE n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform')
             AND c.relkind IN ('r','p') AND NOT c.relispartition
             AND (n.nspname, c.relname) NOT IN (('identity','emergency_access'),('platform','security_journal'),('platform','retention_policies'))
             AND EXISTS (SELECT 1 FROM pg_attribute a WHERE a.attrelid = c.oid AND a.attname = 'organization_id' AND NOT a.attisdropped) LOOP
    has_client := EXISTS (SELECT 1 FROM pg_attribute a WHERE a.attrelid = r.oid AND a.attname = 'client_id' AND NOT a.attisdropped);
    cp := CASE WHEN has_client THEN ' AND (client_id IS NULL OR (SELECT optermix.visible_clients()) IS NULL OR client_id = ANY (CAST((SELECT optermix.visible_clients()) AS uuid[])))' ELSE '' END;
    rd := format('organization_id = (SELECT optermix.read_org(%L))', r.nspname) || cp;
    wr := 'organization_id = (SELECT optermix.write_org())' || cp;
    wk := 'organization_id = (SELECT optermix.setting_org())';              -- the internal worker role: context set per job
    EXECUTE format('CREATE POLICY t_select ON %s FOR SELECT TO optermix_app USING (%s)', r.t, rd);
    IF (r.nspname, r.relname) = ('activity','security_audit_events') THEN
      EXECUTE format('CREATE POLICY t_insert ON %s FOR INSERT TO optermix_app WITH CHECK (%s)', r.t, wr);
    ELSE
      EXECUTE format('CREATE POLICY t_insert ON %s FOR INSERT TO optermix_app WITH CHECK (%s)', r.t, wr);
      EXECUTE format('CREATE POLICY t_update ON %s FOR UPDATE TO optermix_app USING (%s) WITH CHECK (%s)', r.t, wr, wr);
      EXECUTE format('CREATE POLICY t_delete ON %s FOR DELETE TO optermix_app USING (%s)', r.t, wr);
    END IF;
    EXECUTE format('CREATE POLICY w_all ON %s FOR ALL TO optermix_worker USING (%s) WITH CHECK (%s)', r.t, wk, wk);
  END LOOP; END $$;
CREATE POLICY t_select ON identity.organizations FOR SELECT TO optermix_app USING (id = (SELECT optermix.read_org('identity')));
CREATE POLICY t_update ON identity.organizations FOR UPDATE TO optermix_app USING (id = (SELECT optermix.write_org())) WITH CHECK (id = (SELECT optermix.write_org()));
CREATE POLICY w_all ON identity.organizations FOR SELECT TO optermix_worker USING (id = (SELECT optermix.setting_org()));
CREATE POLICY t_select ON identity.emergency_access FOR SELECT TO optermix_app USING (organization_id = (SELECT optermix.read_org('identity')));
-- person-level tables
CREATE POLICY self_or_member ON identity.users FOR SELECT TO optermix_app
  USING (id = optermix.setting_user()
         OR EXISTS (SELECT 1 FROM identity.memberships m WHERE m.user_id = users.id AND m.organization_id = (SELECT optermix.read_org('identity'))));
CREATE POLICY self_update ON identity.users FOR UPDATE TO optermix_app USING (id = optermix.setting_user()) WITH CHECK (id = optermix.setting_user());
CREATE POLICY self ON identity.devices FOR ALL TO optermix_app USING (user_id = optermix.setting_user()) WITH CHECK (user_id = optermix.setting_user());
CREATE POLICY self ON identity.authentication_sessions FOR ALL TO optermix_app USING (user_id = optermix.setting_user()) WITH CHECK (user_id = optermix.setting_user());
CREATE POLICY self ON identity.user_preferences FOR ALL TO optermix_app USING (user_id = optermix.setting_user()) WITH CHECK (user_id = optermix.setting_user());
CREATE POLICY self ON identity.pairing_windows FOR ALL TO optermix_app USING (opened_by_user_id = optermix.setting_user()) WITH CHECK (opened_by_user_id = optermix.setting_user());
CREATE POLICY via_window ON identity.pairing_requests FOR ALL TO optermix_app USING (EXISTS (SELECT 1 FROM identity.pairing_windows w WHERE w.id = window_id));
CREATE POLICY self ON identity.device_request_nonces FOR ALL TO optermix_app USING (EXISTS (SELECT 1 FROM identity.devices d WHERE d.id = device_id));
-- reference data
CREATE POLICY read_all ON identity.roles FOR SELECT TO optermix_app, optermix_worker USING (true);
CREATE POLICY read_all ON identity.role_permissions FOR SELECT TO optermix_app, optermix_worker USING (true);
CREATE POLICY read_all ON knowledge.embedding_models FOR SELECT TO optermix_app, optermix_worker USING (true);
CREATE POLICY read_all ON platform.hub_instance FOR SELECT TO optermix_app USING (true);
CREATE POLICY worker_claim ON synchronization.event_outbox FOR ALL TO optermix_worker USING (true) WITH CHECK (true);
-- the journal: anyone writing a security change appends; only the migrator / rollback tool reads
CREATE POLICY append ON platform.security_journal FOR INSERT TO optermix_app, optermix_worker, optermix_ctx WITH CHECK (true);
-- optermix_ctx: its own rows only, for the context functions
CREATE POLICY ctx_self ON identity.memberships FOR SELECT TO optermix_ctx USING (user_id = optermix.setting_user());
CREATE POLICY ctx_self ON identity.users FOR SELECT TO optermix_ctx USING (id = optermix.setting_user());
CREATE POLICY ctx_self ON identity.membership_clients FOR SELECT TO optermix_ctx
  USING (EXISTS (SELECT 1 FROM identity.memberships m WHERE m.id = membership_id AND m.user_id = optermix.setting_user()));
CREATE POLICY ctx_self ON identity.emergency_access FOR SELECT TO optermix_ctx USING (user_id = optermix.setting_user());
CREATE POLICY ctx_insert ON identity.emergency_access FOR INSERT TO optermix_ctx WITH CHECK (user_id = optermix.setting_user());
CREATE POLICY ctx_chain ON activity.security_audit_events FOR SELECT TO optermix_ctx USING (true);   -- column grant below: hash and seq only
CREATE POLICY ctx_insert ON activity.security_audit_events FOR INSERT TO optermix_ctx WITH CHECK (event_type = 'emergency_access.granted');
-- the SQLite import and the rollback tool run as optermix_migrator
DO $$ DECLARE r record; BEGIN
  FOR r IN SELECT c.oid::regclass AS t FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
           WHERE n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform')
             AND c.relkind IN ('r','p') AND NOT c.relispartition LOOP
    EXECUTE format('CREATE POLICY import ON %s FOR ALL TO optermix_migrator USING (true) WITH CHECK (true)', r.t);
  END LOOP; END $$;

-- ---------- grants ----------
DO $$ DECLARE r record; BEGIN
  FOR r IN SELECT c.oid::regclass AS t, n.nspname, c.relname FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
           WHERE n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform')
             AND c.relkind IN ('r','p') AND NOT c.relispartition LOOP
    IF (r.nspname, r.relname) IN (('activity','security_audit_events'),('activity','event_batches')) THEN
      EXECUTE format('GRANT SELECT, INSERT ON %s TO optermix_app, optermix_worker', r.t);
    ELSIF (r.nspname, r.relname) = ('platform','security_journal') THEN
      EXECUTE format('GRANT INSERT ON %s TO optermix_app, optermix_worker, optermix_ctx', r.t);
    ELSIF (r.nspname, r.relname) = ('identity','emergency_access') THEN
      EXECUTE format('GRANT SELECT ON %s TO optermix_app', r.t);
    ELSIF (r.nspname, r.relname) IN (('identity','roles'),('identity','role_permissions'),('knowledge','embedding_models'),('platform','hub_instance'),('platform','schema_migrations')) THEN
      EXECUTE format('GRANT SELECT ON %s TO optermix_app, optermix_worker', r.t);
    ELSE
      EXECUTE format('GRANT SELECT, INSERT, UPDATE, DELETE ON %s TO optermix_app, optermix_worker', r.t);
    END IF;
    EXECUTE format('GRANT SELECT, INSERT, UPDATE ON %s TO optermix_migrator', r.t);
  END LOOP; END $$;
REVOKE UPDATE ON platform.security_journal FROM optermix_migrator;          -- append-only, also for the migrator
GRANT SELECT ON identity.memberships, identity.users, identity.membership_clients TO optermix_ctx;
GRANT SELECT, INSERT ON identity.emergency_access TO optermix_ctx;
GRANT SELECT (organization_id, chain_seq, row_hash) ON activity.security_audit_events TO optermix_ctx;
GRANT INSERT ON activity.security_audit_events TO optermix_ctx;
