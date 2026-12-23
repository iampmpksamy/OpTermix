-- OpTermix central database, migration 0011 (M13-S4b, #109): the Hub's own settings can be changed by its administrator.
-- Runs in one transaction as optermix_migrator (scripts/m13/pg-migrate.sh). Never edit a migration that was released.
SET ROLE optermix_owner;
-- Its id, public key and creation time stay as the import wrote them.
GRANT UPDATE (name, connectors_enabled, mobile_enabled, rev) ON platform.hub_instance TO optermix_app;
CREATE POLICY admin_update ON platform.hub_instance FOR UPDATE TO optermix_app USING ((SELECT optermix.is_instance_admin())) WITH CHECK ((SELECT optermix.is_instance_admin()));
RESET ROLE;
