-- OpTermix central database, migration 0013 (M13-S5, #110): the Hub may see which migrations its database has.
-- Runs in one transaction as optermix_migrator. Never edit a migration that was released.
SET ROLE optermix_owner;
CREATE POLICY hub_read ON platform.schema_migrations FOR SELECT TO optermix_app USING (kind = 'ddl');
RESET ROLE;
