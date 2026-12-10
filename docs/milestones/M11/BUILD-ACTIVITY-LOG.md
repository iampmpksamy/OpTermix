# Milestone 11 build activity log

Times are UTC. One line per action that changed something or produced evidence.

| Time (UTC) | Action | Result |
|---|---|---|
| 2026-12-10T07:57Z | Baseline read: branch, commit, tags, working tree, stash | `main` at `01311af7`, clean, latest tag `v0.12.0`, no stash |
| 2026-12-10T07:57Z | Looked for the eight reference PDFs | all eight found; `pdfinfo` counts 63 pages in all |
| 2026-12-10T07:59Z | Saved the master prompt and three fact sheets of today's scan outside the repository | files in the session scratchpad; the prompt also beside the PDFs |
| 2026-12-10T08:01Z | Created branch `milestone/m11-architecture` from `main` (`01311af7`), local only | no file changed |
| 2026-12-10T08:03Z | Started seven read-only audits (reference documents; codebase and dependencies; feature evidence and platform parity; technical debt and security gaps; Herdr upstream; brand namespace and licences; agent capabilities) | writing only under `design/` |
| 2026-12-10T08:05Z | Read GitHub state with `gh` (milestones, issues, Project 8, pull requests), read-only | 47 closed and 12 open issues; one milestone object; Project 8 has 59 items; no open pull request |
| 2026-12-10T08:02Z | Wrote the milestone plan, this log, the blockers list and the register of superseding decisions | `docs/milestones/M11/`, `design/ARCHITECTURE-DECISIONS.md` |
| 2026-12-10T08:2xZ | The seven audits stopped before writing any file: the account's usage limit was reached | nothing lost but time; their reading so far is kept |
| 2026-12-10T13:43Z | Resumed the four stage A audits (reference documents, codebase and dependencies, feature evidence and parity, technical debt and security gaps); the three stage B audits follow when these end | each now writes its files as it goes |
| 2026-12-10T13:49Z | The resumed audits stopped again (the Fable model's own limit). Written before they stopped: SOURCE-REGISTER.md and TECHNICAL-DEBT.md complete; CODEBASE-AUDIT.md sections 1-5; FEATURE-EVIDENCE-MATRIX.md areas 1-5 | kept as written |
| 2026-12-10T13:49Z | Started four agents on another model to finish stage A: DOCUMENT-TRACEABILITY.md; CODEBASE-AUDIT.md 6-9 and DEPENDENCY-INVENTORY.md; FEATURE-EVIDENCE-MATRIX.md 6 onward and PLATFORM-PARITY-MATRIX.md; SECURITY-GAP-ANALYSIS.md | each writes as it goes |
| 2026-12-10T13:54Z | DOCUMENT-TRACEABILITY.md written (266 lines): 63 pages, 34 UI frames with status, 29 System Map pages marked AS-IS / TO-BE / PLAN, conflicts listed | SOURCE-REGISTER.md checked, unchanged |
| 2026-12-10T13:55Z | SECURITY-GAP-ANALYSIS.md written (408 lines) | finding checked by hand: the desktop core install/update path (src/core_bin.rs) |
| 2026-12-10T13:59Z | FEATURE-EVIDENCE-MATRIX.md finished (337 lines, 126 rows) and PLATFORM-PARITY-MATRIX.md written (159 lines); corrected one line reference (AND:25-26 to 26-27) | |
| 2026-12-10T14:00Z | CODEBASE-AUDIT.md finished (sections 6-11) and DEPENDENCY-INVENTORY.md written (390 lines). Checked by hand: CI does not run the tests of crates/herdr-shell (ci.yml:256, Cargo.toml:1-2) | stage A files complete |
| 2026-12-10T14:01Z | Committed stage A on the milestone branch (860013dc, local only). Started the three stage B audits: Herdr upstream (five files), brand namespace and licences (four files), existing agent capabilities (one file) | |
| 2026-12-10T14:12Z | EXISTING-AGENT-CAPABILITY-AUDIT.md written (410 lines): capabilities 1-2 implemented and verified, 3-5 and 7 partial, 6 and 8 not implemented. Checked by hand: the desktop Delegate dialog (defaults/mods/delegate/plan.js) and the connector run allow-list (connector/src/core_link.rs) | |
| 2026-12-10T14:13Z | design/upstream/ written (five files): latest herdr-core 0.1.23 (2026-12-01), herdr-app 0.1.21 (2026-12-08); fork base app v0.1.20. Checked by hand: a third unpinned install path in src/wsl.rs. Corrected stage A wording that called herdr-core closed (its source is public, Apache-2.0) | |
| 2026-12-10T14:18Z | design/branding/ written (four files). The name check failed on the branch (the audit files quote the old names); allow-list entries added for design/audit, references, upstream, branding and the decisions register, each with its reason; name check PASS. Checked by hand: --help still lists herdr-app commands (src/main.rs) | stage B files complete |
| 2026-12-10T14:19Z | Committed stage B (c12437a6, local only). Started stage C: AS-IS map and Mermaid source; product vision, TO-BE overview and gap analysis | |
| 2026-12-10T14:29Z | PRODUCT-VISION.md, system-map/TO-BE.md (43 modules in 5 planes), GAP-ANALYSIS.md (roadmap order check, top 10 risks) written; decisions SC-1 to SC-8 appended, each pending the owner | |
| 2026-12-10T14:30Z | system-map/AS-IS.md (393 lines, 3 Mermaid diagrams) and system-map.mmd written; Mermaid not rendered (no renderer installed; structure check only) | stage C files complete |
