# OpTermix semantic search: pgvector design

**Status: PROPOSAL, NOT BUILT.** Milestone 11, stage D, written 2026-12-10 against release
v0.12.0. No indexer, embedding or search exists today
([../system-map/GAP-ANALYSIS.md](../system-map/GAP-ANALYSIS.md):86, K1). This file is the
database side of [../architecture/KNOWLEDGE-PLANE.md](../architecture/KNOWLEDGE-PLANE.md)
(modules K1, K2), which decides *what* is indexed and the audience model; here are the tables,
indexes, queries, re-embedding, deletion and isolation. Requirements: master prompt sections 14
and 22.

**Source for every pgvector statement below:** the pgvector project README, fetched with a plain
`curl -s` GET from `raw.githubusercontent.com/pgvector/pgvector/master/README.md` on 2026-12-10
(install tag `v1.0.0`, "supports Postgres 15+"). Anything not in that README is marked
NOT CONFIRMED. No pgvector code was run for this file.

**Corrected 2026-12-11** with the stage F prototype (PostgreSQL 18.7, pgvector 1.0.0, recorded
2026-12-10 on generated fixtures, [../../docs/milestones/M11/evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md](../../docs/milestones/M11/evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md),
"stage F results" below): the embedding-to-chunk key is now composite (F1, section 3 and 8), and
the full-text branch's index use under row-level security is an open item (F2, section 5).

## 1. What this file decides

| # | Decision |
|---|---|
| V1 | Only **redacted** records are chunked and embedded: an event with `redaction.applied = false` is never read by the indexer ([EVENT-SCHEMA.md](EVENT-SCHEMA.md) section 12; KNOWLEDGE-PLANE section 2). Security audit events are never embedded |
| V2 | Three tables: `knowledge.embedding_models`, `knowledge.knowledge_chunks`, `knowledge.knowledge_embeddings` |
| V3 | One embedding column of type `vector` **without** a fixed dimension; one HNSW **partial expression index per model**, as the README's FAQ shows for mixed dimensions |
| V4 | Index type **HNSW** with cosine distance (per model, recorded in the model row); IVFFlat not used at first |
| V5 | Hybrid search: PostgreSQL full text and vector search, each filtered by tenant and audience **inside** the SQL, merged with reciprocal rank fusion |
| V6 | Exactly one active model per query; a model change re-embeds into a new partial index and switches when complete |
| V7 | Tenant isolation by forced row-level security on both tables plus the audience predicate; per-organization partitioning only when measured recall requires it |
| V8 | Deletion propagates by a job written in the same transaction as the source deletion; physical removal from backups follows the backup retention, and this is stated |

## 2. What is chunked

From KNOWLEDGE-PLANE section 2, with the source table each chunk points to:

| `source_kind` | Source row | Chunk content (redacted text only) | One chunk is |
|---|---|---|---|
| `command` | `activity.command_executions` | command line, cwd, exit code, duration, machine name | one command, or a run of up to 20 commands in one terminal within 10 minutes (proposal) |
| `ai_message` | `orchestration.ai_messages` | prompt or response text, tool name and redacted arguments | one message, split at about 1,000 tokens of the model (proposal) |
| `event` | `activity.activity_events` of types `task.*`, `git.*`, `file.*`, `docker.*`, `nas.*`, `backup.*`, `sysadmin.*` | the event's `search_text` | one event |
| `recording_marker` | `activity.session_recordings` markers | the command markers only, never the recorded bytes | one marker window |
| `entry` | `knowledge.knowledge_entries` | title and body | one section of the entry |

Never chunked: security audit events, diagnostics, terminal output, recording bytes, client file,
repository or NAS contents (unless a per-project policy with its own approval says so,
KNOWLEDGE-PLANE section 2), anything whose redaction failed.

## 3. Tables

