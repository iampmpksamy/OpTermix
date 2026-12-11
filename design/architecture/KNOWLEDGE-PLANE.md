# Knowledge plane (target design)

**Status: PROPOSAL, NOT BUILT.** Milestone 11, stage D, written 2026-12-10 against release v0.12.0
(commit `01311af7`). No indexer, search, journal, export or MCP server exists today
([../system-map/GAP-ANALYSIS.md](../system-map/GAP-ANALYSIS.md) section 1.5). No test was run for
this file.

It refines modules K1 to K5 of [../system-map/TO-BE.md](../system-map/TO-BE.md) (section 2.5) and
answers master prompt sections 10.5 and 22 at the architecture level. Its only input is the
activity and data plane ([DATA-PLANE.md](DATA-PLANE.md)); its access rules are the control
plane's ([CONTROL-PLANE.md](CONTROL-PLANE.md) section 6). The vector schema and index choices are
in `../database/VECTOR-SEARCH.md`, and the Second Brain and MCP detail in `../knowledge/`, both by
other stage D agents.

## 1. What this file decides

1. Only **redacted, authorized activity records** are indexed. Client file contents are never
   indexed by default, and security audit records are never embedded.
2. Every chunk and embedding carries its tenant, source event, model and version, and an
   **audience** that is evaluated against *current* grants at query time.
3. Search filters by audience **before** ranking, counting and snippet building.
4. Generated knowledge (journals, troubleshooting records, summaries) is stored apart from
   evidence, labelled as generated, and linked to its source events.
5. Deletion flows from the data plane's outbox into chunks, embeddings, generated items and
   exports.
6. Local models are preferred; without one, the plane runs on full-text search alone.
7. Retrieved text is data. Nothing in this plane can start a command, a task or an approval.

## 2. What is indexed

| Source | Indexed | Condition |
|---|---|---|
| Command events (command line, exit code, folder, duration, machine) | yes | `redaction_applied`, and the organization's or client's indexing policy allows commands |
| AI prompts, responses, tool-call summaries | yes | same, with a separate policy switch (prompts may hold secrets); **off until explicitly enabled in the personal workspace, and off by default for independent client organizations (Q10, owner decision 2026-12-11)** |
| Task and workflow results, approval outcomes (not the decision record itself) | yes | policy |
| File and Git events (path, operation, commit message, diff statistics) | yes | policy; paths only |
| Terminal recordings | only their searchable command markers | a recording policy exists (OD-1; output-only, OD-6) and indexing of markers is allowed |
| Infrastructure and NAS events | yes | policy |
| Generated journals and troubleshooting records | yes, as their own kind | always marked generated |
| Client file contents, repository contents, NAS contents | **no** by default | only by an explicit, per-project policy with its own approval; never automatic (TO-BE K1 boundary) |
| Security audit records | **no** embeddings | searchable through structured audit queries by Owner, Admin, Auditor only |
| Diagnostic logs | no | — |
| Anything with `redaction_applied = false` or a failed redaction | no | held back and reported |

## 3. Indexing pipeline (K1)

```mermaid
flowchart LR
  OB["Data plane outbox: new, changed, deleted events"] --> EL{"Eligible? redacted, policy allows, not on hold for deletion"}
  EL -->|"no"| SKIP["Skip and count, no content kept"]
  EL -->|"yes"| CH["Chunk: one event or a short session window"]
  CH --> FT["Full-text vector in PostgreSQL"]
  CH --> EM["Embedding by the configured model"]
  FT --> ST[("knowledge chunks with metadata")]
  EM --> ST
```

- The indexer is a run mode of the Hub binary (TO-BE section 11), reading the outbox with its own
  cursor; it is idempotent per `event_id` and chunk hash.
- Full-text search uses PostgreSQL's built-in text search with a GIN index; semantic search uses
  pgvector. Versions of PostgreSQL and pgvector: chosen in `../database/` from official sources;
  none is named here.
