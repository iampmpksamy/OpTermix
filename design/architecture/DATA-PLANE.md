# Activity and data plane (target design)

**Status: PROPOSAL, NOT BUILT.** Milestone 11, stage D, written 2026-12-10 against release v0.12.0
(commit `01311af7`). Today the Hub has one SQLite file with an audit table and no activity store
([../audit/CODEBASE-AUDIT.md](../audit/CODEBASE-AUDIT.md):109). No test was run for this file.

It refines modules D1 to D7 of [../system-map/TO-BE.md](../system-map/TO-BE.md) (section 2.4) and
answers master prompt sections 10.4, 14 (storage rules), 16 and 17 at the architecture level,
under SD-1 and SD-2 in [../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md) and the owner
decisions OD-1, OD-3, OD-6, OD-7 and OD-10 there (structured command and AI prompt history on after
an explicit workspace setup authorization; full terminal recording off by default and
output-only; PostgreSQL with pgvector in the default Compose deployment, never published, with an
external server as an option; the retention defaults; RPO and RTO targets).
The schema, the event contract and the migration are written by another stage D agent in
`../database/` (`POSTGRESQL-SCHEMA.md`, `EVENT-SCHEMA.md`, `ER-DIAGRAM.md`, `MIGRATION-PLAN.md`,
`ROLLBACK-PLAN.md`); this file does not define tables.

## 1. What this file decides

1. Three kinds of records, three paths, never mixed: **security audit**, **operational
   activity**, **diagnostic logs**.
2. Every captured event is ordered by its **source sequence**, not by its clock. Occurrence time
   and receipt time are both kept; clock skew is measured, not assumed away.
3. The Hub writes state and its events in **one transaction** with an outbox row; everything
   downstream (sockets, indexer, webhooks) reads the outbox.
4. The security audit log is append-only by database permission and **hash-chained** with signed
   checkpoints held outside the database.
5. Recordings and artifacts live in **encrypted object storage**, never in PostgreSQL rows, and
   PostgreSQL's data directory is never on an SMB share.

## 2. Today

| Part | Today | Evidence |
|---|---|---|
| Hub audit | table `audit` (time, event, detail, actor, machine id, ip); rule "never passwords, codes, keys, tokens, document bodies, input bytes, file contents, task text" | `gateway/src/db.rs:222-240` |
| Audit retention | never pruned; readable only as the last 20 rows | [../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):113-114 (E1, E2) |
| Actor | the literal text `owner` | same file:45 (A4) |
| Connector audit | `audit.jsonl`, 3 files of 5 MiB, oldest dropped | `connector/src/audit.rs:1-2`; same file:117 (E5) |
| Live events | in-memory ring of 4096 events or 8 MiB, new epoch per Hub start | `gateway/src/bus.rs:104`; `protocol/rea-protocol/src/limits.rs:194-195` |
| De-duplication | `op_log`, 24 h, answer and request hash | `gateway/src/workspace_ops.rs:105-121` |
| Diagnostic logs | `tracing` at level `info` to the container log | `gateway/src/main.rs:195-196` |
| Terminal bytes | relayed only, never stored by OpTermix | `gateway/src/ws.rs:7-8`; `gateway/src/attach_v2.rs:21` |
| Backup | `backup.sh` copies the database and `hub.key` in clear, by hand | `deployment/self-host/backup.sh:3-9`; [../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):123-125 |

## 3. Three kinds of records, kept apart

