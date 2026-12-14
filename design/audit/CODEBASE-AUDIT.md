# OpTermix codebase audit (Milestone 11)

Written 2026-12-10 from a read-only pass over the repository. Nothing was built, run or tested
for this document: every test result below is a recorded one, cited with its date and source.
Paths are relative to the repository root. `path:line` points at the tracked file at the commit
named in section 1. `vendor/` was not audited, except the Ghostty submodule pointer.

Sections: 1 baseline, 2 inventory, 3 what runs where, 4 interfaces, 5 call chains, 6 terminal
integration, 7 build and release, 8 tests, 9 admitted gaps, 10 docs against code, 11 NOT CONFIRMED.

## 1. Baseline

| Item | Value | Evidence |
|---|---|---|
| Branch | `milestone/m11-architecture` | `git branch --show-current` |
| Commit | `01311af7da1d84540a4eee4acd0bf3708b8e5ea9` (2026-12-10) | `git log -1` |
| Latest tag | `v0.12.0` on `4183ca9c` | `git describe --tags --abbrev=0`, `git rev-list -n1 v0.12.0` |
| HEAD against the tag | 2 commits later, 4 files, all under `docs/` | `git diff --stat v0.12.0..HEAD` |
| Released version | 0.12.0, dated 2026-12-10 | `CHANGELOG.md:3` |
| What 0.12.0 changed | Android 10 and 32-bit ARM phones; a web page-scroll fix; an Android "Take control" fix | `CHANGELOG.md:5-16` |
| Version in manifests | 0.12.0 in the five Rust workspaces, the web app and Android (`versionCode` 1200) | `Cargo.toml:13`, `gateway/Cargo.toml:3`, `connector/Cargo.toml:3`, `protocol/rea-protocol/Cargo.toml:3`, `crates/optermix-migrate/Cargo.toml:3`, `web/package.json:3`, `android/app/build.gradle.kts:34-35` |
| Last recorded CI result | "13 of 13 green on `4d3c997c`"; tag `v0.12.0` is on `4183ca9c`, "whose tree is the tested one" | recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:886-887` |
| Last recorded upgrade drill | 0.11.0 to 0.12.0 and back: 23 pass, 0 fail | recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:893` |
| Release files | GitHub release `v0.12.0` with ten files (APK, MSI, ZIP, deb, tar.gz, manifests, checksums) | recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:888-891` |

The CI job count matches the workflow: `.github/workflows/ci.yml` defines 13 jobs (`changes`,
`desktop-linux`, `desktop-windows`, `name-check`, `web-gateway`, `self-host-image`,
`connector-linux`, `connector-windows`, `secrets-and-files`, `dependencies`, `upgrade-windows`,
`upgrade-linux`, `android`; `ci.yml:31,85,190,289,304,360,391,481,600,625,673,762,887`).

### 1.1 Earlier findings named in the owner's prompt (section 7), checked again

| Earlier finding | Now | Evidence |
|---|---|---|
| Root `Cargo.toml` still declares `herdr-app` | CONFIRMED. The crate and its binary are `herdr-app`; packaging renames the file to `optermix` | `Cargo.toml:12`, `packaging/windows/build-msi.ps1:22,30,52`, `scripts/package-linux.py:31` |
| Product version 0.12.0 | CONFIRMED | row "Version in manifests" above |
| CI fetches Herdr Core 0.1.22 | CONFIRMED, in seven steps, each with a SHA-256 check | `ci.yml:107-115,319-325,437-444,527-536,712-717,808-814`, `release-windows.yml:44-50` |
| Hub docs say minimum core 0.1.22 | CONFIRMED in docs and in code | `docs/HUB-ARCHITECTURE.md:46`, `protocol/rea-protocol/src/wire_connector.rs:576`, `gateway/src/core.rs:38` |
| Gateway uses SQLite through rusqlite | CONFIRMED (`rusqlite` 0.43.0, bundled SQLite) | `gateway/Cargo.toml:28`, `gateway/src/db.rs:21,25-27` |
| Legacy `HC_SESSION=herdr-rea` | CONFIRMED and deliberate: desktop session `herdr-rea`, Hub session `herdr-rea-web` | `src/rea.rs:33-36,177-183`, `gateway/src/config.rs:158`, `deployment/self-host/compose.yaml:41` |

Other old names kept on purpose: keyring attribute `herdr-rea-connector`
(`connector/src/keystore/mod.rs:7-10`), cookie `rea_session`, environment prefixes `REA_GW_*`,
`REA_HUB_*`, `HERDR_APP_HOME` (`gateway/src/config.rs:147-177`, `src/mods.rs:64-73`), wire names
`rea-*.v*` (`protocol/rea-protocol/src/lib.rs:52-58`), CasaOS data folder (`deployment/casaos/docker-compose.yml:64-70`).

## 2. Inventory

Lines were counted over tracked files only, with this command (one pathspec set per row):

```
git ls-files -z -- <pathspecs> | xargs -0 cat | wc -l
```

Blank lines and comments are included. `git ls-files | wc -l` gives 3,033 tracked files.

| # | Part | Path | Language | Files / lines | Entry point | Produces | Started by |
|---|---|---|---|---|---|---|---|
| 1 | Desktop app | `src/`, `build.rs` | Rust 2024, GPUI | 55 `.rs` / 48,243; `build.rs` 60 | `src/main.rs:120` | binary `herdr-app`, shipped as `optermix` / `optermix.exe` | the person; a second start raises the first window (`src/main.rs:165`) |
| 2 | Mod runtime | `crates/herdr-shell` (with `rquickjs-compat`) | Rust, QuickJS | 103 `.rs` / 84,582 | lib `herdr_shell` (`crates/herdr-shell/Cargo.toml:10-12`) | linked into the desktop app | desktop app (`src/main.rs:156,231,243`) |
| 3 | Ghostty bindings | `crates/ghostty-sys` | Rust build script, Zig | 3 / 110 | `crates/ghostty-sys/build.rs:20` | static `libghostty-vt` and generated bindings | Cargo build of the desktop app |
| 4 | Built-in screens | `defaults/frame/` | JavaScript | 8 `.js` / 4,173 | each folder's `main.js` | embedded in the binary (`build.rs:40`), copied to the home (`src/mods.rs:116`) | QuickJS inside the desktop app |
| 5 | Default mods | `defaults/mods/` | JavaScript | 48 `.js` / 10,154 | each mod's `main.js` | embedded (`build.rs:38`), installed to `<home>/mods` (`src/mods.rs:121`) | QuickJS inside the desktop app |
| 6 | Hub | `gateway/src` | Rust, axum, tokio, rusqlite | 30 `.rs` / 25,840 | `gateway/src/main.rs:192` | binary `optermix-hub`; image `optermix-hub:<version>-uid<uid>` | Docker `ENTRYPOINT` (`deployment/self-host/Dockerfile:63`) |
| 7 | Connector | `connector/src` | Rust, tokio, rustls | 35 `.rs` / 19,395 | `connector/src/main.rs:3` to `cli::main` | binary `optermix-connector(.exe)`, lib `optermix_connector` | desktop app at start (`src/rea.rs:200-207`), Settings › Ecosystem (`defaults/frame/settings/ecosystem.js:561`), opt-in autostart (`connector/src/autostart.rs:1-11`) |
| 8 | Shared protocol | `protocol/rea-protocol/src` | Rust | 18 `.rs` / 12,241; 103 fixture files | lib; features `crypto`, `mobile`, `hc` (`protocol/rea-protocol/Cargo.toml:13-21`) | linked into Hub and connector | n/a |
| 9 | Home migration | `crates/optermix-migrate` | Rust, std only | 2 `.rs` / 1,665 | lib | linked into desktop and connector | `src/rea.rs:72-82`, `connector/src/paths.rs:3-5` |
| 10 | Web app | `web/src` | TypeScript, Angular | 69 `.ts` / 10,543 (20 spec files / 2,004 of them); HTML and CSS 1,406 | `web/src/main.ts` | static bundle `web/dist/web/browser` with a service worker | served by the Hub (`gateway/src/main.rs:170-173`) |
| 11 | Android app | `android/app/src/main` | Kotlin, Compose | 26 `.kt` / 4,246 | `MainActivity` (`android/app/src/main/AndroidManifest.xml:26-35`) | `OpTermix-<version>.apk`, id `com.optermix.app` | the person; `StartReceiver` after boot (`AndroidManifest.xml:53-60`) |
| 12 | Android terminal engine | `android/native` | C, Zig, shell | 4 / 287 | `android/native/build-vt.sh` | `libopt-vt.so` for `arm64-v8a` and `armeabi-v7a` | Gradle task `buildVt` (`android/app/build.gradle.kts:10-18,81`); loaded by `android/app/src/main/kotlin/com/optermix/vt/Native.kt:6` |
| 13 | Terminal runtime | not in this repository | external binary | n/a | `herdr-core` / `hc` | fetched release 0.1.22 (section 6.4) | `hc connect`, run by the desktop, the Hub and the connector |
| 14 | Mod API types | `api/` | TypeScript declarations | 4 / 45,902 | n/a | API baseline checked by `tests/api_lock.rs` | n/a |
| 15 | Scripts | `scripts/` | shell 33, mjs 22, ts 21, py 15, ps1 10 files | 124 / 26,321 | n/a | build, package, test and drill tools | people and CI |
| 16 | Packaging | `packaging/` | WiX, PowerShell, HTML | 3 / 349 | `packaging/windows/build-msi.ps1` | `OpTermix-<v>-x64.msi`, `.zip` | `release-windows.yml:61-66` |
| 17 | Deployment | `deployment/` | Dockerfile, Compose, shell | 13 / 854 | `deployment/self-host/install.sh` | Hub image and container; CasaOS app file | the owner |
| 18 | Upstream installers | `distribution/` | shell, PowerShell | 8 / 1,303 | n/a | they install the official Herdr app, not OpTermix (`distribution/install.sh:2-4`) | not called by CI or packaging |
| 19 | CI | `.github/` | YAML | 6 / 1,131 | `ci.yml`, `release-windows.yml` | section 7 | GitHub |
| 20 | Vendored crates | `vendor/` | Rust | 695 tracked files | n/a | patched GPUI crates, QuickJS JIT runtime, XIM crates; `vendor/ghostty` is a submodule | Cargo `[patch]` (`Cargo.toml:82-102`) |
| 21 | Tests | `tests/`, `gateway/tests`, `connector/tests`, `web/e2e`, `android/app/src/{test,androidTest}` | mixed | section 8 | n/a | n/a | n/a |
| 22 | Docs | `docs/` | Markdown, evidence files | 846 files; 131 `.md` / 18,620 | n/a | n/a | n/a |

Five Rust workspaces exist, each with its own lock file: root (`Cargo.lock`), `gateway/`,
`connector/`, `protocol/rea-protocol/`, `crates/optermix-migrate/`
(`git ls-files '*Cargo.lock'`; `gateway/Cargo.toml:9-10`, `connector/Cargo.toml:10-11`).

## 3. What runs where

### 3.1 Processes at run time

| Process | Where | Started by | Network | Evidence |
|---|---|---|---|---|
| `optermix` (crate `herdr-app`) window | desktop | the person | no listening port; local Unix socket `<home>/herdr-app.sock` for `herdr-app do/ls/status` | `src/control.rs:1-17` |
| `herdr-core` server, session `herdr-rea` | desktop | started on demand by `hc connect` | local sockets only | `src/hc.rs:416-424`, `src/rea.rs:36,177-183`; socket and state paths from `docs/ARCHITECTURE.md:124-126` |
| `optermix-connector` daemon | desktop | see inventory row 7 | dials out to `wss://<hub>/api/v2/connector`; listens on nothing | `connector/src/lib.rs:3-8`, `connector/src/link.rs:248` |
| `optermix-hub` | Hub container | Docker | HTTP on `0.0.0.0:8787` inside the container, published on `127.0.0.1` only | `deployment/self-host/Dockerfile:53,60-63`, `deployment/self-host/compose.yaml:32-33` |
| Hub background tasks: core watcher, notice forwarder, lease expiry ticker, link housekeeping | inside `optermix-hub` | `main` | n/a | `gateway/src/main.rs:281-285`, `gateway/src/corewatch.rs:675`, `gateway/src/sync_ws.rs:371`, `gateway/src/leases.rs:909`, `gateway/src/link.rs:2167` |
| `herdr-core` server, session `herdr-rea-web` | Hub container | the Hub's `hc connect` child | none exposed | `gateway/src/main.rs:255-258`, `gateway/src/config.rs:158,167`, `protocol/rea-protocol/src/hc.rs:251-264` |
| Shells and agent programs | wherever their core runs | `herdr-core` (PTY) | whatever the program does | core is external: NOT CONFIRMED from source |
| Caddy (optional `https` profile) | Hub host | Compose | `:443` on a chosen LAN address | `deployment/self-host/compose.yaml:74-89` |
| HTTPS proxy or tunnel | Hub host, outside the repository | the owner | terminates TLS, forwards to `127.0.0.1:<port>` | `gateway/src/main.rs:6,252-254`, `deployment/casaos/docker-compose.yml:17,30` |
| Angular app and its service worker | browser | page load | same-origin HTTPS and WebSocket | `web/src/app/app.config.ts:10-13`, `web/ngsw-config.json:4-34` |
| Android `MainActivity` | phone or tablet | the person | HTTPS and WebSocket to one Hub | `android/app/src/main/AndroidManifest.xml:17-35` |
| Android `NeedsYouService` (foreground service, opt-in) | phone or tablet | the app; `StartReceiver` after boot or update | one signed `rea-sync.v1` socket | `android/app/src/main/kotlin/com/optermix/app/notify/NeedsYouService.kt:40,64-69,104,168`, `AndroidManifest.xml:45-60` |

