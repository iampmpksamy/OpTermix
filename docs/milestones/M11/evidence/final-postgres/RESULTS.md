# M11 final validation: PostgreSQL regression tests F1-F5 and rollback security

**Newly executed** on 2026-12-10 between 21:35 and 23:44 UTC (2026-12-11 local), on the homelab
host, in one throwaway container, on **generated fixtures only**. The live Hub, its container,
`/DATA/AppData` and every Docker object not created by this task were not touched. Repository:
branch `milestone/m11-architecture`, HEAD `e9e2501d` when the work ended (the main session committed
other work meanwhile; this folder and the design edits are not committed). Owner's requirements:
M11 final validation prompt sections 6 and 7 (kept outside the repository, OD-5).

What a PASS here means: the mechanism works in PostgreSQL 18.7 with pgvector 1.0.0 on generated
data in this container. It does not certify production readiness, the Rust Hub (which does not use
PostgreSQL yet) or the owner's real database. The stage F evidence
([../stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md](../stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md))
is cited as recorded and was not changed.

## 1. Results

| Test | Command (from the repository root, each through `scripts/heavy.sh`) | Result | Time |
|---|---|---|---|
| Catalog assertions A.1-A.7 | `scripts/make-db.sh optermix_final fixtures` (inside `run-fixture-suite.sh`) | **PASS** 12/12 (roles not superuser or BYPASSRLS; own nothing; RLS enabled and forced on 59 relations; no partition privilege; 44 tenant foreign keys and 63 unique keys all include `organization_id`) | build about 6 s |
| F1 composite keys | `run-sql.sh optermix_final sql/t-f1-composite-keys.sql` | **PASS** 43/43 | 0.14 s |
| F3 de-duplication, sequential | `run-sql.sh optermix_final sql/t-f3-dedup.sql` | **PASS** 13/13 | 0.26 s |
| F3 concurrent ingestion | `scripts/t-f3-concurrent.sh` | **PASS** 10/10 (two rounds of 8 parallel sessions) | 2.26 s + 2.85 s |
| F5 instance administrator | `run-sql.sh optermix_final sql/t-f5-instance-admin.sql` | **PASS** 40/40 | 0.20 s |
| F5 API negative tests | none | **DESIGN ONLY / NOT RUN** (the Hub does not use PostgreSQL yet) | — |
| F4 legacy ids | `scripts/migrate.py --source fixture-legacy.db --db optermix_mig` (in `run-f4-rollback.sh`) | **PASS** (stages 5, 6, 7, section 4, audit chain, F4 checks) | 25.8 s (stage 4 10.3 s, validation 14.7 s) |
| Rollback security | `scripts/t-rollback.sh` (in `run-f4-rollback.sh`) | **PASS** 22/22 (naive restore refused, secure rollback written and 18 checks, failed replay refused, owner restriction blocked) | 5 s (each tool run 0.6-1.4 s) |
| F2 search under RLS | `scripts/run-perf.sh <out> all` | **isolation PASS** (F2.N1-N5); performance **MEASURED** (no pass/fail target exists; section 8) | generation and indexes 5 min 46 s; measurement 32.2 s |

The final consecutive runs are listed in section 10 with their UTC times. Runs that failed before
these, and what each changed, are in section 9: nothing was marked PASS from a run that did not pass.

## 2. Isolation and image

