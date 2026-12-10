# OpTermix security gap analysis (Milestone 11 audit)

Baseline: branch `milestone/m11-architecture`, release v0.12.0 (commit `01311af7`, 2026-12-10).
Target: the owner's Milestone 11 requirements, `M11-MASTER-PROMPT.md` (written "§n"). Milestone
numbers M12 to M30 are those of its roadmap, §29. Superseded rules are numbered SD-1 to SD-9 in
[../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md). Debt ids (A1, F2, …) are those of
[TECHNICAL-DEBT.md](TECHNICAL-DEBT.md).

How this was made: by reading the security documents and the code they point to. **No test was
run for this file.** Every test result below is a recorded one, cited with its date and source.
"TM-n" and "AR-n" are the threat rows and accepted risks of
[docs/ECOSYSTEM-SECURITY.md](../../docs/ECOSYSTEM-SECURITY.md). The row results of 2026-11-28
come from [docs/MILESTONE-08-SECURITY-REPORT.md](../../docs/MILESTONE-08-SECURITY-REPORT.md)
section 3 (written "M08R:line"). That report says the Hub end-to-end suites were not re-run after
later changes (M08R:85-88), and TECHNICAL-DEBT.md I2 found no recorded re-run of them for 0.9.0
to 0.12.0. So a PASS below is "passed on 2026-11-28 on the M08 tree", not "passes on v0.12.0".

What this file does not do: it names gaps and what closing each must prove. It does not design
the fix.

## 1. Controls that exist today

Short forms: `gw/` = `gateway/src/`, `cn/` = `connector/src/`, `lim` =
`protocol/rea-protocol/src/limits.rs`, `wc` = `protocol/rea-protocol/src/wire_connector.rs`,
`and/` = `android/app/src/main/`.

### 1.1 Owner sign-in and browser sessions

| Control | Where implemented | How tested (recorded) | Residual risk the documents accept |
|---|---|---|---|
| First owner only with a one-time setup token from the private data folder; no default credentials | `gw/auth.rs:135-167`; token logged only with `REA_GW_LOG_SETUP_TOKEN=1` (`gw/main.rs:245-247`) | TM-26 PARTIAL: token file gone once the owner exists (2026-11-28, M08R:162) | the live tile's logging setting is a person's step (`docs/ECOSYSTEM-SECURITY.md:66`) |
| Argon2id password hash (default parameters), 12 characters minimum | `gw/auth.rs:23,53-59` | no named test found in the documents read | one password is the only factor; no MFA or passkey exists (searched `gateway/src`, `web/src`, `android/app/src`) |
| Session cookie `__Host-`, HttpOnly, SameSite=Strict, Secure; only SHA-256 of the token stored; 12 h absolute, 120 min idle | `gw/config.rs:184-186`; `gw/api.rs:182-185`; `gw/auth.rs:246-248` | TM-12 PASS (2026-11-28, M08R:148) | Secure is set only with `REA_GW_COOKIE_SECURE=1`; the self-host default is 0 for loopback use (`deployment/self-host/compose.yaml:37`) |
| CSRF token plus exact Origin on every cookie change | `gw/api.rs:160-180` | TM-14 PASS; unit test `every_declared_mutation_refuses_a_cookie_without_csrf` in `gw/api_v2.rs` (2026-11-28, M08R:150) | — |
| Origin check and 30 s re-validation on sockets | `gw/sync_ws.rs:92-103`; `gw/ws.rs:84-99` | TM-13 PASS (2026-11-28, M08R:149) | sockets of a revoked session live up to 30 s (`docs/ECOSYSTEM-SECURITY.md:101`) |
| Step-up (password again, 10 min) for pairing, approval, revocation and switches | `gw/auth.rs:302-328`; `lim:135` | TM-12: all 10 step-up routes gave 403 without it (2026-11-28, M08R:148) | — |
| Sign-in limits: 5 per address, 30 overall, per 10 min | `gw/auth.rs:26-28,169-216` | TM-28 PASS (2026-11-28, M08R:164) | counters are in memory, so a restart clears them (D3) |
| Client address only from a configured proxy | `gw/proxy.rs:89-151` | TM-28 PASS (same) | **AR-7**: a local process on the Hub host can choose its address (`docs/ECOSYSTEM-SECURITY.md:146`) |

### 1.2 Devices and the Hub identity

