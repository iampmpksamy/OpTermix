-- MIGRATION-PLAN.md section 3 as SQL, from the raw rows in import_stage.* into the target schema.
-- Runs as optermix_migrator inside the ONE import transaction opened by migrate.py (stage 4).
-- psql variables: now_ms (the freeze time), source_sha256.
CREATE TABLE import_stage.consts AS SELECT uuidv7() AS o, uuidv7() AS org, to_timestamp(:now_ms / 1000.0) AS now_t, :now_ms::bigint AS now_ms;
-- 3.1 rows made once
INSERT INTO identity.organizations (id, name, slug, kind, created_at, updated_at) SELECT org, 'default', 'default', 'standard', now_t, now_t FROM import_stage.consts;
INSERT INTO identity.roles VALUES ('owner',50),('admin',40),('operator',30),('viewer',20),('auditor',10);
INSERT INTO identity.users (id, username, password_hash, is_instance_admin, status, created_at, updated_at)
SELECT c.o, w.username, w.hash, true, 'active', import_stage.s(w.created), c.now_t FROM import_stage.owner w, import_stage.consts c;
INSERT INTO identity.memberships (id, organization_id, user_id, role_code, status, created_at) SELECT uuidv7(), org, o, 'owner', 'active', now_t FROM import_stage.consts;
INSERT INTO infrastructure.workspaces (id, organization_id, name, kind, owner_user_id, history_authorized_at, created_at)
SELECT uuidv7(), org, 'Personal', 'personal', o, NULL, now_t FROM import_stage.consts;          -- OD-1: history not authorized by migration
INSERT INTO platform.retention_policies (id, data_class, keep_days, floor_days, version, created_at)
SELECT uuidv7(), d, k, least(coalesce(k, 0), 1095), 1, now_t FROM import_stage.consts,
  (VALUES ('security_audit',1095),('command_history',1825),('ai_prompt_history',1825),('ai_task_history',1825),('nas_maintenance',1825),
          ('terminal_recording',90),('infrastructure_metrics',180),('knowledge_entry',NULL),('daily_journal',NULL)) v(d, k);
-- hub
INSERT INTO platform.hub_instance (id, hub_id, name, public_key, connectors_enabled, mobile_enabled, created_at, rev, hub_legacy_id)
SELECT 1, import_stage.id_uuid(hub_id, 'hb_'), name, decode(pubkey, 'hex'), connectors_enabled::int = 1, mobile_enabled::int = 1, import_stage.ms(created), rev::bigint, hub_id FROM import_stage.hub;
-- devices (desktop and server) and mobile devices into one table
INSERT INTO identity.devices (id, user_id, kind, form, capability_class, name, os, os_version, model, arch, app_version, connector_version,
  key_alg, public_key, public_key_fpr, prev_public_key, prev_valid_until, key_store, scopes, capabilities, approved_at, approved_by_user_id,
  approved_by_session_hash, key_rotated_at, expires_at, last_seen_at, last_ip, reauth_until, revoked_at, revoked_reason, created_at, rev, legacy_id)
SELECT import_stage.id_uuid(d.id, 'dv_'), c.o, d.kind, NULL, 'full', d.name, d.os, NULL, NULL, d.arch, d.app_version, d.connector_version,
  'ed25519', decode(d.pubkey, 'hex'), d.pubkey_fpr, decode(d.prev_pubkey, 'hex'), import_stage.ms(d.prev_valid_until), d.key_store,
  import_stage.words(d.scopes), import_stage.j(d.capabilities), import_stage.ms(d.approved), c.o, d.approved_by_session,
  import_stage.ms(d.key_rotated), import_stage.ms(d.expires), import_stage.ms(d.last_seen), import_stage.ip(d.last_ip), NULL,
  import_stage.ms(d.revoked), d.revoked_reason, import_stage.ms(d.created), d.rev::bigint, d.id
FROM import_stage.devices d, import_stage.consts c;
INSERT INTO identity.devices (id, user_id, kind, form, capability_class, name, os, os_version, model, arch, app_version, connector_version,
  key_alg, public_key, public_key_fpr, key_store, scopes, capabilities, approved_at, approved_by_user_id, approved_by_session_hash,
  expires_at, last_seen_at, last_ip, reauth_until, revoked_at, revoked_reason, created_at, rev, legacy_id)
