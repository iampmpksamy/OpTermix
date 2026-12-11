# Milestone 11: acceptance

**Current result: section "Closure (2026-12-11, owner decisions)" at the end of this file (31 MET, 2 PARTIALLY MET; status PARTIALLY COMPLETE, accepted by the owner).** Written in stage G. The checks named "re-run" below ran at 2026-12-10T20:08Z (UTC; 2026-12-11 local
date) on branch `milestone/m11-architecture` at `3bbe0369`. Their exact output is in
[MILESTONE-11-TEST-REPORT.md](MILESTONE-11-TEST-REPORT.md) section 2.

## How to read this file

- One row per acceptance gate of the owner's master prompt, section 31 (33 gates, in its order).
- Result is one of **MET**, **PARTIALLY MET**, **BLOCKED**, **NOT MET**.
- Milestone 11 is an audit and design milestone. **MET means the document, design or proof the gate
  asks for exists and was checked. It never means the feature is built.** Every feature designed
  here is DESIGN ONLY or NOT IMPLEMENTED in the product until a later milestone builds and tests it
  ([../../../design/ROADMAP-v2.md](../../../design/ROADMAP-v2.md):3-4).
- A blocked mandatory test or artifact stays BLOCKED inside its row. No percentage is given: design
  work and runtime work are not added together.

## Gates (stage G, 2026-12-10; superseded by the final validation at the end of this file)