| Control | Where implemented | How tested (recorded) | Residual risk the documents accept |
|---|---|---|---|
| Desktop device key (Ed25519) in the OS keystore; a file only by opt-in | `cn/keystore/mod.rs:1-12` | TM-01 PARTIAL (2026-11-28, M08R:137) | **AR-2**: same-user programs on the desktop can read the keystore and `policy.json` |
| Hub identity key `hub.key` (0600), pinned at pairing; mutual signed handshake on every connect | `gw/hubkey.rs:1-6`; `gw/link.rs:1124-1140`; `cn/link.rs:367-409` | TM-02 PASS, `connector/tests/impostor_hub.rs` (2026-11-28, M08R:138) | **AR-1**: a relay at the TLS terminator can inject frames after a genuine handshake |
| Connector TLS is never skipped | `cn/tls.rs:1-4` | TM-02 static check, 35 files (2026-11-28, M08R:138) | — |
| Pairing: owner-opened window, 50-bit code stored hashed, 5 wrong codes close it, fingerprint tick, step-up, one device per window | `gw/pairing.rs:397-416,581-583`; `lim:125-131` | TM-04 PASS, TM-05 PARTIAL (2026-11-28, M08R:140-141) | **AR-4**: the owner approves without comparing fingerprints |
| Desktop key rotation every 30 days, expiry after 90 | `lim:132-134`; `cn/link.rs:1011` | TM-06 PASS (2026-11-28, M08R:142) | — |
| Revocation closes links at once and keeps terminals running | `docs/ECOSYSTEM-SECURITY.md:47` | TM-07 PASS: closed in 16 ms, same pid (2026-11-28, M08R:143) | — |
| Phone: every request signed with a P-256 key; ±120 s; nonce stored and accepted once; fixed route list; Cookie or Origin refused | `gw/mobile.rs:56-76,585-637` | TM-32 to TM-35 unit tests named in `docs/ECOSYSTEM-SECURITY.md:121-124`; `gateway/tests/m10-mobile.mjs` 28 pass (`docs/MILESTONE-10-PLAN.md:384`; dated 2026-12-09 in TECHNICAL-DEBT.md I2) | a paired phone can type into any terminal after taking control (`docs/ARCHITECTURE-DECISIONS.md:345-347`); a phone lapses 60 to 90 days after last use, not 90 (G2) |
| Phone key generated in Android Keystore, not exportable; a software-only key is refused | `and/kotlin/com/optermix/app/device/DeviceKey.kt:18-39` | TM-37 `ProofTest.kt` covers the Hub proof; no named test for the software-key refusal found | no app lock, although ADR-21 says there is one (G1) |
| Phone data never backed up or transferred; secure window in release builds | `and/AndroidManifest.xml:19`; `and/kotlin/com/optermix/app/MainActivity.kt:86-87` | TM-40: by hand on an Android 10 phone, 2026-12-10 (`docs/ECOSYSTEM-SECURITY.md:129`); a backup or transfer was not attempted | — |
| Hub proof to the phone (`/mobile/hello` signed by the pinned key) | `docs/ECOSYSTEM-SECURITY.md:77` | TM-37 (`docs/ECOSYSTEM-SECURITY.md:126`) | no TLS certificate pinning on Android; the pin is the Hub key (`and/kotlin/com/optermix/app/core/HubClient.kt:160-168`; absence NOT CONFIRMED beyond a keyword search) |

### 1.3 What the Hub may make a machine do

| Control | Where implemented | How tested (recorded) | Residual risk the documents accept |
|---|---|---|---|
| Local policy on each desktop: control, start, end, files, git, answers and git writes off after pairing; local kill switch `remote_access=false` | `wc:260-265`; `cn/policy.rs:25,41` | TM-11 PARTIAL: kill switch seen offline in 341 ms (2026-11-28, M08R:147) | **AR-3**: a compromised Hub can do what each desktop allows. `view` and `layout_edit` are **on** after pairing (M08R:326), while `docs/ECOSYSTEM-SECURITY.md:28` says "default-deny" |
| Typed op allow-list; no raw core call, no `on`, no argv or env from the Hub | `docs/ECOSYSTEM-SECURITY.md:49`; `connector/tests/malicious_hub.rs` | TM-09 PASS (2026-11-28, M08R:145) | — |
| Ops bound to one machine; device credentials refused on client routes | `docs/ECOSYSTEM-SECURITY.md:50` | TM-10 PASS (2026-11-28, M08R:146) | — |
| Agent task checks (no leading `-`, 4 KiB, no control characters) and registry-only agents | `wc:1920-1935` | TM-25 PARTIAL (2026-11-28, M08R:161) | open item 23: an agent that is not installed is not refused first on Hub-owned machines |
| Answers to agents only through verified adapters; none ship | `cn/answers.rs:83-85`; ADR-18 | TM-24 PARTIAL (2026-11-28, M08R:160) | — |
| Files confinement; no write to any dot path; Git read-only by default | `cn/files/mod.rs:29-31,155`; `docs/ECOSYSTEM-SECURITY.md:59` | TM-19 PARTIAL (2026-11-28, M08R:155) | open item 27(h): a repository's config can run a program at a non-dot path when Files and Git are both on (M08R:323) |
| SSH host-key confirmation for Hub-SSH machines | `gw/hostkey.rs:4-22` | TM-18 PARTIAL (2026-11-28, M08R:154) | the v1 routes add machines with no step-up and no confirmed key (E4; `gw/api.rs:362-376`) |
| Display strings sanitized at connector and Hub; Angular interpolation only | `protocol/rea-protocol/src/sanitize.rs:8-18` | TM-15 PASS (2026-11-28, M08R:151) | — |
| Terminal escapes: no clipboard write, OSC 8 confirm, titles as text | `docs/ECOSYSTEM-SECURITY.md:56` | TM-16 PASS in Chrome (2026-11-28, M08R:152) | — |
| No terminal input buffered or replayed on any hop | `web/src/app/core/terminal-socket.ts:217-222`; `gw/attach_v2.rs:17-22`; `gw/relay.rs:18-27` | TM-23 PARTIAL (2026-11-28, M08R:159) | **AR-5**: a desktop keystroke may land up to about 0.5 s after a take |

