-- M13-S4c (#109): the function that makes a new Hub in an empty database (0012). The fixtures already hold one, so here it
-- must refuse; that it works in an empty database is what every Hub of scripts/m13/pg-suites.sh shows.
\pset footer off
\pset tuples_only on
SET SESSION AUTHORIZATION optermix_app;
BEGIN; SELECT proto.expect_try('S4.01', 'the Hub cannot make a second Hub', '23505', $q$SELECT optermix.new_hub(uuidv7(), NULL, 'x', decode(repeat('00', 32), 'hex'))$q$); ROLLBACK;
BEGIN; SELECT proto.expect_try('S4.02', 'nor an Instance Administrator', '42501', $q$INSERT INTO identity.users (id, username, is_instance_admin, status, created_at, updated_at) VALUES (uuidv7(), 'x', true, 'active', now(), now())$q$); ROLLBACK;
BEGIN; SELECT proto.expect_try('S4.03', 'nor an organization', '42501', $q$INSERT INTO identity.organizations (id, name, slug, created_at, updated_at) VALUES (uuidv7(), 'x', 'default', now(), now())$q$); ROLLBACK;
RESET SESSION AUTHORIZATION;
SET SESSION AUTHORIZATION optermix_worker;
BEGIN; SELECT proto.expect_try('S4.04', 'the worker may not call it at all', '42501', $q$SELECT optermix.new_hub(uuidv7(), NULL, 'x', decode(repeat('00', 32), 'hex'))$q$); ROLLBACK;
RESET SESSION AUTHORIZATION;
SELECT proto.expect('S4.05', 'its owner may add only an administrator without a password', '(is_instance_admin AND (password_hash IS NULL))',
  (SELECT pg_get_expr(polwithcheck, polrelid) FROM pg_policy WHERE polname = 'ctx_new_hub' AND polrelid = 'identity.users'::regclass));
SELECT proto.expect('S4.06', 'start-up check still finds nothing', 'none', proto.problems_after('SELECT 1'));
-- RG-6 (ROLLBACK-SECURITY.md): the Hub does not start when a security change could go unrecorded.
SELECT proto.expect('S4.07', 'refuses a journal trigger that is switched off', 'changes of identity.devices are not written to the security journal', proto.problems_after('ALTER TABLE identity.devices DISABLE TRIGGER security_journal'));
SELECT proto.expect('S4.08', 'refuses a missing one', 'changes of identity.memberships are not written to the security journal', proto.problems_after('DROP TRIGGER security_journal ON identity.memberships'));
SELECT proto.expect('S4.09', 'refuses one that leaves out deletions', 'changes of identity.users are not written to the security journal',
  proto.problems_after('DROP TRIGGER security_journal ON identity.users; CREATE TRIGGER security_journal AFTER INSERT OR UPDATE ON identity.users FOR EACH ROW EXECUTE FUNCTION platform.journal_trg()'));
-- 0013: of schema_migrations the Hub sees the schema's own rows, not the import's counts or the cutover.
INSERT INTO platform.schema_migrations (version, kind, applied_at, checksum) VALUES ('test-import', 'sqlite_import', now(), 'x');
SET SESSION AUTHORIZATION optermix_app;
SELECT proto.expect('S4.10', 'the Hub sees which migrations there are, and nothing else in that table', 'ddl', (SELECT string_agg(DISTINCT kind, ',') FROM platform.schema_migrations));
RESET SESSION AUTHORIZATION;
DELETE FROM platform.schema_migrations WHERE version = 'test-import';
