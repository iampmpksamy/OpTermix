# SEC-13 (#105): open item 27(h), decided: Git safe mode

**Decision (owner, 2026-12-15): Git safe mode.** Implemented on branch `milestone/m12-supply-chain`.
Not merged.

## The risk (open item 27(h), M08 security report section 7; THREAT-MODEL T9)

A repository's own git config can name a program at a work-tree path without a dot, such as
`filter.x.clean = sh tools/clean.sh` or `core.hooksPath = githooks`. With Files and Git both on for
a folder, a client could replace that program through Files, and git would run it on the next
status, diff, stage or commit: the Hub's git, and the desktop's own Changes and Files panels too.
Rated Medium in M08. Files and Git are off by default, so only folders where the person turned both
on were exposed.

## What was done

| Where | Change |
|---|---|
| `protocol/optermix-protocol/src/gitprog.rs` (new, shared) | `PROGRAM_KEYS`: the program-valued git keys (filter clean/smudge/process, diff textconv/command, merge driver, gpg program, core.fsmonitor/hooksPath/sshCommand/editor, sequence.editor); `named_programs`: the paths those values name (a `core.hooksPath` folder; every word with a path separator of a command, relative ones in the work tree; a bare `git-lfs` stays a PATH lookup). Reads values only; nothing runs |
| Connector Git (`connector/src/git.rs`) | every git run gets `core.hooksPath=/dev/null` (`NUL` on Windows): no hook runs; before every op, the repository's settings (all scopes and includes, via `git config --get-regexp`) are read, and if any named program is one Files could write (under a shared folder, no dot name below it) the op is refused: "this repository's git settings run a program from a folder that can be changed from the Hub, so Git is off here (open item 27(h))" |
| Connector Files (`connector/src/files/mod.rs`) | `Private::keeps` refuses a write (upload, create, move onto) to a program the enclosing repository's settings name, or into its hooks folder; this also covers the route through the desktop's own Changes panel |
| Hub Git (`gateway/src/workspace.rs`, the wrapper run on Hub-owned machines) | the same refusal in the wrapper script (same key list, checked by a test) and `-c core.hooksPath=/dev/null` |

Kept on purpose: a program under a dot name (Files never writes those), and a program on PATH
(`git-lfs`), run as configured; Git stays on for such repositories.

## Tests

| Test | Proves |
|---|---|
| `gitprog::tests` (3) | the PoC's `sh tools/clean.sh`, quotes, `~/`, hooks folder, shell operators, a bare PATH command named nothing |
| connector `files::a_program_the_repository_config_names_is_never_written_and_git_is_off` | the 27(h) PoC: the script and a hooks-folder file are never written, a move onto it fails, Git status is refused, nothing ran; control: a PATH filter and no hooks folder leave Git on and Files writes again |
| Hub `the_git_wrapper_refuses_a_repository_that_runs_a_workspace_program` | the PoC through the Hub's wrapper: refused, nothing ran; a hooks folder in the workspace refused; a `.githooks` folder (a dot name) leaves Git on |
| Hub `the_git_wrapper_reads_the_shared_program_keys` | the wrapper's regex equals `PROGRAM_KEYS`, and hooks are off |

Results (local, through `scripts/heavy.sh`): protocol 3 / 0 (gitprog), connector all pass (files 33),
Hub 223 / 0.

## Threat review (what this slice adds)

| Threat | Assessment |
|---|---|
| Reading a hostile config runs something | `git config --get-regexp` parses and prints values; it runs no program (no `--type=path` expansion of commands, no includes that execute) |
| A program named in a way the parser misses | the parser keeps every word with a path separator, and the whole value of `core.hooksPath`; a quoted name with spaces stays one word |
| Refusing too much | only programs Files could write cause a refusal; PATH programs (`git-lfs`) and dot-named ones do not |
| Hook managers that read a non-git file (`lefthook.yml`) | hooks never run from the Hub's git; the person's own commits on their machine run their hooks as before |
| TM-26 secret scan | no store, log or secret added; scan in the commit |

## Rollback

Revert the commit: the earlier behaviour (dot names protected, programs in the work tree not) comes
back.
