# OpTermix target architecture (TO-BE)

**Status of everything in this file: PROPOSAL, NOT BUILT.** Written 2026-12-10 for Milestone 11,
stage C. It answers master prompt sections 10, 11, 12, 13, 14, 21 and 26 at the level of logical
modules, responsibilities and boundaries. The detailed design of each plane, the database schema,
the event schema and the API contracts are stage D (`design/architecture/`, `design/database/`,
`design/api-contracts/`); this file does not pre-empt them.

Sources: the product vision ([../PRODUCT-VISION.md](../PRODUCT-VISION.md)); the superseding
decisions SD-1 to SD-9 and the stage C decisions SC-1 to SC-8 in
[../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md); the owner's open questions Q1 to Q6
([../../docs/milestones/M11/MILESTONE-11-BLOCKERS.md](../../docs/milestones/M11/MILESTONE-11-BLOCKERS.md):20-28),
answered by the owner decisions OD-1 to OD-12 (same register, 2026-12-10). Where this file and an
OD differ, the OD wins.
Today's state is cited from the stage A and B files. Module ids (C1, O2, …) are reused in
[GAP-ANALYSIS.md](GAP-ANALYSIS.md).

## 1. Shape

- One **modular Rust Hub** (`optermix-hub`), grown from today's `gateway/` crate
  ([../audit/CODEBASE-AUDIT.md](../audit/CODEBASE-AUDIT.md):64). The five planes are module
  groups inside it with narrow interfaces between them, not separate services (master prompt
  section 10; SD-7). A module moves to its own process only for a written reason: CPU-heavy work
  (embeddings), crash isolation, or a different trust boundary.
- Background work (activity processing, indexing) runs as **run modes of the same binary**, so it
  can start inside the Hub process for a home install and as separate containers later.
- Execution stays on the machines: each machine's core runs its terminals; the Hub relays and
  records (SD-6).
- The existing wire protocols stay (`rea-sync.v1`, `rea-terminal.v2`, `rea-connector.v1`,
  `rea-mobile.v1`; [../audit/CODEBASE-AUDIT.md](../audit/CODEBASE-AUDIT.md):161-174). New
  capabilities arrive as new message kinds or new protocol versions with negotiation, never as a
  cosmetic rename (master prompt section 8; SD-5).

```mermaid
flowchart TB
  subgraph CL["Clients (user devices)"]
    direction LR
    WEB["Web app"]
    DESK["Desktop: Windows, Linux, macOS"]
    MOB["Phone and tablet: Android, iOS"]
    WEAR["Wear OS"]
    CLI["opx CLI"]
  end
  subgraph HUB["optermix-hub: one modular Rust process (proposal)"]
    subgraph CP["Control plane"]
      direction LR
      C1["Identity and sessions"]
      C2["Tenancy"]
      C3["Authorization"]
      C4["Device registry and pairing"]
      C5["Machine registry"]
      C6["Machine enrollment"]
      C7["Credential vault"]
      C8["Sync engine"]
      C9["Policy store"]
      C10["Administration and updates"]
    end
    subgraph OP["Orchestration plane"]
      direction LR
      O1["Provider registry"]
      O2["Task store and queue"]
      O3["Scheduler"]
      O4["Workflow engine"]
      O5["Execution leases and recovery"]
      O6["Approval service"]
    end
    subgraph AD["Activity and data plane"]
      direction LR
      D1["Event ingestion"]
      D2["Security audit log"]
      D3["Activity store"]
      D4["Recording service"]
      D5["Redaction"]
      D6["Retention and deletion"]
      D7["Backup and recovery"]
    end
    subgraph KP["Knowledge plane"]
      direction LR
      K1["Indexer"]
      K2["Search"]
      K3["Journals and summaries"]
      K4["Knowledge API and exports"]
      K5["MCP server, read-only"]
    end
    E2["Execution gateway: terminal relay, Hub core, Mode A"]
  end
  subgraph EXE["Execution plane: machines"]
    E1["optermix-core on each machine"]
    E4["Machine link: desktop connector or headless agent"]
    TGT["SSH-only targets, NAS"]
  end
  PG[("PostgreSQL + pgvector")]
  OBJ[("Encrypted object storage")]
  CL -->|"HTTPS, WebSocket"| HUB
  E4 -->|"outbound TLS link"| E2
  E2 -->|"SSH (Mode A) or relayed (Mode B)"| TGT
  E4 --- E1
  HUB --> PG
  AD -->|"recordings (D4)"| OBJ
```

