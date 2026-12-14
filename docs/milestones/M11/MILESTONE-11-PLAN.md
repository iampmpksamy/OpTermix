# Milestone 11: architecture reconciliation, upstream audit and artifact-first design

Status: **PARTIALLY COMPLETE**: stages A-G done (2026-12-10, UTC) and the final validation done (2026-12-11, section "Final validation (2026-12-11)" below); B1, B2 BLOCKED, B3 closed; after the owner's closure decisions of 2026-12-11 (section "Closure (2026-12-11)" below): 31 of 33 acceptance gates MET, 2 PARTIALLY MET, status accepted;
awaiting the owner's review ([MILESTONE-11-ACCEPTANCE.md](MILESTONE-11-ACCEPTANCE.md), [MILESTONE-11-HANDOVER.md](MILESTONE-11-HANDOVER.md)). This file is the plan; results are in the reports beside it.

Milestone 11 is an audit, design and compatibility-validation milestone. It does not migrate
production, does not rename anything in an installed system and does not implement the large
features it designs. Those belong to M12 and later.

## Source of the requirements

The owner's "Milestone 11 master development prompt" of 2026-12-10 (35 sections). It is kept
beside the reference PDFs, outside this repository; [design/references/SOURCE-REGISTER.md](../../../design/references/SOURCE-REGISTER.md)
lists it with the other sources. Where it conflicts with an earlier rule or decision of this
project, the conflict and the decision that supersedes the old rule are recorded in
[design/ARCHITECTURE-DECISIONS.md](../../../design/ARCHITECTURE-DECISIONS.md).

## Baseline (2026-12-10T07:57Z)

| | |
|---|---|
| Repository | `iampmpksamy/OpTermix`, branch `main` at `01311af7`, working tree clean, no stash |
| Latest release | `v0.12.0` (tag on `4183ca9c`), published 2026-12-10; record in [docs/MILESTONE-10-PLAN.md](../../MILESTONE-10-PLAN.md) |
| Milestone branch | `milestone/m11-architecture`, created from `main` at `01311af7` |
| Live Hub | 0.12.0 since 2026-12-10T06:03Z (CasaOS tile; SQLite schema 3). Not touched by this milestone |
| Reference documents | eight PDFs, 63 pages, all present (29 + 9 + 3 + 3 + 7 + 3 + 4 + 5) |
| GitHub | 59 issues (47 closed, 12 open), one milestone object (M08), Project 8 "OpTermix Project" with 59 items, no open pull request |
| Roadmap before M11 | issues #32 "[M11] OpTermix Wear", #33 "[M12] iOS", #20 "[M13] Customization", #21 "[M14] Launch"; the new roadmap renumbers them (see Stage G) |

## Stages

| Stage | What | Main outputs | State |
|---|---|---|---|
| A | Baseline and evidence collection: repository state, the eight reference documents, the existing architecture, tests and known failures | `design/references/`, `design/audit/` (six files) | done 2026-12-10 (documents; nothing was run) |
| B | Upstream and branding audit: Herdr dependencies and candidates, legacy names, licence obligations; what agents can do today | `design/upstream/` (five files), `design/branding/` (four files), `design/orchestration/EXISTING-AGENT-CAPABILITY-AUDIT.md` | done 2026-12-10 (documents; upstream read, nothing run) |
| C | Product gap reconciliation: the implementation against the product vision | `design/PRODUCT-VISION.md`, `design/system-map/` (AS-IS, TO-BE, GAP-ANALYSIS) | done 2026-12-10 (documents; diagrams not rendered) |
| D | Target architecture: the five planes, database, security boundaries, API and protocol contracts | `design/architecture/`, `design/database/`, `design/activity/`, `design/knowledge/`, `design/security/`, `design/api-contracts/`, `design/deployment/` | done 2026-12-10 (proposals; diagrams not rendered) |
| E | Artifact-first design: flowcharts, System Map v2, UI/UX v2, the FigCraft artifact | `design/system-map/SYSTEM-MAP-v2.pdf`, `design/ui-ux/`, `design/OpTermix-Master-v2.figcraft` | done 2026-12-11 (local date), except Mermaid rendering (BLOCKED, B3); UI/UX v2 has a list of what is not drawn |
| F | Isolated technical validation: upstream core candidate, PostgreSQL schema and migration prototypes on sanitized fixtures, event contract, protocol and branding compatibility, authorization boundaries | proofs and their logs under `docs/milestones/M11/` | done 2026-12-11 (local date): PostgreSQL 15/15 PASS; core integrity PASS, core execution BLOCKED (B1, B2); existing runtime behaviour and branding compatibility not executed (SKIPPED, see the test report section 4.3) |
| G | Roadmap and reporting: milestones M12 to M30, the GitHub plan, acceptance, handover | `design/ROADMAP-v2.md`, `GITHUB-PLAN.md`, `github-issue-manifest.json`, the ten reports in this folder | done 2026-12-10T20:17Z UTC: roadmap and GitHub plan committed (`3bbe0369`; GitHub not changed); reports written, not yet committed |

## Rules for this milestone

- Nothing destructive: no rewrite, no database reset, no volume removal, no force-push, no
  change of a production server, no rename in an installed system.
- The existing stack stays (Angular, Rust, GPUI, Kotlin, Ghostty, xterm.js) unless a written
  engineering reason says otherwise.
- A feature is not "implemented" because a screen, a route, a table or a document exists. Status
  labels are the eight of the master prompt; "verified" needs a named test or a recorded result.