### 1.4 Records, deployment and dependencies

| Control | Where implemented | How tested (recorded) | Residual risk the documents accept |
|---|---|---|---|
| Audit rows from an allow-list: never input, file contents, passwords, codes, task text | `gw/db.rs:222-223` | TM-27 PASS: typed markers in neither audit store (2026-11-28, M08R:163) | rows hold more than "ids and counts" (G3); never pruned (E1) |
| A desktop-side `audit.jsonl` the Hub cannot erase | `cn/audit.rs:1-9` | TM-11: unchanged after wiping the Hub DB (2026-11-28, M08R:147) | rotates after 3 × 5 MiB (E5) |
| No secrets in logs, URLs, QR codes or status files | `docs/ECOSYSTEM-SECURITY.md:66` | TM-26 PARTIAL: 88 files scanned, 0 hits (2026-11-28, M08R:162) | — |
| New device routes answer 404 unless the environment switch and the owner toggle are on | `gw/config.rs:44-49`; `deployment/self-host/compose.yaml:45,48` | TM-29 PARTIAL (2026-11-28, M08R:165) | — |
| Container: non-root uid 10001, read-only root, `cap_drop: ALL`, `no-new-privileges`, 127.0.0.1 publish, no Docker socket | `deployment/self-host/Dockerfile:35-36,58`; `deployment/self-host/compose.yaml:33,59-71` | no named test found | one OS user for the Hub and every terminal it owns (A8) |
| Backups: 0600 files in a 0700 folder with a checksum file | `deployment/self-host/backup.sh:3-9`; `docs/SELF-HOST-DEPLOYMENT.md:121-139` | migration drills exist (`scripts/m08-migrate-drill.sh`); their outcome was not read for this file | not encrypted; hold `hub.key` (F2) |
| Blocking `cargo audit` on three lockfiles; `npm audit --audit-level=high` | `.github/workflows/ci.yml:636-659` | 0 vulnerabilities (CI run on `f6b4de8`, 2026-11-28, M08R:338-342) | desktop lockfile audit only warns (I4) |

## 2. The threats of §27 against today's design

Severity is for the **target** system, in the milestone where the gap first matters. Critical: one
failure exposes every machine or every tenant. High: one failure exposes one tenant's machines,
secrets or history. Medium: limited exposure, or needs another failure first. Low: nuisance.
"Close by" is the latest milestone of §29; §27 forbids leaving fundamental controls to M28-M30.

| # | Threat | Severity | Close by |
|---|---|---|---|
| 1 | Credential theft | High | M13 (MFA design), M15 (vault) |
| 2 | Hub compromise | Critical | M15 (vault isolation), M18 (tamper evidence) |
| 3 | Malicious or compromised remote agents | High | M16 |
| 4 | Cross-tenant access | Critical | M13 (schema), M17 (enforcement) |
| 5 | Session hijacking | Medium | M13 (sessions per person), M17 |
| 6 | Replay attacks | High | M14 (sync), M18 (events), M22 (tasks) |
| 7 | Unauthorized command execution | Critical | M17 (grants), M22-M23 (approvals) |
| 8 | Agent prompt injection | High | M22-M23, M26 |
| 9 | Malicious repository content | High | M12 (27(h) decision), M22 |
| 10 | Sensitive transcript exposure | High | M19, M21 |
| 11 | Supply-chain compromise | High | M12; signing M30 |
| 12 | Malicious upstream updates | High | M12 |
| 13 | Database compromise | High | M13 |
| 14 | Backup compromise | High (Critical once a vault exists) | M13, before M15 |
| 15 | Recording misuse | High | M19 |
| 16 | RAG data leakage | High | M26 (schema fields in M13) |

### Threat 1. Credential theft

- **Today.** The owner has one factor, a password (Argon2id, `gw/auth.rs:53-59`); no MFA or
  passkey exists. Device keys never leave the device (`cn/keystore/mod.rs:1-12`,
  `DeviceKey.kt:18-39`); the Hub stores public keys only (`gw/db.rs:55,149`). The Hub identity
  seed is a plain 0600 file (`gw/hubkey.rs:1-6`). SSH keys for Hub-SSH machines are whatever the
  owner put in the container's `home` volume, read by the system OpenSSH (`gw/hostkey.rs:4-5`;
  `deployment/self-host/compose.yaml:61`); they are not encrypted by OpTermix and not in backups (F3).
- **Target.** §12: an encrypted vault (authenticated encryption, separate key management, key
  lifecycle, recovery, rotation, revocation); six separate credential kinds; no private key in an
  API answer, front-end state, log, activity record, embedding or export. §27: MFA/passkey.