| # | Gate (master prompt section 31) | Result | Evidence |
|---|---|---|---|
| 1 | All eight reference documents reviewed or explicitly reported unavailable | MET | All eight PDFs present, 63 pages (29 + 9 + 3 + 3 + 7 + 3 + 4 + 5), `pdfinfo` at 2026-12-10T07:57Z ([BUILD-ACTIVITY-LOG.md](BUILD-ACTIVITY-LOG.md):8); identity and role of each in [design/references/SOURCE-REGISTER.md](../../../design/references/SOURCE-REGISTER.md) section 1; 34 UI frames and 29 System Map pages traced AS-IS / TO-BE / PLAN in [DOCUMENT-TRACEABILITY.md](../../../design/references/DOCUMENT-TRACEABILITY.md) (266 lines). Limit: the GitHub wiki pages, which section 3 also names, were not read ([GITHUB-PLAN.md](GITHUB-PLAN.md) section 9) |
| 2 | Existing source tree inventoried | MET | [design/audit/CODEBASE-AUDIT.md](../../../design/audit/CODEBASE-AUDIT.md) sections 2-7 (inventory, processes, storage, interfaces, call chains, terminal integration, build and update paths) |
| 3 | Current runtime and dependency versions identified | MET | [design/audit/DEPENDENCY-INVENTORY.md](../../../design/audit/DEPENDENCY-INVENTORY.md): five Rust workspaces, web, Android, toolchains (section 3), fetched artifacts (section 4); read from manifests and lockfiles, nothing installed |
| 4 | Herdr Core 0.1.22 versus 0.1.23 comparison completed | PARTIALLY MET | Static comparison complete: [design/upstream/HERDR-CORE-COMPARISON.md](../../../design/upstream/HERDR-CORE-COMPARISON.md) (20 commits, 71 files; 16 ADOPT, 8 ADAPT, 3 DEFER, 3 ALREADY PRESENT, 2 NOT APPLICABLE); 0.1.23 archives hash-verified and source read ([evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](evidence/stageF-core/CORE-0.1.23-VERIFICATION.md):20-39). Section 7 asks that each relevant improvement be **tested in isolation: BLOCKED** (B1, tests T1-T6, W1; OD-12, no VM on this host) |
| 5 | Herdr Desktop upstream comparison completed | MET | [design/upstream/HERDR-DESKTOP-COMPARISON.md](../../../design/upstream/HERDR-DESKTOP-COMPARISON.md): fork base 0.1.20 against 0.1.21 (15 commits, 53 files), each change with a decision; original TUI read separately (section 5). Comparison by reading; no build |
| 6 | Actual current upstream versions checked | MET | herdr-core 0.1.23 (2026-12-01, commit `d2148434…`), herdr-app 0.1.21 (2026-12-08, `4e6c8b3b…`), TUI 0.9.5 read 2026-12-10 ([HERDR-CORE-COMPARISON.md](../../../design/upstream/HERDR-CORE-COMPARISON.md):44-55); re-checked in stage F from 2026-12-10T19:17Z: latest still 0.1.23 (CORE-0.1.23-VERIFICATION.md check 1, PASS) |
| 7 | Upstream integration plan created | MET | [design/upstream/UPSTREAM-INTEGRATION-PLAN.md](../../../design/upstream/UPSTREAM-INTEGRATION-PLAN.md): one lock file, four workflows, owner approvals, rollback, no floating `latest`, Settings page (design only) |
| 8 | Backend brand inventory completed | MET | [design/branding/BRAND-NAMESPACE-INVENTORY.md](../../../design/branding/BRAND-NAMESPACE-INVENTORY.md) (351 lines, counts by `git grep` with the method in section 1) |
| 9 | Backward-compatible branding migration designed | MET | [BRAND-MIGRATION-PLAN.md](../../../design/branding/BRAND-MIGRATION-PLAN.md) (groups G1-G10, upgrade proofs section 3, what cannot be transparent section 4, releases R1 and R2) and [BACKWARD-COMPATIBILITY.md](../../../design/branding/BACKWARD-COMPATIBILITY.md). Design only; no proof was run (see gate 31) |
| 10 | License and attribution requirements documented | MET | [design/branding/LICENSE-ATTRIBUTION.md](../../../design/branding/LICENSE-ATTRIBUTION.md) (licences of each upstream, obligations when renamed binaries are redistributed, About screens on desktop, web, Android, gaps) |
| 11 | Current AI agent capabilities audited | MET | [design/orchestration/EXISTING-AGENT-CAPABILITY-AUDIT.md](../../../design/orchestration/EXISTING-AGENT-CAPABILITY-AUDIT.md):47-54: capabilities 1-2 IMPLEMENTED AND VERIFIED, 3-5 and 7 PARTIALLY IMPLEMENTED, 6 (central orchestration) and 8 (persistent scheduling) NOT IMPLEMENTED |
| 12 | Complete centralized orchestrator designed | MET (design) | [ORCHESTRATOR-DESIGN.md](../../../design/orchestration/ORCHESTRATOR-DESIGN.md), [ORCHESTRATION-PLANE.md](../../../design/architecture/ORCHESTRATION-PLANE.md), 13 web boards `V2-Orch-*` plus phone, tablet and watch boards ([ui-ux/v2/README.md](../../../design/ui-ux/v2/README.md)); OD-11 scope. Orchestration itself: NOT IMPLEMENTED |
| 13 | PostgreSQL and pgvector architecture designed | MET (design and prototype) | [design/database/](../../../design/database/) six files; stage F prototype on PostgreSQL 18.7 with pgvector 1.0.0: 15 of 15 checks PASS on generated fixtures, five design defects F1-F5 found and folded into the designs in `d0dafc57` ([POSTGRES-PROTOTYPE-RESULTS.md](evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md):18-38) |
| 14 | SQLite migration and rollback strategy documented | MET | [MIGRATION-PLAN.md](../../../design/database/MIGRATION-PLAN.md), [ROLLBACK-PLAN.md](../../../design/database/ROLLBACK-PLAN.md); prototype checks 13 (schema 3 → PostgreSQL, 624,318 fields, 0 differences) and 15 (rollback) PASS on generated fixtures. The live database was not touched |
| 15 | Centralized synchronization contracts defined | MET | [SYNC-ENGINE.md](../../../design/architecture/SYNC-ENGINE.md), [api-contracts/WEBSOCKET-CONTRACTS.md](../../../design/api-contracts/WEBSOCKET-CONTRACTS.md) |
| 16 | SSH vault lifecycle defined | MET | [SSH-VAULT.md](../../../design/architecture/SSH-VAULT.md) under OD-2 (import, generation, rotation, revocation, jump hosts, scoped agent socket) |
| 17 | Headless agent enrollment designed | MET | [REMOTE-AGENT.md](../../../design/architecture/REMOTE-AGENT.md); pairing against enrollment in [system-map/TO-BE.md](../../../design/system-map/TO-BE.md) section 5; OD-10 token and fingerprint rules. SC-6 (one library, two modes) still pending (Q7) |
| 18 | Activity event schema defined | MET | [design/database/EVENT-SCHEMA.md](../../../design/database/EVENT-SCHEMA.md) (447 lines); de-duplication and time handling proven in prototype checks 7 and 8 (with findings F3, F5) |
| 19 | Command auditing and session recording designed | MET | [COMMAND-AUDITING.md](../../../design/activity/COMMAND-AUDITING.md), [SESSION-RECORDING.md](../../../design/activity/SESSION-RECORDING.md); output-only first release per OD-6 (the master prompt also asks for PTY input; the owner accepted output-only for the first release) |
| 20 | Client NAS capabilities designed | MET | [NAS-MANAGER.md](../../../design/architecture/NAS-MANAGER.md); boards `V2-Web-NAS-Dashboard`, `V2-Web-File-Manager`, `V2-Tablet-NAS`. Q13 (`nas_admin` grant) pending |
| 21 | Multi-tenant authorization model defined | MET | [CONTROL-PLANE.md](../../../design/architecture/CONTROL-PLANE.md), [TO-BE.md](../../../design/system-map/TO-BE.md) sections 8-10 (tenancy, seven-step authorization chain, roles), OD-4 and OD-9 ([ARCHITECTURE-DECISIONS.md](../../../design/ARCHITECTURE-DECISIONS.md):73,78); database isolation proven in prototype check 5. Open: Q7 (SC-4), Q9, Q12, Q13 |
| 22 | Second Brain and MCP integration designed | MET | [SECOND-BRAIN-INTEGRATION.md](../../../design/knowledge/SECOND-BRAIN-INTEGRATION.md), [MCP-SERVER.md](../../../design/knowledge/MCP-SERVER.md), [KNOWLEDGE-PLANE.md](../../../design/architecture/KNOWLEDGE-PLANE.md), [VECTOR-SEARCH.md](../../../design/database/VECTOR-SEARCH.md). Q10 pending |
| 23 | Updated System Map v2 generated | PARTIALLY MET | `design/system-map/SYSTEM-MAP-v2.pdf`: 79 pages, searchable (re-run `pdfinfo`: 79). Its 39 Mermaid diagrams (in 20 design files) plus `system-map.mmd` appear **as source text only: rendering BLOCKED (B3)** ([MILESTONE-11-BLOCKERS.md](MILESTONE-11-BLOCKERS.md):12). The drawn flows exist as boards (`V2-Eco-*`) |
| 24 | Complete UI/UX v2 generated | PARTIALLY MET | 92 boards on 12 pages (ecosystem, states and design system, orchestrator, web, administration, Windows, Linux, macOS, Android, iOS, tablet, Wear OS), canvas with 29 notes, `UI-UX-v2-boards.pdf` 93 pages (re-run `pdfinfo`: 93). Not complete: the list "What is not drawn" ([ui-ux/v2/README.md](../../../design/ui-ux/v2/README.md):87-95), for example phone and tablet administration, Spaces on phone and tablet, grant and emergency-access dialogs, the Mode B allow-list editor |
| 25 | Editable FigCraft artifact produced and validated | MET | `design/OpTermix-Master-v2.figcraft` built with FigCraft 0.20.0 (22,654 steps), reopened with `figcraft-cli convert` to JSON and back and `figcraft-cli diff`: same counts, 23,857 layers; 92 of 92 pages exported, mean 2.83 % pixels off ([ui-ux/v2/README.md](../../../design/ui-ux/v2/README.md):30-40; `score.json`). Re-run `figcraft-cli info`: 23,857 nodes. Limit: not opened in the FigCraft desktop window |
| 26 | API and protocol contracts documented | MET | [API-OVERVIEW.md](../../../design/api-contracts/API-OVERVIEW.md), `openapi.yaml` (6,593 lines; re-run YAML parse: PASS), [WEBSOCKET-CONTRACTS.md](../../../design/api-contracts/WEBSOCKET-CONTRACTS.md). The OAS 3.1 schema check is recorded by the stage D agent (2026-12-10T14:53Z, activity log :33), not re-run |
| 27 | Threat model completed | MET | [design/security/THREAT-MODEL.md](../../../design/security/THREAT-MODEL.md): 16 threats with controls and residual risk, accepted risks to re-accept, section 27 controls by milestone; current gaps in [audit/SECURITY-GAP-ANALYSIS.md](../../../design/audit/SECURITY-GAP-ANALYSIS.md) |
| 28 | Revised roadmap produced | MET (proposal) | [design/ROADMAP-v2.md](../../../design/ROADMAP-v2.md): M12-M30, dependency check 49 rows (47 OK, 1 inversion fixed, 1 conditional on B1), the 30 end-to-end tests each in one milestone. Pending the owner's acceptance |
| 29 | GitHub milestone and issue plan produced | MET (plan; nothing applied) | [GITHUB-PLAN.md](GITHUB-PLAN.md) and [github-issue-manifest.json](github-issue-manifest.json): 174 issues, 19 milestones, 12 updates of existing issues; duplicate and dependency check 0 findings; JSON parse re-run PASS. GitHub was not changed (R5) |
| 30 | Baseline regression results documented | PARTIALLY MET | Recorded results of the v0.12.0 tree are collected with dates and sources ([CODEBASE-AUDIT.md](../../../design/audit/CODEBASE-AUDIT.md):382-421): CI 13 of 13 jobs green on `4d3c997c` (recorded 2026-12-10). **No regression suite was newly executed in M11.** Two suites have no recorded outcome at all (`crates/herdr-shell`, 14 Bun script files since M08); 12 of 13 Hub Node suites were last recorded 2026-12-09 and are not in CI |
| 31 | Required isolated compatibility proofs executed or reported blocked | PARTIALLY MET | Executed: PostgreSQL schema, migration, rollback, event de-duplication and tenant isolation (15/15 PASS); core 0.1.23 integrity (PASS). Reported BLOCKED: core execution tests incl. protocol compatibility T5 (B1) and reproducible build (B2). **Neither executed nor listed as blocked:** "existing runtime behavior" (no v0.12.0 suite run in a sandbox) and the branding compatibility proofs (designed in BRAND-MIGRATION-PLAN.md section 3, first run planned as E2E-25 in M12) |
| 32 | No destructive changes introduced | MET | `git diff --shortstat main..HEAD`: 203 files changed, 40,172 insertions, **0 deletions**; 201 files added, 2 modified (`design/README.md` +5, `scripts/name-check.allow.json` +72); `git diff --stat main..HEAD -- src crates gateway connector web/src android protocol` prints nothing. Nothing pushed. Stage F left Docker counts unchanged (activity log :47) |
| 33 | All unresolved risks explicitly listed | MET | [MILESTONE-11-BLOCKERS.md](MILESTONE-11-BLOCKERS.md) (B1-B3, R1-R7, Q7-Q13, F1-F5), [THREAT-MODEL.md](../../../design/security/THREAT-MODEL.md) section 7, [GAP-ANALYSIS.md](../../../design/system-map/GAP-ANALYSIS.md) section 3 (top 10), roadmap gates ([ROADMAP-v2.md](../../../design/ROADMAP-v2.md) section 4). Added by this stage: Q14 (host-key display) and the two stage F items of gate 31, listed in [MILESTONE-11-HANDOVER.md](MILESTONE-11-HANDOVER.md) |