```sql
CREATE TABLE knowledge.embedding_models (
  id uuid PRIMARY KEY,
  name text NOT NULL, version text NOT NULL,            -- version or content digest of the model files
  dimension int NOT NULL CHECK (dimension BETWEEN 1 AND 2000),   -- README: vector indexes up to 2,000 dims
  distance text NOT NULL CHECK (distance IN ('cosine','l2','inner_product')),
  runtime text NOT NULL CHECK (runtime IN ('local','remote')),
  status text NOT NULL CHECK (status IN ('building','active','retired')),
  created_at timestamptz NOT NULL, activated_at timestamptz, retired_at timestamptz,
  UNIQUE (name, version));
CREATE UNIQUE INDEX one_active_model ON knowledge.embedding_models ((true)) WHERE status = 'active';

CREATE TABLE knowledge.knowledge_chunks (
  id uuid PRIMARY KEY,                                   -- UUID v7
  organization_id uuid NOT NULL REFERENCES identity.organizations,
  client_id uuid, workspace_id uuid, project_id uuid, machine_id uuid, actor_user_id uuid,
  kind text NOT NULL CHECK (kind IN ('evidence','generated')),
  source_kind text NOT NULL CHECK (source_kind IN ('command','ai_message','event','recording_marker','entry')),
  source_id uuid NOT NULL,                               -- row id in the source table
  source_event_id uuid,                                  -- the activity event, when there is one
  source_received_at timestamptz,                        -- partition key of that event (fast purge by month)
  entry_id uuid REFERENCES knowledge.knowledge_entries ON DELETE CASCADE,
  source_artifact_ref text,                              -- object key of a task artifact, if any
  occurred_at timestamptz NOT NULL,
  sensitivity text NOT NULL CHECK (sensitivity IN ('normal','sensitive')),   -- AI text is 'sensitive'
  redaction_ruleset text NOT NULL,
  chunk_no int NOT NULL, chunk_hash bytea NOT NULL,      -- SHA-256 of content and ruleset
  content text NOT NULL,                                 -- redacted
  search_tsv tsvector GENERATED ALWAYS AS (to_tsvector('simple', content)) STORED,
  created_at timestamptz NOT NULL,
  UNIQUE (organization_id, source_kind, source_id, chunk_no),
  UNIQUE (id, organization_id));                         -- F1: target of the composite key below (sql/02-schema.sql)
CREATE INDEX chunks_fts ON knowledge.knowledge_chunks USING gin (search_tsv);
CREATE INDEX chunks_scope ON knowledge.knowledge_chunks (organization_id, client_id, occurred_at DESC);
CREATE INDEX chunks_purge ON knowledge.knowledge_chunks (organization_id, source_received_at);

CREATE TABLE knowledge.knowledge_embeddings (
  id uuid PRIMARY KEY,
  organization_id uuid NOT NULL,                         -- copied from the chunk, for RLS without a join
  client_id uuid,                                        -- copied, for the audience filter before ranking
  chunk_id uuid NOT NULL,
  model_id uuid NOT NULL REFERENCES knowledge.embedding_models,
  model_version text NOT NULL, dimension int NOT NULL,   -- as recorded at embedding time
  embedding vector NOT NULL,                             -- no typmod: several models can coexist
  created_at timestamptz NOT NULL,
  UNIQUE (organization_id, chunk_id, model_id),         -- final validation (F1): was (chunk_id, model_id), which
                                                         -- answered 23505 "exists" for another tenant's chunk
  CHECK (vector_dims(embedding) = dimension),
  -- F1, as run in sql/02-schema.sql: an embedding's tenant must be its chunk's
  FOREIGN KEY (chunk_id, organization_id) REFERENCES knowledge.knowledge_chunks (id, organization_id) ON DELETE CASCADE);
-- one per model, created when the model row is inserted (example for a 768-dimension cosine model):
CREATE INDEX CONCURRENTLY emb_hnsw_<model> ON knowledge.knowledge_embeddings
  USING hnsw ((embedding::vector(768)) vector_cosine_ops) WHERE model_id = '<model uuid>';
CREATE INDEX emb_scope ON knowledge.knowledge_embeddings (organization_id, client_id, model_id);
```

