-- OpTermix (M13-S1 #106, M13-S2 #107): runs as the superuser when the cluster is created, in the database
-- optermix. An external server's administrator runs the same file. Only what needs a superuser is here: the
-- extensions, the roles and the empty schemas. Tables, policies and functions are in gateway/migrations.
-- No role gets a password here, so none can sign in over the network until the installer sets one.
CREATE EXTENSION IF NOT EXISTS vector;
CREATE EXTENSION IF NOT EXISTS btree_gin;
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- Roles belong to the server, not to one database: a second run, for another database (move-database.sh), keeps them.
DO $$ DECLARE r text[]; BEGIN
  FOREACH r SLICE 1 IN ARRAY ARRAY[
    ['optermix_owner', 'NOLOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE NOREPLICATION'],  -- owns every table
    ['optermix_migrator', 'LOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE NOREPLICATION'],  -- migrations and the SQLite import
    ['optermix_app', 'LOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE NOREPLICATION'],  -- the Hub
    ['optermix_worker', 'LOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE NOREPLICATION'],  -- the Hub's background jobs
    ['optermix_ctx', 'NOLOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE NOREPLICATION'],  -- owns the context functions only
    ['optermix_retention', 'NOLOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE NOREPLICATION'],  -- owns the audit check and the expiry functions
    ['optermix_search', 'NOLOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE NOREPLICATION'],  -- owns the search functions only
    ['optermix_backup', 'LOGIN REPLICATION NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE']  -- the backup job: copies the whole cluster, encrypted
  ] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r[1]) THEN EXECUTE format('CREATE ROLE %I ', r[1]) || r[2]; END IF;
  END LOOP; END $$;
-- The migrator may become the owner, the context, the retention or the search role; it never inherits what they own.
GRANT optermix_owner, optermix_ctx, optermix_retention, optermix_search TO optermix_migrator WITH INHERIT FALSE, SET TRUE;
ALTER ROLE optermix_migrator SET timezone = 'UTC';
ALTER ROLE optermix_app SET timezone = 'UTC';
ALTER ROLE optermix_worker SET timezone = 'UTC';

REVOKE ALL ON DATABASE optermix FROM PUBLIC;
GRANT CONNECT ON DATABASE optermix TO optermix_migrator, optermix_app, optermix_worker, optermix_backup;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO optermix_owner, optermix_migrator, optermix_app, optermix_worker, optermix_ctx, optermix_retention, optermix_search;   -- the extensions' types
DO $$ DECLARE s text; BEGIN
  FOREACH s IN ARRAY ARRAY['identity','infrastructure','synchronization','activity','orchestration','knowledge','platform','optermix'] LOOP
    EXECUTE format('CREATE SCHEMA %I AUTHORIZATION optermix_owner', s);
    EXECUTE format('GRANT USAGE ON SCHEMA %I TO optermix_app, optermix_worker, optermix_migrator, optermix_ctx, optermix_retention, optermix_search', s);
  END LOOP; END $$;
-- Where the import from SQLite puts its raw rows; it empties it again before it commits.
CREATE SCHEMA import_stage AUTHORIZATION optermix_migrator;
