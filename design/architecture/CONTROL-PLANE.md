# Control plane (target design)

**Status: PROPOSAL, NOT BUILT.** Milestone 11, stage D, written 2026-12-10 against release v0.12.0
(commit `01311af7`). Nothing here exists unless it is cited as today's code. No test was run for
this file.

It refines modules C1 to C10 of [../system-map/TO-BE.md](../system-map/TO-BE.md) (section 2.1)
and answers master prompt sections 10.1 and 21. It builds on SC-1, SC-2, SC-3 and SC-7, confirmed
by the owner decisions OD-9 and OD-10, and on OD-4, which supersedes SC-8, in
[../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md).
Companion files by other stage D agents: [MACHINE-REGISTRY.md](MACHINE-REGISTRY.md),
[SSH-VAULT.md](SSH-VAULT.md), [SYNC-ENGINE.md](SYNC-ENGINE.md), [REMOTE-AGENT.md](REMOTE-AGENT.md),
and the schema in `../database/`. Code paths are relative to the repository root.

## 1. What this file decides

1. One authorization module (C3) answers every access question with one function. Every route,
   every socket subscription and every machine operation calls it. Nothing else decides access.
2. A session always belongs to a person or a service identity. The literal actor `owner`
   disappears.
3. Revocation is pushed to open sockets as a signal, not found by polling. The 30-second
   re-check stays as a backstop.
4. Grant names are the machine's own policy switch names, so one vocabulary runs from the Hub to
   the machine.
5. The single `owner` becomes the first Owner and the instance administrator without losing a
   power, a session, a paired device or a machine.

## 2. Today (the base this design changes)

| Part | Today | Evidence |
|---|---|---|
| Account | one row, `CHECK (id = 1)`; every auth query reads `id = 1` | `gateway/src/db.rs:31`; `gateway/src/auth.rs:228` |
| Password | Argon2id, 12 characters minimum | `gateway/src/auth.rs:23,53-59` |
| Session | random 32-byte cookie token, only its SHA-256 stored; CSRF token; 12 h absolute, 120 min idle; no user column | `gateway/src/auth.rs:246-258`; `gateway/src/db.rs:32-33`; `gateway/src/config.rs:173-174` |
| Guards | `session`, `session_peek`, `change_guard` (Origin + CSRF), called inside each handler | `gateway/src/api.rs:136-180` |
| Step-up | password again, 10 min per session | `gateway/src/auth.rs:302-328`; `protocol/rea-protocol/src/limits.rs:135` |
| Phones | signed requests, deny-by-default route list, owner-equivalent session | `gateway/src/mobile.rs:56-76`; [../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):46 (A5) |
| Socket revocation | browser sockets re-checked every 30 s; phone sockets closed at once by a change signal | `gateway/src/ws.rs:84-99`; `gateway/src/sync_ws.rs:256-266` |
| Audience | every signed-in client receives every topic; phones lose `devices` and `pairing` | `gateway/src/sync_ws.rs:206-210`; [../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):48 (A7) |
| Machine-side consent | desktop policy `view, layout_edit, control, start, end, files, git, agent_answer, git_write` | `protocol/rea-protocol/src/wire_connector.rs:239-253`; `connector/src/policy.rs:23-28` |

The phone's change signal (`st.mobile.changes()`, `gateway/src/sync_ws.rs:256-262`) is the pattern
this design generalizes for every principal.

## 3. Identities (C1)

| Principal | Signs in with | Holds | Never |
|---|---|---|---|
| Person (user) | password, passkey, second factor | sessions, memberships, devices, grants | shares a session with another person |
| Device | its device key (desktop Ed25519, Android P-256), already today | a binding to one person; a capability class | acts without its person's live membership |
| Machine | its machine key (SC-6, decided by Q7c on 2026-12-11: machine and device identities are separate; existing desktop identities and pairings are preserved; [REMOTE-AGENT.md](REMOTE-AGENT.md)) | a machine record; no role | calls client APIs |
| Service identity (Restricted Service Identity, OD-9) | a hashed bearer token with scopes and expiry | read scopes (Second Brain, MCP) | signs in interactively, holds a device, takes a lease, decides an approval (TO-BE section 10) |

