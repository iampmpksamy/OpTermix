# Stage F: PostgreSQL 18 + pgvector prototype, results

**Newly executed** on 2026-12-10 between 19:19 and 19:45 UTC, on the homelab host, in one
throwaway container, on **generated fixtures only**. The live Hub, its container, `/DATA/AppData`
and every existing Docker container, image, volume and network were not touched. Repository state:
branch `milestone/m11-architecture`, HEAD `2ec9c141`. Design under test:
[design/database/POSTGRESQL-SCHEMA.md](../../../../../design/database/POSTGRESQL-SCHEMA.md),
[MIGRATION-PLAN.md](../../../../../design/database/MIGRATION-PLAN.md) section 8,
[ROLLBACK-PLAN.md](../../../../../design/database/ROLLBACK-PLAN.md),
[EVENT-SCHEMA.md](../../../../../design/database/EVENT-SCHEMA.md),
[VECTOR-SEARCH.md](../../../../../design/database/VECTOR-SEARCH.md), `gateway/src/db.rs` (schema 3),
under owner decisions OD-3, OD-4, OD-9 and OD-12 (`design/ARCHITECTURE-DECISIONS.md:72-81`).

What a PASS here means: the mechanism works in PostgreSQL 18.7 with pgvector 1.0.0 on small
synthetic data in this container. It says nothing about production volume, the Rust Hub, or the
owner's real database. Nothing in the product changed.

## 1. Results

| # | Check | Result | One line |
|---|---|---|---|
| 1 | Startup | **PASS** | ready in 2 s; no network, no port, no mount, 3 capabilities |
| 2 | `CREATE EXTENSION vector` | **PASS** | pgvector **1.0.0** on PostgreSQL **18.7** |
| 3 | Schema prototype | **PASS**, 1 design defect | 38 tables in 7 schemas + 5 partitions created; the design's `workspaces` statement does not parse |
| 4 | Foreign keys and integrity | **PASS**, 1 design gap | 19 bad rows refused; a tenant can attach its grant to **another tenant's machine** through the design's plain foreign key |
| 5 | Tenant isolation (RLS enabled and forced) | **PASS** | as `optermix_app`: org A sees 0 rows of B and C in every table, and the reverse; vector search too |
| 6 | JSONB payloads + GIN | **PASS**, 1 finding | queries correct; under RLS the application role **cannot use** the GIN index (operators not LEAKPROOF) |
| 7 | De-duplication by (stream, epoch, seq) | **PASS**, 2 findings | retries and re-sent seqs dropped, also under concurrency; the triple cannot be unique on the partitioned table; a stream name of another tenant silently swallows events |
| 8 | `timestamptz` with a skewed client clock | **PASS**, 1 finding | instants exact to the ms in any session zone; partition by receive time; `clock_skew_ms int` overflows beyond 24.8 days |
| 9 | Full-text search (tsvector, GIN) | **PASS**, same finding as 6 | correct counts under RLS; GIN not used by the application role |
| 10 | Vector search, HNSW, RLS still filters | **PASS** | recall@10 0.994 with iterative scans; 0 rows of other tenants in 100 queries |
| 11 | Transactional outbox, SKIP LOCKED consumer | **PASS** | commit keeps both rows, rollback and failure keep neither; 601 rows, 2 workers, 0 double deliveries |
| 12 | Durable task queue, 2 consumers | **PASS** | 2,000 tasks, 0 double claims, both consumers busy, other tenant untouched; stale fencing token changes nothing |
| 13 | SQLite schema 3 → PostgreSQL on generated fixtures | **PASS** | 624,318 fields compared, 0 differences; ids, keys, hashes identical; 6 negative fixtures + 3 more stop with named errors |
| 14 | Backup and restore (pg_dump / pg_restore) | **PASS** | two databases dumped and restored inside the container; 0 differences in counts, content hashes, RLS, policies, indexes |
| 15 | Migration rollback | **PASS** | source SHA-256 unchanged; fence and roll back before `T0` restores the exact copy; after `T0` the SQLite file lacks a revocation, a preference and a session |

No check is FAIL or BLOCKED. The findings are design issues the prototype exposed (section 5).

## 2. Image, versions, provenance