| Item | Value |
|---|---|
| Image (run by digest only) | `pgvector/pgvector@sha256:63e9cea029fb69c2afb405eadc3e39e40d0619028d7745d203c04fd3352d3f2d`; absent at the start, pulled by digest through `heavy.sh` at 21:35:58-21:36:18 UTC; after the pull `docker image inspect`: Id `sha256:63e9cea0...3d2f2d`, RepoDigests the same digest, created 2026-12-08T10:11:30Z, 690,434,345 bytes (equal to the stage F record) |
| Versions | `PostgreSQL 18.7 (Debian 18.7-1.pgdg13+5)`; `vector` 1.0.0; `btree_gin` 1.3; `pg_trgm` 1.6; data checksums on |
| Container | `m11final-pg-1`, started 21:36:40 UTC by `scripts/start.sh` through `heavy.sh` ("ready after 2s") |
| `docker inspect` | `NetworkMode=none`, `PortBindings={}`, `Privileged=false`, `CapDrop=[ALL]`, `CapAdd=[CAP_CHOWN, CAP_SETGID, CAP_SETUID]`, `Binds=null`, one mount: the named volume `m11final-pg-data` created by this task at `/var/lib/postgresql`; memory limit 3 GiB, 2 CPUs, 256 pids, `no-new-privileges`; inside, only `lo` |
| Why a volume, not a tmpfs | the F2 data set is several GB and a tmpfs counts against the memory limit (stage F finding F-8); the owner's rule allows a new named volume |
| Not used | no Docker socket, no host path, no published port, no network, no other container or volume |
| Access | `docker exec -i m11final-pg-1 psql` over the local socket (`scripts/pg.sh`); the password generated at start was never written or used |

## 3. The revised schema

`sql/00-cluster-roles.sql` to `sql/06-ingest.sql` build the corrected design of commit `d0dafc57`
plus the changes this run found (marked `FINAL:` in the SQL): 46 tables in 7 schemas (plus
partitions), every tenant-to-tenant reference a composite `(x_id, organization_id)` key, the
context functions of F5, the receipt and stream keys of F3, the `legacy_id` columns of F4 and the
security journal of the rollback design. `sql/10-fixtures.sql`: three organizations (A standard; B
an independent client organization managed by A; C unrelated), client groups, nine people
(owner, operator limited to client group A1, viewer, a removed member, a suspended member, an
owner each for B and C, two Instance Administrators without membership), machines, credentials,
tasks, projects, terminal sessions, recordings, 900 activity events, 450 knowledge chunks with
8-dimensional embeddings and an HNSW index. All values are synthetic.

## 4. F1 tenant-scoped composite keys: PASS

`sql/t-f1-composite-keys.sql`, as `optermix_app` with organization A's owner context (an active
member), then as the superuser:

- **Negative (23503 expected, all got 23503):** a grant on B's machine (F1.02), on B's machine
  group (F1.03), to B's service identity (F1.04); A's group with B's machine (F1.06); A's task
  assigned to B's machine (F1.08); an SSH connection to B's machine (F1.10) or **with B's
  credential** (F1.11); an attempt for **B's task** (F1.13), a dependency on B's task (F1.15), an
  approval for B's task (F1.17), a sub-task under B's task (F1.18); A's task in **B's project**
  (F1.19), a knowledge entry in B's project (F1.21), a project in B's workspace (F1.22); A's
  terminal session pointing at **B's recording** (F1.23), a recording of B's terminal session
  (F1.25); a workspace and a membership limit in B's client group (F1.27, F1.28); an embedding of A
  for B's chunk (F1.29).
- **Positive controls (ACCEPTED expected, all accepted):** the same references inside A
  (F1.01, .05, .07, .09, .12, .14, .16, .20, .24, .26).
- **No existence oracle:** the error for an existing machine or credential id of B equals the
  error for a random id, uuids masked (F1.30, F1.31); the application role's error detail shows
  "Key is not present in table ..." without the key values.
- Writing `organization_id = B` or moving a row to B: 42501 from `WITH CHECK` (F1.32, F1.33).
- **Superuser (no RLS):** the same cross-tenant pairs are refused (F1.40 to F1.44); moving A's
  machine that A's grant uses to B is refused (F1.45, with a control that the update targeted a row).
- `ON DELETE SET NULL (project_id)` and `(recording_id)` clear the reference and keep
  `organization_id` (F1.46, F1.47): the column-list form not run in stage F.

**Found by this run, fixed in the schema and the design:** the first run failed F1.29 with
`23505 duplicate key value violates unique constraint "knowledge_embeddings_chunk_id_model_id_key"`:
a unique key without `organization_id` answers "exists" before the composite foreign key can
answer "not present", so it leaks another tenant's keys. Every unique key of a tenant table now
contains `organization_id` (catalog check A.7, which also found `space_layout_cache`'s primary key
on `machine_id` alone); catalog check A.6 found the emergency-access reference to its audit event
without the organization. Both fixed; the rerun passed.