The **Instance Administrator** (OD-9) is an attribute of a person, not an organization role. It
administers the infrastructure (Hub settings, backups, updates, instance policy floors) and gives
**no automatic access to confidential client content**: terminals, output, activity, recordings,
prompts, credentials and knowledge of an organization are reachable only through a membership and
grants in that organization. **Emergency access** is a separate action: the Instance
Administrator states a reason, passes step-up (**MFA-protected**, Q12), receives a time-limited, read-only scope on named
resources of one organization, and the action writes a security audit record that the
organization's Owner and Auditors see. It never reveals a private key. **Q12 (owner decision, 2026-12-11):** emergency access must be scoped, time-limited, read-only, reason-bound, MFA-protected and audited; independent client organizations require organization-owner approval by default; the Instance Administrator never automatically inherits access to client data (section 13).

### 3.1 Password today, then MFA and passkeys

- **Password** stays as built (Argon2id, sign-in limits `gateway/src/auth.rs:26-28`). The hash
  moves from `owner` to the user's credential row unchanged.
- **Second factor (built in M13 per design/ROADMAP-v2.md, and in any case before the vault holds a real key in M15; reconciled in stage D with [../security/THREAT-MODEL.md](../security/THREAT-MODEL.md)):** time-based one-time codes (TOTP) and single-use
  recovery codes. Recovery codes are stored hashed. A TOTP secret must be readable to check a
  code, so it is stored encrypted under a Hub key kept outside the database (same rule as the
  vault key-encryption key, TO-BE section 6).
- **Passkeys (M17):** WebAuthn credentials registered per person. The Hub stores public key,
  credential id, signature counter, authenticator transports and a name. A passkey may serve as
  the only factor (it is itself two-factor on the authenticator) or as the second factor after a
  password. The Rust WebAuthn library is to be chosen in M17 after checking its maintenance and
  support policy; none is named here.
- **Assurance level per session:** `password`, `password+second_factor`, `passkey`. Policies
  (section 7) state the level an action needs. Step-up accepts a passkey assertion or a password
  plus a second factor, and keeps today's 10-minute window.
- **Lock-out recovery:** a second factor is required only after the person has saved recovery
  codes. If every factor is lost, an instance administrator with host access uses a one-time
  recovery file, built like today's setup-token flow (`gateway/src/auth.rs:138-167`): a file in
  the private data folder, read once, deleted after use, audited.

### 3.2 Sessions and their revocation on open sockets

A session row gains `user_id`, `device_id` (null for a plain browser), `assurance`,
`step_up_until`, `revoked_at`, `revoked_by`, `revoke_reason`. It is not deleted one day after
expiry as today (`gateway/src/auth.rs:258`) but kept for the audit retention period, so that
"which session approved this" keeps an answer ([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):44, A3).

Every open socket (sync, terminal attach, Mode B relay carriage) registers its **principal set**:
session id, user id, device id, organization ids and grant ids it currently relies on. Every
change that can remove access publishes an **authorization change** naming the affected ids.

```mermaid
sequenceDiagram
  participant Admin as Admin client
  participant API as Hub route
  participant AZ as C3 authorization
  participant DB as PostgreSQL
  participant SK as open socket task
  Admin->>API: revoke grant G (step-up)
  API->>AZ: authorize admin action
  API->>DB: mark G revoked and write audit and outbox rows in one transaction
  API->>AZ: publish change for grant G
  AZ-->>SK: change signal with affected ids
  SK->>AZ: re-evaluate own principal set
  alt scope gone completely
    SK-->>SK: close the socket with an auth close code
  else part of the scope gone
    SK-->>SK: drop rows and topics, send a fresh filtered snapshot
  end
```

- In one process the signal is an in-memory broadcast, as the phone signal today. When workers
  run as separate processes (TO-BE section 11), PostgreSQL `LISTEN/NOTIFY` carries it; no Redis.
