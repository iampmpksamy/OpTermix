# OpTermix technical debt register (Milestone 11 audit)

Baseline: branch `milestone/m11-architecture`, release v0.12.0 (commit `01311af7`, 2026-12-10).
Scope: `gateway/`, `connector/`, `protocol/rea-protocol/`, `web/`, `android/`, `deployment/`,
`.github/`, `scripts/`, `docs/`. `vendor/` was skipped.

How this was made: by reading files and counting with `grep`, `wc` and `git grep`. Nothing was
built, started or tested for this file. Where a test result is quoted it is a recorded one, with
its date and source. Counts include the unit tests that live inside source files unless a row
says otherwise.

Target requirements are the sections of `M11-MASTER-PROMPT.md` (written "§n"). Milestone numbers
(M12 to M30) are those of its roadmap, §29.

Effort: **S** = one file or one document. **M** = one component. **L** = several components, or
a data migration.

## 1. Summary

| Area | Rows | Largest item |
|---|---|---|
| A. Exactly one owner is assumed | 8 | no user id exists anywhere in the schema |
| B. SQLite-specific code | 7 | 332 inline statement call sites in 17 files |
| C. Data model | 5 | two device tables; audit rows have no id |
| D. State only in memory | 4 | the event ring; target wants durable events |
| E. Audit and retention | 5 | audit and pairing rows are never deleted; no way to read past 20 rows |
| F. Backup and operations | 3 | manual, unencrypted, misses the `home` volume |
| G. Documents that disagree with the code | 14 | ADR-21 app lock; five documented routes that do not exist |
| H. Version handling | 4 | core version pinned as a literal in about 40 places |
| I. Tests that CI does not run | 4 | 16 `scripts/*.test.ts` files and 12 of 13 Hub suites |
| J. Legacy names | 2 | 17 signed-string prefixes carry the old short name |
| K. Logic duplicated between apps | 6 | signed strings have no shared fixture |
| L. Large files | 1 table | `gateway/src/link.rs`, 3,097 lines |
| M. TODO / FIXME | 1 table | none in code; deferred work is tracked as "open item n" |

## 2. Register

### A. Places that assume exactly one owner

| Id | Debt | Evidence | Why it matters | Effort | Pay in |
|---|---|---|---|---|---|
| A1 | The account table holds one row by construction. Every auth query reads `id = 1`. | `gateway/src/db.rs:31` (`CHECK (id = 1)`); `gateway/src/auth.rs:131,158,162,228,279,298,306,334,394,402` | §14 and §21 need users, organizations, memberships and roles. There is no user id to attach them to. | L | M13 |
| A2 | A browser session is not tied to a person. The table has no user column; the in-memory session carries a `username` text only. | `gateway/src/db.rs:32-33`; `gateway/src/auth.rs:83-89,251-254` | "Who initiated an action" (§16) cannot be answered once two people exist. | M | M13 |
| A3 | Pairing and approval record a browser **session id**, not a person: `opened_by_session`, `approved_by_session`. Session rows are deleted one day after they expire. | `gateway/src/db.rs:63,71,152`; `gateway/src/pairing.rs:408,672`; `gateway/src/mobile.rs:232`; `gateway/src/devices.rs:393`; deletion: `gateway/src/auth.rs:258` | After the session row is gone the reference points at nothing. "Which approval authorized the action" (§16) and the migration mapping for device identities (§15) both need a durable approver. | M | M13 |
| A4 | The actor is the literal text `"owner"`: 30 `actor: "owner"` lines in 12 files, plus 20 `op_begin(…, "owner", …)` calls and two `revoke(&id, "owner", "owner", …)` calls. A failed sign-in is also written with actor `owner`. | counts by `grep` over `gateway/src/*.rs`; examples `gateway/src/pairing.rs:411,623,719`, `gateway/src/workspace_ops.rs:376,456`, `gateway/src/api_v2.rs:616,621`; failed sign-in: `gateway/src/auth.rs:242,417-421` | Every call site must take the caller's identity instead. §16: "Never invent an actor". A failed sign-in has no known actor. | M | M13 (identity), M18 (events) |
| A5 | A paired phone is given an owner-equivalent session. What it may do is limited only by a route list, not by a grant per machine. | `gateway/src/mobile.rs:56-76,110-112`; `gateway/src/api.rs:149-151,163-165`; "as serious as signing a browser in": `docs/ARCHITECTURE-DECISIONS.md:345-348` | §21 chain: role, machine grant, device capability. None of the three exists for phones. | M | M17 |
| A6 | Hub settings are one global row (`connectors_enabled`, `mobile_enabled`, name). | `gateway/src/db.rs:40-48,168`; `gateway/src/api_v2.rs:373,381,390` | With tenants, "allow phones" is a per-organization or per-client policy. | S | M13 (schema), M17 (policy) |
| A7 | Every signed-in client receives every machine, terminal, lease and inbox item. The only filter is for phones, and it removes two topics. | `gateway/src/sync_ws.rs:206-210,234-238`; topics `protocol/rea-protocol/src/wire_sync.rs:28-41` | §21: a denied user "must not receive sensitive metadata, event counts, terminal output". The bus has no notion of an audience. | L | design in M13, enforce in M17 |
| A8 | The Hub and all terminals it owns run as one OS user in one container. The documents say multi-user needs OS-level isolation first. | `deployment/self-host/Dockerfile:36,58`; `docs/ARCHITECTURE-DECISIONS.md:39-40`; `docs/WEB-THREAT-MODEL.md:3-4,42-45` | Roles in the database do not separate two people who can both open a shell as that user. See SECURITY-GAP-ANALYSIS.md, threat 4. | L | decide in M13, build by M17 |

