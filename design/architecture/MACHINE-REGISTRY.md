# Machine registry (target design)

**Status: PROPOSAL, NOT BUILT.** Written 2026-12-10 for Milestone 11, stage D. Module C5 of
[../system-map/TO-BE.md](../system-map/TO-BE.md) (section 2.1). Implementing milestone: M14
([../system-map/GAP-ANALYSIS.md](../system-map/GAP-ANALYSIS.md):38). Answers master prompt
section 11 (registry part). Related files: [CONTROL-PLANE.md](CONTROL-PLANE.md) (C1 to C10 as a
whole), [EXECUTION-PLANE.md](EXECUTION-PLANE.md) (how a terminal reaches a machine),
[SYNC-ENGINE.md](SYNC-ENGINE.md), [SSH-VAULT.md](SSH-VAULT.md), [REMOTE-AGENT.md](REMOTE-AGENT.md),
[NAS-MANAGER.md](NAS-MANAGER.md). Table and column definitions belong to `design/database/`; this
file names fields and rules only.

## 1. What this file decides

1. One registry in the Hub holds every machine record of every organization. Clients hold
   filtered read copies (SD-6, [../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md):20).
2. The record (section 3) carries ownership, connection method, OS, capabilities, health and a
   credential *reference*. It never carries a credential.
3. Today's `machines`, `machine_cores` and `machine_sightings` move into the registry with their
   ids kept (section 7). A desktop's own SSH machines enter only by an explicit import.
4. Creation, edit and delete use one API for every client, with `base_rev` compare-and-set and
   `op_id` de-duplication, as the Hub does today for renames (section 5).
5. "Add a machine once, reach it everywhere" works as in section 8.

## 2. What exists today

| Fact | Evidence |
|---|---|
| `machines` table: id, display name, role, route, owner device, Hub alias, host-key fingerprint, core id and version, OS, arch, hostname, capabilities, roots, state, `rev`, `deleted` | `gateway/src/db.rs:84-101` |
| One live row per `core_id` (unique index) | `gateway/src/db.rs:101` |
| `machine_cores`: history of core ids per machine | `gateway/src/db.rs:102-105` |
| `machine_sightings`: machines a core lists that are not registry rows; status `new`, `linked`, `ignored`, `imported` | `gateway/src/db.rs:106-114`; `gateway/src/import.rs:75-79` |
| Identity is the core id, never the host name or alias; a changed core id becomes `identity_conflict` | `gateway/src/machines.rs:9-15` |
| Edits are compare-and-set on `rev` (`PATCH {display_name?, role?, base_rev}`) | `gateway/src/machines.rs:955-974` |
| Forget writes a tombstone kept 30 days; a forgotten core comes back as `pending_review` | `gateway/src/machines.rs:16-17`, `:779-785`, `:915-919`; `protocol/rea-protocol/src/limits.rs:219-220` |
| Roles `hub-container`, `desktop`, `server`, `nas-host`, `ssh-server`; routes `hub-core`, `hub-ssh`, `connector`, `none` | `protocol/rea-protocol/src/wire_sync.rs:96-111` |
| States: online, offline, connecting, needs login, unreachable, identity conflict, revoked, no route, pending review | `protocol/rea-protocol/src/wire_sync.rs:115-125` |
| Pairing approval creates the device and its machine in one transaction | `gateway/src/pairing.rs:577-579` |
| A desktop's own SSH machines live in that desktop's core; the Hub sees them only as sightings | [../audit/FEATURE-EVIDENCE-MATRIX.md](../audit/FEATURE-EVIDENCE-MATRIX.md):99, :119; `defaults/mods/machine-add/main.js:1-7` |
| Desktops get a read-only registry copy (`connector/registry.json`) | `docs/MACHINE-REGISTRY.md:250-255` |
| No organization, client, group, tag or favourite column | [../audit/FEATURE-EVIDENCE-MATRIX.md](../audit/FEATURE-EVIDENCE-MATRIX.md):291; `gateway/src/db.rs:84-101` |

Status of "one registry with live state, rename, identity safety": IMPLEMENTED AND VERIFIED per
[../system-map/GAP-ANALYSIS.md](../system-map/GAP-ANALYSIS.md):38. Everything below is DESIGN ONLY.

## 3. The machine record

Kept columns keep their names where they exist today, so the migration maps them one to one.

