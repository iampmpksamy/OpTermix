-- Check 4: foreign keys and integrity. Part 1 as `postgres` (constraints hold even for the superuser),
-- part 2 as optermix_app (what a tenant session can and cannot do). Everything is rolled back.
\pset footer off
\pset tuples_only on
BEGIN;
SELECT proto.try('machine of a missing organization', $$INSERT INTO infrastructure.machines (id, organization_id, display_name, role, route, created_at) VALUES (uuidv7(), uuidv7(), 'x', 'server', 'agent', now())$$);
SELECT proto.try('membership with a role outside OD-9 (member)', $$INSERT INTO identity.memberships (id, organization_id, user_id, role_code, status, created_at) VALUES (uuidv7(), '0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-000000000ad1', 'member', 'active', now())$$);
SELECT proto.try('second membership of the same user in the same org', $$INSERT INTO identity.memberships (id, organization_id, user_id, role_code, status, created_at) VALUES (uuidv7(), '0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001', 'viewer', 'active', now())$$);
SELECT proto.try('ed25519 device key of 31 bytes', $$INSERT INTO identity.devices (id, user_id, kind, capability_class, name, os, app_version, key_alg, public_key, public_key_fpr, key_store, scopes, approved_at, expires_at, created_at) VALUES (uuidv7(), '00000000-0000-7000-8000-0000000a0001', 'desktop', 'full', 'x', 'linux', '1', 'ed25519', decode(repeat('ab', 31), 'hex'), 'X', 'file', '{}', now(), now(), now())$$);
SELECT proto.try('p256 device key of 64 bytes', $$INSERT INTO identity.devices (id, user_id, kind, capability_class, name, os, app_version, key_alg, public_key, public_key_fpr, key_store, scopes, approved_at, expires_at, created_at) VALUES (uuidv7(), '00000000-0000-7000-8000-0000000a0001', 'mobile', 'handheld', 'x', 'android', '1', 'p256', decode('04' || repeat('ab', 63), 'hex'), 'X', 'tee', '{}', now(), now(), now())$$);
SELECT proto.try('two devices with the same public key', $$INSERT INTO identity.devices (id, user_id, kind, capability_class, name, os, app_version, key_alg, public_key, public_key_fpr, key_store, scopes, approved_at, expires_at, created_at) SELECT uuidv7(), user_id, kind, capability_class, name, os, app_version, key_alg, public_key, public_key_fpr, key_store, scopes, approved_at, expires_at, created_at FROM identity.devices LIMIT 1$$);
SELECT proto.try('grant with an unknown capability (sudo)', $$INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_user_id, capabilities, issued_by, issued_at) SELECT uuidv7(), organization_id, id, '00000000-0000-7000-8000-0000000a0001', ARRAY['sudo'], '00000000-0000-7000-8000-0000000a0001', now() FROM infrastructure.machines LIMIT 1$$);
SELECT proto.try('grant naming neither machine nor group', $$INSERT INTO infrastructure.machine_grants (id, organization_id, grantee_user_id, capabilities, issued_by, issued_at) VALUES (uuidv7(), '0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001', ARRAY['view'], '00000000-0000-7000-8000-0000000a0001', now())$$);
SELECT proto.try('second live machine with the same core_id', $$INSERT INTO infrastructure.machines (id, organization_id, display_name, role, route, core_id, created_at) SELECT uuidv7(), organization_id, 'dup', 'server', 'agent', core_id, now() FROM infrastructure.machines LIMIT 1$$);
SELECT proto.try('core_id that is not 32 hex', $$INSERT INTO infrastructure.machines (id, organization_id, display_name, role, route, core_id, created_at) VALUES (uuidv7(), '0a000000-0000-7000-8000-00000000000a', 'x', 'server', 'agent', 'NOT-HEX', now())$$);
SELECT proto.try('task in an unknown state', $$INSERT INTO orchestration.tasks (id, organization_id, step_class, state, available_at, idempotency_key, max_attempts, created_at, updated_at) VALUES (uuidv7(), '0a000000-0000-7000-8000-00000000000a', 's', 'DONE', now(), 'x1', 1, now(), now())$$);
SELECT proto.try('task with a repeated idempotency key in its org', $$INSERT INTO orchestration.tasks (id, organization_id, step_class, state, available_at, idempotency_key, max_attempts, created_at, updated_at) VALUES (uuidv7(), '0a000000-0000-7000-8000-00000000000a', 's', 'QUEUED', now(), 'k-1', 1, now(), now())$$);
SELECT proto.try('standard org with a managing org (OD-4: only client orgs)', $$INSERT INTO identity.organizations (id, name, slug, kind, managing_organization_id, created_at, updated_at) VALUES (uuidv7(), 'x', 'x', 'standard', '0a000000-0000-7000-8000-00000000000a', now(), now())$$);
SELECT proto.try('embedding whose dimension column disagrees with the vector', $$INSERT INTO knowledge.knowledge_embeddings (id, organization_id, chunk_id, model_id, model_version, dimension, embedding, created_at) SELECT uuidv7(), organization_id, id, '0e000000-0000-7000-8000-0000000000e1', 'v', 16, '[1,2,3]', now() FROM knowledge.knowledge_chunks WHERE organization_id = '0a000000-0000-7000-8000-00000000000a' LIMIT 1$$);
INSERT INTO knowledge.embedding_models VALUES ('0e000000-0000-7000-8000-0000000000e2', 'proto-building', 'v', 3, 'cosine', 'local', 'building', now(), NULL, NULL);
SELECT proto.try('embedding of the same chunk in its own org (control)', $$INSERT INTO knowledge.knowledge_embeddings (id, organization_id, chunk_id, model_id, model_version, dimension, embedding, created_at) SELECT uuidv7(), organization_id, id, '0e000000-0000-7000-8000-0000000000e2', 'v', 3, '[1,2,3]', now() FROM knowledge.knowledge_chunks WHERE organization_id = '0b000000-0000-7000-8000-00000000000b' ORDER BY id LIMIT 1$$);
SELECT proto.try('embedding in org A for a chunk of org B (composite FK)', $$INSERT INTO knowledge.knowledge_embeddings (id, organization_id, chunk_id, model_id, model_version, dimension, embedding, created_at) SELECT uuidv7(), '0a000000-0000-7000-8000-00000000000a', id, '0e000000-0000-7000-8000-0000000000e2', 'v', 3, '[1,2,3]', now() FROM knowledge.knowledge_chunks WHERE organization_id = '0b000000-0000-7000-8000-00000000000b' ORDER BY id OFFSET 1 LIMIT 1$$);
SELECT proto.try('second active embedding model', $$INSERT INTO knowledge.embedding_models VALUES (uuidv7(), 'm2', 'v', 8, 'cosine', 'local', 'active', now(), now(), NULL)$$);
SELECT proto.try('activity event with received_at outside every partition (2031)', $$INSERT INTO activity.activity_events (event_id, received_at, occurred_at, clock_quality, schema_version, event_type, organization_id, attribution, source_stream, source_epoch, source_seq, capture_method, status, redaction_applied, payload, batch_id) VALUES (uuidv7(), '2031-01-01Z', now(), 'ok', 1, 'x', '0a000000-0000-7000-8000-00000000000a', '{}', 's', 'e', 1, 'm', 'ok', true, '{}', uuidv7())$$);
SELECT proto.try('delete a machine still referenced by grants', $$DELETE FROM infrastructure.machines WHERE id = (SELECT machine_id FROM infrastructure.machine_grants LIMIT 1)$$);
SELECT id AS del_chunk FROM knowledge.knowledge_chunks ORDER BY id LIMIT 1 \gset
SELECT 'embeddings of the chunk before delete: ' || count(*) FROM knowledge.knowledge_embeddings WHERE chunk_id = :'del_chunk';
SELECT proto.try('delete a chunk', format($$DELETE FROM knowledge.knowledge_chunks WHERE id = %L$$, :'del_chunk'));
SELECT 'embeddings of the chunk after delete (cascade): ' || count(*) FROM knowledge.knowledge_embeddings WHERE chunk_id = :'del_chunk';
ROLLBACK;

