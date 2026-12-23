-- OpTermix central database, migration 0015 (M13-S8, #113): a second factor beside the password (CONTROL-PLANE.md 3.1).
-- Runs in one transaction as optermix_migrator. Never edit a migration that was released.
SET ROLE optermix_owner;
-- One authenticator app per person. The secret is encrypted by the Hub (gateway/src/factor.rs) under a key that is not in the database.
CREATE TABLE identity.second_factors (id uuid PRIMARY KEY, user_id uuid NOT NULL REFERENCES identity.users,
  kind text NOT NULL CHECK (kind = 'totp'), secret bytea NOT NULL CHECK (octet_length(secret) BETWEEN 40 AND 100),
  created_at timestamptz NOT NULL, confirmed_at timestamptz, last_step bigint NOT NULL DEFAULT 0);
CREATE UNIQUE INDEX second_factor_in_use ON identity.second_factors (user_id) WHERE confirmed_at IS NOT NULL;
CREATE UNIQUE INDEX second_factor_offered ON identity.second_factors (user_id) WHERE confirmed_at IS NULL;
-- Single-use codes for a lost phone: SHA-256 of 80 random bits each.
CREATE TABLE identity.recovery_codes (user_id uuid NOT NULL REFERENCES identity.users, code_hash bytea NOT NULL CHECK (octet_length(code_hash) = 32),
  created_at timestamptz NOT NULL, used_at timestamptz, PRIMARY KEY (user_id, code_hash));
ALTER TABLE identity.authentication_sessions
  ADD COLUMN factor_method text CHECK (factor_method IN ('totp', 'recovery_code')),
  ADD COLUMN factor_verified_at timestamptz,
  ADD CONSTRAINT factor_both CHECK ((factor_method IS NULL) = (factor_verified_at IS NULL));
DO $$ DECLARE t text; BEGIN
  FOREACH t IN ARRAY ARRAY['identity.second_factors','identity.recovery_codes'] LOOP
    EXECUTE format('ALTER TABLE %s ENABLE ROW LEVEL SECURITY', t); EXECUTE format('ALTER TABLE %s FORCE ROW LEVEL SECURITY', t);
    EXECUTE format('CREATE POLICY self ON %s FOR ALL TO optermix_app USING (user_id = optermix.setting_user()) WITH CHECK (user_id = optermix.setting_user())', t);
    EXECUTE format('CREATE POLICY import ON %s FOR ALL TO optermix_migrator USING (true) WITH CHECK (true)', t);
    EXECUTE format('GRANT SELECT, INSERT, UPDATE, DELETE ON %s TO optermix_app', t);
    EXECUTE format('GRANT SELECT ON %s TO optermix_migrator', t);
  END LOOP; END $$;
-- Turning it on or off is a security change like the others: in the journal, in the same transaction, without the secret.
CREATE FUNCTION platform.journal_factor_trg() RETURNS trigger LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE r identity.second_factors; k text;
BEGIN
  IF TG_OP = 'DELETE' THEN r := OLD; ELSE r := NEW; END IF;
  k := CASE WHEN TG_OP = 'DELETE' AND OLD.confirmed_at IS NOT NULL THEN 'second_factor_removed'
            WHEN TG_OP = 'INSERT' AND NEW.confirmed_at IS NOT NULL THEN 'second_factor_added'
            WHEN TG_OP = 'UPDATE' AND OLD.confirmed_at IS NULL AND NEW.confirmed_at IS NOT NULL THEN 'second_factor_added' END;
  IF k IS NULL THEN RETURN NULL; END IF;
  INSERT INTO platform.security_journal (kind, subject_table, subject_id, user_id, actor_user_id, detail)
  VALUES (k, 'identity.second_factors', r.id::text, r.user_id, optermix.setting_user(), jsonb_build_object('op', TG_OP));
  RETURN NULL;
END $$;
CREATE TRIGGER security_journal AFTER INSERT OR UPDATE OR DELETE ON identity.second_factors FOR EACH ROW EXECUTE FUNCTION platform.journal_factor_trg();
RESET ROLE;
