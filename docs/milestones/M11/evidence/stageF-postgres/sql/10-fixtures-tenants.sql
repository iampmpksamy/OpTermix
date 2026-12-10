-- Generated tenant fixtures for checks 4 to 12 (synthetic; random values; no real data).
-- Run as `postgres` (fixture loading bypasses RLS; every check then runs as optermix_app / optermix_worker).
\set ON_ERROR_STOP 1
SELECT setseed(0.42);
-- Organizations (OD-4): A standard; B an independent CLIENT organization managed by A; C an unrelated standard one.
INSERT INTO identity.organizations (id, name, slug, kind, managing_organization_id, created_at, updated_at) VALUES
 ('0a000000-0000-7000-8000-00000000000a', 'Org A (operator)', 'org-a', 'standard', NULL, now(), now()),
 ('0b000000-0000-7000-8000-00000000000b', 'Org B (independent client organization)', 'org-b', 'client', '0a000000-0000-7000-8000-00000000000a', now(), now()),
 ('0c000000-0000-7000-8000-00000000000c', 'Org C (unrelated)', 'org-c', 'standard', NULL, now(), now());
-- Client groups inside A (OD-4, the other model)
INSERT INTO infrastructure.clients (id, organization_id, name, created_at) VALUES
 ('0a000000-0000-7000-8000-0000000000a1', '0a000000-0000-7000-8000-00000000000a', 'Client group A1', now()),
 ('0a000000-0000-7000-8000-0000000000a2', '0a000000-0000-7000-8000-00000000000a', 'Client group A2', now());
-- Roles (OD-9): owner = Organization Owner, admin = Administrator, operator, viewer, auditor
INSERT INTO identity.roles VALUES ('owner',50),('admin',40),('operator',30),('viewer',20),('auditor',10);
INSERT INTO identity.role_permissions VALUES ('owner','grants.issue'),('admin','grants.issue'),('operator','machine.use_with_grant'),('viewer','read'),('auditor','audit.read');
-- Users. Instance Administrator has no membership (OD-9: no automatic access to client content).
INSERT INTO identity.users (id, username, password_hash, is_instance_admin, status, created_at, updated_at) VALUES
 ('00000000-0000-7000-8000-0000000a0001','a-owner',   '$argon2id$v=19$m=19456,t=2,p=1$RkFLRS1GSVhUVVJF$ZmFrZQ', false,'active',now(),now()),
 ('00000000-0000-7000-8000-0000000a0002','a-admin',   NULL,false,'active',now(),now()),
 ('00000000-0000-7000-8000-0000000a0003','a-operator',NULL,false,'active',now(),now()),
 ('00000000-0000-7000-8000-0000000a0004','a-viewer',  NULL,false,'active',now(),now()),
 ('00000000-0000-7000-8000-0000000a0005','a-auditor', NULL,false,'active',now(),now()),
 ('00000000-0000-7000-8000-0000000b0001','b-owner',   NULL,false,'active',now(),now()),
 ('00000000-0000-7000-8000-0000000c0001','c-owner',   NULL,false,'active',now(),now()),
 ('00000000-0000-7000-8000-0000000ab001','switcher',  NULL,false,'active',now(),now()),
 ('00000000-0000-7000-8000-000000000ad1','instance-admin',NULL,true,'active',now(),now());
INSERT INTO identity.memberships (id, organization_id, user_id, role_code, status, created_at) VALUES
 (uuidv7(),'0a000000-0000-7000-8000-00000000000a','00000000-0000-7000-8000-0000000a0001','owner','active',now()),
 (uuidv7(),'0a000000-0000-7000-8000-00000000000a','00000000-0000-7000-8000-0000000a0002','admin','active',now()),
 ('0a000000-0000-7000-8000-00000000a003','0a000000-0000-7000-8000-00000000000a','00000000-0000-7000-8000-0000000a0003','operator','active',now()),
 (uuidv7(),'0a000000-0000-7000-8000-00000000000a','00000000-0000-7000-8000-0000000a0004','viewer','active',now()),
 (uuidv7(),'0a000000-0000-7000-8000-00000000000a','00000000-0000-7000-8000-0000000a0005','auditor','active',now()),
 (uuidv7(),'0b000000-0000-7000-8000-00000000000b','00000000-0000-7000-8000-0000000b0001','owner','active',now()),
 (uuidv7(),'0c000000-0000-7000-8000-00000000000c','00000000-0000-7000-8000-0000000c0001','owner','active',now()),
 (uuidv7(),'0a000000-0000-7000-8000-00000000000a','00000000-0000-7000-8000-0000000ab001','operator','active',now()),
 (uuidv7(),'0b000000-0000-7000-8000-00000000000b','00000000-0000-7000-8000-0000000ab001','viewer','active',now());