### B. SQLite-specific code and inline SQL

`rusqlite` is the only database dependency (`gateway/Cargo.toml:28`). The connector, the protocol
crate and the Android app use no database.

| File (`gateway/src/`) | Lines naming `rusqlite` | Statement call sites |
|---|---|---|
| `machines.rs` | 12 | 91 |
| `pairing.rs` | 6 | 44 |
| `db.rs` | 2 | 35 |
| `auth.rs` | 1 | 27 |
| `import.rs` | 4 | 25 |
| `link.rs` | 16 | 20 |
| `mobile.rs` | 6 | 19 |
| `workspace_ops.rs` | 1 | 19 |
| `devices.rs` | 6 | 14 |
| `prefs.rs` | 1 | 11 |
| `api_v2.rs` | 5 | 7 |
| `files_v2.rs` | 1 | 6 |
| `agents.rs` | 2 | 5 |
| `api.rs` | 1 | 4 |
| `corewatch.rs` | 2 | 2 |
| `ws.rs` | 1 | 2 |
| `endpoint.rs` | 1 | 1 |
| **17 of 30 files** | **68** | **332** |

"Statement call sites" counts `.execute(`, `.query_row(`, `.prepare(`, `.query_map(` and
`.execute_batch(`.

| Id | Debt | Evidence | Why it matters | Effort | Pay in |
|---|---|---|---|---|---|
| B1 | SQL is written inline in handlers and domain code. There is no query module and no storage trait. | table above; e.g. `gateway/src/api_v2.rs:373`, `gateway/src/link.rs:2155` | §14 moves the central database to PostgreSQL. Each of the 332 sites is a change and a test. | L | M13 |
| B2 | SQLite dialect: `?N` placeholders on 251 lines; `PRAGMA` and `user_version` for migrations; `WITHOUT ROWID`; `INSERT OR IGNORE`; `ORDER BY rowid`; the online backup API. | `gateway/src/db.rs:164,276-277,303-304,347,392,426`; `gateway/src/mobile.rs:619`; `gateway/src/auth.rs:410` | None of these exists in PostgreSQL in the same form. | M | M13 |
| B3 | One connection behind one mutex serves the whole Hub. | `gateway/src/db.rs:181-190` | Correct for a local file. With a network database every request would wait on one connection, and a slow query would stall the others. | M | M13 |
| B4 | Two time units: `sessions` and `audit` use seconds, every later table uses milliseconds. | `gateway/src/db.rs:38-39,171-177,237` | §16 wants one UTC timestamp strategy and separate "occurred" and "received" times. | S | M13 |
| B5 | Ids are prefixed text (nine kinds), not UUIDs. Seventeen signed strings contain these ids. | `protocol/rea-protocol/src/ids.rs:20-34`; `protocol/rea-protocol/src/auth.rs:24-68`; `protocol/rea-protocol/src/auth_mobile.rs:31-61` | §14 asks for a UUID strategy; §15 forbids new identities just because the engine changes. The two must be reconciled in writing before a schema is drawn. | S (decision) | decide in M11, apply in M13 |
| B6 | JSON is stored as text and booleans as integers. | `gateway/src/db.rs:57-58,95,116-118` | §14 asks for JSONB payloads; each column needs a typed mapping. | S | M13 |
| B7 | Upgrade safety rests on SQLite behaviour: a file copy checked by `PRAGMA integrity_check`, and "an older Hub refuses a newer `user_version`". | `gateway/src/db.rs:4-14,378-430` | §15: restoring an old SQLite file is not a rollback once PostgreSQL has taken writes. The present rollback rule has no successor yet. | M | M13 |

