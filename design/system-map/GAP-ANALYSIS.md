# OpTermix gap analysis: today against the TO-BE

Written 2026-12-10 for Milestone 11, stage C. For each module of [TO-BE.md](TO-BE.md) (ids C1 to
X5), it names today's nearest building block, the gap, its size, what it depends on, its risks and
its target milestone (M12 to M30, master prompt section 29). Section 2 checks the roadmap's
dependency order. Section 3 lists the ten largest risks to the whole programme.

Nothing was built, run or tested for this file. Every status comes from the stage A and B files
cited; their test results are recorded ones with the dates given there. The TO-BE is a proposal,
so every "gap" below is a gap to a proposal. The owner answered Q1 to Q6 and the open proposals on
2026-12-10 (OD-1 to OD-12 in [../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md)); this
file is aligned with them, and OD-8 confirms the reordering of section 2.1.

**Short forms.** FEM = [../audit/FEATURE-EVIDENCE-MATRIX.md](../audit/FEATURE-EVIDENCE-MATRIX.md),
TD = [../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md),
SGA = [../audit/SECURITY-GAP-ANALYSIS.md](../audit/SECURITY-GAP-ANALYSIS.md),
CBA = [../audit/CODEBASE-AUDIT.md](../audit/CODEBASE-AUDIT.md),
PPM = [../audit/PLATFORM-PARITY-MATRIX.md](../audit/PLATFORM-PARITY-MATRIX.md),
EAC = [../orchestration/EXISTING-AGENT-CAPABILITY-AUDIT.md](../orchestration/EXISTING-AGENT-CAPABILITY-AUDIT.md),
UCM = [../upstream/UPSTREAM-COMPATIBILITY-MATRIX.md](../upstream/UPSTREAM-COMPATIBILITY-MATRIX.md),
USR = [../upstream/UPSTREAM-SECURITY-REVIEW.md](../upstream/UPSTREAM-SECURITY-REVIEW.md),
DT = [../references/DOCUMENT-TRACEABILITY.md](../references/DOCUMENT-TRACEABILITY.md),
BMP = [../branding/BRAND-MIGRATION-PLAN.md](../branding/BRAND-MIGRATION-PLAN.md).
`:n` is a line in that file.

**Sizes.** S = a small addition to one component. M = one component, or a new module inside the
Hub. L = several components (Hub, machines and clients), or a data migration. XL = a new
subsystem across many components, or a new platform.

## 1. Gap per module

### 1.1 Control plane

