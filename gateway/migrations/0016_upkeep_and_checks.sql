-- OpTermix central database, migration 0016 (M13 closing review, 2026-12-24): the monthly partitions are made for good, the start-up check
-- covers what 0014 and 0015 added, and the one-client rule holds for changes at the same moment.
-- Runs in one transaction as optermix_migrator. Never edit a migration that was released.
SET ROLE optermix_owner;
-- Without next month's partition no audit event can be written, and with it no sign-in and no revocation. The Hub calls this at every
-- start and every day. It takes no arguments, so the Hub's role can make nothing but the months ahead.
CREATE FUNCTION platform.make_months_ahead() RETURNS int LANGUAGE sql VOLATILE SECURITY DEFINER SET search_path = pg_catalog AS $$
  SELECT platform.ensure_partitions((now() AT TIME ZONE 'UTC')::date, 6) $$;
REVOKE EXECUTE ON FUNCTION platform.make_months_ahead() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION platform.make_months_ahead() TO optermix_app;
SELECT platform.make_months_ahead();
-- Two people's changes that together break the rule wait for each other: one lock per organization, before anything is read. The
-- lock per machine of 0014 came after the affected machines were looked up.
CREATE FUNCTION infrastructure.one_client_first_trg() RETURNS trigger LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
  PERFORM pg_advisory_xact_lock(hashtextextended(coalesce(to_jsonb(NEW)->>'organization_id', ''), 7310916));
  RETURN NEW;
END $$;
REVOKE EXECUTE ON FUNCTION infrastructure.one_client_first_trg() FROM PUBLIC;
CREATE TRIGGER one_client_first BEFORE INSERT OR UPDATE ON infrastructure.machine_grants FOR EACH ROW EXECUTE FUNCTION infrastructure.one_client_first_trg();
CREATE TRIGGER one_client_first BEFORE INSERT OR UPDATE ON infrastructure.machine_group_members FOR EACH ROW EXECUTE FUNCTION infrastructure.one_client_first_trg();
CREATE TRIGGER one_client_first BEFORE INSERT OR UPDATE ON identity.membership_clients FOR EACH ROW EXECUTE FUNCTION infrastructure.one_client_first_trg();
CREATE TRIGGER one_client_first BEFORE UPDATE OF revoked_at ON identity.memberships FOR EACH ROW EXECUTE FUNCTION infrastructure.one_client_first_trg();
CREATE TRIGGER one_client_first BEFORE UPDATE OF client_id, route, deleted_at ON infrastructure.machines FOR EACH ROW WHEN (OLD.client_id IS DISTINCT FROM NEW.client_id OR OLD.route <> NEW.route OR OLD.deleted_at IS DISTINCT FROM NEW.deleted_at)
  EXECUTE FUNCTION infrastructure.one_client_first_trg();
-- The start-up check of 0004, and more.
ALTER FUNCTION optermix.startup_problems() RENAME TO startup_problems_0004;
CREATE FUNCTION optermix.startup_problems() RETURNS SETOF text LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
  SELECT * FROM optermix.startup_problems_0004()
  UNION ALL SELECT format('the trigger %s on %s is missing or switched off', w.name, w.t)
    FROM (VALUES ('security_journal','identity.second_factors'), ('one_client','infrastructure.machine_grants'), ('one_client','infrastructure.machine_group_members'), ('one_client','identity.membership_clients'),
                 ('one_client','identity.memberships'), ('one_client','infrastructure.machines'), ('one_client_first','infrastructure.machine_grants'), ('one_client_first','infrastructure.machine_group_members'),
                 ('one_client_first','identity.membership_clients'), ('one_client_first','identity.memberships'), ('one_client_first','infrastructure.machines'), ('audit_chain','activity.security_audit_events')) w(name, t)
   WHERE NOT EXISTS (SELECT 1 FROM pg_trigger g WHERE g.tgrelid = to_regclass(w.t) AND g.tgname = w.name AND g.tgenabled IN ('O','A'))
  UNION ALL SELECT format('activity.%s has no partition for %s', t, to_char(m, 'YYYY-MM'))
    FROM unnest(ARRAY['activity_events','security_audit_events']) t, generate_series(0, 1) i, LATERAL (SELECT date_trunc('month', now() AT TIME ZONE 'UTC') + make_interval(months => i) AS m) x
   WHERE to_regclass(format('activity.%I', t || '_' || to_char(m, 'YYYYMM'))) IS NULL
$$;
REVOKE EXECUTE ON FUNCTION optermix.startup_problems() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION optermix.startup_problems() TO optermix_app, optermix_worker, optermix_migrator;
RESET ROLE;
-- Expiry and the check of the chains (0006) run every day from the Hub: neither takes an argument, and expiry removes only what is due.
SET ROLE optermix_retention;
GRANT EXECUTE ON FUNCTION optermix.verify_audit(), optermix.run_retention() TO optermix_app;
RESET ROLE;
