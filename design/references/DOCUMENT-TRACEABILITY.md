# Document traceability (Milestone 11)

Written 2026-12-10 for Milestone 11. Repository state: branch `milestone/m11-architecture`, commit
`01311af7`, release v0.12.0. The identity of each PDF (checksum, pages, size) is in
[SOURCE-REGISTER.md](SOURCE-REGISTER.md).

This file goes page by page through the eight reference PDFs (63 pages). For each UI frame it gives
a quick implementation status, checked against the code where a screen could be found.

How this was made:

- The seven UI/UX v1 PDFs were read with `pdftotext -layout`. Frame titles come from
  `design/uiux-v1/project/canvas.json` (`order` list and `boards`); the PDF page order matches it.
- The System Map has no text layer. All 29 pages were read as pictures. It is written in Tamil with
  English terms; headings below are translated.
- Code checks are quick: routes in `web/src/app/app.routes.ts`, Android screens in
  `android/app/src/main/kotlin/com/optermix/app/ui/`, desktop screens in `defaults/frame/` and
  `defaults/mods/`, plus `grep`. Nothing was built, run or tested.
- Status labels follow the Milestone 11 rules. A frame is a design, not proof. No frame is marked
  IMPLEMENTED AND VERIFIED: tests exist for several screens (named below), but their recorded
  outcomes were not opened for this file.
- The frames show sample people, device names, a sample Hub address and private IP addresses. They
  are not repeated here. "Sample desktop" means the Windows or Linux computer drawn in the frames.

Short names used below: `WEB` = `web/src/app`, `KT` = `android/app/src/main/kotlin/com/optermix/app`,
`ECO` = `defaults/frame/settings/ecosystem.js`, `ADR` = `docs/ARCHITECTURE-DECISIONS.md`,
`AND` = `docs/ANDROID-APP.md`, `M08R` = `docs/MILESTONE-08-RELEASE.md`,
`M10` = `docs/MILESTONE-10-PLAN.md`, `CL` = `CHANGELOG.md`, `prompt:N` = line N of the milestone
prompt `M11-MASTER-PROMPT.md`.

## 1. UI/UX v1 documents

All seven show the 0.8.0 design under the OpTermix name. Version strings "0.8.0" are drawn into
frames (see section 3.2).

### 1.1 Ecosystem (3 pages)

| Page | Frame (canvas title) | What it shows | Status |
|---|---|---|---|
| 1 | Ecosystem map (v1) | Clients (Windows and Linux desktop 0.8.0, browser, tablet, phone) talk to one Hub. Hub = control plane: owner account, device registry, machine registry, sync, audit. Execution plane: herdr-core on each machine, the Hub container, an SSH server, an offline machine. "Local mode still works with no Hub." | Architecture diagram. Matches the AS-IS shape (System Map p.1-2). Phone and tablet drawn as "browser / PWA"; the native Android app (0.10.0+) is not drawn. |
| 2 | Flow · Pairing a device | Five steps: open pairing window on Hub (10 min, re-enter password), one-time code, desktop enters URL and code, compare 16-character fingerprint, paired; key in Windows Credential Manager or GNOME Keyring. Revoke cuts access in under 1 s. | IMPLEMENTED BUT UNVERIFIED. Web pair page `WEB/pages/pair.ts:29-92`; desktop `ECO:1014-1015`; keyring `connector/src/keystore/secret_service.rs`. Test exists: `web/e2e/m08-pair.spec.ts`. |
| 3 | Flow · Cross-device continuity | Terminal t7 followed across desktop, Chrome and phone: same process, observe, take control, "Never replayed: keystrokes, agent prompts, approvals…". Phone step: Agents → "Claude Code needs you" → open terminal. | IMPLEMENTED BUT UNVERIFIED for observe/take control and no replay (`docs/SESSION-CONTINUITY.md:106-159`; tests `web/e2e/m08-lease.spec.ts`, `m08-replay.spec.ts`). |

### 1.2 Windows app (5 pages)

