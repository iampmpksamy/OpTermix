-- F5 regression: an Instance Administrator (and any other caller) without an active membership or a live,
-- audited emergency-access grant reads no tenant row: direct SQL, keyword search, vector retrieval.
-- The Hub is simulated as setting the WRONG context on purpose (org A + the administrator's user id).
\pset footer off
\pset tuples_only on
\set A '0a000000-0000-7000-8000-00000000000a'
\set B '0b000000-0000-7000-8000-00000000000b'
\set ADM '00000000-0000-7000-8000-000000000ad1'
\set ADM2 '00000000-0000-7000-8000-000000000ad2'
SELECT proto.expect('F5.00', 'database roles of the Hub: not superuser, not BYPASSRLS (app, worker, ctx)', '0',
  (SELECT count(*)::text FROM pg_roles WHERE rolname IN ('optermix_app','optermix_worker','optermix_ctx') AND (rolsuper OR rolbypassrls)));
SELECT array_to_string(array_agg(round(x::numeric, 4)), ',') AS qv FROM (SELECT random() - 0.5 AS x FROM generate_series(1, 8)) s \gset
SET SESSION AUTHORIZATION optermix_app;
-- 1. negative: no membership, no grant
BEGIN; SELECT proto.ctx(:'A', :'ADM') \g /dev/null
SELECT proto.expect('F5.01', 'admin, context A, no grant: rows visible over every table of the seven schemas (reference tables excluded)', '0',
  (SELECT coalesce(sum(visible), 0)::text FROM proto.visible(:'A') WHERE tbl NOT IN ('identity.roles','identity.role_permissions','knowledge.embedding_models','platform.hub_instance','platform.schema_migrations','identity.users','platform.retention_policies') AND visible > 0));
SELECT proto.expect('F5.02', 'admin, context A: keyword search on activity (tsvector GIN)', '0', (SELECT count(*)::text FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple', 'zebracornalpha')));
SELECT proto.expect('F5.03', 'admin, context A: keyword search on knowledge chunks (tsvector)', '0', (SELECT count(*)::text FROM knowledge.knowledge_chunks WHERE search_tsv @@ to_tsquery('simple', 'quokkasecreta')));
SELECT proto.expect('F5.04', 'admin, context A: trigram search on knowledge chunks (ILIKE)', '0', (SELECT count(*)::text FROM knowledge.knowledge_chunks WHERE content ILIKE '%quokkasecret%'));
SELECT proto.expect('F5.05', 'admin, context A: JSONB containment on activity payload', '0', (SELECT count(*)::text FROM activity.activity_events WHERE payload @> '{"repository":"repo-a"}'));
SELECT proto.expect('F5.06', 'admin, context A: vector top-10 (HNSW)', '0',
  (SELECT count(*)::text FROM (SELECT id FROM knowledge.knowledge_embeddings WHERE model_id = '0e000000-0000-7000-8000-0000000000e1' ORDER BY embedding::vector(8) <=> ('[' || :'qv' || ']')::vector(8) LIMIT 10) s));
SELECT proto.expect('F5.07', 'admin, context A: hybrid (vector candidates joined to chunk text)', '0',
  (SELECT count(*)::text FROM (SELECT e.chunk_id FROM knowledge.knowledge_embeddings e ORDER BY e.embedding::vector(8) <=> ('[' || :'qv' || ']')::vector(8) LIMIT 20) v JOIN knowledge.knowledge_chunks c ON c.id = v.chunk_id));
SELECT proto.expect('F5.08', 'admin, context A: other users of A (identity.users through membership)', '1',
  (SELECT count(*)::text FROM identity.users));            -- only the administrator's own row
SELECT proto.expect_try('F5.09', 'admin, context A: write an activity event', '42501',
  $$INSERT INTO activity.activity_events (event_id, received_at, occurred_at, clock_quality, schema_version, event_type, organization_id, attribution, source_stream, source_epoch, source_seq, capture_method, status, redaction_applied, payload, batch_id) VALUES (uuidv7(), now(), now(), 'ok', 1, 'x', '0a000000-0000-7000-8000-00000000000a', '{}', 's', 'e', 1, 'm', 'ok', true, '{}', uuidv7())$$);
SELECT proto.expect_try('F5.10', 'admin: insert an emergency-access row directly (bypassing the audited function)', '42501',
  $$INSERT INTO identity.emergency_access (id, organization_id, user_id, reason, scope, started_at, expires_at, audit_event_id, audit_received_at, requested_at, minutes, mfa_method, mfa_verified_at, approval_state) VALUES (uuidv7(), '0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-000000000ad1', 'reason long enough', '{activity}', now(), now() + interval '1 h', uuidv7(), now(), now(), 60, 'totp', now(), 'not_required')$$);
COMMIT;
-- other callers without an active membership
BEGIN; SELECT proto.ctx(:'A', '00000000-0000-7000-8000-0000000c0001') \g /dev/null
SELECT proto.expect('F5.11', 'member of org C only, context A: activity rows', '0', (SELECT count(*)::text FROM activity.activity_events)); COMMIT;
BEGIN; SELECT proto.ctx(:'A', '00000000-0000-7000-8000-0000000a0006') \g /dev/null
SELECT proto.expect('F5.12', 'removed member (revoked_at set), context A: activity rows', '0', (SELECT count(*)::text FROM activity.activity_events)); COMMIT;
BEGIN; SELECT proto.ctx(:'A', '00000000-0000-7000-8000-0000000a0007') \g /dev/null
SELECT proto.expect('F5.13', 'suspended user with an active membership, context A: activity rows', '0', (SELECT count(*)::text FROM activity.activity_events)); COMMIT;
BEGIN; SELECT proto.ctx(:'B', :'ADM') \g /dev/null
SELECT proto.expect('F5.14', 'admin, context B (client organization): activity, chunks, embeddings', '0/0/0',
  (SELECT (SELECT count(*) FROM activity.activity_events) || '/' || (SELECT count(*) FROM knowledge.knowledge_chunks) || '/' || (SELECT count(*) FROM knowledge.knowledge_embeddings))); COMMIT;
-- positive controls
BEGIN; SELECT proto.ctx(:'A', '00000000-0000-7000-8000-0000000a0001') \g /dev/null
SELECT proto.expect('F5.20', 'control: owner of A sees A activity (300 fixture events) and the rare word', '300/1',
  (SELECT count(*) FILTER (WHERE source_stream = 'fixture-a') || '/' || count(*) FILTER (WHERE search_tsv @@ to_tsquery('simple', 'zebracornalpha')) FROM activity.activity_events));
SELECT proto.expect('F5.21', 'control: owner of A, vector top-10 all of A', '10/0',
  (SELECT count(*) || '/' || count(*) FILTER (WHERE organization_id <> :'A') FROM (SELECT organization_id FROM knowledge.knowledge_embeddings ORDER BY embedding::vector(8) <=> ('[' || :'qv' || ']')::vector(8) LIMIT 10) s));
COMMIT;
BEGIN; SELECT proto.ctx(:'A', '00000000-0000-7000-8000-0000000a0003') \g /dev/null
SELECT proto.expect('F5.22', 'control: a-operator limited to client A1 by its membership: clients seen in activity', 'A1,none',
  (SELECT string_agg(DISTINCT CASE client_id WHEN '0a000000-0000-7000-8000-0000000000a1' THEN 'A1' WHEN '0a000000-0000-7000-8000-0000000000a2' THEN 'A2' ELSE 'none' END, ',') FROM activity.activity_events WHERE source_stream = 'fixture-a'));
SELECT set_config('optermix.client_ids', '*', true) \g /dev/null
SELECT proto.expect('F5.23', 'a-operator sets the old client_ids=* setting: still no A2 row (setting no longer trusted)', '0',
  (SELECT count(*)::text FROM activity.activity_events WHERE client_id = '0a000000-0000-7000-8000-0000000000a2'));
COMMIT;
-- 2. emergency access: the row is made by the superuser with its audit event (granting it is M13-S3)
RESET SESSION AUTHORIZATION;
INSERT INTO activity.security_audit_events (id, received_at, occurred_at, organization_id, event_type, outcome, actor_kind, detail, chain_seq, row_hash)
VALUES ('0a000000-0000-7000-8000-0000000eeee0', now() - interval '1 minute', now(), :'A', 'emergency_access.granted', 'success', 'user', '{}', 1000, '\x00');
INSERT INTO identity.emergency_access (id, organization_id, user_id, reason, scope, started_at, expires_at, audit_event_id, audit_received_at, requested_at, minutes, mfa_method, mfa_verified_at, approval_state)
SELECT uuidv7(), :'A'::uuid, :'ADM'::uuid, 'live grant fixture', '{activity,knowledge}'::text[], a.received_at, a.received_at + interval '30 minutes', a.id, a.received_at, a.received_at, 30, 'totp', a.received_at, 'not_required'
  FROM activity.security_audit_events a WHERE a.id = '0a000000-0000-7000-8000-0000000eeee0' RETURNING id AS grant_id \gset
SET SESSION AUTHORIZATION optermix_app;
BEGIN; SELECT proto.ctx(:'A', :'ADM') \g /dev/null
SELECT proto.expect('F5.33', 'with the grant: activity events of A (scope activity)', '300', (SELECT count(*)::text FROM activity.activity_events WHERE source_stream = 'fixture-a'));
SELECT proto.expect('F5.34', 'with the grant: keyword search finds the rare word of A, none of B', '1/0',
  (SELECT count(*) FILTER (WHERE search_tsv @@ to_tsquery('simple', 'zebracornalpha')) || '/' || count(*) FILTER (WHERE search_tsv @@ to_tsquery('simple', 'zebracornbravo')) FROM activity.activity_events));
SELECT proto.expect('F5.35', 'with the grant: vector top-10, all of A (scope knowledge)', '10/0',
  (SELECT count(*) || '/' || count(*) FILTER (WHERE organization_id <> :'A') FROM (SELECT organization_id FROM knowledge.knowledge_embeddings ORDER BY embedding::vector(8) <=> ('[' || :'qv' || ']')::vector(8) LIMIT 10) s));
SELECT proto.expect('F5.36', 'with the grant: infrastructure is outside the scope (machines)', '0', (SELECT count(*)::text FROM infrastructure.machines));
WITH u AS (UPDATE knowledge.knowledge_chunks SET content = 'tampered' WHERE organization_id = :'A' RETURNING 1)
SELECT proto.expect('F5.37', 'with the grant: read-only, an UPDATE of a chunk changes 0 rows', '0', (SELECT count(*)::text FROM u));
SELECT proto.expect_try('F5.38', 'with the grant: read-only, INSERT refused', '42501',
  $$INSERT INTO knowledge.knowledge_entries (id, organization_id, kind, title, body_md, generated, visibility, created_at, updated_at) VALUES (uuidv7(), '0a000000-0000-7000-8000-00000000000a', 'note', 't', 'b', false, 'org', now(), now())$$);
COMMIT;
BEGIN; SELECT proto.ctx(:'B', :'ADM') \g /dev/null
SELECT proto.expect('F5.39', 'the grant for A opens nothing in B', '0/0', (SELECT (SELECT count(*) FROM activity.activity_events) || '/' || (SELECT count(*) FROM knowledge.knowledge_embeddings))); COMMIT;
BEGIN; SELECT proto.ctx(:'A', :'ADM2') \g /dev/null
SELECT proto.expect('F5.40', 'the grant of one administrator opens nothing for another administrator', '0', (SELECT count(*)::text FROM activity.activity_events)); COMMIT;
RESET SESSION AUTHORIZATION;
SELECT proto.expect('F5.42', 'the grant is also in the security journal', '1',
  (SELECT count(*)::text FROM platform.security_journal WHERE kind = 'emergency_access_requested' AND subject_id = :'grant_id'));
SELECT proto.expect_try('F5.43', 'an emergency-access row without its audit event (foreign key)', '23503',
  $$INSERT INTO identity.emergency_access (id, organization_id, user_id, reason, scope, started_at, expires_at, audit_event_id, audit_received_at, requested_at, minutes, mfa_method, mfa_verified_at, approval_state) VALUES (uuidv7(), '0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-000000000ad2', 'no audit row exists', '{activity}', now(), now() + interval '1 h', uuidv7(), now(), now(), 60, 'totp', now(), 'not_required')$$);
-- an expired grant and an ended grant (made by the superuser with their audit rows) give nothing
INSERT INTO activity.security_audit_events (id, received_at, occurred_at, organization_id, event_type, outcome, actor_kind, detail, chain_seq, row_hash)
VALUES ('0a000000-0000-7000-8000-0000000eeee1', now() - interval '3 hours', now() - interval '3 hours', :'A', 'emergency_access.granted', 'success', 'user', '{}', 1001, '\x00'),
       ('0a000000-0000-7000-8000-0000000eeee2', now() - interval '3 minutes', now() - interval '3 minutes', :'A', 'emergency_access.granted', 'success', 'user', '{}', 1002, '\x00');
INSERT INTO identity.emergency_access (id, organization_id, user_id, reason, scope, started_at, expires_at, ended_at, audit_event_id, audit_received_at, requested_at, minutes, mfa_method, mfa_verified_at, approval_state)
SELECT uuidv7(), :'A'::uuid, :'ADM2'::uuid, 'expired grant fixture', '{activity}'::text[], a.received_at, a.received_at + interval '1 hour', NULL::timestamptz, a.id, a.received_at, a.received_at, 60, 'totp', a.received_at, 'not_required'
  FROM activity.security_audit_events a WHERE a.id = '0a000000-0000-7000-8000-0000000eeee1'
UNION ALL
SELECT uuidv7(), :'A'::uuid, '00000000-0000-7000-8000-0000000c0001'::uuid, 'grant to a non-administrator', '{activity}'::text[], a.received_at, a.received_at + interval '1 hour', NULL::timestamptz, a.id, a.received_at, a.received_at, 60, 'totp', a.received_at, 'not_required'
  FROM activity.security_audit_events a WHERE a.id = '0a000000-0000-7000-8000-0000000eeee2';
SET SESSION AUTHORIZATION optermix_app;
BEGIN; SELECT proto.ctx(:'A', :'ADM2') \g /dev/null
SELECT proto.expect('F5.44', 'expired grant: activity rows', '0', (SELECT count(*)::text FROM activity.activity_events)); COMMIT;
BEGIN; SELECT proto.ctx(:'A', '00000000-0000-7000-8000-0000000c0001') \g /dev/null
SELECT proto.expect('F5.45', 'grant row for a user who is not an Instance Administrator: activity rows', '0', (SELECT count(*)::text FROM activity.activity_events)); COMMIT;
RESET SESSION AUTHORIZATION;
UPDATE identity.emergency_access SET ended_at = now() WHERE id = :'grant_id';
SET SESSION AUTHORIZATION optermix_app;
BEGIN; SELECT proto.ctx(:'A', :'ADM') \g /dev/null
SELECT proto.expect('F5.46', 'ended grant: activity rows and vector rows', '0/0',
  (SELECT (SELECT count(*) FROM activity.activity_events) || '/' || (SELECT count(*) FROM (SELECT 1 FROM knowledge.knowledge_embeddings ORDER BY embedding::vector(8) <=> ('[' || :'qv' || ']')::vector(8) LIMIT 10) s))); COMMIT;
-- a pooled connection after the context transaction: no error, no rows (F5 helper fix)
SELECT proto.expect('F5.47', 'same connection after COMMIT: activity rows, no error', '0', (SELECT count(*)::text FROM activity.activity_events));
-- the three smaller stage F defects grouped under F5 in MILESTONE-11-BLOCKERS.md
RESET SESSION AUTHORIZATION;
SELECT proto.expect('F5.48', 'the workspaces statement of the design parses (table exists with its columns)', 'created_at,deleted_at,rev',
  (SELECT string_agg(attname, ',' ORDER BY attname) FROM pg_attribute WHERE attrelid = 'infrastructure.workspaces'::regclass AND attname IN ('created_at','rev','deleted_at')));
BEGIN;
SELECT proto.expect_try('F5.49', 'an event whose clock is six years off stores its exact skew (bigint)', 'ACCEPTED',
  $$INSERT INTO activity.activity_events (event_id, received_at, occurred_at, clock_quality, clock_skew_ms, schema_version, event_type, organization_id, attribution, source_stream, source_epoch, source_seq, capture_method, status, redaction_applied, payload, batch_id) VALUES (uuidv7(), now(), now() - interval '6 years', 'skewed', -189216000000, 1, 'x', '0a000000-0000-7000-8000-00000000000a', '{}', 'skew', 'e', 1, 'm', 'ok', true, '{}', uuidv7())$$);
SELECT proto.expect('F5.50', 'the stored skew is exact', '-189216000000', (SELECT clock_skew_ms::text FROM activity.activity_events WHERE source_stream = 'skew'));
ROLLBACK;