| Item | Value |
|---|---|
| Tag pulled once | `pgvector/pgvector:1.0.0-pg18-trixie` (the tag named in MIGRATION-PLAN.md:199-200; `pgvector/pgvector:pg18` resolved to the same index digest on 2026-12-10) |
| Index digest (run by this only) | `pgvector/pgvector@sha256:63e9cea029fb69c2afb405eadc3e39e40d0619028d7745d203c04fd3352d3f2d` |
| linux/amd64 manifest | `sha256:4ca949433a6a599383ad36180a0503062f6fbd3863ab5343e00309870436313f` |
| Image size, created | 690,434,345 bytes; 2026-12-08T10:11:30Z |
| PostgreSQL | `PostgreSQL 18.7 (Debian 18.7-1.pgdg13+5) on x86_64-pc-linux-gnu`; `PGDATA=/var/lib/postgresql/18/docker`; image `VOLUME /var/lib/postgresql`; data checksums on (initdb flag) |
| pgvector | `vector` 1.0.0 (`pg_available_extensions` and `pg_extension`); `hnsw.iterative_scan` default `strict_order`, `hnsw.ef_search` 40, `hnsw.max_scan_tuples` 20000 |
| Provenance (`docker buildx imagetools inspect --format '{{json .Provenance}}'`) | SLSA by BuildKit; source `https://github.com/pgvector/pgvector.git#v1.0.0`, commit `5ffa949c3f286ec8fe3b37ec4c17dd24d2522afc`; base `pkg:docker/postgres@18-trixie` (amd64 `sha256:64c8b0d31e4ab6ea665e8426ea406a94bf52de3c05b3a4a8bf713704eefa9328`); built 2026-12-08T10:10:08Z to 10:11:30Z; builder platform linux/arm64; `buildkit_completeness` request false, resolvedDependencies false. No signature was checked (NOT CONFIRMED: no cosign or notation verification was done) |
| Host tools | Docker Engine 29.10.0, buildx v0.39.1 |

## 3. How it was run

### 3.1 Container (OD-12)

`scripts/start.sh`, wrapped as `HEAVY_WAIT_LOCK=14400 scripts/heavy.sh 300 .../start.sh` from the
repository root:

```
docker run -d --name m11-pgproto --network none --cap-drop ALL --cap-add CHOWN --cap-add SETUID --cap-add SETGID \
  --security-opt no-new-privileges --cpus 1 --memory 1g --memory-swap 1g --pids-limit 256 \
  --tmpfs /var/lib/postgresql:rw,size=1g --shm-size 128m \
  -e POSTGRES_PASSWORD -e POSTGRES_INITDB_ARGS=--data-checksums \
  pgvector/pgvector@sha256:63e9cea0...3d2f2d -c shared_buffers=128MB -c maintenance_work_mem=64MB -c max_connections=30 -c timezone=UTC
```

- **Capabilities found by trial** (`--cap-drop ALL` plus): none → container stops (`chown ... Operation
  not permitted`); `SETUID SETGID` → stops; **`CHOWN SETUID SETGID` → runs**. `DAC_OVERRIDE` and
  `FOWNER` are not needed. Side effect seen: root inside the container cannot delete files owned by
  `postgres` (no `DAC_OVERRIDE`).
- **No host mount at all.** OD-12 forbids mounts, so the planned read-only SQL folder was not used:
  every SQL file and every fixture row was streamed through `docker exec -i m11-pgproto psql`
  (`scripts/pg.sh`). The tmpfs is mounted **over the image's `VOLUME` path** `/var/lib/postgresql`;
  without it Docker would have created an anonymous volume. `docker inspect`: `Mounts=[]`,
  `Binds=null`, `NetworkMode=none`, `Ports={}`, `Privileged=false`; interfaces inside: `lo` only;
  network I/O at the end `0B / 0B`.
- **Password**: generated in the start script's shell (`head -c 24 /dev/urandom | base64`), passed
  as an environment variable, never written to a file or printed. Not used afterwards: all access
  was over the local socket, where the image's `pg_hba.conf` allows `trust` (initdb warning in the log).
- **Resources** at the end: memory 788 MiB of 1 GiB, `memory.peak` 822 MiB; the tmpfs held 572 MiB
  (five databases) and **tmpfs pages count against the container's memory limit**.
- **Heavy steps** (pull, start, fixture load + HNSW build, vector recall run, concurrent consumers,
  migration, dump and restore) each ran through `scripts/heavy.sh`, one at a time.

### 3.2 Files

All in this folder; the generated SQLite files and outputs stayed in the session scratchpad.