| Field | Values | Written by | Today |
|---|---|---|---|
| `machine_id` | `mc_…`, never reissued | Hub at creation | `machines.id` |
| `organization_id` | required; the tenant boundary (OD-4). Each organization, including an independent client organization, has its own registry | Admin at creation; never changed in place | none |
| `client_id` | optional; a client group inside the organization (OD-4). Not used for a client that is its own organization | Admin | none |
| `display_name`, `description` | printable text, bounded | Admin; Operator with a grant if the organization allows | `display_name` |
| `role` | today's five values; `nas-host` is the NAS kind | Admin | `role` |
| `connection_method` | `hub_core`, `mode_a_ssh`, `mode_b_relay`, `link` (section 4) | Admin | `route` |
| `ssh` | host, port, user name, jump chain (ordered machine or endpoint references), `credential_ref` | Admin | `hub_alias` only |
| `host_keys` | public host-key fingerprints, with the time each was confirmed and by whom | the host-key confirm flow | `host_key_fpr` |
| `relay` | the link machine that relays, and the allow-list entry id (SC-5) | Admin | none |
| `link` | machine-key fingerprint, enrollment id, link kind (`desktop` or `headless`), owner device for a desktop | enrollment or pairing | `owner_device` |
| `core` | core id, name, version; history in the core-id table | the core, through the route | `core_*`, `machine_cores` |
| `os` | family, distribution, version, kernel, arch, hostname; each marked *reported* | the machine | `os`, `arch`, `hostname` |
| `capabilities` | the machine's own policy (read-only copy) and the features it reports (files, Git, agents, collectors) | the machine | `capabilities` (display only) |
| `roots` | shared folders `{id, label}` | the machine | `roots` |
| `groups`, `tags` | see section 6 | Admin | none |
| `state`, `state_since`, `why`, `last_seen` | today's states, plus `disabled` | Hub from the link or probe | same |
| `health` | `ok`, `degraded`, `failing`, `unknown`, with the failing checks | Hub (section 9) | none |
| `last_diagnostic` | id and time of the last diagnostic run | Hub | none |
| `reviewed`, `identity_note` | as today | Hub, Admin | same |
| `created`, `created_by`, `updated`, `updated_by` | times and actor ids | Hub | `created` |
| `rev`, `deleted` | revision; tombstone time | Hub | same |

Not in the record: private keys, passwords, passphrases, tokens, enrollment tokens, terminal
text, shell history. `credential_ref` is an opaque vault id; the vault resolves it only inside
the Hub ([SSH-VAULT.md](SSH-VAULT.md)).

## 4. Connection method

| Method | Master prompt | Today | Credential | Section |
|---|---|---|---|---|
| `hub_core` | the Hub's own machine | route `hub-core` | none | — |
| `mode_a_ssh` | Mode A, centralized SSH | route `hub-ssh`, keys placed by hand ([../audit/FEATURE-EVIDENCE-MATRIX.md](../audit/FEATURE-EVIDENCE-MATRIX.md):118) | vault reference | [SSH-VAULT.md](SSH-VAULT.md) |
| `mode_b_relay` | Mode B, connector relay | NOT IMPLEMENTED (same file:111) | vault reference; the relay sees only encrypted SSH bytes (SC-5) | [SSH-VAULT.md](SSH-VAULT.md) |
| `link` | Mode C, headless agent; also a paired desktop | route `connector` for desktops; headless NOT IMPLEMENTED | the machine key, no SSH credential | [REMOTE-AGENT.md](REMOTE-AGENT.md) |

A desktop link and a headless agent are one library in two run modes (SC-6), so they share one
method, `link`, with a `link.kind`. Screens show "Mode C: headless agent" or "Desktop link".
A machine has exactly one method at a time. Changing it is an Admin edit that revokes the old
route's sessions first.

## 5. Create, edit, delete from any authorized client

One API serves the web app, the desktop apps, the Android app and `opx` (contract in the API
design of stage D). Wear OS shows machines and never creates or edits them (TO-BE X4).

| Action | Who (TO-BE section 10) | Extra checks | Idempotency and concurrency |
|---|---|---|---|
| Create (Mode A or B) | Owner, Admin | step-up; host key shown and confirmed before the record is usable (`gateway/src/hostkey.rs:8-20`) | `op_id` per request; a repeat returns the first answer (`gateway/src/workspace_ops.rs:104-127`) |
| Create (link) | Owner, Admin, through an enrollment request | administrator approval with fingerprint ([REMOTE-AGENT.md](REMOTE-AGENT.md)) | enrollment id is single use |
| Edit name, description, tags, groups | Owner, Admin; Operator for name and tags if the organization policy allows | none | `base_rev`; mismatch answers 409 with the current record (`gateway/src/machines.rs:974`) |
| Edit SSH, relay, method, client | Owner, Admin | step-up; an SSH target change asks for the host key again | `base_rev` |
| Delete (forget) | Owner, Admin | step-up; typed confirmation as today (`?confirm=forget`, `gateway/src/api_v2.rs:857-858`) | tombstone; a repeat answers 410 |

Phones need new routes on their allow-list (`gateway/src/mobile.rs:56-76`). The phone's step-up
is a fresh device unlock plus the signed request; the exact form is left to the API design.