| Id | Nearest today | Gap | Size | Depends on | Risks | Milestone |
|---|---|---|---|---|---|---|
| C1 Identity and sessions | owner sign-in, sessions, step-up, sign-in limits: IMPLEMENTED AND VERIFIED (FEM:67-72) | one account by construction (TD:42); sessions carry no person (TD:43); actor is the literal `owner` (TD:45); no passkey or MFA (SGA:32); no service identities | L | PostgreSQL (D-stores), C2 | the live owner must still sign in after migration; MFA lock-out | M13 people and sessions; M17 passkeys |
| C2 Tenancy | nothing; Hub settings are one global row (TD:47) | organizations, clients as groups and as independent client organizations (OD-4), workspaces, projects, memberships, invitations, organization switcher in every app; invitations are DESIGN ONLY (FEM:285) | L | C1 | two client models to keep isolated (OD-4); "workspace" against "space" (SC-4) | M13 data; M17 invitations and screens |
| C3 Authorization | phone route allow-list (CBA:158-159); desktop policy switches (SGA:59); step-up | roles, machine grants, the seven-step chain, audience filter on every event (TD:48), row-level security, revocation propagation | XL | C1, C2, C5, C8 | built after the vault and relay that it must govern (section 2); per-event filtering cost | M14 (OD-8) |
| C4 Device registry and pairing | desktop and phone pairing, device list, revoke, key rotation (FEM:73-74, 83-87) | devices per person; two device tables (TD:94); Admin approves members' devices; kinds for watch, iOS, macOS; device capability classes | M | C1, C3 | invalidating paired devices: signed prefixes cannot change (TD:185) | M13 mapping; M17 per person |
| C5 Machine registry | one registry with live state, rename, identity safety: IMPLEMENTED AND VERIFIED (FEM:94-96) | no organization or client column (TD:95); groups, tags, favourites (FEM:291); add from desktop or Android (FEM:99); edits only on the web (PPM:126); local-mode import (FEM:233) | L | PostgreSQL, C2, C8 | wrong merges of machine identity (ADR-19 rules must hold) | M14 |
| C6 Machine enrollment | a connector pairs only as kind Desktop after a typed code (PPM:52) | enrollment requests, single-use tokens, administrator approval, machine keys, capability restriction (FEM:290) | M | C5, C3, D2 | a leaked token; installs the client did not authorize | M16 |
| C7 Credential vault | host-key confirmation (FEM:117); keys placed by hand in the `home` volume, not backed up (TD:125) | the whole vault: key-encryption key, lifecycle, import of an existing key with explicit authorization and key selection, SSH config import, password-based onboarding then passwordless access (OD-2), jump hosts, never-export rules (FEM:288) | L | C3 (`vault_use`), D2, D7 (encrypted backups first, TD:124), E3 | Hub compromise becomes compromise of every machine (SGA:92); a lost key-encryption key loses all credentials | M15 |
| C8 Sync engine | `rea-sync.v1` with snapshot and resume, op-id de-duplication, preference compare-and-set: IMPLEMENTED AND VERIFIED (FEM:204-205, 214); tombstones and capability announcement partial (FEM:207-208) | event ring in memory, new epoch at each start (TD:104); no client offline queue (FEM:206); no audience; durable cursors (FEM:292) | L | PostgreSQL, C3 | reverses ADR-17; a queue that carries more than metadata would break the no-replay rule | M14 |
| C9 Policy store | desktop `policy.json`; Hub switches for connectors and phones (SGA:59, 77) | versioned policies per organization, client and machine: recording, retention, approval, connector | M | C2 | a policy the machine cannot enforce gives false assurance | M17; recording policies M19 |
| C10 Administration and updates | "Check GitHub" button (FEM:266); upgrade and rollback by `install.sh` (FEM:240) | upstream lock and its CI checks; Settings › Updates › Runtime & Dependencies (design in `../upstream/UPSTREAM-INTEGRATION-PLAN.md` sections 2, 6); Instance Administrator (OD-9) | M | E1 | version literals in about 40 places drift (TD:154) | M12 lock and screen; M17 admin API |

### 1.2 Orchestration plane

| Id | Nearest today | Gap | Size | Depends on | Risks | Milestone |
|---|---|---|---|---|---|---|
| O1 Provider registry | agent catalogue and install detection: IMPLEMENTED AND VERIFIED (FEM:183); Delegate dialog switches (EAC:355-365) | capability declaration per provider and version; no verified adapter (EAC:379) | L | E7 | providers change output without notice; invented capabilities | M21 |
| O2 Task store and queue | nothing: a launch leaves no record (EAC:371) | tasks, twelve states, priorities, concurrency limits, history | L | PostgreSQL, C3, D1 | history confused with a queue | M22 |
| O3 Scheduler | a person picks one machine (EAC:374) | machine selection, resource availability, timeouts | M | O2, C5 health | work placed on a machine without a grant | M22 |
| O4 Workflow engine | upstream parent and child, `send`, `wait --children`, templates (EAC:363) | DAG, dependencies, parallel and sequential steps, templates, aggregation | L | O2, O3, O6 | runaway fan-out | M22 DAG; M23 templates |
| O5 Execution leases and recovery | op ids with stored answers, connector de-duplication, "outcome unknown" never resent (EAC:358-359); input leases as a pattern (EAC:360) | durable execution leases, heartbeat expiry, fencing tokens, checkpoints, reconcile-before-retry (EAC:375-377) | L | O2, E4, E1 (resume needs core 0.1.23) | double execution of a non-idempotent step | M22 leases; M23 recovery |
| O6 Approval service | answer bound to one prompt, one-shot, test adapter only; answering DISABLED BY CONFIGURATION (FEM:188; EAC:361); inbox in memory (TD:105) | durable approvals scoped to user, agent, task, machine, action and expiry; inbox on every client | L | O2, C3, D2, E7 | approving the wrong prompt; approvals on a watch screen | M22 (proposal of section 2.1, confirmed by OD-8) |

