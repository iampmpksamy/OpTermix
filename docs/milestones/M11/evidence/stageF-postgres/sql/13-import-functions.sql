-- Transform functions of MIGRATION-PLAN.md section 3 ("General transforms"), in schema import_stage.
-- Created by optermix_migrator inside the import transaction; dropped with import_stage afterwards.
CREATE FUNCTION import_stage.id_uuid(p text, prefix text) RETURNS uuid LANGUAGE plpgsql IMMUTABLE AS $$
-- id(x): <prefix><26 Crockford> -> the uuid of its 16 bytes. Refuses anything else with a named error.
DECLARE b varbit := B''; v int; i int; h text := '';
BEGIN
  IF p IS NULL THEN RETURN NULL; END IF;
  IF left(p, length(prefix)) <> prefix OR length(p) <> length(prefix) + 26 THEN RAISE EXCEPTION 'E_BAD_ID: % (kind %)', p, prefix; END IF;
  FOR i IN 1..26 LOOP
    v := strpos('0123456789abcdefghjkmnpqrstvwxyz', substr(p, length(prefix) + i, 1)) - 1;
    IF v < 0 THEN RAISE EXCEPTION 'E_BAD_ID: % (character %)', p, i; END IF;
    b := b || v::bit(5);
  END LOOP;
  IF substring(b FROM 1 FOR 2) <> B'00' THEN RAISE EXCEPTION 'E_ID_OVERFLOW: % (more than 128 bits)', p; END IF;
  FOR i IN 0..31 LOOP h := h || to_hex(substring(b FROM 3 + i * 4 FOR 4)::bit(4)::int); END LOOP;
  RETURN h::uuid;
END $$;
CREATE FUNCTION import_stage.uuid_id(u uuid, prefix text) RETURNS text LANGUAGE plpgsql IMMUTABLE AS $$
-- the inverse (encode_id of protocol/rea-protocol/src/ids.rs:75-86): two zero bits, then 128 bits, 5 bits per symbol
DECLARE b varbit; i int; s text := ''; hx text;
BEGIN
  IF u IS NULL THEN RETURN NULL; END IF;
  hx := replace(u::text, '-', '');
  b := B'00';
  FOR i IN 1..32 LOOP b := b || ('x' || substr(hx, i, 1))::bit(4); END LOOP;
  FOR i IN 0..25 LOOP s := s || substr('0123456789abcdefghjkmnpqrstvwxyz', substring(b FROM 1 + i * 5 FOR 5)::bit(5)::int + 1, 1); END LOOP;
  RETURN prefix || s;
END $$;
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
