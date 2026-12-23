-- OpTermix central database, migration 0008 (M13-S7, #112): the record of every backup and restore drill.
-- Runs in one transaction as optermix_migrator (scripts/m13/pg-migrate.sh). Never edit a migration that was released.
SET ROLE optermix_owner;
CREATE TABLE platform.backup_records (id uuid PRIMARY KEY,
  kind text NOT NULL CHECK (kind IN ('base','wal','logical','archive_partition','audit_checkpoint','restore_drill')),
  started_at timestamptz NOT NULL, ended_at timestamptz, status text NOT NULL CHECK (status IN ('ok','failed')),
  location text NOT NULL, sha256 text, size_bytes bigint,
  encryption_key_fpr text,                     -- first 16 hex digits of the SHA-256 of the public key it was encrypted to
  pitr_from timestamptz, pitr_to timestamptz, verified_at timestamptz, detail jsonb);
CREATE INDEX backup_records_time ON platform.backup_records (kind, started_at DESC);
ALTER TABLE platform.backup_records ENABLE ROW LEVEL SECURITY, FORCE ROW LEVEL SECURITY;
CREATE POLICY backup_insert ON platform.backup_records FOR INSERT TO optermix_backup WITH CHECK (kind IN ('base','restore_drill'));
CREATE POLICY admin_read ON platform.backup_records FOR SELECT TO optermix_app USING ((SELECT optermix.is_instance_admin()));
CREATE POLICY import ON platform.backup_records FOR ALL TO optermix_migrator USING (true) WITH CHECK (true);
GRANT USAGE ON SCHEMA platform TO optermix_backup;
GRANT INSERT ON platform.backup_records TO optermix_backup;
GRANT SELECT ON platform.backup_records TO optermix_app;
GRANT SELECT, INSERT, UPDATE ON platform.backup_records TO optermix_migrator;
RESET ROLE;
