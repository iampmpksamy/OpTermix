# OpTermix target threat model

**Status: PROPOSAL, NOT BUILT.** Written 2026-12-10 for Milestone 11, stage D. Nothing in this
file exists in the product unless a line says "today" and cites the code. No test was run for this
file; every test result named is a recorded one, with its date and source. **Corrected 2026-12-11:** section 12 adds orchestrator threats T17 to T23 from the M11 final corrections.

It answers master prompt section 27 for the target of [../system-map/TO-BE.md](../system-map/TO-BE.md)
(module ids C1 to X5). It builds on, and does not replace, today's threat table
([../../docs/ECOSYSTEM-SECURITY.md](../../docs/ECOSYSTEM-SECURITY.md), rows 1 to 42, tests TM-01 to
TM-42, accepted risks AR-1 to AR-7) and the gap list
[../audit/SECURITY-GAP-ANALYSIS.md](../audit/SECURITY-GAP-ANALYSIS.md) (written SGA; its threat
numbers 1 to 16 are the threat numbers used here). Milestones are those of master prompt section 29;
where the moves proposed in [../system-map/GAP-ANALYSIS.md](../system-map/GAP-ANALYSIS.md) section
2.1 change one, the row says "(moved, proposal)".

Companion files written in parallel in stage D, referred to by name: in `design/architecture/`
CONTROL-PLANE.md (identity, MFA, grants), SSH-VAULT.md, SYNC-ENGINE.md, REMOTE-AGENT.md
(enrollment), DATA-PLANE.md, NAS-MANAGER.md; `design/database/POSTGRESQL-SCHEMA.md` (roles,
row-level security); in `design/activity/` ACTIVITY-INTELLIGENCE.md, SESSION-RECORDING.md,
COMMAND-AUDITING.md; in `design/knowledge/` SECOND-BRAIN-INTEGRATION.md and MCP-SERVER.md;
`design/orchestration/ORCHESTRATOR-DESIGN.md`; and in this stage's own set
[../api-contracts/API-OVERVIEW.md](../api-contracts/API-OVERVIEW.md),
[../api-contracts/WEBSOCKET-CONTRACTS.md](../api-contracts/WEBSOCKET-CONTRACTS.md),
[../deployment/DEPLOYMENT-ARCHITECTURE.md](../deployment/DEPLOYMENT-ARCHITECTURE.md).

Two points where this file asked for more than a companion file were **settled by the stage
lead on 2026-12-10, to the safer choice**, and the companion files were changed to match:
(1) **vault process**: the vault is its own process from M15 (SSH-VAULT.md section 10), because
the new AR-3 wording "never the private keys" (section 7) holds only then; (2) **second factor**:
TOTP and recovery codes are built by M15 at the latest, before the vault holds a real key
(CONTROL-PLANE.md section 3.1); passkeys stay in M17.

## 1. What this file decides, and what it leaves open

Decides (pending the owner, except where an owner decision OD-1 to OD-12 or Q7a to Q14 (2026-12-11) of
[../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md) already settles a point; those are
cited where they apply): the asset list; the trust zones; one control set per threat with its
milestone; the controls of section 27 with the milestone where each lands; the new wording of the
accepted risks that the target changes; the rule that every milestone carries security work.

Leaves open: the vault's internal key hierarchy (SSH-VAULT.md section 4); the database role
layout (POSTGRESQL-SCHEMA.md); the redactor's patterns and measured miss rate
(SESSION-RECORDING.md); the approval scopes in detail (ORCHESTRATOR-DESIGN.md section 12);
library and version choices ("to be chosen in M13 after checking the official support policy").

## 2. Rules that do not change

These come from the stage D brief and today's design. Every control below must keep them.

1. Typed input, prompts, approvals, file writes and commits are never queued or replayed after a
   reconnection (today: TM-23, `docs/ECOSYSTEM-SECURITY.md:63`).
2. Recorded history (activity, recordings, prompts, knowledge) is never an executable queue.
3. No raw private key leaves the vault, or reaches a client, log, API answer, embedding or export.
4. A machine's own policy switches are the last word (today: `protocol/rea-protocol/src/wire_connector.rs:239-284`).
5. Revocation acts on open connections, not only on the next request.
6. Content from repositories, logs, AI answers and knowledge entries is untrusted data. It never
   becomes an action without policy validation and, where the policy says so, an approval.
7. Evidence before "done": a control is done when its named test has a recorded pass.

## 3. Assets

