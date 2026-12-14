# M12-S7 (#102): Settings › Updates › Runtime & Dependencies

**Status: IMPLEMENTED on branch `milestone/m12-supply-chain`, 2026-12-14. Not merged.**
Design: [../../../design/upstream/UPSTREAM-INTEGRATION-PLAN.md](../../../design/upstream/UPSTREAM-INTEGRATION-PLAN.md)
section 6. Rule kept: the app never contacts Herdr's servers; Check asks only OpTermix's own GitHub
repository, and only when pressed.

## Fields and their sources

| Field | Desktop | Web (Hub and machines) | Android | Source |
|---|---|---|---|---|
| Installed OpTermix version | yes | Hub version | Hub version | the build's version |
| Core in use | yes, with "matches the pin" | each machine's core | — | the core's hello (desktop); the Hub's machine records (web) |
| Pinned core | yes | yes | yes ("Hub runtime" row) | `upstream/upstream-lock.toml`, compiled in: `src/core_pin.rs` `VERSION`, `gateway/src/core.rs` `PINNED_CORE` (both checked by `scripts/upstream-pins`) |
| Core matches the pin | yes / other version / other binary / unknown | yes / other version / unknown | — | version compare; desktop also the binary's SHA-256 against the lock, measured once per start (not inside WSL) |
| Upstream last checked | yes | — | — | the lock's `last_checked` (`core_pin::LAST_CHECKED`, pinned) |
| Upstream candidate, compatibility, staging status, report | yes, on Check | — | — | the newest `upstream/reports/*-compatibility-matrix.json` in OpTermix's repository (written by `upstream-compatibility.yml`); "Open report" opens its `.md` on GitHub |
| Update availability | existing "OpTermix releases" row | — | existing "Get the apps" | OpTermix's GitHub releases, on Check GitHub |
| Rollback | yes | — | — | the newest published release older than this one, from the same releases check |

## What changed

| File | Change |
|---|---|
| `src/update.rs` | `status().runtime`: pinned, running, binary hashes, `matches`, `upstream_checked`; the core binary is hashed once per start (`update::start`, every build) |
| `src/core_pin.rs`, `scripts/upstream-pins` | `LAST_CHECKED` pinned to the lock (51 rules with the Hub's `PINNED_CORE`) |
| `defaults/frame/settings/main.js` | group "Runtime & Dependencies"; `checkCandidate` reads only `api.github.com/repos/<OpTermix>/contents/upstream/reports` and a `raw.githubusercontent.com/<OpTermix>/` file; the releases check also keeps the previous release for Rollback |
| `gateway/src/api_v2.rs`, `gateway/src/core.rs` | `GET /api/v2/runtime` (owner session): Hub version, pinned core, oldest accepted core, every machine's core and whether it is the pin; the public `GET /api/v2/hub` gains the optional `pinned_core` |
| `protocol/.../wire_pairing.rs` | `HubIdentity.pinned_core: Option<String>` (`serde(default)`, skipped when absent): old clients ignore it, new clients read an old Hub |
| `web/src/app/pages/settings.*`, `web/src/app/core/hub.ts` | "Runtime & Dependencies" card in Settings › Server |
| `android/.../HubClient.kt`, `ui/Settings.kt` | "Hub runtime" row: Hub version and pinned core, from the public identity |

## Results (local, Linux, 2026-12-14, through `scripts/heavy.sh`)

| Check | Result |
|---|---|
| desktop `cargo test --release --bins --test commands --test notices --test skill` | 748 passed; only the 5 known upstream GPUI failures; incl. `update::tests::the_runtime_row_says_whether_the_core_in_use_is_the_pin` |
| Hub (`gateway`) | 221 passed, incl. `runtime_shows_the_pin_and_each_machines_core_to_the_owner_only` |
| protocol (default / all features) | 157 / 182 passed |
| connector | 232 passed |
| migration crate | 36 passed |
| web: `ng test --watch=false`, `ng build` | 141 tests passed (20 files), build complete |
| `node --check` of the settings screen, `scripts/upstream-pins check` (51 rules), name-check | pass |
| Android | not built here; the CI android job builds and tests it |

## Threat review (what this slice adds)

| Threat | Assessment |
|---|---|
| The app contacts upstream | never: Check reads only OpTermix's repository on GitHub, on a press |
| A report address pointing elsewhere | the file list must come from `api.github.com/repos/<OpTermix>/…` and the file's `download_url` must start with `https://raw.githubusercontent.com/<OpTermix>/`; "Open report" builds the GitHub URL from a name that matches a strict pattern |
| A crafted report's text | shown as text only (no HTML); fields are read as plain values |
| New information on a public endpoint | `pinned_core` on `GET /api/v2/hub`: already implied by the public Hub version; nothing secret |
| Machine data to non-owners | `GET /api/v2/runtime` needs the owner's session (test: 401 without it) |
| Hashing the core binary | reads the file once, in a background thread; the hash is shown, never sent |
| TM-26 secret scan | no store, log, secret or export added; scan below |

## Rollback

Revert the commit. The optional `pinned_core` field disappears from the Hub answer; clients that read
it treat it as absent.