| Page | Frame | What it shows | Status |
|---|---|---|---|
| 1 | Desktop · Workspace (connected) | Tabs, Spaces list across this device and an SSH machine, Agents panel (Claude Code, Codex, OpenCode), "Needs you" card with **Approve** / Open, agent prompt "Yes, run it / Always / No", status bar "Connected · Up to date". | PARTIALLY IMPLEMENTED. Workspace, spaces, agents panel exist (`defaults/mods/spaces`, `defaults/mods/agents`). Approve button: NOT IMPLEMENTED (M08R:523, ADR-18). |
| 2 | Desktop · Command palette + Changes | Palette with "Split right", "Split down", "Split right with agent", "Split right on nas machine"; Changes panel with staged files, diff, commit message. | IMPLEMENTED BUT UNVERIFIED for palette and Changes (`defaults/frame/palette/main.js:32`; `defaults/mods/changes/main.js:97,416`). "Split right on <another machine>": NOT CONFIRMED (desktop shows only its own machine's terminals, ADR:288). |
| 3 | Desktop · Controlled from another device | Banner "Observing · Chrome on Windows controls", Take control, "Typing is off while you observe", toast "Layout changed elsewhere". | IMPLEMENTED BUT UNVERIFIED (CL:73; ADR:203, ADR:289; `connector/src/leases.rs:5`; test `connector/tests/control.rs:162`). |
| 4 | Desktop · Settings → Ecosystem | Hub connection, protocol `rea-sync.v1`, "Hub 0.8.0", account row "Owner", this device, Allow remote access, My devices with **Revoke** per device, sync status, link to audit history. | PARTIALLY IMPLEMENTED. Settings › Ecosystem exists (`ECO:218`, `ECO:1045`). Device list is read-only with "Manage on the Hub" (`ECO:1078-1082`); Revoke from the desktop: NOT IMPLEMENTED. |
| 5 | Desktop · Pair this device | Hub URL, Test connection, pairing code, device name, 4x4 fingerprint, "Waiting for approval on the Hub", "connector dials out". | IMPLEMENTED BUT UNVERIFIED (`ECO:827-829`, `ECO:1014-1015`). |

### 1.3 Linux app (3 pages)

| Page | Frame | What it shows | Status |
|---|---|---|---|
| 1 | Linux · Workspace | Same layout as Windows: Needs you with **Approve**, four agents incl. Gemini CLI "no status", bar "Wayland · Connected", "Pixel 8 observing". | PARTIALLY IMPLEMENTED (as Windows p.1). Gemini CLI reporting: NOT CONFIRMED (`docs/MILESTONE-04-TEST-REPORT.md:75`). |
| 2 | Linux · First run: local or Hub | Welcome: Local mode or Hub; "What syncs" / "What never syncs" (SSH keys, provider logins, shell history, terminal text never stored on the Hub). Footer "OpTermix 0.8.0 for Linux". | IMPLEMENTED BUT UNVERIFIED (`defaults/frame/welcome/main.js:19-22,415-427`). Not checked by hand (M10:748-749). |
| 3 | Linux · Paired: keyring + connector | Device key in GNOME Keyring (Ed25519, fingerprint), Rotate key, connection diagnostics (DNS, TLS, Hub identity, latency, protocol `rea-connector.v1`, heartbeat), connector running, "Start at login · systemd user service `herdr-connector.service`", Unpair. | IMPLEMENTED BUT UNVERIFIED (`connector/src/keystore/secret_service.rs`; rotate `ECO:1067`; diagnostics `ECO:1216`; unpair `ECO:1073`; autostart `connector/src/autostart.rs:199`). Unit name drawn is the old `herdr-` name (section 3.3). |

### 1.4 Web app (4 pages)

| Page | Frame | What it shows | Status |
|---|---|---|---|
| 1 | Web Hub · Ecosystem home | Nav Home/Spaces/Agents/Machines/Admin; greeting; "Claude Code is waiting" with **Approve**; Devices (5 paired), Machines (4 online), Recent spaces with Resume, Sync health, Audit log link. | PARTIALLY IMPLEMENTED. Home, Spaces, Agents, Machines routes (`WEB/app.routes.ts:37-43`). Admin route only redirects to Settings › Account (`app.routes.ts:46`). Approve: NOT IMPLEMENTED (M08R:523). |
| 2 | Web Hub · Terminal workspace | Space on the sample desktop; split panes; "You control · Chrome" / "Observing · … controls · Take control"; Changes and Files; "2 devices attached"; "Attached to t7 · same process". | IMPLEMENTED BUT UNVERIFIED (`WEB/app.routes.ts:39`; `WEB/pages/space.html:37-69,177-179`; tests `web/e2e/workspace.spec.ts`, `m08-lease.spec.ts`). Files/Changes partial (see System Map p.10). |
| 3 | Web Hub · Sign in | Username, password, **Sign in with a passkey**, "First run? Create the owner account with the setup token", "sessions end after 12 h". | PARTIALLY IMPLEMENTED. Login and setup routes exist (`app.routes.ts:30-31`; `WEB/pages/auth-pages.ts`). Passkey: NOT IMPLEMENTED (no `passkey`/`webauthn` in `web/src` or `gateway/src`). |
| 4 | Web Hub · Approve a device | Admin › Devices › Pair a device: code with timer, request from desktop, 4x4 fingerprint, switches "Allow remote access" and "Sync workspace metadata", confirm password, Approve / Deny. Sidebar lists Admin: Overview, Users, Invitations, Devices, Audit log, Security. | IMPLEMENTED BUT UNVERIFIED for pairing (`app.routes.ts:47`; `WEB/pages/pair.ts`; test `web/e2e/m08-pair.spec.ts`). Users and Invitations entries: DESIGN ONLY (M10:718-719). |

### 1.5 Tablet app (3 pages)

The frames show an iPad in a browser. The shipped tablet client is the Android app's landscape
layout (`KT/MainActivity.kt:139-171`, `NavRail` in `KT/ui/Home.kt:88`) and the web app.

| Page | Frame | What it shows | Status |
|---|---|---|---|
| 1 | Tablet · Terminal + key bar | Spaces rail, terminal, card "Claude Code needs you · **Approve / Deny**", key bar Esc Tab Ctrl Alt arrows Paste Split. | PARTIALLY IMPLEMENTED. Web touch bar has Esc, Tab, Ctrl, Alt, arrows, Paste (`WEB/ui/terminal-view.html:43-55`). Android has a keys row but no paste (AND:115). Approve/Deny: NOT IMPLEMENTED (AND:111). |
| 2 | Tablet · Ecosystem home | Greeting, Needs you with Approve/Deny/Open, Devices 5, Machines 3, Recent spaces. | PARTIALLY IMPLEMENTED (web home exists; Approve/Deny not built). |
| 3 | Tablet · Split workspace | Two panes, one controlled by the tablet and one observed; Agents side list (Needs you, Running, Idle); "Attached to herdr-core" list of devices. | PARTIALLY IMPLEMENTED. Web splits and per-terminal control exist (`WEB/pages/space.html:37-69`). Android has no splits (AND:114). "Attached devices" list: NOT CONFIRMED. |

### 1.6 Mobile app (7 pages)

The frames show a phone. The Android app (0.10.0+) follows this look (CL:35). The ecosystem map
draws the phone as a browser/PWA.

| Page | Frame | What it shows | Status |
|---|---|---|---|
| 1 | Mobile · Spaces | Needs-you banner, spaces grouped by machine, bottom tabs Spaces/Agents/Machines/Settings. | IMPLEMENTED BUT UNVERIFIED (`KT/ui/Home.kt:68,149`; `WEB/app.routes.ts:38`). Tests exist: `ScreensTest.kt`, `PhoneLayoutTest.kt`, `web/e2e/m10-phone.spec.ts`. |
| 2 | Mobile · Terminal | Tabs claude/bash/logs, agent prompt with Yes/Always/No, keys Esc Tab Ctrl arrows Aa. | IMPLEMENTED BUT UNVERIFIED for terminal and keys (`KT/ui/TerminalScreen.kt:222`; AND:64-70). Answer buttons: NOT IMPLEMENTED (answered by typing, AND:111). |
| 3 | Mobile · Agents inbox | Needs you with **Approve / Deny**, Running, "Start an agent" (Claude Code, Codex, OpenCode). | PARTIALLY IMPLEMENTED. Inbox cards exist (`KT/ui/Home.kt:204,228`). Approve/Deny and Start an agent: NOT IMPLEMENTED (AND:111, AND:113). |
| 4 | Mobile · Machines | Devices 5 and machines 3 with status. | IMPLEMENTED BUT UNVERIFIED (`KT/ui/Home.kt:289`; `WEB/app.routes.ts:42`). |
| 5 | Mobile · Settings | Account "Owner", server connection, My devices, sync, shared preferences, security, audit history, diagnostics, privacy, "About 0.8.0", Sign out. | Web: IMPLEMENTED BUT UNVERIFIED (sections `WEB/pages/settings.ts:19-29`). Android: PARTIALLY IMPLEMENTED (`KT/ui/Settings.kt:278`; no account, no Hub settings, "Forget this Hub" instead of sign out, AND:105, AND:114). |
| 6 | Mobile · Pair this phone | QR scan or code, 4x4 fingerprint "3F2A 91C0 7B4E D815", Pair. | IMPLEMENTED BUT UNVERIFIED (`KT/ui/Scan.kt:122`; `KT/ui/Screens.kt:83,135`; test `PairingFlowTest.kt`). |
| 7 | Mobile · Sign in | Hub address, username, password, passkey, "Pair with a code instead", "No account? Ask the Hub owner for an invitation." | NOT IMPLEMENTED in the Android app by owner decision: "A code or a QR code only. No password is typed into an app" (M10:714; AND:111-112). Phone browser uses the web sign-in (no passkey). Invitation: DESIGN ONLY. |

### 1.7 Admin & users (9 pages)

The scope note in the canvas source says these screens are design only because the Hub has one
owner (`design/uiux-v1/project/canvas.json:460-464`). The code agrees: "Not done: multiple users"
(ADR:39-40); invitations "design only and were not built" (M10:718-719).

| Page | Frame | What it shows | Status |
|---|---|---|---|
| 1 | Admin · Overview | Header "Hub 0.8.0"; People 5, Devices, Machines, Security; Needs attention (expired invitation, stale device, connectors enabled); recent activity by several people. | DESIGN ONLY. Parts exist elsewhere: devices and audit in web Settings (`WEB/pages/settings.ts:21,26`). |
| 2 | Admin · Users | Table of 5 people with roles Owner, Admin, Member, Viewer; machine access; a role table "What each role can do". | DESIGN ONLY. |
| 3 | Admin · Invite people | Dialog over Users: emails, role (Admin/Member/Viewer), machine access 2 of 4, "Desktops stay private unless their owner shares them", invite by link, expiry. | DESIGN ONLY. |
| 4 | Admin · User detail + access | One Admin's page: Suspend/Remove; per-machine grid Observe / Control / Files / Git / Start agents; devices, sessions, activity. | DESIGN ONLY. |
| 5 | Invitation · Accept | Invitation page: role Member, access, expiry 6 days, choose password or passkey. | DESIGN ONLY. |
| 6 | Admin · Devices | Device table: owner column (several people), type, version 0.8.0 / 0.7.2, key storage, remote access, Rotate key, Revoke; filter Online/Offline/Revoked. | PARTIALLY IMPLEMENTED. Owner's device list with revoke exists (`WEB/pages/settings.html:118-155`). Owner column and per-device Rotate key from the Hub: NOT CONFIRMED. |
| 7 | Admin · Audit log | Live log with actor, device, action (`device.approve`, `pairing.request`, `login.failed`, `files.write`, `backup.created`, `invite.send`, `terminal.take_control`, `device.revoke`), Export CSV, "Kept for 90 days", "Terminal text, passwords and keys are never written to the audit log." | PARTIALLY IMPLEMENTED. Audit history exists (`WEB/pages/settings.html:287`). No pruning found in `gateway/src` (grep for `DELETE FROM audit`, retention): "Kept for 90 days" NOT CONFIRMED and contradicted by System Map p.6/p.14 ("never deleted"). Export CSV: NOT CONFIRMED. `invite.send`: NOT IMPLEMENTED. |
| 8 | Admin · Security | Pairing window, owner password for pairing, fingerprint always on, connectors switch and endpoint, trusted proxy, allowed origins, session length, idle timeout, **Require passkey for admins**, failed sign-in limit, Cloudflare Access advice, danger zone (revoke all, sign out everyone). | PARTIALLY IMPLEMENTED. Security section exists (`WEB/pages/settings.html:245-275`). Passkey: NOT IMPLEMENTED. Other switches: NOT CONFIRMED one by one. |
| 9 | Admin · People (mobile) | Phone list of people with roles, Resend, pending device review, "Invitations expire after 7 days". | DESIGN ONLY. Note: p.5 says "expires in 6 days" and p.9 says 7 days; consistent only if a day has passed. |

## 2. OpTermix System Map (29 pages)

One long page cut into 29 PDF pages, so sections run across page breaks. Header (p.1): "OpTermix
0.12.0 · taken from the code · 2026-12-10". It says itself that Part 1 is AS-IS from the code and
Part 2 is a TO-BE design proposal that "is not yet built" (p.1, p.14).

Nature column: **AS-IS** = describes 0.12.0 as built (the author's reading of code and docs; spot
checks below). **TO-BE** = proposal, not built. **PLAN** = roadmap and the author's suggestions.

| Page | Sections and content (translated) | Nature |
|---|---|---|
| 1 | Title "What happens inside OpTermix"; legend (on disk / memory only / not stored); "Current architecture · AS-IS: the full picture": browser, phone/tablet, desktop (app, connector, herdr-core) → HTTPS → Hub `optermix-hub` (SQLite on disk, memory state, `hub.key`) → herdr-core on the Hub machine. | AS-IS |
| 2 | Three device kinds, three identities; desktop connections are off on the owner's Hub. "Stack": web Angular 22.3 / TypeScript 6 / xterm.js 6; Hub Rust axum 0.8, SQLite (rusqlite), Argon2, Ed25519 + P-256; protocol crate; desktop Rust GPUI 0.3 + libghostty + QuickJS; connector; Android Kotlin 2.5 + Compose, CameraX, ZXing, libghostty-vt (Android 10+, 64- and 32-bit ARM); herdr-core 0.1.22 (upstream, not in this repo); Rust 1.95, Zig 0.16, CI 13 jobs. | AS-IS |
| 3 | Deployment: Docker, CasaOS tile, Cloudflare Tunnel; "one SQLite file; no PostgreSQL, Redis or other service". "How a device joins": 9-step sequence browser/Hub/phone (pairing window, code + QR 10 min, key made in secure hardware, signed request, same 16-character fingerprint, Approve with password). Browser steps 1-3; phone steps need `REA_HUB_MOBILE=1` plus a switch. | AS-IS |
| 4 | Browser steps 4-5 (password re-asked for pairing, approve, revoke; valid 10 min); session 12 h / 2 h idle; 5 wrong passwords per address, 30 overall, per 10 min; password at least 12 characters. Phone steps 3-5 (Hub key pinned; small route list; revoke closes sockets; signature ±2 min, 20 requests/s burst 60, lapse after 60-90 days unused). Desktop steps 1-6 (`REA_HUB_CONNECTORS=1` plus switch, "off on your Hub"; Ed25519 key in OS store; outbound WebSocket). | AS-IS |
| 5 | Desktop key rotates every 30 days, expires 90; reconnect 1-60 s; kill switch 2 s. Pairing rules table (window 10 min, code 10 characters, 5 requests / 10 min per address and 10 / hour overall, fingerprint 16). "What happens when you type": app → Hub → herdr-core → shell; Hub only relays; about 1 MiB output in flight. | AS-IS |
| 6 | "Is what I type logged?" OpTermix: no (no log line in `ws.rs`, `attach_v2.rs`, `relay.rs`); terminal engine keeps scrollback, disk or memory NOT CONFIRMED by the author; shell writes `~/.bash_history` on the machine. "Stored traces": audit log records events (sign-in, pairing, control, terminal started, file changed with path, time, IP) and "these rows are never deleted"; Hub memory keeps title/folder/last program; `op_log` keeps paths 24 h; desktop keeps start command lines 30 days. | AS-IS |
| 7 | Phone line-mode text in screen state; agent "Needs you" words (200 characters) in memory and notification, not in the database. "What lives where" table: `gateway.db` contents, `hub.key`, Hub memory (4096 events up to 8 MiB), Hub machine home, browser, phone/tablet, desktop. | AS-IS |
| 8 | Backup (`backup.sh`: database + `hub.key`, not workspace files or home volume). "Nowhere": plain passwords, SSH private keys, provider logins, terminal text, typed characters, file contents. Sync: 9 topics; phones do not get devices or pairing. "Control: one driver per terminal" (Watching ↔ Controlling; lapse 30 s). | AS-IS |
| 9 | Control rules (phone opens watching; desktop takes back with one click; paired desktop needs `control` switch; typing never queued). "Needs you": agent OSC 7501 → herdr-core → Hub inbox (memory) → web, Android, desktop. Which agents report (test 2026-12-09): Claude Code yes, Antigravity sign-in, Codex nothing, Gemini CLI untested. "No Approve/Deny buttons in any app; release ships the adapter list empty." | AS-IS |
| 10 | "Who can do what": capability table Web / Desktop / Android (machines, spaces, terminal, control, keys, fit, copy/paste, start, tabs, files, Git, Needs you, notifications, add SSH machine, approve/revoke devices). | AS-IS |
| 11 | Table end (themes, offline, several Hubs, English only). "Current limits and how to fix them" ("why" from docs, "fix" is the author's idea, sized small/medium/large). Accounts: one owner, no invitations; phone can type after taking control. Connectivity: desktops not visible (CasaOS file ships `REA_HUB_CONNECTORS: "0"`). | AS-IS limits + PLAN fixes |
| 12 | Connectivity (Hub down, one Hub per app, desktop's own SSH machines not reachable). Android limits (no fit, no copy/paste/mouse, no start/tabs/files/Git, notification delay, no app lock, screenshots blocked on Android 10-12). | AS-IS limits + PLAN fixes |
| 13 | Web/desktop limits (no editor, Git commit off on Hub machine by owner decision 2026-11-28, no notifications, dark only, no remote terminals on desktop). Distribution (unsigned builds, APK sideload, no auto-update, Hub image built locally, no macOS/iOS). | AS-IS limits + PLAN fixes |
| 14 | Security/operations (manual backup; audit never deleted and holds IP addresses; shell history persists; phone lapse; TLS terminator can see the password). "Not tested" box. **Then Part 2**: "Target: many people, many machines, one Hub" ("not yet built"; five decisions are the owner's); heading "Target Architecture · TO-BE". | AS-IS (top), TO-BE (from the Part 2 heading) |
| 15 | TO-BE diagram: Members + roles **Owner · Admin · Operator · Viewer**, Organization; Hub adds members/roles/grants, machine enrollment, SSH vault; "Central database · SQLite · schema 4"; `hub.key` + `vault.key`; audit retention, automatic backup; enrolled server (agent + herdr-core); SSH-only target. Unchanged: terminal text not stored, typing not queued. **D1 Tenancy**: one organization first, `org_id` from day one. **D2 SSH vault**: encrypted on the Hub; keys born in the vault; importing an existing private key is "a new permission" the owner must ask for. **D3 Database** and **D4 per-person isolation** start. | TO-BE |
| 16 | **D3**: stay on SQLite; "matches your rule 'no PostgreSQL until needed'"; PostgreSQL only if more than one Hub process. **D4**: permission per machine; per-person OS user/container is large work. **D5**: human approves each enrollment by fingerprint (alternative: pre-approved token). "Existing vs required · gap analysis": several users (none), multi-tenant (none), central database (exists: SQLite schema 3, 15 tables), SSH vault (none). | TO-BE (gap rows state AS-IS facts) |
| 17 | Gap table: remote agent enrollment (partial: connector `pair`, `status`, `policy`, `forget`, `autostart`), device vs machine (partial), bidirectional sync (exists; event log in memory, 4096), authorization (partial), wireframes (exist: UI/UX v1 canvas), migration + rollback (exists: guide + drill with 23 checks), integration tests (exist: CI 13 jobs, 3 browsers, phone). "ER diagram" start: `orgs`, `memberships`, `users`, `sessions`. | TO-BE |
| 18 | ER diagram: `machines`, `grants`, `devices`, `audit`, `enrollments`, `vault_credentials`, `vault_bindings`, `pairing_*`; unchanged tables listed; "terminal text, typing, passwords in no table". "SSH credential vault · lifecycle": create → install → verify → active → rotate → retire. Step 1: Admin creates; Hub generates an Ed25519 pair, encrypts with `vault.key`. | TO-BE |
| 19 | Vault steps 2-6; warnings (Hub compromise exposes all targets; `vault.key` not in the database backup; losing it means re-creating every credential; password login storage not recommended). "Remote agent enrollment · sequence": the agent is the existing `optermix-connector` run as a headless service. | TO-BE |
| 20 | Enrollment steps 6-9 (fingerprint, Approve + grant, outbound only). "Device pairing vs machine enrollment" flow and table (member vs organization, key location, what it gives). | TO-BE |
| 21 | Table end (expiry, removal; device pairing exists, machine enrollment partial). "Bidirectional sync protocol": existing `rea-sync.v1`; target changes only org/grant filtering and a durable event log; truth table (layout: core, conflict shows "Layout changed elsewhere"). | TO-BE (describes AS-IS protocol) |
| 22 | Truth table end; target additions (grant filter per event, optional event log on disk; offline queue only preferences and seen mark; never terminal input, agent answer, commit, file write). "Multi-tenant authorization model": chain who → member → grant → device kind → machine switch → control lease; role table **Owner / Admin / Operator / Viewer** starts. | TO-BE |
| 23 | Role table end (Viewer: view only with grant; Operator: control, start, files, Git, vault use with grant; Admin: all but org delete and Hub settings, cannot change the Owner). Grant names reuse desktop switches (view, arrange, control, start, end, files, git, commit, agent_answer). "Wireframes": web Settings › Members (Owner, Admin, Operator, Viewer), Machines › Enroll a machine (agent "0.13"), Settings › SSH vault. Full design should go into the canvas. | TO-BE |
| 24 | Wireframes: desktop Settings › Ecosystem "Enrolled in Home lab" with permission switches; mobile Machines "Home lab · Operator", "View only · Your role cannot take control". "Migration plan · rollback": stage 0 (0.12.0, schema 3), 1 maintenance (auto backup, audit retention, shell-history setting, app lock), 2 users + org (schema 3 → 4, `REA_HUB_MEMBERS` off). | TO-BE |
| 25 | Stages 3 members/roles (`REA_HUB_MEMBERS=1`), 4 enrollment (`REA_HUB_ENROLL=1`), 5 vault (`REA_HUB_VAULT=1`), 6 many organizations (D1 alternative). Rules per stage; the one irreversible point is stage 2. "Integration testing · acceptance criteria" starts. | TO-BE |
| 26 | Acceptance criteria: members/roles, machine enrollment, SSH vault, sync, migration. | TO-BE |
| 27 | Acceptance: apps; "old must not break" (CI 13 pass, selftest, nothing typed stored). Rule: "done" only with fresh runs. "What to build next": planned **M11 OpTermix Wear**, **M12 iOS**, M13 customization, M14-15 launch; set aside: push, app lock, invitations/several users, phone files/Git, phone SSH. | TO-BE (top), PLAN |
| 28 | Author's ideas: small (Android fit + copy/paste; auto backup + audit retention + shell-history setting; app lock; Android update notice), medium (desktop connections on; Android start terminal/agent; browser notifications; Tamil in three apps; view-only pairing), large (one-tap Approve/Deny adapters; several users + invitations; desktop remote terminals). Recommendation. "Document errors to fix" starts: ADR-21 device unlock not in code. | PLAN; error list is AS-IS |
| 29 | Errors: phone 90-day lapse wording; audit holds more than "ids, kind, result, counts" (`docs/ECOSYSTEM-SECURITY.md`); `backup.sh` also copies `hub.key`; `terminal_ended` audited by connector, not Hub; README and roadmap say M09/M10 "in progress". Footer: sources 0.12.0 code + `docs/`; three items not confirmed (herdr-core scrollback on disk; Cloudflare Access in front of the tunnel; Android partial line on disk). | AS-IS |

Spot checks of AS-IS claims against the code (quick, not complete):

| Claim | Page | Code | Result |
|---|---|---|---|
| Schema 3, 15 tables | p.16 | `gateway/src/db.rs:25` (`SCHEMA_VERSION = 3`); 15 `CREATE TABLE` names in `gateway/src` (audit, devices, hub, machine_cores, machines, machine_sightings, mobile_devices, mobile_nonces, op_log, owner, pairing_requests, pairing_windows, prefs, sessions, workspace_cache) | Matches |
| Desktop and phone switches | p.3-4 | `gateway/src/main.rs:270-272` (`REA_HUB_CONNECTORS`, `REA_HUB_MOBILE`) | Matches |
| Phone lapses after 90 days unused | p.4, p.29 | `gateway/src/mobile.rs:276`, `:1100-1105` | Matches |
| Protocol names `rea-sync.v1`, `rea-connector.v1` | p.21 | `protocol/rea-protocol/src/lib.rs:52-54` | Matches |
| Single owner; multiple users not done | p.11, p.16 | ADR:39-40; table `owner` | Matches |
| No Approve/Deny in any app | p.9 | M08R:523; AND:111 | Matches |
| Audit rows never deleted | p.6, p.14 | No `DELETE FROM audit` or retention found in `gateway/src` (grep) | Consistent; NOT CONFIRMED beyond the grep |
| Android "device unlock" doc error | p.28 | ADR:348 (ADR-21) vs M10:519-521 ("Proposed, not built") | Confirms the System Map |

The remaining AS-IS lines (limits, numbers, timings) were not checked one by one: NOT CONFIRMED
beyond the author's own sourcing (p.29).

## 3. Conflicts and things to reconcile

"SM" = System Map. "Admin", "Web", "Mobile" and so on = the UI/UX v1 PDF of that name.

### 3.1 Role names

| Role | Where it appears | Meaning there |
|---|---|---|
| Owner | Code (single `owner` table; ADR-4, ADR:39-40). Windows p.4, Web p.4, Mobile p.5, Admin p.1-9. SM p.1, p.15, p.22-23. Prompt:1285 ("Organization Owner"). | One per Hub; everything. In the code it is the only account. |
| Admin | Admin p.2-4, p.9 (role table: invites people, approves devices, sets access). Web p.4 and Admin p.1-8 sidebar "Admin" section. SM p.15, p.22-23 (cannot change the Owner, no Hub settings). Prompt:1286 ("Administrator"). | Not in the code. |
| Member | Admin p.1-5, p.9 only ("works in the machines they are given"; invitation p.5 is for a Member). | Not in SM, not in the prompt baseline, not in code. |
| Operator | SM p.15, p.22-24 (control, start, files, Git, vault use with a grant; wireframe "Home lab · Operator"). Prompt:1287. | Closest UI/UX v1 equivalent is Member, but Member has no vault and the grant model differs. |
| Viewer | Admin p.2-3, p.9 ("observes; never types or approves"). SM p.15, p.22-24 ("View only · Your role cannot take control"). Prompt:1288. | Same idea in both. |
| Auditor, Restricted service identity | Prompt:1289-1290 only. | Not in any PDF. |

The prompt itself records this inconsistency (prompt:1277-1281). The SM uses "member" also as the
general word for a person in an organization (p.15, p.20), which collides with the UI role name.

### 3.2 Version strings drawn into frames

| String | Where | Note |
|---|---|---|
| "0.8.0" (app or Hub version) | Ecosystem p.1 (x2); Windows p.4 ("Hub 0.8.0", "OpTermix 0.8.0" x2); Linux p.2-3 ("OpTermix 0.8.0 for Linux", sidebar); Web p.1 (devices and machines), p.4; Mobile p.4 (x2), p.5 ("About 0.8.0"); Admin p.1 ("Hub 0.8.0"), p.6 (device table). | Current release is 0.12.0 (CL:3). |
| "0.7.2" | Admin p.6 (a revoked device). | No 0.7.x entry in CL (0.8.0 at CL:68 follows 0.6.0 at CL:76). |
| "herdr-core v0.1.22", "herdr-core 0.1.18" | Windows p.1-3, Linux p.1, Tablet p.1/p.3 (in sample terminal output); Web p.1 (SSH machine). | Upstream core version; SM p.2 also says 0.1.22. |
| "herdr-connector v0.8.0" | Web p.2 (sample build output). | Connector binary is now `optermix-connector` (`connector/src/autostart.rs:7`; `docs/MASTER-ROADMAP.md:56`). |
| "agent 0.13" | SM p.23 (enroll wireframe). | A future version; nothing released. |
| "OpTermix 0.12.0" | SM p.1, p.24 ("0 · now 0.12.0"). | Matches the release. |

### 3.3 Old names still visible

| Name | Where | Status in code |
|---|---|---|
| `herdr-connector.service` | Linux p.3 ("Start at login · systemd user service"). | Unit runs `optermix-connector` (`connector/src/autostart.rs:7`). Drawn name is stale. |
| `herdr-connector` (crate/binary) | Web p.2 (sample `cargo build -p herdr-connector`). | Renamed in M09 (`docs/MASTER-ROADMAP.md:56`). |
| `rea-sync.v1`, `rea-connector.v1` | Windows p.4, Web p.1, Linux p.3; SM p.21. | Still the protocol names (`protocol/rea-protocol/src/lib.rs:52-54`); M09 kept them on purpose (`docs/MASTER-ROADMAP.md:56`). |
| `REA_HUB_*`, `REA_GW_GIT_WRITE` | SM p.3-4, p.11, p.13, p.24-25 (also new proposed `REA_HUB_MEMBERS`, `REA_HUB_ENROLL`, `REA_HUB_VAULT`). | Kept on purpose in M09. The proposal adds new `REA_` names. |
| `/DATA/AppData/herdr-rea/...` | SM p.6, p.8 (Hub home and backup folder). | CasaOS app id kept (`docs/MASTER-ROADMAP.md:56`). |
| `herdr-core` | All PDFs. | Upstream program name; not an OpTermix brand leftover. |
| "Herdr REA" (former product name) | Not found in any PDF text layer. SM has no text layer; not seen in its pictures. | — |
| Space name "rea-m08" | Ecosystem p.3, Linux p.1, Web p.1-2, Tablet p.2-3. | Sample data. |

### 3.4 Features drawn but not built

| Feature | Drawn on | Code / docs |
|---|---|---|
| Approve / Deny (or Approve) for agent requests | Windows p.1, p.4-5; Linux p.1; Web p.1; Tablet p.1-2; Mobile p.3; canvas UX principle 1 (`canvas.json:408`) | NOT IMPLEMENTED: "Approve/Deny need a verified adapter, and the release ships none" (M08R:523); AND:111. SM p.9 agrees. |
| Several users, roles, user detail, suspend/remove | Admin p.1-4, p.9 | DESIGN ONLY (ADR:39-40; canvas scope note `canvas.json:460-464`). |
| Invitations (send, accept, resend, expiry) | Admin p.1-3, p.5, p.9; Web p.4 sidebar; Mobile p.7 ("Ask the Hub owner for an invitation") | DESIGN ONLY (M10:718-719). |
| Passkey sign-in; "Require passkey for admins" | Web p.3; Mobile p.7; Admin p.5, p.8 | NOT IMPLEMENTED (no passkey/WebAuthn code found). |
| Password sign-in in the phone app | Mobile p.7 | NOT IMPLEMENTED by decision: code or QR only (M10:714). |
| Revoke other devices from the desktop | Windows p.4 | NOT IMPLEMENTED: list is read-only (`ECO:1081`). |
| Audit "Kept for 90 days", Export CSV, `invite.send` events | Admin p.7 | Retention not found in code; SM says never deleted (p.6, p.14). |
| Start an agent from the phone | Mobile p.3 | NOT IMPLEMENTED (AND:113). |
| Per-person machine access grid (Observe/Control/Files/Git/Start agents) | Admin p.3-4 | DESIGN ONLY. SM p.22-23 proposes the same as grants. |
| Phone shown as browser/PWA | Ecosystem p.1, Mobile title (`canvas.json` "Mobile — Android & iOS (browser / PWA)") | Since 0.10.0 there is a native Android app; iOS not built (`docs/MASTER-ROADMAP.md:59`). |
| Members, Enroll a machine, SSH vault screens | SM p.23-24 | TO-BE proposal, NOT IMPLEMENTED. |

### 3.5 System Map TO-BE versus the milestone prompt

| Topic | System Map (TO-BE) | Milestone prompt | Note |
|---|---|---|---|
| Central database | D3: stay on SQLite, schema 3 → 4; PostgreSQL only for more than one Hub process; "matches your rule 'no PostgreSQL until needed'" (p.15-16). p.3: "no PostgreSQL, Redis". | "The new target central database is PostgreSQL. Use pgvector…"; SQLite kept for local device state and offline queues (prompt:243, 726-730; migration safety prompt:850-894). | Direct conflict. The prompt is the newer statement (prompt:85). A superseding decision is needed. |
| Terminal content | "Terminal text, typed input, passwords in no table; that does not change" (p.15, p.18, p.22, p.27); "is what I type logged? No" (p.6). Same promise in Linux p.2 and Admin p.7. | Structured command auditing (start/end, exit code, directory, actor) and terminal session recording of PTY input/output with playback, retention, encryption, consent (prompt:1013-1072). | Direct conflict with a promise drawn into the shipped welcome screen (`defaults/frame/welcome/main.js:22`). Recording would need an explicit, opt-in policy and a change to that text. |
| SSH keys in the vault | D2: keys are born in the vault; importing an existing private key is "a new permission" the owner must approve (p.15); lifecycle starts with "Create" (p.18). | "Existing SSH key import" and "New SSH key generation" both required (prompt:660-661); also jump hosts and short-lived certificates (prompt:667, :670). | Conflict on import; prompt is wider. |
| Tenancy | D1: one organization first, `org_id` from day one; many organizations as stage 6 alternative (p.15, p.25). | Multiple organizations, client accounts, projects, workspaces; shared and private machines; temporary grants (prompt:1266-1275). | SM has no client or project entity; "workspace" in the code means a space layout, not a tenant unit. |
| Roles | Owner, Admin, Operator, Viewer (p.15, p.22-23). | Organization Owner, Administrator, Operator, Viewer, Auditor, Restricted service identity (prompt:1285-1290). | See 3.1. |
| Authorization chain | who → member → grant → device kind → machine switch → control lease (p.22). | identity → membership → role → machine grant → device capability → machine-side policy → session control lease (prompt:1296). | Same shape; prompt adds role as a separate step. |
| Milestone numbers | "M11 OpTermix Wear", "M12 iOS", M13, M14-15 (p.27), taken from `docs/MASTER-ROADMAP.md:58-61`. | M11 is this audit; M12 = upstream runtime integration and rebranding (prompt:1777); Wear OS = M27 (prompt:1804). | Roadmap and SM numbering are out of date against the prompt. |

### 3.6 Other conflicts between the PDFs

| Topic | Conflict |
|---|---|
| Audit retention | Admin p.7 "Kept for 90 days" vs SM p.6, p.14 "never deleted". Code: no deletion found. |
| What audit holds | Admin p.7 shows client IP; SM p.29 says audit holds names, IPs, SSH host and key fingerprint, contrary to `docs/ECOSYSTEM-SECURITY.md:188` ("ids, kinds, results and counts only"). |
| Invitation expiry | Admin p.5 "expires in 6 days" vs p.9 "expire after 7 days" (consistent only if one day has passed); Admin p.3 leaves the value blank. |
| Desktop control language | UI frames say "Observing"; shipped desktop says "Watching · controlled by …" (CL:73). |
| Device count | Same sample state shows "5 paired" (Web p.1, Mobile p.4) and "All 6" with one revoked (Admin p.6): consistent, not a conflict. |

## 4. Unreadable or missing

- All 63 pages were present and opened. None was unreadable.
- The System Map has no text layer (`pdftotext` gives no text). Its content above is a
  translation from the page pictures; small text inside diagrams (p.1, p.3, p.5, p.15, p.18, p.21)
  was read at the rendered size and may hold details not listed here.
- Some rows are cut at page breaks (for example p.16/17 gap table, p.22/23 role table); they were
  read across the break.
- The canvas notes "UX principles" and "Scope note" are not on any PDF page
  (`design/uiux-v1/project/canvas.json:408`, `:464`).
- No PDF page has a printed frame title; titles come from `canvas.json`.
- The System Map's own unconfirmed items (p.29): whether herdr-core writes scrollback to disk,
  whether Cloudflare Access sits in front of the tunnel, whether Android writes a partly typed
  line to disk. All three remain NOT CONFIRMED here.
- Test outcomes for the named tests were not opened; no status here is "VERIFIED".
