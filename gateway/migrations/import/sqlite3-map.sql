-- The one import from the Hub's SQLite database, schema 3 (M13-S4, #109; design/database/MIGRATION-PLAN.md section 3).
-- Not a migration: gateway/src/to_postgres.rs runs it as optermix_migrator, inside its transaction, after it has put
-- every source row as text into import_stage.<table> and the constants (o = the owner's new user id, org = the first
-- organization, now_t, now_ms, source_sha256) into import_stage.consts.
CREATE FUNCTION import_stage.ms(x text) RETURNS timestamptz LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN x IS NULL OR x::bigint = 0 THEN NULL ELSE to_timestamp(x::bigint / 1000.0) END $$;
CREATE FUNCTION import_stage.s(x text) RETURNS timestamptz LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN x IS NULL OR x::bigint = 0 THEN NULL ELSE to_timestamp(x::bigint) END $$;
CREATE FUNCTION import_stage.ip(x text) RETURNS inet LANGUAGE plpgsql IMMUTABLE AS $$
BEGIN
  IF x IS NULL OR x = '' THEN RETURN NULL; END IF;
  RETURN x::inet;
EXCEPTION WHEN others THEN RETURN NULL;      -- unparseable becomes NULL and is counted by the validator
END $$;
CREATE FUNCTION import_stage.j(x text) RETURNS jsonb LANGUAGE plpgsql IMMUTABLE AS $$
BEGIN RETURN x::jsonb; EXCEPTION WHEN others THEN RAISE EXCEPTION 'E_BAD_JSON: %', left(x, 60); END $$;
CREATE FUNCTION import_stage.words(x text) RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT array(SELECT jsonb_array_elements_text(import_stage.j(x))) $$;
-- 3.1 rows made once
INSERT INTO identity.organizations (id, name, slug, kind, created_at, updated_at) SELECT org, 'default', 'default', 'standard', now_t, now_t FROM import_stage.consts;
INSERT INTO identity.users (id, username, password_hash, is_instance_admin, status, created_at, updated_at)
SELECT c.o, w.username, w.hash, true, 'active', import_stage.s(w.created), c.now_t FROM import_stage.owner w, import_stage.consts c;
INSERT INTO identity.memberships (id, organization_id, user_id, role_code, status, created_at) SELECT uuidv7(), org, o, 'owner', 'active', now_t FROM import_stage.consts;
INSERT INTO infrastructure.workspaces (id, organization_id, name, kind, owner_user_id, history_authorized_at, created_at)
SELECT uuidv7(), org, 'Personal', 'personal', o, NULL, now_t FROM import_stage.consts;          -- OD-1: history not authorized by migration
-- hub
INSERT INTO platform.hub_instance (id, hub_id, name, public_key, connectors_enabled, mobile_enabled, created_at, rev, hub_legacy_id)
SELECT 1, optermix.wire_to_uuid(hub_id, 'hb_'), name, decode(pubkey, 'hex'), connectors_enabled::int = 1, mobile_enabled::int = 1, import_stage.ms(created), rev::bigint, hub_id FROM import_stage.hub;
-- devices (desktop and server) and mobile devices into one table
INSERT INTO identity.devices (id, user_id, kind, form, capability_class, name, os, os_version, model, arch, app_version, connector_version,
  key_alg, public_key, public_key_fpr, prev_public_key, prev_valid_until, key_store, scopes, capabilities, approved_at, approved_by_user_id,
  approved_by_session_hash, key_rotated_at, expires_at, last_seen_at, last_ip, reauth_until, revoked_at, revoked_reason, created_at, rev, legacy_id)
SELECT optermix.wire_to_uuid(d.id, 'dv_'), c.o, d.kind, NULL, 'full', d.name, d.os, NULL, NULL, d.arch, d.app_version, d.connector_version,
  'ed25519', decode(d.pubkey, 'hex'), d.pubkey_fpr, decode(d.prev_pubkey, 'hex'), import_stage.ms(d.prev_valid_until), d.key_store,
  import_stage.words(d.scopes), import_stage.j(d.capabilities), import_stage.ms(d.approved), c.o, d.approved_by_session,
  import_stage.ms(d.key_rotated), import_stage.ms(d.expires), import_stage.ms(d.last_seen), import_stage.ip(d.last_ip), NULL,
  import_stage.ms(d.revoked), d.revoked_reason, import_stage.ms(d.created), d.rev::bigint, d.id