### C. Data model

| Id | Debt | Evidence | Why it matters | Effort | Pay in |
|---|---|---|---|---|---|
| C1 | Two device tables, `devices` (desktops, Ed25519) and `mobile_devices` (phones, P-256), with separate code paths. The split was deliberate. `devices.kind` still allows the value `mobile`, which phones never use. "Never in both tables" is kept by hand-written checks. | `gateway/src/db.rs:49-64,136-159`; `gateway/src/pairing.rs:345`; `gateway/src/sync_ws.rs:348`; code `gateway/src/devices.rs` (524 lines), `gateway/src/mobile.rs` (1,474 lines) | §14 lists one `identity.devices`. Headless agents (§13) would be a third kind. Either one table with a key-type column, or a written reason to keep several. | M | M13 |
| C2 | `machines` has no organization, client or owner column; only `owner_device`. | `gateway/src/db.rs:84-100` | §14 `machine_grants`, §21 shared and private machines. | M | M13 |
| C3 | An audit row has no id and no link to a session or device. `detail` is free text built with `format!`. | `gateway/src/db.rs:34,128-131,235-241`; `gateway/src/files_v2.rs:580`; `gateway/src/workspace_ops.rs:563` | §16 wants a typed envelope with ids, a sequence and tamper evidence. Old rows can only be migrated as opaque text (§15 "Existing audit events"). | M | M18 (mapping decided in M13) |
| C4 | `op_log` keeps each operation's answer for 24 hours. For file changes the answer includes the relative file path. The code comment says "ids and versions". | comment `gateway/src/workspace_ops.rs:146-147`; stored body `gateway/src/files_v2.rs:476-478`; path in the answer `connector/src/files/mod.rs:1917,1922` | A small leak of file names into the Hub database, against the stated rule "never a path" (`gateway/src/files_v2.rs:29-30`). | S | M12 |
| C5 | `pairing_windows` and `pairing_requests` rows are never deleted. They hold requester name, public key and source address. | no `DELETE FROM pairing` in `gateway/src` (searched); columns `gateway/src/db.rs:65-83` | Unbounded growth and personal data with no retention rule (§14 `retention_policies`). | S | M13 |

### D. State that lives only in memory

| Id | Debt | Evidence | Why it matters | Effort | Pay in |
|---|---|---|---|---|---|
| D1 | The event ring: newest 4,096 events or 8 MiB, a new random epoch at each start. A durable log was rejected in ADR-17 and deferred in ADR-20. | `gateway/src/bus.rs:3-8,104`; `protocol/rea-protocol/src/limits.rs:194-195`; `docs/ARCHITECTURE-DECISIONS.md:250,292` | §14 `sync_events`, `sync_cursors`, `event_outbox`; §16 durable activity. This reverses a recorded decision, so it needs a superseding ADR. | L | M14 |
| D2 | The "Needs you" inbox is rebuilt from live terminal facts and never stored. | `gateway/src/agents.rs:9-12`; `docs/HUB-ARCHITECTURE.md:498-501` | §19 approvals must be scoped to user, task, machine and expiry, and survive a restart. | M | M22 (design in M11) |
| D3 | Failed sign-in counters are in memory. | `gateway/src/auth.rs:28-31,101-102,122-123` | A restart clears a lockout. More than one Hub process would count separately. | S | M17 |
| D4 | Lease mirrors, link state and presence are in memory. The lease itself lives on the owning machine (ADR-16), so this is correct today. | `docs/ECOSYSTEM-ARCHITECTURE.md:126-128`; `docs/ARCHITECTURE-DECISIONS.md:211-216` | §19 "durable execution leases, heartbeat expiry, fencing" for tasks is a different thing and cannot reuse this. | M | M22 |

### E. Audit and retention