SELECT import_stage.id_uuid(m.id, 'dv_'), c.o, 'mobile', m.form, CASE WHEN m.form = 'watch' THEN 'glance' ELSE 'handheld' END, m.name, m.os,
  m.os_version, m.model, NULL, m.app_version, NULL, 'p256', decode(m.pubkey, 'hex'), m.pubkey_fpr, m.key_store, import_stage.words(m.scopes),
  '{}', import_stage.ms(m.approved), c.o, m.approved_by_session, import_stage.ms(m.expires), import_stage.ms(m.last_seen),
  import_stage.ip(m.last_ip), import_stage.ms(m.reauth_until), import_stage.ms(m.revoked), m.revoked_reason, import_stage.ms(m.created), m.rev::bigint, m.id
FROM import_stage.mobile_devices m, import_stage.consts c;
-- live browser sessions only (revoked = 0 and expires > now), section 5
INSERT INTO identity.authentication_sessions (token_hash, user_id, assurance, csrf, created_at, last_seen_at, expires_at, reauth_until, user_agent, address)
SELECT s.id, c.o, 'password', s.csrf, import_stage.s(s.created), import_stage.s(s.last_seen), import_stage.s(s.expires), import_stage.ms(s.reauth_until), s.user_agent, import_stage.ip(s.address)
FROM import_stage.sessions s, import_stage.consts c WHERE s.revoked::int = 0 AND s.expires::bigint > c.now_ms / 1000;
INSERT INTO identity.pairing_windows (id, opened_by_user_id, opened_by_session_hash, code_hash, created_at, expires_at, failures, closed_at, legacy_id)
SELECT import_stage.id_uuid(w.id, 'pw_'), c.o, w.opened_by_session, w.code_hash, import_stage.ms(w.created), import_stage.ms(w.expires), w.failures::int, import_stage.ms(w.closed), w.id
FROM import_stage.pairing_windows w, import_stage.consts c;
INSERT INTO infrastructure.machines (id, organization_id, client_id, owner_user_id, owner_device_id, display_name, role, route, core_id, core_name, core_version,
  os, arch, hostname, app_version, capabilities, roots, state, state_since, why, identity_note, reviewed, created_at, last_seen_at, rev, deleted_at, legacy_id)
SELECT import_stage.id_uuid(m.id, 'mc_'), c.org, NULL, CASE WHEN m.route = 'connector' THEN c.o END, import_stage.id_uuid(m.owner_device, 'dv_'),
  m.display_name, m.role, m.route, m.core_id, m.core_name, m.core_version, m.os, m.arch, m.hostname, m.app_version, import_stage.j(m.capabilities),
  import_stage.j(m.roots), m.state, import_stage.ms(m.state_since), m.why, m.identity_note, m.reviewed::int = 1, import_stage.ms(m.created),
  import_stage.ms(m.last_seen), m.rev::bigint, import_stage.ms(m.deleted), m.id
FROM import_stage.machines m, import_stage.consts c;
INSERT INTO identity.pairing_requests (id, window_id, public_key, public_key_fpr, nonce, name, kind, os, arch, app_version, connector_version, key_store,
  core_id, core_name, core_version, mobile, source_ip, created_at, expires_at, state, deny_reason, device_id, machine_id, legacy_id)
SELECT import_stage.id_uuid(r.id, 'pr_'), import_stage.id_uuid(r.window_id, 'pw_'), decode(r.pubkey, 'hex'), r.pubkey_fpr, r.nonce, r.name, r.kind, r.os, r.arch,
  r.app_version, r.connector_version, r.key_store, r.core_id, r.core_name, r.core_version, import_stage.j(r.mobile), import_stage.ip(r.source_ip),
  import_stage.ms(r.created), import_stage.ms(r.expires), r.state, r.deny_reason,
  coalesce(import_stage.id_uuid(r.device_id, 'dv_'), import_stage.id_uuid(r.mobile_device_id, 'dv_')),
  (SELECT m.id FROM infrastructure.machines m WHERE m.id = import_stage.id_uuid(r.machine_id, 'mc_')),  -- NULL when the machine is gone (counted)
  r.id
FROM import_stage.pairing_requests r;
INSERT INTO identity.device_request_nonces (device_id, nonce, expires_at)
SELECT import_stage.id_uuid(n.device_id, 'dv_'), n.nonce, import_stage.ms(n.expires) FROM import_stage.mobile_nonces n, import_stage.consts c WHERE n.expires::bigint > c.now_ms;
INSERT INTO infrastructure.machine_cores (core_id, organization_id, machine_id, first_seen_at, last_seen_at, retired_at)
SELECT k.core_id, c.org, import_stage.id_uuid(k.machine_id, 'mc_'), import_stage.ms(k.first_seen), import_stage.ms(k.last_seen), import_stage.ms(k.retired)
FROM import_stage.machine_cores k, import_stage.consts c;
INSERT INTO infrastructure.machine_sightings (id, organization_id, seen_by, alias, core_id, host, target, version, state, last_seen_at, status, linked_machine_id, legacy_id)
SELECT import_stage.id_uuid(g.id, 'sg_'), c.org, import_stage.id_uuid(g.seen_by, 'mc_'), g.alias, g.core_id, g.host, g.target, g.version, g.state,
  import_stage.ms(g.last_seen), g.status, import_stage.id_uuid(g.linked_machine, 'mc_'), g.id
