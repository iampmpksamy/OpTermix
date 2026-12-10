-- Transform functions of MIGRATION-PLAN.md section 3 ("General transforms"), in schema import_stage.
-- Created by optermix_migrator inside the import transaction; dropped with import_stage afterwards.
-- FINAL (F4): id(x) no longer refuses ids above 128 bits. It is the product function optermix.wire_to_uuid
-- (01-database.sql): 16 bytes for a first body character 0-7, a deterministic UUID v8 otherwise; the wire id is
-- kept in legacy_id. Ids that are not prefix + 26 Crockford characters still stop the import (E_BAD_ID).
CREATE FUNCTION import_stage.id_uuid(p text, prefix text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN p IS NULL THEN NULL ELSE optermix.wire_to_uuid(p, prefix) END $$;
-- the inverse used by the validator: the legacy id stored on the referenced row, else encode_id of the 16 bytes
CREATE FUNCTION import_stage.uuid_id(u uuid, prefix text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN u IS NULL THEN NULL ELSE optermix.uuid_to_wire(u, prefix, (SELECT l FROM (
      SELECT legacy_id AS l FROM identity.devices WHERE id = u AND prefix = 'dv_'
      UNION ALL SELECT legacy_id FROM infrastructure.machines WHERE id = u AND prefix = 'mc_'
      UNION ALL SELECT legacy_id FROM identity.pairing_windows WHERE id = u AND prefix = 'pw_'
      UNION ALL SELECT legacy_id FROM identity.pairing_requests WHERE id = u AND prefix = 'pr_'
      UNION ALL SELECT legacy_id FROM infrastructure.machine_sightings WHERE id = u AND prefix = 'sg_'
      UNION ALL SELECT hub_legacy_id FROM platform.hub_instance WHERE hub_id = u AND prefix = 'hb_') s LIMIT 1)) END $$;
CREATE FUNCTION import_stage.ms(x text) RETURNS timestamptz LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN x IS NULL OR x::bigint = 0 THEN NULL ELSE to_timestamp(x::bigint / 1000.0) END $$;
CREATE FUNCTION import_stage.s(x text) RETURNS timestamptz LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN x IS NULL OR x::bigint = 0 THEN NULL ELSE to_timestamp(x::bigint) END $$;
CREATE FUNCTION import_stage.ip(x text) RETURNS inet LANGUAGE plpgsql IMMUTABLE AS $$
BEGIN
  IF x IS NULL OR x = '' THEN RETURN NULL; END IF;
  RETURN x::inet;
EXCEPTION WHEN others THEN RETURN NULL;      -- unparseable becomes NULL and is counted by the validator
END $$;
CREATE FUNCTION import_stage.j(x text) RETURNS jsonb LANGUAGE plpgsql IMMUTABLE AS $$
BEGIN RETURN x::jsonb; EXCEPTION WHEN others THEN RAISE EXCEPTION 'E_BAD_JSON: %', left(x, 60); END $$;
CREATE FUNCTION import_stage.words(x text) RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT array(SELECT jsonb_array_elements_text(import_stage.j(x))) $$;
CREATE FUNCTION import_stage.fpr(k bytea) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  -- fpr(k) of ids.rs:248-251: first 8 bytes of SHA-256 as four uppercase hex groups
  SELECT upper(substr(h, 1, 4) || '-' || substr(h, 5, 4) || '-' || substr(h, 9, 4) || '-' || substr(h, 13, 4)) FROM (SELECT encode(sha256(k), 'hex') h) s $$;