FROM import_stage.devices d, import_stage.consts c;
INSERT INTO identity.devices (id, user_id, kind, form, capability_class, name, os, os_version, model, arch, app_version, connector_version,
  key_alg, public_key, public_key_fpr, key_store, scopes, capabilities, approved_at, approved_by_user_id, approved_by_session_hash,
  expires_at, last_seen_at, last_ip, reauth_until, revoked_at, revoked_reason, created_at, rev, legacy_id)
SELECT optermix.wire_to_uuid(m.id, 'dv_'), c.o, 'mobile', m.form, CASE WHEN m.form = 'watch' THEN 'glance' ELSE 'handheld' END, m.name, m.os,
  m.os_version, m.model, NULL, m.app_version, NULL, 'p256', decode(m.pubkey, 'hex'), m.pubkey_fpr, m.key_store, import_stage.words(m.scopes),
  '{}', import_stage.ms(m.approved), c.o, m.approved_by_session, import_stage.ms(m.expires), import_stage.ms(m.last_seen),
  import_stage.ip(m.last_ip), import_stage.ms(m.reauth_until), import_stage.ms(m.revoked), m.revoked_reason, import_stage.ms(m.created), m.rev::bigint, m.id
FROM import_stage.mobile_devices m, import_stage.consts c;
-- live browser sessions only (revoked = 0 and expires > now), section 5
INSERT INTO identity.authentication_sessions (token_hash, user_id, assurance, csrf, created_at, last_seen_at, expires_at, reauth_until, user_agent, address)
SELECT s.id, c.o, 'password', s.csrf, import_stage.s(s.created), import_stage.s(s.last_seen), import_stage.s(s.expires), import_stage.ms(s.reauth_until), s.user_agent, import_stage.ip(s.address)
FROM import_stage.sessions s, import_stage.consts c WHERE s.revoked::int = 0 AND s.expires::bigint > c.now_ms / 1000;
INSERT INTO identity.pairing_windows (id, opened_by_user_id, opened_by_session_hash, code_hash, created_at, expires_at, failures, closed_at, legacy_id)
SELECT optermix.wire_to_uuid(w.id, 'pw_'), c.o, w.opened_by_session, w.code_hash, import_stage.ms(w.created), import_stage.ms(w.expires), w.failures::int, import_stage.ms(w.closed), w.id
FROM import_stage.pairing_windows w, import_stage.consts c;
INSERT INTO infrastructure.machines (id, organization_id, client_id, owner_user_id, owner_device_id, display_name, role, route, core_id, core_name, core_version,
  os, arch, hostname, app_version, capabilities, roots, state, state_since, why, identity_note, reviewed, created_at, last_seen_at, rev, deleted_at, legacy_id)
SELECT optermix.wire_to_uuid(m.id, 'mc_'), c.org, NULL, CASE WHEN m.route = 'connector' THEN c.o END, optermix.wire_to_uuid(m.owner_device, 'dv_'),
  m.display_name, m.role, m.route, m.core_id, m.core_name, m.core_version, m.os, m.arch, m.hostname, m.app_version, import_stage.j(m.capabilities),
  import_stage.j(m.roots), m.state, import_stage.ms(m.state_since), m.why, m.identity_note, m.reviewed::int = 1, import_stage.ms(m.created),
  import_stage.ms(m.last_seen), m.rev::bigint, import_stage.ms(m.deleted), m.id
FROM import_stage.machines m, import_stage.consts c;
INSERT INTO identity.pairing_requests (id, window_id, public_key, public_key_fpr, nonce, name, kind, os, arch, app_version, connector_version, key_store,
  core_id, core_name, core_version, mobile, source_ip, created_at, expires_at, state, deny_reason, device_id, machine_id, legacy_id)