-- a-operator is limited to client group A1
INSERT INTO identity.membership_clients VALUES ('0a000000-0000-7000-8000-00000000a003','0a000000-0000-7000-8000-0000000000a1','0a000000-0000-7000-8000-00000000000a');
-- One desktop device per user (random 32-byte keys)
INSERT INTO identity.devices (id, user_id, kind, capability_class, name, os, app_version, key_alg, public_key, public_key_fpr, key_store, scopes, approved_at, expires_at, created_at)
SELECT uuidv7(), u.id, 'desktop', 'full', u.username || ' laptop', 'linux', '0.12.0', 'ed25519', k, upper(substr(encode(sha256(k),'hex'),1,4)), 'file', ARRAY['connector'], now(), now() + interval '1 year', now()
  FROM identity.users u, LATERAL (SELECT decode(string_agg(lpad(to_hex((random()*255)::int),2,'0'),''),'hex') AS k FROM generate_series(1,32) WHERE u.id IS NOT NULL) kk;
-- Machines: A 30 (10 in A1, 10 in A2, 10 without client), B 20, C 10
INSERT INTO infrastructure.machines (id, organization_id, client_id, display_name, role, route, core_id, created_at)
SELECT uuidv7(), o, c, 'm-' || g, 'server', 'agent', md5(o::text || g), now()
  FROM (SELECT '0a000000-0000-7000-8000-00000000000a'::uuid o, CASE WHEN g <= 10 THEN '0a000000-0000-7000-8000-0000000000a1'::uuid WHEN g <= 20 THEN '0a000000-0000-7000-8000-0000000000a2'::uuid END c, g FROM generate_series(1,30) g
        UNION ALL SELECT '0b000000-0000-7000-8000-00000000000b', NULL, g FROM generate_series(101,120) g
        UNION ALL SELECT '0c000000-0000-7000-8000-00000000000c', NULL, g FROM generate_series(201,210) g) s;
-- Grants: the A owner on every A machine; the B owner on every B machine
INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_user_id, capabilities, issued_by, issued_at, reason)
SELECT uuidv7(), m.organization_id, m.id,
       CASE m.organization_id WHEN '0a000000-0000-7000-8000-00000000000a' THEN '00000000-0000-7000-8000-0000000a0001'::uuid
                              WHEN '0b000000-0000-7000-8000-00000000000b' THEN '00000000-0000-7000-8000-0000000b0001'::uuid
                              ELSE '00000000-0000-7000-8000-0000000c0001'::uuid END,
       ARRAY['view','control','start'],
       CASE m.organization_id WHEN '0a000000-0000-7000-8000-00000000000a' THEN '00000000-0000-7000-8000-0000000a0001'::uuid
                              WHEN '0b000000-0000-7000-8000-00000000000b' THEN '00000000-0000-7000-8000-0000000b0001'::uuid
                              ELSE '00000000-0000-7000-8000-0000000c0001'::uuid END, now(), 'fixture'
  FROM infrastructure.machines m;
-- Activity events: 60,000 over Oct 2026 .. now, A 40 %, B 40 %, C 20 %, three event types with JSONB payloads
INSERT INTO activity.activity_events (event_id, received_at, occurred_at, clock_quality, clock_skew_ms, schema_version, event_type,
  organization_id, client_id, execution_machine_id, attribution, source_stream, source_epoch, source_seq, capture_method, status,
  redaction_applied, payload, search_text, batch_id)