### 3.2 Persistent storage

| Location | Holds | Read / written by | Evidence |
|---|---|---|---|
| Hub `/data/gateway.db` (SQLite, schema 3) | tables `owner`, `sessions`, `audit`, `hub`, `devices`, `pairing_windows`, `pairing_requests`, `machines`, `machine_cores`, `machine_sightings`, `workspace_cache`, `op_log`, `prefs`, `mobile_devices`, `mobile_nonces` | `gateway/src/db.rs` (open, migrate, backup), `auth.rs`, `pairing.rs`, `mobile.rs`, `machines.rs`, `workspace_ops.rs`, `prefs.rs` | `gateway/src/db.rs:25-27,31-34,40,49,65,72,84,102,106,115,120,124,143,159` |
| Hub `/data/hub.key` | the Hub's Ed25519 seed, mode 0600 | `gateway/src/hubkey.rs` | `gateway/src/hubkey.rs:1-6` |
| Hub `/data/setup-token` | one-time owner setup token, removed after setup | `gateway/src/auth.rs` | `gateway/src/auth.rs:121,150`, `gateway/src/main.rs:242-250` |
| Hub `/data/backups/gateway-v<n>-<UTC>.db` | automatic copy before a schema migration | `gateway/src/db.rs` | `gateway/src/db.rs:6-9,298` |
| Hub volume `/home/rea` | the terminals' home: shell history, core state | shells and `herdr-core` | `deployment/self-host/compose.yaml:61` |
| Hub volume `/workspace` | the only folder Files and Git may touch | Hub files and git routes | `deployment/self-host/compose.yaml:62`, `deployment/self-host/Dockerfile:57` |
| Hub memory only | event ring, core watch state, inbox, leases mirror, failed sign-in counters | `gateway/src/bus.rs`, `corewatch.rs`, `agents.rs`, `auth.rs` | `gateway/src/agents.rs:9-12`, `gateway/src/main.rs:62-68` |
| Desktop home `~/.config/optermix` (or `$XDG_CONFIG_HOME/optermix`, or `HERDR_APP_HOME`) | `settings.json`, `window.json`, `layouts/`, `mods/`, `data/<mod>/…`, `data/rea-programs.json` | desktop app | `src/mods.rs:64-77,230,1816`, `src/settings.rs:702-703`, `src/place.rs:41`, `src/rea_lost.rs:76-78` |
| Desktop `<home>/connector/` | `device.json`, `pairing.json`, `policy.json`, `status.json`, `registry.json`, `answered.json`, `prefs-applied.json`, `prefs-pending.json`, `uploads.json`, `audit.jsonl`, `connector.log`, `connector.lock`, `inbox/` | connector | `connector/src/paths.rs:1-9,62,95-142` |
| Desktop OS keystore | the device's Ed25519 seed: Secret Service on Linux, Credential Manager on Windows; a `device.key` file only when chosen | connector | `connector/src/keystore/mod.rs:1-13`, `connector/src/paths.rs:141-142` |
| Core state on each machine | terminals, documents (`herdr-app` layout, `rea.control` leases), labels | `herdr-core` | location from `docs/ARCHITECTURE.md:124-126`; format NOT CONFIRMED (external binary) |
| Browser cookie | `rea_session` or `__Host-rea_session`: HttpOnly, SameSite=Strict | set by `gateway/src/api.rs:182-185` | same |
| Browser `localStorage` | `rea.view.v1` (view state), `rea.tabs.v1` (tab claims) | web app | `web/src/app/core/local-view.ts:1-7`, `web/src/app/core/ids.ts:35,78,87` |
| Browser `sessionStorage` | `rea.client_id` | web app | `web/src/app/core/ids.ts:33,108` |
| Browser service worker cache | app files and assets, never `/api` | Angular service worker | `web/ngsw-config.json:4-34` |
| Android SharedPreferences `hub` | Hub address, id, public key, name, device name, device id, pending request | `HubStore` | `android/app/src/main/kotlin/com/optermix/app/device/HubStore.kt:12,33-45` |
| Android SharedPreferences `notify` | notification choice and shown items | `Notifier` | `android/app/src/main/kotlin/com/optermix/app/notify/Notifier.kt:50` |
| Android Keystore, alias `optermix-hub-device-key` | ECDSA P-256 private key, hardware-backed, not exportable | `DeviceKey` | `android/app/src/main/kotlin/com/optermix/app/device/DeviceKey.kt:19-23,63-64,85` |
| Android backups | none: `allowBackup="false"` plus extraction rules | manifest | `android/app/src/main/AndroidManifest.xml:19-21` |