| | Security audit (D2) | Operational activity (D3) | Diagnostic logs |
|---|---|---|---|
| Answers | who was allowed to do what to access and trust | what work happened on which machine, with which result | why the software misbehaved |
| Examples | sign-in, step-up, pairing, enrollment, grant, role, vault use, approval decision, policy change, revocation, deletion, export | terminal lifecycle, command start and end with exit code, file and Git operations, Docker, AI prompt and tool events, tasks, NAS reads, sync conflicts | request ids, error codes, timings, panics |
| Store | PostgreSQL, own schema, hash-chained | PostgreSQL, partitioned by time; recordings in object storage | stdout to the container log; never in PostgreSQL by default |
| Written by | the Hub only, inside the transaction that changes access | machines and clients through ingestion (section 4); the Hub for its own operations | every process |
| Content rule | ids, kinds, results; never secrets or content | redacted payloads under policy (OD-1); never keystrokes or authentication input; never passwords, keys or tokens on purpose (master prompt section 17) | no user content, no secrets, no terminal bytes, no prompts |
| Read by | Owner, Admin, Auditor (TO-BE section 10) | per audience (grant, client, role) | instance administrator |
| Deletion | only by retention expiry, recorded in the chain | by policy or authorized request (section 7) | rotation |

A single operation may produce both an audit record and an activity record (for example, an
approval decision is audit; the task step it unblocked is activity). They share a `trace_id`
(OpenTelemetry-compatible, master prompt section 16), not a table.

## 4. Ingestion from machines and clients (D1)

The envelope is master prompt section 16's concept; its contract is `../database/EVENT-SCHEMA.md`.
Fields this design depends on: `event_id`, `schema_version`, `event_type`, `occurred_at_utc`,
`received_at_utc`, tenant ids, `actor_user_id` (null when unknown), `source_device_id`,
`execution_machine_id`, `trace_id`, `capture_method`, `redaction_applied`, plus
`source_stream`, `source_epoch`, `source_seq` and `clock_skew_ms` added here.

```mermaid
sequenceDiagram
  participant Cap as Capture on machine E8
  participant Outbox as Local SQLite outbox
  participant Link as Machine link
  participant D1 as Hub ingestion D1
  participant PG as PostgreSQL
  Cap->>Outbox: append event with source_seq n, after local redaction
  Outbox->>Link: batch of events from the last acknowledged seq
  Link->>D1: activity.batch over the authenticated link
  D1->>D1: check source owns machine id, envelope valid, policy allows kind
  D1->>PG: one transaction - insert new events, skip seen event ids, advance high-water mark, outbox rows
  D1-->>Link: ack up to seq n
  Link-->>Outbox: delete acknowledged events
```

- **Source identity.** A machine may only report events for its own machine id; a device only
  for itself and its own person. The Hub fills tenant ids from the machine record, never from the
  payload. An actor the machine cannot prove (a local user typing in a local terminal) is
  recorded as the local OS account name in the payload and `actor_user_id = null`; no person is
  invented (master prompt section 16).
- **Sequence numbers.** Each outbox is a stream with a random `source_epoch` (as the bus epoch
  today, `gateway/src/bus.rs:104`) and a gap-free `source_seq`. The Hub keeps a high-water mark
  per (stream, epoch). A repeated `event_id` or a seq at or below the mark is a duplicate and is
  acknowledged without a second insert. A gap is held for a short window, then recorded as a
  `ingest.gap` activity event naming the missing range; nothing is fabricated to fill it.
- **Occurrence and receipt time.** `occurred_at_utc` is the machine's clock at capture;
  `received_at_utc` is the Hub's clock at insert. Both are stored; displays use occurrence time in
  the viewer's timezone and show receipt time on request.
- **Clock skew.** Link heartbeats (15 s, `protocol/rea-protocol/src/limits.rs:50`) carry the
  sender's clock; the Hub estimates the offset from the round trip and stores it per batch as
  `clock_skew_ms`. Above a threshold (proposed 120 s, the same window as signed phone requests,
  `limits.rs:121`) events are marked `clock_suspect` and shown with both times. Times are never
  silently corrected.
- **Out-of-order handling.** Order within a stream is `source_seq`; across streams,
  `occurred_at_utc` then `received_at_utc` then `event_id`. Event tables are partitioned by the
  Hub's **receive** time (settled in stage D with [../database/EVENT-SCHEMA.md](../database/EVENT-SCHEMA.md)
  section 13): an emitter's clock can never place a row in an archived partition; queries by
  occurrence time use an index on `occurred_at_utc`. Derived data (journals, embeddings, counters) is idempotent per
  `event_id` and re-derived for the affected window.
