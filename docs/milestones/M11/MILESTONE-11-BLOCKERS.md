# Milestone 11: blockers, risks and open questions

**Current status: sections "Final validation (2026-12-11)" and "Closure (2026-12-11)" at the end of this file (B3 CLOSED; B1, B2 BLOCKED, carried as M12-S4 release gates; Q7-Q14 decided).** **Status (stage G, 2026-12-10T20:17Z UTC): B1, B2 and B3 remain BLOCKED; Q7-Q13 open; Milestone 11 is PARTIALLY COMPLETE ([MILESTONE-11-ACCEPTANCE.md](MILESTONE-11-ACCEPTANCE.md)); Q14 and two stage F proofs not executed are in [MILESTONE-11-HANDOVER.md](MILESTONE-11-HANDOVER.md) section 4.** A mandatory artifact or test that cannot be produced is listed here as BLOCKED and stays that way
until it is produced. Risks and questions are listed so that nothing is decided silently.

## Blocked

| # | Item | Why | What unblocks it |
|---|---|---|---|
| B1 | herdr-core 0.1.23 execution tests T1-T6, W1 (PATH, lifecycle, session continuity, agent recovery with resume off, protocol compatibility, rollback, Windows signature validity) | OD-12: an unsigned upstream binary never runs on the production host, and this host has no VM | a disposable VM or separate staging machine; the plan is in [evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](evidence/stageF-core/CORE-0.1.23-VERIFICATION.md) |
| B2 | Reproducible build comparison of herdr-core 0.1.23 (R1) | heavy build, needs the ghostty submodule and pinned toolchains; out of scope on this host | the same VM, or a CI job |
| B3 (**CLOSED 2026-12-11**, see "Final validation") | Rendering the Mermaid diagrams (the Mermaid blocks in design/*.md plus system-map.mmd) | no Mermaid renderer is installed on this host; fetching the mermaid library from a CDN and running it was refused by this session's safety check, so the diagrams are structure-checked only and appear as source in SYSTEM-MAP-v2.pdf | the owner allows fetching a pinned mermaid release (or installing `@mermaid-js/mermaid-cli`) for rendering only |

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

## Final validation (2026-12-11)

Appended 2026-12-11 (local date; 2026-12-11T00:00Z UTC) at branch HEAD `87eb49b4`. The tables
above keep their line numbers, because other files cite them; each item's current status is set
here. Sources: the evidence of commits `f8796dd6` to `87eb49b4` and
[MILESTONE-11-ACCEPTANCE.md](MILESTONE-11-ACCEPTANCE.md) section "Final validation (2026-12-11)".

### Status of B1, B2, B3

**B3 status (2026-12-11): CLOSED.** The owner gave a conditional approval (final-validation prompt
section 3). The 39 Mermaid blocks were rendered offline with the pinned, integrity- and
provenance-checked Mermaid 12.4.1 (0 network requests, `securityLevel: 'strict'`), 39 of 39 `ok`
with 0 issues ([evidence/final-mermaid/render-result.json](evidence/final-mermaid/render-result.json);
[../../../design/system-map/build/README.md](../../../design/system-map/build/README.md)), and
`SYSTEM-MAP-v2.pdf` (125 pages) shows them as searchable SVG (commit `036f573e`). Residuals
(documentation, not blocking): the standalone file `design/system-map/system-map.mmd`, named in
the B3 row, was not rendered itself (it is a more detailed variant of the rendered AS-IS diagram),
and `design/system-map/AS-IS.md:392-393` still says the diagrams were not
rendered ([PRE-PUSH-REVIEW.md](PRE-PUSH-REVIEW.md) P-7, P-8).

**B1 status (2026-12-11): BLOCKED.** No staging machine exists. Added: offline Authenticode PASS
for the 0.1.23 and 0.1.22 Windows files (W1 on Windows itself stays blocked), and a portable
staging package with test plan, fixtures, integrity values, rollback tests and guarded scripts
that refuse the production host ([staging-package/README.md](staging-package/README.md)); never
run. No herdr-core binary was executed.

**B2 status (2026-12-11): BLOCKED.** The exact rebuild procedure and the Windows comparison method
are written (staging-package TEST-PLAN.md R1;
[CORE-0.1.23-VERIFICATION.md](evidence/stageF-core/CORE-0.1.23-VERIFICATION.md) F3). The owner can
choose a CI build job without secrets for B2 (OWNER-DECISIONS-PENDING.md OC-7 option (b)).

### Status of R1 to R7

| # | Status (2026-12-11) |
|---|---|
| R1 (FigCraft artifact) | closed: native GUI test on a virtual display PASS; 61 components, 172 instances ([FIGCRAFT-VALIDATION.md](evidence/final-figcraft/FIGCRAFT-VALIDATION.md) section 7) |
| R2 (complete UI/UX v2) | open: the "What is not drawn" list is unchanged; gate 24 PARTIALLY MET |
| R3 (core comparison with tests) | open, same as B1 |
| R4 (prototypes on the homelab) | held: final PostgreSQL run in one isolated container (no network, no port, cap-drop ALL), removed by exact name; regression runs in sandboxes on loopback |
| R5 (GitHub changes) | held: dry run only ([GITHUB-DRY-RUN.md](GITHUB-DRY-RUN.md)); nothing applied |
| R6 (resume cannot be turned off) | resolution designed, not tested: the supported `shell` configuration plus a downstream adapter, without weaker permissions and without root (CORE-0.1.23-VERIFICATION.md F2); proof is T4 on the staging machine (B1). Residual risk recorded in OWNER-DECISIONS-PENDING.md Part 2 (no 0.1.23 on Windows until covered) |
| R7 (PATH order) | resolution designed, not tested: explicit core start, with no SSH login variable in the start environment on Linux (F2); proof is T1 (B1) |

### Open questions

Q7 to Q14 are still open. Each now has a recommendation, options, security and implementation
consequences, and whether it blocks M11 closure (none does) in
[OWNER-DECISIONS-PENDING.md](OWNER-DECISIONS-PENDING.md) Part 1. Accepted risks AR-1 to AR-11 and
the R6 residual are in Part 2; other open owner choices OC-1 to OC-20 in Part 3.

### New items found in the final validation

| # | Item | Evidence | State |
|---|---|---|---|
| N1 | A plain restore of the pre-cutover copy after cutover re-enabled 5 revoked credentials | [evidence/final-postgres/RESULTS.md](evidence/final-postgres/RESULTS.md) section 7; [ROLLBACK-SECURITY.md](../../../design/database/ROLLBACK-SECURITY.md) section 1 | designed fix (security journal replay) PASS 22/22 on fixtures; RG-1 to RG-8 made a mandatory M13 acceptance gate |
| N2 | One connector test is timing-sensitive (`files_and_git_off_are_capability_disabled_and_a_commit_is_never_replayed`) | [REGRESSION-RESULTS.md](evidence/final-regression/REGRESSION-RESULTS.md) section 4.2 | FAIL once, 3 of 3 PASS alone, green in CI; test fix proposed for M12 |
| N3 | `scripts/api-lock.test.ts` needs the root dev dependency `typescript`; no checkout here has it | same, section 4.4 | not run; M12 test fix |
| N4 | `scripts/m07-gateway-run.sh stop` leaves programs of sandbox terminals running | same, section 7 | observation; tests only |
| N5 | F2: under forced RLS a rare keyword search in a 1,001,379-row organization took 471 ms; a reviewed `SECURITY DEFINER` function with a composite GIN index took 0.45 ms | final-postgres RESULTS.md section 8 | pattern proposed, owner decision before M13/M18 |
| N6 | AR-6 (implicit core start) changes basis under 0.1.23, while THREAT-MODEL.md:333 says unchanged | OWNER-DECISIONS-PENDING.md Part 2 and NOT CONFIRMED | owner to re-accept with "no implicit start relied on; T1 proves it" |
| N7 | Pre-push review findings P-1 to P-9 (host and user name in three test logs, internal paths, storage audit detail, PDF history size, stale documentation, activity log without final-validation lines) | [PRE-PUSH-REVIEW.md](PRE-PUSH-REVIEW.md) | owner decides before the push |
| N8 | The export folder still holds the first manual copy (old FigCraft file and the 79-page System Map PDF) and no `EXPORT-MANIFEST`; `scripts/m11-export.sh` refuses to run with uncommitted changes | read-only listing of the export folder, about 2026-12-11T00:00Z UTC | run the export after the final commit (prompt section 11) |
| N9 | Root disk at 95 % with 24 GB free | private infrastructure evidence, retained by the owner outside the public repository | proposals S1-S7 not applied (OC-9 to OC-15); one heavy job at a time stays the rule |

### Summary of state

B1 and B2 BLOCKED; B3 CLOSED; Q7-Q14 open (none blocks M11 closure); F1, F3, F4 PASS on fixtures,
F2 measured (pattern decision open), F5 PASS at the database (API side DESIGN ONLY); Milestone 11 is
**PARTIALLY COMPLETE**.

## Closure (2026-12-11)

Owner decisions of 2026-12-11, given after reviewing the export at `3246d9c1`, are recorded in
[OWNER-DECISIONS-PENDING.md](OWNER-DECISIONS-PENDING.md) Part 5. M11 is accepted as **PARTIALLY
COMPLETE** (OC-5), not COMPLETE AND VERIFIED. Gates: **31 MET, 2 PARTIALLY MET** (4, 24), after the
owner accepted the new-name branding proofs as SKIPPED for M11 (OC-6;
[MILESTONE-11-ACCEPTANCE.md](MILESTONE-11-ACCEPTANCE.md) section "Closure"). B1 and B2 stay
BLOCKED and are M12-S4 release gates; B3 is CLOSED for the 39 rendered diagrams. No product code
changed; no test of the product was re-run for the closure. M12 is PREPARED, NOT STARTED.

| Item | Closure state (2026-12-11) |
|---|---|
| B1 (0.1.23 execution tests) | **BLOCKED**; M12-S4 release gate. Needs dedicated disposable Linux and Windows staging environments (OC-7). A normal hosted runner is not approved staging for executing the candidate (OC-8) |
| B2 (reproducible build, provenance) | **BLOCKED**; M12-S4 release gate. May run in ephemeral, secret-free CI (source build and provenance only). Not waived |
| B3 (Mermaid rendering) | **CLOSED** for the 39 rendered diagrams; System Map PDF rebuilt in the closure with repository links instead of the build machine's file paths (127 pages, 39 of 39 rendered, 0 blocked network requests) |
| R6, R7 | mandatory M12-S4 gates; upstream issue drafts prepared for review, not filed ([upstream-issue-drafts/](upstream-issue-drafts/README.md)) |
| Q7-Q14 | **decided** by the owner (Part 5.2 of OWNER-DECISIONS-PENDING.md); applied in `design/` |
| AR-1..AR-4, AR-6, AR-7, AR-8..AR-11, R6 residual | **not accepted** by the architecture approval; each keeps its gate (Part 5.3) |
| New finding: board follow-ups of Q12 and Q14 | recorded as artifact-first tasks (Part 5.6); boards not redrawn |
| New finding: branch history holds internal host details | see [PRE-PUSH-REVIEW.md](PRE-PUSH-REVIEW.md) section 6; the push waits for the owner |
