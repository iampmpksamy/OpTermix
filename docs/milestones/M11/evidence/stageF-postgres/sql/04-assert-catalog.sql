-- Start-up assertions of POSTGRESQL-SCHEMA.md section 7.2 item 4, as queries. Each row must say ok.
\pset footer off
SELECT 'app role is not superuser and not BYPASSRLS' AS assertion,
       CASE WHEN NOT rolsuper AND NOT rolbypassrls THEN 'ok' ELSE 'FAIL' END AS result
  FROM pg_roles WHERE rolname = 'optermix_app'
UNION ALL
SELECT 'worker role is not superuser and not BYPASSRLS', CASE WHEN NOT rolsuper AND NOT rolbypassrls THEN 'ok' ELSE 'FAIL' END
  FROM pg_roles WHERE rolname = 'optermix_worker'
UNION ALL
SELECT 'app and worker own no relation', CASE WHEN count(*) = 0 THEN 'ok' ELSE 'FAIL ' || count(*) END
  FROM pg_class c JOIN pg_roles r ON r.oid = c.relowner WHERE r.rolname IN ('optermix_app','optermix_worker')
UNION ALL
SELECT 'app and worker are members of no role', CASE WHEN count(*) = 0 THEN 'ok' ELSE 'FAIL ' || count(*) END
  FROM pg_auth_members m JOIN pg_roles r ON r.oid = m.member WHERE r.rolname IN ('optermix_app','optermix_worker')
UNION ALL
SELECT 'every table and partition in the 7 schemas: RLS enabled and forced',
       CASE WHEN count(*) FILTER (WHERE NOT (c.relrowsecurity AND c.relforcerowsecurity)) = 0
            THEN 'ok (' || count(*) || ' relations)' ELSE 'FAIL ' || string_agg(c.oid::regclass::text, ',') FILTER (WHERE NOT (c.relrowsecurity AND c.relforcerowsecurity)) END
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform') AND c.relkind IN ('r','p')
UNION ALL
SELECT 'app has no privilege on any partition', CASE WHEN count(*) = 0 THEN 'ok' ELSE 'FAIL ' || count(*) END
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE n.nspname IN ('activity','synchronization','orchestration') AND c.relispartition
   AND has_table_privilege('optermix_app', c.oid, 'SELECT');