| File | Role |
|---|---|
| `sql/00-cluster-roles.sql` | roles `optermix_owner` (NOLOGIN), `optermix_migrator`, `optermix_app`, `optermix_worker`; all NOSUPERUSER NOBYPASSRLS |
| `sql/01-database.sql` | `CREATE EXTENSION vector`, the seven schemas owned by `optermix_owner`, helpers `optermix.current_org()`, `current_user_id()`, `client_visible()` |
| `sql/02-schema.sql` | the representative subset (38 tables); every deviation from the design is marked `PROTO:` |
| `sql/03-rls-grants.sql` | ENABLE + FORCE RLS on every table and partition, tenant policies, grants |
| `sql/04-assert-catalog.sql` | start-up assertions of POSTGRESQL-SCHEMA.md section 7.2 item 4 |
| `sql/10-fixtures-tenants.sql`, `11-hnsw-index.sql`, `20-proto-helpers.sql` | tenant fixtures, the per-model HNSW index, test helpers (schema `proto`) |
| `sql/c04-...` to `sql/c14-...` | one file per check |
| `sql/13-import-functions.sql`, `sql/13-migrate-map.sql` | the mapping of MIGRATION-PLAN.md section 3 as SQL |
| `scripts/start.sh`, `pg.sh`, `make-target.sh` | container start, psql wrapper, empty migration target |
| `scripts/gen_sqlite.py` | schema-3 fixture generator (reads `V1`, `V2`, `V3` from `gateway/src/db.rs`) |
| `scripts/migrate.py` | importer and validator (stages 1, 3 to 7, section 4) |
| `scripts/c07-concurrent.sh`, `c11-c12-run.sh`, `c14-backup-restore.sh`, `c15_rollback.py` | concurrency, backup and rollback runs |

## 4. Checks in detail

### Check 1: startup: PASS

Ready 2 s after `docker run` (`pg_isready` + `SELECT 1` + "PostgreSQL init process complete" in
the log). `SHOW data_checksums` = on, `timezone` = UTC.

### Check 2: extension: PASS

`CREATE EXTENSION vector` as `postgres` in each database; `extversion` 1.0.0, schema `public`.
Because `public` was closed (`REVOKE ALL ON SCHEMA public FROM PUBLIC`), the roles need
`USAGE` on `public` to use the `vector` type (01-database.sql).

### Check 3: schema prototype: PASS, one design defect

`sql/00` to `sql/03` applied in 704 ms. Tables per schema: identity 13, infrastructure 10,
synchronization 2, activity 4 (+ 5 monthly partitions of `activity_events`), orchestration 2,
knowledge 4, platform 3. Covered: users, organizations with `kind` and `managing_organization_id`
(OD-4), client groups (`infrastructure.clients`, `identity.membership_clients`), memberships with
the OD-9 role codes, devices; machines, machine_grants; `activity_events` partitioned by
`received_at` with JSONB payload; `orchestration.tasks`; `knowledge_chunks` and
`knowledge_embeddings` with an untyped `vector` column; `synchronization.event_outbox`; and the
tables the migration needs. All six catalog assertions of section 7.2 returned `ok`
(43 relations with RLS enabled and forced; app and worker own nothing, are members of nothing,
have no privilege on any partition).

**Defect D-1.** `infrastructure.workspaces` as printed (POSTGRESQL-SCHEMA.md:175-178) puts
`created_at ..., rev ..., deleted_at ...);` inside a `--` comment; fed verbatim to psql the
statement never ends (`ERROR: syntax error at or near ";"`). Restored in 02-schema.sql.

Other `PROTO:` deviations: `UNIQUE (id, organization_id)` on clients, machines and chunks as targets
of composite keys; a check that only a `client` organization has a managing organization;
`credential_reference_id` and `workflow_run_id` without foreign key (tables not built); the GIN
index `ae_payload`; `event_receipts` extended with the source triple (check 7).

### Check 4: foreign keys and integrity: PASS, one design gap

As `postgres`, in a rolled-back transaction, 19 cases; every bad row refused with the expected
constraint: missing organization (23503); role `member` (not an OD-9 code, 23503); duplicate
membership (23505); ed25519 key of 31 bytes and p256 key of 64 bytes (23514); duplicate public key;
grant capability `sudo`; grant with neither machine nor group; second live machine with the same
`core_id`; non-hex `core_id`; unknown task state; repeated idempotency key; a `standard`
organization with a managing organization; embedding whose `dimension` disagrees with the vector;
**embedding of org A for a chunk of org B (composite FK, 23503)**; a second active embedding model;
an event whose `received_at` has no partition; deleting a machine that grants still reference.
Deleting a chunk cascaded to its embedding (1 → 0).

As `optermix_app` with context org A: writing a row with `organization_id = B` and moving a row to B
are refused by `WITH CHECK` (42501); `TRUNCATE`, `DELETE` on the security audit table, reading a
partition directly, `ALTER TABLE` and `SET ROLE optermix_owner` are refused (42501).

**Gap G-1 (cross-tenant reference).** With the design's plain foreign keys
(POSTGRESQL-SCHEMA.md:205-212), the org A session inserted a grant **in org A pointing at a machine
of org B** (`ACCEPTED`): RLS does not apply to foreign-key checks, and `WITH CHECK` only looks at
the new row's own `organization_id`. The org B machine was invisible to that session (count 0),
yet the reference was accepted; a random id was refused (23503), so the error also tells a caller
whether an id exists in another tenant. The composite key `(chunk_id, organization_id)` that
VECTOR-SEARCH.md:229 names as an alternative refused the same move for embeddings. Recommendation
for M13: composite `(id, organization_id)` foreign keys on every tenant-to-tenant reference.

