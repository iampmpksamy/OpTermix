# CI integration plan for the hand-run Hub security suites

Milestone 11 final validation, 2026-12-11. Tree: branch `milestone/m11-architecture`, product
code identical to `main` `01311af7` (release 0.12.0). This file is a plan only. No workflow file
was changed. The run results it cites are the ones in
[REGRESSION-RESULTS.md](REGRESSION-RESULTS.md), executed on 2026-12-10 (UTC) on the homelab host.

## 1. Which suites these are

The M11 reports say "12 of 13 Hub suites are not in CI"
([MILESTONE-11-SECURITY-REPORT.md](../../MILESTONE-11-SECURITY-REPORT.md) row S7;
[TECHNICAL-DEBT.md](../../../../../design/audit/TECHNICAL-DEBT.md) I2;
[CODEBASE-AUDIT.md](../../../../../design/audit/CODEBASE-AUDIT.md) section 8.2). The thirteen are
the files in `gateway/tests/`. CI runs one of them, `e2e.mjs`, in the `web-gateway` job
(`.github/workflows/ci.yml:330-335`). The twelve that no workflow runs:

| # | Suite | What it covers (from its header) | Needs beyond the Hub and connector debug builds |
|---|---|---|---|
| 1 | `m08-pairing.mjs` | Hub identity, step-up, pairing, devices, trusted-proxy client address (TM-04, TM-05, TM-10, TM-14, TM-20, TM-28, TM-29) | herdr-core 0.1.22; Python 3 (sqlite3) |
| 2 | `m08-sync.mjs` | sync bus `rea-sync.v1`, machine registry, leases `rea-terminal.v1/v2`, Hub restart and crash (TM-12, TM-13, TM-20) | herdr-core 0.1.22 |
| 3 | `m08-connector.mjs` | `rea-connector.v1` end to end with the real connector: impostor key, replay, stale proof, flood, revocation (TM-01, TM-06, TM-07, TM-08, TM-13, TM-20) | herdr-core 0.1.22 |
| 4 | `m08-security.mjs` | the M08 threat-model pass: cookie, Origin, step-up, kill switch, storm, audit, secret scan (TM-01, TM-10..TM-16, TM-20..TM-22, TM-26, TM-27, TM-30, TM-31) | herdr-core 0.1.22; 60 s storm phase |
| 5 | `m08-files.mjs` | Files and Git on the owning machine, confinement, replay (TM-19) | herdr-core 0.1.22; git; optional sshd fixture for the Hub-SSH leg |
| 6 | `m08-machines.mjs` | machine import, duplicates, host-key confirmation, migration review (TM-18) | Docker sshd fixture `rea-m06-sshd` (built from the vendored core) |
| 7 | `m08-migrate.mjs` | database v1 to current schema and rollback with the real 0.7.0 gateway | a 0.7.0 gateway binary |
| 8 | `m10-migrate.mjs` | database v2 to v3 and rollback with a real 0.9.x Hub (gate 15) | a 0.9.x Hub binary |
| 9 | `m10-mobile.mjs` | phones and tablets: signed requests, route list, revocation, pinned Hub key (TM-32..TM-38) | herdr-core 0.1.22 |
| 10 | `lifetime-e2e.mjs` | gateway restart keeps the program; core restart ends it, nothing re-run | herdr-core 0.1.22; `scripts/m07-gateway-run.sh` |
| 11 | `ssh-e2e.mjs` | SSH machines through the M07 v1 routes | two sshd fixture containers at once (`rea-m06-a`, `rea-m06-c`) |
| 12 | `agents-e2e.mjs` | real coding agents (Claude Code, Antigravity) through the gateway | installed, signed-in agent CLIs and a trusted folder |

Related hand-run checks that are also outside CI and belong to the same job: `connector/tests/gateway_pairing.mjs`
(the connector CLI against a real Hub), `scripts/m08-sandbox.sh self-test` (the sandbox guards),
`scripts/m08/cutproxy.test.mjs`, and the M09 branding proofs `scripts/m09-sandbox-isolation.mjs` and
`scripts/m09-s2-home-move.mjs`.

## 2. Result of the review and of this run

Each suite's code was read before it ran (header, what it starts, what it deletes). All of them
start their servers on 127.0.0.1, keep their data in a sandbox folder or a work folder they are
given, and destroy their run at the end. None needs a secret.

