#!/usr/bin/env bash
# M13-S6 (#111, Q8): size and query time of one month of activity events, from generated rows, to propose the hot and
# warm boundaries for the review before M18. Usage: measure-partitions.sh [events, default 300000]
set -euo pipefail
cd "$(dirname "$0")/../.."
n=${1:-300000}
source scripts/m13/pg-test-db.sh
scripts/m13/pg-migrate.sh "${sql[@]}" >/dev/null
q() { "${sql[@]}" -XAtq -v ON_ERROR_STOP=1 "$@"; }
q -v n="$n" <<'SQL'
\set A '0a000000-0000-7000-8000-00000000000a'
\set U '00000000-0000-7000-8000-0000000a0001'
INSERT INTO identity.organizations (id, name, slug, created_at, updated_at) VALUES (:'A', 'A', 'a', now(), now());
INSERT INTO identity.users (id, username, status, created_at, updated_at) VALUES (:'U', 'u', 'active', now(), now());
INSERT INTO identity.memberships (id, organization_id, user_id, role_code, status, created_at) VALUES (uuidv7(), :'A', :'U', 'owner', 'active', now());
-- a finished command, 40 to 200 characters, as the event schema describes it
INSERT INTO activity.activity_events (event_id, received_at, occurred_at, clock_quality, schema_version, event_type, organization_id, execution_machine_id, actor_user_id,
  attribution, source_stream, source_epoch, source_seq, capture_method, status, redaction_applied, payload, search_text, batch_id)
SELECT uuidv7(), t, t, 'ok', 1, 'command.completed', :'A', md5('m' || g % 10)::uuid, :'U', '{"actor":"session","device":"link"}', 's' || g % 10, 'e1', g, 'shell_hook', 'ok', true,
  jsonb_build_object('command', c, 'cwd', '/srv/project-' || g % 40, 'exit_code', (g % 17 = 0)::int, 'duration_ms', g % 90000, 'repository', 'repo-' || g % 40), c, md5((g / 100)::text)::uuid
FROM generate_series(1, :n) g, LATERAL (SELECT date_trunc('month', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC' + (g * (2419200.0 / :n)) * interval '1 second' AS t,
  'cargo test --package p' || g % 300 || ' ' || left(md5(g::text) || md5((g * 7)::text) || md5((g * 13)::text) || md5((g * 17)::text) || md5((g * 19)::text), 20 + g % 150) AS c) x;
VACUUM ANALYZE activity.activity_events;
SQL
part=activity.activity_events_$(date -u +%Y%m)
read -r heap idx < <(q -F' ' -c "SELECT pg_table_size('$part'), pg_indexes_size('$part')")
raw=$(docker exec "$c" psql -U postgres -d optermix -XAtq -c "COPY $part TO STDOUT" | wc -c)
zst=$(docker exec "$c" psql -U postgres -d optermix -XAtq -c "COPY $part TO STDOUT" | zstd -q -10 -c | wc -c)
echo "events $n; bytes per event: table $((heap / n)), indexes $((idx / n)), exported $((raw / n)), exported and compressed (zstd -10) $((zst / n))"
q <<'SQL'
SET SESSION AUTHORIZATION optermix_app;
\timing on
BEGIN;
SELECT set_config('optermix.org_id', '0a000000-0000-7000-8000-00000000000a', true) \g /dev/null
SELECT set_config('optermix.user_id', '00000000-0000-7000-8000-0000000a0001', true) \g /dev/null
\echo latest 100 events
SELECT * FROM activity.activity_events ORDER BY occurred_at DESC LIMIT 100 \g /dev/null
\echo one machine, one day
SELECT count(*) FROM activity.activity_events WHERE execution_machine_id = md5('m3')::uuid AND occurred_at >= date_trunc('month', now()) + interval '5 days' AND occurred_at < date_trunc('month', now()) + interval '6 days';
\echo word search over the month
SELECT count(*) FROM activity.activity_events WHERE search_tsv @@ to_tsquery('simple', 'p77');
COMMIT;
SQL