## 4. Interfaces between the parts

### 4.1 HTTP route groups of the Hub

`/api/v1` and `/api/v2` are nested in `gateway/src/main.rs:165-169`. Every `/api/v2` request first
passes `mobile::guard` (`gateway/src/main.rs:168`, `gateway/src/mobile.rs:674`). API answers carry
`Cache-Control: no-store` (`gateway/src/main.rs:152-154`). Counts are `.route(` lines.

| Group | Routes | Who may call | Evidence |
|---|---|---|---|
| v1 health | `/health`, `/ready` | anyone | `gateway/src/api.rs:62-63` |
| v1 setup and sign-in | `/setup`, `/auth/login`, `/auth/logout`, `/auth/me`, `/auth/password` | browser (cookie; changes need Origin and CSRF) | `gateway/src/api.rs:64-68,161-180` |
| v1 sessions, admin | `/sessions`, `/sessions/{id}`, `/admin/info` | owner | `gateway/src/api.rs:69-71` |
| v1 M07 routes, still mounted | `/machines…`, `/terminals…`, `/attach/{*address}` (WebSocket `rea-terminal.v1`), `/agents`, `/files/*`, `/git/*` | owner | `gateway/src/api.rs:72-87`, `gateway/src/ws.rs:1,42,149` |
| v2 Hub identity | `/hub` | anyone (public) | `gateway/src/api_v2.rs:48` |
| v2 step-up and settings | `/auth/reauth`, `/settings/ecosystem` | owner | `gateway/src/api_v2.rs:49-50,160-164` |
| v2 pairing | `/pairing/windows`, `/pairing/windows/current`, `/pairing/requests`, `…/approve`, `…/deny`, `…/poll` | owner (windows, approve, deny); a desktop's connector (submit, poll) | `gateway/src/api_v2.rs:51-56` |
| v2 devices | `/device/self/revoke`, `/devices`, `/devices/{id}`, `/devices/{id}/revoke` | connector (self revoke); owner | `gateway/src/api_v2.rs:57-60` |
| v2 connector link | `/connector` (WebSocket `rea-connector.v1`) | paired desktop | `gateway/src/api_v2.rs:61`, `gateway/src/link.rs:880-916` |
| v2 mobile | `/mobile/pairing/requests`, `…/poll`, `/mobile/self/revoke`, `/mobile/hello`, `/mobile/reauth` | phone or tablet | `gateway/src/api_v2.rs:64-68` |
| v2 realtime | `/sync/status`, `/events` (WebSocket `rea-sync.v1`) | owner; phone (signed) | `gateway/src/api_v2.rs:69-71` |
| v2 terminal stream | `/attach/{id}/{*address}` (WebSocket `rea-terminal.v2`) | owner; phone (signed) | `gateway/src/api_v2.rs:72` |
| v2 machines | `/machines`, `/machines/{id}`, review, rebind, host-key, sightings, import, connect, merge | owner; phone read-only | `gateway/src/api_v2.rs:73-86` |
| v2 workspace | `/machines/{id}/workspace`, `…/workspace/ops`, `/machines/{id}/terminals` | owner; phone may read the workspace | `gateway/src/api_v2.rs:87-89` |
| v2 terminals and leases | `/terminals`, `/terminals/{id}/{address}`, `…/lease`, `…/seen`, `…/pin` | owner; phone read-only | `gateway/src/api_v2.rs:90-95` |
| v2 agents and inbox | `/agents`, `/inbox`, `/inbox/{id}/seen`, `/inbox/{id}/answer` | owner; phone may read and mark seen | `gateway/src/api_v2.rs:96-99` |
| v2 preferences | `/prefs` | owner; phone read-only | `gateway/src/api_v2.rs:101` |
| v2 files and git | `/machines/{id}/files/*` (7), `/machines/{id}/git/*` (7) | owner | `gateway/src/api_v2.rs:103-116` |

Totals: 26 route lines in v1, 61 in v2. The phone's allow-list is a fixed table of 13 entries
(`gateway/src/mobile.rs:56-76`); every other route answers a phone with a refusal.

### 4.2 Protocols

| Protocol | Kind | Defined in | Server side | Client side |
|---|---|---|---|---|
| `rea-sync.v1` | WebSocket subprotocol on `GET /api/v2/events` | name `protocol/rea-protocol/src/lib.rs:54`; messages `protocol/rea-protocol/src/wire_sync.rs:28,463` | `gateway/src/sync_ws.rs:92-110,205-245` | web `web/src/app/core/sync.ts:125`; Android `HomeViewModel.kt:124`, `notify/NeedsYouService.kt:104` |
| `rea-terminal.v2` | WebSocket subprotocol on `GET /api/v2/attach/{core_id}/{address}` | name `lib.rs:56`; messages `protocol/rea-protocol/src/wire_terminal.rs:35,164,178` | `gateway/src/attach_v2.rs:82-110`; relayed for desktops by `gateway/src/relay.rs:1-27` | web `web/src/app/core/terminal-socket.ts:104,111`; Android `HomeViewModel.kt:272,285` |
| `rea-terminal.v1` | WebSocket subprotocol on `GET /api/v1/attach/…`, kept from M07 | `gateway/src/ws.rs:1,42` | `gateway/src/ws.rs:130-149` | no client in `web/src` or `android/` (`git grep rea-terminal.v1` finds none there) |
| `rea-connector.v1` | WebSocket subprotocol on `GET /api/v2/connector`, text JSON plus binary stream frames | name `lib.rs:52`; messages `protocol/rea-protocol/src/wire_connector.rs:1509,1776`; signed strings `protocol/rea-protocol/src/auth.rs:24-55` | `gateway/src/link.rs:880-916,1187` | `connector/src/link.rs:248,263-264,427` |
| `rea-mobile.v1` | not a WebSocket protocol: a signed-request scheme (`Authorization: Rea-Mobile …`) for HTTP requests and for the two WebSocket upgrades | name `lib.rs:58`; signed string `protocol/rea-protocol/src/auth_mobile.rs:41`; types `protocol/rea-protocol/src/wire_mobile.rs` | `gateway/src/mobile.rs:56-76,674` | Android `core/Wire.kt:84`, `core/HubClient.kt:113-131` |
| `hc connect` | framed JSON-RPC over the child process's stdin and stdout | `protocol/rea-protocol/src/hc.rs:243-290` (Hub, connector); `src/hc.rs:416-424` (desktop, its own copy) | `herdr-core` (external) | Hub `gateway/src/core.rs:11-42`; connector `connector/src/core_link.rs:398` |
| Desktop control socket | one JSON line each way on `<home>/herdr-app.sock` | `src/control.rs:1-17` | the open window | `herdr-app do/ls/status/commands` (`src/main.rs:159-161`) |
| Connector CLI | process call with `--json` output | `connector/src/cli.rs:355-450` | `optermix-connector` | desktop Settings › Ecosystem (`defaults/frame/settings/ecosystem.js:561-565`) |

All four names are announced by `GET /api/v2/hub` (`protocol/rea-protocol/src/lib.rs:60`).
Android paths above are under `android/app/src/main/kotlin/com/optermix/app/`.

## 5. Call chains

Short forms in this section: `gw/` = `gateway/src/`, `cn/` = `connector/src/`, `proto/` =
`protocol/rea-protocol/src/`, `web/` = `web/src/app/`, `and/` =
`android/app/src/main/kotlin/com/optermix/app/`.

### 5.1 Owner sign-in (browser)

1. The login form calls `api.login(username, password)` (`web/pages/auth-pages.ts:164-169`).
2. `Api.login` posts `/api/v1/auth/login` (`web/core/api.ts:108-110,163-164`) through `send`, which uses `fetch` with same-origin credentials (`web/core/api.ts:70-85`).
3. The route is `gw/api.rs:65`; the handler is `gw/api.rs:239-261`. It checks the Origin (`:240`), finds the client address (`:246`), applies the failed-sign-in limit (`:247`) and size limits (`:250`).
4. `Auth::login` (`gw/auth.rs:224-259`) reads the single owner row (`:225-229`), verifies the Argon2id hash (`:232`, `gw/auth.rs:57-58`), and on failure counts it and writes `login_failed` to the audit table (`:240-242`).
5. On success it makes a random 32-byte token and a CSRF token (`:245-246`), stores only the digest of the token as the session id (`:247,252-255`), and writes `login` to the audit table (`:256`).
6. The handler answers `{username, csrf}` and sets the cookie `HttpOnly; SameSite=Strict` (and `Secure` when configured) (`gw/api.rs:259-260,182-185`).
7. The page keeps `csrf` in memory (`web/core/api.ts:164`) and sends it as `x-csrf-token` on every change (`web/core/api.ts:73-74`). The route guard asks `/auth/me` after a reload (`web/app.routes.ts:14`, `web/core/api.ts:150-160`).
8. Every later request passes `session` (`gw/api.rs:135-146`); every change passes `change_guard`: Origin, session, CSRF (`gw/api.rs:161-180`).