## Counts (stage G)

| Result | Gates |
|---|---|
| MET | 28 (1-3, 5-22, 25-29, 32, 33) |
| PARTIALLY MET | 5 (4, 23, 24, 30, 31) |
| BLOCKED | 0 as whole gates; three blocked parts inside gates 4, 23 and 31 (B1, B2, B3) stay BLOCKED |
| NOT MET | 0 |

## Milestone status (stage G; still PARTIALLY COMPLETE, current reason in the final validation section)

**Milestone 11 status: PARTIALLY COMPLETE.**

Reason: the documents, designs, the FigCraft artifact, the PostgreSQL prototype and the GitHub plan
exist and were checked, but three mandatory parts are BLOCKED and stay BLOCKED: B1 (herdr-core
0.1.23 execution tests, which include protocol compatibility), B2 (reproducible build) and B3
(Mermaid rendering of the System Map diagrams). Five gates are only partly met, no regression
suite was newly executed, two stage F proofs were neither run nor reported blocked, and the branch
is unpushed and unreviewed. COMPLETE AND VERIFIED would need B1-B3 closed and gates 24, 30 and 31
met. The status is not BLOCKED or FAILED, because every deliverable that does not depend on
B1-B3 exists and passed its checks.

## Final validation (2026-12-11)

Re-evaluated on 2026-12-11 (local date; 2026-12-11T00:00Z to 00:30Z UTC) at branch HEAD `87eb49b4`
(26 commits on `main` `01311af7`), for section 13 of the owner's M11 final-validation prompt, with
the evidence of the nine final-validation commits `f8796dd6` to `87eb49b4`. Results use **MET**,
**PARTIALLY MET**, **NOT MET**, **BLOCKED**, **SKIPPED**. The rule of "How to read this file"
still holds: **MET means the document, design or proof exists and was checked; it never means a
feature is built.** A blocked part inside a gate stays BLOCKED. No percentage is given.

