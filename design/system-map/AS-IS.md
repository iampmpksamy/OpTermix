# OpTermix 0.12.0 as built (AS-IS)

Milestone 11, stage C. For an engineer who must change the system. Baseline: branch
`milestone/m11-architecture`, release v0.12.0 (commit `01311af7`, 2026-12-10). Written from the
stage A and B files and spot checks of the code; **nothing was built, run or tested for it**. Test
results named here are recorded ones, with their source. Paths are relative to the repository root.

Short forms. Code: `GW/` = `gateway/src/`, `CN/` = `connector/src/`, `PR/` =
`protocol/rea-protocol/src/`, `WEB/` = `web/src/app/`, `KT/` =
`android/app/src/main/kotlin/com/optermix/app/`, `SH/` = `deployment/self-host/`, `CASA` =
`deployment/casaos/docker-compose.yml`. Stage files (section numbers after "§"):
CA = [CODEBASE-AUDIT](../audit/CODEBASE-AUDIT.md), FEM = [FEATURE-EVIDENCE-MATRIX](../audit/FEATURE-EVIDENCE-MATRIX.md),
SGA = [SECURITY-GAP-ANALYSIS](../audit/SECURITY-GAP-ANALYSIS.md), TD = [TECHNICAL-DEBT](../audit/TECHNICAL-DEBT.md),
DT = [DOCUMENT-TRACEABILITY](../references/DOCUMENT-TRACEABILITY.md), HCC = [HERDR-CORE-COMPARISON](../upstream/HERDR-CORE-COMPARISON.md),
HDC = [HERDR-DESKTOP-COMPARISON](../upstream/HERDR-DESKTOP-COMPARISON.md), USR = [UPSTREAM-SECURITY-REVIEW](../upstream/UPSTREAM-SECURITY-REVIEW.md),
UCM = [UPSTREAM-COMPATIBILITY-MATRIX](../upstream/UPSTREAM-COMPATIBILITY-MATRIX.md), BC = [BACKWARD-COMPATIBILITY](../branding/BACKWARD-COMPATIBILITY.md),
EAC = [EXISTING-AGENT-CAPABILITY-AUDIT](../orchestration/EXISTING-AGENT-CAPABILITY-AUDIT.md), SD = [ARCHITECTURE-DECISIONS](../ARCHITECTURE-DECISIONS.md),
SM p.N = page N of `OpTermix System Map.pdf` (its AS-IS part is pages 1 to 14, DT §2).

The one-sentence model: **terminals live in `herdr-core` processes on the machine that owns them;
the Hub is an authenticated relay and registry; clients only draw byte streams** (CA §6, SD-6 "old rule").

## 1. Components and processes

| # | Component | Kind, language | Runs on | Started by | Network | Evidence |
|---|---|---|---|---|---|---|
| 1 | Desktop app `optermix` (crate and binary `herdr-app`, renamed at packaging) | process; Rust 2024, GPUI 0.3.14, libghostty-vt, QuickJS for built-in screens and mods | Windows, Linux desktop | the person; a second start raises the first window | listens on nothing but the Unix socket `<home>/herdr-app.sock` (`herdr-app do/ls/status`) | `Cargo.toml:12,23`; `src/main.rs:120,165`; `src/control.rs:1-17`; CA §2 rows 1-5 |
| 2 | Desktop core: `herdr-core`, session `herdr-rea` | external upstream binary | desktop | spawned on demand by `hc connect` | local sockets in `$XDG_RUNTIME_DIR/herdr-core/` (Linux) | `src/rea.rs:33-36,177-183`; `docs/ARCHITECTURE.md:124-125` |
| 3 | `optermix-connector` daemon | process; Rust, tokio, rustls | desktop | the desktop app at start when paired, Settings › Ecosystem, opt-in autostart | dials out `wss://<hub>/api/v2/connector`; listens on nothing | `src/rea.rs:198-207`; `CN/lib.rs:1-9`; `CN/link.rs:247-248`; `CN/autostart.rs:1-11` |
| 4 | `optermix-hub` | process (Docker `ENTRYPOINT`); Rust, axum 0.8.9, tokio, rusqlite 0.43 (bundled SQLite) | Hub container, Linux only | Docker | HTTP on `0.0.0.0:8787` inside the container; serves the web bundle too | `SH/Dockerfile:53,60,63`; `gateway/Cargo.toml:15,28`; `GW/main.rs:165-173` |
| 5 | Hub background tasks: core watcher, notice forwarder, lease ticker, link housekeeping | tokio tasks in #4 | Hub container | `main` | none | `GW/main.rs:281-285`; CA §3.1 |
| 6 | Hub core: `herdr-core`, session `herdr-rea-web` | external binary, child of the Hub's one `hc connect` | Hub container | #4 | none exposed | `GW/main.rs:255-258`; `GW/config.rs:158,167`; `SH/Dockerfile:37-39,56` |
| 7 | Web app | Angular 22.3, TypeScript 6, xterm.js 6, Angular service worker | browser | page load | same-origin HTTPS and WebSocket | `web/package.json:16,21-24,37`; `WEB/app.config.ts:10-13`; `web/ngsw-config.json:4-34` |
| 8 | Android app `com.optermix.app` (`MainActivity`; opt-in foreground `NeedsYouService`) | Kotlin 2.5, Compose; `libopt-vt.so` (libghostty-vt by JNI) | phone, tablet (arm64, armv7, Android 10+) | the person; `StartReceiver` after boot | HTTPS and WebSocket to one Hub | `android/app/src/main/AndroidManifest.xml:17-60`; `android/gradle/libs.versions.toml:3`; CA §6.3 |
| 9 | `rea-protocol` crate | library: wire types, limits, signed strings, `hc connect` client | linked into #3 and #4 | n/a | n/a | `PR/lib.rs:52-60`; CA §2 row 8 |
| 10 | `optermix-migrate` crate | library: one-time home move `herdr-rea` → `optermix` | linked into #1 and #3 | n/a | n/a | `src/rea.rs:72-82`; FEM §14 |
| 11 | HTTPS edge | Cloudflare Tunnel (owner), any reverse proxy, or the optional Caddy profile | Hub host, outside the repo except Caddy | the owner | terminates TLS, forwards plain HTTP to the Hub's published port | `CASA:17,51`; `SH/compose.yaml:74-89`; `GW/main.rs:252-254` |
| 12 | Remote cores: Hub-SSH machines, and a desktop's own SSH machines | `herdr-core` on the far machine | any SSH host | the near core, over the system OpenSSH client | SSH | `GW/endpoint.rs:3-5`; `docs/ARCHITECTURE.md:124-125`; FEM §4, §5 |
| 13 | Shells and agent programs | PTY children of a core | where their core runs | `herdr-core` | whatever they do | CA §3.1 (core internals NOT CONFIRMED) |