## 2. The planes and their modules

### 2.1 Control plane (master prompt sections 10.1, 11, 12, 21)

| Id | Module | Responsible for | Boundary: does not |
|---|---|---|---|
| C1 | Identity and sessions | people and service identities; password and passkey sign-in, MFA; sessions bound to a person; step-up | decide what an identity may do (C3) |
| C2 | Tenancy | organizations (including independent client organizations, OD-4), client groups, workspaces, projects, memberships, invitations, the organization switcher (section 8 below) | hold machine access (C3 grants) |
| C3 | Authorization | roles, machine grants (also temporary), the chain of section 9, the audience of every event and search result, revocation propagation | run on the machine: the machine-side policy is E4's |
| C4 | Device registry and pairing | every kind of user device; pairing; key rotation; revocation | enroll execution machines (C6) |
| C5 | Machine registry | machine records, groups, tags, favourites, OS and capabilities, connection method, health, last seen, diagnostics, credential references; import from a desktop's local mode | hold credentials (C7) or live terminal state (E1) |
| C6 | Machine enrollment | enrollment requests, single-use short-lived tokens, administrator approval, machine public keys, capability restriction, revocation (master prompt section 13) | pair user devices (C4) |
| C7 | Credential vault | SSH credentials (M15, OD-2): generate; import an existing private key with explicit authorization and explicit key selection, never a sweep of a machine's keys; import existing SSH configuration; password-based first onboarding that leaves the machine with passwordless access; rotate, revoke; host-key verification; jump hosts; diagnostics; scoped SSH agent socket; later short-lived certificates. A narrow internal service with its own key (section 6) | return a private key to any caller; hold AI provider logins by default |
| C8 | Sync engine | versioned records, durable event log, cursors, snapshot recovery, tombstones, conflict detection, optimistic concurrency, idempotency, capability negotiation, rules for client offline queues | carry input, prompts, approvals, file writes or commits in any queue |
| C9 | Policy store | recording (at workspace, client, machine and session level, OD-1), retention (OD-7), approval, connector and client-specific policies, with versions | enforce on machines (E4, E8 apply them) |
| C10 | Administration and updates | admin API, Hub settings, runtime and dependency status from the upstream lock ([../upstream/UPSTREAM-INTEGRATION-PLAN.md](../upstream/UPSTREAM-INTEGRATION-PLAN.md) section 6) | install unverified upstream binaries |

### 2.2 Orchestration plane (master prompt sections 10.2, 19)

| Id | Module | Responsible for | Boundary: does not |
|---|---|---|---|
| O1 | Provider registry | the declared capabilities of each agent program per version (detection, session, prompt, status, approvals, cancel, resume, usage) | invent a capability a provider does not publish |
| O2 | Task store and queue | tasks with the twelve states of master prompt section 19, priorities, concurrency limits, history | treat history as something to re-run |
| O3 | Scheduler | machine selection, resource availability, timeouts | start work on a machine without a grant |
| O4 | Workflow engine | DAG, dependencies, parent and child tasks, parallel and sequential steps, templates, result aggregation | bypass approvals |
| O5 | Execution leases and recovery | durable leases with heartbeat expiry and fencing tokens, idempotency keys, checkpoints, reconcile-before-retry | promise exactly-once; repeat a non-idempotent step silently |
| O6 | Approval service | approvals scoped to user, agent, task, machine, action and expiry; durable inbox; decisions recorded | infer an answer from screen text; offer "always allow" |

### 2.3 Execution plane (master prompt sections 10.3, 11, 13)

