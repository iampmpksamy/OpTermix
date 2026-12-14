# Platform parity matrix (OpTermix 0.12.0)

Milestone 11 audit, 2026-12-10. Repository at release v0.12.0 (commit `01311af7`), branch
`milestone/m11-architecture`. Written by reading source, workflows and recorded results.
**No test, build or container was run for it.** Status per feature, with its tests and recorded
outcomes, is in [FEATURE-EVIDENCE-MATRIX.md](FEATURE-EVIDENCE-MATRIX.md) (cited below as FEM with
its section number). This file compares the platforms side by side.

## How to read it

| Cell word | Meaning | Status label in FEM |
|---|---|---|
| **Yes** | Built and shipped in 0.12.0 on that platform | IMPLEMENTED AND VERIFIED or IMPLEMENTED BUT UNVERIFIED (see FEM) |
| **Partial** | Part of the capability exists there | PARTIALLY IMPLEMENTED |
| **Off** | Built, but a fresh install does not offer it until a switch is changed | DISABLED BY CONFIGURATION |
| **No** | Not built for that platform | NOT IMPLEMENTED |
| **None** | No client exists for that platform at all (section 1) | NOT IMPLEMENTED |
| **n/a** | The capability has no meaning there | — |

Columns: Web (the Angular app served by the Hub); Windows and Linux desktop (the GPUI app, with its
connector); macOS; Android phone and Android tablet (one APK); iOS; Wear OS; Headless agent (a
service on a server with no person at it); Hub (Docker): what the Hub itself serves or runs.

Short forms are those of FEM: GW `gateway/src`, CN `connector/src`, PR
`protocol/rea-protocol/src`, WEB `web/src/app`, KT `android/app/src/main/kotlin/com/optermix/app`,
ECO `defaults/frame/settings/ecosystem.js`, CI `.github/workflows/ci.yml`, ADR
`docs/ARCHITECTURE-DECISIONS.md`, AND `docs/ANDROID-APP.md`, M08R `docs/MILESTONE-08-RELEASE.md`,
M09 `docs/MILESTONE-09-PLAN.md`, M10 `docs/MILESTONE-10-PLAN.md`, RM `docs/MASTER-ROADMAP.md`,
DEP `deployment/self-host`, RW `.github/workflows/release-windows.yml`, SFP
`docs/SYNC-FEATURE-PARITY.md`, AOB `docs/ADVANCED-ORCHESTRATION-BACKLOG.md`.

Two switches decide most "Off" cells. **Desktop connections** need `REA_HUB_CONNECTORS=1`, which
both shipped deployment files leave off (`DEP/compose.yaml:45`;
`deployment/casaos/docker-compose.yml:46`), and then each desktop's own switches, which stay off
after pairing for typing, starting, files, Git and answers (`PR/wire_connector.rs:263`). **Phones
and tablets** need `REA_HUB_MOBILE=1`: off in `DEP/compose.yaml:48`, on in
`deployment/casaos/docker-compose.yml:49`. Android cells marked "Off" are therefore on in the
CasaOS file and off in the self-host file.

## 1. What ships for each platform

