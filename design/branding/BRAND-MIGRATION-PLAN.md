# OpTermix brand migration plan (Milestone 11, stage B)

Status: DESIGN ONLY. Nothing here is implemented, and nothing is renamed in Milestone 11
(`design/ARCHITECTURE-DECISIONS.md:19`, SD-5). The identifiers, counts and file references are in
`BRAND-NAMESPACE-INVENTORY.md` (called "the inventory" below); what an installed system relies on
today is in `BACKWARD-COMPATIBILITY.md`. No test was run for this plan.

## 1. Rules this plan follows

1. **Add before remove.** Every rename first adds the new name beside the old one. The old one is
   removed only in a later release, and only after an upgrade test from every supported old
   version passes without it.
2. **One reader, one order.** Where both names can be given (environment variables, mod module),
   the new name is read first, the old second. If both are set and differ, the program refuses to
   start and names both (the rule already written in `docs/MILESTONE-09-PLAN.md:517-522`).
3. **Persistent ids that someone else holds are not renamed for branding.** Key-store attributes,
   signed-string contexts, wire protocol names, cookie and storage names, core session names,
   labels inside cores, the MSI UpgradeCode, the Android application id and the Hub's data files
   stay. A new protocol name comes only with a new protocol version that has a technical reason,
   is negotiated, and is tested against the old version.
4. **Upstream names stay where upstream owns them**: the `herdr-app` Rust package, the
   `herdr-shell` crate, the `"herdr"` mod module and `herdr.d.ts`, `herdr-app.sock`, `HERDR_*`
   variables, `herdr-core` / `hc`, `HC_*`, `OSC 7501`, `herdr.*` labels, `releases.herdr.dev`.
   Renaming them would make each upstream sync touch more files. The `HERDR REA` code markers stay
   (`scripts/name-check.allow.json:160-181`).
5. **User-owned things are never renamed automatically**: the person's project folders and
   repositories, a self-host `.env`, a CasaOS app, a Compose project, a paired device.
6. **The owner approves each release that changes a name**, and each live change (CasaOS) is a
   separate approved step, as in M09 (`docs/MILESTONE-09-PLAN.md:471`).

## 2. Groups, order and dual-name period

Release labels: **R1** is the first release after M11, **R2** the one after, **1.0** the planned
1.0 release. No dates are proposed. Risk: LOW = no state outside the build changes; MEDIUM = an
installed system's configuration or launchers are involved, but an automatic fallback exists;
HIGH = data, identity or a running session can be lost, or no transparent path exists.

### G1. Internal code names (no persisted state)

| Rename | Steps | Dual period | Risk |
|---|---|---|---|
| Crate `rea-protocol` → `optermix-protocol` (folder `protocol/optermix-protocol/`) | 1. rename package; dependents use `optermix-protocol` (the Hub, connector and desktop already name it as a path dependency). 2. update the CI paths, `scripts/m09/upgrade.sh:66-67`, `upgrade.ps1:45` (`$ours`), fixture paths cited by Android and web tests. 3. regenerate the three lock files that list it. | none needed: nothing outside the build stores the crate name | LOW: compile-time only, but about 80 files and 3 lock files change |
| Root npm `herdr-app-scripts` → `optermix-scripts` | edit `package.json:2` | none | LOW: private, no consumers |
| Angular selector prefix `rea-` | optional; 23 component files | none | LOW: invisible; churn only |
| `src/rea.rs`, `src/rea_lost.rs`, `rea-env.*`, `make-rea-icon.ps1` | optional | none | LOW: internal; M09 deferred it on purpose (`docs/MILESTONE-09-PLAN.md:179`) |
| `herdr-app` package, `herdr-shell` crate | **not renamed** (rule 4) | — | would be MEDIUM: every upstream sync conflicts |

### G2. Programs and the CLI