| Id | Module | Runs on | Responsible for |
|---|---|---|---|
| E1 | `optermix-core` | each machine | terminals, processes, layout ("spaces"), control leases; herdr-core behind a thin adapter (master prompt section 8) |
| E2 | Execution gateway | Hub | terminal stream relay, the Hub's own core, Mode A connections |
| E3 | Centralized SSH (Mode A) | Hub | SSH from the Hub with a credential lent by C7 for one connection |
| E4 | Machine link | desktop or server | one Rust library, two run modes: `optermix-connector` on a desktop, `optermix-agent` headless (SC-6). Outbound link, machine-side policy and kill switch, typed operations only |
| E5 | Connector relay (Mode B) | connector or agent | a byte relay to allow-listed `host:port` targets (SC-5) |
| E6 | File and Git operations | machine | confined, typed operations; write and commit only by grant and machine policy |
| E7 | Provider adapters | machine | the O1 contract for each agent program, next to the provider login, which stays there |
| E8 | Activity capture | machine | shell-integration command events, PTY recording when policy allows, local redaction, a durable local outbox |
| E9 | NAS collectors | NAS or agent | read-only health, storage, SMART, RAID, Docker and backup status by default (master prompt section 20) |

### 2.4 Activity and data plane (master prompt sections 10.4, 14, 16, 17)

| Id | Module | Responsible for | Boundary: does not |
|---|---|---|---|
| D1 | Event ingestion | the structured envelope of master prompt section 16; idempotent receipt; sequence numbers; occurred and received times; clock-skew detection; correlation ids | invent an actor or device (unknown stays null) |
| D2 | Security audit log | append-only, tamper-evident security events (sign-in, pairing, grants, vault use, approvals, revocations) | mix with diagnostic logs |
| D3 | Activity store | operational events: terminals, commands, exit codes, files, Git, Docker, AI prompts and tool calls, tasks | serve as an execution queue |
| D4 | Recording service | output-only terminal recordings with timing in the first release (OD-6), stored encrypted in object storage or NAS storage (OD-3); access, retention, integrity, export | record when no policy allows it; record raw keystrokes or authentication input (OD-1) |
| D5 | Redaction | secret suppression and redaction before indexing or export, with stated limits | claim completeness |
| D6 | Retention and deletion | retention policies with the OD-7 defaults; storage lifecycle hot, warm, cold archive; manual export; authorized deletion; quota monitoring and retention warnings; Keep Forever archive for authorized personal history; propagation of deletion to summaries, embeddings, recordings and search indexes | delete security audit records outside policy |
| D7 | Backup and recovery | scheduled, encrypted backups of database, object storage and keys; point-in-time recovery; restore drills; targets RPO 15 minutes, RTO 60 minutes (OD-10, unmeasured) | keep keys and data in one unencrypted file, as today ([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):124) |

### 2.5 Knowledge plane (master prompt sections 10.5, 22)

| Id | Module | Responsible for | Boundary: does not |
|---|---|---|---|
| K1 | Indexer | chunks and embeddings of redacted activity; embedding model and version; the source's organization, client, machine, project and permissions on every chunk | index client file contents automatically |
| K2 | Search | full-text plus vector search, filtered by the caller's audience before ranking and counting | leak counts or snippets across tenants |
| K3 | Journals and summaries | daily technical journals, troubleshooting records, project summaries, each linked to source events and labelled as generated | present a summary as execution evidence |
| K4 | Knowledge API and exports | REST, webhooks, Markdown and JSON export to Second Brain through scoped service identities; deletion propagation | expose any execution path |
| K5 | MCP server | the read-only tools of master prompt section 22 | run commands |

Optional: a local model runtime (for example Ollama) for embeddings and summaries of sensitive
data (master prompt section 22).

### 2.6 Clients (outside the planes)

| Id | Client | Talks to |
|---|---|---|
| X1 | Web app | C, O, D, K plane APIs; `rea-sync`, `rea-terminal` |
| X2 | Desktop apps (Windows, Linux; macOS later) | the same, natively; local mode with no Hub; E4 when the desktop is also a machine |
| X3 | Phone and tablet apps (Android; iOS later) | the same through signed requests; scoped approvals |
| X4 | Wear OS | notifications, status, counters, scoped approvals only |
| X5 | `opx` CLI | the same APIs as a person's session |

## 3. Who is authoritative