Checks re-run by this re-evaluation (read-only; output in
[MILESTONE-11-TEST-REPORT.md](MILESTONE-11-TEST-REPORT.md) section "Final validation (2026-12-11)"):
product-path diff empty; `git diff --shortstat main..HEAD` 338 files, +55,119, 0 deletions;
`pdfinfo` 125 and 93 pages; `figcraft-cli info` 24,385 nodes; `openapi.yaml` and the manifest
parse; render result 39 of 39 `ok` with 0 issues; one appendix page of the System Map PDF looked at
as an image (diagram 35 is drawn, not source text); name check and link check after writing.

### Gates (final)

| # | Gate | Stage G | Final | What changed and evidence |
|---|---|---|---|---|
| 1 | Reference documents reviewed | MET | MET | unchanged; the wiki pages are still unread (limit, as before) |
| 2 | Source tree inventoried | MET | MET | unchanged |
| 3 | Runtime and dependency versions | MET | MET | unchanged |
| 4 | Core 0.1.22 vs 0.1.23 comparison | PARTIALLY MET | **PARTIALLY MET** | added: offline Authenticode PASS for 0.1.23 `herdr-core.exe`, `conpty.dll`, `OpenConsole.exe` and the 0.1.22 exe (same validated signer); R6 and R7 resolutions designed (not tested); install, update and WSL paths re-read; portable staging package ([CORE-0.1.23-VERIFICATION.md](evidence/stageF-core/CORE-0.1.23-VERIFICATION.md) "Final validation", F0-F5; [staging-package/README.md](staging-package/README.md)). Still **BLOCKED** inside the gate: execution tests T1-T6 and W1 (B1), reproducible build (B2). No binary was executed |
| 5 | Desktop upstream comparison | MET | MET | unchanged |
| 6 | Current upstream versions checked | MET | MET | unchanged (stage F re-check; 0.1.22 Windows archive downloaded 2026-12-10T21:39:52Z and equal to the repository pin) |
| 7 | Upstream integration plan | MET | MET | plan updated (`f8796dd6`, `e870beb2`); F4 table lists what M12 must add to each unpinned path |
| 8 | Backend brand inventory | MET | MET | unchanged |
| 9 | Branding migration designed | MET | MET (design) | unchanged design; the shipped M09 migration paths were re-proven by the regression run (see gate 31) |
| 10 | Licence and attribution documented | MET | MET | unchanged; pre-push licence review PASS ([PRE-PUSH-REVIEW.md](PRE-PUSH-REVIEW.md) section 3.10) |
| 11 | Agent capabilities audited | MET | MET | unchanged |
| 12 | Centralized orchestrator designed | MET (design) | MET (design) | corrections of prompt section 5 in [ORCHESTRATOR-DESIGN.md](../../../design/orchestration/ORCHESTRATOR-DESIGN.md) section 20 (edge conditions, earned `read_only`, approval binding and invalidation, commit-pinned sources, worktrees, contracts, artifacts, schedules, templates, limits, capability detection, usage counters, view-only replay, knowledge references), [BOARD-CORRECTIONS.md](../../../design/orchestration/BOARD-CORRECTIONS.md), 30 boards regenerated (checklist 7 of 8 PASS, item 8 partly). Orchestration itself: NOT IMPLEMENTED |
| 13 | PostgreSQL and pgvector designed | MET (design and prototype) | MET (design and prototype) | F1-F5 regression tests executed on the revised schema ([final-postgres/RESULTS.md](evidence/final-postgres/RESULTS.md) section 1): F1 43/43, F3 13/13 and 10/10 concurrent, F4 PASS, F5 40/40 at the database, F2 isolation PASS with performance measured (pattern not yet adopted: owner decision). F5 API negative tests: DESIGN ONLY / NOT RUN. Generated fixtures only; not production readiness |
| 14 | SQLite migration and rollback strategy | MET | MET | added [ROLLBACK-SECURITY.md](../../../design/database/ROLLBACK-SECURITY.md) with gate RG-1 to RG-8 (section 8) as a mandatory M13 acceptance gate; prototype test 22/22 PASS: a naive restore is refused, the journal-replay rollback keeps revoked credentials refused |
| 15 | Synchronization contracts | MET | MET | WebSocket contracts extended for the orchestrator corrections |
| 16 | SSH vault lifecycle | MET | MET | unchanged |
| 17 | Headless agent enrollment | MET | MET | unchanged; SC-6 still pending (Q7c) |
| 18 | Activity event schema | MET | MET | F3 de-duplication re-proven with tenant-scoped receipts and concurrent ingestion (a deadlock found and fixed) |
| 19 | Command auditing and recording designed | MET | MET | unchanged |
| 20 | Client NAS capabilities | MET | MET | unchanged; Q13 pending |
| 21 | Multi-tenant authorization model | MET | MET | F1 and F5 database-level proofs PASS; Hub-side checks M13/M14; Q7a, Q9, Q12, Q13 pending |
| 22 | Second Brain and MCP designed | MET | MET | ORCHESTRATOR-DESIGN.md 20.14 adds knowledge retrieval with source references; Q10 pending |
| 23 | System Map v2 generated | PARTIALLY MET | **MET** | B3 closed: 39 of 39 Mermaid blocks rendered offline with pinned, integrity-checked Mermaid 12.4.1 (0 network requests, `securityLevel: 'strict'`), 0 issues in the automated overflow, clipping and connection checks ([final-mermaid/render-result.json](evidence/final-mermaid/render-result.json); [build/README.md](../../../design/system-map/build/README.md)); `SYSTEM-MAP-v2.pdf` 125 pages with inline searchable SVG and an appendix of all 39. Visual inspection of all 39 is recorded by the build commit `036f573e`, not repeated here (one page checked). Residuals, documentation only: `design/system-map/system-map.mmd` itself was not rendered (a more detailed variant of diagram 35), and `AS-IS.md:392-393` still says the diagrams were not rendered ([PRE-PUSH-REVIEW.md](PRE-PUSH-REVIEW.md) P-7, P-8) |
| 24 | Complete UI/UX v2 generated | PARTIALLY MET | **PARTIALLY MET** | improved: Wear OS boards inside the round safe area with 48-unit targets ([WEAR-SAFE-AREA.md](evidence/final-figcraft/WEAR-SAFE-AREA.md)), orchestrator corrections on 30 boards, boards PDF rebuilt (93 pages). Not complete: the list "What is not drawn" is unchanged ([ui-ux/v2/README.md](../../../design/ui-ux/v2/README.md):87-95): Spaces on phone and tablet, phone and tablet administration, grant, emergency-access, service-identity and vault-recovery dialogs, the Mode B allow-list editor, Windows and macOS headless agent screens, iOS add-machine and task detail, a phone workflow builder, provider registry and prompt history, a tablet held upright |
| 25 | Editable FigCraft artifact validated | MET | MET | strengthened: native FigCraft GUI test on a virtual display PASS (copy opened, one text edited, one frame moved, saved; diff shows exactly those changes); 61 main components with 172 instances (was 0); three round trips; re-run `figcraft-cli info`: 24,385 nodes ([FIGCRAFT-VALIDATION.md](evidence/final-figcraft/FIGCRAFT-VALIDATION.md) sections 4-7). Limits: GUI on Windows and macOS not tested; no styles, variables or variants; connection lines are vectors, not connectors |
| 26 | API and protocol contracts | MET | MET | `openapi.yaml` extended (+1,581 lines, orchestrator contracts); re-run YAML parse PASS; OAS schema validation not re-run (NOT CONFIRMED, as before) |
| 27 | Threat model completed | MET | MET | orchestrator threats T17-T23 added ([THREAT-MODEL.md](../../../design/security/THREAT-MODEL.md):5, section 12) |
| 28 | Revised roadmap | MET (proposal) | MET (proposal) | M21-M23 and M26 updated for the orchestrator corrections; owner's acceptance pending (OC-19) |
| 29 | GitHub milestone and issue plan | MET (plan; nothing applied) | MET (plan; nothing applied) | live read-only dry run: GitHub unchanged since the plan, 0 duplicates, no existing card closed or re-statused; the apply script's stop-early bug fixed; 4 corrections without a slice card (OC-1) ([GITHUB-DRY-RUN.md](GITHUB-DRY-RUN.md)). Nothing applied |
| 30 | Baseline regression results documented | PARTIALLY MET | **MET** | newly executed 2026-12-10 21:40Z-22:26Z UTC in sandboxes on loopback: 37 runs, 34 PASS, 3 FAIL (C1 one intermittent connector test, passed 3 of 3 alone and green in CI on the same code; M1 a socket-path limit of the host, rerun PASS; B1 one Bun file could not load for a missing dev dependency), 10 of the 12 Hub suites outside CI PASS, 2 SKIPPED with reasons, `crates/herdr-shell` 754 / 0 (first recorded run); CI plan for the suites ([REGRESSION-RESULTS.md](evidence/final-regression/REGRESSION-RESULTS.md), [SECURITY-SUITES-CI-PLAN.md](evidence/final-regression/SECURITY-SUITES-CI-PLAN.md)). The FAIL rows stay FAIL in the record |
| 31 | Isolated compatibility proofs executed or reported blocked | PARTIALLY MET | **PARTIALLY MET** | now executed: existing runtime behaviour (D1b, D2, P3, E2E, S9), protocol compatibility of 0.12.0 with core 0.1.22 (P1-P3, S2-S4, AN1b), the shipped branding migration paths (M1b home move, BR1b, BR2b, legacy autostart, `m09-brand` spec), authorization at the database (F1, F5) and the existing Hub (S1, S8), migration and rollback security on fixtures. Reported **BLOCKED**: 0.1.23 execution incl. protocol compatibility with 0.1.23 (B1), reproducible build (B2). Neither executed nor blocked: the designed proofs of the **new** backend names (BRAND-MIGRATION-PLAN.md section 3, E2E-25), which cannot run before M12 builds the renames; the owner is asked to accept them as SKIPPED for M11 (OWNER-DECISIONS-PENDING.md OC-6). If OC-6 is accepted, this gate is MET with B1 and B2 still BLOCKED inside it. Also SKIPPED with reasons: F5 API negative tests (no PostgreSQL Hub yet), event-envelope schema against samples |
| 32 | No destructive changes introduced | MET | MET | re-run: `git diff --shortstat main..HEAD` 338 files, +55,119, **0 deletions**; 336 added, 2 modified additively (`design/README.md` +5, `scripts/name-check.allow.json` +94); product-path diff empty. The final validation's 631 removed lines are edits of M11's own new files. Local side effects, none tracked or production: the regression run re-linked the ignored `target/linux` release binary with test features (rebuild before packaging) and re-created the empty sandbox folder `.tools/m09/s7i` after removing it by mistake (REGRESSION-RESULTS.md section 7); the PostgreSQL container, volume and image were removed by exact name. Live Hub untouched; nothing pushed |
| 33 | All unresolved risks listed | MET | MET | [MILESTONE-11-BLOCKERS.md](MILESTONE-11-BLOCKERS.md) final section (B1, B2 open; B3 closed; new items), [OWNER-DECISIONS-PENDING.md](OWNER-DECISIONS-PENDING.md) (Q7-Q14, AR-1 to AR-11, R6 residual, OC-1 to OC-20), [PRE-PUSH-REVIEW.md](PRE-PUSH-REVIEW.md) (P-1 to P-9) |

