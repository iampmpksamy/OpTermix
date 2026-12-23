#!/usr/bin/env bash
# M13-S9 (#114, F2): a rare word and a rare JSON value in a large organization, through the policies alone and through the
# search functions. Fails if the row counts differ or a function is not 10 times faster for a rare value. Usage: measure-search.sh [events, default 1000000]
set -euo pipefail
cd "$(dirname "$0")/../.."
n=${1:-1000000}
source scripts/m13/pg-test-db.sh
scripts/m13/pg-migrate.sh "${sql[@]}" >/dev/null
"${sql[@]}" -XAtq -v ON_ERROR_STOP=1 -v n="$n" <<'SQL' | tee "$out"
\set A '0a000000-0000-7000-8000-00000000000a'
\set U '00000000-0000-7000-8000-0000000a0001'
INSERT INTO identity.organizations (id, name, slug, created_at, updated_at) VALUES (:'A', 'A', 'a', now(), now());
INSERT INTO identity.users (id, username, status, created_at, updated_at) VALUES (:'U', 'u', 'active', now(), now());
INSERT INTO identity.memberships (id, organization_id, user_id, role_code, status, created_at) VALUES (uuidv7(), :'A', :'U', 'owner', 'active', now());
INSERT INTO activity.activity_events (event_id, received_at, occurred_at, clock_quality, schema_version, event_type, organization_id, attribution, source_stream, source_epoch, source_seq,
  capture_method, status, redaction_applied, payload, search_text, batch_id)
SELECT uuidv7(), t, t, 'ok', 1, 'command.completed', :'A', '{}', 's', 'e1', g, 'shell_hook', 'ok', true,
  jsonb_build_object('exit_code', g % 3, 'repository', CASE WHEN g % (:n / 20) = 7 THEN 'rare' ELSE 'repo-' || g % 40 END),
  'cargo test p' || g % 300 || ' ' || md5(g::text) || CASE WHEN g % (:n / 20) = 7 THEN ' needle' ELSE '' END, uuidv7()
FROM generate_series(1, :n) g, LATERAL (SELECT date_trunc('month', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC' + (g * (2419200.0 / :n)) * interval '1 second' AS t) x;
VACUUM ANALYZE activity.activity_events;
CREATE SCHEMA proto; GRANT USAGE ON SCHEMA proto TO optermix_app;
CREATE FUNCTION proto.t(q text, OUT ms numeric, OUT n bigint) LANGUAGE plpgsql AS $$
DECLARE s timestamptz; a numeric[] := '{}'; BEGIN
  EXECUTE q INTO n;
  FOR i IN 1..5 LOOP s := clock_timestamp(); EXECUTE q INTO n; a := a || (extract(epoch FROM clock_timestamp() - s) * 1000)::numeric; END LOOP;
  SELECT round(percentile_cont(0.5) WITHIN GROUP (ORDER BY v)::numeric, 2) INTO ms FROM unnest(a) v; END $$;
SET SESSION AUTHORIZATION optermix_app;
SELECT set_config('optermix.org_id', :'A', false), set_config('optermix.user_id', :'U', false) \g /dev/null
WITH q(what, plain, fn) AS (VALUES
    ('rare word', 'search_tsv @@ to_tsquery(''simple'', ''needle'')', 'activity.search_events(''needle'', 200)'),
    ('common word', 'search_tsv @@ to_tsquery(''simple'', ''cargo'')', 'activity.search_events(''cargo'', 200)'),
    ('rare JSON value', 'payload @> ''{"repository": "rare"}''', 'activity.search_event_payload(''{"repository": "rare"}'', 200)'),
    ('JSON value of 1 in 40', 'payload @> ''{"repository": "repo-1"}''', 'activity.search_event_payload(''{"repository": "repo-1"}'', 200)'),
    ('JSON value of 1 in 3', 'payload @> ''{"exit_code": 1}''', 'activity.search_event_payload(''{"exit_code": 1}'', 200)')),
  r AS (SELECT what, p.ms AS p, p.n AS pn, f.ms AS f, f.n AS fn FROM q,
    proto.t('SELECT count(*) FROM (SELECT * FROM activity.activity_events WHERE ' || plain || ' ORDER BY occurred_at DESC LIMIT 200) x') p, proto.t('SELECT count(*) FROM ' || q.fn) f)
SELECT format('%s %s: policies alone %s ms (%s rows), search function %s ms (%s rows)', CASE WHEN pn = fn AND (what NOT LIKE 'rare%' OR f * 10 < p) THEN 'PASS' ELSE 'FAIL' END, what, p, pn, f, fn) FROM r;
SQL
[[ $(grep -c "^PASS" "$out") == 5 ]]