### 5.2 Phone pairing by QR code

1. Owner, web: "Pair a device" opens a window with `POST /api/v2/pairing/windows` under step-up (`web/core/hub.ts:270-271`, `gw/api_v2.rs:51,413-427`). The Hub stores a hash of the code (`gw/pairing.rs:399-408`) and answers `{code, expires_at, hub_fpr}` (`gw/api_v2.rs:424`).
2. The page builds `optermix://pair?v=1&h=<origin>&c=<code>&k=<hub key fingerprint>` and draws it as a QR code (`web/core/pairing-link.ts:11-13`, `web/pages/pair.ts:93-95,276`).
3. Phone: the camera frame is decoded on the device with ZXing (`and/ui/Scan.kt:83-92`, `and/core/QrDecode.kt:21-26`).
4. `PairViewModel.offer` parses the link strictly and only fills the form (`and/PairViewModel.kt:92-97`, `and/core/PairLink.kt:26-44`).
5. On "Pair": the app reads `GET /api/v2/hub` (`and/core/HubClient.kt:45-63`) and stops if the key fingerprint differs from the QR's `k` (`and/PairViewModel.kt:123-125`), or if phones are off or no window is open (`:126-127`).
6. The app creates an ECDSA P-256 key in the Android Keystore; a software-only key is refused (`and/PairViewModel.kt:128`, `and/device/DeviceKey.kt:19-47`).
7. It posts the signed request to `POST /api/v2/mobile/pairing/requests` (`and/PairViewModel.kt:131-136`, `and/core/HubClient.kt:66`); route `gw/api_v2.rs:64`, handler `gw/mobile.rs:806`, stored by `gw/mobile.rs:440` and `gw/pairing.rs:495`.
8. The app checks that the answer names its own fingerprint and the same Hub key, then saves the Hub's public key as its pin (`and/PairViewModel.kt:138-142`, `and/device/HubStore.kt:33-40`).
9. Owner, web: the request appears on the page (`web/pages/pair.ts:140`); the owner ticks "matches" and approves with `POST /api/v2/pairing/requests/{id}/approve` under step-up (`web/core/hub.ts:282-285`, `gw/api_v2.rs:54,487-501`, `gw/pairing.rs:581`). A phone gets a row in `mobile_devices` and no machine (`gw/mobile.rs:231`).
10. Phone: it polls every 3 s with a signed body (`and/PairViewModel.kt:162-176`, `and/core/HubClient.kt:69-73`; route `gw/api_v2.rs:65`, handler `gw/mobile.rs:832`, logic `gw/mobile.rs:494`). It accepts an approval only when the pinned Hub key signed it, then stores the device id (`and/PairViewModel.kt:177-186`, `and/device/HubStore.kt:43-45`).
11. Afterwards every request and socket upgrade carries a fresh signature (`and/core/HubClient.kt:113-131`), and the Hub proves its key before any stream (`and/core/HubClient.kt:87-92`, route `gw/api_v2.rs:67`).

### 5.3 Opening a terminal, and one typed key reaching the shell (browser)

1. A pane renders `<rea-terminal [coreId] [address]>` (`web/pages/space.html:188`).
2. `TerminalView` creates the xterm.js `Terminal` with the fit, search and Unicode 11 add-ons (`web/ui/terminal-view.ts:112-124`) and a `TerminalSocket` (`:130`).
3. The socket opens `wss://<hub>/api/v2/attach/{core_id}/{address}?…` with subprotocol `rea-terminal.v2` (`web/core/terminal-socket.ts:104,111-112`).
4. Hub: route `gw/api_v2.rs:72`, handler `gw/attach_v2.rs:82-110`: Origin (`:85`), session (`:91`), address form (`:99`), socket limit (`:102`), upgrade (`:106-109`).
5. `run` picks the route (`gw/attach_v2.rs:144-150`): a desktop's terminal goes to the relay (step 9b); a Hub-owned core is attached directly with `core.attach` (`gw/attach_v2.rs:195`).
6. `Core::attach` sends `terminal.attach` over the `hc connect` child and gets a channel (`proto/hc.rs:409-414`; the child is spawned at `proto/hc.rs:251-264`).
7. The Hub sends `hello` (`gw/attach_v2.rs:237`) and then output as binary messages (`gw/attach_v2.rs:265`); xterm draws them.
8. A key: xterm `onData` (`web/ui/terminal-view.ts:180`) calls `send`, which calls `socket.input` (`web/ui/terminal-view.ts:263`). The bytes are sent only when the socket is open and this client is in `control` mode; otherwise they are dropped and counted, never queued (`web/core/terminal-socket.ts:213-225`).
9. a) Hub-owned core: the binary message is checked against the lease and the size limit, then written with `core.input` (`gw/attach_v2.rs:290-296`), which sends a DATA frame to the `hc connect` child's stdin (`proto/hc.rs:427-431,279-285`). `herdr-core` writes it to the terminal's PTY, where the shell reads it (inside the core: NOT CONFIRMED, external binary).
   b) Desktop-owned terminal: `gw/relay.rs:278-280` hands the bytes to `Link::input`, which applies the link's budget and queues one binary frame (`gw/link.rs:659-669`). The connector receives it on `rea-connector.v1`, checks its local policy (`remote_access` and `control`) and the stream's lease, and calls `core.input` on its own `hc connect` child (`cn/link.rs:1151-1161`).

Other clients: Android opens the same route with `mode=observe&fit=keep` (`and/HomeViewModel.kt:272,285`) and sends typed bytes only while it holds control (`and/HomeViewModel.kt:402-409`). The desktop app types into its local core directly (`src/terminal.rs:330-336`, `src/hc.rs:616`).

### 5.4 A workspace edit from the web reaching the owning core

1. `WorkspaceStore.edit` posts `{op_id, issued_at, base_version: null, edits}` to `/api/v2/machines/{id}/workspace/ops` (`web/core/workspace-store.ts:314-326`).
2. `Api.v2raw` sends it with the cookie and `x-csrf-token`, and repeats once after a step-up if the Hub answers `reauth_required` (`web/core/api.ts:119-128,73-74`).
3. Hub: route `gw/api_v2.rs:88`, handler `gw/workspace_ops.rs:347`: parse (`:359`), 1 to `MAX_EDITS` edits (`:363-364`), step-up when a phone-sized browser ends terminals (`:372`), `op_id` de-duplication in `op_log` (`:376`, `gw/workspace_ops.rs:112-121`).
4. `endpoint::resolve_route` decides who owns the machine (`gw/workspace_ops.rs:381-385`).
5. a) Hub-owned core: folder check (`:392-397`), then `edits::edit_with_retries` on the `herdr-app` document (`:398-401`). The shared code reads the document, applies the edits and writes it back with its version, retrying on a conflict (`proto/edits.rs:920-945`; `doc.get` and `doc.set` at `proto/hc.rs:468,485`).
   b) Desktop: `connector_edit` sends `workspace.edit` over the connector link (`gw/workspace_ops.rs:631-633`, `gw/link.rs:553`). The connector runs the same shared code under a layout lock (`cn/ops.rs:198-200`, `cn/workspace.rs:47-55`) against its local core (`cn/core_link.rs:231-244`).
6. Audit: the Hub writes `workspace_op` with the op id and edit kinds (`gw/workspace_ops.rs:406`, `:637`); the connector writes its own audit line (`cn/ops.rs:201-205`).
7. The core announces the changed document. The Hub re-reads it after a short delay (`gw/corewatch.rs:853-855`) or the connector forwards it (`cn/events.rs:8-9`), and the `workspaces` topic reaches every client. The web re-reads the layout in any case (`web/core/workspace-store.ts:323-325`).
8. How the desktop window that owns the layout applies the changed document was not traced: NOT CONFIRMED.

### 5.5 An agent's "Needs you" reaching a phone notification

1. The agent program reports its state with OSC 7501; `herdr-core` records it on the terminal (`docs/AGENT-INTEGRATION.md:9-11`; inside the core: NOT CONFIRMED). Nothing is read from screen text.
2. a) Hub-owned core: the core watcher's event subscription (`gw/corewatch.rs:731`) delivers a status event to `on_event` (`gw/corewatch.rs:842,858-861`), which refreshes the terminal's facts.
   b) Desktop core: the connector projects and sanitizes the core event (`cn/link.rs:1438`, `proto/wire_connector.rs:1076`) and sends it on `rea-connector.v1`; the Hub applies it (`gw/link.rs:1945-1948`) and publishes the terminal (for example `gw/link.rs:1823`).
