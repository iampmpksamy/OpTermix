# Second Brain integration (target design)

**Status: PROPOSAL, NOT BUILT.** Milestone 11, stage D, 2026-12-10. Repository at v0.12.0.
Answers master prompt section 22 (except the MCP tool contract, which is
[MCP-SERVER.md](MCP-SERVER.md)). Today: NOT IMPLEMENTED
(`design/audit/FEATURE-EVIDENCE-MATRIX.md:306-307`); the only search in the product is a text
search inside one folder (`defaults/mods/search/main.js:1-5`). Target milestone: M26.

Related (written in parallel, referred to by name): the knowledge plane overview in
`design/architecture/*-PLANE.md`; the vector search and schema files in `design/database/`.
Activity sources: [../activity/ACTIVITY-INTELLIGENCE.md](../activity/ACTIVITY-INTELLIGENCE.md).

**What "Second Brain" is on the other side is NOT CONFIRMED.** The repository holds no
description of the owner's Second Brain system, its API, its storage or its formats (repository
search for "second brain", 2026-12-10, finds only M11 design files). This design therefore
offers standard interfaces that any knowledge tool can consume (pull over REST and MCP, push over
webhooks, files in Markdown and JSON) and assumes nothing about Second Brain's internals.

## 1. Roles

| | OpTermix | Second Brain |
|---|---|---|
| Is | the authoritative execution and activity system | the knowledge management and retrieval interface |
| Holds | events, recordings, tasks, the generated knowledge records derived from them, embeddings for its own search | whatever it imports; its own notes |
| Decides access | yes, for everything it serves (audience model, TO-BE section 9) | for its own copies, after import |
| Deletes | its own data, and asks Second Brain to delete copies (section 7) | its copies, on request |

## 2. What this file decides, and what it leaves open

| Decides | Leaves open |
|---|---|
| Interfaces: REST, webhooks (notify then fetch), Markdown and JSON export, MCP (read-only) | Second Brain's import side (NOT CONFIRMED) |
| Three knowledge record kinds: daily journal, troubleshooting record, project summary | Prompt wording of the summarizers (M26) |
| Every generated statement carries source event ids; generated and verified are labelled apart | Embedding model and dimension (vector search file in `design/database/`; M26) |
| Service identities with scopes, bound to one organization and listed clients. Each organization, including an independent client organization, has its own Second Brain integrations; one integration never spans organizations (OD-4) | |
| Local AI processing preferred; external models only by client policy, recorded as an export | Which local runtime is supported first (Ollama is the candidate) |
| A deletion ledger of what went where, and deletion requests to subscribers | |

```mermaid
flowchart LR
  EV["Activity store (D3) and security log (D2)"] --> RED["Redaction second pass (D5)"]
  RED --> K1["Indexer K1: chunks, embeddings"]
  RED --> K3["Journals and summaries K3"]
  K1 --> K2["Search K2 (hybrid, audience-filtered)"]
  K3 --> K2
  K2 --> API["Knowledge API K4 (REST, export)"]
  K2 --> MCP["MCP server K5 (read-only)"]
  K3 --> WH["Webhooks K4"]
  API --> SB["Second Brain"]
  MCP --> SB
  WH -->|"ids only"| SB
  LOCAL["Optional local model runtime"] -.-> K1
  LOCAL -.-> K3
```

## 3. Knowledge records and their labels

| Kind | Built from | Granularity | Example question it answers (master prompt section 22) |
|---|---|---|---|
| Source event | the event itself, redacted | one event | "Which machine executed a deployment?" |
| Daily technical journal | a day's events for one person or one project (KNOWLEDGE-PLANE section 6), or one client or machine for a reader who may see all of it, in the viewer's time zone | day | "What did I change on a client NAS last month?" (a month of journals) |
| Troubleshooting record | a failure (failed command, failed task, alert) and the later events that cleared it; "verified by" points to the success event, or it says "not verified" | incident | "How did I resolve a previous Docker failure?" |
| Project summary | tasks, workflow runs, commits and journals of one project over a range | range | "Which tasks failed during a project?" |
| Prompt lineage | prompt event, the task it started, the commits of its worktree | task | "Which AI prompt produced a specific implementation?" |
| Session comparison | two maintenance sessions' command and file events side by side | pair | "What changed between two maintenance sessions?" |

Every record carries `provenance`:

| Value | Meaning | Shown as |
|---|---|---|
| `verified_event` | an activity event exactly as captured (after redaction) | plain |
| `generated` | text written by a model or a template from events | a "Generated" label, the model and version, the time, and the source list |
| `reviewed` | a generated record a person checked and marked; it keeps its sources and the reviewer's id | "Reviewed by" with date |