| Id | Debt | Evidence | Why it matters | Effort | Pay in |
|---|---|---|---|---|---|
| E1 | The audit table is never pruned. The only `DELETE` statements in `gateway/src` touch `sessions`, `op_log`, `workspace_cache`, `mobile_nonces`, `machine_*`. | `gateway/src/auth.rs:258`; `gateway/src/workspace_ops.rs:112`; `gateway/src/mobile.rs:398,612`; `gateway/src/machines.rs:795-796,929-933`; `gateway/src/link.rs:2155`; `gateway/src/import.rs:127` | §16 "configurable retention and authorized deletion policies". Today there is neither a policy nor a limit. | S | M18 |
| E2 | The audit log can be read only as its last 20 rows with three fields, through an M07 route. | `gateway/src/api.rs:329`; `gateway/src/auth.rs:408-413` | An Auditor role (§21) has nothing to read. Actor, machine and address are stored but not shown. | M | M18 |
| E3 | The Hub never writes `terminal_ended`. Only the connector does. The v1 "end terminal" route writes no audit row. | Hub: none in `gateway/src` (searched); connector `connector/src/ops.rs:273`; v1 route `gateway/src/api.rs:532-543` | §16 "terminal lifecycle". A terminal ended on a Hub-owned machine leaves no trace. | S | M18 |
| E4 | The v1 machine routes add and remove SSH machines with no step-up, no confirmed host key and no audit row. The v2 routes have all three. Recorded as open item 26(f). | `gateway/src/api.rs:72-74,364-376,389-399`; recorded 2026-11-28, `docs/MILESTONE-08-SECURITY-REPORT.md:327` | A second, weaker door to the same action. It must close before a vault can hand keys to machine routes. | S | M14 |
| E5 | The connector's own audit file keeps three files of 5 MiB and then drops the oldest. | `connector/src/audit.rs:1-2`; noted 2026-11-28, `docs/MILESTONE-08-SECURITY-REPORT.md:163` | It is the one record a Hub cannot erase. §16 wants it shipped to a durable store before it rotates away. | M | M18 |

### F. Backup and operations

| Id | Debt | Evidence | Why it matters | Effort | Pay in |
|---|---|---|---|---|---|
| F1 | Backups are run by hand. No schedule exists in `deployment/` (no cron or timer found). The only automatic copies are before a schema migration and before an upgrade by `install.sh`. | `deployment/self-host/backup.sh:1-12`; `gateway/src/db.rs:6-10`; `docs/SELF-HOST-DEPLOYMENT.md:121-127,155-156` | §14 asks for backup and point-in-time recovery; §26 lists a backup service. | M | M13 |
| F2 | A backup is plain files (mode 0600): the database and the Hub identity key together. No encryption tool is used anywhere in `deployment/` (searched for gpg, age, openssl enc, restic, borg). | `deployment/self-host/backup.sh:3-9`; `docs/SELF-HOST-DEPLOYMENT.md:139` | §27 requires encrypted backups. Must exist before a vault adds SSH keys to what a backup holds. | M | M15 at the latest |
| F3 | `backup.sh` does not copy the `home` volume. That volume holds the Hub container's `known_hosts`, any SSH keys the owner placed there, shell history and core state. | `deployment/self-host/compose.yaml:59-62`; `deployment/self-host/backup.sh:3-9` | After a loss, Hub-SSH machines must be trusted again by hand. A whole-folder copy on the NAS takes shell history with it, unencrypted. | S | M15 |

### G. Documents that disagree with the code

Each row cites both sides. "Fix" names which side looks wrong; the owner decides.