### 1.3 Execution plane

| Id | Nearest today | Gap | Size | Depends on | Risks | Milestone |
|---|---|---|---|---|---|---|
| E1 `optermix-core` | herdr-core 0.1.22 pinned and COMPATIBLE; 0.1.23 UNTESTED (UCM:19-20) | thin adapter; one lock file; 0.1.23 with a policy for self-restarting programs (USR:103) | M | upstream lock (C10) | upstream drift; unsigned upstream (USR:98-99) | M12 |
| E2 Execution gateway | Hub core, `rea-terminal.v2` relay; watch and control IMPLEMENTED AND VERIFIED (FEM:151, 153) | grant check per stream; recording tap; carriage for Mode B | M | C3, D4, E5 | a stream opened past a revoked grant | M14 grants (OD-8); M19 recording |
| E3 Mode A: centralized SSH | Hub-SSH IMPLEMENTED AND VERIFIED (FEM:108); SSH credentials NOT IMPLEMENTED (FEM:118); weak v1 routes still mounted (TD:116) | credentials lent by the vault; passwordless provisioning; jump hosts; diagnostics | M | C7 | the v1 routes bypass every new check until removed | M15 (v1 routes closed in M14, TD:116) |
| E4 Machine link | `optermix-connector` (CBA:65); policy and kill switch DISABLED BY CONFIGURATION (FEM:106-107); connections off in both shipped Compose files (PPM:122) | headless run mode; machine key apart from device key (SC-6); Linux service package; enrollment; durable outbox | L | C6, D1 | breaking existing paired desktops; a compromised Hub can do what each machine allows (SGA:59) | M16 |
| E5 Mode B relay | NOT IMPLEMENTED (FEM:111); relaying was rejected in ADR-19 | allow-listed byte relay per grant (SC-5) | M | E4, C7, C3 | a pivot into a private network | M16 |
| E6 File and Git operations | web Files and Git on Hub machines, desktop panels: IMPLEMENTED AND VERIFIED (FEM:165, 167, 174, 176); writes on desktops DISABLED BY CONFIGURATION (FEM:166, 175) | grant checks; activity events; Android (FEM:168, 177) | M | C3, D1 | repository hooks run from the browser (CBA:438) | M14 grants (OD-8); M18 events; M25 Android |
| E7 Provider adapters | launch and OSC 7501 status: IMPLEMENTED AND VERIFIED (FEM:184-185); no verified answer adapter (CBA:441) | prompt, tool-call, usage and approval capture per provider (FEM:300-301) | XL | O1, D1, D5 | secrets inside prompts; provider churn | M21 |
| E8 Activity capture | connector `audit.jsonl` (FEM:224); Hub audit rows (FEM:222) | shell hooks (Bash, Zsh, PowerShell), PTY recorder, local redaction, SQLite outbox (FEM:297-298) | L | D1, C9, D5 | the shipped welcome screen promises typing is not stored (DT:235) | M19 |
| E9 NAS collectors | nothing (FEM:304) | read-only collectors per NAS platform; capability matrix | L | E4, C7, C3, D1 | pressure to grant root or the Docker socket | M20 |

### 1.4 Activity and data plane

