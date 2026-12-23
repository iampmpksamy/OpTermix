-- M13-S2 (#107): POSTGRESQL-SCHEMA.md section 14 items 1, 2, 3, 8, 12 and 13, on the fixtures. Prints PASS or FAIL lines.
\pset footer off
\pset tuples_only on
\set A '0a000000-0000-7000-8000-00000000000a'
\set B '0b000000-0000-7000-8000-00000000000b'
\set UA '00000000-0000-7000-8000-0000000a0001'
\set UB '00000000-0000-7000-8000-0000000b0001'
-- Item 1
SELECT proto.expect('S2.01', 'seven schemas with tables', '7', (SELECT count(DISTINCT n.nspname)::text FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE c.relkind IN ('r','p') AND n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform')));
SELECT proto.expect('S2.02', 'every table and partition has RLS enabled and forced', '0', (SELECT count(*)::text FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE c.relkind IN ('r','p') AND n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform') AND NOT (c.relrowsecurity AND c.relforcerowsecurity)));
SELECT proto.expect('S2.03', 'every table is owned by optermix_owner', '0', (SELECT count(*)::text FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE c.relkind IN ('r','p') AND n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform') AND c.relowner <> 'optermix_owner'::regrole));
SELECT proto.expect('S2.04', 'PUBLIC may execute no SECURITY DEFINER function of ours', '0', (SELECT count(*)::text FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname IN ('optermix','platform') AND p.prosecdef AND has_function_privilege('public', p.oid, 'EXECUTE')));
SELECT proto.expect('S2.05', 'no optermix role has a password after installation', '0', (SELECT count(*)::text FROM pg_authid WHERE rolname LIKE 'optermix%' AND rolpassword IS NOT NULL));
SELECT proto.expect('S2.06', 'eight roles, none a superuser, BYPASSRLS, CREATEROLE or CREATEDB; REPLICATION for the backup job only', '8/0/optermix_backup', (SELECT count(*) || '/' || count(*) FILTER (WHERE rolsuper OR rolbypassrls OR rolcreaterole OR rolcreatedb) || '/' || string_agg(rolname, ',') FILTER (WHERE rolreplication) FROM pg_roles WHERE rolname LIKE 'optermix%'));
-- Items 2 and 13: the start-up check, with one negative test for each reason
CREATE FUNCTION proto.problems_after(change text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE r text; BEGIN
  BEGIN
    EXECUTE change; SET LOCAL ROLE optermix_app;
    SELECT coalesce(string_agg(p, ' | ' ORDER BY p), 'none') INTO r FROM optermix.startup_problems() p;
    RAISE EXCEPTION USING ERRCODE = 'ZZ001', MESSAGE = r;            -- undo the change
  EXCEPTION WHEN SQLSTATE 'ZZ001' THEN RETURN SQLERRM; END;
END $$;
SELECT proto.expect('S2.10', 'start-up check: this schema and role are safe', 'none', proto.problems_after('SELECT 1'));
SELECT proto.expect('S2.11', 'refuses BYPASSRLS', 'role optermix_app may bypass row-level security', proto.problems_after('ALTER ROLE optermix_app BYPASSRLS'));
SELECT proto.expect('S2.12', 'refuses a superuser', 'true', (proto.problems_after('ALTER ROLE optermix_app SUPERUSER') LIKE '%role optermix_app is a superuser%')::text);
SELECT proto.expect('S2.13', 'refuses membership in the owner', 'role optermix_app is a member of optermix_owner', proto.problems_after('GRANT optermix_owner TO optermix_app WITH INHERIT FALSE'));
SELECT proto.expect('S2.14', 'refuses ownership of a table', 'role optermix_app owns identity.roles', proto.problems_after('ALTER TABLE identity.roles OWNER TO optermix_app'));
SELECT proto.expect('S2.15', 'refuses a table without forced RLS', 'row-level security is not enabled and forced on infrastructure.machines', proto.problems_after('ALTER TABLE infrastructure.machines NO FORCE ROW LEVEL SECURITY'));
SELECT proto.expect('S2.16', 'refuses a new table without RLS', 'row-level security is not enabled and forced on platform.forgotten', proto.problems_after('CREATE TABLE platform.forgotten (id int)'));
SELECT proto.expect('S2.17', 'refuses a privilege on a partition', 'true', (proto.problems_after(format('GRANT SELECT ON activity.%I TO optermix_app', 'activity_events_' || to_char(now() AT TIME ZONE 'UTC', 'YYYYMM')))
  LIKE 'role optermix_app has a privilege on the partition activity.activity_events_%')::text);
SELECT proto.expect('S2.18', 'refuses a foreign key without the organization', 'foreign key bad_fk on activity.terminal_sessions does not include organization_id',
  proto.problems_after('ALTER TABLE activity.terminal_sessions ADD CONSTRAINT bad_fk FOREIGN KEY (machine_id) REFERENCES infrastructure.machines (id)'));
SELECT proto.expect('S2.19', 'refuses a unique key without the organization', 'unique index infrastructure.bad_unique on infrastructure.clients does not include organization_id',
  proto.problems_after('CREATE UNIQUE INDEX bad_unique ON infrastructure.clients (name)'));
-- Items 3 and 8: nothing without a context; only its own rows with one, in every table that has rows of both
CREATE TEMP TABLE has_b AS SELECT tbl FROM proto.visible('0b000000-0000-7000-8000-00000000000b') WHERE visible - foreign_rows > 0;
GRANT SELECT ON has_b TO optermix_app;
SELECT proto.expect('S2.20', 'control: the fixtures have rows of organization B in many tables', 'true', (SELECT (count(*) >= 15)::text FROM has_b));
SET SESSION AUTHORIZATION optermix_app;
SELECT proto.expect('S2.21', 'no context: no row in any tenant or person table', '-', (SELECT coalesce(string_agg(tbl, ','), '-') FROM proto.visible(NULL)
  WHERE visible > 0 AND tbl NOT IN ('identity.roles','identity.role_permissions','knowledge.embedding_models','platform.hub_instance','platform.schema_migrations','platform.retention_policies')));
BEGIN; SELECT proto.ctx(:'A', :'UA') \g /dev/null
SELECT proto.expect('S2.22', 'context A: no row of another organization in any table', '-', (SELECT coalesce(string_agg(tbl, ','), '-') FROM proto.visible(:'A') WHERE foreign_rows > 0 AND tbl <> 'platform.retention_policies'));
SELECT proto.expect('S2.23', 'control: context A sees its own machines', '6', (SELECT count(*)::text FROM infrastructure.machines)); COMMIT;
BEGIN; SELECT proto.ctx(:'B', :'UB') \g /dev/null
SELECT proto.expect('S2.24', 'context B (client organization managed by A): no row of A or C', '-', (SELECT coalesce(string_agg(tbl, ','), '-') FROM proto.visible(:'B') WHERE foreign_rows > 0 AND tbl <> 'platform.retention_policies'));
SELECT proto.expect('S2.25', 'control: every table that has rows of B shows them to its owner', '-', (SELECT coalesce(string_agg(h.tbl, ','), '-') FROM has_b h JOIN proto.visible(:'B') v USING (tbl)
  WHERE v.visible = 0)); COMMIT;
BEGIN; SELECT proto.ctx(:'B', :'UA') \g /dev/null
SELECT proto.expect('S2.26', 'the managing organization''s owner reads nothing in its client organization', '-', (SELECT coalesce(string_agg(tbl, ','), '-') FROM proto.visible(:'B')
  WHERE visible - foreign_rows > 0 AND foreign_rows IS NOT NULL)); COMMIT;
-- platform.retention_policies has the instance defaults, which every member may read; S6.36 tests its other rows.
-- Item 12: the same connection after a context transaction
SELECT proto.expect('S2.30', 'after COMMIT the connection sees no machine and raises no error', '0', (SELECT count(*)::text FROM infrastructure.machines));
-- What the application may never do
SELECT proto.expect_try('S2.40', 'create a table', '42501', 'CREATE TABLE identity.x (id int)');
SELECT proto.expect_try('S2.41', 'truncate', '42501', 'TRUNCATE infrastructure.machines');
SELECT proto.expect_try('S2.42', 'change the audit', '42501', 'UPDATE activity.security_audit_events SET outcome = ''failure''');
SELECT proto.expect_try('S2.43', 'delete from the audit', '42501', 'DELETE FROM activity.security_audit_events');
SELECT proto.expect_try('S2.44', 'read the security journal', '42501', 'SELECT * FROM platform.security_journal');
SELECT proto.expect_try('S2.45', 'become the owner', '42501', 'SET ROLE optermix_owner');
SELECT proto.expect_try('S2.46', 'turn row security off for a query', '42501', 'SET LOCAL row_security = off; SELECT * FROM infrastructure.machines');
SELECT proto.expect_try('S2.47', 'make partitions', '42501', 'SELECT platform.ensure_partitions(current_date, 1)');
RESET SESSION AUTHORIZATION;
-- Ids and partitions
SELECT proto.expect('S2.50', 'ids: 10,000 random uuids to wire id and back', '10000', (SELECT count(*)::text FROM (SELECT gen_random_uuid() AS u FROM generate_series(1, 10000)) s
  WHERE optermix.wire_to_uuid(optermix.uuid_to_wire(u, 'mc_', NULL), 'mc_') = u));
SET SESSION AUTHORIZATION optermix_worker;
SELECT proto.expect('S2.51', 'partitions for the next months exist already', '0', platform.ensure_partitions((now() AT TIME ZONE 'UTC')::date, 4)::text);
SELECT proto.expect('S2.52', 'the worker makes later ones, for both tables', '4', platform.ensure_partitions(((now() AT TIME ZONE 'UTC') + interval '12 months')::date, 2)::text);
RESET SESSION AUTHORIZATION;
SELECT proto.expect('S2.53', 'still safe to start after new partitions', 'none', proto.problems_after('SELECT 1'));