| Platform | Ships in 0.12.0 | Evidence |
|---|---|---|
| Web | Yes, served by the Hub | `gateway/src/main.rs:170-173`; browser specs in Chrome, Firefox and WebKit in CI (CI:336-345). Phones and tablets in the browser were checked in emulation only (M08R:533) |
| Windows desktop | Yes, MSI and ZIP, x64, unsigned | RW:1-2, :61-66; README:23-25; built and upgraded in CI (CI:673-760) |
| Linux desktop | Yes, `.deb` and `.tar.gz`, Ubuntu 24.04 x86-64, unsigned | CI:134-166; README:36-38 |
| macOS | **Nothing.** No workflow job runs on macOS: every `runs-on` is `ubuntu-24.04` or `windows-2022` (CI:32, :88, :199, :291, :307, :363, :409, :500, :603, :628, :685, :774, :890; RW:21, :79). No macOS packaging: `packaging/` holds `windows/` and `release-page/` only, Linux packages come from `scripts/package-linux.py`. "macOS is not shipped" (M09:421). The connector has no macOS key store (`CN/keystore/mod.rs:14-19`) and pairs only as Windows or Linux (`CN/pairing.rs:145`). `scripts/mac-sign` and `scripts/macos-entitlements.plist` came with the upstream import (commit `eefc9436`) and no workflow calls them | as stated |
| Android phone | Yes, APK for `arm64-v8a` and `armeabi-v7a`, sideloaded | `android/app/build.gradle.kts:31-37`; CI Android job (CI:887-955); "not on Google Play yet" (AND:26-27) |
| Android tablet | Yes, the same APK; a side rail in landscape | `KT/ui/Home.kt:66`, `:86`; device tests on an Android 14 tablet, recorded 2026-12-10 (M10:825-829) |
| iOS | **Nothing.** No Swift source, Xcode project or `Info.plist` is tracked outside `vendor/` (`git ls-files`, searched). No workflow job, no packaging. Roadmap: "Planned; after Wear" (RM:59). The web app in iPhone Safari was never checked (M08R:533) | as stated |
| Wear OS | **Nothing.** The Android build has one module, `:app` (`android/settings.gradle.kts`), with no Wear dependency (`android/app/build.gradle.kts`, searched). A written plan only (RM:58) | as stated |
| Headless agent | **Nothing.** No agent binary or package exists. The nearest part, `optermix-connector`, is built only inside the desktop packages (CI:121-125, :165), pairs only as kind `Desktop` after a person types a code (`CN/pairing.rs:146`), needs an OS key store or a chosen key file (`CN/keystore/mod.rs:1-13`, `:112`), and its autostart is per user, never installed by the packages (`CN/autostart.rs:1-11`) | as stated |
| Hub (Docker) | Yes, an image built on the Hub host, Linux only | DEP/Dockerfile; Compose smoke test in CI (CI:369-386); "Not pushed to a registry" (M10:690) |

## 2. The matrix