- A recorded result is cited with its date and source. It is never shown as newly run.
- A mandatory artifact or test that cannot be produced stays BLOCKED, with the reason, in
  [MILESTONE-11-BLOCKERS.md](MILESTONE-11-BLOCKERS.md).
- Proofs of stage F run only in throwaway environments: sandbox Hubs, sanitized fixture
  databases, containers that publish no port. One heavy job at a time on this host.
- Everything pushed goes through a pull request; nothing is merged or published without the
  owner's go-ahead.

## Decisions the owner has already made in the master prompt

These reverse or widen earlier rules of the project and are recorded as superseding decisions:
PostgreSQL with pgvector as the central database direction; authorized command auditing and
terminal session recording; a central SSH credential vault, with import of existing keys;
organizations, clients, projects and roles; a full backend namespace (`optermix-*`,
`OPTERMIX_*`, `opx`) with the wire protocol names unchanged; the roadmap M11 to M30.

## Final validation (2026-12-11)

The owner reviewed the stage G result and asked for a final validation, correction and closure
pass (the "M11 final validation" prompt of 2026-12-11, kept outside the repository like the master
prompt, OD-5). It approved the architectural direction, gave a conditional approval for a pinned
Mermaid renderer, and said not to start Milestone 12 automatically. The stage table above is the
stage A-G record; the final validation added the steps below (times UTC; commits on this branch).

| Step (prompt section) | Output | State |
|---|---|---|
| Owner decisions pending (2) | [OWNER-DECISIONS-PENDING.md](OWNER-DECISIONS-PENDING.md): Q7-Q14, AR-3 and the other accepted risks, OC-1 to OC-20 | written (`87eb49b4`); nothing approved |
| Mermaid rendering (3) | [design/system-map/build/](../../../design/system-map/build/README.md), `SYSTEM-MAP-v2.pdf` 125 pages | done (`f8796dd6`, `036f573e`): 39 of 39 rendered; **B3 closed** |
| FigCraft validation (4) | [evidence/final-figcraft/](evidence/final-figcraft/FIGCRAFT-VALIDATION.md) | done (`75924e2f`): native GUI test PASS, 61 components, Wear safe areas |
| Orchestrator corrections (5) | `design/orchestration/ORCHESTRATOR-DESIGN.md` section 20, `BOARD-CORRECTIONS.md`, contracts, threat model, 30 boards | done (`f8796dd6`, `75924e2f`); design only |
| PostgreSQL F1-F5 and rollback security (6, 7) | [evidence/final-postgres/RESULTS.md](evidence/final-postgres/RESULTS.md), `design/database/ROLLBACK-SECURITY.md` | done (`f381dd72`): F1, F3, F4, F5 (database) PASS; F2 measured; rollback 22/22; M13 gate RG-1 to RG-8 |
| Herdr Core validation (8) | `CORE-0.1.23-VERIFICATION.md` "Final validation", [staging-package/](staging-package/README.md) | done (`e870beb2`): Authenticode offline PASS, R6/R7 resolutions designed; **B1, B2 BLOCKED** (no staging machine) |
| Baseline regression (9) | [evidence/final-regression/](evidence/final-regression/REGRESSION-RESULTS.md) | done (`e9e2501d`): 34 of 37 runs PASS, 3 FAIL not product defects, CI plan for the security suites |
| Storage safety (10) | private infrastructure evidence, retained by the owner outside the public repository | done (`f8796dd6`): read-only; proposals not applied |
| Artifact export (11) | `scripts/m11-export.sh` | script written (`f8796dd6`); **not yet run** (it needs a committed tree); the export folder still holds the first manual copy |
| Pre-push review and draft pull request (12) | [PRE-PUSH-REVIEW.md](PRE-PUSH-REVIEW.md), [PR-DESCRIPTION-DRAFT.md](PR-DESCRIPTION-DRAFT.md), [GITHUB-DRY-RUN.md](GITHUB-DRY-RUN.md) | done (dry run `f7509f5d`); nothing pushed, nothing applied on GitHub |
| Acceptance (13) | the ten reports, "Final validation (2026-12-11)" sections | done: 30 MET, 3 PARTIALLY MET; status **PARTIALLY COMPLETE** |
| Milestone 12 scope (14) | [M12-SCOPE.md](M12-SCOPE.md) | prepared (`87eb49b4`), **not started** |

Still open for closure: the owner's acceptance of the reports and status (OC-5), the push and one
pull request (OC-4), then the export run.

## Closure (2026-12-11)

Owner decisions of 2026-12-11, given after reviewing the export at `3246d9c1`, are recorded in
[OWNER-DECISIONS-PENDING.md](OWNER-DECISIONS-PENDING.md) Part 5. M11 is accepted as **PARTIALLY
COMPLETE** (OC-5), not COMPLETE AND VERIFIED. Gates: **31 MET, 2 PARTIALLY MET** (4, 24), after the
owner accepted the new-name branding proofs as SKIPPED for M11 (OC-6;
[MILESTONE-11-ACCEPTANCE.md](MILESTONE-11-ACCEPTANCE.md) section "Closure"). B1 and B2 stay
BLOCKED and are M12-S4 release gates; B3 is CLOSED for the 39 rendered diagrams. No product code
changed; no test of the product was re-run for the closure. M12 is PREPARED, NOT STARTED.

The closure added no stage. Its work: decisions recorded and applied, roadmap reconciled and
accepted, GitHub manifest and dry run refreshed, OC-3 proposal, upstream issue drafts, storage
plan, System Map rebuilt with repository links, pre-push review, export.