- **Clients.** Browser and app events (sign-in, approval decisions) are produced by the Hub
  routes they call, not sent by the client as free events. A client cannot write activity
  directly.
- **Never an executable queue.** Neither the machine outbox nor the activity store is ever read
  back to re-run anything (SD-2; master prompt section 11).

## 5. Transactional outbox

Every Hub write that other parts must learn about (grant issued, task state, approval decided,
machine edited, ingested batch) writes its domain rows, its audit or activity record, and an
`event_outbox` row in the same transaction. One publisher reads the outbox in commit order and
fans out to: the live sync bus (today's ring becomes a cache fed from the outbox, so a Hub restart
no longer loses events; cursor design in [SYNC-ENGINE.md](SYNC-ENGINE.md)), the indexer
([KNOWLEDGE-PLANE.md](KNOWLEDGE-PLANE.md)), webhooks and exports. Each consumer keeps its own
cursor and de-duplicates by `event_id`; delivery is at least once. Delivered outbox rows are
pruned after every consumer's cursor has passed them and a grace period.

## 6. Append-only and tamper evidence

- **Permission.** The application database role may `INSERT` and `SELECT` the audit tables, never
  `UPDATE` or `DELETE`. Deletion runs only through a retention routine owned by a separate role
  (section 7). Detail: `../database/POSTGRESQL-SCHEMA.md`.
- **Hash chain.** One chain per organization plus one instance chain (events before an
  organization is known, such as failed sign-ins). `record_hash = SHA-256(prev_hash ||
  canonical(record))`, with the canonical form fixed in `../database/EVENT-SCHEMA.md`. Client
  address and user agent sit in a side table outside the hash, so they can expire sooner without
  breaking the chain.
- **Checkpoints.** Every hour, or every N records, the Hub signs `(chain, seq, record_hash, time)`
  with an **audit signing key**, a separate secret kind (TO-BE section 6 lists the Hub's keys;
  this adds one), and writes the checkpoint to object storage and, if configured, to a location
  outside the Hub (a NAS share or the Second Brain export).
- **Verification.** A daily job recomputes each chain from the last verified checkpoint; a break
  is itself a security audit record and an alert to Owners and instance administrators.
- **Limits, stated.** The chain detects change; it does not prevent it. Someone holding both the
  database and the audit signing key can rewrite history unless an outside checkpoint is
  compared. Operational activity gets a lighter form: a Merkle root per ingestion batch, chained while
  the partition is open, and a digest of the partition when it closes (settled in stage D with
  [../database/EVENT-SCHEMA.md](../database/EVENT-SCHEMA.md) section 13).
- **Connector audit file.** The connector's local `audit.jsonl` is shipped through the outbox
  before rotation drops it ([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):117, E5); the
  local file stays as the one record a Hub cannot erase.

## 7. Retention and authorized deletion (D6)

Defaults are the owner's (OD-7); every one is configurable.

| Kind | Default | Who may change |
|---|---|---|
| Security audit | 3 years (OD-7); an instance floor no organization can lower; **the floor is configurable down to a minimum of 1 year, and stricter client and legal requirements win (Q8, owner decision 2026-12-11)** | Instance Administrator raises or lowers the floor, never below 1 year; Owner raises it |
| Structured command history | 5 years | Owner, per organization, client or workspace |
| AI prompt history | 5 years | Owner, per organization, client or workspace |
| AI task and workflow history | 5 years | Owner |
| NAS maintenance history | 5 years | Owner |
| Full terminal recordings | 90 days, and only where a recording policy exists (OD-1) | Owner, per policy |
| Infrastructure metrics | 180 days | Owner |
| Technical knowledge entries and daily journals | no automatic expiry | Owner; authorized deletion still applies |
| Other operational activity (terminal lifecycle, file and Git operations, sync conflicts) | **5 years by default (Q8, owner decision 2026-12-11)**, with the command history it explains | Owner |
| Task artifacts | **project lifetime plus 90 days (Q8, owner decision 2026-12-11)** | Owner |
| Diagnostic logs | container log rotation, **14 days by default (Q8, owner decision 2026-12-11)**; not activity | Instance Administrator |

