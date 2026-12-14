# Source register (Milestone 11)

Written 2026-12-10 for Milestone 11, an audit and design milestone. Repository state when this was
written: branch `milestone/m11-architecture`, commit `01311af7`, release v0.12.0.

This file lists every source the Milestone 11 documents rest on. The page-by-page reading of the
eight reference PDFs is in [DOCUMENT-TRACEABILITY.md](DOCUMENT-TRACEABILITY.md).

How this was made:

- All 63 pages of the eight PDFs were opened and read as pictures. Seven PDFs also have a text
  layer, which was read with `pdftotext -layout`. The System Map has no text layer.
- Checksums are from `sha256sum`. Page counts and page sizes are from `pdfinfo`.
- Counts of repository files are from `ls`, `find` and `git ls-files` on the commit above.
- Nothing was built, run or tested for this file. No file other than the two in
  `design/references/` was created or changed.

## 1. The eight reference PDFs

They are kept outside the repository, in the `design/` folder of the owner's private share. They
are not tracked in git. The repository's own `design/` folder does not hold a copy. All eight files
were present and readable. All were saved on 2026-12-10 between 12:59 and 13:02 local time (file
dates).

### 1.1 Identity

| # | File name | Pages | Bytes | Page size (pt) | Text layer | SHA-256 |
|---|---|---|---|---|---|---|
| 1 | `OpTermix System Map.pdf` | 29 | 10,504,901 | 612 x 792 | no | `5dd50f4232213954ce3293610d4c160401499013f729ef29ba41eeb830dca2e7` |
| 2 | `OpTermix - UI UX v1 - Admin & users.pdf` | 9 | 4,959,068 | 1080 x 720 | yes | `1c41a326ee93a6fd036e9cc3216ef4d2264f849d0c6b5c8772b78bbf3b77a05f` |
| 3 | `OpTermix - UI UX v1 - Ecosystem.pdf` | 3 | 1,641,438 | 1080 x 675 | yes | `eb5fa7c369655e9636724e165ee6371c806aa202dde4ed1c2a1d8d331d5e84ff` |
| 4 | `OpTermix - UI UX v1 - Linux app.pdf` | 3 | 2,033,931 | 1080 x 675 | yes | `ec8e071bd5775f4011cffe604f1c5cf6991ebb5a2cb893d8db47842905885074` |
| 5 | `OpTermix - UI UX v1 - Mobile app.pdf` | 7 | 1,144,377 | 292.5 x 633 | yes | `5bda72c486c4eef5a56f9806707e7f01df390fdc29b7f50bc880f0ea8b1db6e7` |
| 6 | `OpTermix - UI UX v1 - Tablet app.pdf` | 3 | 1,412,148 | 885 x 615 | yes | `df5726634cee8d61a7d97f2c1b6c1ea713ba8eba1b88e9eef8986b523337b7e1` |
| 7 | `OpTermix - UI UX v1 - Web app.pdf` | 4 | 2,259,960 | 1080 x 780 | yes | `9af23e409572fc1d09576368a9074896e1b53ee8cecb2b75a82e9e67bef7ceb6` |
| 8 | `OpTermix - UI UX v1 - Windows app.pdf` | 5 | 2,689,269 | 1080 x 675 | yes | `6238e96c821b72b6f13e3a5a5d5a4b4823d8e6f19109c85ea63ab6db514483b3` |
| | **Total** | **63** | | | | |

The total of 63 pages matches the owner's list (prompt:68-77).

### 1.2 What each one is

| # | Source | What it is | Product version it describes | Nature |
|---|---|---|---|---|
| 1 | System Map | An explainer of the product, written in Tamil with English terms. Its header says it was taken from the code of 0.12.0 on 2026-12-10. It has two parts. | 0.12.0 | **Mixed.** Pages 1 to 14 (top): AS-IS, taken from the code and docs. Pages 14 (bottom) to 27 (top): TO-BE, a design **proposal** that is not built. Pages 27 to 29: plans, the author's suggestions, and a list of document errors. See the page table in the traceability file. |
| 2 | UI/UX v1, Admin & users | 9 frames: Hub administration, users, invitations, devices, audit log, security. | The 0.8.0 design, under the OpTermix name. Frames show "0.8.0". | **Design.** Users and invitations are not built. |
| 3 | UI/UX v1, Ecosystem | 3 diagrams: the ecosystem map, desktop pairing, session continuity. | 0.8.0 | **Design** of the architecture as it stood at 0.8.0. |
| 4 | UI/UX v1, Linux app | 3 frames of the Linux desktop app. | 0.8.0 | **Design.** |
| 5 | UI/UX v1, Mobile app | 7 phone frames. | 0.8.0 | **Design.** The Android app (0.10.0 and later) follows its look. |
| 6 | UI/UX v1, Tablet app | 3 tablet frames. | 0.8.0 | **Design.** |
| 7 | UI/UX v1, Web app | 4 frames of the Hub's web app. | 0.8.0 | **Design.** |
| 8 | UI/UX v1, Windows app | 5 frames of the Windows desktop app. | 0.8.0 | **Design.** |