- **Gap.** No vault, no key-encryption key, no MFA, no written key lifecycle for `hub.key`.
- **Severity: High.** One password is full control today; after M15 the same Hub will hold keys
  to every client machine.
- **Closing must prove:** stored vault data is ciphertext and the key that opens it is not in the
  database or its backup; a scan of API answers, logs, events and exports finds no private key
  (the TM-26 method, extended); MFA enrolment, loss and recovery work for every role.

### Threat 2. Hub compromise

- **Today.** Accepted as **AR-3** (`docs/ECOSYSTEM-SECURITY.md:142`). The blast radius on
  desktops is cut by local policy, kill switch and local audit (TM-11). On Hub-owned machines
  there is no such layer: the Hub's container and its SSH machines are wholly under the Hub
  ("Compromise = code execution as that account", `docs/WEB-THREAT-MODEL.md:3-4`). AR-3 was
  accepted on the premise that the Hub holds no secret that opens a machine.
- **Target.** The Hub becomes the source of truth for identities, permissions, activity and
  orchestration (SD-6), holds the vault and performs central SSH (SD-3, §12), and stores
  recordings and prompts (SD-2).
- **Gap.** The premise of AR-3 no longer holds. No separation between the Hub process and a
  vault service; no tamper-evident audit (rows are plain, `gw/db.rs:235-241`; C3); no external
  key store.
- **Severity: Critical.** After M15 a compromised Hub would hold every SSH credential and every
  recording of every client.
- **Closing must prove:** AR-3 is re-written and re-signed for the new scope; read access to the
  Hub database and files alone yields no usable private key; a machine's own policy still refuses
  what it forbids when the Hub asks; an altered or deleted audit record is detected.

### Threat 3. Malicious or compromised remote agents

- **Today.** No headless agent exists (§13 is NOT IMPLEMENTED). Connectors are treated as
  untrusted input: sanitized strings (TM-15), flood limits (TM-21), size limits (TM-20),
  `core_id` binding (TM-08). Joining needs a person with a code and an owner-opened window
  (`gw/pairing.rs:397-416`).
- **Target.** §13: single-use, short-lived enrollment tokens separate from the persistent
  credential; administrator approval; heartbeats, capabilities and activity events sent to the
  Hub; rotation and revocation; no covert deployment.
- **Gap.** No enrollment-token model. Agents will send activity events that become evidence and
  retrieval input; today nothing ingests machine-written events durably, so nothing checks that an
  agent speaks only for its own machine, tenant and actors.
- **Severity: High.** A compromised agent that can claim any actor or machine poisons the audit
  trail and the knowledge base of its tenant.
- **Closing must prove:** a token works once and expires; an agent cannot write events for another
  machine or tenant; actor fields an agent reports are stored as "reported by machine", not as
  verified identity (§16: never invent an actor); revocation stops ingestion at once.

### Threat 4. Cross-tenant access

- **Today.** One owner (`gw/db.rs:31`, `CHECK (id = 1)`). Every signed-in client receives every
  machine, terminal and inbox item (A7). The Hub and all its terminals run as one OS user (A8);
  "HC_SESSION is not an authorization boundary" (`docs/WEB-THREAT-MODEL.md:37`).
- **Target.** §21: the chain identity → membership → role → machine grant → device capability →
  machine policy → lease, on every route, socket and machine operation; denied users get no
  metadata or counts; revocation cuts live access. §14: tenant boundaries and row-level security
  that application roles cannot bypass.
- **Gap.** None of it exists; the event bus has no notion of an audience; terminals of two
  people on a Hub-owned machine are not separated by the OS.
- **Severity: Critical.** One missing check exposes another client's machines and history.
- **Closing must prove:** a route-and-socket list test (like `every_declared_mutation_refuses_a_
  cookie_without_csrf`) for "user of tenant B gets nothing of tenant A", including counts and
  search; the application's database role is not the table owner and has no BYPASSRLS; a
  revocation closes live sockets within a stated, measured bound.

### Threat 5. Session hijacking

- **Today.** Strong for one owner (TM-12, TM-13; phones hold no token, TM-32). Revoked browser
  sockets may live up to 30 s. A session row has no user id (A2). **AR-1**: the TLS terminator
  sees the cookie.
- **Target.** §21 measurable revocation; §27 MFA/passkey and device revocation per person.
- **Gap.** Sessions are not tied to a person or tenant; no second factor on step-up.
- **Severity: Medium.** The controls are sound; the gap appears with more users.
- **Closing must prove:** a session is bound to one user and tenant; revoking a user ends all of
  that user's sockets within the stated bound; step-up uses the second factor where one exists.

### Threat 6. Replay attacks

- **Today.** Covered for what exists: phone nonces kept across restarts (TM-32), the connector's
  socket-bound challenge (TM-01), pairing nonces (TM-04), `op_id` de-duplication for 24 h
  (`gw/workspace_ops.rs:112`), and no input replay on any hop (TM-23).
- **Target.** Durable sync and offline queues (§11, SD-1), durable approvals and task retries
  (§19), sequence numbers and out-of-order handling for events (§16).