| # | Asset | Where it lives (target) | Why it matters | Today |
|---|---|---|---|---|
| A1 | Execution on machines (cores, shells, agents) | each machine's core (E1) | whoever drives it runs code as that OS user | `docs/ECOSYSTEM-SECURITY.md:13` |
| A2 | SSH credentials | vault (C7), ciphertext in PostgreSQL, key-encryption key outside it | open every Mode A and Mode B target | none; keys placed by hand in the `home` volume (SGA:113-115) |
| A3 | Vault key-encryption key (KEK) | vault process secret file; never in the database; backed up only wrapped to an offline recovery key (SSH-VAULT.md section 4, DATA-PLANE.md section 9) | opens A2 | none |
| A4 | Hub identity key `hub.key` | Hub data volume, 0600 | poses as the Hub to every paired device and machine | `deployment/self-host/backup.sh:5-7` |
| A5 | Device and machine private keys | OS keystore, Android Keystore, machine keystore or 0600 file | prove a device or machine | `docs/ECOSYSTEM-SECURITY.md:14` |
| A6 | People's credentials: password hashes, passkey public keys, TOTP seeds, recovery-code hashes, session token hashes | PostgreSQL identity schema | sign-in as a person | password hash and sessions only (SGA:31-33) |
| A7 | Tenancy and authorization data: memberships, roles, grants, policies | PostgreSQL | a changed row grants access | none (`gateway/src/db.rs:31`, one owner) |
| A8 | Security audit log | PostgreSQL, hash-chained, anchored outside | evidence of who did what | plain rows (SGA:136-138) |
| A9 | Activity records, command history, AI prompts and answers | PostgreSQL activity schema | hold secrets and client data | none (SD-2) |
| A10 | Terminal recordings | encrypted object storage (D4) | full screen and input history | none |
| A11 | Knowledge chunks and embeddings | PostgreSQL with pgvector (K1) | carry text of A9 in another form | none |
| A12 | Backups | off-host backup target (D7) | a copy of A2 to A11 | unencrypted, hold `hub.key` with the database (SGA:303-311) |
| A13 | Orchestration state: tasks, approvals, execution leases | PostgreSQL (O2, O5, O6) | a forged approval runs an action | none |
| A14 | Build and release pipeline, upstream lock | GitHub, CI, `upstream/upstream-lock.toml` (proposal) | a tampered artifact runs everywhere | lockfiles; unsigned releases (SGA:375) |
| A15 | Service identity tokens (Second Brain, MCP) | the integration; Hub keeps hashes | read access to knowledge | none |

## 4. Actors

| Actor | Trust | Can do by design |
|---|---|---|
| Instance Administrator | full on the Hub host (OD-9, confirming SC-2) | Hub settings, backups, updates; no access to confidential client content without a membership and grants; emergency access only as an explicit, time-limited, audited action visible to the organization (OD-9) |
| Organization Owner, Administrator, Operator, Viewer, Auditor of an organization | per role, per grant (TO-BE section 10); the Organization Owner does not bypass machine grants (OD-9) | what the authorization chain allows (TO-BE section 9) |
| Restricted Service Identity | read scopes only | knowledge and activity reads listed in its token |
| Paired device (browser, desktop, phone, tablet, watch) | the person's, narrowed by device class | today: phones limited to `gateway/src/mobile.rs:56-76` |
| Enrolled machine (connector or headless agent) | untrusted input source | sends facts and events about itself only |
| AI agent program on a machine | untrusted; runs with the OS user's rights | whatever its OS user and the grant allow |
| Hub-host local user or container | outside OpTermix control | today AR-7 |
| TLS terminator (Cloudflare edge, Caddy, Tailscale) | trusted for confidentiality (AR-1) | sees cookies and passwords |
| Upstream (Herdr releases), dependency registries | untrusted until verified | ship code that runs everywhere |
| External attacker | none | anything reachable from the Internet |

## 5. Trust boundaries

```mermaid
flowchart LR
  subgraph Z0["Z0 Internet"]
    ATT["Any client"]
    UP["Upstream releases and registries"]
  end
  subgraph Z1["Z1 Edge: TLS terminator, AR-1"]
    TLS["Cloudflare Tunnel, Caddy or Tailscale"]
  end
  subgraph Z2["Z2 Hub host, Compose project"]
    HUB["optermix-hub process"]
    VLT["Vault process, holds KEK"]
    subgraph Z3["Z3 Internal network, never published"]
      PG[("PostgreSQL + pgvector")]
      OBJ[("Encrypted object storage")]
    end
    BK["Backup job"]
  end
  subgraph Z4["Z4 Machines"]
    LNK["Connector or headless agent: local policy, kill switch"]
    CORE["Core and shells as the OS user"]
    AG["AI agent programs"]
  end
  subgraph Z5["Z5 Targets reached by SSH"]
    TGT["SSH servers and NAS"]
  end
  subgraph Z6["Z6 User devices"]
    DEV["Web, desktop, phone, tablet, watch, CLI"]
  end
  DEV -->|"HTTPS, WSS: session or signed request"| TLS
  ATT --> TLS
  TLS -->|"loopback or private network"| HUB
  LNK -->|"outbound WSS, mutual keys"| TLS
  HUB -->|"local socket, sign requests only"| VLT
  HUB --> PG
  HUB --> OBJ
  BK -->|"encrypted copy, off host"| PG
  LNK --> CORE
  CORE --> AG
  HUB -->|"SSH, key never leaves the vault"| TGT
  UP -.->|"only through the upstream lock and CI"| HUB
```

