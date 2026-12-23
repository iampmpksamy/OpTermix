-- Generated fixtures for F1, F3 and F5 (synthetic, random values, no real data). Run as `postgres`
-- (loading bypasses RLS; every test then runs as optermix_app).
\set ON_ERROR_STOP 1
SELECT setseed(0.11);
-- Organizations (OD-4): A standard; B an independent client organization managed by A; C unrelated.
INSERT INTO identity.organizations (id, name, slug, kind, managing_organization_id, created_at, updated_at) VALUES
 ('0a000000-0000-7000-8000-00000000000a', 'Org A', 'org-a', 'standard', NULL, now(), now()),
 ('0b000000-0000-7000-8000-00000000000b', 'Org B (client organization)', 'org-b', 'client', '0a000000-0000-7000-8000-00000000000a', now(), now()),
 ('0c000000-0000-7000-8000-00000000000c', 'Org C', 'org-c', 'standard', NULL, now(), now());
INSERT INTO infrastructure.clients (id, organization_id, name, created_at) VALUES
 ('0a000000-0000-7000-8000-0000000000a1', '0a000000-0000-7000-8000-00000000000a', 'Client group A1', now()),
 ('0a000000-0000-7000-8000-0000000000a2', '0a000000-0000-7000-8000-00000000000a', 'Client group A2', now()),
 ('0b000000-0000-7000-8000-0000000000b1', '0b000000-0000-7000-8000-00000000000b', 'Client group B1', now());
INSERT INTO identity.roles VALUES ('owner',50),('admin',40),('operator',30),('viewer',20),('auditor',10);
INSERT INTO identity.users (id, username, is_instance_admin, status, created_at, updated_at) VALUES
 ('00000000-0000-7000-8000-0000000a0001','a-owner',        false,'active',   now(),now()),
 ('00000000-0000-7000-8000-0000000a0003','a-operator',     false,'active',   now(),now()),
 ('00000000-0000-7000-8000-0000000a0004','a-viewer',       false,'active',   now(),now()),
 ('00000000-0000-7000-8000-0000000a0006','a-ex-member',    false,'active',   now(),now()),
 ('00000000-0000-7000-8000-0000000a0007','a-suspended',    false,'suspended',now(),now()),
 ('00000000-0000-7000-8000-0000000b0001','b-owner',        false,'active',   now(),now()),
 ('00000000-0000-7000-8000-0000000c0001','c-owner',        false,'active',   now(),now()),
 ('00000000-0000-7000-8000-000000000ad1','instance-admin', true, 'active',   now(),now()),
 ('00000000-0000-7000-8000-000000000ad2','instance-admin-2',true,'active',   now(),now());
INSERT INTO identity.memberships (id, organization_id, user_id, role_code, status, created_at, revoked_at) VALUES
 ('0a000000-0000-7000-8000-00000000a001','0a000000-0000-7000-8000-00000000000a','00000000-0000-7000-8000-0000000a0001','owner','active',now(),NULL),
 ('0a000000-0000-7000-8000-00000000a003','0a000000-0000-7000-8000-00000000000a','00000000-0000-7000-8000-0000000a0003','operator','active',now(),NULL),
 ('0a000000-0000-7000-8000-00000000a004','0a000000-0000-7000-8000-00000000000a','00000000-0000-7000-8000-0000000a0004','viewer','active',now(),NULL),
 ('0a000000-0000-7000-8000-00000000a006','0a000000-0000-7000-8000-00000000000a','00000000-0000-7000-8000-0000000a0006','operator','active',now(),now() - interval '1 day'),
 ('0a000000-0000-7000-8000-00000000a007','0a000000-0000-7000-8000-00000000000a','00000000-0000-7000-8000-0000000a0007','operator','active',now(),NULL),
 ('0b000000-0000-7000-8000-00000000b001','0b000000-0000-7000-8000-00000000000b','00000000-0000-7000-8000-0000000b0001','owner','active',now(),NULL),
 ('0c000000-0000-7000-8000-00000000c001','0c000000-0000-7000-8000-00000000000c','00000000-0000-7000-8000-0000000c0001','owner','active',now(),NULL);
-- a-operator is limited to client group A1 (taken from the membership, not from a request setting)
INSERT INTO identity.membership_clients VALUES ('0a000000-0000-7000-8000-00000000a003','0a000000-0000-7000-8000-0000000000a1','0a000000-0000-7000-8000-00000000000a');
INSERT INTO identity.service_identities (id, organization_id, name, token_hash, scopes, created_at, expires_at) VALUES
 ('0a000000-0000-7000-8000-0000000005a1','0a000000-0000-7000-8000-00000000000a','svc-a', encode(sha256('svc-a'::bytea),'hex'), '{read}', now(), now() + interval '1 year'),
 ('0b000000-0000-7000-8000-0000000005b1','0b000000-0000-7000-8000-00000000000b','svc-b', encode(sha256('svc-b'::bytea),'hex'), '{read}', now(), now() + interval '1 year');
