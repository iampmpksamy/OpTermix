# OpTermix brand namespace inventory (Milestone 11, stage B)

Status: audit only. Nothing is renamed in Milestone 11 (`design/ARCHITECTURE-DECISIONS.md:19`, SD-5).
Tree: branch `milestone/m11-architecture`, HEAD `860013dc` (stage A on top of release v0.12.0),
counted on 2026-12-10. The owner's targets come from section 8 of the M11 master prompt.
Companion files: `BRAND-MIGRATION-PLAN.md`, `BACKWARD-COMPATIBILITY.md`, `LICENSE-ATTRIBUTION.md`.

## 1. Method

All counts are `git grep` over tracked files in the working tree, excluding `vendor/`, lock files,
`docs/evidence/` and this folder:

```bash
X=(':!vendor/' ':!*.lock' ':!*package-lock.json' ':!docs/evidence/' ':!design/branding/')
git grep -I -o -F -e '<identifier>' -- . "${X[@]}" | wc -l      # occurrences
git grep -I -l -F -e '<identifier>' -- . "${X[@]}" | wc -l      # files
# "shipped files": the same, limited to the paths that build into a product
git grep -I -l -F -e '<identifier>' -- src gateway/src connector/src crates \
  protocol/rea-protocol/src web/src android/app/src/main defaults deployment packaging \
  scripts/package-linux.py ':!**/tests/**' ':!*.spec.ts' ':!*.test.*' | wc -l
```

Rows marked (P) used `-P` with the regular expression shown instead of `-F`. Environment names
were listed with `git grep -h -o -E '\b(REA|HC|HERDR|OPTERMIX)_[A-Z0-9_]+\b'`. Counts include
every sense of a word (for example `herdr-core` the upstream program and `herdr-core` in prose).
The stage A documents under `design/` quote many old names and are included.

Columns used below: **Occ** occurrences, **Files**, **Ship** files under shipped paths,
**Check** what `scripts/name-check.mjs` does with it, **Target** the proposed name or "keep".

## 2. What the name check covers

- It matches only the long 0.8.0 name: `/[Hh][Ee][Rr][Dd][Rr][ _-]?(?:REA|[Rr]ea(?![a-z]))/g`
  (`scripts/name-check.mjs:30`). `herdr-app`, `herdr-core`, `herdr-shell`, plain `Herdr`,
  `rea-*`, `REA_*`, `HC_*` and `HERDR_*` are **not checked**. In the tables, "not checked" means
  this.
- It allows a finding through four mechanisms (`scripts/name-check.allow.json`): 33 path globs
  (`:3-136`), 4 history sections (`:137-158`), 15 token rules (`:159-264`) and inline
  `name-check: keep (<reason>)` marks (`scripts/name-check.mjs:32`). Inline marks: 198 lines in
  52 files today (`git grep -c -F 'name-check: keep ('`); stage A counted 193 in 49
  (`design/audit/TECHNICAL-DEBT.md:177`); the difference is the stage A documents.
- CI runs it in the `name-check` job (`.github/workflows/ci.yml:289-303`).
- **Run for this audit (2026-12-10, read-only): it fails.** `node scripts/name-check.mjs` exits 1:
  "1154 files scanned, 16 text and 59 comment findings, 467 allowed, 89 in history; FAIL (16)". All
  16 text findings are in the stage A documents (`design/ARCHITECTURE-DECISIONS.md`,
  `design/audit/CODEBASE-AUDIT.md`, `design/audit/FEATURE-EVIDENCE-MATRIX.md`,
  `design/audit/TECHNICAL-DEBT.md` (3), `design/references/DOCUMENT-TRACEABILITY.md`,
  `design/references/SOURCE-REGISTER.md` (9)). The four files of this folder are not yet tracked
  (name-check reads tracked files only); once committed they add up to 73 more lines with the old
  name (31, 25, 13 and 4 per file, counted with the same pattern), a few of which the token rules
  allow. A push of this branch would fail the `name-check` job unless the
  allow-list gets an entry such as `design/branding/**`, `design/audit/**`, `design/references/**`
  with a reason. This audit did not change the allow-list (rule 1).

## 3. Summary by kind

| Kind | Distinct legacy ids | Already OpTermix | Proposed renames | Kept for good |
|---|---:|---|---:|---:|
| Crate and package names | 4 | connector, Hub, migrate crate, npm, Android project | 2 | 2 (upstream) |
| Program names | 5 | desktop file, connector, Hub | 1 (+1 new CLI) | 3 |
| Install paths and compat links | 9 | `/opt/optermix`, `%LOCALAPPDATA%\Programs\OpTermix` | 0 (remove links) | 0 |
| Environment variables | 42 `REA_*` outside tests, 10 `HC_*`, 41 `HERDR_*` | 2 `OPTERMIX_*` (build only) | 33 `REA_*` (aliases) | `HC_*`, most `HERDR_*` |
| Service and autostart | 3 legacy (migration only) | unit, desktop file, Run value | 0 | 0 |
| Windows registry and MSI | 4 legacy (detection only) + UpgradeCode | name, folder, key, shortcut | 0 | UpgradeCode |
| Docker and Compose | 8 | image, image title | 0 automatic | 8 unless the owner moves |
| Sockets and sessions | 6 | — | 0 | 6 |
| Key stores | 3 (one id, three uses) | labels, Android alias | 0 | 3 |
| Config and data folders | 6 | `~/.config/optermix`, Android ids | 0 | 6 |
| API and protocol ids | about 40 | — | 1 (mod module alias) | the rest |
| Log prefixes | 2 | connector prefix | 1 | 1 |
| Visible strings saying Herdr for this app | about 20 places | most UI | about 20 | upstream credits |
| Repository and URL references | 2 | repo `<owner>/OpTermix` | 0 | upstream URLs |
| File names | 21 files, 2 crates | — | 6 | the rest |