FROM import_stage.machine_sightings g, import_stage.consts c;
INSERT INTO infrastructure.space_layout_cache (machine_id, organization_id, core_id, version, value, sha256, fetched_at)
SELECT import_stage.id_uuid(w.machine_id, 'mc_'), c.org, w.core_id, w.version::bigint, import_stage.j(w.value), w.sha256, import_stage.ms(w.fetched)
FROM import_stage.workspace_cache w, import_stage.consts c;
-- grants, links and SSH connection records made once (3.1)
INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_user_id, capabilities, issued_by, issued_at, reason)
SELECT uuidv7(), c.org, m.id, c.o, ARRAY['view','arrange','control','start','end','files','files_write','git','commit','agent_answer'], c.o, c.now_t, 'migration'
FROM infrastructure.machines m, import_stage.consts c WHERE m.deleted_at IS NULL;
INSERT INTO infrastructure.machine_links (id, organization_id, machine_id, link_kind, device_id, created_at)
SELECT uuidv7(), m.organization_id, m.id, m.route, CASE WHEN m.route = 'connector' THEN m.owner_device_id END, c.now_t
FROM infrastructure.machines m, import_stage.consts c WHERE m.route <> 'none';
INSERT INTO infrastructure.ssh_connections (id, organization_id, machine_id, mode, hub_alias, host, username, host_key_fpr)
SELECT uuidv7(), c.org, import_stage.id_uuid(m.id, 'mc_'), 'A', m.hub_alias, NULL, NULL, m.host_key_fpr
FROM import_stage.machines m, import_stage.consts c WHERE m.route = 'hub-ssh';
INSERT INTO synchronization.operation_receipts (op_id, organization_id, actor, machine_id, kind, created_at, status, result, payload_sha256)
SELECT l.op_id, c.org, l.actor, CASE WHEN l.machine_id LIKE 'mc\_%' THEN import_stage.id_uuid(l.machine_id, 'mc_') END, l.kind, import_stage.ms(l.created),
  l.status, import_stage.j(l.result), l.payload_sha256
FROM import_stage.op_log l, import_stage.consts c WHERE l.created::bigint > c.now_ms - 86400000;   -- OP_DEDUPE_MS
INSERT INTO identity.user_preferences (user_id, key, value, rev, updated_at, updated_by)
SELECT c.o, p.key, import_stage.j(p.value), p.rev::bigint, import_stage.ms(p.updated), p.updated_by FROM import_stage.prefs p, import_stage.consts c;

-- 3.3 old audit rows -> legacy.audit security events, hash-chained per chain (ORG, and NULL = instance)
DO $$ DECLARE m date; lo date; hi date; BEGIN
  SELECT date_trunc('month', to_timestamp(min(ts::bigint)) AT TIME ZONE 'UTC')::date, date_trunc('month', now() AT TIME ZONE 'UTC')::date + 31 INTO lo, hi FROM import_stage.audit;
  lo := coalesce(lo, date_trunc('month', now())::date);
  FOR m IN SELECT generate_series(lo, hi, interval '1 month')::date LOOP
    EXECUTE format('CREATE TABLE activity.%I PARTITION OF activity.security_audit_events FOR VALUES FROM (%L) TO (%L)',
                   'security_audit_events_' || to_char(m, 'YYYYMM'), m, (m + interval '1 month')::date);
  END LOOP; END $$;
CREATE TABLE import_stage.audit_mapped AS
SELECT a._rowid, import_stage.s(a.ts) AS t, a.event,
  CASE WHEN a.event IN ('setup','db_migrated','hub_renamed','connectors_enabled','mobile_enabled') THEN NULL ELSE c.org END AS org,
  CASE WHEN a.event LIKE '%\_failed' THEN 'failure'
       WHEN a.event IN ('input_refused','terminal_start_refused','mobile_bad_signature','mobile_unknown_device') THEN 'denied' ELSE 'success' END AS outcome,
  CASE WHEN a.actor = 'system' THEN 'system'
       WHEN a.actor LIKE 'device:%' THEN 'device'
       WHEN a.actor = 'owner' AND a.event IN ('login','reauth','password_changed','revoke','prefs_changed') THEN 'user'
       ELSE 'unknown' END AS actor_kind,
  a.actor, a.detail, a.machine_id, a.ip
