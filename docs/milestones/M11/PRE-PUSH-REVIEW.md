# Milestone 11: pre-push review of `milestone/m11-architecture`

For section 12 of the owner's M11 final-validation prompt ("GitHub Pre-Push Review"). Written
2026-12-11 (local date; checks ran 2026-12-10T23:55Z to 2026-12-11T00:20Z UTC). **Nothing was
pushed, no pull request was created, nothing on GitHub was changed, and no git state was changed.**
Every check below is read-only. The draft pull request text is in
[PR-DESCRIPTION-DRAFT.md](PR-DESCRIPTION-DRAFT.md).

## 1. What was reviewed

| Item | Value |
|---|---|
| Range | `main` (`01311af7`, release v0.12.0) `..` `milestone/m11-architecture` HEAD `87eb49b4` |
| Commits | 26 (stage A `860013dc` to `87eb49b4`); 9 of them from the final validation (`f8796dd6` to `87eb49b4`) |
| Files | 338 changed against `main`: 336 added, 2 modified (`design/README.md` +5, `scripts/name-check.allow.json` +94), 0 deleted |
| Lines | +55,119, -0 against `main` |
| Blobs reachable only from the branch | 483 blobs, 50,342,800 bytes uncompressed (every version of every file, including superseded ones) |
| Not covered | this report set's own edits (written after the scan; they are plain Markdown, checked by the name check and link check at the end) |

Commands (from the repository root):

```
git log --format='%h %ae %s' main..HEAD
git diff --shortstat main..HEAD ; git diff --name-status main..HEAD
git log -p --no-color main..HEAD -- . ':!*.pdf' ':!*.png' ':!*.figcraft'      # every added line of every commit
git rev-list --objects main..HEAD | git cat-file --batch-check='%(objecttype) %(objectname) %(objectsize) %(rest)'
git ls-tree -r -l HEAD                                                           # duplicate blobs
git grep -n <pattern> HEAD -- <changed files> ; git grep -l <pattern> main         # new or already on main
```

Pattern scans over the 56,593 added lines: private-key headers, OpenSSH public-key prefixes,
GitHub, Slack, AWS, Google and GitLab token prefixes, JWT shapes, `password=`-style literals,
IPv4 addresses (with loopback, `0.0.0.0` and the documentation ranges set aside), private address
ranges, the owner's domain, this host's name, the owner's user names, absolute home paths, `/DATA/`
paths. Master-prompt overlap: every run of 10 or more consecutive words shared between the two
owner prompts (kept outside the repository) and the branch's text files.

## 2. Summary

| # | Category | Result |
|---|---|---|
| 1 | Credentials | PASS |
| 2 | SSH keys | PASS (one truncated sample on a board) |
| 3 | Authentication tokens | PASS |
| 4 | Private client information | PASS; note on invented sample names |
| 5 | Production logs | PASS for content; **FINDING P-1** (host name and user name in three sandbox test logs) |
| 6 | Confidential master prompts (OD-5) | PASS; **FINDING P-2** (absolute path of the prompt file) |
| 7 | Inappropriate internal configuration | **FINDINGS P-3, P-4, P-5** |
| 8 | Oversized generated artifacts | **FINDING P-6** (size; within GitHub limits) |
| 9 | Duplicate files | PASS (one intended copy, stored once) |
| 10 | Licence and attribution | PASS; notes |
| 11 | Commit metadata | PASS |
| 12 | Documentation consistency found on the way | **FINDINGS P-7 to P-9** (not security; fixed where trivial and in the ten reports) |

No finding blocks a push on its own. P-1 to P-5 are about internal details of the owner's homelab;
the owner decides whether to fix them in a new commit before the push (history is not rewritten,
so the first version stays in the branch history either way; see P-1).

## 3. Findings per category

### 3.1 Credentials: PASS

- No password, private key, API key, cookie value, pairing code or setup token in any added line.
- The PostgreSQL test scripts generate their password at run time and never write it:
  `docs/milestones/M11/evidence/final-postgres/scripts/start.sh:13-14` (and the stage F copy,
  `evidence/stageF-postgres/scripts/start.sh:10-11`).
