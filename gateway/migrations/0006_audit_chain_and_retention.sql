-- OpTermix central database, migration 0006 (M13-S6, #111): the hash-chained security audit and the retention of audit,
-- session and pairing rows.
-- Runs in one transaction as optermix_migrator (scripts/m13/pg-migrate.sh). Never edit a migration that was released.
SET ROLE optermix_owner;
-- ---------- canonical form (EVENT-SCHEMA.md section 12: RFC 8785) ----------
-- Whole numbers up to 2^53 and ASCII keys only: there every RFC 8785 implementation writes the same bytes. Others are refused.
CREATE FUNCTION optermix.canonical_json(j jsonb) RETURNS text LANGUAGE plpgsql IMMUTABLE STRICT SET search_path = pg_catalog AS $$
BEGIN
  CASE jsonb_typeof(j)
    WHEN 'object' THEN
      IF EXISTS (SELECT 1 FROM jsonb_object_keys(j) k WHERE k ~ '[^ -~]') THEN RAISE EXCEPTION 'E_NOT_CANONICAL: key' USING ERRCODE = '22023'; END IF;
      RETURN '{' || coalesce((SELECT string_agg(to_jsonb(e.key)::text || ':' || optermix.canonical_json(e.value), ',' ORDER BY e.key COLLATE "C") FROM jsonb_each(j) e), '') || '}';
    WHEN 'array' THEN
      RETURN '[' || coalesce((SELECT string_agg(optermix.canonical_json(e.value), ',' ORDER BY e.ordinality) FROM jsonb_array_elements(j) WITH ORDINALITY e), '') || ']';
    WHEN 'number' THEN
      IF (j#>>'{}')::numeric % 1 <> 0 OR abs((j#>>'{}')::numeric) > 9007199254740991 THEN RAISE EXCEPTION 'E_NOT_CANONICAL: number' USING ERRCODE = '22023'; END IF;
      RETURN trunc((j#>>'{}')::numeric)::text;
    ELSE RETURN j::text;
  END CASE;
END $$;
-- Everything stored except the client address (it may expire sooner) and the chain fields. Times in microseconds.
CREATE FUNCTION optermix.audit_hash(prev bytea, r activity.security_audit_events) RETURNS bytea LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
  SELECT sha256(coalesce(prev, ''::bytea) || convert_to(optermix.canonical_json(jsonb_build_object(
    'v', 1, 'id', r.id, 'received_at_us', (extract(epoch FROM r.received_at) * 1000000)::bigint, 'occurred_at_us', (extract(epoch FROM r.occurred_at) * 1000000)::bigint,
    'organization_id', r.organization_id, 'event_type', r.event_type, 'outcome', r.outcome, 'actor_kind', r.actor_kind, 'actor_user_id', r.actor_user_id,
    'actor_device_id', r.actor_device_id, 'actor_service_id', r.actor_service_id, 'session_ref', r.session_ref, 'machine_id', r.machine_id,
    'detail', r.detail, 'legacy_detail', r.legacy_detail)), 'UTF8')) $$;
REVOKE EXECUTE ON FUNCTION optermix.canonical_json(jsonb), optermix.audit_hash(bytea, activity.security_audit_events) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION optermix.canonical_json(jsonb), optermix.audit_hash(bytea, activity.security_audit_events) TO optermix_ctx, optermix_retention, optermix_migrator;

-- ---------- the chain ----------
-- One row per chain: an organization's id, or the zero uuid for events that belong to no organization. It is the lock
-- of the chain, shows a cut-off end, and keeps the last purged hash so that the rest still verifies.
CREATE TABLE activity.audit_chain_heads (chain_id uuid PRIMARY KEY, last_seq bigint NOT NULL DEFAULT 0, last_hash bytea,
  purged_seq bigint NOT NULL DEFAULT 0, purged_hash bytea, verified_at timestamptz, verified_seq bigint);
ALTER TABLE activity.audit_chain_heads ENABLE ROW LEVEL SECURITY, FORCE ROW LEVEL SECURITY;
CREATE POLICY ctx_all ON activity.audit_chain_heads FOR ALL TO optermix_ctx USING (true) WITH CHECK (true);
CREATE POLICY retention_all ON activity.audit_chain_heads FOR ALL TO optermix_retention USING (true) WITH CHECK (true);
CREATE POLICY import ON activity.audit_chain_heads FOR SELECT TO optermix_migrator USING (true);
GRANT SELECT, INSERT, UPDATE ON activity.audit_chain_heads TO optermix_ctx;
GRANT SELECT, UPDATE ON activity.audit_chain_heads TO optermix_retention;
GRANT SELECT ON activity.audit_chain_heads TO optermix_migrator;
-- The chain is no longer read from the events.
DROP POLICY ctx_chain ON activity.security_audit_events;
REVOKE SELECT (organization_id, chain_seq, row_hash) ON activity.security_audit_events FROM optermix_ctx;
-- Events of no organization (a failed sign-in): the Hub adds them, only an active Instance Administrator reads them.
CREATE POLICY instance_insert ON activity.security_audit_events FOR INSERT TO optermix_app, optermix_worker WITH CHECK (organization_id IS NULL);

GRANT CREATE ON SCHEMA optermix TO optermix_ctx, optermix_retention;      -- only while these functions are made
RESET ROLE;
SET ROLE optermix_ctx;
CREATE FUNCTION optermix.is_instance_admin() RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
  SELECT EXISTS (SELECT 1 FROM identity.users u WHERE u.id = optermix.setting_user() AND u.is_instance_admin AND u.status = 'active') $$;
-- Every insert, whoever makes it: the database sets the chain fields, the writer cannot.
CREATE FUNCTION optermix.audit_chain_trg() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE c uuid := coalesce(NEW.organization_id, '00000000-0000-0000-0000-000000000000'); h record; BEGIN
  IF NEW.organization_id = '00000000-0000-0000-0000-000000000000' THEN RAISE EXCEPTION 'E_BAD_ORGANIZATION' USING ERRCODE = '22023'; END IF;
  -- The Hub cannot date an event back into a month that is closed. The import and the administrator can.
  IF session_user IN ('optermix_app', 'optermix_worker') AND abs(extract(epoch FROM clock_timestamp() - NEW.received_at)) > 300 THEN
    RAISE EXCEPTION 'E_RECEIVED_AT_NOT_NOW' USING ERRCODE = '22023'; END IF;
  INSERT INTO activity.audit_chain_heads (chain_id) VALUES (c) ON CONFLICT DO NOTHING;
  SELECT last_seq, last_hash INTO STRICT h FROM activity.audit_chain_heads WHERE chain_id = c FOR UPDATE;
  NEW.chain_seq := h.last_seq + 1; NEW.prev_hash := h.last_hash; NEW.row_hash := optermix.audit_hash(h.last_hash, NEW);
  UPDATE activity.audit_chain_heads SET last_seq = NEW.chain_seq, last_hash = NEW.row_hash WHERE chain_id = c;
  RETURN NEW;
END $$;
CREATE OR REPLACE FUNCTION optermix.audit_emergency(org uuid, what text, about jsonb, OUT id uuid, OUT at timestamptz) LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
BEGIN
  id := uuidv7(); at := clock_timestamp();
  INSERT INTO activity.security_audit_events (id, received_at, occurred_at, organization_id, event_type, outcome, actor_kind, actor_user_id, detail)
  VALUES (id, at, at, org, what, 'success', 'user', optermix.setting_user(), about);
END $$;
REVOKE EXECUTE ON FUNCTION optermix.is_instance_admin(), optermix.audit_chain_trg() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION optermix.is_instance_admin() TO optermix_app;
GRANT EXECUTE ON FUNCTION optermix.audit_chain_trg() TO optermix_owner;
RESET ROLE;
SET ROLE optermix_owner;
CREATE TRIGGER audit_chain BEFORE INSERT ON activity.security_audit_events FOR EACH ROW EXECUTE FUNCTION optermix.audit_chain_trg();
CREATE POLICY instance_select ON activity.security_audit_events FOR SELECT TO optermix_app USING (organization_id IS NULL AND (SELECT optermix.is_instance_admin()));

-- ---------- retention policies (OD-7, Q8) ----------
ALTER TABLE platform.retention_policies
  ADD COLUMN legal_hold boolean NOT NULL DEFAULT false,
  ADD COLUMN keep_after_project_end_days int CHECK (keep_after_project_end_days > 0),
  ADD CONSTRAINT audit_floor CHECK (data_class <> 'security_audit' OR (floor_days >= 365 AND keep_days IS NOT NULL AND NOT keep_forever)),
  ADD CONSTRAINT not_negative CHECK (floor_days >= 0);
CREATE UNIQUE INDEX retention_live ON platform.retention_policies (organization_id, client_id, workspace_id, data_class) NULLS NOT DISTINCT WHERE superseded_at IS NULL;
-- Read by members; changing a policy gets its own checked function with the screen that needs it.
REVOKE INSERT, UPDATE, DELETE ON platform.retention_policies FROM optermix_app, optermix_worker;
CREATE POLICY t_select ON platform.retention_policies FOR SELECT TO optermix_app USING (organization_id IS NULL OR organization_id = (SELECT optermix.member_org()));
CREATE POLICY retention_read ON platform.retention_policies FOR SELECT TO optermix_retention USING (true);
GRANT SELECT ON platform.retention_policies TO optermix_retention;

-- ---------- what the retention role reaches: these tables, nothing else ----------
DO $$ DECLARE t text; BEGIN
  FOREACH t IN ARRAY ARRAY['activity.security_audit_events','identity.emergency_access','identity.authentication_sessions','identity.pairing_windows',
                           'identity.pairing_requests','identity.device_request_nonces'] LOOP
    EXECUTE format('CREATE POLICY retention_read ON %s FOR SELECT TO optermix_retention USING (true)', t);
    EXECUTE format('CREATE POLICY retention_delete ON %s FOR DELETE TO optermix_retention USING (true)', t);
    EXECUTE format('GRANT SELECT, DELETE ON %s TO optermix_retention', t);
  END LOOP; END $$;
CREATE POLICY retention_insert ON activity.security_audit_events FOR INSERT TO optermix_retention WITH CHECK (event_type IN ('retention.purged', 'audit.chain_broken'));
GRANT INSERT ON activity.security_audit_events TO optermix_retention;
CREATE POLICY retention_append ON platform.security_journal FOR INSERT TO optermix_retention WITH CHECK (true);
GRANT INSERT ON platform.security_journal TO optermix_retention;
GRANT EXECUTE ON FUNCTION optermix.setting_user(), optermix.uuid_to_wire(uuid, text, text) TO optermix_retention;

-- Removes one empty monthly partition of the audit. The caller (run_retention) has checked that it is empty; this checks
-- the name and that the month is over.
CREATE FUNCTION platform.drop_audit_partition(p text) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
BEGIN
  IF p !~ '^security_audit_events_[0-9]{6}$' OR to_date(right(p, 6), 'YYYYMM') + interval '1 month' > (now() AT TIME ZONE 'UTC') - interval '1 year' THEN
    RAISE EXCEPTION 'E_BAD_PARTITION: %', p USING ERRCODE = '22023'; END IF;
  EXECUTE format('ALTER TABLE activity.security_audit_events DETACH PARTITION activity.%I', p);
  EXECUTE format('DROP TABLE activity.%I', p);
END $$;
REVOKE EXECUTE ON FUNCTION platform.drop_audit_partition(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION platform.drop_audit_partition(text) TO optermix_retention;
RESET ROLE;

SET ROLE optermix_retention;
-- Days to keep, NULL = never expires. The organization's own policy, else the instance's; never below the highest floor
-- of the instance, the organization and its clients. A legal hold anywhere in the organization, or no policy, stops expiry.
CREATE FUNCTION optermix.keep_days(org uuid, class text) RETURNS int LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
  WITH p AS (SELECT * FROM platform.retention_policies r WHERE r.superseded_at IS NULL AND (r.organization_id IS NULL OR r.organization_id = org)),
       c AS (SELECT * FROM p WHERE p.data_class = class),
       own AS (SELECT * FROM c WHERE client_id IS NULL AND workspace_id IS NULL ORDER BY organization_id IS NULL LIMIT 1)
  SELECT CASE WHEN EXISTS (SELECT 1 FROM p WHERE legal_hold) THEN NULL
              WHEN own.keep_forever OR own.keep_days IS NULL THEN NULL
              ELSE greatest(own.keep_days, (SELECT max(floor_days) FROM c)) END FROM own $$;

-- The first problem of a chain, or NULL.
CREATE FUNCTION optermix.audit_chain_problem(chain uuid) RETURNS text LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE h activity.audit_chain_heads; r activity.security_audit_events; sq bigint; ph bytea; BEGIN
  SELECT * INTO h FROM activity.audit_chain_heads WHERE chain_id = chain;
  IF NOT FOUND THEN RETURN 'no head'; END IF;
  sq := h.purged_seq; ph := h.purged_hash;
  FOR r IN SELECT * FROM activity.security_audit_events e
            WHERE e.organization_id IS NOT DISTINCT FROM nullif(chain, '00000000-0000-0000-0000-000000000000') ORDER BY e.chain_seq LOOP
    IF r.chain_seq <> sq + 1 THEN RETURN format('missing or repeated event after %s', sq); END IF;
    IF r.prev_hash IS DISTINCT FROM ph THEN RETURN format('event %s does not follow event %s', r.chain_seq, sq); END IF;
    IF r.row_hash IS DISTINCT FROM optermix.audit_hash(ph, r) THEN RETURN format('event %s was changed', r.chain_seq); END IF;
    sq := r.chain_seq; ph := r.row_hash;
  END LOOP;
  IF sq <> h.last_seq OR ph IS DISTINCT FROM h.last_hash THEN RETURN format('events after %s are missing', sq); END IF;
  RETURN NULL;
END $$;

-- The daily check of every chain. A break is itself an audit event of that chain.
CREATE FUNCTION optermix.verify_audit() RETURNS TABLE (chain_id uuid, problem text) LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE h activity.audit_chain_heads; BEGIN
  FOR h IN SELECT a.* FROM activity.audit_chain_heads a ORDER BY a.chain_id FOR UPDATE LOOP
    problem := optermix.audit_chain_problem(h.chain_id); chain_id := h.chain_id;
    IF problem IS NULL THEN
      UPDATE activity.audit_chain_heads a SET verified_at = clock_timestamp(), verified_seq = h.last_seq WHERE a.chain_id = h.chain_id;
    ELSE
      INSERT INTO activity.security_audit_events (id, received_at, occurred_at, organization_id, event_type, outcome, actor_kind, detail)
      VALUES (uuidv7(), clock_timestamp(), clock_timestamp(), nullif(h.chain_id, '00000000-0000-0000-0000-000000000000'), 'audit.chain_broken', 'failure', 'system', jsonb_build_object('problem', problem));
      RETURN NEXT;
    END IF;
  END LOOP;
END $$;

-- The daily expiry. A chain is cut only at its old end; its last purged hash stays in the head and in the event.
CREATE FUNCTION optermix.run_retention() RETURNS TABLE (data_class text, organization_id uuid, removed bigint) LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE h activity.audit_chain_heads; days int; cut bigint; lh bytea; p text; found_row boolean; BEGIN
  FOR h IN SELECT a.* FROM activity.audit_chain_heads a ORDER BY a.chain_id FOR UPDATE LOOP
    organization_id := nullif(h.chain_id, '00000000-0000-0000-0000-000000000000'); data_class := 'security_audit';
    days := optermix.keep_days(organization_id, 'security_audit');
    CONTINUE WHEN days IS NULL;
    -- a chain with a problem is evidence: leave it alone until someone has looked
    CONTINUE WHEN optermix.audit_chain_problem(h.chain_id) IS NOT NULL;
    SELECT coalesce(min(e.chain_seq) - 1, h.last_seq) INTO cut FROM activity.security_audit_events e
     WHERE e.organization_id IS NOT DISTINCT FROM run_retention.organization_id AND e.received_at >= now() - make_interval(days => days);
    CONTINUE WHEN cut <= h.purged_seq;
    SELECT e.row_hash INTO STRICT lh FROM activity.security_audit_events e WHERE e.organization_id IS NOT DISTINCT FROM run_retention.organization_id AND e.chain_seq = cut;
    DELETE FROM identity.emergency_access x USING activity.security_audit_events e WHERE e.id = x.audit_event_id AND e.received_at = x.audit_received_at
       AND e.organization_id IS NOT DISTINCT FROM run_retention.organization_id AND e.chain_seq <= cut;
    DELETE FROM activity.security_audit_events e WHERE e.organization_id IS NOT DISTINCT FROM run_retention.organization_id AND e.chain_seq <= cut;
    GET DIAGNOSTICS removed = ROW_COUNT;
    UPDATE activity.audit_chain_heads a SET purged_seq = cut, purged_hash = lh WHERE a.chain_id = h.chain_id;
    INSERT INTO activity.security_audit_events (id, received_at, occurred_at, organization_id, event_type, outcome, actor_kind, detail)
    VALUES (uuidv7(), clock_timestamp(), clock_timestamp(), run_retention.organization_id, 'retention.purged', 'success', 'system',
      jsonb_build_object('data_class', 'security_audit', 'rows', removed, 'last_seq', cut, 'last_row_hash', encode(lh, 'hex'), 'keep_days', days));
    RETURN NEXT;
  END LOOP;
  -- months that no chain uses any more
  FOR p IN SELECT c.relname FROM pg_inherits i JOIN pg_class c ON c.oid = i.inhrelid WHERE i.inhparent = 'activity.security_audit_events'::regclass
            AND to_date(right(c.relname, 6), 'YYYYMM') + interval '1 month' <= (now() AT TIME ZONE 'UTC') - interval '1 year' ORDER BY 1 LOOP
    SELECT EXISTS (SELECT 1 FROM activity.security_audit_events e WHERE e.received_at >= to_date(right(p, 6), 'YYYYMM')::timestamp AT TIME ZONE 'UTC'
                      AND e.received_at < (to_date(right(p, 6), 'YYYYMM') + interval '1 month') AT TIME ZONE 'UTC') INTO found_row;
    IF NOT found_row THEN PERFORM platform.drop_audit_partition(p); END IF;
  END LOOP;
  -- person-level rows: the instance's policy. A session is kept as long as the audit that names it.
  organization_id := NULL;
  data_class := 'session'; days := optermix.keep_days(NULL, 'security_audit');
  DELETE FROM identity.authentication_sessions s WHERE least(s.expires_at, s.revoked_at) < now() - make_interval(days => days);
  GET DIAGNOSTICS removed = ROW_COUNT; RETURN NEXT;
  data_class := 'pairing'; days := optermix.keep_days(NULL, 'pairing');
  DELETE FROM identity.pairing_requests r USING identity.pairing_windows w WHERE w.id = r.window_id AND greatest(w.expires_at, r.expires_at) < now() - make_interval(days => days);
  GET DIAGNOSTICS removed = ROW_COUNT;
  DELETE FROM identity.pairing_windows w WHERE w.expires_at < now() - make_interval(days => days) AND NOT EXISTS (SELECT 1 FROM identity.pairing_requests r WHERE r.window_id = w.id);
  GET DIAGNOSTICS cut = ROW_COUNT; removed := removed + cut; RETURN NEXT;
  data_class := 'request_nonce';
  DELETE FROM identity.device_request_nonces n WHERE n.expires_at < now();
  GET DIAGNOSTICS removed = ROW_COUNT; RETURN NEXT;
END $$;
REVOKE EXECUTE ON FUNCTION optermix.keep_days(uuid, text), optermix.audit_chain_problem(uuid), optermix.verify_audit(), optermix.run_retention() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION optermix.verify_audit(), optermix.run_retention() TO optermix_worker;
RESET ROLE;
SET ROLE optermix_owner;
REVOKE CREATE ON SCHEMA optermix FROM optermix_ctx, optermix_retention;
RESET ROLE;

-- The instance defaults (OD-7, Q8), as optermix_migrator. An organization's own row wins, never below a floor.
INSERT INTO platform.retention_policies (id, data_class, keep_days, floor_days, keep_after_project_end_days, version, created_at) VALUES
  (uuidv7(), 'security_audit', 1095, 365, NULL, 1, now()), (uuidv7(), 'operational_activity', 1825, 0, NULL, 1, now()),
  (uuidv7(), 'command_history', 1825, 0, NULL, 1, now()), (uuidv7(), 'ai_prompt_history', 1825, 0, NULL, 1, now()),
  (uuidv7(), 'ai_task_history', 1825, 0, NULL, 1, now()), (uuidv7(), 'nas_maintenance', 1825, 0, NULL, 1, now()),
  (uuidv7(), 'terminal_recording', 90, 0, NULL, 1, now()), (uuidv7(), 'infrastructure_metrics', 180, 0, NULL, 1, now()),
  (uuidv7(), 'knowledge_entry', NULL, 0, NULL, 1, now()), (uuidv7(), 'daily_journal', NULL, 0, NULL, 1, now()),
  (uuidv7(), 'task_artifact', NULL, 0, 90, 1, now()), (uuidv7(), 'pairing', 90, 0, NULL, 1, now());