SELECT uuidv7(), t, t - interval '40 ms', 'ok', 40, 1, et, o, c, m.id, '{"actor":"user","device":null}',
       'stream-' || o::text, 'e0e0e0e0e0e0e0e0', g, 'shell_hook', 'ok', true,
       CASE et WHEN 'git.commit.created' THEN jsonb_build_object('repository', 'repo-' || (g % 7), 'branch', 'main', 'files_changed', g % 13)
               WHEN 'command.completed' THEN jsonb_build_object('exit_code', g % 3, 'duration_ms', g % 5000, 'cwd', '/srv/app' || (g % 4))
               ELSE jsonb_build_object('container', 'svc-' || (g % 9), 'action', 'restart', 'tags', jsonb_build_array('docker', 'ops')) END,
       CASE et WHEN 'git.commit.created' THEN 'git commit repo-' || (g % 7) || ' fix flaky test'
               WHEN 'command.completed' THEN 'systemctl status nginx exit ' || (g % 3)
               ELSE 'docker restart svc-' || (g % 9) || ' after healthcheck failure' END,
       '00000000-0000-7000-8000-00000000ba7c'
  FROM (SELECT g, timestamptz '2026-10-01 00:00Z' + (random() * (now() - timestamptz '2026-10-01 00:00Z')) AS t,
               (ARRAY['git.commit.created','command.completed','docker.container.restarted'])[1 + g % 3] AS et,
               CASE WHEN g % 5 < 2 THEN '0a000000-0000-7000-8000-00000000000a'::uuid WHEN g % 5 < 4 THEN '0b000000-0000-7000-8000-00000000000b'::uuid ELSE '0c000000-0000-7000-8000-00000000000c'::uuid END AS o
          FROM generate_series(1, 60000) g) s
  LEFT JOIN LATERAL (SELECT id, client_id AS c FROM infrastructure.machines mm WHERE mm.organization_id = s.o ORDER BY mm.id OFFSET (s.g % 10) LIMIT 1) m ON true;
-- Embedding model (dimension 16, cosine) and its per-model HNSW partial expression index (VECTOR-SEARCH.md section 3)
INSERT INTO knowledge.embedding_models VALUES ('0e000000-0000-7000-8000-0000000000e1','proto-random','16d-v1',16,'cosine','local','active',now(),now(),NULL);
-- Chunks: A 1,000 (5 %), B 18,000, C 1,000. A's chunks split over A1, A2 and no client.
INSERT INTO knowledge.knowledge_chunks (id, organization_id, client_id, kind, source_kind, source_id, occurred_at, sensitivity, redaction_ruleset, chunk_no, chunk_hash, content, created_at)
SELECT uuidv7(), o, c, 'evidence', 'event', uuidv7(), now(), 'normal', 'r1', 0, sha256(convert_to(g::text,'UTF8')),
       (ARRAY['nginx reload failed on port 443','backup job finished with warnings','docker restart loop on svc-3','disk usage above 90 percent on raid'])[1 + g % 4] || ' #' || g, now()
  FROM (SELECT g, CASE WHEN g <= 1000 THEN '0a000000-0000-7000-8000-00000000000a'::uuid WHEN g <= 19000 THEN '0b000000-0000-7000-8000-00000000000b'::uuid ELSE '0c000000-0000-7000-8000-00000000000c'::uuid END o,
               CASE WHEN g <= 1000 AND g % 3 = 0 THEN '0a000000-0000-7000-8000-0000000000a1'::uuid WHEN g <= 1000 AND g % 3 = 1 THEN '0a000000-0000-7000-8000-0000000000a2'::uuid END c
          FROM generate_series(1, 20000) g) s;
INSERT INTO knowledge.knowledge_embeddings (id, organization_id, client_id, chunk_id, model_id, model_version, dimension, embedding, created_at)
SELECT uuidv7(), ch.organization_id, ch.client_id, ch.id, '0e000000-0000-7000-8000-0000000000e1', '16d-v1', 16,
       (SELECT array_agg(random() - 0.5)::real[] FROM generate_series(1,16) WHERE ch.id IS NOT NULL)::vector, now()
  FROM knowledge.knowledge_chunks ch;
-- Tasks: A 2,000 queued, B 500 queued
INSERT INTO orchestration.tasks (id, organization_id, step_class, priority, state, available_at, idempotency_key, max_attempts, created_at, updated_at)
SELECT uuidv7(), o, 'shell', g % 5, 'QUEUED', now() - interval '1 minute', 'k-' || g, 3, now(), now()
  FROM (SELECT g, CASE WHEN g <= 2000 THEN '0a000000-0000-7000-8000-00000000000a'::uuid ELSE '0b000000-0000-7000-8000-00000000000b'::uuid END o FROM generate_series(1, 2500) g) s;
ANALYZE;
