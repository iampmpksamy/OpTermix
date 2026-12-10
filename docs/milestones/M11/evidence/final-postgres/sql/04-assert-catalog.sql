-- Start-up assertions (POSTGRESQL-SCHEMA.md section 7.2 item 4, extended for the two new definer roles).
\pset footer off
\pset tuples_only on
SELECT CASE WHEN NOT rolsuper AND NOT rolbypassrls THEN 'PASS' ELSE 'FAIL' END || ' A.1 role ' || rolname || ': not superuser, not BYPASSRLS'
  FROM pg_roles WHERE rolname IN ('optermix_app','optermix_worker','optermix_ctx','optermix_search','optermix_migrator','optermix_owner') ORDER BY rolname;
SELECT CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL ' || count(*) END || ' A.2 app, worker, ctx, search own no relation'
  FROM pg_class c JOIN pg_roles r ON r.oid = c.relowner WHERE r.rolname IN ('optermix_app','optermix_worker','optermix_ctx','optermix_search');
SELECT CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL ' || count(*) END || ' A.3 app, worker, ctx, search are members of no role'
  FROM pg_auth_members m JOIN pg_roles r ON r.oid = m.member WHERE r.rolname IN ('optermix_app','optermix_worker','optermix_ctx','optermix_search');
SELECT CASE WHEN count(*) FILTER (WHERE NOT (c.relrowsecurity AND c.relforcerowsecurity)) = 0 THEN 'PASS' ELSE 'FAIL' END
       || ' A.4 RLS enabled and forced on every table and partition (' || count(*) || ' relations)'
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform') AND c.relkind IN ('r','p');
SELECT CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL ' || count(*) END || ' A.5 app has no privilege on any partition'
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform') AND c.relispartition
   AND has_table_privilege('optermix_app', c.oid, 'SELECT');
-- F1 catalog check: every foreign key between two tables that both carry organization_id includes organization_id
WITH fk AS (SELECT k.conname, k.conrelid, k.conkey FROM pg_constraint k
             WHERE k.contype = 'f' AND k.conparentid = 0
               AND EXISTS (SELECT 1 FROM pg_attribute a WHERE a.attrelid = k.conrelid AND a.attname = 'organization_id' AND NOT a.attisdropped)
               AND EXISTS (SELECT 1 FROM pg_attribute a WHERE a.attrelid = k.confrelid AND a.attname = 'organization_id' AND NOT a.attisdropped))
SELECT CASE WHEN count(*) FILTER (WHERE NOT ok) = 0 THEN 'PASS' ELSE 'FAIL ' || string_agg(conname || ' on ' || conrelid::regclass, ', ') FILTER (WHERE NOT ok) END
       || ' A.6 every tenant-to-tenant foreign key includes organization_id (' || count(*) || ' keys checked)'
  FROM (SELECT fk.*, EXISTS (SELECT 1 FROM unnest(fk.conkey) c JOIN pg_attribute a ON a.attrelid = fk.conrelid AND a.attnum = c WHERE a.attname = 'organization_id') AS ok FROM fk) x;
-- F1 catalog check, found in this run: a UNIQUE or PRIMARY KEY on a tenant table without organization_id lets a
-- session of org A learn (23505 instead of 23503) that a key of org B exists. Allowed: a single random `id`
-- column, and the reviewed global natural keys listed here.
WITH u AS (SELECT k.conname, k.conrelid, k.conkey, (SELECT array_agg(a.attname::text ORDER BY a.attnum) FROM pg_attribute a WHERE a.attrelid = k.conrelid AND a.attnum = ANY (k.conkey)) AS cols
             FROM pg_constraint k WHERE k.contype IN ('u','p') AND k.conparentid = 0
              AND EXISTS (SELECT 1 FROM pg_attribute a WHERE a.attrelid = k.conrelid AND a.attname = 'organization_id' AND NOT a.attisdropped)
           UNION ALL
           SELECT c.relname, i.indrelid, i.indkey::int2[], (SELECT array_agg(a.attname::text ORDER BY a.attnum) FROM pg_attribute a WHERE a.attrelid = i.indrelid AND a.attnum = ANY (i.indkey::int2[]))
             FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
            WHERE i.indisunique AND NOT EXISTS (SELECT 1 FROM pg_constraint k WHERE k.conindid = i.indexrelid)
              AND EXISTS (SELECT 1 FROM pg_attribute a WHERE a.attrelid = i.indrelid AND a.attname = 'organization_id' AND NOT a.attisdropped)
              AND NOT c.relispartition AND NOT EXISTS (SELECT 1 FROM pg_inherits h WHERE h.inhrelid = i.indexrelid))
SELECT CASE WHEN count(*) FILTER (WHERE NOT ok) = 0 THEN 'PASS' ELSE 'FAIL ' || string_agg(conname || '(' || array_to_string(cols, ',') || ')', ', ') FILTER (WHERE NOT ok) END
       || ' A.7 every unique key of a tenant table includes organization_id, except a lone id and the reviewed global keys ('
       || count(*) || ' keys checked; allowed globals: ' || coalesce(string_agg(conname, ',') FILTER (WHERE ok AND glob), '-') || ')'
  FROM (SELECT v.conname, v.cols, v.glob, ('organization_id' = ANY (v.cols)) OR v.cols = ARRAY['id'] OR v.glob AS ok
          FROM (SELECT u.conname, u.cols, u.cols IN (ARRAY['core_id'], ARRAY['token_hash'], ARRAY['op_id'], ARRAY['id','received_at'], ARRAY['legacy_id'], ARRAY['seq']) AS glob FROM u) v) x;
