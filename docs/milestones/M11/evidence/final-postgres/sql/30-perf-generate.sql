-- F2 data set (generated, synthetic). Run as `postgres` in a database built with make-db.sh <db> empty.
-- Scale: 40 organizations; 2,000,000 activity events over three monthly partitions; 120,000 knowledge chunks
-- with 384-dimensional embeddings. Skew: org 01 holds 50 %, orgs 02-04 10 % each, orgs 05-39 share 20 %,
-- org 40 is tiny (0.05 % of events, 50 embeddings). Rare words: "needle" 20 times in org 01 and 20 times in org 20.
\set ON_ERROR_STOP 1
\timing on
SELECT setseed(0.2026);
-- load without secondary indexes; 32-perf-indexes.sql builds them afterwards (timed)
SET ROLE optermix_owner;
DROP INDEX activity.ae_org_time, activity.ae_machine, activity.ae_type, activity.ae_source, activity.ae_fts, activity.ae_payload,
           knowledge.chunks_fts, knowledge.chunks_scope, knowledge.emb_scope;
RESET ROLE;
INSERT INTO identity.roles VALUES ('owner',50),('admin',40),('operator',30),('viewer',20),('auditor',10);
CREATE TABLE proto_orgs AS
SELECT g AS n, ('0f000000-0000-7000-8000-0000000000' || lpad(g::text, 2, '0'))::uuid AS org,
       ('00000000-0000-7000-8000-0000000f00' || lpad(g::text, 2, '0'))::uuid AS usr,
       CASE WHEN g = 1 THEN 0.50 WHEN g <= 4 THEN 0.10 WHEN g < 40 THEN 0.1995 / 35 ELSE 0.0005 END AS share
  FROM generate_series(1, 40) g;
-- cumulative bounds to map a uniform random number to an organization
CREATE TABLE proto_org_cdf AS SELECT n, org, sum(share) OVER (ORDER BY n) - share AS lo, sum(share) OVER (ORDER BY n) AS hi FROM proto_orgs;
INSERT INTO identity.organizations (id, name, slug, created_at, updated_at) SELECT org, 'perf org ' || n, 'perf-' || n, now(), now() FROM proto_orgs;
INSERT INTO identity.users (id, username, status, created_at, updated_at) SELECT usr, 'perf-owner-' || n, 'active', now(), now() FROM proto_orgs;
INSERT INTO identity.users (id, username, is_instance_admin, status, created_at, updated_at) VALUES ('00000000-0000-7000-8000-000000000ad1', 'instance-admin', true, 'active', now(), now());
INSERT INTO identity.memberships (id, organization_id, user_id, role_code, status, created_at) SELECT uuidv7(), org, usr, 'owner', 'active', now() FROM proto_orgs;
INSERT INTO infrastructure.machines (id, organization_id, display_name, role, route, created_at)
SELECT uuidv7(), org, 'pm-' || n || '-' || k, 'server', 'agent', now() FROM proto_orgs, generate_series(1, 5) k;
-- vocabulary: 300 words; a word's rank follows random()^3, so a few words are very common
CREATE TABLE proto_vocab AS SELECT row_number() OVER () AS r, w FROM (SELECT DISTINCT 'w' || substr(md5(g::text), 1, 6) AS w FROM generate_series(1, 300) g) s;
INSERT INTO proto_vocab VALUES (0, 'restart');
CREATE TABLE proto_vocab_arr AS SELECT array_agg(w ORDER BY r) AS a FROM proto_vocab;
-- 2,000,000 activity events
INSERT INTO activity.activity_events (event_id, received_at, occurred_at, clock_quality, schema_version, event_type, organization_id,
  attribution, source_stream, source_epoch, source_seq, capture_method, status, redaction_applied, payload, search_text, batch_id)
SELECT uuidv7(), t, t, 'ok', 1, (ARRAY['command.completed','git.commit.created','docker.container.restarted'])[1 + g % 3], c.org,
       '{}', 'perf-' || c.n, 'e1', g, 'shell_hook', 'ok', true,
       jsonb_build_object('repository', 'repo-' || (g % 50), 'exit_code', g % 3),
       (SELECT string_agg(v.a[1 + floor(random() ^ 3 * 300)::int + 0 * k], ' ') FROM generate_series(1, 6) k WHERE g IS NOT NULL),
       '00000000-0000-7000-8000-00000000ba7c'
  FROM (SELECT g, random() AS u, timestamptz '2026-10-01 00:00Z' + random() * (timestamptz '2026-12-10 00:00Z' - timestamptz '2026-10-01 00:00Z') AS t
          FROM generate_series(1, 2000000) g) s
  JOIN proto_org_cdf c ON s.u >= c.lo AND s.u < c.hi, proto_vocab_arr v;
-- rows whose uniform number fell at or above the last bound (rounding) were dropped by the join; count is reported
SELECT 'activity_events loaded: ' || count(*) FROM activity.activity_events;
-- rare words, 20 per chosen organization (no index exists yet, so this is a plain update)
UPDATE activity.activity_events e SET search_text = e.search_text || ' needle'
  FROM (SELECT organization_id, event_id, row_number() OVER (PARTITION BY organization_id ORDER BY md5(event_id::text)) AS rn FROM activity.activity_events
         WHERE organization_id IN ('0f000000-0000-7000-8000-000000000001', '0f000000-0000-7000-8000-000000000020')) r
 WHERE e.organization_id = r.organization_id AND e.event_id = r.event_id AND r.rn <= 20 AND e.search_text NOT LIKE '%needle';