Rules: a generated record is never presented as execution evidence; each statement (a bullet or
paragraph) lists the event ids it rests on; a statement with no source is dropped before saving;
when a source is deleted or redacted later, the record is regenerated without it or marked
`stale` until it is.

## 4. Interfaces

### 4.1 REST (pull)

Under the Hub's API, versioned with the rest of it (API contracts: `design/api-contracts/`,
stage D). All read-only, all scoped by the caller's identity.

| Route (proposal) | Returns |
|---|---|
| `GET /api/v2/orgs/{org_id}/knowledge/search?q=&mode=hybrid&client=&machine=&project=&from=&to=&kinds=` | ranked hits with snippet, provenance, sources |
| `GET /api/v2/orgs/{org_id}/knowledge/records/{id}` | one record with its statements and source ids |
| `GET /api/v2/orgs/{org_id}/knowledge/journals?scope=person|client|machine&id=&date=` | a daily journal (built on demand if missing) |
| `GET /api/v2/activity/events/{id}` | one source event, as the reader may see it |
| `GET /api/v2/orgs/{org_id}/knowledge/changes?cursor=` | records created, changed or deleted since a cursor (`ingest_seq` based), for incremental sync |
| `POST /api/v2/orgs/{org_id}/knowledge/exports` | starts an export job (section 4.3); returns a job id |

### 4.2 Webhooks (push, notify then fetch)

- Subscriptions are created by an Owner or Admin for a service identity, with a target HTTPS
  URL and an event list: `record.created`, `record.updated`, `record.deleted`,
  `journal.ready`, `export.ready`, `deletion.requested`.
- Payloads carry ids, kinds, organization and client ids and a `fetch` link, never record text,
  command lines or prompts. The receiver fetches with its own token, so the access check happens
  at fetch time.
- Each delivery has a unique id, a timestamp and an HMAC signature over the body with the
  subscription secret (shown once at creation). Delivery is at least once with backoff for up to
  24 hours (proposal); receivers de-duplicate by delivery id. Failed subscriptions are paused and
  an Admin is told.
- Targets on private addresses are allowed only when the administrator lists them, to limit the
  Hub being used to reach internal hosts.

### 4.3 Markdown and JSON export

| Format | Content |
|---|---|
| JSON | one file per record: `{id, kind, provenance, organization_id, client_id, project_id, period, generated_by: {model, version, runtime} or null, statements: [{text, sources: [event_id]}], sources: [{event_id, event_type, occurred_at_utc, machine_id}], redaction_rules_version, exported_at}`; schema versioned |
| Markdown | one file per record: a front-matter block with the same ids and labels, a "Generated" banner where it applies, statements with footnote links to `optermix://event/<id>` and to the Hub URL of each source |
| Ledger | every export writes `export.created` (security log) with the scope, the record ids and a hash of the archive, so a later deletion can name which exports held the data |

Exports are redacted with the current rules, never include recording bytes (only recording ids
and markers, unless a separate recording export is authorized, SESSION-RECORDING section 5), and
never include prompt text of a client whose policy says "metadata only".

### 4.4 MCP

Read-only tools for an AI assistant on the Second Brain side: [MCP-SERVER.md](MCP-SERVER.md).

## 5. Embeddings and search

- Each chunk row carries (master prompt section 22): `organization_id`, `client_id`,
  `source_event_id` or `source_record_id`, `machine_id`, `project_id`, `occurred_at_utc`,
  `source_artifact` (event, journal, recording transcript, task result), `embedding_model`,
  `embedding_model_version`, `audience` (the access rule computed from the source, TO-BE
  section 9), `redaction_rules_version`.
- Search is hybrid: PostgreSQL full-text plus pgvector similarity, merged by rank. The tenant
  and audience filter is applied **before** ranking, counting and snippet building, so a denied
  row affects neither results nor totals (`design/audit/SECURITY-GAP-ANALYSIS.md:106`, RAG
  leakage).
- Changing the embedding model creates a new index generation; both are kept until the new one
  is complete, then the old one is dropped. Results always state the model version used.
- What is indexed by default: redacted command events, task and workflow events, journals and
  records. Off by default for **indexing**: prompt and response text (per client policy; Q10, owner decision 2026-12-11: personal AI prompt indexing stays disabled until explicitly enabled, and independent client prompt indexing is off by default). This
  is about the knowledge index only: AI prompt history itself is captured after the workspace
  setup authorization (OD-1) and stays searchable through the structured activity API under its
  own retention (5 years, OD-7). Recordings: only their
  command markers, never their transcripts (KNOWLEDGE-PLANE section 2). Never: file contents of
  client machines, security audit records, vault data.
