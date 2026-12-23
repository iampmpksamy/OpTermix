# OpTermix migration: SQLite schema 3 to PostgreSQL

**Status: PROPOSAL, NOT BUILT.** Milestone 11, stage D, written 2026-12-10 against release
v0.12.0. Nothing here has been run against real data; the stage F prototype ran the mapping on
generated fixtures (section 8), and its finding F4 was applied on 2026-12-11. The migration is **never run against the live Hub in
Milestone 11** (master prompt section 15; [../../docs/milestones/M11/MILESTONE-11-BLOCKERS.md](../../docs/milestones/M11/MILESTONE-11-BLOCKERS.md):75, R4).
Target: [POSTGRESQL-SCHEMA.md](POSTGRESQL-SCHEMA.md). Rollback: [ROLLBACK-PLAN.md](ROLLBACK-PLAN.md).

**Update 2026-12-23 (M13-S4a):** the importer (stages 1 and 3 to 7) is built as `optermix-hub to-postgres`; see
[../../docs/milestones/M13/M13-S4-CUTOVER.md](../../docs/milestones/M13/M13-S4-CUTOVER.md). Stages 2 and 8 to 11 are open.

## 1. What this file decides, and what it leaves open

| # | Decision |
|---|---|
| M1 | **No SQLite schema 4.** The importer reads schema 3 and writes PostgreSQL in one tested step (section 2) |
| M2 | The importer reads a **verified copy**, never the live file, and writes into an **empty** target in **one transaction** |
| M3 | Every cryptographic identity is copied byte for byte and verified; the importer has no code path that generates a key or an id for an existing object (section 4) |
| M4 | Live browser sessions are **migrated**; revoked and expired ones are not (section 5) |
| M5 | Cutover is a **maintenance window with the Hub stopped**; the old file is fenced so no old image can open it (section 7) |
| M6 | Old audit rows become `legacy.audit` security events with their text opaque, chained, and attributed only where the old row proves it (section 3.3) |

Left open: the downtime figure (measured on fixtures by the stage F prototype, then on a copy of
the owner's database in M13 with the owner's go-ahead); the Rust shape of the importer (a
subcommand of `optermix-hub`, proposed); retention of migrated pairing rows (policy after cutover).

## 2. Schema 4: skipped

The System Map proposed a SQLite schema 4 (TO-BE section 7, `design/system-map/TO-BE.md:246-247`),
and `gateway/src/db.rs` knows only 1 to 3 (`db.rs:25`). Decision: go **directly** from schema 3
to PostgreSQL. Reasons:

1. A schema 4 would be one more production migration with its own backup, refusal rule and
   rollback (`db.rs:4-14`, `:297-300`), for tables that are then moved again.
2. Its content (organization columns, merged device tables, new ids) is exactly what the import
   transforms anyway; doing it twice doubles the chance of a mapping error.
3. The direct path keeps the source untouched: the schema-3 file stays a valid, openable rollback
   target for the previous release (ROLLBACK-PLAN.md section 3).
4. Any fix the data needs before the move (for example the file path in `op_log` answers,
   [../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):97, C4) is a code fix with no schema change.

A database at schema 1 or 2 is first brought to 3 by the existing path (start the last SQLite
release once; `db.rs:283-350` migrates with its verified backup). The importer refuses any
`user_version` other than 3.

## 3. Mapping: every table and column

