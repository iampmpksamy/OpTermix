# OpTermix central database: PostgreSQL schema

**Status: PROPOSAL, NOT BUILT.** Milestone 11, stage D, written 2026-12-10 against release
v0.12.0 (commit `01311af7`). Nothing in this file exists. The Hub's only database today is the
SQLite file `gateway.db`, schema 3, 15 tables (`gateway/src/db.rs:25`, `:30-169`). Requirements:
master prompt sections 14, 15, 16 (paraphrased, not copied: OD-5). Aligned with the owner
decisions OD-1 to OD-12 of [../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md). Module ids (C1, D3, K1, ...) are
those of [../system-map/TO-BE.md](../system-map/TO-BE.md). Sibling files:
[ER-DIAGRAM.md](ER-DIAGRAM.md), [EVENT-SCHEMA.md](EVENT-SCHEMA.md),
[VECTOR-SEARCH.md](VECTOR-SEARCH.md), [MIGRATION-PLAN.md](MIGRATION-PLAN.md),
[ROLLBACK-PLAN.md](ROLLBACK-PLAN.md); the control plane's entities are in
[../architecture/CONTROL-PLANE.md](../architecture/CONTROL-PLANE.md) section 4.

The SQL below is a **sketch** of names, types, keys and indexes, not a migration file (order, grants: M13).

**Corrected 2026-12-11** with the defects F1 to F5 that the stage F prototype found (recorded
2026-12-10, [../../docs/milestones/M11/evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md](../../docs/milestones/M11/evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md),
called "stage F results" below; list in [../../docs/milestones/M11/MILESTONE-11-BLOCKERS.md](../../docs/milestones/M11/MILESTONE-11-BLOCKERS.md)
section "Design defects found by the stage F PostgreSQL prototype"). Where a fragment below was
replaced by the prototype's SQL, the source file under `evidence/stageF-postgres/sql/` is named.
Changes the prototype did **not** run are said so. Section 16 (orchestrator corrections, 2026-12-11) was not run in any prototype.

**Final validation (2026-12-10 UTC; [../../docs/milestones/M11/evidence/final-postgres/RESULTS.md](../../docs/milestones/M11/evidence/final-postgres/RESULTS.md),
"final validation results" below).** The revised schema was built in a throwaway container and the
F1 to F5 corrections were run as regression tests on generated fixtures. The tests changed the
design in these places, each marked "final validation" below: unique keys of tenant tables include
`organization_id` (section 5); the emergency-access audit reference is composite (section 5); the
receipt key is `(organization_id, event_id)` (section 6.4); ids above 128 bits are kept as UUID v8
plus `legacy_id` (section 2); the tenant context is checked by the database, not trusted, and
emergency access is read-only and scoped (section 7.3); policies call the context functions once
per statement (sections 6.4 and 7.3); a security journal supports a safe rollback
([ROLLBACK-SECURITY.md](ROLLBACK-SECURITY.md)). The runnable files
`docs/milestones/M11/evidence/final-postgres/sql/02-schema.sql` and `03-rls-grants.sql` are the
reference where this sketch is shorter. Section 16 is not covered by them.

## 1. What this file decides

| # | Decision | Reason |
|---|---|---|
| S1 | Seven schemas: `identity`, `infrastructure`, `synchronization`, `activity`, `orchestration`, `knowledge`, `platform` | master prompt section 14 list |
| S2 | Primary keys are `uuid`. New rows get **UUID version 7**; the two id kinds an unauthenticated caller can address (pairing windows, pairing requests) get **version 4** | section 2 |
| S3 | Existing Hub ids (`dv_…`, `mc_…`, `hb_…`, …) map to a `uuid` **without a lookup table**: the 16 bytes behind the 26 Crockford characters. The wire id is unchanged. Ids whose first body character is `8`-`z` get a deterministic UUID v8 and keep their wire id in `legacy_id` (F4, section 2 item 1; final validation) | section 2; no replacement identity (master prompt section 15) |
| S4 | All times are `timestamptz`, stored and handled in UTC | section 3; [../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):85 (B4, two time units today) |
| S5 | The organization is the tenant column on every tenant table; row-level security (RLS) is enabled **and forced** on all of them. A client is either a client group (`infrastructure.clients`) or an independent client organization (`identity.organizations.kind = 'client'`), which has its own rows in every table (OD-4) | OD-4 in [../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md) (supersedes SC-8); section 7 |
| S6 | Event tables are range-partitioned by month on the Hub's receive time | section 5 |
| S7 | Fourteen tables of the starting list are merged or dropped (section 4) | the requirement to avoid duplicated tables |
| S8 | Access layer: **SQLx** with its PostgreSQL driver, behind a storage module | section 11 |
| S9 | PostgreSQL major version: candidate **18**, pgvector **1.0.0**; final pick in M13 | section 12 |

## 2. Identifiers

**Today.** Hub ids are a kind prefix plus 26 Crockford base-32 characters carrying 128 random
bits, nine kinds (`protocol/rea-protocol/src/ids.rs:13-14`, `:20-55`, `:74-94`). Device ids sit
inside signed strings ([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):86, B5). Op ids
may already be UUID v4 or v7 (`ids.rs:97-118`); core ids are 32 hex characters (`ids.rs:121-123`).

1. Every key is `uuid`. A Hub-issued object's wire id is `prefix + Crockford(uuid bytes)`, the
   encoding of `encode_id` (`ids.rs:75-86`): lossless both ways, so every `dv_…` maps to one
   `uuid` and back; signed strings, pinned ids and URLs keep working.
   **Exception (F4).** 26 Crockford characters carry 130 bits. `encode_id` always writes a first
   body character `0` to `7` (`ids.rs:75`), but `is_id` accepts any 26 Crockford characters
   (`ids.rs:70`), so an id starting `8` to `z` is valid today and has no 16-byte form. Stage F
   refused it (`E_ID_OVERFLOW`, check 13, finding F-6). **Final validation: such ids are kept.**
   `optermix.wire_to_uuid(wire, prefix)` returns the 16 bytes for `0`-`7` and otherwise a
   deterministic **UUID version 8** = the first 16 bytes of SHA-256(`optermix-legacy-id-v1|` +
   wire id) with the version and variant bits set. Every table whose ids come from the Hub
   (`devices`, `machines`, `pairing_windows`, `pairing_requests`, `machine_sightings`; and
   `hub_instance.hub_legacy_id`) has `legacy_id text` with a unique index and
   `CHECK (legacy_id IS NULL OR optermix.wire_to_uuid(legacy_id, prefix) = id)`; the importer fills
   it for every migrated row (traceability). The Hub resolves a wire id by computing the uuid (no
   lookup table) and checking `legacy_id`, and writes the stored `legacy_id` back on the wire
   (`optermix.uuid_to_wire`). Signed strings keep the wire id, so a paired device signs exactly as
   before. Tested: 17 such ids in a migrated fixture (references, keys, fingerprints, pairing rows:
   0 differences over 624,318 fields) and 10,000 random ones (all distinct, all v8, all round-trip,
   none equal to a migrated 16-byte id); final validation results section 5. Whether `is_id`
   should stop accepting new ids above 128 bits stays an M13 decision; it no longer blocks the
   migration.
2. Migrated ids are 128 random bits, not RFC 9562 v4 or v7. PostgreSQL's `uuid` stores any value
   (PostgreSQL 18 docs, "UUID Functions", fetched 2026-12-10: version extraction gives null for
   other variants). **No code may read meaning from a uuid's version bits.**
3. New ids are UUID v7, made in Rust before the insert: time-ordered keys keep B-tree inserts
   local (event tables). PostgreSQL 18 also has `uuidv7()` (same page) for SQL-side defaults.
4. `pairing_windows` and `pairing_requests` get UUID v4: they are addressed before the caller is
   authenticated (`gateway/src/mobile.rs:494-501`); a v7 id would reveal its creation time.
5. External ids stay text: `core_id`, session token hashes (SHA-256 hex, `gateway/src/auth.rs:43-45`),
   op ids (both spellings accepted today).
6. Event ids are UUID v7 generated **by the emitter** at capture time, so a retried upload is the
   same event (idempotent receipt, [EVENT-SCHEMA.md](EVENT-SCHEMA.md) section 5).

## 3. Time

- `timestamptz` everywhere; the application role runs with `TimeZone = 'UTC'`; display zones are a
  client preference. Wire protocols keep Unix milliseconds; the access layer converts.
- Today `sessions` and `audit` hold Unix seconds, other tables milliseconds (`gateway/src/db.rs:37-38`).
- Events carry `occurred_at` (emitter clock), `received_at` (Hub clock) and the measured skew
  (EVENT-SCHEMA.md section 6).

## 4. Starting list: what was merged or dropped

| Starting-list table(s) | Result | Why |
|---|---|---|
| `roles`, `permissions` | `identity.roles` + `identity.role_permissions` (seeded, read-only) | roles are the fixed set of OD-9 (confirming SC-1); a free permission table invites roles nobody designed |
| `remote_agents` | `infrastructure.machine_links` | connector and headless agent are one library with two run modes (SC-6); a Hub core and Hub-SSH are links too |
| `entity_versions` | dropped: a `rev bigint` column on each synced table, as today (`gateway/src/db.rs:47,63,99`) | a separate version table duplicates the row it versions |
| `event_outbox` + `sync_events` | both kept, split by purpose: `sync_events` is the in-transaction change log for clients; `event_outbox` only for deliveries outside the Hub (webhooks, push, exports) | one table with two consumers mixes retention and retry rules |
| `command_executions` | kept as a **projection** of `activity_events` (start + completion paired) | the most-queried view; the envelope stays in one place |
| `file_operations`, `git_events`, `docker_events`, `system_changes` | merged into `activity.activity_events` as event types, with expression indexes | four copies of the envelope otherwise |
| `ai_prompts`, `ai_responses`, `ai_tool_calls` | merged into `orchestration.ai_messages` (`kind`) | same columns, same access rules, one ordering per agent session |
| `daily_journals`, `troubleshooting_records` | merged into `knowledge.knowledge_entries` (`kind`) | they differ by a date or a machine column only |
| `devices` (starting list) and today's `mobile_devices` | one `identity.devices` with a key algorithm column | resolves [../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):94 (C1) |

Added, because today's data or a TO-BE module needs them: pairing, nonce, preference, service-identity,
membership-client, machine core, sighting, layout cache, group member, enrollment, receipt, batch,
source-stream, entry-source, chunk, embedding, embedding-model, hub-instance and job tables (shown below or in
VECTOR-SEARCH.md).

## 5. Conventions

- Tenant tables: `organization_id uuid NOT NULL REFERENCES identity.organizations(id)`, first
  column of every composite index, RLS policy of section 7.
- **Composite tenant keys (F1).** Foreign-key checks ignore row-level security, and `WITH CHECK`
  looks only at the new row's own `organization_id`. With plain keys an organization A session
  stored a grant pointing at a machine of organization B, and the error for a random id told the
  caller whether an id exists in another tenant (stage F results check 4, gap G-1). Therefore
  every tenant-owned table that is the target of a reference carries `UNIQUE (id, organization_id)`,
  and every reference from a tenant row to another tenant-owned row is
  `FOREIGN KEY (x_id, organization_id) REFERENCES t (id, organization_id)`. **In the sketch below,
  a plain `REFERENCES` between two tenant tables stands for this composite form**; it is written
  out for `machine_grants` (the case the prototype broke) and for the embedding-to-chunk key
  (the case it proved, [VECTOR-SEARCH.md](VECTOR-SEARCH.md) section 3). A nullable reference
  that should be cleared on delete uses `ON DELETE SET NULL (x_id)` (column list, PostgreSQL 15
  and later; run in the final validation, tests F1.46 and F1.47: the reference is cleared and
  `organization_id` stays) so that `organization_id` stays set. References from person-level tables to tenant rows (for example
  `pairing_requests.machine_id`) cannot use this form; M13 lists and reviews them.
