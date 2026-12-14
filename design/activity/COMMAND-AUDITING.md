# Structured command auditing (target design)

**Status: PROPOSAL, NOT BUILT.** Milestone 11, stage D, 2026-12-10. Repository at v0.12.0.
Answers the "Structured Command Auditing" half of master prompt section 17. The other half is
[SESSION-RECORDING.md](SESSION-RECORDING.md); the event model is
[ACTIVITY-INTELLIGENCE.md](ACTIVITY-INTELLIGENCE.md). No hook was installed or run for this file.

Owner decisions (OD-1, OD-6, OD-7 in `design/ARCHITECTURE-DECISIONS.md`): structured command
history is **on after an explicit workspace setup authorization**, not off by default; it is
separate from full terminal recording, which stays off by default; raw keystrokes and
authentication input are never captured; client machines are covered only through an authorized
client-specific policy; policies exist at workspace, client, machine and session level; default
retention 5 years. The owner's personal workspace keeps long-term structured command history
across all authorized machines. Milestone: M19 (OD-8).

Today: NOT IMPLEMENTED (`design/audit/FEATURE-EVIDENCE-MATRIX.md:297`). Nothing in the repository
emits or reads a shell command event; a search for OSC 133 and OSC 633 outside `vendor/` found
nothing (`git grep`, 2026-12-10).

## 1. What this file decides, and what it leaves open

| Decides | Leaves open |
|---|---|
| Commands are captured by shell hooks that write typed events to a **local side channel** of the machine link, not by parsing terminal output | The exact socket path and Windows pipe name (M19) |
| Supported first: Bash, Zsh, PowerShell 7. Others: not captured, and shown as such | Fish, `cmd.exe`, Nushell: later, each with its own review |
| OSC 133 marks are emitted for display only (prompt jumps, markers in playback), never as audit evidence | Whether herdr-core passes OSC 133 through to attached streams (NOT CONFIRMED, spike in M19) |
| auditd and the journal are opt-in collectors for activity outside OpTermix, installed by an administrator with root | Whether the owner wants auditd offered at all |
| Installation needs the machine owner's consent and is reversible | |

## 2. Rules

1. **Never infer a command from screen text** (master prompt section 17). The terminal screen,
   scrollback and recordings are not parsed into `command.*` events.
2. A command event says what the **shell accepted**, not every process that ran. Children,
   pipelines and scripts are one event; a process tree is only visible with auditd.
3. Every event carries `capture_method` (`shell_hook`, `auditd`, `journal`) so readers know its
   trust level.
4. Capture is visible: the shell prints one line when the hook loads (`OpTermix: commands in this
   shell are recorded for <organization>`), and the terminal's recording and auditing state is
   shown on every client ([SESSION-RECORDING.md](SESSION-RECORDING.md) section 6).
5. A person can see their own captured commands; nobody can hide that capture is on.

## 3. Comparison

"Bypass" = how a user or program avoids or falsifies capture. "Privacy" = what extra it exposes.