- The regression logs mention "Bearer" and "cookie" only as test names
  (`evidence/final-regression/logs/SEC-m08-pairing.log:49`, `SEC-m08-security.log:19`,
  `SEC-m10-mobile.log:11`); the suites redact secrets themselves (REGRESSION-RESULTS.md:69-71).

### 3.2 SSH keys: PASS

- No private-key header and no complete public key. One hit for an OpenSSH key prefix:
  `design/ui-ux/v2/project/V2-Web-SSH-Vault.dc.html` (board text "Public key ssh-ed25519
  AAAAC3Nz…sample…"), a truncated sample on a design board.
- The staging package names no key; its guard refuses machines that hold production settings
  (`docs/milestones/M11/staging-package/scripts/guard.sh:41-48`).

### 3.3 Authentication tokens: PASS

- 0 matches for GitHub (`ghp_`, `gho_`, `ghu_`, `ghs_`, `github_pat_`), Slack, AWS, Google, GitLab or
  JWT-shaped tokens.
- The GitHub dry-run rehearsal used `GH_TOKEN=invalid` and an empty config folder
  (GITHUB-DRY-RUN.md at `3246d9c1`, lines 362-371); no token appears.

### 3.4 Private client information: PASS, with a note

- All database fixtures are generated (final-postgres RESULTS.md section 3; "All values are
  synthetic"). No copy of the live database or of any real organization's data.
- Note: about 20 UI/UX v2 boards still carry invented sample first names (admin, web activity,
  file manager, command history, tenancy, denied viewer, Android activity, Windows organization
  switcher); the boards changed in the final validation use role labels instead
  ([evidence/final-figcraft/FIGCRAFT-VALIDATION.md](evidence/final-figcraft/FIGCRAFT-VALIDATION.md):97).
  They are invented, not real people. Whether the "no personal names" rule covers invented sample
  data is an owner decision (it is not asked in OWNER-DECISIONS-PENDING.md; recommended: accept
  invented names on boards, or replace them with role labels when those boards are next touched).

### 3.5 Production logs: PASS for content, FINDING P-1

The 44 log files under `docs/milestones/M11/evidence/final-regression/logs/` are trimmed logs of
sandbox test runs on loopback (REGRESSION-RESULTS.md section 2), not production logs. No live Hub
log, journal extract or container log is in the range.

**P-1 (low). The real host name, and once the Linux user name, are in three sandbox logs.**

| Path:line | What |
|---|---|
| `docs/milestones/M11/evidence/final-regression/logs/E2E-ci-e2e-mjs.log:22` | a shell prompt `<user>@<host>:<repo>/...` captured by the e2e suite |
| `docs/milestones/M11/evidence/final-regression/logs/SEC-m08-pairing.log:72` | "the Hub is named after the host: <host>" |
| `docs/milestones/M11/evidence/final-regression/logs/SEC-m08-sync.log:3` | `"core_name":"<host>"` in a registry row |

- The host name contains the owner's NAS brand; the user name is the owner's short login name.
- REGRESSION-RESULTS.md:65-71 says paths and IPv4 addresses were replaced by placeholders; the host
  name was not.
- Both already appear on `main` (the host name in 5 files under `docs/evidence/m08/`, the user name
  in 7), so pushing them discloses nothing new; it adds three more places.
- Recommended action: replace them with `<host>` and `<user>` in a new commit before the push, and
  add the host name to the redaction step of `evidence/final-regression/scripts/trim.py` for later
  runs. History is not rewritten (owner rule), so commit `e9e2501d` keeps the first version; that is
  acceptable because `main` already contains the same names.

### 3.6 Confidential master prompts (OD-5): PASS, FINDING P-2

- No prompt file is in the range (`git diff --name-only main..HEAD` has no prompt document; the only
  path with "prompt" in it is the board `V2-Orch-Prompt-History.dc.html`).
- Long verbatim quotes: none. The longest run of consecutive words shared with the master prompt is
  29 words, the list of MCP tool names in `design/architecture/KNOWLEDGE-PLANE.md:170-173`. All other
  shared runs are 10 to 16 words: task-state lists in the schema (`design/database/POSTGRESQL-SCHEMA.md`,
  `design/knowledge/MCP-SERVER.md`, the prototype SQL), the required file list of master prompt
  section 23 in the artifact register, the four workflow file names in
  `design/upstream/UPSTREAM-INTEGRATION-PLAN.md`, the 30 end-to-end test titles reused as card
  titles in `github-issue-manifest.json`, `GITHUB-PLAN.md` and `GITHUB-DRY-RUN.md`, and short
  attributed quotes (for example `design/references/SOURCE-REGISTER.md:57`, marked "(prompt:81)").
  With the final-validation prompt: at most 12 words (a list of file paths, and two requirement
  phrases in `design/orchestration/ORCHESTRATOR-DESIGN.md` section 20). These are requirement names
  and lists, not paragraphs of the prompt.
- **P-2 (low).** `design/references/SOURCE-REGISTER.md:83` gives the absolute path of the master
  prompt file on the homelab share (stage A, commit `860013dc`). It does not disclose the content,
  but it is an internal path. Recommended action: replace it with "the owner's share folder,
  outside the repository" in a new commit.

### 3.7 Inappropriate internal configuration: FINDINGS P-3, P-4, P-5

**P-3 (low). Absolute home path in a committed script.** `scripts/m11-export.sh:72` writes
`"canonical_repository"` as the literal absolute path of the checkout in the user's home folder into the export manifest, although the
script already knows the checkout as `$REPO` (`scripts/m11-export.sh:12`). The default export
folder at `:3` and `:13` is the owner-named share path (owner prompt section 11; allow-listed in
`scripts/name-check.allow.json` by commit `a32bd4a6`). Recommended action: pass `$REPO` to the
Python step instead of the literal (a one-line change, then `bash -n`); keep the default export
path or move it to an environment variable. Not changed here (script, not a report).

**P-4 (medium for a public repository; owner decision). The storage audit describes the
homelab.** `docs/milestones/M11/evidence/final-storage/STORAGE-AUDIT.md` lists the host's disks
and mount points with sizes (lines 9-13), Docker image, volume and container totals, the name of a
BuildKit volume, the presence of unrelated services and their volume sizes (:22-23), cache and agent-scratch folders of the user (:26-35, :55) and the share and
app-data mount points. No secret, address or credential. (Later, before publication, the file was removed from the public history: OA-5; it is private infrastructure evidence, retained by the owner outside the public repository.) Recommended action: the owner chooses
(a) keep it (useful as evidence; most mount names are already on `main`: `/DATA/AppData` in 28 files),
or (b) before the push, replace it by a short summary (free space, the M11 footprint, the proposals)
and keep the full audit in the export folder outside the repository.

**P-5 (low). Internal paths in two logs.** `evidence/final-regression/logs/AN1-android-unit.log:1`
and `AN1b-android-unit-rerun.log:1` start with the absolute Android SDK path on the share. Same
action as P-1 (placeholder `<android-sdk>`, as REGRESSION-RESULTS.md already writes it).

Reviewed and accepted (PASS):

- The staging guard and its fixtures name the production container (by its kept 0.8.0 name, which is the
  CasaOS app id) and `/DATA/AppData` on purpose, to refuse to run there
  (`staging-package/scripts/guard.sh:41-48`); both names are on `main` already (126 and 28 files).
- No change under `.github/`, `deployment/`, `packaging/`, `distribution/`, `web/`, `android/`,
  `src/`, `crates/`, `gateway/`, `connector/`, `protocol/`, `Cargo.toml`, `Cargo.lock` (re-run:
  empty diff). No `.env`, key, certificate, CRL, database or archive file in the range.
- IPv4: only loopback, `0.0.0.0` and documentation ranges; 0 private-range addresses; the other
  dotted numbers are colours and coordinates in board HTML.
- The owner's domain: 0 matches in the changed files. The NAS operating system's brand name
  appears in `design/architecture/NAS-MANAGER.md:32,59,165` and
  `design/deployment/DEPLOYMENT-ARCHITECTURE.md:169`; it is a product name already in `README.md`
  and the CasaOS files on `main`.
- The repository owner/name slug appears in the GitHub plan files and `MILESTONE-11-PLAN.md:22`
  because the `gh` commands need it; the repository is public (noted already in
  [MILESTONE-11-SECURITY-REPORT.md](MILESTONE-11-SECURITY-REPORT.md) section 5).

### 3.8 Oversized generated artifacts: FINDING P-6 (within limits)

| Path | Versions in the range (bytes) |
|---|---|
| `design/ui-ux/v2/UI-UX-v2-boards.pdf` | 14,528,863 (`e4a4ea98`) and 15,049,166 (`75924e2f`): **29,578,029 together** |
| `design/system-map/SYSTEM-MAP-v2.pdf` | 669,933 and 3,354,821 |
| `design/system-map/system-map-v2.html` | 256,232 and 2,613,327 (inline SVG of the 39 diagrams) |
| `design/OpTermix-Master-v2.figcraft` | 1,631,715 and 1,501,251 |
| everything else (479 blobs) | under 330 KB each |
| **all 483 blobs** | **50,342,800** (about 20.9 MB of it in superseded versions of 84 paths) |

- GitHub limits: a single file over 100 MB is refused and over 50 MB warns; no file here is above
  15.1 MB. A push of this size is far below the push limit. The local repository's packs are
  100.8 MiB today (`git count-objects -vH`); this branch adds well under half of that once
  compressed (PDF content compresses little, so most of the 33 MB of PDFs stays).
- Recommended actions, none rewriting history:
  1. Accept the sizes for this pull request.
  2. Merge method: a merge commit (the handover's recommendation, for traceable stage commits)
     makes both PDF versions part of `main`'s history for good; a squash merge would keep only the
     final versions in `main` but loses the 26-commit trail on `main` (the branch can be kept). The
     owner chooses; neither rewrites history.
  3. From M12 on, do not commit a regenerated boards PDF on every board change: rebuild it at
     milestone close, or publish it as a release asset or in the export folder with its SHA-256
     recorded in the repository.
  4. Optional: mark `*.pdf` and `*.figcraft` as binary in `.gitattributes` (`-diff`) so reviews do
     not try to diff them. Moving future large files to Git LFS is possible for new files only;
     converting existing ones would rewrite history and is out.

### 3.9 Duplicate files: PASS

- Hash-identical files at different paths in the HEAD tree, involving any changed path: one pair,
  `design/figcraft-uiux-v1/extract.mjs` and `design/figcraft-uiux-v2/extract.mjs` (16,987 bytes,
  blob `5b4e59d0…`). It is the intended copy of the v1 pipeline ([design/ui-ux/v2/README.md](../../../design/ui-ux/v2/README.md)
  "FigCraft build (copy of the v1 pipeline, pointed here)"); git stores one blob, so it costs no
  space. Keep.
- The stage F and final PostgreSQL folders hold different versions of similar SQL on purpose
  (stage F evidence is "cited as recorded and was not changed", final-postgres RESULTS.md:12-14).

### 3.10 Licence and attribution: PASS, with notes

| Item | How it is used | Result |
|---|---|---|
| Mermaid 12.4.1 (MIT) | build tool only: `package/dist/mermaid.min.js` extracted to a work folder outside the repository, run in an origin-less headless page ([design/system-map/build/README.md](../../../design/system-map/build/README.md):7-17); `git ls-files` has no Mermaid file. Its output (SVG in `system-map-v2.html` and the PDF) is not the software, and each diagram caption names the renderer | PASS: nothing of Mermaid is redistributed |
| FigCraft 0.20.0 | the desktop app and `figcraft-cli` on the host; the `.figcraft` file is output; `design/figcraft-uiux-v2/` is project code copied from v1 | PASS; FigCraft's own licence terms: NOT CONFIRMED here (no FigCraft code is in the repository) |
| Playwright, Chromium, Xvfb, ImageMagick | tools on the host; nothing vendored | PASS |
| `pgvector/pgvector` image (by digest) | pulled for the test, removed afterwards (final-postgres RESULTS.md section 12); only own SQL is committed | PASS |
| signify, oscrypto, asn1crypto, certvalidator | a pinned venv in the scratchpad only; the committed `staging-package/scripts/authenticode_check.py` uses the Python standard library (its header, lines 1-17) | PASS |
| Microsoft root certificates and CRLs | fetched into the scratchpad for the offline Authenticode check; not committed | PASS |
| herdr-core and herdr-app (Apache-2.0) | no upstream source or binary is added; findings cite `path:line` with short quotes; the R6/R7 patch description and issue drafts are text, not filed (CORE-0.1.23-VERIFICATION.md section F2) | PASS; `LICENSE`, `NOTICE.md`, `THIRD-PARTY-NOTICES` on `main` are unchanged and need no change for M11 |
| Fonts, icons | none added | PASS |

### 3.11 Commit metadata: PASS

- All 26 commits have the same author and committer identity as 146 existing commits on `main`; no
  new identity is disclosed.
- Every final-validation commit message ends with the co-author and session lines the project
  uses. No message contains a secret, address or path.

### 3.12 Documentation consistency (found during the review)

| # | Path:line | Finding | Action |
|---|---|---|---|
| P-7 | `design/system-map/AS-IS.md:392-393` | still says the diagrams "were not rendered by a tool"; the sentence is printed in `SYSTEM-MAP-v2.pdf` next to the rendered diagrams | owner or main session: update the sentence and rebuild the PDF at the next System Map build (not changed here: design file and generated PDF) |
| P-8 | `design/system-map/AS-IS.md:87`; `design/system-map/system-map.mmd` | the text says `system-map.mmd` is "the same diagram" as AS-IS diagram 1 (rendered as diagram 35); it is a more detailed variant (longer labels, a memory-only node, shell nodes). B3 listed `system-map.mmd` with the 39 blocks; the build renders only Markdown blocks, so the `.mmd` file itself was not rendered | owner or main session: either render the `.mmd` through the same build, or make it a copy of the AS-IS block, or say "a more detailed variant" |
| P-9 | `docs/milestones/M11/BUILD-ACTIVITY-LOG.md` | its last line is stage G (2026-12-10T20:18Z); no line for any final-validation step (master prompt section 33 asks for a UTC build activity log) | main session: append one line per final-validation commit when committing this report set (not changed here: file not named in this task) |
| — | the ten M11 reports | stale HEAD, counts and "B3 BLOCKED" lines | fixed in this task: each report has an appended "Final validation (2026-12-11)" section; in-place edits only where the line count stays the same, because other files cite their line numbers |

## 4. What the owner should decide before the push

1. P-1, P-3, P-5: fix in one small commit before the push (recommended), or accept.
2. P-4: keep the storage audit as is, or summarize it.
3. P-6: merge commit or squash merge.
4. P-2, P-7, P-8, P-9: documentation fixes in the same small commit (recommended).
5. Then one push and one pull request ([OWNER-DECISIONS-PENDING.md](OWNER-DECISIONS-PENDING.md) OC-4),
   using [PR-DESCRIPTION-DRAFT.md](PR-DESCRIPTION-DRAFT.md).

## 5. NOT CONFIRMED

- Text inside the PNG screenshots and inside the PDFs was not OCR-scanned; the PDFs are built from
  the scanned text sources, and the PNGs show boards and a FigCraft window on a virtual display.
- FigCraft's licence terms.
- Whether every board's invented names are free of real people's names (they read as invented).

## 6. Closure pre-push check (2026-12-11, owner section 8)

The owner authorized one push and one pull request **only after all pre-push checks pass**, and
said: "If any sensitive information remains in history, stop before pushing and report the exact
issue without exposing the sensitive value. Do not rewrite Git history without explicit approval."

### 6.1 Fixed in the closure commit (the tree that would be public)

| Finding | Fix |
|---|---|
| P-1 (again): the host name, in lower case, was still in `evidence/final-regression/logs/SEC-m08-sync.log:3` (the earlier fix matched one spelling only) | replaced by `<host>`; `evidence/final-regression/scripts/trim.py` now redacts the machine's host and user name in any letter case |
| New: `design/system-map/SYSTEM-MAP-v2.pdf` held 307 `file://` links into the build machine's home folder (relative Markdown links resolved by the browser) | `design/system-map/build/build_sysmap.py` turns relative links into repository links on GitHub (`main`); PDF rebuilt: 0 `file://` links, 354 repository links, 127 pages, 39 of 39 diagrams |
| P-2 follow-up: `design/references/SOURCE-REGISTER.md:20` named the share path of the reference PDFs | "the `design/` folder of the owner's private share" |
| P-3: `scripts/m11-export.sh` had the export path built in | the export folder is now an argument or `M11_EXPORT_DIR`; no path in the script |
| P-4: the storage audit described the homelab (disk layout, other applications' volumes and containers, user folders) | applied option (b): `evidence/final-storage/STORAGE-AUDIT.md` is a public summary with the same line numbers for its cited rows; the full audit and the full storage plan are kept in the owner's private export folder, outside the repository; this file's own P-4 text no longer names the other applications. Later removed from the public history before publication (OA-5) |
| P-5, P-7, P-8, P-9 | already fixed at `3246d9c1` |

### 6.2 Finding H-1: internal host details remain in the branch history (push stopped)

Every blob reachable from the branch and not from `main` was scanned (pattern list as in section 1).
The tree of the closure commit passes. The earlier commits do not:

| # | Where in history | What (values not repeated here) | Already public on `main`? |
|---|---|---|---|
| H-1a | `evidence/final-storage/STORAGE-AUDIT.md` as added in `f8796dd6` and kept until the closure commit | the homelab's disk and mount layout with sizes, names and sizes of other applications' volumes and containers, user cache and scratch folders | **No: new disclosure** (removed from the public history before publication, OA-5) |
| H-1b | `PRE-PUSH-REVIEW.md` at `3246d9c1` (section 3.7, P-4) | names two of those other applications | **No: new disclosure** |
| H-2 | three sandbox logs in `e9e2501d` (and one at `3246d9c1`) | the host name | yes (5 files) |
| H-3 | `SYSTEM-MAP-v2.pdf` versions in `e4a4ea98`, `036f573e`, `3246d9c1` | the home folder path (in link targets) | yes (4 files) |
| H-4 | `design/references/SOURCE-REGISTER.md` from `860013dc`; `scripts/m11-export.sh` from `f8796dd6`; two Android logs in `e9e2501d` | the share path, the file name of the private master prompt (not its content), the checkout path, the SDK path | share and home paths yes; the prompt's file name no |

H-1a and H-1b are internal host details that are not public today. By the owner's rule the push
and the pull request are **not done**. No history was rewritten.

### 6.3 Options for the owner

| Option | What happens | Effect |
|---|---|---|
| **A (recommended)** | Rewrite only this unpushed branch: keep a local backup ref of the current branch, then replace the H-1 to H-4 blobs in every commit of `main..milestone/m11-architecture` with their closure versions (the final tree stays byte-identical; commit count and messages stay), re-run the full history scan and the tree comparison, then push once and open one pull request | nothing sensitive in the public history; stage trail kept; the old commits stay only in the local backup ref |
| B | Push the branch as it is | H-1a and H-1b become public in the branch history (and in `main` after a merge commit) |
| C | Push one new branch with a single commit holding the closure tree (the current branch stays local, unchanged) | clean history, but the stage commits are not on GitHub; a squash merge has the same effect on `main` only |

`main` has never contained these commits and the branch was never pushed
(`git ls-remote origin 'refs/heads/milestone/*'` returned nothing), so option A changes nothing
that anyone else holds.
