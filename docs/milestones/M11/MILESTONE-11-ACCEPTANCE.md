# Milestone 11: acceptance

Written in stage G. The checks named "re-run" below ran at 2026-12-10T20:08Z (UTC; 2026-12-11 local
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

## Gates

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
| 24 | Complete UI/UX v2 generated | PARTIALLY MET | 92 boards on 12 pages (ecosystem, states and design system, orchestrator, web, administration, Windows, Linux, macOS, Android, iOS, tablet, Wear OS), canvas with 29 notes, `UI-UX-v2-boards.pdf` 93 pages (re-run `pdfinfo`: 93). Not complete: the list "What is not drawn" ([ui-ux/v2/README.md](../../../design/ui-ux/v2/README.md):42-52), for example phone and tablet administration, Spaces on phone and tablet, grant and emergency-access dialogs, the Mode B allow-list editor |
| 25 | Editable FigCraft artifact produced and validated | MET | `design/OpTermix-Master-v2.figcraft` built with FigCraft 0.20.0 (22,654 steps), reopened with `figcraft-cli convert` to JSON and back and `figcraft-cli diff`: same counts, 23,857 layers; 92 of 92 pages exported, mean 2.83 % pixels off ([ui-ux/v2/README.md](../../../design/ui-ux/v2/README.md):30-40; `score.json`). Re-run `figcraft-cli info`: 23,857 nodes. Limit: not opened in the FigCraft desktop window |
| 26 | API and protocol contracts documented | MET | [API-OVERVIEW.md](../../../design/api-contracts/API-OVERVIEW.md), `openapi.yaml` (6,593 lines; re-run YAML parse: PASS), [WEBSOCKET-CONTRACTS.md](../../../design/api-contracts/WEBSOCKET-CONTRACTS.md). The OAS 3.1 schema check is recorded by the stage D agent (2026-12-10T14:53Z, activity log :33), not re-run |
| 27 | Threat model completed | MET | [design/security/THREAT-MODEL.md](../../../design/security/THREAT-MODEL.md): 16 threats with controls and residual risk, accepted risks to re-accept, section 27 controls by milestone; current gaps in [audit/SECURITY-GAP-ANALYSIS.md](../../../design/audit/SECURITY-GAP-ANALYSIS.md) |
| 28 | Revised roadmap produced | MET (proposal) | [design/ROADMAP-v2.md](../../../design/ROADMAP-v2.md): M12-M30, dependency check 49 rows (47 OK, 1 inversion fixed, 1 conditional on B1), the 30 end-to-end tests each in one milestone. Pending the owner's acceptance |
| 29 | GitHub milestone and issue plan produced | MET (plan; nothing applied) | [GITHUB-PLAN.md](GITHUB-PLAN.md) and [github-issue-manifest.json](github-issue-manifest.json): 174 issues, 19 milestones, 12 updates of existing issues; duplicate and dependency check 0 findings; JSON parse re-run PASS. GitHub was not changed (R5) |
| 30 | Baseline regression results documented | PARTIALLY MET | Recorded results of the v0.12.0 tree are collected with dates and sources ([CODEBASE-AUDIT.md](../../../design/audit/CODEBASE-AUDIT.md):382-421): CI 13 of 13 jobs green on `4d3c997c` (recorded 2026-12-10). **No regression suite was newly executed in M11.** Two suites have no recorded outcome at all (`crates/herdr-shell`, 14 Bun script files since M08); 12 of 13 Hub Node suites were last recorded 2026-12-09 and are not in CI |
| 31 | Required isolated compatibility proofs executed or reported blocked | PARTIALLY MET | Executed: PostgreSQL schema, migration, rollback, event de-duplication and tenant isolation (15/15 PASS); core 0.1.23 integrity (PASS). Reported BLOCKED: core execution tests incl. protocol compatibility T5 (B1) and reproducible build (B2). **Neither executed nor listed as blocked:** "existing runtime behavior" (no v0.12.0 suite run in a sandbox) and the branding compatibility proofs (designed in BRAND-MIGRATION-PLAN.md section 3, first run planned as E2E-25 in M12) |
| 32 | No destructive changes introduced | MET | `git diff --shortstat main..HEAD`: 203 files changed, 40,172 insertions, **0 deletions**; 201 files added, 2 modified (`design/README.md` +5, `scripts/name-check.allow.json` +72); `git diff --stat main..HEAD -- src crates gateway connector web/src android protocol` prints nothing. Nothing pushed. Stage F left Docker counts unchanged (activity log :47) |
| 33 | All unresolved risks explicitly listed | MET | [MILESTONE-11-BLOCKERS.md](MILESTONE-11-BLOCKERS.md) (B1-B3, R1-R7, Q7-Q13, F1-F5), [THREAT-MODEL.md](../../../design/security/THREAT-MODEL.md) section 7, [GAP-ANALYSIS.md](../../../design/system-map/GAP-ANALYSIS.md) section 3 (top 10), roadmap gates ([ROADMAP-v2.md](../../../design/ROADMAP-v2.md) section 4). Added by this stage: Q14 (host-key display) and the two stage F items of gate 31, listed in [MILESTONE-11-HANDOVER.md](MILESTONE-11-HANDOVER.md) |

## Counts

| Result | Gates |
|---|---|
| MET | 28 (1-3, 5-22, 25-29, 32, 33) |
| PARTIALLY MET | 5 (4, 23, 24, 30, 31) |
| BLOCKED | 0 as whole gates; three blocked parts inside gates 4, 23 and 31 (B1, B2, B3) stay BLOCKED |
| NOT MET | 0 |

## Milestone status

**Milestone 11 status: PARTIALLY COMPLETE.**

Reason: the documents, designs, the FigCraft artifact, the PostgreSQL prototype and the GitHub plan
exist and were checked, but three mandatory parts are BLOCKED and stay BLOCKED: B1 (herdr-core
0.1.23 execution tests, which include protocol compatibility), B2 (reproducible build) and B3
(Mermaid rendering of the System Map diagrams). Five gates are only partly met, no regression
suite was newly executed, two stage F proofs were neither run nor reported blocked, and the branch
is unpushed and unreviewed. COMPLETE AND VERIFIED would need B1-B3 closed and gates 24, 30 and 31
met. The status is not BLOCKED or FAILED, because every deliverable that does not depend on
B1-B3 exists and passed its checks.