- **Gap.** Each new durable queue is a new replay surface, and none has a design yet. The 24 h
  `op_log` window is shorter than an offline queue may wait.
- **Severity: High.** A replayed queued command or approval is the silent repeat §19 forbids.
- **Closing must prove:** every queued item carries an id bound to principal, target and expiry;
  a replay after a restart is refused (as TM-32 proves for phones); an approval cannot be used for
  another task, machine or time.

### Threat 7. Unauthorized command execution

- **Today.** On desktops `control` and `start` are off after pairing (`wc:260-265`); one lease
  holder types (ADR-16); the Hub sends only typed ops (TM-09). A paired phone can type into any
  terminal after a take (A5). Hub-owned machines have no machine-side policy. **AR-2**: local
  programs type past the lease.
- **Target.** The full §21 chain; scoped approvals (§19); "do not expose arbitrary command
  execution through the knowledge integration API" (§22).
- **Gap.** No machine grants, no per-user device capability, no approval policy, and a new
  executor (the orchestrator) that runs commands without a person typing them.
- **Severity: Critical.** An executor without a policy layer is a remote-execution service.
- **Closing must prove:** each link of the chain refuses on its own (one negative test per link);
  the orchestrator cannot run what a machine's local policy forbids; the MCP and knowledge routes
  have no path that executes (a route list test, as TM-33 does for phones).

### Threat 8. Agent prompt injection

- **Today.** Nothing acts on content: agents are terminal programs (SD-9); "Needs you" comes only
  from OSC 7501, never screen text (ADR-18); no real agent answer is automated
  (`cn/answers.rs:83-85`); a task is checked only for flags and control characters (`wc:1929`).
- **Target.** §27: content from repositories, logs, AI responses and knowledge entries is
  untrusted; no retrieved instruction becomes an action without policy validation.
- **Gap.** There is no policy-validation layer, because nothing needed one. `check_task` blocks
  flag injection, not intent.
- **Severity: High.** Injection cannot be filtered reliably; the control has to be that injected
  text never gains a capability the task was not granted.
- **Closing must prove:** with planted instructions in a fixture repository, log and knowledge
  entry, no tool call or command leaves the task's granted scope; every executed action links to
  its approval.

### Threat 9. Malicious repository content

- **Today.** S14 narrowing: no Files write to a dot path, Git read-only by default, submodules not
  entered (TM-19). **Open item 27(h)** remains: a repository's config can run a program at a
  non-dot path when Files and Git are both on, rated Medium for the desktop panels (M08R:323).
  Repository hooks and the person's own agents are out of scope (`docs/WEB-THREAT-MODEL.md:39-40`).
- **Target.** Agents started by the orchestrator in client repositories (§19); repository content
  untrusted (§27).
- **Gap.** 27(h) is open, and automated runs remove the person who today decides to open a repo.
- **Severity: High.**
- **Closing must prove:** the 27(h) proof of concept is refused; a task in a hostile fixture
  repository runs no program the repository names unless the grant says so.

### Threat 10. Sensitive transcript exposure

- **Today.** OpTermix stores no terminal text (SD-2; TM-27). Exposure exists outside it: shell
  history sits in the kept `home` volume (`deployment/self-host/compose.yaml:61`) and product code
  never sets `HISTFILE` (G14); the core's scrollback on disk is NOT CONFIRMED; the desktop keeps
  each terminal's start argv for 30 days (`src/rea_lost.rs:1-8`); `op_log` keeps relative file
  paths for 24 h (C4); the phone shows an agent's 200-character message in a notification.
- **Target.** §16 AI prompts and responses, §17 recordings: encrypted, restricted, retained by
  policy, redacted before indexing or export, with private modes.
- **Gap.** None of the §17 safeguards exists, and the existing exposures above are unmanaged.
- **Severity: High.** Recordings and prompts will hold secrets; §17 itself says redaction is
  imperfect.
- **Closing must prove:** secret fixtures (password prompts, tokens, keys) are measured against
  the redactor with the miss rate written down; recordings are ciphertext at rest; every read is
  audited; a retention deletion removes every copy, index and export.

### Threat 11. Supply-chain compromise

- **Today and gap:** section 4. Lockfiles and SHA-pinned actions exist; releases are unsigned,
  no SBOM exists, base images are pinned by tag, Android dependencies are neither locked nor
  scanned, and the desktop lockfile audit only warns (I4).
- **Severity: High.** Every component runs with the user's rights on client machines.
- **Closing must prove:** an SBOM per artifact; scanning that fails the build; images by digest;
  signed artifacts with verification documented for users (M30 for store signing, but checksums
  and provenance in M12).

### Threat 12. Malicious upstream updates

- **Today.** The image and CI fetch herdr-core 0.1.22 and check two SHA-256 sums
  (`deployment/self-host/Dockerfile:26-29`; `.github/workflows/ci.yml:112-115`). But the desktop's
  "Install herdr-core" button runs the upstream installer for the latest release through
  `curl … | sh` or `irm … | iex` (`src/core_bin.rs:241-253`), and "Update" runs `hc update` to
  the latest (`src/core_bin.rs:275-286`). Neither is pinned or checked by OpTermix. The version is
  a literal in about 40 places (H3).