| Boundary | Trusted side | Untrusted side | Control (target) | Milestone |
|---|---|---|---|---|
| Z0 → Z1 | terminator | any client | TLS; new routes 404 by default (today TM-29); rate limits | today; M12 |
| Z1 → Z2 | Hub | requests from the terminator | session or signed request on every route; trusted-proxy list (today `gateway/src/proxy.rs:89-151`) | today; M14 |
| Z2 Hub → vault | vault | the Hub's requests | separate process with its own secret; asks scoped by grant, target and time; every use in the audit log; no "export key" call | M15 |
| Z2 → Z3 | PostgreSQL, object storage | Hub and worker processes | internal network only; one database role per run mode; row-level security the application role cannot bypass | M13 |
| Z4 → Z2 | Hub after mutual authentication | any dialer, any machine | today's handshake (`docs/SYNC-PROTOCOL.md:204-222`); events checked against the machine's own id and tenant | today; M16 |
| Z2 → Z4 | machine's local policy | the Hub's requests | typed op allow-list, default-deny capabilities, kill switch, local audit (today TM-09, TM-11) | today; kept |
| Z4 core → agent programs | — | agent output, repository files | the agent's rights are the OS user's; orchestrated actions go through approvals | M22 |
| Z2 → Z5 | Hub with a lent signature | remote hosts | host-key pinning (today TM-18); allow-listed targets per grant | today; M15 |
| Z6 → Z2 | Hub | devices | device class route lists (today TM-33); per-person devices | today; M17 |
| Z2 → external integrations | Hub | Second Brain, MCP clients, AI providers | service identities, read-only scopes, redacted data only | M26 |

## 6. Threats, controls and residual risk

Each threat lists its controls with the milestone that delivers each. "Test" names what closing it
must prove (SGA section 2 gives the gap behind each).

### T1. Credential theft (SGA threat 1, High)

| Control | Milestone |
|---|---|
| Keep: device keys non-exportable; the Hub stores public keys only (`gateway/src/mobile.rs:1-17`) | today |
| TOTP second factor and recovery codes for every person; step-up asks the second factor | M13 schema; built by M15 at the latest, before the vault stores a real key (settled with CONTROL-PLANE.md section 3.1) |
| Passkeys (WebAuthn) as sign-in and step-up | M17 |
| Vault with authenticated encryption; KEK outside the database (A3) | M15 |
| Machine enrollment tokens single use, short-lived, stored hashed (C6) | M16 |
| Service identity tokens hashed, scoped, expiring | M26 |
| Secret scan of logs, API answers, events, exports (TM-26 method, extended to every new store) | M13, then every milestone |

Residual: a phished password plus a phished TOTP code; a person's unlocked device. Test: a dump of
the database and the backup yields no usable key or session; MFA loss and recovery work per role.

### T2. Hub compromise (SGA threat 2, Critical)

| Control | Milestone |
|---|---|
| Keep: machine-side policy, kill switch and local audit (TM-11) | today |
| Vault as a separate process: the Hub asks it to sign an SSH authentication for one target under one grant; the private key never enters the Hub process. SSH-VAULT.md section 5 already lends by signature through an agent socket; this row adds that the socket's other end is another process and OS user, which SSH-VAULT.md section 10 leaves to "later" (owner decides) | M15 |
| Hash-chained security audit log; checkpoints signed with a separate audit signing key and written outside PostgreSQL (DATA-PLANE.md section 6); each backup manifest records the latest checkpoint | M13 minimal (OD-8); M18 full |
| Hub-owned machines granted to one client only until people sharing an OS user are separated (TO-BE section 9) | M13 decision, M17 |
| Separate secrets for `hub.key`, KEK, object-storage key, audit signing key, backup key, database passwords (TO-BE section 6; DATA-PLANE.md section 6) | M13 |

Residual: while compromised, the Hub can drive every machine within its local policy and ask the
vault for signatures for targets that have grants; it can read recordings and activity it decrypts.
This is the new AR-3 (section 7). Test: read access to the Hub's database and files alone yields
no private key; a machine refuses what its policy forbids; an edited or deleted audit row is
detected.

### T3. Malicious or compromised remote agents (SGA threat 3, High)

