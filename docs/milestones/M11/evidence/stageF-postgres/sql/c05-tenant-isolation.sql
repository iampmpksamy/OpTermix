-- Check 5: tenant isolation with RLS enabled and forced. Run as `postgres`; switches to the roles itself.
\pset footer off
\echo '== 5.0 reference: superuser view (bypasses RLS), rows per org in tenant tables'
SELECT tbl, visible, org_a, org_b, org_c FROM proto.count_all() WHERE visible > 0;
\echo '== 5.1 owner role (FORCE RLS, no policy for the owner): rows visible in the biggest tables'
SET ROLE optermix_owner;
SELECT (SELECT count(*) FROM infrastructure.machines) AS machines, (SELECT count(*) FROM activity.activity_events) AS events, (SELECT count(*) FROM knowledge.knowledge_embeddings) AS embeddings;
RESET ROLE;
\c - optermix_app
SELECT current_user, (SELECT rolsuper FROM pg_roles WHERE rolname = current_user) AS super, (SELECT rolbypassrls FROM pg_roles WHERE rolname = current_user) AS bypassrls;
\echo '== 5.2 optermix_app, NO tenant context: every table'
SELECT sum(visible) FILTER (WHERE visible > 0) AS rows_visible_total, string_agg(tbl, ',') FILTER (WHERE visible > 0) AS tables_with_rows FROM proto.count_all();
\echo '== 5.3 optermix_app, context org A, user a-owner, all clients'
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL AS ctx;
SELECT tbl, visible, org_a, org_b, org_c FROM proto.count_all() WHERE visible <> 0;
SELECT 'rows of B or C visible: ' || coalesce(sum(org_b) + sum(org_c), 0) FROM proto.count_all();
COMMIT;
\echo '== 5.4 same connection after COMMIT: context gone (current_setting returns empty string, not NULL)'
SELECT quote_literal(current_setting('optermix.org_id', true)) AS org_setting_now, optermix.current_org() AS current_org;
SELECT 'rows visible: ' || coalesce(sum(visible) FILTER (WHERE visible > 0), 0) FROM proto.count_all();
\echo '== 5.5 optermix_app, context org B (independent client organization), user b-owner'
BEGIN; SELECT proto.ctx('0b000000-0000-7000-8000-00000000000b', '00000000-0000-7000-8000-0000000b0001') IS NOT NULL AS ctx;
SELECT tbl, visible, org_a, org_b, org_c FROM proto.count_all() WHERE visible <> 0;
SELECT 'rows of A or C visible: ' || coalesce(sum(org_a) + sum(org_c), 0) FROM proto.count_all();
COMMIT;
\echo '== 5.6 managing org A does not see its client org B row, and B does not see A (OD-4)'
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL;
SELECT 'context A sees organizations: ' || string_agg(slug, ',') FROM identity.organizations; COMMIT;
BEGIN; SELECT proto.ctx('0b000000-0000-7000-8000-00000000000b', '00000000-0000-7000-8000-0000000b0001') IS NOT NULL;
SELECT 'context B sees organizations: ' || string_agg(slug, ',') || '; managing_organization_id shown: ' || coalesce(max(managing_organization_id::text), 'none') FROM identity.organizations; COMMIT;
\echo '== 5.7 client group inside A: a-operator limited to A1 (client_ids = A1)'
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0003', '0a000000-0000-7000-8000-0000000000a1') IS NOT NULL;
SELECT 'machines by client: ' || string_agg(coalesce(c::text, 'no client') || '=' || n, ', ') FROM (SELECT client_id c, count(*) n FROM infrastructure.machines GROUP BY 1 ORDER BY 1) s;
SELECT 'events of A2 visible: ' || count(*) FROM activity.activity_events WHERE client_id = '0a000000-0000-7000-8000-0000000000a2';
SELECT 'chunks of A2 visible: ' || count(*) FROM knowledge.knowledge_chunks WHERE client_id = '0a000000-0000-7000-8000-0000000000a2';
COMMIT;
\echo '== 5.8 one operator switching organizations on one connection (OD-4 switcher)'
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000ab001') IS NOT NULL;
SELECT 'as A: machines A/B/C = ' || count(*) FILTER (WHERE organization_id = '0a000000-0000-7000-8000-00000000000a') || '/' || count(*) FILTER (WHERE organization_id = '0b000000-0000-7000-8000-00000000000b') || '/' || count(*) FILTER (WHERE organization_id = '0c000000-0000-7000-8000-00000000000c') FROM infrastructure.machines; COMMIT;
BEGIN; SELECT proto.ctx('0b000000-0000-7000-8000-00000000000b', '00000000-0000-7000-8000-0000000ab001') IS NOT NULL;
SELECT 'as B: machines A/B/C = ' || count(*) FILTER (WHERE organization_id = '0a000000-0000-7000-8000-00000000000a') || '/' || count(*) FILTER (WHERE organization_id = '0b000000-0000-7000-8000-00000000000b') || '/' || count(*) FILTER (WHERE organization_id = '0c000000-0000-7000-8000-00000000000c') FROM infrastructure.machines; COMMIT;
\echo '== 5.9 person-level tables: users visible to b-owner in context B (self + members of B), devices (own only)'
BEGIN; SELECT proto.ctx('0b000000-0000-7000-8000-00000000000b', '00000000-0000-7000-8000-0000000b0001') IS NOT NULL;
SELECT 'users: ' || string_agg(username, ',' ORDER BY username) FROM identity.users;
SELECT 'devices: ' || count(*) FROM identity.devices; COMMIT;
\echo '== 5.10 vector search through RLS (cosine, HNSW): org A context, 10 nearest to a random query vector'
SELECT (SELECT array_agg(random() - 0.5)::real[] FROM generate_series(1,16))::vector::text AS q \gset
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL;
SELECT 'results=' || count(*) || ' of org A=' || count(*) FILTER (WHERE organization_id = '0a000000-0000-7000-8000-00000000000a') || ' of other orgs=' || count(*) FILTER (WHERE organization_id <> '0a000000-0000-7000-8000-00000000000a')
  FROM (SELECT organization_id FROM knowledge.knowledge_embeddings WHERE model_id = '0e000000-0000-7000-8000-0000000000e1'
        ORDER BY embedding::vector(16) <=> :'q'::vector(16) LIMIT 10) s;
COMMIT;
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0003', '0a000000-0000-7000-8000-0000000000a1') IS NOT NULL;
SELECT 'a-operator (A1 only): results=' || count(*) || ' of A2=' || count(*) FILTER (WHERE client_id = '0a000000-0000-7000-8000-0000000000a2') || ' of other orgs=' || count(*) FILTER (WHERE organization_id <> '0a000000-0000-7000-8000-00000000000a')
  FROM (SELECT organization_id, client_id FROM knowledge.knowledge_embeddings WHERE model_id = '0e000000-0000-7000-8000-0000000000e1'
        ORDER BY embedding::vector(16) <=> :'q'::vector(16) LIMIT 10) s;
COMMIT;
SELECT 'no context: results=' || count(*) FROM (SELECT 1 FROM knowledge.knowledge_embeddings WHERE model_id = '0e000000-0000-7000-8000-0000000000e1' ORDER BY embedding::vector(16) <=> :'q'::vector(16) LIMIT 10) s;
\echo '== 5.11 limit of RLS (POSTGRESQL-SCHEMA.md 7.3): the DB trusts the context the Hub sets.'
\echo '   The Instance Administrator (no membership in A) with context A set by a faulty caller:'
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-000000000ad1') IS NOT NULL;
SELECT 'machines of A visible: ' || count(*) FROM infrastructure.machines; COMMIT;
