-- OpTermix M13-S1 (#106): runs once, as the superuser, when the cluster is created (database optermix).
-- Only a superuser may create the extension, so it is done here; schemas, roles and tables come with
-- the Hub's own migrations (M13-S2).
CREATE EXTENSION IF NOT EXISTS vector;
REVOKE ALL ON DATABASE optermix FROM PUBLIC;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