Notes:

- **Permissions are attributes, not lists.** A chunk stores organization, client, workspace,
  project, machine, actor and sensitivity; the caller's rights are evaluated at query time against
  current memberships and grants (KNOWLEDGE-PLANE section 4). A revoked grant applies on the next
  query; nothing needs re-indexing.
- `vector_dims` is in the README's function reference (section "Vector Functions"). The `CHECK`
  keeps a row from claiming a dimension its vector does not have.
- `CREATE INDEX CONCURRENTLY` for HNSW: the README's "Indexing" advice ("create indexes
  concurrently to avoid blocking writes"). The `one_active_model` index allows exactly one row with
  `status = 'active'`.
- Embedding `NULL` and zero vectors are not indexed (README FAQ); the indexer never writes them.
- `STORAGE PLAIN` and `halfvec` reduce the working set (README "Storing"); both are M26 tuning
  options, not first choices.

## 4. Index types and trade-offs

From the README ("Indexing", "HNSW", "IVFFlat", "Filtering", "Scaling"):

| Option | What the README says | For OpTermix |
|---|---|---|
| No index (exact search) | default; perfect recall | used when the audience filter leaves few rows (a small client); also the recall reference in tests |
| **HNSW** | multilayer graph; better speed-recall trade-off than IVFFlat; slower build, more memory; can be built on an empty table (no training step); options `m` (16), `ef_construction` (64); query option `hnsw.ef_search` (40) | **chosen**: the corpus grows from zero, and a model's index must exist before data arrives |
| IVFFlat | lists; faster build, less memory, lower speed-recall; build after data exists; `lists` from row count, `probes` from `sqrt(lists)` (the 1.0 default) | not used first; reconsidered if HNSW memory does not fit the host |
| `halfvec` / half-precision index | up to 4,000 dimensions, smaller index | if a chosen model has more than 2,000 dimensions, or memory is short |
| Binary quantization with re-ranking | smallest, fastest build at scale | only at large scale; not expected for a homelab |
| Partitioning per tenant (LIST) | for multitenancy, a shared approximate index lets one tenant affect another's recall and speed; use list partitioning or separate tables | adopted only when measured recall for an organization falls below the target (section 9) |

Build constraints on this host: the README says HNSW builds are much faster when the graph fits
`maintenance_work_mem`, and that a Docker container needs `--shm-size` at least that large for
parallel builds. The home host runs one heavy job at a time, so index builds are scheduled jobs
with a capped `maintenance_work_mem` (value set in M26 after measurement).

**Filtered queries.** The README states that pgvector 1.0 turns on **iterative index scans** for
HNSW by default, bounded by `hnsw.max_scan_tuples` (20,000 by default) and `work_mem ×
hnsw.scan_mem_multiplier`; before 1.0 they had to be enabled. So a tenant or audience filter after
the index scan keeps scanning instead of returning too few rows, up to those bounds. A query that
hits the bound returns fewer results, never results outside the filter. The README also warns
that a distance threshold in `WHERE` can regress with iterative scans and recommends a
`MATERIALIZED` CTE with the threshold outside; OpTermix queries follow that form.

## 5. Hybrid search

Every query runs as `optermix_app` (or the knowledge worker role) with the tenant context of
[POSTGRESQL-SCHEMA.md](POSTGRESQL-SCHEMA.md) section 7.3, so RLS applies to both branches. The
audience predicate (`knowledge.audience_ok(...)`, a `STABLE` function reading the session
settings and current grants) is applied in **both** branches before ranking:

