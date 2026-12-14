-- Checks 11 and 12 setup (as `postgres`): delivery and claim logs WITHOUT unique keys, so a double
-- delivery or double claim would show up as two rows instead of being prevented by the log itself.
CREATE TABLE proto.delivery_log (outbox_id uuid NOT NULL, consumer text NOT NULL, at timestamptz NOT NULL DEFAULT clock_timestamp());
CREATE TABLE proto.claim_log (task_id uuid NOT NULL, consumer text NOT NULL, fencing_token bigint NOT NULL, at timestamptz NOT NULL DEFAULT clock_timestamp());
GRANT INSERT, SELECT ON proto.delivery_log, proto.claim_log TO optermix_worker;
-- Outbox consumer (POSTGRESQL-SCHEMA.md section 9): claim up to 5 ready rows with FOR UPDATE SKIP LOCKED,
-- "deliver" (here: write the log; a real worker calls the webhook OUTSIDE the transaction after
-- setting locked_until), mark delivered, COMMIT per batch. Runs as optermix_worker.
CREATE PROCEDURE proto.consume_outbox(consumer text) LANGUAGE plpgsql AS $$
DECLARE n int; BEGIN
  LOOP
    WITH next AS (SELECT id FROM synchronization.event_outbox WHERE delivered_at IS NULL AND available_at <= now()
                  ORDER BY available_at FOR UPDATE SKIP LOCKED LIMIT 5),
         upd AS (UPDATE synchronization.event_outbox o SET attempts = attempts + 1, delivered_at = clock_timestamp()
                 FROM next WHERE o.id = next.id RETURNING o.id)
    INSERT INTO proto.delivery_log (outbox_id, consumer) SELECT id, consumer FROM upd;
    GET DIAGNOSTICS n = ROW_COUNT;
    COMMIT;
    EXIT WHEN n = 0;
    PERFORM pg_sleep(0.001);
  END LOOP; END $$;
-- Task consumer (ORCHESTRATION-PLANE lease + fencing): claim ONE queued task of the tenant in context,
-- raise the fencing token, write an attempt row, COMMIT; repeat until none is left.
CREATE PROCEDURE proto.consume_tasks(consumer text, org uuid) LANGUAGE plpgsql AS $$
DECLARE t record; BEGIN
  LOOP
    PERFORM set_config('optermix.org_id', org::text, true), set_config('optermix.client_ids', '*', true);
    WITH next AS (SELECT id FROM orchestration.tasks WHERE state = 'QUEUED' AND available_at <= now()
                  ORDER BY priority DESC, available_at FOR UPDATE SKIP LOCKED LIMIT 1)
    UPDATE orchestration.tasks k SET state = 'ASSIGNED', lease_owner = consumer, lease_expires_at = now() + interval '60 seconds',
           fencing_token = fencing_token + 1, attempt_count = attempt_count + 1, updated_at = clock_timestamp(), rev = rev + 1
      FROM next WHERE k.id = next.id RETURNING k.id, k.organization_id, k.fencing_token, k.attempt_count INTO t;
    IF t.id IS NULL THEN COMMIT; EXIT; END IF;
    INSERT INTO orchestration.task_attempts (id, organization_id, task_id, attempt_no, fencing_token, started_at)
    VALUES (uuidv7(), t.organization_id, t.id, t.attempt_count, t.fencing_token, clock_timestamp());
    INSERT INTO proto.claim_log (task_id, consumer, fencing_token) VALUES (t.id, consumer, t.fencing_token);
    COMMIT;
    t := NULL;
  END LOOP; END $$;
GRANT EXECUTE ON PROCEDURE proto.consume_outbox, proto.consume_tasks TO optermix_worker;