| Id | The document says | The code (or another document) says | Fix | Pay in |
|---|---|---|---|---|
| G1 | "The app asks for the device unlock before it opens (S5)." `docs/ARCHITECTURE-DECISIONS.md:348` | The plan: "Proposed, not built … an app lock" `docs/MILESTONE-10-PLAN.md:519-521`. No `BiometricPrompt`, `KeyguardManager` or `setUserAuthenticationRequired` anywhere under `android/` (searched). Status: NOT IMPLEMENTED. | the ADR | M11 or M12 |
| G2 | "not used for 90 days lapses by itself" `docs/ANDROID-APP.md:107`; "unused for 90 days it lapses" `docs/ECOSYSTEM-SECURITY.md:76` | The lifetime is reset to 90 days only by a use made when under 60 days remain. `gateway/src/mobile.rs:628-631`; `protocol/rea-protocol/src/limits.rs:132,149`. So a phone lapses between 60 and 90 days after its last use. | the documents, or the constant | M12 |
| G3 | "Audit rows carry ids, kinds, results and counts only." `docs/ECOSYSTEM-SECURITY.md:186-188` | Rows also hold the owner's user name (`gateway/src/auth.rs:163`), an SSH host name with its key fingerprint (`gateway/src/import.rs:443`), SSH aliases (`gateway/src/machines.rs:798-799`, `gateway/src/api_v2.rs:1026`) and a client address column (`gateway/src/db.rs:131,240`). No row holds typed input, output, a password or a key. | the document | M12 |
| G4 | `backup.sh` and `restore.sh` "still copy `gateway.db` only". `docs/HUB-ARCHITECTURE.md:511-512` | The script copies `hub.key` too: `deployment/self-host/backup.sh:3-9,75-77`. The same document corrects itself further down: `docs/HUB-ARCHITECTURE.md:554-557`. | delete the stale paragraph | M12 |
| G5 | The Hub audit list includes `terminal_ended`. `docs/HUB-ARCHITECTURE.md:492` | See E3. | the code (E3) or the list | M18 |
| G6 | Status lines: "M09 in progress … latest release is 0.8.0" `README.md:5-8`; "M09 status: in progress, not released" `docs/MASTER-ROADMAP.md:5-16`; "IN PROGRESS … Nothing for Android is built yet" `docs/MILESTONE-10-PLAN.md:7` | 0.12.0 was released on 2026-12-10: `CHANGELOG.md:3`; `docs/MILESTONE-10-PLAN.md:882` | the status lines | M11 or M12 |
| G7 | "Status: design (M08, not yet implemented)" on ADR-11 to ADR-20 `docs/ARCHITECTURE-DECISIONS.md:86`; on the threat model `docs/ECOSYSTEM-SECURITY.md:3-4`; "connector side … still design" `docs/DEVICE-PAIRING.md:3-7`; "partly implemented (M08 slice S4)" `docs/HUB-ARCHITECTURE.md:3` | The code exists and shipped in 0.8.0 (for example `gateway/src/link.rs`, `connector/src/pairing.rs`). The threat model's own next sentence says its tests exist: `docs/ECOSYSTEM-SECURITY.md:4-5`. | the status lines | M11 or M12 |
| G8 | The Hub's challenge nonce is valid "at most 60 s". `docs/SYNC-PROTOCOL.md:218-219`; `docs/ECOSYSTEM-SECURITY.md:41` | The proof must arrive within the 10 s pre-auth deadline on the same socket: `gateway/src/link.rs:1124-1130`. `HUB_NONCE_TTL_MS` is used only in a test assertion: `protocol/rea-protocol/src/limits.rs:123,234`. | the documents; remove the unused constant | M12 |
| G9 | A revoked phone's sockets close "at their next re-check (30 s or less)". comment `gateway/src/mobile.rs:388-390` | They are closed at once: `gateway/src/mobile.rs:402-404`. | the comment | M12 |
| G10 | Routes `POST /api/v2/sync/now`, `POST /api/v2/sync/repair`, `GET /api/v2/export`, `GET /api/v2/audit`, `GET /api/v2/diagnostics`. `docs/HUB-ARCHITECTURE.md:326-331`. The security document relies on one: "`GET /api/v2/export` excludes it" `docs/ECOSYSTEM-SECURITY.md:165` | None is in the router: `gateway/src/api_v2.rs:48-116` (only `/sync/status`, line 69). Status of all five: NOT IMPLEMENTED (DESIGN ONLY in the document). | mark them as design, or build them | M12 (text), M18 (audit route) |
| G11 | "The gateway embeds … core minimum at build time" and copies `distribution/core-version`. `deployment/self-host/Dockerfile:16-19` | The Hub never reads that file (no reference in `gateway/`). Its minimum is a constant, `0.1.22`: `protocol/rea-protocol/src/wire_connector.rs:576`. The file says `0.1.11` and only the desktop app reads it: `src/hc.rs:291-293`. | the Dockerfile comment; see H3 | M12 |
| G12 | Roadmap: M11 Wear OS, M12 iOS, M13 customization, M14–15 launch. `docs/MASTER-ROADMAP.md:58-61` | The owner's new roadmap: M11 architecture audit … M27 Wear OS, M30 release (§29). | the roadmap document, after the owner confirms | M11 |
| G13 | Security overview scope: "Milestone 01 (Windows x64)". `docs/SECURITY.md:3`. Changelog title "Herdr changelog". `CHANGELOG.md:1` | The product now has a Hub, a web app, a connector and an Android app. | both lines | M12 |
| G14 | "Shell history: not synced … (unverified by exhaustive search)"; the same wording for provider credentials. `docs/SYNC-FEATURE-PARITY.md:266-267` | No explicit block exists in code; the rule holds because nothing reads them. Product code never sets `HISTFILE` (searched `gateway/src`, `connector/src`, `src`, `deployment`, `defaults`). | state it as "not read", and test it | M19 |

### H. Version handling

