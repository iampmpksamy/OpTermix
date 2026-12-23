-- Test helpers in schema `proto` (outside the seven product schemas). Run as `postgres`. All SECURITY INVOKER.
CREATE SCHEMA proto;
GRANT USAGE ON SCHEMA proto TO optermix_app, optermix_worker;
-- Run one statement; ACCEPTED, or REJECTED <sqlstate> <message>. Callers roll the transaction back.
CREATE FUNCTION proto.try(stmt text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE d text;
BEGIN EXECUTE stmt; RETURN 'ACCEPTED';
EXCEPTION WHEN others THEN GET STACKED DIAGNOSTICS d = PG_EXCEPTION_DETAIL;
  RETURN 'REJECTED ' || SQLSTATE || ' ' || SQLERRM || coalesce(' | ' || nullif(d, ''), ''); END $$;
-- A test line: PASS/FAIL <id> <label> :: expected <x>, got <y>. "expected" is ACCEPTED or a SQLSTATE.
CREATE FUNCTION proto.expect_try(id text, label text, expected text, stmt text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE got text := proto.try(stmt); ok boolean;
BEGIN
  ok := CASE WHEN expected = 'ACCEPTED' THEN got = 'ACCEPTED' ELSE got LIKE 'REJECTED ' || expected || '%' END;
  RETURN CASE WHEN ok THEN 'PASS ' ELSE 'FAIL ' END || id || ' ' || label || ' :: expected ' || expected || ', got ' || left(got, 160);
END $$;
CREATE FUNCTION proto.expect(id text, label text, expected text, actual text) RETURNS text LANGUAGE sql AS $$
  SELECT CASE WHEN expected IS NOT DISTINCT FROM actual THEN 'PASS ' ELSE 'FAIL ' END || id || ' ' || label || ' :: expected ' || coalesce(expected, 'NULL') || ', got ' || coalesce(actual, 'NULL') $$;
-- The error text with every uuid replaced, to compare "existing id of B" with "random id" (F1, acceptance 10)
CREATE FUNCTION proto.norm(t text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT regexp_replace(t, '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}', '<uuid>', 'g') $$;
-- Request context as the Hub sets it (transaction-local)
CREATE FUNCTION proto.ctx(org uuid, usr uuid) RETURNS boolean LANGUAGE sql AS $$
  SELECT set_config('optermix.org_id', coalesce(org::text, ''), true) IS NOT NULL AND set_config('optermix.user_id', coalesce(usr::text, ''), true) IS NOT NULL $$;
-- Rows visible to the caller in every tenant table of the seven schemas, and how many belong to another org than `own`
CREATE FUNCTION proto.visible(own uuid) RETURNS TABLE (tbl text, visible bigint, foreign_rows bigint) LANGUAGE plpgsql AS $$
DECLARE r record; BEGIN
  FOR r IN SELECT c.oid, n.nspname || '.' || c.relname AS t, EXISTS (SELECT 1 FROM pg_attribute a WHERE a.attrelid = c.oid AND a.attname = 'organization_id') AS has_org
             FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
            WHERE n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform')
              AND c.relkind IN ('r','p') AND NOT c.relispartition ORDER BY 2 LOOP
    tbl := r.t;
    BEGIN
      IF r.t = 'identity.organizations' THEN
        EXECUTE 'SELECT count(*), count(*) FILTER (WHERE id IS DISTINCT FROM $1) FROM identity.organizations' INTO visible, foreign_rows USING own;
      ELSIF r.has_org THEN
        EXECUTE format('SELECT count(*), count(*) FILTER (WHERE organization_id IS DISTINCT FROM $1) FROM %s', r.t) INTO visible, foreign_rows USING own;
      ELSE
        EXECUTE format('SELECT count(*), NULL::bigint FROM %s', r.t) INTO visible, foreign_rows;
      END IF;
    EXCEPTION WHEN insufficient_privilege THEN visible := -1; foreign_rows := NULL;
    END;
    RETURN NEXT;
  END LOOP; END $$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA proto TO optermix_app, optermix_worker;