- **Final validation: composite keys run (F1).** 43 tests on the revised schema: every
  cross-tenant reference to a machine, machine group, service identity, credential, task, project,
  workspace, client group, terminal session, recording and knowledge chunk was refused with 23503
  for the application role **and** for the superuser, every same-tenant control was accepted, and
  the error for an existing id of another tenant equals the error for a random id (the application
  role's error detail does not even show the key values). Catalog check A.6: all 44 foreign keys
  between tenant tables include `organization_id`.
- **Unique keys include the organization (final validation, F1).** A `UNIQUE` or primary key on
  a tenant table that does not contain `organization_id` answers 23505 ("exists") before the
  composite foreign key can answer 23503, so it tells organization A that a key of B exists. The
  first run showed it: an embedding of A for B's chunk got 23505 from `UNIQUE (chunk_id, model_id)`.
  Therefore every unique key of a tenant table contains `organization_id`
  (`(organization_id, chunk_id, model_id)`, `(organization_id, task_id, attempt_no)`,
  `(organization_id, seen_by, alias)`, `(organization_id, idempotency_key)` on the outbox, and the
  primary keys of `membership_clients`, `machine_group_members`, `task_dependencies` and
  `space_layout_cache`), except a lone random `id` and these reviewed global keys: `core_id`
  (`machines_core`, `machine_cores`), `token_hash`, `op_id`, the audit primary key, `legacy_id` and
  the journal `seq`. Catalog check A.7 enforces it (63 keys checked, PASS). Global natural keys that
  stay are answered neutrally by the API (section 15). The sketch below still shows some old
  forms; `final-postgres/sql/02-schema.sql` has the corrected ones.
- **Emergency access refers to its audit event with the organization (final validation):**
  `FOREIGN KEY (audit_event_id, audit_received_at, organization_id)` to
  `security_audit_events (id, received_at, organization_id)`; check A.6 found the plain form.
- Synced entities: `rev bigint NOT NULL DEFAULT 1` (optimistic concurrency, as today),
  `created_at`, `updated_at`, and `deleted_at` (soft delete for the sync horizon).
- JSON: `jsonb` only where the shape varies by kind (event payloads, capabilities, layout
  snapshots, declared provider capabilities). Lists of fixed words are `text[]`; flags are
  `boolean` (today: JSON text and integers, [../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):87).
- Enumerations: `text` with a `CHECK (… IN (…))`, not `CREATE TYPE … AS ENUM`, so a new value is
  an ordinary migration.
- Partitioned tables (section 8): monthly range on `received_at` (events) or `created_at`;
  the primary key includes the partition column, as PostgreSQL requires.
- IP addresses: `inet` when parseable, else NULL (today `text`, may be empty).

## 6. The schemas

### 6.1 `identity` (C1, C2, C3, C4)

```sql
CREATE TABLE identity.organizations (id uuid PRIMARY KEY, name text NOT NULL, slug text NOT NULL UNIQUE,
  kind text NOT NULL DEFAULT 'standard' CHECK (kind IN ('standard','client')),             -- OD-4 independent client organization
  managing_organization_id uuid REFERENCES identity.organizations,  -- display and switcher grouping only; grants no access (OD-4)
  settings jsonb NOT NULL DEFAULT '{}', created_at timestamptz NOT NULL, updated_at timestamptz NOT NULL, rev bigint NOT NULL DEFAULT 1, deleted_at timestamptz);
CREATE TABLE identity.users (id uuid PRIMARY KEY, username text NOT NULL, display_name text, email text,
  password_hash text,                       -- Argon2id PHC string, copied byte for byte (auth.rs:53-58)
  password_changed_at timestamptz, is_instance_admin boolean NOT NULL DEFAULT false,      -- Instance Administrator (OD-9); no client content
  status text NOT NULL CHECK (status IN ('active','suspended','removed')),
  created_at timestamptz NOT NULL, updated_at timestamptz NOT NULL, rev bigint NOT NULL DEFAULT 1);
CREATE UNIQUE INDEX users_username ON identity.users (lower(username));
CREATE TABLE identity.service_identities (id uuid PRIMARY KEY, organization_id uuid NOT NULL REFERENCES identity.organizations,
  name text NOT NULL, token_hash text NOT NULL UNIQUE, scopes text[] NOT NULL, created_by uuid REFERENCES identity.users,
  created_at timestamptz NOT NULL, expires_at timestamptz NOT NULL, revoked_at timestamptz);
CREATE TABLE identity.roles (code text PRIMARY KEY CHECK (code IN ('owner','admin','operator','viewer','auditor')), rank int NOT NULL);
  -- OD-9 names: owner = Organization Owner, admin = Administrator; Instance Administrator is users.is_instance_admin;
  -- Restricted Service Identity is identity.service_identities (not a role code)
CREATE TABLE identity.emergency_access (id uuid PRIMARY KEY, organization_id uuid NOT NULL REFERENCES identity.organizations,
  user_id uuid NOT NULL REFERENCES identity.users, reason text NOT NULL, scope jsonb NOT NULL,   -- read-only, named resources
  started_at timestamptz NOT NULL, expires_at timestamptz NOT NULL, ended_at timestamptz, audit_event_id uuid NOT NULL);
  -- OD-9: explicit, audited emergency access of an Instance Administrator; visible to the organization's Owner and Auditors; Q12 (2026-12-11): MFA marker and owner-approval state not yet in the schema, design note in section 17
CREATE TABLE identity.role_permissions (role_code text REFERENCES identity.roles, permission text NOT NULL,
  PRIMARY KEY (role_code, permission));       -- seeded from TO-BE section 10; read-only to the app
CREATE TABLE identity.memberships (id uuid PRIMARY KEY, organization_id uuid NOT NULL REFERENCES identity.organizations,
  user_id uuid NOT NULL REFERENCES identity.users, role_code text NOT NULL REFERENCES identity.roles,
  status text NOT NULL CHECK (status IN ('active','suspended')), invited_by uuid REFERENCES identity.users,
  created_at timestamptz NOT NULL, revoked_at timestamptz, rev bigint NOT NULL DEFAULT 1, UNIQUE (organization_id, user_id));
CREATE TABLE identity.membership_clients (membership_id uuid REFERENCES identity.memberships, client_id uuid
  REFERENCES infrastructure.clients, organization_id uuid NOT NULL, PRIMARY KEY (membership_id, client_id));
  -- no row = all clients of the organization
CREATE TABLE identity.invitations (id uuid PRIMARY KEY, organization_id uuid NOT NULL REFERENCES identity.organizations,
  role_code text NOT NULL REFERENCES identity.roles, client_ids uuid[], token_hash text NOT NULL UNIQUE,
  created_by uuid NOT NULL REFERENCES identity.users, created_at timestamptz NOT NULL, expires_at timestamptz NOT NULL,
  accepted_by uuid REFERENCES identity.users, accepted_at timestamptz, revoked_at timestamptz);
CREATE TABLE identity.devices (id uuid PRIMARY KEY, user_id uuid NOT NULL REFERENCES identity.users,
  kind text NOT NULL CHECK (kind IN ('desktop','server','mobile')), form text CHECK (form IN ('phone','tablet','watch')),
  capability_class text NOT NULL CHECK (capability_class IN ('full','handheld','glance')),
  name text NOT NULL, os text NOT NULL, os_version text, model text, arch text, app_version text NOT NULL, connector_version text,
  key_alg text NOT NULL CHECK (key_alg IN ('ed25519','p256')), public_key bytea NOT NULL UNIQUE, public_key_fpr text NOT NULL,
  CHECK ((key_alg = 'ed25519' AND octet_length(public_key) = 32) OR (key_alg = 'p256' AND octet_length(public_key) = 65)),
  prev_public_key bytea, prev_valid_until timestamptz, key_store text NOT NULL, scopes text[] NOT NULL,
  capabilities jsonb NOT NULL DEFAULT '{}', approved_at timestamptz NOT NULL, approved_by_user_id uuid REFERENCES identity.users,
  approved_by_session_hash text, key_rotated_at timestamptz, expires_at timestamptz NOT NULL, last_seen_at timestamptz,
  last_ip inet, reauth_until timestamptz, revoked_at timestamptz, revoked_reason text, created_at timestamptz NOT NULL, rev bigint NOT NULL DEFAULT 1);
CREATE TABLE identity.authentication_sessions (token_hash text PRIMARY KEY,   -- SHA-256 hex of the cookie token
  user_id uuid NOT NULL REFERENCES identity.users, device_id uuid REFERENCES identity.devices,
  assurance text NOT NULL DEFAULT 'password', csrf text NOT NULL, created_at timestamptz NOT NULL,
  last_seen_at timestamptz NOT NULL, expires_at timestamptz NOT NULL, reauth_until timestamptz, user_agent text NOT NULL, address inet, revoked_at timestamptz);
CREATE INDEX sessions_user ON identity.authentication_sessions (user_id) WHERE revoked_at IS NULL;
CREATE TABLE identity.pairing_windows (id uuid PRIMARY KEY, opened_by_user_id uuid REFERENCES identity.users,
  opened_by_session_hash text NOT NULL, code_hash text NOT NULL, created_at timestamptz NOT NULL,
  expires_at timestamptz NOT NULL, failures int NOT NULL DEFAULT 0, closed_at timestamptz);
CREATE TABLE identity.pairing_requests (id uuid PRIMARY KEY, window_id uuid NOT NULL REFERENCES identity.pairing_windows,
  public_key bytea NOT NULL, public_key_fpr text NOT NULL, nonce text NOT NULL UNIQUE, name text NOT NULL, kind text NOT NULL,
  os text NOT NULL, arch text NOT NULL, app_version text NOT NULL, connector_version text NOT NULL, key_store text NOT NULL,
  core_id text NOT NULL, core_name text NOT NULL, core_version text NOT NULL, mobile jsonb, source_ip inet,
  created_at timestamptz NOT NULL, expires_at timestamptz NOT NULL,
  state text NOT NULL CHECK (state IN ('pending','approved','denied','expired','claimed')), deny_reason text,
  device_id uuid REFERENCES identity.devices, machine_id uuid REFERENCES infrastructure.machines);
CREATE TABLE identity.device_request_nonces (device_id uuid REFERENCES identity.devices, nonce text, expires_at timestamptz NOT NULL, PRIMARY KEY (device_id, nonce));
CREATE INDEX device_nonces_expiry ON identity.device_request_nonces (expires_at);
CREATE TABLE identity.user_preferences (user_id uuid REFERENCES identity.users, key text, value jsonb NOT NULL, rev bigint NOT NULL,
  updated_at timestamptz NOT NULL, updated_by text NOT NULL, PRIMARY KEY (user_id, key));   -- today's prefs, per-key compare-and-set
```

| Table | Tenant column | Used by | Note |
|---|---|---|---|
| organizations | `id` itself | C2 | RLS: `id` in the caller's organizations |
| users, devices, authentication_sessions, pairing_*, device_request_nonces, user_preferences | none: a person spans organizations | C1, C4 | RLS on `user_id` = caller, plus Admin read through membership (section 7.3). Whether an Admin of one organization may revoke a device also used for another: left open |
| service_identities, memberships, membership_clients, invitations | `organization_id` | C1, C2, C3 | `token_hash` = SHA-256; the token is shown once |
| roles, role_permissions | none (reference data) | C3 | SELECT only for every role |

### 6.2 `infrastructure` (C2, C5, C6, C7 references, E3, E4, E9)

```sql
CREATE TABLE infrastructure.clients (id uuid PRIMARY KEY, organization_id uuid NOT NULL REFERENCES identity.organizations,
  name text NOT NULL, settings jsonb NOT NULL DEFAULT '{}', created_at timestamptz NOT NULL, rev bigint NOT NULL DEFAULT 1, deleted_at timestamptz,
  UNIQUE (id, organization_id));                                     -- F1: target of composite keys (sql/02-schema.sql)
-- F5: the earlier sketch put "created_at ..., rev ..., deleted_at ...);" inside a "--" comment, so the
-- statement did not parse (stage F results check 3, defect D-1). Statement as run in sql/02-schema.sql:
CREATE TABLE infrastructure.workspaces (id uuid PRIMARY KEY, organization_id uuid NOT NULL REFERENCES identity.organizations,
  client_id uuid REFERENCES infrastructure.clients, name text NOT NULL,
  kind text NOT NULL DEFAULT 'shared' CHECK (kind IN ('shared','personal')), owner_user_id uuid REFERENCES identity.users,
  history_authorized_by uuid, history_authorized_at timestamptz,
  created_at timestamptz NOT NULL, rev bigint NOT NULL DEFAULT 1, deleted_at timestamptz);
  -- kind 'personal': OD-1 personal workspace, owner_user_id set. history_authorized_at: OD-1, structured
  -- command and AI prompt history start only after this. client_id: composite with organization_id (F1)
CREATE TABLE infrastructure.projects (id uuid PRIMARY KEY, organization_id uuid NOT NULL, workspace_id uuid NOT NULL
  REFERENCES infrastructure.workspaces, name text NOT NULL, repository_refs jsonb NOT NULL DEFAULT '[]',
  created_at timestamptz NOT NULL, rev bigint NOT NULL DEFAULT 1, deleted_at timestamptz);
CREATE TABLE infrastructure.machines (id uuid PRIMARY KEY, organization_id uuid NOT NULL, client_id uuid REFERENCES infrastructure.clients,
  owner_user_id uuid REFERENCES identity.users,             -- set for a private machine (TO-BE section 8)
  owner_device_id uuid REFERENCES identity.devices, display_name text NOT NULL,
  role text NOT NULL CHECK (role IN ('hub-container','desktop','server','nas-host','ssh-server')),
  route text NOT NULL CHECK (route IN ('hub-core','hub-ssh','connector','agent','none')),
  core_id text CHECK (core_id ~ '^[0-9a-f]{32}$'), core_name text, core_version text, os text, arch text, hostname text,
  app_version text, capabilities jsonb NOT NULL DEFAULT '{}', roots jsonb NOT NULL DEFAULT '[]',
  state text NOT NULL DEFAULT 'offline', state_since timestamptz, why text, identity_note text,
  reviewed boolean NOT NULL DEFAULT false, created_at timestamptz NOT NULL, last_seen_at timestamptz, rev bigint NOT NULL DEFAULT 1, deleted_at timestamptz,
  UNIQUE (id, organization_id));                                     -- F1: target of composite keys (sql/02-schema.sql)
CREATE UNIQUE INDEX machines_core ON infrastructure.machines (core_id) WHERE deleted_at IS NULL AND core_id IS NOT NULL;
CREATE TABLE infrastructure.machine_cores (core_id text PRIMARY KEY, organization_id uuid NOT NULL,
  machine_id uuid NOT NULL REFERENCES infrastructure.machines, first_seen_at timestamptz NOT NULL, last_seen_at timestamptz NOT NULL, retired_at timestamptz);
CREATE TABLE infrastructure.machine_sightings (id uuid PRIMARY KEY, organization_id uuid NOT NULL,
  seen_by uuid NOT NULL REFERENCES infrastructure.machines, alias text NOT NULL, core_id text, host text, target text,
  version text, state text, last_seen_at timestamptz NOT NULL, status text NOT NULL CHECK (status IN ('new','linked','ignored','imported')),
  linked_machine_id uuid REFERENCES infrastructure.machines, UNIQUE (seen_by, alias));
CREATE TABLE infrastructure.space_layout_cache (machine_id uuid PRIMARY KEY REFERENCES infrastructure.machines,
  organization_id uuid NOT NULL, core_id text NOT NULL, version bigint NOT NULL, value jsonb NOT NULL,
  sha256 text NOT NULL, fetched_at timestamptz NOT NULL);     -- today's workspace_cache; "space" per SC-4 (decided, Q7a 2026-12-11)
CREATE TABLE infrastructure.machine_groups (id uuid PRIMARY KEY, organization_id uuid NOT NULL, client_id uuid,
  name text NOT NULL, created_at timestamptz NOT NULL, rev bigint NOT NULL DEFAULT 1, deleted_at timestamptz,
  UNIQUE (id, organization_id));                                     -- F1
CREATE TABLE infrastructure.machine_group_members (group_id uuid REFERENCES infrastructure.machine_groups,
  machine_id uuid REFERENCES infrastructure.machines, organization_id uuid NOT NULL, PRIMARY KEY (group_id, machine_id));
CREATE TABLE infrastructure.machine_grants (id uuid PRIMARY KEY, organization_id uuid NOT NULL,
  machine_id uuid, machine_group_id uuid,
  FOREIGN KEY (machine_id, organization_id) REFERENCES infrastructure.machines (id, organization_id),             -- F1: the plain key accepted
  FOREIGN KEY (machine_group_id, organization_id) REFERENCES infrastructure.machine_groups (id, organization_id), -- org B's machine (G-1); this
  -- composite form for grants was not run in stage F (the same form for embeddings was, and refused the cross-tenant row)
  grantee_user_id uuid REFERENCES identity.users, grantee_service_identity_id uuid REFERENCES identity.service_identities,
  capabilities text[] NOT NULL CHECK (capabilities <@ ARRAY['view','arrange','control','start','end','files','git',
    'commit','agent_answer','vault_use','files_write','tasks','approve','nas_admin']),            -- SC-3
  issued_by uuid NOT NULL REFERENCES identity.users, issued_at timestamptz NOT NULL, expires_at timestamptz,
  revoked_at timestamptz, reason text, rev bigint NOT NULL DEFAULT 1, CHECK (num_nonnulls(machine_id, machine_group_id) = 1),
  CHECK (num_nonnulls(grantee_user_id, grantee_service_identity_id) = 1));
-- 0018 (M14-S2, Q13): nas_admin stands alone in its grant and always has expires_at (CHECK nas_admin_alone_and_ending)
CREATE INDEX grants_lookup ON infrastructure.machine_grants (organization_id, grantee_user_id, machine_id) WHERE revoked_at IS NULL;
CREATE TABLE infrastructure.machine_links (id uuid PRIMARY KEY, organization_id uuid NOT NULL, machine_id uuid NOT NULL REFERENCES infrastructure.machines,
  link_kind text NOT NULL CHECK (link_kind IN ('hub-core','hub-ssh','connector','agent')),
  device_id uuid REFERENCES identity.devices,       -- a paired desktop keeps its device key for both roles (SC-6, decided Q7c 2026-12-11)
  machine_public_key bytea, machine_key_fpr text, agent_version text, last_heartbeat_at timestamptz, created_at timestamptz NOT NULL, revoked_at timestamptz);
CREATE TABLE infrastructure.enrollment_requests (id uuid PRIMARY KEY, organization_id uuid NOT NULL, client_id uuid,
  token_hash text NOT NULL UNIQUE, created_by uuid NOT NULL, created_at timestamptz NOT NULL, expires_at timestamptz NOT NULL,
  used_at timestamptz, machine_public_key bytea, state text NOT NULL, decided_by uuid, decided_at timestamptz, machine_id uuid REFERENCES infrastructure.machines);
CREATE TABLE infrastructure.credential_references (id uuid PRIMARY KEY, organization_id uuid NOT NULL, client_id uuid,
  kind text NOT NULL, label text NOT NULL, public_key text, fingerprint text NOT NULL,
  vault_item_id uuid NOT NULL,          -- points into the vault's own store; never the secret itself
  created_by uuid NOT NULL, created_at timestamptz NOT NULL, rotated_at timestamptz, revoked_at timestamptz);
CREATE TABLE infrastructure.ssh_connections (id uuid PRIMARY KEY, organization_id uuid NOT NULL,
  machine_id uuid NOT NULL REFERENCES infrastructure.machines, mode text NOT NULL CHECK (mode IN ('A','B')),
  hub_alias text, host text, port int, username text, jump_connection_id uuid REFERENCES infrastructure.ssh_connections,
  host_key_fpr text, host_key_confirmed_at timestamptz, credential_reference_id uuid REFERENCES infrastructure.credential_references,
  relay_link_id uuid REFERENCES infrastructure.machine_links, rev bigint NOT NULL DEFAULT 1);
CREATE TABLE infrastructure.nas_connections (id uuid PRIMARY KEY, organization_id uuid NOT NULL, client_id uuid,
  machine_id uuid NOT NULL REFERENCES infrastructure.machines, collector text NOT NULL, endpoint jsonb NOT NULL,
  credential_reference_id uuid REFERENCES infrastructure.credential_references, read_only boolean NOT NULL DEFAULT true, last_poll_at timestamptz, status text);
```

| Table | Used by | Milestone (GAP-ANALYSIS) | Note |
|---|---|---|---|
| clients, workspaces, projects | C2 | M17 (schema M13) | "workspace" is the tenancy level, never a terminal space (SC-4; decided by Q7a, owner 2026-12-11) |
| machines, machine_cores, machine_sightings, space_layout_cache | C5, E2 | M13 (migrated rows) | today's columns kept; `client_id`, `owner_user_id` new ([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):95, C2) |
| machine_groups, machine_group_members, machine_grants | C3, C5 | M14 | grants are the step 4 of the authorization chain (TO-BE section 9) |
| machine_links, enrollment_requests | C6, E4 | M16 | |
| credential_references, ssh_connections, nas_connections | C7, E3, E5, E9 | M15, M20 | **no secret column**. The vault's ciphertext lives in a store reachable only by the vault role (section 7.2); its design is the vault file of stage D, not this one |

Hub-SSH targets (host, user) are **not** in `gateway.db`: they live in the Hub core and the `home`
volume (`gateway/src/import.rs:16-18`; `deployment/self-host/compose.yaml:61`); `host` may be NULL.

### 6.3 `synchronization` (C8)

```sql
CREATE TABLE synchronization.sync_events (id uuid NOT NULL, created_at timestamptz NOT NULL,
  organization_id uuid NOT NULL, txid xid8 NOT NULL DEFAULT pg_current_xact_id(), seq bigint,   -- seq set by the publisher
  topic text NOT NULL, entity_type text NOT NULL, entity_id uuid NOT NULL, rev bigint NOT NULL,
  op text NOT NULL CHECK (op IN ('upsert','delete')), payload jsonb NOT NULL,    -- metadata only, never input or prompts
  PRIMARY KEY (id, created_at)) PARTITION BY RANGE (created_at);
CREATE INDEX sync_events_cursor ON synchronization.sync_events (organization_id, seq) WHERE seq IS NOT NULL;
CREATE INDEX sync_events_unpublished ON synchronization.sync_events (txid) WHERE seq IS NULL;
CREATE TABLE synchronization.sync_cursors (id uuid PRIMARY KEY, organization_id uuid NOT NULL,
  subscriber_kind text NOT NULL CHECK (subscriber_kind IN ('device','session','service')), subscriber_id text NOT NULL,
  last_seq bigint NOT NULL, updated_at timestamptz NOT NULL, UNIQUE (organization_id, subscriber_kind, subscriber_id));
CREATE TABLE synchronization.deletion_tombstones (organization_id uuid NOT NULL, entity_type text NOT NULL,
  entity_id uuid NOT NULL, rev bigint NOT NULL, deleted_at timestamptz NOT NULL, deleted_by uuid,
  PRIMARY KEY (entity_type, entity_id));                  -- hard deletes only; soft deletes use deleted_at
CREATE TABLE synchronization.event_outbox (id uuid PRIMARY KEY, organization_id uuid NOT NULL,
  destination text NOT NULL CHECK (destination IN ('webhook','push','second_brain','export')), destination_id uuid,
  idempotency_key text NOT NULL UNIQUE, payload jsonb NOT NULL, created_at timestamptz NOT NULL,
  available_at timestamptz NOT NULL, attempts int NOT NULL DEFAULT 0, locked_until timestamptz, delivered_at timestamptz, last_error text);
CREATE INDEX outbox_ready ON synchronization.event_outbox (available_at) WHERE delivered_at IS NULL;
CREATE TABLE synchronization.operation_receipts (op_id text PRIMARY KEY, organization_id uuid, actor text NOT NULL,
  machine_id uuid, kind text NOT NULL, created_at timestamptz NOT NULL, status text NOT NULL, result jsonb,
  payload_sha256 text NOT NULL);                         -- today's op_log; kept 24 h (limits OP_DEDUPE_MS)
```

**Ordering of `sync_events`.** A sequence number given at insert can commit after a larger one,
and a reader that already passed it would skip it. So rows are inserted with `seq` NULL and the
current transaction id; one publisher assigns `seq` only to rows whose `txid` is older than the
oldest transaction still running (`pg_snapshot_xmin(pg_current_snapshot())`), in `(txid, id)`
order. Readers page by `seq`. A cursor older than the retained log gets a snapshot, as `rea-sync.v1`
does today ([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):104, D1; this reverses
ADR-17, `docs/ARCHITECTURE-DECISIONS.md:237`, and needs its superseding ADR). The functions named
are documented system functions; behaviour under load is **NOT CONFIRMED** (stage F / M14 test).
[../architecture/DATA-PLANE.md](../architecture/DATA-PLANE.md) section 5 describes one outbox feeding
the bus, indexer and webhooks: here that is `sync_events` (in-Hub consumers, sequenced) plus
`event_outbox` (external deliveries with retries); the indexer follows `activity_events.ingest_seq`.

### 6.4 `activity` (D1, D2, D3, D4)

```sql
CREATE TABLE activity.activity_events (event_id uuid NOT NULL, received_at timestamptz NOT NULL,
  occurred_at timestamptz NOT NULL, clock_quality text NOT NULL CHECK (clock_quality IN ('ok','skewed','unknown')),
  clock_skew_ms bigint,   -- F5: int overflowed past 24.8 days (22003, stage F check 8); a reset clock can be years off
  schema_version smallint NOT NULL, event_type text NOT NULL, organization_id uuid NOT NULL, client_id uuid, workspace_id uuid, project_id uuid,
  actor_user_id uuid, actor_service_id uuid, source_device_id uuid, execution_machine_id uuid, attribution jsonb NOT NULL,
  terminal_session_id uuid, agent_session_id uuid, workflow_run_id uuid, task_id uuid, approval_id uuid,
  trace_id text, span_id text, parent_span_id text, source_stream text NOT NULL, source_epoch text NOT NULL, source_seq bigint NOT NULL,
  capture_method text NOT NULL, status text NOT NULL, redaction_applied boolean NOT NULL,
  payload jsonb NOT NULL, search_text text,          -- built from the redacted payload only
  search_tsv tsvector GENERATED ALWAYS AS (to_tsvector('simple', coalesce(search_text, ''))) STORED,
  batch_id uuid NOT NULL, ingest_seq bigint,       -- per organization, set by the publisher as sync_events.seq
  PRIMARY KEY (organization_id, event_id, received_at)) PARTITION BY RANGE (received_at);   -- final validation (F3)
CREATE INDEX ae_org_time ON activity.activity_events (organization_id, occurred_at DESC);
CREATE INDEX ae_machine ON activity.activity_events (organization_id, execution_machine_id, occurred_at DESC);
CREATE INDEX ae_type ON activity.activity_events (organization_id, event_type, occurred_at DESC);
CREATE INDEX ae_source ON activity.activity_events (organization_id, source_stream, source_epoch, source_seq);  -- look-up only; cannot be
  -- UNIQUE on the partitioned table (0A000: the partition key must be in it), so de-duplication lives in event_receipts (F3)
CREATE INDEX ae_ingest ON activity.activity_events (organization_id, ingest_seq) WHERE ingest_seq IS NOT NULL;
CREATE INDEX ae_fts ON activity.activity_events USING gin (search_tsv);
CREATE INDEX ae_git_repo ON activity.activity_events ((payload->>'repository')) WHERE event_type LIKE 'git.%';
-- F3: receipt table (unpartitioned, carries the source triple), organization_id in BOTH keys. Final validation
-- (decides the earlier open question): the primary key is (organization_id, event_id), because event ids are chosen
-- by the emitter. The same 100 event ids, stream name, epoch and seqs sent by org A and org B were stored in both;
-- a retry in either org was suppressed; 8 parallel sessions (4 per org) stored each event exactly once per org.
CREATE TABLE activity.event_receipts (organization_id uuid NOT NULL, event_id uuid NOT NULL, received_at timestamptz NOT NULL, batch_id uuid NOT NULL,
  source_stream text NOT NULL, source_epoch text NOT NULL, source_seq bigint NOT NULL,
  PRIMARY KEY (organization_id, event_id),
  UNIQUE (organization_id, source_stream, source_epoch, source_seq));
CREATE TABLE activity.source_streams (organization_id uuid NOT NULL, source_stream text NOT NULL, source_epoch text NOT NULL,
  machine_id uuid NOT NULL, high_water_seq bigint NOT NULL, last_seen_at timestamptz NOT NULL,
  PRIMARY KEY (organization_id, source_stream, source_epoch),          -- gap detection; F3: organization_id in the key
  FOREIGN KEY (machine_id, organization_id) REFERENCES infrastructure.machines (id, organization_id));
  -- final validation: the stream is bound to the machine that first used it (the emitter the Hub authenticated);
  -- another machine on the same stream is refused (E_STREAM_NOT_BOUND); a machine of another org fails the key.
  -- Ingestion takes rows in (stream, epoch, seq) order so overlapping concurrent batches wait instead of deadlocking.
CREATE TABLE activity.event_batches (id uuid PRIMARY KEY, organization_id uuid NOT NULL, source_stream text NOT NULL,
  received_at timestamptz NOT NULL, event_count int NOT NULL, merkle_root bytea NOT NULL,
  prev_batch_hash bytea, batch_hash bytea NOT NULL);                   -- tamper evidence per organization chain
CREATE TABLE activity.security_audit_events (id uuid NOT NULL, received_at timestamptz NOT NULL,
  occurred_at timestamptz NOT NULL, organization_id uuid,               -- NULL: instance-level event (Hub settings)
  event_type text NOT NULL, outcome text NOT NULL CHECK (outcome IN ('success','failure','denied')),
  actor_kind text NOT NULL CHECK (actor_kind IN ('user','device','service','system','unknown')),
  actor_user_id uuid, actor_device_id uuid, actor_service_id uuid, session_ref text,
  machine_id uuid, source_ip inet, detail jsonb NOT NULL, legacy_detail text,   -- source_ip is outside the hash (EVENT-SCHEMA 9)
  chain_seq bigint NOT NULL, prev_hash bytea, row_hash bytea NOT NULL, PRIMARY KEY (id, received_at)) PARTITION BY RANGE (received_at);
CREATE UNIQUE INDEX sae_chain ON activity.security_audit_events (organization_id, chain_seq, received_at);
CREATE TABLE activity.terminal_sessions (id uuid PRIMARY KEY, organization_id uuid NOT NULL, machine_id uuid NOT NULL,
  core_id text, terminal_address text, started_at timestamptz NOT NULL, ended_at timestamptz,
  started_by_user_id uuid, source_device_id uuid, agent_session_id uuid, program text, end_reason text, recording_id uuid);
CREATE TABLE activity.command_executions (id uuid NOT NULL, started_at timestamptz NOT NULL,
  organization_id uuid NOT NULL, client_id uuid, terminal_session_id uuid, execution_machine_id uuid NOT NULL,
  actor_user_id uuid, source_device_id uuid, agent_session_id uuid, task_id uuid,
  command_redacted text NOT NULL, cwd text, ended_at timestamptz, duration_ms bigint, exit_code int,
  capture_method text NOT NULL, started_event_id uuid NOT NULL, completed_event_id uuid,
  search_tsv tsvector GENERATED ALWAYS AS (to_tsvector('simple', command_redacted)) STORED, PRIMARY KEY (id, started_at)) PARTITION BY RANGE (started_at);
CREATE TABLE activity.session_recordings (id uuid PRIMARY KEY, organization_id uuid NOT NULL,
  terminal_session_id uuid NOT NULL REFERENCES activity.terminal_sessions, policy_id uuid NOT NULL, policy_version int NOT NULL,
  object_key text NOT NULL, object_sha256 text, size_bytes bigint, encryption_key_id text NOT NULL, format text NOT NULL,
  started_at timestamptz NOT NULL, ended_at timestamptz, status text NOT NULL, retention_until timestamptz, legal_hold boolean NOT NULL DEFAULT false);
```

- Security audit, operational activity and diagnostic logs are three stores: the first two are
  tables here; diagnostic logs stay `tracing` output and are never written to the database
  (master prompt section 16 asks them to be kept apart).
- **Tamper evidence.** `security_audit_events`: a hash chain per organization (and one for
  instance events): `row_hash = SHA-256(prev_hash || canonical JSON of the row)`, written under a
  per-chain advisory lock (low volume). `activity_events`: one Merkle root per ingestion batch,
  batches chained per organization, because a per-row chain would serialize all ingestion. A
  daily checkpoint (last hashes) is copied into `platform.backup_records`. Signing the checkpoint
  with a dedicated audit key (never `hub.key`, TO-BE section 6) is left open.
- Recording bytes are in object storage (TO-BE section 7); only metadata is here.
- **Open item F2: GIN indexes and row-level security** (stage F results checks 6 and 9, finding
  F-2). The operators behind JSONB containment, jsonpath and full-text match (`jsonb_contains`,
  `jsonb_path_exists_opr`, `ts_match_vq`) are not `LEAKPROOF` (`uuid_eq` is). Under RLS the
  planner must apply the policy before such a condition, so `optermix_app` does **not** use the
  GIN indexes `ae_fts`, the payload GIN index and `chunks_fts`. Measured for 30 rare rows in an
  organization of 24,000 events: superuser with an explicit organization filter, GIN index,
  70 buffers, 0.42 ms; `optermix_app` under RLS, organization index then filter over 24,000 rows,
  3,847 buffers, 86 ms; same answer (30). Fast enough at this size, not at millions of rows per
  tenant. The B-tree expression index `ae_git_repo` was used. Candidate patterns, **none tested**:
  (a) filter on indexed tenant columns first, or partition or index by tenant; (b) a reviewed
  `SECURITY DEFINER` search function with an explicit tenant predicate and pinned `search_path`;
  (c) mark specific operators `LEAKPROOF` after review. To be measured at volume and decided in
  M13 (schema) and M18 (activity search).
  **Final validation: measured at 2,000,000 events (40 organizations, the largest with 1,001,379),
  results section 8 of [../../docs/milestones/M11/evidence/final-postgres/RESULTS.md](../../docs/milestones/M11/evidence/final-postgres/RESULTS.md).** As `optermix_app` under forced RLS a rare word in the large
  organization took 471 ms (96,468 buffers, 1,001,359 rows filtered) and a rare JSONB value 512 ms,
  against 0.04-0.05 ms for the superuser baseline; 11 ms in an organization of 11,344 rows. Recent
  rows of a common word stay fast (0.14-0.18 ms). Pattern (b), a reviewed `SECURITY DEFINER`
  function owned by `optermix_search` (NOLOGIN, NOBYPASSRLS; its own policy `USING (true)`; the
  tenant and client predicates written in from `read_org()` / `visible_clients()`), used the GIN
  index: 52.8 ms, and **0.45-0.49 ms with a composite `btree_gin` index
  `(organization_id, search_tsv)`**; an administrator without membership and a caller without
  context got 0 rows from it. Pattern (c) also worked (0.23-0.43 ms) but is a superuser catalog
  change for every role and is lost on a new cluster. A per-tenant partial index is not used under
  RLS (run-time organization). **Proposal for M13 (decision stays M13/M18):** pattern (b) with
  composite `btree_gin` indexes for every RLS-filtered full-text or JSONB search, each function
  reviewed and covered by the negative tests of section 14 item 14; the plain RLS path only for
  queries that walk a tenant-leading B-tree (recent rows, counts by type). Remaining limit: the
  cost of the plain RLS path grows with the organization's size, not with the matches.
  **Built 2026-12-23 (M13-S9):** pattern (b) in `gateway/migrations/0007_knowledge_and_search.sql`; measurement and limits in
  `docs/milestones/M13/M13-S9-KNOWLEDGE.md`. M18 decides its use for activity search.

### 6.5 `orchestration` (O1 to O6, E7)

```sql
CREATE TABLE orchestration.agent_providers (id uuid PRIMARY KEY, code text NOT NULL, version text NOT NULL,
  declared_capabilities jsonb NOT NULL, evidence_ref text, created_at timestamptz NOT NULL, UNIQUE (code, version));
CREATE TABLE orchestration.agent_instances (id uuid PRIMARY KEY, organization_id uuid NOT NULL, machine_id uuid NOT NULL,
  provider_id uuid NOT NULL REFERENCES orchestration.agent_providers, detected_at timestamptz NOT NULL, status text NOT NULL);
CREATE TABLE orchestration.agent_sessions (id uuid PRIMARY KEY, organization_id uuid NOT NULL,
  agent_instance_id uuid NOT NULL REFERENCES orchestration.agent_instances, terminal_session_id uuid, task_id uuid,
  started_by_user_id uuid, started_at timestamptz NOT NULL, ended_at timestamptz, status text NOT NULL);
CREATE TABLE orchestration.workflows (id uuid PRIMARY KEY, organization_id uuid NOT NULL, name text NOT NULL,
  version int NOT NULL, definition jsonb NOT NULL, created_by uuid NOT NULL, created_at timestamptz NOT NULL, UNIQUE (organization_id, name, version));
CREATE TABLE orchestration.workflow_runs (id uuid PRIMARY KEY, organization_id uuid NOT NULL,
  workflow_id uuid NOT NULL REFERENCES orchestration.workflows, project_id uuid, started_by uuid, state text NOT NULL,
  started_at timestamptz NOT NULL, ended_at timestamptz, trace_id text);
CREATE TABLE orchestration.tasks (id uuid PRIMARY KEY, organization_id uuid NOT NULL, client_id uuid, project_id uuid,
  workflow_run_id uuid REFERENCES orchestration.workflow_runs, parent_task_id uuid REFERENCES orchestration.tasks,
  created_by_user_id uuid, created_by_service_identity_id uuid, provider_id uuid, requested_machine_id uuid,
  assigned_machine_id uuid, step_class text NOT NULL, priority int NOT NULL DEFAULT 0,
  state text NOT NULL CHECK (state IN ('CREATED','QUEUED','ASSIGNED','RUNNING','WAITING_APPROVAL','WAITING_DEPENDENCY',
    'RETRY_SCHEDULED','SUCCEEDED','FAILED','CANCELLED','TIMED_OUT','UNKNOWN')),
  available_at timestamptz NOT NULL, lease_owner text, lease_expires_at timestamptz, fencing_token bigint NOT NULL DEFAULT 0,
  idempotency_key text NOT NULL, attempt_count int NOT NULL DEFAULT 0, max_attempts int NOT NULL, timeout_s int,
  result_summary text, created_at timestamptz NOT NULL, updated_at timestamptz NOT NULL, rev bigint NOT NULL DEFAULT 1, UNIQUE (organization_id, idempotency_key));
CREATE INDEX tasks_ready ON orchestration.tasks (priority DESC, available_at) WHERE state = 'QUEUED';
CREATE TABLE orchestration.task_dependencies (task_id uuid REFERENCES orchestration.tasks, depends_on uuid
  REFERENCES orchestration.tasks, organization_id uuid NOT NULL, PRIMARY KEY (task_id, depends_on));
CREATE TABLE orchestration.task_attempts (id uuid PRIMARY KEY, organization_id uuid NOT NULL,
  task_id uuid NOT NULL REFERENCES orchestration.tasks, attempt_no int NOT NULL, fencing_token bigint NOT NULL,
  machine_id uuid, agent_session_id uuid, started_at timestamptz, ended_at timestamptz,
  outcome text CHECK (outcome IN ('succeeded','failed','timed_out','cancelled','unknown')), reconcile_note text, UNIQUE (task_id, attempt_no));
CREATE TABLE orchestration.approval_policies (id uuid PRIMARY KEY, organization_id uuid NOT NULL, client_id uuid,
  version int NOT NULL, rules jsonb NOT NULL, created_by uuid NOT NULL, created_at timestamptz NOT NULL, superseded_at timestamptz);
CREATE TABLE orchestration.approvals (id uuid PRIMARY KEY, organization_id uuid NOT NULL, task_id uuid, agent_session_id uuid,
  machine_id uuid NOT NULL, action_kind text NOT NULL, action_summary_redacted text NOT NULL, scope jsonb NOT NULL,
  addressed_to_user_id uuid, requested_at timestamptz NOT NULL, expires_at timestamptz NOT NULL,
  decision text CHECK (decision IN ('approved','denied','expired')), decided_by_user_id uuid, decided_via_device_id uuid, decided_at timestamptz);
CREATE TABLE orchestration.ai_messages (id uuid NOT NULL, created_at timestamptz NOT NULL, organization_id uuid NOT NULL,
  client_id uuid, agent_session_id uuid NOT NULL, task_id uuid, seq_in_session int NOT NULL,
  kind text NOT NULL CHECK (kind IN ('prompt','response','tool_call','tool_result')), actor_user_id uuid,
  body_redacted text, body_object_key text, tool_name text, tool_args_redacted jsonb, redaction_applied boolean NOT NULL,
  event_id uuid, search_tsv tsvector GENERATED ALWAYS AS (to_tsvector('simple', coalesce(body_redacted, ''))) STORED,
  PRIMARY KEY (id, created_at)) PARTITION BY RANGE (created_at);
CREATE TABLE orchestration.ai_usage (id uuid PRIMARY KEY, organization_id uuid NOT NULL, agent_session_id uuid, task_id uuid,
  provider_id uuid, model text, input_tokens bigint, output_tokens bigint, reported_cost numeric,
  source text NOT NULL CHECK (source IN ('provider_reported','not_reported')), period_start timestamptz, period_end timestamptz);
CREATE TABLE orchestration.task_artifacts (id uuid PRIMARY KEY, organization_id uuid NOT NULL,
  task_id uuid NOT NULL REFERENCES orchestration.tasks, kind text NOT NULL, object_key text NOT NULL,
  sha256 text NOT NULL, size_bytes bigint NOT NULL, media_type text, created_at timestamptz NOT NULL, retention_until timestamptz);
```

Used by O1 to O6 and E7; milestones M22, M23. States and leases: [../architecture/ORCHESTRATION-PLANE.md](../architecture/ORCHESTRATION-PLANE.md)
sections 4 and 7. `ai_usage.source` never claims a figure a provider does not report (SD-9). **M11 final corrections (2026-12-11):** edge conditions, template versions, agent templates, pinned sources, worktrees, artifacts, schedules, machine limits, provider detection, usage counters and approval bindings add columns and tables in section 16.

### 6.6 `knowledge` (K1 to K5)

```sql
CREATE TABLE knowledge.knowledge_entries (id uuid PRIMARY KEY, organization_id uuid NOT NULL, client_id uuid,
  project_id uuid, machine_id uuid, kind text NOT NULL CHECK (kind IN ('journal','troubleshooting','summary','note','command_recipe')),
  title text NOT NULL, body_md text NOT NULL, generated boolean NOT NULL, generated_by_model text, journal_date date,
  visibility text NOT NULL, created_at timestamptz NOT NULL, updated_at timestamptz NOT NULL, deleted_at timestamptz, rev bigint NOT NULL DEFAULT 1);
CREATE TABLE knowledge.knowledge_entry_sources (entry_id uuid REFERENCES knowledge.knowledge_entries, event_id uuid NOT NULL,
  event_received_at timestamptz NOT NULL, organization_id uuid NOT NULL, PRIMARY KEY (entry_id, event_id));
  -- logical reference: no FK into the partitioned event table, so partitions can be dropped by retention
CREATE TABLE knowledge.knowledge_relationships (from_entry_id uuid REFERENCES knowledge.knowledge_entries,
  to_entry_id uuid REFERENCES knowledge.knowledge_entries, relation text NOT NULL, organization_id uuid NOT NULL, PRIMARY KEY (from_entry_id, to_entry_id, relation));
CREATE TABLE knowledge.second_brain_sync (id uuid PRIMARY KEY, organization_id uuid NOT NULL,
  service_identity_id uuid NOT NULL REFERENCES identity.service_identities, destination text NOT NULL,
  export_cursor text, deletion_cursor text, last_run_at timestamptz, status text NOT NULL);
-- knowledge_chunks, knowledge_embeddings, embedding_models: VECTOR-SEARCH.md section 3
```

`generated = true` marks a summary as generated, never as execution evidence (master prompt
section 22). Milestone M26, schema fields from M13 ([../system-map/GAP-ANALYSIS.md](../system-map/GAP-ANALYSIS.md):86).

### 6.7 `platform` (C9, C10, D6, D7)

```sql
CREATE TABLE platform.hub_instance (id smallint PRIMARY KEY CHECK (id = 1), hub_id uuid NOT NULL, name text NOT NULL,
  public_key bytea NOT NULL CHECK (octet_length(public_key) = 32),  -- hub.key stays a file; only its public half here
  connectors_enabled boolean NOT NULL, mobile_enabled boolean NOT NULL, created_at timestamptz NOT NULL, rev bigint NOT NULL);
CREATE TABLE platform.retention_policies (id uuid PRIMARY KEY, organization_id uuid, client_id uuid, workspace_id uuid, data_class text NOT NULL,
  keep_days int,                  -- NULL = no automatic expiry (OD-7: knowledge entries, journals; Keep Forever archive)
  floor_days int NOT NULL, hot_days int, warm_days int,          -- storage lifecycle hot, warm, cold archive (OD-7)
  keep_forever boolean NOT NULL DEFAULT false,                   -- authorized personal history only (OD-7)
  version int NOT NULL, created_by uuid, created_at timestamptz NOT NULL,
  superseded_at timestamptz, CHECK (keep_days IS NULL OR keep_days >= floor_days));
  -- seeded defaults (OD-7): security_audit 1095; command_history, ai_prompt_history, ai_task_history, nas_maintenance 1825;
  -- terminal_recording 90; infrastructure_metrics 180; knowledge_entry, daily_journal NULL; Q8 (2026-12-11): operational_activity 1825, security_audit floor_days >= 365, task artifacts project lifetime + 90 (section 17)
CREATE TABLE platform.storage_quotas (organization_id uuid NOT NULL, store text NOT NULL, limit_bytes bigint NOT NULL,
  warn_at_percent int NOT NULL DEFAULT 80, used_bytes bigint NOT NULL DEFAULT 0, measured_at timestamptz,
  PRIMARY KEY (organization_id, store));                         -- quota monitoring and warnings (OD-7)
CREATE TABLE platform.recording_policies (id uuid PRIMARY KEY, organization_id uuid NOT NULL, client_id uuid, machine_id uuid,
  workspace_id uuid, terminal_session_id uuid,                   -- OD-1: workspace, client, machine and session level
  data_class text NOT NULL CHECK (data_class IN ('command_history','ai_prompt_history','terminal_output')),
  enabled boolean NOT NULL DEFAULT false,      -- terminal_output off by default; the two histories on after workspace authorization (OD-1)
  mode text NOT NULL CHECK (mode IN ('structured','output_only')),   -- no keystroke mode exists (OD-1, OD-6)
  indicator_required boolean NOT NULL DEFAULT true,
  consent_text_version text, version int NOT NULL, created_by uuid NOT NULL, created_at timestamptz NOT NULL, superseded_at timestamptz);
CREATE TABLE platform.backup_records (id uuid PRIMARY KEY, kind text NOT NULL CHECK (kind IN ('base','wal','logical',
  'archive_partition','audit_checkpoint','restore_drill')), started_at timestamptz NOT NULL, ended_at timestamptz,
  status text NOT NULL, location text NOT NULL, sha256 text, size_bytes bigint, encryption_key_fpr text,
  pitr_from timestamptz, pitr_to timestamptz, verified_at timestamptz, detail jsonb);
CREATE TABLE platform.schema_migrations (version text PRIMARY KEY, kind text NOT NULL CHECK (kind IN ('ddl','sqlite_import')),
  applied_at timestamptz NOT NULL, checksum text NOT NULL, source_sha256 text, row_counts jsonb, validated_at timestamptz);
CREATE TABLE platform.dependency_versions (component text PRIMARY KEY, version text NOT NULL, source text NOT NULL, checksum text, checked_at timestamptz NOT NULL);
CREATE TABLE platform.jobs (id uuid PRIMARY KEY, organization_id uuid, kind text NOT NULL, payload jsonb NOT NULL,
  state text NOT NULL CHECK (state IN ('queued','running','done','failed','dead')), priority int NOT NULL DEFAULT 0,
  available_at timestamptz NOT NULL, attempts int NOT NULL DEFAULT 0, max_attempts int NOT NULL,
  locked_by text, lease_expires_at timestamptz, last_error text, created_at timestamptz NOT NULL);
CREATE INDEX jobs_ready ON platform.jobs (priority DESC, available_at) WHERE state = 'queued';
```

`schema_migrations` records our release-level steps and the one SQLite import. Whether SQLx's own
migration bookkeeping table can be placed in `platform` is **NOT CONFIRMED** (section 11).

## 7. Roles and row-level security

### 7.1 Database roles

| Role | Login | Attributes | May |
|---|---|---|---|
| `optermix_owner` | no | owns every schema and table | nothing at run time; nobody logs in as it |
| `optermix_migrator` | yes, only in the migration job | `NOSUPERUSER NOBYPASSRLS`; may `SET ROLE optermix_owner` | DDL; the SQLite import through policies written `TO optermix_migrator` |
| `optermix_app` | yes, the Hub | `NOSUPERUSER NOBYPASSRLS NOCREATEROLE NOCREATEDB`; owns nothing; member of no other role | DML granted per table; no DDL; no `TRUNCATE`; on audit tables `INSERT` and `SELECT` only |
| `optermix_ctx` (final validation) | no | `NOSUPERUSER NOBYPASSRLS`; owns no table | owns the `SECURITY DEFINER` context functions of section 7.3; reads only the current user's own membership, membership-client, user and emergency-access rows through policies `TO optermix_ctx`; inserts emergency-access rows and their audit events through `grant_emergency_access` |
| `optermix_search` (final validation, F2 option) | no | `NOSUPERUSER NOBYPASSRLS`; owns no table | owns reviewed `SECURITY DEFINER` search functions whose queries carry the tenant predicate from `read_org()` (section 6.4, open item F2) |
| `optermix_worker` | yes, worker run modes | as `optermix_app` | claim rows in `platform.jobs`, `synchronization.event_outbox`, unpublished `sync_events` (policies `TO optermix_worker` on those tables only); sets the tenant context per job before touching tenant tables |
| `optermix_retention` | yes, the retention job | as above | `EXECUTE` on `platform.purge_partition(...)` and `platform.purge_rows(...)` (`SECURITY DEFINER`, pinned `search_path`), which check the policy and floor and write a security audit event |
| `optermix_reporting` | yes, read-only | `default_transaction_read_only = on` | `SELECT` on reporting views; RLS applies |
| `optermix_backup` | yes | `REPLICATION` | base backups and WAL streaming. It sees every byte physically: its password lives only with the backup job |
| `postgres` (superuser) | local socket in the container only | — | initdb, `CREATE EXTENSION vector`; its password is not in the Hub's environment |

### 7.2 Why the application role cannot bypass RLS

The PostgreSQL 18 docs (row security page, fetched 2026-12-10) say superusers and `BYPASSRLS`
roles always bypass row security, and table owners do too unless the table has `FORCE ROW LEVEL
SECURITY`. Therefore:

1. `optermix_app` and `optermix_worker` are neither superuser nor `BYPASSRLS` nor owner, and are not
   members of `optermix_owner` or `optermix_migrator`.
2. Every table in the seven schemas has `ENABLE` and `FORCE ROW LEVEL SECURITY`, so even code run
   as the owner is filtered.
3. No grants on partitions: the app reaches partitioned tables only through the parent, where the
   policies are defined.
4. **Start-up check:** the Hub refuses to start when `SELECT rolsuper, rolbypassrls FROM pg_roles
   WHERE rolname = current_user` is not `false, false`, when it owns any relation, or when any
   table in the seven schemas has `relrowsecurity` or `relforcerowsecurity` false.
5. The vault's ciphertext table (designed elsewhere) grants nothing to `optermix_app`; only the
   vault service's role reads it.

### 7.3 Tenant context and policies

Each request is one transaction that starts with `set_config('optermix.user_id' | 'optermix.org_id'
| 'optermix.client_ids', $n, true)` (`true` = transaction-local: a pooled connection carries nothing on). Template:

```sql
CREATE POLICY tenant ON infrastructure.machines FOR ALL TO optermix_app USING (organization_id = optermix.current_org() AND optermix.client_visible(client_id))
  WITH CHECK (organization_id = optermix.current_org() AND optermix.client_visible(client_id));
-- Helper schema optermix (functions only), as run in sql/01-database.sql. F5: after a transaction that used
-- set_config(..., true) ends, current_setting(..., true) returns '' (not NULL) on the same pooled connection,
-- and ''::uuid raises an error; NULLIF turns it into NULL -> no row.
CREATE FUNCTION optermix.current_org() RETURNS uuid LANGUAGE sql STABLE SET search_path = pg_catalog
  AS $$ SELECT nullif(current_setting('optermix.org_id', true), '')::uuid $$;
CREATE FUNCTION optermix.current_user_id() RETURNS uuid LANGUAGE sql STABLE SET search_path = pg_catalog
  AS $$ SELECT nullif(current_setting('optermix.user_id', true), '')::uuid $$;
CREATE FUNCTION optermix.client_visible(cid uuid) RETURNS boolean LANGUAGE sql STABLE SET search_path = pg_catalog
  AS $$ SELECT cid IS NULL
        OR coalesce(current_setting('optermix.client_ids', true), '') = '*'
        OR cid = ANY (string_to_array(nullif(current_setting('optermix.client_ids', true), ''), ',')::uuid[]) $$;
```

Person-level tables use `user_id = optermix.current_user_id()`. Pre-authentication look-ups
(session by token hash, device by id for a signed request, pairing request by id) go through a
few `SECURITY DEFINER` functions that return one row for one key and nothing else.

**Limit:** the Hub sets the context itself. RLS catches a query that forgot its tenant filter; it does
not stop arbitrary SQL run as `optermix_app`, which could set another id. API checks stay the first line.

**Rule (F5, OD-9).** The database trusts the context: with `org_id = A` and the user id of an
Instance Administrator who has no membership in A, all 30 machines of A were visible (stage F
results check 5, limit L-1). So **the Hub never sets an organization context for a caller without
an active membership in that organization or a live, audited `identity.emergency_access` row**
(read-only, named scope, before `expires_at`). The check happens in the Hub before `set_config`.
Option for M13, not tested: `current_org()` also returns NULL unless such a membership or
emergency access row exists for `current_user_id()`.

**Final validation: the database checks the context (F5, OD-9), tested.** The option above is
adopted and was run (final validation results section 6). The raw settings
`optermix.setting_org()` / `setting_user()` are no longer used by any tenant policy. Instead:

```sql
-- owned by optermix_ctx (NOLOGIN, NOBYPASSRLS); SECURITY DEFINER; reads only the caller's own rows
optermix.member_org()            -- setting_org() if setting_user() has an ACTIVE membership there (status active,
                                 -- revoked_at NULL) and the user is active; else NULL
optermix.read_org(data_class)    -- member_org(), or the org of a live emergency_access row of an active Instance
                                 -- Administrator whose scope names data_class (the schema name); else NULL
optermix.write_org()             -- member_org() only: emergency access is read-only
optermix.visible_clients()       -- client groups from identity.membership_clients (NULL = all); the request
                                 -- setting optermix.client_ids is no longer trusted
-- per tenant table, separate policies, each calling the function ONCE per statement (InitPlan):
CREATE POLICY t_select ON x FOR SELECT TO optermix_app USING (organization_id = (SELECT optermix.read_org('<schema>')) AND <client predicate>);
CREATE POLICY t_insert ON x FOR INSERT TO optermix_app WITH CHECK (organization_id = (SELECT optermix.write_org()) AND <client predicate>);
CREATE POLICY t_update ON x FOR UPDATE TO optermix_app USING (... write_org ...) WITH CHECK (... write_org ...);
CREATE POLICY t_delete ON x FOR DELETE TO optermix_app USING (... write_org ...);
-- <client predicate>: client_id IS NULL OR (SELECT optermix.visible_clients()) IS NULL
--                     OR client_id = ANY (CAST((SELECT optermix.visible_clients()) AS uuid[]))
```

`identity.emergency_access` gains `scope text[]` (data classes = schema names), a `CHECK` of at
most 8 hours and a reason of at least 10 characters, and a composite foreign key to its audit
event; it is created only through `optermix.grant_emergency_access(org, reason, minutes, scope)`,
which refuses a caller who is not an active Instance Administrator (42501) and writes the
`emergency_access.granted` audit event into the organization's chain in the same transaction.
The application role cannot insert into `emergency_access` directly. Measured: an Instance
Administrator, a member of another organization, a removed member and a suspended user, each
with a context set for organization A, read 0 rows of every tenant table, 0 keyword, trigram and
JSONB matches and 0 vector or hybrid results; with a live grant the administrator reads exactly
the granted classes of A, nothing of B, cannot write; an expired or ended grant, a grant row for a
non-administrator and another administrator's grant open nothing (tests F5.00 to F5.47). The
worker role keeps a policy on the raw `setting_org()` (`TO optermix_worker`), because it has no
person; M14 reviews it.

**The API check stays (DESIGN ONLY, NOT RUN):** the Hub authorizes before it sets any context:
it sets `optermix.org_id` only if the authenticated person has an active membership in that
organization or a live emergency grant, and maps a refused request to the same neutral 404 as a
missing object. The database check above is the second line, so a Hub bug or injected SQL that
sets another organization still reads nothing. The API negative tests (the same callers as F5.01
to F5.14 against every API route that reads tenant data, keyword search and vector retrieval)
belong to M13/M14 and were not run here: the Hub does not use PostgreSQL yet.

## 8. Partitioning, retention, archival

- Partitioned: `activity_events`, `security_audit_events`, `command_executions` (monthly on
  receive or start time), `sync_events`, `ai_messages` (monthly on `created_at`). Receive time,
  not occurrence time, so an emitter's wrong clock cannot write into old or archived partitions
  ([../architecture/DATA-PLANE.md](../architecture/DATA-PLANE.md) section 4 proposes occurrence time; see EVENT-SCHEMA.md section 13).
- A Hub job creates partitions two months ahead and alerts when the next one is missing. No
  partition-management extension is added (none is needed for this volume).
- Retention per `platform.retention_policies.data_class`. A partition whose newest row is older
  than the longest keep period of every organization is detached (`DETACH PARTITION …
  CONCURRENTLY`, PostgreSQL 18 partitioning docs), exported, then dropped. Organizations with a
  shorter period are purged by batched `DELETE` inside live partitions.
- Security audit has a floor (`floor_days`; default retention 3 years, OD-7; the floor is configurable with a minimum of 1 year and stricter client and legal requirements win, Q8 2026-12-11) that no policy goes
  below. A purge writes a `retention.purged` audit event carrying the last purged `row_hash`, so
  the chain stays verifiable from that point.
- Archival: a detached partition is exported with `COPY … TO STDOUT`, compressed, encrypted with
  the backup public key (ROLLBACK-PLAN.md section 5), stored in object storage, and recorded in
  `platform.backup_records` (kind `archive_partition`, sha256).
- Deletion propagation to chunks, embeddings and exports: VECTOR-SEARCH.md section 7. Retention
  and deletion also reach summaries, recordings and search indexes (OD-7).
- Storage lifecycle (OD-7): hot (live partitions), warm (older partitions, compressed), cold
  archive (the exported partition above), manual export, authorized deletion, quota monitoring
  through `platform.storage_quotas` with warnings before a limit or an expiry.

## 9. Transactions, outbox and queue

| Operation | One transaction holds |
|---|---|
| Pairing approval | request state, new `devices` row, optional `machines` + `machine_links` rows, security audit event, `sync_events` rows |
| Grant issue or revoke | grant row, audit event, `sync_events`, outbox row for push |
| Event ingestion (one batch) | `event_receipts` (ON CONFLICT DO NOTHING on `event_id` or on `(organization_id, stream, epoch, seq)`, F3), `activity_events`, `source_streams` high-water mark, projections, `event_batches`; tenant and `received_at` from the Hub, never from the event |
| Task state change | task row (compare `rev` and `fencing_token`), attempt row, `sync_events` |
| Machine merge or forget | machine rows, cores, sightings, cache, grants, audit (today one SQLite transaction, `gateway/src/machines.rs:795`, `:905`, `:932`) |

No network call (core, provider, webhook) happens inside a transaction. The **outbox** row is written
with the change; a worker delivers it; `LISTEN/NOTIFY` only wakes it. The **queue** pattern:

```sql
WITH next AS (SELECT id FROM platform.jobs WHERE state = 'queued' AND available_at <= now() ORDER BY priority DESC, available_at FOR UPDATE SKIP LOCKED LIMIT 10)
UPDATE platform.jobs j SET state = 'running', locked_by = $1, attempts = attempts + 1, lease_expires_at = now() + interval '60 seconds'
FROM next WHERE j.id = next.id RETURNING j.id, j.kind, j.payload;
```

`SKIP LOCKED`: PostgreSQL 18 `SELECT` reference (fetched 2026-12-10). An expired lease re-queues only
idempotent kinds; for tasks the fencing token rises on every claim and the machine refuses a stale
one (ORCHESTRATION-PLANE.md section 7). History tables are never read as a queue.

## 10. Health monitoring

On the Hub's admin health endpoint (C10), no new service: SQLx pool use and wait time;
transactions older than 60 s (`pg_stat_activity`); archiver failures and last archived WAL age
(`pg_stat_archiver`); deadlocks (`pg_stat_database`); `age(datfrozenxid)`; dead tuples and last
autovacuum of large tables; database and volume size; next month's partitions present; oldest
undelivered outbox row and unpublished `sync_events` row; queued jobs and embedding backlog. The
container check uses `pg_isready`. Thresholds are set in M13 from first measurements. The data
directory is on a local volume, never an SMB share; recordings and artifacts go to object
storage; NAS contents are never copied into the database (master prompt section 14).

## 11. Rust access layer

| | rusqlite (today) | SQLx (proposed) |
|---|---|---|
| Version read | 0.43.0, `bundled`, `backup` (`gateway/Cargo.toml:28`) | 0.9.1 newest stable on crates.io (API read 2026-12-10, published 2026-11-18); README on `main` shows `version = "0.9"` |
| Model | synchronous; one `Connection` behind one `Mutex` for the whole Hub (`gateway/src/db.rs:179-188`) | async, pool; features `runtime-tokio`, `postgres`, `macros`, `migrate`, `json` (README) |
| Call sites | 332 statement sites in 17 files ([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):55-78); a regex recount today over `gateway/src/*.rs` (including test modules) gives 343, not reconciled | each becomes a query in a storage module |
| SQL checking | at run time; tests | `query!` macros check SQL against the schema at compile time; "offline mode is now always enabled" (README), so builds use committed query data |
| Fit | blocking calls inside async handlers; Argon2 already moved to `spawn_blocking` (`gateway/src/api.rs:226,254,297`) | native to tokio/axum (`gateway/Cargo.toml:15,32`); `LISTEN/NOTIFY`, JSONB, transactions |

**Recommendation.** SQLx for the Hub's PostgreSQL access, behind a storage module with one
function per operation (pays [../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):82, B1).
Compile-time checking is the main reason: 332 hand-ported statements are the largest risk of the
migration ([../system-map/GAP-ANALYSIS.md](../system-map/GAP-ANALYSIS.md):153). Costs: longer
compile times; CI must check that the committed query data matches the migrations (the exact
`sqlx-cli` command is NOT CONFIRMED here). Alternatives considered: `tokio-postgres` (no compile-time
checks), Diesel or SeaORM (a DSL or ORM: a new paradigm across 332 sites). rusqlite stays for the
read-only SQLite importer and for local SQLite outboxes on machines. Versions are chosen in M13.

## 12. Versions

PostgreSQL versioning page (fetched 2026-12-10): 19 (19.0, released 2026-11-19, supported to
2031-11-19), 18 (18.7, to 2030-11-14), 17, 16, 15 supported; 14 and older not. pgvector README
(fetched 2026-12-10): tag `v1.0.0`, "supports Postgres 15+", Docker tags `1.0.0-pg15` to
`1.0.0-pg19`. **Candidate: PostgreSQL 18 with pgvector 1.0.0** (19.0 is three weeks old with no
minor release; 18 is supported four more years). Fixed in M13 after a re-check; image pinned by digest.

## 13. Left open

Answered by the owner (OD-1, OD-3, OD-4, OD-7, OD-9): roles, recording defaults, client models,
retention defaults. Decided by the owner on 2026-12-11: SC-4 to SC-6 (Q7a to Q7c) and the audit floor (Q8: configurable, minimum 1 year); see section 17. Still open:
checkpoint signing key; an Admin revoking a device also used in another
organization; the vault store (vault design); partition sizes; day boundaries of the hot and warm
stages (measured in M13, reviewed before M18, Q8). From stage F: the GIN-under-RLS pattern (F2, section 6.4; M13/M18; narrowed by the final
validation measurements); ~~whether `event_id` joins `organization_id` in the receipt key~~ decided
by the final validation: it does (section 6.4); the review of references from person-level tables
to tenant rows (section 5); whether `is_id` refuses NEW ids above 128 bits (F4; existing ones are
kept, section 2). From the final validation: the worker role's trust in the raw setting (section
7.3); the journal hash chain ([ROLLBACK-SECURITY.md](ROLLBACK-SECURITY.md) section 3).