Controls: enrollment tokens single use and expiring, Admin approval with a human-verifiable
machine fingerprint of at least 128 bits, full public-key verification and pinning (OD-10; today's
pairing fingerprint is 64 bits, `protocol/rea-protocol/src/ids.rs:247-252`) (M16); bounded leases
so a machine cut off from the Hub fails closed (OD-10); every event an agent
sends is stamped by the Hub with the agent's own `machine_id` and organization, and actor fields it
reports are stored as "reported by machine", never as a verified identity (M16, `design/activity/`);
today's input hygiene kept: sanitized strings, size and rate limits, `core_id` binding (TM-08,
TM-15, TM-20, TM-21); revocation stops ingestion and closes the link at once (M16). Residual: a
compromised agent lies about its own machine. Test: an agent cannot write events for another
machine or tenant; a used token is refused.

### T4. Cross-tenant access (SGA threat 4, Critical)

Controls: organization id on every row, event, recording, chunk (M13, `design/database/`);
row-level security, application role neither owner nor BYPASSRLS (M13); the seven-step chain on
every route, socket and machine op, and audience filtering of every sync event and search result
(M14, OD-8); independent client organizations as separate tenants where a client needs its
own users, infrastructure and history, and an organization switcher that evaluates one
organization per request (OD-4, M13 schema, M17 administration); search filters before ranking
and counting (M26); one route-and-socket
list test "tenant B gets nothing of tenant A, counts included", in the manner of
`every_declared_mutation_refuses_a_cookie_without_csrf` (`gateway/src/api_v2.rs:1394`) (M14).
Residual: a bug in a policy expression. Test: the list test passes for every declared route.

### T5. Session hijacking (SGA threat 5, Medium)

Controls kept: `__Host-` cookie, HttpOnly, SameSite=Strict, hashed tokens, CSRF plus exact Origin,
30 s socket re-validation (`gateway/src/api.rs:161-188`; TM-12 to TM-14); phones hold no token
(TM-32). New: sessions bound to one person and one organization (M13); revocation removes the
revoked scope from open sockets within 5 s, 30 s at most under healthy connectivity (OD-10, M14); second factor on step-up (M13). Residual:
AR-1 (the terminator sees the cookie). Test: revoking a person closes their sockets within the
measured bound.

### T6. Replay attacks (SGA threat 6, High)

Controls kept: socket-bound connector challenge (TM-01), signed mobile requests with stored nonces
(TM-32), `op_id` de-duplication 24 h (`protocol/rea-protocol/src/limits.rs:83-84`), `issued_at`
15 s window for interactive ops (`limits.rs:81`). New: every durable queue item (sync offline
metadata queue, task, approval decision, ingested event) carries an id bound to principal, target
and expiry, refused after expiry or on a second use (M14 sync, M16 events, M22 tasks); approvals
bound by a hash over action, repository, branch, commit SHA, task, attempt, epoch, machine, workflow version and authorized actor, and invalidated by any change (M22 core, M23 full; T19). Rule 1 of section 2 forbids queueing input.
Test: a replay after a Hub restart is refused, as TM-32 proves for phones.

### T7. Unauthorized command execution (SGA threat 7, Critical)

Controls: the chain of TO-BE section 9 (M14); machine grants with separate `control`, `start`,
`files_write`, `git_write`, `tasks` capabilities, in the vocabulary of `design/architecture/CONTROL-PLANE.md` section 6 (M14); machine policy still the last word (today);
the orchestrator runs only through the same typed ops and grants as a person (M22); MCP and
knowledge routes have no path that executes (route list test, M26); the v1 machine routes that add
machines without step-up or host-key confirmation are closed (SGA:65; M14). Residual: AR-2 local
programs. Test: one negative test per link of the chain.

### T8. Agent prompt injection (SGA threat 8, High)

Controls: retrieved text is data; no retrieved instruction becomes an action without policy
validation (rule 6); an orchestrated task holds only the capabilities its grant gives; actions
outside the task scope need an approval addressed to a person (M22); knowledge answers to agents
are marked as untrusted and carry source ids (M26); no automatic "always allow" (today TM-24).
Residual: injection cannot be filtered, only contained (new AR-10). Test: planted instructions in a
fixture repository, log and knowledge entry cause no action outside the granted scope.

### T9. Malicious repository content (SGA threat 9, High)

Controls kept: no Files write to a dot path, Git read-only by default, no git in submodules (TM-19).
New: the open item 27(h) proof of concept closed or the combination Files-write plus Git refused by
policy (M12); test and build steps are `effectful` unless machine-verified isolation earns `read_only` (T17, M22); orchestrated runs in a repository run no program the repository names unless the
grant says so (M22). Residual: a person's own agent reading the repository. Test: the 27(h) PoC is
refused.

### T10. Sensitive transcript exposure (SGA threat 10, High)

Controls: full terminal recording off by default and output-only (OD-1, OD-6); no keystroke
logging and no recording of authentication input (OD-1); structured command and AI prompt history
only after an explicit workspace setup authorization (OD-1); sensitive-input suppression and redaction before
indexing or export with a measured miss rate (M19, `design/activity/`); recordings and prompt
bodies encrypted at rest under a key apart from the database (M19, M21); every read audited (M18);
retention (recordings 90 days, histories 5 years by default, OD-7) deletes every copy,
summary, embedding, index and export (M19); product sets `HISTFILE` handling for Hub
terminals (SGA:251-252; M13). Residual: redaction misses (new AR-8). Test: secret fixtures measured
against the redactor; no plaintext recording on disk.