| Data | Authority | Others hold |
|---|---|---|
| People, tenancy, roles, grants, devices, machines, vault, policies, orchestration state | Hub (PostgreSQL) | clients: read copies filtered by C3; machines: their own grants and policies |
| Activity and audit records | Hub, once ingested | each machine's outbox until acknowledged; the connector's own audit file (kept, [../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):117) |
| Live terminals, processes, layout, control leases | the machine's core (ADR-15, ADR-16 in `docs/ARCHITECTURE-DECISIONS.md`) | Hub: mirrors in memory |
| What the Hub may make a machine do | the machine's own policy (E4) | Hub: a read-only copy |
| Provider logins | the execution machine | nobody |
| View state, local-mode data | the device | nobody until the person migrates it |

## 4. Connectivity modes (master prompt section 11)

| | Mode A: centralized SSH | Mode B: connector relay | Mode C: headless agent |
|---|---|---|---|
| For | servers the Hub can reach | machines in a network only a connector reaches | servers behind NAT, NAS, machines that should not run sshd for the Hub |
| Link | Hub dials SSH | connector dials out to the Hub; Hub's SSH runs inside a relayed byte stream | agent dials out over TLS; no inbound port |
| Terminals run in | the target's shell, through the Hub's core | the target's shell, through the Hub's core | the agent's local core |
| Credential | vault key, used by C7/E3 for one connection | vault key, used by the Hub; the connector sees only encrypted SSH bytes (SC-5) | the agent's machine key; no SSH credential at all |
| Machine-side consent | sshd configuration and the authorized key | connector allow-list of targets, per grant | agent policy and kill switch |
| Today | Hub-SSH with keys placed by hand ([../audit/FEATURE-EVIDENCE-MATRIX.md](../audit/FEATURE-EVIDENCE-MATRIX.md):108,118) | NOT IMPLEMENTED; relaying into a desktop's SSH machines was rejected in ADR-19 (same file:111) | NOT IMPLEMENTED ([../audit/PLATFORM-PARITY-MATRIX.md](../audit/PLATFORM-PARITY-MATRIX.md):52) |

```mermaid
flowchart LR
  subgraph MA["Mode A: centralized SSH"]
    HA["Hub: vault service and Hub core"] -->|"SSH, key lent for one connection"| TA["Target sshd"]
  end
  subgraph MB["Mode B: connector relay"]
    CB["Connector inside the target network"] -->|"outbound WSS link"| HB["Hub: vault service and Hub core"]
    HB -.->|"SSH end to end, carried by the link"| TB["Allow-listed target sshd"]
    CB -->|"TCP to allow-listed host:port only"| TB
  end
  subgraph MC["Mode C: headless agent"]
    AG["optermix-agent and its core"] -->|"outbound TLS, machine key, heartbeats, events"| HC["Hub"]
  end
```

## 5. Device pairing and machine enrollment are separate

| | Device pairing (C4) | Machine enrollment (C6) |
|---|---|---|
| What joins | a device a person holds: browser, desktop app, phone, tablet, watch | a machine that runs terminals: desktop-as-machine, server, NAS |
| Belongs to | a person (through their membership) | an organization, optionally one client |
| Started by | the person, with a code or QR in a window an authorized person opened | an Admin or Owner creating an enrollment request and token |
| Key | device key: OS keystore or hardware keystore on the device | machine key: generated by the agent or connector on the machine |
| Verification | target: a human-verifiable fingerprint of at least 128 bits, full public-key verification and pinning (OD-10); today's device fingerprint is 64 bits (`protocol/rea-protocol/src/ids.rs:247-252`) | the same target: at least 128 bits, full public-key verification, pinning; single-use, short-lived enrollment token (OD-10) |
| Gives | that person's access from that device, limited by device capability | a target for grants; heartbeats, capabilities and activity events |
| Revoked by | the person or an Admin; ends that device's sessions | an Admin; ends the machine link and all grants on it |
| Today | exists for desktops and phones, owner only ([../audit/FEATURE-EVIDENCE-MATRIX.md](../audit/FEATURE-EVIDENCE-MATRIX.md):83-84) | NOT IMPLEMENTED (same file:287) |

A desktop that is both keeps two records. Existing paired desktops keep their key and gain a
machine record without a new key (SC-6; master prompt section 15).

## 6. Identities and secrets kept apart (master prompt section 12)