| Rename | Steps | Dual period | Risk |
|---|---|---|---|
| Desktop program `optermix` → `optermix-desktop` | 1. stage the cargo output as `optermix-desktop(.exe)`. 2. deb: `/usr/bin/optermix` stays as a link to it; MSI: the Start-menu shortcut targets the new file (`packaging/windows/OpTermix.wxs:56`); `CloseApplication` lists both names. 3. the window app id `optermix` and `optermix.desktop` **do not change** (they are not the program name; a change drops every dock pin, `docs/android/RESERVED-IDS.md:19`). | `optermix` link until 1.0 | MEDIUM: launchers, scripts and agents call `optermix`; Windows has no link |
| `--version` text `herdr-app <v> (OpTermix)` → `optermix-desktop <v> (OpTermix)` | change `src/main.rs:170`; `src/update.rs:402` and `scripts/package-linux.py:162` accept both prefixes for the dual period | both accepted until 1.0 | LOW: two parsers, both in this tree |
| `--help` and stderr prefix `herdr-app` | change with the program (`src/main.rs:51-65`, seven `herdr-app:` prefixes) | none | LOW; it is wrong today (the help names a command no installed user has) |
| New CLI `opx` | a thin launcher that forwards `opx <desktop command>` to the desktop's control commands and `opx connector …` to `optermix-connector`; `hc` remains the core's CLI | new name, nothing to keep | LOW: additive. A name clash on PATH: NOT CONFIRMED |
| Connector, Hub programs | done in 0.9.0 | — | — |

### G3. Old program paths (compatibility links)

The deb ships `/opt/herdr-rea/{herdr-rea,herdr-rea-connector,core/hc,core/herdr-core}` and
`/usr/bin/{herdr-rea,herdr-rea-connector}` (`scripts/package-linux.py:51-58`); the Hub image ships
`/opt/herdr-rea/herdr-rea-gateway` and `/opt/herdr-rea/core/{hc,herdr-core}` (`Dockerfile:43-48`).

| Step | What | Risk |
|---|---|---|
| R1 | Make the lifetime one statement: the code says "for one release" (`package-linux.py:12`, `Dockerfile:43`, `src/rea.rs:150`), `docs/LINUX-PRODUCT-IDENTITY.md:18` says "removed in 1.0". Pick 1.0. `optermix-connector status` already reports a 0.8.0 entry (`autostart_legacy`, `docs/MILESTONE-09-PLAN.md:307-308`); the release notes say "open the app once on every computer before 1.0". | LOW |
| 1.0 | Remove the links. A computer that went from 0.8.0 straight to 1.0 and reboots before opening the app then has an autostart entry that points to nothing until the app is opened; the app's own connector start rewrites it (`docs/MILESTONE-09-PLAN.md:276-283`). Same one-time gap Windows already has. | MEDIUM: only 0.8.0 installs that skipped every 0.9–0.x start |
| 1.0 | Image: drop `/opt/herdr-rea/*`. `backup.sh` must keep its fallback to the 0.8.0 path only as long as a 0.8.0 rollback image is supported (`scripts/name-check.allow.json:243`). | LOW |

### G4. Environment variables (`REA_*` → `OPTERMIX_*`)

Today: 20 variables read by the Hub (inventory 7.1), 13 read by Compose files and scripts
(inventory 7.2). All but three Hub reads go through one helper, `env()` at
`gateway/src/config.rs:61`; the other three are direct reads at `gateway/src/main.rs:196,221,245`.