| Mechanism | Captures | Reliability | Bypass | Privacy | Install with consent |
|---|---|---|---|---|---|
| Bash `PROMPT_COMMAND` alone | end of the previous command: exit code (`$?`), history line, cwd | Medium: the history line can differ from what ran (`HISTCONTROL`, `HISTIGNORE`, a leading space) | unset the variable, `exec` another shell, `HISTCONTROL=ignorespace` | command lines | profile snippet sourced from `~/.bashrc` |
| Bash `DEBUG` trap | runs "before every simple command" (bash manual, `trap`), so a start time and `$BASH_COMMAND` | Medium: fires for every simple command, including those in prompt code; needs filtering | `trap - DEBUG`, `set +T` effects, another shell | finer than needed: every simple command of every function | same snippet |
| bash-preexec style (DEBUG trap plus `PROMPT_COMMAND`, Zsh-like `preexec`/`precmd` for "Bash 3.1+") | start with the full line, end with exit code and duration | Medium: proven pattern; conflicts with other tools that own the DEBUG trap | as above | command lines | vendored script; licence checked in M19 (the project states MIT) |
| Zsh `preexec` / `precmd` hook functions | `preexec` runs "just after a command has been read and is about to be executed" with the line; `precmd` before the prompt: exit code, end time | Medium to High within Zsh | remove the function from `preexec_functions`, `exec` | command lines | snippet sourced from `~/.zshrc` |
| PowerShell: prompt function plus PSReadLine `AddToHistoryHandler` (or `CommandValidationHandler`) | line at accept time; `$?` and `$LASTEXITCODE`, history id, cwd at the next prompt | Medium: PSReadLine must be loaded; non-interactive hosts skip it | remove the handler, `-NoProfile`, another host | command lines; note PSReadLine already filters lines containing "password", "asplaintext", "token", "apikey", "secret" from its own history file (about_PSReadLine) | snippet in `$PROFILE` |
| Shell integration escape sequences (OSC 133 A/B/C/D; VS Code's OSC 633 with `E;<commandline>;<nonce>`) | prompt, input and output zones, exit code; 633 E carries the command line | Low as evidence: any program can print the same bytes | print fake marks; the shell can be told not to emit them | command line in the output stream (also in recordings) | part of the same snippet |
| Linux auditd (syscall rules on the exec family, keyed by login uid `auid`) | every exec with path, argv, uid, auid, cwd, time | High for exec facts, kernel-level | needs root to change rules; rate limits and backlog can drop events | very wide: every process of every user, including argv with secrets | administrator installs rules; root; per machine |
| systemd journal | unit starts and stops, timer runs, service logs, `sudo` lines where logged | Medium | logging configuration; services that do not log | service logs may contain secrets | administrator grants read access to the journal |
| herdr-core foreground sample `{pid, name, argv, cwd}` about twice a second | which program is in front | Low: sampled, short commands are missed | any short command | argv | none: already reported by the core; stored only as a hint (ACTIVITY-INTELLIGENCE section 6) |

Sources read 2026-12-10 (public documentation, read only): GNU Bash manual (`PROMPT_COMMAND`,
`trap ... DEBUG`), https://www.gnu.org/software/bash/manual/bash.html; the bash-preexec project README on GitHub; Zsh manual "Hook Functions",
https://zsh.sourceforge.io/Doc/Release/Functions.html; `Set-PSReadLineOption` and
about_PSReadLine, https://learn.microsoft.com/en-us/powershell/module/psreadline/; auditctl(8)
and audit.rules(7), https://man7.org/linux/man-pages/; systemd-journald.service(8),
https://www.freedesktop.org/software/systemd/man/latest/systemd-journald.service.html.

## 4. Shell integration escape sequences: who supports what

| Terminal or runtime | OSC 133 | Other | Source (read 2026-12-10) |
|---|---|---|---|
| Windows Terminal | yes: A, B, C, D with exit code (PowerShell profile example) | OSC 9;9 for cwd | https://learn.microsoft.com/en-us/windows/terminal/tutorials/shell-integration |
| WezTerm | yes: "Input, Output and Prompt zones" | OSC 7 cwd, OSC 1337 user vars | https://wezterm.org/shell-integration.html |
| kitty | yes: its integration scripts write 133 A/C/D marks | | kitty documentation, page "Shell integration" |
| VS Code terminal | yes: A, B, C, D (described as "degraded" against 633) | OSC 633 A to E, `E;<commandline>;<nonce>` | https://code.visualstudio.com/docs/terminal/shell-integration |
| Ghostty (the OpTermix desktop's terminal engine) | NOT CONFIRMED: its documentation was not read for this file | | none |
| herdr-core 0.1.22 (pinned) and 0.1.23 | **NOT CONFIRMED**: no mention of OSC 133 or 633 in the saved 0.1.23 `README.md`, `docs/commands.md`, `schema/README.md`, `SKILL.md` or `CHANGELOG.md` (M11 scratchpad `upstream-raw/core/`, searched 2026-12-10). The core documents its own OSC 7501 (status) and OSC 7577 (resume, since 0.1.23, `CHANGELOG-v0.1.23.md:6`) only | | as listed |
| Herdr TUI (older product, not herdr-core) | its changelog mentions "PowerShell panes that report cwd through prompt shell integration" | | `upstream-raw/tui/CHANGELOG-master.md:554` |

What this means: whether the core strips, keeps or interprets OSC 133 bytes before they reach an
attached stream is unknown. M19 starts with a spike: print each mark in a core terminal, attach
with `observe`, compare bytes. The design does not depend on the answer, because marks are not
evidence (section 5).

## 5. Design: `optermix-shell` hooks with a side channel

`optermix-shell` is the target name in the backend namespace
([../ARCHITECTURE-DECISIONS.md](../ARCHITECTURE-DECISIONS.md) SD-5). It ships three small
scripts (Bash, Zsh, PowerShell) and one helper that writes to the machine link.

```mermaid
sequenceDiagram
  participant SH as Shell (hook functions)
  participant HP as optermix-shell helper
  participant L as Machine link (E8, outbox)
  participant H as Hub ingestion
  SH->>HP: preexec: line, cwd, start time, shell seq, HC_TERMINAL_ID
  HP->>L: local socket, 0600, per-user (fire and forget, 50 ms cap)
  SH->>HP: precmd: exit code, end time, shell seq
  HP->>L: command.completed
  L->>L: redact, append to outbox
  L->>H: batch (ACTIVITY-INTELLIGENCE section 12)
```

- **Terminal address.** herdr-core sets `$HC_TERMINAL_ID` in its terminals
  (`upstream-raw/core/SKILL-v0.1.23.md:10`). The machine link maps it to the
  `terminal_session_id`; a shell outside a core terminal reports `terminal_session_id: null`.
- **Side channel, not the screen.** Unix: a socket under the user's runtime folder, mode 0600,
  peer uid checked. Windows: a named pipe with an ACL for the user. If the channel is missing or
  slow, the hook drops the event, increments a counter and never delays the prompt by more than
  50 ms (proposal; measured in M19).
- **Sequence per shell.** Each shell process has a random `shell_id` and counts its events, so
  the Hub sees a gap when events are dropped (ACTIVITY-INTELLIGENCE section 8).
- **Events.** `command.started {line, cwd, shell, shell_id, seq, started_at}` and
  `command.completed {exit_code, duration_ms, seq}`; `line` capped at 8 KiB, marked truncated.
- **Redaction at capture.** The machine link applies the redaction rules (SESSION-RECORDING
  section 8) before the outbox. Lines that match the sensitive-command list (for example
  `export *TOKEN*=`, `*password*=`, `ssh-keygen`, `pass `, `gpg --decrypt`) are stored as
  `{line: null, redacted: "sensitive_command"}`, keeping times and exit code.
- **Private moments.** A person can mark one command private by prefixing it as the policy
  allows (the event keeps only times and exit code) when the client policy permits it; turning
  capture off for a shell is a `capture.hook.removed` event, visible to Admins.
- **OSC 133 marks.** The same scripts emit OSC 133 A/B/C/D for display: prompt jumps and the
  command markers of a recording. They never carry the command line (no 633 E), so the line is
  not duplicated into terminal output.
- **Agents.** The orchestrator starts agent processes without sourcing the hook. Commands an
  agent runs are captured through its adapter where the provider exposes tool events
  ([../orchestration/ORCHESTRATOR-DESIGN.md](../orchestration/ORCHESTRATOR-DESIGN.md) section 3).

## 6. Linux auditd (opt-in)

- **What.** Kernel exec records with login uid, so a command run by `sudo` or by an SSH login
  outside OpTermix is still tied to the OS account that logged in.
- **How.** A rules file shipped by `optermix-agent`, installed only by an administrator with root
  after an explicit prompt that lists the rules; read through the audit log or a dispatcher plugin
  (choice in M19). Exact rule text to be written and tested in M19 against the auditctl(8) and
  audit.rules(7) pages.
- **Limits.** Very high volume; backlog overflow drops events (the kernel counts them; the reader
  reports the count as a gap). argv may contain secrets: the same redaction applies, and the
  default collects path, uid, auid and time only, with argv as a separate opt-in.
- **Attribution.** Maps auid to an OS user, never to an OpTermix person unless an Admin has linked
  that OS user to a membership on that machine; otherwise `actor_user_id: null`.

## 7. systemd journal (opt-in)

- **What.** Unit lifecycle (`sysadmin.service.changed`), timer runs (scheduled tasks),
  `sudo` session lines where the system logs them.
- **How.** The agent's service user is added to the journal reader group by the administrator;
  the reader keeps a cursor so a restart neither repeats nor skips entries.
- **Limits.** Message text is free-form and may hold secrets: only unit names, results and times
  are stored by default. Not available on non-systemd systems.

## 8. Installing with consent

| Step | What happens | Recorded |
|---|---|---|
| 1 | The workspace setup authorization turns structured command history on for that workspace (OD-1); for a client machine an authorized client-specific policy is also required. An Admin may narrow it per client, machine or session (C9) | `history.authorized` and `policy.changed` (security) |
| 2 | The machine's own policy must also allow it: desktop switch `audit_commands`, agent config `audit.commands = true` (new, default off). A machine's own switch is the last word | machine policy version in heartbeats |
| 3 | The installer shows the person at that machine what is added (the lines appended to `~/.bashrc`, `~/.zshrc`, `$PROFILE`) and asks; on a headless server the administrator confirms in the agent CLI | `capture.hook.installed` with shell and version |
| 4 | Each new shell prints the notice line once | none |
| 5 | Removal deletes exactly the added lines (marked by begin and end comments) | `capture.hook.removed` |

The hook is never installed silently, never installed by an agent, and never installed into
another person's profile. On a Hub-owned machine shared by people with one OS user
(`design/audit/TECHNICAL-DEBT.md:49`), command events cannot tell those people apart; the event
carries the OpTermix person only when the terminal was started or controlled through an
attributed session.

## 9. What a reader can and cannot trust

| Statement | Can be relied on? |
|---|---|
| "This command line was accepted by this shell at about this time, with this exit code" | yes, if `capture_method = shell_hook` and no gap is recorded around it, unless a same-user program forged it |
| "No other command ran in this terminal" | no: gaps, disabled hooks and full-screen programs hide commands |
| "This person typed it" | only when the input came through an attributed remote control stream; local typing is `local_input` |
| "This process executed with these arguments" | only with auditd |

## 10. Security considerations

- Command lines contain secrets often. Redaction runs on the machine first; the stored line is
  then encrypted at rest with the activity store. Limits in SESSION-RECORDING section 8.
- The side channel accepts writes only from the same OS user; it is not a network port.
- The hook scripts are signed with the release and checked by the installer; an altered copy is
  reported as `capture.hook.tampered` at the next shell start when the helper's hash differs.
- auditd data is high-value: stored in its own event types, readable by Auditor and Owner only.
- The hook records the submitted command line only, never keystrokes, and never input typed at a
  password or passphrase prompt (OD-1, OD-6).

## 11. Acceptance criteria (M19)

| # | Test |
|---|---|
| CA-1 | With the hook in Bash, Zsh and PowerShell 7, `false` produces `command.started` and `command.completed` with exit code 1, cwd and duration, in each shell |
| CA-2 | A program that prints OSC 133 D with exit code 0 creates no command event |
| CA-3 | `export API_TOKEN=abc123` is stored with `line: null` and `redacted: "sensitive_command"` |
| CA-4 | Stopping the machine link for 60 s: the prompt is never delayed by more than 50 ms per command, and the Hub shows a gap with the dropped count |
| CA-5 | Removing the hook restores the profile file byte for byte and records `capture.hook.removed` |
| CA-6 | With the machine switch `audit_commands` off and the policy on, no hook is installed and the coverage view says why |
| CA-7 | With auditd collection on, `sudo id` over plain SSH shows an exec event with the login uid and `actor_user_id: null` |
| CA-8 | Before the workspace setup authorization no command event is stored; after it, events are stored with the workspace id; on a client machine without an authorized client policy none is stored (OD-1) |

## 12. Not confirmed

- OSC 133 and 633 handling in herdr-core 0.1.22 and 0.1.23, and in Ghostty.
- The exact auditd rule set and its event volume on a busy machine.
- PowerShell 5.1 (Windows PowerShell) behaviour: only PowerShell 7 is designed here.
