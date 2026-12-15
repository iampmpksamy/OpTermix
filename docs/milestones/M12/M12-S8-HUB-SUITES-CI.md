# M12-S8 (#103): hand-run Hub suites in CI

**Status: IMPLEMENTED on branch `milestone/m12-supply-chain`, 2026-12-14. Not merged.** The first CI
run of the new job is the next push of this branch. Plan followed:
[../M11/evidence/final-regression/SECURITY-SUITES-CI-PLAN.md](../M11/evidence/final-regression/SECURITY-SUITES-CI-PLAN.md)
section 4, steps 1-3 and 5 (GAP-ANALYSIS risk 9).

## What was added

| File | What |
|---|---|
| `scripts/ci/hub-suites.sh` | runs any of 12 suites one after another, each in its own sandbox under `.tools/m08/<short name>` on its own 127.0.0.1 port with `M08_SCOPE=0`; every suite runs even when an earlier one failed; JSON, log and `summary.tsv` per run; exit 0 only when all passed. The same script runs by hand |
| `.github/workflows/ci.yml` job `hub-suites` | on changes to the Hub, web, connector, protocol, crates or scripts, and on the weekly schedule. Fetches and checks herdr-core 0.1.22, builds the debug Hub and connector, builds the 0.7.0 gateway and the 0.9.1 Hub from their tags (cached by tag), runs all 12 suites, writes a summary table and uploads every JSON and log (7 days). `contents: read`, no secret |

## Suites

| Suite | Script | Local run 2026-12-14 (through `scripts/heavy.sh`) |
|---|---|---|
| sandbox guards | `scripts/m08-sandbox.sh self-test` | PASS (2 s) |
| connector CLI pairing | `connector/tests/gateway_pairing.mjs` | PASS 18 / 0 (6 s) |
| M08 pairing | `gateway/tests/m08-pairing.mjs` | PASS (31 s) |
| M08 sync | `gateway/tests/m08-sync.mjs` | PASS (62 s) |
| M08 connector | `gateway/tests/m08-connector.mjs` | PASS 54 / 0 (79 s) |
| M10 phones and tablets | `gateway/tests/m10-mobile.mjs` | PASS (56 s) |
| M08 files and Git | `gateway/tests/m08-files.mjs` | PASS 40 / 0 (29 s) |
| M08 security pass | `gateway/tests/m08-security.mjs` | PASS 35 / 0 (150 s) |
| session lifetime | `gateway/tests/lifetime-e2e.mjs` | PASS (8 s) |
| database v1 → current, 0.7.0 gateway | `gateway/tests/m08-migrate.mjs` | PASS (8 s; old binary kept from M08) |
| database v2 → v3, 0.9.x Hub | `gateway/tests/m10-migrate.mjs` | PASS (3 s; old binary kept from M09) |
| machine registry, sshd fixture | `scripts/m08/s13-machines-e2e.sh suite` | CI only (a Docker container; not started on this host, which runs the production containers) |

Still outside CI, as the plan says (3.7): `agents-e2e.mjs` (real, signed-in coding-agent CLIs) and
`ssh-e2e.mjs` (M07 v1 routes and two sshd containers): an owner or lead decision, OC-20.
**Decided 2026-12-15** ([OC-20-AGENT-AND-SSH-SUITES.md](OC-20-AGENT-AND-SSH-SUITES.md)): the fake-agent
suite runs in the new `agents-suite` job; `ssh-e2e.mjs` is retired and its checks moved to
`m08-machines`.

First CI run (`d5c576ae`): 11 of 12 suites PASS on the hosted runner, including the machine registry
against the sshd fixture container (128 s) and both migrations against the 0.7.0 and 0.9.1 builds made
from their tags. The sandbox self-test failed one check, "default.sock present and compared": it
proves that the person's own core socket was part of the comparison, and a disposable runner has no
person's core. Fixed: where no `default.sock` exists the self-test says so as INFO; where one exists
(the homelab host, 26 / 0 after the change) it must still be present and unchanged.

Second CI run (`02755df9`): the self-test passed; `lifetime` failed its last check, "the fresh shell
works": the keys were typed before the fresh shell read its terminal and were lost (nothing, not
even their echo, came back in 20 s; the same check passed in the first run and locally). Fixed:
type again every 4 s, up to five times, and wait for `AFTER_RESTART_42` from
`echo AFTER_RESTART_$((40+2))`, which only a running shell prints (the echoed keys cannot match it).
Local: 10 / 0.

Third CI run (`27dc6947`): lifetime passed; `sync` failed one timing check, "created and ended events
reach a sync client within 1 s": one ended event came after 1007 ms on the hosted runner (every
other check passed; the suite passed in the two runs before and locally). As the plan says (3.6),
the limits stay as they are and a suite whose only failures are timing checks ("within N ms/s") is
re-run once automatically; the summary then says "PASS (re-run; first run failed a timing check)"
and both logs are kept (`<suite>.first.log`). Any other failure is never re-run.

Fifth CI run (`5c8f2276`): lifetime failed again in all five tries: the browser stream from before
the core restart still held the control lease, so the new stream only observed and the Hub dropped
its keys (v1: the first viewer controls). Fixed: the test closes the old stream and attaches with
`mode=take`, and a new check records that it controls; local 11 / 0.

## Acceptance of #103

"Each suite has a CI job id with a green run on the M12 tree": **met** on `54616c2d`, job
https://github.com/iampmpksamy/OpTermix/actions/runs/49356917291/job/151893268666: all 12 suites PASS on the first try (selftest, gateway-pairing, pairing, sync,
connector, mobile, files, security, lifetime, migrate-08, migrate-10, machines); the whole CI run
16 / 16 green.

## Threat review (what this slice adds)

| Threat | Assessment |
|---|---|
| Secrets in CI | none needed or used; every suite makes its own owner, keys and codes in its sandbox |
| Logs as artifacts | the suites redact keys, tokens and codes (plan 3.3 step 8); artifacts kept 7 days |
| Old binaries built from tags | built from this repository's own tags with `--locked`, cached by tag name |
| A suite reaching the runner's network | all servers on 127.0.0.1; the only downloads are the pinned core and the crate registry |
| TM-26 secret scan | no store or secret added; scan below |

## Rollback

Delete the job and the script; nothing else depends on them.
