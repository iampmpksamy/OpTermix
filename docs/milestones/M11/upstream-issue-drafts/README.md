# Upstream issue drafts for herdr-core (R6, R7)

**Status: DRAFT, NOT FILED.** Written 2026-12-11 for owner decision OC-18 (2026-12-11):
"Prepare upstream R6 and R7 issue drafts for review. Do not publish them automatically."

Nothing in this folder was sent anywhere. Filing an issue on another project's tracker is an
outward-facing write: it needs the owner's separate word, given after reading these drafts.

| File | Risk | Asks upstream for | Needed by OpTermix? |
|---|---|---|---|
| [R6-resume-opt-out.md](R6-resume-opt-out.md) | R6: OSC 7577 resume cannot be turned off | a `resume` config key and a per-run `resume: false` | **Recommended.** It would replace two of the three adapter layers and cover Windows, which the adapter does not ([../OWNER-DECISIONS-PENDING.md](../OWNER-DECISIONS-PENDING.md) OC-18 row) |
| [R7-executable-resolution.md](R7-executable-resolution.md) | R7: an implicitly started core puts the caller's `PATH` last | documentation of the `PATH` order and the SSH exception; optionally a config key | **Optional.** The explicit start is supported upstream today; the OpTermix adapter does not depend on this issue |

## Where

- Target repository: **`herdrdev/herdr-core`** on GitHub, `https://github.com/herdrdev/herdr-core`
  (public, Apache-2.0, issues enabled, default branch `master`). Source of this name:
  [../evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](../evidence/stageF-core/CORE-0.1.23-VERIFICATION.md)
  section 1 (`gh api repos/herdrdev/herdr-core/...`) and
  [../../../../design/upstream/HERDR-CORE-COMPARISON.md](../../../../design/upstream/HERDR-CORE-COMPARISON.md):58.
  Re-read for this folder with `gh api repos/herdrdev/herdr-core` (2026-12-11T03:49:42Z):
  `has_issues: true`, not archived.
- Code cited at tag **`v0.1.23`**, commit `d21484342a1431b018f41e753b328ad049983649`, read from the
  source tarball of that tag (stage F, section 6). Paths in the drafts are relative to the
  upstream repository root.
- Upstream `master` was checked read-only on 2026-12-11 at `aa3714387d2a` (31 commits after
  `v0.1.23`): `crates/herdr-core/src/config.rs` still has no resume key; the diffs of `api/run.rs`,
  `kept.rs`, `platform/mod.rs` since the tag mention neither resume nor `PATH`. Re-check before
  filing.

## Who files

The owner, from the owner's own GitHub account, or someone the owner names. Not an agent on its
own. The issue is then the owner's public statement, so the owner should read it as such.

## Preconditions before filing

1. The owner's explicit word to file, per issue (R6 and R7 are separate decisions).
2. Search upstream again for duplicates (read-only), for example
   `gh issue list -R herdrdev/herdr-core --state all --search "resume"` and `--search "PATH"`.
   Found on 2026-12-11 and related but not duplicates: #565 (opt-in resume after SIGKILL), #600
   (opt-in resume for a root core in a single-user VM), #550, #491 (resume behaviour), #86
   (closed; the environment leak that led to the isolation), #178 (installer does not warn when
   another `hc` comes first on `PATH`), #99 (non-login shells miss `~/.local/bin`).
3. Re-check the cited lines against the newest upstream tag. If upstream has released a fix,
   do not file; update the OpTermix adapter plan instead.
4. Read the draft for anything in the "must NOT be included" list of each file.
5. Read upstream's contribution notes, if any, and use its issue form if it has one
   (NOT CONFIRMED whether it has one: not checked).
6. Decide whether to offer a pull request. The drafts mark that sentence as optional; offering
   one commits someone to write it.

## What never goes into an upstream issue

- OpTermix internals: file paths, crate names, adapter design, test ids (T1, T4), milestone ids,
  owner decisions, risk numbers. The drafts describe "an application that embeds herdr-core".
- Host details: host names, user names, home folders, mount points, IP addresses, domains,
  container or volume names, device models.
- Secrets of any kind: tokens (including any `OSC7577_TOKEN` value), keys, passphrases, logs
  that may hold them.
- Claims not verified: everything in the drafts is read from source at the tag; nothing was
  executed. The drafts say so where it matters.

## What stays in place on the OpTermix side

Until upstream ships a change and OpTermix adopts that version, the adapters designed in M11 stay
the plan. They are **designed, not built**: OpTermix ships herdr-core 0.1.22, which has no OSC
7577 resume and no autostart isolation, and 0.1.23 is not adopted (owner decision 2026-12-11).
Both adapters are mandatory M12-S4 gates (owner decision OC-7/OC-8, 2026-12-11), proven or
disproven by the staging tests T4 and T1 of
[../staging-package/TEST-PLAN.md](../staging-package/TEST-PLAN.md). Details are in each draft's
last section, in [../evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](../evidence/stageF-core/CORE-0.1.23-VERIFICATION.md)
F2, and in [../../../../design/architecture/EXECUTION-PLANE.md](../../../../design/architecture/EXECUTION-PLANE.md)
section 13.

## Earlier text

These drafts replace the short drafts in CORE-0.1.23-VERIFICATION.md, sections "Issue draft
(R6; text for upstream, not filed)" and "Issue draft (R7; optional, not filed)". That file is not
changed; its drafts stay as the record of the final validation.

## NOT CONFIRMED

- Every upstream behaviour in the drafts is read from source at `v0.1.23`; none was executed
  (B1 is BLOCKED; no herdr-core binary was run).
- Whether upstream accepts a config key, a per-run flag, both, or neither.
- Whether upstream has an issue template or contribution rules for feature requests.
