# OpTermix licences and attribution (Milestone 11, stage B)

Purpose: record what the licence files in this repository state, what those licences ask of a
renamed redistribution, and what each app's About screen shows today against what the owner wants
(master prompt §8: "OpTermix version, runtime version, upstream version or commit provenance and
license information"). Tree: branch `milestone/m11-architecture`, HEAD `860013dc`.

**This is not legal advice.** Clause names are quoted from the licence texts in the tree. Every
point that needs a lawyer's reading is marked NOT CONFIRMED. Copyright holder names are not
repeated here; each is cited by file and line.

## 1. This repository's licence

| Statement | Where |
|---|---|
| Apache License 2.0, full text, no filled-in copyright line (the appendix template `Copyright [yyyy] [name of copyright owner]` is unchanged) | `LICENSE:1-2,189` |
| Workspace licence `Apache-2.0` for the desktop and `herdr-shell` | `Cargo.toml:8`, `crates/herdr-shell/Cargo.toml:6` |
| `license = "Apache-2.0"` for the Hub, connector, protocol and migration crates | `gateway/Cargo.toml:5`, `connector/Cargo.toml:6`, `protocol/rea-protocol/Cargo.toml:6`, `crates/optermix-migrate/Cargo.toml:6` |
| Web package: no `license` field, `"private": true` | `web/package.json:11` |
| Android: "OpTermix itself is licensed under the Apache License 2.0" | `android/app/src/main/assets/third-party-notices.txt:3` |
| Product notice: not an official Herdr release; formerly Herdr REA; name, logo and icons belong to the OpTermix project | `NOTICE.md:3-6,19-20` |

Who holds the copyright of OpTermix's own changes and new components (connector, Hub, web,
Android): no statement found in the tree. NOT CONFIRMED.

## 2. Upstreams and their licences, as the files state them

| Upstream | Used as | Licence (stated where) | Version or commit in this tree | Shipped in |
|---|---|---|---|---|
| herdr-app (GPUI desktop client) | the source this product is built from | Apache-2.0: `NOTICE.md:12`; our `LICENSE` is byte-identical to upstream's `LICENSE` at tag v0.1.21 (compared with the stage A fetch, held outside the repository) | commit `4db83ff8…` (`NOTICE.md:12`; `packaging/windows/build-msi.ps1:113`); package version 0.1.20 (`docs/ARCHITECTURE.md:19`) | every desktop package |
| herdr-core (runtime, `hc`) | bundled program, unmodified, checked by SHA-256 | Apache-2.0: `NOTICE.md:14`; its own `LICENSE` and `THIRD-PARTY-NOTICES` from the release archive | release 0.1.22 (`Dockerfile:26-29`); source reference `300a455b…` (`build-msi.ps1:115`). A third and fourth source say 0.1.11 (`distribution/core-version`) (`design/audit/TECHNICAL-DEBT.md:154`, H3) | `core/` of MSI, ZIP, deb, tar.gz (`build-msi.ps1:57-58`; required by `scripts/package-linux.py:150-152`); Hub image (`Dockerfile:38`) |
| ConPTY (inside the Windows core) | bundled with herdr-core | MIT (`NOTICE.md:15`) | — | Windows packages |
| herdr (TUI) | reference only | not stated in the tree; upstream repository metadata says Apache-2.0 (stage A fetch, outside the repository) | `e8d7d970…` (`build-msi.ps1:116`) | not shipped |
| Ghostty (libghostty-vt) | terminal engine, submodule | MIT: `vendor/ghostty/LICENSE:1`; copyright line `:3` | submodule `291fd050…` (`.gitmodules`; `NOTICE.md:13`) | desktop and Android |
| Ghostty's bundled parts: simdutf, Highway, Wuffs, uucode, Zig runtime, musl | inside libghostty-vt | their own texts in `licenses/` (`licenses/inventory.json`) | — | desktop; Android: NOT CONFIRMED (`design/audit/DEPENDENCY-INVENTORY.md:370-373`) |
| GPUI (`gpui-pre` and platform crates) | UI framework, vendored | Apache-2.0: `vendor/gpui-pre/Cargo.toml:33`, `vendor/gpui-pre*/LICENSE-APACHE`; "snapshot of zed@f126950" (`vendor/gpui-pre/Cargo.toml` description) | 0.3.14 (`Cargo.toml:23`, patched to `vendor/` at `:82-96`) | desktop |
| gpui-kit | UI kit, vendored; origin of `herdr-shell` | Apache-2.0 with a company copyright line: `vendor/gpui-kit/LICENSE-APACHE:1`; `herdr-shell` carries the same file (`crates/herdr-shell/LICENSE-APACHE:1`; same SHA-256 in `THIRD-PARTY-NOTICES:15,55`) | `herdr-shell` from gpui-kit `crates/shell` at `1ccf011` (`crates/herdr-shell/README.md`) | desktop |
| QuickJS and the QuickJS JIT runtime | mod engine | MIT: `vendor/quickjs-jit-runtime/Cargo.toml:10`, `vendor/quickjs-jit-runtime/LICENSE:3-4`; QuickJS texts `licenses/QuickJS.txt`, `licenses/QuickJS-source.txt` | 0.12.11 (`vendor/quickjs-jit-runtime/Cargo.toml:6`) | desktop |
| Fonts | UI and terminal | OFL (Geist, JetBrains Mono: `assets/fonts/OFL*.txt`), Symbols Nerd Font, CC-BY-SA-3.0 (Pixelated MS Sans Serif for "Herdr 98", `licenses/CC-BY-SA-3.0.txt`), PxPlus | — | desktop; web ships Geist and JetBrains Mono (`web/public/fonts/OFL*.txt`) |
| Icons | UI | Lucide, LobeHub, oh-my-pi, Simple Icons (CC0) (`licenses/inventory.json`) | — | desktop |
| "Herdr logo artwork" | the ram path, adapted from upstream `herdr` `assets/logo.svg` | listed under the app's Apache-2.0 `LICENSE` (`licenses/inventory.json`, component "Herdr logo artwork") | — | desktop: `defaults/frame/welcome/herdr.png` is shown by the shipped `sheet-side` mod (`defaults/mods/sheet-side/main.js:34`) |
| Rust crates of the desktop | dependencies | per crate, generated by cargo-about 0.9.3 (`THIRD-PARTY-NOTICES:74-76`) | root `Cargo.lock` | desktop packages |
| Android libraries | dependencies | 152 Apache-2.0, 1 MIT (libghostty-vt), BSD-3-Clause (Protocol Buffers) (`third-party-notices.txt:10,165,169,257`) | release runtime classpath | APK |