FROM import_stage.audit a, import_stage.consts c;
DO $$ DECLARE r record; prev_org bytea; prev_inst bytea; seq_org bigint := 0; seq_inst bigint := 0; ph bytea; sq bigint; rh bytea; doc jsonb; uid uuid;
  o uuid; BEGIN
  SELECT c.o INTO o FROM import_stage.consts c;
  FOR r IN SELECT * FROM import_stage.audit_mapped ORDER BY _rowid LOOP
    IF r.org IS NULL THEN seq_inst := seq_inst + 1; sq := seq_inst; ph := prev_inst; ELSE seq_org := seq_org + 1; sq := seq_org; ph := prev_org; END IF;
    uid := uuidv7(r.t - clock_timestamp());                  -- UUID v7 built from the event time (PostgreSQL 18 uuidv7(shift))
    -- occurred_at as Unix ms: to_json(timestamptz) would follow the session TimeZone and change the hash
    doc := jsonb_build_object('id', uid, 'occurred_at_ms', (extract(epoch FROM r.t) * 1000)::bigint, 'organization_id', r.org, 'event_type', 'legacy.audit', 'outcome', r.outcome,
             'actor_kind', r.actor_kind, 'actor_user_id', CASE WHEN r.actor_kind = 'user' THEN o END,
             'actor_device_id', CASE WHEN r.actor_kind = 'device' THEN import_stage.id_uuid(substr(r.actor, 8), 'dv_') END,
             'machine_id', import_stage.id_uuid(r.machine_id, 'mc_'),
             'detail', jsonb_build_object('legacy_event', r.event, 'legacy_actor', r.actor)
                       -- FINAL (F4): a machine id above 128 bits that names no machine keeps its text (a v8 uuid is one-way)
                       || CASE WHEN r.machine_id IS NOT NULL AND optermix.is_legacy_overflow(r.machine_id) THEN jsonb_build_object('legacy_machine_id', r.machine_id) ELSE '{}' END,
             'legacy_detail', r.detail, 'chain_seq', sq);
    rh := sha256(coalesce(ph, ''::bytea) || convert_to(doc::text, 'UTF8'));
    INSERT INTO activity.security_audit_events (id, received_at, occurred_at, organization_id, event_type, outcome, actor_kind, actor_user_id, actor_device_id,
      machine_id, source_ip, detail, legacy_detail, chain_seq, prev_hash, row_hash)
    VALUES (uid, r.t, r.t, r.org, 'legacy.audit', r.outcome, r.actor_kind, (doc->>'actor_user_id')::uuid, (doc->>'actor_device_id')::uuid,
      (doc->>'machine_id')::uuid, import_stage.ip(r.ip), doc->'detail', r.detail, sq, ph, rh);
    IF r.org IS NULL THEN prev_inst := rh; ELSE prev_org := rh; END IF;
  END LOOP;
  -- the import's own event, appended to the instance chain (legacy false)
  seq_inst := seq_inst + 1; uid := uuidv7();
  doc := jsonb_build_object('id', uid, 'occurred_at_ms', (extract(epoch FROM now()) * 1000)::bigint, 'organization_id', NULL, 'event_type', 'migration.sqlite_import', 'outcome', 'success',
           'actor_kind', 'system', 'actor_user_id', NULL, 'actor_device_id', NULL, 'machine_id', NULL,
           'detail', jsonb_build_object('legacy', false), 'legacy_detail', NULL, 'chain_seq', seq_inst);
  rh := sha256(coalesce(prev_inst, ''::bytea) || convert_to(doc::text, 'UTF8'));
  INSERT INTO activity.security_audit_events (id, received_at, occurred_at, organization_id, event_type, outcome, actor_kind, detail, chain_seq, prev_hash, row_hash)
  VALUES (uid, now(), now(), NULL, 'migration.sqlite_import', 'success', 'system', doc->'detail', seq_inst, prev_inst, rh);
END $$;
INSERT INTO platform.schema_migrations (version, kind, applied_at, checksum, source_sha256, row_counts)
SELECT 'sqlite-import-1', 'sqlite_import', now(), :'map_sha256', :'source_sha256',
  (SELECT jsonb_object_agg(t, n) FROM (VALUES
     ('identity.users', (SELECT count(*) FROM identity.users)), ('identity.devices', (SELECT count(*) FROM identity.devices)),
     ('infrastructure.machines', (SELECT count(*) FROM infrastructure.machines)), ('activity.security_audit_events', (SELECT count(*) FROM activity.security_audit_events))) v(t, n));