| Id | Nearest today | Gap | Size | Depends on | Risks | Milestone |
|---|---|---|---|---|---|---|
| D1 Event ingestion | nothing durable; sync events in memory (TD:104) | envelope, idempotent receipt, sequence, occurred and received times, clock skew (FEM:295) | L | PostgreSQL, C1 actor ids | invented attribution; out-of-order events | M18; contract and endpoint by M16 (confirmed by OD-8) |
| D2 Security audit log | Hub audit table IMPLEMENTED AND VERIFIED (FEM:222): rows without id, free-text detail (TD:96), never pruned (TD:113), readable only as the last 20 rows (TD:114) | typed, append-only, tamper-evident log; queries for Auditor; old rows migrated as opaque text | M | PostgreSQL, C1 | the vault ships before tamper evidence exists | M13 minimal tamper-evident chain (OD-8); M18 full log |
| D3 Activity store | nothing (FEM:295) | operational events, partitions, queries by client, machine, device, date | L | D1 | volume growth | M18 |
| D4 Recording service | nothing (FEM:298) | output-only recorder in the first release (OD-6), off by default (OD-1); encrypted object or NAS storage (OD-3); access, retention, integrity, export | L | E8, C9, D5, C3, object storage | recording misuse (SGA:105) | M19 |
| D5 Redaction | nothing (FEM:299) | suppression and redaction before indexing and export, with stated limits | M | none | a false sense of safety | M19, before M21 and M26 |
| D6 Retention and deletion | none: audit never pruned (TD:113), pairing rows never deleted (TD:98) | retention policies with the OD-7 defaults; hot, warm and cold storage; export; authorized deletion; quota monitoring and warnings; Keep Forever archive; deletion propagation to summaries, embeddings, recordings and indexes (FEM:296) | M | C9, D2, D3 | deleting security records outside policy | M13 audit and pairing; M18 activity |
| D7 Backup and recovery | manual backup IMPLEMENTED AND VERIFIED (FEM:241); unencrypted, holds `hub.key`, misses `home` (TD:123-125) | scheduled, encrypted backups; point-in-time recovery; restore drills (FEM:313); RPO 15 min, RTO 60 min targets (OD-10) | M | PostgreSQL, object storage | a backup becomes the easiest way to steal keys (SGA:104) | M13, before M15 |

### 1.5 Knowledge plane

| Id | Nearest today | Gap | Size | Depends on | Risks | Milestone |
|---|---|---|---|---|---|---|
| K1 Indexer | nothing (FEM:306) | chunks, embeddings, model metadata, permissions on every chunk | L | D3, D5, C3, pgvector | stale permissions on old chunks | M26 (schema fields M13, SGA:106) |
| K2 Search | nothing | hybrid full-text and vector search, filtered before ranking | L | K1, C3 | RAG leakage across clients (SGA:106) | M26 |
| K3 Journals and summaries | nothing | journals, troubleshooting records, labelled as generated, linked to sources | M | K1, K2, optional local model | a summary read as evidence | M26 |
| K4 Knowledge API and exports | nothing | REST, webhooks, Markdown and JSON export, deletion propagation | M | C1 service identities, D6 | exports outlive deletions | M26 |
| K5 MCP server | nothing (FEM:307) | read-only tools of master prompt section 22 | M | K2, C1 | prompt injection through retrieved text (SGA:98) | M26 |

### 1.6 Clients

| Id | Nearest today | Gap | Size | Depends on | Risks | Milestone |
|---|---|---|---|---|---|---|
| X1 Web app | main flows verified in three browsers (PPM:44); admin pages DESIGN ONLY (DT:105-113) | screens for every new module | L | each module | features with an API but no screen cannot be accepted | every feature milestone; M24 |
| X2 Desktop apps | Windows and Linux ship (PPM:45-46); other machines' terminals open in a browser (FEM:152); macOS nothing (PPM:47) | native remote terminals; add a machine to the Hub; macOS app | XL | C5, C3, E2 | upstream-sync conflicts in the fork | M24; macOS M25 |
| X3 Phone and tablet apps | Android watches, types, gets notifications (PPM:48-49); cannot start, browse files or use Git (PPM:127); iOS nothing (PPM:50) | parity with the web for authorized actions; iOS app | XL | C3, O6 | Apple signing placed in M30 (section 2) | M25 |
| X4 Wear OS | nothing (PPM:51) | notifications, status, counters, scoped approvals | L | O6, X3 | an approval decided on a small screen without context | M27 |
| X5 `opx` CLI | nothing; name planned for release R2 (BMP:182) | a CLI under a person's session | M | C1 | tokens stored in shell history | M12 name; M24 functions |