UPDATE activity.activity_events e SET payload = payload || '{"repository":"repo-rare"}'
  FROM (SELECT organization_id, event_id, row_number() OVER (PARTITION BY organization_id ORDER BY md5(event_id::text) DESC) AS rn FROM activity.activity_events
         WHERE organization_id IN ('0f000000-0000-7000-8000-000000000001', '0f000000-0000-7000-8000-000000000020')) r
 WHERE e.organization_id = r.organization_id AND e.event_id = r.event_id AND r.rn <= 20;
-- 120,000 knowledge chunks and 384-dimensional embeddings (same skew; org 40 gets exactly 50)
INSERT INTO knowledge.embedding_models VALUES ('0e000000-0000-7000-8000-000000000384','perf-random','384d-v1',384,'cosine','local','active',now(),now(),NULL);
INSERT INTO knowledge.knowledge_chunks (id, organization_id, kind, source_kind, source_id, occurred_at, sensitivity, redaction_ruleset, chunk_no, chunk_hash, content, created_at)
SELECT uuidv7(), c.org, 'evidence', 'event', uuidv7(), now(), 'normal', 'r1', 0, sha256(convert_to(g::text, 'UTF8')),
       (SELECT string_agg(v.a[1 + floor(random() ^ 3 * 300)::int + 0 * k], ' ') FROM generate_series(1, 20) k WHERE g IS NOT NULL), now()
  FROM (SELECT g, random() * 0.9995 AS u FROM generate_series(1, 119950) g) s JOIN proto_org_cdf c ON s.u >= c.lo AND s.u < c.hi, proto_vocab_arr v;
INSERT INTO knowledge.knowledge_chunks (id, organization_id, kind, source_kind, source_id, occurred_at, sensitivity, redaction_ruleset, chunk_no, chunk_hash, content, created_at)
SELECT uuidv7(), '0f000000-0000-7000-8000-000000000040', 'evidence', 'event', uuidv7(), now(), 'normal', 'r1', 0, sha256(convert_to('t' || g, 'UTF8')),
       'tiny tenant chunk ' || g, now() FROM generate_series(1, 50) g;
INSERT INTO knowledge.knowledge_embeddings (id, organization_id, chunk_id, model_id, model_version, dimension, embedding, created_at)
SELECT uuidv7(), ch.organization_id, ch.id, '0e000000-0000-7000-8000-000000000384', '384d-v1', 384,
       (SELECT array_agg(random() - 0.5)::real[] FROM generate_series(1, 384) WHERE ch.id IS NOT NULL)::vector, now()
  FROM knowledge.knowledge_chunks ch;
-- the LIST-partitioned alternative (F2 option: partition by tenant): own partitions for the four big
-- organizations, one DEFAULT partition for the rest; same rows, same RLS (enabled, forced, same policy form)
SET ROLE optermix_owner;
CREATE TABLE knowledge.embeddings_by_org (id uuid NOT NULL, organization_id uuid NOT NULL, chunk_id uuid NOT NULL, model_id uuid NOT NULL,
  embedding vector NOT NULL, PRIMARY KEY (organization_id, id)) PARTITION BY LIST (organization_id);
CREATE TABLE knowledge.embeddings_by_org_01 PARTITION OF knowledge.embeddings_by_org FOR VALUES IN ('0f000000-0000-7000-8000-000000000001');
CREATE TABLE knowledge.embeddings_by_org_02 PARTITION OF knowledge.embeddings_by_org FOR VALUES IN ('0f000000-0000-7000-8000-000000000002');
CREATE TABLE knowledge.embeddings_by_org_03 PARTITION OF knowledge.embeddings_by_org FOR VALUES IN ('0f000000-0000-7000-8000-000000000003');
CREATE TABLE knowledge.embeddings_by_org_04 PARTITION OF knowledge.embeddings_by_org FOR VALUES IN ('0f000000-0000-7000-8000-000000000004');
CREATE TABLE knowledge.embeddings_by_org_rest PARTITION OF knowledge.embeddings_by_org DEFAULT;
RESET ROLE;
INSERT INTO knowledge.embeddings_by_org SELECT id, organization_id, chunk_id, model_id, embedding FROM knowledge.knowledge_embeddings;
DO $$ DECLARE t text; BEGIN
  FOR t IN SELECT c.oid::regclass::text FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname = 'knowledge' AND c.relname LIKE 'embeddings_by_org%' AND c.relkind IN ('r','p') LOOP
    EXECUTE format('ALTER TABLE %s ENABLE ROW LEVEL SECURITY, FORCE ROW LEVEL SECURITY', t);
  END LOOP; END $$;
CREATE POLICY t_select ON knowledge.embeddings_by_org FOR SELECT TO optermix_app USING (organization_id = (SELECT optermix.read_org('knowledge')));
GRANT SELECT ON knowledge.embeddings_by_org TO optermix_app;
-- a second application-like role whose policies use the stage F form (function per row, no InitPlan), to measure the difference
CREATE ROLE optermix_app_rowfn LOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE;
GRANT USAGE ON SCHEMA activity, knowledge, identity, optermix, proto, public TO optermix_app_rowfn;
GRANT SELECT ON activity.activity_events, knowledge.knowledge_chunks, knowledge.knowledge_embeddings TO optermix_app_rowfn;
CREATE POLICY rowfn ON activity.activity_events FOR SELECT TO optermix_app_rowfn USING (organization_id = optermix.read_org('activity'));
CREATE POLICY rowfn ON knowledge.knowledge_chunks FOR SELECT TO optermix_app_rowfn USING (organization_id = optermix.read_org('knowledge'));
CREATE POLICY rowfn ON knowledge.knowledge_embeddings FOR SELECT TO optermix_app_rowfn USING (organization_id = optermix.read_org('knowledge'));
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA proto TO optermix_app_rowfn;
DROP TABLE proto_orgs, proto_org_cdf, proto_vocab, proto_vocab_arr;