### T11. Supply-chain compromise (SGA threat 11, High)

Controls: blocking dependency scans for every ecosystem (Cargo, npm, Gradle, bun, image), Android
dependency locking and verification metadata, images by digest, SBOM per artifact, provenance
attestation (M12, moved from M28, proposal); store signing (M30). Residual: a malicious release of
a locked dependency before an advisory exists. Test: the SBOM covers every shipped artifact; a
known-vulnerable fixture fails the build.

### T12. Malicious upstream updates (SGA threat 12, High)

Controls: the upstream lock is the only source of the core version; archives and binaries checked
against it everywhere; no `curl | sh`, no floating `latest`
([../upstream/UPSTREAM-INTEGRATION-PLAN.md](../upstream/UPSTREAM-INTEGRATION-PLAN.md) section 5);
runtime updates on the Hub only after the owner's approval through the admin API (C10) (M12).
Residual: upstream releases are not signed (NOT CONFIRMED, SGA:397). Test: a tampered archive fails
in build, CI, image and desktop.

### T13. Database compromise (SGA threat 13, High)

Controls: PostgreSQL never published, internal network (M13); roles per run mode; RLS; vault
ciphertext only (M15); CSRF tokens stored hashed instead of in plain text (SGA:293; M13); not on an
SMB share (master prompt section 14). Residual: a reader of a full dump sees activity metadata.
Test: a dump yields no vault plaintext and no usable session.

### T14. Backup compromise (SGA threat 14, High; Critical once the vault exists)

Controls: scheduled backups encrypted with a backup key kept off the Hub host (M13, OD-8);
recovery targets RPO 15 minutes, RTO 60 minutes (OD-10), validated in M28; the KEK and every other Hub key are in a backup only wrapped to a separate offline recovery key, so the backup key alone never opens the vault (DATA-PLANE.md section 9); restore drills on copies
(M13, then each milestone that changes a store). Residual: a stolen backup together with its key.
Test: a backup is unreadable without the off-host key; a restore passes end to end.

### T15. Recording misuse (SGA threat 15, High)

Controls: recording only by a policy at workspace, client, machine or session level under the
organization's master switch, and on client machines only by an authorized client-specific
policy (OD-1, M19); a visible
indicator on every client that shows the terminal, and in the machine's local status (M19); private
session mode (M19); access by role and audited (M18-M19); no path turns a recording into input
(rule 2); machine-side refusal: a machine whose local policy forbids recording is never recorded,
whatever the Hub policy says (M19). Test: no recording starts without policy and indicator.

### T16. RAG data leakage (SGA threat 16, High)

Controls: every chunk and embedding carries organization, client, machine, project and the source's
permission label (schema M13, indexer M26); search filters by the caller's audience before ranking;
redaction runs before indexing; deletion of a source removes its chunks (M26); local embedding
preferred, external providers only by an organization policy (M26); MCP read-only (M26). Test:
cross-tenant query fixtures return nothing, not even a count.

## 7. Accepted risks the target changes

The owner signed AR-1 to AR-7 on 2026-11-28 for M08 (`docs/ECOSYSTEM-SECURITY.md:138-146`). The
target changes the premise of some. Each row below must be **re-accepted by the owner** in the
milestone named, before the code that changes the premise is merged.

| Id | Signed premise | What the target changes | Proposed new wording | Re-accept in |
|---|---|---|---|---|
| AR-1 | the terminator already sees the owner's password | it sees every person's cookies and every tenant's traffic, and headless agents use the same path | "The TLS terminator is trusted for confidentiality for all tenants. Options: private network URL, Access with MFA, or channel-bound framing in a new protocol version." | M16 |
| AR-2 | same-user local programs can type past the lease | unchanged on desktops; on headless agents the service user is the boundary; on Hub-owned machines several people share one OS user | add: "On Hub-owned machines, people of one client only, until separated" | M13 |
| **AR-3** | "a compromised Hub has owner-level control within each desktop's enabled capabilities"; the Hub holds no secret that opens a machine (SGA:131-132) | the Hub will hold the vault, recordings, prompts and tenants' data | "While compromised, the Hub can act within each machine's local policy for every tenant, obtain SSH signatures from the vault for targets that have grants (never the private keys), and read activity, recordings and knowledge it can decrypt. Limits: local policy, kill switch, local audit, vault isolation, tamper-evident log, encrypted backups." | **M15, before the vault holds a real key** |
| AR-4 | the owner may approve an attacker's pairing | Admins approve members' devices | same risk, more approvers; the same fingerprint step for every approver | M17 |
| AR-5, AR-6 | core behaviour | AR-5 unchanged; **AR-6: the basis changes under core 0.1.23** (corrected 2026-12-11, section 13) | AR-5 unchanged; AR-6: see section 13 | AR-5 —; AR-6 **M12-S4**, before 0.1.23 is adopted |
| AR-7 | a local process on the Hub host can set the client-address header | more containers share the host (PostgreSQL, workers) | re-accept, or bind the proxy hop to a unix socket | M13 |