```mermaid
flowchart LR
  subgraph DEV["Devices"]
    BR["Browser: web app, xterm.js"]
    AND["Android app: libghostty-vt"]
    subgraph DESK["Desktop Windows or Linux"]
      APP["optermix desktop app"]
      CONN["optermix-connector"]
      DCORE["herdr-core session herdr-rea"]
    end
  end
  EDGE["HTTPS edge: tunnel or proxy"]
  subgraph HUB["Hub container"]
    GW["optermix-hub"]
    DB[("gateway.db SQLite schema 3")]
    KEY[("hub.key Ed25519 seed")]
    HCORE["herdr-core session herdr-rea-web"]
  end
  subgraph MACH["Machines reached over SSH"]
    HSSH["Hub-SSH machine: herdr-core"]
    DSSH["Desktop's own SSH machine: herdr-core"]
  end
  subgraph UP["Upstream"]
    REL["releases.herdr.dev: herdr-core 0.1.22"]
    HAPP["herdr-app 0.1.20 source"]
    GHO["Ghostty submodule"]
  end
  BR -->|"HTTPS REST, WSS rea-sync.v1, rea-terminal.v2"| EDGE
  AND -->|"HTTPS signed rea-mobile.v1, WSS rea-sync.v1, rea-terminal.v2"| EDGE
  CONN -->|"WSS rea-connector.v1, dials out"| EDGE
  EDGE -->|"plain HTTP to the published port"| GW
  GW --- DB
  GW --- KEY
  GW -->|"hc connect: JSON-RPC on stdio"| HCORE
  CONN -->|"hc connect, allow-listed calls"| DCORE
  APP -->|"hc connect"| DCORE
  APP -->|"connector CLI with json output"| CONN
  HCORE -->|"OpenSSH, on: alias"| HSSH
  DCORE -->|"OpenSSH"| DSSH
  REL -.->|"download, SHA-256 at image build"| HCORE
  REL -.->|"bundled in MSI, deb, tar.gz"| DCORE
  HAPP -.->|"three-way patch of files"| APP
  GHO -.->|"zig build libghostty-vt"| APP
  GHO -.->|"zig build libopt-vt.so"| AND
```

A related overview kept as a separate Mermaid source file: [system-map.mmd](system-map.mmd) (not identical to the diagram above; not rendered).

## 2. Where each part runs