- **Target.** §9: a lock manifest with commit, checksum and signature status; provenance
  verified; no floating `latest`; approval before production. §4: never deploy unverified
  upstream binaries.
- **Gap.** The two desktop paths install whatever upstream serves; no lock manifest exists.
- **Severity: High.** herdr-core runs every terminal with the user's rights.
- **Closing must prove:** every upstream artifact in build, CI, image and app is checked against
  the manifest; the desktop refuses or clearly marks a core not in it; a tampered artifact fails.

### Threat 13. Database compromise

- **Today.** One SQLite file, not encrypted, in the data volume, beside `hub.key`. It holds the
  password hash, session token hashes, CSRF tokens in plain text, the audit log, IP addresses
  and public keys (`gw/db.rs:31-34`). No secret in it opens a machine.
- **Target.** PostgreSQL with RLS and roles (§14), holding activity, prompts, embeddings and
  vault references; not on an SMB share, never published outside the deployment.
- **Gap.** No database roles, RLS or column protection; the value of the data grows by orders of
  magnitude.
- **Severity: High.**
- **Closing must prove:** the application role cannot bypass RLS; a full dump yields no vault
  plaintext and no usable session; the database port is unreachable from outside its network.

### Threat 14. Backup compromise

- **Today.** Manual, unencrypted backups that hold the database and `hub.key` together (F1, F2);
  `home` not included (F3), but a whole-folder copy on CasaOS takes it. Whoever holds a backup
  can pose as this Hub to paired desktops (`docs/SELF-HOST-DEPLOYMENT.md:139`).
- **Target.** §27 encrypted backups; §14 point-in-time recovery; §12 vault backup with separate
  key management.
- **Gap.** No encryption; key and data in one place.
- **Severity: High; Critical once the vault exists.**
- **Closing must prove:** a backup is unreadable without a key kept elsewhere; a restore is
  tested end to end; the vault's master key is never in the same backup as the vault.

### Threat 15. Recording misuse

- **Today.** Nothing is recorded; the audit log can be read only as its last 20 rows (E2).
- **Target.** §17 consent, indicators, private modes, client policies, restricted access,
  retention, no automatic replay; §13 no covert monitoring.
- **Gap.** All of it.
- **Severity: High.** Recording a person without consent is a privacy harm even without a leak.
- **Closing must prove:** no recording starts without a policy and a visible indicator on every
  client that shows the terminal; each access to a recording is audited and limited by role; no
  path turns a recording into commands.

### Threat 16. RAG data leakage

- **Today.** No embeddings, semantic search or MCP server exist (NOT IMPLEMENTED).
- **Target.** §22: embeddings labelled with tenant, client, machine, source and permissions;
  deletion propagates; local processing preferred; scoped service identities; MCP read-only.
- **Gap.** All of it; plus any external AI provider would receive indexed text.
- **Severity: High.** Cross-tenant semantic search is the easiest leak path, and embeddings
  outlive their source unless deletion reaches them.
- **Closing must prove:** cross-tenant query fixtures return nothing; deleting a source removes
  its chunks and embeddings; redaction runs before indexing (§17); MCP tools refuse writes.

## 3. Rules the new requirements change

Each rule below is written down today and is relied on by the threat model. The register entry
(SD-n) records the direction; a full superseding ADR is written in stage D. That ADR must settle
the listed questions **before** any code that breaks the old rule is merged.