## 2. Roadmap dependency check

The owner asked that the dependency order be validated before implementation (master prompt
section 29), and that identity, authorization, tenant isolation and event contracts be introduced
when first required. These milestones need something the roadmap delivers later:

| # | Milestone | Needs | Roadmap delivers it in | Why it matters |
|---|---|---|---|---|
| 1 | M14 sync | authorization-aware event filtering (master prompt section 11) needs roles and grants (C3) | M17 | the audience model decides the sync design; added later it means redoing it (TD:48) |
| 2 | M15 vault | the `vault_use` grant (C3) | M17 | without it any session that may sign in may use every credential |
| 3 | M15 vault | a tamper-evident record of vault use (D2) | M18 | threat 2 is closed "by M15 (vault isolation), M18 (tamper evidence)" (SGA:92) |
| 4 | M15 vault | encrypted, scheduled backups (D7) | M28 ("disaster recovery") | TD:124 places encryption "by M15 at the latest"; SGA:104 rates backups Critical once a vault exists |
| 5 | M16 enrollment and relay | administrator approval by role, relay allow-list per grant (C3) | M17 | step 6 of master prompt section 13 is an administrator decision |
| 6 | M16 headless agent | heartbeats and activity events reaching the Hub (D1) | M18 | step 9 of master prompt section 13 |
| 7 | M22 distributed tasks | scoped approvals (O6) for agents that ask before acting | M23 | tasks would run for a milestone with no approval record (threat 7, SGA:97) |
| 8 | M25 iOS and macOS | Apple signing and a macOS build runner; no CI job runs on macOS today (PPM:47) | M30 (signed distribution) | an iOS app cannot be installed on a device for testing without signing |
| 9 | M17 several people | a decision on separating people who share the Hub's OS user (TD:49) | not placed | TD:49 says "decide in M13, build by M17" |
| 10 | M12 to M28 | blocking dependency scanning and an SBOM (master prompt section 27) | M28 | the desktop lockfile audit only warns (TD:164) |

Not inversions, but noted: acceptance tests 1 and 2 (add a machine on a desktop or phone, open
it elsewhere) need the desktop and Android work of M24 and M25, so they cannot pass in M14
(PPM:120); and object storage (master prompt section 26) has no milestone of its own: it is first
needed in M19.

### 2.1 Proposed reordering

The owner's numbering is kept. Work moves between milestones; nothing is dropped.

| Milestone | Change (proposal; confirmed by OD-8) |
|---|---|
| M12 | adds: blocking dependency scanning and an SBOM for every lockfile (row 10) |
| M13 | adds: a minimal append-only, hash-chained security audit log (D2); scheduled, encrypted backups (D7); retention for audit and pairing rows; the decision on shared OS users (row 9) |
| M14 | adds: the authorization engine of M17 (roles, machine grants, the chain, audience filtering), used by one person until M17; closing the v1 machine routes; adding a machine from the desktop app |
| M15 | unchanged; can now rely on `vault_use`, the audit log and encrypted backups |
| M16 | adds: the event envelope v1 and an idempotent ingestion endpoint (D1) for heartbeats and machine events |
| M17 | keeps: several people, invitations, client workspaces, per-person devices, passkeys and MFA, measured revocation; the engine itself is already in M14 |
| M18 | keeps: the full activity store, Auditor queries and migration of old audit rows; builds on the D1 and D2 of M13 and M16 |
| M19 | adds: object storage as the first user of it |
| M22 | adds: the core of O6 (approval record, scope, expiry, deny by default) |
| M23 | keeps: checkpoints, recovery, templates, analytics, the approval inbox on every client |
| M25 | adds: Apple developer setup, signing for test installs, a macOS CI runner |
| M28 | keeps: hardening, performance and disaster-recovery drills, not first introductions |