SELECT optermix.wire_to_uuid(r.id, 'pr_'), optermix.wire_to_uuid(r.window_id, 'pw_'), decode(r.pubkey, 'hex'), r.pubkey_fpr, r.nonce, r.name, r.kind, r.os, r.arch,
  r.app_version, r.connector_version, r.key_store, r.core_id, r.core_name, r.core_version, import_stage.j(r.mobile), import_stage.ip(r.source_ip),
  import_stage.ms(r.created), import_stage.ms(r.expires), r.state, r.deny_reason,
  coalesce(optermix.wire_to_uuid(r.device_id, 'dv_'), optermix.wire_to_uuid(r.mobile_device_id, 'dv_')),
  (SELECT m.id FROM infrastructure.machines m WHERE m.id = optermix.wire_to_uuid(r.machine_id, 'mc_')),  -- NULL when the machine is gone (counted)
  r.id
FROM import_stage.pairing_requests r;
INSERT INTO identity.device_request_nonces (device_id, nonce, expires_at)
SELECT optermix.wire_to_uuid(n.device_id, 'dv_'), n.nonce, import_stage.ms(n.expires) FROM import_stage.mobile_nonces n, import_stage.consts c WHERE n.expires::bigint > c.now_ms;
INSERT INTO infrastructure.machine_cores (core_id, organization_id, machine_id, first_seen_at, last_seen_at, retired_at)
SELECT k.core_id, c.org, optermix.wire_to_uuid(k.machine_id, 'mc_'), import_stage.ms(k.first_seen), import_stage.ms(k.last_seen), import_stage.ms(k.retired)
FROM import_stage.machine_cores k, import_stage.consts c;
INSERT INTO infrastructure.machine_sightings (id, organization_id, seen_by, alias, core_id, host, target, version, state, last_seen_at, status, linked_machine_id, legacy_id)
SELECT optermix.wire_to_uuid(g.id, 'sg_'), c.org, optermix.wire_to_uuid(g.seen_by, 'mc_'), g.alias, g.core_id, g.host, g.target, g.version, g.state,
  import_stage.ms(g.last_seen), g.status, optermix.wire_to_uuid(g.linked_machine, 'mc_'), g.id
FROM import_stage.machine_sightings g, import_stage.consts c;
INSERT INTO infrastructure.space_layout_cache (machine_id, organization_id, core_id, version, value, sha256, fetched_at)
SELECT optermix.wire_to_uuid(w.machine_id, 'mc_'), c.org, w.core_id, w.version::bigint, import_stage.j(w.value), w.sha256, import_stage.ms(w.fetched)
FROM import_stage.workspace_cache w, import_stage.consts c;
-- grants, links and SSH connection records made once (3.1)
INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_user_id, capabilities, issued_by, issued_at, reason)
SELECT uuidv7(), c.org, m.id, c.o, ARRAY['view','arrange','control','start','end','files','files_write','git','commit','agent_answer'], c.o, c.now_t, 'migration'
FROM infrastructure.machines m, import_stage.consts c WHERE m.deleted_at IS NULL;
INSERT INTO infrastructure.machine_links (id, organization_id, machine_id, link_kind, device_id, created_at)
SELECT uuidv7(), m.organization_id, m.id, m.route, CASE WHEN m.route = 'connector' THEN m.owner_device_id END, c.now_t
FROM infrastructure.machines m, import_stage.consts c WHERE m.route <> 'none';
INSERT INTO infrastructure.ssh_connections (id, organization_id, machine_id, mode, hub_alias, host, username, host_key_fpr)
SELECT uuidv7(), c.org, optermix.wire_to_uuid(m.id, 'mc_'), 'A', m.hub_alias, NULL, NULL, m.host_key_fpr
FROM import_stage.machines m, import_stage.consts c WHERE m.route = 'hub-ssh';
INSERT INTO synchronization.operation_receipts (op_id, organization_id, actor, machine_id, kind, created_at, status, result, payload_sha256)
SELECT l.op_id, c.org, l.actor, CASE WHEN l.machine_id ~ '^mc_[0-9a-hjkmnp-tv-z]{26}$' THEN optermix.wire_to_uuid(l.machine_id, 'mc_') END, l.kind, import_stage.ms(l.created),
  l.status, import_stage.j(l.result), l.payload_sha256