### Check 5: tenant isolation: PASS

`sql/c05-tenant-isolation.sql`, connected as `optermix_app` (`rolsuper` f, `rolbypassrls` f, owns
nothing). Superuser reference: activity_events A 24,000 / B 24,000 / C 12,000; machines 30 / 20 / 10;
embeddings 1,000 / 18,000 / 1,000; tasks 2,000 / 500 / 0.

| Session | Result |
|---|---|
| owner role (`SET ROLE optermix_owner`, FORCE RLS, no policy for it) | machines 0, events 0, embeddings 0 |
| app, no context | 11 rows visible, all in reference tables (roles, role_permissions, embedding_models) |
| app, org A | every tenant table shows only A (events 24,000, machines 30, embeddings 1,000, tasks 2,000); **rows of B or C: 0** |
| same connection after `COMMIT` | `current_setting('optermix.org_id', true)` = `''` (empty, not NULL); `current_org()` NULL; 11 rows (reference only) |
| app, org B (`kind = client`, managed by A) | only B (events 24,000, machines 20, embeddings 18,000, tasks 500); **rows of A or C: 0** |
| managing org A / client org B | A sees organization `org-a` only; B sees `org-b` only (B can read its own `managing_organization_id` value) |
| a-operator, client group A1 only | machines A1 = 10 + no client = 10; events and chunks of A2: 0 |
| one operator switching A → B on one connection | A: 30/0/0, then B: 0/20/0 |
| person-level tables, b-owner in B | users visible: `b-owner`, `switcher` (members of B); devices: 1 (own) |
| vector search, org A (top 10, HNSW) | 10 rows, 10 of A, **0 of other orgs**; a-operator: 0 of A2; no context: 0 rows |

**Limit L-1 (as the design says at POSTGRESQL-SCHEMA.md:510).** The database trusts the context the
Hub sets: with `org_id = A` and the Instance Administrator's user id (no membership in A), all 30
machines of A were visible. OD-9 ("no automatic access to client content") is therefore enforced
only by the Hub. Option for M13: `current_org()` returns NULL unless a membership (or a live
`emergency_access` row) of `current_user_id()` exists.

**Finding F-1 (helper).** The design's helper `current_setting('optermix.org_id', true)::uuid`
(POSTGRESQL-SCHEMA.md:502) raises `invalid input syntax for type uuid` on a pooled connection after
a context transaction, because the setting reverts to `''`, not NULL. The prototype uses `nullif(..., '')`.

### Check 6: JSONB and GIN: PASS, one finding

As `optermix_app` in org A: `payload @> '{"repository":"repo-3"}'` 1,143 rows (sequential reference
1,143; superuser with org filter 1,143); jsonpath `@? '$.exit_code ? (@ == 1)'` 8,000; array
containment `{"tags":["ops"]}` 8,000; the design's expression index (`payload->>'repository'` for
`git.%`) is used (Bitmap Index Scan on `..._expr_idx`). The GIN index exists on every partition.

**Finding F-2 (RLS and GIN).** `jsonb_contains`, `jsonb_path_exists_opr` and `ts_match_vq` are
not LEAKPROOF (`pg_proc.proleakproof` = f; `uuid_eq` = t). Under RLS the planner must evaluate the
policy before such a user condition, so it cannot use them as index conditions. Measured on 30 rare
rows: superuser with an explicit org filter used the GIN index (70 buffers, 0.42 ms); the
application role scanned the org index and filtered 24,000 rows (3,847 buffers, 86 ms) for the same
answer (30). At this size it is fast enough; at millions of rows per tenant it is not. Options for
M13/M18 (none tested): partitioning or indexing by tenant, a reviewed `SECURITY DEFINER` search
function with an explicit tenant predicate, or marking specific operators LEAKPROOF after review.
Measure before choosing.

### Check 7: de-duplication: PASS, two findings

`sql/c07-dedup-setup.sql` defines `proto.ingest()` in the shape of section 9 (receipt
`ON CONFLICT DO NOTHING`, then the event, then the stream high-water mark); `received_at` and the
tenant come from the Hub, never from the event.

| Step | inserted, duplicates |
|---|---|
| batch 1: stream `mc-a1`, seq 1-100, new ids | (100, 0) |
| batch 2: exact retry | (0, 100) |
| batch 3: seq 51-150 with **new event ids** | (50, 50) |
| batch 4: new epoch, seq 1-10 | (10, 0) |
| stored for `mc-a1` | 160 events, 160 distinct triples, 160 receipts; high water 150 and 10 |
| two sessions ingest the same 2,000 events at once | session2 (2000, 0), session1 (0, 2000); stored 2,000 |

