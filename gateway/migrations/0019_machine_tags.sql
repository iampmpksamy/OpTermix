-- OpTermix central database, migration 0019 (M14-S5, #120): short labels on a machine, to filter and search. They grant nothing.
-- Runs in one transaction as optermix_migrator. Never edit a migration that was released.
SET ROLE optermix_owner;
ALTER TABLE infrastructure.machines ADD COLUMN tags text[] NOT NULL DEFAULT '{}' CHECK (cardinality(tags) <= 20 AND array_position(tags, NULL) IS NULL);
RESET ROLE;
