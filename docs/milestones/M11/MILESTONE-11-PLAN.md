# Milestone 11: architecture reconciliation, upstream audit and artifact-first design

Status: **PARTIALLY COMPLETE**: stages A-G done (2026-12-10, UTC); B1, B2, B3 BLOCKED; 28 of 33 acceptance gates MET, 5 PARTIALLY MET;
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