Delete removes access first: grants on the machine end, open links and terminal streams close
within the revocation target (5 s, 30 s at most; OD-10), and the vault binding is detached. The vault credential itself is
not destroyed by a machine delete; it moves to `revoked` and an Admin retires it
([SSH-VAULT.md](SSH-VAULT.md)). The tombstone keeps 30 days as today, then goes.

## 6. Ownership, groups, tags, favourites

- **Ownership.** A machine belongs to one organization and at most one client group (OD-4). A
  client with its own users, permissions, infrastructure and history is an independent client
  organization, and its machines are in that organization's registry. Moving a machine to another
  client group is an Admin edit; grants scoped to the old client end at once. Moving it to
  another organization is not supported in the first release: forget and enroll again.
- **Private and shared.** A desktop enrolled as a machine starts private: only its owner holds
  grants ([../system-map/TO-BE.md](../system-map/TO-BE.md) section 8). It becomes shared when an
  Admin issues grants to others.
- **Groups.** Named sets of machines per organization, optionally scoped to a client. A machine
  may be in several groups. A grant may name a group; it is expanded to machines at every check,
  so a machine added to the group is covered from then on and the change is audited.
- **Tags.** Short labels per organization (for example `prod`, `backup`). Tags filter and search;
  they grant nothing.
- **Favourites.** Per person, not per machine. Stored with that person's preferences and synced
  on the `prefs` topic to that person only. Today's favourites are space references in the shared
  preferences (`protocol/rea-protocol/src/wire_sync.rs:540-543`); machine favourites are a new
  key with the same compare-and-set rule (`gateway/src/prefs.rs:6-9`).

## 7. Moving today's data into the registry

| Today | Target | Rule |
|---|---|---|
| `machines` row | registry record | same `machine_id`, `rev`, `deleted`; `organization_id` = the first organization (CONTROL-PLANE section 9); `client_id` empty; `route` becomes `connection_method` (`hub-core` to `hub_core`, `hub-ssh` to `mode_a_ssh`, `connector` to `link` with kind `desktop`, `none` stays `none`) |
| `machines.host_key_fpr` | first entry of `host_keys`, marked "confirmed before migration" | the Hub's `known_hosts` file is read once to check the fingerprint still matches; a mismatch holds the row in `identity_conflict` |
| `machine_cores` | core-id history | unchanged |
| `machine_sightings` | discovery list (import candidates), scoped to the organization of the machine that saw them | classification `certain`, `possible`, `new` kept; `possible` is never merged automatically (`docs/MACHINE-REGISTRY.md:170-176`) |
| `workspace_cache` | offline layout cache | unchanged; it is a cache, not a record |
| desktop-paired machine | record with method `link`, kind `desktop` | the device keeps its key and gains no new identity (SC-6; master prompt section 15) |
| Hub-SSH machine | record with method `mode_a_ssh`, `credential_ref` empty, state `needs_login` until a vault credential is attached | keys in the `home` volume are not moved silently; the Admin either generates a vault key or imports the old one as a separately authorized action with explicit key selection (OD-2, M15) |

The existing owner gets grants on every migrated machine (SC-3), so nothing it can do today is
lost. The database migration itself is `design/database/`'s and master prompt section 15's.

**A desktop's own SSH machines.** They stay in the desktop's core and keep working in local mode.
They enter the registry only by import:

1. The connector reports them as sightings (`gateway/src/import.rs:75-79`), metadata only.
2. A person with Owner or Admin chooses one and its method: `mode_a_ssh` if the Hub can reach it,
   or `mode_b_relay` through that desktop's link if only the desktop can.
3. The host key is shown and confirmed against the core id the desktop reported.
4. The credential is a new vault key, installed on the target ([SSH-VAULT.md](SSH-VAULT.md)).
   The desktop's own private key is never uploaded as a side effect; importing it is a separate,
   separately authorized action with explicit key selection, never a sweep of the desktop's keys
   (OD-2).
5. The sighting becomes `imported` and links to the new record. The desktop shows the entry as
   "also in the Hub" and may keep using its local route.

The `core_id` unique index keeps one record per core, so the same machine imported twice
from two desktops gives one record and one `linked` sighting.

## 8. Add a machine once, reach it everywhere