INSERT INTO infrastructure.workspaces (id, organization_id, name, created_at) VALUES
 ('0a000000-0000-7000-8000-0000000003a1','0a000000-0000-7000-8000-00000000000a','ws-a', now()),
 ('0b000000-0000-7000-8000-0000000003b1','0b000000-0000-7000-8000-00000000000b','ws-b', now());
INSERT INTO infrastructure.projects (id, organization_id, workspace_id, name, created_at) VALUES
 ('0a000000-0000-7000-8000-0000000004a1','0a000000-0000-7000-8000-00000000000a','0a000000-0000-7000-8000-0000000003a1','proj-a', now()),
 ('0a000000-0000-7000-8000-0000000004a2','0a000000-0000-7000-8000-00000000000a','0a000000-0000-7000-8000-0000000003a1','proj-a2', now()),
 ('0b000000-0000-7000-8000-0000000004b1','0b000000-0000-7000-8000-00000000000b','0b000000-0000-7000-8000-0000000003b1','proj-b', now());
-- Machines: A 6 (2 in A1, 2 in A2, 2 without client), B 4, C 2. Fixed ids: <org>...00m<n>
INSERT INTO infrastructure.machines (id, organization_id, client_id, display_name, role, route, core_id, created_at)
SELECT ('0' || o || '000000-0000-7000-8000-00000000' || lpad(g::text, 4, '0'))::uuid, ('0' || o || '000000-0000-7000-8000-00000000000' || o)::uuid,
       CASE WHEN o = 'a' AND g <= 2 THEN '0a000000-0000-7000-8000-0000000000a1'::uuid WHEN o = 'a' AND g <= 4 THEN '0a000000-0000-7000-8000-0000000000a2'::uuid END,
       'm-' || o || g, 'server', 'agent', md5(o || g), now()
  FROM (VALUES ('a', 6), ('b', 4), ('c', 2)) v(o, n), LATERAL generate_series(1, n) g;
INSERT INTO infrastructure.credential_references (id, organization_id, kind, label, fingerprint, vault_item_id, created_by, created_at) VALUES
 ('0a000000-0000-7000-8000-0000000006a1','0a000000-0000-7000-8000-00000000000a','ssh_key','key-a','SHA256:fixture-a', uuidv7(), '00000000-0000-7000-8000-0000000a0001', now()),
 ('0b000000-0000-7000-8000-0000000006b1','0b000000-0000-7000-8000-00000000000b','ssh_key','key-b','SHA256:fixture-b', uuidv7(), '00000000-0000-7000-8000-0000000b0001', now());
INSERT INTO infrastructure.machine_groups (id, organization_id, name, created_at) VALUES
 ('0a000000-0000-7000-8000-0000000007a1','0a000000-0000-7000-8000-00000000000a','grp-a', now()),
 ('0b000000-0000-7000-8000-0000000007b1','0b000000-0000-7000-8000-00000000000b','grp-b', now());
INSERT INTO infrastructure.machine_links (id, organization_id, machine_id, link_kind, created_at) VALUES
 ('0a000000-0000-7000-8000-0000000008a1','0a000000-0000-7000-8000-00000000000a','0a000000-0000-7000-8000-000000000001','agent', now()),
 ('0b000000-0000-7000-8000-0000000008b1','0b000000-0000-7000-8000-00000000000b','0b000000-0000-7000-8000-000000000001','agent', now());
INSERT INTO orchestration.tasks (id, organization_id, step_class, priority, state, available_at, idempotency_key, max_attempts, created_at, updated_at)
SELECT ('0' || o || '000000-0000-7000-8000-0000000009' || lpad(g::text, 2, '0'))::uuid, ('0' || o || '000000-0000-7000-8000-00000000000' || o)::uuid,
       'shell', g, 'QUEUED', now(), 'k-' || o || g, 3, now(), now()
  FROM (VALUES ('a'), ('b')) v(o), generate_series(1, 5) g;
INSERT INTO activity.terminal_sessions (id, organization_id, machine_id, started_at) VALUES
 ('0a000000-0000-7000-8000-000000000ca1','0a000000-0000-7000-8000-00000000000a','0a000000-0000-7000-8000-000000000001', now()),
 ('0a000000-0000-7000-8000-000000000ca2','0a000000-0000-7000-8000-00000000000a','0a000000-0000-7000-8000-000000000002', now()),
 ('0b000000-0000-7000-8000-000000000cb1','0b000000-0000-7000-8000-00000000000b','0b000000-0000-7000-8000-000000000001', now());