Notes on these sources:

- **A frame is a design, not proof.** The owner's rule: the eight documents "must not be
  interpreted as proof that every illustrated feature has been implemented" (prompt:81). The
  repository says the same about the canvas: "the design the apps are built towards, not a picture
  of the code" (`design/README.md:6`).
- **Version.** The UI/UX v1 canvas is the 0.8.0 design. It "differs from the 0.8.0 canvas only in
  the product's name" (`design/README.md:13`). Its source was created on 2026-11-26
  (`design/uiux-v1/project/canvas.json:3-6`). The PDFs are exports of 2026-12-10.
- **Link to the canvas source in the repository.** Each PDF is one page of the canvas, one frame
  per PDF page. The page order matches the `order` list in `design/uiux-v1/project/canvas.json`.
  Frame titles are not printed in the PDFs. The titles used in the traceability file come from
  `design/uiux-v1/project/canvas.json:48-354`.
- **Spot check of PDF against canvas source.** Seven strings read in the PDFs were found in the
  matching board files under `design/uiux-v1/project/` (for example "Kept for 90 days" in
  `Admin-Audit.dc.html`, "Hub 0.8.0" in `Admin-Overview.dc.html` and `Win-Ecosystem.dc.html`).
  A full comparison of every PDF page with its board file was not made: NOT CONFIRMED that they are
  identical in every detail.
- **Two canvas notes are missing from the PDFs.** The canvas source holds a "UX principles" note
  and a "Scope note" (`design/uiux-v1/project/canvas.json:404`, `:460`). The scope note says the
  user-management and invitation screens are design only because the Hub is single-owner. Neither
  note is on any PDF page.
- **System Map sources.** Its own footer (page 29) names its sources: the 0.12.0 code and `docs/`.
  It also lists three things it could not confirm. They are repeated in the traceability file.

## 2. The milestone prompt (the owner's requirements)

| Item | Value |
|---|---|
| File | the owner's private master prompt, kept outside the repository and not tracked in git (OD-5) |
| Title | "OpTermix: Milestone 11 master development prompt" |
| Date | 2026-12-10 (file date) |
| Size | 2,063 lines, 57,166 bytes, 35 numbered sections |
| SHA-256 | `fea23b9c76282425c0ebddb16366b2a561732e3f4dc8f8d8d7c0522512de68b5` |
| What it is | The owner's requirements for Milestone 11 and the target product. |
| Version it names | Baseline v0.12.0 (prompt:11) |
| Nature | **Requirements.** It is not evidence that anything is built. Where it conflicts with the eight PDFs, it is the newer statement of what the owner wants (prompt:85). |

In this file and the traceability file, `prompt:N` means line N of that file.

## 3. The repository's own source material

Paths are relative to the repository root.