```mermaid
sequenceDiagram
  autonumber
  participant P as Admin on a phone
  participant H as Hub API and registry
  participant Z as Authorization
  participant V as Vault service
  participant T as Target machine sshd
  participant S as Sync engine
  participant W as Operator on the web
  P->>H: create machine (host, port, user, op_id), step-up
  H->>Z: role and organization check
  Z-->>H: allowed
  H->>T: read offered host keys
  H-->>P: host-key fingerprint to compare
  P->>H: fingerprint confirmed
  H->>V: generate Ed25519 credential for this machine
  V-->>H: credential_ref and public key only
  H-->>P: public key to install, or one-time password provisioning
  P->>H: one-time password (used once, never stored)
  H->>T: SSH with that password, append public key
  H->>T: SSH with the vault key, test login
  H->>H: record rev 1, state online, audit entry
  H->>S: machines upsert, audience from grants
  S-->>W: event machines mc_x rev 1
  S-->>P: event machines mc_x rev 1
  W->>H: open terminal on mc_x
  H->>Z: grant view and control, machine policy
  H->>V: lend credential for one connection
  V->>T: SSH signature, key never leaves the vault
  T-->>W: terminal output through the Hub
```

The Operator never sees the key. A second device of that Operator, or another person with a
grant, opens the same machine the same way. Nothing is configured per device.

## 9. Health, diagnostics, online and last seen

- **Online and offline.** For a `link` machine, online means a live link with a heartbeat in the
  last 45 s (`protocol/rea-protocol/src/limits.rs:50-51`). For Mode A and B, online means the last
  probe or session reached the core. `last_seen` changes only when the machine was reached, as
  today (`gateway/src/machines.rs:558`).
- **Health** summarises the latest checks: link heartbeat age, clock skew against the Hub, core
  present and its version, free space and collector alerts where a collector exists
  ([NAS-MANAGER.md](NAS-MANAGER.md)). Health is separate from state: an online machine can be
  `degraded`.
- **Diagnostics** are a fixed list of read-only checks the Hub runs on request: name resolution,
  TCP connect, SSH banner, host key matches the record, offered authentication methods,
  authentication with the vault credential, core present, relay allow-list entry present, link
  heartbeat age. Each step answers a code and a short reason. A diagnostic never prints key
  material, passwords or full server output, and never changes the target.
- Each diagnostic run is an activity record (D3) tied to the machine; the record keeps only the
  last run's id.

## 10. Left open

- Whether an Operator may rename or tag machines by default (organization policy, default off).
- Moving a machine between organizations.
- Whether health thresholds are per organization or per machine.
- The exact phone step-up form (API design).
- Grant expansion cost for large groups (measure in M14).

## 11. Acceptance criteria (M14)

1. A machine created from the Android app appears on the web and the desktop within 2 s of the
   Hub's answer, with the same `machine_id` and `rev`, and on no device of a person without a
   grant (test with two organizations and two clients).
2. Two edits with the same `base_rev` from two clients: one succeeds, the other gets 409 with the
   current record; nothing is lost silently.
3. A repeated create with the same `op_id` returns the first answer and makes one record.
4. Migration on a fixture copy of schema 3 keeps every `machine_id`, `rev`, core history and
   sighting; paired desktops reconnect without new pairing.
5. Import of one desktop SSH sighting from two desktops gives one record.
6. Forget closes open terminal streams on that machine within 5 s and the record answers 410.
7. No API answer, sync event, log line or diagnostic of the registry contains key material
   (scan test with planted marker keys).

## 12. Security considerations

- The registry is metadata. Its sensitive parts are host names, user names and network layout;
  they follow the organization and client audience like every other row
  ([SYNC-ENGINE.md](SYNC-ENGINE.md) section 9).
- Identity is the core id or the machine key, never the host name. A host name that starts
  answering with another identity is held, not re-bound (`gateway/src/machines.rs:13-15`).
- Today every signed-in client receives every machine
  ([../audit/TECHNICAL-DEBT.md](../audit/TECHNICAL-DEBT.md):48). The registry must not ship to
  more than one person before audience filtering exists.
- The deprecated v1 machine routes skip step-up and host-key confirmation
  ([../audit/FEATURE-EVIDENCE-MATRIX.md](../audit/FEATURE-EVIDENCE-MATRIX.md):120). They are
  removed before the registry accepts records from other clients.
- Two people sharing one OS user on a Hub-owned machine are not separated by grants
  ([../system-map/TO-BE.md](../system-map/TO-BE.md) section 9). Until that is solved, grant such a
  machine within one client only.

## 13. Owner decision of 2026-12-11 (Q14)

Source: owner decision, 2026-12-11, recorded in
[../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md) "Owner decisions of 2026-12-11".
**Q14 (approved):** the host-key fingerprint shown for comparison in section 8 ("host-key
fingerprint to compare") is the OpenSSH SHA256 fingerprint with a visual verification grid, as
the web shows it today (`gateway/src/hostkey.rs:10-14`). OpTermix-native device and machine keys
(the `link` machine-key fingerprint of section 3) are shown as grouped hexadecimal. The registry
pins and verifies the full key in both cases; the displayed fingerprint is never the whole
check. Screens: M14.