| Part | Owner's deployment (CasaOS tile, file in the repo) | Self-hosted (`deployment/self-host`) | Evidence |
|---|---|---|---|
| Hub image | built on the Hub host as `optermix-hub:0.12.0-uid1000`, `pull_policy: never`; no registry | built by `install.sh` as `optermix-hub:<version>-uid<uid>` (default uid 10001); never over a tag it did not build | `CASA:22-23`; `SH/compose.yaml:30`; `SH/install.sh:6-14` |
| Published port | 8792 on one host address only | `127.0.0.1:8787` | `CASA:25-29`; `SH/compose.yaml:33` |
| HTTPS | Cloudflare Tunnel (`cloudflared` on the host) to the owner's public hostname | the owner's proxy, or the optional Caddy `https` profile on `:443` | `CASA:17,30`; `SH/compose.yaml:74-89` |
| Client address | trusted: the Hub network's gateway address only, header `cf-connecting-ip` | no proxy trusted; header name `x-forwarded-for` if one is configured | `CASA:57-58`; `SH/compose.yaml:53-54` |
| Data | binds `/DATA/AppData/herdr-rea/{data,home,workspace}` (legacy app id kept) | named volumes `data`, `home`, `workspace` of project `herdr-rea` | `CASA:64-70`; `SH/compose.yaml:59-62,91-95`; BC §10 |
| Core session | `herdr-rea-web` | `herdr-rea-web` | `CASA:40`; `SH/compose.yaml:41` |
| Switches | desktops `"0"`, phones `"1"`, Git writes `""`, cookie Secure `"1"` | desktops 0, phones 0, Git writes empty, cookie Secure 0 | `CASA:37,46,49,61`; `SH/compose.yaml:37,45,48,58` |
| Live state | upgraded to 0.12.0 with backup first, same Hub id and key: recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:894`. The live environment and owner toggles were not read: NOT CONFIRMED | n/a | SGA §5 |
| Desktop | same in both: Windows MSI or ZIP into `%LOCALAPPDATA%\Programs\OpTermix`; Linux deb into `/opt/optermix` or tar.gz; connector and `core/herdr-core` beside the app; home `~/.config/optermix` | same | `README.md:24,36`; `src/rea.rs:146-160`; CA §3.2 |
| Android | sideloaded APK, paired with one Hub | same | FEM §17; `KT/device/HubStore.kt:12,33-45` |
| Browser | any; the app is served by the Hub it talks to | same | `GW/main.rs:170-173` |

## 3. Identities and trust: who proves what to whom

| Identity | Where it lives | Proves | To whom, and how it is checked | Lifetime | Evidence |
|---|---|---|---|---|---|
| Owner password | the person; the Hub keeps an Argon2id hash in `owner` (exactly one row) | "I am the owner" | Hub: `Auth::login`; 12 characters minimum; 5 failures per address and 30 overall per 10 min (memory counters); asked again as step-up (10 min) for pairing, approval, revocation, switches | until changed; the only factor | `GW/db.rs:31`; `GW/auth.rs:23,26-28,53-59,224-259,302-328`; SGA §1.1 |
| Setup token | file `/data/setup-token` | the right to create the first owner | Hub, once; deleted after setup; logged only with `REA_GW_LOG_SETUP_TOKEN=1` | one use | `GW/auth.rs:135-167`; `GW/main.rs:242-250` |
| Browser session | cookie `__Host-rea_session` (or `rea_session` without Secure), HttpOnly, SameSite=Strict; the Hub stores SHA-256 of the token and the CSRF token | "this request comes from a signed-in browser" | Hub: session lookup; exact Origin and `x-csrf-token` on every change; sockets re-checked every 30 s | 12 h absolute, 120 min idle | `GW/api.rs:135-146,160-185`; `GW/config.rs:173-174,184-186`; `GW/auth.rs:245-255`; `GW/sync_ws.rs:92-103` |
| Desktop device key, Ed25519 | seed in Secret Service or Windows Credential Manager (keyring name `herdr-rea-connector`); a `device.key` file only by opt-in; the Hub holds the public key in `devices` | "this connector is the paired desktop" | Hub: signed pairing request, fingerprint tick and step-up by the owner; then `auth.proof` over the Hub's challenge on every connect, within 10 s | rotates every 30 days; credential 90 days | `CN/keystore/mod.rs:1-13`; `PR/auth.rs:24-49`; `GW/link.rs:1124-1140`; `PR/limits.rs:132-134`; BC §8 |
| Phone key, ECDSA P-256 | Android Keystore alias `optermix-hub-device-key`, hardware-backed, not exportable; software-only keys refused; the Hub holds the public key in `mobile_devices` | "this request comes from the paired phone" | Hub: `Authorization: Rea-Mobile` over the string `rea-mobile-req.v1`, hub, device, method, target, body SHA-256, time, nonce; ±120 s; each nonce once (stored); only 13 routes; Cookie or Origin refused | 90 days, renewed only by a use with under 60 days left, so it lapses 60 to 90 days after last use | `KT/device/DeviceKey.kt:19-23,63-64`; `PR/auth_mobile.rs:38-42`; `GW/mobile.rs:56-76,585-637`; TD G2 |
| Hub key, Ed25519 | `/data/hub.key` (32-byte seed, 0600); public key and fingerprint in `GET /api/v2/hub` | "I am the Hub you paired with" | connector: key pinned at pairing; the Hub signs `challenge` and `welcome` on every connect. Phone: key pinned in prefs `hub`; the Hub signs a fresh nonce at `POST /api/v2/mobile/hello` before any stream; a QR link carries the fingerprint `k` | no rotation function exists; travels in every backup | `GW/hubkey.rs:1-6`; `CN/link.rs:367-409`; `KT/core/HubClient.kt:81-92`; `KT/PairViewModel.kt:123-125`; FEM §1 |
| TLS certificate | the edge (row 11 of §1) | transport only | browser; connector with the OS trust store or a chosen CA, never skipped; phone with the default client, no certificate pinning | the edge's | `CN/tls.rs:1-4`; `KT/core/HubClient.kt:160-168`; SGA §1.2 |
| Core session (`HC_SESSION`) | a name that selects one `herdr-core` process: `herdr-rea` (desktop app and connector), `herdr-rea-web` (Hub) | nothing cryptographic. The client checks the core's hello (version, generation, methods); any process of the same OS user that reaches the session can drive it | n/a: "HC_SESSION is not an authorization boundary" | while the core runs | `PR/hc.rs:47-66`; `GW/core.rs:36-42`; `src/hc.rs:306-316`; `docs/WEB-THREAT-MODEL.md:37` |
| Local policy | `<home>/connector/policy.json` on each desktop; the Hub never writes it | what the Hub may make this desktop do | the connector checks every op and every input frame; a missing file denies everything | until changed locally | `CN/policy.rs:1-6,23-28`; `CN/link.rs:1149-1161` |

Accepted risks the trust model rests on (`docs/ECOSYSTEM-SECURITY.md`, cited in SGA §1): AR-1 the
TLS edge sees the password and cookie and can inject frames after a genuine handshake; AR-2
programs of the same OS user on a desktop can read its keystore and type past the lease; AR-3 a
compromised Hub can do what each desktop's policy allows (on Hub-owned machines there is no such
layer); AR-7 a local process on the Hub host can choose its reported client address.

```mermaid
flowchart LR
  subgraph PERSON["Person"]
    PW["owner password"]
  end
  subgraph CLIENTS["Client devices"]
    BR["Browser: cookie and CSRF token"]
    PH["Phone: P-256 key in Android Keystore, pinned Hub key"]
    CN["Desktop connector: Ed25519 key in OS keystore, pinned Hub key, policy.json"]
  end
  subgraph EDGE["TLS edge, AR-1: sees password and cookie"]
    TLS["tunnel or proxy"]
  end
  subgraph HUBZ["Hub container, one OS user"]
    GW["optermix-hub: hub.key, gateway.db"]
    HC["Hub core and its shells"]
  end
  subgraph DESKZ["Desktop, one OS user, AR-2"]
    DC["desktop core session herdr-rea and its shells"]
  end
  PW -->|"sign-in and step-up"| BR
  BR -->|"cookie, exact Origin, CSRF on changes"| TLS
  PH -->|"every request signed, time window, nonce once"| TLS
  CN -->|"auth.proof signed over Hub challenge"| TLS
  TLS --> GW
  GW -.->|"signs challenge and welcome"| CN
  GW -.->|"signs hello nonce"| PH
  GW -->|"stdio, no authentication"| HC
  CN -->|"allow-listed calls, local policy, lease"| DC
