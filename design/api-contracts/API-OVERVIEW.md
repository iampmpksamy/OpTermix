# OpTermix API overview: versions, authentication, errors, limits

**Status: PROPOSAL, NOT BUILT** for everything marked proposed. What exists is cited from the code
of branch `milestone/m11-architecture` (release v0.12.0). Written 2026-12-10, Milestone 11 stage
D, for master prompt section 25. No test was run for this file. **Corrected 2026-12-11:** section 13 adds the orchestrator routes, rules and error codes of the M11 final corrections ([../orchestration/ORCHESTRATOR-DESIGN.md](../orchestration/ORCHESTRATOR-DESIGN.md) section 20).

The route list itself is [openapi.yaml](openapi.yaml) (OpenAPI 3.1, every operation marked
`x-status: existing` or `x-status: proposed`). Socket messages are in
[WEBSOCKET-CONTRACTS.md](WEBSOCKET-CONTRACTS.md). Threats and controls are in
[../security/THREAT-MODEL.md](../security/THREAT-MODEL.md). Roles, grants and the authorization
chain come from [../system-map/TO-BE.md](../system-map/TO-BE.md) sections 9 and 10 (SC-1 to SC-3,
confirmed by the owner decision OD-9). "Owner" and "Admin" below are short for Organization Owner
and Administrator. Data shapes behind the new groups are owned by the parallel stage D files in
`design/database/`, `design/activity/`, `design/knowledge/` and
`design/orchestration/ORCHESTRATOR-DESIGN.md`; where they differ from this file, theirs win for
storage and this file wins for the wire.

## 1. What this file decides, and what it leaves open

Decides (pending the owner): new route groups are added to `/api/v2` without a `/api/v3`;
organization scoping by path; discovery through `GET /api/v2/hub`; the deprecation windows; one
authentication scheme per client kind; cursor pagination; `op_id` on every new mutation; the error
shape stays; the secret-field rule and its check.

Leaves open: exact request and response bodies of the new groups (they follow the stage D data
designs and are fixed in the milestone that builds each group); numeric rate limits for the new
groups (set from measurements in that milestone); the desktop-as-client and CLI signing schemes
(M24).

## 2. Surfaces today

| Surface | Path | Defined in | Who uses it today |
|---|---|---|---|
| HTTP `/api/v1` | 26 route lines, 29 operations (`gateway/src/api.rs:60-87`) | M07; explicit, validated operations (`api.rs:1-3`) | today's web app for sign-in, setup and browser sessions (`web/src/app/core/api.ts:53-55`); the desktop's REMOTE script for Files (`api.rs:524-525`); M07 clients |
| HTTP `/api/v2` | `gateway/src/api_v2.rs:44-120` | M08 to M10 | web app, connector device routes, Android app |
| Phone signed requests | middleware on `/api/v2` (`gateway/src/main.rs:168`, `gateway/src/mobile.rs:56-76`) | `rea-mobile.v1` (`protocol/rea-protocol/src/wire_mobile.rs:1-15`) | Android phone and tablet |
| WebSocket `rea-sync.v1` | `GET /api/v2/events` | `protocol/rea-protocol/src/wire_sync.rs` | web, Android |
| WebSocket `rea-terminal.v2` | `GET /api/v2/attach/{id}/{*address}` | `protocol/rea-protocol/src/wire_terminal.rs` | web, Android |
| WebSocket `rea-terminal.v1` | `GET /api/v1/attach/{*address}` | `gateway/src/ws.rs:1-2,42` | M07 clients |
| WebSocket `rea-connector.v1` | `GET /api/v2/connector` | `protocol/rea-protocol/src/wire_connector.rs` | desktop connector |

Protocol names are constants in `protocol/rea-protocol/src/lib.rs:52-60`; `GET /api/v2/hub`
advertises the four of `PROTOCOLS` (`gateway/src/api_v2.rs:266`). `rea-terminal.v1` is not in that
list. Every `/api/` answer carries `x-request-id` and `Cache-Control: no-store`
(`gateway/src/main.rs` `request_id`).