| Rule | Current rule and source | New requirement | The superseding ADR must settle first | Safeguards the prompt itself demands |
|---|---|---|---|---|
| Terminal text is never stored (**SD-2**) | Audit "never: … input bytes, file contents, task text" (`gw/db.rs:222-223`); transcripts, scrollback and shell history "not synced" (`docs/SYNC-FEATURE-PARITY.md:251-268`); TM-27 asserts it | Structured command auditing and PTY session recording with playback (§16, §17); AI prompts and responses kept (§16) | who may turn recording on, per client and per machine; where recordings live and under which key; how secrets are kept out (input suppression, redaction) and the stated limits; how TM-27 is rewritten so it still proves "nothing outside policy is stored"; that no recording or command history is ever an executable queue | explicit policy and consent; visible indicator; private session mode; sensitive-input suppression; redaction before indexing or export; restricted transcript access; encrypted storage; configurable retention; integrity verification; no automatic replay (§17) |
| SSH keys never central (**SD-3**) | "SSH keys and SSH auth material stay on their execution host" (`docs/SYNC-FEATURE-PARITY.md:265`); the Hub holds only host-key fingerprints (`gw/db.rs:84-114`); AR-3 assumes it. Note: Hub-SSH machines already use keys the owner placed in the Hub container's `home` volume (F3) | A central encrypted vault with key generation and **import of existing keys** (§12; SD-3, System Map D2 overridden) | the vault's trust boundary versus the Hub process (threat 2); the key-encryption key's home, rotation and recovery; whether import is a separately authorized action and how the imported original is handled; how keys in the `home` volume today migrate or stay; how AR-3 is restated | authenticated encryption with separate key management; never synchronize raw private keys to clients; never expose them in API answers, front-end state, logs, activity, embeddings or Second Brain exports; documented lifecycle, recovery, rotation, backups and threat boundaries (§12) |
| One trust domain (**SD-4**) | One owner, "RBAC needs OS-level isolation first" (`docs/ARCHITECTURE-DECISIONS.md:39-40`); `CHECK (id = 1)` (`gw/db.rs:31`); multi-user out of scope (`docs/WEB-THREAT-MODEL.md:37`) | Organizations, clients, projects, workspaces, invitations, roles; tenant isolation at API and database (§21, §14) | the canonical role model; how terminals of two people on one Hub-owned machine are separated (A8), or that such sharing is refused; the event bus audience model (A7); whether a phone or desktop credential is per person; what "revocation" means for live sockets, with a number | the full §21 chain on every route, socket and machine operation; denied users see no metadata or counts; revocation cuts active access; RLS that application roles cannot bypass (§14, §21) |
| Single SQLite file (**SD-1**, **SD-7**) | ADR-6 "SQLite for gateway metadata only" (`docs/ARCHITECTURE-DECISIONS.md:49`); one process (`deployment/self-host/compose.yaml`); container hardening with "no new ports or sidecars" (`docs/ECOSYSTEM-SECURITY.md:167-169`) | PostgreSQL with pgvector; logical services for worker, orchestrator, knowledge, object storage, backup (§14, §26) | network exposure between services (none published outside the deployment); one database role per service and which bypass nothing; where object storage keys live; how the hardening line of `docs/ECOSYSTEM-SECURITY.md:167-169` is restated for several containers; the rollback rule after PostgreSQL has taken writes (B7, §15) | database never published; not on an SMB share; tenant isolation by RLS; encrypted object storage for recordings; backup and point-in-time recovery; tested migration on fixtures only in M11 (§14, §15, §26) |
| Provider logins stay on the machine (**unchanged**, SD-3 "what stays true") | "Provider credentials: not synced" (`docs/SYNC-FEATURE-PARITY.md:266`); no product code reads them (same line, "unverified by exhaustive search") | Unchanged: "Provider-specific private credentials and logins should remain securely managed on their execution machines" (§19); the vault keeps "AI provider credentials" a separate kind (§12) | only the exception: what "an explicitly approved integration" (§19) would need, and that it is a new ADR, not a vault default | separate credential kind; never in activity, prompts history or embeddings (§12, §22) |