- Terminal streams that lose `view` close; a stream that loses `control` loses its lease at once
  (the core's lease is released through the owning endpoint, as `release` does today).
- Machine links: a revoked machine or enrollment closes its link, as device revocation does
  today (recorded 2026-11-28, [../audit/SECURITY-GAP-ANALYSIS.md](../audit/SECURITY-GAP-ANALYSIS.md):49).
- Temporary grants expire by the same path: a timer publishes the change at the expiry time.
- **Measurable target (OD-10, confirming SC-7; engineering target until measured):** from the
  revoking request's successful answer to the last affected socket losing the scope: at most 5 s
  at the 99th percentile, never more than 30 s under healthy connectivity.
- **Partitioned machines (OD-10):** a machine that cannot reach the Hub keeps acting only under
  bounded leases (control leases, execution leases, cached grants) with an expiry. When a lease
  expires without renewal the machine fails closed: it refuses new Hub-originated operations
  until it can re-validate.

## 4. Tenancy (C2): users, organizations, clients, workspaces, projects

Organization → client → workspace → project (TO-BE section 8; OD-4, which supersedes the Q4
default). A client is either a **client group** inside an organization or an **independent client
organization** with its own isolated tenant boundary; the independent form is preferred where a
client needs its own users, permissions, infrastructure and history. Each organization has its own
machine registry, users and permissions, SSH credentials, agent sessions, task history, activity
logs, retention and recording policies and Second Brain integrations. A person may hold
memberships in several organizations and switches between the permitted ones with the
**organization switcher** in every app; each request is evaluated in exactly one organization.

| Entity | Key fields (logical; schema in `../database/POSTGRESQL-SCHEMA.md`) | Rules |
|---|---|---|
| User | id, username, display name, optional e-mail, status (active, suspended, removed), `instance_admin` | removing a user keeps the id for audit; personal data can be cleared |
| Organization | id, name, kind (`standard` or `client`), optional managing organization (for display and switching only, never for access), settings, policy references | tenant boundary: every row, event, recording and embedding carries its id; nothing crosses it, also not to a managing organization |
| Membership | user, organization, role, optional client list | "member" is a membership, not a role (OD-9, confirming SC-1) |
| Client (group) | id, organization, name, policy references | a group inside the organization with its own grants and policies; a client with its own users, permissions, infrastructure and history is an independent organization instead (OD-4) |
| Workspace | id, organization, optional client, name | not a terminal "space" (SC-4; decided by Q7a, owner 2026-12-11: workspace is the tenancy and project grouping concept, space the terminal layout concept, kept separate in APIs, schema and UI) |
| Project | id, workspace, name, repository references | groups tasks, activity and knowledge |
| Invitation | id, organization, role, client scope, token hash, expiry, created by, accepted by | single use; shown as a link or code to the inviting Admin; no mail server is assumed |

## 5. Devices (C4) and machines (C5, C6)

**Device registry.** The two device tables (`devices`, `mobile_devices`,
[../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):94) become one registry with a `kind` and a
**capability class**. A device belongs to one person. Pairing keeps today's flow (window, hashed
code, fingerprint tick, step-up; `gateway/src/pairing.rs:397-416`); an Admin may approve a
member's device, a person may pair their own. Today's fingerprint shown for the tick is 64 bits
(`protocol/rea-protocol/src/ids.rs:247-252`); the target for device pairing, as for machine
enrollment, is a human-verifiable fingerprint of at least 128 bits with full public-key
verification and pinning (OD-10; for device pairing **decided by Q11, owner 2026-12-11: from M14**, shown as grouped hexadecimal per Q14). Already paired devices keep their keys; only the displayed
form changes.

| Class | Kinds | May | May not |
|---|---|---|---|
| `full` | browser session, desktop app, `opx` CLI | everything the person's role and grants allow | — |
| `handheld` | Android phone and tablet, iOS later | today's route list (`gateway/src/mobile.rs:56-76`) widened per milestone (M25) by policy | Hub settings, vault administration, enrollment |
| `glance` | Wear OS (M27) | notifications, counters, decide approvals that a policy marks `glance_ok` | open a terminal, type, read output |

**Machine registry (summary).** The Hub is authoritative for machine records, groups, tags,
favourites, capabilities, connection method, health, last seen and credential references; the
machine is authoritative for its live terminals and its own policy. Full design:
[MACHINE-REGISTRY.md](MACHINE-REGISTRY.md). Enrollment (single-use token, administrator approval,
machine key) is separate from device pairing (TO-BE section 5); detail in
[REMOTE-AGENT.md](REMOTE-AGENT.md). Vault credentials: [SSH-VAULT.md](SSH-VAULT.md).