Upstream NOTICE files: the stage A listing of the herdr-app repository root (upstream `master`,
fetched 2026-12-10, held outside the repository) has `LICENSE` and `THIRD-PARTY-NOTICES` but no
`NOTICE` file. Whether the pinned commit `4db83ff8` had one: NOT CONFIRMED. Whether herdr-core
ships one: NOT CONFIRMED (only `LICENSE` and `THIRD-PARTY-NOTICES` are copied from its archive).

## 3. What the licences ask when binaries are renamed and redistributed

Renaming a program does not change which licence terms apply; the terms attach to the code and
its redistribution. The relevant clauses, as they read in the tree:

| Licence and clause | Text (short) | Current practice | Open point |
|---|---|---|---|
| Apache-2.0 §4 "Redistribution" (a) | give recipients "a copy of this License" (`LICENSE:94-95`) | `LICENSE` in MSI, ZIP (`build-msi.ps1:59`), deb, tar.gz, Hub image (`Dockerfile:42`); the core's own licence in `core/` | APK: an Apache-2.0 text is in the notices asset (`third-party-notices.txt:283`); web bundle: no licence file found. NOT CONFIRMED whether that is enough for the web bundle |
| Apache-2.0 §4(b) | "modified files to carry prominent notices stating that You changed the files" (`LICENSE:97-98`) | every change in herdr-app files is marked `HERDR REA` (`NOTICE.md:24-26`): 307 marker lines in 150 files (`git grep -c -F 'HERDR REA'`) | Whether an inline marker that still names the former product counts as a "prominent notice": NOT CONFIRMED (lawyer) |
| Apache-2.0 §4(c) | retain "all copyright, patent, trademark, and attribution notices from the Source form" (`LICENSE:100-104`) | upstream files are kept with their headers; `herdr-shell` keeps the gpui-kit licence file | Whether the rename of user-visible text removed any attribution notice from upstream files: no case found in this audit; a full check was not made. NOT CONFIRMED |
| Apache-2.0 §4(d) | if the Work includes a "NOTICE" text file, include its attribution notices (`LICENSE:106-121`) | `NOTICE.md` is OpTermix's own notice | depends on whether upstream has a NOTICE file (section 2): NOT CONFIRMED |
| Apache-2.0 §4, last paragraph | you may add your own copyright statement and terms for your modifications (`LICENSE:123-128`) | none added | owner decision (section 1) |
| Apache-2.0 §6 "Trademarks" | no permission to use the Licensor's "trade names, trademarks, service marks, or product names … except as required for reasonable and customary use in describing the origin of the Work" (`LICENSE:138-141`) | "Herdr" is used to describe origin (`NOTICE.md:42-43`; About text `defaults/frame/settings/main.js:1080`). Still visible: layout names "Herdr" and "Herdr 98", the upstream ram artwork in the `sheet-side` mod, `defaults/AGENTS.md` titled "Herdr app" and written into each person's home, `--help` and error texts (`BRAND-NAMESPACE-INVENTORY.md` section 16), the notices title "Herdr third-party notices" (`THIRD-PARTY-NOTICES:1`) | Whether these uses go beyond "describing the origin": NOT CONFIRMED (lawyer). The rename reduces exposure; keeping internal upstream names (crate, module, env) is provenance, not branding |
| MIT (Ghostty, QuickJS runtime, ConPTY) | "The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software" (`vendor/ghostty/LICENSE:12-13`) | desktop: `THIRD-PARTY-NOTICES`; Android: the Ghostty MIT text with its copyright line (`third-party-notices.txt:181-183`) | Android: Ghostty's bundled parts (simdutf, Highway, Wuffs) not listed: NOT CONFIRMED whether they are in the Android build (`design/audit/DEPENDENCY-INVENTORY.md:370-373`) |
| OFL (fonts) | the licence must accompany the fonts; Reserved Font Names apply only to modified fonts | OFL texts shipped (`assets/fonts`, `web/public/fonts`) | renaming the product does not touch the fonts |
| CC-BY-SA-3.0 (one font set) | attribution and share-alike for that font | text in `licenses/` | no change from a rename |

