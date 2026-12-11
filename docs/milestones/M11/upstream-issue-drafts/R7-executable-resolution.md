# R7 upstream issue draft: the PATH order of an implicitly started core

**Status: DRAFT, NOT FILED. Optional.** Owner decision OC-18 (2026-12-11): prepared for review,
not published. Filing needs the owner's separate word; see [README.md](README.md). OpTermix does
not depend on this issue: the explicit start that fixes R7 is supported upstream today.

| Field | Value |
|---|---|
| Target repository | `herdrdev/herdr-core` (`https://github.com/herdrdev/herdr-core`), issue tracker |
| Kind | documentation request, with an optional configuration idea |
| Code cited at | tag `v0.1.23`, commit `d21484342a1431b018f41e753b328ad049983649` |
| Change that introduced it | `c0a21b93` "fix: isolate core autostart environment" (2026-11-27), between `v0.1.22` and `v0.1.23`; changelog entry `CHANGELOG.md:10` of the tag (#86, herdr-app#1329) |
| `master` re-checked | `aa3714387d2a` (2026-12-11): the diffs of `platform/mod.rs` and `api/run.rs` since the tag do not touch `PATH` |
| Related upstream issues | #86 (closed; the leak this change fixed), #178, #99 |
| Verified how | read from the source of the tag; nothing executed |

## Title

```text
Document the PATH order of an implicitly started core (and the SSH exception of `hc server start`)
```

## Body (text for upstream)

Everything between the two rules below is the proposed issue text.

---

### What happens

The 0.1.23 changelog says a stopped core now "always starts from your login environment"
(`CHANGELOG.md:10`). That fixes #86, and we want to keep it. What the changelog and
`docs/commands.md` do not say is how `PATH` is built, which decides which `hc` a terminal finds.

What I read at `v0.1.23` (`d2148434`):

- A core started by any client that finds no core (`client::connect_or_start`,
  `crates/herdr-core/src/client.rs:77-78`, then `:98`) is an implicit start; the environment is
  applied at `client.rs:227-229`.
- Unix: the start environment is cleared, a few variables are copied, `PATH` is set to the system
  path (`crates/herdr-core/src/platform/unix_login.rs:35-39`, `:92`), the login shell's
  environment is captured, and then `PATH` = **the login shell's `PATH` first, then each folder of
  the caller's `PATH` that is not already present, appended at the end** (`:139-157`).
- Windows: the environment is rebuilt from the user's registry environment
  (`crates/herdr-core/src/platform/mod.rs:128-169`); the caller's `PATH` is used only as a fallback
  when the registry cannot be read (`:131-162`), otherwise it is not used.
- `hc server start` (`crates/herdr-core/src/cli.rs:572`, `client.rs:81-83`) keeps the caller's
  environment, as `docs/commands.md:585` says ("Start a stopped core using this shell's
  environment"). On Linux there is one exception that the help text does not mention: when
  `SSH_CONNECTION`, `SSH_CLIENT` or `SSH_TTY` is set (`platform/mod.rs:395`), the explicit start
  also captures the login shell (`platform/unix_login.rs:43-48`).

### Why it matters

A program that ships its own `hc` and puts that folder first on `PATH`, so that `hc` inside its
terminals is the same core, now finds that folder last after an implicit start. Any other `hc`
earlier on the login `PATH` (for example an older one in `~/.local/bin`) wins. This is close to
#178 (an installer does not warn about another `hc` earlier on `PATH`), but caused by the start
path rather than the installer. On Windows the folder is not there at all unless it is in the
registry `PATH`.

An embedder can avoid it by starting the core explicitly with `hc server start` and a controlled
environment, without SSH login variables on Linux. That works today; it is just not written down.

### Proposal

1. Document, in `docs/commands.md` (and `hc server start --help`):
   - the `PATH` order of an implicit start on Unix (login shell first, caller's folders appended)
     and on Windows (registry environment);
   - that `hc server start` keeps the caller's environment, except on Linux when an SSH login
     variable is set, where it captures the login shell like an implicit start.
2. Optional, only if maintainers think it useful: a way to keep one folder first after the login
   capture, for example a `config.toml` key `path_first = ["<dir>"]`, or putting the folder of
   the running core executable first. Not needed if the documentation is preferred.

### Compatibility

- Item 1 is documentation only.
- Item 2, if done, would default to empty, so behaviour stays as in 0.1.23.

### Test ideas

- Unix, implicit start: with a decoy `hc` in a folder that the login shell puts on `PATH`, and the
  real one first on the caller's `PATH`, `command -v hc` in a new terminal names the decoy (today)
  or the real one (with item 2).
- Linux, `hc server start` with and without `SSH_CONNECTION` set: the caller's `PATH` is kept
  only without it.
- Windows, implicit start: a folder only on the caller's `PATH` is absent in a new terminal.

---

## Must NOT be included when filing

- Any OpTermix name, path, crate, Dockerfile line, adapter, test id (T1), milestone, risk number
  (R7) or decision id. The text above names none.
- Host details: host names, user names, home folders, container names, addresses, domains.
- Any secret or log excerpt.
- Claims of tested behaviour: nothing above was executed; the text says "What I read". The test
  ideas are proposals, not results.

## OpTermix-side adapter that stays in place

Designed in M11, **not built** (OpTermix ships herdr-core 0.1.22, which inherits the caller's
environment; 0.1.23 is not adopted, owner decision 2026-12-11). R7 executable resolution is a
mandatory M12-S4 gate (owner decision OC-7/OC-8, 2026-12-11). Source:
[../evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](../evidence/stageF-core/CORE-0.1.23-VERIFICATION.md)
F2 "R7 options" and [../../../../design/architecture/EXECUTION-PLANE.md](../../../../design/architecture/EXECUTION-PLANE.md)
section 2.1 and section 13.

| Part | What |
|---|---|
| Explicit start | the Hub (at container start, before its first `hc connect`), the connector and the desktop run `<absolute hc> server start` with an allow-listed environment and `PATH` = bundled core folder, then system folders; `SSH_CONNECTION`, `SSH_CLIENT`, `SSH_TTY` removed |
| Hub `terminal.run` | the Hub passes `PATH` in the `env` of its own `terminal.run` calls (client values override the base, `core@v0.1.23:api/run.rs:239-254`) |
| No `PATH` lookup in OpTermix code | already true today: the Hub uses an absolute `hc` path (`REA_GW_HC`, `deployment/self-host/Dockerfile:56`), `protocol/rea-protocol/src/hc.rs` takes a path |

This adapter does not depend on the upstream issue. If upstream adds item 2, the explicit start
stays (it also keeps OpTermix's environment choices); the documentation would only confirm it.
Proof: staging test T1 ([../staging-package/TEST-PLAN.md](../staging-package/TEST-PLAN.md) T1
and R7).

## NOT CONFIRMED

- All behaviour above is read from source; no herdr-core 0.1.23 binary was run (B1 BLOCKED).
- What `PATH` the Hub container's login shell gives (T1).
- That the explicit-start adapter behaves as read (T1 not run).
- Whether upstream prefers documentation, a key, or neither.
