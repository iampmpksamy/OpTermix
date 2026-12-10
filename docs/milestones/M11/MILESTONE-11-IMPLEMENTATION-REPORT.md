# Milestone 11: implementation report

What Milestone 11 produced. **It produced documentation, designs, a FigCraft file, PDFs, two
isolated prototypes and their scripts. It changed no product code and built no feature.** Every
capability designed here stays DESIGN ONLY or NOT IMPLEMENTED until the milestone named in
[../../../design/ROADMAP-v2.md](../../../design/ROADMAP-v2.md) builds and tests it.

## 1. Proof that no product code changed

Run at 2026-12-10T20:08Z (UTC) on `3bbe0369`:

```
$ git diff --stat main..HEAD -- src crates gateway connector web/src android protocol
$                                   (empty output)
$ git diff --shortstat main..HEAD
 203 files changed, 40172 insertions(+)
$ git diff --numstat main..HEAD -- design/README.md scripts/name-check.allow.json
5	0	design/README.md
72	0	scripts/name-check.allow.json
```

- 201 files added, 2 files modified, **0 lines deleted** anywhere.
- No change under `.github/`, `deployment/`, `packaging/`, `distribution/`, `web/`, `android/`,
  `Cargo.toml` or `Cargo.lock` either (same command with those paths: empty).
- The two modified files are additive: five rows in the design index, and 72 lines of name-check
  allow-list entries, each with its reason, so that audit files may quote the old names
  ([BUILD-ACTIVITY-LOG.md](BUILD-ACTIVITY-LOG.md):25). `scripts/name-check.mjs` itself is unchanged.
- Nothing was pushed, merged, released, or applied on GitHub. The live Hub, its container and its
  data were not touched (activity log :47; [POSTGRES-PROTOTYPE-RESULTS.md](evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md):3-6).

## 2. Commits

Sixteen commits on `milestone/m11-architecture`, local only, on top of `main` `01311af7`.
Commit times are the author times converted to UTC; "Log" is the matching line of the
[activity log](BUILD-ACTIVITY-LOG.md).

| # | SHA | Time (UTC) | Subject | Log |
|---|---|---|---|---|
| 1 | `860013dc` | 2026-12-10T14:00:45Z | Stage A: baseline audit of the code, the reference documents and the dependencies | :22 |
| 2 | `c12437a6` | 2026-12-10T14:18:59Z | Stage B: Herdr upstream, backend namespace, licences and agent capabilities | :26 |
| 3 | `ecf80f75` | 2026-12-10T14:30:15Z | Stage C: product vision, AS-IS and TO-BE maps, gap analysis | :29 |
| 4 | `fcbb5922` | 2026-12-10T14:56:26Z | Stage D: target architecture (proposal, not built) | :35 |
| 5 | `2af56c54` | 2026-12-10T18:43:25Z | Record the owner's decisions OD-1 to OD-12 (decided 15:29Z) | :36 |
| 6 | `f6d15187` | 2026-12-10T18:55:25Z | Apply OD-1 to OD-12 to the design documents | :38 |
| 7 | `02da1aab` | 2026-12-10T18:59:31Z | Stage E: orchestrator, ecosystem and state boards (part 1) | :39-40 |
| 8 | `700951d3` | 2026-12-10T19:16:57Z | Stage E: web infrastructure and desktop boards (part 2) | :41-42 |
| 9 | `2ec9c141` | 2026-12-10T19:17:42Z | Stage E: administration boards (part 3) | :43 |
| 10 | `39a88427` | 2026-12-10T19:24:44Z | Stage F: herdr-core 0.1.23 integrity checks (nothing executed) | :44 |
| 11 | `94962914` | 2026-12-10T19:25:05Z | Stage E: Android, iOS, tablet and Wear OS boards (part 4) | :45 |
| 12 | `e4a4ea98` | 2026-12-10T19:29:38Z | Stage E: canvas, FigCraft file, System Map v2 and boards PDFs | :46 |
| 13 | `c0e6b1ed` | 2026-12-10T19:29:51Z | name-check: allow the two v2 boards and notes that show kept legacy names | :46 |
| 14 | `7501294d` | 2026-12-10T19:46:22Z | Stage F: isolated PostgreSQL 18 + pgvector prototype, 15 of 15 checks pass | :47 |
| 15 | `d0dafc57` | 2026-12-10T19:54:01Z | Fold the stage F findings into the designs | :48 |
| 16 | `3bbe0369` | 2026-12-10T20:04:48Z | Stage G: roadmap M12-M30 and the GitHub plan (not applied) | :49 |

The ten stage G reports (this set) are not yet committed.

## 3. What was produced, by kind

Counts from `git diff --name-status main..HEAD` with `wc -l` and file sizes; the full list with
validation status per file is [MILESTONE-11-ARTIFACT-REGISTER.md](MILESTONE-11-ARTIFACT-REGISTER.md).