- Embedding runs at a bounded rate so it never competes with terminal relay; on the home host
  only one heavy job runs at a time.

## 4. Embedding and chunk metadata

| Field | Why |
|---|---|
| organization, client, workspace, project, machine | tenant isolation and filtering |
| source event ids, source artifact id | every result links back to evidence |
| occurred time of the source | time filters ("last month") |
| audience attributes: organization, client, machine, project, sensitivity class, actor | evaluated at query time against current memberships and grants |
| embedding model name, model version or digest, dimensions, created time | re-embedding on model change; mixing models in one query is refused |
| redaction version | re-index when redaction rules improve |
| chunk hash | idempotency and de-duplication |
| kind: `evidence` or `generated` | the two are never confused |

Permissions are not copied as a list of users into each chunk; the chunk holds the *attributes*
the control plane decides on, so a revoked grant takes effect on the next query without
re-indexing (the stale-permission risk in GAP-ANALYSIS K1).

## 5. Hybrid search (K2)

1. Resolve the caller's audience: organization, client set, machines with `view` or activity
   rights, own items (CONTROL-PLANE section 6). A service identity resolves to its token's scopes.
2. Run the full-text query and the vector query, **each** restricted by the audience predicate in
   SQL, under row-level security for the caller's organization.
3. Merge the two ranked lists (reciprocal rank fusion as the starting method; tuning in M26).
4. Build snippets only from rows already returned; compute counts after filtering.

Approximate vector indexes can drop rows when a filter is applied after the index scan; how the
chosen pgvector release handles filtered queries, and whether to partition vectors per
organization, is decided in `../database/VECTOR-SEARCH.md`. A query never falls back to an
unfiltered scan.

## 6. Generated knowledge (K3)

| Output | Built from | Labels |
|---|---|---|
| Daily technical journal (per person, per project) | the day's authorized activity of that scope | `generated`, model and version, prompt template version, time, source event ids per entry |
| Troubleshooting record | a failure event, the commands and changes that followed, the event that showed it fixed | same, plus "verified by" pointing to the success event, or "not verified" |
| Project summary | task and workflow results, Git events | same |

- Each statement in a generated item links to at least one source event; a statement the
  generator cannot link is dropped, not shown.
- Generated items are stored in their own tables, shown with a "generated" badge, and never
  count as evidence for "done", for an approval or for an audit answer.
- A journal is generated on request or on a schedule per policy; regeneration replaces the
  previous version and keeps its history.
- "Reusable command history" is a list of past commands with their sources. Using one is a
  person copying it into a terminal they control; the plane never runs it.

## 7. Local processing preferred

- The default is local: embeddings and summaries by a model on the Hub host or the local network,
  for example an optional Ollama service. Ollama in `defaults/programs.json:27` today is only an
  agent icon entry with no `run` ([../orchestration/EXISTING-AGENT-CAPABILITY-AUDIT.md](../orchestration/EXISTING-AGENT-CAPABILITY-AUDIT.md):209), not this integration.
- A remote model is used only when an organization or client policy names it, after redaction,
  and every call is an activity event (what kind of data, which model, no content in the log).
- With no model configured, K1 stores full-text only and K3 is off; search still works.
- On a home install, model jobs share the host with other containers; the indexer and
  journal jobs run one at a time with a CPU limit.

## 8. Deletion propagation

| Trigger (data plane outbox) | Knowledge plane action |
|---|---|
| Event or recording deleted by retention or authorized deletion (OD-7: deletion and retention propagate to summaries, embeddings, recordings and search indexes) | delete its chunks and embeddings; mark generated items that cite it as stale and regenerate or withdraw them |
| Policy narrowed (indexing of a kind turned off) | delete chunks of that kind in that scope |
| Client or organization removed | delete all its chunks, embeddings, generated items |
| Model changed | re-embed in the background; old vectors stay until replaced, never mixed in one query |
| Export target | send a deletion notice by webhook naming event ids; record per target whether it confirmed |