| # | Suite | Safe to run here? | Run 2026-12-10 (UTC) | Result |
|---|---|---|---|---|
| 1 | `m08-pairing.mjs` | yes (sandbox Hubs) | 21:52:50-21:53:21 | PASS 72 / 0 |
| 2 | `m08-sync.mjs` | yes (stops only its own Hub pid) | 21:53:21-21:54:25 | PASS 47 / 0 |
| 3 | `m08-connector.mjs` | yes | 21:54:25-21:55:47 | PASS 54 / 0 |
| 4 | `m08-security.mjs` | yes (cores and connectors with a neutral shell and throwaway HOME) | 21:57:25-21:59:54 | PASS 35, 1 OBSERVED (TM-30 = accepted risk AR-2), 1 INFO, 0 FAIL |
| 5 | `m08-files.mjs` | yes, without the optional SSH leg | 21:56:56-21:57:25 | PASS 40 / 0 |
| 6 | `m08-machines.mjs` | yes: one loopback sshd container named `rea-m06-*`, isolated ssh wrappers, never `~/.ssh` | 22:09:40-22:12:03 | PASS 40 / 0 |
| 7 | `m08-migrate.mjs` | yes (old binary kept in `.tools/m08/s4/bin`) | 21:56:43-21:56:53 | PASS 14 / 0 |
| 8 | `m10-migrate.mjs` | yes (0.9.0-dev Hub kept in `.tools/m09/s8/new`) | 21:56:53-21:56:56 | PASS 8 / 0 |
| 9 | `m10-mobile.mjs` | yes | 21:55:47-21:56:43 | PASS 28 / 0 |
| 10 | `lifetime-e2e.mjs` | yes (kills only its own gateway pid; stops only its own core session). Note: it finds its program with `pgrep -f '^sleep 1000$'` across the host, so another such process on the host would confuse it | 22:09:29-22:09:39 | PASS 10 / 0 |
| 11 | `ssh-e2e.mjs` | not run: two sshd containers at once; it uses the M07 v1 routes | - | SKIPPED |
| 12 | `agents-e2e.mjs` | no: real signed-in coding agents | - | SKIPPED |

Also run: `connector/tests/gateway_pairing.mjs` 18 / 0, the connector harness 35 PASS / 1 INFO /
1 SKIP (Windows-only phase), the sandbox self-test 26 / 0, `e2e.mjs` 53 / 0, `cutproxy.test.mjs`
8 / 0, and the two M09 branding proofs (6 / 0 and 10 / 0). Commands, logs and durations:
[REGRESSION-RESULTS.md](REGRESSION-RESULTS.md) section 3.2.

## 3. Proposed CI design

### 3.1 Where

One new job, `hub-suites`, in the existing `.github/workflows/ci.yml` (the M09 follow-up merged all
workflows into this one file; a separate workflow would bring back the split). It reuses the
`changes` job's buckets.

### 3.2 Trigger

- `pull_request` and `push` to `main` when the `web` or `connector` bucket is on (the suites test
  `gateway/`, `connector/`, `protocol/`, `crates/`, `scripts/`). Docs-only changes skip it, as today.
- `workflow_dispatch`: always (every bucket is on).
- `schedule` (the Monday run): add `hub-suites` to the scheduled set. The weekly run today does only
  the security bucket (`ci.yml:57`); a weekly run of these suites catches drift from a changed runner
  image or a changed dependency even in weeks without code changes. This needs one change in the
  `changes` job: a `hub_suites` output that is `true` for `schedule`.

### 3.3 Steps (Linux, `ubuntu-24.04`)

1. Checkout without credentials (`persist-credentials: false`), Rust 1.95.0, Node 22.23.5.
2. Fetch and verify herdr-core 0.1.22 exactly as the other jobs do (pinned URL, two SHA-256 checks).
3. `cargo build --locked` in `gateway/` and in `connector/` (debug builds: the suites look for
   `gateway/target/debug/optermix-hub` and `connector/target/debug/optermix-connector`). Use the
   same cache key style as `connector-linux`. Better: make `connector-linux` upload both debug
   binaries as a short-lived artifact and let `hub-suites` download them (`needs: connector-linux`),
   so they are built once.
4. `bash scripts/m08-sandbox.sh self-test` first: if the guards fail, nothing else runs.
5. Each suite in its own step with `if: ${{ !cancelled() }}`, so one failure does not hide the
   others, each with `M08_SANDBOX_ROOT=$GITHUB_WORKSPACE/.tools/m08/<2-3 letters>` (the root must be
   inside `.tools/m08` and short: socket paths are limited to 107 bytes), a fixed loopback port,
   and `M08_SCOPE=0` (no `systemd-run --user` on the runner).
6. Old binaries for the two migrate suites: build them from their tags in the job, like
   `upgrade-linux` builds 0.8.0 (`git worktree add $RUNNER_TEMP/v070 v0.7.0`, then
   `cargo build --locked --release --manifest-path .../gateway/Cargo.toml`), and cache them by tag
   (they never change). Same for a 0.9.x Hub (`v0.9.1`).
7. `m08-machines`: build the fixture image with `scripts/m06-ssh-fixture.sh` (Docker is on the
   runner) and run `scripts/m08/s13-machines-e2e.sh suite`; its trap removes the container.
8. Upload every `out.json` and the copied logs as one artifact (retention 7 days), as
   `connector-linux` does. The suites already redact keys, tokens and codes.

### 3.4 Secrets

None. Every suite makes its own owner, password, keys and pairing codes inside its sandbox. No
GitHub secret, no registry login, no network service other than the pinned core download and the
crate and npm registries is needed. `permissions: contents: read` is enough.