## 4. Crate and package names

| Id | Occ | Files | Ship | Where defined | Component | Check | Target |
|---|---:|---:|---:|---|---|---|---|
| `herdr-app` (Rust package of the desktop) | 907 | 193 | 53 | `Cargo.toml:12` | desktop | not checked | **keep**: upstream package name; the M09 plan kept it so upstream syncs stay mechanical (`docs/MILESTONE-09-PLAN.md:152`) |
| `herdr_app` (module and constant names) (P `\bherdr_app\b`) | 162 | 22 | 15 | `protocol/rea-protocol/src/herdr_app.rs` | protocol | not checked | keep: names the upstream layout document `herdr-app` |
| `herdr-shell` / `herdr_shell` (mod runtime crate) | 86 / 179 | 16 / 20 | 4 / 16 | `crates/herdr-shell/Cargo.toml:2,11` | desktop | not checked | **keep**: upstream herdr-app's own crate, member of its workspace (upstream `Cargo.toml` v0.1.21 line 2, stage A fetch); origin `gpui-kit` `crates/shell` (`crates/herdr-shell/README.md`) |
| `rea-protocol` / `rea_protocol` | 231 / 541 | 80 / 89 | 21 / 58 | `protocol/rea-protocol/Cargo.toml:2` | Hub, connector | not checked | `optermix-protocol` (ours, no persisted state) |
| `herdr-app-scripts` (root npm) | 1 | 1 | 0 | `package.json:2` | tooling | not checked | `optermix-scripts` (private, no consumers) |
| `optermix-connector`, `optermix-hub`, `optermix-migrate`, `optermix-web`, `optermix-android`, `com.optermix.app` | — | — | — | `connector/Cargo.toml:2`, `gateway/Cargo.toml:2`, `crates/optermix-migrate/Cargo.toml:2`, `web/package.json:2`, `android/settings.gradle.kts:16`, `android/app/build.gradle.kts:21,28` | — | — | done |

Owner targets with no component today: `optermix-core` (runtime interface), `optermix-sync`
(synchronization module), `optermix-agent` (headless service), `optermix-shell` (shell
integration). The core is reached through the `hc` program and the `hc` feature of the protocol
crate (`protocol/rea-protocol/Cargo.toml:20-21`, `src/hc.rs`); sync lives in
`gateway/src/sync_ws.rs` and `protocol/rea-protocol/src/wire_sync.rs`. These are new names, not
renames. Which component the owner means by "shell integration" (the upstream mod runtime
`herdr-shell`, or a future shell hook for command auditing): NOT CONFIRMED.

## 5. Program names