```

## 4. Data: what is stored where, and who is the authority

Authority = the copy that wins. Source of the authority column: `docs/ECOSYSTEM-ARCHITECTURE.md:131-140`
(that page calls the database "v2"; the code is schema 3, `GW/db.rs:25`).

| Entity | Where | Disk / memory / never | Authority (writer) | Evidence |
|---|---|---|---|---|
| Owner account | `owner` table: user name, Argon2id hash | disk | Hub | `GW/db.rs:31` |
| Browser sessions | `sessions`: token SHA-256, CSRF token in plain, times, user agent, address | disk | Hub | `GW/auth.rs:245-255`; CA §3.2 |
| Hub identity | `hub.key` file; `hub` row (id, name, public key, toggles) | disk | Hub | `GW/hubkey.rs:1-6`; `GW/db.rs:40-48` |
| Desktops and phones | `devices`, `mobile_devices`, `mobile_nonces`: names, versions, public keys, last address, used nonces | disk; private keys stay on the device | Hub (record), device (key) | `GW/db.rs:49-64,143-165` |
| Pairing | `pairing_windows`, `pairing_requests`: code as a hash, requester key and address | disk, 10 min life | Hub | `GW/db.rs:65-83`; `GW/pairing.rs:399-408` |
| Machine registry | `machines`, `machine_cores`, `machine_sightings`: names, route, OS, SSH alias, host-key fingerprint, `rev`, tombstones 30 days | disk | Hub, compare-and-set on `rev` | `GW/db.rs:84-114`; FEM §3 |
| Layout (spaces, tabs, panes) | core document `herdr-app` on the owning machine; Hub copy in `workspace_cache` for offline display | disk on the core (format NOT CONFIRMED); disk copy on the Hub | owning core | `docs/ECOSYSTEM-ARCHITECTURE.md:133`; `GW/db.rs:115-119` |
| Control leases | core document `rea.control`; Hub mirror | core; Hub memory | owning core | `docs/ECOSYSTEM-ARCHITECTURE.md:134`; `PR/lib.rs:64` |
| Terminals, processes, agent status, turn | owning core; Hub keeps "facts" (title, folder, program name, status message) | core (internals NOT CONFIRMED); Hub memory | owning core | `docs/ECOSYSTEM-ARCHITECTURE.md:135`; `PR/wire_connector.rs:627-647` |
| Seen and pinned marks | core labels `herdr.seen`, `herdr.pinned` | core | owning core | `docs/ECOSYSTEM-ARCHITECTURE.md:136` |
| Shared preferences | `prefs` table, `rev` per key; a paired desktop applies them to `settings.json` | disk | Hub | `GW/prefs.rs:1-25`; `docs/ECOSYSTEM-ARCHITECTURE.md:138` |
| Audit | Hub `audit` (never pruned; holds actor, machine, address); each desktop's `audit.jsonl` (3 × 5 MiB) | disk | each side for its own actions | `GW/db.rs:222-241`; `CN/audit.rs:1-9`; TD E1, E5, G3 |
| Op de-duplication | `op_log`, 24 h; a file change's stored answer holds the relative path | disk | Hub | `GW/workspace_ops.rs:112-121`; SGA threat 10 |
| Event ring | newest 4096 events or 8 MiB, new random epoch at each start | Hub memory | Hub | `GW/bus.rs:3-8,104`; `PR/limits.rs:194-195` |
| "Needs you" inbox | rebuilt from terminal facts; agent message cut to 200 characters | Hub memory only | derived from the cores | `GW/agents.rs:9-12`; EAC §3.2 |
| Failed sign-in counters | per address and overall | Hub memory | Hub | `GW/auth.rs:28-31`; TD D3 |
| Terminal output and typed input | in transit on Hub and connector (about 1 MiB of output in flight); screen in client memory (xterm.js 10,000 lines; the Android engine) | never stored by OpTermix; scrollback inside the core: disk or memory NOT CONFIRMED | owning core | `GW/attach_v2.rs:17-22`; `CN/streams.rs:11,27`; `WEB/ui/terminal-view.ts:116`; SD-2 |
| Shell history | `~/.bash_history` of each machine; for the Hub, the kept `home` volume | disk, not managed by OpTermix (no `HISTFILE` in product code) | the shell | `SH/compose.yaml:61`; TD G14 |
| Start command lines | desktop `data/rea-programs.json`, up to 30 days | disk | desktop | `src/rea_lost.rs:1-8,76-78` |
| View state | desktop `view.json`, `window.json`; browser `localStorage` `rea.view.v1`, `rea.tabs.v1`, `sessionStorage` `rea.client_id` | disk or browser storage; never synced | each device | `WEB/core/local-view.ts:1-7`; `WEB/core/ids.ts:33-35` |
| Connector state | `device.json`, `pairing.json`, `policy.json`, `status.json`, `registry.json`, `answered.json`, prefs files, `uploads.json`, `connector.log` | desktop disk, no secrets | desktop (policy); Hub (registry copy) | `CN/paths.rs:1-9,95-142` |
| Phone state | SharedPreferences `hub` (address, Hub id and public key, device name and id) and `notify`; no cloud backup or transfer | phone disk | phone | `KT/device/HubStore.kt:12,33-45`; `AndroidManifest.xml:19-21` |
| SSH keys for Hub-SSH machines | whatever the owner placed in the container's `home` volume, read by OpenSSH; not in the database, not in `backup.sh` | disk outside OpTermix's control | n/a | SGA threat 1; TD F3; FEM §5 (how keys arrive: NOT CONFIRMED) |
| Backups | `backup.sh`: `gateway.db` and `hub.key` together, optional workspace archive; not `home`; not encrypted | disk, by hand | owner | `SH/backup.sh:3-9`; TD F1-F3 |
| Never stored by OpTermix | plain passwords, provider logins, typed characters, terminal text, file contents on the Hub disk | never | — | `GW/db.rs:222-223`; `docs/SYNC-FEATURE-PARITY.md:251-268` ("not read", not blocked: TD G14) |

## 5. Protocols on the wire

All four `rea-*` names are constants in `PR/lib.rs:52-58` and announced by the public
`GET /api/v2/hub` (`PR/lib.rs:60`). Every `/api/v2` request first passes `mobile::guard`
(`GW/main.rs:168`). API answers carry `Cache-Control: no-store` (`GW/main.rs:152-154`).

| Protocol | Carrier | Who speaks it | Messages and rules | Evidence |
|---|---|---|---|---|
| `rea-sync.v1` | WebSocket `GET /api/v2/events` | browser (all topics); Android app (machines, terminals, inbox, workspaces); `NeedsYouService` (inbox only) | client `subscribe {since, topics}`; Hub snapshot, then `event` with cursor (epoch, seq); a cursor that left the ring gets `resync` and a new snapshot. Nine topics: `machines`, `devices`, `workspaces`, `terminals`, `leases`, `inbox`, `prefs`, `pairing`, `sync`; a phone never gets `devices` or `pairing`. Heartbeat 15 s; over 1 MiB behind means resync | `PR/wire_sync.rs:28-41`; `GW/sync_ws.rs:92-110,203-243`; `PR/limits.rs:194-197`; CA §4.2 |
| `rea-terminal.v2` | WebSocket `GET /api/v2/attach/{core_id}/{address}?cols&rows&mode=auto\|observe\|take&fit=keep\|reflow&resumed&client_id` | browser, Android app | Hub to client: `hello`, `control`, `size`, `exit`, `lost`, `error`, `pong`, binary output. Client to Hub: `take`, `release`, `resize`, `fit`, `ping`, binary input of 64 KiB or less. One controller per terminal; input of a non-controller is dropped; nothing is queued or replayed; up to 2000 lines of history on attach | `PR/wire_terminal.rs:164-185`; `GW/attach_v2.rs:1-22`; `PR/limits.rs:164,176,184` |
| `rea-terminal.v1` | WebSocket `GET /api/v1/attach/{*address}` (M07) | no client in `web/src` or `android/` | still mounted with the other v1 routes, some weaker than v2 (FEM §5 DEPRECATED row) | `GW/ws.rs:1,42,130-149`; CA §4.2 |
| `rea-connector.v1` | WebSocket `GET /api/v2/connector`; text JSON plus binary data frames with a stream id | connector (client), Hub (server) | handshake: Hub `auth.challenge`, connector `auth.proof`, Hub signed welcome; then allow-listed typed ops only (for example `workspace.get`, `workspace.edit`, `terminal.start`, `stream.open`, `files.*`, `git.*`, `agent.answer`) and projected, sanitized core events. Heartbeat 15 s, dead at 45 s; text 1 MiB, binary 64 KiB, 32 streams; reconnect 1 to 60 s | `PR/auth.rs:24-55`; `PR/wire_connector.rs:1509,1776`; `GW/link.rs:880-916`; `CN/link.rs:248,263-264`; `PR/limits.rs:41-53,89-91` |
| `rea-mobile.v1` | not a socket protocol: the signed-request scheme on HTTP requests and on the two socket upgrades | Android app | header `Authorization: Rea-Mobile v=1,device,ts,nonce,sig`; 20 requests/s, burst 60; 13 allowed routes (eight reads, the two sockets, mark seen, hello, reauth); the pairing and self-revoke routes carry their own signed bodies | `PR/auth_mobile.rs:38-42`; `GW/mobile.rs:56-76,674`; `KT/core/HubClient.kt:113-131`; `PR/limits.rs:151-152` |
| `hc connect` | framed JSON-RPC on the stdin and stdout of a child process | Hub and connector (`PR/hc.rs`); desktop app (its own copy in `src/hc.rs`) | calls such as `terminal.attach`, `doc.get`, `doc.set`, `events.subscribe`; DATA frames carry input bytes; the connector's calls never carry `on`, `env` or raw methods | `PR/hc.rs:243-290,409-431`; `CN/core_link.rs:1-9`; `src/hc.rs:416-424,612-618` |
| Desktop control socket | one JSON line each way on `<home>/herdr-app.sock` | `herdr-app do/ls/status/commands` | local only | `src/control.rs:1-17` |
| Connector CLI | process call with `--json` | desktop Settings › Ecosystem | `pair`, `status`, `policy`, `forget`, `ensure-running` | `CN/cli.rs:355-450`; `defaults/frame/settings/ecosystem.js:561-565` |

The REST surface: 26 route lines in `/api/v1` and 61 in `/api/v2` (CA §4.1). Version
negotiation exists only as the choice of subprotocol name; no current protocol has a second
version (BC §12).

## 6. The five call chains (condensed from CA §5)

**6.1 Owner sign-in.** Login form → `POST /api/v1/auth/login` (`WEB/core/api.ts:108-110`) →
handler checks Origin, client address, failure limit, size (`GW/api.rs:239-261`) → `Auth::login`
verifies Argon2id, makes a 32-byte token and a CSRF token, stores the token's digest, audits
`login` (`GW/auth.rs:224-259`) → cookie set, CSRF kept in page memory and sent as `x-csrf-token`
(`GW/api.rs:182-185`; `WEB/core/api.ts:73-74,164`) → every change passes `change_guard`
(`GW/api.rs:160-180`).

**6.2 Phone pairing by QR.** Owner opens a window under step-up; the Hub stores the code's hash
(`GW/api_v2.rs:413-427`; `GW/pairing.rs:399-408`) → the page draws
`optermix://pair?v=1&h=…&c=…&k=<hub key fingerprint>` (`WEB/core/pairing-link.ts:11-13`) → the
phone decodes it on the device and only fills the form (`KT/core/QrDecode.kt:21-26`;
`KT/PairViewModel.kt:92-97`) → on Pair it reads `GET /api/v2/hub` and stops if the key differs
from `k` (`KT/PairViewModel.kt:123-127`) → makes the Keystore key, posts a signed request
(`KT/PairViewModel.kt:128-136`; `GW/mobile.rs:806`) → owner ticks "matches" and approves under
step-up (`GW/pairing.rs:581`) → the phone polls every 3 s and accepts only an approval signed by
the pinned Hub key (`KT/PairViewModel.kt:162-186`). A phone becomes a `mobile_devices` row and no
machine (`GW/mobile.rs:231`).

