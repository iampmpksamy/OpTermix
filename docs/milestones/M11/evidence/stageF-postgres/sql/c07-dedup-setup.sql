-- Check 7 setup: an ingestion function in the shape of POSTGRESQL-SCHEMA.md section 9 ("event_receipts
-- ON CONFLICT DO NOTHING, then activity_events"). SECURITY INVOKER: runs as optermix_app under RLS.
-- The Hub sets received_at (its clock) and the tenant (never from the event), EVENT-SCHEMA.md section 3.
CREATE FUNCTION proto.ingest(batch jsonb, OUT inserted int, OUT duplicates int) LANGUAGE plpgsql AS $$
DECLARE e jsonb; rid uuid; bid uuid := uuidv7(); rcv timestamptz := clock_timestamp(); occ timestamptz; skew bigint;
BEGIN
  inserted := 0; duplicates := 0;
  FOR e IN SELECT * FROM jsonb_array_elements(batch) LOOP
    INSERT INTO activity.event_receipts (event_id, organization_id, received_at, batch_id, source_stream, source_epoch, source_seq)
    VALUES ((e->>'event_id')::uuid, optermix.current_org(), rcv, bid, e#>>'{source,stream}', e#>>'{source,epoch}', (e#>>'{source,seq}')::bigint)
    ON CONFLICT DO NOTHING RETURNING event_id INTO rid;
    IF rid IS NULL THEN duplicates := duplicates + 1; CONTINUE; END IF;
    occ := (e->>'occurred_at_utc')::timestamptz;
    skew := (extract(epoch FROM ((e->>'sent_at_utc')::timestamptz - rcv)) * 1000)::bigint;
    INSERT INTO activity.activity_events (event_id, received_at, occurred_at, clock_quality, clock_skew_ms, schema_version, event_type,
      organization_id, attribution, source_stream, source_epoch, source_seq, capture_method, status, redaction_applied, payload, search_text, batch_id)
    -- PROTO: clock_skew_ms is int in the design (max 24.8 days); a larger skew is clamped here (check 8)
    VALUES (rid, rcv, occ, CASE WHEN abs(skew) > 2000 THEN 'skewed' ELSE 'ok' END, greatest(least(skew, 2147483647), -2147483648)::int, 1, e->>'event_type', optermix.current_org(),
      '{"actor":null,"device":null}', e#>>'{source,stream}', e#>>'{source,epoch}', (e#>>'{source,seq}')::bigint, 'shell_hook', 'ok', true,
      coalesce(e->'payload', '{}'), e->>'search_text', bid);
    INSERT INTO activity.source_streams AS s (source_stream, source_epoch, organization_id, high_water_seq, last_seen_at)
    VALUES (e#>>'{source,stream}', e#>>'{source,epoch}', optermix.current_org(), (e#>>'{source,seq}')::bigint, rcv)
    ON CONFLICT (source_stream, source_epoch) DO UPDATE SET high_water_seq = greatest(s.high_water_seq, excluded.high_water_seq), last_seen_at = excluded.last_seen_at;
    inserted := inserted + 1;
  END LOOP;
END $$;
GRANT EXECUTE ON FUNCTION proto.ingest TO optermix_app;
-- A batch generator: n events of one stream, seq from s0, fresh or deterministic event ids.
CREATE FUNCTION proto.batch(stream text, epoch text, s0 int, n int, id_salt text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT jsonb_agg(jsonb_build_object('event_id', md5(id_salt || stream || epoch || g)::uuid, 'event_type', 'command.completed',
         'occurred_at_utc', to_char(now() at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'), 'sent_at_utc', to_char(now() at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'),
         'source', jsonb_build_object('stream', stream, 'epoch', epoch, 'seq', g), 'payload', jsonb_build_object('exit_code', 0), 'search_text', 'dedup test ' || g) ORDER BY g)
    FROM generate_series(s0, s0 + n - 1) g $$;
GRANT EXECUTE ON FUNCTION proto.batch TO optermix_app;
