-- Check 12.2: lease expiry and fencing. A lease expires, another consumer re-claims (token rises),
-- the first consumer's late completion carries the old token and changes nothing.
\pset footer off
\c - optermix_worker
BEGIN; SELECT set_config('optermix.org_id', '0a000000-0000-7000-8000-00000000000a', true) IS NOT NULL AS ctx, set_config('optermix.client_ids', '*', true) IS NOT NULL;
SELECT id AS tid, fencing_token AS old_token FROM orchestration.tasks WHERE lease_owner = 'consumer1' ORDER BY id LIMIT 1 \gset
UPDATE orchestration.tasks SET lease_expires_at = now() - interval '1 second' WHERE id = :'tid';
-- re-claim of an expired lease (only for idempotent kinds, section 9): consumer3 takes it, token + 1
UPDATE orchestration.tasks SET lease_owner = 'consumer3', lease_expires_at = now() + interval '60 seconds', fencing_token = fencing_token + 1, attempt_count = attempt_count + 1
 WHERE id = :'tid' AND state = 'ASSIGNED' AND lease_expires_at < now() RETURNING 'reclaimed by consumer3, token ' || :old_token || ' -> ' || fencing_token AS reclaim;
-- consumer1 comes back late and reports success with its old token
UPDATE orchestration.tasks SET state = 'SUCCEEDED', result_summary = 'late consumer1' WHERE id = :'tid' AND fencing_token = :old_token;
SELECT 'rows changed by the stale token: 0 expected; task state now ' || state || ', lease_owner ' || lease_owner FROM orchestration.tasks WHERE id = :'tid';
UPDATE orchestration.tasks SET state = 'SUCCEEDED', result_summary = 'consumer3' WHERE id = :'tid' AND fencing_token = :old_token + 1;
SELECT 'with the current token: state ' || state || ', result ' || result_summary FROM orchestration.tasks WHERE id = :'tid';
ROLLBACK;