FROM import_stage.op_log l, import_stage.consts c WHERE l.created::bigint > c.now_ms - 86400000;   -- OP_DEDUPE_MS
INSERT INTO identity.user_preferences (user_id, key, value, rev, updated_at, updated_by)
SELECT c.o, p.key, import_stage.j(p.value), p.rev::bigint, import_stage.ms(p.updated), p.updated_by FROM import_stage.prefs p, import_stage.consts c;

-- 3.3 old audit rows become legacy.audit events, chained in row order (one chain for ORG, one for the instance)
DO $$ DECLARE a record; e activity.security_audit_events; none activity.security_audit_events; o uuid; org uuid; t timestamptz;
  ph_org bytea; ph_inst bytea; sq_org bigint := 0; sq_inst bigint := 0; BEGIN
  SELECT c.o, c.org INTO o, org FROM import_stage.consts c;
  FOR a IN SELECT * FROM import_stage.audit ORDER BY _rowid LOOP
    e := none; t := import_stage.s(a.ts);
    e.id := uuidv7(t - clock_timestamp()); e.received_at := t; e.occurred_at := t; e.event_type := 'legacy.audit';
    e.organization_id := CASE WHEN a.event IN ('setup','db_migrated','hub_renamed','connectors_enabled','mobile_enabled') THEN NULL ELSE org END;
    e.outcome := CASE WHEN a.event LIKE '%\_failed' THEN 'failure'
                      WHEN a.event IN ('input_refused','terminal_start_refused','mobile_bad_signature','mobile_unknown_device') THEN 'denied' ELSE 'success' END;
    -- 'owner' was also written for failed sign-ins: it names the owner only for events that needed the owner's session
    e.actor_kind := CASE WHEN a.actor = 'system' THEN 'system' WHEN a.actor LIKE 'device:%' THEN 'device'
                         WHEN a.actor = 'owner' AND a.event IN ('login','reauth','password_changed','revoke','prefs_changed') THEN 'user' ELSE 'unknown' END;
    e.actor_user_id := CASE WHEN e.actor_kind = 'user' THEN o END;
    e.actor_device_id := CASE WHEN e.actor_kind = 'device' THEN optermix.wire_to_uuid(substr(a.actor, 8), 'dv_') END;
    e.machine_id := optermix.wire_to_uuid(a.machine_id, 'mc_'); e.source_ip := import_stage.ip(a.ip);
    e.detail := jsonb_build_object('legacy_event', a.event, 'legacy_actor', a.actor)
      || CASE WHEN optermix.is_legacy_overflow(a.machine_id) THEN jsonb_build_object('legacy_machine_id', a.machine_id) ELSE '{}' END;
    e.legacy_detail := a.detail;
    IF e.organization_id IS NULL THEN sq_inst := sq_inst + 1; e.chain_seq := sq_inst; e.prev_hash := ph_inst; ELSE sq_org := sq_org + 1; e.chain_seq := sq_org; e.prev_hash := ph_org; END IF;
    e.row_hash := optermix.audit_hash(e.prev_hash, e);
    IF e.organization_id IS NULL THEN ph_inst := e.row_hash; ELSE ph_org := e.row_hash; END IF;
    INSERT INTO activity.security_audit_events SELECT (e).*;
  END LOOP;
END $$;
SELECT optermix.adopt_imported_audit();
-- the import's own event, through the ordinary chain
INSERT INTO activity.security_audit_events (id, received_at, occurred_at, organization_id, event_type, outcome, actor_kind, detail)
SELECT uuidv7(), now_t, now_t, NULL, 'migration.sqlite_import', 'success', 'system', jsonb_build_object('source_sha256', source_sha256) FROM import_stage.consts;