## 5. F4 legacy identifiers: PASS (on fixtures)

Fixture: the stage F generator, unchanged (`../stageF-postgres/scripts/gen_sqlite.py --seed 11`),
then `scripts/inject_legacy_ids.py`, which gives 17 rows an id whose first body character is
`8`-`z` (accepted by `is_id`, `protocol/rea-protocol/src/ids.rs:70`; 130 bits) and changes every
reference with it: 4 desktop devices (one revoked, one with a rotated key, one owning connector
machines, one with approved pairing requests), 2 phones (one revoked, one with live nonces), 5
machines (with cores, layout cache, sightings, a Hub-SSH machine, a deleted one), 2 pairing
windows, 2 pairing requests, 2 sightings, plus one orphan machine id in an old audit row;
`PRAGMA foreign_key_check` empty, `integrity_check` ok.

Mapping (`sql/01-database.sql`): `optermix.wire_to_uuid` gives the 16 bytes for a first character
`0`-`7` (as before) and otherwise a **UUID version 8** from SHA-256(`optermix-legacy-id-v1|` + wire
id); every migrated row keeps its wire id in `legacy_id` (unique index, `CHECK` that it maps to the
row's id). `scripts/migrate.py` is the stage F importer with that change (no `E_ID_OVERFLOW`).

Results (final run 23:43:20-23:43:46 UTC, `out/f4-migrate-legacy.json`):

- Stage 1 counted the ids above 128 bits per column (devices 4, phones 2, machines 5, pairing
  windows 2, pairing requests 2 plus 2 window, 18 device and 5 machine references, sightings 2 plus
  13 `seen_by`, cores 4, layout cache 1, nonces 2, owner devices 3, audit and op-log machine ids 6,
  audit device actors 3).
- Stage 5 referential, stage 6 counts (22 equations), stage 7 semantic comparison: **624,318
  fields, 0 differences**. Stage 7 converts every target row back to the SQLite shape, so every
  reference to a legacy id (machine owner device, pairing request device and machine, cores,
  sightings, cache, nonces, audit actor and machine) came back as the original text.
- Pairing identities: device public keys byte-identical, fingerprints recomputed with 0
  mismatches, live session hashes equal, Hub id and key unchanged; the 10,000 random 128-bit wire
  ids round-trip as in stage F.
- F4 checks: 17/17 legacy rows are UUID v8; Python and SQL derive the same uuid for all 17; all 17
  resolve by wire id (uuid plus `legacy_id`) and round-trip; 10,000 random ids above 128 bits:
  10,000 distinct uuids, all v8, all round-trip, none equal to a migrated 16-byte id; a `legacy_id`
  moved to another row is refused by the `CHECK`. The orphan audit machine id keeps its text in
  `detail.legacy_machine_id`.
- Audit chain 100,001/100,001 rows verify (2 chains); a tampered row is detected.

Not tested: a copy of the owner's database (M13, owner's go-ahead); the Rust implementation of the
mapping; whether `is_id` should refuse new ids above 128 bits.

## 6. F5 instance administrator isolation: PASS (database); API: DESIGN ONLY / NOT RUN

Design under test (`sql/03-rls-grants.sql`): the request settings are no longer trusted. Policies
call `optermix.read_org(<schema>)` (an active member, or an Instance Administrator with a live,
audited emergency grant naming that data class) and `optermix.write_org()` (members only). These
`SECURITY DEFINER` functions belong to `optermix_ctx` (NOLOGIN, NOBYPASSRLS), which sees only the
caller's own membership, user and grant rows. Client-group limits come from the membership.
Emergency access exists only through `optermix.grant_emergency_access`, which writes the audit
event in the same transaction; a foreign key makes a grant without its audit event impossible.

`sql/t-f5-instance-admin.sql` (the Hub is simulated as setting the **wrong** context: organization
A plus a caller who must not see A):