### Counts (final)

| Result | Gates |
|---|---|
| MET | **30** (1-3, 5-23, 25-30, 32, 33) |
| PARTIALLY MET | **3** (4, 24, 31) |
| NOT MET | 0 |
| BLOCKED | 0 as whole gates; blocked parts B1 and B2 stay BLOCKED inside gates 4 and 31 |
| SKIPPED | 0 as whole gates; SKIPPED parts inside gate 31 (designed new-name branding proofs, F5 API tests, event-envelope samples) and inside the regression run (S11 `ssh-e2e`, S12 `agents-e2e`, GUI, device, Windows, upgrade drills) |

Changes against stage G: gates 23 and 30 moved from PARTIALLY MET to MET; gate 31 stays PARTIALLY
MET with a smaller gap; no gate moved down. Six of the 30 MET gates rest on executed checks or
proofs as well as documents (13, 14, 23, 25, 30, 32); the other 24 are design, plan or document
gates. None is a built feature.

### Milestone status (final)

**Milestone 11 status: PARTIALLY COMPLETE.**

Reason: B1 (herdr-core 0.1.23 execution tests, including protocol compatibility with 0.1.23) and
B2 (reproducible build) are BLOCKED until a dedicated staging machine exists, and the owner forbids
running unsigned upstream binaries on the production host (OD-12). Gates 4, 24 and 31 are only
partly met. The branch is unpushed and unreviewed, and the owner has not accepted the reports.
COMPLETE AND VERIFIED is not possible while B1 and B2 are blocked. The status is not BLOCKED or
FAILED: every deliverable that does not depend on B1 and B2 exists and passed its checks.

