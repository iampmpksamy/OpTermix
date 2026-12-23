-- OpTermix central database, migration 0009 (M13-S4, #109): what the one import from SQLite needs.
-- Runs in one transaction as optermix_migrator (scripts/m13/pg-migrate.sh). Never edit a migration that was released.
SET ROLE optermix_owner;
GRANT CREATE ON SCHEMA optermix TO optermix_ctx, optermix_retention;      -- only while these functions are made
GRANT INSERT ON activity.audit_chain_heads TO optermix_retention;
RESET ROLE;
SET ROLE optermix_ctx;
-- As 0006, with one exception: the import may bring its own chain fields. Updating the head for every row makes one
-- transaction with many rows quadratic (40,000 rows took 75 s). adopt_imported_audit() then checks all of it.
CREATE OR REPLACE FUNCTION optermix.audit_chain_trg() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE c uuid := coalesce(NEW.organization_id, '00000000-0000-0000-0000-000000000000'); h record; BEGIN
  IF NEW.organization_id = '00000000-0000-0000-0000-000000000000' THEN RAISE EXCEPTION 'E_BAD_ORGANIZATION' USING ERRCODE = '22023'; END IF;
  IF session_user = 'optermix_migrator' AND NEW.event_type = 'legacy.audit' AND NEW.row_hash IS NOT NULL THEN RETURN NEW; END IF;
  -- The Hub cannot date an event back into a month that is closed. The import and the administrator can.
  IF session_user IN ('optermix_app', 'optermix_worker') AND abs(extract(epoch FROM clock_timestamp() - NEW.received_at)) > 300 THEN
    RAISE EXCEPTION 'E_RECEIVED_AT_NOT_NOW' USING ERRCODE = '22023'; END IF;
  INSERT INTO activity.audit_chain_heads (chain_id) VALUES (c) ON CONFLICT DO NOTHING;
  SELECT last_seq, last_hash INTO STRICT h FROM activity.audit_chain_heads WHERE chain_id = c FOR UPDATE;
  NEW.chain_seq := h.last_seq + 1; NEW.prev_hash := h.last_hash; NEW.row_hash := optermix.audit_hash(h.last_hash, NEW);
  UPDATE activity.audit_chain_heads SET last_seq = NEW.chain_seq, last_hash = NEW.row_hash WHERE chain_id = c;
  RETURN NEW;
END $$;
RESET ROLE;
SET ROLE optermix_retention;
-- Makes the heads of the imported chains, once, on a database that has none, and verifies every row.
CREATE FUNCTION optermix.adopt_imported_audit() RETURNS int LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE r record; p text; n int := 0; BEGIN
  IF EXISTS (SELECT 1 FROM activity.audit_chain_heads) THEN RAISE EXCEPTION 'E_CHAIN_EXISTS' USING ERRCODE = '42501'; END IF;
  FOR r IN SELECT DISTINCT ON (e.organization_id) coalesce(e.organization_id, '00000000-0000-0000-0000-000000000000') AS chain, e.chain_seq, e.row_hash
             FROM activity.security_audit_events e ORDER BY e.organization_id, e.chain_seq DESC LOOP
    INSERT INTO activity.audit_chain_heads (chain_id, last_seq, last_hash) VALUES (r.chain, r.chain_seq, r.row_hash);
    p := optermix.audit_chain_problem(r.chain);
    IF p IS NOT NULL THEN RAISE EXCEPTION 'E_AUDIT_CHAIN: %', p; END IF;
    n := n + 1;
  END LOOP;
  RETURN n;
END $$;
REVOKE EXECUTE ON FUNCTION optermix.adopt_imported_audit() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION optermix.adopt_imported_audit() TO optermix_migrator;
RESET ROLE;
SET ROLE optermix_owner;
REVOKE CREATE ON SCHEMA optermix FROM optermix_ctx, optermix_retention;
RESET ROLE;