| Id | Occ | Files | Ship | Where | Check | Target |
|---|---:|---:|---:|---|---|---|
| Desktop program, staged `optermix` / `optermix.exe` from the cargo output `herdr-app` | — | — | — | `scripts/package-linux.py:31`, `packaging/windows/build-msi.ps1:30`, `.wxs:56` | — | `optermix-desktop` (owner target); `optermix` kept as a link |
| `herdr-app` as the command name in `--help` (P `herdr-app (ls\|do\|status\|…)`) | 202 | 61 | 16 | `src/main.rs:51-65` | not checked | the installed program's name; the help names a command no installed user has |
| `herdr-app <version> (OpTermix)` from `--version` | 34 | 17 | 1 | `src/main.rs:170`; parsed by `src/update.rs:402`, `scripts/package-linux.py:162` | not checked | `optermix-desktop <version>`, both accepted for a period |
| `herdr-core`, `hc` / `hc.exe` (bundled runtime) | 907 / 45 (`hc.exe`) | 229 / 19 | 55 / 6 | `deployment/self-host/Dockerfile:37-39`, `build-msi.ps1:54-55`, `scripts/package-linux.py:191` | not checked | **keep**: upstream release, verified by SHA-256 (`Dockerfile:29`); users type `hc` in terminals |
| `herdr-rea-connector` (0.8.0 connector) | 131 | 35 | 9 | `connector/src/paths.rs:30`, `src/rea.rs:146` | allowed: inline marks "0.8.0 binary, autostart migration"; token rule for the key-store id (`allow.json:213-218`) | gone as a program since 0.9.0; the name remains for links, migration and key stores |
| `herdr-rea-gateway` (0.8.0 Hub program and image) | 176 | 38 | 7 | `Dockerfile:46`; `allow.json:227-244` | allowed: "the CasaOS container name (kept, owner decision)"; "the 0.8.0 Hub program and core paths" | program renamed `optermix-hub`; the string survives as the container name (section 9) |
| CLI `opx` | 0 | 0 | 0 | — | — | new: a launcher of the desktop and the connector since M12-S6 (#101); its own commands M24-S4; `hc` stays the core's CLI |

## 6. Install paths and compatibility links

| Id | Occ | Files | Ship | Where | Check | Target |
|---|---:|---:|---:|---|---|---|
| `/opt/herdr-rea/{herdr-rea,herdr-rea-connector,core/hc,core/herdr-core}` (deb links) | 72 (`/opt/herdr-rea`) | 22 | 4 | `scripts/package-linux.py:40,51-58` | allowed: inline marks "0.8.0 install folder: compat links" | remove (see migration plan, group G3) |
| `/usr/bin/herdr-rea`, `/usr/bin/herdr-rea-connector` (deb links) | 22 | 9 | 1 | `scripts/package-linux.py:56-57` | as above | remove |
| `/opt/herdr-rea/herdr-rea-gateway`, `/opt/herdr-rea/core/{hc,herdr-core}` (image links) | (in the 72) | | | `Dockerfile:43-48` | allowed: "links to /opt/optermix in the 0.9.0 image for one release" (`allow.json:243`) | remove |
| `%LOCALAPPDATA%\Programs\Herdr REA` (0.8.0 folder, searched by the MSI) | 17 | 11 | 2 | `packaging/windows/OpTermix.wxs:74,96,100` | allowed: inline marks "0.8.0 install folder, design M4" | detection only; drop with the 0.8.0 upgrade path |
| `%LOCALAPPDATA%\OpTermix\legacy-core` (parked 0.8.0 core) | — | — | — | `.wxs:101` | — | OpTermix name already |

Every one of these says "for one release" (`scripts/package-linux.py:12,37`, `Dockerfile:43`,
`src/rea.rs:150`, `docs/LINUX-INSTALLATION.md:27`), and `docs/LINUX-PRODUCT-IDENTITY.md:18` says
"0.9.0 only, removed in 1.0". Release 0.12.0 still ships them. The two statements disagree with
each other and the first disagrees with the code.

## 7. Environment variables

`REA_*`: 103 distinct spellings in the tree; 42 are not test or harness variables. `HC_*`: 10.
`HERDR_*`: 41. `OPTERMIX_*`: 2 real (`OPTERMIX_SIGNING` `android/app/build.gradle.kts:45-47`,
`OPTERMIX_RELEASE_KEY_DIR` in scripts) plus the example `OPTERMIX_X`
(`docs/MILESTONE-09-PLAN.md:521`). None of these families is checked by name-check. All `REA_*`
and `HERDR_*` are kept by owner decision 6 (`docs/MILESTONE-09-PLAN.md:755,808`), stated to users
in `docs/SELF-HOST-DEPLOYMENT.md:10-12`.

### 7.1 Read by the Hub (20; all through `env()` at `gateway/src/config.rs:61` unless noted)

| Variable | Occ | Read at | Set in deployment | Target |
|---|---:|---|---|---|
| `REA_GW_BIND` | 13 | `config.rs:147` | `Dockerfile:53` | `OPTERMIX_HUB_BIND` |
| `REA_GW_ORIGINS` | 26 | `config.rs:149` | CasaOS `:36`, `.env.example:14-15` | `OPTERMIX_HUB_ORIGINS` |
| `REA_GW_CORE_SESSION` | 29 | `config.rs:158` | CasaOS `:40`, `compose.yaml:41` | `OPTERMIX_HUB_CORE_SESSION` (value stays `herdr-rea-web`) |
| `REA_GW_DATA` | 12 | `config.rs:165` | `Dockerfile:54` | `OPTERMIX_HUB_DATA` |
| `REA_GW_WEB` | 16 | `config.rs:166` | `Dockerfile:55` | `OPTERMIX_HUB_WEB` |
| `REA_GW_HC` | 21 | `config.rs:167` | `Dockerfile:56` | `OPTERMIX_HUB_HC` |
| `REA_GW_ROOTS` | 20 | `config.rs:170` | `Dockerfile:57` | `OPTERMIX_HUB_ROOTS` |
| `REA_GW_GIT_WRITE` | 70 | `config.rs:171` | CasaOS `:61`, `compose.yaml:57` | `OPTERMIX_HUB_GIT_WRITE` |
| `REA_GW_COOKIE_SECURE` | 28 | `config.rs:172` | CasaOS `:37`, `.env.example:17` | `OPTERMIX_HUB_COOKIE_SECURE` |
| `REA_GW_SESSION_HOURS` | 7 | `config.rs:173` | CasaOS `:38`, `compose.yaml:38` | `OPTERMIX_HUB_SESSION_HOURS` |
| `REA_GW_IDLE_MINUTES` | 8 | `config.rs:174` | CasaOS `:39`, `compose.yaml:39` | `OPTERMIX_HUB_IDLE_MINUTES` |
| `REA_GW_MAX_TERMINALS` | 3 | `config.rs:175` | — | `OPTERMIX_HUB_MAX_TERMINALS` |
| `REA_HUB_CONNECTORS` | 88 | `config.rs:176` | CasaOS `:46`, `compose.yaml:42` | `OPTERMIX_HUB_CONNECTORS` |
| `REA_HUB_MOBILE` | 51 | `config.rs:177` | CasaOS `:49`, `compose.yaml:46` | `OPTERMIX_HUB_MOBILE` |
| `REA_HUB_NAME` | 73 | `config.rs:178`; named in `api_v2.rs:359` and `web/src/app/pages/settings.html:87` | CasaOS `:50`, `compose.yaml:51` | `OPTERMIX_HUB_NAME` |
| `REA_GW_TRUSTED_PROXIES` | 51 | `config.rs:179` | CasaOS `:33`, `.env.example:73` | `OPTERMIX_HUB_TRUSTED_PROXIES` |
| `REA_GW_CLIENT_IP_HEADER` | 41 | `config.rs:180` | CasaOS `:58`, `.env.example:69` | `OPTERMIX_HUB_CLIENT_IP_HEADER` |
| `REA_GW_LOG` | 11 | `gateway/src/main.rs:196` (`EnvFilter::try_from_env`) | — | `OPTERMIX_HUB_LOG` |
| `REA_GW_ALLOW_ROOT` | 3 | `gateway/src/main.rs:221` (direct `std::env::var`) | — | `OPTERMIX_HUB_ALLOW_ROOT` |
| `REA_GW_LOG_SETUP_TOKEN` | 33 | `gateway/src/main.rs:245` (direct) | CasaOS `:43` | `OPTERMIX_HUB_LOG_SETUP_TOKEN` |

The `GW` ("gateway", the M07 name) and `HUB` infixes are mixed today; the proposal uses `HUB` for
all. Error messages that name the variable (`config.rs:99,118,135,155,160`, `main.rs:222,270-272`,
`api_v2.rs:359`, `proxy.rs:116`) would need both names during an alias period.

### 7.2 Read by Docker Compose, scripts or other shipped code (outside tests)

| Variable | Occ | Read at | Target |
|---|---:|---|---|
| `REA_UID`, `REA_VERSION`, `REA_IMAGE` | 43 / 67 / 30 | `compose.yaml:30`, CasaOS `:16`, `.env.example:28-45`, `install.sh` | `OPTERMIX_UID`, `OPTERMIX_VERSION`, `OPTERMIX_IMAGE` |
| `REA_PROJECT` (value `herdr-rea`) | 30 | `compose.yaml:13`, `.env.example:9`, `backup.sh:46` | `OPTERMIX_PROJECT`; **the value stays** (volume names, section 9) |
| `REA_PORT`, `REA_HTTPS_PORT`, `REA_LAN_IP`, `REA_HOSTNAME` | 27 / 4 / 3 / 9 | `.env.example:11,88-90`, `compose.yaml:81`, `Caddyfile:1-7` | `OPTERMIX_*` |
| `REA_WORKSPACE`, `REA_BACKUP_DIR` | 7 / 21 | `compose.yaml:62`, `backup.sh:14,26` | `OPTERMIX_*` |
| `REA_TREE_VERSION`, `REA_TREE_REVISION` | 5 / 4 | `compose.build.yaml:17-18`, `install.sh:101-104` | `OPTERMIX_*` (build-time only) |
| `REA_TEST_WS` | 3 | `compose.test.yaml:6-8` | test only; follow the others |
| `REA_OP_B64` | 2 | `defaults/mods/files/ops.js:15` (a PowerShell child of the Files mod) | internal; rename freely |
| `REA_TEST_PROC_CGROUP` | 5 | `connector/src/autostart.rs:384` (debug builds only) | test hook; rename freely |
| `REA_CONN_TTY_CHILD` | 2 | `connector/src/agents.rs:407` (inside a unit test) | test only |

Names that look like variables but are constants: `REA_CONTROL_DOC`, `REA_CONTROL_MAX_ENTRIES`,
`REA_CLIENT`, `REA_CLIENT_HUB`, `REA_CLIENT_LEGACY_WEB`, `REA_OP`, `REA_BY`
(`protocol/rea-protocol/src/lib.rs:64`, `labels.rs:18-28`, `lease.rs:117`) and the JavaScript
constants `REA_REPO`, `REA_RELEASES` (`defaults/frame/settings/main.js:12-13`). About 60 more
`REA_*` names exist only in test harnesses (`REA_DRILL_*`, `REA_SSH_*`, `REA_S13_*`, `REA_S14_*`,
`REA_PAIR_*`, …). The stage A traceability file records three **proposed new** variables
`REA_HUB_MEMBERS`, `REA_HUB_ENROLL`, `REA_HUB_VAULT` from the owner's System Map
(`design/references/DOCUMENT-TRACEABILITY.md:150,208`): new settings would extend the old
namespace unless a rule says otherwise.

### 7.3 `HC_*` (herdr-core's) and `HERDR_*` (upstream herdr-app's)

| Variable | Occ | Read or set in shipped code | Target |
|---|---:|---|---|
| `HC_SESSION` | 208 | set `src/rea.rs:178-180`; read `connector/src/core_link.rs:408`, `src/wsl.rs:442`; Hub passes `REA_GW_CORE_SESSION` (`gateway/src/config.rs:27`) | **keep**: herdr-core's interface |
| `HC_SOCKET`, `HC_TERMINAL_ID` | 30 / 25 | removed from children `connector/src/core_link.rs:426-427`, `daemon.rs:168,183` | keep (core's) |
| `HC_INSTALL_DIR`, `HC_BUNDLE_ONLY`, `HC_VERSION` | 10 / 3 / 1 | `src/core_bin.rs:240-462` | keep (core installer's) |
| `HC_RUNTIME`, `HC_SCOPE`, `HC_TERMINAL_SOCKET` | 2 / 4 / 4 | scripts and tests only | keep |
| `HERDR_APP_HOME` | 117 | `crates/optermix-migrate/src/lib.rs:77`; set `src/window.rs:7178`; named in `--help` `src/main.rs:71` | keep; optional alias `OPTERMIX_HOME` |
| `HERDR_APP_ID`, `HERDR_APP_LOG` | 6 / 2 | `src/main.rs:308`, `src/main.rs:181` | keep (upstream) |
| `HERDR_RELEASES_URL`, `HERDR_APP_RELEASE` (compile time), `HERDR_APP_UPDATE_EXPECTED` | 32 / 11 / 4 | `src/update.rs:73,131,465`, `src/core_bin.rs:242,334` | keep (upstream updater, unused in this build) |
| `HERDR_TELEMETRY`, `HERDR_TELEMETRY_URL`, `HERDR_FEEDBACK_URL` | 15 / 3 / 1 | `src/telemetry.rs:93,102`, `src/feedback.rs:12` | keep (upstream) |
| `HERDR_NOTES_MEDIA_DIR`, `HERDR_CORE_DIRS`, `HERDR_APP_NO_SOUND`, `HERDR_APP_BENCH`, `HERDR_WSL_DISTRO`, `HERDR_WSL_AWAKE`, `HERDR_CHECK_DIRECT`, `HERDR_SYMBOL_PIXELS` | 11/7/3/3/2/2/1/1 | `src/update_notes.rs:169`, `core_bin.rs:148`, `sound.rs:31`, `bench.rs:64`, `wsl.rs:369-394`, `macos_check.rs:16`, `terminal.rs:5249` | keep (upstream) |
| `HERDR_TEST_*` (11 names), `HERDR_APP_SANDBOX*`, `HERDR_INSTALLING`, `HERDR_APP_BIN`, `HERDR_SESSION` | small | tests and scripts | keep |
| `HERDR_APP_DOC`, `HERDR_APP_MAX_DEPTH`, `HERDR_APP_MAX_NODES` | 36 / 3 / 3 | Rust constants (`protocol/rea-protocol/src/lib.rs:62`, `limits.rs:14-16`) | keep (they name the upstream document) |

## 8. Service and autostart names

| Id | Occ | Files | Where | Check | Target |
|---|---:|---:|---|---|---|
| `optermix-connector.service` (systemd user unit) and `optermix-connector.desktop` (XDG) | 27 | 7 | built from `paths::CONNECTOR_NAME` (`connector/src/paths.rs:28`) at `connector/src/autostart.rs:199-209` | — | **target already met** |
| Run value `OpTermixConnector` (`HKCU\Software\Microsoft\Windows\CurrentVersion\Run`) | 44 | 10 | `autostart.rs:517,596` | — | met |
| `herdr-rea-connector.service` / `.desktop` (0.8.0) | 10 / 5 | 3 / 3 | named only through `LEGACY_CONNECTOR_NAME` (`paths.rs:30`) | allowed: inline mark "0.8.0 binary, autostart migration" | migration input only |
| Run value `HerdrREAConnector` (0.8.0) | 17 | 7 | `autostart.rs:607` | allowed: inline mark "0.8.0 Run value, autostart migration" | migration input only |
| Non-default homes: `<name>-<tag>` suffix | — | — | `autostart.rs:596` (`suffix(home)`) | — | unchanged |
| `optermix-agent.service` | 0 | 0 | — | — | new, for the future headless agent |

## 9. Windows registry keys and MSI identifiers (`packaging/windows/`)

| Id | Where | Check | Target |
|---|---|---|---|
| `UpgradeCode="8AED3FF3-41EA-4313-A2B6-4A0A803D9E62"` (5 occ, 4 files) | `OpTermix.wxs:24`; checked by `ci.yml:243` | not checked | **keep forever** (owner decision 3, `docs/MILESTONE-09-PLAN.md:751`) |
| `Package Name="OpTermix"`, `Manufacturer="OpTermix project"`, folder `OpTermix`, `HKCU\Software\OpTermix` (`StartMenuShortcut`, `InstallFolder`) | `.wxs:21-22,41,59,65` | — | met |
| Shortcut component GUID `1B418A7C-…87D3` (new in 0.9.0) | `.wxs:52` | — | met |
| `HKCU\Software\Herdr REA` (2 occ, 1 file, docs only) | removed by the 0.8.0 product's own uninstall during MajorUpgrade (`docs/MILESTONE-09-PLAN.md:315-317`) | allowed (history) | nothing in the tree writes it |
| `CloseApplication` targets `herdr-rea.exe`, `herdr-rea-connector.exe` | `.wxs:133-134` | allowed: inline marks "0.8.0 program, design M4" | 0.8.0 upgrade path only |
| MSI and ZIP file names `OpTermix-<v>-x64.msi/.zip`; 0.8.0 `HerdrREA-<v>-x64.msi` (56 occ, 20 files, none shipped) | `build-msi.ps1:92,100` | 0.8.0 name allowed in history and harness paths | met |

## 10. Docker image, container, volume, network and Compose project names

| Id | Occ | Files | Ship | Where | Check | Target |
|---|---:|---:|---:|---|---|---|
| Image `optermix-hub:<v>-uid<uid>` | 82 | 16 | 3 | `deployment/casaos/docker-compose.yml:22`, `compose.yaml:30` | — | met; rollback image `herdr-rea-gateway:0.8.0-uid1000` via `REA_IMAGE` (`.env.example:38-42`) |
| CasaOS app id and `store_app_id` `herdr-rea` | (in 1012 `herdr-rea`) | | 1 | `docker-compose.yml:18,149` | allowed: "the CasaOS app id (kept, owner decision)" (`allow.json:220-224`) | keep unless the owner moves (HIGH) |
| Container `herdr-rea-gateway` | 2 (`container_name:`) | 2 | 1 | `docker-compose.yml:21` | allowed: "the CasaOS container name (kept, owner decision)" | keep unless the owner moves |
| Data folders `/DATA/AppData/herdr-rea/{data,home,workspace}` | 27 | 13 | 1 | `docker-compose.yml:64,67,70` | allowed: "the CasaOS data folders (kept, owner decision)" | keep |
| Networks `herdr-rea_hub` (CasaOS), `herdr-rea_default` (self-host) | 10 | 4 | 0 | network `hub` at `docker-compose.yml:127-128`; project name prefixes it | allowed: "the networks of the kept CasaOS Compose project herdr-rea" (`allow.json:252-255`) | keep |
| Self-host project `REA_PROJECT=herdr-rea` and volumes `herdr-rea_{data,home,workspace,caddy}` | 5 | 5 | 1 | `.env.example:9`, `compose.yaml:13,91-95` | allowed: "an installation's volumes are named after it, so the default stays" (`allow.json:245-250`) | keep the default |
| Container user `rea`, home `/home/rea`, runtime dir `/run/rea` | 33 (`/home/rea`), 8 (`/run/rea`) | 14 / 6 | 5 / 3 | `Dockerfile:35,52`, `compose.yaml:61`, CasaOS `:68,121` | not checked | keep (the `home` volume holds SSH config and core state) |
| Test container names `rea-m10-drill`, builder `rea-capped` | — | — | 0 | `scripts/m10-upgrade-drill.sh:34` | path rule | tooling |

## 11. Socket and session names

| Id | Occ | Files | Ship | Where | Check | Target |
|---|---:|---:|---:|---|---|---|
| Core session `herdr-rea` (desktop and connector default) (P `HC_SESSION=herdr-rea\b(?!-)` for the env form) | 23 | 17 | 1 | `src/rea.rs:36`, `connector/src/core_link.rs:408`, `build-msi.ps1:24` | allowed: "the desktop's core session name (kept, owner decision)" (`allow.json:190-194`) | **keep** |
| Core session `herdr-rea-web` (Hub default) | 76 | 33 | 8 | `gateway/src/config.rs:158`, CasaOS `:40`, `compose.yaml:41` | allowed: "the Hub's core session name (kept, owner decision)" (`allow.json:182-189`) | **keep** |
| Reserved-session guard `["default","herdr-rea","herdr-rea-web"]` | — | — | — | `protocol/rea-protocol/src/hc.rs:49,64` | allowed: "the reserved core session names (kept)" | keep |
| Test sessions `rea-m08-*`, `rea-m09-*`, `rea-m10-drill` (P) | 185 | 69 | 6 | `connector/tests/sandbox_core.rs:10` | path rules | tooling |
| Desktop control socket `herdr-app.sock` | 30 | 16 | 2 | `src/control.rs:16`, `crates/optermix-migrate/src/lib.rs:53` | not checked | keep (upstream; `herdr-app do` and agents use it) |
| Core sockets `$XDG_RUNTIME_DIR/herdr-core/<session>.sock`, `<session>.holder.*.sock`; state `~/.local/state/herdr-core/` | — | — | — | documented `docs/LINUX-PRODUCT-IDENTITY.md:94`; made by herdr-core, not by this tree | not checked | keep (upstream). Windows pipe names: NOT CONFIRMED |

## 12. Key stores

| Id | Where | Check | Target |
|---|---|---|---|
| Secret Service attribute `application='herdr-rea-connector'` | `connector/src/keystore/mod.rs:35`, `secret_service.rs:12` | allowed: token rule "kept key-store ids … renaming any orphans every paired 0.8.0 device" (`allow.json:212-218`) | **keep** |
| Credential Manager TargetName `herdr-rea-connector/<hub_id>/<home_tag>/<slot>` and UserName `herdr-rea-connector` | `mod.rs:38,40,42` | same rule | **keep** |
| File store `device.key` `home_tag` field | `connector/src/keystore/file.rs` (see `docs/MILESTONE-09-PLAN.md:111`) | — | keep |
| Item labels "OpTermix device key", "OpTermix Cloudflare Access token" | `mod.rs:68`, test `mod.rs:219-226` | — | met; 0.8.0 items keep "Herdr REA device key" until rewritten |
| Android Keystore alias `optermix-hub-device-key`; preferences `hub`, `notify` | `android/.../device/DeviceKey.kt:64`, `HubStore.kt:12`, `Notifier.kt:50` | — | met |

## 13. Config and data folders, Android ids

| Id | Occ | Files | Where | Check | Target |
|---|---:|---:|---|---|---|
| `~/.config/optermix` (current home) | 60 | 31 | `crates/optermix-migrate/src/lib.rs:32`, `src/mods.rs:71` | — | met |
| `~/.config/herdr-rea` (0.8.0 home, moved once) | 53 | 29 | `lib.rs:34`, `src/rea.rs:25`, `connector/src/paths.rs:26` | allowed: inline marks "0.8.0 home, M1 migration" | migration input |
| `herdr-rea.migrated-<stamp>` (kept copy after a copy-move) | 10 | 4 | `lib.rs:51` | inline mark | migration output, never deleted by the app |
| `connector/home_tag.pinned`, `migrated-from.json`, `.optermix-migrate.lock` | 30 / 33 / — | 10 / 10 | `lib.rs:39,41,44` | — | OpTermix names |
| `data/rea-programs.json` (lost-programs record) | 20 | 14 | `src/rea_lost.rs` | not checked | keep (a file in the person's home) |
| Hub files `gateway.db`, `hub.key`, `setup-token`, `backups/gateway-v<n>-<stamp>.db` | 222 (`gateway.db`) | 36 | `gateway/src/db.rs:26,383`, `gateway/src/auth.rs:121` | not checked | keep (backup, restore and runbooks name them) |
| Android `applicationId` `com.optermix.app`, namespace `com.optermix`, scheme `optermix://`, Linux app id `optermix` | — | — | `docs/android/RESERVED-IDS.md:14-19`, `android/app/src/main/AndroidManifest.xml:42` | — | met; permanent after the first Play upload |

## 14. API and protocol identifiers

None is checked by name-check. All are kept by owner decision 9 (`docs/MILESTONE-09-PLAN.md:758`).

| Id | Occ | Files | Ship | Where | Target |
|---|---:|---:|---:|---|---|
| WebSocket subprotocols `rea-connector.v1`, `rea-sync.v1`, `rea-terminal.v2`, `rea-mobile.v1` | 131 / 110 / 93 / 13 | 49 / 50 / 42 / 11 | 15 / 16 / 13 / 6 | `protocol/rea-protocol/src/lib.rs:52-60` (announced in `GET /api/v2/hub`, `gateway/src/api_v2.rs:264`) | **keep on the wire**; a new name only with a new version, negotiated |
| Old subprotocol `rea-terminal.v1` | 46 | 24 | 3 | `gateway/src/ws.rs:42` | keep while 0.8.0 web clients may exist |
| Signed-string contexts `rea-connector.v1/{challenge,proof,welcome}`, `rea-pair.v1`, `rea-pair-poll.v1`, `rea-rotate.v1`, `rea-self-revoke.v1`, `rea-pair-approved.v1`, `rea-pair-final.v1` and seven `rea-mobile-*.v1` (P) | 99 | 13 | 3 | `protocol/rea-protocol/src/auth.rs:24-68`, `auth_mobile.rs:31-61`, mirrored in `android/.../core/Wire.kt:77-99` | **keep forever** (a new string invalidates every signature) |
| Auth schemes `Rea-Device` / `rea-device`, `Rea-Mobile` | 23 / 24 | 8 / 13 | 4 / 5 | `gateway/src/api.rs:120`, `protocol/rea-protocol/src/wire_mobile.rs:18`, `Wire.kt:102` | keep |
| Cookies `__Host-rea_session`, `rea_session` | 33 | 18 | 6 | `gateway/src/config.rs:185` | keep (a change signs every browser out) |
| Browser storage `rea.tabs.v1`, `rea.view.v1`, `rea.client_id` (P) | 35 | 8 | 2 | `web/src/app/core/ids.ts:33,35`, `local-view.ts:7` | keep |
| Core document names `rea.control`, `herdr-app` | 222 / — | 53 | 24 | `protocol/rea-protocol/src/lib.rs:62,64` | keep (stored in every core) |
| Labels `rea.client` (values `hub`, legacy `web`), `rea.op`, `rea.by` | 32 / 37 / 17 | 19 / 16 / 11 | 5 / 5 / 5 | `labels.rs:18-28` | keep |
| Labels `herdr.seen`, `herdr.space`, `herdr.tab`, `herdr.pinned` (P for the three) | 89 / 182 | 31 / 41 | 10 / 14 | `labels.rs:8-14`; read by Android `core/Sync.kt:47` | keep (upstream herdr-app writes them) |
| `OSC 7501` (agent status escape) | 58 | 38 | 8 | reported by agents, parsed by herdr-core (`docs/AGENT-INTEGRATION.md:9`) | keep (upstream; it is a number, not a brand) |
| Mod API module `"herdr"` and `herdr.d.ts` (P `from ["']herdr["']`) | 82 / 53 | 62 / 20 | 57 / 5 | imported by every shipped frame mod, e.g. `defaults/frame/settings/main.js:5`; types `defaults/herdr.d.ts`, `api/herdr.d.ts` | keep; add an `"optermix"` alias |
| Angular selector prefix `rea-` (P) | 28 | 23 | 23 | `web/src/app/pages/*.ts` (angular.json prefix is `app`, `web/angular.json:14`) | internal; optional |
| Hub UI shows `rea-sync.v1` and `REA_HUB_NAME` to people | — | — | — | `web/src/app/pages/settings.html:83,87` | text; follows the env alias decision |

## 15. Log and message prefixes

| Id | Where | Target |
|---|---|---|
| `herdr-app:` on stderr (7 call sites) | `src/rea.rs:79`, `src/main.rs:138,151,172,209,226`, `src/control.rs:218` | `optermix-desktop:` with the program rename |
| `optermix-connector:` (3) | connector | met |
| Hub log: `tracing` with no product prefix; filter variable `REA_GW_LOG` | `gateway/src/main.rs:196` | variable only |
| Desktop log filter `HERDR_APP_LOG` | `src/main.rs:181` | keep (upstream) |
| Harness prefixes `m09-upgrade:`, `m10-upgrade-drill:` | `scripts/m09/upgrade.sh`, `scripts/m10-upgrade-drill.sh:44` | tooling |

## 16. User-visible strings that still say Herdr for this app

Strings found with `git grep -E` for `"…Herdr…"` literals in `src`, `defaults/frame`,
`connector/src`, excluding comments; web, Android, Hub: none. Name-check does not see these
(plain "Herdr"). Kept on purpose in M09 (`docs/MILESTONE-09-PLAN.md:418-422`): upstream credits,
the layout names "Herdr" and "Herdr 98", updater toasts (updater never runs), the macOS menu
(macOS not shipped), and `herdr-app` in `--help`.

| Where | Text (short) | Shown to | Proposed |
|---|---|---|---|
| `src/main.rs:51-65` | `herdr-app ls`, `herdr-app do …` | anyone running `--help`; the installed program is `optermix` | rename with G1 (it is wrong today) |
| `src/control.rs:55,141,144` | "another Herdr is serving", "Herdr must be open…", "no Herdr window at" | CLI users, agents | OpTermix |
| `src/commands.rs:47,48,102` | "(Herdr's, the default)", "every Herdr client", "Look for a newer Herdr" | agents, `herdr-app commands` | OpTermix |
| `src/window.rs:745` | "Showing Herdr instead" (the layout called Herdr) | toast | keep (layout name) |
| `src/window.rs:5824-5825` | "Herdr {a} … is ready" | updater toast (updater off) | OpTermix, low priority |
| `src/wsl/write-text.sh:19` | "The file changed outside Herdr." | Windows users editing WSL files | OpTermix |
| `src/macos.rs:72-131` | "Hide Herdr", "Quit Herdr" | macOS (not shipped) | with a macOS build |
| `defaults/AGENTS.md` | 67 × "Herdr", title "# Herdr app" (line 1) | written into the person's home on every start; read by agents | OpTermix where it means this app |
| `src/SKILL.md`, `defaults/herdr.d.ts` | 9 and 12 × "Herdr" | agents | review case by case |
| `THIRD-PARTY-NOTICES:1` | "Herdr third-party notices" (from `scripts/notices.ts:48`) | every package | "OpTermix third-party notices" |
| `defaults/frame/settings/main.js:1080,1082` | "Not an official Herdr release", "Herdr's … servers" | About | keep (provenance) |

## 17. Repository and URL references

| Id | Occ | Files | Ship | Note | Target |
|---|---:|---:|---:|---|---|
| `<owner>/Herdr-REA` (old repository) | 16 | 10 | 0 | history docs and one test; `docs/GITHUB-WORKFLOW.md:5` has a keep mark | keep in history; never reuse the name (`docs/MILESTONE-09-PLAN.md:532`) |
| `<owner>/OpTermix` | 42 | 23 | — | `.wxs:35-36`, `NOTICE.md:6`, settings `REA_REPO` | met |
| `releases.herdr.dev` (core downloads), `media.herdr.dev`, `telemetry.herdr.dev`, `herdr.dev` | 51 (`releases.`) / 82 (all `herdr.dev`) | 21 / 33 | 6 | upstream servers; this build never calls telemetry or update (`defaults/frame/settings/main.js:1082`) | keep where provenance needs them |
| `github.com/herdrdev/herdr-app`, `…/herdr-core` | — | — | — | `NOTICE.md:12`, `docs/UPSTREAM-README.md:37,126` | keep (provenance) |

## 18. File names

21 tracked files outside `vendor/` and `docs/evidence/` carry an old name, plus the 108 files of
`crates/herdr-shell/` and 130 of `protocol/rea-protocol/` (`git ls-files | grep -i -E
'herdr|(^|[/_.-])rea([/_.-]|$)'`).

| Files | Shipped | Target |
|---|---|---|
| `src/rea.rs`, `src/rea_lost.rs`, `scripts/rea-env.{sh,ps1}`, `scripts/make-rea-icon.ps1` | the two `.rs` build in | rename optional (internal; M09 deferred, `docs/MILESTONE-09-PLAN.md:179`) |
| `protocol/rea-protocol/` (directory) | yes | `protocol/optermix-protocol/` with the crate |
| `crates/herdr-shell/`, `api/herdr.d.ts`, `api/released/herdr.d.ts`, `defaults/herdr.d.ts` | yes | keep (upstream) |
| `assets/icons/herdr-rea.{ico,png}` | not by the current packages (they use `optermix.*`) | delete candidate after a check of the legacy `scripts/package`, NOT CONFIRMED |
| `assets/icons/Herdr.icns`, `herdr-app.ico`, `herdr-ui-icon-clean.{png,svg}` | only by legacy upstream scripts (`scripts/package:68,76`, `scripts/install-windows.ps1:51`) | keep (upstream) |
| `defaults/frame/welcome/herdr.png` | yes: shown by the shipped `sheet-side` mod (`defaults/mods/sheet-side/main.js:34`) | review (upstream artwork in a renamed product; see LICENSE-ATTRIBUTION.md) |
| `defaults/frame/welcome/rea.png` | yes (holds the OpTermix mark, `docs/MILESTONE-09-PLAN.md:449`) | optional rename |
| `design/herdr-rea-*.{html,pdf,figcraft}` | no | keep (0.8.0 design records; allow-list `paths`) |
| `tests/fixtures/core-bin/herdr-core` | no | keep |

## 19. NOT CONFIRMED

- Which component "shell integration" (`optermix-shell`) means.
- herdr-core's socket and pipe names on Windows.
- Whether `assets/icons/herdr-rea.{ico,png}` are still read by any build path.
- ~~Whether `opx` collides with another program commonly installed on the target systems.~~ Checked 2026-12-16 (see BRAND-MIGRATION-PLAN.md section 7).
