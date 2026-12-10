# Milestone 11: artifact register

Every file Milestone 11 added or changed, with its kind, size and validation status. Source:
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
| Design and audit documents (`design/**/*.md`) | 52 (one modified: `design/README.md`) | links PASS, name check PASS; 39 Mermaid blocks in 20 files not rendered (B3) |
| Milestone documents and evidence records (`docs/milestones/M11/**/*.md`), committed | 6 | links PASS, name check PASS |
| Stage G reports (uncommitted) | 8 new + 2 updated (section 4) | links and name check after writing (handover section 7) |
| OpenAPI contract | 1 | parses (G5) |
| UI/UX v2 boards and canvas | 92 + 1 | canvas merge PASS (E1); FigCraft export compared (E4) |
| Canvas parts | 6 | merged (E1) |
| FigCraft file | 1 | built, reopened, info (E2, E3, G2) |
| FigCraft pipeline and its score | 6 (5 tooling + `score.json`) | ran (E2-E4) |
| PDFs | 2 | page counts (G3, G4); searchable (E5) |
| System Map v2 HTML source, Mermaid source | 2 | rendered to PDF; Mermaid BLOCKED (B3) |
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
| `design/activity/ACTIVITY-INTELLIGENCE.md` | document | 304 | 27,792 | links PASS (G7); name check PASS (G1); 1 Mermaid block: not rendered (B3) |
| `design/activity/COMMAND-AUDITING.md` | document | 204 | 16,963 | links PASS (G7); name check PASS (G1); 1 Mermaid block: not rendered (B3) |
| `design/activity/SESSION-RECORDING.md` | document | 262 | 19,522 | links PASS (G7); name check PASS (G1); 2 Mermaid blocks: not rendered (B3) |
| `design/api-contracts/API-OVERVIEW.md` | document | 297 | 23,897 | links PASS (G7); name check PASS (G1) |
| `design/api-contracts/WEBSOCKET-CONTRACTS.md` | document | 267 | 19,948 | links PASS (G7); name check PASS (G1); 1 Mermaid block: not rendered (B3) |
| `design/api-contracts/openapi.yaml` | OpenAPI contract (design) | 6593 | 261,791 | YAML parse PASS (G5); OAS 3.1 check recorded by stage D agent, not re-run |
| `design/architecture/CONTROL-PLANE.md` | document | 366 | 28,041 | links PASS (G7); name check PASS (G1); 2 Mermaid blocks: not rendered (B3) |
| `design/architecture/DATA-PLANE.md` | document | 270 | 19,395 | links PASS (G7); name check PASS (G1); 2 Mermaid blocks: not rendered (B3) |
| `design/architecture/EXECUTION-PLANE.md` | document | 285 | 20,948 | links PASS (G7); name check PASS (G1); 1 Mermaid block: not rendered (B3) |
| `design/architecture/KNOWLEDGE-PLANE.md` | document | 204 | 12,935 | links PASS (G7); name check PASS (G1); 1 Mermaid block: not rendered (B3) |
| `design/architecture/MACHINE-REGISTRY.md` | document | 258 | 18,636 | links PASS (G7); name check PASS (G1); 1 Mermaid block: not rendered (B3) |
| `design/architecture/NAS-MANAGER.md` | document | 193 | 14,423 | links PASS (G7); name check PASS (G1) |
| `design/architecture/ORCHESTRATION-PLANE.md` | document | 301 | 20,808 | links PASS (G7); name check PASS (G1); 2 Mermaid blocks: not rendered (B3) |
| `design/architecture/REMOTE-AGENT.md` | document | 215 | 15,290 | links PASS (G7); name check PASS (G1); 1 Mermaid block: not rendered (B3) |
| `design/architecture/SSH-VAULT.md` | document | 271 | 20,066 | links PASS (G7); name check PASS (G1); 2 Mermaid blocks: not rendered (B3) |
| `design/architecture/SYNC-ENGINE.md` | document | 308 | 20,169 | links PASS (G7); name check PASS (G1); 2 Mermaid blocks: not rendered (B3) |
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
| `design/database/ER-DIAGRAM.md` | document | 493 | 16,228 | links PASS (G7); name check PASS (G1); 8 Mermaid blocks: not rendered (B3) |
| `design/database/EVENT-SCHEMA.md` | document | 447 | 30,561 | links PASS (G7); name check PASS (G1) |
| `design/database/MIGRATION-PLAN.md` | document | 255 | 25,145 | links PASS (G7); name check PASS (G1) |
| `design/database/POSTGRESQL-SCHEMA.md` | document | 729 | 66,124 | links PASS (G7); name check PASS (G1) |
| `design/database/ROLLBACK-PLAN.md` | document | 205 | 15,441 | links PASS (G7); name check PASS (G1) |
| `design/database/VECTOR-SEARCH.md` | document | 301 | 22,080 | links PASS (G7); name check PASS (G1) |
| `design/deployment/DEPLOYMENT-ARCHITECTURE.md` | document | 309 | 21,818 | links PASS (G7); name check PASS (G1); 1 Mermaid block: not rendered (B3) |
| `design/figcraft-uiux-v2/.gitignore` | FigCraft build pipeline (M11 tooling) | 4 | 38 | n/a |
| `design/figcraft-uiux-v2/build.sh` | FigCraft build pipeline (M11 tooling) | 16 | 1,048 | ran in E2-E4 PASS |
| `design/figcraft-uiux-v2/emit.py` | FigCraft build pipeline (M11 tooling) | 206 | 10,409 | ran in E2-E4 PASS |
| `design/figcraft-uiux-v2/extract.mjs` | FigCraft build pipeline (M11 tooling) | 277 | 16,987 | ran in E2-E4 PASS |
| `design/figcraft-uiux-v2/score.json` | validation output | 369 | 6,874 | output of E4 (92 boards, mean 2.83 %) |
| `design/figcraft-uiux-v2/score.py` | FigCraft build pipeline (M11 tooling) | 18 | 1,061 | ran in E2-E4 PASS |
| `design/knowledge/MCP-SERVER.md` | document | 341 | 21,139 | links PASS (G7); name check PASS (G1) |
| `design/knowledge/SECOND-BRAIN-INTEGRATION.md` | document | 231 | 14,916 | links PASS (G7); name check PASS (G1); 2 Mermaid blocks: not rendered (B3) |
| `design/orchestration/EXISTING-AGENT-CAPABILITY-AUDIT.md` | document | 410 | 35,998 | links PASS (G7); name check PASS (G1) |
| `design/orchestration/ORCHESTRATOR-DESIGN.md` | document | 458 | 28,873 | links PASS (G7); name check PASS (G1); 3 Mermaid blocks: not rendered (B3) |
| `design/references/DOCUMENT-TRACEABILITY.md` | document | 266 | 37,483 | links PASS (G7); name check PASS (G1) |
| `design/references/SOURCE-REGISTER.md` | document | 147 | 12,773 | links PASS (G7); name check PASS (G1) |
| `design/security/THREAT-MODEL.md` | document | 399 | 30,080 | links PASS (G7); name check PASS (G1); 1 Mermaid block: not rendered (B3) |
| `design/system-map/AS-IS.md` | document | 393 | 37,819 | links PASS (G7); name check PASS (G1); 3 Mermaid blocks: not rendered (B3) |
| `design/system-map/GAP-ANALYSIS.md` | document | 174 | 22,961 | links PASS (G7); name check PASS (G1) |
| `design/system-map/SYSTEM-MAP-v2.pdf` | PDF, searchable | binary | 669,933 | 79 pages (G3); text search PASS (E5); Mermaid as source only (B3 BLOCKED) |
| `design/system-map/TO-BE.md` | document | 391 | 30,747 | links PASS (G7); name check PASS (G1); 2 Mermaid blocks: not rendered (B3) |
| `design/system-map/system-map-v2.html` | System Map v2 source (HTML compiled from design docs) | 4898 | 256,232 | rendered to the PDF (E5) |
| `design/system-map/system-map.mmd` | Mermaid source | 53 | 2,344 | structure check PASS (C1); rendering BLOCKED (B3) |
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