Distribution gaps already found in stage A (`design/audit/DEPENDENCY-INVENTORY.md:355-378`), all
independent of the rename but needed before renamed binaries are distributed more widely:

1. The connector's crates are not in `THIRD-PARTY-NOTICES` (8 crate names only in
   `connector/Cargo.lock`), though the connector ships in every desktop package.
2. The Hub image carries no notice for the Hub's own crates (20 crate names only in
   `gateway/Cargo.lock`, including SQLite through `libsqlite3-sys`), and not `THIRD-PARTY-NOTICES`
   either (`Dockerfile:42` copies `LICENSE` and `NOTICE.md` only).
3. The web bundle has no tracked notices file; whether the production build's
   `3rdpartylicenses.txt` reaches the image: NOT CONFIRMED (`web/angular.json:59`, `Dockerfile:41`).
4. `NOTICE.md` describes only the Windows layout (`core\`, the Windows zip, `NOTICE.md:14-15`) but
   ships in Linux packages and the Hub image, and has no row for the Hub, the web app or Android.

## 4. About screens today

### 4.1 Desktop (`defaults/frame/settings/main.js:1071-1087`, section "About")

| Shown | Source |
|---|---|
| Heading "OpTermix" | `:1079` |
| "Version <app version>" with "<OS> · built from the Apache-2.0 herdr-app source. Not an official Herdr release." | `:1080` (`updates().app.version`) |
| "herdr-core <version>" or "not connected", session `herdr-rea`, core folder | `:1081` |
| Updates: never self-updates, never contacts Herdr's servers | `:1082` |
| Usage data on/off | `:1083` |
| "Open source": `LICENSE`, `NOTICE.md`, `THIRD-PARTY-NOTICES` "in the install folder (`%LOCALAPPDATA%\Programs\OpTermix`)" and a list of upstream projects | `:1084-1085` |
| Settings folder with an "Open settings.json" button | `:1086` |

Also: `herdr-app --version` prints `herdr-app <v> (OpTermix)` (`src/main.rs:170`), with no core or
upstream information. The build manifest written for Windows has the upstream commits
(`build-msi.ps1:113-118`) and the Linux manifest has the Ghostty gitlink
(`scripts/package-linux.py:219`), but neither is shown in the app.

### 4.2 Web (`web/src/app`)

There is no About page. Settings › Server ("This Hub") shows the Hub's name, identity
fingerprint, Hub id, **Version** (the Hub's `CARGO_PKG_VERSION`, `gateway/src/api_v2.rs:263`) and
the connection protocol `rea-sync.v1` (`web/src/app/pages/settings.html:76-84`). The sync table
shows each machine's protocol and core version (`settings.html:191`). No licence text, no notices,
no upstream provenance, and no version of the web app itself (it is served by the Hub; whether it
always equals the Hub version: the manifests are bumped together, `design/audit/TECHNICAL-DEBT.md:152`, H1).

### 4.3 Android (`android/.../ui/Settings.kt`)

Settings › About shows "OpTermix <versionName>" (`Settings.kt:333-334`) and opens "Open-source
licences" (`:261-270`), which lists `third-party-notices.txt` from the APK. The Hub's version is
parsed (`core/HubClient.kt:16`) but not shown. No upstream provenance besides the notices line
"libghostty-vt, built from Ghostty (MIT License)" (`third-party-notices.txt:6-8`), no Ghostty
commit.

## 5. What the owner wants against what is shown

| Field | Desktop | Web | Android |
|---|---|---|---|
| OpTermix version | yes | Hub version only (Settings › Server) | yes |
| Runtime version | herdr-core version | per machine in the sync table; the Hub's own core: NOT CONFIRMED | no |
| Upstream version or commit | no (text "built from … herdr-app source" only) | no | no |
| Licence information | text pointing at files; Windows path on every OS; no in-app view | none | yes (in-app list and texts) |
| Connector version | no | per device in the device table (`settings.html:131`) | — |

## 6. Gaps and proposals (DESIGN ONLY)

| # | Gap | Proposal | Where |
|---|---|---|---|
| 1 | Desktop About names a Windows path on Linux | use the platform's install folder (`/opt/optermix` for the deb, the extract folder for the tar.gz), as `coreDir` already does at `:1077` | `defaults/frame/settings/main.js:1085` |
| 2 | No upstream provenance shown anywhere | one generated provenance record per build (upstream herdr-app commit and version, herdr-core version and SHA-256, Ghostty commit, gpui snapshot), read by the desktop About, served by the Hub in `GET /api/v2/hub`, and shown by web and Android. Master prompt §9 asks for one upstream lock manifest; this would be its reader | build scripts, `gateway/src/api_v2.rs:258-270`, Settings screens |
| 3 | No licence view on desktop and web | desktop: open `NOTICE.md` and `THIRD-PARTY-NOTICES` in the editor pane (the button pattern of `:1086`); web: a "Licences" page served from the image | desktop frame; web |
| 4 | Hub, connector and web notices missing (section 3, gaps 1-3) | extend `scripts/notices.ts` to the connector and gateway lock files; copy the result and the web licences into the image | `scripts/notices.ts`, `Dockerfile` |
| 5 | `NOTICE.md` is Windows-shaped and lacks the Hub, web and Android | one row per shipped component and platform | `NOTICE.md` |
| 6 | Notices title "Herdr third-party notices" | "OpTermix third-party notices" | `scripts/notices.ts:48`, regenerate; `tests/notices.rs:91-92` checks it is current |
| 7 | Upstream artwork and "Herdr" names in shipped content | owner and lawyer review of §6 use: the `sheet-side` mod's `herdr.png`, layout names "Herdr"/"Herdr 98", `defaults/AGENTS.md` title | see section 3 |
| 8 | No copyright statement for OpTermix's own work | owner decision: add one to `NOTICE.md` (Apache-2.0 §4 last paragraph allows it) | `NOTICE.md` |
| 9 | Android notices may lack Ghostty's bundled parts | check the Android libghostty-vt build inputs | `scripts/android-notices.py` |
| 10 | `--version` carries no core or upstream data | add the core version and upstream commit to a `--version --verbose` (or `opx version`) output | `src/main.rs:170` |

## 7. NOT CONFIRMED

- Copyright holder of OpTermix's own changes and components.
- Whether upstream herdr-app (at `4db83ff8`) or herdr-core ships a `NOTICE` file.
- Whether `HERDR REA` inline markers satisfy Apache-2.0 §4(b) "prominent notices".
- Whether the remaining "Herdr" names and the ram artwork are "reasonable and customary use in
  describing the origin" under §6.
- Whether the web bundle needs its own licence file to meet §4(a) for the npm packages it
  contains, and whether `3rdpartylicenses.txt` is in the image.
- Whether the Android libghostty-vt build contains simdutf, Highway or Wuffs code.
- Which version of the core the Hub runs, as shown to users (the web shows per-machine versions).
- The upstream herdr TUI licence beyond the repository metadata.