| Category | Count | Path | Notes |
|---|---|---|---|
| Top-level documents | 113 files | `docs/*.md` | Architecture, protocol, security, platform and milestone documents. 131 `.md` files under `docs/` are tracked in git in all. |
| Android study documents | 8 files | `docs/android/*.md` | Audit of an upstream Android package and the reserved ids. |
| Project logs | 4 files | `docs/Logs files/` | `MASTER_LOG.md`, `PHASE_TRACKER.md`, `VERSION_CONTROL.md`, `WEEKLY_REPORT.md`. |
| Architecture decision records | 21 (ADR-1 to ADR-21) | `docs/ARCHITECTURE-DECISIONS.md:5-302` | ADR-4 single owner (`:31`), ADR-6 SQLite (`:49`), ADR-18 answers through verified adapters (`:252`), ADR-20 items deferred out of M08 (`:281`), ADR-21 phone keys (`:302`). |
| Milestone plans | 10 (M01 to M10) | `docs/MILESTONE-01-PLAN.md` to `docs/MILESTONE-10-PLAN.md` | The M10 plan also records the 0.10.0, 0.11.0 and 0.12.0 releases (`docs/MILESTONE-10-PLAN.md:677`, `:762`, `:882`). |
| Milestone reports | 30 files | `docs/MILESTONE-*.md` (40 files with the plans) | 5 baselines, 6 release notes, 7 test reports, 3 security reports, 1 security review, 3 handoffs, 2 closure reports, 1 developer report, 1 reference audit, 1 UI parity report. |
| Milestone 11 working files | 3 files, in progress | `docs/milestones/M11/` | `MILESTONE-11-PLAN.md`, `BUILD-ACTIVITY-LOG.md`, `MILESTONE-11-BLOCKERS.md`. Not in git yet. They are outputs of this milestone, not earlier evidence. |
| Roadmap and backlog | 2 files | `docs/MASTER-ROADMAP.md`, `docs/ADVANCED-ORCHESTRATION-BACKLOG.md` | The roadmap numbers Wear OS as milestone 11 (`docs/MASTER-ROADMAP.md:58`). The prompt renumbers (see the traceability file). |
| Other reports and audits | 6 files | `docs/TEST-REPORT.md`, `docs/UI-UX-PARITY-REPORT.md`, `docs/REFERENCE-AUDIT.md`, `docs/ECOSYSTEM-GAP-AUDIT.md`, `docs/LINUX-ENVIRONMENT-AUDIT.md`, `docs/DEVELOPMENT-LOG.md` | |
| Recorded evidence | 825 files | `docs/evidence/` | `m02` 23, `m06` 66, `m07` 38, `m08` 497, `m09` 115, `m10` 86. 721 are tracked in git. `m06` and `m07` are on disk but ignored by git (`.gitignore:28`, `.gitignore:30`). |
| Release notes | 25 releases, 0.1.4 (2026-10-23) to 0.12.0 (2026-12-10) | `CHANGELOG.md:3-477` | There is no 0.7.0 entry: 0.8.0 (`:68`) follows 0.6.0 (`:76`). |
| Product overview | 1 file | `README.md` | Its status lines are out of date (System Map page 29 lists this). |
| Design: canvas source | 35 files | `design/uiux-v1/project/` | 34 boards (`*.dc.html`) and `canvas.json` (7 pages, 34 boards). |
| Design: canvas brief | 1 file, 60 lines | `design/uiux-v1/GUIDE.md` | The brief the canvas was drawn from (`design/README.md:18`). |
| Design: FigCraft files | 2 files | `design/herdr-rea-uiux-v1.figcraft` (331,146 bytes), `design/herdr-rea-ui.figcraft` (68,056 bytes) | The first is the canvas as 7 pages and 34 boards. The second is the earlier hand-built file with 7 screens (`design/README.md:7`, `:9`). Both still show the former product name (`design/README.md:13-15`). |
| Design: FigCraft generators | 1 script, 510 lines; 1 converter folder | `design/build-figcraft.py`, `design/figcraft-uiux-v1/` | The script made the earlier 7-screen file. The folder holds `build.sh`, `emit.py`, `extract.mjs`, `score.py`, `score.json` and `previews/` with 36 PNG files. |
| Design: earlier architecture explainer | 2 files | `design/herdr-rea-architecture.pdf` (18 pages), `design/herdr-rea-architecture.html` | Written for 0.8.0 under the former name. It is not one of the eight reference PDFs. |
| Design: brand | 11 files and 15 icons | `design/brand/`, `design/brand/icons/` | Logo, mark, wordmark and icon masters. |
| Design: index | 1 file, 21 lines | `design/README.md` | Says what each design file is. |
| CI workflows | 2 files, 15 jobs | `.github/workflows/ci.yml` (13 jobs, `:31-887`), `.github/workflows/release-windows.yml` (2 jobs, `:20`, `:77`) | `ci.yml` jobs: changes, desktop-linux, desktop-windows, name-check, web-gateway, self-host-image, connector-linux, connector-windows, secrets-and-files, dependencies, upgrade-windows, upgrade-linux, android. |
| Other GitHub files | 4 files | `.github/dependabot.yml`, `.github/ISSUE_TEMPLATE/` (3 files) | |
| Automated tests named in the traceability file | 16 browser specs, 13 Hub suites, 4 device test classes | `web/e2e/*.spec.ts`, `gateway/tests/*.mjs`, `android/app/src/androidTest/kotlin/com/optermix/app/` | Listed here because the traceability file cites them by name. They were not run for this register. |

SHA-256 of the design files that later Milestone 11 work may replace or extend, so a change can be
seen:

| File | SHA-256 |
|---|---|
| `design/herdr-rea-uiux-v1.figcraft` | `b7812d935cb48f861f66ed0faaac636d79de2f8080d8fb69a164c83992e2407d` |
| `design/herdr-rea-ui.figcraft` | `0729bb5f088225a044f5f915cc8aa3a6f7fbe90a81b04af5e968933c5104101a` |
| `design/build-figcraft.py` | `13c568fde3ca22d5a0245786f695cfa2c24fd0b0c8362edc3f1ca9077b910d6d` |
| `design/uiux-v1/project/canvas.json` | `7354d9dd6c147af99e5e99dca9c9b60dc6513e472c23850c39dc75a0f60d3032` |
| `design/herdr-rea-architecture.pdf` | `b8dd93dfd4b83a6e23f851b21165ee7a8eed201c557aecfe92d3911534f9ab52` |

## 4. Sources the prompt names that this register does not cover

The prompt also asks for "build logs, GitHub issues, project boards, wiki pages" to be inspected
(prompt:79). They are not files in the repository. They were not opened for this register:
NOT CONFIRMED what they hold.

## 5. Limits of this register

- The eight PDFs are registered by checksum only. If a file is exported again, its checksum
  changes and the page references in the traceability file must be checked again.
- The System Map has no text layer, so it cannot be searched. Its text was read from the page
  pictures.
- No test was run. Where a test result is quoted in the traceability file, it is a recorded result
  with its date and source path.
