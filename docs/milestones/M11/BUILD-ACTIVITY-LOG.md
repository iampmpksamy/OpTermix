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
| 2026-12-10T14:31Z | Committed stage C (ecf80f75, local only). Started stage D with five design agents: the five planes; machine registry, sync engine, SSH vault, remote agent, NAS manager; the PostgreSQL database (schema, ER, events, vectors, migration, rollback); activity, recording, knowledge, MCP, orchestrator; threat model, API contracts, deployment | |
| 2026-12-10T14:43Z | design/architecture/ five plane files written (CONTROL 328, ORCHESTRATION 276, EXECUTION 237, DATA 236, KNOWLEDGE 194 lines) | links to files still being written are checked at the end of stage D |
| 2026-12-10T14:44Z | design/architecture/ component files written: MACHINE-REGISTRY 255, SYNC-ENGINE 304, SSH-VAULT 244, REMOTE-AGENT 206, NAS-MANAGER 190 lines. Checked by hand: approval creates device and machine in one transaction (gateway/src/pairing.rs) | |
| 2026-12-10T14:49Z | design/activity/ (3), design/knowledge/ (2), design/orchestration/ORCHESTRATOR-DESIGN.md written. Noted for the owner: the recording design records screen output only, while master prompt section 17 asks for PTY input and output | |
| 2026-12-10T14:53Z | design/security/THREAT-MODEL.md, design/api-contracts/ (overview, openapi.yaml with 221 operations, WebSocket contracts), design/deployment/DEPLOYMENT-ARCHITECTURE.md written. openapi.yaml: YAML parses; checked against the OAS 3.1 JSON Schema by the agent | |
| 2026-12-10T14:53Z | Reconciled four disagreements between stage D files, each to the safer choice: vault in its own process from M15; key import sealed to the vault so the Hub never sees it; second factor built by M15 at the latest; knowledge routes under /api/v2/orgs/{org_id} | SSH-VAULT.md, CONTROL-PLANE.md, SECOND-BRAIN-INTEGRATION.md edited |
| 2026-12-10T14:56Z | design/database/ six files written (PostgreSQL 18 with pgvector 1.0.0 as candidates, read from official pages today; to be re-checked in M13). Settled the database/data-plane differences (partition by receive time; batch roots plus partition digest; stream field names). All relative links in design/ and docs/milestones/M11 resolve | stage D files complete |
| 2026-12-10T15:29Z | Owner reviewed stages A-D and decided Q1-Q6, retention, roadmap order, roles, targets, orchestrator scope and stage F isolation: recorded as OD-1 to OD-12 | design/ARCHITECTURE-DECISIONS.md |
| 2026-12-10T18:43Z | All nine stage E/F agents stopped at the account usage limit before writing anything; no docker resource was created. Restarting them in batches of three | |
| 2026-12-10T18:55Z | Applied OD-1..OD-12 across 31 design documents (link check 0 broken; name check PASS; openapi parses). Threat model aligned with the two stage D settlements. Seven new questions Q7-Q13 recorded with proposals | |
| 2026-12-10T18:58Z | Stage E: 13 web orchestrator boards written (design/ui-ux/v2/project/V2-Orch-*.dc.html) with their canvas part | |
| 2026-12-10T18:59Z | Stage E: 14 ecosystem flow, state and design-system boards written (V2-Eco-*, V2-State-*) | |
| 2026-12-10T19:10Z | Stage E: 13 web infrastructure boards written (V2-Web-*) | open question: how a Mode A host key is shown (128-bit grouped hex vs OpenSSH SHA256 base64) |
| 2026-12-10T19:16Z | Stage E: 14 desktop boards written (V2-Win-*, V2-Linux-*, V2-Mac-*). Noted: the v1 Main board offers "Always for cargo test", which OD-11 rules out; v2 drops it. Started stage F core verification (no execution) | |
| 2026-12-10T19:17Z | Stage E: 18 administration boards written (V2-Admin-*). Started stage F PostgreSQL prototype | |
| 2026-12-10T19:24Z | Stage F core: 0.1.23 archives (Linux x86-64, aarch64, Windows x86-64) and 0.1.22 downloaded and verified against the manifests and the repository pins (all PASS); archives inspected statically; no binary executed. Execution tests BLOCKED (B1). New risks R6 (no switch for OSC 7577 resume) and R7 (PATH order) | evidence/stageF-core/ |
| 2026-12-10T19:25Z | Stage E: 20 mobile boards written (Android 7, iOS 4, tablet 4, Wear OS 5). All six board groups done: 92 boards | |