Exports and Second Brain copies are outside OpTermix's control once delivered; deletion there is
"where feasible" (master prompt section 22) and the export record says which targets did not
confirm.

## 9. Tenant isolation in retrieval

- One organization's chunks are never in another's result set, count or snippet; the same holds
  between clients of one organization unless the caller is authorized for both. An independent
  client organization (OD-4) has its own chunks, embeddings, generated items and Second Brain
  integrations; a person who switches organizations searches one organization at a time.
- The personal workspace (OD-1) offers long-term history across all machines the person is
  authorized for. Its search is assembled at query time from each organization the person
  currently belongs to, under that organization's audience rules; no chunk is copied across a
  tenant boundary (Q9, owner decision 2026-12-11: assembled at query time; independent client data is never copied automatically into personal storage). A personal Keep Forever archive (OD-7) may hold content of a client
  organization only with that client's explicit authorization (Q9; OD-7: client information is not kept
  indefinitely without it).
- Service identities for Second Brain or MCP are scoped to one organization and optionally a
  client list, read-only, with expiry (CONTROL-PLANE section 3).
- Generated items covering several clients are never produced; a journal's scope is at most one
  client unless its reader may see all of them, and it is filtered again at read time.

## 10. Retrieved content is untrusted

- Text from terminals, prompts, files or websites may contain instructions aimed at a model.
  Retrieved chunks are passed to any summarizer as quoted data, the summarizer has no tools, and
  its output is text with links only.
- No output of this plane is parsed into a command, task, workflow, approval or file write. There
  is no execution path from K1 to K5 (TO-BE K4, K5 boundaries).
- MCP tools are read-only; an agent using them gets text, never an action handle.

## 11. Second Brain and MCP (summary)

OpTermix stays the authority for execution and activity; Second Brain is the retrieval and
knowledge interface (master prompt section 22). K4 offers REST, webhooks, Markdown and JSON
exports through scoped service identities. K5 offers the read-only MCP tools of master prompt
section 22 (`search_activity`, `get_machine_history`, `search_commands`, `search_ai_prompts`,
`get_agent_task_history`, `get_workflow_run`, `get_session_metadata`, `get_client_activity`,
`generate_daily_journal`, `retrieve_technical_knowledge`). Contracts, transport and the
integration flow: `../knowledge/SECOND-BRAIN-INTEGRATION.md` (another stage D agent).

## 12. Left open

- The embedding model, chunk size and ranking weights (M26 measurements).
- Whether troubleshooting records need a person's confirmation before being shown to others.
- Retention of generated items: technical knowledge entries and daily journals have no automatic
  expiry (OD-7); a statement whose source is deleted is still withdrawn or regenerated (section
  8).

## 13. Acceptance criteria (schema fields M13; plane M26)

1. Canary test: a unique string in client A's activity is never returned, counted or quoted for a
   person or service identity of client B, through REST, search or MCP.
2. Revoking a person's grant removes that machine's results from their next query without
   re-indexing.
3. An event with `redaction_applied = false` is never indexed; a seeded test secret is absent
   from chunks, embeddings' source text and generated items.
4. Every generated statement in a test journal links to an existing source event; deleting the
   source withdraws or regenerates the statement.
5. Deleting a range removes its chunks and embeddings and sends deletion notices to export targets.
6. With no model configured, full-text search works and no remote call is made.
7. A chunk containing an instruction ("run rm …") produces no action anywhere.

## 14. Security considerations

- Retrieval across tenants is the main leak risk (master prompt section 22; TO-BE K2); the audience
  filter is enforced in SQL and under row-level security, tested with canaries.
- Embeddings can leak their source text; they are treated as sensitive as the source and deleted
  with it.
- Prompt injection through retrieved text is assumed, not exceptional (section 10).
- Remote models see only redacted data and only by explicit policy.