| Caller, context A | Direct SQL (all tenant tables) | Keyword (tsvector, trigram, JSONB) | Vector top-10 and hybrid | Write |
|---|---|---|---|---|
| Instance Administrator, no grant | 0 rows (F5.01) | 0, 0, 0, 0 (F5.02-05) | 0, 0 (F5.06-07) | refused 42501 (F5.09) |
| member of C only; removed member; suspended member | 0 (F5.11-13) | | | |
| administrator, context B (client organization) | 0/0/0 (F5.14) | | | |
| owner of A (control) | 300 events, rare word found (F5.20) | | 10 of A, 0 foreign (F5.21) | |
| operator limited to client group A1, even after setting the old `client_ids = '*'` | only A1 and no-client rows; 0 of A2 (F5.22, F5.23) | | | |
| administrator **with** a grant `{activity, knowledge}` for 30 minutes | 300 events (F5.33); machines 0, outside the scope (F5.36) | rare word of A found, of B not (F5.34) | 10 of A, 0 foreign (F5.35) | UPDATE changes 0 rows, INSERT refused (F5.37, F5.38) |
| the same grant, context B; another administrator | 0 (F5.39, F5.40) | | | |
| expired grant; grant row for a non-administrator; ended grant | 0 (F5.44, F5.45, F5.46) | | 0 (F5.46) | |

Also: the database roles of the Hub are not superuser and not BYPASSRLS (F5.00, A.1); a
non-administrator calling the grant function gets 42501 (F5.30); a short reason or more than 8
hours is refused (F5.31, F5.32); the application role cannot insert a grant directly (F5.10); a
grant row without its audit event fails the foreign key (F5.43); the grant has its
`emergency_access.granted` audit event in A's chain with a previous hash (F5.41) and a journal row
(F5.42); the same pooled connection after `COMMIT` returns 0 rows and no error (F5.47). The three
smaller stage F items: the `workspaces` statement builds (F5.48) and a six-year clock skew is
stored exactly as `bigint` (F5.49, F5.50).

**API negative test: DESIGN ONLY / NOT RUN.** The matching check
([../../../../../design/database/POSTGRESQL-SCHEMA.md](../../../../../design/database/POSTGRESQL-SCHEMA.md)
section 7.3): before any `set_config`, the Hub checks that the authenticated person has an active
membership in the organization of the request, or a live emergency grant whose scope covers the
route's data class; otherwise it answers the same neutral 404 as for a missing object and sets no
context. Emergency use is read-only, shown to the organization's Owner and Auditors, and every
request under it writes an audit event (OD-9). The negative tests (the callers of the table above
against every tenant-reading route, keyword search and vector retrieval) need the Rust Hub on
PostgreSQL: M13/M14.

## 7. Rollback security: PASS (prototype)

Design: [../../../../../design/database/ROLLBACK-SECURITY.md](../../../../../design/database/ROLLBACK-SECURITY.md).
`scripts/t-rollback.sh` on the database migrated in section 5:

1. `T0` recorded in `platform.schema_migrations` (journal position 0: the import is not
   journalled). After `T0`, as the new Hub would: a desktop with a legacy id revoked, a phone
   revoked, a desktop key rotated with its grace period already ended, the owner's password
   changed, a migrated browser session revoked, a new session, a new desktop paired by the owner,
   a preference and a machine name changed, a second person added with a membership, a grant and a
   device, then the membership removed and the grant revoked. The triggers wrote 13 journal rows.
2. **R.N1 naive restore** (the verified copy alone, what stage F check 15 showed): **refused** by
   the oracle (exit 4, no file). It listed 5 resurrected credentials: the revoked desktop, the
   revoked phone, the rotated desktop (2 keys PostgreSQL no longer accepts), the revoked session
   and the old owner password.