| Id | Debt | Evidence | Why it matters | Effort | Pay in |
|---|---|---|---|---|---|
| H1 | The release version is typed into ten manifests: four Rust manifests, the migration crate, the web package, the Android build file, both Compose files and the env example. No one file is the source. Each check reads a different one. | `Cargo.toml:13`; `gateway/Cargo.toml:3`; `connector/Cargo.toml:3`; `protocol/rea-protocol/Cargo.toml:3`; `crates/optermix-migrate/Cargo.toml:3`; `web/package.json:3`; `android/app/build.gradle.kts:34-35`; `deployment/casaos/docker-compose.yml:22`; `deployment/self-host/compose.yaml:30`; `deployment/self-host/.env.example:39`; checks `.github/workflows/release-windows.yml:36-43`, `deployment/self-host/install.sh:83-93` | More services (§26) mean more places. A missed bump ships a mismatched pair. | M | M12 |
| H2 | Patterns that only accept `0.x` versions, and an Android version number computed as `minor × 100 + patch`. | `.github/workflows/ci.yml:722,863`; `scripts/m09/upgrade.ps1:44`; `scripts/m09/upgrade.sh:63`; `deployment/self-host/install.sh:88`; `android/app/build.gradle.kts:33-34` | All fail or collide at version 1.0.0. | S | before M30 |
| H3 | The upstream core version `0.1.22` is a literal in about 40 places (36 in `ci.yml`, 3 in `release-windows.yml`, 1 in the Dockerfile), with its checksum repeated 7 times. A third and fourth source say `0.1.22` (constant) and `0.1.11` (file). | `.github/workflows/ci.yml:107-115,319-325,400-405`; `deployment/self-host/Dockerfile:26-29`; `protocol/rea-protocol/src/wire_connector.rs:576`; `distribution/core-version` | §9 asks for one upstream lock manifest with version, commit, checksum and signature status. | M | M12 |
| H4 | Container base images are pinned by tag, not by digest; the final stage uses the moving tag `debian:bookworm-slim`. | `deployment/self-host/Dockerfile:6,13,24,31` | See SECURITY-GAP-ANALYSIS.md, section 4. | S | M12 |

### I. Tests that exist but CI does not run