- Reusable command history is a search result kind with a "copy" action only. It is never an
  executable list; there is no "run" action from knowledge, here or in MCP.

## 6. Local AI first

| Client policy `ai_processing` | Embeddings | Summaries |
|---|---|---|
| `none` (default when no local runtime is configured) | none; full-text search only | none: journals and records are not generated (KNOWLEDGE-PLANE section 7) |
| `local_only` (default when a local runtime is configured) | local runtime | local runtime |
| `external_allowed` (Owner sets, names the provider) | as chosen, after redaction | as chosen; every call is an activity event `knowledge.model.called` (kind of data, model, counts, no content) |

The candidate local runtime is Ollama: its documentation lists a local server
(`http://localhost:11434/api`) with `POST /api/embed` and `POST /api/chat`
(https://docs.ollama.com/api/introduction, read 2026-12-10). The registry has an Ollama entry
with no launch command (`defaults/programs.json:27`); this integration does not use it as an
agent. Model choice and version: M26. Generated text is re-scanned by the redaction rules before
it is stored, because a model can echo a secret from its input.

Journals and records are rebuilt when late events arrive for their period
(ACTIVITY-INTELLIGENCE section 8, rule 6).

## 7. Deletion propagation

```mermaid
sequenceDiagram
  participant O as Owner (step-up)
  participant D6 as Retention and deletion
  participant K as Indexer and summaries
  participant L as Export ledger
  participant SB as Second Brain (subscriber)
  O->>D6: delete scope (client, machine, range)
  D6->>D6: delete events, write deletion.executed
  D6->>K: delete chunks, regenerate or drop records citing them
  D6->>L: which exports and subscribers received these ids?
  L-->>D6: export ids, subscription ids
  D6->>SB: webhook deletion.requested (record ids, event ids)
  SB-->>D6: acknowledgement (optional endpoint)
  D6->>D6: record acknowledged or not per subscriber
```

OpTermix deletes its own copies within one indexing cycle. It cannot delete copies held by
Second Brain or files a person downloaded; it requests deletion, records whether the receiver
acknowledged, and shows the open requests to Owners. This is "where feasible" in the master
prompt's words, and the UI says so.

## 8. Scoped service identities

| Property | Rule |
|---|---|
| Created by | Owner or Admin; each creation is a security event |
| Bound to | one organization; a list of clients (empty list = none, not all); optional project list |
| Scopes | `knowledge:read`, `activity:read`, `commands:read`, `prompts:read`, `tasks:read`, `sessions:read`, `journal:generate`, `export:create`, `webhook:receive`; `recordings:read` only with a separate Owner grant |
| Never | sign in interactively, hold a device, take a control lease, decide an approval, start a task, write anything except export jobs (TO-BE section 10) |
| Token | shown once, stored as a hash, expiry required (proposal: 90 days maximum), rotation with overlap |
| Revocation | open connections lose access within the revocation target of OD-10 (5 s, 30 s at most) |

## 9. Security considerations

- Retrieved text (commands, outputs, prompts, agent answers, journals) is untrusted data. It is
  returned in data fields, never as instructions, and nothing in the knowledge plane can turn it
  into an action (MCP-SERVER section 7).
- Cross-client leakage is the main risk: one audience model for sync, activity and search; tests
  in section 10; summaries never mix clients (a journal's scope is one client or one person's
  view filtered by their grants).
- External model calls carry client data out of the deployment: off unless the Owner names the
  provider in the client policy; each call is recorded as an activity event.
- Webhook secrets and service tokens are secrets of the Hub (TO-BE section 6) and never appear in
  logs or exports.

## 10. Acceptance criteria (M26)

| # | Test |
|---|---|
| SB-1 | Asking "how did I resolve the Docker failure on machine X" returns a troubleshooting record whose every statement links to existing source events (acceptance test 17) |
| SB-2 | A generated journal shows the "Generated" label, the model and version; a source event shows none |
| SB-3 | A service identity bound to client A gets zero results, zero counts and no snippets for client B data, through REST, webhooks and MCP (acceptance test 18) |
| SB-4 | Deleting a machine's events for a week removes their chunks, regenerates the affected journals without them, and sends `deletion.requested` to each subscriber that received them |
| SB-5 | A webhook payload contains no command, prompt or record text (schema check on every event kind) |
| SB-6 | With `ai_processing = local_only`, no request leaves the deployment during indexing (network test against an outside listener) |
| SB-7 | Exported Markdown and JSON validate against their schemas and carry the source ids of every statement |

## 11. Not confirmed

- Second Brain's API, import formats and deletion support.
- Ollama model suitability and resource needs on the owner's Hub host.
