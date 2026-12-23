-- F1 regression: tenant-scoped composite keys. Every line prints PASS or FAIL. Everything is rolled back.
-- Part 1 as optermix_app, context org A / a-owner (an active member). Part 2 as `postgres` (no RLS at all):
-- the constraint is in the schema, not in the policies. Part 3: ON DELETE SET NULL (column list).
\pset footer off
\pset tuples_only on
\set A '0a000000-0000-7000-8000-00000000000a'
\set U '00000000-0000-7000-8000-0000000a0001'
\set Bm '0b000000-0000-7000-8000-000000000001'
\set Am '0a000000-0000-7000-8000-000000000003'
\set Bcred '0b000000-0000-7000-8000-0000000006b1'
\set Acred '0a000000-0000-7000-8000-0000000006a1'
\set Btask '0b000000-0000-7000-8000-000000000901'
\set Atask '0a000000-0000-7000-8000-000000000901'
\set Atask2 '0a000000-0000-7000-8000-000000000902'
\set Bproj '0b000000-0000-7000-8000-0000000004b1'
\set Aproj '0a000000-0000-7000-8000-0000000004a1'
\set Brec '0b000000-0000-7000-8000-000000000db1'
\set Arec '0a000000-0000-7000-8000-000000000da1'
\set Bterm '0b000000-0000-7000-8000-000000000cb1'
\set Aterm '0a000000-0000-7000-8000-000000000ca1'
\set Aterm2 '0a000000-0000-7000-8000-000000000ca2'
\set Bclient '0b000000-0000-7000-8000-0000000000b1'
\set Aclient '0a000000-0000-7000-8000-0000000000a1'
\set Bsvc '0b000000-0000-7000-8000-0000000005b1'
\set Asvc '0a000000-0000-7000-8000-0000000005a1'
\set Bgrp '0b000000-0000-7000-8000-0000000007b1'
\set Agrp '0a000000-0000-7000-8000-0000000007a1'
\set Bws '0b000000-0000-7000-8000-0000000003b1'
\set Aws '0a000000-0000-7000-8000-0000000003a1'
SELECT id AS bchunk FROM knowledge.knowledge_chunks WHERE organization_id = '0b000000-0000-7000-8000-00000000000b' ORDER BY id LIMIT 1 \gset
SELECT id AS achunk FROM knowledge.knowledge_chunks WHERE organization_id = :'A' ORDER BY id LIMIT 1 \gset
SET SESSION AUTHORIZATION optermix_app;
BEGIN;
SELECT proto.ctx(:'A', :'U') IS NOT NULL \g /dev/null
SELECT proto.expect('F1.00', 'org B machine is invisible to the org A session', '0', (SELECT count(*)::text FROM infrastructure.machines WHERE id = :'Bm'));
-- machine
SELECT proto.expect_try('F1.01', 'grant on own machine (control)', 'ACCEPTED', format($$INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_user_id, capabilities, issued_by, issued_at) VALUES (uuidv7(), %L, %L, %L, '{view}', %L, now())$$, :'A', :'Am', :'U', :'U'));
SELECT proto.expect_try('F1.02', 'grant on a machine of org B', '23503', format($$INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_user_id, capabilities, issued_by, issued_at) VALUES (uuidv7(), %L, %L, %L, '{view,control}', %L, now())$$, :'A', :'Bm', :'U', :'U'));
SELECT proto.expect_try('F1.03', 'grant on a machine group of org B', '23503', format($$INSERT INTO infrastructure.machine_grants (id, organization_id, machine_group_id, grantee_user_id, capabilities, issued_by, issued_at) VALUES (uuidv7(), %L, %L, %L, '{view}', %L, now())$$, :'A', :'Bgrp', :'U', :'U'));
SELECT proto.expect_try('F1.04', 'grant to a service identity of org B', '23503', format($$INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_service_identity_id, capabilities, issued_by, issued_at) VALUES (uuidv7(), %L, %L, %L, '{view}', %L, now())$$, :'A', :'Am', :'Bsvc', :'U'));
SELECT proto.expect_try('F1.05', 'grant to own service identity (control)', 'ACCEPTED', format($$INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_service_identity_id, capabilities, issued_by, issued_at) VALUES (uuidv7(), %L, %L, %L, '{view}', %L, now())$$, :'A', :'Am', :'Asvc', :'U'));
SELECT proto.expect_try('F1.06', 'own group gets a machine of org B', '23503', format($$INSERT INTO infrastructure.machine_group_members VALUES (%L, %L, %L)$$, :'Agrp', :'Bm', :'A'));
SELECT proto.expect_try('F1.07', 'own group gets own machine (control)', 'ACCEPTED', format($$INSERT INTO infrastructure.machine_group_members VALUES (%L, %L, %L)$$, :'Agrp', :'Am', :'A'));
SELECT proto.expect_try('F1.08', 'task assigned to a machine of org B', '23503', format($$UPDATE orchestration.tasks SET assigned_machine_id = %L WHERE id = %L$$, :'Bm', :'Atask'));
SELECT proto.expect_try('F1.09', 'task assigned to own machine (control)', 'ACCEPTED', format($$UPDATE orchestration.tasks SET assigned_machine_id = %L WHERE id = %L$$, :'Am', :'Atask'));
SELECT proto.expect_try('F1.10', 'SSH connection to a machine of org B', '23503', format($$INSERT INTO infrastructure.ssh_connections (id, organization_id, machine_id, mode) VALUES (uuidv7(), %L, %L, 'A')$$, :'A', :'Bm'));
-- credential
SELECT proto.expect_try('F1.11', 'SSH connection using a credential of org B', '23503', format($$INSERT INTO infrastructure.ssh_connections (id, organization_id, machine_id, mode, credential_reference_id) VALUES (uuidv7(), %L, %L, 'A', %L)$$, :'A', :'Am', :'Bcred'));
SELECT proto.expect_try('F1.12', 'SSH connection using own credential (control)', 'ACCEPTED', format($$INSERT INTO infrastructure.ssh_connections (id, organization_id, machine_id, mode, credential_reference_id) VALUES (uuidv7(), %L, %L, 'A', %L)$$, :'A', :'Am', :'Acred'));
-- task
SELECT proto.expect_try('F1.13', 'attempt row for a task of org B', '23503', format($$INSERT INTO orchestration.task_attempts (id, organization_id, task_id, attempt_no, fencing_token) VALUES (uuidv7(), %L, %L, 1, 1)$$, :'A', :'Btask'));
SELECT proto.expect_try('F1.14', 'attempt row for own task (control)', 'ACCEPTED', format($$INSERT INTO orchestration.task_attempts (id, organization_id, task_id, attempt_no, fencing_token) VALUES (uuidv7(), %L, %L, 1, 1)$$, :'A', :'Atask'));
SELECT proto.expect_try('F1.15', 'own task depends on a task of org B', '23503', format($$INSERT INTO orchestration.task_dependencies VALUES (%L, %L, %L)$$, :'Atask', :'Btask', :'A'));
SELECT proto.expect_try('F1.16', 'own task depends on own task (control)', 'ACCEPTED', format($$INSERT INTO orchestration.task_dependencies VALUES (%L, %L, %L)$$, :'Atask', :'Atask2', :'A'));
SELECT proto.expect_try('F1.17', 'approval for a task of org B', '23503', format($$INSERT INTO orchestration.approvals (id, organization_id, task_id, machine_id, action_kind, action_summary_redacted, scope, requested_at, expires_at) VALUES (uuidv7(), %L, %L, %L, 'k', 's', '{}', now(), now() + interval '1 h')$$, :'A', :'Btask', :'Am'));
SELECT proto.expect_try('F1.18', 'sub-task whose parent is a task of org B', '23503', format($$INSERT INTO orchestration.tasks (id, organization_id, parent_task_id, step_class, state, available_at, idempotency_key, max_attempts, created_at, updated_at) VALUES (uuidv7(), %L, %L, 's', 'QUEUED', now(), 'f1-18', 1, now(), now())$$, :'A', :'Btask'));
-- project
SELECT proto.expect_try('F1.19', 'task in a project of org B', '23503', format($$UPDATE orchestration.tasks SET project_id = %L WHERE id = %L$$, :'Bproj', :'Atask2'));
SELECT proto.expect_try('F1.20', 'task in own project (control)', 'ACCEPTED', format($$UPDATE orchestration.tasks SET project_id = %L WHERE id = %L$$, :'Aproj', :'Atask2'));
SELECT proto.expect_try('F1.21', 'knowledge entry in a project of org B', '23503', format($$INSERT INTO knowledge.knowledge_entries (id, organization_id, project_id, kind, title, body_md, generated, visibility, created_at, updated_at) VALUES (uuidv7(), %L, %L, 'note', 't', 'b', false, 'org', now(), now())$$, :'A', :'Bproj'));
SELECT proto.expect_try('F1.22', 'project in a workspace of org B', '23503', format($$INSERT INTO infrastructure.projects (id, organization_id, workspace_id, name, created_at) VALUES (uuidv7(), %L, %L, 'p', now())$$, :'A', :'Bws'));
-- recording
SELECT proto.expect_try('F1.23', 'own terminal session points at a recording of org B', '23503', format($$UPDATE activity.terminal_sessions SET recording_id = %L WHERE id = %L$$, :'Brec', :'Aterm'));
SELECT proto.expect_try('F1.24', 'own terminal session points at own recording (control)', 'ACCEPTED', format($$UPDATE activity.terminal_sessions SET recording_id = %L WHERE id = %L$$, :'Arec', :'Aterm'));
SELECT proto.expect_try('F1.25', 'recording of a terminal session of org B', '23503', format($$INSERT INTO activity.session_recordings (id, organization_id, terminal_session_id, policy_id, policy_version, object_key, encryption_key_id, format, started_at, status) VALUES (uuidv7(), %L, %L, uuidv7(), 1, 'x', 'k', 'f', now(), 's')$$, :'A', :'Bterm'));
SELECT proto.expect_try('F1.26', 'recording of own terminal session (control)', 'ACCEPTED', format($$INSERT INTO activity.session_recordings (id, organization_id, terminal_session_id, policy_id, policy_version, object_key, encryption_key_id, format, started_at, status) VALUES (uuidv7(), %L, %L, uuidv7(), 1, 'x', 'k', 'f', now(), 's')$$, :'A', :'Aterm2'));
-- client groups and knowledge
SELECT proto.expect_try('F1.27', 'workspace in a client group of org B', '23503', format($$INSERT INTO infrastructure.workspaces (id, organization_id, client_id, name, created_at) VALUES (uuidv7(), %L, %L, 'w', now())$$, :'A', :'Bclient'));
SELECT proto.expect_try('F1.28', 'membership limited to a client group of org B', '23503', format($$INSERT INTO identity.membership_clients VALUES ('0a000000-0000-7000-8000-00000000a004', %L, %L)$$, :'Bclient', :'A'));
SELECT proto.expect_try('F1.29', 'embedding in org A for a chunk of org B (same model: the old UNIQUE (chunk_id, model_id) answered 23505 = exists)', '23503', format($$INSERT INTO knowledge.knowledge_embeddings (id, organization_id, chunk_id, model_id, model_version, dimension, embedding, created_at) VALUES (uuidv7(), %L, %L, '0e000000-0000-7000-8000-0000000000e1', 'v', 8, '[1,2,3,4,5,6,7,8]', now())$$, :'A', :'bchunk'));
-- the error must not tell whether the id exists in another tenant (acceptance criterion 10)
SELECT proto.expect('F1.30', 'error for an existing org B machine id = error for a random id (uuids masked)',
  proto.norm(proto.try(format($$INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_user_id, capabilities, issued_by, issued_at) VALUES ('11111111-1111-7111-8111-111111111111', %L, %L, %L, '{view}', %L, now())$$, :'A', uuidv7(), :'U', :'U'))),
  proto.norm(proto.try(format($$INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_user_id, capabilities, issued_by, issued_at) VALUES ('11111111-1111-7111-8111-111111111111', %L, %L, %L, '{view}', %L, now())$$, :'A', :'Bm', :'U', :'U'))));