Documented but not routed: `docs/HUB-ARCHITECTURE.md:326-332` lists `POST /api/v2/sync/now`,
`POST /api/v2/sync/repair`, `GET /api/v2/export`, `GET /api/v2/audit` and
`GET /api/v2/diagnostics`; none of them is in `api_v2.rs:44-120`. They are carried as proposed in
[openapi.yaml](openapi.yaml). The document and the code disagree; the code is what exists.

## 3. Versioning and compatibility policy

### 3.1 HTTP

| Change | Allowed within `/api/v2`? | Rule |
|---|---|---|
| New route or route group | yes | announced in `GET /api/v2/hub` `features` (proposed field, below) |
| New field in a response | yes | clients ignore unknown response fields: the rule today for Hub → client types (`wire_sync.rs:6`, `wire_mobile.rs:12-13`) |
| New optional field in a request | **only after discovery** | request bodies refuse unknown fields (`wire_sync.rs:6`), so an old Hub answers `400`/`422`. A client sends a new field only when `features` names it |
| New error code | yes | clients treat an unknown code by its HTTP status |
| Renamed or removed field, route, or meaning | **no** | needs `/api/v3` |
| Branding rename of a wire name | **never** | SD-5: `rea-*` names do not change for cosmetic reasons |

**Discovery (proposed, additive).** `GET /api/v2/hub` (public today, `api_v2.rs:275-280`) gains
`features: [string]`, for example `orgs.v1`, `vault.v1`, `enrollment.v1`, `tasks.v1`, `schedules.v1`, `templates.v1`, `artifacts.v1`,
`approvals.v1`, `activity.v1`, `audit.v1`, `recordings.v1`, `nas.v1`, `knowledge.v1`,
`updates.v1` for HTTP route groups, plus, per socket protocol, its own `features` and `topics`
lists ([../architecture/SYNC-ENGINE.md](../architecture/SYNC-ENGINE.md) section 11; machine-link
features in [WEBSOCKET-CONTRACTS.md](WEBSOCKET-CONTRACTS.md) section 10). It lists names only,
never per-tenant data, so it stays safe to serve without a session. A 0.12.0 Hub sends none:
clients read that as "none of them".

**Organization scoping (proposed).** New tenant data lives under
`/api/v2/orgs/{org_id}/...`. A client is a client group inside an organization or an independent
client organization (`Org.kind = client`), which is addressed like any other organization (OD-4).
Every app has an **organization switcher** (OD-4): it lists `GET /api/v2/orgs` and puts the
selected id in the path or in `?org=`. Existing routes keep their paths and act in the caller's
organization; when a person belongs to several, an existing route answers `409 org_required`
unless the request names one with `?org=<org_id>`. A person with one membership is never asked.
Instance-wide routes (Hub settings, updates, backups) live under `/api/v2/instance/...` and need
the Instance Administrator (OD-9), which gives no access to client content; emergency access is
its own audited route, `/api/v2/orgs/{org_id}/emergency-access`. The MCP server is one more surface, `POST /mcp`
(Streamable HTTP, JSON-RPC 2.0, read-only tools, service identity token:
[../knowledge/MCP-SERVER.md](../knowledge/MCP-SERVER.md) section 3); it is listed in openapi.yaml
as an endpoint only, its bodies being the MCP specification's. Disagreement to settle in M26:
[../knowledge/SECOND-BRAIN-INTEGRATION.md](../knowledge/SECOND-BRAIN-INTEGRATION.md) section 4.1
lists the knowledge routes without the organization prefix (`/api/v2/knowledge/...`), because a
service identity is bound to one organization. [openapi.yaml](openapi.yaml) carries the same
routes under the prefix, so that one rule covers every new group; for a service identity the
prefix must equal its own organization or the answer is `404`.

**`/api/v3`** is introduced only for a change the table above forbids. It runs beside `/api/v2`;
both are served by one Hub; v2 keeps working for its window (3.3).

### 3.2 WebSocket protocols

