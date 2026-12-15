# OC-20: the agent and SSH suites (decided 2026-12-15)

Owner decisions, 2026-12-15. Branch `milestone/m12-supply-chain`, not merged.

## agents-e2e: fake agent in CI, real agents stay a manual release check

`gateway/tests/agents-e2e.mjs` drives real, signed-in coding-agent CLIs. Running it in CI would put
agent credentials into GitHub secrets: not done. Instead the new CI job `agents-suite` runs
`scripts/m08/s11-agents-e2e.mjs` on every run that touches the desktop, connector or Hub:

- the release desktop as `desktop-linux` built it (uploaded as `desktop-linux-app`, one day, before
  the test re-link), on Xvfb;
- two connectors built with the test-only feature `test-adapters` (release builds hold no adapter);
- the Hub and its core in a sandbox; 20 fake agents (`scripts/m08/fake-agent.mjs`).

It covers status propagation (p95 <= 1 s), the Needs You inbox, Mark seen both ways, answers (only
the control holder, once, stale and offline refusals, policy off), the Hub core without an adapter,
agent detection, and TM-25 refusals. Local run 2026-12-15 (release desktop of 2026-12-14, Hub and
connector of this tree): 15 pass, 0 fail; host snapshot identical, no leftover process.

`agents-e2e.mjs` stays: a manual check before each release, on this host, with the owner's agents.

## ssh-e2e: retired; its checks moved to m08-machines

`gateway/tests/ssh-e2e.mjs` used the M07 `/api/v1` machine routes (no step-up, no host-key
confirmation; open item 26(f)) and two sshd containers at once. `m08-machines` (in CI since M12-S8)
already covers the v2 routes with the sshd fixture. Coverage check, ssh-e2e's 20 checks:

| ssh-e2e check | Where now |
|---|---|
| add with key auth; unknown host key refused; changed host key refused | m08-machines (host-key preview, TM-18 fingerprint, rotation) |
| wrong user refused | m08-machines ("a user the machine refuses", line taken back) |
| machine list holds only the good one; remove (with confirmation) | m08-machines (forget, tombstone; v2 has no unconfirmed remove) |
| remote terminal created, shell runs | m08-machines (terminal on the Hub-SSH machine) |
| remote files list, preview, symlink escapes | `m08-files` Hub-SSH leg: in CI since the follow-up below (suite `files-ssh`) |
| remote resize | `m08-sync` (resize through the Hub; the route is the same for every machine) |
| remote agent detection | `agents-suite` A10 (agent detection through the Hub core) |
| **wrong port refused** | **added to m08-machines** |
| **ssh option as the target (`-oProxyCommand=…`) refused** | **added to m08-machines**: preview and add 4xx, the command never runs |
| **loss reported while the network is cut; reconnected; the program survived** | **added to m08-machines**: `docker network disconnect`, not online; back: same machine and core online, no new row, the terminal from before the cut still there |

The added checks run in CI only (the machines suite starts the sshd fixture container, which is
not started on this host).

Still open, not part of this decision: the `/api/v1` machine routes themselves (open item 26(f),
DEPRECATED in `design/audit/FEATURE-EVIDENCE-MATRIX.md`).

## Follow-up: m08-files with its Hub-SSH leg in CI

`scripts/ci/hub-suites.sh` gains the suite `files-ssh`: a fresh sshd fixture container
(`scripts/m08/s13-machines-e2e.sh up`), an isolated ssh wrapper with an empty known_hosts, then
`m08-files.mjs` with `REA_S14_SSH_*` (the fixture added with its host key confirmed, the same v2 files
and git routes on it, dotfiles refused, git writes off then on), and the fixture taken down however the
suite ends. The `hub-suites` CI job runs `files-ssh` in place of `files`; `files` stays for local runs
(no Docker container is started on this host). If the Hub's ssh is not the isolated wrapper the leg
records a FAIL rather than being skipped.