INSERT INTO activity.session_recordings (id, organization_id, terminal_session_id, policy_id, policy_version, object_key, encryption_key_id, format, started_at, status) VALUES
 ('0a000000-0000-7000-8000-000000000da1','0a000000-0000-7000-8000-00000000000a','0a000000-0000-7000-8000-000000000ca1', uuidv7(), 1, 'rec/a1', 'k1', 'asciicast-v2', now(), 'complete'),
 ('0b000000-0000-7000-8000-000000000db1','0b000000-0000-7000-8000-00000000000b','0b000000-0000-7000-8000-000000000cb1', uuidv7(), 1, 'rec/b1', 'k1', 'asciicast-v2', now(), 'complete');
-- Activity events: 300 per organization; each organization has one rare word nobody else has.
INSERT INTO activity.activity_events (event_id, received_at, occurred_at, clock_quality, schema_version, event_type, organization_id, client_id,
  execution_machine_id, attribution, source_stream, source_epoch, source_seq, capture_method, status, redaction_applied, payload, search_text, batch_id)
SELECT uuidv7(), now() - (g || ' minutes')::interval, now() - (g || ' minutes')::interval, 'ok', 1, 'command.completed', org,
       CASE WHEN o = 'a' AND g % 3 = 0 THEN '0a000000-0000-7000-8000-0000000000a1'::uuid WHEN o = 'a' AND g % 3 = 1 THEN '0a000000-0000-7000-8000-0000000000a2'::uuid END,
       ('0' || o || '000000-0000-7000-8000-00000000' || lpad((1 + g % 2)::text, 4, '0'))::uuid, '{}', 'fixture-' || o, 'e1', g, 'shell_hook', 'ok', true,
       jsonb_build_object('exit_code', g % 3, 'repository', 'repo-' || o),
       'systemctl restart nginx ' || CASE WHEN g = 7 THEN CASE o WHEN 'a' THEN 'zebracornalpha' WHEN 'b' THEN 'zebracornbravo' ELSE 'zebracorncharlie' END ELSE '' END,
       '00000000-0000-7000-8000-00000000ba7c'
  FROM (VALUES ('a'), ('b'), ('c')) v(o), LATERAL (SELECT ('0' || o || '000000-0000-7000-8000-00000000000' || o)::uuid AS org) x, generate_series(1, 300) g;
-- Knowledge: 200 chunks each for A and B, 50 for C; 8-dimensional embeddings; HNSW index as VECTOR-SEARCH.md section 3.
INSERT INTO knowledge.embedding_models VALUES ('0e000000-0000-7000-8000-0000000000e1','fixture-random','8d-v1',8,'cosine','local','active',now(),now(),NULL);
INSERT INTO knowledge.knowledge_chunks (id, organization_id, client_id, kind, source_kind, source_id, occurred_at, sensitivity, redaction_ruleset, chunk_no, chunk_hash, content, created_at)
SELECT uuidv7(), org, CASE WHEN o = 'a' AND g % 2 = 0 THEN '0a000000-0000-7000-8000-0000000000a2'::uuid END, 'evidence', 'event', uuidv7(), now(), 'normal', 'r1', 0,
       sha256(convert_to(o || g, 'UTF8')), 'restart loop on service ' || g || CASE WHEN g = 9 THEN ' quokkasecret' || o ELSE '' END, now()
  FROM (VALUES ('a', 200), ('b', 200), ('c', 50)) v(o, n), LATERAL (SELECT ('0' || o || '000000-0000-7000-8000-00000000000' || o)::uuid AS org) x, generate_series(1, n) g;
INSERT INTO knowledge.knowledge_embeddings (id, organization_id, client_id, chunk_id, model_id, model_version, dimension, embedding, created_at)
SELECT uuidv7(), ch.organization_id, ch.client_id, ch.id, '0e000000-0000-7000-8000-0000000000e1', '8d-v1', 8,
       (SELECT array_agg(random() - 0.5)::real[] FROM generate_series(1, 8) WHERE ch.id IS NOT NULL)::vector, now()
  FROM knowledge.knowledge_chunks ch;
SET ROLE optermix_owner;
CREATE INDEX emb_hnsw_e1 ON knowledge.knowledge_embeddings USING hnsw ((embedding::vector(8)) vector_cosine_ops) WHERE model_id = '0e000000-0000-7000-8000-0000000000e1';
CREATE INDEX chunks_trgm ON knowledge.knowledge_chunks USING gin (content gin_trgm_ops);
RESET ROLE;
-- one audit event per organization so the chains exist
INSERT INTO activity.security_audit_events (id, received_at, occurred_at, organization_id, event_type, outcome, actor_kind, detail, chain_seq, row_hash)
SELECT uuidv7(), now(), now(), org, 'fixture.created', 'success', 'system', '{}', 1, sha256(convert_to(org::text, 'UTF8'))
  FROM (VALUES ('0a000000-0000-7000-8000-00000000000a'::uuid), ('0b000000-0000-7000-8000-00000000000b'), ('0c000000-0000-7000-8000-00000000000c')) v(org);
ANALYZE;