**General transforms.** `id(x)`: a Hub id `<prefix><26 Crockford>` becomes the `uuid` of its 16
bytes (POSTGRESQL-SCHEMA.md section 2); an id that fails `is_id` stops the import (`E_BAD_ID`).
**An id that passes `is_id` but whose first body character is `8` to `z` is kept, not refused**
(F4, final validation 2026-12-10, superseding the `E_ID_OVERFLOW` refusal of 2026-12-11): 26
Crockford characters carry 130 bits, `encode_id` only writes `0` to `7` first
(`protocol/rea-protocol/src/ids.rs:75`), but `is_id` accepts any first character (`ids.rs:70`), so
such an id is valid today and has no 16-byte form. `id(x)` gives it a deterministic **UUID
version 8** (`optermix.wire_to_uuid`, POSTGRESQL-SCHEMA.md section 2) and the row keeps the wire id
in `legacy_id` (unique index, `CHECK` that it maps to the row's id). References need no lookup
(the same wire id gives the same uuid); the inverse uses the referenced row's `legacy_id`; a
reference to a row that does not exist (an old audit row's machine id) keeps its text in the
audit `detail` (`legacy_machine_id`). Every migrated row of the six id-carrying tables stores its
`legacy_id` (traceability). Executed on a fixture with 17 such ids across devices, phones,
machines, pairing windows, pairing requests and sightings, plus one orphan audit reference:
stage 7 compared 624,318 fields with 0 differences, all 17 resolve by wire id and round-trip
(final validation RESULTS.md section 5). Stage 1 still counts ids by first body character, now for
the report only. The stage F refusal (recorded 2026-12-10,
[../../docs/milestones/M11/evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md](../../docs/milestones/M11/evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md)
check 13, finding F-6) is withdrawn. `s(x)`: Unix
seconds to `timestamptz`; `ms(x)`: Unix milliseconds to `timestamptz` (B4,
[../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):85); `0`/`NULL` "never" values become NULL.
`b(x)`: integer 0/1 to boolean. `j(x)`: JSON text parsed to `jsonb` (or `text[]` for word lists);
invalid JSON stops the import. `ip(x)`: text to `inet`; empty or unparseable becomes NULL and is
counted. Created rows get UUID v7. `O` = the owner's user id, `ORG` = the first organization.

### 3.1 New rows made once

| Target | Values | Source of truth |
|---|---|---|
| `identity.organizations` | one row, `ORG`, name "default" (renameable) | [../architecture/CONTROL-PLANE.md](../architecture/CONTROL-PLANE.md) section 9 |
| `identity.memberships` | `(ORG, O, owner)`: the owner becomes Organization Owner and keeps its credentials, identities and device pairing (OD-9) | same |
| `infrastructure.workspaces` | one personal workspace of `O` (`kind = personal`), with `history_authorized_at` NULL: structured command and AI prompt history start only after the owner's explicit setup authorization, never by migration (OD-1) | [../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md) OD-1 |
| `platform.retention_policies` | instance defaults of OD-7, one row per data class | OD-7 |
| `infrastructure.machine_grants` | per migrated live machine: grantee `O`, capabilities `view, arrange, control, start, end, files, files_write, git, commit, agent_answer` (what the owner can do today; the machine's own policy still applies), `issued_by = O`, reason `migration` | SC-3, confirmed by OD-9 ([../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md)) |
| `infrastructure.machine_links` | per machine: `hub-core`, `hub-ssh`, or `connector` with `device_id = id(owner_device)` (the desktop keeps one key, SC-6); none for route `none` | `db.rs:87-89` |
| `infrastructure.ssh_connections` | per `hub-ssh` machine: mode `A`, `hub_alias`, `host_key_fpr`; host and user NULL (they live in the Hub core, `gateway/src/import.rs:16-18`) | |
| `platform.schema_migrations` | kind `sqlite_import`, source SHA-256, row counts, `validated_at` after stage 7 | |

### 3.2 Table by table

| SQLite (`db.rs` lines) | Target | Column mapping |
|---|---|---|
| `owner` (31) | `identity.users` | `id` (always 1) → new UUID v7 `O`; `username` → `username`; `hash` → `password_hash` **byte-identical**; `created` → `s()` `created_at`; plus `is_instance_admin = true` (Instance Administrator, OD-9), `status = active` |
| `sessions` (32-33, 128) | `identity.authentication_sessions` | only rows with `revoked = 0` and `expires > now`; `id` (SHA-256 hex of the token, `auth.rs:43-45`, `:249`) → `token_hash`; `csrf` → `csrf`; `created`, `last_seen`, `expires` → `s()`; `user_agent`; `address` → `ip()`; `reauth_until` → `ms()`; `user_id = O`; `assurance = password` |
| `audit` (34, 129-132) | `activity.security_audit_events` | section 3.3 |
| `hub` (40-48, 168) | `platform.hub_instance` | `hub_id` → `id()`; `name`; `pubkey` (32 bytes) → `public_key` byte-identical; `connectors_enabled`, `mobile_enabled` → `b()`; `created` → `ms()`; `rev` |
| `devices` (49-64) | `identity.devices` | `id` → `id()`; `kind`; `name`; `os`; `arch`; `app_version`; `connector_version`; `pubkey` → `public_key` with `key_alg = ed25519` (must be 32 bytes, `gateway/src/pairing.rs:468`); `pubkey_fpr` → `public_key_fpr` (recomputed and compared); `prev_pubkey`, `prev_valid_until` → `ms()`; `key_store`; `scopes` → `j()` `text[]`; `capabilities` → `j()`; `created`, `approved`, `key_rotated`, `expires`, `last_seen`, `revoked` → `ms()` (`revoked` becomes `revoked_at`); `approved_by_session` → `approved_by_session_hash`; `last_ip` → `ip()`; `revoked_reason`; `rev`; plus `user_id = O`, `approved_by_user_id = O`, `capability_class = full`. **Revoked devices are migrated** so they stay revoked |
| `mobile_devices` (143-158) | `identity.devices` | as above, plus `form`, `os_version`, `model`; `alg = p256` → `key_alg = p256` (65 bytes, `db.rs:149`); `reauth_until` → `ms()`; `capability_class` = `handheld` (phone, tablet) or `glance` (watch); `kind = mobile` |
| `mobile_nonces` (159-165) | `identity.device_request_nonces` | only `expires > now`; `device_id` → `id()`; `nonce`; `expires` → `ms()` |
| `pairing_windows` (65-71) | `identity.pairing_windows` | `id` → `id()`; `code_hash`; `created`, `expires`, `closed` → `ms()`; `failures`; `opened_by_session` → `opened_by_session_hash`; `opened_by_user_id = O` |
| `pairing_requests` (72-83, 166-167) | `identity.pairing_requests` | `id`, `window_id` → `id()`; `pubkey`, `pubkey_fpr`, `nonce`, `name`, `kind`, `os`, `arch`, `app_version`, `connector_version`, `key_store`, `core_id`, `core_name`, `core_version` as is; `source_ip` → `ip()`; `created`, `expires` → `ms()`; `state`, `deny_reason`; `device_id` → `id()`, or `id(mobile_device_id)` for a mobile row (one device table now); `machine_id` → `id()` or NULL when the machine no longer exists (no foreign key in SQLite, counted); `mobile` → `j()` |
| `machines` (84-101) | `infrastructure.machines` | `id` → `id()`; `display_name`, `role`, `route`, `core_id`, `core_name`, `core_version`, `os`, `arch`, `hostname`, `app_version`, `state`, `why`, `identity_note` as is; `owner_device` → `owner_device_id`; `capabilities`, `roots` → `j()`; `state_since`, `created`, `last_seen`, `deleted` → `ms()` (`deleted_at`); `reviewed` → `b()`; `rev`; plus `organization_id = ORG`, `client_id` NULL, `owner_user_id = O` for route `connector` (a desktop starts private, TO-BE section 8), else NULL. `hub_alias`, `host_key_fpr` → `ssh_connections` (3.1) |
| `machine_cores` (102-105) | `infrastructure.machine_cores` | `core_id`; `machine_id` → `id()`; `first_seen`, `last_seen`, `retired` → `ms()` |
| `machine_sightings` (106-114) | `infrastructure.machine_sightings` | `id`, `seen_by`, `linked_machine` → `id()`; `alias`, `core_id`, `host`, `target`, `version`, `state`, `status` as is; `last_seen` → `ms()` |
| `workspace_cache` (115-119) | `infrastructure.space_layout_cache` | `machine_id` → `id()`; `core_id`; `version`; `value` → `j()`; `sha256` kept (it describes the core's text, which `jsonb` does not keep byte for byte; the cache is rewritten at the next link, `gateway/src/link.rs:2117-2141`); `fetched` → `ms()` |
| `op_log` (120-123) | `synchronization.operation_receipts` | only rows younger than 24 h (`OP_DEDUPE_MS`, `protocol/rea-protocol/src/limits.rs:84`; older ones are deleted today, `gateway/src/workspace_ops.rs:112`); `op_id`, `actor`, `kind`, `status`, `payload_sha256` as is; `machine_id` → `id()`; `created` → `ms()`; `result` → `j()`; `organization_id = ORG`. Rows still `running` are counted and reported (the freeze waits for none) |
| `prefs` (124-127) | `identity.user_preferences` | `user_id = O`; `key`; `value` → `j()`; `rev` kept (per-key compare-and-set continues, `gateway/src/prefs.rs:4-10`); `updated` → `ms()`; `updated_by` as is |

Everything else that master prompt section 15 lists and that is **not** in `gateway.db` stays
where it is: SSH configurations, `known_hosts` and any keys in the Hub's `home` volume
(`deployment/self-host/compose.yaml:61`); the terminals' core state; application settings in the
environment (`REA_*`, unchanged per SD-5); each device's own files (connector folder, Android
preferences). The migration does not touch those volumes.

### 3.3 Old audit rows

Each `audit` row, in `rowid` order, becomes one `legacy.audit` event ([EVENT-SCHEMA.md](EVENT-SCHEMA.md)
section 10.12): `occurred_at = received_at = s(ts)`; `id` = UUID v7 built from that time (keeps
order); `event_type = legacy.audit`; `detail = {legacy_event: event, legacy_actor: actor}`;
`legacy_detail = detail` (opaque, never parsed into fields); `machine_id` → `id()` (kept even if
the machine is gone); `ip` → `ip()`; `outcome`: `failure` for event names ending in `_failed`,
`denied` for refusals (`input_refused`, `terminal_start_refused`, `mobile_bad_signature`,
`mobile_unknown_device`), else `success`.

**Attribution.** The old `actor` column defaults to `owner` for every row written by
`auth.rs` (`gateway/src/auth.rs:417`, `:421`), **including failed sign-ins** (`auth.rs:242`), and
for every 0.7.0 row (`db.rs:129`). So `owner` maps to `actor_user_id = O` only for events that
required the owner's session (for example `login`, `reauth`, `password_changed`, `revoke`,
`prefs_changed`); for `*_failed`, refusals and `setup` it maps to `actor_kind = unknown`, user
NULL. `device:dv_…` → `actor_kind = device`, `actor_device_id = id()`. `system` → `system`.
**Tenant.** Instance events (`setup`, `db_migrated`, `hub_renamed`, `connectors_enabled`,
`mobile_enabled`) go to the instance chain (`organization_id` NULL); all others to `ORG`. The
hash chain is built over the migrated rows in order, then the `db_migrated`-style event of this
import (`legacy` false) is appended.

## 4. Cryptographic identities: preserved, verified, never regenerated

| Identity | Where | Check after import |
|---|---|---|
| Hub identity key | file `hub.key` (32-byte seed, 0600), not in the database (`gateway/src/db.rs:302`, `:441-447`) | SHA-256 of the file before and after is equal; the new Hub refuses to start when `hub_instance.public_key` is not the key's public half, as today (`db.rs:311-317`) |
| Hub id and public key | `hub` | `hub_id` wire string re-encoded from the uuid equals the source; key bytes equal |
| Device ids and keys | `devices`, `mobile_devices` | every id round-trips; key bytes equal; fingerprint recomputed (`protocol/rea-protocol/src/ids.rs:248-251`) equals the stored one; no id or key in both source tables |
| Password hash | `owner.hash` (Argon2id PHC, `auth.rs:53-58`) | string equal; the known fixture password verifies (stage 8) |
| Session token hashes, pairing code hashes, nonces | `sessions`, `pairing_windows`, `pairing_requests`, `mobile_nonces` | equal strings |
| Machine core ids, host-key fingerprints | `machines`, `machine_cores` | equal strings; the unique core index holds |

The importer is written without any key-generation or id-generation call for existing objects
(reviewed in M13: no `new_id`, no `KeyPair::generate` reachable from it).

## 5. Browser sessions: migrated

Live sessions are migrated; revoked and expired ones are not (they are dead and remain in the
backup copy). Reasons: only the SHA-256 of each cookie token is stored (`auth.rs:246-258`), so
moving it creates or reveals no secret; session continuity across an upgrade is already a tested
property (`scripts/m10-upgrade-drill.sh:179-180`; recorded 2026-12-09, 24 pass 0 fail,
`docs/evidence/m10/s12/drill.json`; recorded 2026-12-10, 23 pass 0 fail,
`docs/evidence/m10/release-0120/drill.json`; not re-run for this file); the control plane design keeps everyone signed in
([../architecture/CONTROL-PLANE.md](../architecture/CONTROL-PLANE.md) section 9 step 5). An
importer option `--sign-out-all` skips sessions for an owner who prefers a clean start. A window
longer than the idle limit (`REA_GW_IDLE_MINUTES`, default 120, `gateway/src/config.rs:174`) ends
them anyway. Paired desktops and phones do not use browser sessions and are unaffected.

## 6. The eleven stages (master prompt section 15)

| # | Stage | What happens | Passes when | On failure |
|---|---|---|---|---|
| 1 | Inventory | read-only open of a copy: `user_version`, the 15 tables, row counts, `PRAGMA integrity_check`, `foreign_key_check`, orphan counts for columns without a foreign key (`pairing_requests.machine_id`, `audit.machine_id`, `op_log.machine_id`), count of Hub ids whose first body character is `8`-`z` (F4), file sizes, SHA-256 of `gateway.db` and `hub.key` → `inventory.json` | schema 3, integrity `ok`, 15 tables, no unknown table, no id above 128 bits | stop; nothing changed |
| 2 | Backup and integrity | Hub stopped; `backup.sh` (gateway.db + hub.key + SHA256SUMS, `deployment/self-host/backup.sh:1-12`); the copy re-opened read-only and checked as `db.rs:378-418` does; an encrypted copy off the host (ROLLBACK-PLAN.md section 5) | checks pass; SHA-256 recorded | stop; restart the old Hub |
| 3 | Target initialization | PostgreSQL on the internal network only; roles; DDL as `optermix_migrator`; `CREATE EXTENSION vector` by the superuser; RLS assertions (POSTGRESQL-SCHEMA.md section 7.2) | target empty, assertions pass | drop the target; restart the old Hub |
| 4 | Transformation | importer reads the **copy**; loads raw rows into an `import_stage` schema; one transaction applies sections 3 and 4 and writes `schema_migrations` | commit succeeds | the transaction rolls back; target stays empty |
| 5 | Referential integrity | all foreign keys are enforced at insert; plus checks: every device belongs to `O`, every machine to `ORG`, every grant's machine exists, every orphan counted in stage 1 accounted for | zero unexplained orphans | drop target; fix mapping; repeat from 3 |
| 6 | Row counts | per table: target = source − documented exclusions (dead sessions, expired nonces, `op_log` over 24 h) + documented additions (section 3.1) | every equation holds | as 5 |
| 7 | Semantic comparison | every target row is converted back to the SQLite shape and compared field by field with the copy (times to the millisecond, JSON compared parsed, bytes compared exactly); section 4 checks; audit chain verifies; 10,000 random wire ids round-trip | zero differences | as 5 |
| 8 | Authentication and pairing | new Hub on the migrated database on an isolated port: owner signs in with the fixture password; an old session cookie is valid; a fixture desktop key and a fixture phone key authenticate under their unchanged ids; a revoked device is refused; a nonce replay is refused; a new pairing completes; `hub_id` and Hub key fingerprint unchanged | all pass | as 5 |
| 9 | Compatibility | clients of the previous release, not updated: `rea-sync.v1` snapshot and resume, `rea-connector.v1` link, `rea-mobile.v1` signed requests, preference compare-and-set with the old `rev`, an `op_id` retried across the cutover gets its stored answer | all pass | as 5 |
| 10 | Staged cutover | section 7 | smoke tests pass on the live Hub | ROLLBACK-PLAN.md section 3 (before `T0`) or 4 (after) |
| 11 | Recovery and rollback verification | within the window: PITR base backup taken and a restore test started; the rollback paths of ROLLBACK-PLAN.md sections 3 and 4 rehearsed on the drill copy before the real window | restore test passes | keep the window open or roll back |

Stages 1 to 9 run first on fixtures (stage F), then on a copy of the owner's database (M13, with
the owner's go-ahead), and only then in the real window.

## 7. Cutover: maintenance window with a write freeze

A home Hub is one process with one small database; a dual-write or live-sync layer would be new
code that runs once. The freeze is therefore **the Hub stopped**:

1. Announce the window. Say plainly: terminals running **inside the Hub container** end when it
   stops (`deployment/self-host/restore.sh:3-4` notes the same for restores); terminals on desktops
   and servers keep running on their own cores; connectors and phones reconnect afterwards.
2. Wait until no `op_log` row is `running`; stop the Hub. From here nothing writes `gateway.db`.
3. Stages 1, 2 (backup with `hub.key`), 3 to 9 against the stopped copy.
4. **Fence the old file:** after the verified backup exists, set the live file's `user_version`
   to a sentinel (proposed 1000). Every SQLite-era image refuses it before writing anything
   ("gateway.db is from a newer gateway", `db.rs:291-294`), so an accidental restart of an old
   image cannot create a second, diverging Hub. The backup copy keeps schema 3 for rollback.
5. Start the new Hub on PostgreSQL. Smoke tests: sign-in, a desktop link, a phone request, the
   machine list, a terminal, preferences.
6. Open. Record the cutover time `T0` (UTC) in `schema_migrations`: it is the line the rollback
   reconciliation uses.

Target duration: measured, not promised. If any stage fails, the old Hub starts again on the
unchanged file (after undoing step 4 by restoring the copy), and no client noticed more than a
restart.

## 8. Prototype for stage F

Runs on **generated fixtures only**, in a **throwaway container with no published port**,
through `scripts/heavy.sh` (one heavy job at a time on this host). Never the live container,
never `/DATA/AppData`, never a copy of the live database.

1. **Fixtures.** A generator (Python standard library `sqlite3`) creates schema 3 by executing the
   `V1`, `V2`, `V3` statements read from `gateway/src/db.rs:30-169` at the tested commit, sets
   `user_version = 3`, and fills synthetic rows: 1 owner (an Argon2id-shaped string, compared as
   opaque text, labelled fake), 20 sessions (live, revoked, expired), 100,000 audit rows of every
   known event name and actor form, 50 desktop devices with random 32-byte keys (some revoked,
   some rotated), 30 mobile devices with 65-byte keys starting `0x04`, nonces (half expired), 300
   pairing windows and requests (desktop and mobile, every state, some orphan `machine_id`), 200
   machines of every role and route (some deleted), cores, 500 sightings, 50 layout caches, 1,000
   `op_log` rows (half older than 24 h), 10 preferences; Unicode names, empty and malformed IPs.
2. **Negative fixtures:** a device in both device tables; a 31-byte desktop key; an id that is not
   Crockford; invalid JSON in `capabilities`; schema 2; a non-empty target. Each must stop the
   import with a named error. Added by the run (F4): an id whose first body character is above
   `7` (`E_ID_OVERFLOW`). **Superseded by the final validation (F4):** that fixture now imports,
   with a UUID v8 and its `legacy_id`; it is a positive fixture, no longer a negative one.

The prototype ran on 2026-12-10 (all 15 checks PASS on fixtures; results, deviations from this
section and the design defects F1 to F5 it found:
[../../docs/milestones/M11/evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md](../../docs/milestones/M11/evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md)).
The importer writes the target with the corrected schema of POSTGRESQL-SCHEMA.md: composite
tenant keys (F1; every migrated row is in `ORG`, so they hold by construction) and `bigint`
`clock_skew_ms` (F5).
3. **Database.** `docker run -d --name optermix-m11-pgproto --network none --memory 2g --cpus 2
   --tmpfs /var/lib/postgresql/data` with the pgvector image tag `1.0.0-pg18-trixie` (from the
   README's tag list), pinned by digest after the pull. No `-p`. Access only by `docker exec … psql`.
   Owner decision OD-12 applies: no external networking, published port, production volume,
   bind mount, Docker socket or privilege; generated fixtures only; resource limits as above.
4. **Import.** Fixture rows copied in with `docker cp`; the mapping of section 3 written as SQL
   against an `import_stage` schema (the M13 importer is Rust; the prototype proves the mapping,
   not the final code); roles and RLS of POSTGRESQL-SCHEMA.md section 7.
5. **Checks.** Stages 5, 6, 7 and the section 4 identity checks, plus the RLS assertions as
   `optermix_app`. Stage 8 and 9 need the new Hub and are M13.
6. **Evidence.** A JSON record per run, labelled "newly executed" with start, end, counts and
   every difference, as `scripts/m10-upgrade-drill.sh:235-242` does; then `docker rm -f` of the
   named container only, never a broad prune (OD-12), and a check that nothing of the prototype
   is left.

## 9. Acceptance criteria (M13)

1. The prototype's fixture run shows zero differences in stages 5 to 7, and each negative
   fixture stops with its named error (recorded evidence, stage F; repeated in CI in M13).
2. On a copy of the owner's database (with the owner's go-ahead): `hub.key` SHA-256 unchanged;
   `hub_id`, Hub fingerprint, every device id, key and fingerprint unchanged; the owner signs in
   with the existing password; an existing session stays valid; an existing desktop and phone
   connect without re-pairing; a revoked device stays refused.
3. An old SQLite image started on the fenced file refuses it and changes no byte (as
   `db.rs:633-648` tests today for a newer schema).
4. The importer refuses a non-empty target, a schema other than 3, the live file path, and an id
   whose first body character is `8`-`z` (`E_ID_OVERFLOW`, F4). **Changed by the final validation
   (F4):** such an id is imported losslessly (UUID v8 plus `legacy_id`) and must round-trip,
   resolve by wire id and keep its references; only ids that fail `is_id` are refused
   (`E_BAD_ID`).
5. A failed transformation leaves the target empty and the source byte-identical.
6. **Rollback security gate (mandatory before the first PostgreSQL release and before the live
   migration).** The gates RG-1 to RG-8 of [ROLLBACK-SECURITY.md](ROLLBACK-SECURITY.md) section 8
   pass on the M13 code: a device, phone, browser session or password revoked or changed after
   `T0` stays invalid after a rollback to the schema-3 file, checked against the previous Hub
   image; a naive restore and a failed replay are refused; a post-`T0` restriction of the owner
   blocks the rollback; no other person gains access. A prototype of RG-2 to RG-5 passed on
   fixtures on 2026-12-10 (final validation RESULTS.md section 7); that is design evidence, not
   this gate.

## 10. Security considerations

- The fixture generator never reads a real database; fixture keys are random bytes, never real
  keys, and the fake password hash cannot be confused with a real one.
- `inventory.json`, staging data and logs hold usernames, IPs and hashes: they live in the
  maintenance folder with mode 0700/0600 and are deleted after the window, as `backup.sh` treats
  its output.
- The importer runs as `optermix_migrator`; the application role never sees the staging schema.
- `op_log` answers may contain relative file paths ([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):97);
  they expire 24 h after cutover in the new store as they do today.

## Later migrations (owner, 2026-12-11)

The security-preserving rollback rules RS1-RS5 and gates RG-1 to RG-8 apply to this migration and to
every later database or schema migration, not only M13: [ROLLBACK-SECURITY.md](ROLLBACK-SECURITY.md) section 9.