Proposed new accepted risks (pending the owner; not accepted by the 2026-12-11 architecture approval, section 13): **AR-8** redaction is imperfect (master prompt
section 17); **AR-9** recordings and prompts are encrypted at rest but readable by the Hub that
serves them (no end-to-end encryption); **AR-10** prompt injection is contained, not prevented;
**AR-11** actor fields reported by a machine are claims.

## 8. Required controls of section 27 and where each lands

| Control | Today | Lands in | What "done" proves |
|---|---|---|---|
| Least privilege | container non-root, read-only, `cap_drop: ALL` (`deployment/self-host/compose.yaml:63-71`); default-deny desktop capabilities except `view`, `layout_edit` (`protocol/rea-protocol/src/wire_connector.rs:260-264`) | M13 database roles per run mode; M14 grants (moved, proposal) | each role and grant refuses what it lacks (list tests) |
| TLS | terminator; connector TLS never skipped (SGA:46) | M13 internal network; TLS to PostgreSQL required when it is not on the same host | no plaintext hop leaves the host |
| Secure credential storage | keystores for device keys | M15 vault | dump test of T1 |
| MFA and passkeys | none (SGA:32) | M13 TOTP and recovery codes (proposal); M17 passkeys | enrolment, loss, recovery per role |
| Device revocation | immediate for links and phones (TM-07, TM-36) | M14 5 s bound for every scope, 30 s at most (OD-10) | measured bound in a recorded test |
| Tenant isolation | none | M13 schema and RLS; M14 enforcement | T4 list test |
| Approval policies | one-shot answers, no Always (TM-24) | M22 core (moved, proposal); M23 inbox everywhere | an approval cannot be reused for another task, machine or time, nor after any bound field (repository, branch, commit SHA, epoch, workflow version, actor) changes (T19) |
| Secret redaction | none | M19, before M21 and M26 | measured miss rate written down |
| Encrypted backups | none (SGA:79) | M13 (moved, proposal) | T14 test |
| Tamper-evident audit | none | M13 minimal hash chain (moved, proposal); M18 full | an altered row is detected |
| Dependency scanning | blocking on three lockfiles, warning on the desktop (SGA:374) | M12 every ecosystem (moved, proposal) | known-vulnerable fixture fails |
| SBOM | none (SGA:376) | M12 (moved, proposal) | an SBOM per shipped artifact |
| Configurable recording consent | none | M17 policy store, M19 recording | T15 test |
| Retention policies | none; audit never pruned (SGA:74) | M13 audit and pairing rows; M18 activity; M19 recordings | deletion reaches indexes and exports |
| Controlled exports | `GET /api/v2/export` is documented (`docs/HUB-ARCHITECTURE.md:329`) but not routed (`gateway/src/api_v2.rs:44-120`): NOT IMPLEMENTED | M18 activity export; M19 recordings; M26 knowledge | every export is step-up, scoped, redacted and audited |

## 9. Security in every milestone

Section 27 forbids leaving fundamental controls to M28 to M30. Each milestone's definition of done
includes: a threat review of its own changes against this file; new rows in the threat table with
test ids; the TM-26 secret scan over every store it adds; the route and socket list tests extended
to its routes; blocking scans green; accepted risks it touches re-signed. M28 hardens and drills; it
introduces no fundamental control.

| Milestone | Security work it must carry (minimum) |
|---|---|
| M12 | upstream lock and verification; SBOM; blocking scans everywhere; 27(h) decision |
| M13 | DB roles and RLS; org ids; TOTP; encrypted backups; minimal hash-chained audit; separate secrets; AR-2, AR-7 re-accepted (gates retained, section 13); audit floor configurable to at least 1 year (Q8); emergency-grant approval state and MFA marker (Q12) |
| M14 | authorization chain, role enforcement, machine grants and audience filtering (OD-8); 5 s revocation, 30 s maximum; v1 machine routes closed; device pairing fingerprint of at least 128 bits with full key verification and pinning (Q11); `nas_admin` grant (Q13) |
| M15 | vault process, KEK handling, vault use audited; AR-3 re-accepted before a real key; no real credential in the vault until its security gates pass (owner, 2026-12-11) |
| M16 | enrollment tokens; machine fingerprint of at least 128 bits with pinning (OD-10); bounded, fail-closed leases; event provenance; AR-1 decision |
| M17 | passkeys; per-person devices; invitations; AR-4 re-accepted |
| M18 | full audit and activity access control; Auditor queries; exports |
| M19 | recording consent, indicator, encryption, redaction, retention |
| M20 | NAS collectors read-only by default; no Docker socket by default; administrative operations only with `nas_admin`, step-up and scoped approval, else disabled (Q13) |
| M21 | prompt capture under redaction; provider credentials stay on machines |
| M22-M23 | approvals, scoped tasks, injection containment |
| M24-M27 | each client's storage and screenshot rules (as TM-40); watch decides approvals only |
| M26 | tenant-filtered search; MCP read-only; service identities |
| M28-M30 | final security hardening and disaster-recovery validation against RPO 15 min and RTO 60 min (OD-8, OD-10), signing |