**6.3 Opening a terminal and one key (browser).** See the sequence below; text in CA §5.3.

**6.4 A workspace edit from the web.** `WorkspaceStore.edit` posts `{op_id, issued_at, edits}` to
`/api/v2/machines/{id}/workspace/ops` (`WEB/core/workspace-store.ts:314-326`) → the Hub parses,
caps the edit count, de-duplicates `op_id` in `op_log` (`GW/workspace_ops.rs:347-376`) and
resolves the owner (`:381-385`) → Hub-owned: `edits::edit_with_retries` reads, edits and writes
the `herdr-app` document with its version (`PR/edits.rs:920-945`); desktop: `workspace.edit` over
the link, run by the connector under a layout lock (`GW/workspace_ops.rs:631-633`;
`CN/ops.rs:198-200`) → both sides audit → the core announces the change and the `workspaces`
topic reaches every client (`GW/corewatch.rs:853-855`; `CN/events.rs:8-9`). How the owning
desktop window applies it: NOT CONFIRMED (CA §5.4 step 8).

**6.5 "Needs you" to a phone notification.** The agent prints OSC 7501; the core records it
(`docs/AGENT-INTEGRATION.md:9-11`) → Hub-owned: the core watcher's subscription
(`GW/corewatch.rs:731,842-861`); desktop: the connector projects and sanitizes the event and the
Hub applies it (`CN/link.rs:1438`; `GW/link.rs:1945-1948`) → `publish_terminal` derives the inbox
item, sanitized, and puts it on the `inbox` topic (`GW/corewatch.rs:549-565`;
`PR/wire_sync.rs:346-371`) → `NeedsYouService` makes the Hub prove its key, subscribes to `inbox`
only, and `NoticeBook.plan` posts one private notification per terminal with a public text "An
agent needs you" (`KT/notify/NeedsYouService.kt:90-117`; `KT/notify/Notifier.kt:109-125`). No push
service: a sleeping phone may get it late (`docs/ARCHITECTURE-DECISIONS.md:397-400`). The desktop
app's own toast and sound come from its own core, not from the Hub (EAC §3.1 hop 11).