| # | Capability | Web | Windows desktop | Linux desktop | macOS | Android phone | Android tablet | iOS | Wear OS | Headless agent | Hub (Docker) | Notes and evidence |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| | **Getting connected** | | | | | | | | | | | |
| 1 | Get the apps | Yes: `/apps` page | Yes: Settings › Ecosystem | Yes: same | None | Yes: Settings | Yes: same | None | None | None | Yes: serves `/apps` | `WEB/app.routes.ts:48`; ECO:1257; `KT/core/Downloads.kt:8-12` |
| 2 | Sign in with the owner password | Yes | No: pairs instead | No: pairs instead | None | No, by decision | No, by decision | None | None | None | Yes: the account | FEM 1; "A code or a QR code only" (M10:714) |
| 3 | Pair this device with a code | n/a: signs in | Off: connections switch | Off: same | None | Off: phones switch | Off: same | None | None | None | Yes: routes | FEM 2; `CN/pairing.rs:146`; `KT/PairViewModel.kt:109` |
| 4 | Pair by QR code | Yes: shows the code | No | No | None | Off: scans | Off: scans | None | None | None | n/a | FEM 2; `WEB/ui/qr.ts:45`; `KT/ui/Scan.kt` |
| 5 | Approve or deny a pairing request | Yes, with step-up | No | No | None | No | No | None | None | None | Yes: routes | `GW/api_v2.rs:54-55`; desktops and phones pair only themselves (ECO:1081; ADR:328-329) |
| 6 | See and revoke devices | Yes | Partial: read-only, no phones | Partial: same | None | No | No | None | None | None | Yes: routes | FEM 2; ECO:1081; M10:627-629 |
| 7 | Remove this device ("Forget this Hub") | n/a: sign out | Off: when paired | Off: same | None | Off: when paired | Off: same | None | None | None | Yes: routes | FEM 2; `GW/api_v2.rs:57`, `:66` |
| 8 | More than one Hub per device | n/a | No | No | None | No | No | None | None | None | n/a | ECO:232; AND:117 |
| 9 | Sessions list, password change, sign out | Yes | n/a | n/a | None | n/a | n/a | None | None | None | Yes | FEM 1; `GW/api.rs:66-70` |
| 10 | Step-up before sensitive actions | Yes | n/a | n/a | None | Partial: route, no screen | Partial: same | None | None | None | Yes | FEM 1; M10:523 |
| 11 | App lock (device unlock first) | n/a | No | No | None | No | No | None | None | None | n/a | FEM 1; documents disagree: ADR:348 against M10:519-521 |
| | **Machines** | | | | | | | | | | | |
| 12 | See every machine with live state | Yes | Partial: read-only list | Partial: same | None | Yes: Machines tab | Yes: same | None | None | None | Yes: registry | FEM 3; ECO:1092; AND:56 |
| 13 | Add an SSH machine to the Hub | Yes | No | No | None | No | No | None | None | None | Yes: routes | FEM 3, FEM 5; AND:113 |
| 14 | Add an SSH machine to this device only | n/a | Yes: "Add machine" | Yes: same | None | No | No | None | None | None | n/a | FEM 5; `defaults/mods/machine-add/main.js` |
| 15 | Rename, change role, forget a machine | Yes | No | No | None | No | No | None | None | None | Yes | FEM 3; `GW/api_v2.rs:74` |
| 16 | Review and merge machine identities | Yes | No | No | None | No | No | None | None | None | Yes | FEM 3; `GW/api_v2.rs:75-86` |
| 17 | Machine diagnostics | Partial: summary | Yes: Diagnose | Yes: same | None | No | No | None | None | None | Partial: `/admin/info` | FEM 3; `defaults/frame/settings/main.js:806` |
| 18 | Offer this computer's terminals to other clients | n/a | Off: connector | Off: connector | None | n/a | n/a | None | None | None | Yes: own core, Hub-SSH | FEM 4 |
| 19 | Reach a desktop's own SSH machines from elsewhere | No | No | No | None | No | No | None | None | None | No: relay missing | FEM 4; ADR:295 |
| 20 | Work with no Hub (local mode) | No: offline banner | Yes | Yes | None | No | No | None | None | None | n/a | FEM 4; `WEB/ui/shell.html:67`; M10:715 |
| | **Spaces and terminals** | | | | | | | | | | | |
| 21 | Spaces and tabs of every machine, live | Yes | Partial: this computer | Partial: same | None | Yes: Spaces tab | Yes: same | None | None | None | Yes: sync | FEM 11; ECO:1092; AND:51-53 |
| 22 | Change the workspace (tabs, splits, rename, close) | Yes | Yes | Yes | None | No | No | None | None | None | Yes: route | FEM 11; `WEB/pages/space.html:37-69`; AND:114 |
| 23 | Watch a terminal | Yes | Partial: own; others in the browser | Partial: same | None | Yes | Yes | None | None | None | Yes: stream | FEM 6; ADR:288 |
| 24 | Take control and type | Yes | Yes: own; takes back | Yes: same | None | Yes: Line or Direct | Yes: same | None | None | None | Yes: lease | FEM 6; AND:64-70 |
| 25 | Special keys (Esc, Tab, Ctrl, arrows) | Partial: touch bar | Yes: keyboard | Yes: keyboard | None | Yes: keys row | Yes: same | None | None | None | n/a | `WEB/ui/terminal-view.html:43-53`; AND:69 |
| 26 | Resize or fit to this screen | Yes | Yes | Yes | None | No | No | None | None | None | Yes: controller only | FEM 6; AND:115 |
| 27 | Copy, paste, mouse | Partial: Paste button | Yes | Yes | None | No | No | None | None | None | n/a | `WEB/ui/terminal-view.html:55`; AND:115-116; web mouse NOT CONFIRMED |
| 28 | Find text in a terminal | Yes: search add-on | Yes | Yes | None | No: none found | No: same | None | None | None | n/a | `WEB/ui/terminal-view.ts:4`, `:96`; no search in `KT` (searched) |
| 29 | Start a terminal | Yes; desktops need `start` | Yes | Yes | None | No | No | None | None | None | Yes: route | FEM 6; `WEB/ui/launcher.ts:31`; AND:113 |
| | **Files and Git** | | | | | | | | | | | |
| 30 | Browse and preview files | Partial: no editor | Yes | Yes | None | No | No | None | None | None | Yes: `/workspace` only | FEM 7 |
| 31 | Edit a file | No | Yes: editor | Yes: editor | None | No | No | None | None | None | n/a | FEM 7; README:62-63 |
| 32 | Upload and download | Off: desktops only | n/a: local | n/a: local | None | No | No | None | None | None | Partial: desktop relay | FEM 7; `WEB/ui/panels.ts:25-26` |
| 33 | Git status and diffs | Yes | Yes | Yes | None | No | No | None | None | None | Yes | FEM 8 |
| 34 | Stage and commit | Off: `REA_GW_GIT_WRITE`, `git_write` | Yes; also discard | Yes; also discard | None | No | No | None | None | None | Off: read-only by default | FEM 8; `DEP/compose.yaml:58` |
| | **Agents** | | | | | | | | | | | |
| 35 | Start an agent | Yes; desktops need `start` | Yes: "+" menu | Yes: same | None | No | No | None | None | None | Yes: route | FEM 9; README:54 |
| 36 | Agent status and "Needs you" list | Yes: Agents page, Home | Partial: this window | Partial: same | None | Yes: cards, badge | Yes: same | None | None | None | Yes: memory inbox | FEM 9; SFP:233 |
| 37 | Approve or Deny with a button | Off: no release adapter | n/a: answer in terminal | n/a: same | None | No: refused | No: refused | None | None | None | Off: build feature | FEM 9; `CN/answers.rs:80-85`; `GW/mobile.rs:69-71` |
| 38 | Notifications | No | Partial: sound and toast | Partial: same | None | Yes: opt-in | Yes: tested here | None | None | None | n/a: no push | FEM 10 |
| 39 | Hand a task to another agent | No | Partial: Delegate dialog | Partial: same | None | No | No | None | None | None | No | `defaults/mods/delegate/main.js`; AOB:21 (AO-07) |
| | **Settings, records, updates** | | | | | | | | | | | |
| 40 | Shared preferences | Yes: edits them | Off: per-group choice | Off: same | None | No | No | None | None | None | Yes: store | FEM 12 |
| 41 | Light theme | No: dark only | Yes | Yes | None | No: one dark theme | No: same | None | None | None | n/a | `web/src/styles.css:70`; `KT/ui/Theme.kt:84` |
| 42 | Read the audit log | Partial: last 20 rows | No | No | None | No | No | None | None | None | Yes: writes it | FEM 13 |
| 43 | Updates | Yes: with the Hub image | Partial: Check GitHub, manual MSI | Partial: same, manual `.deb` | None | No: manual APK | No: same | None | None | None | Partial: `install.sh` by hand | FEM 18 |
| 44 | Languages other than English | No | No | No | None | No | No | None | None | None | n/a | No translation files found (only `res/values` on Android; no i18n in web or desktop) |