Non-blocked Milestone 12 activities that could proceed **after a separate owner approval** (from
[M12-SCOPE.md](M12-SCOPE.md) section 5; none depends on B1, B2 or on executing an upstream binary):

1. Priority 2: the upstream lock file and `scripts/upstream-pins check`, pinned to 0.1.22.
2. Priority 1: pinned install, update, WSL and packaging paths for 0.1.22, including the
   Authenticode check tested on the signed 0.1.22 exe.
3. Priority 3: read-only upstream monitor, release validation, checksum steps, dependency scans,
   image digests.
4. Priority 4: SBOMs and OpTermix provenance attestations (after the owner approves the workflow
   permission change), and the 0.1.22 provenance record.
5. Priority 5: `OPTERMIX_*` reading with `REA_*` fallback in the Hub (release R1), with tests and the
   drill on a fixture.
6. Priority 6: R1 texts, notices, About screens, the name-check extension, internal renames.
7. Priority 7: harness extensions and E2E-25 in sandboxes.
8. Priority 8: the R6 adapter layers A and C and the R7 explicit core start, regression-tested on
   0.1.22; adding the F4 row 9 test to the staging plan.
9. Priority 9: release validation pinned to 0.1.22.
10. M12-S7 (Settings › Updates › Runtime & Dependencies), M12-S8 (the Hub suites into CI per
    SECURITY-SUITES-CI-PLAN.md), SEC-13, issue #27, and the two test fixes from the regression run.