3. **R.S1 secure rollback:** written (exit 0, 1.42 s): 2 revocations, 1 rotation, 1 password, 1
   session revocation and 1 owner device replayed; the second person's device, membership and
   grant not imported (no schema-3 form, so refused: safe direction); 1 preference and 1 machine
   name by `rev`; oracle: 0 resurrected. Then `scripts/check_rollback_target.py` (the previous
   Hub's rules applied to the rows: `gateway/src/devices.rs:205-226`, `gateway/src/link.rs:1000-1008`,
   `gateway/src/auth.rs:273`): R.01 the verified copy would still accept the revoked desktop;
   R.02 and R.03 the desktop and the phone **revoked after `T0` are refused** in the rollback
   target; R.04-R.06 the rotated desktop accepts only its new key; R.07 and R.08 the new password
   hash, not the old; R.09 the revoked session stays revoked; R.10 the post-`T0` session is absent;
   R.11 the owner's new desktop is live; R.12 the removed person's device is absent; R.13 a device
   revoked before `T0` stays refused; R.14 and R.15 preference and machine name follow
   PostgreSQL; R.16 audit rows `rollback_replayed` and `rollback_reconciled`; R.17 schema 3,
   `integrity_check` ok, `foreign_key_check` empty; R.18 legacy ids present. **18/18 PASS.**
4. **R.F1 replay failure:** the replay of the desktop revocation skipped on purpose: **refused**
   (1 resurrected device), no file.
5. **R.B1 owner restriction:** the owner's own grant revoked after `T0`: **blocked**
   (`E_ROLLBACK_BLOCKED`), no file.

The verified copy's SHA-256 (`2e79c9a3...85663e` in the final run) was the same at the start and
the end of every run. NOT RUN: the previous Hub image on the result, real signatures, real clients, vault
credentials, the journal hash chain.

## 8. F2 row-level security and search performance: MEASURED; isolation PASS

**Data set (generated, `sql/30-perf-generate.sql`):** 40 organizations, skewed: org 01 holds
1,001,379 of **2,000,000 activity events** (three monthly partitions), org 20 holds 11,344, the tiny
org 40 holds 952; 120,000 knowledge chunks; **120,000 embeddings of 384 dimensions** (org 01
59,878, org 20 696, org 40 50), random vectors; the rare word `needle` in 20 events each of org 01
and org 20, a rare payload value in 20 events each. Database 2,306 MB; load 140.6 s (events),
21.5 s (chunks), 11.1 s (embeddings); B-tree and GIN indexes 0.1 to 3.0 s each; HNSW (m 16,
ef_construction 64) 73.0 s for the global partial index and 68.6 s for the per-organization
partitions; 2 CPUs, 3 GiB, `shared_buffers` 512 MB. Measurement run 22:48:48-22:49:20 UTC
(`scripts/run-perf.sh <out> measure`, 32.2 s). Each line below is the median of 5
`EXPLAIN (ANALYZE, BUFFERS)` runs after a warm-up, as the role named. **RLS was never disabled for
an application path; S0 rows are a superuser baseline, labelled, for comparison only.**

### 8.1 Keyword search (`activity_events`, 2,000,000 rows)

| Query | S0 superuser, literal org filter (baseline) | R1 `optermix_app`, forced RLS (InitPlan policy) | R0 stage F policy form (function per row) | D1 reviewed `SECURITY DEFINER` function | D1 + composite GIN `(organization_id, search_tsv)` | L1 operators marked LEAKPROOF (comparison only) |
|---|---|---|---|---|---|---|
| K1 rare word, org 01 (1,001,379 rows) | 0.04 ms, 11 buffers | **471 ms, 96,468 buffers read, 1,001,359 rows filtered** | 496 ms | 52.8 ms, 4,985 buffers | **0.49 ms**, 56 buffers | 0.23 ms |
| K2 rare word, org 20 (11,344 rows) | 0.83 ms | 11.3 ms, 10,723 buffers, 11,324 filtered | 11.1 ms | 1.09 ms | 0.45 ms | 0.43 ms |
| K3 latest 20 of a common word, org 20 | 0.06 ms | 0.18 ms | 0.23 ms | 0.39 ms | 0.40 ms | 0.16 ms |
| K4 latest 20 of a common word, org 01 | 0.05 ms | 0.14 ms | — | 0.93 ms | 0.42 ms | — |
| K5 rare JSONB value, org 01 | 0.05 ms | **512 ms**, 96,467 buffers | — | 49.3 ms | — | 69.9 ms |

