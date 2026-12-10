-- M11 stage F prototype: cluster-level roles of POSTGRESQL-SCHEMA.md section 7.1 (subset).
-- Run once as the superuser `postgres` over the container's local socket.
-- No passwords: the image allows local-socket logins with "trust" (initdb warning in the log);
-- the container has no network (OD-12), so no other client can reach it.
CREATE ROLE optermix_owner NOLOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE;
CREATE ROLE optermix_migrator LOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE;
-- "may SET ROLE optermix_owner" (section 7.1), but does not inherit the owner's rights:
-- an inheriting member would count as table owner for RLS purposes.
GRANT optermix_owner TO optermix_migrator WITH INHERIT FALSE, SET TRUE;
CREATE ROLE optermix_app LOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE NOREPLICATION;
CREATE ROLE optermix_worker LOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE NOREPLICATION;
ALTER ROLE optermix_app SET timezone = 'UTC';
ALTER ROLE optermix_worker SET timezone = 'UTC';
