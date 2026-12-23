-- OpTermix central database, migration 0012 (M13-S4c, #109): a new Hub starts directly on PostgreSQL, without an import.
-- Runs in one transaction as optermix_migrator (scripts/m13/pg-migrate.sh). Never edit a migration that was released.
SET ROLE optermix_owner;
GRANT CREATE ON SCHEMA optermix TO optermix_ctx;      -- only while this function is made
-- What the function below may do, as optermix_ctx. Only that function uses these rights, and only while there is no Hub.
CREATE POLICY ctx_new_hub ON identity.organizations FOR INSERT TO optermix_ctx WITH CHECK (slug = 'default');
CREATE POLICY ctx_new_hub ON identity.users FOR INSERT TO optermix_ctx WITH CHECK (is_instance_admin AND password_hash IS NULL);
CREATE POLICY ctx_new_hub ON identity.memberships FOR INSERT TO optermix_ctx WITH CHECK (role_code = 'owner');
CREATE POLICY ctx_new_hub ON infrastructure.workspaces FOR INSERT TO optermix_ctx WITH CHECK (kind = 'personal');
CREATE POLICY ctx_new_hub ON platform.hub_instance FOR INSERT TO optermix_ctx WITH CHECK (id = 1);
CREATE POLICY ctx_read ON platform.hub_instance FOR SELECT TO optermix_ctx USING (true);
GRANT INSERT ON identity.organizations, identity.users, identity.memberships, infrastructure.workspaces, platform.hub_instance TO optermix_ctx;
GRANT SELECT (id) ON platform.hub_instance TO optermix_ctx;
RESET ROLE;
SET ROLE optermix_ctx;
-- The rows that the import makes once (design/database/MIGRATION-PLAN.md 3.1), for an empty database. The owner has no
-- password yet: nobody can sign in until the first set-up, which needs the token of the Hub's data folder.
CREATE FUNCTION optermix.new_hub(hub uuid, legacy_id text, hub_name text, hub_key bytea) RETURNS void
  LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE org uuid := uuidv7(); person uuid := uuidv7(); at timestamptz := clock_timestamp();
BEGIN
  PERFORM pg_advisory_xact_lock(7310903);
  IF EXISTS (SELECT 1 FROM platform.hub_instance i WHERE i.id = 1) OR EXISTS (SELECT 1 FROM identity.organizations o WHERE o.id IS NOT NULL) THEN
    RAISE EXCEPTION 'this database already has a Hub' USING ERRCODE = 'unique_violation';
  END IF;
  INSERT INTO identity.organizations (id, name, slug, kind, created_at, updated_at) VALUES (org, 'default', 'default', 'standard', at, at);
  INSERT INTO identity.users (id, username, is_instance_admin, status, created_at, updated_at) VALUES (person, 'owner', true, 'active', at, at);
  INSERT INTO identity.memberships (id, organization_id, user_id, role_code, status, created_at) VALUES (uuidv7(), org, person, 'owner', 'active', at);
  INSERT INTO infrastructure.workspaces (id, organization_id, name, kind, owner_user_id, history_authorized_at, created_at) VALUES (uuidv7(), org, 'Personal', 'personal', person, NULL, at);
  INSERT INTO platform.hub_instance (id, hub_id, name, public_key, connectors_enabled, mobile_enabled, created_at, rev, hub_legacy_id) VALUES (1, hub, hub_name, hub_key, false, false, at, 1, legacy_id);
END $$;
REVOKE EXECUTE ON FUNCTION optermix.new_hub(uuid, text, text, bytea) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION optermix.new_hub(uuid, text, text, bytea) TO optermix_app;
RESET ROLE;
SET ROLE optermix_owner;
REVOKE CREATE ON SCHEMA optermix FROM optermix_ctx;
RESET ROLE;
