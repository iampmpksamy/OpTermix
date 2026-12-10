-- Test helpers in schema `proto` (outside the seven product schemas). Run as `postgres`.
-- All functions are SECURITY INVOKER: they run with the rights and RLS of whoever calls them.
CREATE SCHEMA proto;
GRANT USAGE ON SCHEMA proto TO optermix_app, optermix_worker, optermix_owner;
-- Run one statement; report ACCEPTED or REJECTED <sqlstate> <message>. The caller wraps tests in a
-- transaction that is rolled back, so accepted rows do not stay.
CREATE FUNCTION proto.try(label text, stmt text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN EXECUTE stmt; RETURN rpad(label, 70) || ' ACCEPTED';
EXCEPTION WHEN others THEN RETURN rpad(label, 70) || ' REJECTED ' || SQLSTATE || ' ' || left(SQLERRM, 110); END $$;
-- Count every parent table of the seven schemas, in total and per fixture organization, as the caller sees it.
CREATE FUNCTION proto.count_all() RETURNS TABLE (tbl text, visible bigint, org_a bigint, org_b bigint, org_c bigint) LANGUAGE plpgsql AS $$
DECLARE r record; has_org boolean; BEGIN
  FOR r IN SELECT c.oid, n.nspname || '.' || c.relname AS t FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
           WHERE n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform')
             AND c.relkind IN ('r','p') AND NOT c.relispartition ORDER BY 2 LOOP
    has_org := EXISTS (SELECT 1 FROM pg_attribute a WHERE a.attrelid = r.oid AND a.attname = 'organization_id');
    tbl := r.t;
    BEGIN
      IF r.t = 'identity.organizations' THEN
        EXECUTE 'SELECT count(*), count(*) FILTER (WHERE id = $1), count(*) FILTER (WHERE id = $2), count(*) FILTER (WHERE id = $3) FROM identity.organizations'
          INTO visible, org_a, org_b, org_c USING '0a000000-0000-7000-8000-00000000000a'::uuid, '0b000000-0000-7000-8000-00000000000b'::uuid, '0c000000-0000-7000-8000-00000000000c'::uuid;
      ELSIF has_org THEN
        EXECUTE format('SELECT count(*), count(*) FILTER (WHERE organization_id = $1), count(*) FILTER (WHERE organization_id = $2), count(*) FILTER (WHERE organization_id = $3) FROM %s', r.t)
          INTO visible, org_a, org_b, org_c USING '0a000000-0000-7000-8000-00000000000a'::uuid, '0b000000-0000-7000-8000-00000000000b'::uuid, '0c000000-0000-7000-8000-00000000000c'::uuid;
      ELSE
        EXECUTE format('SELECT count(*) FROM %s', r.t) INTO visible; org_a := NULL; org_b := NULL; org_c := NULL;
      END IF;
    EXCEPTION WHEN insufficient_privilege THEN visible := -1; org_a := NULL; org_b := NULL; org_c := NULL;  -- -1 = no SELECT grant
    END;
    RETURN NEXT;
  END LOOP; END $$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA proto TO optermix_app, optermix_worker, optermix_owner;
-- A tenant context in one call: set_config(..., true) = transaction-local (section 7.3)
CREATE FUNCTION proto.ctx(org uuid, usr uuid, clients text DEFAULT '*') RETURNS text LANGUAGE sql AS $$
  SELECT set_config('optermix.org_id', coalesce(org::text, ''), true) || ' / ' || set_config('optermix.user_id', coalesce(usr::text, ''), true)
         || ' / ' || set_config('optermix.client_ids', clients, true) $$;
GRANT EXECUTE ON FUNCTION proto.ctx TO optermix_app, optermix_worker;