## 14. Acceptance criteria (M13 unless noted)

1. On an empty database the migrations create seven schemas; every table has RLS enabled and forced (catalog query).
2. The Hub connected as `optermix_app` refuses to start when that role is given `BYPASSRLS`,
   ownership of a table, or membership in `optermix_owner` (three negative tests).
3. With two organizations of fixtures, every API route and every direct query as `optermix_app`
   without context returns zero rows; with context A returns no row of B (automated, every table).
4. `ids` round trip: for 10,000 random wire ids of each kind, `encode(decode(id)) == id`, and a
   migrated device signs a request that verifies against its unchanged id.
5. A transaction that commits after a later one is never skipped by a `sync_events` reader
   (concurrency test with forced interleaving), M14.
6. Two workers claiming from `platform.jobs` never get the same row (10,000 claims), and an
   expired lease of a non-idempotent kind is not re-queued.
7. Dropping an expired partition writes `retention.purged`, and the audit chain still verifies.
8. An organization of kind `client` and its managing organization share no row: with context of
   either, every table returns none of the other's rows (OD-4).
9. The Instance Administrator without a membership reads zero rows of an organization's activity,
   recordings and knowledge; an `emergency_access` row widens only its named, read-only scope
   until `expires_at` (OD-9). The Hub refuses to set an organization context for such a caller
   (section 7.3, F5).