| Kind | Private part lives | The Hub keeps | Today |
|---|---|---|---|
| User credentials | the person (password, passkey authenticator) | Argon2id hash, passkey public keys, hashed session tokens | owner password and sessions only ([../audit/SECURITY-GAP-ANALYSIS.md](../audit/SECURITY-GAP-ANALYSIS.md):27-38) |
| Device keys | OS keystore (desktop Ed25519), Android Keystore (P-256), later iOS and Wear keystores | public key, fingerprint, kind, owner | exist (same file:40-53) |
| Machine keys | the machine (keystore, or a 0600 file on a headless server) | public key; enrollment token hashes, single use | none |
| SSH credentials | the vault, encrypted with authenticated encryption under a key-encryption key kept outside the database | ciphertext, fingerprints, host keys, references | none; keys placed by hand in the Hub's `home` volume ([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):125) |
| AI provider credentials | the execution machine | nothing by default; any exception is a new ADR | nothing ([../audit/SECURITY-GAP-ANALYSIS.md](../audit/SECURITY-GAP-ANALYSIS.md):349) |
| Hub keys | the Hub host, as separate secrets: identity key (`hub.key`), vault key-encryption key, object-storage key, backup key, database role passwords | — | `hub.key` only, backed up in clear with the database ([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):124) |
| Service identity tokens | the integration (Second Brain, MCP client) | hash, scope list, expiry | none |

## 7. Data stores (master prompt sections 6, 14, 26)

| Store | Holds | Rules |
|---|---|---|
| PostgreSQL with pgvector (central) | the logical schemas of master prompt section 14: identity, infrastructure, synchronization, activity, orchestration, knowledge, platform | version chosen in stage D from official sources; in the default Docker Compose deployment, not published (OD-3); an external PostgreSQL server with a compatible pgvector is supported, and a later distributed deployment is designed for; never on an SMB share; tenant isolation in the API and by row-level security that application roles cannot bypass |
| SQLite (local) | local device state, offline functions and durable local event queues (OD-3): the outbox of the connector and agent; local-mode data where a file store is not enough; Android's local cache and metadata queue | holds metadata and captured events only; never a queue of input, prompts, approvals, file writes or commits |
| Browser storage | view state; the web's metadata queue (IndexedDB) | same rule; cleared on sign-out |
| Object storage | large recordings, transcripts, task artifacts, exports (OD-3) | encrypted; a filesystem volume first, S3-compatible optional; suitable NAS storage allowed |
| Machine core state | terminals, layout, leases | stays with `herdr-core` on each machine |

Today: one SQLite file, schema 3, 15 tables ([../audit/CODEBASE-AUDIT.md](../audit/CODEBASE-AUDIT.md):109).
The System Map's schema 4 proposal is replaced by the PostgreSQL target (SD-1).

## 8. Tenancy model

Organization → Client → Workspace → Project (master prompt sections 11, 21; OD-4, which
supersedes the Q4 default and SC-8).

- An **organization** is the tenant boundary: every row, event, recording and embedding carries
  its id. Each organization has its own machine registry, users and permissions, SSH
  credentials, agent sessions, task history, activity logs, retention and recording policies and
  Second Brain integrations (OD-4).
- A **client** takes one of two forms (OD-4): a **client group** inside an organization, with its
  own grants and policies; or an **independent client organization**, a separate tenant with
  isolated users, permissions, infrastructure and history. The independent organization is
  preferred wherever a client needs its own users, permissions, infrastructure and history.
- One authorized operator may hold memberships in several organizations and switches between the
  permitted ones from every app (an **organization switcher**). Every request is evaluated in one
  organization at a time; no client's data, count or search result is exposed to another.
- A **workspace** groups projects and machines for a piece of work. It is not a terminal
  "space" (the layout on a core), which keeps its name (SC-4).
- A **machine** belongs to one organization and optionally one client. It is *shared* when
  grants are given to others, *private* when only its owner holds grants; a desktop enrolled as a
  machine starts private (UI/UX v1 Admin p.3, [../references/DOCUMENT-TRACEABILITY.md](../references/DOCUMENT-TRACEABILITY.md):107).

## 9. Authorization chain (master prompt section 21)

