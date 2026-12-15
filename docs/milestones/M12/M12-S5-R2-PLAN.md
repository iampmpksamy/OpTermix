# M12-S5 (#100) R2 plan: the desktop program `optermix-desktop` and `OPTERMIX_*` templates

Status: **plan approved by the owner 2026-12-15 (Q1-Q4 as proposed, section 4). Nothing implemented yet.** Source:
`design/branding/BRAND-MIGRATION-PLAN.md` sections 2 (G2, G4 step 3), 3, 5, 6, 7.

R2 holds two groups from the brand plan, both MEDIUM risk:

- **G2:** the desktop program `optermix` becomes `optermix-desktop`; the old name keeps working
  until 1.0. Also the `--version`, `--help` and stderr names, and the new `opx` CLI.
- **G4 step 3:** documentation, `.env.example`, `compose.yaml` and the CasaOS file switch to
  `OPTERMIX_*`. `install.sh` offers to rewrite an existing `.env`.

## 0. Order: R2 ships after R1, not with it

The brand plan puts R2 in the release **after** R1 on purpose. The Hub that reads `OPTERMIX_*` (R1,
G4 step 1) must be out before templates write only `OPTERMIX_*`, so that going back one release
still reads the settings. R1 is this branch (`milestone/m12-supply-chain`, PR #257): it is not merged
or released yet (latest release 0.12.0).

**Proposal:** build R2 on its own branch from this one (`milestone/m12-r2`, draft PR against `main`).
Merge it only after R1 is released. E2E-25's last check ("old and new program names start the same
build") is proven on that branch and recorded on the release tree.

## 1. Facts checked today

| Question | Answer | How |
|---|---|---|
| Does Compose take nested defaults `${OPTERMIX_X:-${REA_X:-default}}`? (brand plan 7, NOT CONFIRMED) | **Yes**, on this host's Docker Compose v5.8.1: only REA set → REA value; both → OPTERMIX value; none → default | `docker compose config` on a throwaway file; nothing started |
| What finds the desktop by its file name? | Only packaging: `scripts/package-linux.py` (`APP_ID`, `.desktop` `Exec=`), `packaging/windows/OpTermix.wxs` (shortcut target, `CloseApplication`), `packaging/windows/build-msi.ps1` (`$appExe`), CI package checks (`ci.yml:140,166,264`). The desktop and connector use `current_exe()`; the connector is found beside the app (unchanged) | `git grep` |
| Does the Windows app set an AppUserModelID? | **No** (no match in `src`, `crates`, `packaging`). A taskbar pin made from the running window then points at the exe path, so a renamed exe can break that pin | `git grep`; the pin behaviour itself is NOT CONFIRMED (no Windows desktop here) |
| Cargo package name | stays `herdr-app` (rule 4: upstream sync); only the staged file name changes | brand plan G1 |
| `~/.local/bin/herdr-app` link (`src/core_bin/cli_link.rs`) | upstream's own CLI link; not part of this rename | read |

## 2. Steps (each a commit, with its test first)

### Part A: the program name (G2)

| # | Change | Where | Test |
|---|---|---|---|
| A1 | `--version` prints `optermix-desktop <v> (OpTermix)`; `--help` and the seven stderr prefixes say `optermix-desktop`. Both parsers already take either prefix (M12-S5 part 1) | `src/main.rs` (lines marked as our changes to upstream files) | unit tests; `scripts/test_linux_packaging.py` |
| A2 | Linux: stage the program as `/opt/optermix/optermix-desktop`; `/opt/optermix/optermix` and `/usr/bin/optermix` stay as links to it until 1.0; `/usr/bin/optermix-desktop` added; `.desktop` `Exec=` names the new file; app id `optermix`, `optermix.desktop`, icon names and `StartupWMClass` **unchanged** (dock pins keep working) | `scripts/package-linux.py`, `ci.yml` package checks | `test_linux_packaging.py`; CI dpkg checks |
| A3 | Linux tar.gz (no links inside, by design): `optermix-desktop` plus a 2-line `optermix` script that runs it | `package-linux.py` | tar listing check in CI |
| A4 | Windows MSI and zip: `optermix-desktop.exe`; the Start-menu shortcut (same id, same `OpTermix.lnk` name) targets it; `CloseApplication` lists `optermix.exe` and `optermix-desktop.exe`; the old name: see decision Q2 | `OpTermix.wxs`, `build-msi.ps1`, `ci.yml:264` | `upgrade.ps1`: shortcut opens the new file, one ARP entry |
| A5 | Upgrade harnesses: after the upgrade, `optermix` and `optermix-desktop` both start the same build (same `--version`, same sha256 target), on Linux device w and on Windows | `scripts/m09/upgrade.sh`, `upgrade.ps1` | the CI upgrade jobs: **this closes E2E-25's last check** |
| A6 | `opx` (see decision Q3) | new | — |

### Part B: the templates (G4 step 3)

| # | Change | Where | Test |
|---|---|---|---|
| B1 | `compose.yaml`, `compose.build.yaml`, `compose.test.yaml`: every setting written `${OPTERMIX_X:-${REA_X:-<default>}}` (nested defaults, checked above), and the container gets `OPTERMIX_HUB_*` names | `deployment/self-host/` | `docker compose config` with only REA, only OPTERMIX, both (no container started); the `self-host-image` CI job |
| B2 | `.env.example` and the docs name `OPTERMIX_*` only | `deployment/self-host/.env.example`, `docs/` | name-check |
| B3 | `install.sh`: when `.env` has `REA_*` names, it says so and **asks** before rewriting; a yes keeps a backup `.env.rea-backup` (mode 0600) and writes the same values under the new names; a no changes nothing. Never rewrites without asking; `--no-build` (rollback) never rewrites | `install.sh` | a shell test on throwaway folders: no, yes, backup byte-equal, values equal |
| B4 | The CasaOS file in the repo (`deployment/casaos/docker-compose.yml`) switches to `OPTERMIX_*`. **The live tile does not change**: only when the owner applies a new tile file (`sync-casaos-compose`, which stays a step for the owner to approve) | `deployment/casaos/` | the G4 drill (`REA_DRILL_ENV_STYLE=new`, passed in part 3) |

## 3. Rollback

| From R2 back to | Desktop | Hub settings |
|---|---|---|
| R1 | the R1 package puts `optermix` back as the program; the link from R2 is replaced | R1's Hub reads `OPTERMIX_HUB_*`: a rewritten `.env` keeps working |
| 0.12.0 or older | as above | that Hub reads only `REA_*`: restore `.env.rea-backup` (the release notes say so); the live tile is unaffected unless its file was applied |

## 4. Decisions for the owner

| # | Question | Proposal |
|---|---|---|
| Q1 | Order | R2 on its own branch now, merged after R1 is released (section 0) |
| Q2 | Windows old name | Keep a small `optermix.exe` until 1.0 that starts `optermix-desktop.exe` with the same arguments: taskbar pins made from the running window, scripts and agents that call `optermix.exe` keep working (there is no AppUserModelID, and Windows has no links). The alternative (no old name, as the brand plan says) can break those pins and calls once |
| Q3 | `opx` CLI | Leave it for a later slice: additive, and whether the name collides on the target systems is NOT CONFIRMED. R2 then holds only the rename and the templates |
| Q4 | `.env` rewrite | As in B3: ask, back up, never automatic |

Owner's answers, 2026-12-15: Q1 own branch, merged after R1 is released; Q2 a small `optermix.exe`
launcher until 1.0; Q3 `opx` in a later slice; Q4 ask, back up, never automatic.

## 5. Risks

| Risk | Level | Covered by |
|---|---|---|
| Launchers or scripts that call `optermix` | MEDIUM | links (Linux), Q2 (Windows), A5 checks |
| A Windows taskbar pin to `optermix.exe` | MEDIUM | Q2; the pin itself NOT CONFIRMED |
| A rewritten `.env` read by a 0.12.0 Hub after a rollback | MEDIUM | the `.env.rea-backup` copy; release notes |
| Conflicting old and new values in one `.env` | LOW | the Hub refuses to start and names both (R1, tested) |
| Upstream sync conflicts in `src/main.rs` | LOW | only lines marked as our changes |

## 6. Not in R2

Removing the old names or links (1.0), the CasaOS app id (G7, owner's choice with a drill), the
`opx` CLI (if Q3 is accepted), anything in section "Never for branding" of the brand plan.

## 7. Progress (branch `milestone/m12-r2`)

- 2026-12-15, part A (A1-A5): `--version`/`--help`/stderr say `optermix-desktop` (`src/rea.rs`
  `PROGRAM`); Linux: `/opt/optermix/optermix-desktop`, `optermix` a link (deb) or a two-line launcher
  (tar.gz), `/usr/bin/optermix-desktop` added, `Exec=` the new file, app id and `StartupWMClass`
  unchanged; Windows: `optermix-desktop.exe`, the Start-menu shortcut targets it, `CloseApplication`
  lists both, and `optermix.exe` is the new launcher crate `crates/optermix-launcher` (same icon and
  names; it attaches to the caller's console, passes arguments and the exit code); the upgrade
  harnesses check that both names start the same build (E2E-25). Local: desktop CLI tests, packaging
  tests 12 / 0, a test package's deb links, tar.gz launcher and `Exec=` checked, the launcher on
  Linux (arguments, exit code, missing program). Windows parts run in CI only.
- 2026-12-15, part B (B1-B4): the self-host compose files read every setting as
  `${OPTERMIX_<X>:-${REA_<X>:-default}}` and give the Hub **both** container names with one value
  (a YAML anchor), so a rollback to a 0.12.x image (`./install.sh --no-build`) keeps its settings;
  `.env.example` and `docs/SELF-HOST-DEPLOYMENT.md` name only `OPTERMIX_*`; new
  `deployment/self-host/env-rename.sh` (backup `.env.rea-backup` 0600, values and other lines kept,
  refuses a mix of names or an existing backup), offered by `install.sh` only when it builds and only
  at a terminal (default no); `healthcheck.sh` and `backup.sh` read the new names first. The CasaOS
  file gives the Hub only `OPTERMIX_HUB_*` (CasaOS rewrites the file when a setting is edited in its
  UI, so a second name could drift); it needs an R1 or later image, and going back is applying the
  older release's file, as before. The live tile is unchanged. Tests: `scripts/compose-names.test.py`
  (old, new, both; `docker compose config` only) 3 / 0, `scripts/env-rename.test.py` 5 / 0, both in
  the `self-host-image` job; its smoke test now starts the Hub with both names.
