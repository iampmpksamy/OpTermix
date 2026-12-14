# Milestone 11: artifact register

**Sections 1-5 are the stage G register (at `3bbe0369`); files added or changed by the final validation are in section 6, by the closure in section 7.** Every file Milestone 11 added or changed, with its kind, size and validation status. Source:
`git diff --name-status main..HEAD` at `3bbe0369` (203 files: 201 added, 2 modified, 0 deleted),
plus the ten stage G files, which are not yet committed. Lines are `wc -l` (text files); bytes are
the file size in the working tree when this register was generated (stage G).

Validation ids refer to [MILESTONE-11-TEST-REPORT.md](MILESTONE-11-TEST-REPORT.md): G1-G10 re-run in
stage G at 2026-12-10T20:08Z; C1, E1-E7, G-3 executed earlier in M11; P1-P15 the PostgreSQL
prototype checks. "links PASS (G7)" means every relative link in the file resolves; "name check PASS
(G1)" means the repository-wide check passed with the file in it. Neither says the content is
right; content review is the owner's ([MILESTONE-11-HANDOVER.md](MILESTONE-11-HANDOVER.md) section 3).

**Nothing in this register is product code or a built feature.** Designs are DESIGN ONLY.

## 1. Summary

| Kind | Files | Validation |
|---|---|---|
| Design and audit documents (`design/**/*.md`) | 52 (one modified: `design/README.md`) | links PASS, name check PASS; 39 Mermaid blocks in 20 files rendered (B3 closed 2026-12-11) |
| Milestone documents and evidence records (`docs/milestones/M11/**/*.md`), committed | 6 | links PASS, name check PASS |
| Stage G reports (uncommitted) | 8 new + 2 updated (section 4) | links and name check after writing (handover section 7) |
| OpenAPI contract | 1 | parses (G5) |
| UI/UX v2 boards and canvas | 92 + 1 | canvas merge PASS (E1); FigCraft export compared (E4) |
| Canvas parts | 6 | merged (E1) |
| FigCraft file | 1 | built, reopened, info (E2, E3, G2) |
| FigCraft pipeline and its score | 6 (5 tooling + `score.json`) | ran (E2-E4) |
| PDFs | 2 | page counts (G3, G4); searchable (E5) |
| System Map v2 HTML source, Mermaid source | 2 | rendered to PDF; Mermaid rendered (B3 closed 2026-12-11) |
| PostgreSQL prototype SQL and scripts | 23 + 9 | executed, P1-P15 PASS |
| GitHub manifest | 1 | JSON PASS (G6); duplicate and dependency check PASS (G-3) |
| Name-check allow-list (modified) | 1 | used by G1 PASS |

## 2. Master prompt section 23: required `design/` structure

| Required | Present | State |
|---|---|---|
| `README.md`, `OpTermix-Master-v2.figcraft`, `PRODUCT-VISION.md`, `ROADMAP-v2.md`, `ARCHITECTURE-DECISIONS.md` | all | README extended (+5 lines), others new |
| `references/` SOURCE-REGISTER, DOCUMENT-TRACEABILITY | both | |
| `audit/` CODEBASE-AUDIT, FEATURE-EVIDENCE-MATRIX, PLATFORM-PARITY-MATRIX, DEPENDENCY-INVENTORY, SECURITY-GAP-ANALYSIS | all five, plus TECHNICAL-DEBT | |
| `system-map/` AS-IS, TO-BE, GAP-ANALYSIS, SYSTEM-MAP-v2.pdf, system-map.mmd | all five, plus `system-map-v2.html` | PDF diagrams are Mermaid source only (B3) |
| `architecture/` ten files | all ten | |
| `database/` six files | all six | |
| `orchestration/`, `activity/`, `knowledge/`, `branding/`, `upstream/`, `security/`, `api-contracts/`, `deployment/` | all | |
| `ui-ux/` with `design-system/`, `ecosystem/`, `admin/`, `web/`, `windows/`, `linux/`, `macos/`, `android/`, `ios/`, `tablet/`, `wearable/` | **different layout**: one folder `ui-ux/v2/project/` with file prefixes (`V2-State-`, `V2-Eco-`, `V2-Admin-`, `V2-Web-`, `V2-Orch-`, `V2-Win-`, `V2-Linux-`, `V2-Mac-`, `V2-Android-`, `V2-iOS-`, `V2-Tablet-`, `V2-Wear-`) and canvas pages, the same format as `design/uiux-v1/` | every group named is present as boards; folders not created |
| `acceptance-tests/` | **absent** | the 30 end-to-end tests are in `ROADMAP-v2.md` section 5 and 7 and in the manifest as `E2E-nn` cards |
| `reports/` | **absent** | the reports are in `docs/milestones/M11/` (master prompt section 33) |

## 3. Committed files (203)

