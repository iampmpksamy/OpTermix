-- Monthly partitions of the security audit table for the fixture databases (the importer makes its own).
SET ROLE optermix_owner;
DO $$ DECLARE m date; p text; BEGIN
  FOR m IN SELECT generate_series(date '2026-09-01', date '2027-02-01', interval '1 month')::date LOOP
    p := 'security_audit_events_' || to_char(m, 'YYYYMM');
    EXECUTE format('CREATE TABLE activity.%I PARTITION OF activity.security_audit_events FOR VALUES FROM (%L) TO (%L)', p, m, (m + interval '1 month')::date);
    EXECUTE format('ALTER TABLE activity.%I ENABLE ROW LEVEL SECURITY, FORCE ROW LEVEL SECURITY', p);
  END LOOP; END $$;
RESET ROLE;