3. `publish_terminal` derives the inbox item with `inbox_item` (`gw/corewatch.rs:549-565`, `proto/wire_sync.rs:346-371`; the message text is sanitized at `:365`) and puts it on the `inbox` topic (`gw/corewatch.rs:563`). The inbox exists in Hub memory only (`gw/agents.rs:9-12`).
4. The Hub serves `GET /api/v2/events` (`gw/sync_ws.rs:92-110`). A phone's upgrade is a signed request checked by `mobile::guard` (`gw/main.rs:168`, `gw/mobile.rs:674`); its topics never include `devices` or `pairing` (`gw/sync_ws.rs:205-209`).
5. Phone: `NeedsYouService`, a foreground service (`and/notify/NeedsYouService.kt:40,64-69`), first makes the Hub prove its pinned key (`:96`), then opens the socket (`:104`) and subscribes to `inbox` only (`:90,106`).
6. Each message updates the model; `NoticeBook.plan` decides what to post or cancel: one per terminal, each item once, nothing new while the list is on screen (`and/notify/NeedsYouService.kt:109-117`, `and/core/Notify.kt:22-41`).
7. `Notifier.post` shows a private notification with the agent's words, and a public version that says only "An agent needs you" (`and/notify/Notifier.kt:109-125`, `and/core/Notify.kt:8-12`). A tap opens that terminal (`and/notify/Notifier.kt:102-106,124`).
8. No push service is involved; delivery on a sleeping device may be delayed (`docs/ARCHITECTURE-DECISIONS.md:397-400`).

## 6. Terminal integration

Three terminal parsers exist, one per client family. None of them runs the shell: every terminal
lives in a `herdr-core` process (section 6.4) and the clients only draw its byte stream.

### 6.1 Web: xterm.js

| Item | Value | Evidence |
|---|---|---|
| Packages | `@xterm/xterm` 6.0.0, `@xterm/addon-fit` 0.11.0, `@xterm/addon-search` 0.16.0, `@xterm/addon-unicode11` 0.9.0 (exact pins) | `web/package.json:21-24` |
| Only user | `TerminalView` component: imports at `web/src/app/ui/terminal-view.ts:2-5`; `new Terminal(...)` with 10,000 lines of scrollback, OSC 8 links behind a confirm, Unicode 11 widths | `web/src/app/ui/terminal-view.ts:112-126` |
| Byte source | `TerminalSocket` on `rea-terminal.v2`; binary frames are handed to xterm as bytes | `web/src/app/core/terminal-socket.ts:5,104,111` |
| Scaling | CSS transform on `.xterm` | `web/src/app/ui/terminal-view.css:4` |

`git grep xterm` finds no other user in `web/src`, `android/` or `src/`.

### 6.2 Desktop: libghostty-vt through `crates/ghostty-sys`

| Item | Value | Evidence |
|---|---|---|
| Source | `vendor/ghostty`, a git submodule of `https://github.com/ghostty-org/ghostty`, pinned at `291fd050b9e9c293c8adb6a140742649b7e42d3a` (`git describe`: `v1.3.1-3012-g291fd050b`, so a commit after tag v1.3.1, not a release) | `.gitmodules`, `git submodule status` |
| Build | `crates/ghostty-sys/build.rs` runs `zig build -Demit-lib-vt -Doptimize=ReleaseFast` for a fixed Zig target per Rust target, links the static `libghostty-vt`, and generates bindings from `include/ghostty/vt.h` with `bindgen` 0.72 | `crates/ghostty-sys/build.rs:1,20-48,69-72`, `crates/ghostty-sys/Cargo.toml:8,11` |
| Zig version | 0.16 required by the build script message; `scripts/rea-env.sh` refuses anything but 0.16.0 | `crates/ghostty-sys/build.rs:44`, `scripts/rea-env.sh:12` |
| Users in the app | `src/vt.rs` (parser state, frames to draw, key and mouse encoding) and `src/terminal.rs` | `src/vt.rs:1-4`, `src/terminal.rs:8,5683`, `Cargo.toml:19` |
| Targets the build script knows | Linux x86-64 and arm64, macOS x86-64 and arm64, Windows x86-64 and arm64 MSVC; anything else panics | `crates/ghostty-sys/build.rs:8-18` |

### 6.3 Android: libghostty-vt through JNI

| Item | Value | Evidence |
|---|---|---|
| Build script | `android/native/build-vt.sh`: Zig 0.16 builds `libghostty-vt.a` from the same `vendor/ghostty` for `arm64-v8a` and `armeabi-v7a` at API 29, then the NDK clang links `vt_jni.c`, `vt_abi.o` and the archive into `libopt-vt.so` (16 KB page alignment) | `android/native/build-vt.sh:1-31` |
| `vt_abi.zig` | the one call that passes a structure by value (`ghostty_formatter_terminal_new`), compiled by Zig so caller and library agree on 32-bit ARM; it fixed a crash on a Galaxy J8 | `android/native/vt_abi.zig:1-14` |
| JNI shim | `vt_jni.c` (163 lines) | `android/native/vt_jni.c` |
| Gradle hook | task `buildVt` runs the script before `preBuild` | `android/app/build.gradle.kts:10-18,81` |
| Kotlin side | `Native` loads `opt-vt`; `Vt` wraps a handle; `HomeViewModel` makes one `Vt` per terminal stream | `android/app/src/main/kotlin/com/optermix/vt/Native.kt:4-7,32-33`, `android/app/src/main/kotlin/com/optermix/app/HomeViewModel.kt:13,348` |
| Device self-test | `android/native/selftest.sh` runs the engine on a phone over adb | `android/native/selftest.sh:1-8` |
| CI check | each debug and release APK must contain `lib/<abi>/libopt-vt.so` for both ABIs | `.github/workflows/ci.yml:932-941` |

### 6.4 How `herdr-core` is obtained and started

`herdr-core` (alias `hc`) is an external binary from `releases.herdr.dev`. Its source is not in
this repository but is public upstream (`herdrdev/herdr-core`, Apache-2.0; see
[../upstream/HERDR-CORE-COMPARISON.md](../upstream/HERDR-CORE-COMPARISON.md)). Every client starts it the same way: it spawns `hc connect` and speaks
framed JSON-RPC to it (section 4.2).