```mermaid
sequenceDiagram
  autonumber
  actor P as Person
  participant X as TerminalView xterm.js
  participant S as TerminalSocket
  participant H as optermix-hub attach_v2
  participant C as hc connect child of the Hub
  participant L as connector link
  participant K as herdr-core PTY and shell
  X->>S: new TerminalSocket (terminal-view.ts:130)
  S->>H: WSS GET /api/v2/attach/CORE_ID/ADDRESS, subprotocol rea-terminal.v2
  H->>H: Origin, session, address form, socket limit, upgrade (attach_v2.rs:85-109)
  alt terminal on a Hub-owned core
    H->>C: core.attach sends terminal.attach (hc.rs:409-414)
    C-->>H: channel number
  else terminal on a paired desktop
    H->>L: relay.rs opens a stream on rea-connector.v1
    L->>K: the connector attaches on its own hc connect
  end
  H-->>S: hello, then binary output (attach_v2.rs:237,265)
  S-->>X: bytes drawn by xterm.js
  P->>X: one key
  X->>S: onData, send, socket.input (terminal-view.ts:180,263)
  alt socket not open or this client only observes
    S->>S: dropped and counted, never queued (terminal-socket.ts:213-225)
  else open and in control
    S->>H: binary message, 64 KiB or less
    alt Hub-owned core
      H->>H: lease holder and size check (attach_v2.rs:290-296)
      H->>C: core.input, a DATA frame on the child's stdin (hc.rs:427-431)
      C->>K: written to the PTY (inside the core, NOT CONFIRMED)
    else paired desktop
      H->>L: Link input budget, one binary frame (link.rs:659-669)
      L->>L: remote_access and control policy, current lease (connector link.rs:1149-1161)
      L->>K: core.input on the connector's core
    end
  end
  K-->>X: echo and output return as binary messages
```