## 10. Acceptance criteria for the milestones that implement this file

1. Every threat row T1 to T16 (and T17 to T23 of section 12) has at least one test id with a recorded pass on the release tree
   (not an older tree; SGA:14-16 notes the 2026-11-28 results predate 0.9.0 to 0.12.0).
2. AR-1 to AR-4, AR-6 and AR-7 carry the owner's new signature where sections 7 and 13 say so, and AR-8 to AR-11 a first signature, each on test evidence (the 2026-12-11 architecture approval signs none of them); AR-3 before M15
   stores a real credential.
3. The section 8 table shows every control with a recorded pass in or before its milestone.
4. A security review file per milestone exists and lists its new rows and tests.

## 11. Security considerations of this file itself

It names no host, address, key or person. It describes controls that do not exist yet: reading it
as a description of the product would overstate today's protection. Today's protection is
`docs/ECOSYSTEM-SECURITY.md` and SGA section 1.

## 12. Orchestrator threats added by the M11 final corrections (2026-12-11)

**Status: PROPOSAL, NOT BUILT.** For
[../orchestration/ORCHESTRATOR-DESIGN.md](../orchestration/ORCHESTRATOR-DESIGN.md) section 20
("ORCH 20.x" below). Each row follows the form of section 6: controls with the milestone that
delivers them, residual risk and the test that closes it. No test was run for this section.

| Id | Threat | Controls (milestone) | Residual | Test |
|---|---|---|---|---|
| T17 | **A test or build step marked read-only has side effects**: it writes the checkout or host caches, reaches the network or a database, uses a credential, and is then retried automatically or treated as safe | effective step class computed per attempt; `read_only` only with R1 to R5 enforced and reported by the machine (read-only mount or disposable worktree, no network, no credentials, no host writes, post-run check); unknown commands and agent prompts `effectful` by default; provider "plan" switches never enough alone; a machine without a verified `sandbox` capability runs tests as `effectful` (ORCH 20.2; M22) | a sandbox escape on the machine; side effects inside the disposable area that the test itself relies on | OR-13: planted writes, network calls and credential reads in a fixture test fail the attempt and downgrade it; no automatic retry follows |
| T18 | **Code substitution between approval and execution or across machines**: a branch moves, a machine fetches a different commit, or a swapped bundle arrives | one commit SHA pinned per repository at run start; machines fetch that SHA or import a bundle whose SHA-256 the Hub recorded; `HEAD` checked before start; dependants receive SHAs, never branch names; pushes bound to the pushed SHA and the expected remote SHA (ORCH 20.3, 20.12; M22) | a compromised machine lies about its own `HEAD` (AR-11) | OR-14 |
| T19 | **Approval reuse or context swap**: an approval given for one commit, branch, machine, workflow version or actor is used for another, or after its decider withdrew it | binding hash over action, repository, branch, commit SHA, task, attempt, epoch, machine, workflow version and authorized actor; recomputed on the machine before acting; any change invalidates and creates a new request; one use; `use_by` window; revocation until use within the OD-10 target; decisions repeat the hash the person saw (ORCH 20.12; M22 core, M23 full) | a person approves without reading the bound fields; a watch shows little (only `glance_ok` actions, with repository, branch and short SHA) | OR-7, OR-23, OR-24 |
| T20 | **History turned into execution**: a replay, a "retry from history" or a re-run re-sends old prompts, inputs or approvals | history routes `GET` only and `x-view-only`; no client offers resume or retry from a history view; "run again" is a new run with new tasks, new source resolution and new approval requests, linked only by `rerun_of_run_id` (ORCH 20.13; M23) | a person copies an old prompt by hand into a new run (allowed, and recorded as new) | OR-25 |
| T21 | **Scheduled work outlives its authority**: a schedule keeps firing after its owner lost a grant, left the organization, or was replaced by a service identity | one person owns each schedule's authority; grants checked at every fire and dispatch; suspension on authority loss within the revocation target; no service identity owner; take-over only by the new person with step-up; no pre-approval for scheduled runs; one decision per slot (ORCH 20.7; M23) | an authority person who keeps grants but forgets the schedule | OR-18 |
| T22 | **Cross-tenant artifact or knowledge leakage through orchestration**: a task reads another organization's artifact by digest, learns that a digest exists elsewhere, or a retrieval step returns another client's knowledge | artifacts keyed by `(organization_id, sha256)` with no cross-tenant dedupe; download rights bound to task, attempt, epoch and digest; same answer for a foreign and a random digest; retrieval as the run's authorized actor's audience, filtered before ranking, never as a service identity or the Instance Administrator (ORCH 20.6, 20.14; M22, M26) | a bug in a policy expression (T4) | OR-17, OR-26 |
| T23 | **Resource exhaustion by orchestration**: parallel tasks, worktrees or artifacts fill a machine's disk or memory, or several heavy jobs run on one host | per-machine limits (tasks, provider accounts, worktrees, disk, CPU and memory where a mechanism is verified, exclusive labels such as `heavy`); the machine's own lower limits win; artifact size and count limits; organization quotas (ORCH 20.6, 20.9; M22) | CPU and memory caps on Windows and macOS: NOT CONFIRMED | OR-20 |

