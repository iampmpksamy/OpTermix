-- Check 11: transactional outbox. As optermix_app in org A.
\pset footer off
\c - optermix_app
\echo '-- 11.1 commit: event + outbox row in ONE transaction'
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL AS ctx;
WITH ev AS (
  INSERT INTO activity.activity_events (event_id, received_at, occurred_at, clock_quality, schema_version, event_type, organization_id, attribution,
    source_stream, source_epoch, source_seq, capture_method, status, redaction_applied, payload, batch_id)
  VALUES ('22222222-0000-7000-8000-000000000001', now(), now(), 'ok', 1, 'machine.grant.issued', optermix.current_org(), '{}', 'hub', 'h1', 1, 'hub_api', 'ok', true, '{"grant":"g1"}', uuidv7())
  RETURNING event_id, organization_id)
INSERT INTO synchronization.event_outbox (id, organization_id, destination, idempotency_key, payload, created_at, available_at)
SELECT uuidv7(), organization_id, 'push', 'evt:' || event_id, jsonb_build_object('event_id', event_id), now(), now() FROM ev;
COMMIT;
\echo '-- 11.2 rollback: neither row stays'
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL AS ctx;
INSERT INTO activity.activity_events (event_id, received_at, occurred_at, clock_quality, schema_version, event_type, organization_id, attribution,
  source_stream, source_epoch, source_seq, capture_method, status, redaction_applied, payload, batch_id)
VALUES ('22222222-0000-7000-8000-000000000002', now(), now(), 'ok', 1, 'machine.grant.issued', optermix.current_org(), '{}', 'hub', 'h1', 2, 'hub_api', 'ok', true, '{}', uuidv7());
INSERT INTO synchronization.event_outbox (id, organization_id, destination, idempotency_key, payload, created_at, available_at)
VALUES (uuidv7(), optermix.current_org(), 'push', 'evt:22222222-0000-7000-8000-000000000002', '{}', now(), now());
ROLLBACK;
\echo '-- 11.3 a failing outbox insert (duplicate idempotency key) aborts the event too'
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL AS ctx;
SELECT proto.try('event 3 + outbox row reusing key evt:...0001', $$WITH ev AS (INSERT INTO activity.activity_events (event_id, received_at, occurred_at, clock_quality, schema_version, event_type, organization_id, attribution,
    source_stream, source_epoch, source_seq, capture_method, status, redaction_applied, payload, batch_id)
  VALUES ('22222222-0000-7000-8000-000000000003', now(), now(), 'ok', 1, 'x', optermix.current_org(), '{}', 'hub', 'h1', 3, 'hub_api', 'ok', true, '{}', uuidv7()) RETURNING organization_id)
  INSERT INTO synchronization.event_outbox (id, organization_id, destination, idempotency_key, payload, created_at, available_at)
  SELECT uuidv7(), organization_id, 'push', 'evt:22222222-0000-7000-8000-000000000001', '{}', now(), now() FROM ev$$);
COMMIT;
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL AS ctx;
SELECT v.event_id, (SELECT count(*) FROM activity.activity_events a WHERE a.event_id = v.event_id) AS event_rows,
       (SELECT count(*) FROM synchronization.event_outbox o WHERE o.payload->>'event_id' = v.event_id::text) AS outbox_rows
  FROM (VALUES ('22222222-0000-7000-8000-000000000001'::uuid), ('22222222-0000-7000-8000-000000000002'), ('22222222-0000-7000-8000-000000000003')) v(event_id);
COMMIT;
\c - postgres
\echo '-- 11.4 load 600 more outbox rows over three orgs (fixture), then two workers drain concurrently'
INSERT INTO synchronization.event_outbox (id, organization_id, destination, idempotency_key, payload, created_at, available_at)
SELECT uuidv7(), (ARRAY['0a000000-0000-7000-8000-00000000000a','0b000000-0000-7000-8000-00000000000b','0c000000-0000-7000-8000-00000000000c']::uuid[])[1 + g % 3],
       'webhook', 'fx:' || g, jsonb_build_object('n', g), now(), now() - interval '1 second' FROM generate_series(1, 600) g;