SELECT proto.expect('F1.31', 'error for an existing org B credential id = error for a random id',
  proto.norm(proto.try(format($$INSERT INTO infrastructure.ssh_connections (id, organization_id, machine_id, mode, credential_reference_id) VALUES ('22222222-2222-7222-8222-222222222222', %L, %L, 'A', %L)$$, :'A', :'Am', uuidv7()))),
  proto.norm(proto.try(format($$INSERT INTO infrastructure.ssh_connections (id, organization_id, machine_id, mode, credential_reference_id) VALUES ('22222222-2222-7222-8222-222222222222', %L, %L, 'A', %L)$$, :'A', :'Am', :'Bcred'))));
-- writing the other tenant's organization_id is still refused by WITH CHECK (42501), and moving a row too
SELECT proto.expect_try('F1.32', 'grant row written with organization_id = B', '42501', format($$INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_user_id, capabilities, issued_by, issued_at) VALUES (uuidv7(), '0b000000-0000-7000-8000-00000000000b', %L, %L, '{view}', %L, now())$$, :'Bm', :'U', :'U'));
SELECT proto.expect_try('F1.33', 'move an own task to org B', '42501', format($$UPDATE orchestration.tasks SET organization_id = '0b000000-0000-7000-8000-00000000000b' WHERE id = %L$$, :'Atask'));
ROLLBACK;
RESET SESSION AUTHORIZATION;
BEGIN;
-- Part 2: as the superuser (no RLS): the composite keys still refuse every cross-tenant pair
SELECT proto.expect_try('F1.40', 'superuser: grant in A on a machine of B', '23503', format($$INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_user_id, capabilities, issued_by, issued_at) VALUES (uuidv7(), %L, %L, %L, '{view}', %L, now())$$, :'A', :'Bm', :'U', :'U'));
SELECT proto.expect_try('F1.41', 'superuser: SSH connection in A with a credential of B', '23503', format($$INSERT INTO infrastructure.ssh_connections (id, organization_id, machine_id, mode, credential_reference_id) VALUES (uuidv7(), %L, %L, 'A', %L)$$, :'A', :'Am', :'Bcred'));
SELECT proto.expect_try('F1.42', 'superuser: attempt in A for a task of B', '23503', format($$INSERT INTO orchestration.task_attempts (id, organization_id, task_id, attempt_no, fencing_token) VALUES (uuidv7(), %L, %L, 9, 1)$$, :'A', :'Btask'));
SELECT proto.expect_try('F1.43', 'superuser: task in A in a project of B', '23503', format($$UPDATE orchestration.tasks SET project_id = %L WHERE id = %L$$, :'Bproj', :'Atask'));
SELECT proto.expect_try('F1.44', 'superuser: terminal session in A with a recording of B', '23503', format($$UPDATE activity.terminal_sessions SET recording_id = %L WHERE id = %L$$, :'Brec', :'Aterm'));
INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_user_id, capabilities, issued_by, issued_at) VALUES (uuidv7(), :'A', :'Am', :'U', '{view}', :'U', now());
SELECT proto.expect_try('F1.45', 'superuser: move a machine of A that a grant of A uses to org B', '23503', format($$UPDATE infrastructure.machines SET organization_id = '0b000000-0000-7000-8000-00000000000b' WHERE id = %L$$, :'Am'));
SELECT proto.expect('F1.45b', 'superuser: that UPDATE really targeted one row (control)', '1', (SELECT count(*)::text FROM infrastructure.machines WHERE id = :'Am'));
-- Part 3: ON DELETE SET NULL (project_id) keeps organization_id (column-list form, PostgreSQL 15+)
UPDATE orchestration.tasks SET project_id = '0a000000-0000-7000-8000-0000000004a2' WHERE id = :'Atask2';
DELETE FROM infrastructure.projects WHERE id = '0a000000-0000-7000-8000-0000000004a2';
SELECT proto.expect('F1.46', 'deleting a project clears tasks.project_id and keeps organization_id', 'NULL/' || :'A',
  (SELECT coalesce(project_id::text, 'NULL') || '/' || organization_id FROM orchestration.tasks WHERE id = :'Atask2'));
UPDATE activity.terminal_sessions SET recording_id = :'Arec' WHERE id = :'Aterm';
DELETE FROM activity.session_recordings WHERE id = :'Arec';
SELECT proto.expect('F1.47', 'deleting a recording clears terminal_sessions.recording_id and keeps organization_id', 'NULL/' || :'A',
  (SELECT coalesce(recording_id::text, 'NULL') || '/' || organization_id FROM activity.terminal_sessions WHERE id = :'Aterm'));
ROLLBACK;