| Rule | Today | Target |
|---|---|---|
| A protocol version is its name | `rea-sync.v1`, `rea-terminal.v2`, `rea-connector.v1` in `Sec-WebSocket-Protocol` (`gateway/src/sync_ws.rs:105`, `attach_v2.rs:106`, `link.rs:880-889`) | a breaking change is a new name, for example `rea-sync.v2` |
| Negotiation | the Hub accepts exactly one name per route | the client offers its names, newest first; the Hub picks the newest it speaks and echoes it; `GET /api/v2/hub` `protocols` lists what the Hub speaks |
| Additive messages | Hub → client types are lenient (`wire_sync.rs:6`); client → Hub types refuse unknown fields and an unknown message closes 4400 (`sync_ws.rs:287`) | a new client → Hub message or topic is sent only when `features` or the socket's hello names it |
| Connector | `hello.protocol` must equal `rea-connector.v1`, else close 4426 (`link.rs:1187-1188`) | additions stay inside `rea-connector.v1`, sent only after the Hub announced them; `rea-connector.v2` only for a change an old peer would misread (WEBSOCKET-CONTRACTS section 10) |
| Compatibility gate | — | for any new protocol version: old client with new Hub, new client with old Hub, both new, for pairing, sync, attach and Needs You ([../branding/BRAND-MIGRATION-PLAN.md](../branding/BRAND-MIGRATION-PLAN.md) G9) |

### 3.3 Deprecation windows (proposed)

| Item | Window | Signals |
|---|---|---|
| An `/api/v2` route replaced inside v2 | at least two minor releases **and** 6 months after the replacement ships | `Deprecation` and `Sunset` response headers (IETF RFC 9745 and RFC 8594); an entry in the release notes; an audit row each time a deprecated route is used, so the owner sees who still calls it |
| `/api/v2` after `/api/v3` ships | at least 12 months, and until every supported first-party client has a release that no longer calls it | same |
| `/api/v1` | its machine routes are deprecated and closed in M14 (they bypass step-up and host-key confirmation: [../audit/SECURITY-GAP-ANALYSIS.md](../audit/SECURITY-GAP-ANALYSIS.md):65). Sign-in, setup and sessions stay, because today's web app uses them (`web/src/app/core/api.ts:53-55`), until `/api/v2` has its own and the window has passed. The Files and Git routes go when the desktop's REMOTE script no longer calls `/api/v1/files/change` | same |
| A WebSocket protocol version | as `/api/v2` after `/api/v3` | the old name stays offered by the Hub; `rea-terminal.v1` follows `/api/v1` |

A security fix may shorten any window. The owner decides, and the release notes say so.

## 4. Authentication per client kind

| Client kind | Credential | Today | Target |
|---|---|---|---|
| Browser (web app) | session cookie `__Host-` (HttpOnly, SameSite=Strict, Secure with `REA_GW_COOKIE_SECURE=1`), CSRF token in `x-csrf-token` plus exact `Origin` on changes (`gateway/src/api.rs:161-188`); step-up by password, 10 min (`api_v2.rs:161-168`, `limits.rs:135`) | owner only | the same cookie, bound to one person and organization (M13); step-up asks the second factor: TOTP and passkeys (milestone: THREAT-MODEL section 8 asks TOTP before the vault holds a real key; [../architecture/CONTROL-PLANE.md](../architecture/CONTROL-PLANE.md) section 3.1 builds both in M17; the owner decides) |
| Phone, tablet, watch | `Authorization: Rea-Mobile v=1,device=…,ts=…,nonce=…,sig=…`: ECDSA P-256 over method, path and query, body hash, time and nonce; nonce accepted once; no cookie, no token (`wire_mobile.rs:215-260`; `mobile.rs:585-637`) | route allow-list `mobile.rs:56-76` | unchanged scheme; the device belongs to a person (M17); the allow-list grows only by a written decision, as today |
| Desktop connector (device) | Ed25519 mutual authentication inside the socket (`docs/SYNC-PROTOCOL.md:204-222`); device routes refuse any cookie or `Origin` and take 4 KiB bodies (`api_v2.rs:186-200`) | exists | unchanged; enrollment as a machine adds a machine record, not a new key (SC-6) |
| Headless agent | machine key; the connector handshake with an enrollment token used once (M16) | NOT IMPLEMENTED | `POST /api/v2/enrollment/claim` then the link |
| Desktop app as a client | — (the desktop binary has no Hub client: `docs/ECOSYSTEM-SECURITY.md:182`) | NOT IMPLEMENTED | a signed-request scheme modelled on `rea-mobile.v1` with its own prefix and key; decided in M24 |
| `opx` CLI | — | launcher only (M12-S6): runs `optermix-desktop` and `optermix-connector`; no API of its own | paired like a device; signed requests; decided in M24 |
| Service identity (Second Brain, MCP) | — | NOT IMPLEMENTED | `Authorization: Bearer <token>` accepted **only** on a listed set of read routes, as phones are limited today; refused everywhere else as `/api/v2` refuses `Bearer` today (`api_v2.rs:140-147`) |