| Id | Debt | Evidence | Why it matters | Effort | Pay in |
|---|---|---|---|---|---|
| I1 | 16 `scripts/*.test.ts` files (desktop script tests, run with `bun`). `package.json` lists 14 of them under `test:scripts`; `docs.test.ts` and `notes-media.test.ts` are not in that list. CI never calls `bun test` or `test:scripts`. | `package.json:5`; `justfile:82`; no match for `bun test` or `test:scripts` in `.github/workflows/ci.yml` | One of them is cited as security evidence (TM-42, `docs/ECOSYSTEM-SECURITY.md:131`). Its last recorded outcome: 32 pass, recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:832`. Nothing stops it from rotting. | S | M12 |
| I2 | 13 Hub end-to-end suites in `gateway/tests/`. CI runs one (`e2e.mjs`). The other twelve, which carry most threat-table evidence (`m08-security.mjs`, `m08-pairing.mjs`, `m08-connector.mjs`, `m10-mobile.mjs`, …), are run by hand in a sandbox. | `.github/workflows/ci.yml:335`; list `gateway/tests/`; recorded runs: 2026-11-28 `docs/MILESTONE-08-SECURITY-REPORT.md:27-30`; 2026-12-09 `docs/MILESTONE-10-PLAN.md:384` | Security evidence is as old as its last manual run. Every later release relied on it without a re-run in CI. | M | M12; must hold before M13 changes storage |
| I3 | Four Python test files and one Node test are not in CI: `scripts/test_bench.py`, `test_distribution.py`, `test_linux_files.py`, `test_linux_packaging.py`, `scripts/delegate-plan.test.mjs`. | no match for these names in `.github/workflows/ci.yml` | Packaging checks run only on a developer's machine. No recorded outcome found for 0.12.0. | S | M12 |
| I4 | The desktop app's lockfile audit only warns. 19 advisories were open when last recorded. | `.github/workflows/ci.yml:652-656`; recorded 2026-11-28, `docs/MILESTONE-08-SECURITY-REPORT.md:330,343` | §27 requires dependency scanning. A warning that is always on is not a gate. Current count: NOT CONFIRMED (no audit was run). | M | M12 |

### J. Legacy names kept for compatibility

`scripts/name-check.mjs` fails the build when the old product name appears outside a reviewed
allow-list (`scripts/name-check.mjs:2-11,30`). It looks only for the long name (it needs the
letters "herdr"), so the short name "rea" is not checked at all.

| Kind | Count | Evidence |
|---|---|---|
| Allow-list: whole paths (history, evidence, tests, vendor) | 33 globs | `scripts/name-check.allow.json` (`paths`) |
| Allow-list: kept identifiers | 15 token rules | same file (`tokens`): core session names `herdr-rea` and `herdr-rea-web`, key-store id `herdr-rea-connector`, CasaOS app id, container name and data folder, Compose project default, `/opt/herdr-rea/…` links |
| Allow-list: history sections of four documents | 4 | same file (`history`) |
| Inline "name-check: keep (…)" marks | 193 in 49 files | `git grep`; most in `docs/MIGRATION-GUIDE.md` (38) and `.github/workflows/ci.yml` (26) |
| Environment names starting `REA_` (not checked) | 42 distinct; 20 read by the Hub | `git grep` over `gateway/src`, `connector/src`, `deployment`, `src`, `defaults`, `web/src`, `android`; stated as kept: `docs/SELF-HOST-DEPLOYMENT.md:10-12` |
| Signed-string prefixes `rea-…` (not checked) | 17 | `protocol/rea-protocol/src/auth.rs:24-68`; `protocol/rea-protocol/src/auth_mobile.rs:31-61` |
| Wire protocol names (not checked) | 4 current, 1 old | `protocol/rea-protocol/src/lib.rs:52-58`; `gateway/src/ws.rs:42` |
| Others (not checked) | — | crate name `rea-protocol`; cookie `rea_session` `gateway/src/config.rs:185`; labels `rea.client`, `rea.op`, `rea.by` `protocol/rea-protocol/src/labels.rs:18-25`; document `rea.control`; browser keys `web/src/app/core/ids.ts:33-35`, `web/src/app/core/local-view.ts:7`; container user and home `rea` `deployment/self-host/Dockerfile:36` |

| Id | Debt | Evidence | Why it matters | Effort | Pay in |
|---|---|---|---|---|---|
| J1 | The 17 signed-string prefixes and the protocol names are part of every paired device's proof. Renaming one makes every existing signature fail. | rows above | §4 forbids invalidating paired devices without an approved migration. A rename (prompt §8, M12) must either keep these or version them with both accepted for a period. | M | decide in M12 |
| J2 | Compatibility links "for one release" are still shipped three releases later. | `deployment/self-host/Dockerfile:43-48` (written for 0.9.0; tree is 0.12.0) | No removal date or check exists. | S | M12 |

### K. Logic duplicated between apps

| Id | Logic | Copies | Kept in step by | In step? | Pay in |
|---|---|---|---|---|---|
| K1 | Pairing link (`optermix://pair?…`) | web builds it `web/src/app/core/pairing-link.ts:11-13`; Android parses it `android/app/src/main/kotlin/com/optermix/app/core/PairLink.kt:26-44` | shared fixture `protocol/rea-protocol/fixtures/pairing-link/links.json`, read by `web/src/app/core/pairing-link.spec.ts` and `android/app/src/test/kotlin/com/optermix/app/core/PairLinkTest.kt`; both run in CI (`.github/workflows/ci.yml:329,926`) | Yes | — |
| K2 | "Get the apps" download list | web `web/src/app/core/apps.ts`; Android `…/core/Downloads.kt`; desktop `defaults/frame/settings/ecosystem.js:187` | shared fixture `protocol/rea-protocol/fixtures/downloads/files.json`; web and Android tests run in CI; the desktop's check is `scripts/ecosystem.test.ts:1051`, which CI does not run (I1) | Web and Android: yes. Desktop: only when someone runs it by hand | M12 |
| K3 | Key fingerprint format | Rust `protocol/rea-protocol/src/ids.rs:247-252`; Kotlin `…/core/Wire.kt:30-37` | none shared. The Kotlin test has its own vector (`android/app/src/test/kotlin/com/optermix/app/core/WireTest.kt:36`); the Rust vectors are in `fixtures/connector/auth-vectors.json` | Not enforced | M12 |
| K4 | Pairing-code normalization | Rust `protocol/rea-protocol/src/ids.rs:265`; Kotlin `…/core/Wire.kt:44-57` | none shared | Not enforced | M12 |
| K5 | Signed strings of the mobile protocol | Rust `protocol/rea-protocol/src/auth_mobile.rs:31-61`; Kotlin `…/core/Wire.kt:84`; a third copy in the Hub test `gateway/tests/m10-mobile.mjs:59` | literal copies in `WireTest.kt:23-29`. No file under `protocol/rea-protocol/fixtures/` mentions the mobile protocol (searched). The end-to-end proof is a device test run by hand. | Not enforced by a shared fixture | M12, before iOS (M25) adds a fourth copy |
| K6 | Wire types | Rust is the source; hand-copied to TypeScript `web/src/app/core/wire.ts:1-7` (423 lines) and Kotlin `…/core/Sync.kt` (229 lines) | web: checked against `fixtures/sync/*.json` in unit tests; Android: `SyncTest.kt` reads the fixtures | Yes for the fixtures that exist | M24–M25 |