**Finding F-3 (where the unique key can live).** `CREATE UNIQUE INDEX ... ON activity.activity_events
(source_stream, source_epoch, source_seq)` is refused: `unique constraint on partitioned table must
include all partitioning columns` (0A000). Adding `received_at` is accepted but useless (a retry has
a new receive time). The design keys `event_receipts` on `event_id` only
(POSTGRESQL-SCHEMA.md:305) and relies on the high-water mark for the triple (EVENT-SCHEMA.md:142-146);
the prototype puts `UNIQUE (source_stream, source_epoch, source_seq)` on the unpartitioned
`event_receipts`, which proved exact under concurrency.

**Finding F-4 (cross-tenant collision).** Org B ingesting stream `mc-a1`, epoch and seq already
used by org A, got `(0, 5)`: five events silently dropped as "duplicates" of rows B cannot see.
Fix for M13: `organization_id` in the unique key, and stream names bound to the authenticated
emitter (for example the machine id), never chosen freely by it.

### Check 8: timestamptz and a skewed clock: PASS, one finding

Three emitters through `proto.ingest()`: one 7 minutes ahead writing a `+05:30` offset, one at
2020-03-01, one at 2031-07-01. Stored: occurred 2026-12-10 19:38:12.099+00 (exactly its own UTC
reading, difference `00:00:00`; `occurred - received` 6 min 59 s, skew 419,997 ms, quality
`skewed`); 2020-03-01 08:00:00.25+00; 2031-07-01 00:00:00.999+00. All three landed in partition
`activity_events_202612` (receive time), none in 2020 or 2031. The Unix milliseconds were identical
under session zones UTC, Asia/Kolkata and America/New_York (only the display changed). Order by
`occurred_at`: behind < ahead < future; by `received_at`: one batch, adjacent. An event with
`received_at` in 2031 was refused (no partition), as in check 4.

**Finding F-5.** `clock_skew_ms int` (POSTGRESQL-SCHEMA.md:289) holds at most 24.8 days; a clock six
years off (`integer out of range`, 22003) is realistic (a reset real-time clock). The prototype
clamps; M13 should use `bigint`.

### Check 9: full-text search: PASS (finding F-2 applies)

As `optermix_app` in org A: `websearch_to_tsquery('simple', 'docker restart healthcheck')` 8,000
(superuser org A 8,000; all orgs 20,000); `nginx -docker` 8,000; ranked chunks for "restart loop"
returned the three expected texts; chunks matching `raid` 250 (org A) of 5,000 (all). The GIN
indexes `ae_fts` and `chunks_fts` exist; the application role's plans use the org index instead
(F-2); the superuser plan uses the GIN index.

### Check 10: vector similarity, HNSW, RLS: PASS

Index `emb_hnsw_e1 USING hnsw ((embedding::vector(16)) vector_cosine_ops) WHERE model_id = ...`,
built `CONCURRENTLY` (7,216 kB). Org A owns 5 % of the 20,000 embeddings. Plan as
`optermix_app`: `Index Scan using emb_hnsw_e1`, RLS as a filter (400 rows removed), 5.9 ms.
`<=>` is not LEAKPROOF either, but an `ORDER BY` operator is not a qualification, so the index is used.

| `hnsw.iterative_scan` | queries | rows returned (avg, min) | recall@10 vs exact | rows of other orgs |
|---|---|---|---|---|
| `strict_order` (1.0 default) | 50 | 10.00, 10 | **0.994** | 0 |
| `off` | 50 | 1.88, 0 | 0.188 | 0 |

So VECTOR-SEARCH.md:132-140 holds as written: with iterative scans a small tenant gets full
results; without them a tenant filter starves the result. Org B: 10 rows, 0 foreign. A hybrid
query (20 vector candidates joined to chunk text) for the A1-limited operator returned 20 rows,
clients A1 and none only. Run time of the file: 15.0 s.

### Check 11: transactional outbox: PASS

As `optermix_app` in org A: (11.1) event + outbox row in one transaction, committed: 1 event,
1 outbox row. (11.2) the same, rolled back: 0 and 0. (11.3) an outbox row reusing an idempotency
key fails (23505) and its event is not stored either: 0 and 0. (11.4) 600 more rows over three
organizations; two `optermix_worker` sessions run `proto.consume_outbox()` (claim 5 with
`FOR UPDATE SKIP LOCKED`, mark delivered, commit per batch) in parallel: 601 rows, 601 delivered,
0 undelivered, 0 with `attempts > 1`; delivery log 601 rows, 601 distinct, **0 delivered twice**;
worker1 305, worker2 296; 191 switches between workers in delivery order.

### Check 12: durable task queue: PASS