### 3.5 Runtime

Measured here (homelab host, debug builds already built, `heavy.sh` with 2 cargo jobs):

| Part | Measured |
|---|---|
| suites 1-5, 7-10 plus `gateway_pairing.mjs`, the harness and the self-test | about 9 minutes together (sum of 21:51:06-21:59:54 without `e2e.mjs`) |
| `m08-machines` with the fixture image already built | 143 s |
| debug builds of the Hub and the connector from a warm cache | 31 s and 23 s |

Expected on a hosted runner (estimate, NOT CONFIRMED): 15 to 25 minutes for the cold debug builds
without a cache (the connector job's build is of the same size), about 10 to 15 minutes for the
suites, 5 minutes for the fixture image, and 5 to 10 minutes for each old tag build until cached.
A `timeout-minutes: 60` gives room. The job runs in parallel with the other jobs, so it adds no
wall time to a pull request unless it is the slowest job; `desktop-linux` (90-minute limit) stays
the longest.

### 3.6 Flakiness risk and how to keep it low

| Risk | Where | Mitigation |
|---|---|---|
| Timing races under a slow or busy runner | `m08-connector` TM-08 hijack check (S19-SEC-3, `docs/MILESTONE-08-TEST-REPORT.md` "About the one failure"); `m08-security` storm phase (memory growth under 50 MB in 60 s); `m08-sync` take race | run the suites one after another inside the job (each hosted job has its own VM, so other jobs do not compete); keep the hard checks as they are, and record the timing figures in the JSON so a flaky check can be told from a broken one; allow one automatic re-run of a failed suite only if its JSON names a timing check, and report both runs |
| Rate limits that carry over between specs | `m08-pairing` (sixth request in 10 minutes is refused, 429), as seen in M10's first CI run of `m10-phone` (`docs/MILESTONE-10-PLAN.md`) | each suite starts a fresh sandbox Hub, which already resets the in-memory counters; never share one Hub between suites |
| Port collisions | all suites | one fixed port per suite, all different, all on 127.0.0.1 |
| Socket path length | every sandbox suite | short `M08_SANDBOX_ROOT` names (two or three letters); `$GITHUB_WORKSPACE` on hosted runners is short enough (`/home/runner/work/OpTermix/OpTermix`) |
| Docker pull or build failure | `m08-machines` | build the image from the checkout (no pull of a third-party image except the base); retry the build once |
| Leftover processes | all | the suites destroy their runs; the runner VM is thrown away anyway |
| A known timing-sensitive Rust test outside these suites | `connector/tests/files.rs::files_and_git_off_are_capability_disabled_and_a_commit_is_never_replayed` (see REGRESSION-RESULTS.md) | it is already in CI (`connector-linux`); fix the test to wait for `Env::arbiter_settled` before it counts core calls (a test change, for M12) |

### 3.7 What stays out of CI

| Suite | Why | Instead |
|---|---|---|
| `agents-e2e.mjs` | needs real, signed-in coding-agent CLIs and a folder the agent already trusts; in CI that would need agent credentials as secrets | keep it a manual release check; for CI, an equivalent run with the fake agent `scripts/m08/fake-agent.mjs` (what `scripts/m08/s11-agents-e2e.mjs` and the web `m08-answer` spec use) covers the Hub side |
| `ssh-e2e.mjs` | uses the M07 `/api/v1` machine routes and two fixture containers; its add path skips step-up (open item 26(f) in `docs/evidence/m08/open-items.md`) | either port it to the v2 routes and add it, or retire it in favour of `m08-machines.mjs` (owner or lead decision) |
| `m09-sandbox-isolation.mjs`, `m09-s2-home-move.mjs` | need `dbus-run-session` and `gnome-keyring-daemon` (apt packages on the runner) and an 0.8.0 connector binary | possible later: install `dbus` and `gnome-keyring` on the runner, build the 0.8.0 connector from `v0.8.0` as `upgrade-linux` already does |

## 4. Order of work (for M12-S8)

1. Add `hub-suites` with the seven suites that need nothing extra (1, 2, 3, 4, 5 without SSH, 9, 10)
   plus `gateway_pairing.mjs` and the sandbox self-test. Make it blocking after three green runs.
2. Add the two migrate suites with the tag builds and their cache.
3. Add `m08-machines` with the fixture image, and the SSH leg of `m08-files`.
4. Decide `ssh-e2e` and `agents-e2e` (section 3.7).
5. Add the job to the weekly schedule.

## 5. NOT CONFIRMED

- The runtimes above are from one run on the homelab host (2 cargo jobs, `nice`). GitHub-hosted
  runner times were not measured.
- Whether `systemd-run --user` works on a hosted runner was not tested; the plan avoids it with
  `M08_SCOPE=0`.
- Whether the runner's `/home/runner/work/...` path keeps every socket path under 107 bytes was
  computed from the path length, not run.