### L. Large files and modules that mix concerns

| File | Lines | What it mixes | Note |
|---|---|---|---|
| `gateway/src/link.rs` | 3,097 | socket upgrade and byte cap, mutual authentication, the link actor, op routing, 20 SQL call sites, and 22 tests from line 2278 | the largest Hub file; any change to device auth or to storage touches it |
| `protocol/rea-protocol/src/wire_connector.rs` | 3,188 | every connector message, policy types, validation, 29 tests from line 2577 | one file is the whole contract |
| `connector/src/files/mod.rs` | 2,363 | path confinement, file operations, uploads, protected paths, 17 tests | security-critical and long |
| `gateway/src/api_v2.rs` | 1,754 | router, settings, pairing, devices, machines, import, with SQL inline | route list and handlers in one file |
| `connector/src/link.rs` | 1,718 | handshake, rotation, reconnect, stream plumbing | no tests in the file (they are in `connector/tests/`) |
| `gateway/src/workspace.rs` | 1,545 | Files and Git for Hub-owned machines, script embedding | — |
| `gateway/src/mobile.rs` | 1,474 | mobile pairing, request guard, device store, routes | parallel to `devices.rs` + `pairing.rs` (C1) |
| `gateway/src/files_v2.rs` | 1,471 | Files and Git relay, upload, download, audit | — |
| `gateway/src/machines.rs` | 1,469 | registry, merge, forget, rebind; 91 SQL call sites | the heaviest SQL user (B1) |
| `defaults/frame/settings/ecosystem.js` | 1,269 | the desktop's whole Ecosystem settings page in one script | tested only by I1 |
| `src/window.rs` | 10,306 | desktop window (upstream file with 14 local change markers) | refactoring is limited by upstream sync |
| `src/terminal.rs` | 6,832 | desktop terminal (upstream file with 23 local change markers) | same |

The whole Hub is 25,840 lines in 30 files (`wc -l gateway/src/*.rs`).

### M. TODO and FIXME markers

| Component | `TODO` / `FIXME` / `XXX` / `HACK` |
|---|---|
| `gateway/src`, `connector/src`, `protocol/rea-protocol/src`, `src`, `crates`, `web/src`, `android/app/src`, `defaults`, `scripts`, `deployment`, `packaging`, `.github` | 0 each |
| `docs` | 1 text hit, a status legend (`docs/MILESTONE-04-PLAN.md:4`); the other hits are binary images |

Deferred work is recorded differently: as "open item n" comments (for example
`connector/src/cli.rs:335`, `connector/src/files/mod.rs:63`, `connector/src/policy.rs:135`) that
point to `docs/evidence/m08/open-items.md`. A search for such phrases ("open item", "for one
release", "for now", "not yet", "workaround", "until upstream") finds 13 lines in
`connector/src`, 5 in `gateway/src`, 6 in `src`, 6 in `defaults`, 2 in `web/src/app`, 1 in
`protocol/rea-protocol/src`, 1 in `deployment`, 0 in `android/app/src/main`. The open-items file
is evidence, not a tracked list, so these are easy to lose.

## 3. Order of payment

1. **In M11 or M12, before any new feature:** G1 to G14 (documents), I1 to I4 (CI), H1 and H3
   (versions), J1 (decide what is never renamed), K3 to K5 (shared fixtures), C4, E4.
2. **In M13, with the database move:** A1 to A4, A6, B1 to B7, C1, C2, C5, F1. A7 and A8 must be
   designed here even if enforced in M17, because the schema decides whether they are possible.
3. **By M15 (vault):** F2, F3.
4. **By M18 (event store):** C3, D1 (started in M14), E1, E2, E3, E5.
5. **By M22 (orchestrator):** D2, D4.

## 4. NOT CONFIRMED

- The current number of open advisories in the desktop lockfile (I4): the last recorded figure is
  19, on 2026-11-28. No audit was run for this file.
- Whether the twelve hand-run Hub suites (I2) pass on v0.12.0: the last recorded full run is
  2026-11-28 for the M08 suites and 2026-12-09 for `m10-mobile.mjs`. No recorded outcome for the
  M08 suites on 0.9.0 to 0.12.0 was found in the documents read.
- Whether the Python packaging tests (I3) were run for 0.12.0: no recorded outcome.
- A4, B and L counts include test code inside source files; a split between product and test
  lines was not made.
- The connector, Android and web sides were searched for single-owner assumptions less deeply
  than the Hub. None was found, but the search was by keyword.