Two `optermix_worker` sessions run `proto.consume_tasks()` in parallel, each claiming one task per
transaction with the query of POSTGRESQL-SCHEMA.md section 9 (`FOR UPDATE SKIP LOCKED LIMIT 1`),
raising the fencing token and writing a `task_attempts` row; tenant context org A. Drained in
2,969 ms: org A 2,000 `ASSIGNED`, **org B 500 still `QUEUED`** (RLS kept the queue per tenant);
claim log 2,000 rows, 2,000 distinct, **0 claimed twice**; consumer1 988, consumer2 1,012; 1,751
switches; 2,000 attempt rows, lease owner matches the log for all 2,000; 0 priority-order
violations per consumer. Fencing (12.2, rolled back): lease expired, consumer3 re-claimed (token
1 → 2); consumer1's late `UPDATE ... WHERE fencing_token = 1` changed nothing (state stayed
`ASSIGNED`, owner consumer3); the update with token 2 set `SUCCEEDED`.

### Check 13: SQLite schema 3 → PostgreSQL on generated fixtures: PASS

**Generator** `gen_sqlite.py` (standard library `sqlite3`): executes `V1`, `V2`, `V3` read from
`gateway/src/db.rs`, `user_version = 3`, then synthetic rows as MIGRATION-PLAN.md:187-195 lists:
1 owner (Argon2id-shaped string, salt spells `FAKE-FIXTURE-SLT`, verifies nothing), 20 sessions
(8 live, 6 revoked, 6 expired), 100,000 audit rows (43 event names, actors `owner`, `system`,
`device:dv_...`, some machine ids that do not exist), 50 desktop devices (random 32-byte keys,
10 revoked, 10 rotated), 30 mobile devices (65-byte keys starting `0x04`), 30 nonces (half expired),
300 pairing windows, 300 pairing requests (desktop and mobile, every state, 40 orphan `machine_id`),
200 machines (every role and route, 20 deleted), 128 cores, 500 sightings, 50 layout caches,
1,000 `op_log` rows (half older than 24 h, both op-id spellings), 10 preferences; Unicode names;
empty and malformed IPs. File 10,579,968 bytes, `integrity_check` ok, `foreign_key_check` empty.

**Importer** `migrate.py` (standard library only; SQL streamed through `docker exec -i ... psql`
as `optermix_migrator`): stage 1 inventory on a read-only open (`mode=ro`) and SHA-256; prechecks;
stage 3 refuses a non-empty target; stage 4 loads the raw rows into `import_stage` with `COPY` and
applies `13-migrate-map.sql` **in one transaction**; stages 5, 6, 7 and the section 4 checks; then
`DROP SCHEMA import_stage`.

| Measure | Value |
|---|---|
| Source SHA-256 before = after | `7092f6ce072a3305f30c9f97f63c8373e0aa11f0fcea6b72dcce0d4f8ea373ba` (file mode 0444) |
| Stage 1 | 0.33 s |
| Stage 4 (one transaction, 10.5 MB SQL stream) | 8.72 s |
| Validation | 11.18 s |
| Total (fixture "downtime" figure asked by MIGRATION-PLAN.md:19-20) | **20.8 s** |
| Stage 5 referential | devices not owned by O 0; machines outside ORG 0; grants without or on deleted machines 0; pairing requests whose machine is gone set NULL 40 = 40 orphans in the source; audit machine ids kept without a machine 687 = 687 |
| Stage 6 row counts | 22 equations, all hold (e.g. sessions 8 = 20 − 6 revoked − 6 expired; nonces 15 = 30 − 15 expired; op receipts 500 = rows younger than 24 h; audit 100,001 = 100,000 + 1 import event; grants 180 = live machines; links 150 = machines with a route; ssh connections 50 = hub-ssh machines; organizations, memberships, workspaces, schema_migrations 1; retention policies 9) |
| Stage 7 semantic | every target row converted back to the SQLite shape: **624,318 fields compared, 0 differences** (times to the ms, JSON parsed, bytes exact, IPs normalized) |
| Section 4 identities | password hash byte-identical; `hub_id` round-trips; Hub public key identical; device fingerprints recomputed in SQL: 0 mismatches (Python: 0); no id or key in both device tables; live session token hashes equal; **10,000 random wire ids** (9 kinds) Python `encode_id` → SQL decode → SQL encode: 10000/10000 |
| Audit chain | 100,001 / 100,001 rows verify, 2 chains (organization, instance); one tampered row in a rolled-back transaction: detected (1) |
| IPs that became NULL | devices 16, audit 22,222 (empty or malformed, counted) |

**Negative fixtures** (each against an empty target; each stopped, source unchanged, target still
empty):

