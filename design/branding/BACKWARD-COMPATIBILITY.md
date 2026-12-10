# OpTermix backward compatibility register (Milestone 11, stage B)

What an installed OpTermix (or a 0.8.0 Herdr REA install being upgraded) relies on today, how
each old name keeps working, for how long, and which test proves it. Tree: branch
`milestone/m11-architecture`, HEAD `860013dc` (release v0.12.0 plus stage A). Planned changes are
in `BRAND-MIGRATION-PLAN.md`; identifier counts in `BRAND-NAMESPACE-INVENTORY.md`.

No test was run for this register. Outcomes are quoted with their record and date. "No recorded
outcome" means none was found. Status words follow the M11 rules: IMPLEMENTED AND VERIFIED needs a
named test or recorded evidence.

Mechanism kinds used below: **kept** (the old name is still the name), **move** (a one-time
migration to the new name), **link** (a file-system link from the old path), **detect** (the
installer or program finds the old name and replaces it), **fallback** (the old name is used when
the new one is impossible), **dual** (both names accepted).

## 1. Installation directories

| Item | Old / current | Defined at | Mechanism | Honoured until | Proving test | Status |
|---|---|---|---|---|---|---|
| Linux program folder | `/opt/herdr-rea` → `/opt/optermix` | `scripts/package-linux.py:35,40` | link: `/opt/herdr-rea/{herdr-rea,herdr-rea-connector}` and `/opt/herdr-rea/core/{hc,herdr-core}` to the new files (`:51-58`); file links, not a folder link, because dpkg cannot replace a folder without maintainer scripts (`:49-50`) | code: "one release" (`package-linux.py:12,37`); docs: "removed in 1.0" (`docs/LINUX-PRODUCT-IDENTITY.md:18`, `docs/MILESTONE-09-PLAN.md:280`). Still shipped in 0.12.0. The two disagree | `scripts/test_linux_packaging.py:53` (not in CI, `design/audit/TECHNICAL-DEBT.md:163`); CI `desktop-linux` checks the link list (`.github/workflows/ci.yml:147-159`); M09 gate 10 reboot gap through the link: PASS (simulated), recorded 2026-12-08, `docs/MILESTONE-09-PLAN.md:680` | IMPLEMENTED AND VERIFIED (Linux, simulated reboot) |
| Linux commands | `/usr/bin/herdr-rea`, `/usr/bin/herdr-rea-connector` | `package-linux.py:56-57` | link | as above | as above | IMPLEMENTED AND VERIFIED |
| Hub image paths | `/opt/herdr-rea/herdr-rea-gateway`, `/opt/herdr-rea/core/*` → `/opt/optermix/*` | `deployment/self-host/Dockerfile:43-48` | link, "for one release" | not stated beyond "one release"; still in 0.12.0 | M09 S7 drill 33/0, recorded 2026-12-05 (`docs/MILESTONE-09-PLAN.md:661`) | IMPLEMENTED AND VERIFIED |
| Windows folder | `%LOCALAPPDATA%\Programs\Herdr REA` → `…\Programs\OpTermix` | `packaging/windows/OpTermix.wxs:41,74` | detect: MajorUpgrade (same UpgradeCode) removes the old product and its folder; AppSearch finds the old connector to stop it (`.wxs:73-76,113`) | while the 0.8.0 → current MSI upgrade is supported (no end date) | M09 gate 6: 26 pass, 0 fail on the CI Windows runner, recorded 2026-12-08 (`docs/MILESTONE-09-PLAN.md:676`) | IMPLEMENTED AND VERIFIED (runner only; a person's Windows: no recorded outcome) |
| Windows: a running 0.8.0 core | `…\Herdr REA\core\hc.exe` | `.wxs:83-132` | moved aside to `%LOCALAPPDATA%\OpTermix\legacy-core` (`.wxs:101-110`), never closed; no reboot prompt (`:131-132`) | same | gate 12 PASS, recorded 2026-12-08 (`docs/MILESTONE-09-PLAN.md:682`) | IMPLEMENTED AND VERIFIED (runner) |
| tar.gz / ZIP | portable | `docs/MILESTONE-09-PLAN.md:346-347` | none: extracted anywhere new; the home move and autostart replacement do the rest | — | `upgrade.sh` device t (0.8.0 tar.gz), recorded in the 93/0 run 2026-12-08 | IMPLEMENTED AND VERIFIED (Linux) |

## 2. Package identifiers and upgrade codes

| Item | Value | Defined at | Mechanism | Honoured until | Proving test | Status |
|---|---|---|---|---|---|---|
| deb package | `herdr-rea` → `optermix` | `package-linux.py:34,39,265` | `Conflicts`, `Replaces`, `Provides: herdr-rea`: one `apt install` removes the old package and installs the new one | no end date | CI `desktop-linux` greps the three fields (`ci.yml:147-149`); gate 5 apt leg 93/0, recorded 2026-12-08 | IMPLEMENTED AND VERIFIED |
| MSI UpgradeCode | `8AED3FF3-41EA-4313-A2B6-4A0A803D9E62` | `OpTermix.wxs:24`; `MajorUpgrade` `:29` (`Schedule="afterInstallExecute"`) | kept | forever (owner decision 3, `docs/MILESTONE-09-PLAN.md:751`) | `ci.yml:243` greps it; gate 6 | IMPLEMENTED AND VERIFIED |
| Start-menu shortcut component | new GUID `1B418A7C-…` | `.wxs:50-52` | new on purpose so the old product's uninstall removes its own shortcut | — | gate 6 (one entry, old shortcut gone) | IMPLEMENTED AND VERIFIED (runner) |
| Android application id | `com.optermix.app` | `android/app/build.gradle.kts:28` | no predecessor; permanent after the first Play upload (`docs/android/RESERVED-IDS.md:14`) | forever | same signing key across 0.10.0–0.12.0: tablet upgraded in place over adb, recorded 2026-12-10 (`docs/MILESTONE-10-PLAN.md:895`) | IMPLEMENTED AND VERIFIED |
| npm, crates | `herdr-rea-web` → `optermix-web`; `herdr-rea-connector` → `optermix-connector`; `herdr-rea-gateway` → `optermix-hub` | manifests | renamed; private, not published | — | builds | IMPLEMENTED |
| Desktop Rust package | `herdr-app` | `Cargo.toml:12` | kept (upstream) | — | — | kept |

## 3. Service names

| Item | Old → new | Defined at | Mechanism | Honoured until | Proving test | Status |
|---|---|---|---|---|---|---|
| systemd user unit | `herdr-rea-connector.service` → `optermix-connector.service` (+ `default.target.wants` link) | names: `connector/src/paths.rs:28,30`; paths `connector/src/autostart.rs:199-209`; replacement `migrate_legacy` `:494` | detect + replace on every connector command until it succeeds (`connector/src/cli.rs:167`); only units with the connector's marker or 0.8.0's exact `Name=`/`Exec=` shape; no `daemon-reload` when running as the 0.8.0 unit itself (`docs/MILESTONE-09-PLAN.md:285-301`) | the code stays until removed; plan: 1.0 | `connector/tests/autostart_legacy.rs:122,160,183,202` (4 tests); gate 5 (Linux CI 93/0, 2026-12-08) | IMPLEMENTED AND VERIFIED |
| XDG autostart | `herdr-rea-connector.desktop` → `optermix-connector.desktop` | same | same | same | `autostart_legacy.rs:183`; device t of `upgrade.sh` | IMPLEMENTED AND VERIFIED |
| Windows Run value | `HerdrREAConnector` → `OpTermixConnector` | `autostart.rs:596,607`; replacement `:668` | detect + replace when the app first starts the 0.9+ connector; between the MSI upgrade and that start the old value points to a removed file (a known one-time gap, `docs/MILESTONE-09-PLAN.md:280-283`) | same | gate 6 (runner, 26/0) | IMPLEMENTED AND VERIFIED (runner) |
| Entries of non-default homes (`-<tag>` suffix) | left alone, reported by `autostart status` (`legacy` field) | `autostart.rs:477,660` | report only | — | `autostart_legacy.rs:202` | IMPLEMENTED AND VERIFIED |
| Owner target `optermix-connector.service` | already the name | — | — | — | — | met |

## 4. Configuration files and folders

| Item | Old / current | Defined at | Mechanism | Honoured until | Proving test | Status |
|---|---|---|---|---|---|---|
| App home | `~/.config/herdr-rea` → `~/.config/optermix` (also `$XDG_CONFIG_HOME/…`, and `%USERPROFILE%\.config\…` on Windows) | `crates/optermix-migrate/src/lib.rs:32,34`; `locate` `:96`; `migrate` `:328`; called first in `main` (`src/rea.rs:72-82`) and in the connector (`connector/src/cli.rs`) | move: atomic rename; copy + verify when rename fails, the old folder kept as `herdr-rea.migrated-<stamp>` (`lib.rs:51`); fallback: the old folder is used in place while an old window or connector holds it (`docs/MILESTONE-09-PLAN.md:201-218`); record `migrated-from.json` (`lib.rs:41`) | the move code has no end date; the plan proposes keeping it past 1.0 (cheap) | `crates/optermix-migrate/src/tests.rs`: 37 tests (for example `legacy_only_is_renamed_with_the_tag_pinned` `:193`, `an_open_old_window_defers_the_move` `:451`, `rollback_by_the_documented_steps_finds_the_same_tag` `:654`); recorded 36 pass, 0 fail on `96c5fa8`, 2026-12-05 (`docs/MILESTONE-09-PLAN.md:657`); the test count has grown by one since (no recorded outcome for 37) | IMPLEMENTED AND VERIFIED (Linux); Windows sharing-violation case: CI only, gate 8 says open (`docs/MILESTONE-09-PLAN.md:678`) |
| Explicit home `HERDR_APP_HOME` / `--home` | used as given, never moved, never pinned | `lib.rs:77`; `src/mods.rs:64-72` | kept | — | `explicit_home_migrates_nothing_and_gets_no_pin` (`tests.rs:178`); gate 7 6/0, recorded 2026-12-08 | IMPLEMENTED AND VERIFIED |
| Files inside the home (`settings.json`, `keys.json`, layouts, mods, `data/rea-programs.json`, `connector/*`) | names unchanged | `docs/MILESTONE-09-PLAN.md:109-110` | kept | — | gate 5: byte-identical after the move (CI 93/0) | IMPLEMENTED AND VERIFIED |
| Rollback to 0.8.0 | `mv ~/.config/optermix ~/.config/herdr-rea` and delete `home_tag.pinned` | `docs/MIGRATION-GUIDE.md:354-403` | documented steps | — | gate 9 PASS (Linux CI 93/0, Windows 26/0), recorded 2026-12-08 | IMPLEMENTED AND VERIFIED |
| Hub data folder | `REA_GW_DATA` (default `data`; `/data` in the image) | `gateway/src/config.rs:165`, `Dockerfile:54` | kept | — | drills | kept |

## 5. Environment variables

| Item | Defined at | Mechanism | Honoured until | Proving test | Status |
|---|---|---|---|---|---|
| 20 Hub variables `REA_GW_*`, `REA_HUB_*` | `gateway/src/config.rs:61,147-180`; `gateway/src/main.rs:196,221,245` | kept; **no `OPTERMIX_*` alias exists** | owner decision 6 (`docs/MILESTONE-09-PLAN.md:755`): "Revisit at 1.0" (`:169`) | `gateway/src/config.rs` unit tests (parsing); the drills run with the CasaOS settings (`scripts/m10-upgrade-drill.sh:1-3`) | kept |
| Compose and script variables `REA_UID`, `REA_VERSION`, `REA_IMAGE`, `REA_PROJECT`, `REA_PORT`, … (13) | `deployment/self-host/compose.yaml`, `.env.example`, `install.sh`, `backup.sh` | kept; rollback uses `REA_IMAGE=herdr-rea-gateway REA_VERSION=0.8.0` (`.env.example:38-42`) | same | M09 S7 drill (rollback), recorded 2026-12-05 | kept |
| `HERDR_*` (upstream herdr-app's) | e.g. `crates/optermix-migrate/src/lib.rs:77`, `src/main.rs:181,308` | kept | no plan to change | — | kept |
| `HC_*` (herdr-core's) | `src/rea.rs:178`, `connector/src/core_link.rs:408,426-427` | kept | no plan to change | — | kept |
| `OPTERMIX_*` | `android/app/build.gradle.kts:45-47` (build signing only) | — | — | — | NOT IMPLEMENTED as a runtime namespace |

## 6. Socket paths

| Item | Defined at | Mechanism | Honoured until | Proving test | Status |
|---|---|---|---|---|---|
| Desktop control socket `<home>/herdr-app.sock` | `src/control.rs:16`; the migration also probes it in the old home to see whether a 0.8.0 window is open (`crates/optermix-migrate/src/lib.rs:53`, `src/rea.rs:56-65`) | kept (upstream name); the path follows the home | — | `unix_a_live_socket_defers_and_a_stale_one_does_not` (`tests.rs:469`) | IMPLEMENTED AND VERIFIED |
| herdr-core sockets `$XDG_RUNTIME_DIR/herdr-core/<session>.sock` | made by herdr-core; documented `docs/LINUX-PRODUCT-IDENTITY.md:94` | kept: the path depends on the session name, which is kept (section 7) | — | gate 5: a terminal started before the upgrade still runs (CI 93/0) | kept; Windows pipe names NOT CONFIRMED |
| Hub container runtime dir `/run/rea` | `Dockerfile:35,52` | kept | — | drills | kept |

## 7. Session identifiers

| Item | Value | Defined at | Mechanism | Honoured until | Proving test | Status |
|---|---|---|---|---|---|---|
| Desktop and connector core session | `herdr-rea` | `src/rea.rs:36,177-181`; `connector/src/core_link.rs:408`; MSI README `build-msi.ps1:24,72` | kept (owner decision 5, `docs/MILESTONE-09-PLAN.md:754`) | forever | `m09_identity_names_optermix_and_keeps_the_compat_ids` (`src/rea.rs:246`); gate 5 and gate 12 (terminal survives) | IMPLEMENTED AND VERIFIED |
| Hub core session | `herdr-rea-web` | `gateway/src/config.rs:158`; CasaOS `docker-compose.yml:40`; `compose.yaml:41` | kept | forever | M09 drill; M10 drills (same session after upgrade) | IMPLEMENTED AND VERIFIED |
| Reserved-session guard | `default`, `herdr-rea`, `herdr-rea-web`, case-insensitive | `protocol/rea-protocol/src/hc.rs:49,64` | kept | — | `connector/src/core_link.rs:551` (bad names incl. case variants) | IMPLEMENTED AND VERIFIED |
| Browser sign-in cookie | `__Host-rea_session` (secure) / `rea_session` | `gateway/src/config.rs:184-186` | kept | — | `cookies_are_found_by_exact_name` (`gateway/src/api.rs:795`); M10 drills: "the old session still valid" (`docs/MILESTONE-10-PLAN.md:893`) | IMPLEMENTED AND VERIFIED |
| Browser client id and view state | `rea.client_id`, `rea.tabs.v1`, `rea.view.v1` | `web/src/app/core/ids.ts:33,35`, `local-view.ts:7` | kept | — | gate 14 (partial): a tab kept its client id and view across the Hub upgrade, recorded 2026-12-08 (`docs/MILESTONE-09-PLAN.md:684`); installed PWA not covered | IMPLEMENTED BUT UNVERIFIED for an installed PWA |
| PWA identity | manifest `id: "/"` | `web/public/manifest.webmanifest` (`docs/MILESTONE-09-PLAN.md:441`) | kept stable while name and icons changed | — | gate 14 partial | PARTIALLY IMPLEMENTED (proof) |

## 8. Paired devices and keys

| Item | Defined at | Mechanism | Honoured until | Proving test | Status |
|---|---|---|---|---|---|
| Desktop device key, Linux | Secret Service `application='herdr-rea-connector'`, `hub_id`, `home_tag`, `slot` (`connector/src/keystore/mod.rs:35`, `secret_service.rs:12`) | kept; the moved home keeps its old tag through `connector/home_tag.pinned` (`lib.rs:39`; `connector/src/paths.rs:83-91`), so the same items are found and **no secret is copied** | forever | `m09_keystore_ids_stay` (`keystore/mod.rs:232`); `the_pinned_home_tag_keeps_the_0_8_0_tag` (`paths.rs:314`); gate 5 (same device, no re-pair) | IMPLEMENTED AND VERIFIED |
| Desktop device key, Windows | Credential Manager `herdr-rea-connector/<hub_id>/<home_tag>/<slot>`, UserName `herdr-rea-connector` (`mod.rs:38-42`) | kept, same pin | forever | gate 6: targets, last-written time and secret unchanged (runner 26/0) | IMPLEMENTED AND VERIFIED (runner) |
| File key store `device.key` (opt-in) | `home_tag` field; a mismatch reads as empty (`docs/MILESTONE-09-PLAN.md:114`) | kept, same pin | forever | NOT CONFIRMED which test covers the file store across the move | IMPLEMENTED BUT UNVERIFIED |
| Item labels: "OpTermix device key"; 0.8.0 items keep "Herdr REA device key" until rewritten | `mod.rs:68` | labels are not lookup keys | — | `m09_labels_name_optermix_and_slot_names_stay` (`mod.rs:219`) | IMPLEMENTED AND VERIFIED |
| Pairing record `<home>/connector/device.json` (`hub_id`, `device_id`) | `docs/MILESTONE-09-PLAN.md:110` | moves with the home | — | gate 5 (same ids) | IMPLEMENTED AND VERIFIED |
| Hub identity | `hub.key` beside `gateway.db`; the Hub refuses a key that does not match the database (`gateway/src/db.rs:313`) | kept | forever | M10 drills: `hub.key` byte-identical, same fingerprint (`docs/MILESTONE-10-PLAN.md:893`) | IMPLEMENTED AND VERIFIED |
| Phone and tablet key: Android Keystore alias `optermix-hub-device-key` | `android/.../device/DeviceKey.kt:64` | no predecessor | — | in-place upgrade 0.11.0 → 0.12.0 on the tablet, recorded 2026-12-10 | IMPLEMENTED AND VERIFIED |
| Sandboxes (explicit `--home`): never pinned, never share a tag | `crates/optermix-migrate/src/lib.rs` (explicit home rule) | — | — | `explicit_sandbox_homes_never_share_a_tag` (`tests.rs:667`); gate 7 6/0 | IMPLEMENTED AND VERIFIED |

## 9. SSH configurations

| Item | Defined at | Mechanism | Honoured until | Proving test | Status |
|---|---|---|---|---|---|
| Hub's SSH config, keys and known_hosts | the system OpenSSH of the container user `rea` (`gateway/src/hostkey.rs:4`), whose home `/home/rea` is the `home` volume (`compose.yaml:61`; CasaOS bind `/DATA/AppData/herdr-rea/home` → `/home/rea`, `docker-compose.yml:67-68`) | kept: user, home path and bind source unchanged since 0.8.0 | as long as the user name and bind stay | M09 drill and live upgrade kept the folder (`docs/MILESTONE-09-PLAN.md:683`); no test checks the SSH files by name | IMPLEMENTED BUT UNVERIFIED (for SSH files specifically) |
| The person's `~/.ssh` on a desktop | not touched by any rename; the connector refuses `.ssh` as a start root (`connector/src/policy.rs:352,382` tests) | — | — | the M09 harness compares it is untouched (`scripts/m09/upgrade.sh:45-47`) | kept |
| Machine records (SSH alias, host, host-key fingerprint) | Hub database (`machines` table from `gateway/src/db.rs:84`) | kept with the database | — | drills | kept |

## 10. Docker volumes and data paths

| Item | Defined at | Mechanism | Honoured until | Proving test | Status |
|---|---|---|---|---|---|
| CasaOS app id `herdr-rea`, container `herdr-rea-gateway`, network `herdr-rea_hub` | `deployment/casaos/docker-compose.yml:18,21,127-128,149` | kept (owner decision 4, `docs/MILESTONE-09-PLAN.md:752`) | until the owner moves it (plan G7) | live upgrades 0.9.0–0.12.0 on the same app, latest recorded 2026-12-10 (`docs/MILESTONE-10-PLAN.md:894`) | IMPLEMENTED AND VERIFIED |
| CasaOS data `/DATA/AppData/herdr-rea/{data,home,workspace}` | `docker-compose.yml:64,67,70` | kept | same | same | IMPLEMENTED AND VERIFIED |
| Self-host project `herdr-rea` and volumes `herdr-rea_{data,home,workspace,caddy}` | `.env.example:9`; `compose.yaml:13,91-95` | kept default; `compose.yaml:13` requires a project name so a plain `docker compose` cannot pick another | until the owner changes it | no recorded outcome of a self-host upgrade on a real install; the drills use CasaOS settings | IMPLEMENTED BUT UNVERIFIED |
| Image name `herdr-rea-gateway:<v>` → `optermix-hub:<v>-uid<uid>`; rollback by `REA_IMAGE` | `compose.yaml:30`; `.env.example:38-42` | dual through `REA_IMAGE` | while 0.8.0 rollback is supported | M09 S7 drill rollback, recorded 2026-12-05 | IMPLEMENTED AND VERIFIED |

## 11. Databases

| Item | Defined at | Mechanism | Honoured until | Proving test | Status |
|---|---|---|---|---|---|
| Hub database `gateway.db` | `gateway/src/db.rs:26` | name kept; schema migrates forward with a copy first (`db.rs:298`, backup name `gateway-v<n>-<stamp>.db`, `:383`); a newer schema is refused (`:293`) | — | M10 drills: schema 2 → 3 and back by the pre-upgrade copy (`scripts/m10-upgrade-drill.sh:17-24`); 0.11.0 → 0.12.0 23/0, recorded 2026-12-10 | IMPLEMENTED AND VERIFIED |
| SQLite → PostgreSQL (master prompt §14–15) | — | — | — | — | DESIGN ONLY (outside this register) |
| Core documents `herdr-app`, `rea.control`; labels `rea.*`, `herdr.*` | `protocol/rea-protocol/src/lib.rs:62,64`; `labels.rs:8-28` | kept; the legacy `rea.client` value `web` is still read (`labels.rs:28`) | forever | protocol tests and 0.8.0 fixtures (`protocol/rea-protocol/fixtures/**`, allowed as "wire-format fixtures of 0.8.0 peers", `scripts/name-check.allow.json:69-71`) | IMPLEMENTED AND VERIFIED (by fixtures) |

## 12. Protocol versions

| Item | Defined at | Mechanism | Honoured until | Proving test | Status |
|---|---|---|---|---|---|
| `rea-connector.v1`, `rea-sync.v1`, `rea-terminal.v2`, `rea-mobile.v1` | `protocol/rea-protocol/src/lib.rs:52-60`; announced in `GET /api/v2/hub` (`gateway/src/api_v2.rs:264`) | kept on the wire (master prompt §8: no cosmetic change) | forever unless a new version is technically justified | M09 gate 11: 0.8.0 and 0.9.0 connectors and Hubs in every pairing, sync, attach and Needs You, PASS (Linux), recorded 2026-12-05/08 (`docs/MILESTONE-09-PLAN.md:681`) | IMPLEMENTED AND VERIFIED (Linux) |
| `rea-terminal.v1` (0.8.0 web clients) | `gateway/src/ws.rs:42` | dual: old version still served | not stated | NOT CONFIRMED which test still exercises v1 | IMPLEMENTED BUT UNVERIFIED |
| Signed-string contexts (connector and mobile) | `protocol/rea-protocol/src/auth.rs:24-68`, `auth_mobile.rs:31-61`; Android mirror `core/Wire.kt:77-99` | kept | forever | `protocol/rea-protocol/tests/auth_vectors.rs` pins them (re-bless only with `REA_PROTOCOL_BLESS`, `:3`) | IMPLEMENTED AND VERIFIED (by vectors; last run: no recorded outcome for 0.12.0 found) |
| Auth schemes `Rea-Device`, `Rea-Mobile` | `gateway/src/api.rs:120`; `wire_mobile.rs:18` | kept; case-insensitive | forever | `wire_mobile.rs:531` | IMPLEMENTED AND VERIFIED |
| Version negotiation | WebSocket subprotocol header; the Hub's `protocols` list | exists for choosing among names a peer offers; no second version of any current protocol exists to negotiate between | — | — | PARTIALLY IMPLEMENTED (no dual-version case exists) |

## 13. Gaps

1. The compat links have two stated lifetimes ("one release" in code, "removed in 1.0" in docs)
   and both are past or undated; 0.12.0 ships them.
2. No `OPTERMIX_*` runtime alias exists; the owner's `OPTERMIX_*` target has no compatibility
   path yet.
3. Self-host upgrades are proven only through the CasaOS-shaped drill; no recorded outcome for a
   real self-host `.env` with a custom `REA_PROJECT`.
4. The M09 upgrade harnesses still start from 0.8.0 only. No harness starts from 0.9–0.11 on the
   desktop side (the Hub drill does). A rename in a later release would need the 0.12.x desktop
   packages as an "old" input.
5. Harness version patterns accept only `0.x` (`scripts/m09/upgrade.sh:63`, `upgrade.ps1:44`).
6. The file key store, `rea-terminal.v1` and the Hub's SSH files have no named test across an
   upgrade.

## 14. NOT CONFIRMED

- herdr-core's Windows pipe names and whether they depend on the session name.
- Which test covers the file key store (`device.key`) across the home move.
- Which test still exercises `rea-terminal.v1`.
- Whether `auth_vectors.rs` ran on the 0.12.0 tree: the CI job that runs the protocol crate's
  tests was not identified job by job.
