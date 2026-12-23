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