| Fixture | Result |
|---|---|
| a device id in both `devices` and `mobile_devices` | `E_DUP_DEVICE` |
| a 31-byte desktop key | `E_KEY_LENGTH` |
| an id that is not Crockford | `E_BAD_ID` |
| invalid JSON in `capabilities` | `E_BAD_JSON` |
| schema 2 (`user_version` 2) | `E_SCHEMA_VERSION` |
| non-empty target (second run into the migrated database) | `E_TARGET_NOT_EMPTY: target holds 102477 rows` |
| a path under `/DATA/AppData` (a path that does not exist) | `E_LIVE_PATH`, file never opened |
| **an id whose first character is above `7`** (passes `is_id`) | `E_ID_OVERFLOW` |
| invalid JSON with prechecks skipped | `E_TRANSFORM_FAILED: E_BAD_JSON` raised inside the transaction; target rows after failure 0; `import_stage` gone |
| id overflow with prechecks skipped | `E_TRANSFORM_FAILED: E_ID_OVERFLOW`; target rows 0 |

**Finding F-6 (id decoding).** `is_id` (protocol/rea-protocol/src/ids.rs:70) accepts any 26
Crockford characters, but 26 characters carry 130 bits and `encode_id` (`:75`) always writes a
first character `0`-`7`. An id starting `8`-`z` passes validation today and cannot map to a `uuid`
(POSTGRESQL-SCHEMA.md section 2 says the mapping is lossless). The importer must refuse it
(`E_ID_OVERFLOW`, done here); whether `is_id` should also refuse it is for M13.

**Finding F-7 (audit attribution list).** MIGRATION-PLAN.md:103-106 maps `owner` to the user only for
events that "required the owner's session (for example ...)". The prototype used exactly the five
named events, so 36,046 of the owner-attributed fixture rows became `unknown`. The full list is
**NOT CONFIRMED** by the plan and must be fixed in M13.

**Other observations.** The hash-chain document must not contain a `timestamptz` rendered by
`to_json` (it follows the session time zone); the prototype hashes `occurred_at` as Unix ms.
Creating audit partitions for the whole source history needs `SET ROLE optermix_owner` (only the
table owner may add partitions); new partitions get RLS enabled and forced in the same step.
`uuidv7(interval)` of PostgreSQL 18 built time-ordered ids for the old audit rows.

### Check 14: backup and restore: PASS

`scripts/c14-backup-restore.sh`: `pg_dump -Fc` inside the container into the tmpfs, `pg_restore
--exit-on-error` into a second database in the same container, then the same fingerprint query
(`sql/c14-fingerprint.sql`: row count of every table and partition, MD5 over device keys, user
hashes, audit row hashes, embeddings and activity events, RLS flags, policy count, index counts,
owners, grants, extension version) on both sides.

| Database | Dump | Dump time | Restore time | Fingerprint lines | Differences |
|---|---|---|---|---|---|
| optermix_proto (tenants, vectors) | 7,220,113 bytes | 1.08 s | 6.46 s | 52 | **0** |
| optermix_mig (migrated fixture) | 10,926,319 bytes | 1.32 s | 1.34 s | 67 | **0** |

The restored databases kept 43 and 58 relations with RLS enabled and forced, 77 policies, the HNSW
index (proto) and 13 GIN indexes, owner `optermix_owner`. As `optermix_app` with context org B in
the restored database: 20 machines, 0 rows of A, and the vector query still used `emb_hnsw_e1`.
Not tested: WAL archiving, `pg_basebackup`, point-in-time recovery, encryption (section 6).

### Check 15: migration rollback: PASS

`scripts/c15_rollback.py`:

1. Source after the import: SHA-256 equal to before; `user_version` 3; `integrity_check` ok; every
   table count equal to the stage 1 inventory. Rolling back means starting the old Hub on this file.
2. Before `T0` (MIGRATION-PLAN.md section 7): a copy standing for the live file was fenced
   (`user_version` 1000; its SHA-256 changed), then rolled back: the fenced file was kept as
   `.replaced-<UTC>` and the verified copy put in place (SHA-256 equal to the copy, `user_version` 3).
3. After `T0` (2026-12-10 19:42:00 UTC), as `optermix_app` in the migrated database: a device was
   revoked, a preference changed (rev 1 → 2), a browser session created. In the SQLite file the
   same device `dv_04bve5vwenwqggc6tsd64rz27s` is **not revoked** (`revoked` NULL), the preference is
   still rev 1, the session does not exist. Restoring the file alone therefore loses post-`T0`
   writes and would make a revoked device valid again: exactly ROLLBACK-PLAN.md:54-56 and the
   blocking rule R3 (`:16`, `:77-78`). The reconciliation of ROLLBACK-PLAN.md section 4 is design
   only and was **not run**.

## 5. Findings for the design (summary)

