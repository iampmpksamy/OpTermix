-- F3: event ingestion in the shape of POSTGRESQL-SCHEMA.md section 9, revised. SECURITY INVOKER: runs as the
-- caller (optermix_app) under RLS. The tenant comes from the checked context (write_org), the receive time from
-- the Hub clock, and the emitter is the machine the Hub authenticated (a parameter the Hub fills, never the event).
SET ROLE optermix_owner;
CREATE FUNCTION activity.ingest_batch(emitter uuid, batch jsonb, OUT inserted int, OUT duplicates int) LANGUAGE plpgsql
  SET search_path = pg_catalog AS $$
DECLARE e jsonb; rid uuid; bid uuid := uuidv7(); rcv timestamptz := clock_timestamp(); org uuid := optermix.write_org();
        bound uuid; st text; ep text; sq bigint;
BEGIN
  IF org IS NULL THEN RAISE EXCEPTION 'E_NO_TENANT_CONTEXT' USING ERRCODE = '42501'; END IF;
  inserted := 0; duplicates := 0;
  -- Bind and LOCK every stream of the batch first, in sorted order, before any receipt is written. The first run of
  -- round 2 deadlocked (40P01) when one session held a receipt and waited for the stream row while another held the
  -- stream row and waited for that receipt; taking the stream locks first removes that cycle.
  FOR st, ep IN SELECT DISTINCT x.value#>>'{source,stream}', x.value#>>'{source,epoch}' FROM jsonb_array_elements(batch) x ORDER BY 1, 2 LOOP
    INSERT INTO activity.source_streams (organization_id, source_stream, source_epoch, machine_id, high_water_seq, last_seen_at)
    VALUES (org, st, ep, emitter, 0, rcv) ON CONFLICT DO NOTHING;
    SELECT s.machine_id INTO bound FROM activity.source_streams s WHERE s.organization_id = org AND s.source_stream = st AND s.source_epoch = ep FOR UPDATE;
    IF bound IS DISTINCT FROM emitter THEN RAISE EXCEPTION 'E_STREAM_NOT_BOUND: stream % belongs to another emitter', st USING ERRCODE = '42501'; END IF;
  END LOOP;
  -- canonical order (stream, epoch, seq): two batches that overlap take their row locks in the same order,
  -- so concurrent ingestion waits instead of deadlocking (round 2 of scripts/t-f3-concurrent.sh)
  FOR e IN SELECT x.value FROM jsonb_array_elements(batch) x
           ORDER BY x.value#>>'{source,stream}', x.value#>>'{source,epoch}', (x.value#>>'{source,seq}')::bigint LOOP
    st := e#>>'{source,stream}'; ep := e#>>'{source,epoch}'; sq := (e#>>'{source,seq}')::bigint;
    rid := NULL;
    INSERT INTO activity.event_receipts (organization_id, event_id, received_at, batch_id, source_stream, source_epoch, source_seq)
    VALUES (org, (e->>'event_id')::uuid, rcv, bid, st, ep, sq)
    ON CONFLICT DO NOTHING RETURNING event_id INTO rid;
    IF rid IS NULL THEN duplicates := duplicates + 1; CONTINUE; END IF;
    INSERT INTO activity.activity_events (event_id, received_at, occurred_at, clock_quality, clock_skew_ms, schema_version, event_type,
      organization_id, execution_machine_id, attribution, source_stream, source_epoch, source_seq, capture_method, status, redaction_applied,
      payload, search_text, batch_id)
    VALUES (rid, rcv, coalesce((e->>'occurred_at_utc')::timestamptz, rcv), 'ok', 0, 1, coalesce(e->>'event_type', 'command.completed'), org, emitter,
      '{"actor":null,"device":null}', st, ep, sq, 'shell_hook', 'ok', true, coalesce(e->'payload', '{}'), e->>'search_text', bid);
    UPDATE activity.source_streams s SET high_water_seq = greatest(s.high_water_seq, sq), last_seen_at = rcv
     WHERE s.organization_id = org AND s.source_stream = st AND s.source_epoch = ep;
    inserted := inserted + 1;
  END LOOP;
END $$;
RESET ROLE;
GRANT EXECUTE ON FUNCTION activity.ingest_batch(uuid, jsonb) TO optermix_app;
