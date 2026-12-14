# Staging validation package: herdr-core 0.1.23 (Milestone 11)

Written 2026-12-11 (final validation). Nothing in this folder has been run. The scripts were only
syntax-checked (`bash -n`; `shellcheck` is not installed on the host where they were written).

herdr-core **0.1.22 stays the baseline**. 0.1.23 is not adopted until the tests here pass on a
dedicated staging machine and the owner accepts the results. Until that machine exists, blockers
**B1** (execution tests T1-T6, W1) and **B2** (reproducible build comparison, R1) stay **BLOCKED**
(`../MILESTONE-11-BLOCKERS.md`; owner decision OD-12, `design/ARCHITECTURE-DECISIONS.md:81`).

## What is in the package

| File | Purpose |
|---|---|
| [TEST-PLAN.md](TEST-PLAN.md) | Every test: T1-T6, W1, R6, R7, reproducible build (R1), Authenticode, rollback to 0.1.22. Preconditions, fixtures, commands, expected result, evidence, cleanup |
| [FIXTURES.md](FIXTURES.md) | What to bring to the machine: artifacts, roots and CRLs, source checkout, test user, folders |
| [INTEGRITY.md](INTEGRITY.md) | SHA-256 of every artifact, the Authenticode facts found offline, how to re-verify |
| [ROLLBACK-TESTS.md](ROLLBACK-TESTS.md) | Going back to 0.1.22: core binary, Hub image, desktop, state written by 0.1.23 |
| `scripts/` | Non-destructive shell scripts. Each sources `scripts/guard.sh` and refuses to run unless `STAGING_CONFIRMED=1` and the hostname check pass |

Background: [../evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](../evidence/stageF-core/CORE-0.1.23-VERIFICATION.md)
(stage F static checks and the "Final validation" section of 2026-12-11), and
`design/upstream/HERDR-CORE-COMPARISON.md`.

## What the staging machine must be

| Requirement | Why | How to show it (evidence) |
|---|---|---|
| **Dedicated**: a physical machine or a VM on a host other than the production homelab | OD-12: an upstream binary is never executed on the production host | `scripts/00-preflight.sh` output; the operator's note of where the machine runs |
| **No production keys**: no SSH keys, Hub tokens, device keys, vault keys, GitHub tokens, cloud credentials, password stores or keyrings of the production system | a compromised binary under test must find nothing worth taking | `ls -la ~/.ssh ~/.config` of the test user (empty or absent) in the preflight log |
| **No production network**: not on the production LAN or VPN; networking **off** during execution tests (no default route); on only during preparation, to fetch artifacts | OD-12 ("networking off during the tests"); the core under test must not reach production services or the internet | `ip route` in the preflight log shows no default route; `00-preflight.sh` fails otherwise |
| **Snapshot and rollback**: a snapshot (VM snapshot, file-system snapshot or a re-imageable disk) taken after preparation and before the first execution test; restored or destroyed afterwards | the tests run unsigned upstream code; nothing they leave behind may survive | snapshot id in `STAGING_SNAPSHOT_ID` (recorded by every script); the operator's restore note |
| **Unprivileged test user**, no `sudo` rights needed by any test | resume and PATH behave differently as root; root is never a mitigation | `id` in the preflight log; the scripts refuse uid 0 |
| Linux x86-64 (Ubuntu 24.04 or Debian 12) for T1-T6, R6, R7, R1; a separate **Windows 11 x86-64** machine or VM for W1-b, T1-d and the Windows rows of T5 | the core's PATH and resume code differ per platform | `uname -a`, `/etc/os-release`; `winver` on Windows |
| Docker on the Linux machine for the Hub-image rows (T1-c, T4-c, T5) | the Hub runs the core inside its container | `docker version` in the evidence |
| Short work folder path (for example `/srv/stg`) | the core refuses socket paths over the system limit (`core@v0.1.23:crates/herdr-core/src/paths.rs:36-45`) | `STAGING_WORKDIR` in each evidence header |

The machine must **not** be: the production homelab, a machine that has run the production Hub,
a developer's daily machine, or anything that holds the production `~/.config/herdr-rea`,
`~/.config/optermix`, `/DATA/AppData` or a container named `herdr-rea-gateway`. `scripts/guard.sh`
refuses to run where any of these exist.

## How to run (on the staging machine only)

```sh
export HISTFILE=                       # test shells keep no history
export STAGING_CONFIRMED=1             # I confirm this is the dedicated staging machine
export STAGING_HOSTNAME="$(uname -n)"  # checked again by every script
export STAGING_DENY_HOSTNAMES=<production host name>[,<other>]
export STAGING_WORKDIR=/srv/stg        # empty folder owned by the test user
export STAGING_ARTIFACTS=/srv/stg-in/artifacts   # FIXTURES.md section 1
export STAGING_FIXTURES=/srv/stg-in/fixtures     # FIXTURES.md section 2
export STAGING_SNAPSHOT_ID=<id of the snapshot taken before the tests>
scripts/00-preflight.sh
scripts/10-verify-integrity.sh
scripts/20-verify-authenticode.sh
CORE_VERSION=0.1.22 scripts/30-t1-path-order.sh   # baseline
CORE_VERSION=0.1.23 scripts/30-t1-path-order.sh
CORE_VERSION=0.1.23 scripts/40-t4-resume.sh
scripts/70-rollback.sh
```

Then the manual parts of [TEST-PLAN.md](TEST-PLAN.md) (Hub image, connector, Windows, T2, T3, T5,
R1). Evidence lands in `$STAGING_WORKDIR/evidence/`; copy it off the machine (read-only medium)
before the snapshot is restored, and record results as a new dated file under
`docs/milestones/M11/evidence/` (or the M12 evidence folder). A result is PASS only when the
test was executed and its expected result was seen; otherwise it stays BLOCKED or NOT CONFIRMED.

## What the scripts do and do not do

- They write only under `STAGING_WORKDIR`; they never delete, move or change anything outside it.
- They run the herdr-core binaries **only** after `10-verify-integrity.sh` has matched every hash,
  each in its own core session (`HC_SESSION=staging-…`) with its own `XDG_*` folders under the
  work folder, and they stop only the cores they started (`hc server stop` for that session).
- They never use `sudo`, never run as root, never touch Docker containers, never reach the
  network themselves.
- `40-t4-resume.sh` changes a state folder's mode (case H) only when `T4_NEGATIVE_CONTROLS=1`, and
  only on its own test folder, to confirm upstream's safety switch. Weakening permissions is
  **never** an OpTermix mitigation.
