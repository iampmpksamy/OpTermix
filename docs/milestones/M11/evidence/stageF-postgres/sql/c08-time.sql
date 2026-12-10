-- Check 8: timestamptz storage of occurred and received times with a skewed emitter clock.
-- Three emitters: clock 7 minutes ahead and writing a +05:30 offset; clock 6 years behind; clock 5 years ahead.
\pset footer off
\echo '-- 8.0 the design column clock_skew_ms is int: a skew of 6 years in milliseconds does not fit'
SELECT proto.try('clock_skew_ms = 6 years in ms into int', $$SELECT (extract(epoch FROM interval '6 years') * 1000)::bigint::int$$);
\c - optermix_app
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL AS ctx;
SELECT to_char(now() AT TIME ZONE 'Asia/Kolkata' + interval '7 minutes', 'YYYY-MM-DD"T"HH24:MI:SS.MS') || '+05:30' AS ahead_ist,
       to_char(now() AT TIME ZONE 'utc' + interval '7 minutes', 'YYYY-MM-DD"T"HH24:MI:SS.MS') || 'Z' AS ahead_utc \gset
SELECT proto.ingest(jsonb_build_array(
  jsonb_build_object('event_id', '11111111-0000-7000-8000-000000000001', 'event_type', 'command.completed', 'occurred_at_utc', :'ahead_ist', 'sent_at_utc', :'ahead_utc',
                     'source', jsonb_build_object('stream', 'skew-ahead', 'epoch', 'aaaa', 'seq', 1), 'payload', '{}'),
  jsonb_build_object('event_id', '11111111-0000-7000-8000-000000000002', 'event_type', 'command.completed', 'occurred_at_utc', '2020-03-01T08:00:00.250Z', 'sent_at_utc', '2020-03-01T08:00:01.000Z',
                     'source', jsonb_build_object('stream', 'skew-behind', 'epoch', 'bbbb', 'seq', 1), 'payload', '{}'),
  jsonb_build_object('event_id', '11111111-0000-7000-8000-000000000003', 'event_type', 'command.completed', 'occurred_at_utc', '2031-07-01T00:00:00.999Z', 'sent_at_utc', '2031-07-01T00:00:01.000Z',
                     'source', jsonb_build_object('stream', 'skew-future', 'epoch', 'cccc', 'seq', 1), 'payload', '{}')))::text AS ingest_result;
COMMIT;
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL AS ctx;
SELECT source_stream, occurred_at, received_at, clock_quality, clock_skew_ms, tableoid::regclass AS stored_in_partition,
       (extract(epoch FROM occurred_at) * 1000)::bigint AS occurred_unix_ms
  FROM activity.activity_events WHERE source_stream LIKE 'skew-%' ORDER BY source_stream;
SET LOCAL timezone = 'Asia/Kolkata';
SELECT 'session zone Asia/Kolkata: ' || string_agg(source_stream || ' occurred ' || occurred_at::text || ' = ' || (extract(epoch FROM occurred_at) * 1000)::bigint || ' ms', '; ' ORDER BY source_stream) FROM activity.activity_events WHERE source_stream LIKE 'skew-%';
SET LOCAL timezone = 'America/New_York';
SELECT 'session zone America/New_York: ' || string_agg(source_stream || ' occurred ' || occurred_at::text || ' = ' || (extract(epoch FROM occurred_at) * 1000)::bigint || ' ms', '; ' ORDER BY source_stream) FROM activity.activity_events WHERE source_stream LIKE 'skew-%';
COMMIT;
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL AS ctx;
\echo '-- the +05:30 input was stored as the same instant in UTC: occurred_at minus the emitter UTC string'
SELECT 'ahead emitter: occurred_at - its own UTC reading = ' || (occurred_at - (:'ahead_utc')::timestamptz)::text || ', occurred_at - received_at = ' || date_trunc('second', occurred_at - received_at)::text
  FROM (SELECT occurred_at, received_at FROM activity.activity_events WHERE event_id = '11111111-0000-7000-8000-000000000001') s;
\echo '-- ordering by occurred_at puts the 2020 and 2031 events far from their receive time; by received_at they are adjacent'
SELECT string_agg(source_stream, ' < ' ORDER BY occurred_at) AS by_occurred, string_agg(source_stream, ' < ' ORDER BY received_at, event_id) AS by_received FROM activity.activity_events WHERE source_stream LIKE 'skew-%';
COMMIT;