```sql
WITH q AS (SELECT $1::vector(768) AS v, websearch_to_tsquery('simple', $2) AS t),
vec AS MATERIALIZED (
  SELECT chunk_id, row_number() OVER (ORDER BY d) AS r FROM (   -- index scan first, then number
    SELECT e.chunk_id, e.embedding::vector(768) <=> q.v AS d FROM knowledge.knowledge_embeddings e, q
    WHERE e.model_id = $3 AND e.organization_id = optermix.current_org() AND optermix.client_visible(e.client_id)
    ORDER BY d LIMIT 200) nearest),
fts AS MATERIALIZED (
  SELECT chunk_id, row_number() OVER (ORDER BY rank DESC) AS r FROM (
    SELECT c.id AS chunk_id, ts_rank_cd(c.search_tsv, q.t) AS rank FROM knowledge.knowledge_chunks c, q
    WHERE c.search_tsv @@ q.t AND c.organization_id = optermix.current_org() AND optermix.client_visible(c.client_id)
    ORDER BY rank DESC LIMIT 200) ranked),
fused AS (
  SELECT chunk_id, sum(1.0 / (60 + r)) AS score FROM (SELECT * FROM vec UNION ALL SELECT * FROM fts) u
  GROUP BY chunk_id)
SELECT c.id, c.kind, c.source_kind, c.source_id, c.source_event_id, c.occurred_at, f.score
FROM fused f JOIN knowledge.knowledge_chunks c ON c.id = f.chunk_id
WHERE knowledge.audience_ok(c.client_id, c.machine_id, c.project_id, c.actor_user_id, c.sensitivity)
ORDER BY f.score DESC LIMIT $4;
```

- The README names reciprocal rank fusion (and a cross-encoder) for combining full-text and
  vector results; the constant 60 is a starting value, tuned in M26.
- The finer audience check (machine grants, own items, sensitivity) runs on the fused set; the
  two inner branches are already limited to the organization and the caller's clients, so no
  other client's row can take a rank slot. Counts and snippets are computed after the final
  filter (KNOWLEDGE-PLANE section 5). If the final filter removes rows, the inner `LIMIT 200` is
  widened and the query repeated, never relaxed.
- Snippets come from `content`, which is already redacted. The query text is not stored; it is
  embedded by the same model and discarded.
- Mixing models is refused: `$3` must be the active model, or the query fails.
- The partial expression index is used only if the planner can match `model_id = <literal>` and
  the `vector(768)` cast. The model id and dimension are therefore written into the SQL text from
  the active model row (they are not user input), or the session uses
  `plan_cache_mode = force_custom_plan`; with a generic plan and a bound `$3` the index would not
  match. Which of the two is used, and an `EXPLAIN` check in CI: M26.
- `websearch_to_tsquery` and `ts_rank_cd` are PostgreSQL text search functions (PostgreSQL 18
  docs, text search chapter); the `simple` configuration is used because commands and paths are
  not English prose.
- **Open item F2 (full-text branch under RLS).** The `@@` operator (`ts_match_vq`) is not
  `LEAKPROOF`, so under forced RLS the planner applies the policy first and `optermix_app` did
  not use `chunks_fts`: the plan used the organization index instead (stage F results check 9;
  counts were correct). On activity events the same effect cost 86 ms and 3,847 buffers against
  0.42 ms and 70 buffers with the GIN index, for 30 rare rows among 24,000 (check 6 follow-up).
  The vector branch is not affected: `<=>` is not `LEAKPROOF` either, but an `ORDER BY` operator
  is not a qualification, so `optermix_app` used the HNSW index, with recall@10 0.994 and 0 rows
  of other organizations over 50 queries (check 10). Candidate patterns, none tested: filtering on
  indexed tenant columns first or per-tenant partitions or indexes; a reviewed `SECURITY DEFINER`
  search function with an explicit tenant predicate; marking specific operators `LEAKPROOF` after
  review. Measure at volume, decide in M13/M18 ([POSTGRESQL-SCHEMA.md](POSTGRESQL-SCHEMA.md)
  section 6.4).