**Keep Forever.** An authorized person may move their own personal history (structured
commands, AI prompts, operational activity of the personal workspace, OD-1) into a Keep Forever
archive, which retention expiry skips. Client information is never kept indefinitely without the
client organization's authorization (OD-7).

**Storage lifecycle (OD-7).** Each retention class moves through **hot** (PostgreSQL partitions
and object storage on fast local volumes, searchable), **warm** (older partitions compressed,
still queryable, possibly on NAS storage) and **cold archive** (encrypted export files on object
or NAS storage, restorable on request), then expiry. Alongside: **manual export** by an authorized
person; **authorized deletion**; **retention enforcement** by the retention routine; a **backup
lifecycle** in which expired data also leaves backups when their own retention ends; **quota
monitoring** per organization and store; and **retention warnings** to Owners before a class
expires or a quota fills. Stage boundaries (days per stage) are not set by OD-7 and are a design
parameter of M18.

A **legal hold** flag on an organization, client or machine stops expiry. **Authorized
deletion** of activity, recordings or artifacts before expiry: requested by an Owner (or by a
person for their own personal data), approved per policy, executed by the retention routine,
which first writes a deletion record (what range, which policy, who asked, who approved; never
the content) into the audit chain, then deletes rows and objects, then emits deletion events
through the outbox so the knowledge plane removes chunks and embeddings and export targets are
told ([KNOWLEDGE-PLANE.md](KNOWLEDGE-PLANE.md) section 8). Expiry and deletion propagate in the
same way to summaries, embeddings, recordings and search indexes (OD-7). Security audit records are not deleted
before their retention ends; erasing a person replaces their profile data, while audit records
keep only the user id.

## 8. Object storage (recordings, artifacts, exports, checkpoints)

- **Not PostgreSQL.** The database holds metadata only: object id, tenant ids, kind, size,
  SHA-256 of the plaintext and of the stored bytes, wrapping key id, retention class, legal hold.
- **Encryption.** Each object has its own random data key; content is sealed with authenticated
  encryption; the data key is wrapped by the object-storage key-encryption key, which lives
  outside the database (TO-BE section 6). Algorithms and library: chosen in M19 after checking
  current recommendations.
- **Backends.** First an encrypted folder on a local volume; an S3-compatible service optional
  later (TO-BE section 11). Because objects are encrypted, the volume may be on a NAS, including
  an SMB or NFS mount.
- **PostgreSQL's data directory is never on an SMB share** or any network file share; it lives on
  a local volume of the Compose project, or on the external PostgreSQL server an installation
  chooses (master prompt section 14; OD-3).
- **Recordings.** Large recordings, transcripts and artifacts go here (OD-3). Written by the
  recording service (D4) only where policy allows it, output-only in the first release (OD-6),
  with a visible indicator, chunked with timing, integrity-checked by the stored hashes, exportable by an
  authorized person. Format: decided in M19.

## 9. Backup and point-in-time recovery (D7, outline)

```mermaid
flowchart LR
  PG[("PostgreSQL")] -->|"continuous WAL archive"| ENC["Encrypt with backup key"]
  PG -->|"scheduled base backup"| ENC
  OBJ[("Object storage")] -->|"copy of encrypted objects"| DST
  KEYS["Hub keys, each encrypted to an offline recovery key"] --> DST
  ENC --> DST[("Backup target: local volume or NAS")]
```

- Continuous WAL archiving plus scheduled base backups give point-in-time recovery. The tool
  (built-in base backup with WAL archiving, or a dedicated backup tool) is to be chosen in M13
  after checking the official support policy.
- Keys are never in the same unencrypted file as the data (today's flaw,
  [../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):124). Each Hub key (identity, vault
  key-encryption key, object-storage key, audit signing key, backup key) is backed up encrypted
  to a recovery key the owner keeps offline.