The alternative was to renumber: move M17 before M15. The owner chose the reordering above with
the numbers kept (OD-8): M13 PostgreSQL, tenant identities, database-level isolation, minimum
tamper-evident audit chain, encrypted backup foundation; M14 authorization engine, role
enforcement, machine grants, authorization-aware sync; M15 SSH vault with key import and
passwordless SSH; M16 connector relay and standalone machine enrollment; M17 full multi-user
management, invitations, client workspace administration; M18 advanced activity intelligence; M19
command auditing and terminal session recording; M28 final security hardening and
disaster-recovery validation. Security controls are never postponed past the features that depend
on them.

## 3. Top 10 risks to the programme

| # | Risk | Evidence | Effect if it happens | Mitigation (proposal) |
|---|---|---|---|---|
| 1 | Authorization arrives after the features it must govern | section 2 rows 1, 2, 5; every signed-in client receives everything today (TD:48) | cross-tenant leaks of metadata, output or search results (threat 4, Critical, SGA:94) | build C3 in M14; one audience model for sync, activity and search |
| 2 | Migration of the live Hub from SQLite to PostgreSQL | 332 inline statement sites (TD:82); SQLite-based rollback (TD:88); identities must not be regenerated (master prompt section 15) | lost owner account, paired devices or machine identities; no clean rollback after PostgreSQL writes | fixtures-only prototype in M11; staged cutover with write freeze; drills on copies |
| 3 | The vault concentrates every SSH credential in the Hub | SGA:92 (Hub compromise, Critical); keys today outside any product control (TD:125) | one Hub compromise reaches every machine | separate key-encryption key; narrow vault interface; credentials lent per connection; tamper-evident use log |
| 4 | People sharing one OS user on Hub-owned machines | TD:49 | roles in the database do not stop one person reading another's shell | decide in M13; until then grant a Hub-owned machine to one client only (TO-BE section 9) |
| 5 | Recording and prompt history reverse a shipped privacy promise | SD-2; welcome screen promise (DT:235) | loss of trust; secrets in recordings; client consent disputes | OD-1: structured history only after an explicit workspace setup authorization; full recording off by default and output-only (OD-6); no keystroke logging; visible indicator; redaction before indexing; change the promise text before the first recording |
| 6 | Upstream runtime drift and integrity | desktop installs an unpinned latest core (USR:92-94); no upstream signatures or advisories (USR:98-99) | a malicious or broken core on users' machines | upstream lock in M12; pinned archives with hashes; daily monitor |
| 7 | Orchestration over unreliable agents and untrusted text | no verified approval adapter (CBA:441); prompt injection (SGA:98) | repeated destructive actions; an agent steered by repository or log content | reconcile before retry; scoped approvals in M22; retrieved text never becomes an action |
| 8 | Breadth: three platforms with no code and no build host | macOS, iOS, Wear OS: nothing (PPM:47, 50, 51) | M25 and M27 slip and pull M29 and M30 with them | Apple setup in M25; Wear limited to notifications and approvals |
| 9 | Evidence debt | 12 of 13 Hub suites and the desktop script tests are not run by CI (TD:161-162); most security PASS results date from 2026-11-28 (SGA:12-17) | "evidence before done" cannot be met; regressions pass unseen | bring the hand-run suites into CI in M12 |
| 10 | Rebranding items that cannot be transparent | CasaOS app id, Compose volumes, key-store ids, signed prefixes (BMP:166-175, BMP:187-213; TD:185) | live installs lose data or paired devices | rename only what the plan marks safe; the rest stays (SD-5) |

Open questions Q1 to Q6 were answered by the owner on 2026-12-10 (OD-1 to OD-6); the answers
changed modules C2 (OD-4), C7 (OD-2), D4 and D6 (OD-1, OD-6, OD-7) and the deployment (OD-3), as
written above.