| Step | Question | Decided by | Nearest today |
|---|---|---|---|
| 1 Identity | who is this: a person, or a service identity? | C1 | owner session only ([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):42-43) |
| 2 Membership | is it a member of the object's organization, and of its client? | C2, C3; row-level security | none |
| 3 Role | does the role allow this kind of action (section 10)? | C3 | none |
| 4 Machine grant | does it hold a grant with this capability on this machine, not expired? | C3 | none (System Map D4, [../references/DOCUMENT-TRACEABILITY.md](../references/DOCUMENT-TRACEABILITY.md):147-148) |
| 5 Device capability | may this kind of device do it (a watch only decides approvals; a phone has a route list)? | C3, C4 | the phone route allow-list ([../audit/CODEBASE-AUDIT.md](../audit/CODEBASE-AUDIT.md):158-159) |
| 6 Machine-side policy | does the machine's own consent allow it? | E4 on the machine | desktop policy switches ([../audit/SECURITY-GAP-ANALYSIS.md](../audit/SECURITY-GAP-ANALYSIS.md):59) |
| 7 Control lease | for input: does this session hold the terminal's lease? | E1 | leases on the owning core (ADR-16) |

Every step is checked on every API route, WebSocket subscription and machine operation. Steps 1
to 5 also compute the **audience** of each sync event, activity record and search result: a
denied identity receives no row, no count and no output. Today every signed-in client receives
everything ([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):48).

**Revocation** of a person, membership, grant, device or machine ends active access: open
sockets lose the revoked scope within 5 seconds as the target, and within 30 seconds at most under
healthy connectivity (OD-10, confirming SC-7; engineering targets until measured; [../audit/SECURITY-GAP-ANALYSIS.md](../audit/SECURITY-GAP-ANALYSIS.md):35).
Device revocation already closes links at once (recorded 2026-11-28, same file:49). A machine
that is disconnected or partitioned from the Hub works only under bounded leases and fails closed
when they expire (OD-10).

Terminals of two people on one Hub-owned machine are not separated by roles while they share one
OS user ([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):49). Until stage D settles
that, a Hub-owned machine is granted to people of one client only.

## 10. Canonical role model (OD-9, confirming SC-1, SC-2, SC-3)

Roles and identity types (OD-9): **Instance Administrator, Organization Owner, Administrator,
Operator, Viewer, Auditor, Restricted Service Identity.** In the tables of this and the stage D
files, "Owner" is short for Organization Owner, "Admin" for Administrator and "service identity"
for Restricted Service Identity.

Roles are given per organization, optionally narrowed to clients. "Member" is no longer a role
name: where it named a role it becomes Operator; a *member* is anyone with a membership. Machine
work always needs a grant (step 4), for every role: the Organization Owner does not bypass
machine-level authorization. Owner and Admin can issue grants, including to themselves, and each
one is audited.

Key: **Yes** = allowed by the role; **Grant** = needs a machine grant with that capability;
**Own** = only their own items; **Policy** = only where a recording or export policy allows it;
**Scope** = only if listed in the service identity's token; **—** = never.

| Capability | Organization Owner | Administrator | Operator | Viewer | Auditor | Restricted Service Identity |
|---|---|---|---|---|---|---|
| Delete the organization, transfer ownership, change Admins | Yes | — | — | — | — | — |
| Invite, suspend, remove members; set roles below Admin | Yes | Yes | — | — | — | — |
| Clients, workspaces, projects; machine enrollment and editing | Yes | Yes | — | — | — | — |
| Issue and revoke machine grants (also temporary) | Yes | Yes | — | — | — | — |
| Approve pairing of a member's device; revoke any device | Yes | Yes | Own | Own | Own | — |
| Vault: create, import, rotate, revoke credentials | Yes | Yes | — | — | — | — |
| Vault: connect with a credential (never see it) | Grant | Grant | Grant | — | — | — |
| Observe terminals, machine status and health | Grant | Grant | Grant | Grant | — | — |
| Take control and type; start, end, arrange terminals | Grant | Grant | Grant | — | — | — |
| Files and Git (read; write and commit are separate grant capabilities) | Grant | Grant | Grant | — | — | — |
| Start agents, submit tasks and workflows | Grant | Grant | Grant | — | — | — |
| Decide approvals addressed to them | Grant | Grant | Grant | — | — | — |
| Read activity and command history | Yes | Yes | Grant | Own | Yes | Scope |
| Read the security audit log | Yes | Yes | — | — | Yes | — |
| View recordings | Policy | Policy | Own, Policy | — | Policy | — |
| Export activity or recordings | Yes | Policy | — | — | Policy | Scope |
| Recording, retention and approval policies | Yes | Yes | — | — | — | — |
| Knowledge search (filtered by what they may read) | Yes | Yes | Grant | Own | Yes | Scope |
| Integrations and service identities (Second Brain, MCP) | Yes | Yes | — | — | — | — |