Two consequences for the existing threat table: TM-27 ("never input bytes") and TM-26 ("no
secrets anywhere") become policy-conditional and need new assertions; AR-3 must be re-signed with
the vault in scope.

## 4. Supply chain today

Found by reading manifests, lockfiles, the Dockerfile and the two workflow files. `vendor/` was
not inspected beyond its list (`.gitmodules` names `vendor/ghostty` as a Git submodule, pinned by
commit as submodules are; `vendor/PATCHES.md` is the patch ledger).

| Item | State | Evidence |
|---|---|---|
| Rust dependencies | Locked: five product lockfiles; images and CI build with `--locked`. Manifests use normal caret ranges, resolved by the lockfile | `Cargo.lock`, `gateway/Cargo.lock`, `connector/Cargo.lock`, `protocol/rea-protocol/Cargo.lock`, `crates/optermix-migrate/Cargo.lock`; `deployment/self-host/Dockerfile:22` |
| Web dependencies | Locked by `package-lock.json` and installed with `npm ci`; 16 caret ranges in the manifest | `web/package.json:14-18`; `deployment/self-host/Dockerfile:8-9` |
| Android dependencies | Exact versions in the version catalog, but **no Gradle lockfile and no dependency verification metadata**, so transitive versions and artifact hashes are not pinned. The Gradle wrapper itself is checksum-verified | `android/gradle/libs.versions.toml:1-15`; `android/gradle/wrapper/gradle-wrapper.properties:3`; no `gradle.lockfile` or `verification-metadata.xml` in `git ls-files` |
| Desktop script tooling | `bun.lock` exists; no audit runs on it | `bun.lock`; no match in `.github/workflows/ci.yml` |
| GitHub Actions | **All 48 `uses:` references pinned by full commit SHA**, with version comments; Dependabot keeps them current monthly; workflow token `contents: read` by default, `write` only for the draft-release job | `.github/workflows/ci.yml:23-24`; `.github/workflows/release-windows.yml:12-13,80-81`; `.github/dependabot.yml:1-10` |
| Container base images | Pinned **by tag, not digest**: `node:22.23.5-bookworm-slim`, `rust:1.95.0-slim-bookworm`, and the moving `debian:bookworm-slim` twice; the optional Caddy image `caddy:2.11.9-alpine` likewise (H4) | `deployment/self-host/Dockerfile:6,13,24,31`; `deployment/self-host/compose.yaml:77` |
| OS packages in the image and CI | `apt-get install` without versions | `deployment/self-host/Dockerfile:14,25,33`; `.github/workflows/ci.yml:104` |
| herdr-core download (image, CI, Windows release) | SHA-256 of the archive **and** of the binary checked before use | `deployment/self-host/Dockerfile:26-29`; `.github/workflows/ci.yml:112-115,530-533`; `.github/workflows/release-windows.yml:48-49` |
| herdr-core download (desktop app) | **Not pinned or checked by OpTermix**: "Install" pipes the upstream installer to a shell; "Update" runs `hc update` to the latest (threat 12) | `src/core_bin.rs:241-253,275-286`; `src/setup.rs:23,27` |
| Upstream app installer kept in the tree | Checks the archive against a SHA-256 taken from `latest.json` on the same server (integrity, not authenticity); pipes the core installer to `sh` unchecked. Whether OpTermix ships or uses this file: NOT CONFIRMED | `distribution/install.sh:53-77,142` |
| Other CI downloads | Playwright browsers via `npx playwright install` (version from the lockfile); Zig through a pinned action at version 0.16.0; `cargo-audit` built `--locked` at 0.23.0. Integrity checks inside those tools: NOT CONFIRMED | `.github/workflows/ci.yml:338,98,637` |
| Dependency scanning | `cargo audit` blocking on the Hub, connector and protocol lockfiles; desktop lockfile **warning only** (19 advisories, recorded 2026-11-28); `npm audit --audit-level=high` on the web app. **No scan** of Android, `bun.lock`, OS packages or the built image (searched for trivy, grype, osv-scanner, dependency-check: none) | `.github/workflows/ci.yml:636-659`; M08R:338-343 |
| Releases | Windows MSI and Linux packages **unsigned**; `SHA256SUMS.txt` is published on the same release page, so it proves integrity, not origin. Android release APK signed with a key kept outside the repository; CI builds an unsigned APK. The Hub image is built locally and not pushed to a registry | `README.md:25,38`; `.github/workflows/release-windows.yml:93-95`; `android/app/build.gradle.kts:43-70`; `docs/MILESTONE-10-PLAN.md:690` |
| SBOM | **None.** No SBOM file or generator (searched `git ls-files` and `git grep` for sbom, CycloneDX, SPDX outside `vendor/`); only a licence notice file exists | `THIRD-PARTY-NOTICES` |
| Build provenance | No attestation or provenance statement for any artifact (no attestation step in either workflow) | `.github/workflows/ci.yml`; `.github/workflows/release-windows.yml` |

What closing the §27 supply-chain requirements must prove (M12 unless noted): an SBOM generated
for every shipped artifact (MSI, deb, tar.gz, APK, Hub image); every dependency ecosystem scanned
with a failing gate and a written exception list; images by digest; Android dependencies locked
and verified; the upstream lock manifest of §9 as the only source of the core version (H3); a
release that a user can verify for origin, not only integrity (signing: M30 per §29, but a
detached signature or provenance attestation need not wait for store signing).

## 5. What could not be assessed from the repository

- **The live Hub.** Its environment, toggles, trusted proxy and `REA_GW_LOG_SETUP_TOKEN` value
  were not read (rule: no live container). The repo's CasaOS file has `REA_HUB_CONNECTORS: "0"`
  and `REA_HUB_MOBILE: "1"` (`deployment/casaos/docker-compose.yml:46,49`). NOT CONFIRMED live.
- **Cloudflare Access** in front of the tunnel: required by `docs/SELF-HOST-DEPLOYMENT.md:95-97`;
  whether it is set up is NOT CONFIRMED.
- **Whether the security tests pass on v0.12.0.** The last recorded full runs are 2026-11-28
  (M08 suites) and 2026-12-09 (`m10-mobile.mjs`). Twelve of thirteen Hub suites are not in CI (I2).
- **herdr-core internals** (upstream binary; source public in `herdrdev/herdr-core`, not audited here): whether scrollback reaches disk, whether its
  installer and `hc update` verify signatures, and its own supply chain. NOT CONFIRMED.
- **Upstream release signing.** Whether `releases.herdr.dev` artifacts are signed: NOT CONFIRMED.
- **Current advisory counts.** No `cargo audit` or `npm audit` was run; the last recorded figures
  are from 2026-11-28 (M08R:338-343). Android dependencies have never been scanned (no record).
- **GitHub settings** outside the tree: branch protection, required reviews, secret scanning,
  who holds the Android signing key and where. NOT CONFIRMED.
- **Host and network.** Docker daemon configuration, host firewall, disk encryption of the NAS
  holding `/DATA/AppData`, and who else has accounts on that host (AR-7 depends on it). NOT
  CONFIRMED.
- **Android at rest.** Whether Android writes the half-typed "Line" input of saved UI state to
  disk (`and/kotlin/com/optermix/app/ui/TerminalScreen.kt:228`). NOT CONFIRMED.
- **The integrity checks of third-party tools** fetched in CI (Playwright browsers, Zig, Rust
  toolchain). NOT CONFIRMED.