| Id | Finding | Where | Suggested action (M13 unless noted) |
|---|---|---|---|
| D-1 | `workspaces` statement does not parse (columns inside a comment) | POSTGRESQL-SCHEMA.md:175-178 | fix the sketch |
| G-1 | plain foreign keys let a tenant reference another tenant's row; FK errors reveal existence | POSTGRESQL-SCHEMA.md:205-212 and every tenant-to-tenant FK | composite `(id, organization_id)` keys, as VECTOR-SEARCH.md:229 suggests |
| L-1 | RLS trusts the Hub-set context; a non-member with context A sees A | POSTGRESQL-SCHEMA.md:510 | consider a membership check inside `current_org()` (OD-9) |
| F-1 | `current_setting(...)::uuid` fails on `''` after a context transaction | POSTGRESQL-SCHEMA.md:502 | `nullif(..., '')` |
| F-2 | JSONB and full-text GIN indexes unusable for the RLS-bound role | sections 6.4, 6.6 | measure at volume; choose a pattern (M13/M18) |
| F-3 | (stream, epoch, seq) cannot be unique on the partitioned event table | POSTGRESQL-SCHEMA.md:301, :305 | unique triple in the unpartitioned receipt table |
| F-4 | another tenant's stream name silently swallows events | EVENT-SCHEMA.md:161 | `organization_id` in the key; stream bound to the authenticated emitter |
| F-5 | `clock_skew_ms int` overflows beyond 24.8 days | POSTGRESQL-SCHEMA.md:289 | `bigint` |
| F-6 | `is_id` accepts ids above 128 bits | ids.rs:70, :75 | importer refuses (`E_ID_OVERFLOW`); review `is_id` |
| F-7 | which `owner` audit events map to the user is not listed | MIGRATION-PLAN.md:103-106 | write the full list |
| F-8 | tmpfs data counts against the container memory limit (572 MiB of 788 MiB used) | test setup | size limits together in later runs |

## 6. What was not tested

- MIGRATION-PLAN.md stages 2 (real backup), 8 (sign-in, signed requests, pairing on the new Hub),
  9 (old clients), 10 (cutover) and 11 (recovery): they need the Rust Hub on PostgreSQL (M13).
- Any copy of the owner's database (owner's go-ahead required, M13).
- WAL archiving, `pg_basebackup`, point-in-time recovery, backup encryption, RPO 15 min / RTO 60 min
  (OD-10), the `optermix_backup` and `optermix_retention` roles.
- `sync_events` ordering by `txid` and its publisher (acceptance criterion 5 of POSTGRESQL-SCHEMA.md).
- Retention: partition detach, purge, `retention.purged` audit events.
- The Hub's start-up refusal tests (three negative tests of acceptance criterion 2), SQLx, connection
  pooling, `LISTEN/NOTIFY`.
- Invitations, service identities, `emergency_access`, the vault, the reconciliation tool of
  ROLLBACK-PLAN.md section 4.
- Real embedding dimensions (768 or more), production volumes, performance, memory of HNSW builds.
- External PostgreSQL over TLS; the default Compose network (OD-3).
- Image signature verification (only provenance was read).

## 7. Cleanup and Docker state

- Removed by exact name: container `m11-pgproto` (`docker rm -f m11-pgproto`). Three earlier trial
  containers of the same name (one with the default five capabilities, two that exited for lack of
  capabilities) were removed the same way before the final start.
- Removed the image pulled for this task, by its exact tag: `pgvector/pgvector:1.0.0-pg18-trixie`
  (`sha256:63e9cea029fb69c2afb405eadc3e39e40d0619028d7745d203c04fd3352d3f2d`); it was the only
  image pulled, and the root disk is shared with production (free on `/`: 9,329 MiB before the
  pull, 8,673 MiB after it, 9,159 MiB after removal). Re-pull by digest to reproduce.
- No volume or network was created. Snapshots taken before the run and after cleanup: containers,
  volumes and networks identical (0 changed). No `prune` of any kind was run.
- A PostgreSQL image that belongs to another
  application and was not touched.

## 8. Notes on how this was run

- The first migration run reported FAIL because the validator compared the integer key `1` of
  `owner` and `hub` with the string `'1'`; fixed in the validator, the target rebuilt, the run
  repeated (PASS above). The fixture was then regenerated once so that live nonces outlive the run
  (+1 h); checks 13 to 15 were repeated on that fixture.
- In the first `E_LIVE_PATH` test the importer, after refusing correctly, tried to hash the refused
  path for its report; the path did not exist (`/DATA/AppData/m11-never-opened/gateway.db`,
  ENOENT), so nothing was read. The importer now never opens a refused source.
- `scripts/heavy.sh` appended its start lines to its own log `.tools/m08/heavy.log`, as it always does.