Grant capabilities reuse the names of today's desktop policy switches and of the System Map:
`view`, `arrange`, `control`, `start`, `end`, `files`, `git`, `commit`, `agent_answer`, plus
`vault_use`, `files_write`, `tasks` and `approve`
([../references/DOCUMENT-TRACEABILITY.md](../references/DOCUMENT-TRACEABILITY.md):148). A service
identity never signs in interactively, holds no device, takes no control lease and decides no
approval; its scopes are read-only unless a new ADR says otherwise. Hub-wide settings, backups and
updates belong to the **Instance Administrator**, not to an organization role (OD-9, confirming
SC-2). The Instance Administrator is infrastructure administration only: it gives no access to
confidential client content (terminals, activity, recordings, prompts, credentials, knowledge) of
any organization. **Emergency access** to such content is a separate, explicit action with a
stated reason, time limit and audit record, visible to the organization's Owner and Auditors.
The existing owner account keeps its credentials, identities and device pairing through the
migration.

Old names ([../references/DOCUMENT-TRACEABILITY.md](../references/DOCUMENT-TRACEABILITY.md):176-188):

| Name today | Where | Canonical |
|---|---|---|
| `owner` (the only account) | code, every PDF | Organization Owner of the first organization, plus Instance Administrator |
| Organization Owner | master prompt section 21 | Organization Owner ("Owner" in tables) |
| Admin, Administrator | UI/UX v1 Admin pages, System Map, master prompt | Administrator ("Admin" in tables) |
| Member (a role) | UI/UX v1 Admin p.1-5, p.9 | Operator; vault use only with a `vault_use` grant |
| member (a person in an organization) | System Map p.15, p.20 | membership, not a role |
| Operator | System Map, master prompt | Operator |
| Viewer | UI/UX v1, System Map, master prompt | Viewer |
| Auditor | master prompt only | Auditor (new) |
| Restricted service identity | master prompt only | Restricted Service Identity (new) |
| Instance administrator flag | SC-2 | Instance Administrator (identity type, OD-9) |
| Observe / Control / Files / Git / Start agents grid | UI/UX v1 Admin p.4 | grant capabilities `view`, `control`, `files`, `git`, `start` |

## 11. Deployment mapping (master prompt section 26)

| Logical service | First form (home install) | Later, when measured |
|---|---|---|
| `optermix-hub` | one container: control, orchestration, execution gateway, ingestion, APIs; serves the web bundle (`optermix-web`) as today | same |
| `optermix-activity-worker`, `optermix-knowledge-worker`, `optermix-orchestrator` | run modes inside the Hub process | separate containers of the same image |
| `optermix-postgres` | PostgreSQL with pgvector in the default Compose deployment, internal network only (OD-3) | an external PostgreSQL server with compatible pgvector; later a distributed deployment |
| `optermix-object-storage` | an encrypted folder on a volume, or suitable NAS storage | S3-compatible service |
| `optermix-backup` | a scheduled job in the Compose project | same |

No port other than the Hub's HTTPS entry is published; today's 127.0.0.1 publish and container
hardening carry over ([../audit/SECURITY-GAP-ANALYSIS.md](../audit/SECURITY-GAP-ANALYSIS.md):78).
Volume paths and the Compose project name stay as they are ([../branding/BRAND-MIGRATION-PLAN.md](../branding/BRAND-MIGRATION-PLAN.md):166-175).

## 12. Left to stage D

The PostgreSQL version and access layer; the event envelope as a contract; the vault's key
hierarchy and recovery; how terminals of people sharing a Hub-owned machine are separated;
whether Mode B may also use credentials kept on the connector's machine; the grant list in full;
the provider contract per agent program; the recording format; the knowledge chunking and
embedding model.