Other clients on the same route: Android opens with `mode=observe&fit=keep` and types only while it
holds control (`KT/HomeViewModel.kt:272,285,402-409`). The desktop app types into its local core
directly, without the Hub (`src/terminal.rs:330-336`; `src/hc.rs:616`).

## 7. Switches that are off by default

| Switch | Default (self-host file / owner's CasaOS file) | While off | Evidence |
|---|---|---|---|
| `REA_HUB_CONNECTORS` and the owner toggle "Allow desktop connections" (step-up) | `0` / `"0"` | connector socket, desktop pairing and self-revoke answer 404; so no desktop machine, relayed desktop terminal, desktop Files upload or download, desktop preference sync or SSH sighting import | `GW/config.rs:44-46`; `SH/compose.yaml:42-45`; `CASA:46`; FEM "Counts" note |
| `REA_HUB_MOBILE` and the owner toggle "Allow phones and tablets" | `0` / `"1"` | mobile pairing routes 404; signed requests `403 mobile_disabled` | `GW/config.rs:47-49`; `SH/compose.yaml:48`; `CASA:49` |
| Desktop capabilities written at pairing | `view` and `layout_edit` on; `control`, `start`, `end`, `files`, `git`, `git_write`, `agent_answer` off | the Hub cannot type into, start or end that desktop's terminals, or reach its Files and Git | `PR/wire_connector.rs:259-264` |
| `remote_access` (desktop kill switch) | on after pairing; a missing or broken `policy.json` means off | the link closes within 2 s | `CN/policy.rs:5-6,23-28`; `PR/limits.rs:107` |
| `REA_GW_GIT_WRITE` | empty / `""` | stage, unstage, commit, new worktree on Hub-owned and Hub-SSH machines | `SH/compose.yaml:55-58`; `CASA:61`; `GW/config.rs:90-118` |
| Cargo feature `test-adapters` | off in release builds | Approve and Deny for every real agent (the adapter registry is empty) | `CN/answers.rs:80-85` |
| `HERDR_RELEASES_URL` (run time), `HERDR_APP_RELEASE` (build time) | unset | the inherited desktop self-updater and the hourly core check | `src/update.rs:120-132`; `scripts/build-linux.sh:19` |
| `REA_GW_COOKIE_SECURE` | `0` / `"1"` | the `Secure` attribute and the `__Host-` cookie name | `SH/compose.yaml:37`; `CASA:37`; `GW/config.rs:184-186` |
| `REA_GW_TRUSTED_PROXIES` | empty / one address | any client address from a proxy header | `SH/compose.yaml:53`; `GW/proxy.rs:89-151` |
| `REA_GW_LOG_SETUP_TOKEN` | `0` / `"0"` | printing the setup token | `SH/compose.yaml:40`; `GW/main.rs:245-247` |
| Compose profile `https` | not started | Caddy on `:443` | `SH/compose.yaml:74-89` |
| Android notifications | off | `NeedsYouService` | `KT/notify/Notifier.kt:55` |
| Connector autostart; file key store | opt-in | starting at login; a `device.key` file | `CN/autostart.rs:1-11`; `CN/keystore/mod.rs:1-13` |

## 8. The upstream dependency and how it is obtained

`herdr-core` (`hc`) is upstream's terminal runtime, public at `herdrdev/herdr-core` (Apache-2.0),
released only on `releases.herdr.dev`; latest stable is 0.1.23 (2026-12-01), OpTermix pins 0.1.22
(HCC §1-2). Its origin is never checked by signature on any path (USR §1).

| Path | Version | Checked by OpTermix | Evidence |
|---|---|---|---|
| Hub image, stage `core` | 0.1.22 | archive and binary SHA-256 | `SH/Dockerfile:24-29,37-39` |
| CI jobs (Linux, Windows) | 0.1.22 | archive and binary SHA-256 (Windows: zip, and the exe in two jobs) | `.github/workflows/ci.yml:107-115,319-325,527-536`; USR §1 |
| Windows MSI and ZIP | 0.1.22 | zip SHA-256 only | `.github/workflows/release-windows.yml:44-50`; `packaging/windows/build-msi.ps1:19-20` |
| Linux deb and tar.gz | 0.1.22 | binary SHA-256 and `--version` | `scripts/package-linux.py:143-160` |
| Desktop at start | first found of: `core` in settings, bundled `core/`, `PATH`, usual folders, login shell `PATH`; any version from 0.1.11 | none | `src/core_bin.rs:141-158`; `src/hc.rs:291-294`; `distribution/core-version` |
| Desktop "install it for me" (and the same inside WSL) | latest | none by OpTermix (`curl … \| sh`, `irm … \| iex`) | `src/core_bin.rs:239-258`; `src/wsl.rs:526-545` |
| Desktop "Update herdr-core" | latest of generation 1 (`hc update`) | none by OpTermix | `src/core_bin.rs:272-300` |
| Connector | `--hc`, else bundled `core/hc` (not version-checked), else a `PATH` `hc` of 0.1.22 or later | version only | `CN/core_link.rs:452-473` |
| Hub at connect | refuses a core older than 0.1.22, a missing method, or a session other than `herdr-rea-web` | version, methods, session | `GW/core.rs:36-42`; `PR/wire_connector.rs:576` |
| Android, web | no core; they reach terminals only through the Hub | n/a | UCM intro |

Other upstream code: the desktop is herdr-app 0.1.20 (`4db83ff8`) imported as files, changes
marked `HERDR REA`, synced by a three-way patch (HDC §1); the terminal engines of desktop and
Android build from the `vendor/ghostty` submodule at `291fd050` (a commit after v1.3.1, not a
release) (CA §6.2-6.3). Compatibility of every client with core 0.1.22 is recorded; 0.1.23 is
UNTESTED everywhere (UCM §1).

## 9. What is not built

The full list with status labels is the feature matrix: FEM sections 1-18 and "Required by the
vision, not present" (126 rows: 49 IMPLEMENTED AND VERIFIED, 6 IMPLEMENTED BUT UNVERIFIED, 8
PARTIALLY IMPLEMENTED, 5 DESIGN ONLY, 43 NOT IMPLEMENTED, 14 DISABLED BY CONFIGURATION, 1
DEPRECATED; FEM "Counts"). The gaps an engineer meets first:

- One owner only (`GW/db.rs:31`, `CHECK (id = 1)`); no users, roles, invitations, organizations or
  tenant isolation; no MFA or passkey (FEM §1, vision table; SGA threats 1, 4).
- No PostgreSQL; SQLite schema 3 is the only store, and the event log is memory only (FEM vision
  table; TD D1; SD-1).
- No SSH credential vault, no headless agent enrollment, no connector relay to a desktop's own SSH
  machines (FEM §4-5, vision table).
- No activity store, command auditing, session recording, orchestrator, durable approvals,
  knowledge search or MCP (FEM vision table; EAC §6.2).
- Approve and Deny ship nowhere (adapter registry empty, §7); Android has no app lock, no files, no
  Git, no terminal start, no fit (FEM §1, §6-9; TD G1).
- No macOS, iOS or Wear OS client; no push notifications; no published Hub image; no signed
  Windows or Linux packages (FEM §17, vision table; SGA §4).
- Documented routes that do not exist: `/api/v2/audit`, `/export`, `/diagnostics`, `/sync/now`,
  `/sync/repair` (TD G10).

## 10. Corrections to the System Map, AS-IS part (pages 1 to 14)

The PDF is a sound explainer and most of its AS-IS claims were spot-checked as matching (DT §2).
These points are wrong, incomplete or dated against the code:

| SM page | The PDF says | The code says | Evidence |
|---|---|---|---|
| p.1 | Hub disk holds owner, sessions, devices with public keys, preferences, audit | 15 tables, also machines, machine cores, sightings, workspace cache, op log, pairing windows and requests, phone devices and nonces (p.7 lists most of them) | `GW/db.rs`; CA §3.2 |
| p.1, p.5 | Typing goes app → Hub → herdr-core → shell | For a desktop's terminal there is a connector hop on `rea-connector.v1` with its own policy and lease checks; the desktop app types into its local core without the Hub | CA §5.3 step 9b; `src/terminal.rs:330-336` |
| p.1 | Only the Hub's own machine is drawn below the Hub | The Hub core also reaches Hub-SSH machines through OpenSSH (`on: <alias>`) | `GW/endpoint.rs:3-5`; FEM §4 |
| p.9 | The desktop Agents panel (sound and toast) is fed from the Hub inbox | The desktop uses its own core's events, for terminals of that window only | EAC §3.1 hop 11; `src/window.rs:2755,2780` |
| p.4 | Sign-out cancels the session at once | The row is revoked at once; open sockets of that session close at the next 30 s check | `GW/ws.rs:84-99`; SGA §1.1 |
| p.2 | Terminals run on herdr-core 0.1.22; its source is not in this repo | True for packaged paths; but the desktop accepts any core from 0.1.11 on disk and can install the latest unchecked. The source is public upstream (Apache-2.0) | §8; HCC §2 |
| p.8 | SSH private keys are stored nowhere | OpTermix stores none; for Hub-SSH machines OpenSSH reads whatever keys sit in the container's `home` volume, which `backup.sh` does not copy | SGA threat 1; TD F3 |
| p.2, p.11 | Desktop connections are off on the owner's Hub | The repo's CasaOS file has `"0"`; the live Hub was not read | `CASA:46`; SGA §5 (live: NOT CONFIRMED) |
| p.13 | Code signing planned for M14-15; iOS in M12 | The roadmap now runs to M30 (signing M30, iOS in M25, Wear OS M27) | SD-8 |

## 11. NOT CONFIRMED

- Inside `herdr-core` (external binary): how input reaches the PTY, whether scrollback reaches
  disk, the state format, and who may open a session's sockets.
- The live Hub's environment, owner toggles, and whether Cloudflare Access sits in front of the
  tunnel (not read, by rule).
- How the owning desktop window applies a layout edit made elsewhere (CA §5.4).
- How SSH keys reach the Hub container for Hub-SSH machines (FEM §5).
- Whether Android writes a half-typed "Line" input to disk (SGA §5).
- What upstream's installer and `hc update` verify, and whether upstream artifacts are signed
  (USR; CA §11).
- Whether any client outside the repository still uses `rea-terminal.v1`.
- The Mermaid diagrams here are rendered in the System Map v2 PDF (final validation 2026-12-11,
  pinned Mermaid 12.4.1, `build/README.md`); `system-map.mmd` is a separate source file, not rendered.