Not in any row because no platform has it: organizations, clients, users and roles, invitations,
an SSH credential vault, command auditing, session recording, an orchestrator, NAS management,
knowledge search and MCP (FEM, "Required by the vision, not present").

## 3. Parity gaps that matter most for "add a machine once, reach it everywhere"

In order of how much each one blocks the principle of the master prompt (section 2):

| # | Gap | Effect today | Evidence | Target |
|---|---|---|---|---|
| 1 | A machine can be added to the Hub only from the web | A machine added on a desktop lives in that desktop's own core; the Hub sees it only as a "sighting". Acceptance tests 1 and 2 cannot pass | rows 13, 14; FEM 3 (last row) | M14, M24, M25 |
| 2 | A desktop's own SSH machines cannot be reached through the Hub | The same server must be added twice (once per desktop, once on the Hub), and the Hub needs its own SSH access | row 19; ADR:295 | M16 |
| 3 | Desktop connections are off in both shipped deployment files | In a default install no paired desktop's terminals reach the web or Android, and after pairing each desktop allows only view and arrange | `DEP/compose.yaml:45`; `deployment/casaos/docker-compose.yml:46`; `PR/wire_connector.rs:263` | M16, M17 |
| 4 | No SSH credentials are handled by the product | Hub-SSH works only with keys placed by hand in the container; nothing set up once can be reused from other devices (acceptance test 4) | FEM 5 ("SSH credentials for Hub-SSH machines") | M15 |
| 5 | The desktop app cannot show other machines' terminals | It opens them in a browser instead (acceptance test 27) | row 23; ADR:288 | M24 |
| 6 | No headless agent | A server with no desktop session joins only as a Hub-SSH machine; there is no outbound enrollment (acceptance test 5) | section 1; FEM vision table | M16 |
| 7 | Machine edits and identity review only on the web | Desktop and Android show the list read-only (acceptance test 3) | rows 12, 15, 16 | M14 |
| 8 | Android can watch and type but not start, arrange, browse files or use Git | Continuing a session from the phone works; starting or managing one does not (acceptance test 7 is half met) | rows 22, 29-35; AND:109-117 | M25 |
| 9 | No macOS, iOS or Wear OS client | Three of the ten platforms in the vision have no client; iPhone Safari is unchecked | section 1 | M25, M27 |
| 10 | Sync is not durable and web and Android keep nothing offline | A Hub restart means a full resync; nothing waits across a reload (acceptance tests 20, 28) | FEM 11; ADR:291-292 | M14 |
| 11 | One Hub per device | A person with two Hubs (home and a client) must forget one to use the other | row 8 | M25 |

