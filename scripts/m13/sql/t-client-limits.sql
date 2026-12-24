-- Closing review, findings 6 and 7: a person limited to one client sees rows without a client column only through what is theirs.
-- a-operator is limited to client A1 (machines 1 and 2; 3 and 4 are A2's, 5 and 6 have no client). Everything is rolled back.
\pset footer off
\pset tuples_only on
\set A '0a000000-0000-7000-8000-00000000000a'
\set op '00000000-0000-7000-8000-0000000a0003'
\set own '00000000-0000-7000-8000-0000000a0001'
\set seer '0a000000-0000-7000-8000-000000000005'
\set M '0a000000-0000-7000-8000-00000000000'
SELECT proto.expect('CL.01', 'every table of an organization has client_id or the limit', '', coalesce(string_agg(c.oid::regclass::text, ', '), ''))
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform') AND c.relkind IN ('r','p') AND NOT c.relispartition
   AND EXISTS (SELECT 1 FROM pg_attribute a WHERE a.attrelid = c.oid AND a.attname = 'organization_id' AND NOT a.attisdropped)
   AND NOT EXISTS (SELECT 1 FROM pg_attribute a WHERE a.attrelid = c.oid AND a.attname = 'client_id' AND NOT a.attisdropped)
   AND has_table_privilege('optermix_app', c.oid, 'SELECT')
   AND (SELECT count(*) FROM pg_policy p WHERE p.polrelid = c.oid AND p.polname LIKE 'client\_limit\_%' AND NOT p.polpermissive) <> 3;
BEGIN;
INSERT INTO infrastructure.space_layout_cache (machine_id, organization_id, core_id, version, value, sha256, fetched_at)
  SELECT id, organization_id, 'c', 1, '{}', repeat('0', 64), now() FROM infrastructure.machines WHERE organization_id = :'A' ON CONFLICT DO NOTHING;
INSERT INTO infrastructure.machine_sightings (id, organization_id, seen_by, alias, status, linked_machine_id, state, last_seen_at)
  VALUES (uuidv7(), :'A', :'seer', 'one', 'linked', (:'M' || '1')::uuid, 'ok', now()), (uuidv7(), :'A', :'seer', 'three', 'linked', (:'M' || '3')::uuid, 'ok', now()), (uuidv7(), :'A', :'seer', 'nobody', 'new', NULL, 'ok', now());
INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_user_id, capabilities, issued_by, issued_at)
  VALUES (uuidv7(), :'A', (:'M' || '1')::uuid, :'op', '{view}', :'own', now()), (uuidv7(), :'A', (:'M' || '3')::uuid, '00000000-0000-7000-8000-0000000a0004', '{view}', :'own', now());
INSERT INTO activity.terminal_sessions (id, organization_id, machine_id, started_at) VALUES ('0a000000-0000-7000-8000-000000000ca3', :'A', (:'M' || '3')::uuid, now());
CREATE FUNCTION proto.seen(usr uuid) RETURNS TABLE (what text, n bigint) LANGUAGE plpgsql AS $$ DECLARE q text; BEGIN
  PERFORM proto.ctx('0a000000-0000-7000-8000-00000000000a', usr);
  FOREACH q IN ARRAY ARRAY['infrastructure.machines','infrastructure.clients','infrastructure.space_layout_cache','infrastructure.machine_sightings','infrastructure.machine_grants','activity.terminal_sessions',
                           'identity.memberships','identity.users','identity.service_identities'] LOOP
    what := q; EXECUTE 'SELECT count(*) FROM ' || q INTO n; RETURN NEXT;
  END LOOP; END $$;
CREATE FUNCTION proto.list(usr uuid) RETURNS text LANGUAGE sql AS $$ SELECT string_agg(split_part(what, '.', 2) || '=' || n, ' ') FROM proto.seen(usr) $$;
SET ROLE optermix_app;
SELECT proto.expect('CL.02', 'limited: machines of their client or of none, and what hangs on them; of people and grants only their own',
  'machines=4 clients=1 space_layout_cache=4 machine_sightings=1 machine_grants=1 terminal_sessions=2 memberships=1 users=1 service_identities=0', proto.list(:'op'));
SELECT proto.expect('CL.03', 'nobody else''s audit events', '0', (SELECT count(*)::text FROM activity.security_audit_events WHERE actor_user_id IS DISTINCT FROM :'op'));
WITH u AS (UPDATE infrastructure.space_layout_cache SET version = 2 RETURNING 1)
  SELECT proto.expect('CL.04', 'an update without a condition does not reach the hidden rows', '4', (SELECT count(*)::text FROM u));
SELECT proto.expect('CL.05', 'the owner sees all of it', 'machines=6 clients=2 space_layout_cache=6 machine_sightings=3 machine_grants=2 terminal_sessions=3 service_identities=1',
  regexp_replace(proto.list(:'own'), ' memberships=\d+ users=\d+', ''));
SELECT proto.expect('CL.09', '... other people''s audit events too', 'true', (SELECT (count(*) > 0)::text FROM activity.security_audit_events WHERE actor_user_id IS DISTINCT FROM :'op'));
-- The last client is taken away
DELETE FROM identity.membership_clients WHERE membership_id = '0a000000-0000-7000-8000-00000000a003';
SELECT proto.expect('CL.06', 'without any client left: only what has no client', 'machines=2 clients=0 space_layout_cache=2 machine_sightings=0', left(proto.list(:'op'), length('machines=2 clients=0 space_layout_cache=2 machine_sightings=0')));
SELECT proto.ctx(:'A', :'own');
UPDATE identity.memberships SET limited_to_clients = false WHERE id = '0a000000-0000-7000-8000-00000000a003';
SELECT proto.expect('CL.07', 'the limit is lifted only on purpose', 'machines=6 clients=2', left(proto.list(:'op'), 20));
SELECT proto.ctx(:'A', :'own');
INSERT INTO identity.membership_clients VALUES ('0a000000-0000-7000-8000-00000000a003', '0a000000-0000-7000-8000-0000000000a2', :'A');
SELECT proto.expect('CL.08', 'and the next client sets it again', 'machines=4 clients=1', left(proto.list(:'op'), 20));
RESET ROLE;
ROLLBACK;
