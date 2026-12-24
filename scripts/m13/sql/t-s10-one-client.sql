-- M13-S10 (#115), OC-16: a machine that the Hub runs or reaches itself is granted to people of one client only. As the superuser,
-- whom row-level security does not stop: the rule must hold for everybody. Everything is rolled back.
\pset footer off
\pset tuples_only on
\set A '0a000000-0000-7000-8000-00000000000a'
\set C1 '0a000000-0000-7000-8000-0000000000a1'
\set C2 '0a000000-0000-7000-8000-0000000000a2'
BEGIN;
-- p1 and p2 work for client 1, p3 for client 2, a-owner is the organization's own; m is reached through SSH by the Hub, d is a desktop
INSERT INTO identity.users (id, username, status, created_at, updated_at) SELECT ('00000000-0000-7000-8000-00000000510' || n)::uuid, 'p' || n, 'active', now(), now() FROM generate_series(1, 3) n;
INSERT INTO identity.memberships (id, organization_id, user_id, role_code, status, created_at) SELECT ('0a000000-0000-7000-8000-00000000510' || n)::uuid, :'A', ('00000000-0000-7000-8000-00000000510' || n)::uuid, 'operator', 'active', now() FROM generate_series(1, 3) n;
INSERT INTO identity.membership_clients VALUES ('0a000000-0000-7000-8000-000000005101', :'C1', :'A'), ('0a000000-0000-7000-8000-000000005102', :'C1', :'A'), ('0a000000-0000-7000-8000-000000005103', :'C2', :'A');
INSERT INTO infrastructure.machines (id, organization_id, display_name, role, route, created_at) VALUES ('0a000000-0000-7000-8000-000000005201', :'A', 'shared', 'ssh-server', 'hub-ssh', now()), ('0a000000-0000-7000-8000-000000005202', :'A', 'desk', 'desktop', 'connector', now());
CREATE FUNCTION proto.give(person int, machine int, until timestamptz DEFAULT NULL) RETURNS text LANGUAGE sql AS $$
  SELECT format($q$INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_user_id, capabilities, issued_by, issued_at, expires_at) VALUES (uuidv7(), '0a000000-0000-7000-8000-00000000000a',
    '0a000000-0000-7000-8000-00000000520%s', '%s', '{view,control}', '00000000-0000-7000-8000-0000000a0001', now(), %L)$q$, machine, CASE person WHEN 0 THEN '00000000-0000-7000-8000-0000000a0001' ELSE '00000000-0000-7000-8000-00000000510' || person END, until) $$;
SELECT proto.expect_try('S10.01', 'the organization''s own person', 'ACCEPTED', proto.give(0, 1));
SELECT proto.expect_try('S10.02', 'a person of client 1', 'ACCEPTED', proto.give(1, 1));
SELECT proto.expect_try('S10.03', 'another person of client 1', 'ACCEPTED', proto.give(2, 1));
SELECT proto.expect_try('S10.04', 'a person of client 2 on the same machine', '23514', proto.give(3, 1));
SELECT proto.expect_try('S10.05', 'a desktop is not shared: people of both clients', 'ACCEPTED', proto.give(1, 2));
SELECT proto.expect_try('S10.06', '... the second one', 'ACCEPTED', proto.give(3, 2));
SELECT proto.expect_try('S10.07', 'that desktop cannot become a machine of the Hub now', '23514', $q$UPDATE infrastructure.machines SET route = 'hub-ssh' WHERE id = '0a000000-0000-7000-8000-000000005202'$q$);
SELECT proto.expect_try('S10.08', 'a person with a grant cannot get a second client', '23514', format($q$INSERT INTO identity.membership_clients VALUES ('0a000000-0000-7000-8000-000000005101', '%s', '%s')$q$, :'C2', :'A'));
SELECT proto.expect_try('S10.09', 'nor the machine another client', '23514', format($q$UPDATE infrastructure.machines SET client_id = '%s' WHERE id = '0a000000-0000-7000-8000-000000005201'$q$, :'C2'));
SELECT proto.expect_try('S10.10', 'its people''s client is fine', 'ACCEPTED', format($q$UPDATE infrastructure.machines SET client_id = '%s' WHERE id = '0a000000-0000-7000-8000-000000005201'$q$, :'C1'));
-- Through a group
INSERT INTO infrastructure.machine_groups (id, organization_id, name, created_at) VALUES ('0a000000-0000-7000-8000-000000005301', :'A', 'g', now());
INSERT INTO infrastructure.machine_grants (id, organization_id, machine_group_id, grantee_user_id, capabilities, issued_by, issued_at)
  VALUES (uuidv7(), :'A', '0a000000-0000-7000-8000-000000005301', '00000000-0000-7000-8000-000000005103', '{view}', '00000000-0000-7000-8000-0000000a0001', now());
