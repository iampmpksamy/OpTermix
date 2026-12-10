-- Per-database setup: extension, the seven schemas of decision S1 plus the helper schema `optermix`.
-- Run as `postgres` in the target database.
CREATE EXTENSION IF NOT EXISTS vector;            -- superuser only (section 7.1)
REVOKE ALL ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO optermix_owner, optermix_app, optermix_worker, optermix_migrator;  -- the vector type lives in public
DO $$ DECLARE s text; BEGIN
  FOREACH s IN ARRAY ARRAY['identity','infrastructure','synchronization','activity','orchestration','knowledge','platform','optermix'] LOOP
    EXECUTE format('CREATE SCHEMA %I AUTHORIZATION optermix_owner', s);
    EXECUTE format('GRANT USAGE ON SCHEMA %I TO optermix_app, optermix_worker, optermix_migrator', s);
  END LOOP; END $$;
-- Tenant context helpers (section 7.3). nullif(): after a transaction that used
-- set_config(..., true) ends, current_setting(..., true) returns '' (not NULL) in the same session;
-- ''::uuid would raise an error instead of returning no row.
SET ROLE optermix_owner;
CREATE FUNCTION optermix.current_org() RETURNS uuid LANGUAGE sql STABLE SET search_path = pg_catalog
  AS $$ SELECT nullif(current_setting('optermix.org_id', true), '')::uuid $$;
CREATE FUNCTION optermix.current_user_id() RETURNS uuid LANGUAGE sql STABLE SET search_path = pg_catalog
  AS $$ SELECT nullif(current_setting('optermix.user_id', true), '')::uuid $$;
CREATE FUNCTION optermix.client_visible(cid uuid) RETURNS boolean LANGUAGE sql STABLE SET search_path = pg_catalog
  AS $$ SELECT cid IS NULL
        OR coalesce(current_setting('optermix.client_ids', true), '') = '*'
        OR cid = ANY (string_to_array(nullif(current_setting('optermix.client_ids', true), ''), ',')::uuid[]) $$;
RESET ROLE;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA optermix TO optermix_app, optermix_worker;