Plans (text plans in the run output): under RLS the full-text and JSONB conditions are applied as a
**filter after** the organization's B-tree index (`Recheck Cond: organization_id = (InitPlan 1)`,
`Filter: ... search_tsv @@ ...`), because `ts_match_vq` and `jsonb_contains` are not `LEAKPROOF`
(`uuid_eq` is). Inside the D1 function, whose owner role `optermix_search` has the policy
`USING (true)` and whose query carries `organization_id = (SELECT optermix.read_org('activity'))`,
the GIN index is used (`BitmapAnd` of `search_tsv_idx` and the organization index), and with the
composite `btree_gin` index a single `Bitmap Index Scan` on `(organization_id, search_tsv)` does
both. Answers were equal in every variant (K1: 20, K5: 20). The composite index built in 2.1 s.

Isolation of the search paths (all PASS): F2.N1 to F2.N3 an Instance Administrator without
membership or grant gets 0 from the D1 keyword, latest-rows and trigram functions; F2.N4 no
context gives 0; F2.N5 0 rows from the global and the partitioned vector search.

Findings:
- The InitPlan policy form made no difference here (R1 and R0 equal): with an index on
  `organization_id` the planner already evaluates a stable function once as an index condition.
  It is kept because it also helps sequential scans; this is not a measured gain.
- A per-tenant **partial** GIN index (`WHERE organization_id = <org 20>`) is used only with the
  literal organization (S0 0.05 ms); under RLS (12.1 ms) and in the D1 function (0.61 ms, the
  general GIN) it is not, because the organization is a run-time value there. Not a pattern.
- Recent rows of a common word are fast in every variant (the organization's time index is walked
  until 20 rows match). The problem is a **rare** term or JSONB value in a **large** organization.

### 8.2 Vector search (120,000 x 384, HNSW, `ef_search` 40)

`proto.recall`: 20 random query vectors per line, as `optermix_app` under RLS; approximate top-10
against the exact top-10 over the same visible rows (index scans off). Columns: rows returned
(mean, minimum), recall@10, rows of other organizations, mean and 95th-percentile ms. G = one global
partial HNSW index (VECTOR-SEARCH.md section 3); P = LIST partitions by organization (own
partitions for orgs 01-04, one default partition for the other 36), HNSW per partition.

| Org (vectors) | Variant | Rows (mean / min) | recall@10 | Foreign rows | Mean / p95 ms |
|---|---|---|---|---|---|
| 01 (59,878) | G, `strict_order` | 10 / 10 | 0.060 | 0 | 22.2 / 34.8 |
| 01 | P, `strict_order` | 10 / 10 | 0.095 | 0 | 7.9 / 16.4 |
| 20 (696) | G, iterative scan `off` | **0.30 / 0** | 0.030 | 0 | 12.6 / 15.4 |
| 20 | G, `strict_order` (1.0 default) | 10 / 10 | 0.105 | 0 | 51.0 / 111.7 |
| 20 | G, `relaxed_order` | 10 / 10 | 0.355 | 0 | 25.0 / 30.1 |
| 20 | P, `strict_order` | 10 / 10 | 0.205 | 0 | 20.7 / 46.5 |
| 40 (50) | G, `strict_order`, `max_scan_tuples` 20,000 | **4.90 / 2** | 0.155 | 0 | 53.4 / 74.5 |
| 40 | G, `strict_order`, `max_scan_tuples` 100,000 | 10 / 10 | 0.650 | 0 | 152.0 / 182.4 |
| 40 | P, `strict_order` | 10 / 10 | 0.745 | 0 | 31.0 / 57.0 |

