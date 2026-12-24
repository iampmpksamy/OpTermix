-- M13-S6 (#111): audit chain and retention. Prints PASS or FAIL lines. Leaves the chains valid.
\pset footer off
\pset tuples_only on
\set A '0a000000-0000-7000-8000-00000000000a'
\set B '0b000000-0000-7000-8000-00000000000b'
\set C '0c000000-0000-7000-8000-00000000000c'
\set UA '00000000-0000-7000-8000-0000000a0001'
\set UB '00000000-0000-7000-8000-0000000b0001'
\set ADM '00000000-0000-7000-8000-000000000ad2'
\set Z '00000000-0000-0000-0000-000000000000'
-- one event, received at `at`; NULL organization = instance chain
CREATE FUNCTION proto.ev(org uuid, at timestamptz, detail jsonb DEFAULT '{}') RETURNS void LANGUAGE sql AS $$
  INSERT INTO activity.security_audit_events (id, received_at, occurred_at, organization_id, event_type, outcome, actor_kind, source_ip, detail)
  VALUES (uuidv7(), at, at, org, 'test.event', 'success', 'system', '192.0.2.1', detail) $$;
-- run a change, report the chain's problem, undo the change
CREATE FUNCTION proto.problem_after(chain uuid, change text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN BEGIN EXECUTE change; RAISE EXCEPTION USING ERRCODE = 'ZZ001', MESSAGE = coalesce(optermix.audit_chain_problem(chain), 'none');
  EXCEPTION WHEN SQLSTATE 'ZZ001' THEN RETURN SQLERRM; END; END $$;
GRANT EXECUTE ON FUNCTION proto.ev(uuid, timestamptz, jsonb) TO optermix_app, optermix_worker;
-- Canonical form
SELECT proto.expect('S6.01', 'canonical form: key order, escapes, nesting, no spaces', '{"a":[1,true,null,"é\n\"\\"],"aa":{"B":2,"b":1},"b":-5}',
  optermix.canonical_json('{"b": -5, "aa": {"b": 1.0, "B": 2}, "a": [1, true, null, "é\n\"\\"]}'));
SELECT proto.expect_try('S6.02', 'a fraction is refused, not rounded', '22023', $$SELECT optermix.canonical_json('{"a": 1.5}')$$);
-- The database sets the chain fields
SET SESSION AUTHORIZATION optermix_app;
BEGIN; SELECT proto.ctx(:'C', '00000000-0000-7000-8000-0000000c0001') \g /dev/null
INSERT INTO activity.security_audit_events (id, received_at, occurred_at, organization_id, event_type, outcome, actor_kind, detail, chain_seq, prev_hash, row_hash)
VALUES (uuidv7(), now(), now(), :'C', 'forged', 'success', 'system', '{}', 999, '\x01', '\x02') RETURNING chain_seq < 999 AND length(row_hash) = 32 AS ok \gset
SELECT proto.expect('S6.10', 'the writer cannot choose sequence or hash', 'true', :'ok'::boolean::text);
SELECT proto.expect_try('S6.11', 'an event dated back is refused', '22023', format('SELECT proto.ev(%L, now() - interval ''1 day'')', :'C'));
SELECT proto.expect_try('S6.12', 'an event for another organization is refused', '42501', format('SELECT proto.ev(%L, now())', :'A'));
SELECT proto.expect_try('S6.13', 'the application cannot read or change a chain head', '42501', 'UPDATE activity.audit_chain_heads SET last_seq = 0');
SELECT proto.expect_try('S6.14', 'the application may run the expiry as a whole (0016), which removes only what is due', 'ACCEPTED', 'SELECT * FROM optermix.run_retention()');
SELECT proto.expect_try('S6.14b', '... and cannot delete an audit event itself', '42501', 'DELETE FROM activity.security_audit_events');
SELECT proto.expect_try('S6.15', 'or drop a month', '42501', 'SELECT platform.drop_audit_partition(''security_audit_events_200001'')');
COMMIT;
BEGIN; SELECT proto.ctx(NULL, NULL) \g /dev/null
SELECT proto.expect_try('S6.16', 'an event before sign-in goes to the instance chain', 'ACCEPTED', 'SELECT proto.ev(NULL, now(), ''{"reason": "bad password"}'')'); COMMIT;
BEGIN; SELECT proto.ctx(:'A', :'UA') \g /dev/null
SELECT proto.expect('S6.17', 'an owner does not see the instance chain', '0', (SELECT count(*)::text FROM activity.security_audit_events WHERE organization_id IS NULL)); COMMIT;
BEGIN; SELECT proto.ctx(NULL, :'ADM') \g /dev/null
SELECT proto.expect('S6.18', 'an Instance Administrator sees it, and nothing else', '1/0', (SELECT count(*) FILTER (WHERE organization_id IS NULL) || '/' || count(*) FILTER (WHERE organization_id IS NOT NULL) FROM activity.security_audit_events)); COMMIT;
RESET SESSION AUTHORIZATION;
-- Tampering, as the superuser
SELECT count(proto.ev(:'C', now(), jsonb_build_object('n', g))) FROM generate_series(1, 20) g \g /dev/null
SELECT proto.expect('S6.20', 'control: every chain verifies', '-', (SELECT coalesce(string_agg(chain_id::text || problem, ','), '-') FROM optermix.verify_audit()));
SELECT proto.expect('S6.21', 'one changed field is found', 'event 5 was changed', proto.problem_after(:'C', format('UPDATE activity.security_audit_events SET outcome = ''denied'' WHERE organization_id = %L AND chain_seq = 5', :'C')));
SELECT proto.expect('S6.22', 'a changed event with its own hash recomputed is found at the next one', 'event 6 does not follow event 5', proto.problem_after(:'C',
  format('UPDATE activity.security_audit_events e SET detail = ''{"x":1}'' WHERE organization_id = %L AND chain_seq = 5; UPDATE activity.security_audit_events e SET row_hash = optermix.audit_hash(prev_hash, e) WHERE organization_id = %1$L AND chain_seq = 5', :'C')));
SELECT proto.expect('S6.23', 'a removed event is found', 'missing or repeated event after 4', proto.problem_after(:'C', format('DELETE FROM activity.security_audit_events WHERE organization_id = %L AND chain_seq = 5', :'C')));
SELECT proto.expect('S6.24', 'a cut-off end is found', 'events after 9 are missing', proto.problem_after(:'C', format('DELETE FROM activity.security_audit_events WHERE organization_id = %L AND chain_seq > 9', :'C')));
SELECT proto.expect('S6.25', 'removing the client address breaks nothing', 'none', proto.problem_after(:'C', 'UPDATE activity.security_audit_events SET source_ip = NULL'));
BEGIN;
UPDATE activity.security_audit_events SET outcome = 'denied' WHERE organization_id = :'C' AND chain_seq = 5;
SET SESSION AUTHORIZATION optermix_worker;
SELECT proto.expect('S6.26', 'the daily check reports it', 'event 5 was changed', (SELECT problem FROM optermix.verify_audit()));
RESET SESSION AUTHORIZATION;
SELECT proto.expect('S6.27', 'and writes it into that chain', '1', (SELECT count(*)::text FROM activity.security_audit_events WHERE organization_id = :'C' AND event_type = 'audit.chain_broken'));
ROLLBACK;
-- Policies
SELECT proto.expect('S6.30', 'the default periods (OD-7, Q8)', 'ai_prompt_history=1825 ai_task_history=1825 command_history=1825 daily_journal=- infrastructure_metrics=180 knowledge_entry=- nas_maintenance=1825 operational_activity=1825 pairing=90 security_audit=1095 task_artifact=project+90 terminal_recording=90',
  (SELECT string_agg(data_class || '=' || coalesce(keep_days::text, 'project+' || keep_after_project_end_days, '-'), ' ' ORDER BY data_class) FROM platform.retention_policies));
SELECT proto.expect_try('S6.31', 'an audit floor below 1 year is refused', '23514', $$UPDATE platform.retention_policies SET floor_days = 364 WHERE data_class = 'security_audit'$$);
SELECT proto.expect_try('S6.32', 'a period below its floor is refused', '23514', $$UPDATE platform.retention_policies SET keep_days = 364 WHERE data_class = 'security_audit'$$);
SELECT proto.expect('S6.33', 'default for an organization', '1095', optermix.keep_days(:'A', 'security_audit')::text);
INSERT INTO platform.retention_policies (id, organization_id, client_id, data_class, keep_days, floor_days, version, created_at) VALUES
  (uuidv7(), :'A', NULL, 'security_audit', 400, 365, 1, now()), (uuidv7(), :'B', NULL, 'security_audit', 400, 365, 1, now()),
  (uuidv7(), :'B', '0b000000-0000-7000-8000-0000000000b1', 'security_audit', 2000, 2000, 1, now());
SELECT proto.expect('S6.34', 'an organization''s own period; a stricter client floor wins', '400/2000', optermix.keep_days(:'A', 'security_audit') || '/' || optermix.keep_days(:'B', 'security_audit'));
SET SESSION AUTHORIZATION optermix_app;
BEGIN; SELECT proto.ctx(:'A', :'UA') \g /dev/null
SELECT proto.expect('S6.36', 'a member reads the defaults and their own policy, not that of B', '12/1/0', (SELECT count(*) FILTER (WHERE organization_id IS NULL) || '/' || count(*) FILTER (WHERE organization_id = :'A') || '/' || count(*) FILTER (WHERE organization_id = :'B') FROM platform.retention_policies));
SELECT proto.expect_try('S6.37', 'and cannot change them directly', '42501', 'UPDATE platform.retention_policies SET keep_days = 366'); COMMIT;
RESET SESSION AUTHORIZATION;
-- Expiry. Organization D gets a chain of three years: old rows must come before new ones.
\set D '0d000000-0000-7000-8000-00000000000d'
INSERT INTO identity.organizations (id, name, slug, kind, created_at, updated_at) VALUES (:'D', 'Org D', 'org-d', 'standard', now(), now());
SELECT platform.ensure_partitions((now() - interval '42 months')::date, 44) \g /dev/null
SELECT count(proto.ev(:'D', now() - make_interval(days => 1200 - g * 10))) FROM generate_series(0, 119) g \g /dev/null
INSERT INTO identity.emergency_access (id, organization_id, user_id, reason, scope, started_at, expires_at, audit_event_id, audit_received_at, requested_at, minutes, mfa_method, mfa_verified_at, approval_state)
SELECT uuidv7(), :'D', :'ADM', 'an old, ended access', '{activity}', received_at, received_at + interval '1 hour', id, received_at, received_at, 60, 'totp', received_at, 'not_required'
  FROM activity.security_audit_events WHERE organization_id = :'D' AND chain_seq IN (1, 100);
INSERT INTO identity.pairing_windows (id, opened_by_session_hash, code_hash, created_at, expires_at)
SELECT uuidv7(), 'h', 'h', t, t + interval '5 minutes' FROM unnest(ARRAY[now() - interval '91 days', now() - interval '89 days']) t;
INSERT INTO identity.pairing_requests (id, window_id, public_key, public_key_fpr, nonce, name, kind, os, arch, app_version, connector_version, key_store, core_id, core_name, core_version, created_at, expires_at, state)
SELECT uuidv7(), id, '\x00', 'f', id::text, 'n', 'desktop', 'o', 'a', 'v', 'v', 'k', 'c', 'c', 'v', created_at, expires_at, 'claimed' FROM identity.pairing_windows;
INSERT INTO identity.authentication_sessions (token_hash, user_id, csrf, created_at, last_seen_at, expires_at, user_agent)
SELECT 's' || d, :'UA', 'c', now() - make_interval(days => d + 1), now() - make_interval(days => d), now() - make_interval(days => d), 'u' FROM unnest(ARRAY[1094, 1096]) d;
SELECT count(*) AS cbefore FROM activity.security_audit_events WHERE organization_id = :'C' \gset
INSERT INTO platform.retention_policies (id, organization_id, data_class, keep_days, floor_days, legal_hold, version, created_at) VALUES (uuidv7(), :'D', 'command_history', 1825, 0, true, 1, now());
SET SESSION AUTHORIZATION optermix_worker;
SELECT proto.expect('S6.41', 'under a legal hold no audit of D is removed; old session, pairing rows are', 'pairing=2 request_nonce=0 session=1', (SELECT string_agg(data_class || '=' || removed, ' ' ORDER BY data_class) FROM optermix.run_retention()));
RESET SESSION AUTHORIZATION;
UPDATE platform.retention_policies SET superseded_at = now() WHERE legal_hold;
SET SESSION AUTHORIZATION optermix_worker;
SELECT proto.expect('S6.42', 'the hold ends: what is older than 1095 days goes', 'security_audit=11', (SELECT string_agg(data_class || '=' || removed, ' ') FROM optermix.run_retention() WHERE organization_id = :'D'));
SELECT proto.expect('S6.43', 'a second run removes nothing', '0', (SELECT sum(removed)::text FROM optermix.run_retention()));
SELECT proto.expect('S6.44', 'every chain still verifies after the purge', '-', (SELECT coalesce(string_agg(problem, ','), '-') FROM optermix.verify_audit()));
RESET SESSION AUTHORIZATION;
SELECT proto.expect('S6.45', 'the purge is an event with the last purged hash', 'true', (SELECT (e.detail->>'last_row_hash' = encode(h.purged_hash, 'hex') AND (e.detail->>'last_seq')::bigint = h.purged_seq AND (e.detail->>'rows')::int = 11)::text
  FROM activity.security_audit_events e JOIN activity.audit_chain_heads h ON h.chain_id = e.organization_id WHERE e.organization_id = :'D' AND e.event_type = 'retention.purged'));
SELECT proto.expect('S6.46', 'the emergency row of a purged event went with it, the other stayed', '1', (SELECT count(*)::text FROM identity.emergency_access WHERE organization_id = :'D'));
SELECT proto.expect('S6.47', 'the empty months are gone, the oldest month left holds events', 'true', (SELECT (to_char(min(received_at) AT TIME ZONE 'UTC', 'YYYYMM') >= (SELECT min(right(relname, 6)) FROM pg_class WHERE relname ~ '^security_audit_events_\d{6}$' AND relispartition))::text
  FROM activity.security_audit_events) );
SELECT proto.expect('S6.48', 'no month older than the period is left', '0', (SELECT count(*)::text FROM pg_class WHERE relispartition AND relkind = 'r' AND relname ~ '^security_audit_events_\d{6}$' AND to_date(right(relname, 6), 'YYYYMM') + interval '1 month' < now() - interval '1096 days'));
SELECT proto.expect('S6.49', 'another organization lost nothing', :'cbefore', (SELECT count(*)::text FROM activity.security_audit_events WHERE organization_id = :'C'));
BEGIN;
UPDATE platform.retention_policies SET keep_days = 400, floor_days = 365 WHERE data_class = 'security_audit' AND organization_id IS NULL;
UPDATE activity.security_audit_events SET outcome = 'denied' WHERE organization_id = :'D' AND chain_seq = 100;
SELECT proto.expect('S6.51', 'a damaged chain is kept as evidence', '0', (SELECT count(*)::text FROM optermix.run_retention() WHERE organization_id = :'D' AND data_class = 'security_audit'));
ROLLBACK;
SELECT proto.expect_try('S6.52', 'a month of the last year cannot be dropped', '22023', format('SELECT platform.drop_audit_partition(%L)', 'security_audit_events_' || to_char(now() AT TIME ZONE 'UTC', 'YYYYMM')));
SELECT proto.expect('S6.53', 'start-up check still finds nothing', 'none', proto.problems_after('SELECT 1'));
-- 10,000 events (EVENT-SCHEMA.md section 14 item 5)
SELECT count(proto.ev(:'C', clock_timestamp(), jsonb_build_object('n', g, 'text', 'ünï "x"' || chr(10) || g))) FROM generate_series(1, 10000) g \g /dev/null
SELECT proto.expect('S6.60', '10,000 events verify', 'none', coalesce(optermix.audit_chain_problem(:'C'), 'none'));