Milestone duties (section 9) gain: M22 T17, T18, T22 (artifacts), T23 and the core of T19; M23
T19 in full, T20, T21; M26 T22 (retrieval). Section 10 item 1 covers T17 to T23 as well.

## 13. Accepted-risk gates after the owner decisions of 2026-12-11

Source: owner decision, 2026-12-11 (M11 closure instructions, section 3), recorded in
[../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md) "Owner decisions of 2026-12-11".
The architecture approval is **not** residual-risk acceptance. Each AR below keeps its own
implementation gate and is reviewed with actual test evidence. No AR is accepted by the
2026-12-11 approval.

| Id | Status after 2026-12-11 | Review with test evidence in |
|---|---|---|
| AR-1 | gate retained; not accepted by the 2026-12-11 architecture approval | M16 (merge), section 7 |
| AR-2 | gate retained; not accepted by the 2026-12-11 architecture approval | M13 (merge), section 7 |
| AR-3 | gate retained; not accepted by the 2026-12-11 architecture approval; no real credential in the central SSH vault until its security gates pass | M15, before the vault holds a real key, section 7 |
| AR-4 | gate retained; not accepted by the 2026-12-11 architecture approval; Q11 (128-bit device pairing fingerprints from M14) is in place before it | M17 (merge), section 7 |
| AR-5 | not named in the owner's section 3; its 2026-11-28 signature for M08 stands; basis unchanged; not re-accepted by the 2026-12-11 approval | — |
| AR-6 | gate retained; not accepted by the 2026-12-11 architecture approval; **basis changes under 0.1.23** (below) | M12-S4, before core 0.1.23 is adopted |
| AR-7 | gate retained; not accepted by the 2026-12-11 architecture approval | M13 (merge), section 7 |
| AR-8 | gate retained; not accepted by the 2026-12-11 architecture approval (first acceptance) | M19, with the measured redaction miss rate |
| AR-9 | gate retained; not accepted by the 2026-12-11 architecture approval (first acceptance) | M19 |
| AR-10 | gate retained; not accepted by the 2026-12-11 architecture approval (first acceptance) | M22, with the sandbox gate (T17) in place |
| AR-11 | gate retained; not accepted by the 2026-12-11 architecture approval (first acceptance) | M16, before ingestion stores machine-reported actors |

**AR-6 correction (2026-12-11).** Section 7 said until now that AR-5 and AR-6 are unchanged.
For AR-6 that was wrong. AR-6 accepts that `hc connect` starts the session's core by itself. In
core 0.1.23 an implicitly started core no longer inherits the caller's environment and puts the
login shell's `PATH` first (R7; [../upstream/HERDR-CORE-COMPARISON.md](../upstream/HERDR-CORE-COMPARISON.md):117-118).
So under 0.1.23 the bundled `hc` can lose to another `hc` on the login `PATH`, and the basis of
AR-6 changes. On 0.1.22, the shipped runtime, nothing changes. AR-6 is reviewed at **M12-S4**,
before 0.1.23 is adopted, with staging test T1 as evidence
([../architecture/EXECUTION-PLANE.md](../architecture/EXECUTION-PLANE.md) section 13). This is a
reading of the 0.1.23 source; no test ran (NOT CONFIRMED by execution). The disagreement was
recorded in [../../docs/milestones/M11/OWNER-DECISIONS-PENDING.md](../../docs/milestones/M11/OWNER-DECISIONS-PENDING.md):259-269
and :372-373.

**Rules that apply to every milestone from now on** (owner, 2026-12-11): real credentials are not
enabled in the central SSH vault until its security gates pass (section 9, M15 row); tenant
isolation, revocation and security-preserving rollback requirements hold across every future
database migration ([../database/ROLLBACK-SECURITY.md](../database/ROLLBACK-SECURITY.md)
section 9).