A credential of one kind is refused on the routes of another (today: `api.rs:107-133`, TM-34,
TM-35). The target keeps that rule for every new kind.

## 5. Authorization per route group

Key: **S** = session or signed request of a person; **CSRF** = cookie changes need CSRF and
Origin; **Step** = step-up; **Grant(x)** = a machine grant with capability x (SC-3, in the wire vocabulary of [../architecture/CONTROL-PLANE.md](../architecture/CONTROL-PLANE.md) section 6); **Role** =
organization role from TO-BE section 10; **Dev** = device class must allow it.

| Group | Read | Change | Notes |
|---|---|---|---|
| `/hub` | public | — | identity and discovery only |
| `/auth/*`, `/sessions` | S | CSRF; password change Step | own sessions only (M13) |
| `/settings/ecosystem`, `/instance/*` | S + Instance Administrator | Step | OD-9; no client content |
| emergency access | Owner, Auditor of the organization; the Instance Administrator its own records | Instance Administrator, Step with MFA, reason and expiry; Organization Owner approval by default for independent client organizations (Q12) | OD-9; Q12 (owner, 2026-12-11): scoped, time-limited, read-only, reason-bound, MFA-protected, audited; the approval route is not yet in openapi.yaml (design note, POSTGRESQL-SCHEMA.md section 17.1) |
| workspace history authorization | Owner, Admin | Owner, Admin (own personal workspace: its owner), Step | OD-1; turns on command and AI prompt history, not output recording |
| pairing windows, approve, deny | S + Owner or Admin | Step for open and approve (today) | approvers see the fingerprint (AR-4); target at least 128 bits with full key pinning (OD-10; 64 bits today); **decided for device pairing from M14 (Q11, owner 2026-12-11)**, shown as grouped hexadecimal; verification is of the full key, never of the displayed fingerprint (Q14) |
| `/devices` | own devices; Owner/Admin all | Step | |
| `/machines` registry | Role, filtered to granted machines | Owner/Admin, Step for add, forget, merge, rebind, import (today the same ten step-up routes: SGA:36) | |
| workspace, terminals, leases, attach | Grant(view) | Grant(control), Grant(start), Grant(end), Grant(layout_edit) | lease rules unchanged (ADR-16) |
| Files and Git | Grant(files), Grant(git) | Grant(files_write), Grant(git_write) and the machine's own `git_write` | machine policy is the last word |
| inbox, approvals | addressed to the caller | Grant(approve); Dev (a watch decides approvals only); revoke: the approver or an Admin | no "always"; a decision names the binding hash it covers (section 13) |
| orgs, members, invitations, clients, workspaces, projects | members | Owner/Admin | |
| grants | Owner/Admin | Owner/Admin, Step | each grant audited |
| vault | Owner/Admin see metadata; others see names of credentials they may use | Owner/Admin, Step; key import is a separate Step action with explicit key selection, and SSH config import is reviewed before records exist (OD-2, M15) | no private key in any answer |
| enrollment | Owner/Admin | Owner/Admin, Step | token shown once |
| tasks, workflows | Grant(tasks) on the target machines | Grant(tasks); publish, schedules, limits: section 13 | runs only through typed ops; history routes are view-only |
| activity | Role (Operator: granted machines; Viewer: own) | ingestion: machine link only | |
| audit | Owner, Admin, Auditor | — (append-only) | |
| recordings | Policy and Role | export Step | every read audited |
| NAS | Grant(view) | Grant(nas_admin) (decided, Q13, owner 2026-12-11), default none; plus step-up and scoped approval for each administrative operation | collectors read-only by default; without an approval control in M20, administrative operations stay disabled (Q13) |
| knowledge | Role, audience-filtered | service identity scopes | read-only for service identities |
| updates | instance admin | instance admin, Step | lock-verified artifacts only |