## 6. Authorization (C3)

### 6.1 Roles and grants

Roles and the capability table are TO-BE section 10 (OD-9, confirming SC-1), unchanged here.
"Owner" and "Admin" are short for Organization Owner and Administrator. The Organization Owner
does not bypass machine-level authorization (OD-9). A role allows a
*kind* of action; a **machine grant** allows it on a machine. Grant fields: principal (user or
service identity), target (machine or machine group), capability set, optional folder roots,
optional client scope, `not_after`, issued by, reason. Owner and Admin issue grants, also to
themselves, each one audited (SC-3).

**Grant vocabulary (decision proposed here).** TO-BE section 10 names `arrange` and `commit`; the
machine's wire capabilities are `layout_edit` and `git_write`
(`protocol/rea-protocol/src/wire_connector.rs:241,253`). To keep one vocabulary, grants use the
wire names: `view`, `layout_edit`, `control`, `start`, `end`, `files`, `git`, `git_write`,
`agent_answer`, plus the new `files_write`, `vault_use`, `tasks`, `approve`, `relay` (Mode B
target use, [EXECUTION-PLANE.md](EXECUTION-PLANE.md)) and `recording_view`.

### 6.2 The chain, as one function

```mermaid
flowchart LR
  A["1 Identity: session or service token valid"] --> B["2 Membership in the object's organization and client"]
  B --> C["3 Role allows the action kind"]
  C --> D["4 Live machine grant with the capability"]
  D --> E["5 Device class allows it"]
  E --> F["6 Machine-side policy allows it"]
  F --> G["7 Control lease, for input only"]
```

Steps 1 to 5 run in the Hub's C3 module as `authorize(principal, action, resource) -> Decision`.
Step 6 runs on the machine (E4 reads its own policy; the Hub holds a read-only copy only to grey
out buttons). Step 7 runs in the machine's core (ADR-16, `docs/ARCHITECTURE-DECISIONS.md:209-236`).
A denial at any step returns the same shape for "does not exist" and "not allowed" where the
object belongs to another tenant, so a denied caller learns no id, name or count.

**Database layer.** Every tenant table has row-level security keyed on the organization id set
for the transaction from the authorized principal. The application role cannot bypass it (no
`BYPASSRLS`, not the table owner). Detail: `../database/POSTGRESQL-SCHEMA.md`.

### 6.3 Enforcement points

Every handler takes an `Authorized<A>` extractor instead of calling `session`/`change_guard`
itself. A CI test parses the router (as the existing route test does, `gateway/src/api_v2.rs:1352`)
and fails if any route has no declared action. "Steps" refers to the chain in 6.2.