One fixed query vector, org 20: G 21.7 ms (22,664 buffers, 857 rows removed by the RLS filter);
P 14.4 ms (13,972 buffers, 264 removed); superuser exact scan with a literal filter (baseline) 0.73
ms. **Recall is low in every line because the vectors are uniform random in 384 dimensions**, where
nearest neighbours are almost equidistant (the worst case for any approximate index); the absolute
recall says nothing about real embeddings. The comparisons hold: without iterative scans a small
tenant gets almost nothing (0.3 rows); with the default bound of 20,000 scanned tuples the tiny
tenant (0.04 % of the vectors) gets 4.9 of 10 rows; raising the bound fixes it at 3 times the
time; per-organization partitions give the tiny tenant full results at 31 ms. No variant returned
a row of another organization.

### 8.3 Remaining scaling limits and the pattern proposed for M13/M18

1. **RLS-filtered full-text and JSONB search does not use GIN.** Cost grows with the organization's
   row count, not with the matches: 471-512 ms for 1,000,000 rows of one organization (it would be
   seconds at 10 million). Proposed: reviewed `SECURITY DEFINER` search functions (owner NOLOGIN,
   NOBYPASSRLS, policy `USING (true)` only for that role, tenant and client predicates written in
   from `read_org()` / `visible_clients()`, pinned `search_path`, `EXECUTE` only for
   `optermix_app`), backed by composite `btree_gin` indexes `(organization_id, search_tsv)` (and the
   same for JSONB paths that are searched): 0.45-0.49 ms here, and the isolation tests pass. Cost:
   every such function is security-critical code that needs review and its own negative tests.
   Marking `ts_match_vq` or `jsonb_contains` LEAKPROOF also worked (0.23-0.43 ms) but is a catalog
   change by the superuser, applies to every role and query, is lost on a new cluster, and is not
   proposed without a PostgreSQL-level review.
2. **Small tenants on one shared HNSW index** depend on iterative scans and on
   `hnsw.max_scan_tuples`; a tenant with under about 0.1 % of the vectors gets fewer than k rows at
   the default bound. Proposed: per-organization LIST partitions for large organizations plus a
   default partition (measured above), or a raised bound for small ones; to be chosen with real
   embeddings (768+ dimensions) in M26.
3. **Builds:** a parallel index build places `maintenance_work_mem` in shared memory; the
   container's `--shm-size` must exceed it (section 9). HNSW builds took 69-73 s for 120,000 x 384
   on 2 CPUs; at 768 dimensions and millions of rows they are long, scheduled jobs.
4. Not measured: 768+ dimensions, more than 2 million events, concurrent queries, cold caches
   after restart, `halfvec`, write load during index builds.


## 9. Runs that failed before the recorded ones

Each was a real failure; the cause and the change are given. Raw outputs are in the session
scratchpad (`m11/final/postgres/out/`), not in the repository.

| When (UTC) | What failed | Cause | Change |
|---|---|---|---|
| 21:44-21:50 | building the fixture database | `client_id = ANY ((SELECT ...))` is read as a subquery (uuid = uuid[]) | `CAST((SELECT ...) AS uuid[])` |
| 21:52 | catalog check A.6 | the emergency-access foreign key to its audit event had no `organization_id` | composite key, audit table `UNIQUE (id, received_at, organization_id)` |
| 21:53 | F1.29, F1.45 | F1.29: **design defect**, a unique key without the organization leaks existence (23505); F1.45: test bug, no grant row in that transaction | unique keys with `organization_id` (A.7 added, which then found `space_layout_cache`); the test inserts its grant |
| 22:04 | F3 concurrent round 2 (99 events missing) | test bug: event ids `md5('conc' \|\| g)` of round 1 collided with `md5('conc2' \|\| g)` (for example `conc21`); the receipt key correctly treated them as duplicates | salts with a separator |
| 22:26 | F3 concurrent round 2: **deadlock 40P01** | **design defect**: a session held a receipt and waited for the stream row while another held the stream row and waited for that receipt | the ingestion binds and locks the batch's streams first, in sorted order (`sql/06-ingest.sql`) |
| 22:18, 22:27 | F5 file stopped twice | test SQL errors (a data-modifying `WITH` inside an expression; untyped literals in a `UNION`) | rewritten; no product change |
| 22:28-22:29 | F2 generator, twice | an aggregate over only outer columns (`string_agg(v.a[...])`); the first fix did not apply (a `sed` pattern that matched nothing) | the subquery's own column referenced |
| 22:32 | F2 generator | the row-security loop also picked the partitions' indexes | `relkind IN ('r','p')` |
| 22:38 | F2 HNSW build: `could not resize shared memory segment ... to 802181152 bytes: No space left on device` | **setup finding**: a parallel index build puts `maintenance_work_mem` (768 MB) in shared memory, larger than the container's `--shm-size 512m` (the pgvector README's advice; stage F used 64 MB) | `maintenance_work_mem` 448 MB; data set regenerated |
| 22:45 | F2 measurement helper: `round(double precision, integer)` does not exist | test helper bug | cast to `numeric`; measurement rerun on the same data |

