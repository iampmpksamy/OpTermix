-- M11 final validation: per-database setup. Run as `postgres` in the target database.
CREATE EXTENSION IF NOT EXISTS vector;            -- superuser only (POSTGRESQL-SCHEMA.md section 7.1)
CREATE EXTENSION IF NOT EXISTS btree_gin;         -- F2: tenant-leading GIN index (organization_id, tsvector)
CREATE EXTENSION IF NOT EXISTS pg_trgm;           -- F2: trigram comparison
REVOKE ALL ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO optermix_owner, optermix_app, optermix_worker, optermix_migrator, optermix_ctx, optermix_search;
DO $$ DECLARE s text; BEGIN
  FOREACH s IN ARRAY ARRAY['identity','infrastructure','synchronization','activity','orchestration','knowledge','platform','optermix'] LOOP
    EXECUTE format('CREATE SCHEMA %I AUTHORIZATION optermix_owner', s);
    EXECUTE format('GRANT USAGE ON SCHEMA %I TO optermix_app, optermix_worker, optermix_migrator, optermix_ctx, optermix_search', s);
  END LOOP; END $$;

SET ROLE optermix_owner;
-- Raw request settings, set by the Hub per transaction with set_config(..., true). NOT trusted on their
-- own (F5): every policy goes through optermix.read_org() / write_org() below, which check membership.
-- nullif(): after a context transaction ends, current_setting(..., true) returns '' on a pooled connection.
CREATE FUNCTION optermix.setting_org() RETURNS uuid LANGUAGE sql STABLE SET search_path = pg_catalog
  AS $$ SELECT nullif(current_setting('optermix.org_id', true), '')::uuid $$;
CREATE FUNCTION optermix.setting_user() RETURNS uuid LANGUAGE sql STABLE SET search_path = pg_catalog
  AS $$ SELECT nullif(current_setting('optermix.user_id', true), '')::uuid $$;

-- F4: lossless mapping of Hub wire ids (<prefix> + 26 Crockford characters) to uuid.
--   * first body character 0-7 (what encode_id writes): the 16 bytes themselves, as before (no lookup);
--   * first body character 8-z (accepted by is_id, 130 bits): a deterministic UUID version 8 made from
--     SHA-256("optermix-legacy-id-v1|" || wire id); the wire id itself is kept in a legacy_id column
--     with a unique index and a CHECK that it maps to the row's id. Nothing is refused or regenerated.
--   * anything that is not prefix + 26 Crockford characters is not a valid id today either: E_BAD_ID.
CREATE FUNCTION optermix.wire_to_uuid(p text, prefix text) RETURNS uuid LANGUAGE plpgsql IMMUTABLE STRICT
  SET search_path = pg_catalog AS $$
DECLARE b varbit := B''; v int; i int; h text := ''; d bytea;
BEGIN
  IF left(p, length(prefix)) <> prefix OR length(p) <> length(prefix) + 26 THEN RAISE EXCEPTION 'E_BAD_ID: % (kind %)', p, prefix; END IF;
  FOR i IN 1..26 LOOP
    v := strpos('0123456789abcdefghjkmnpqrstvwxyz', substr(p, length(prefix) + i, 1)) - 1;
    IF v < 0 THEN RAISE EXCEPTION 'E_BAD_ID: % (character %)', p, i; END IF;
    b := b || v::bit(5);
  END LOOP;
  IF substring(b FROM 1 FOR 2) = B'00' THEN
    FOR i IN 0..31 LOOP h := h || to_hex(substring(b FROM 3 + i * 4 FOR 4)::bit(4)::int); END LOOP;
    RETURN h::uuid;
  END IF;
  d := substring(sha256(convert_to('optermix-legacy-id-v1|' || p, 'UTF8')) FROM 1 FOR 16);
  d := set_byte(d, 6, (get_byte(d, 6) & 15) | 128);      -- version 8 (RFC 9562 section 5.8)
  d := set_byte(d, 8, (get_byte(d, 8) & 63) | 128);      -- variant 10
  RETURN encode(d, 'hex')::uuid;
END $$;
-- The inverse: the stored legacy id when there is one (checked), otherwise encode_id of the 16 bytes.
CREATE FUNCTION optermix.uuid_to_wire(u uuid, prefix text, legacy text) RETURNS text LANGUAGE plpgsql IMMUTABLE
  SET search_path = pg_catalog AS $$
DECLARE b varbit; i int; s text := ''; hx text;
BEGIN
  IF u IS NULL THEN RETURN NULL; END IF;
  IF legacy IS NOT NULL THEN
    IF optermix.wire_to_uuid(legacy, prefix) <> u THEN RAISE EXCEPTION 'E_LEGACY_MISMATCH: % does not map to %', legacy, u; END IF;
    RETURN legacy;
  END IF;
  hx := replace(u::text, '-', ''); b := B'00';
  FOR i IN 1..32 LOOP b := b || ('x' || substr(hx, i, 1))::bit(4); END LOOP;
  FOR i IN 0..25 LOOP s := s || substr('0123456789abcdefghjkmnpqrstvwxyz', substring(b FROM 1 + i * 5 FOR 5)::bit(5)::int + 1, 1); END LOOP;
  RETURN prefix || s;
END $$;
CREATE FUNCTION optermix.is_legacy_overflow(p text) RETURNS boolean LANGUAGE sql IMMUTABLE STRICT SET search_path = pg_catalog
  AS $$ SELECT substr(p, strpos(p, '_') + 1, 1) NOT IN ('0','1','2','3','4','5','6','7') $$;
RESET ROLE;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA optermix TO optermix_app, optermix_worker, optermix_migrator, optermix_ctx, optermix_search;