SELECT proto.expect_try('S10.11', 'the machine does not enter a group of client 2''s person', '23514', format($q$INSERT INTO infrastructure.machine_group_members VALUES ('0a000000-0000-7000-8000-000000005301', '0a000000-0000-7000-8000-000000005201', '%s')$q$, :'A'));
-- A grant that ended does not count; one that comes back does
SELECT proto.expect_try('S10.12', 'an expired grant of client 2 does not count', 'ACCEPTED', proto.give(3, 1, now() - interval '1 hour'));
SELECT proto.expect_try('S10.13', 'but its time cannot be extended', '23514', $q$UPDATE infrastructure.machine_grants SET expires_at = NULL WHERE machine_id = '0a000000-0000-7000-8000-000000005201' AND grantee_user_id = '00000000-0000-7000-8000-000000005103'$q$);
UPDATE infrastructure.machine_grants SET revoked_at = now() WHERE machine_id = '0a000000-0000-7000-8000-000000005201' AND grantee_user_id <> '00000000-0000-7000-8000-0000000a0001';
UPDATE infrastructure.machines SET client_id = NULL WHERE id = '0a000000-0000-7000-8000-000000005201';
SELECT proto.expect_try('S10.14', 'once client 1''s people are gone, client 2''s may come', 'ACCEPTED', proto.give(3, 1));
SELECT proto.expect_try('S10.15', 'a revoked grant does not come back beside them', '23514', $q$UPDATE infrastructure.machine_grants SET revoked_at = NULL WHERE machine_id = '0a000000-0000-7000-8000-000000005201' AND grantee_user_id = '00000000-0000-7000-8000-000000005101'$q$);
ROLLBACK;
SELECT proto.expect('S10.16', 'start-up check still finds nothing', 'none', proto.problems_after('SELECT 1'));
-- 0016: upkeep and the longer start-up check
SELECT proto.expect('S13.01', 'six months ahead exist in both tables', '12', (SELECT count(*)::text FROM unnest(ARRAY['activity_events','security_audit_events']) t, generate_series(0, 5) i WHERE to_regclass(format('activity.%I', t || '_' || to_char((now() AT TIME ZONE 'UTC') + make_interval(months => i), 'YYYYMM'))) IS NOT NULL));
SELECT proto.expect('S13.02', 'start-up refuses when next month has none', 'activity.security_audit_events has no partition for ' || to_char(date_trunc('month', now() AT TIME ZONE 'UTC') + interval '1 month', 'YYYY-MM'),
  proto.problems_after(format('DROP TABLE activity.%I CASCADE', 'security_audit_events_' || to_char(date_trunc('month', now() AT TIME ZONE 'UTC') + interval '1 month', 'YYYYMM'))));
SELECT proto.expect('S13.03', 'start-up refuses without the second factor''s journal', 'the trigger security_journal on identity.second_factors is missing or switched off', proto.problems_after('ALTER TABLE identity.second_factors DISABLE TRIGGER security_journal'));
SELECT proto.expect('S13.04', 'start-up refuses without the one-client rule', 'the trigger one_client on infrastructure.machine_grants is missing or switched off', proto.problems_after('DROP TRIGGER one_client ON infrastructure.machine_grants'));
BEGIN;
DO $$ BEGIN EXECUTE format('DROP TABLE activity.%I CASCADE', 'security_audit_events_' || to_char(date_trunc('month', now() AT TIME ZONE 'UTC') + interval '3 months', 'YYYYMM')); END $$;
SET LOCAL SESSION AUTHORIZATION optermix_app;
SELECT proto.expect('S13.05', 'the Hub''s role makes the month that is missing', '1', platform.make_months_ahead()::text);
SELECT proto.expect_try('S13.06', 'but no month of its choice', '42501', 'SELECT platform.ensure_partitions(''2040-01-01''::date, 12)');
ROLLBACK;
