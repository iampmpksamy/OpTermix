# M12-S5 (#100): backend rebranding release R1, part 1

**Status: PART 1 IMPLEMENTED on branch `milestone/m12-supply-chain`, 2026-12-14. Not merged, not
released** (a release that changes names needs the owner's word, M12-SCOPE priority 6).
Plan: [../../../design/branding/BRAND-MIGRATION-PLAN.md](../../../design/branding/BRAND-MIGRATION-PLAN.md)
groups G1, G2, G4, G9, G10. Never renamed (rule 3, G7-G9): subprotocols, signed-string contexts,
auth schemes, the session cookie, storage keys, key-store names, core sessions, the Hub's files,
the MSI UpgradeCode, app ids, the CasaOS app and volumes.

## What changed

| Group | Change | Where |
|---|---|---|
| G1 | crate `rea-protocol` → `optermix-protocol`, folder `protocol/optermix-protocol/`; every dependent, the three lockfiles that list it, CI, the Hub Dockerfile, the upgrade scripts' version bump, the Android and web fixture paths, live docs. History records (evidence, M00-M11 reports, design) keep the old name. The image drills archive the whole `protocol/` folder, so an old revision (with `rea-protocol`) still builds | 151 files |
| G2 | the two `--version` parsers accept `herdr-app <v>` and `optermix-desktop <v>` until 1.0 (the program rename itself is R2) | `src/update.rs` `version_text`, `scripts/package-linux.py` |
| G4 step 1 | the Hub reads `OPTERMIX_HUB_<X>` first, then `REA_GW_<X>` / `REA_HUB_<X>` (all 20 settings); both set and different: it refuses to start naming both; one log line lists the names read; error texts say "OPTERMIX_HUB_X (or the old REA_…)"; `GET /api/v2/settings/ecosystem` gains `hub_name_env`, and the web hint names the variable actually used. Compose files and `.env` keep `REA_*` (step 2; switching them is R2) | `gateway/src/config.rs`, `main.rs`, `api_v2.rs`, `proxy.rs`, `web/src/app/pages/settings.*` |
| G9 | mods may import the host module as `"optermix"`; `"herdr"` stays. One module under two names (`HostModule::alias`) | `crates/herdr-shell/src/host_modules.rs`, `src/mods.rs` |
| G10 | CLI help names the installed `optermix`; "Herdr" → "OpTermix" in this app's CLI and agent messages (`control.rs`, `commands.rs`, `wsl/write-text.sh`); agent guide title "# OpTermix app"; `app.update_core` text describes the pinned core; notices title "OpTermix third-party notices" (file regenerated); **name-check** now also fails on a plain "Herdr" naming this app in the files whose text people and agents read (CLI, commands, setup, the web app, the notices script), with upstream credits allowed | see files; `scripts/name-check.mjs` `checkPlain` |

Also: `THIRD-PARTY-NOTICES` regenerated. The SEC-12 `p521` update had changed `Cargo.lock` without
it, which failed `third_party_notices_are_current_and_complete` in CI run `157608e8`. This commit fixes that.

## Not in part 1

| Item | Why / when |
|---|---|
| ~~The rest of `defaults/AGENTS.md`~~ | **done in part 2** (below) |
| ~~TypeScript declarations for `"optermix"`~~ | **not needed**: each mod's generated typings emit one `declare module` per registered module, so `"optermix"` is typed like `"herdr"`; the locked `api/` files are unchanged |
| ~~G4 drill: `scripts/m10-upgrade-drill.sh` with a `.env` of only `REA_*`, only `OPTERMIX_*`, both~~ | **done in part 3** ([M12-S5-R1-PART3.md](M12-S5-R1-PART3.md)): 24, 24, 25 pass, 0 fail |
| G2 proof in the upgrade harnesses (`upgrade.sh` device w, `upgrade.ps1`) | the CI upgrade jobs run them on this pull request |
| E2E-25 (#234) | its own card |

## Results (local, Linux, 2026-12-14, every Rust job through `scripts/heavy.sh`)

| Check | Result |
|---|---|
| `protocol/optermix-protocol`: `cargo test --locked`, `--all-features` | 157 / 182 passed, 0 failed |
| `crates/optermix-migrate`: `cargo test --locked` | 36 passed (a run with long scratch `XDG_*` folders hit the Unix socket path limit in one test; run as CI runs it, all pass) |
| `connector`: `cargo test --locked` | 232 passed |
| `gateway` (Hub): `cargo test --locked` | 220 passed, incl. the G4 proof test |
| desktop: `cargo test --release --bin herdr-app` | 746 passed; only the 5 known upstream GPUI failures; incl. the G9 alias test and the G2 parser test |
| desktop: `--test notices --test commands --test skill` | pass, after `THIRD-PARTY-NOTICES` was regenerated |
| `cargo metadata --locked` in all five workspaces after the rename | consistent |
| `scripts/upstream-pins check`, `node scripts/name-check.mjs` (with the plain-name rule), `node --test scripts/name-check.test.mjs` (14) | PASS |
| `scripts/dependency-scan`, the SBOM, release-validate, lock-set and monitor tests | PASS |
| Web unit tests, Android tests | not run here; the CI web-gateway and android jobs run them |

## Threat review (what this part adds)

| Threat | Assessment |
|---|---|
| A forgotten `.env` with old names | still read; nothing an existing install sets changes meaning |
| Two names set differently (silent wrong value) | the Hub refuses to start and names both |
| A secret value in the "settings read from" log line | only variable names are logged, never values |
| Mods gain anything new | no: the same module, same functions, under a second name |
| Crate rename changes anything on the wire or on disk | no: compile-time name only; subprotocols, contexts and stored names are untouched (G7-G9) |
| TM-26 secret scan | no new store, log value, API secret or export; `hub_name_env` is a variable name; scan below |

## Rollback

Revert the commit. Old names keep working throughout, so a reverted Hub reads the same `.env`.

## Part 2 (2026-12-14)

`defaults/AGENTS.md` (52 lines) and `src/SKILL.md` (8 lines, plus `optermix feedback`): "Herdr" meaning
this app now says OpTermix; "every Herdr client" says herdr-core client. Kept on purpose: the layout
names "Herdr" (main) and "Herdr 98", "upstream Herdr", the two "as in Herdr" comparisons with upstream,
and the upstream credits in the frame screens. Tests: `--test skill`, `--test commands` and the
desktop `rea::`, `mods::`, `commands` tests pass (110).