| Route group (today's file) | Action declared | Steps checked in the Hub | Machine side |
|---|---|---|---|
| `/api/v1/health`, `/ready` (`gateway/src/api.rs:62-63`) | public | none; `ready` reveals only true or false | — |
| `/api/v1/setup` (`api.rs:64`) | first-run | setup token file only; closed once any user exists | — |
| `/api/v1/auth/*`, `/sessions` (`api.rs:65-70`) | self | 1; a person sees and revokes only their own sessions; Admin revokes a member's sessions (audited) | — |
| `/api/v1/admin/info` (`api.rs:71`) | instance admin | 1, `instance_admin` flag; no client content (OD-9) | — |
| `/api/v1/machines`, `/terminals`, `/attach`, `/agents`, `/files`, `/git` (`api.rs:72-87`) | **removed** | v1 machine routes lack step-up and audit ([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):116, E4); closed in M14 before any grant exists | — |
| `/api/v2/hub` (`api_v2.rs:48`) | public | none: Hub identity for pairing | — |
| `/api/v2/auth/reauth`, `/mobile/reauth` (`api_v2.rs:49,68`) | self | 1 | — |
| `/api/v2/settings/ecosystem` (`api_v2.rs:50`) | org policy or instance admin | 1-3; split: Hub-wide switches need `instance_admin`, per-organization switches Owner or Admin | — |
| `/api/v2/pairing/windows*`, `/pairing/requests` approve, deny, list (`api_v2.rs:51-55`) | device pairing | 1-3; own device for anyone, a member's device for Owner or Admin; step-up | — |
| `/pairing/requests` submit, poll; `/device/self/revoke`; `/mobile/pairing/*`, `/mobile/self/revoke`, `/mobile/hello` (`api_v2.rs:53-57,64-67`) | device self | the device's signature only, as today | — |
| `/api/v2/devices*` (`api_v2.rs:58-60`) | device admin | 1-3; own devices, or all devices of the organization for Owner or Admin | — |
| `/api/v2/connector` (`api_v2.rs:61`) | machine link | machine key handshake (today's mutual proof, `gateway/src/link.rs:1124-1140`); enrollment live | link accepted only by the machine's pinned Hub key |
| `/api/v2/sync/status`, `/events` (`api_v2.rs:69,71`) | subscribe | 1, 2, 5 at upgrade; per topic and per row audience (6.4) | — |
| `/api/v2/attach/{id}/{*address}` (`api_v2.rs:72`) | `view`; `control` for take | 1-5 at upgrade and on every `take` | 6 policy `view`/`control`; 7 lease |
| `/api/v2/machines` create, edit, forget, review, rebind, host-key, sightings, import, merge (`api_v2.rs:73-86`) | machine admin | 1-3 (Owner or Admin), organization and client scope | — |
| `/machines/{id}/connect` (`api_v2.rs:83`) | `vault_use` | 1-5 | sshd or relay allow-list |
| `/machines/{id}/workspace`, `/workspace/ops`, `/terminals` (`api_v2.rs:87-89`) | `view`; `layout_edit`; `start` | 1-5 | 6 policy switch of the same name |
| `/terminals*`, lease, seen, pin (`api_v2.rs:90-95`) | `view`; `control` | 1-5 | 6; 7 for lease |
| `/agents`, `/inbox`, `/inbox/{id}/seen` (`api_v2.rs:96-98`) | `view` | 1-5; rows filtered | — |
| `/inbox/{id}/answer` (`api_v2.rs:99`) | `agent_answer` + `approve` | 1-5; scoped approval record ([ORCHESTRATION-PLANE.md](ORCHESTRATION-PLANE.md) section 8) | 6 `agent_answer`; 7 lease epoch |
| `/prefs` (`api_v2.rs:101`) | self | 1; per person | — |
| `/machines/{id}/files/*` (`api_v2.rs:103-109`) | `files`; `files_write` for change, upload | 1-5; folder roots from the grant | 6 `files`; confined roots |
| `/machines/{id}/git/*` (`api_v2.rs:110-116`) | `git`; `git_write` for stage, unstage, commit, worktree add | 1-5 | 6 `git`, `git_write` |
| New: organizations, members, invitations, clients, workspaces, projects | tenancy admin | 1-3 | — |
| New: grants, policies | grant admin; policy admin | 1-3; step-up; MFA assurance by policy | policies pushed, the machine decides |
| New: vault ([SSH-VAULT.md](SSH-VAULT.md)) | vault admin; `vault_use` | 1-5; step-up | — |
| New: tasks, workflows, approvals | `tasks`; `approve` | 1-5 per target machine | 6 per operation |
| New: activity, audit, recordings, exports ([DATA-PLANE.md](DATA-PLANE.md)) | read activity; read audit; `recording_view`; export | 1-3, policy; audience filter | — |
| New: knowledge, MCP ([KNOWLEDGE-PLANE.md](KNOWLEDGE-PLANE.md)) | knowledge read | 1-3 or service scope; audience filter before ranking | — |
| New: admin (Hub settings, backups, updates) | instance admin | 1 plus `instance_admin`; step-up | — |

### 6.4 Socket subscriptions

| Topic (`protocol/rea-protocol/src/wire_sync.rs:28-41`) | Row is sent to |
|---|---|
| `machines` | principals with any grant on that machine, plus Owner and Admin of its organization |
| `devices` | the device's person; Owner and Admin of the organization |
| `workspaces`, `terminals`, `leases`, `inbox` | principals with `view` on the owning machine |
| `prefs` | the person only |
| `pairing` | Owner and Admin, and the person whose window it is |
| `sync` | the subscribing session only |
| New `tasks`, `approvals` | task: its creator and holders of `tasks` on its machine; approval: its addressees |
| New `tenancy`, `grants`, `enrollments`, `credentials`, `alerts` | as defined in [SYNC-ENGINE.md](SYNC-ENGINE.md) section 3 (Admin audience, or own grants) |

The filter runs once per event per subscriber against a cached decision set that the change
signal (3.2) invalidates. Counts in snapshots are computed after filtering. The event audience
itself and the `delete` events sent when it shrinks are specified in
[SYNC-ENGINE.md](SYNC-ENGINE.md) section 9; this file supplies the decision function.

### 6.5 Machine operations

| Operation | Hub check (C3) | Machine check (E4) | Core check (E1) |
|---|---|---|---|
| Connector ops `WorkspaceEdit`, `TerminalStart`, `TerminalEnd`, `TerminalRead`, `StreamOpen`, `LeaseTake`, `AgentAnswer`, `Files`, `Git` (`protocol/rea-protocol/src/wire_connector.rs:2112-2128`) | the matching grant: `WorkspaceEdit` → `layout_edit`; `TerminalStart` → `start`; `TerminalEnd` → `end`; `TerminalRead`, `StreamOpen` → `view`; `LeaseTake` → `control`; `AgentAnswer` → `agent_answer` + `approve`; `Files` → `files` or `files_write`; `Git` → `git` or `git_write` | policy switch, folder roots, op-id dedupe (`connector/src/ops.rs:8-12`) | lease for input |
| Mode A SSH session | `vault_use` + target capability | sshd and the authorized key | — |
| Mode B relay stream | `relay` for that `host:port` | connector allow-list | — |
| Task step dispatch | the task creator's grants at dispatch time, not at creation time | policy | lease when typing |

## 7. Policies (C9)

Versioned policy documents attached to instance, organization, client, workspace, machine or
session. Kinds: session (lengths, required assurance per role), device (phones allowed, glance
approvals), recording (OD-1: security audit metadata always on; structured command history and AI
prompt and task history on after an explicit workspace setup authorization; full terminal
recording off by default and output-only, OD-6; client machines only under an authorized
client-specific policy; keystroke logging off; authentication input never recorded; policy at
workspace, client, machine and session level), retention (OD-7 defaults), approval (who must approve which action, expiry),
export, knowledge indexing, connector and relay, resume of programs after restart
([EXECUTION-PLANE.md](EXECUTION-PLANE.md) section 3). Rule: the most restrictive applicable value
wins, and the machine's own policy is the last word. Today's Hub-wide switches
(`connectors_enabled`, `mobile_enabled`, `gateway/src/db.rs:40-48`) become instance-level policy
values with an organization-level override that may only narrow them.

## 8. Administrative APIs (C10)

Admin functions: users and memberships, invitations, roles, grants (also temporary), devices,
machines and enrollment, vault, policies, service identities, audit reading, backups, Hub
settings, runtime and dependency status from the upstream lock
([../upstream/UPSTREAM-INTEGRATION-PLAN.md](../upstream/UPSTREAM-INTEGRATION-PLAN.md) section 6).
Every admin write: step-up, assurance per policy, an audit record (D2) and an outbox row in the
same transaction. Contracts: `../api-contracts/` (stage D, another agent).

## 9. The current `owner` becomes the first Owner and instance administrator

Run once by the migration (M13; mechanics in `../database/MIGRATION-PLAN.md`):

1. Create user U from row `owner` id 1: same username, same Argon2id hash. `instance_admin = true`.
2. Create organization O ("default", renameable) and membership (U, O, Owner).
3. Every machine record joins O, no client. U receives a grant on each machine with every
   capability it can use today. The machine's own policy still limits it, exactly as today.
4. Every paired desktop and phone becomes a device of U, keeping its key and id (SC-6; master
   prompt section 15: no replacement identity caused by a migration).
5. Live session rows gain `user_id = U`; nobody is signed out.
6. Audit rows with actor `owner` from successful actions map to U, because one account existed by
   construction (`gateway/src/db.rs:31`). `login_failed` rows get a null actor: the person who
   typed the password is unknown ([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):45, A4).
   Old rows keep their original text in a `legacy_detail` field.
7. Hub switches become instance policy values with the same values.

## 10. Left open

- Separating people who share the Hub container's OS user ([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):49, A8).
  Until it is built, a Hub-owned machine is granted to people of one client only (TO-BE section 9)
  and the grant screen says that any `control` there is shared with every other grantee.
- Answered by the owner: a person may hold memberships in several organizations and switch
  between them (OD-4). Which client groups are moved into independent client organizations is a
  per-client decision at M17 (client workspace administration, OD-8).
- The WebAuthn library (M17). The TOTP parameters are decided (M13-S8, 2026-12-24): SHA-1, 6 digits, 30 s, one step of drift, each code once.

## 11. Acceptance criteria (M13 for identity, tenancy and the migration; M14 for roles, grants and revocation, OD-8; M17 for multi-user administration and passkeys)

1. A route-coverage test lists every route in the router and fails on one without a declared action.
2. For each route group in 6.3, a test with a principal lacking exactly one chain step gets a
   denial, and for a foreign-tenant object the same answer as for a missing one.
3. Revocation timing test: 50 open sockets (sync and attach) across two principals; revoking a
   grant, membership, device, session and machine in turn removes the scope within 5 s at the
   99th percentile and never later than 30 s; sockets of the other principal are untouched.
4. A sync subscriber without a grant receives no row, count or snapshot entry of that machine.
5. Migration on a copy of a v0.12.0 fixture: the owner signs in with the old password, keeps its
   sessions, devices and machines, and holds the Instance Administrator flag (OD-9).
6. Row-level security test: the application role, with no organization set, reads zero rows.
7. Passkey and TOTP sign-in, step-up with each factor, and the recovery-file path, each audited.
8. The Instance Administrator without a membership in an organization reads none of its terminals,
   activity, recordings, prompts or knowledge; emergency access needs a reason and step-up,
   expires, and is visible in that organization's audit log (OD-9); without MFA, or without organization-owner approval where the organization requires it (default for independent client organizations), no access starts (Q12).
9. A person with memberships in two organizations sees only the selected organization's rows in
   every route and topic; switching changes the scope without leaking counts (OD-4).
10. The Organization Owner without a grant on a machine is denied every machine operation on it
   (OD-9).

## 12. Security considerations

- One function deciding access is one place to get wrong: it gets property tests over generated
  principals and resources, and every decision on a write is audited.
- Audience filtering must happen before serialization, never in the client.
- A revocation signal that is lost must not keep access: the 30 s re-check stays.
- Service tokens are shown once, stored hashed, scoped read-only, expire, and are refused on
  every interactive route.
- The recovery file is as powerful as the setup token: it needs host access, is single use and is
  audited.
- AR-1 and AR-7 (TLS terminator and local proxy header, `docs/ECOSYSTEM-SECURITY.md:140,146`)
  are unchanged by this design. Their gates are retained and are not accepted by the 2026-12-11 architecture approval ([../security/THREAT-MODEL.md](../security/THREAT-MODEL.md) section 13).

## 13. Owner decisions of 2026-12-11 (Q7a, Q7c, Q11, Q12)

Source: owner decision, 2026-12-11, recorded in
[../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md) "Owner decisions of 2026-12-11".

- **Q7a (approved).** Workspace is the tenancy and project grouping concept. Space is the terminal
  layout concept. They stay separate in APIs, schema and UI (section 4, Workspace row).
- **Q7c (approved).** Machine and device identities are separate (section 3); existing desktop
  identities and pairings are preserved through the migration (section 9, step 4).
- **Q11 (approved).** Device pairing uses a human-verifiable fingerprint of at least 128 bits from
  M14, with complete cryptographic key verification and pinning (section 5).
- **Q12 (approved with conditions).** Emergency access must be scoped, time-limited, read-only,
  reason-bound, MFA-protected and audited. Independent client organizations require
  organization-owner approval by default. The Instance Administrator must never automatically
  inherit access to client data. What this changes in section 3: the step-up for emergency access
  is a second factor (MFA), not a password alone; for an independent client organization the
  request waits for its Organization Owner's approval before any access starts (the default; who
  may change that default for one organization is not decided: NOT CONFIRMED); the request, the
  approval or denial, the start and the end are each audited.
  The schema consequences are a design note in
  [../database/POSTGRESQL-SCHEMA.md](../database/POSTGRESQL-SCHEMA.md) section 17. M13 builds the
  schema part, M14 the route part.