| Kind | Files | Lines | Bytes | Status |
|---|---|---|---|---|
| Markdown design and audit documents (`design/`) and milestone documents (`docs/milestones/M11/`) | 58 (incl. `design/README.md` modified) | 16,582 | 1,447,204 | documentation |
| OpenAPI contract `design/api-contracts/openapi.yaml` | 1 | 6,593 | 261,791 | design; parses |
| UI/UX v2 boards (`*.dc.html`) and `canvas.json` | 93 | 4,400 | 2,842,721 | design only |
| Canvas parts (`design/ui-ux/v2/parts/*.json`), `score.json`, manifest, allow-list | 9 JSON | 5,470 | 328,258 | design data, validation output, plan |
| FigCraft file `design/OpTermix-Master-v2.figcraft` | 1 | binary | 1,631,715 | built and reopened |
| PDFs (System Map v2, UI/UX v2 boards) | 2 | binary | 15,198,796 | generated, searchable |
| System Map v2 source `system-map-v2.html`; Mermaid `system-map.mmd` | 2 | 4,951 | 258,576 | source; Mermaid not rendered (B3) |
| Prototype SQL (`evidence/stageF-postgres/sql/`) | 23 | 1,111 | 114,651 | prototype, executed in a throwaway container |
| Scripts: prototype (9 in `evidence/stageF-postgres/scripts/`), FigCraft pipeline (4 in `design/figcraft-uiux-v2/`) | 13 | 1,342 | 93,292 | tooling for M11 only; not product code |
| `.gitignore` of the FigCraft pipeline folder | 1 | 4 | 38 | — |
| **Total** | **203** | | | |

## 4. Documentation by stage

| Stage | Files | Content |
|---|---|---|
| A | `design/references/` (2), `design/audit/` (6) | sources and traceability; codebase, features (126 rows), parity, dependencies, technical debt, security gaps |
| B | `design/upstream/` (5), `design/branding/` (4), `design/orchestration/EXISTING-AGENT-CAPABILITY-AUDIT.md` | upstream comparisons, matrix, integration plan, security review; namespace, migration, compatibility, licences; agent capabilities |
| C | `design/PRODUCT-VISION.md`, `design/system-map/` (AS-IS, TO-BE, GAP-ANALYSIS, `system-map.mmd`), `design/ARCHITECTURE-DECISIONS.md` | vision, as-built and target maps (43 modules, 5 planes), gaps, SD/D/SC decisions |
| D | `design/architecture/` (10), `design/database/` (6), `design/activity/` (3), `design/knowledge/` (2), `design/orchestration/ORCHESTRATOR-DESIGN.md`, `design/security/THREAT-MODEL.md`, `design/api-contracts/` (3), `design/deployment/` (1) | the five planes and their components; PostgreSQL schema, ER, events, vectors, migration, rollback; activity, recording, knowledge, MCP, orchestrator; threat model; API and WebSocket contracts; deployment |
| Owner review | `ARCHITECTURE-DECISIONS.md` OD-1 to OD-12, applied to 31 files | decisions recorded and applied; Q7-Q13 raised |
| E | `design/ui-ux/v2/` (README, 92 boards, canvas, parts, boards PDF), `design/OpTermix-Master-v2.figcraft`, `design/figcraft-uiux-v2/`, `design/system-map/SYSTEM-MAP-v2.pdf` and its HTML | artifact-first design |
| F | `docs/milestones/M11/evidence/stageF-core/`, `evidence/stageF-postgres/` | integrity checks of herdr-core 0.1.23; PostgreSQL prototype and findings F1-F5, folded into 8 design files |
| G | `design/ROADMAP-v2.md`, `GITHUB-PLAN.md`, `github-issue-manifest.json`, this report set | roadmap M12-M30, GitHub plan (not applied), reports |

## 5. Designs and prototypes, and what they are not

| Item | What it is | What it is not |
|---|---|---|
| 92 UI/UX v2 boards | static HTML boards with sample data, in the v1 canvas's visual language | no screen of any app was changed; macOS, iOS and Wear OS boards are for apps that do not exist |
| FigCraft file | an editable FigCraft document built from the boards and reopened by the CLI | not opened in the FigCraft desktop window |
| OpenAPI and WebSocket contracts | proposed `/api/v2` and stream contracts | no route exists; the Hub serves `/api/v1` only |
| PostgreSQL prototype | 38 tables of the design subset in PostgreSQL 18.7 + pgvector 1.0.0 on generated fixtures; importer and validator scripts | not the Rust Hub, not the owner's database, not production volume |
| herdr-core 0.1.23 checks | hashes, archive contents and source reading | no binary was executed; no runtime result exists |
| FigCraft pipeline (`design/figcraft-uiux-v2/`) | a copy of the v1 converter pointed at v2 | not part of any shipped package |

## 6. Limitations carried forward

- B1, B2, B3 stay BLOCKED ([MILESTONE-11-BLOCKERS.md](MILESTONE-11-BLOCKERS.md)).
- Two stage F proofs were not executed: existing runtime behaviour and branding compatibility
  ([MILESTONE-11-TEST-REPORT.md](MILESTONE-11-TEST-REPORT.md) section 4.3).
- UI/UX v2 lists what is not drawn ([../../../design/ui-ux/v2/README.md](../../../design/ui-ux/v2/README.md):42-52).
- Master prompt section 23 names `design/ui-ux/<platform>/`, `design/acceptance-tests/` and
  `design/reports/` folders. The boards are in one folder `design/ui-ux/v2/project/` grouped by
  file prefix and canvas page; the acceptance tests are in `ROADMAP-v2.md` section 7 and the
  manifest (`E2E-nn`); the reports are in `docs/milestones/M11/`. No such folders were created.