Must wait: adopting or shipping 0.1.23 (B1, B2), compatibility runs that execute a candidate on a
hosted runner (OC-8), the R2 program renames (after R1), any live Hub or CasaOS change, filing
upstream issues (OC-18), the herdr-app sync (OC-17) and the GitHub apply (OC-2).

## Closure (2026-12-11, owner decisions)

The owner reviewed the export at `3246d9c1` and decided on 2026-12-11
([OWNER-DECISIONS-PENDING.md](OWNER-DECISIONS-PENDING.md) Part 5): OC-5 (accept M11 as PARTIALLY
COMPLETE), OC-6 (new backend branding compatibility proofs SKIPPED for M11, run in M12), OC-19
(ROADMAP-v2 is the development baseline, with corrections), OC-4 (one push and one pull request
after the pre-push checks). No test was re-run for this section; the gate evidence is the final
validation above.

### Gates that change

| # | Gate | Final validation | Closure | Why |
|---|---|---|---|---|
| 31 | Isolated compatibility proofs executed or reported blocked | PARTIALLY MET | **MET** | The only part that was neither executed nor reported blocked was the designed proofs of the new backend names (E2E-25, BRAND-MIGRATION-PLAN.md section 3). The owner accepted them as **SKIPPED for M11** (OC-6); they run in M12. B1 (0.1.23 execution, including protocol compatibility with 0.1.23) and B2 (reproducible build) stay **BLOCKED** inside this gate, which the gate's wording allows ("or reported blocked"). Other SKIPPED parts with reasons stay as recorded (F5 API negative tests, event-envelope samples) |
| 24 | Complete UI/UX v2 generated | PARTIALLY MET | **PARTIALLY MET** (unchanged) | The undrawn screens are now mandatory artifact-first design gates in the milestone that implements each screen ([../../../design/ROADMAP-v2.md](../../../design/ROADMAP-v2.md), item 11 of the 2026-12-11 corrections). Nothing was drawn in the closure |
| 4 | Herdr Core 0.1.22 versus 0.1.23 comparison completed | PARTIALLY MET | **PARTIALLY MET** (unchanged) | isolated testing of 0.1.23 stays BLOCKED (B1); B1 and B2 are M12-S4 release gates |
| 28 | Revised roadmap | MET (proposal) | **MET (accepted baseline)** | OC-19; the twelve corrections and OC-16 applied |
| 23 | System Map v2 generated | MET | **MET** | B3 CLOSED for the 39 rendered diagrams; the PDF is rebuilt in the closure commit so that its links point at the repository instead of the build machine's files (PRE-PUSH-REVIEW.md section 6) |

### Counts (closure)

| Result | Gates |
|---|---|
| MET | **31** (1-3, 5-23, 25-33) |
| PARTIALLY MET | **2** (4, 24) |
| NOT MET | 0 |
| BLOCKED | 0 as whole gates; **B1 and B2 stay BLOCKED** inside gates 4 and 31 and carry forward as M12-S4 release gates |
| SKIPPED | 0 as whole gates; owner-accepted SKIPPED parts inside gate 31 (new-name branding proofs, OC-6) and the SKIPPED parts with reasons recorded above |

### Milestone status (closure)

**Milestone 11 status: PARTIALLY COMPLETE, accepted by the owner on 2026-12-11 (OC-5).** It is
not COMPLETE AND VERIFIED: B1 and B2 are BLOCKED and gates 4 and 24 are partly met. M11 is closed
when its pull request is merged after the owner's separate merge approval. M12 is PREPARED, NOT
STARTED ([M12-SCOPE.md](M12-SCOPE.md)).
