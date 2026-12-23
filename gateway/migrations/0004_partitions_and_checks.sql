-- OpTermix central database, migration 0004 (M13-S2, #107): monthly partitions, and the checks the Hub makes at start.
-- Runs in one transaction as optermix_migrator (scripts/m13/pg-migrate.sh). Never edit a migration that was released.
SET ROLE optermix_owner;
-- Makes the monthly partitions (UTC months) of both partitioned tables, from `first` for `months` months; those
-- that exist are left alone. Nobody gets a privilege on a partition: rows are reached only through the parent.
CREATE FUNCTION platform.ensure_partitions(first date, months int) RETURNS int LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE t text; m date; p text; made int := 0; BEGIN
  IF months NOT BETWEEN 1 AND 120 THEN RAISE EXCEPTION 'E_BAD_RANGE: % months', months; END IF;
  FOREACH t IN ARRAY ARRAY['activity_events','security_audit_events'] LOOP
    FOR i IN 0..months - 1 LOOP
      m := (date_trunc('month', first::timestamp) + make_interval(months => i))::date;
      p := t || '_' || to_char(m, 'YYYYMM');
      CONTINUE WHEN to_regclass(format('activity.%I', p)) IS NOT NULL;
      EXECUTE format('CREATE TABLE activity.%I PARTITION OF activity.%I FOR VALUES FROM (%L) TO (%L)', p, t,
        m::text || ' 00:00:00+00', (m + interval '1 month')::date::text || ' 00:00:00+00');
      EXECUTE format('ALTER TABLE activity.%I ENABLE ROW LEVEL SECURITY, FORCE ROW LEVEL SECURITY', p);
      made := made + 1;
    END LOOP;
  END LOOP;
  RETURN made;
END $$;
REVOKE EXECUTE ON FUNCTION platform.ensure_partitions(date, int) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION platform.ensure_partitions(date, int) TO optermix_migrator, optermix_worker;
SELECT platform.ensure_partitions(((now() AT TIME ZONE 'UTC') - interval '1 month')::date, 5);

-- Every reason why the Hub must not start with the current role on this database (POSTGRESQL-SCHEMA.md section 7.2
-- item 4 and section 14 items 2 and 13). No row = safe. The Hub calls it before it serves anything.
CREATE FUNCTION optermix.startup_problems() RETURNS SETOF text LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
  WITH ours AS (SELECT c.oid, c.relkind, c.relispartition, c.relrowsecurity, c.relforcerowsecurity, n.nspname
                  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
                 WHERE c.relkind IN ('r','p') AND n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform')),
       org AS (SELECT o.oid, a.attnum FROM ours o JOIN pg_attribute a ON a.attrelid = o.oid AND a.attname = 'organization_id' AND NOT a.attisdropped)
  SELECT format('role %s is a superuser', rolname) FROM pg_roles WHERE rolname = current_user AND rolsuper
  UNION ALL SELECT format('role %s may bypass row-level security', rolname) FROM pg_roles WHERE rolname = current_user AND rolbypassrls
  UNION ALL SELECT format('role %s is a member of %s', current_user, m.roleid::regrole) FROM pg_auth_members m WHERE m.member = current_user::regrole
  UNION ALL SELECT format('role %s owns %s', current_user, c.oid::regclass) FROM pg_class c WHERE c.relowner = current_user::regrole AND c.relkind IN ('r','p','v','m','f','S')
  UNION ALL SELECT format('schema %s has no table', s) FROM unnest(ARRAY['identity','infrastructure','synchronization','activity','orchestration','knowledge','platform']) s
             WHERE NOT EXISTS (SELECT 1 FROM ours WHERE nspname = s)
  UNION ALL SELECT format('row-level security is not enabled and forced on %s', oid::regclass) FROM ours WHERE NOT (relrowsecurity AND relforcerowsecurity)
  UNION ALL SELECT format('changes of %s are not written to the security journal', t)
              FROM unnest(ARRAY['identity.devices','identity.authentication_sessions','identity.users','identity.memberships','infrastructure.machine_grants','identity.service_identities',
                                'infrastructure.credential_references','identity.emergency_access']) t
             WHERE NOT EXISTS (SELECT 1 FROM pg_trigger g JOIN pg_proc p ON p.oid = g.tgfoid JOIN pg_namespace n ON n.oid = p.pronamespace
                                WHERE g.tgrelid = to_regclass(t) AND g.tgenabled IN ('O','A') AND (n.nspname, p.proname) = ('platform', 'journal_trg') AND g.tgtype = 29)
  UNION ALL SELECT format('role %s has a privilege on the partition %s', current_user, oid::regclass) FROM ours
             WHERE relispartition AND has_table_privilege(oid, 'SELECT, INSERT, UPDATE, DELETE, TRUNCATE')
  UNION ALL SELECT format('foreign key %s on %s does not include organization_id', k.conname, k.conrelid::regclass)
              FROM pg_constraint k JOIN org a ON a.oid = k.conrelid JOIN org b ON b.oid = k.confrelid
             WHERE k.contype = 'f' AND k.conparentid = 0 AND NOT a.attnum = ANY (k.conkey)
  -- A unique key without the organization would tell one tenant that another has a value. Allowed: a lone random id
  -- and the reviewed global keys of section 5.
  UNION ALL SELECT format('unique index %s on %s does not include organization_id', i.indexrelid::regclass, i.indrelid::regclass)
              FROM pg_index i JOIN org a ON a.oid = i.indrelid JOIN ours o ON o.oid = i.indrelid
              CROSS JOIN LATERAL (SELECT array_agg(t.attname::text ORDER BY t.attname) AS cols FROM pg_attribute t
                                   WHERE t.attrelid = i.indrelid AND t.attnum = ANY (i.indkey::int2[])) c
             WHERE i.indisunique AND NOT o.relispartition AND NOT a.attnum = ANY (i.indkey::int2[])
               AND c.cols NOT IN (ARRAY['id'], ARRAY['core_id'], ARRAY['token_hash'], ARRAY['op_id'], ARRAY['id','received_at'], ARRAY['legacy_id'], ARRAY['seq'])
$$;
REVOKE EXECUTE ON FUNCTION optermix.startup_problems() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION optermix.startup_problems() TO optermix_app, optermix_worker, optermix_migrator;
RESET ROLE;
