-- Rollback security test, step 2: cutover marker T0, then security changes and ordinary writes AFTER T0, made the
-- way the new Hub would make them (optermix_app with a checked tenant context; people and the identity service as
-- `postgres`). psql variables: d1 (a live desktop, legacy id above 128 bits), m1 (a live phone), d2 (a desktop with
-- a previous key), mc (a machine). Everything here is fixture data in the throwaway container.
\set ON_ERROR_STOP 1
\pset footer off
\pset tuples_only on
SELECT organization_id AS org, user_id AS o FROM identity.memberships ORDER BY created_at LIMIT 1 \gset
INSERT INTO platform.schema_migrations (version, kind, applied_at, checksum, row_counts)
SELECT 'cutover-T0', 'cutover', clock_timestamp(), 'n/a', jsonb_build_object('journal_seq', coalesce(max(seq), 0)) FROM platform.security_journal;
SELECT 'T0 ' || applied_at || ' journal_seq ' || (row_counts->>'journal_seq') FROM platform.schema_migrations WHERE version = 'cutover-T0';
SELECT token_hash AS s1 FROM identity.authentication_sessions WHERE revoked_at IS NULL ORDER BY token_hash LIMIT 1 \gset
SELECT encode(public_key, 'hex') AS d2_old_key, encode(prev_public_key, 'hex') AS d2_older_key FROM identity.devices WHERE legacy_id = :'d2' \gset
-- a second person, made by the identity service (no schema-3 form)
INSERT INTO identity.users (id, username, status, created_at, updated_at) VALUES ('00000000-0000-7000-8000-00000000c0de', 'post-t0-person', 'active', now(), now());
\c - optermix_app
BEGIN; SELECT set_config('optermix.org_id', :'org', true), set_config('optermix.user_id', :'o', true) \g /dev/null
-- (a) revoke a live desktop and (b) a live phone
UPDATE identity.devices SET revoked_at = now(), revoked_reason = 'lost after T0', rev = rev + 1 WHERE legacy_id = :'d1' AND revoked_at IS NULL RETURNING 'a revoked desktop ' || legacy_id;
UPDATE identity.devices SET revoked_at = now(), revoked_reason = 'stolen after T0', rev = rev + 1 WHERE legacy_id = :'m1' AND revoked_at IS NULL RETURNING 'b revoked phone ' || legacy_id;
-- (c) rotate a desktop key; the grace period of the old key has already ended
UPDATE identity.devices SET prev_public_key = public_key, prev_valid_until = now() - interval '1 second', public_key = decode(md5('d2 new key') || md5('d2 new key 2'), 'hex'),
       public_key_fpr = 'ROTATED-AFTER-T0', key_rotated_at = now(), rev = rev + 1 WHERE legacy_id = :'d2' RETURNING 'c rotated key of ' || legacy_id;
-- (d) the owner changes the password (an Argon2id-SHAPED fixture string; verifies nothing)
UPDATE identity.users SET password_hash = '$argon2id$v=19$m=19456,t=2,p=1$RkFLRS1QT1NULVQw$bmV3LXBhc3N3b3JkLWFmdGVyLVQw', password_changed_at = now(), rev = rev + 1
 WHERE id = :'o' RETURNING 'd password changed';
-- (e) revoke a migrated browser session, (f) a new session after T0
UPDATE identity.authentication_sessions SET revoked_at = now() WHERE token_hash = :'s1' RETURNING 'e session revoked';
INSERT INTO identity.authentication_sessions (token_hash, user_id, csrf, created_at, last_seen_at, expires_at, user_agent)
VALUES (encode(sha256('post-t0 session'::bytea), 'hex'), :'o', 'c', now(), now(), now() + interval '1 hour', 'post-T0 browser') RETURNING 'f session added';
-- (g) the owner pairs a new desktop after T0
INSERT INTO identity.devices (id, user_id, kind, capability_class, name, os, arch, app_version, connector_version, key_alg, public_key, public_key_fpr, key_store, scopes,
  approved_at, expires_at, created_at)
VALUES (uuidv7(), :'o', 'desktop', 'full', 'paired after T0', 'linux', 'x86_64', '0.13.0', '0.13.0', 'ed25519', decode(md5('d3 key') || md5('d3 key 2'), 'hex'), 'D3-FPR', 'file', '{connector}',
  now(), now() + interval '1 year', now()) RETURNING 'g new desktop ' || optermix.uuid_to_wire(id, 'dv_', legacy_id);
-- (h) ordinary writes: a preference and a machine name
UPDATE identity.user_preferences SET value = '{"theme":"light"}', rev = rev + 1, updated_at = now(), updated_by = 'owner' WHERE user_id = :'o' AND key = 'pref.key.0' RETURNING 'h preference rev ' || rev;
UPDATE infrastructure.machines SET display_name = 'renamed after T0', rev = rev + 1 WHERE legacy_id = :'mc' RETURNING 'h machine renamed';
-- (i) the second person joins, gets a grant, pairs a device, then (j) is removed and the grant revoked
INSERT INTO identity.memberships (id, organization_id, user_id, role_code, status, created_at) VALUES ('00000000-0000-7000-8000-0000000ce0de', :'org', '00000000-0000-7000-8000-00000000c0de', 'operator', 'active', now());
INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_user_id, capabilities, issued_by, issued_at, reason)
VALUES ('00000000-0000-7000-8000-0000000ce1de', :'org', optermix.wire_to_uuid(:'mc', 'mc_'), '00000000-0000-7000-8000-00000000c0de', '{view,control}', :'o', now(), 'post-T0 grant');
COMMIT;
BEGIN; SELECT set_config('optermix.org_id', :'org', true), set_config('optermix.user_id', '00000000-0000-7000-8000-00000000c0de', true) \g /dev/null
INSERT INTO identity.devices (id, user_id, kind, capability_class, name, os, arch, app_version, connector_version, key_alg, public_key, public_key_fpr, key_store, scopes, approved_at, expires_at, created_at)
VALUES (uuidv7(), '00000000-0000-7000-8000-00000000c0de', 'desktop', 'full', 'second person laptop', 'linux', 'x86_64', '0.13.0', '0.13.0', 'ed25519', decode(md5('dx key') || md5('dx key 2'), 'hex'), 'DX-FPR', 'file', '{connector}',
  now(), now() + interval '1 year', now()) RETURNING 'i device of the second person';
COMMIT;
BEGIN; SELECT set_config('optermix.org_id', :'org', true), set_config('optermix.user_id', :'o', true) \g /dev/null
UPDATE identity.memberships SET revoked_at = now(), rev = rev + 1 WHERE id = '00000000-0000-7000-8000-0000000ce0de' RETURNING 'j membership removed';
UPDATE infrastructure.machine_grants SET revoked_at = now(), rev = rev + 1 WHERE id = '00000000-0000-7000-8000-0000000ce1de' RETURNING 'j grant revoked';
COMMIT;
\c - postgres
SELECT 'journal after T0: ' || string_agg(kind || ' ' || n, ', ' ORDER BY kind) FROM (SELECT kind, count(*) n FROM platform.security_journal
  WHERE seq > (SELECT (row_counts->>'journal_seq')::bigint FROM platform.schema_migrations WHERE version = 'cutover-T0') GROUP BY kind) s;
SELECT 'd2 keys before rotation: ' || left(:'d2_old_key', 16) || '... and previous ' || left(coalesce(:'d2_older_key', 'none'), 16) || '...';
