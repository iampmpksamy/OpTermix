-- Check 7: event de-duplication by event_id and by (source_stream, source_epoch, source_seq).
\pset footer off
\echo '-- 7.1 the triple cannot be UNIQUE on the partitioned table itself (as the owner)'
SET ROLE optermix_owner;
SELECT proto.try('UNIQUE (source_stream, source_epoch, source_seq) on activity_events', $$CREATE UNIQUE INDEX ae_source_unique ON activity.activity_events (source_stream, source_epoch, source_seq)$$);
SELECT proto.try('same, with the partition key received_at added', $$CREATE UNIQUE INDEX ae_source_unique2 ON activity.activity_events (source_stream, source_epoch, source_seq, received_at)$$);
DROP INDEX IF EXISTS activity.ae_source_unique2;
RESET ROLE;
\c - optermix_app
\echo '-- 7.2 org A, stream mc-a1, epoch 1111222233334444'
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL;
SELECT 'batch 1, seq 1-100, new ids:            ' || proto.ingest(proto.batch('mc-a1', '1111222233334444', 1, 100, 'x'))::text; COMMIT;
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL;
SELECT 'batch 2, exact retry of batch 1:        ' || proto.ingest(proto.batch('mc-a1', '1111222233334444', 1, 100, 'x'))::text; COMMIT;
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL;
SELECT 'batch 3, seq 51-150 with NEW event ids:  ' || proto.ingest(proto.batch('mc-a1', '1111222233334444', 51, 100, 'y'))::text; COMMIT;
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL;
SELECT 'batch 4, new epoch, seq 1-10:           ' || proto.ingest(proto.batch('mc-a1', '5555666677778888', 1, 10, 'z'))::text;
SELECT 'events stored for stream mc-a1: ' || count(*) || ' (distinct triples ' || count(DISTINCT (source_epoch, source_seq)) || ')' FROM activity.activity_events WHERE source_stream = 'mc-a1';
SELECT 'receipts: ' || count(*) FROM activity.event_receipts WHERE source_stream = 'mc-a1';
SELECT 'high water: ' || string_agg(source_epoch || '=' || high_water_seq, ', ' ORDER BY source_epoch) FROM activity.source_streams WHERE source_stream = 'mc-a1';
COMMIT;
\echo '-- 7.3 cross-tenant collision: org B uses a stream name that org A already used (same epoch, same seq)'
BEGIN; SELECT proto.ctx('0b000000-0000-7000-8000-00000000000b', '00000000-0000-7000-8000-0000000b0001') IS NOT NULL;
SELECT 'org B, stream mc-a1 seq 1-5, fresh ids: ' || proto.ingest(proto.batch('mc-a1', '1111222233334444', 1, 5, 'orgb'))::text; COMMIT;