Every route and socket is in one list test that proves the denials (the pattern of
`every_declared_mutation_refuses_a_cookie_without_csrf`, `gateway/src/api_v2.rs:1394`).

## 6. Error model

**Confirmed in code.** Every error is JSON `{"error": {"code": <string>, "message": <string>}}`
(`gateway/src/api.rs:20-26`; `gateway/src/api_v2.rs:123-129`; the shared type
`protocol/rea-protocol/src/wire_pairing.rs:254-265`). `/api/v2` may add fields **beside**
`error`, at the top level: `current` on `409 rev_mismatch` (`api_v2.rs:235`), `machine_id` on
`409 identity_conflict` (`api_v2.rs:722`), `sighting_id` (`api_v2.rs:957`), `key` (`prefs.rs:244`),
`failing_edit` (`workspace_ops.rs:368`), `server_time_ms` on `401 stale_timestamp`
(`mobile.rs:281`). `/api/v1` errors never carry extras. Internal failures answer `500 internal`
with no detail (`api.rs:34-38`, `api_v2.rs:131-134`).

Codes seen today (not exhaustive): `unauthenticated`, `bad_origin`, `bad_csrf`,
`reauth_required`, `device_credential_refused`, `mobile_not_allowed`, `mobile_disabled`,
`cookie_refused`, `origin_refused`, `bad_credential`, `bad_signature`, `stale_timestamp`,
`unknown_device`, `revoked`, `credential_expired`, `nonce_seen`, `rate_limited`, `not_found`,
`invalid`, `bad_request`, `too_large`, `rev_mismatch`, `identity_conflict`, `busy`, `expired`,
`capability_disabled`, `protected_path`, `refused`, `core_unavailable`, `internal`.

