-- M13-S3 (#108): emergency access with second factor and approval (Q12), and what a person cannot change. Prints PASS or FAIL lines.
-- Organization A is standard (no approval by default), B an independent client organization (approval by default).
\pset footer off
\pset tuples_only on
\set A '0a000000-0000-7000-8000-00000000000a'
\set B '0b000000-0000-7000-8000-00000000000b'
\set ADM '00000000-0000-7000-8000-000000000ad2'
\set UA '00000000-0000-7000-8000-0000000a0001'
\set UB '00000000-0000-7000-8000-0000000b0001'
SELECT proto.expect('S3.01', 'the five roles are seeded', 'admin,auditor,operator,owner,viewer', (SELECT string_agg(code, ',' ORDER BY code) FROM identity.roles));
SELECT proto.expect('S3.02', '"workspace" (tenancy) and "space" (terminal layout) are separate names (Q7a)', 'space_layout_cache,workspaces',
  (SELECT string_agg(c.relname, ',' ORDER BY c.relname) FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname = 'infrastructure' AND c.relkind = 'r' AND c.relname LIKE '%space%'));
UPDATE identity.memberships SET role_code = 'admin' WHERE user_id = '00000000-0000-7000-8000-0000000a0004';
SET SESSION AUTHORIZATION optermix_app;
-- What a person cannot change
BEGIN; SELECT proto.ctx(:'A', :'UA') \g /dev/null
SELECT proto.expect_try('S3.10', 'make oneself Instance Administrator', '42501', format('UPDATE identity.users SET is_instance_admin = true WHERE id = %L', :'UA'));
SELECT proto.expect_try('S3.11', 'change the own account status', '42501', format('UPDATE identity.users SET status = ''active'' WHERE id = %L', :'UA'));
SELECT proto.expect_try('S3.12', 'control: change the own display name', 'ACCEPTED', format('UPDATE identity.users SET display_name = ''x'' WHERE id = %L', :'UA'));
SELECT proto.expect_try('S3.13', 'turn a client organization into a standard one', '42501', 'UPDATE identity.organizations SET kind = ''standard''');
SELECT proto.expect_try('S3.14', 'change the approval rule directly', '42501', 'UPDATE identity.organizations SET emergency_needs_approval = false');
SELECT proto.expect_try('S3.15', 'write an audit event through the internal function', '42501', format('SELECT optermix.audit_emergency(%L, ''emergency_access.approved'', ''{}'')', :'A'));
SELECT proto.expect_try('S3.16', 'an owner who is not an Instance Administrator asks', '42501', format('SELECT optermix.request_emergency_access(%L, ''investigating an incident'', 30, ''{activity}'', ''totp'', now())', :'A'));
ROLLBACK;
-- Refused requests
BEGIN; SELECT proto.ctx(:'B', :'ADM') \g /dev/null
SELECT proto.expect_try('S3.20', 'no second factor', '42501', format('SELECT optermix.request_emergency_access(%L, ''investigating an incident'', 30, ''{activity}'', NULL, NULL)', :'B'));
SELECT proto.expect_try('S3.21', 'a second factor older than 10 minutes', '23514', format('SELECT optermix.request_emergency_access(%L, ''investigating an incident'', 30, ''{activity}'', ''totp'', now() - interval ''11 minutes'')', :'B'));
SELECT proto.expect_try('S3.22', 'a second factor from the future', '23514', format('SELECT optermix.request_emergency_access(%L, ''investigating an incident'', 30, ''{activity}'', ''totp'', now() + interval ''1 hour'')', :'B'));
SELECT proto.expect_try('S3.23', 'the password as the second factor', '23514', format('SELECT optermix.request_emergency_access(%L, ''investigating an incident'', 30, ''{activity}'', ''password'', now())', :'B'));
SELECT proto.expect_try('S3.24', 'a reason below 10 characters', '23514', format('SELECT optermix.request_emergency_access(%L, ''short'', 30, ''{activity}'', ''totp'', now())', :'B'));
SELECT proto.expect_try('S3.25', 'longer than 8 hours', '23514', format('SELECT optermix.request_emergency_access(%L, ''investigating an incident'', 481, ''{activity}'', ''totp'', now())', :'B'));
SELECT proto.expect_try('S3.26', 'no scope', '23514', format('SELECT optermix.request_emergency_access(%L, ''investigating an incident'', 30, ''{}'', ''totp'', now())', :'B'));
SELECT proto.expect_try('S3.27', 'an unknown organization', 'P0002', format('SELECT optermix.request_emergency_access(%L, ''investigating an incident'', 30, ''{activity}'', ''totp'', now())', uuidv7()));
ROLLBACK;
-- Client organization: request, decision, end
BEGIN; SELECT proto.ctx(:'B', :'ADM') \g /dev/null
SELECT optermix.request_emergency_access(:'B', 'investigating incident S3', 30, '{activity}', 'totp', now()) AS g \gset
COMMIT;
BEGIN; SELECT proto.ctx(:'B', :'ADM') \g /dev/null
SELECT proto.expect('S3.30', 'client organization: the request waits and opens nothing', 'requested/0', (SELECT approval_state FROM identity.emergency_access WHERE id = :'g') || '/' || (SELECT count(*) FROM activity.activity_events));
SELECT proto.expect_try('S3.31', 'the requester approves it', '42501', format('SELECT optermix.decide_emergency_access(%L, true)', :'g'));
SELECT proto.expect_try('S3.32', 'the application writes the approval directly', '42501', 'UPDATE identity.emergency_access SET approval_state = ''approved''');
COMMIT;
BEGIN; SELECT proto.ctx(:'A', :'UA') \g /dev/null
SELECT proto.expect_try('S3.33', 'the owner of the managing organization approves it', 'P0002', format('SELECT optermix.decide_emergency_access(%L, true)', :'g'));
SELECT proto.expect_try('S3.34', 'the owner of the managing organization, with B set, approves it', '42501', format('SELECT proto.ctx(%L, %L); SELECT optermix.decide_emergency_access(%L, true)', :'B', :'UA', :'g')); COMMIT;
BEGIN; SELECT proto.ctx(:'B', :'UB') \g /dev/null
SELECT proto.expect('S3.35', 'the owner of B sees the request and its reason', 'investigating incident S3', (SELECT reason FROM identity.emergency_access WHERE id = :'g'));
SELECT optermix.decide_emergency_access(:'g', true) \g /dev/null
COMMIT;
BEGIN; SELECT proto.ctx(:'B', :'ADM') \g /dev/null
SELECT proto.expect('S3.36', 'approved: activity of B opens, machines of B stay closed', '300/0', (SELECT count(*) FROM activity.activity_events) || '/' || (SELECT count(*) FROM infrastructure.machines));
SELECT proto.expect('S3.37', 'the time limit starts at the approval', '00:30:00', (SELECT (expires_at - decided_at)::text FROM identity.emergency_access WHERE id = :'g'));
SELECT proto.expect_try('S3.38', 'read-only', '42501', format('INSERT INTO infrastructure.clients (id, organization_id, name, created_at) VALUES (uuidv7(), %L, ''x'', now())', :'B')); COMMIT;
BEGIN; SELECT proto.ctx(:'B', :'UB') \g /dev/null
SELECT proto.expect_try('S3.39', 'a second decision', 'P0002', format('SELECT optermix.decide_emergency_access(%L, false)', :'g'));
SELECT optermix.end_emergency_access(:'g') \g /dev/null
COMMIT;
BEGIN; SELECT proto.ctx(:'B', :'ADM') \g /dev/null
SELECT proto.expect('S3.40', 'ended by the owner of B: closed at once', '0', (SELECT count(*)::text FROM activity.activity_events)); COMMIT;
BEGIN; SELECT proto.ctx(:'B', :'UB') \g /dev/null
SELECT proto.expect('S3.41', 'the owner of B sees every step in the audit', 'requested,approved,started,ended', (SELECT string_agg(split_part(event_type, '.', 2), ',' ORDER BY chain_seq) FROM activity.security_audit_events WHERE detail->>'grant_id' = :'g')); COMMIT;
-- Denied, and too late
BEGIN; SELECT proto.ctx(:'B', :'ADM') \g /dev/null
SELECT optermix.request_emergency_access(:'B', 'a request to be denied', 30, '{activity}', 'passkey', now()) AS d \gset
SELECT optermix.request_emergency_access(:'B', 'a request left to age', 30, '{activity}', 'totp', now()) AS o \gset
COMMIT;
RESET SESSION AUTHORIZATION;
UPDATE identity.emergency_access SET requested_at = requested_at - interval '25 hours', mfa_verified_at = mfa_verified_at - interval '25 hours' WHERE id = :'o';
SET SESSION AUTHORIZATION optermix_app;
BEGIN; SELECT proto.ctx(:'B', :'UB') \g /dev/null
SELECT optermix.decide_emergency_access(:'d', false) \g /dev/null
SELECT proto.expect_try('S3.42', 'a request older than 24 hours can no longer be approved', 'P0002', format('SELECT optermix.decide_emergency_access(%L, true)', :'o'));
SELECT proto.expect_try('S3.43', 'a denied request cannot be approved later', 'P0002', format('SELECT optermix.decide_emergency_access(%L, true)', :'d')); COMMIT;
BEGIN; SELECT proto.ctx(:'B', :'ADM') \g /dev/null
SELECT proto.expect('S3.44', 'denied: opens nothing', 'denied/0', (SELECT approval_state FROM identity.emergency_access WHERE id = :'d') || '/' || (SELECT count(*) FROM activity.activity_events)); COMMIT;
-- Standard organization: no approval by default; its owner can require it
BEGIN; SELECT proto.ctx(:'A', :'ADM') \g /dev/null
SELECT optermix.request_emergency_access(:'A', 'investigating incident S3', 30, '{activity}', 'totp', now()) AS s \gset
COMMIT;
BEGIN; SELECT proto.ctx(:'A', :'ADM') \g /dev/null
SELECT proto.expect('S3.50', 'standard organization: open at once, by its rule', 'not_required/300', (SELECT approval_state FROM identity.emergency_access WHERE id = :'s') || '/' || (SELECT count(*) FROM activity.activity_events WHERE source_stream = 'fixture-a'));
SELECT optermix.end_emergency_access(:'s') \g /dev/null
SELECT proto.expect('S3.51', 'ended by the requester', '0', (SELECT count(*)::text FROM activity.activity_events)); COMMIT;
BEGIN; SELECT proto.ctx(:'A', '00000000-0000-7000-8000-0000000a0004') \g /dev/null
SELECT proto.expect_try('S3.52', 'an administrator of A, not an owner, changes the rule', '42501', 'SELECT optermix.set_emergency_approval(true)'); COMMIT;
BEGIN; SELECT proto.ctx(:'A', :'UA') \g /dev/null
SELECT optermix.set_emergency_approval(true) \g /dev/null
COMMIT;
BEGIN; SELECT proto.ctx(:'A', :'ADM') \g /dev/null
SELECT optermix.request_emergency_access(:'A', 'investigating incident S3', 30, '{activity}', 'totp', now()) AS r \gset
SELECT proto.expect('S3.53', 'the owner of A requires approval: the next request waits', 'requested', (SELECT approval_state FROM identity.emergency_access WHERE id = :'r')); COMMIT;
RESET SESSION AUTHORIZATION;
SELECT proto.expect('S3.60', 'the audit chains of B and of these events have no gap and no wrong link', '0', (SELECT count(*)::text FROM (
  SELECT chain_seq, prev_hash, lag(row_hash) OVER w AS before, lag(chain_seq) OVER w AS pseq FROM activity.security_audit_events WHERE organization_id = :'B' WINDOW w AS (ORDER BY chain_seq)) c
  WHERE pseq IS NOT NULL AND (chain_seq <> pseq + 1 OR prev_hash IS DISTINCT FROM before)));
SELECT proto.expect_try('S3.61', 'even the superuser cannot store a self-approved grant', '23514', format('UPDATE identity.emergency_access SET approval_state = ''approved'', decided_by_user_id = user_id, decided_at = now(), started_at = now(), expires_at = now() + interval ''30 minutes'' WHERE id = %L', :'r'));
SELECT proto.expect('S3.62', 'the security journal has the request, the decision and the end', '1,1,1', (SELECT string_agg(n::text, ',') FROM (
  SELECT count(*) AS n FROM platform.security_journal WHERE subject_id = :'g' GROUP BY kind) k));
SELECT proto.expect('S3.63', 'start-up check still finds nothing', 'none', proto.problems_after('SELECT 1'));