10. As `optermix_app` with context A, a row of A that references a row of B (every composite key
    of section 5) is refused, and the error for an existing id of B equals the error for a random
    id (F1).
11. Organization B ingesting a stream, epoch and seq already used by A stores all of B's events;
    a stream name not bound to B's authenticated emitter is refused (F3).
12. An event whose clock is six years off stores its exact `clock_skew_ms` (F5); after a context
    transaction ends, the same pooled connection returns zero tenant rows and no error (F5).
13. Catalog checks A.6 and A.7 of the final validation pass on the migrations: every foreign key
    between tenant tables and every unique key of a tenant table includes `organization_id`
    (except the reviewed global keys of section 5); run in CI and at Hub start-up.
14. With a context set for organization A, a caller without an active membership there (Instance
    Administrator, member of another organization, removed or suspended member) reads zero rows
    through direct SQL, keyword search and vector retrieval; with an `emergency_access` grant the
    administrator reads only the granted classes, writes nothing, and the grant has its audit
    event (final validation tests F5.00-F5.47, repeated in M13; plus the API tests of section 7.3).
15. A legacy id above 128 bits migrates to a UUID v8 with its `legacy_id`, resolves by wire id
    and round-trips (F4).
16. The rollback security gate of [ROLLBACK-SECURITY.md](ROLLBACK-SECURITY.md) section 8 passes.