## 4. What is intentionally different per platform

These differences are recorded decisions or security rules, not gaps. They should survive the
parity work unless the owner changes the decision.

| Difference | Platforms | Reason as recorded | Evidence |
|---|---|---|---|
| Apps never take a password; they pair with a code or a QR code | Desktop, Android (and later iOS, Wear OS) | Owner decision | M10:714 |
| Stand-alone mode is a desktop choice; a phone or tablet always needs a Hub | Desktop against Android | Owner decision | M10:715 |
| A phone reaches only a fixed list of routes; everything else is refused | Android | Deny by default; adding a route is a security decision (ADR-21) | `GW/mobile.rs:50-76` |
| A phone always opens a terminal watching, takes control only on a tap, and gives the lease back when it leaves | Android | Avoid taking a terminal by accident; never control again by itself | `KT/HomeViewModel.kt:272`, `:389-397`; M10:460-463 |
| Only the controller sizes the terminal; watchers keep it as it is | All clients | A watcher must not reflow someone else's screen | `GW/attach_v2.rs:11-13` |
| A paired desktop's own switches are the last word, and the Hub never writes them | Desktop | Consent stays on the machine | FEM 4 (consent policy); `PR/wire_connector.rs:263` |
| Git is read-only on Hub-owned machines unless the Hub's setting names them | Hub, Web | Owner decision 2026-11-28 | M08R:369-378 |
| Approve or Deny is refused for phones; you answer in the terminal after taking control | Android | Answers only on the holder's own control stream | `GW/mobile.rs:69-71`; `GW/agents.rs:19-28` |
| Notifications on Android come from one listening connection, not a push service | Android | No outside account or service; the owner will look at push later | M10:48 |
| The locked screen shows only "An agent needs you" | Android | The agent's words stay private | AND:83-85 |
| Typed input, prompts, approvals, file writes and commits are never queued or replayed | All clients | Product rule since M08; prompt section 11 keeps it | FEM 6 ("Typed input is never queued or replayed"); SFP:257-263 |
| The Hub has no screen of its own; the web app is its screen | Hub | One server, served same-origin | `gateway/src/main.rs:170-173` |

## 5. NOT CONFIRMED in this file

- Mouse input in the web terminal (row 27).
- Whether the Android app reads shared preferences at all (FEM 12).
- Whether the desktop Agents panel shows anything from other machines (FEM 9).
- How the web app behaves in iPhone Safari or as an installed PWA (M08R:533).
- Whether the desktop app can be built on macOS from this tree: no build was tried, and no
  workflow tries it.