| Distribution | How the core arrives | Version | Checksum | How it is found and started | Evidence |
|---|---|---|---|---|---|
| Hub image | Docker stage `core` downloads `herdr-core-linux-x86_64.tar.gz` | 0.1.22 | yes: archive SHA-256 and binary SHA-256 (`sha256sum -c`) | copied to `/opt/optermix/core/herdr-core`, `hc` is a link; `REA_GW_HC=/opt/optermix/core/hc`; the Hub spawns `hc connect` | `deployment/self-host/Dockerfile:24-29,37-39,56`, `gateway/src/config.rs:167`, `gateway/src/main.rs:255-258` |
| Linux deb and tar.gz | `scripts/package-linux.py --core-dir … --core-sha256 …`; CI fills the folder with the same download as the image | 0.1.22 (`CORE_VERSION`), and the binary must answer `--version` with it | yes: binary SHA-256 given on the command line; CI also checks the archive | copied as `core/herdr-core` and `core/hc` beside the app | `scripts/package-linux.py:67,143-160,190-193`, `.github/workflows/ci.yml:107-115,134-137` |
| Windows MSI and ZIP | `release-windows.yml` downloads `herdr-core-windows-x86_64.zip` into `.tools/vendor-core/0.1.22`; `build-msi.ps1` copies it | 0.1.22 | zip SHA-256 only, in both places; the `herdr-core.exe` hash is checked in CI jobs (`CORE_WINDOWS_EXE_SHA256`) but not in the release workflow | `core\herdr-core.exe` and `core\hc.exe` (a copy) beside the app | `.github/workflows/release-windows.yml:44-50`, `packaging/windows/build-msi.ps1:19-20,34-41,54-58`, `.github/workflows/ci.yml:405-407,527-536` |
| Desktop app at run time | looks, in order: `core` in settings.json, `HERDR_CORE_DIRS` (tests), the bundled `core/` beside the executable, PATH, usual install folders, the login shell's PATH | whatever it finds; it must be at least `distribution/core-version` = **0.1.11** | none by the app | `src/core_bin.rs:141-158,179-200`, `src/rea.rs:134-140`, `src/hc.rs:291-294`, `distribution/core-version` |
| Desktop first run without a core | the setup screen offers "install it for me": the app runs `curl -fsSL https://releases.herdr.dev/core/install.sh \| sh` (Windows: `irm …/install.ps1 \| iex`), which installs the core's **latest** release | latest, not pinned | none by the app; what the installer checks is NOT CONFIRMED (external script) | `src/setup.rs:1-8,23-28,163-165`, `src/core_bin.rs:239-258` |
| Desktop "Update herdr-core" | runs `hc update --json` (the core's own updater, same generation); offered from Settings when a newer core is known | latest of the generation | NOT CONFIRMED (inside the core) | `src/core_bin.rs:272-300`, `src/update.rs:238-250`, `defaults/frame/settings/main.js:1195-1197` |
| Connector | `--hc`, else `<exe dir>/core/hc`, else an `hc` on PATH that reports 0.1.22 or later | ≥ 0.1.22 on PATH; the bundled one is not version-checked here | none | `connector/src/core_link.rs:452-473` |
| Android | no core; the app talks to the Hub only | n/a | n/a | section 4.2 |
| CasaOS | uses the locally built image `optermix-hub:0.12.0-uid1000`; no registry pull | as the image | as the image | `deployment/casaos/docker-compose.yml:22` |

Minimum versions disagree by design or by drift:

| Who | Minimum | Evidence |
|---|---|---|
| Desktop app | 0.1.11 (`distribution/core-version`) | `src/hc.rs:291-294` |
| Hub | 0.1.22 (`rea_protocol::wire_connector::MIN_CORE_VERSION`) | `gateway/src/core.rs:36-42`, `protocol/rea-protocol/src/wire_connector.rs:575-576` |
| Connector | 0.1.22 (same constant) | `connector/src/core_link.rs:452`, `connector/src/cli.rs:355` |

Docs against code: `docs/GATEWAY-ARCHITECTURE.md:18` says the Hub checks "≥ `distribution/core-version`",
and `deployment/self-host/Dockerfile:16,19` says the Hub embeds that file, but no file under
`gateway/src` or `protocol/` reads it (`git grep core-version -- gateway protocol` finds nothing);
the Hub uses the 0.1.22 constant. The Dockerfile still copies the file into the build stage.

### 6.5 QuickJS (mods and the built-in screens)

| Item | Value | Evidence |
|---|---|---|
| Engine crate | `crates/herdr-shell`, feature `quickjs` (default), the only engine; the engine is confined to `src/engine/` behind one type, `ShellRuntime` | `crates/herdr-shell/Cargo.toml:17-28`, `crates/herdr-shell/src/engine/mod.rs:1-25` |
| QuickJS packages | `quickjs-jit` and `quickjs-jit-runtime` 0.12.11 from git `longbridge/quickjs-jit` rev `96593cd7…`; `quickjs-jit-stdlib` 0.12.7 at rev `605da483…`; the runtime is patched to `vendor/quickjs-jit-runtime`; `rquickjs` is patched to `crates/herdr-shell/rquickjs-compat` | `crates/herdr-shell/Cargo.toml:36-43`, `Cargo.toml:81-87,100-102` |
| Where it runs | inside the desktop process only; the host starts it from `main` | `src/main.rs:156,231` |
| Scripts it runs | `defaults/frame/` (built-in screens, 8 `.js`) and `defaults/mods/` (default mods, 48 `.js`), embedded into the binary by `build.rs` and copied to the home | `build.rs:36-39`, `src/mods.rs:116,121` |
| Hub and connector | no JavaScript engine. The Hub embeds the `REMOTE` shell script cut out of `defaults/mods/files/ops.js` at build time and runs it through the core's `machine.exec`; it also embeds `defaults/programs.json` | `gateway/src/workspace.rs:1-4,38-43`, `gateway/src/registry.rs:1,22` |

## 7. Build, packaging, CI and update mechanisms

### 7.1 Build, packaging and CI

Two workflows exist: `ci.yml` (13 jobs, section 1) and `release-windows.yml`. Every `uses:` in
both is pinned to a 40-character commit SHA (a `grep` for `uses:` lines without a SHA finds none);
Dependabot keeps the pins current monthly (`.github/dependabot.yml`).

| What | Where defined | What it checks or produces |
|---|---|---|
| CI triggers | `ci.yml:15-21` | push to `main`, every pull request, weekly schedule (Monday 03:17 UTC), manual dispatch |
| Change filter (`changes`) | `ci.yml:31-82` | each job runs only when its paths changed (`ci.yml:73-76`). On the weekly schedule every bucket is false except `security`, so only `name-check`, `secrets-and-files` and `dependencies` run then (`ci.yml:58,65-70,81`). Upgrade jobs run only for pull requests to `main` and dispatch (`ci.yml:77-80`) |
| `desktop-linux` | `ci.yml:85-188` | Rust 1.95.0 and Zig 0.16.0; fetches core 0.1.22 (two SHA-256 checks); `scripts/build-linux.sh` (locked release build, `HERDR_APP_RELEASE` unset); connector release build; `scripts/package-linux.py` makes deb, tar.gz, manifest, `SHA256SUMS.txt`, then the step checks package fields, links and contents; `scripts/test-linux.sh`; uploads the packages on pushes to `main` | 
| `desktop-windows` | `ci.yml:190-287` | identity checks, locked release build, a subset of tests (`--bins --test commands --test notices --test skill`) with 5 allow-listed failures, `herdr-app check` on every default mod (`ci.yml:227-275`) |
| `name-check` | `ci.yml:289-303` | no old product name outside a reviewed allow-list (`scripts/name-check.mjs`), plus its own tests; no `if:`, so it always runs |
| `web-gateway` | `ci.yml:304-358` | Hub `cargo test` and release build; web `ng test` and production build; `gateway/tests/e2e.mjs` against a real core; all `web/e2e` specs in Chrome, Firefox and WebKit (`ci.yml:326-347`, `web/e2e/playwright.config.ts:9-14`) |
| `self-host-image` | `ci.yml:360-389` | builds `deployment/self-host/Dockerfile`; Compose smoke test: healthy, user `rea`, read-only root, `/api/v1/ready` answers, `/api/v1/terminals` answers 401 |
| `connector-linux`, `connector-windows` | `ci.yml:391-598` | `rea-protocol` tests (default and all features), `optermix-migrate` tests, connector tests, a debug Hub as fixture, `scripts/ci/connector-harness.mjs` end to end against core 0.1.22; Windows adds `connector/tests/windows.rs`, a non-blocking known-issue test and non-blocking Hub unit tests (`ci.yml:556-572`) |
| `secrets-and-files` | `ci.yml:600-623` | regex scan of all history for key and token shapes; no `.env`, keys, APK, MSI, `.tools/`, `dist/` tracked; no generated mod helper files in `defaults/` |
| `dependencies` | `ci.yml:625-671` | `cargo-audit` 0.23.0: blocking for `gateway`, `connector`, `rea-protocol` lock files; **reported only** for the root `Cargo.lock` (`ci.yml:651-656`); `npm audit --audit-level=high` for `web` (blocking). No audit of `crates/optermix-migrate/Cargo.lock` or of the Android dependencies |
| `upgrade-windows`, `upgrade-linux` | `ci.yml:673-885` | install the published **0.8.0** MSI or deb/tar.gz, upgrade to a 0.9.0 test build and roll back (`scripts/m09/upgrade.ps1`, `scripts/m09/upgrade.sh`, a real `apt` leg). They exercise the 0.8.0 to 0.9.0 path only (`ci.yml:704-710,732-745,815-866`) |
| `android` | `ci.yml:887-955` | Zig 0.16.0, SDK platform 37.2, NDK 30.0.16248370, JDK 21; `assembleDebug assembleDebugAndroidTest testDebugUnitTest lintDebug assembleRelease` (release unsigned in CI); both ABIs' `libopt-vt.so` present; `scripts/android-notices.py --check` against the release runtime classpath |
| `release-windows` | `release-windows.yml:1-95` | manual dispatch only; input version must equal `Cargo.toml`; core zip SHA-256; locked builds; `packaging/windows/build-msi.ps1` makes MSI, ZIP, `SHA256SUMS.txt`, `build-manifest.json`; a **draft** release a person publishes (`release-windows.yml:1-2,77-95`) |
| Linux release | no workflow | the 0.12.0 deb and tar.gz were built on the owner's host from the tag (recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:890`); procedure `docs/RELEASE.md:39,146` |
| Android release | no workflow | APK signed with the release key, which "is not in the repository or in CI" (`ci.yml:919-920`); 0.12.0 APK recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:888` |
| Hub image | `deployment/self-host/Dockerfile`, `deployment/self-host/install.sh` | built locally on the Hub host; never over an existing tag it did not build (`install.sh:6-14`). The image is not published to a registry ("the image is not public", `ci.yml:823`) |
| Signing | n/a | Windows packages unsigned (`docs/RELEASE.md:118`); Linux packages carry no signature (`signed: false` recorded in `docs/MILESTONE-08-RELEASE.md:516`; for 0.12.0 NOT CONFIRMED); the APK is signed (`docs/MILESTONE-10-PLAN.md:888`) |
| Third-party notices | `scripts/notices.ts` (Bun, reads `licenses/inventory.json` and `cargo metadata`), `tests/notices.rs`, `scripts/android-notices.py` | detail in `DEPENDENCY-INVENTORY.md` section 6 |

### 7.2 Update mechanisms

`docs/UPDATE-ARCHITECTURE.md` (18 lines) is the only design document. Code and document compared:

| Part | What the code does | Evidence | Matches the document? |
|---|---|---|---|
| Desktop app self-update | Upstream's updater is kept but switched off: it checks only when `HERDR_RELEASES_URL` is set at run time | `src/update.rs:1-14,122-127,161-166` | yes (`docs/UPDATE-ARCHITECTURE.md:7`) |
| Desktop "Check GitHub" | on press: GitHub releases API of `iampmpksamy/OpTermix`; opens the release page; nothing downloaded | `defaults/frame/settings/main.js:1227`, `src/setup.rs:20-22` | yes (`docs/UPDATE-ARCHITECTURE.md:9-14`) |
| Automatic core updates | the hourly core check runs only when `HERDR_APP_RELEASE` was set at compile time or `HERDR_RELEASES_URL` at run time; `build-linux.sh` unsets it and `release-windows.yml` does not set it | `src/update.rs:130-132`, `scripts/build-linux.sh:19`, `.github/workflows/release-windows.yml:51-55` | yes, "none" (`docs/UPDATE-ARCHITECTURE.md:8`); the document names only the MSI, but the deb and tar.gz also carry the core (section 6.4) |
| Manual core update | Settings button and command `app.update_core` run `hc update`; the button shows only when a newer core is known or an update failed. Whether it can appear in a release build with the checker off: NOT CONFIRMED | `src/commands.rs:103`, `defaults/frame/settings/main.js:1195-1197`, `src/update.rs:238-250` | not mentioned in the document |
| Core install on first run | when no core is found, the setup screen can run the core's own installer from `releases.herdr.dev` (latest release) | `src/setup.rs:23-28,163-165`, `src/core_bin.rs:239-258` | **differs**: the document says `releases.herdr.dev` "is never contacted" (`docs/UPDATE-ARCHITECTURE.md:7`); this path contacts it when the person presses the button. A packaged install has a bundled core, so the screen should not appear there (inference from `src/core_bin.rs:151-154`) |
| Core update after an app update | `after_update` runs `hc update --version <target>` after a swap; it needs the app updater, which is off | `src/update.rs:596-612` | consistent with "none" |
| Connector | ships with the app (MSI, ZIP, deb, tar.gz); no updater of its own found (`git grep -i self_update -- connector/src` finds nothing) | `src/rea.rs:146-160` | not mentioned |
| Hub | rebuild the image from a newer tree and run `install.sh`; the old image is the way back; the database is copied before a schema migration | `deployment/self-host/install.sh:6-14`, `gateway/src/db.rs:6-9,298`, `docs/MIGRATION-GUIDE.md` | not mentioned |
| Web app | Angular service worker; the browser picks up new app files when the Hub serves a new build. Update prompt in the UI: NOT CONFIRMED (no `SwUpdate` use found in `web/src`) | `web/src/app/app.config.ts:4,10`, `web/ngsw-config.json` | not mentioned |
| Android | no in-app updater; "Get the apps" links to the files of a GitHub release; install over the old APK (same key) | `android/app/src/main/kotlin/com/optermix/app/core/Downloads.kt:3-28` | not mentioned |

## 8. Tests

No test was run for this audit. Counts are of test markers in tracked files, not of executed
cases (a parametrised test counts once; a `cfg(windows)` test counts on Linux too).

- Rust: `git grep -h -E '^\s*#\[(tokio::)?test' -- <path> | wc -l`; GPUI tests separately with `#\[gpui::test`.
- Web unit: `^\s*(it|test)\(` lines in `web/src/**/*.spec.ts`; browser: `^\s*test\(` lines in `web/e2e/*.spec.ts`.
- Bun and Node script tests: `test(` occurrences; Python: `def test_`; Android: `@Test`.

### 8.1 Inventory, CI coverage, last recorded outcome

| Kind | Where | Count | CI runs it? | Last recorded outcome |
|---|---|---|---|---|
| Desktop unit tests | `src/` | 587 `#[test]` + 175 `#[gpui::test]` | Linux: all, through `scripts/test-linux.sh:39`, 5 allow-listed failures (`:44-51`). Windows: `--bins` with the same 5 allow-listed (`ci.yml:252-267`) | CI green on `4d3c997c` with the allow-list (recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:886`). A local ignored log, `docs/evidence/m06/linux-rust-tests.log` (file time 2026-12-09, not tracked, `.gitignore:28`), shows 734 pass, 5 fail (the known 5) for `src/main.rs`, and `third_party_notices_are_current_and_complete` failing; which tree it ran on is NOT CONFIRMED |
| Desktop integration tests | `tests/` (7 files: `api_lock` 4, `colrv1` 15, `commands` 5, `kitchen_sink` 2, `notices` 2, `shot_pixels` 0, `skill` 1) | 29 | Linux: all; Windows: `commands`, `notices`, `skill` only (`ci.yml:257`) | as above |
| Mod runtime | `crates/herdr-shell` | 383 `#[test]` + 376 `#[gpui::test]` | **No.** The root manifest has a `[package]` and no `default-members` (`Cargo.toml:1-4,11`), so `cargo test` without `--workspace` tests the root package only; the local log above lists only `src/main.rs` and `tests/*.rs` binaries | no recorded outcome found |
| Ghostty bindings | `crates/ghostty-sys` | 0 | n/a | n/a |
| Home migration | `crates/optermix-migrate` | 37 | yes, Linux and Windows (`ci.yml:450-452,544-548`) | CI green, recorded 2026-12-10 (`docs/MILESTONE-10-PLAN.md:886`) |
| Hub unit | `gateway/src` | 219 | Linux yes (`ci.yml:326-327`); Windows non-blocking (`ci.yml:566-572`) | "219 pass", recorded 2026-12-09, `docs/MILESTONE-10-PLAN.md:194-195`; 4 fail on Windows, recorded `docs/MILESTONE-08-RELEASE.md` known issue 18 |
| Connector | `connector/src` 124; `connector/tests/*.rs` 134 (15 in `windows.rs`, one `#[ignore]` known issue) | 258 | yes, Linux and Windows (`ci.yml:453-455,549-555`); the ignored one as a non-blocking step (`ci.yml:556-562`) | CI green, recorded 2026-12-10 |
| Shared protocol | `protocol/rea-protocol/src` 121; `tests/` 38 | 159 | yes, default and all features (`ci.yml:445-449,537-543`) | "121 tests with all features", recorded 2026-12-09, `docs/MILESTONE-10-PLAN.md:191-192` |
| Web unit | `web/src/**/*.spec.ts`, 20 files | 127 `it(`/`test(` lines | yes (`ci.yml:328-329`) | 141 pass, recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:861` |
| Browser | `web/e2e/*.spec.ts`, 16 files | 29 `test(` lines | yes, all specs in Chrome, Firefox, WebKit (`ci.yml:336-347`); several M08 specs skip in CI (`docs/MILESTONE-08-RELEASE.md` known issue 21) | Chrome locally: 27 tests, 19 pass, 8 skipped, 0 fail, recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:856-860`; CI green on the release tree, same date, `:886` |
| Hub end to end (Node) | `gateway/tests/*.mjs`, 13 files | not counted (scripted checks) | only `e2e.mjs` (`ci.yml:330-335`) | `m10-mobile` 27 and 28 pass, `m10-migrate` 8, `m08-migrate` 14, `m08-pairing` 72, `m08-sync` 47, `m08-connector` 54, all 0 fail, recorded 2026-12-09, `docs/MILESTONE-10-PLAN.md:201-204,384` |
| Connector harness | `scripts/ci/connector-harness.mjs` | n/a | yes (`ci.yml:459-465,574-581`) | CI green, recorded 2026-12-10 |
| Desktop script tests (Bun) | `scripts/*.test.ts`, 16 files; `package.json` script `test:scripts` lists 14 | 222 `test(` | **No** (no `bun` in any workflow; `docs/MILESTONE-08-TEST-REPORT.md:142`) | `scripts/ecosystem.test.ts` 32 pass, recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:832`; the others: no recorded outcome since M08 |
| Node script tests | `scripts/delegate-plan.test.mjs`, `scripts/name-check.test.mjs`, `scripts/m08/cutproxy.test.mjs` | 3 files | first two yes (`scripts/test-linux.sh:27`, `ci.yml:300-301`); `cutproxy` no | CI green, recorded 2026-12-10 |
| Python script tests | `scripts/test_linux_files.py` 9, `test_linux_packaging.py` 10, `test_distribution.py` 14, `test_bench.py` 2 | 35 | first two yes (`scripts/test-linux.sh:28-29`); `test_distribution`, `test_bench` no | CI green for the first two, recorded 2026-12-10 |
| Mod checks | `herdr-app check` on every default mod | 1 step | Windows only (`ci.yml:268-275`) | CI green, recorded 2026-12-10 |
| Android JVM | `android/app/src/test`, 9 files | 35 `@Test` | yes (`testDebugUnitTest`, `ci.yml:917-930`) | 35 pass, recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:829` |
| Android device | `android/app/src/androidTest`, 4 files | 13 `@Test` | compiled only, never run in CI (`ci.yml:918`) | Galaxy J8 (Android 10): 11 pass, 2 skipped; Galaxy Tab A8 (Android 14): 12 pass, 1 skipped; recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:825-826` |
| Android engine self-test | `android/native/selftest.sh` | 1 | no (needs a device) | "selftest ok" on both devices, recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:827` |
| Upgrade drill (Hub image) | `scripts/m10-upgrade-drill.sh` | 23 checks in the recorded run | no | 0.11.0 to 0.12.0 and back: 23 pass, 0 fail, recorded 2026-12-10, `docs/MILESTONE-10-PLAN.md:893` |
| Upgrade (desktop packages) | `scripts/m09/upgrade.ps1`, `scripts/m09/upgrade.sh` | n/a | yes, PRs to `main` only; path 0.8.0 to 0.9.0 (`ci.yml:673-885`) | CI green, recorded 2026-12-10 |
| Image smoke test | `ci.yml:372-383` | 1 step | yes | CI green, recorded 2026-12-10 |

"CI green, recorded 2026-12-10" means the run cited in `docs/MILESTONE-10-PLAN.md:886`, which
gives only the job total (13 of 13), not per-step results.

### 8.2 Tests CI does not run

- `crates/herdr-shell`: 383 unit tests and 376 GPUI tests (section 8.1).
- 14 of the 16 Bun files in `scripts/` (all 16; none is run by any workflow).
- `gateway/tests/*.mjs` except `e2e.mjs` (12 files), and `connector/tests/gateway_pairing.mjs`.
- `scripts/m08/cutproxy.test.mjs`, `scripts/test_distribution.py`, `scripts/test_bench.py`.
- Android device tests and `android/native/selftest.sh` (compiled only).
- `scripts/m10-upgrade-drill.sh` (Hub image upgrade and rollback); CI's upgrade jobs test only 0.8.0 to 0.9.0.
- On Windows: desktop integration tests other than `commands`, `notices`, `skill`.
- On schedule runs: everything except `name-check`, `secrets-and-files`, `dependencies` (section 7.1).

## 9. Known failures and gaps the documents admit

| # | Gap | Source |
|---|---|---|
| 1 | Five headless GPUI layout tests fail on Linux and Windows (find bar x3, popup edge x2), also on unmodified upstream; CI allow-lists them | `scripts/test-linux.sh:30-32,44-49`, `ci.yml:252-267`, `docs/CROSS-PLATFORM-COMPATIBILITY.md:33`, `docs/RELEASE.md:119` |
| 2 | Windows known issue: the autostarted default-home connector misses its HKCU Run value (`\\?\` path); test ignored, run as a non-blocking step | `connector/tests/windows.rs:394`, `ci.yml:556-562`, `docs/WINDOWS-CONNECTOR-CI.md:40,127` |
| 3 | Hub unit tests: 4 fail on Windows (Hub ships for Linux only); the CI step is non-blocking | `docs/MILESTONE-08-RELEASE.md` known issue 18, `ci.yml:566-572` |
| 4 | The desktop `Cargo.lock` has open RustSec advisories (19 at 0.8.0); CI only warns | `ci.yml:651-656`, `docs/MILESTONE-08-RELEASE.md` known issue 22. Current count NOT CONFIRMED |
| 5 | Bun script tests are run by no workflow | `docs/MILESTONE-08-TEST-REPORT.md:142` |
| 6 | Several M08 browser specs skip in CI; the agent-answer paths are covered by local runs only | `docs/MILESTONE-08-RELEASE.md` known issue 21 |
| 7 | Android: not tested on Android 11, 12 or 13, on another 32-bit device, or the recent-apps list by eye | `docs/MILESTONE-10-PLAN.md:899-900` |
| 8 | Windows coverage comes from the CI runner only; the Windows Files cases (junctions, ADS, `CON`, `\\?\`, Recycle Bin) are not written | `docs/MILESTONE-08-RELEASE.md` known issue 18 |
| 9 | Windows packages are unsigned (SmartScreen may warn) | `docs/RELEASE.md:118` |
| 10 | Programs running as the same OS user can type past the controller lease (accepted risk AR-2, not signed); accepted risks AR-1 to AR-6 not signed | `docs/MILESTONE-08-SECURITY-REPORT.md:166,221`, `docs/MILESTONE-08-RELEASE.md` known issues 16-17 |
| 11 | M07 routes still mounted: `POST`/`DELETE /api/v1/machines` skip step-up and host-key confirmation; v1 files and git routes take no `op_id` | `docs/MILESTONE-08-RELEASE.md` known issue 13 |
| 12 | Git from the browser runs repository hooks; with Files and Git both on, a config-named program can be replaced through Files | `docs/MILESTONE-08-RELEASE.md` known issue 11, `docs/MILESTONE-07-SECURITY-REPORT.md:45-47` |
| 13 | Reconnect after an outage or Hub restart is slower than the 5 s target (streams up to 30.2 s in small runs) | `docs/MILESTONE-08-RELEASE.md` known issues 3-4 |
| 14 | The desktop window repaints continuously while an agent is "working" (about 0.6 of a core under software rendering) | `docs/MILESTONE-08-RELEASE.md` known issue 5 |
| 15 | Real coding agents get "Open terminal" and "Mark seen" only; no verified approve or deny adapter ships | `docs/MILESTONE-08-RELEASE.md` known issue 9 |
| 16 | Desktop and browser on one shared core: browsers are coordinated, desktop windows are plain core viewers; documented, not tested | `docs/MILESTONE-07-SECURITY-REPORT.md:46-48`, `docs/SYNC-FEATURE-PARITY.md:53` |
| 17 | `/attach/t3` and `/attach/<name>` may give two controllers (plausible, not tested); addressed calls such as `D/x/t3` are not blocked by the core | `docs/ECOSYSTEM-GAP-AUDIT.md:275,301` |
| 18 | Linux: setuid or capability programs are invisible to the core's foreground detection; emoji are monochrome; Tamil clusters are compressed; Wayland fractional scaling not measured | `docs/CROSS-PLATFORM-COMPATIBILITY.md:29-32`, `docs/LINUX-TROUBLESHOOTING.md:11,15` |
| 19 | Real Safari, iPhone and an installed PWA were not tested | `docs/WEB-INSTALLATION.md:39`, `docs/MILESTONE-08-RELEASE.md` known issue 19 |
| 20 | Pairing through Cloudflare Access needs a choice of method; desktop connections stay off on the CasaOS tile until decided | `docs/MILESTONE-08-RELEASE.md` known issue 20 |
| 21 | Remote core update or install is not tested, by design | `docs/REMOTE-CORE-MANAGEMENT.md:16` |
| 22 | Notification delivery on a sleeping Android device may be delayed (no push service) | `docs/ARCHITECTURE-DECISIONS.md:397-400` |

Gaps found by this audit and not admitted in the documents:

- `docs/UPDATE-ARCHITECTURE.md:7` says `releases.herdr.dev` is never contacted; the setup screen's
  core installer contacts it (section 7.2).
- `docs/GATEWAY-ARCHITECTURE.md:18` and `deployment/self-host/Dockerfile:16` say the Hub uses
  `distribution/core-version` (0.1.11); the Hub uses 0.1.22 (section 6.4).
- `release-windows.yml` checks only the core zip's hash, not `herdr-core.exe`'s, unlike the CI jobs
  (section 6.4).
- `crates/herdr-shell` tests are not run by CI (section 8.1).
- CI's upgrade jobs still test 0.8.0 to 0.9.0 only; the 0.11.0 to 0.12.0 path was checked only by
  a local drill (section 8.1).

Whether items 1-22 are still open at `01311af7` was not re-checked unless a row cites code:
NOT CONFIRMED for the rows that cite only documents.

## 10. Documents against code

The disagreements this audit found are recorded where they arise: 6.4 (the core version the
Hub really uses, and the desktop's install path against `docs/UPDATE-ARCHITECTURE.md:7`), 7.2
(release workflow against CI checks) and 9 (admitted gaps). The full list of documents that
disagree with the code, each with both sides cited, is in
[TECHNICAL-DEBT.md](TECHNICAL-DEBT.md), section G, and in
[../references/DOCUMENT-TRACEABILITY.md](../references/DOCUMENT-TRACEABILITY.md) for the
reference PDFs.

Checked by hand while this file was reviewed (2026-12-10): CI runs the desktop's Rust tests as
`cargo test --locked --release --no-fail-fast --bins --test commands --test notices --test skill`
(`.github/workflows/ci.yml:256`) in a workspace whose members are `crates/ghostty-sys` and
`crates/herdr-shell` (`Cargo.toml:1-2`), with no `--workspace`: the tests of
`crates/herdr-shell` are not run by CI.

## 11. NOT CONFIRMED

- Which tree the local Rust test log in `docs/evidence/m06/` ran on (it also shows the notices
  test failing).
- Whether the Settings button "Update herdr-core" can appear in a release build.
- Whether the web app shows any update prompt (no `SwUpdate` use found).
- Linux package signing for 0.12.0.
- The current count of RustSec advisories in the desktop lock.
- What the herdr-core installer scripts and `hc update` verify.
- Which Ghostty Zig packages the libghostty-vt build fetches.
- Whether `mlugg/setup-zig` and Playwright check their downloads.
- The SQLite version (read from a local untracked Cargo cache, not a tracked file).
- Docker Engine and `cloudflared` versions on any host.
- Whether the 22 admitted gaps of section 9 that cite only documents are still open at `01311af7`.