## 15. Security considerations

- No column holds a private key, password, token or cookie: only hashes, public keys and
  fingerprints. `hub.key` stays a 0600 file (`gateway/src/db.rs:302`, `:311-317`).
- RLS is the second line (section 7.3). A cross-tenant unique index (`machines_core`) can reveal
  that a core id exists elsewhere: the API maps such errors to a neutral answer. Plain foreign
  keys revealed the same for any referenced id; composite tenant keys remove that path (F1,
  section 5).
- `optermix_backup` and base backups hold every tenant's rows: encrypted before leaving the host
  (ROLLBACK-PLAN.md section 5). In the default Compose deployment PostgreSQL listens only on the
  Compose internal network (OD-3); an external PostgreSQL server with a compatible pgvector is
  reached over TLS with server certificate verification. A later distributed deployment keeps the
  same schema and RLS.
- `search_text`, `command_redacted`, `body_redacted` are filled only after redaction (D5), which
  is incomplete by nature; users are told so (master prompt section 17).

## 16. M11 final corrections: orchestration additions (2026-12-11)

**Status: PROPOSAL, NOT BUILT, NOT RUN.** Storage for
[../orchestration/ORCHESTRATOR-DESIGN.md](../orchestration/ORCHESTRATOR-DESIGN.md) section 20
(owner's M11 final-validation prompt, section 5). No statement below was executed in the stage F
prototype or anywhere else; it is a sketch in the style of section 6, written as `ALTER` and
`CREATE` statements so that section 6.5 and its line numbers stay as they were. Every reference
between tenant tables is written out in the composite form of section 5 (F1); every new tenant
table gets the RLS policy of section 7.3; `orchestration.capability_verifications` is reference
data with no tenant (like `agent_providers`), `SELECT` only for every role.

### 16.1 F1 targets and repositories

```sql
-- Targets of composite keys (F1). Section 6.5 did not show these UNIQUE constraints.
ALTER TABLE infrastructure.projects       ADD UNIQUE (id, organization_id);
ALTER TABLE orchestration.agent_instances ADD UNIQUE (id, organization_id);
ALTER TABLE orchestration.workflows       ADD UNIQUE (id, organization_id);
ALTER TABLE orchestration.workflow_runs   ADD UNIQUE (id, organization_id);
ALTER TABLE orchestration.tasks           ADD UNIQUE (id, organization_id);
ALTER TABLE orchestration.task_attempts   ADD UNIQUE (id, organization_id);
ALTER TABLE orchestration.approvals       ADD UNIQUE (id, organization_id);
-- A registered repository, so approvals and runs bind a stable id, not a typed URL.
CREATE TABLE infrastructure.repositories (id uuid PRIMARY KEY, organization_id uuid NOT NULL REFERENCES identity.organizations,
  client_id uuid, project_id uuid NOT NULL, display_name text NOT NULL,
  remote_url_normalized text NOT NULL,        -- user-info removed (as EVENT-SCHEMA 10.8)
  object_format text NOT NULL DEFAULT 'sha1' CHECK (object_format IN ('sha1','sha256')),
  created_by uuid NOT NULL REFERENCES identity.users, created_at timestamptz NOT NULL, rev bigint NOT NULL DEFAULT 1, deleted_at timestamptz,
  FOREIGN KEY (project_id, organization_id) REFERENCES infrastructure.projects (id, organization_id),
  FOREIGN KEY (client_id, organization_id) REFERENCES infrastructure.clients (id, organization_id),
  UNIQUE (organization_id, project_id, remote_url_normalized), UNIQUE (id, organization_id));
```

### 16.2 Template versions and agent templates (ORCHESTRATOR-DESIGN 20.5, 20.8)

```sql
-- workflows already has one row per (organization, name, version).
ALTER TABLE orchestration.workflows
  ADD COLUMN status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','published','retired')),
  ADD COLUMN definition_sha256 text NOT NULL CHECK (definition_sha256 ~ '^[0-9a-f]{64}$'),  -- RFC 8785 canonical JSON
  ADD COLUMN input_contract jsonb NOT NULL DEFAULT '{}', ADD COLUMN production boolean NOT NULL DEFAULT false,
  ADD COLUMN project_id uuid, ADD COLUMN published_by uuid REFERENCES identity.users, ADD COLUMN published_at timestamptz,
  ADD COLUMN retired_at timestamptz,
  ADD FOREIGN KEY (project_id, organization_id) REFERENCES infrastructure.projects (id, organization_id);
-- A published row changes only in retired_at and status 'retired' (trigger, M22). definition holds nodes,
-- edges with condition sets, node contracts and bindings.
CREATE TABLE orchestration.agent_templates (id uuid PRIMARY KEY, organization_id uuid NOT NULL REFERENCES identity.organizations,
  project_id uuid, name text NOT NULL, version int NOT NULL,
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','published','retired')),
  provider_code text NOT NULL, provider_versions text NOT NULL,          -- a version range the declaration covers
  run_mode text NOT NULL CHECK (run_mode IN ('interactive','structured')),
  prompt_template text NOT NULL, least_privilege jsonb NOT NULL, required_capabilities text[] NOT NULL DEFAULT '{}',
  declared_step_class text NOT NULL DEFAULT 'effectful' CHECK (declared_step_class IN ('read_only','idempotent','effectful')),
  isolation_profile jsonb NOT NULL DEFAULT '{}',                          -- R1 to R5 wanted; the machine decides what holds
  input_contract jsonb NOT NULL DEFAULT '{}', output_contract jsonb NOT NULL DEFAULT '{}',
  timeouts jsonb NOT NULL, retry_policy jsonb NOT NULL,
  definition_sha256 text NOT NULL CHECK (definition_sha256 ~ '^[0-9a-f]{64}$'),
  created_by uuid NOT NULL REFERENCES identity.users, created_at timestamptz NOT NULL,
  published_by uuid REFERENCES identity.users, published_at timestamptz, retired_at timestamptz,
  FOREIGN KEY (project_id, organization_id) REFERENCES infrastructure.projects (id, organization_id),
  UNIQUE (organization_id, name, version), UNIQUE (id, organization_id));
CREATE TABLE orchestration.workflow_agent_refs (organization_id uuid NOT NULL, workflow_id uuid NOT NULL, node_key text NOT NULL,
  agent_template_id uuid NOT NULL,                                       -- an exact version (a row), never "latest"
  PRIMARY KEY (workflow_id, node_key),
  FOREIGN KEY (workflow_id, organization_id) REFERENCES orchestration.workflows (id, organization_id),
  FOREIGN KEY (agent_template_id, organization_id) REFERENCES orchestration.agent_templates (id, organization_id));
```

### 16.3 Runs, pinned sources, tasks and edges (20.1, 20.3, 20.13)

```sql
ALTER TABLE orchestration.workflow_runs
  ADD COLUMN workflow_definition_sha256 text NOT NULL,
  ADD COLUMN inputs jsonb NOT NULL DEFAULT '{}', ADD COLUMN inputs_sha256 text NOT NULL,
  ADD COLUMN outputs jsonb,
  ADD COLUMN outcome text CHECK (outcome IN ('succeeded','failed','cancelled','needs_person')),
  ADD COLUMN trigger text NOT NULL DEFAULT 'manual' CHECK (trigger IN ('manual','schedule','api')),
  ADD COLUMN schedule_id uuid, ADD COLUMN authority_user_id uuid NOT NULL REFERENCES identity.users,  -- the authorized actor
  ADD COLUMN initiating_device_id uuid REFERENCES identity.devices,
  ADD COLUMN rerun_of_run_id uuid,                                       -- traceability only; nothing is re-sent
  ADD FOREIGN KEY (workflow_id, organization_id) REFERENCES orchestration.workflows (id, organization_id),
  ADD FOREIGN KEY (project_id, organization_id) REFERENCES infrastructure.projects (id, organization_id),
  ADD FOREIGN KEY (rerun_of_run_id, organization_id) REFERENCES orchestration.workflow_runs (id, organization_id);
  -- schedule_id: composite key added in 16.6 once workflow_schedules exists
CREATE TABLE orchestration.run_sources (organization_id uuid NOT NULL, run_id uuid NOT NULL, repository_id uuid NOT NULL,
  requested_ref text,                                                    -- what the person typed; display only
  commit_sha text NOT NULL CHECK (commit_sha ~ '^([0-9a-f]{40}|[0-9a-f]{64})$'),
  resolved_on_machine_id uuid, resolved_by uuid REFERENCES identity.users, resolved_at timestamptz NOT NULL,
  PRIMARY KEY (run_id, repository_id),
  FOREIGN KEY (run_id, organization_id) REFERENCES orchestration.workflow_runs (id, organization_id),
  FOREIGN KEY (repository_id, organization_id) REFERENCES infrastructure.repositories (id, organization_id),
  FOREIGN KEY (resolved_on_machine_id, organization_id) REFERENCES infrastructure.machines (id, organization_id));
ALTER TABLE orchestration.tasks
  ADD CONSTRAINT tasks_step_class CHECK (step_class IN ('read_only','idempotent','effectful')),   -- step_class = effective class
  ALTER COLUMN step_class SET DEFAULT 'effectful',
  ADD COLUMN declared_step_class text NOT NULL DEFAULT 'effectful' CHECK (declared_step_class IN ('read_only','idempotent','effectful')),
  ADD COLUMN step_kind text NOT NULL DEFAULT 'agent'
    CHECK (step_kind IN ('agent','command','machine_op','approval_gate','knowledge_retrieve','join')),
  ADD COLUMN node_key text, ADD COLUMN agent_template_id uuid, ADD COLUMN repository_id uuid,
  ADD COLUMN source_commit_sha text CHECK (source_commit_sha ~ '^([0-9a-f]{40}|[0-9a-f]{64})$'),
  ADD COLUMN result_commit_sha text CHECK (result_commit_sha ~ '^([0-9a-f]{40}|[0-9a-f]{64})$'),
  ADD COLUMN end_reason text,                                            -- selects edges (ORCHESTRATOR-DESIGN 20.1)
  ADD COLUMN outputs jsonb, ADD COLUMN outputs_valid boolean,
  ADD FOREIGN KEY (workflow_run_id, organization_id) REFERENCES orchestration.workflow_runs (id, organization_id),
  ADD FOREIGN KEY (parent_task_id, organization_id) REFERENCES orchestration.tasks (id, organization_id),
  ADD FOREIGN KEY (assigned_machine_id, organization_id) REFERENCES infrastructure.machines (id, organization_id),
  ADD FOREIGN KEY (requested_machine_id, organization_id) REFERENCES infrastructure.machines (id, organization_id),
  ADD FOREIGN KEY (agent_template_id, organization_id) REFERENCES orchestration.agent_templates (id, organization_id),
  ADD FOREIGN KEY (repository_id, organization_id) REFERENCES infrastructure.repositories (id, organization_id);
-- The machine's isolation report is per attempt: it can differ between attempts.
ALTER TABLE orchestration.task_attempts
  ADD COLUMN effective_step_class text CHECK (effective_step_class IN ('read_only','idempotent','effectful')),
  ADD COLUMN isolation_report jsonb,                                     -- R1 to R5: mechanism, held or not, reason
  ADD FOREIGN KEY (task_id, organization_id) REFERENCES orchestration.tasks (id, organization_id);
ALTER TABLE orchestration.task_dependencies
  ADD COLUMN conditions text[] NOT NULL DEFAULT '{on_success}'
    CHECK (conditions <> '{}' AND conditions <@ ARRAY['on_success','on_failure','on_timeout','on_cancel','on_approval_denied','always']),
  ADD COLUMN resolution text NOT NULL DEFAULT 'pending' CHECK (resolution IN ('pending','taken','not_taken')),
  ADD COLUMN resolved_at timestamptz,
  ADD COLUMN input_bindings jsonb NOT NULL DEFAULT '[]',                 -- which outputs of depends_on feed which inputs
  ADD FOREIGN KEY (task_id, organization_id) REFERENCES orchestration.tasks (id, organization_id),
  ADD FOREIGN KEY (depends_on, organization_id) REFERENCES orchestration.tasks (id, organization_id);
```

### 16.4 Worktrees (20.4)

```sql
CREATE TABLE orchestration.task_worktrees (id uuid PRIMARY KEY, organization_id uuid NOT NULL,
  task_id uuid NOT NULL, attempt_no int NOT NULL, machine_id uuid NOT NULL, repository_id uuid NOT NULL,
  mode text NOT NULL CHECK (mode IN ('writable','disposable','read_only_mount')),
  base_commit_sha text NOT NULL CHECK (base_commit_sha ~ '^([0-9a-f]{40}|[0-9a-f]{64})$'),
  branch text, path text NOT NULL,
  state text NOT NULL CHECK (state IN ('creating','ready','in_use','kept','removing','removed','failed')),
  size_bytes bigint, created_at timestamptz NOT NULL, removed_at timestamptz,
  UNIQUE (task_id, attempt_no),                                           -- one worktree per task attempt, never shared
  FOREIGN KEY (task_id, organization_id) REFERENCES orchestration.tasks (id, organization_id),
  FOREIGN KEY (machine_id, organization_id) REFERENCES infrastructure.machines (id, organization_id),
  FOREIGN KEY (repository_id, organization_id) REFERENCES infrastructure.repositories (id, organization_id));
CREATE UNIQUE INDEX worktree_path_live ON orchestration.task_worktrees (organization_id, machine_id, path) WHERE removed_at IS NULL;
```

### 16.5 Content-addressed artifacts and transfers (20.6)

```sql
-- F3 pattern: the key includes the tenant, so equal bytes in two organizations are two rows and
-- no organization can learn that another holds them. Object metadata as DATA-PLANE section 8.
CREATE TABLE orchestration.artifact_blobs (organization_id uuid NOT NULL REFERENCES identity.organizations,
  sha256 text NOT NULL CHECK (sha256 ~ '^[0-9a-f]{64}$'),
  size_bytes bigint NOT NULL CHECK (size_bytes BETWEEN 0 AND 268435456),  -- 256 MiB proposal; policy may lower it
  media_type text NOT NULL, object_key text NOT NULL, stored_sha256 text NOT NULL, wrapping_key_id text NOT NULL,
  created_at timestamptz NOT NULL, retention_until timestamptz, legal_hold boolean NOT NULL DEFAULT false,
  PRIMARY KEY (organization_id, sha256));
ALTER TABLE orchestration.task_artifacts
  ADD COLUMN output_name text, ADD COLUMN attempt_no int,
  ADD FOREIGN KEY (organization_id, sha256) REFERENCES orchestration.artifact_blobs (organization_id, sha256),
  ADD FOREIGN KEY (task_id, organization_id) REFERENCES orchestration.tasks (id, organization_id);
  -- object_key and size_bytes of task_artifacts become copies of the blob's; the M22 migration drops them
CREATE TABLE orchestration.artifact_transfers (id uuid PRIMARY KEY, organization_id uuid NOT NULL, run_id uuid NOT NULL,
  from_task_id uuid NOT NULL, to_task_id uuid NOT NULL, to_attempt_no int NOT NULL, input_name text NOT NULL,
  sha256 text NOT NULL, size_bytes bigint NOT NULL,
  state text NOT NULL CHECK (state IN ('offered','delivered','verified','refused')), refused_reason text,
  offered_at timestamptz NOT NULL, verified_at timestamptz,
  UNIQUE (to_task_id, to_attempt_no, input_name),
  FOREIGN KEY (run_id, organization_id) REFERENCES orchestration.workflow_runs (id, organization_id),
  FOREIGN KEY (from_task_id, organization_id) REFERENCES orchestration.tasks (id, organization_id),
  FOREIGN KEY (to_task_id, organization_id) REFERENCES orchestration.tasks (id, organization_id),
  FOREIGN KEY (organization_id, sha256) REFERENCES orchestration.artifact_blobs (organization_id, sha256));
```

### 16.6 Schedules (20.7)

```sql
CREATE TABLE orchestration.workflow_schedules (id uuid PRIMARY KEY, organization_id uuid NOT NULL REFERENCES identity.organizations,
  workflow_id uuid NOT NULL,                                             -- one published version (a row of workflows)
  name text NOT NULL, cron text NOT NULL, timezone text NOT NULL,        -- five-field cron; IANA zone name
  inputs jsonb NOT NULL, inputs_sha256 text NOT NULL,
  overlap_policy text NOT NULL DEFAULT 'skip' CHECK (overlap_policy IN ('skip','queue_one','allow_parallel')),
  max_parallel int NOT NULL DEFAULT 1 CHECK (max_parallel BETWEEN 1 AND 3),
  missed_run_policy text NOT NULL DEFAULT 'skip' CHECK (missed_run_policy IN ('skip','run_once')),
  max_lateness_s int NOT NULL DEFAULT 3600 CHECK (max_lateness_s BETWEEN 60 AND 86400),
  authority_user_id uuid NOT NULL REFERENCES identity.users,             -- a person; never a service identity
  state text NOT NULL DEFAULT 'active' CHECK (state IN ('active','paused','suspended','ended')), state_reason text,
  next_fire_at timestamptz, last_fire_at timestamptz, ends_at timestamptz,
  created_by uuid NOT NULL REFERENCES identity.users, created_at timestamptz NOT NULL, rev bigint NOT NULL DEFAULT 1, deleted_at timestamptz,
  FOREIGN KEY (workflow_id, organization_id) REFERENCES orchestration.workflows (id, organization_id),
  UNIQUE (id, organization_id));
CREATE INDEX schedules_due ON orchestration.workflow_schedules (organization_id, next_fire_at) WHERE state = 'active';
CREATE TABLE orchestration.schedule_fires (organization_id uuid NOT NULL, schedule_id uuid NOT NULL,
  scheduled_for timestamptz NOT NULL, decided_at timestamptz NOT NULL,
  outcome text NOT NULL CHECK (outcome IN ('started','queued','skipped_overlap','skipped_missed',
    'refused_authority','refused_limit','refused_contract')),
  run_id uuid,
  PRIMARY KEY (schedule_id, scheduled_for),                              -- one decision per slot, also across a Hub restart
  FOREIGN KEY (schedule_id, organization_id) REFERENCES orchestration.workflow_schedules (id, organization_id),
  FOREIGN KEY (run_id, organization_id) REFERENCES orchestration.workflow_runs (id, organization_id));
ALTER TABLE orchestration.workflow_runs
  ADD FOREIGN KEY (schedule_id, organization_id) REFERENCES orchestration.workflow_schedules (id, organization_id);
```

The schedule worker runs as `optermix_worker` (section 7.1). It finds due schedules through one
reviewed `SECURITY DEFINER` function that returns only `(organization_id, schedule_id,
scheduled_for)` rows, then sets that organization's context and the authority person's user id
before it touches anything else, as for any job. That person's membership and grants are checked
by the Hub first (section 7.3 rule, F5); a failed check writes `refused_authority`.

### 16.7 Machine limits, provider detection, usage counters (20.9 to 20.11)

```sql
CREATE TABLE infrastructure.machine_execution_limits (machine_id uuid PRIMARY KEY, organization_id uuid NOT NULL,
  max_tasks int NOT NULL DEFAULT 2, max_tasks_per_provider_account int NOT NULL DEFAULT 1,
  max_worktrees int NOT NULL DEFAULT 8, max_worktree_bytes bigint, min_free_disk_bytes bigint,
  cpu_millis_per_task int, memory_bytes_per_task bigint, max_run_s int,
  exclusive_labels text[] NOT NULL DEFAULT '{}',                         -- at most one running task per label
  enforced jsonb NOT NULL DEFAULT '{}',                                  -- what the machine reports it enforces (lower wins)
  set_by uuid NOT NULL REFERENCES identity.users, set_at timestamptz NOT NULL, rev bigint NOT NULL DEFAULT 1,
  FOREIGN KEY (machine_id, organization_id) REFERENCES infrastructure.machines (id, organization_id));
ALTER TABLE orchestration.agent_instances
  ADD COLUMN detected_version text, ADD COLUMN detection_method text NOT NULL DEFAULT 'command_v',
  ADD COLUMN declaration_id uuid REFERENCES orchestration.agent_providers,  -- NULL: no declaration covers the version
  ADD COLUMN effective_capabilities jsonb NOT NULL DEFAULT '{}', ADD COLUMN last_checked_at timestamptz,
  ADD FOREIGN KEY (machine_id, organization_id) REFERENCES infrastructure.machines (id, organization_id);
CREATE TABLE orchestration.capability_verifications (id uuid PRIMARY KEY,           -- reference data, no tenant
  subject_kind text NOT NULL CHECK (subject_kind IN ('provider','machine_sandbox')), subject text NOT NULL,
  version text NOT NULL, item text NOT NULL,
  status text NOT NULL CHECK (status IN ('supported','documented','unsupported','unknown')),
  evidence_ref text NOT NULL, test_id text, verified_at timestamptz, UNIQUE (subject_kind, subject, version, item));
CREATE TABLE orchestration.machine_capability_overrides (organization_id uuid NOT NULL, machine_id uuid NOT NULL,
  provider_code text NOT NULL, item text NOT NULL, enabled_by uuid NOT NULL REFERENCES identity.users,
  enabled_at timestamptz NOT NULL, reason text NOT NULL,                  -- a 'documented' item enabled as experimental
  PRIMARY KEY (machine_id, provider_code, item),
  FOREIGN KEY (machine_id, organization_id) REFERENCES infrastructure.machines (id, organization_id));
CREATE TABLE orchestration.usage_counters (id uuid PRIMARY KEY, organization_id uuid NOT NULL, machine_id uuid NOT NULL,
  provider_code text NOT NULL, provider_version text NOT NULL,
  account_scope text NOT NULL,                                           -- machine + OS user + provider; logins are never read
  counter_name text NOT NULL,                                            -- the provider's own field name
  value numeric NOT NULL, unit text, limit_value numeric,
  resets_at timestamptz,                                                 -- NULL unless the provider reports it; none does today
  source text NOT NULL DEFAULT 'provider_reported' CHECK (source = 'provider_reported'),
  reported_at timestamptz NOT NULL, task_id uuid,
  FOREIGN KEY (machine_id, organization_id) REFERENCES infrastructure.machines (id, organization_id),
  FOREIGN KEY (task_id, organization_id) REFERENCES orchestration.tasks (id, organization_id));
CREATE INDEX usage_recent ON orchestration.usage_counters (organization_id, machine_id, provider_code, reported_at DESC);
```

### 16.8 Approval binding and life cycle (20.12)

```sql
ALTER TABLE orchestration.approvals
  ADD COLUMN binding jsonb NOT NULL,                                     -- canonical fields, ORCHESTRATOR-DESIGN 20.12
  ADD COLUMN binding_hash text NOT NULL CHECK (binding_hash ~ '^[0-9a-f]{64}$'),
  ADD COLUMN action_digest text NOT NULL,
  ADD COLUMN repository_id uuid, ADD COLUMN branch text,
  ADD COLUMN commit_sha text CHECK (commit_sha ~ '^([0-9a-f]{40}|[0-9a-f]{64})$'),
  ADD COLUMN expected_remote_sha text, ADD COLUMN attempt_no int, ADD COLUMN fencing_token bigint,
  ADD COLUMN run_id uuid, ADD COLUMN workflow_id uuid, ADD COLUMN workflow_definition_sha256 text,
  ADD COLUMN actor_user_id uuid NOT NULL REFERENCES identity.users,      -- the authorized actor
  ADD COLUMN state text NOT NULL DEFAULT 'pending'
    CHECK (state IN ('pending','approved','denied','expired','revoked','invalidated','consumed')),
  ADD COLUMN use_by timestamptz, ADD COLUMN consumed_at timestamptz,
  ADD COLUMN revoked_at timestamptz, ADD COLUMN revoked_by uuid REFERENCES identity.users,
  ADD COLUMN invalidated_at timestamptz, ADD COLUMN invalidated_fields text[], ADD COLUMN superseded_by uuid,
  ADD FOREIGN KEY (task_id, organization_id) REFERENCES orchestration.tasks (id, organization_id),
  ADD FOREIGN KEY (machine_id, organization_id) REFERENCES infrastructure.machines (id, organization_id),
  ADD FOREIGN KEY (repository_id, organization_id) REFERENCES infrastructure.repositories (id, organization_id),
  ADD FOREIGN KEY (run_id, organization_id) REFERENCES orchestration.workflow_runs (id, organization_id),
  ADD FOREIGN KEY (workflow_id, organization_id) REFERENCES orchestration.workflows (id, organization_id),
  ADD FOREIGN KEY (superseded_by, organization_id) REFERENCES orchestration.approvals (id, organization_id);
-- `decision` keeps the person's answer (approved, denied, expired); `state` is the life cycle. A changed
-- context never edits a row: it invalidates it and inserts a new one (superseded_by points forward).
CREATE UNIQUE INDEX approvals_one_open ON orchestration.approvals (organization_id, task_id, action_digest)
  WHERE state IN ('pending','approved');
```

### 16.9 Knowledge references of a task (20.14)

```sql
CREATE TABLE orchestration.task_knowledge_refs (organization_id uuid NOT NULL, task_id uuid NOT NULL, rank int NOT NULL,
  source_kind text NOT NULL CHECK (source_kind IN ('event','record','chunk')), source_id uuid NOT NULL,
  occurred_at timestamptz, generated boolean NOT NULL, source_deleted_at timestamptz,
  PRIMARY KEY (task_id, rank),
  FOREIGN KEY (task_id, organization_id) REFERENCES orchestration.tasks (id, organization_id));
  -- ids only, no text; a logical reference into partitioned activity tables (as knowledge_entry_sources)
```

### 16.10 Acceptance criteria for these additions (M22, M23, M26)

1. As `optermix_app` with context A, inserting any row of section 16 that references a row of
   organization B (repository, run, task, machine, template, schedule, blob, approval) is
   refused, and the error for an existing id of B equals the error for a random id (F1, item 10
   of section 14 extended).
2. The same artifact bytes stored by A and B give two `artifact_blobs` rows; A cannot reference
   B's `(organization_id, sha256)`.
3. Two schedule workers deciding the same `(schedule_id, scheduled_for)` at once produce one
   `schedule_fires` row and at most one run.
4. A published `workflows` or `agent_templates` row refuses every update except retirement.
5. `approvals_one_open` refuses a second open request for the same task and action digest; an
   invalidated row keeps its binding and points to its successor.
6. A `tasks` row without a declared or effective class gets `effectful`.

## 17. Owner decisions of 2026-12-11: schema consequences (design notes, no code)

Source: owner decision, 2026-12-11, recorded in
[../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md) "Owner decisions of 2026-12-11".
This section is design only. No SQL was changed or run for it; the tested files of the final
validation (`docs/milestones/M11/evidence/final-postgres/sql/`) are unchanged.

### 17.1 Q12 emergency access: consistency check against the tested schema

Q12 (approved with conditions): emergency access must be scoped, time-limited, read-only,
reason-bound, MFA-protected and audited; independent client organizations require
organization-owner approval by default; the Instance Administrator must never automatically
inherit access to client data. Checked against section 7.3 and the final validation SQL
(`02-schema.sql:46-53`, `03-rls-grants.sql:32-58`, tests F5.00 to F5.47):

| Condition | Tested schema | Result | Design note for M13 |
|---|---|---|---|
| Scoped | `scope text[]`, a non-empty subset of the data classes (schema names) of one organization; `read_org(data_class)` opens only those | consistent at data-class level | CONTROL-PLANE.md section 3 says "named resources"; the schema scopes by data class, not by machine, client or project. M13 decides whether data-class scope is enough or a resource list is added |
| Time-limited | `expires_at`, `CHECK (expires_at <= started_at + 8 hours)`, `ended_at`; expired or ended grants open nothing (tested) | consistent | none |
| Read-only | `write_org()` is `member_org()` only; a live grant cannot write (tested) | consistent | none |
| Reason-bound | `reason text NOT NULL CHECK (length(reason) >= 10)`; the reason is stored with the grant and its audit event | consistent | none |
| MFA-protected | no column records a second factor; `grant_emergency_access(org, reason, minutes, scope)` takes no factor evidence | **gap** | add an MFA marker, for example `mfa_verified_at timestamptz NOT NULL` and `mfa_method text NOT NULL`, set by the Hub from the step-up record; `grant_emergency_access` refuses a call without it, and a `CHECK` bounds the age of the factor at `started_at`. The database can only record what the Hub asserts: the factor itself is checked by the Hub (CONTROL-PLANE.md section 3.1) |
| Audited | composite foreign key `(audit_event_id, audit_received_at, organization_id)` to the organization's security audit events; the grant event is written in the same transaction (tested, check A.6) | consistent for the grant | the approval decision and the end also need audit events (`emergency_access.requested`, `.approved`, `.denied`, `.ended`); [EVENT-SCHEMA.md](EVENT-SCHEMA.md):364 lists `.started` and `.ended` only |
| Organization-owner approval for independent client organizations by default | none: a grant is live from `started_at`; the Instance Administrator creates it alone | **gap** | add an approval state, for example `approval_state text NOT NULL CHECK (approval_state IN ('requested','approved','denied','expired','not_required'))`, `approved_by_user_id`, `approved_at`, `approval_audit_event_id`; for an organization of `kind = 'client'` the default policy needs approval; `read_org()` opens a grant only in `approved` or (where the organization's policy allows) `not_required`; the approver must be an active Organization Owner of that organization and not the requester; the time limit starts at approval |
| No automatic inheritance | `member_org()` needs an active membership; `read_org()` needs a live grant; an Instance Administrator without either reads 0 rows (tested F5) | consistent | none |

**Built 2026-12-23 (M13-S3):** both gaps are closed in `gateway/migrations/0005_identity_and_emergency_access.sql`
(`request_`, `decide_`, `end_emergency_access`, `set_emergency_approval`); see `docs/milestones/M13/M13-S3-IDENTITY.md`.
`grant_emergency_access` no longer exists.

Other places that will need the same change when M13 designs it: the `emergency_access` entity
of [ER-DIAGRAM.md](ER-DIAGRAM.md) (no approval or MFA fields), and the `startEmergencyAccess`
route of [../api-contracts/openapi.yaml](../api-contracts/openapi.yaml) (no approval route; its
description names step-up, not MFA). Neither file was changed here.

### 17.2 Q8 retention: seed values and rules

- Seeds added to `platform.retention_policies`: `operational_activity` 1825 days (5 years);
  `security_audit` keeps 1095 days (OD-7) with `floor_days` configurable and never below 365.
- Diagnostic logs (14 days by default) are container log rotation, not a table row.
- Task artifacts are kept for the project lifetime plus 90 days. A fixed `keep_days` cannot express
  this: M13 needs a rule form that counts from the project's end (for example
  `keep_after_project_end_days = 90`). Design note; not built.
- Stricter client and legal requirements win: the effective floor of a scope is the highest floor
  of instance, organization, client and any legal hold. Design note; the resolution rule is fixed
  in M13.
- Hot and warm day boundaries (`hot_days`, `warm_days`) are measured in M13 from real partition
  sizes and reviewed before M18.
- Deletion propagates to authorized derivative stores, indexes, recordings and embeddings
  (section 8; [VECTOR-SEARCH.md](VECTOR-SEARCH.md) section 7).

### 17.3 Q7a and Q7c

Q7a: the table names already keep `workspaces` (tenancy) apart from `space_layout_cache` (terminal
layout); no change. Q7c: `identity.devices` and `infrastructure.machine_links` carry separate keys
for devices and machines; an existing paired desktop keeps its device key and pairing (section
6, `machine_links.device_id`); no change.

### 17.4 Every future migration

Tenant isolation (section 7), revocation and the security-preserving rollback of
[ROLLBACK-SECURITY.md](ROLLBACK-SECURITY.md) apply to every future database migration, not only
to M13 (owner, 2026-12-11; ROLLBACK-SECURITY.md section 9).
