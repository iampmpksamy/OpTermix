# Milestone 11: blockers, risks and open questions

**Status (stage G, 2026-12-10T20:17Z UTC): B1, B2 and B3 remain BLOCKED; Q7-Q13 open; Milestone 11 is PARTIALLY COMPLETE ([MILESTONE-11-ACCEPTANCE.md](MILESTONE-11-ACCEPTANCE.md)); Q14 and two stage F proofs not executed are in [MILESTONE-11-HANDOVER.md](MILESTONE-11-HANDOVER.md) section 4.** A mandatory artifact or test that cannot be produced is listed here as BLOCKED and stays that way
until it is produced. Risks and questions are listed so that nothing is decided silently.

## Blocked

| # | Item | Why | What unblocks it |
|---|---|---|---|
| B1 | herdr-core 0.1.23 execution tests T1-T6, W1 (PATH, lifecycle, session continuity, agent recovery with resume off, protocol compatibility, rollback, Windows signature validity) | OD-12: an unsigned upstream binary never runs on the production host, and this host has no VM | a disposable VM or separate staging machine; the plan is in [evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](evidence/stageF-core/CORE-0.1.23-VERIFICATION.md) |
| B2 | Reproducible build comparison of herdr-core 0.1.23 (R1) | heavy build, needs the ghostty submodule and pinned toolchains; out of scope on this host | the same VM, or a CI job |
| B3 | Rendering the Mermaid diagrams (the Mermaid blocks in design/*.md plus system-map.mmd) | no Mermaid renderer is installed on this host; fetching the mermaid library from a CDN and running it was refused by this session's safety check, so the diagrams are structure-checked only and appear as source in SYSTEM-MAP-v2.pdf | the owner allows fetching a pinned mermaid release (or installing `@mermaid-js/mermaid-cli`) for rendering only |

## New risks found in stage F

| # | Risk | Evidence | Consequence |
|---|---|---|---|
| R6 | **herdr-core 0.1.23 has no switch to turn OSC 7577 resume off.** Resume runs when a kept terminal is recovered; it is disabled only when the core runs as root or another effective user, or its state folder is not private | upstream `crates/herdr-core/src/resume.rs:19-33`, `kept.rs:103-108` (read from the v0.1.23 source) | OD-12 requires resume off by default: adopting 0.1.23 needs an OpTermix measure (for example not keeping Hub-started terminals, or an environment that leaves the resume token empty) or an upstream change, proven by test T4 before M12 ships it |
| R7 | **0.1.23 changes PATH order on an implicit core start**: login shell PATH first, the caller's folders last; on Windows the caller's PATH is dropped | upstream `platform/unix_login.rs:92`, `:139-157`; `platform/mod.rs:128-169` | the bundled `hc` can lose to another `hc` earlier on PATH; M12 must start the core explicitly with an allow-listed environment (EXECUTION-PLANE.md) and prove it with test T1 |

## Risks to the milestone's own acceptance list

| # | Item | Why it is at risk | What will be done |
|---|---|---|---|
| R1 | "Editable FigCraft artifact produced and validated" | The repository has `design/build-figcraft.py` and two `.figcraft` files from 0.8.0. Whether the current FigCraft tooling can reopen a generated file on this host has not been checked in this milestone | Stage E checks the tool's real format and reopens the result; if that cannot be done here, the export is marked BLOCKED and editable sources are delivered instead, as the master prompt allows |
| R2 | "Complete UI/UX v2" for eight platforms and about 36 screens | About 290 frames if every screen is drawn for every platform. macOS, iOS and Wear OS have no app yet | Stage E draws the design system and every new screen for the platforms that exist, adapts each to phone and tablet, and draws macOS, iOS and Wear OS where their layout differs; what is not drawn is listed, not implied |
| R3 | "Herdr Core 0.1.22 versus 0.1.23 comparison", with tests | Depends on what upstream publishes and on whether a candidate binary's integrity can be verified before it is run | Stage B reads; stage F runs a candidate only in a sandbox and only if its checksum can be verified. Otherwise the test rows are BLOCKED |
| R4 | PostgreSQL and migration prototypes | This host is the owner's homelab and also runs production containers | Throwaway container, no published port, removed afterwards; fixtures are generated, never a copy of the live database |
| R5 | GitHub milestones, issues and Project 8 | Changing them is outward-facing | Stage G writes the plan and an importable manifest first; GitHub is changed only with the owner's go-ahead |

## Questions for the owner: answered 2026-12-10

All six were answered by the owner on 2026-12-10; the answers are OD-1 to OD-6 in
[design/ARCHITECTURE-DECISIONS.md](../../../design/ARCHITECTURE-DECISIONS.md). The table below keeps the questions as asked.

| # | Question | Default taken until answered |
|---|---|---|
| Q1 | Recording: is anything recorded by default, or only where a recording policy has been turned on for an organization, a machine or a session? | Off by default; a policy turns it on; a visible indicator while recording |
| Q2 | Importing an existing SSH private key into the vault: wanted from the first vault release, or only generated keys first? | Generated keys first; import as a separate, explicitly approved action |
| Q3 | Where does PostgreSQL run for a home installation: inside the same Compose project as the Hub, or an existing server? | Same Compose project, not published outside it |
| Q4 | The master prompt lists "clients" under organizations. Is a client a separate tenant, or a label inside one organization? | A group inside an organization, with its own grants |
| Q5 | May the master prompt itself be committed to this public repository? | No: it stays outside; the repository holds the product vision derived from it |
| Q6 | Session recording: the stage D design records **screen output only** in its first release (typed input is never captured, so typed passwords cannot leak), while master prompt section 17 asks for PTY input and output. Is output-only acceptable for the first release? | Output only; input recording only later, and only if the core exposes the terminal's echo state (design/activity/SESSION-RECORDING.md) |

## Questions raised while applying the owner's decisions (2026-12-11)

Each has a proposal written into the design, marked "owner to confirm"; none is decided.

| # | Question | Proposal in the design |
|---|---|---|
| Q7 | SC-4 ("workspace" is the tenancy level, "space" stays the terminal layout), SC-5 (Mode B relays bytes to allow-listed targets; SSH end to end from the Hub) and SC-6 (connector and headless agent are one library with two modes) are not covered by OD-1..OD-12 | keep them as proposed |
| Q8 | Retention not named by OD-7: other operational activity (terminal lifecycle, file and Git operations, sync conflicts), task artifacts, diagnostic logs; hot and warm boundaries; may the 3-year audit floor be lowered | 5 years; project life + 90 days; 14 days; floor not lowerable below 1 year |
| Q9 | OD-1 personal history "across all authorized machines" against OD-4 isolation, when a machine belongs to an independent client organization | assembled at query time, nothing copied across the boundary; Keep Forever of client content only with that client's authorization |
| Q10 | Is personal-workspace AI prompt text indexed into the knowledge search by default? (Client organizations: off by default) | off until enabled in the personal workspace |
| Q11 | OD-10 names 128 bits for machine enrollment; also for device pairing, and from which release? | yes, from the release that changes the pairing screens (M14 or M16) |
| Q12 | Emergency access: must the Organization Owner approve, or may only see it afterwards? | reason, step-up, time limit, read-only, visible to the Owner and Auditors, no second approver |
| Q13 | The `nas_admin` grant for NAS administrative changes | add it, with approval and step-up |

## Design defects found by the stage F PostgreSQL prototype (2026-12-10)

All 15 prototype checks passed with the corrections below applied in the prototype; the design
files must carry the same corrections ([evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md](evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md)).
**Final validation (2026-12-10, 21:35 onwards UTC):** the revised schema was built and F1 to F5
were run as regression tests, with a rollback-security test
([evidence/final-postgres/RESULTS.md](evidence/final-postgres/RESULTS.md); rollback design
[../../../design/database/ROLLBACK-SECURITY.md](../../../design/database/ROLLBACK-SECURITY.md), now an M13 acceptance gate).
The status of each defect is at the end of its row.

| # | Defect | Fix shown in the prototype |
|---|---|---|
| F1 | Plain foreign keys let a session of organization A reference a row of organization B (foreign-key checks ignore row-level security), and the error reveals whether an id exists in another tenant | composite `(id, organization_id)` keys on every tenant-owned reference **Final validation 2026-12-10 (UTC): PASS.** Executed, 43/43 tests (cross-tenant machine, machine group, service identity, credential, task, project, workspace, client group, terminal session and recording references refused with 23503 for the application role and the superuser; same-tenant controls accepted; the error for an existing id of another tenant equals the error for a random id; `ON DELETE SET NULL (column)` keeps the organization) and catalog checks A.6 and A.7 PASS. The run found one more leak of the same kind and fixed it in the schema and the design: a unique key without `organization_id` answers 23505 ("exists"), so every unique key of a tenant table now contains it ([evidence/final-postgres/RESULTS.md](evidence/final-postgres/RESULTS.md) section 4). Not covered: the Rust Hub's queries (M13). |
| F2 | GIN indexes for JSONB and full-text search are not used by the application role under row-level security (operators not LEAKPROOF): 86 ms against 0.4 ms on the same query | to be measured and a pattern chosen in M13/M18 (for example security-barrier functions, or filtering on indexed tenant columns first) **Final validation 2026-12-10 (UTC): isolation PASS, performance MEASURED, pattern not yet adopted.** Executed on 2,000,000 generated events (40 organizations, the largest 1,001,379) and 120,000 embeddings of 384 dimensions, `EXPLAIN (ANALYZE, BUFFERS)` medians: under forced RLS a rare word in the large organization took 471 ms and a rare JSONB value 512 ms (superuser baseline 0.04-0.05 ms); a reviewed `SECURITY DEFINER` search function with a composite `(organization_id, search_tsv)` GIN index took 0.45-0.49 ms and returned 0 rows to an administrator without membership; vector search returned 0 foreign rows in every variant, but a tenant with 0.04 % of the vectors got 4.9 of 10 rows at the default `hnsw.max_scan_tuples` (10 with per-organization partitions). Missing for a PASS: an owner decision adopting the pattern in M13/M18, measurement with real embeddings (768+ dimensions) and larger volumes, concurrent load ([evidence/final-postgres/RESULTS.md](evidence/final-postgres/RESULTS.md) section 8). |
| F3 | The event de-duplication key cannot be unique on the partitioned table, and without `organization_id` another tenant's events were dropped as duplicates | key in an unpartitioned receipt table, with `organization_id`; stream names bound to the authenticated emitter **Final validation 2026-12-10 (UTC): PASS.** Executed: the same 100 event ids, stream name, epoch and seqs land in two organizations (100 + 100); a retry in either is suppressed; re-sent seqs with new ids are suppressed by the triple; a stream is bound to its first emitter machine; 8 parallel sessions (two rounds, overlapping windows in three orders) stored each event exactly once per organization. Receipt key decided: `(organization_id, event_id)`. The first run of the overlapping round deadlocked (40P01); the ingestion now locks the batch's streams first, then the rerun passed ([evidence/final-postgres/RESULTS.md](evidence/final-postgres/RESULTS.md) section 4). Not covered: the M16 stream-naming rule and the Hub's retry on 40P01. |
| F4 | Today's id validator accepts 26-character ids whose first character is 8 to z (130 bits), which cannot map losslessly to a uuid | the importer refuses them (`E_ID_OVERFLOW`); M13 must check that no live id has such a first character **Final validation 2026-12-10 (UTC): PASS (fixtures), and the fix changed:** such ids are no longer refused. They map to a deterministic UUID v8 and keep their wire id in `legacy_id` (unique, checked). Executed on a fixture with 17 such ids plus an orphan audit reference: stage 7 compared 624,318 fields with 0 differences (references, pairing rows, keys, fingerprints), all 17 resolve by wire id and round-trip, 10,000 random ones are distinct v8 uuids that round-trip; the rollback target keeps them ([evidence/final-postgres/RESULTS.md](evidence/final-postgres/RESULTS.md) section 5). Missing: the count on a copy of the owner's database (now informational, M13) and the Rust mapping. |
| F5 | Smaller: the `workspaces` statement does not parse; `current_setting(...)::uuid` fails on a pooled connection ('' after a transaction); `clock_skew_ms int` overflows past 24.8 days; row-level security trusts the context the Hub sets, so an Instance Administrator with no membership saw rows once context was set | fixed in the prototype SQL; the last point means the Hub must never set an organization context for a caller without a membership or an audited emergency access (OD-9) **Final validation 2026-12-10 (UTC): PASS for the database; API negative tests DESIGN ONLY / NOT RUN.** The database now checks the context instead of trusting it (membership or a live audited emergency grant, read-only and scoped). Executed: an Instance Administrator, a member of another organization, a removed and a suspended member, each with context A, read 0 rows by direct SQL, keyword (tsvector, trigram, JSONB) and vector or hybrid search; with a grant the administrator reads only the granted classes, cannot write, and the grant has its audit event and journal row; expired, ended and foreign grants open nothing; the Hub's roles are not BYPASSRLS; the `workspaces` statement builds, a pooled connection gives 0 rows without error, a six-year skew is stored exactly ([evidence/final-postgres/RESULTS.md](evidence/final-postgres/RESULTS.md) section 6). Missing: the Hub-side check and its API tests (M13/M14), the worker role's review (M14). |


## Question raised in stage E (2026-12-11)

| # | Question | Today |
|---|---|---|
| Q14 | How is a Mode A (Hub SSH) host key shown for comparison: the 128-bit grouped hex of OD-10, the OpenSSH `SHA256:` base64 form people know, or both side by side (as the v2 boards draw it)? | today the web shows `SHA256:` plus a 4x4 grid (`gateway/src/hostkey.rs:12-14`) |
