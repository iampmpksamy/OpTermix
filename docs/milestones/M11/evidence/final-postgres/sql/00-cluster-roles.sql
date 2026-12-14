-- M11 final validation: cluster roles (POSTGRESQL-SCHEMA.md section 7.1, revised). Run once as `postgres`.
-- No passwords: local-socket logins only ("trust" inside the container); the container has no network.
CREATE ROLE optermix_owner NOLOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE;
CREATE ROLE optermix_migrator LOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE;
GRANT optermix_owner TO optermix_migrator WITH INHERIT FALSE, SET TRUE;   -- may SET ROLE, never inherits ownership
CREATE ROLE optermix_app LOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE NOREPLICATION;
CREATE ROLE optermix_worker LOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE NOREPLICATION;
-- NEW (F5): owner of the SECURITY DEFINER context functions. NOLOGIN, NOBYPASSRLS. It reads only the
-- current user's own membership, membership-client, user and emergency-access rows, through policies
-- written TO it. It owns no table.
CREATE ROLE optermix_ctx NOLOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE NOREPLICATION;
-- NEW (F2 option b): owner of the reviewed SECURITY DEFINER search functions. NOLOGIN, NOBYPASSRLS.
CREATE ROLE optermix_search NOLOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE NOREPLICATION;
ALTER ROLE optermix_app SET timezone = 'UTC';
ALTER ROLE optermix_worker SET timezone = 'UTC';