## 10. Final consecutive runs

All through `scripts/heavy.sh`, one after another, after the last change to any SQL file or script:

| UTC | Command | Result |
|---|---|---|
| 22:39:17-22:45:05 | `scripts/run-perf.sh <out> all` (database, data set, indexes; its measurement step stopped on a helper error, section 9) | data set and indexes built |
| 22:48:48-22:49:20 | `scripts/run-perf.sh <out> measure` | F2 section 8; F2.N1-N5 PASS |
| 23:42:14-23:42:22 | `scripts/run-fixture-suite.sh <out>` | catalog 12/12, F1 43/43, F3 13/13, F3 concurrent 10/10, F5 40/40; "suite failures: 0" |
| 23:43:11-23:43:13 | `stageF-postgres/scripts/gen_sqlite.py --seed 11`, `scripts/inject_legacy_ids.py` | fresh fixture, 18 ids changed (17 rows plus one orphan audit reference), foreign keys and integrity ok |
| 23:43:19-23:43:51 | `scripts/run-f4-rollback.sh` (`W=<scratchpad>/final2`) | F4 PASS (25.8 s); rollback 22 PASS lines, 0 FAIL |

A first attempt of the last two lines at 23:42 used the fixture generated at 22:06: its live
browser sessions had expired (the generator gives them one hour), so the importer correctly
migrated none, and the rollback test stopped at "no rows returned" for the session it revokes.
The fixture was regenerated (same generator, same seed) and both reran; the time limit of the
fixture is a property of the test data, not of the design.

## 11. Not tested, NOT CONFIRMED

- The Rust Hub on PostgreSQL, so every **API** negative test (F5) and the stage 8 and 9 checks of
  MIGRATION-PLAN.md. DESIGN ONLY / NOT RUN.
- The previous Hub image started on the rollback result; real ed25519 and P-256 signatures; real
  clients (ROLLBACK-SECURITY.md section 8, gate RG-1).
- A copy of the owner's database (owner's go-ahead, M13).
- Production volume: F2 used 2,000,000 events and 120,000 embeddings of 384 dimensions on 2 CPUs
  and 3 GiB; real models of 768 or more dimensions, tens of millions of events and concurrent load
  were not measured.
- The worker role still trusts the raw organization setting (it has no person); reviewed in M14.
- The journal hash chain, journal retention and the start-up check of the journal triggers.
- `sync_events` ordering and the replay of ordinary writes from it.

## 12. Cleanup and Docker state

At 23:43:59-23:44:02 UTC, by exact name only: `docker rm -f m11final-pg-1`; `docker volume rm
m11final-pg-data`; `docker image rm pgvector/pgvector@sha256:63e9cea029fb69c2afb405eadc3e39e40d0619028d7745d203c04fd3352d3f2d`
(the image was absent before this task and pulled by it). Afterwards no container, volume or image
of these names exists. No `prune` of any kind, no other Docker object touched. Free space on `/`:
23,880 MB at the start, 14,633 MB just before cleanup (other jobs on the host also used space), 20,007
MB after. Generated SQLite fixtures and raw outputs stay in the session scratchpad
(`m11/final/postgres/`).
