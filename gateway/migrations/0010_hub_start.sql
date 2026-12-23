-- OpTermix central database, migration 0010 (M13-S4b, #109): what the Hub asks before it can act for anyone.
-- Runs in one transaction as optermix_migrator (scripts/m13/pg-migrate.sh). Never edit a migration that was released.
SET ROLE optermix_owner;
GRANT CREATE ON SCHEMA optermix TO optermix_ctx;      -- only while this function is made
CREATE POLICY ctx_first_owner ON identity.memberships FOR SELECT TO optermix_ctx USING (role_code = 'owner');
CREATE POLICY ctx_admin ON identity.users FOR SELECT TO optermix_ctx USING (is_instance_admin);
GRANT SELECT (created_at) ON identity.organizations TO optermix_ctx;
RESET ROLE;
SET ROLE optermix_ctx;
-- The person who runs this Hub: the Instance Administrator who owns its first organization. Two ids, nothing else.
CREATE FUNCTION optermix.first_owner(OUT user_id uuid, OUT organization_id uuid) RETURNS SETOF record LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
  SELECT u.id, m.organization_id FROM identity.users u JOIN identity.memberships m ON m.user_id = u.id JOIN identity.organizations o ON o.id = m.organization_id
   WHERE u.is_instance_admin AND u.status = 'active' AND m.role_code = 'owner' AND m.status = 'active' AND m.revoked_at IS NULL AND o.deleted_at IS NULL
   ORDER BY o.created_at, o.id, u.id LIMIT 1 $$;
REVOKE EXECUTE ON FUNCTION optermix.first_owner() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION optermix.first_owner() TO optermix_app;
RESET ROLE;
SET ROLE optermix_owner;
REVOKE CREATE ON SCHEMA optermix FROM optermix_ctx;
RESET ROLE;
