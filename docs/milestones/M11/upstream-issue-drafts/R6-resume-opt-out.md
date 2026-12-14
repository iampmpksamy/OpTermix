# R6 upstream issue draft: a way to turn OSC 7577 resume off

**Status: DRAFT, NOT FILED.** Owner decision OC-18 (2026-12-11): prepared for review, not
published. Filing needs the owner's separate word; see [README.md](README.md) for who files,
where and the preconditions.

| Field | Value |
|---|---|
| Target repository | `herdrdev/herdr-core` (`https://github.com/herdrdev/herdr-core`), issue tracker |
| Kind | feature request (configuration) |
| Code cited at | tag `v0.1.23`, commit `d21484342a1431b018f41e753b328ad049983649` |
| `master` re-checked | `aa3714387d2a` (2026-12-11): no resume key in `config.rs` |
| Related upstream issues | #565, #600 (both ask for *more* resume, opt-in); #550, #491 |
| Verified how | read from the source of the tag; nothing executed |

## Title

```text
OSC 7577 resume: a way to turn it off (config key and per-run flag)
```

## Body (text for upstream)

Everything between the two rules below is the proposed issue text.

---

### What happens

Since 0.1.23, every terminal started with `terminal.run` gets an `OSC7577_TOKEN`, and when a kept
terminal is recovered after a reboot, a crash or a core stop, the last accepted OSC 7577 report is
launched in place of a shell. There is no way for an embedding client or an administrator to turn
this off without changing how the core runs.

What I read at `v0.1.23` (`d2148434`):

- The token is created for each new terminal and put in its environment:
  `crates/herdr-core/src/api/run.rs:163` (`Resume::new`) and `:221-224` (`terminal_env`).
- On recovery of a kept terminal the accepted record is prepared and run instead of the shell:
  `crates/herdr-core/src/kept.rs:103-108`.
- Resume is disabled only when the state folder is not private or the core runs elevated or as
  another effective user: `crates/herdr-core/src/resume.rs:19-33`,
  `crates/herdr-core/src/platform/unix_resume.rs:10-24`; on Windows
  `crates/herdr-core/src/platform/windows_resume.rs:66` and `:118`.
- `Config` has no key for it: `crates/herdr-core/src/config.rs:9-38` (`shell`, `detach_key`,
  `wait_timeout`, `notes`, `notes_quiet`, `draft_wait`, `headless`, `history_mb`,
  `restore_screen`, `socket`, `machine_timeout`). No environment variable switches it either (no
  `env::var` with a literal name under `crates/` reads one).
- A client cannot clear the token through `terminal.run`: `child_env` drops any client value for
  it (`crates/herdr-core/src/api/run.rs:254`, test `:288-296`). That is right for security, but it
  also means a client cannot opt out.

### Why we want it

We embed herdr-core in an application that starts kept terminals for people who are not at the
machine. For those terminals we want a program to come back only when a person asks for it, and
the shell otherwise. The ways we found today each cost something:

- `keep: false` or `hc keep <t> --off` turns off recovery entirely, so the shell does not come
  back either.
- Running the core as root, or loosening the state folder, turns resume off but weakens the
  core's own protections. We will not do that.
- Wrapping every start command with `unset OSC7577_TOKEN;` and setting `shell` to a wrapper that
  clears the token works only for POSIX shells we control, not for Windows, and not for any
  terminal whose first process is started without such a wrapper.

This is the opposite request to #565 and #600, which ask for resume in more cases. A switch in
each direction seems to fit the same design.

### Proposal

1. A `config.toml` key, for example `resume = false` (default: on, as today), documented next to
   `restore_screen` in `help.txt` and `docs/commands.md`.
2. A `terminal.run` parameter `resume` (default `true`) and `hc run --no-resume`, stored with the
   terminal so that keep recovery honours it after a core restart, and listed in
   `schema/hc.openrpc.json`.
3. When off: no `OSC7577_TOKEN` in the terminal's environment; on recovery `kept.rs` skips
   `Resume::new` and `prepare`, so the configured shell starts; existing records and launch files
   are dropped through the existing "disabled" path in `resume.rs:19-33`, with a log line such as
   `core: OSC 7577 resume off by configuration`.

### Compatibility

- Default unchanged: without the key and the parameter, behaviour is as in 0.1.23.
- Older clients never send `resume`, so they get the default.
- The persisted terminal record gains one optional field; older records read as "on".

### Test ideas

- With `resume = false`: a new terminal's environment has no `OSC7577_TOKEN`.
- With `terminal.run {"resume": false}` and the config on: same, for that terminal only, also
  after a core restart.
- A kept terminal with an accepted record (seeded as in the existing resume tests) recovers to
  the shell when off, and to the resumed program when on.
- The same on Windows (`windows_resume.rs` path).
- Default unchanged: the existing resume tests pass without changes.

(Optional, only if the owner agrees: "We can send a pull request with tests if this direction
is welcome.")

---

## Must NOT be included when filing

- Any OpTermix name, path, crate, adapter, test id (T4), milestone, risk number (R6) or decision
  id. The text above names none; keep it that way when editing.
- Host details: host names, user names, home folders, container or volume names, device models,
  addresses, domains.
- Any token value, key, passphrase or log excerpt that could hold one.
- Claims of tested behaviour: nothing above was executed; the text says "What I read".

## OpTermix-side adapter that stays until upstream changes

Designed in M11, **not built** (OpTermix ships herdr-core 0.1.22, which has no OSC 7577 resume;
0.1.23 is not adopted, owner decision 2026-12-11). R6 resume safety is a mandatory M12-S4 gate
(owner decision OC-7/OC-8, 2026-12-11). Source:
[../evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](../evidence/stageF-core/CORE-0.1.23-VERIFICATION.md)
F2 "R6 options" and [../../../../design/architecture/EXECUTION-PLANE.md](../../../../design/architecture/EXECUTION-PLANE.md)
section 13.

| Layer | What | Covers |
|---|---|---|
| 1 | every start command OpTermix builds begins with `unset OSC7577_TOKEN;` (the three `in_shell` builders: `gateway/src/registry.rs:75`, `connector/src/agents.rs:196`, `src/remote_shell.rs:15`) | started programs and their children, POSIX shells |
| 2 | the Hub's own core gets the documented `shell` setting that clears the token before the login shell, so recovered shells carry no token and no resume launch can be built (`core@v0.1.23:platform/unix_resume.rs:104-115`) | recovered shells in the Hub; a desktop's own `config.toml` is not changed |
| 3 | resume records and resumed programs are reported as audit events | evidence |

Not covered by the adapter: Windows (PowerShell starts pass argv unchanged), and hostile code of
the same user, which can read the token from the core's private state. Proof: staging test T4
cases D, E, F ([../staging-package/TEST-PLAN.md](../staging-package/TEST-PLAN.md) T4 and R6).
When upstream releases a switch, layers 1 and 2 can be replaced by it, after T4 is re-run on that
version; layer 3 stays.

## NOT CONFIRMED

- All behaviour above is read from source; no herdr-core 0.1.23 binary was run (B1 BLOCKED).
- That the adapter layers behave as read (T4 not run).
- Whether upstream wants a config key, a per-run flag, both, or a different shape.