| Step | Release | What |
|---|---|---|
| 1 | R1 | The Hub reads `OPTERMIX_HUB_<X>` first, then `REA_GW_<X>` / `REA_HUB_<X>`. Both set and different: refuse to start with a message naming both. Log once which name was used. Error texts name the new variable and "(or the old REA_…)". The web hint "Set by REA_HUB_NAME" (`web/src/app/pages/settings.html:87`) names whichever was used (needs a field in `GET /api/v2/hub`). |
| 2 | R1 | Compose files keep `REA_*`. Whether Compose supports nested defaults such as `${OPTERMIX_UID:-${REA_UID:-10001}}`: NOT CONFIRMED; test it on the pinned Compose version before using it. Otherwise `install.sh` writes the chosen value into one variable. |
| 3 | R2 | Documentation, `.env.example`, `compose.yaml` and the CasaOS file switch to `OPTERMIX_*`. `install.sh` offers to rewrite an existing `.env` (backup copy first, never without asking) and warns when it finds `REA_*`. |
| 4 | 1.0 or later, owner decision | `REA_*` are still read; a start with only `REA_*` logs a deprecation line. Removal is a separate owner decision. The live CasaOS tile uses `REA_*` (`deployment/casaos/docker-compose.yml:33-61`) and changes only when the owner applies a new tile file. |
| — | — | New settings (for example the System Map's proposed `REA_HUB_MEMBERS`, `REA_HUB_ENROLL`, `REA_HUB_VAULT`, `design/references/DOCUMENT-TRACEABILITY.md:150`) are created as `OPTERMIX_HUB_*` only, once step 1 has shipped. Owner decision. |
| — | — | `HC_*` stay (herdr-core's). `HERDR_*` stay (upstream). Optional: `OPTERMIX_HOME` as an alias of `HERDR_APP_HOME`, read in `crates/optermix-migrate/src/lib.rs:77` (the only reader, shared by desktop and connector), with the same both-set rule. |

Risk MEDIUM: a person who sets both names differently gets a refusal instead of a silent choice;
a forgotten `.env` keeps working because the old names stay readable.

### G5. Service and autostart names

The owner's target `optermix-connector.service` is already the unit name (inventory section 8).
The 0.8.0 replacement code (`connector/src/autostart.rs:494` Linux, `:668` Windows) stays until 1.0
with G3. `optermix-agent.service` is a new name for a new program. Risk LOW.

### G6. Windows installer and registry

Product name, folder, `HKCU\Software\OpTermix` and the Run value are OpTermix since 0.9.0. The
UpgradeCode `8AED3FF3-…9E62` (`OpTermix.wxs:24`) is **kept forever**: a new code makes the next
version install beside the old one instead of replacing it (`docs/MILESTONE-09-PLAN.md:327-328`).
The 0.8.0 detection (`.wxs:73-136`) can go with the 0.8.0 upgrade path at 1.0. Risk of removing the
detection: LOW once the 0.8.0 → 1.0 upgrade is no longer supported (an owner decision).

### G7. Docker and CasaOS names (not transparent)

| Name | Why a rename is not transparent | What the owner would do | Risk |
|---|---|---|---|
| CasaOS app id and Compose project `herdr-rea` (`docker-compose.yml:18,149`), container `herdr-rea-gateway` (`:21`), network `herdr-rea_hub` | The app id is the Compose project name. A new id is a new app: a new tile, a new container and a new network; CasaOS keeps the old app until it is removed. Two Hubs must never run on the same data (one SQLite writer). | 1. Backup (the M10 runbook's backup step). 2. Stop the old app; do not uninstall it yet. 3. Install the new app with the **same bind sources** (`/DATA/AppData/herdr-rea/{data,home,workspace}`, `:64-70`; bind sources do not depend on the app id), same port and same `REA_*` / `OPTERMIX_*` values. 4. Check `hub_id`, key fingerprint, sign-in, a paired desktop and a phone. 5. Only then remove the old app, keeping its data. Rollback: stop the new app, start the old one. Whether the tunnel addresses the Hub by host port (unaffected) or by container name: NOT CONFIRMED. | HIGH |
| Data folder `/DATA/AppData/herdr-rea` | Renaming means copying the Hub's identity (`hub.key`), database and the terminals' home. | Keep the folder name even if the app id changes. | HIGH if moved; none if kept |
| Self-host project `REA_PROJECT=herdr-rea` and volumes `herdr-rea_{data,home,workspace,caddy}` (`.env.example:9`, `compose.yaml:13,91-95`) | Docker names volumes after the project; a new project name starts with empty volumes (`.env.example:3-4`). | Keep `REA_PROJECT` / `OPTERMIX_PROJECT` = `herdr-rea` for existing installs. Fresh installs could default to `optermix`; `install.sh` must then refuse to change the name of an existing install. A move uses `backup.sh` then `restore.sh` into the new project. | HIGH if implicit; MEDIUM with backup and restore |
| Container user `rea`, `/home/rea`, `/run/rea` (`Dockerfile:35,52`) | `/home/rea` is the `home` volume: shell history, herdr-core state, the Hub's SSH config and known_hosts (`gateway/src/hostkey.rs:4`). The uid is baked into the image tag (`compose.yaml:25-30`). | Keep. | HIGH for no user value |
| Image `optermix-hub` | done in 0.9.0 | — | — |

### G8. Sessions, sockets, keys, labels (kept)

| Name | Why kept | Risk if renamed |
|---|---|---|
| Core sessions `herdr-rea`, `herdr-rea-web` | herdr-core keeps terminals and state per session; a new name starts an empty core and leaves the old terminals running unseen. A session rename in herdr-core: NOT CONFIRMED (no such command was found in this tree). | HIGH |
| `herdr-app.sock`, core sockets | upstream; agents and `herdr-app do` use them | MEDIUM |
| Key-store `herdr-rea-connector` attributes and targets | the lookup key of every paired desktop's private key (`scripts/name-check.allow.json:217`); M09 rejected copying (`docs/MILESTONE-09-PLAN.md:253-257`) | HIGH |
| Hub files `gateway.db`, `hub.key`, `backups/gateway-v*.db` | named by `backup.sh`, `restore.sh` and the runbooks | MEDIUM, no user value |
| `rea-programs.json`, `migrated-from.json`, `home_tag.pinned` | files in the person's home | MEDIUM, no user value |

### G9. Protocol and API identifiers

| Name | Plan | Risk |
|---|---|---|
| Subprotocols `rea-connector.v1`, `rea-sync.v1`, `rea-terminal.v2`, `rea-mobile.v1` | Keep. If a version change is needed for a technical reason, the new version may carry a new name (for example `optermix-sync.v2`). The Hub then announces both in `GET /api/v2/hub` (`protocols`, `gateway/src/api_v2.rs:264`), a client offers both subprotocols in its WebSocket request, and the Hub picks the newest it serves. The old version is served until no supported client needs it. | HIGH if replaced; LOW if added beside |
| Signed-string contexts (`auth.rs:24-68`, `auth_mobile.rs:31-61`) | Never renamed: every stored and in-flight signature would fail. A new context only with a new protocol version. | HIGH |
| Auth schemes `Rea-Device`, `Rea-Mobile` | Keep; the Hub already accepts several spellings (`gateway/src/api.rs:120`). | MEDIUM |
| Cookie `__Host-rea_session` | Keep. A rename signs every browser out; a reader for both names is possible but has no user value. | MEDIUM |
| Storage keys `rea.*`, labels `rea.*` and `herdr.*`, documents `rea.control` and `herdr-app` | Keep: stored in browsers and in every core; `herdr.*` and `herdr-app` are upstream's. | HIGH |
| Mod module `"herdr"` | Add `"optermix"` as a second name of the same host module in R1; shipped mods may switch later; user mods keep working. | LOW (additive) |

### G10. Visible text and notices

| Change | Release | Risk |
|---|---|---|
| CLI and agent-facing text that says Herdr for this app (inventory section 16: `src/control.rs`, `src/commands.rs`, `src/wsl/write-text.sh`, `defaults/AGENTS.md`) | R1; each change in an upstream file gets a `HERDR REA` marker | LOW; more upstream-sync conflicts in `defaults/AGENTS.md` |
| `THIRD-PARTY-NOTICES` title "Herdr third-party notices" (`scripts/notices.ts:48`) | R1; `tests/notices.rs:91-92` then needs the regenerated file | LOW |
| About screens and notices (see `LICENSE-ATTRIBUTION.md`) | R1 | LOW |
| Extend name-check to plain "Herdr" in user-visible strings, with an allow-list for upstream credits; add the stage A and B folders to the allow-list | R1 (before any push of the M11 branch) | LOW |

## 3. What the upgrade tests must prove

Existing harnesses (no run made for this plan):

| Harness | What it proves today | Last recorded outcome |
|---|---|---|
| `scripts/m09/upgrade.sh` (Linux sandbox, devices u, w, t, g, n, e) | 0.8.0 deb or tar.gz → this tree: home move, pinned tag, keys found, autostart rewritten, reboot gap through the compat link, mixed versions, a browser tab across the Hub upgrade (`scripts/m09/upgrade.sh:1-47`) | 93 pass, 0 fail, recorded 2026-12-08 on `5817d90` (`docs/MILESTONE-09-PLAN.md:675`) |
| `scripts/m09/upgrade.ps1` (Windows runner) | 0.8.0 MSI → this tree: one ARP entry, Credential Manager targets unchanged, Run value rewritten, live core kept, rollback (`upgrade.ps1:1-24`) | 26 pass, 0 fail, recorded 2026-12-08 (`docs/MILESTONE-09-PLAN.md:676`) |
| CI `upgrade-windows`, `upgrade-linux` (`.github/workflows/ci.yml:661-886`) | the two harnesses; they run only on pull requests to `main` and by hand (`ci.yml:78-80`) | "13 of 13 green" on the 0.12.0 release tree, recorded 2026-12-10 (`docs/MILESTONE-10-PLAN.md:886`); that `ci.yml` has 13 jobs including both upgrade jobs is counted from `ci.yml:31-887`; the record does not name the jobs |
| `scripts/m10-upgrade-drill.sh` (Hub image, copied fixture) | Hub image N → N+1 → rollback → N+1: same `hub_id`, key bytes, session, schema (`m10-upgrade-drill.sh:17-24`) | 0.11.0 → 0.12.0: 23 pass, 0 fail, recorded 2026-12-10 (`docs/MILESTONE-10-PLAN.md:893`) |

Extensions, per group (each one a new check that fails before the change and passes after it):

| Group | Proof required | Where |
|---|---|---|
| G1 | every workspace builds with `--locked`; protocol fixtures and the Android `Wire` tests pass against the renamed crate's fixtures | existing CI jobs; no upgrade test needed |
| G2 | after upgrading, `/usr/bin/optermix` and `optermix-desktop` both start the same build; `--version` parsers accept both prefixes; the Start-menu shortcut opens the new file; a pinned dock launcher still groups the window (`optermix` app id unchanged) | `upgrade.sh` device w (real window), `scripts/test_linux_packaging.py`, `upgrade.ps1` shortcut check |
| G3 | with the links removed: device g (reboot gap) records the expected one-time gap as KNOWN, and the app's first start rewrites the entry; `backup.sh` still finds the Hub program | `upgrade.sh` device g; `m10-upgrade-drill.sh` backup step |
| G4 | Hub unit tests: only old, only new, both equal, both different (refusal); drill runs with a `.env` that has only `REA_*` (the live tile's state), only `OPTERMIX_*`, and both: same `hub_id`, same settings in effect (for example `REA_HUB_NAME`) | `gateway/src/config.rs` tests; add an env-style option to `m10-upgrade-drill.sh` |
| G6 | a 0.12.x MSI upgraded by the next MSI still leaves one ARP entry (same UpgradeCode) | `upgrade.ps1` with a 0.12.x MSI as the "old" input |
| G7 | only if the owner moves the CasaOS app id: a drill on a copied fixture with the old project stopped and a new project on the same bind sources and port: same `hub_id`, `hub.key` bytes, owner session valid, a paired sandbox connector reconnects without re-pairing; rollback by starting the old project | new mode of `m10-upgrade-drill.sh`; never the live container (`m10-upgrade-drill.sh:26-30`) |
| G9 | for any new protocol version: the M09 gate 11 matrix (old connector with new Hub, new connector with old Hub, both new) for pairing, sync, attach and Needs You | `upgrade.sh` devices n and e |
| all | the harness version patterns accept 1.x: today they accept only `0.x` (`scripts/m09/upgrade.sh:63`, `upgrade.ps1:44`, `ci.yml:722,863`; `design/audit/TECHNICAL-DEBT.md:153`, H2). This must be fixed before a release named 1.0 can be tested | both harnesses, CI |

## 4. What cannot be transparent

| Item | Why | What the owner would have to do |
|---|---|---|
| CasaOS app id / container name | a new id is a new app (G7) | run the G7 steps by hand, with a backup and an approved window; or keep `herdr-rea` (no cost to users: the tile shows "OpTermix") |
| Self-host Compose project | volumes are named after it | keep the name, or backup and restore into a new project |
| Android application id `com.optermix.app` | already OpTermix; permanent after the first Play upload (`docs/android/RESERVED-IDS.md:14`); a different id is a different app: new listing, users reinstall and pair again | nothing, unless the trademark searches force a rename (`docs/android/RESERVED-IDS.md:65-67`); then a new id, a new listing, and a re-pairing of every phone |
| Linux app id `optermix` | already OpTermix; a Flathub release would need a reverse-DNS id (`RESERVED-IDS.md:43-46`) and drops dock pins once | decide before a Flathub submission |
| Windows: autostart between the MSI upgrade and the first app start | an MSI cannot leave a link in a folder it removed | already documented as a one-time gap (`docs/MILESTONE-09-PLAN.md:276-283`) |
| Core sessions | no session rename in herdr-core (NOT CONFIRMED) | keep |

## 5. Proposed split across releases

| Release | Contents | Highest risk |
|---|---|---|
| R1 | G1 crate and package renames; G2 `--help`/stderr text and dual `--version` parsing; G4 step 1 (Hub reads `OPTERMIX_*` first); G9 mod module alias; G10 text, notices, About fields, name-check extension; one stated lifetime for the compat links | MEDIUM (G4) |
| R2 | G2 `optermix-desktop` with the `optermix` link and the `opx` CLI; G4 step 3 (docs and templates switch; `install.sh` offers to rewrite `.env`) | MEDIUM |
| 1.0 | G3 compat links removed; 0.8.0 upgrade detection removed if the owner drops 0.8.0 → 1.0 support; harness version patterns fixed before it | MEDIUM |
| Owner's choice, any time after R1 | G7 CasaOS app id move (only with a passed drill) | HIGH |
| Never for branding | wire names, signed contexts, key-store ids, UpgradeCode, core sessions, labels, cookies, storage keys, Android application id | — |

## 6. Risk list (one line each)

| Rename | Risk | Why |
|---|---|---|
| `rea-protocol` → `optermix-protocol` | LOW | compile time only |
| `herdr-app-scripts`, Angular prefix, `rea.rs` file names | LOW | invisible, no state |
| `herdr-app` package, `herdr-shell` crate | MEDIUM (not proposed) | upstream sync conflicts |
| `optermix` → `optermix-desktop` | MEDIUM | launchers and scripts call the old name; link needed |
| `--version` prefix | LOW | both parsers are in this tree |
| `opx` (new) | LOW | additive |
| Removing `/opt/herdr-rea` and `/usr/bin/herdr-rea*` links | MEDIUM | 0.8.0 installs never opened since lose autostart once |
| `REA_*` → `OPTERMIX_*` with fallback | MEDIUM | deployment config; conflicting values refuse to start |
| Removing `REA_*` entirely | HIGH | the live tile and every `.env` use them |
| `HERDR_APP_HOME` alias | LOW | one reader, additive |
| MSI UpgradeCode | HIGH (not proposed) | breaks in-place upgrade |
| CasaOS app id / container / network | HIGH | new app, data and tunnel risk |
| Self-host project and volumes | HIGH | empty volumes on a new name |
| Container user and home | HIGH | SSH config and core state move |
| Core session names | HIGH | running terminals are orphaned |
| Key-store ids | HIGH | paired devices lose their keys |
| Subprotocol names | HIGH if replaced, LOW if a new version is added beside | 0.8.0–0.12.0 peers |
| Signed-string contexts | HIGH | every signature fails |
| Cookie and storage keys | MEDIUM | sign-out, lost view state |
| Labels and documents in cores | HIGH | stored data, upstream reads `herdr.*` |
| Mod module alias `"optermix"` | LOW | additive |
| Visible text and notices | LOW | text only; upstream-sync conflicts |
| Android application id | HIGH (not proposed) | new app for every user |

## 7. NOT CONFIRMED

- Whether Docker Compose on the target hosts supports nested defaults (`${A:-${B:-x}}`).
- How the tunnel in front of the CasaOS tile addresses the Hub (host port or container name).
- Whether herdr-core can rename or alias a session.
- ~~Whether `opx` collides with another program on the target systems.~~ Checked 2026-12-16 (M12-S6): no `opx` in Ubuntu 24.04, Arch or Homebrew; only tools a person installs share the name (a crates.io 1Password helper, an old PyPI OpenSwitch tool). The owner kept `opx`; the packages never put it ahead of another `opx` on PATH.
- Which jobs made up "13 of 13 green" for 0.12.0 (inferred from the job list, not stated).