- Targets (OD-10; engineering targets until measured): RPO 15 minutes of database changes; RTO
  60 minutes. A restore drill on a throwaway host is recorded each
  quarter and after every schema migration.
- Encrypted backups exist before the vault holds any key (GAP-ANALYSIS dependency 4,
  [../system-map/GAP-ANALYSIS.md](../system-map/GAP-ANALYSIS.md)).

## 10. Left open

- The recording format and the redaction rules (D4, D5; M19), and the capture coverage matrix
  (master prompt section 16): designed in `../activity/` (`ACTIVITY-INTELLIGENCE.md`,
  `COMMAND-AUDITING.md`, `SESSION-RECORDING.md`) by another stage D agent.
- Retention defaults and backup targets: decided (OD-7, OD-10); the two kinds OD-7 does not name
  and diagnostic logs decided by Q8 (2026-12-11, section 13). Open: the day boundaries of the hot
  and warm stages, which are measured in M13 and reviewed before M18 (Q8).
- Whether the activity store needs its own database role per organization for very large tenants.

## 11. Acceptance criteria (M13 audit, outbox and backup; M18 ingestion and activity; M19 recordings)

1. Replaying a batch of 1,000 events three times, out of order and with one gap, stores each
   event once, records one `ingest.gap`, and orders the stream by `source_seq`.
2. A machine clock set 10 minutes ahead produces `clock_suspect` events with both times shown.
3. Killing the Hub between commit and publish loses no event: after restart every consumer
   receives each outbox row at least once and stores it once.
4. Changing one audit row by hand in a test database is reported by the next verification run.
5. The application role's `UPDATE` and `DELETE` on audit tables fail.
6. A deletion request removes the rows, objects, chunks and embeddings in its range and leaves a
   deletion record in the chain.
7. A point-in-time restore to a chosen minute on a throwaway host succeeds and is recorded.
8. Searching the database, object storage and logs of a test run finds no injected test secret.

## 12. Security considerations

- Activity and recordings are the most sensitive data the product will hold; they are gated by
  policy (OD-1, OD-6), redacted before indexing or export, and their limits are stated: redaction is not
  complete and some commands are never seen (master prompt section 17).
- Ingestion trusts a machine only for its own machine id; a compromised machine can lie about its
  own activity, which is why the security audit is written by the Hub, not by machines.
- Backups hold everything; they are encrypted and their keys are separate.
- Diagnostic logs must not become a side channel: no payloads, prompts or paths at `info`.

## 13. Owner decisions of 2026-12-11 (Q8, Q9)

Source: owner decision, 2026-12-11, recorded in
[../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md) "Owner decisions of 2026-12-11".
They fill the retention gaps of section 7 and do not change OD-7.

- **Q8 (owner, 2026-12-11), approved with conditions.** Operational activity: 5 years by default.
  Task artifacts: project lifetime plus 90 days. Diagnostic logs: 14 days by default. Security
  audit: 3 years by default (the same as OD-7), configurable minimum 1 year (new), subject to
  stricter client and legal requirements. Hot and warm boundaries are **measured in M13** (from
  real partition sizes) and **reviewed before M18**. Deletion propagates to authorized derivative
  stores, indexes, recordings and embeddings (section 7; OD-7).
- **Q9 (owner, 2026-12-11), approved.** Authorized cross-organization personal history is
  assembled at query time. Independent client data is never copied automatically into personal
  storage. Keep Forever for client data requires explicit authorization from that client (section
  7, "Keep Forever"; [KNOWLEDGE-PLANE.md](KNOWLEDGE-PLANE.md) section 9).
- Proposed acceptance additions (design; they test the decisions above and add no new rule). M13: the retention policy refuses a security-audit `floor_days` below 365
  and refuses a `keep_days` below a stricter floor that a client or legal policy sets. M18: removing a person from an independent client organization removes that client's
  content from the person's personal history at once, and no row of that client exists outside its
  tenant.