**Target rules (proposed).** The shape stays. New extras stay at the top level. New codes:
`forbidden` (role or grant missing; the message names the missing capability, never another
tenant's object), `org_required`, `approval_required` (`409`, with `approval_id`),
`policy_refused` (a machine or organization policy said no), `feature_unavailable` (`404` for a
group this Hub does not have). An object of another tenant answers `404 not_found`, never `403`,
so existence does not leak. Messages are for people; clients branch on `code`. Orchestrator codes added on 2026-12-11: section 13.4.

## 7. Pagination

Today: no list route paginates; lists return everything (for example `GET /api/v2/machines`,
`GET /api/v2/terminals`); the audit is readable only as its last 20 rows (`api.rs:329`).

Proposed for every new list and for the activity, audit, recordings and knowledge groups:
`?limit=<1..500, default 50>&cursor=<opaque>`; answer `{"items": [...], "next_cursor": <string|null>}`.
The cursor encodes the sort key and the caller's audience; a cursor used by another identity is
refused (`400 invalid`). Order is stable (`occurred_at`, then id) and time-range filters
(`since`, `until`) are required for activity and audit queries. Counts are returned only where the
caller may see every counted row. Existing list routes keep their unpaginated answers inside v2
and gain the parameters only when `features` says so.

## 8. Idempotency

Today: interactive requests carry `op_id` (`op_` + 26 Crockford characters, or a lowercase UUID v4
or v7: `protocol/rea-protocol/src/ids.rs:114-118`) and `issued_at` within 15 s
(`limits.rs:81`). The Hub keeps `op_log` 24 h (`limits.rs:83-84`): a repeat gets the stored
answer and nothing runs twice; the same `op_id` with another body is `422 invalid`
(`gateway/src/workspace_ops.rs:127`); one still running is `409 busy` (`workspace_ops.rs:137`);
a start whose reply was lost answers `202 {status:'unknown'}` and is never retried by the Hub
(`workspace_ops.rs:13-16`). The connector de-duplicates the same ids
(`docs/SYNC-PROTOCOL.md:318-321`).

Proposed:

| Request kind | `op_id` | `issued_at` | Kept |
|---|---|---|---|
| interactive (input, start, end, answers, file writes, commits, approvals decided) | required | required, 15 s | 24 h as today; never queued |
| durable creation (task, workflow run, invitation, grant, enrollment request, vault credential) | required | not required | as long as the created object exists |
| ingestion (activity events from a machine) | `(source_id, source_seq)`, unique at the Hub ([../activity/ACTIVITY-INTELLIGENCE.md](../activity/ACTIVITY-INTELLIGENCE.md) section 12) | `occurred_at` and `received_at` both stored | the retention of the event |
| reads | none | none | — |

`op_id` stays in the body (not an `Idempotency-Key` header) so one rule covers HTTP and the
connector's `req`. A retried durable request with the same `op_id` and body returns the first
answer; with another body it is `422 invalid`, as today.

## 9. Rate limits

Today (all numbers from code):

| Limit | Value | Source |
|---|---|---|
| Sign-in failures | 5 per address, 30 overall, per 10 min (in memory) | `gateway/src/auth.rs:26-28` |
| Pairing requests | 5 per address per 10 min, 10 per hour overall; 5 wrong codes close the window | `limits.rs:127-130` |
| Phone signed requests | 20 per second, burst 60, per device | `limits.rs:151-152` |
| Refused phone requests audited | 30 per address, 300 overall, per 10 min | `limits.rs:157-158` |
| Connector upgrades | 30 per minute per address | `limits.rs:53` |
| Connector ops | 20 per second, burst 50 | `limits.rs:55-56` |
| Connector messages | 300 per second, burst 2000 | `limits.rs:58-59` |
| Connector data frames | 4000 per second, burst 8000 | `limits.rs:63-64` |
| Sync socket messages | burst 20, 10 per second; subscribes burst 5, 0.5 per second | `gateway/src/sync_ws.rs:83` |
| Sync sockets | 8 per session, 64 overall | `sync_ws.rs:45-46` |
| Local preference changes | 5 per second, burst 20 | `limits.rs:207-208` |
| Bodies | 256 KiB default; workspace ops 1.25 MiB; uploads 512 KiB per request; device routes 4 KiB | `limits.rs:198-199`, `files_v2.rs:57`, `limits.rs:128` |

A refused request answers `429 rate_limited`; on sockets close 4429. No `Retry-After` header is
sent today (no match in `gateway/src`).

Proposed: buckets per identity and per organization for the new groups, so one tenant cannot
starve another; `Retry-After` on every 429; ingestion limited per machine with back-pressure
(the machine keeps its outbox); search limited per identity. Numbers are set in each milestone
from a measured load, and written into `limits.rs` like today's.

## 10. No secret-bearing field in a public schema

Rule (master prompt section 25; rule 3 of the threat model): no response schema in
[openapi.yaml](openapi.yaml) or [WEBSOCKET-CONTRACTS.md](WEBSOCKET-CONTRACTS.md) contains a
private key, a password, a password hash, a session token, a seed, a KEK, a provider credential
or a vault plaintext.

| Kind | Allowed where | Marking |
|---|---|---|
| Password, current password, TOTP code | request bodies only | `writeOnly: true` |
| One-time secrets the person must copy (enrollment token, service identity token, recovery codes, TOTP enrolment secret) | the creation response only, once; stored hashed; never readable again | `x-secret: once` |
| Public keys, fingerprints, host keys | anywhere | none |
| Private keys | nowhere, not even in a request: key import uploads `sealed_key`, ciphertext sealed on the client to a one-time public key of the vault (openapi `completeImport`) | — |

Disagreement to settle in M15 (since reconciled in stage D: SSH-VAULT.md section 3 now seals the
key on the client to a one-time vault key; kept here as the record):
[../architecture/SSH-VAULT.md](../architecture/SSH-VAULT.md) section 3 imported a key as an upload
"over the Hub's TLS API, straight to the vault module", with a passphrase used once. That puts the private key, or its passphrase-protected file, in a request
body the Hub process reads. The sealed upload above keeps it out of every schema and of the Hub
process; its cost is client-side sealing code in each app. A host-side import command is the
fallback.

Check (proposed, M12): a CI test loads `openapi.yaml`, walks every response schema and fails on
property names matching `private_key`, `password`, `secret`, `seed`, `kek`, `token` unless the
property is marked `x-secret: once` on a creation response; and the TM-26 scan runs over recorded
API answers of the end-to-end suites.

## 11. Acceptance criteria (for the milestone that builds each group)

1. The group's routes are in `openapi.yaml` with `x-status: existing`, and the file validates
   against the OpenAPI 3.1 schema in CI.
2. `GET /api/v2/hub` lists the group's feature name; a client without it never calls the group.
3. The authorization list test covers every route of the group, including "other tenant: 404".
4. Every mutation takes `op_id`; a replay test returns the first answer.
5. The secret-field check passes; TM-26 finds no secret in recorded answers.
6. Rate limits are in `limits.rs` and a burst test records the 429.

## 12. Security considerations

The public `GET /api/v2/hub` grows by feature names only. Organization ids in paths are not
secrets; authorization never relies on their being unguessable. `Bearer` acceptance for service
identities is the one new bearer credential; it is confined to a listed read set, as phones are
confined today. Deprecation audit rows make old clients visible instead of silently trusted.

## 13. Orchestrator additions of the M11 final corrections (2026-12-11)

**Status: PROPOSAL, NOT BUILT.** Wire rules for
[../orchestration/ORCHESTRATOR-DESIGN.md](../orchestration/ORCHESTRATOR-DESIGN.md) section 20
(cited as "ORCH 20.x" below). Every route is in [openapi.yaml](openapi.yaml) with `x-status: proposed`;
storage is [../database/POSTGRESQL-SCHEMA.md](../database/POSTGRESQL-SCHEMA.md) section 16. No
test was run.

### 13.1 Route groups and who may call them

| Group (feature) | Routes (openapi `operationId`) | Read | Change | Notes |
|---|---|---|---|---|
| template versions (`templates.v1`) | `listWorkflowVersions`, `validateWorkflow`, `publishWorkflowVersion`, `retireWorkflowVersion`, `listAgentTemplates`, `createAgentTemplate`, `getAgentTemplate`, `createAgentTemplateVersion`, `publishAgentTemplateVersion`, `retireAgentTemplateVersion` | Role, by project | Admin, or Operator for own project by policy; publish and retire Step | a published version is immutable; `validateWorkflow` stores and starts nothing (ORCH 20.8) |
| runs and history (`tasks.v1`) | `startWorkflowRun` (with `version`, `sources`, optional `rerun_of_run_id`), `listWorkflowRuns`, `getRunHistory`, `listRunArtifacts`, `getArtifact`, `taskEvents` | Grant(tasks) on the run's machines, or its creator | `startWorkflowRun` only | every history route is `GET` and marked `x-view-only: true`; a re-run is a new run (ORCH 20.13) |
| schedules (`schedules.v1`) | `listSchedules`, `createSchedule`, `getSchedule`, `patchSchedule`, `deleteSchedule`, `pauseSchedule`, `resumeSchedule`, `takeOverSchedule`, `listScheduleFires` | Grant(tasks) on the targets, or the authority person | create, edit, resume, take over: Step, by the person who is or becomes the authority; pause: also Owner or Admin | a service identity can never own or create a schedule (ORCH 20.7) |
| approvals | `decideApproval` (body names `binding_hash`), `revokeApproval` | addressees | Grant(approve); revoke by the approver or an Admin, Step for production actions | `409 approval_invalidated` when the hash the person saw is no longer current (ORCH 20.12) |
| machine limits | `getExecutionLimits`, `putExecutionLimits` | Grant(view) | Owner or Admin, Step | the machine's lower value wins (ORCH 20.9) |
| providers | `listMachineProviders`, `detectMachineProviders`, `listProviderDeclarations` | Grant(view); declarations: any signed-in person | detect: Owner, Admin or Grant(start) | detection never reads provider credentials (ORCH 20.10) |
| usage (`tasks.v1`) | `listUsageCounters` | Role, filtered to granted machines | — | answers carry a per-provider `support` list; reset counters are `unsupported` for every provider today (ORCH 20.11) |
| artifacts (`artifacts.v1`) | `getArtifact`, `listRunArtifacts`; machine upload and download over the link ([WEBSOCKET-CONTRACTS.md](WEBSOCKET-CONTRACTS.md) section 13) | people who may see a task that produced or received it | machines only, bound to task, attempt and epoch | another organization's digest answers `404` exactly like a random digest (ORCH 20.6) |

Phones and tablets get the read routes of this table and `decideApproval`, `revokeApproval`,
`startWorkflowRun` on the signed-request allow-list only by a written decision, as today
(section 4); a watch decides only `glance_ok` approvals and sees the bound repository, branch and
short commit SHA before it can approve.

### 13.2 Rules

1. **Pinned code.** `startWorkflowRun` and `createSchedule` accept a branch or tag only as a
   request; the answer returns the pinned commit SHA per repository (`SourcePin`). No later
   request changes it.
2. **Typed bodies.** Run inputs are validated against the version's input contract; a refused
   body is `422 contract_invalid` naming the first failing field. A `command` node's `argv` comes
   only from a published version; a request that tries to place an input into `argv` is
   `422 contract_invalid` (`argv_from_input` in `ValidationReport`).
3. **Approval binding on the wire.** `Approval` carries `binding` and `binding_hash`;
   `ApprovalDecision` and `ApprovalRevoke` must repeat the hash the person saw. A decision for a
   hash that is no longer current is refused with `409 approval_invalidated`, and the answer names
   the successor request. Approving is never possible from a list view without the bound
   repository, branch, commit SHA, machine and workflow version on screen.
4. **View-only history.** No route accepts a history record, event, prompt or approval as input
   to start, resume or retry work. The route list test (section 5) proves that every
   `x-view-only` route is `GET` and that no `POST` takes a history id other than
   `rerun_of_run_id`, which only links the new run.
5. **Idempotency.** Every mutation takes `op_id` (section 8). A schedule fire is a durable
   creation whose `op_id` is derived from `(schedule_id, scheduled_for)`, so a Hub restart cannot
   create a second run for one slot.
6. **Effective step class in answers.** `Task` shows `declared_step_class`,
   `effective_step_class` and the machine's `isolation` report, so every client can show why a
   test step is `effectful`.

### 13.3 Socket topics

`tasks` and `approvals` gain fields, and `schedules` and `workflow_runs` are new topics, in
[WEBSOCKET-CONTRACTS.md](WEBSOCKET-CONTRACTS.md) section 13.

### 13.4 Error codes added

| Code | HTTP | When |
|---|---|---|
| `approval_invalidated` | 409 | the approval's binding changed; a new request exists |
| `approval_consumed` | 409 | revoke after the approval was used |
| `approval_binding_mismatch` | 409 | the machine's recomputed binding differs from the approved one (reported on the task, also as an event) |
| `contract_invalid` | 422 | inputs, outputs or a template fail their contract |
| `source_unresolved` | 422 | a requested branch or tag could not be resolved to a commit on any eligible machine |
| `artifact_digest_mismatch` | 422 | an uploaded artifact's bytes do not match the declared SHA-256 |
| `capability_missing` | 409 | no eligible machine has the capability or sandbox a step needs |
| `limit_exceeded` | 409 | a machine or organization limit refused the start; the task stays QUEUED |
| `authority_revoked` | 409 | the run's or schedule's authority person no longer holds the grants |

### 13.5 Acceptance criteria (added to section 11 for M21 to M23 and M26)

1. The route list test covers every route of section 13.1, including "other tenant: 404" and
   "a digest of another organization: same answer as a random digest".
2. A decision or revocation carrying a stale `binding_hash` is refused with
   `409 approval_invalidated`; replaying a used decision's `op_id` returns the first answer and
   approves nothing new.
3. Every `x-view-only` route is `GET`; no route turns a history record into work.
4. `createSchedule` by a service identity token is refused; `resumeSchedule` by anyone but the
   authority person is refused.