\echo
\echo '-- Part 2: as optermix_app, context org A (user a-owner). The B machine id is handed in as a leaked/guessed id.'
SELECT id AS b_machine FROM infrastructure.machines WHERE organization_id = '0b000000-0000-7000-8000-00000000000b' ORDER BY id LIMIT 1 \gset
\c - optermix_app
BEGIN;
SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL AS ctx_set;
SELECT 'org B machine visible to A: ' || count(*) FROM infrastructure.machines WHERE id = :'b_machine';
SELECT proto.try('A grant pointing at an id that exists nowhere', format($$INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_user_id, capabilities, issued_by, issued_at) VALUES (uuidv7(), '0a000000-0000-7000-8000-00000000000a', %L, '00000000-0000-7000-8000-0000000a0001', ARRAY['view'], '00000000-0000-7000-8000-0000000a0001', now())$$, uuidv7()));
SELECT proto.try('A grant pointing at a machine of org B (design FK)', format($$INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_user_id, capabilities, issued_by, issued_at) VALUES (uuidv7(), '0a000000-0000-7000-8000-00000000000a', %L, '00000000-0000-7000-8000-0000000a0001', ARRAY['view','control'], '00000000-0000-7000-8000-0000000a0001', now())$$, :'b_machine'));
SELECT proto.try('A machine row written with organization_id = B', $$INSERT INTO infrastructure.machines (id, organization_id, display_name, role, route, created_at) VALUES (uuidv7(), '0b000000-0000-7000-8000-00000000000b', 'x', 'server', 'agent', now())$$);
SELECT proto.try('move an A machine to org B (UPDATE)', $$UPDATE infrastructure.machines SET organization_id = '0b000000-0000-7000-8000-00000000000b' WHERE id = (SELECT id FROM infrastructure.machines LIMIT 1)$$);
SELECT proto.try('TRUNCATE a tenant table', $$TRUNCATE infrastructure.machines$$);
SELECT proto.try('DELETE from the security audit table', $$DELETE FROM activity.security_audit_events$$);
SELECT proto.try('read a partition directly', $$SELECT count(*) FROM activity.activity_events_202612$$);
SELECT proto.try('ALTER TABLE (DDL)', $$ALTER TABLE infrastructure.machines DISABLE ROW LEVEL SECURITY$$);
SELECT proto.try('SET ROLE optermix_owner', $$SET ROLE optermix_owner$$);
ROLLBACK;