| Path | Kind | Lines | Bytes | Validation |
|---|---|---|---|---|
| `design/ARCHITECTURE-DECISIONS.md` | document | 85 | 23,414 | links PASS (G7); name check PASS (G1) |
| `design/OpTermix-Master-v2.figcraft` | FigCraft document (editable) | binary | 1,631,715 | built PASS (E2); reopen convert/diff PASS (E3); `figcraft-cli info` PASS (G2); desktop window not checked |
| `design/PRODUCT-VISION.md` | document | 165 | 13,213 | links PASS (G7); name check PASS (G1) |
| `design/README.md` | document (modified) | 26 | 3,408 | links PASS (G7); name check PASS (G1) |
| `design/ROADMAP-v2.md` | document | 865 | 67,313 | links PASS (G7); name check PASS (G1) |
| `design/activity/ACTIVITY-INTELLIGENCE.md` | document | 304 | 27,792 | links PASS (G7); name check PASS (G1); 1 Mermaid block: rendered (B3 closed 2026-12-11) |
| `design/activity/COMMAND-AUDITING.md` | document | 204 | 16,963 | links PASS (G7); name check PASS (G1); 1 Mermaid block: rendered (B3 closed 2026-12-11) |
| `design/activity/SESSION-RECORDING.md` | document | 262 | 19,522 | links PASS (G7); name check PASS (G1); 2 Mermaid blocks: rendered (B3 closed 2026-12-11) |
| `design/api-contracts/API-OVERVIEW.md` | document | 297 | 23,897 | links PASS (G7); name check PASS (G1) |
| `design/api-contracts/WEBSOCKET-CONTRACTS.md` | document | 267 | 19,948 | links PASS (G7); name check PASS (G1); 1 Mermaid block: rendered (B3 closed 2026-12-11) |
| `design/api-contracts/openapi.yaml` | OpenAPI contract (design) | 6593 | 261,791 | YAML parse PASS (G5); OAS 3.1 check recorded by stage D agent, not re-run |
| `design/architecture/CONTROL-PLANE.md` | document | 366 | 28,041 | links PASS (G7); name check PASS (G1); 2 Mermaid blocks: rendered (B3 closed 2026-12-11) |
| `design/architecture/DATA-PLANE.md` | document | 270 | 19,395 | links PASS (G7); name check PASS (G1); 2 Mermaid blocks: rendered (B3 closed 2026-12-11) |
| `design/architecture/EXECUTION-PLANE.md` | document | 285 | 20,948 | links PASS (G7); name check PASS (G1); 1 Mermaid block: rendered (B3 closed 2026-12-11) |
| `design/architecture/KNOWLEDGE-PLANE.md` | document | 204 | 12,935 | links PASS (G7); name check PASS (G1); 1 Mermaid block: rendered (B3 closed 2026-12-11) |
| `design/architecture/MACHINE-REGISTRY.md` | document | 258 | 18,636 | links PASS (G7); name check PASS (G1); 1 Mermaid block: rendered (B3 closed 2026-12-11) |
| `design/architecture/NAS-MANAGER.md` | document | 193 | 14,423 | links PASS (G7); name check PASS (G1) |
| `design/architecture/ORCHESTRATION-PLANE.md` | document | 301 | 20,808 | links PASS (G7); name check PASS (G1); 2 Mermaid blocks: rendered (B3 closed 2026-12-11) |
| `design/architecture/REMOTE-AGENT.md` | document | 215 | 15,290 | links PASS (G7); name check PASS (G1); 1 Mermaid block: rendered (B3 closed 2026-12-11) |
| `design/architecture/SSH-VAULT.md` | document | 271 | 20,066 | links PASS (G7); name check PASS (G1); 2 Mermaid blocks: rendered (B3 closed 2026-12-11) |
| `design/architecture/SYNC-ENGINE.md` | document | 308 | 20,169 | links PASS (G7); name check PASS (G1); 2 Mermaid blocks: rendered (B3 closed 2026-12-11) |
| `design/audit/CODEBASE-AUDIT.md` | document | 494 | 62,282 | links PASS (G7); name check PASS (G1) |
| `design/audit/DEPENDENCY-INVENTORY.md` | document | 390 | 30,280 | links PASS (G7); name check PASS (G1) |
| `design/audit/FEATURE-EVIDENCE-MATRIX.md` | document | 337 | 76,759 | links PASS (G7); name check PASS (G1) |
| `design/audit/PLATFORM-PARITY-MATRIX.md` | document | 159 | 18,465 | links PASS (G7); name check PASS (G1) |
| `design/audit/SECURITY-GAP-ANALYSIS.md` | document | 408 | 39,436 | links PASS (G7); name check PASS (G1) |
| `design/audit/TECHNICAL-DEBT.md` | document | 254 | 33,000 | links PASS (G7); name check PASS (G1) |
| `design/branding/BACKWARD-COMPATIBILITY.md` | document | 157 | 21,834 | links PASS (G7); name check PASS (G1) |
| `design/branding/BRAND-MIGRATION-PLAN.md` | document | 221 | 23,069 | links PASS (G7); name check PASS (G1) |
| `design/branding/BRAND-NAMESPACE-INVENTORY.md` | document | 351 | 33,558 | links PASS (G7); name check PASS (G1) |
| `design/branding/LICENSE-ATTRIBUTION.md` | document | 152 | 16,220 | links PASS (G7); name check PASS (G1) |
| `design/database/ER-DIAGRAM.md` | document | 493 | 16,228 | links PASS (G7); name check PASS (G1); 8 Mermaid blocks: rendered (B3 closed 2026-12-11) |
| `design/database/EVENT-SCHEMA.md` | document | 447 | 30,561 | links PASS (G7); name check PASS (G1) |
| `design/database/MIGRATION-PLAN.md` | document | 255 | 25,145 | links PASS (G7); name check PASS (G1) |
| `design/database/POSTGRESQL-SCHEMA.md` | document | 729 | 66,124 | links PASS (G7); name check PASS (G1) |
| `design/database/ROLLBACK-PLAN.md` | document | 205 | 15,441 | links PASS (G7); name check PASS (G1) |
| `design/database/VECTOR-SEARCH.md` | document | 301 | 22,080 | links PASS (G7); name check PASS (G1) |
| `design/deployment/DEPLOYMENT-ARCHITECTURE.md` | document | 309 | 21,818 | links PASS (G7); name check PASS (G1); 1 Mermaid block: rendered (B3 closed 2026-12-11) |
| `design/figcraft-uiux-v2/.gitignore` | FigCraft build pipeline (M11 tooling) | 4 | 38 | n/a |
| `design/figcraft-uiux-v2/build.sh` | FigCraft build pipeline (M11 tooling) | 16 | 1,048 | ran in E2-E4 PASS |
| `design/figcraft-uiux-v2/emit.py` | FigCraft build pipeline (M11 tooling) | 206 | 10,409 | ran in E2-E4 PASS |
| `design/figcraft-uiux-v2/extract.mjs` | FigCraft build pipeline (M11 tooling) | 277 | 16,987 | ran in E2-E4 PASS |
| `design/figcraft-uiux-v2/score.json` | validation output | 369 | 6,874 | output of E4 (92 boards, mean 2.83 %) |
| `design/figcraft-uiux-v2/score.py` | FigCraft build pipeline (M11 tooling) | 18 | 1,061 | ran in E2-E4 PASS |
| `design/knowledge/MCP-SERVER.md` | document | 341 | 21,139 | links PASS (G7); name check PASS (G1) |
| `design/knowledge/SECOND-BRAIN-INTEGRATION.md` | document | 231 | 14,916 | links PASS (G7); name check PASS (G1); 2 Mermaid blocks: rendered (B3 closed 2026-12-11) |
| `design/orchestration/EXISTING-AGENT-CAPABILITY-AUDIT.md` | document | 410 | 35,998 | links PASS (G7); name check PASS (G1) |
| `design/orchestration/ORCHESTRATOR-DESIGN.md` | document | 458 | 28,873 | links PASS (G7); name check PASS (G1); 3 Mermaid blocks: rendered (B3 closed 2026-12-11) |
| `design/references/DOCUMENT-TRACEABILITY.md` | document | 266 | 37,483 | links PASS (G7); name check PASS (G1) |
| `design/references/SOURCE-REGISTER.md` | document | 147 | 12,773 | links PASS (G7); name check PASS (G1) |
| `design/security/THREAT-MODEL.md` | document | 399 | 30,080 | links PASS (G7); name check PASS (G1); 1 Mermaid block: rendered (B3 closed 2026-12-11) |
| `design/system-map/AS-IS.md` | document | 393 | 37,819 | links PASS (G7); name check PASS (G1); 3 Mermaid blocks: rendered (B3 closed 2026-12-11) |
| `design/system-map/GAP-ANALYSIS.md` | document | 174 | 22,961 | links PASS (G7); name check PASS (G1) |
| `design/system-map/SYSTEM-MAP-v2.pdf` | PDF, searchable | binary | 669,933 | 79 pages at stage G; 125 pages with all 39 diagrams rendered since `036f573e` (B3 closed 2026-12-11) |
| `design/system-map/TO-BE.md` | document | 391 | 30,747 | links PASS (G7); name check PASS (G1); 2 Mermaid blocks: rendered (B3 closed 2026-12-11) |
| `design/system-map/system-map-v2.html` | System Map v2 source (HTML compiled from design docs) | 4898 | 256,232 | rendered to the PDF (E5) |
| `design/system-map/system-map.mmd` | Mermaid source | 53 | 2,344 | structure check PASS (C1); not rendered itself, a more detailed variant of rendered diagram 35 (B3 closed for the 39 blocks) |
| `design/ui-ux/v2/README.md` | document | 147 | 11,720 | links PASS (G7); name check PASS (G1) |
| `design/ui-ux/v2/UI-UX-v2-boards.pdf` | PDF, searchable | binary | 14,528,863 | 93 pages (G4); board titles found by `pdftotext` (E5) |
| `design/ui-ux/v2/parts/admin.json` | canvas part of one design group | 171 | 4,466 | merged into canvas.json (E1) |
| `design/ui-ux/v2/parts/desktop.json` | canvas part of one design group | 244 | 11,794 | merged into canvas.json (E1) |
| `design/ui-ux/v2/parts/ecosystem.json` | canvas part of one design group | 144 | 3,639 | merged into canvas.json (E1) |
| `design/ui-ux/v2/parts/mobile.json` | canvas part of one design group | 223 | 7,623 | merged into canvas.json (E1) |
| `design/ui-ux/v2/parts/web-infra.json` | canvas part of one design group | 148 | 4,504 | merged into canvas.json (E1) |
| `design/ui-ux/v2/parts/web-orchestrator.json` | canvas part of one design group | 132 | 3,775 | merged into canvas.json (E1) |
| `design/ui-ux/v2/project/V2-Admin-About.dc.html` | UI/UX v2 board (design only) | 20 | 30,941 | canvas merge PASS (E1); FigCraft export 2.11 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Admin-Audit.dc.html` | UI/UX v2 board (design only) | 20 | 43,184 | canvas merge PASS (E1); FigCraft export 2.05 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Admin-Backup.dc.html` | UI/UX v2 board (design only) | 20 | 38,360 | canvas merge PASS (E1); FigCraft export 1.97 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Admin-Connect-Hub.dc.html` | UI/UX v2 board (design only) | 20 | 13,484 | canvas merge PASS (E1); FigCraft export 1.32 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Admin-Denied-Auditor.dc.html` | UI/UX v2 board (design only) | 20 | 43,812 | canvas merge PASS (E1); FigCraft export 0.99 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Admin-First-Run.dc.html` | UI/UX v2 board (design only) | 20 | 15,430 | canvas merge PASS (E1); FigCraft export 1.06 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Admin-Knowledge.dc.html` | UI/UX v2 board (design only) | 20 | 39,205 | canvas merge PASS (E1); FigCraft export 2.19 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Admin-Memory.dc.html` | UI/UX v2 board (design only) | 20 | 37,942 | canvas merge PASS (E1); FigCraft export 2.09 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Admin-Org-Switcher.dc.html` | UI/UX v2 board (design only) | 20 | 29,262 | canvas merge PASS (E1); FigCraft export 0.64 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Admin-Organizations.dc.html` | UI/UX v2 board (design only) | 20 | 33,200 | canvas merge PASS (E1); FigCraft export 2.25 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Admin-Recording-Policy.dc.html` | UI/UX v2 board (design only) | 20 | 42,024 | canvas merge PASS (E1); FigCraft export 2.09 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Admin-Second-Brain.dc.html` | UI/UX v2 board (design only) | 20 | 39,810 | canvas merge PASS (E1); FigCraft export 3.23 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Admin-Security.dc.html` | UI/UX v2 board (design only) | 20 | 36,898 | canvas merge PASS (E1); FigCraft export 2.61 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Admin-Sign-In.dc.html` | UI/UX v2 board (design only) | 20 | 16,781 | canvas merge PASS (E1); FigCraft export 1.17 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Admin-Storage-Retention.dc.html` | UI/UX v2 board (design only) | 20 | 47,322 | canvas merge PASS (E1); FigCraft export 2.37 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Admin-Updates.dc.html` | UI/UX v2 board (design only) | 20 | 36,003 | canvas merge PASS (E1); FigCraft export 1.74 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Admin-User-Detail.dc.html` | UI/UX v2 board (design only) | 20 | 36,015 | canvas merge PASS (E1); FigCraft export 1.63 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Admin-Users-Roles.dc.html` | UI/UX v2 board (design only) | 20 | 37,800 | canvas merge PASS (E1); FigCraft export 2.0 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Android-Activity.dc.html` | UI/UX v2 board (design only) | 22 | 11,951 | canvas merge PASS (E1); FigCraft export 2.48 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Android-Add-Machine.dc.html` | UI/UX v2 board (design only) | 22 | 13,844 | canvas merge PASS (E1); FigCraft export 2.43 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Android-Agents.dc.html` | UI/UX v2 board (design only) | 22 | 12,900 | canvas merge PASS (E1); FigCraft export 2.16 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Android-Machine-Detail.dc.html` | UI/UX v2 board (design only) | 22 | 14,244 | canvas merge PASS (E1); FigCraft export 1.99 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Android-Machines.dc.html` | UI/UX v2 board (design only) | 22 | 20,071 | canvas merge PASS (E1); FigCraft export 1.74 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Android-Settings.dc.html` | UI/UX v2 board (design only) | 22 | 13,462 | canvas merge PASS (E1); FigCraft export 1.38 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Android-Task-Detail.dc.html` | UI/UX v2 board (design only) | 22 | 13,045 | canvas merge PASS (E1); FigCraft export 3.2 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Eco-Activity-To-Memory.dc.html` | UI/UX v2 board (design only) | 44 | 19,510 | canvas merge PASS (E1); FigCraft export 1.47 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Eco-Add-Machine-Once.dc.html` | UI/UX v2 board (design only) | 49 | 17,718 | canvas merge PASS (E1); FigCraft export 0.9 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Eco-Map.dc.html` | UI/UX v2 board (design only) | 78 | 48,503 | canvas merge PASS (E1); FigCraft export 2.02 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Eco-Pair-vs-Enroll.dc.html` | UI/UX v2 board (design only) | 68 | 35,353 | canvas merge PASS (E1); FigCraft export 1.43 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Eco-SSH-Onboarding.dc.html` | UI/UX v2 board (design only) | 57 | 28,273 | canvas merge PASS (E1); FigCraft export 1.33 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Eco-Tenancy.dc.html` | UI/UX v2 board (design only) | 38 | 29,549 | canvas merge PASS (E1); FigCraft export 1.47 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Eco-Workflow-Phone-Watch.dc.html` | UI/UX v2 board (design only) | 59 | 25,133 | canvas merge PASS (E1); FigCraft export 0.99 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Linux-Agent-Status.dc.html` | UI/UX v2 board (design only) | 71 | 12,368 | canvas merge PASS (E1); FigCraft export 3.52 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Linux-Hub-Offline.dc.html` | UI/UX v2 board (design only) | 31 | 33,728 | canvas merge PASS (E1); FigCraft export 1.16 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Linux-Keyring.dc.html` | UI/UX v2 board (design only) | 22 | 28,606 | canvas merge PASS (E1); FigCraft export 0.76 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Linux-Workspace.dc.html` | UI/UX v2 board (design only) | 35 | 37,146 | canvas merge PASS (E1); FigCraft export 1.72 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Mac-Command-Palette.dc.html` | UI/UX v2 board (design only) | 36 | 48,764 | canvas merge PASS (E1); FigCraft export 0.84 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Mac-MenuBar-Approvals.dc.html` | UI/UX v2 board (design only) | 22 | 14,566 | canvas merge PASS (E1); FigCraft export 0.55 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Mac-Onboarding.dc.html` | UI/UX v2 board (design only) | 22 | 18,900 | canvas merge PASS (E1); FigCraft export 0.87 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Mac-Workspace.dc.html` | UI/UX v2 board (design only) | 36 | 36,235 | canvas merge PASS (E1); FigCraft export 1.57 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Orch-Agent-Dashboard.dc.html` | UI/UX v2 board (design only) | 81 | 43,339 | canvas merge PASS (E1); FigCraft export 1.68 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Orch-Approval-Inbox.dc.html` | UI/UX v2 board (design only) | 98 | 31,255 | canvas merge PASS (E1); FigCraft export 1.7 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Orch-Denied-Viewer.dc.html` | UI/UX v2 board (design only) | 80 | 24,258 | canvas merge PASS (E1); FigCraft export 0.93 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Orch-Empty-No-Providers.dc.html` | UI/UX v2 board (design only) | 75 | 21,789 | canvas merge PASS (E1); FigCraft export 1.27 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Orch-Failures.dc.html` | UI/UX v2 board (design only) | 90 | 30,298 | canvas merge PASS (E1); FigCraft export 1.68 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Orch-History-Templates.dc.html` | UI/UX v2 board (design only) | 81 | 49,569 | canvas merge PASS (E1); FigCraft export 1.7 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Orch-Prompt-History.dc.html` | UI/UX v2 board (design only) | 83 | 30,044 | canvas merge PASS (E1); FigCraft export 1.97 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Orch-Providers.dc.html` | UI/UX v2 board (design only) | 68 | 80,416 | canvas merge PASS (E1); FigCraft export 1.64 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Orch-Task-Detail.dc.html` | UI/UX v2 board (design only) | 92 | 37,899 | canvas merge PASS (E1); FigCraft export 2.73 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Orch-Task-Queue.dc.html` | UI/UX v2 board (design only) | 71 | 44,452 | canvas merge PASS (E1); FigCraft export 1.8 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Orch-Usage.dc.html` | UI/UX v2 board (design only) | 80 | 31,630 | canvas merge PASS (E1); FigCraft export 1.42 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Orch-Workflow-Builder.dc.html` | UI/UX v2 board (design only) | 98 | 41,986 | canvas merge PASS (E1); FigCraft export 1.62 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Orch-Workflow-Run.dc.html` | UI/UX v2 board (design only) | 85 | 40,178 | canvas merge PASS (E1); FigCraft export 1.73 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-State-Design-System.dc.html` | UI/UX v2 board (design only) | 30 | 55,300 | canvas merge PASS (E1); FigCraft export 1.34 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-State-Errors-Denied.dc.html` | UI/UX v2 board (design only) | 30 | 21,584 | canvas merge PASS (E1); FigCraft export 1.22 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-State-Expired-Revoked.dc.html` | UI/UX v2 board (design only) | 30 | 23,729 | canvas merge PASS (E1); FigCraft export 1.37 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-State-Loading-Empty-Offline.dc.html` | UI/UX v2 board (design only) | 30 | 27,165 | canvas merge PASS (E1); FigCraft export 1.16 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-State-Recording.dc.html` | UI/UX v2 board (design only) | 30 | 25,647 | canvas merge PASS (E1); FigCraft export 1.09 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-State-Sync-Conflict.dc.html` | UI/UX v2 board (design only) | 29 | 31,420 | canvas merge PASS (E1); FigCraft export 0.92 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-State-Upgrade-Recovery.dc.html` | UI/UX v2 board (design only) | 30 | 30,371 | canvas merge PASS (E1); FigCraft export 1.21 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Tablet-Approvals.dc.html` | UI/UX v2 board (design only) | 22 | 17,777 | canvas merge PASS (E1); FigCraft export 1.87 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Tablet-DAG-Run.dc.html` | UI/UX v2 board (design only) | 22 | 22,548 | canvas merge PASS (E1); FigCraft export 1.21 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Tablet-NAS.dc.html` | UI/UX v2 board (design only) | 22 | 22,368 | canvas merge PASS (E1); FigCraft export 1.36 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Tablet-Workspace.dc.html` | UI/UX v2 board (design only) | 22 | 25,676 | canvas merge PASS (E1); FigCraft export 2.87 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Wear-Agent-Tile.dc.html` | UI/UX v2 board (design only) | 22 | 3,728 | canvas merge PASS (E1); FigCraft export 22.59 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Wear-Approval.dc.html` | UI/UX v2 board (design only) | 22 | 3,677 | canvas merge PASS (E1); FigCraft export 23.65 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Wear-Needs-You.dc.html` | UI/UX v2 board (design only) | 22 | 3,380 | canvas merge PASS (E1); FigCraft export 22.82 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Wear-Offline.dc.html` | UI/UX v2 board (design only) | 22 | 2,744 | canvas merge PASS (E1); FigCraft export 22.58 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Wear-Usage.dc.html` | UI/UX v2 board (design only) | 22 | 3,647 | canvas merge PASS (E1); FigCraft export 23.67 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Web-Activity-Timeline.dc.html` | UI/UX v2 board (design only) | 20 | 44,752 | canvas merge PASS (E1); FigCraft export 1.72 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Web-Add-Machine.dc.html` | UI/UX v2 board (design only) | 20 | 32,714 | canvas merge PASS (E1); FigCraft export 1.65 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Web-Command-History.dc.html` | UI/UX v2 board (design only) | 20 | 40,015 | canvas merge PASS (E1); FigCraft export 2.69 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Web-Enroll-Machine.dc.html` | UI/UX v2 board (design only) | 20 | 29,986 | canvas merge PASS (E1); FigCraft export 1.7 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Web-File-Manager.dc.html` | UI/UX v2 board (design only) | 20 | 34,019 | canvas merge PASS (E1); FigCraft export 1.03 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Web-Import-SSH-Key.dc.html` | UI/UX v2 board (design only) | 30 | 29,464 | canvas merge PASS (E1); FigCraft export 1.86 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Web-Infra-Health.dc.html` | UI/UX v2 board (design only) | 20 | 48,540 | canvas merge PASS (E1); FigCraft export 1.27 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Web-Infra-States.dc.html` | UI/UX v2 board (design only) | 20 | 24,131 | canvas merge PASS (E1); FigCraft export 1.47 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Web-Machine-Detail.dc.html` | UI/UX v2 board (design only) | 20 | 35,959 | canvas merge PASS (E1); FigCraft export 1.35 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Web-Machine-Registry.dc.html` | UI/UX v2 board (design only) | 20 | 52,634 | canvas merge PASS (E1); FigCraft export 1.27 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Web-NAS-Dashboard.dc.html` | UI/UX v2 board (design only) | 20 | 33,505 | canvas merge PASS (E1); FigCraft export 1.3 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Web-SSH-Vault.dc.html` | UI/UX v2 board (design only) | 20 | 36,091 | canvas merge PASS (E1); FigCraft export 1.31 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Web-Terminal-Replay.dc.html` | UI/UX v2 board (design only) | 20 | 28,083 | canvas merge PASS (E1); FigCraft export 2.31 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Win-Add-Machine-Import-Key.dc.html` | UI/UX v2 board (design only) | 45 | 56,301 | canvas merge PASS (E1); FigCraft export 1.34 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Win-Orchestrator-Panel.dc.html` | UI/UX v2 board (design only) | 28 | 44,992 | canvas merge PASS (E1); FigCraft export 1.49 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Win-Org-Switcher.dc.html` | UI/UX v2 board (design only) | 35 | 32,835 | canvas merge PASS (E1); FigCraft export 0.79 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Win-Settings-Ecosystem.dc.html` | UI/UX v2 board (design only) | 45 | 67,704 | canvas merge PASS (E1); FigCraft export 1.12 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Win-Settings-Updates.dc.html` | UI/UX v2 board (design only) | 45 | 60,551 | canvas merge PASS (E1); FigCraft export 0.78 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-Win-Workspace.dc.html` | UI/UX v2 board (design only) | 45 | 39,159 | canvas merge PASS (E1); FigCraft export 1.95 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-iOS-Agents.dc.html` | UI/UX v2 board (design only) | 22 | 11,337 | canvas merge PASS (E1); FigCraft export 2.09 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-iOS-Machines.dc.html` | UI/UX v2 board (design only) | 22 | 22,898 | canvas merge PASS (E1); FigCraft export 1.39 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-iOS-Settings.dc.html` | UI/UX v2 board (design only) | 22 | 12,760 | canvas merge PASS (E1); FigCraft export 2.21 % pixels off (E4) |
| `design/ui-ux/v2/project/V2-iOS-Terminal.dc.html` | UI/UX v2 board (design only) | 22 | 7,615 | canvas merge PASS (E1); FigCraft export 4.09 % pixels off (E4) |
| `design/ui-ux/v2/project/canvas.json` | canvas layout (12 pages, 92 boards, 29 notes) | 1128 | 37,460 | canvas merge PASS (E1) |
| `design/upstream/HERDR-CORE-COMPARISON.md` | document | 214 | 20,876 | links PASS (G7); name check PASS (G1) |
| `design/upstream/HERDR-DESKTOP-COMPARISON.md` | document | 136 | 11,851 | links PASS (G7); name check PASS (G1) |
| `design/upstream/UPSTREAM-COMPATIBILITY-MATRIX.md` | document | 99 | 8,463 | links PASS (G7); name check PASS (G1) |
| `design/upstream/UPSTREAM-INTEGRATION-PLAN.md` | document | 281 | 19,158 | links PASS (G7); name check PASS (G1) |
| `design/upstream/UPSTREAM-SECURITY-REVIEW.md` | document | 116 | 14,143 | links PASS (G7); name check PASS (G1) |
| `docs/milestones/M11/BUILD-ACTIVITY-LOG.md` | document | 49 | 10,529 | links PASS (G7); name check PASS (G1) |
| `docs/milestones/M11/GITHUB-PLAN.md` | document | 555 | 38,661 | links PASS (G7); name check PASS (G1) |
| `docs/milestones/M11/MILESTONE-11-BLOCKERS.md` | document | 71 | 9,867 | links PASS (G7); name check PASS (G1) |
| `docs/milestones/M11/MILESTONE-11-PLAN.md` | document | 64 | 5,865 | links PASS (G7); name check PASS (G1) |
| `docs/milestones/M11/evidence/stageF-core/CORE-0.1.23-VERIFICATION.md` | evidence record | 374 | 31,144 | links PASS (G7); name check PASS (G1) |
| `docs/milestones/M11/evidence/stageF-postgres/POSTGRES-PROTOTYPE-RESULTS.md` | evidence record | 458 | 34,510 | links PASS (G7); name check PASS (G1) |
| `docs/milestones/M11/evidence/stageF-postgres/scripts/c07-concurrent.sh` | prototype script | 8 | 715 | executed in stage F; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/scripts/c11-c12-run.sh` | prototype script | 24 | 2,955 | executed in stage F; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/scripts/c14-backup-restore.sh` | prototype script | 19 | 1,337 | executed in stage F; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/scripts/c15_rollback.py` | prototype script | 72 | 5,804 | executed in stage F; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/scripts/gen_sqlite.py` | prototype script | 221 | 15,085 | executed in stage F; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/scripts/make-target.sh` | prototype script | 7 | 419 | executed in stage F; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/scripts/migrate.py` | prototype script | 437 | 35,332 | executed in stage F; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/scripts/pg.sh` | prototype script | 6 | 359 | executed in stage F; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/scripts/start.sh` | prototype script | 31 | 1,781 | executed in stage F; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/00-cluster-roles.sql` | prototype SQL | 13 | 1,022 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/01-database.sql` | prototype SQL | 24 | 1,827 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/02-schema.sql` | prototype SQL | 229 | 22,574 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/03-rls-grants.sql` | prototype SQL | 68 | 6,061 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/04-assert-catalog.sql` | prototype SQL | 25 | 1,863 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/10-fixtures-tenants.sql` | prototype SQL | 96 | 10,536 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/11-hnsw-index.sql` | prototype SQL | 8 | 498 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/13-import-functions.sql` | prototype SQL | 45 | 3,050 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/13-migrate-map.sql` | prototype SQL | 140 | 15,006 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/20-proto-helpers.sql` | prototype SQL | 37 | 3,168 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/c04-integrity.sql` | prototype SQL | 48 | 9,554 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/c05-tenant-isolation.sql` | prototype SQL | 62 | 6,856 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/c06-jsonb-gin.sql` | prototype SQL | 22 | 2,278 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/c06b-rls-leakproof.sql` | prototype SQL | 24 | 2,639 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/c07-dedup-setup.sql` | prototype SQL | 34 | 3,256 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/c07-dedup.sql` | prototype SQL | 25 | 2,586 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/c08-time.sql` | prototype SQL | 33 | 3,808 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/c09-fts.sql` | prototype SQL | 15 | 1,992 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/c10-vector.sql` | prototype SQL | 49 | 4,898 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/c11-c12-setup.sql` | prototype SQL | 40 | 3,018 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/c11-outbox.sql` | prototype SQL | 39 | 3,958 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/c12-fencing.sql` | prototype SQL | 16 | 1,693 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/evidence/stageF-postgres/sql/c14-fingerprint.sql` | prototype SQL | 19 | 2,510 | executed in the throwaway container; checks P1-P15 PASS |
| `docs/milestones/M11/github-issue-manifest.json` | GitHub plan manifest (not applied) | 3702 | 272,180 | JSON parse PASS (G6); duplicate and dependency check PASS (G-3) |
| `scripts/name-check.allow.json` | name-check allow-list (modified, +72 lines) (modified) | 337 | 13,403 | used by name check PASS (G1) |

## 4. Stage G files (not yet committed)

| Path | Kind | Lines | Bytes | Validation |
|---|---|---|---|---|
| `docs/milestones/M11/MILESTONE-11-PLAN.md` | plan (updated: status, stage table E-G) | 64 | 5,865 | links PASS (post-write) |
| `docs/milestones/M11/MILESTONE-11-BLOCKERS.md` | blockers (updated: status line in the header; line numbers unchanged) | 71 | 9,867 | links PASS (post-write) |
| `docs/milestones/M11/MILESTONE-11-AUDIT-REPORT.md` | report (new) | 113 | 10,044 | links PASS; old-name pattern 0 |
| `docs/milestones/M11/MILESTONE-11-IMPLEMENTATION-REPORT.md` | report (new) | 110 | 8,949 | links PASS; old-name pattern 0 |
| `docs/milestones/M11/MILESTONE-11-TEST-REPORT.md` | report (new) | 198 | 16,546 | links PASS; old-name pattern 0 |
| `docs/milestones/M11/MILESTONE-11-SECURITY-REPORT.md` | report (new) | 103 | 10,355 | links PASS; old-name pattern 0 |
| `docs/milestones/M11/MILESTONE-11-UPSTREAM-REPORT.md` | report (new) | 129 | 8,743 | links PASS; old-name pattern 0 |
| `docs/milestones/M11/MILESTONE-11-ARTIFACT-REGISTER.md` | register (new; this file, size at generation) | 279 | 36,244 | links PASS; old-name pattern 0 |
| `docs/milestones/M11/MILESTONE-11-ACCEPTANCE.md` | report (new) | 76 | 14,073 | links PASS; old-name pattern 0 |
| `docs/milestones/M11/MILESTONE-11-HANDOVER.md` | report (new) | 185 | 12,752 | links PASS; old-name pattern 0 |

## 5. Artifacts kept outside the repository

| What | Where | Why |
|---|---|---|
| The eight reference PDFs | outside the repository (SOURCE-REGISTER.md section 1) | not tracked in git |
| Master prompt | outside the repository | OD-5 |
| Stage B upstream raw answers, stage F downloads, extracted archives, source tarball, generated SQLite fixtures and prototype outputs, `gh` raw answers of stage G | the M11 scratchpad folder | scratch; may be cleared; the evidence files record hashes and commands so they can be reproduced |
| herdr-core archives | not copied into the repository | CORE-0.1.23-VERIFICATION.md:13-15 |

## 6. Final validation (2026-12-11)

Files added or changed by the nine final-validation commits (`git diff --name-status abfbe691..HEAD`
at `87eb49b4`: 189 files, 127 added, 62 changed), plus this report set (section 6.3). Lines are
`wc -l` for text files; bytes are the working-tree size on 2026-12-11T00:10Z UTC (for files this
report set edited, the size after the edit). Validation ids V1-V12 are the checks of
[MILESTONE-11-TEST-REPORT.md](MILESTONE-11-TEST-REPORT.md) section "Final validation (2026-12-11)",
F.1; "cited" means the check was executed by a final-validation agent and recorded in the named
evidence (TEST-REPORT F.2), not re-run here. **Nothing here is product code or a built feature.**

### 6.1 Summary

| Kind | Added | Changed | Validation |
|---|---|---|---|
| Design documents (`design/**/*.md`) | 3 (`ROLLBACK-SECURITY.md`, `BOARD-CORRECTIONS.md`, `system-map/build/README.md`) | 19 (including `design/ui-ux/v2/README.md`) | links and name check (V11, V12) |
| UI/UX v2 boards | 0 | 30 | regenerated, render check clean, FigCraft rebuild 92 of 92 (cited) |
| FigCraft file and pipeline | 0 | 4 (`.figcraft`, `emit.py`, `score.py`, `score.json`) | info 24,385 nodes (V7), sha256 (V8), round trips and GUI test (cited) |
| PDFs and System Map HTML | 0 | 3 | 125 and 93 pages (V3); rendered diagrams (V4-V6) |
| System Map build | 5 scripts | 0 | ran in the B3 build (cited) |
| OpenAPI contract | 0 | 1 | YAML parse (V9) |
| Milestone documents | 3 (`GITHUB-DRY-RUN.md`, `M12-SCOPE.md`, `OWNER-DECISIONS-PENDING.md`) | 3 (`GITHUB-PLAN.md`, `MILESTONE-11-BLOCKERS.md`, `github-issue-manifest.json`) | links, name check, JSON parse (V9) |
| Evidence: Mermaid, FigCraft, PostgreSQL, regression, storage | 98 | 1 (`CORE-0.1.23-VERIFICATION.md`, appended) | records of executed checks (cited) |
| Staging package | 16 | 0 | never run; scripts `bash -n` only |
| Scripts | 2 (`m11-export.sh`, `m11-github-dry-run.py`) | 1 (`name-check.allow.json`) | dry run ran (cited); export not run yet |
| **Total** | **127** | **62** | 189 files |

### 6.2 Every file of the final-validation commits

| Path | Change | Kind | Lines | Bytes | Validation |
|---|---|---|---|---|---|
| `design/OpTermix-Master-v2.figcraft` | changed | FigCraft document (rebuilt) | binary | 1,501,251 | info 24,385 nodes (V7); sha256 1dfa57b9… (V8); round trips and GUI test PASS |
| `design/ROADMAP-v2.md` | changed | document | 927 | 73,403 | links (V12) and name check (V11) |
| `design/api-contracts/API-OVERVIEW.md` | changed | document | 378 | 31,321 | links (V12) and name check (V11) |
| `design/api-contracts/WEBSOCKET-CONTRACTS.md` | changed | document | 315 | 25,392 | links (V12) and name check (V11) |
| `design/api-contracts/openapi.yaml` | changed | OpenAPI contract | 8092 | 329,557 | YAML parse PASS (V9) |
| `design/architecture/DATA-PLANE.md` | changed | document | 270 | 19,407 | links (V12) and name check (V11) |
| `design/architecture/EXECUTION-PLANE.md` | changed | document | 293 | 23,231 | links (V12) and name check (V11) |
| `design/architecture/ORCHESTRATION-PLANE.md` | changed | document | 301 | 22,067 | links (V12) and name check (V11) |
| `design/database/ER-DIAGRAM.md` | changed | document | 536 | 20,536 | links (V12) and name check (V11) |
| `design/database/EVENT-SCHEMA.md` | changed | document | 507 | 36,479 | links (V12) and name check (V11) |
| `design/database/MIGRATION-PLAN.md` | changed | document | 275 | 26,886 | links (V12) and name check (V11) |
| `design/database/POSTGRESQL-SCHEMA.md` | changed | document | 1155 | 101,717 | links (V12) and name check (V11) |
| `design/database/ROLLBACK-PLAN.md` | changed | document | 214 | 16,387 | links (V12) and name check (V11) |
| `design/database/ROLLBACK-SECURITY.md` | added | document | 178 | 15,521 | links (V12) and name check (V11) |
| `design/database/VECTOR-SEARCH.md` | changed | document | 316 | 23,654 | links (V12) and name check (V11) |
| `design/figcraft-uiux-v2/emit.py` | changed | FigCraft pipeline | 294 | 14,289 | ran in the rebuild 2026-12-10T22:45Z (mean 1.73 %) |
| `design/figcraft-uiux-v2/score.json` | changed | FigCraft pipeline | 369 | 6,869 | ran in the rebuild 2026-12-10T22:45Z (mean 1.73 %) |
| `design/figcraft-uiux-v2/score.py` | changed | FigCraft pipeline | 22 | 1,379 | ran in the rebuild 2026-12-10T22:45Z (mean 1.73 %) |
| `design/orchestration/BOARD-CORRECTIONS.md` | added | document | 185 | 23,195 | links (V12) and name check (V11) |
| `design/orchestration/ORCHESTRATOR-DESIGN.md` | changed | document | 904 | 70,873 | links (V12) and name check (V11) |
| `design/security/THREAT-MODEL.md` | changed | document | 419 | 35,432 | links (V12) and name check (V11) |
| `design/system-map/SYSTEM-MAP-v2.pdf` | changed | PDF, rendered diagrams | binary | 3,354,821 | 125 pages (V3); 39 diagrams, no Mermaid source text (V4, V5) |
| `design/system-map/TO-BE.md` | changed | document | 396 | 30,859 | links (V12) and name check (V11) |
| `design/system-map/build/README.md` | added | System Map build script (M11 tooling) | 36 | 2,765 | ran in the B3 build: 39 of 39 rendered (build/README.md) |
| `design/system-map/build/build.sh` | added | System Map build script (M11 tooling) | 22 | 1,642 | ran in the B3 build: 39 of 39 rendered (build/README.md) |
| `design/system-map/build/build_sysmap.py` | added | System Map build script (M11 tooling) | 65 | 5,816 | ran in the B3 build: 39 of 39 rendered (build/README.md) |
| `design/system-map/build/extract.py` | added | System Map build script (M11 tooling) | 16 | 873 | ran in the B3 build: 39 of 39 rendered (build/README.md) |
| `design/system-map/build/render.mjs` | added | System Map build script (M11 tooling) | 33 | 3,531 | ran in the B3 build: 39 of 39 rendered (build/README.md) |
| `design/system-map/build/topdf.mjs` | added | System Map build script (M11 tooling) | 9 | 946 | ran in the B3 build: 39 of 39 rendered (build/README.md) |
| `design/system-map/system-map-v2.html` | changed | System Map v2 source (generated) | 4936 | 2,613,327 | built by build_sysmap.py; printed to the PDF |
| `design/ui-ux/v2/README.md` | changed | document | 192 | 15,193 | links (V12) and name check (V11) |
| `design/ui-ux/v2/UI-UX-v2-boards.pdf` | changed | PDF, boards (rebuilt) | binary | 15,049,166 | 93 pages (V3) |
| `design/ui-ux/v2/project/V2-Android-Agents.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 22 | 12,912 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Android-Task-Detail.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 22 | 13,195 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Eco-Workflow-Phone-Watch.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 62 | 29,490 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Linux-Workspace.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 35 | 37,024 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Mac-Command-Palette.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 36 | 48,642 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Mac-MenuBar-Approvals.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 22 | 14,792 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Mac-Workspace.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 36 | 36,113 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Orch-Agent-Dashboard.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 81 | 43,738 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Orch-Approval-Inbox.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 106 | 34,868 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Orch-Failures.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 90 | 30,468 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Orch-History-Templates.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 90 | 56,726 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Orch-Providers.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 71 | 87,538 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Orch-Task-Detail.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 95 | 40,455 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Orch-Task-Queue.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 71 | 44,761 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Orch-Usage.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 81 | 32,305 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Orch-Workflow-Builder.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 108 | 61,377 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Orch-Workflow-Run.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 92 | 52,929 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Tablet-Approvals.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 22 | 20,334 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Tablet-DAG-Run.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 22 | 24,790 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Tablet-Workspace.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 22 | 25,709 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Wear-Agent-Tile.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 22 | 3,728 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Wear-Approval.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 22 | 4,092 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Wear-Needs-You.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 22 | 3,383 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Wear-Offline.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 22 | 2,743 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Wear-Usage.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 22 | 3,848 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Win-Add-Machine-Import-Key.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 45 | 56,179 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Win-Orchestrator-Panel.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 28 | 44,866 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Win-Settings-Ecosystem.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 45 | 67,582 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Win-Settings-Updates.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 45 | 60,429 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/ui-ux/v2/project/V2-Win-Workspace.dc.html` | changed | UI/UX v2 board (regenerated, design only) | 45 | 39,037 | render check clean; FigCraft rebuild 92 of 92 (FIGCRAFT-VALIDATION.md sections 2-4) |
| `design/upstream/HERDR-CORE-COMPARISON.md` | changed | document | 254 | 24,139 | links (V12) and name check (V11) |
| `design/upstream/UPSTREAM-INTEGRATION-PLAN.md` | changed | document | 308 | 21,606 | links (V12) and name check (V11) |
| `design/upstream/UPSTREAM-SECURITY-REVIEW.md` | changed | document | 129 | 16,452 | links (V12) and name check (V11) |
| `docs/milestones/M11/GITHUB-DRY-RUN.md` | added | document | 696 | 56,755 | links (V12) and name check (V11) |
| `docs/milestones/M11/GITHUB-PLAN.md` | changed | document | 576 | 41,119 | links (V12) and name check (V11) |
| `docs/milestones/M11/M12-SCOPE.md` | added | document | 404 | 34,593 | links (V12) and name check (V11) |
| `docs/milestones/M11/MILESTONE-11-BLOCKERS.md` | changed | document | 152 | 21,241 | links (V12) and name check (V11) |
| `docs/milestones/M11/OWNER-DECISIONS-PENDING.md` | added | document | 374 | 48,784 | links (V12) and name check (V11) |
| `docs/milestones/M11/evidence/final-figcraft/FIGCRAFT-VALIDATION.md` | added | validation record | 275 | 27,707 | record of executed checks (cited, TEST-REPORT F.2) |
| `docs/milestones/M11/evidence/final-figcraft/WEAR-SAFE-AREA.md` | added | validation record | 81 | 5,878 | record of executed checks (cited, TEST-REPORT F.2) |
| `docs/milestones/M11/evidence/final-figcraft/board-workflow-builder-after.png` | added | screenshot (PNG) | binary | 120,648 | evidence image of FIGCRAFT-VALIDATION.md |
| `docs/milestones/M11/evidence/final-figcraft/board-workflow-phone-watch-after.png` | added | screenshot (PNG) | binary | 86,220 | evidence image of FIGCRAFT-VALIDATION.md |
| `docs/milestones/M11/evidence/final-figcraft/gui-01-opened-xvfb.png` | added | screenshot (PNG) | binary | 38,301 | evidence image of FIGCRAFT-VALIDATION.md |
| `docs/milestones/M11/evidence/final-figcraft/gui-03-after-edit-xvfb.png` | added | screenshot (PNG) | binary | 45,694 | evidence image of FIGCRAFT-VALIDATION.md |
| `docs/milestones/M11/evidence/final-figcraft/score-diff-ios-terminal.png` | added | screenshot (PNG) | binary | 97,931 | evidence image of FIGCRAFT-VALIDATION.md |
| `docs/milestones/M11/evidence/final-figcraft/wear-safe-area-before-after.png` | added | screenshot (PNG) | binary | 112,662 | evidence image of FIGCRAFT-VALIDATION.md |
| `docs/milestones/M11/evidence/final-mermaid/diagram-index.json` | added | render record (JSON) | 274 | 5,443 | output of render.mjs; JSON parse PASS (V9); 39 ok, 0 issues (V6) |
| `docs/milestones/M11/evidence/final-mermaid/render-result.json` | added | render record (JSON) | 473 | 8,682 | output of render.mjs; JSON parse PASS (V9); 39 ok, 0 issues (V6) |
| `docs/milestones/M11/evidence/final-postgres/RESULTS.md` | added | results record | 370 | 30,207 | F1-F5 and rollback results (cited, TEST-REPORT F.2) |
| `docs/milestones/M11/evidence/final-postgres/scripts/check_rollback_target.py` | added | prototype script | 70 | 5,639 | executed through scripts/heavy.sh (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/scripts/inject_legacy_ids.py` | added | prototype script | 83 | 6,141 | executed through scripts/heavy.sh (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/scripts/make-db.sh` | added | prototype script | 17 | 1,026 | executed through scripts/heavy.sh (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/scripts/migrate.py` | added | prototype script | 495 | 41,687 | executed through scripts/heavy.sh (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/scripts/pg.sh` | added | prototype script | 6 | 368 | executed through scripts/heavy.sh (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/scripts/rollback_secure.py` | added | prototype script | 277 | 19,143 | executed through scripts/heavy.sh (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/scripts/run-f4-rollback.sh` | added | prototype script | 12 | 938 | executed through scripts/heavy.sh (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/scripts/run-fixture-suite.sh` | added | prototype script | 15 | 1,191 | executed through scripts/heavy.sh (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/scripts/run-perf.sh` | added | prototype script | 16 | 1,193 | executed through scripts/heavy.sh (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/scripts/run-sql.sh` | added | prototype script | 7 | 371 | executed through scripts/heavy.sh (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/scripts/start.sh` | added | prototype script | 35 | 2,297 | executed through scripts/heavy.sh (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/scripts/t-f3-concurrent.sh` | added | prototype script | 56 | 4,617 | executed through scripts/heavy.sh (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/scripts/t-rollback.sh` | added | prototype script | 44 | 4,105 | executed through scripts/heavy.sh (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/sql/00-cluster-roles.sql` | added | prototype SQL | 15 | 1,319 | executed in the throwaway container; final runs PASS (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/sql/01-database.sql` | added | prototype SQL | 65 | 4,494 | executed in the throwaway container; final runs PASS (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/sql/02-schema.sql` | added | prototype SQL | 329 | 32,220 | executed in the throwaway container; final runs PASS (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/sql/03-rls-grants.sql` | added | prototype SQL | 222 | 19,573 | executed in the throwaway container; final runs PASS (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/sql/04-assert-catalog.sql` | added | prototype SQL | 42 | 4,903 | executed in the throwaway container; final runs PASS (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/sql/05-audit-partitions.sql` | added | prototype SQL | 9 | 622 | executed in the throwaway container; final runs PASS (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/sql/06-ingest.sql` | added | prototype SQL | 42 | 3,566 | executed in the throwaway container; final runs PASS (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/sql/10-fixtures.sql` | added | prototype SQL | 99 | 11,607 | executed in the throwaway container; final runs PASS (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/sql/13-import-functions.sql` | added | prototype SQL | 33 | 2,932 | executed in the throwaway container; final runs PASS (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/sql/13-migrate-map.sql` | added | prototype SQL | 144 | 15,451 | executed in the throwaway container; final runs PASS (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/sql/20-helpers.sql` | added | prototype SQL | 45 | 3,499 | executed in the throwaway container; final runs PASS (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/sql/30-perf-generate.sql` | added | prototype SQL | 92 | 9,441 | executed in the throwaway container; final runs PASS (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/sql/31-perf-search.sql` | added | prototype SQL | 83 | 6,968 | executed in the throwaway container; final runs PASS (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/sql/32-perf-indexes.sql` | added | prototype SQL | 27 | 2,274 | executed in the throwaway container; final runs PASS (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/sql/t-f1-composite-keys.sql` | added | prototype SQL | 102 | 14,437 | executed in the throwaway container; final runs PASS (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/sql/t-f2-perf.sql` | added | prototype SQL | 170 | 16,400 | executed in the throwaway container; final runs PASS (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/sql/t-f3-dedup.sql` | added | prototype SQL | 49 | 4,489 | executed in the throwaway container; final runs PASS (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/sql/t-f5-instance-admin.sql` | added | prototype SQL | 124 | 14,496 | executed in the throwaway container; final runs PASS (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-postgres/sql/t-rollback-post-t0.sql` | added | prototype SQL | 56 | 6,387 | executed in the throwaway container; final runs PASS (RESULTS.md section 10) |
| `docs/milestones/M11/evidence/final-regression/REGRESSION-RESULTS.md` | added | results record | 332 | 37,135 | regression results and CI plan (cited, TEST-REPORT F.2) |
| `docs/milestones/M11/evidence/final-regression/SECURITY-SUITES-CI-PLAN.md` | added | results record | 163 | 13,035 | regression results and CI plan (cited, TEST-REPORT F.2) |
| `docs/milestones/M11/evidence/final-regression/logs/AN1-android-unit.log` | added | trimmed test log | 3 | 362 | log of run AN1 (REGRESSION-RESULTS.md section 3); see PRE-PUSH-REVIEW P-1, P-5 |
| `docs/milestones/M11/evidence/final-regression/logs/AN1b-android-unit-rerun.log` | added | trimmed test log | 3 | 384 | log of run AN1b (REGRESSION-RESULTS.md section 3); see PRE-PUSH-REVIEW P-1, P-5 |
| `docs/milestones/M11/evidence/final-regression/logs/B1-bun-script-tests.log` | added | trimmed test log | 7 | 814 | log of run B1 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/BR1-m09-sandbox-isolation.log` | added | trimmed test log | 2 | 378 | log of run BR1 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/BR1b-m09-sandbox-isolation.log` | added | trimmed test log | 9 | 1,266 | log of run BR1b (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/BR2-m09-home-move.log` | added | trimmed test log | 2 | 382 | log of run BR2 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/BR2b-m09-home-move.log` | added | trimmed test log | 13 | 2,107 | log of run BR2b (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/C1-connector-tests.log` | added | trimmed test log | 117 | 6,798 | log of run C1 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/C1b-connector-files-rerun.log` | added | trimmed test log | 14 | 939 | log of run C1b (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/C2-connector-build-debug.log` | added | trimmed test log | 2 | 177 | log of run C2 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/CH-connector-harness.log` | added | trimmed test log | 39 | 5,753 | log of run CH (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/CP-connector-gateway-pairing.log` | added | trimmed test log | 21 | 3,388 | log of run CP (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/D1-desktop-headless.log` | added | trimmed test log | 2 | 165 | log of run D1 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/D1b-desktop-headless.log` | added | trimmed test log | 122 | 7,345 | log of run D1b (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/D2-herdr-shell-crate.log` | added | trimmed test log | 47 | 3,661 | log of run D2 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/E2E-ci-e2e-mjs.log` | added | trimmed test log | 56 | 3,594 | log of run E2E (REGRESSION-RESULTS.md section 3); see PRE-PUSH-REVIEW P-1, P-5 |
| `docs/milestones/M11/evidence/final-regression/logs/G1-gateway-unit.log` | added | trimmed test log | 26 | 1,974 | log of run G1 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/G2-gateway-build-debug.log` | added | trimmed test log | 3 | 214 | log of run G2 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/M1-optermix-migrate.log` | added | trimmed test log | 19 | 884 | log of run M1 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/M1b-optermix-migrate-rerun.log` | added | trimmed test log | 6 | 461 | log of run M1b (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/N1-cutproxy-test.log` | added | trimmed test log | 19 | 1,048 | log of run N1 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/NC1-name-check-tests.log` | added | trimmed test log | 24 | 1,226 | log of run NC1 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/NC2-name-check.log` | added | trimmed test log | 3 | 250 | log of run NC2 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/P1-protocol-default.log` | added | trimmed test log | 21 | 1,281 | log of run P1 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/P2-protocol-all-features.log` | added | trimmed test log | 22 | 1,459 | log of run P2 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/P3-protocol-hc-core-sandbox.log` | added | trimmed test log | 4 | 287 | log of run P3 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/PY1-test-distribution.log` | added | trimmed test log | 4 | 233 | log of run PY1 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/PY2-test-bench.log` | added | trimmed test log | 4 | 222 | log of run PY2 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/SB0-sandbox-selftest.log` | added | trimmed test log | 29 | 1,617 | log of run SB0 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/SEC-lifetime-e2e.log` | added | trimmed test log | 13 | 861 | log of run SEC (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/SEC-m08-connector.log` | added | trimmed test log | 57 | 7,839 | log of run SEC (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/SEC-m08-files.log` | added | trimmed test log | 43 | 8,100 | log of run SEC (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/SEC-m08-machines.log` | added | trimmed test log | 43 | 8,660 | log of run SEC (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/SEC-m08-migrate.log` | added | trimmed test log | 17 | 2,084 | log of run SEC (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/SEC-m08-pairing.log` | added | trimmed test log | 75 | 9,999 | log of run SEC (REGRESSION-RESULTS.md section 3); see PRE-PUSH-REVIEW P-1, P-5 |
| `docs/milestones/M11/evidence/final-regression/logs/SEC-m08-security.log` | added | trimmed test log | 40 | 8,296 | log of run SEC (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/SEC-m08-sync.log` | added | trimmed test log | 50 | 7,489 | log of run SEC (REGRESSION-RESULTS.md section 3); see PRE-PUSH-REVIEW P-1, P-5 |
| `docs/milestones/M11/evidence/final-regression/logs/SEC-m10-migrate.log` | added | trimmed test log | 11 | 1,678 | log of run SEC (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/SEC-m10-mobile.log` | added | trimmed test log | 31 | 5,900 | log of run SEC (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/W1-web-unit.log` | added | trimmed test log | 5 | 291 | log of run W1 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/W2-web-build.log` | added | trimmed test log | 2 | 139 | log of run W2 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/W3-web-e2e-chrome.log` | added | trimmed test log | 5 | 230 | log of run W3 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/W4-web-e2e-firefox.log` | added | trimmed test log | 5 | 233 | log of run W4 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/logs/W5-web-e2e-webkit.log` | added | trimmed test log | 5 | 230 | log of run W5 (REGRESSION-RESULTS.md section 3) |
| `docs/milestones/M11/evidence/final-regression/scripts/desktop.sh` | added | wrapper copy (placeholders) | 23 | 1,504 | copy of the wrapper used in the run; not run from the repository |
| `docs/milestones/M11/evidence/final-regression/scripts/e2e-ci.sh` | added | wrapper copy (placeholders) | 7 | 471 | copy of the wrapper used in the run; not run from the repository |
| `docs/milestones/M11/evidence/final-regression/scripts/hc-core.sh` | added | wrapper copy (placeholders) | 7 | 454 | copy of the wrapper used in the run; not run from the repository |
| `docs/milestones/M11/evidence/final-regression/scripts/iso.sh` | added | wrapper copy (placeholders) | 16 | 1,155 | copy of the wrapper used in the run; not run from the repository |
| `docs/milestones/M11/evidence/final-regression/scripts/lifetime.sh` | added | wrapper copy (placeholders) | 6 | 381 | copy of the wrapper used in the run; not run from the repository |
| `docs/milestones/M11/evidence/final-regression/scripts/run.sh` | added | wrapper copy (placeholders) | 15 | 669 | copy of the wrapper used in the run; not run from the repository |
| `docs/milestones/M11/evidence/final-regression/scripts/trim.py` | added | wrapper copy (placeholders) | 22 | 1,709 | copy of the wrapper used in the run; not run from the repository |
| `docs/milestones/M11/evidence/final-regression/scripts/web-e2e.sh` | added | wrapper copy (placeholders) | 15 | 966 | copy of the wrapper used in the run; not run from the repository |
| `docs/milestones/M11/evidence/final-storage/STORAGE-AUDIT.md` | kept private, not in the public repository | audit record | 57 | 4,740 | read-only storage audit; see PRE-PUSH-REVIEW P-4 |
| `docs/milestones/M11/evidence/stageF-core/CORE-0.1.23-VERIFICATION.md` | changed | verification record (appended) | 671 | 57,820 | "Final validation" section F0-F5 appended; stage F part unchanged |
| `docs/milestones/M11/github-issue-manifest.json` | changed | GitHub manifest (not applied) | 3725 | 278,648 | JSON parse PASS (V9); dry-run checks PASS |
| `docs/milestones/M11/staging-package/FIXTURES.md` | added | staging package document | 102 | 7,487 | written; nothing in it has run |
| `docs/milestones/M11/staging-package/INTEGRITY.md` | added | staging package document | 105 | 8,747 | written; nothing in it has run |
| `docs/milestones/M11/staging-package/README.md` | added | staging package document | 79 | 6,347 | written; nothing in it has run |
| `docs/milestones/M11/staging-package/ROLLBACK-TESTS.md` | added | staging package document | 90 | 5,637 | written; nothing in it has run |
| `docs/milestones/M11/staging-package/TEST-PLAN.md` | added | staging package document | 333 | 22,253 | written; nothing in it has run |
| `docs/milestones/M11/staging-package/scripts/00-preflight.sh` | added | staging script (guarded) | 30 | 1,323 | never run; `bash -n` only (staging-package/README.md) |
| `docs/milestones/M11/staging-package/scripts/10-verify-integrity.sh` | added | staging script (guarded) | 86 | 5,111 | never run; `bash -n` only (staging-package/README.md) |
| `docs/milestones/M11/staging-package/scripts/20-verify-authenticode.sh` | added | staging script (guarded) | 101 | 5,904 | never run; `bash -n` only (staging-package/README.md) |
| `docs/milestones/M11/staging-package/scripts/30-t1-path-order.sh` | added | staging script (guarded) | 86 | 4,360 | never run; `bash -n` only (staging-package/README.md) |
| `docs/milestones/M11/staging-package/scripts/40-t4-resume.sh` | added | staging script (guarded) | 104 | 5,041 | never run; `bash -n` only (staging-package/README.md) |
| `docs/milestones/M11/staging-package/scripts/60-repro-compare.sh` | added | staging script (guarded) | 52 | 2,524 | never run; `bash -n` only (staging-package/README.md) |
| `docs/milestones/M11/staging-package/scripts/70-rollback.sh` | added | staging script (guarded) | 76 | 3,373 | never run; `bash -n` only (staging-package/README.md) |
| `docs/milestones/M11/staging-package/scripts/authenticode_check.py` | added | staging script (guarded) | 197 | 8,309 | never run; `bash -n` only (staging-package/README.md) |
| `docs/milestones/M11/staging-package/scripts/guard.sh` | added | staging script (guarded) | 100 | 3,941 | never run; `bash -n` only (staging-package/README.md) |
| `docs/milestones/M11/staging-package/scripts/osc7577-report.sh` | added | staging script (guarded) | 32 | 1,476 | never run; `bash -n` only (staging-package/README.md) |
| `docs/milestones/M11/staging-package/scripts/snapshot-state.sh` | added | staging script (guarded) | 27 | 1,711 | never run; `bash -n` only (staging-package/README.md) |
| `scripts/m11-export.sh` | added | export script | 83 | 6,227 | not run yet; PRE-PUSH-REVIEW P-3 |
| `scripts/m11-github-dry-run.py` | added | dry-run script (read-only gh) | 573 | 28,488 | ran 2026-12-10T22:06:21Z, exit 0; refusal tests PASS (GITHUB-DRY-RUN.md section 5) |
| `scripts/name-check.allow.json` | changed | name-check allow-list (+22 lines) | 359 | 14,415 | used by the name check (V11) |

### 6.3 This report set (uncommitted when written)

| Path | Change | Lines | Bytes | Validation |
|---|---|---|---|---|
| `docs/milestones/M11/MILESTONE-11-PLAN.md` | status line (same line) and appended section "Final validation (2026-12-11)" | 90 | 9,005 | links PASS (V12); name check PASS (V11) |
| `docs/milestones/M11/MILESTONE-11-AUDIT-REPORT.md` | appended section 9 | 137 | 12,529 | links PASS (V12); name check PASS (V11) |
| `docs/milestones/M11/MILESTONE-11-IMPLEMENTATION-REPORT.md` | appended section 7; one stale line reference corrected in place | 177 | 13,892 | links PASS (V12); name check PASS (V11) |
| `docs/milestones/M11/MILESTONE-11-TEST-REPORT.md` | two header lines (same lines) and the appended final section (F.1-F.4) | 370 | 31,440 | links PASS (V12); name check PASS (V11) |
| `docs/milestones/M11/MILESTONE-11-SECURITY-REPORT.md` | one header line (same line) and appended section 7 | 168 | 18,337 | links PASS (V12); name check PASS (V11) |
| `docs/milestones/M11/MILESTONE-11-UPSTREAM-REPORT.md` | two intro lines (same lines) and appended section 10 | 188 | 13,239 | links PASS (V12); name check PASS (V11) |
| `docs/milestones/M11/MILESTONE-11-ARTIFACT-REGISTER.md` | one header line (same line) and this section 6 (size before this table was filled in) | 516 | 72,099 | links PASS (V12); name check PASS (V11) |
| `docs/milestones/M11/MILESTONE-11-BLOCKERS.md` | status pointer on line 3 (same line) and appended final section; table line numbers unchanged | 152 | 21,241 | links PASS (V12); name check PASS (V11) |
| `docs/milestones/M11/MILESTONE-11-ACCEPTANCE.md` | four header lines (same lines), one stale line reference, appended final gates, counts and status | 180 | 28,416 | links PASS (V12); name check PASS (V11) |
| `docs/milestones/M11/MILESTONE-11-HANDOVER.md` | status paragraph, branch table and push steps corrected in place (same line count up to line 186) and appended section 8 | 298 | 21,319 | links PASS (V12); name check PASS (V11) |
| `docs/milestones/M11/PRE-PUSH-REVIEW.md` | new: pre-push review (prompt section 12) | 265 | 19,146 | links PASS (V12); name check PASS (V11, pattern applied by grep because untracked) |
| `docs/milestones/M11/PR-DESCRIPTION-DRAFT.md` | new: draft pull request text, not posted | 122 | 8,760 | links PASS (V12); name check PASS (V11, pattern applied by grep because untracked) |

### 6.4 Artifacts outside the repository (final validation)

| What | Where | State |
|---|---|---|
| Mermaid 12.4.1 tarball and the throw-away signature-check project | M11 scratchpad (`m11/final/mermaid/`, about 240 MB) | temporary; to be removed at the end of the final validation (STORAGE-AUDIT.md section 3; private, not in the public repository) |
| Authenticode venv, downloaded 0.1.22 Windows archive, Microsoft roots and CRLs, tool outputs | M11 scratchpad `m11/final/core/` | scratch; hashes and commands recorded in CORE-0.1.23-VERIFICATION.md F1 |
| Full regression logs, throwaway homes (removed), sandbox roots (removed) | scratchpad; `/tmp/m11fr/` removed | trimmed copies committed (`evidence/final-regression/logs/`) |
| PostgreSQL container, volume and image | removed by exact name at 23:43:59-23:44:02Z | fixtures and raw outputs in the scratchpad (`m11/final/postgres/`) |
| GitHub raw answers of the dry run | scratchpad `m11/final/github-dryrun/` | read-only snapshot |
| FigCraft GUI test copies and driver | scratchpad | the repository file was never opened by the app |
| Export copy | the owner's share folder `design/M11-v2/` | **stale**: first manual copy (old FigCraft file 1,631,715 bytes, System Map PDF 669,933 bytes, stage G reports), no `EXPORT-MANIFEST`; `scripts/m11-export.sh` not run yet |
| The owner's final-validation prompt | outside the repository | OD-5, like the master prompt |

## 7. Closure (2026-12-11)

Owner decisions of 2026-12-11, given after reviewing the export at `3246d9c1`, are recorded in
[OWNER-DECISIONS-PENDING.md](OWNER-DECISIONS-PENDING.md) Part 5. M11 is accepted as **PARTIALLY
COMPLETE** (OC-5), not COMPLETE AND VERIFIED. Gates: **31 MET, 2 PARTIALLY MET** (4, 24), after the
owner accepted the new-name branding proofs as SKIPPED for M11 (OC-6;
[MILESTONE-11-ACCEPTANCE.md](MILESTONE-11-ACCEPTANCE.md) section "Closure"). B1 and B2 stay
BLOCKED and are M12-S4 release gates; B3 is CLOSED for the 39 rendered diagrams. No product code
changed; no test of the product was re-run for the closure. M12 is PREPARED, NOT STARTED.

New: `GITHUB-OC3-PROPOSAL.md`, `upstream-issue-drafts/README.md`, `R6-resume-opt-out.md`,
`R7-executable-resolution.md`, `evidence/final-storage/STORAGE-PLAN.md` (private, not in the public repository). Changed: the ten reports,
`OWNER-DECISIONS-PENDING.md`, `M12-SCOPE.md`, `PRE-PUSH-REVIEW.md`, `PR-DESCRIPTION-DRAFT.md`,
`BUILD-ACTIVITY-LOG.md`, `GITHUB-PLAN.md`, `GITHUB-DRY-RUN.md`, `github-issue-manifest.json`,
`evidence/final-storage/STORAGE-AUDIT.md` (public summary; later kept private, not in the public repository), one regression log (host name),
`design/ROADMAP-v2.md`, `design/ARCHITECTURE-DECISIONS.md` and 19 other design files,
`design/references/SOURCE-REGISTER.md`, `design/system-map/system-map-v2.html` and
`SYSTEM-MAP-v2.pdf` (rebuilt, 127 pages), `design/system-map/build/build_sysmap.py`,
`scripts/m11-export.sh`, `evidence/final-regression/scripts/trim.py`. Exact list:
`git show --stat` of the closure commit.
