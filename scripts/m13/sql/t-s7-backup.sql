-- M13-S7 (#112): who sees the backup records. The backups themselves: scripts/m13/backup-drill.sh.
\pset footer off
\pset tuples_only on
SET SESSION AUTHORIZATION optermix_backup;
INSERT INTO platform.backup_records (id, kind, started_at, ended_at, status, location) VALUES (uuidv7(), 'base', now(), now(), 'ok', 'base/test');
RESET SESSION AUTHORIZATION;
SELECT proto.expect('S7.01', 'the backup role may add a record and nothing else in any table', 'platform.backup_records:INSERT', (SELECT string_agg(c.oid::regclass || ':' || a.privilege_type, ',') FROM pg_class c, aclexplode(c.relacl) a WHERE a.grantee = 'optermix_backup'::regrole));
SET SESSION AUTHORIZATION optermix_app;
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') \g /dev/null
SELECT proto.expect('S7.02', 'an organization owner does not see backup records', '0', (SELECT count(*)::text FROM platform.backup_records)); COMMIT;
BEGIN; SELECT proto.ctx(NULL, '00000000-0000-7000-8000-000000000ad2') \g /dev/null
SELECT proto.expect('S7.03', 'an Instance Administrator does', '1', (SELECT count(*)::text FROM platform.backup_records));
SELECT proto.expect_try('S7.04', 'but the Hub cannot change them', '42501', 'DELETE FROM platform.backup_records'); COMMIT;
RESET SESSION AUTHORIZATION;
SELECT proto.expect('S7.05', 'start-up check still finds nothing', 'none', proto.problems_after('SELECT 1'));