- **Final validation (2026-12-10, executed, [../../docs/milestones/M11/evidence/final-postgres/RESULTS.md](../../docs/milestones/M11/evidence/final-postgres/RESULTS.md) section 8).** Full-text: the
  reviewed `SECURITY DEFINER` function with a composite `(organization_id, search_tsv)` GIN index
  answered a rare word in a 1,000,000-row organization in 0.49 ms, against 471 ms on the plain RLS
  path ([POSTGRESQL-SCHEMA.md](POSTGRESQL-SCHEMA.md) section 6.4, proposal for M13/M18). Vector:
  120,000 random 384-dimension vectors in 40 organizations, as `optermix_app` under RLS, 0 rows of
  other organizations in every variant. Without iterative scans an organization with 0.6 % of the
  vectors got 0.3 rows of 10; with `strict_order` 10 rows (51 ms mean), `relaxed_order` 10 rows
  (25 ms). An organization with 0.04 % of the vectors got only **4.9 of 10 rows** at the default
  `hnsw.max_scan_tuples` 20,000; 10 rows with 100,000 (152 ms) or with per-organization LIST
  partitions (31 ms). Recall@10 was low in every variant (0.06-0.75) because random uniform vectors
  are the worst case for any approximate index; it is not a measure of real embeddings, so the
  recall target and the partition point stay open (section 9) and are measured with the chosen
  model in M26.

## 6. Re-embedding when the model changes

1. An Instance Administrator registers model M2 (`status = 'building'`). The Hub creates its
   partial HNSW index concurrently on the still-empty set of M2 rows.
2. A job (`platform.jobs`, kind `knowledge.reembed`) walks chunks in `id` order, writes M2
   embeddings in batches, and records progress. It runs at a bounded rate and only when no other
   heavy job runs.
3. Searches keep using M1 throughout.
4. When every live chunk has an M2 embedding, one transaction sets M1 `retired` and M2 `active`.
5. After a grace period (proposed 7 days, for rollback to M1), M1 embeddings are deleted in
   batches and its index is dropped. Rolling back inside the grace period is the reverse switch.
6. A redaction ruleset change re-chunks the affected sources: a new `chunk_hash` replaces the old
   chunk (its embeddings cascade) and is embedded with the active model.
7. A remote model (`runtime = 'remote'`) is used only where an organization or client policy
   allows it; each batch sent is an activity event naming the model and the data kind, with no
   content (KNOWLEDGE-PLANE section 7).

## 7. Deletion propagation

| Trigger | Same transaction writes | The job then |
|---|---|---|
| Retention purge of an event partition (POSTGRESQL-SCHEMA.md section 8) | `platform.jobs` `knowledge.purge_range` (organization, month) | deletes chunks by `(organization_id, source_received_at)`; embeddings cascade |
| Authorized deletion of a scope (client, machine, project, dates) | job `knowledge.purge_scope` + `deletion.executed` security event | deletes matching chunks; marks generated entries that cite deleted events `stale` |
| Deletion of AI message text | job for that `source_id` | deletes its chunks |
| Knowledge entry deleted | (cascade) | chunks and embeddings go with it |
| Organization deleted | job `knowledge.purge_org` | deletes all chunks; if per-organization partitions exist, drops them |
| Any of the above with a Second Brain export | `synchronization.event_outbox` deletion notice | delivered to the integration; `second_brain_sync.deletion_cursor` advances |

- Stale generated entries are regenerated from the remaining sources or removed; a statement
  without a remaining source is dropped (KNOWLEDGE-PLANE section 6).
- Deleted HNSW entries leave index work for vacuum; the README advises `REINDEX INDEX
  CONCURRENTLY` before `VACUUM` when vacuum is slow. The retention job does this after large purges.
- **Limit, stated plainly:** deleted rows stay in WAL archives and base backups until those
  expire (the PITR window and backup retention, [ROLLBACK-PLAN.md](ROLLBACK-PLAN.md) section 5).
  An external system that already received an export can be asked to delete, not forced.

## 8. Tenant isolation

1. `knowledge_chunks` and `knowledge_embeddings` carry `organization_id` and have forced RLS with
   the policy of POSTGRESQL-SCHEMA.md section 7.3 (organization plus `client_visible`). Embeddings
   copy `organization_id` and `client_id` so the policy needs no join.
2. An embedding's tenant equals its chunk's through the composite foreign key
   `(chunk_id, organization_id)` (section 3). Decided 2026-12-11 (F1): plain foreign keys ignore
   row-level security, so a plain key let a tenant attach rows to another tenant's rows and told it
   whether an id exists there (stage F results check 4, gap G-1). The composite key refused an
   embedding of organization A for a chunk of organization B (23503) and still cascaded on delete
   (recorded 2026-12-10, same check). The trigger alternative is dropped. The same rule covers
   `knowledge_chunks.entry_id` and every other tenant-to-tenant reference
   ([POSTGRESQL-SCHEMA.md](POSTGRESQL-SCHEMA.md) section 5).
3. The audience predicate runs in SQL before ranking and counting; no application-side filtering
   after a cross-tenant query.
4. A client group inside an organization (OD-4) is isolated by `client_id`; an independent client
   organization (OD-4, preferred) is isolated by `organization_id` like any other tenant, with
   its own chunks, embeddings and Second Brain integrations. A Viewer of client A
   never sees a rank, count or snippet of client B (master prompt section 22: no exposure of one
   client's activity to another through retrieval).
5. Query vectors and caches are per request; nothing computed for one tenant is reused for another.
6. Retrieved text is data: no search result can start a command, task or approval (KNOWLEDGE-PLANE
   section 1, rule 7).

## 9. Left open

The embedding model and its dimension (local first, for example through an optional Ollama
service; nothing is chosen here); chunk sizes; the recall target and the measured point at which
per-organization partitions are introduced (final validation: needed for very small tenants at
the default `hnsw.max_scan_tuples`, section 5); HNSW parameters; the RRF constant; whether
`halfvec` storage is used; how the full-text branch uses its GIN index under RLS (F2, section 5;
M13/M18).

## 10. Acceptance criteria (M26; schema fields in M13)

1. With pgvector installed, a migration creates the three tables; a second model of another
   dimension coexists, each with its own partial HNSW index (catalog check).
2. Seeded test: a secret string present before redaction is absent from `content`, `search_tsv`
   and any embedding input log; an event with `redaction.applied = false` produces no chunk.
3. Two organizations and two clients: 1,000 searches as a Viewer of client A return no row, count
   or snippet of B or of the other organization, with and without the HNSW index.
4. Recall check: for 200 fixed queries, approximate results include at least the target share of
   exact-search results (exact search via `SET LOCAL enable_indexscan = off`, README "Monitoring");
   the target is set in M26.
5. Model switch: during re-embedding every search answers with the old model; after the switch
   no query uses the old model; rollback within the grace period works.
6. Deleting a client's activity removes its chunks and embeddings within one job cycle and leaves
   one `deletion.executed` event; a search for a seeded phrase from that client returns nothing.

## 11. Security considerations

- Embeddings can leak content: approximate inversion of text embeddings is a published research
  topic, so vectors are treated as sensitive as the text they came from (same RLS, same backups,
  same deletion). This is a caution, not a measured property of any model: NOT CONFIRMED for the
  model OpTermix will choose.
- A remote embedding model sees the redacted text; only policy can allow it, and it is logged.
- Prompt injection: retrieved chunks shown to an AI agent are untrusted input; they are labelled
  as retrieved data and never turned into actions (KNOWLEDGE-PLANE section 1).
- Generated entries are labelled `generated`, link their sources, and are never evidence for
  "done", an approval or an audit answer.
