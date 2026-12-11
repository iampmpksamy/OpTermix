# Milestone 11: OC-3 proposal (M08 milestone object, issue #19, wiki)

Written 2026-12-11 for the M11 closure (owner decision OC-3, 2026-12-11: "Prepare proposed
closure of the historical M08 milestone and M10 issue #19, after verifying their acceptance
evidence. Read existing Wiki content before proposing changes.").

**Status: PROPOSAL. Nothing on GitHub was created, edited, closed, commented or labelled. The
wiki was cloned read-only into a scratch folder outside the repository and was not changed.**
Every command in sections 4 and 6 is NOT RUN. Applying them needs (a) the M11 pull request
merged and (b) a separate owner approval that names OC-3. It is separate from the OC-2 apply
of [GITHUB-PLAN.md](GITHUB-PLAN.md) section 6.

## 1. What was read

All reads are GET requests or list/view commands, run from the repository root on branch
`milestone/m11-architecture` (HEAD `3246d9c1`). Times are UTC, 2026-12-11.

| Time | Command | What it gave |
|---|---|---|
| 03:47:42 | `gh api 'repos/iampmpksamy/OpTermix/milestones?state=all&per_page=100'` | one milestone object: number 1, "M08 Unified ecosystem Hub (0.8.0)", state open, 0 open, 32 closed issues, no due date, created 2026-11-28T00:23:55Z, not closed |
| 03:47-03:48 (second not recorded) | `gh issue view 19 -R iampmpksamy/OpTermix --json number,title,state,labels,milestone,createdAt,updatedAt,closedAt,author,assignees,body,comments,projectItems,url` | open; label `type:milestone`; no milestone; no comments; Project 8 status "In progress"; last updated 2026-11-28 |
| 03:47:51 | `gh project item-list 8 --owner iampmpksamy --format json --limit 300` | 59 cards: 47 Done, 11 Backlog, 1 In progress (#19). The 22 M08 cards (#30, #34-#53, #10) are Done |
| 03:48 | `gh issue list -R iampmpksamy/OpTermix --milestone "M08 Unified ecosystem Hub (0.8.0)" --state all --limit 100` | 32 issues, all closed: #3-#10, #30, #34-#53, #59-#61 |
| 03:48 | `gh release list -R iampmpksamy/OpTermix --limit 50` | 10 releases; latest v0.12.0 (2026-12-10T06:21:15Z) |
| 03:48 | `gh issue view 30 …`, `gh api repos/iampmpksamy/OpTermix/issues/30`, `gh api repos/iampmpksamy/OpTermix/milestones/1` | #30 [M08] closed 2026-12-08T22:36:59Z, `state_reason` completed, one closing comment by the owner (section 2.1); milestone 1 `updated_at` 2026-12-08T22:36:59Z |
| 03:48 | `gh release view v0.8.0 / v0.10.0 / v0.11.0 / v0.12.0 -R iampmpksamy/OpTermix --json …` | all published, none draft or prerelease (section 2) |
| 03:48 | `gh pr view 62 / 68 / 69 / 70 / 73 / 74 -R iampmpksamy/OpTermix --json number,title,state,mergedAt` | all merged (section 2) |
| 03:48 | `git ls-remote --tags origin v0.8.0 v0.10.0 v0.11.0 v0.12.0` and the `^{}` forms (03:51:53) | tag commits in section 2 |
| 03:49:00 | `git clone --depth 1 https://github.com/iampmpksamy/OpTermix.wiki.git` into a scratch folder | 11 files, last commit `144b79ec` 2026-12-08 (section 5) |
| 03:50-03:53 (second not recorded) | `gh project view 8 --owner iampmpksamy --format json`, `gh project field-list 8 --owner iampmpksamy --format json`, `gh api repos/iampmpksamy/OpTermix`, `gh api 'repos/iampmpksamy/OpTermix/issues/19/timeline?per_page=50'` | Project 8 is private, 59 items, 18 fields; Status options Backlog, Ready, In progress, In review, Done; wiki and projects enabled; #19 timeline: added to the project 2026-11-24, status changed 2026-12-08T23:32:24Z, cross-referenced by #68, #69, #70 |
| — | `gh issue close --help` (gh 2.45.0) | `--comment` and `--reason {completed\|not planned}` exist |

Repository evidence read: `docs/MILESTONE-08-PLAN.md`, `docs/MILESTONE-08-RELEASE.md`,
`docs/MILESTONE-08-HANDOFF.md`, `docs/evidence/m08/s19/gates.json`, `docs/MILESTONE-10-PLAN.md`,
`docs/evidence/m10/`, `docs/MASTER-ROADMAP.md:45-65`, `CHANGELOG.md:3-58`,
`design/ROADMAP-v2.md:30-67`, [GITHUB-PLAN.md](GITHUB-PLAN.md):540-547,
[GITHUB-DRY-RUN.md](GITHUB-DRY-RUN.md) sections 1, 2.4, 3.3 and 5 (fresh run of 2026-12-11T04:08Z),
[OWNER-DECISIONS-PENDING.md](OWNER-DECISIONS-PENDING.md):307,357 and the OC-3 row of section 5.4.

## 2. Evidence: the M08 milestone object

### 2.1 Facts

| Item | Value | Source |
|---|---|---|
| Milestone object | number 1, "M08 Unified ecosystem Hub (0.8.0)", **open**, open issues **0**, closed issues **32**, due date none | `gh api …/milestones` (03:47:42) |
| Its issues | 32, all closed: the slices S00-S19, the umbrella #30, S14N (#10) and the security findings SEC-01 to SEC-07 (#3-#9), SEC-09 to SEC-11 (#59-#61) | `gh issue list --milestone …` |
| Umbrella #30 [M08] | closed 2026-12-08T22:36:59Z as completed, with the owner's comment "Done. PR #62 merged, release … 0.8.0 published 2026-11-28 …, live Hub upgraded to 0.8.0 the same day (#54). All slices S00–S19 closed." | `gh issue view 30` |
| PR #62 | "M08 Unified ecosystem Hub (0.8.0)", merged 2026-11-28T17:01:32Z | `gh pr view 62` |
| Release v0.8.0 | published 2026-11-28T17:49:15Z, not draft, not prerelease, 8 files (deb, tar.gz, manifest, MSI, ZIP, two checksum files, build manifest); tag commit `18f1f673` | `gh release view v0.8.0`, `git ls-remote` |
| Live Hub upgrade to 0.8.0 | approval card #54 [OWN-01] closed | `gh issue view 54` |
| Gate record | 13 of 30 gates PASS, 16 PARTIAL, 1 BLOCKED (gate 1, the M06/M07 release dependencies), post-S19, 2026-11-28 | `docs/evidence/m08/s19/gates.json` `summary.post_s19`; `docs/MILESTONE-08-PLAN.md:7-8` |
| Roadmap row | "Tagged v0.8.0 (on `main`); gate record in MILESTONE-08-RELEASE.md and MILESTONE-08-PLAN.md" | `docs/MASTER-ROADMAP.md:55` |

### 2.2 Verdict per check

| Check | Result |
|---|---|
| Every issue of the milestone is closed | **MET** (32 of 32) |
| The milestone's release exists and is published | **MET** (v0.8.0, 2026-11-28) |
| The milestone's code is merged | **MET** (PR #62) |
| The umbrella issue is closed with a reason | **MET** (#30, completed, with comment) |
| All M08 gates PASS | **NOT MET**, and never claimed: 13/30 PASS, 16 PARTIAL, 1 BLOCKED. The owner released 0.8.0 with this record (`docs/MILESTONE-08-HANDOFF.md:275`). Closing the object does not change that record |
| The record documents are current | **NOT MET** as wording: `docs/MILESTONE-08-RELEASE.md:3` still says "prepared, not released" and `docs/MILESTONE-08-PLAN.md:7` says "IN PROGRESS". Both are history documents (allow-listed as such) and are not edited here |

Conclusion: the milestone object is bookkeeping. It is open only because nobody closed it after
its last issue (#30) was closed. Closing it changes no issue, comment, card or gate result.

## 3. Evidence: issue #19 [M10] Android

### 3.1 Facts

| Item | Value | Source |
|---|---|---|
| Issue | #19 "[M10] Android", open, label `type:milestone`, no milestone object, no comments; body says "Status: Backlog" while its Project 8 card says "In progress" | `gh issue view 19` |
| Linked work | cross-referenced by PR #68 "M10 S0–S5 …" (merged 2026-12-09T08:45:54Z), #69 "M10 S8–S11 …" (merged 2026-12-09T15:55:45Z), #70 "Release 0.10.0 …" (merged 2026-12-09T20:47:57Z) | timeline, `gh pr view` |
| Releases | v0.10.0 published 2026-12-09T21:29:09Z (tag commit `5b9985f6`), v0.11.0 2026-12-10T00:17:10Z (`b1a2955e`), v0.12.0 2026-12-10T06:21:15Z (`4183ca9c`); each with 10 files including `OpTermix-<version>.apk` | `gh release view`, `git ls-remote` |
| Later PRs | #73 (record of 0.11.0) and #74 (Android 10 and 32-bit phones) merged 2026-12-10 | `gh pr view` |
| Plan record | release 0.10.0 published and the live Hub upgraded (`docs/MILESTONE-10-PLAN.md:677-704`), 0.11.0 (`:762-779`), 0.12.0 (`:882-896`) | repository |
| Roadmap | "M10 Android: released as 0.10.0, 0.11.0 and 0.12.0" (`design/ROADMAP-v2.md:35`); remaining Android parity is M25-S1 "Android parity: start, Files, Git, tasks, approval inbox" (`github-issue-manifest.json`), Wear OS is M27 (`design/ROADMAP-v2.md:67`) | repository |
| Stale status lines | `docs/MILESTONE-10-PLAN.md:7` still says "IN PROGRESS (S0–S11 done; S12 …)" from 2026-12-09; `docs/MASTER-ROADMAP.md:57` still says "Designed; needs SDK/emulator; after M09". Not edited here (outside this task's files) | repository |

### 3.2 The criteria named in #19

The issue body has no section called acceptance criteria. It names four points. Each is checked
against the evidence.

| # | Criterion in #19 | Verdict | Evidence |
|---|---|---|---|
| 1 | "Android client of the Hub" | **MET** | native app, signed APK on v0.10.0, v0.11.0, v0.12.0; `docs/MILESTONE-10-PLAN.md:677-704,882-896` |
| 2 | "the client design will be revised for the M08 Hub API" | **MET** | design summary and ADR-21 mobile credential, `docs/MILESTONE-10-PLAN.md:50-97`; the phone reaches machines only through the Hub (`:31-33`) |
| 3 | "Adds the Hub credential for non-browser apps (phone, watch)" | **MET for phone and tablet; NOT CONFIRMED for a watch** | device kind `mobile`, signed requests, revocation: `gateway/tests/m10-mobile.mjs` 27 and 28 pass (`docs/MILESTONE-10-PLAN.md:201,384`). No watch app exists; whether a Wear OS app can use the same credential is decided in M27 |
| 4 | "Needs an SDK, an emulator or a device" | **MET** | SDK set up in S0; device tests on a tablet (Android 14) and a phone (Android 10): 12 and 11 pass, 0 fail (`docs/MILESTONE-10-PLAN.md:819-830`, `docs/evidence/m10/android10/tests.json`) |

### 3.3 The M10 gates (`docs/MILESTONE-10-PLAN.md:116-133`)

These are the milestone's own acceptance gates. Verdicts are from the recorded results; no test
was run for this file.

| Gate | Verdict | Evidence (`docs/MILESTONE-10-PLAN.md` unless named) |
|---|---|---|
| 1 CI builds the app (debug and release), unit tests, lint | **MET** | 13 of 13 CI jobs green on each release tree (`:684`, `:766`, `:886`); lint 0 errors (`:554`, `:830`) |
| 2 pairs only after approval with matching fingerprints | **MET** | `:255`, `:280`, `:302` |
| 3 wrong code, reused nonce, stale `ts`, bad or missing signature refused | **MET** | `:201`, `:279-281` |
| 4 no cookie, no bearer, no token; cookie routes refuse device credentials | **MET** | `:201`, `:384-385` |
| 5 a revoked phone loses access, sockets close within 2 s | **MET** | `:201` (Hub), `:418` (device) |
| 6 a changed Hub key is refused | **MET** | `:280`, `:551` |
| 7 machines, workspaces, terminals match the web app | **MET** | `:323-324` |
| 8 live output on a real phone | **MET** | phone run of 2026-12-10, "watching a terminal" (`:825`) |
| 9 typing only after Take control; Release gives it back | **MET** | `:354`, `:469`, phone `:825` |
| 10 background and resume without a full reload | **MET** | `:460`, `:469` |
| 11 step-up routes need a fresh password and device unlock | **NOT MET as worded** | no step-up route is open to phones; the Hub's `POST /mobile/reauth` exists and is tested, the app has no screen for it (`:523-525`). A recorded deviation, not a failure |
| 12 Needs You; Approve/Deny only when the agent lists them | **MET** | `:384-388`, `:415-418` |
| 13 two-pane tablet layout in landscape | **MET** | `:469` |
| 14 no background service unless notifications are on; idle data measured | **MET** | `:527-540`, `docs/evidence/m10/s11/idle-data.json`; battery was not measured (not part of the gate) |
| 15 Hub upgrade keeps pairing, devices and hub id (drill) | **MET** | 24 pass (`:592-594`, `:691`, `docs/evidence/m10/release/drill.json`); 23 pass for 0.11.0 (`:773`) and 0.12.0 (`:893`) |
| 16 signed APK installs on the owner's phone and tablet; v0.10.0 published | **MET** | tablet with 0.10.0 (`:694`); phone with the released 0.12.0 (`:896`); v0.10.0 published (`:689`) |

Result: 15 of 16 gates MET, gate 11 NOT MET as worded (recorded deviation). Not tested and
stated in the record: Android 11, 12 and 13; another 32-bit device; battery use; the recent-apps
list looked at by eye (`:899-900`). This proposal does not turn any of these into a pass.

Conclusion: M10's deliverable (an Android client of the Hub, released three times) is done. The
items left open are carried by later milestones (M25-S1 parity, M27 Wear OS) or are recorded
limits. Closing #19 as completed is supported by the evidence, with those limits written in the
closing comment.

## 4. Proposed actions (NOT RUN)

### 4.1 Preconditions

1. The M11 pull request is merged into `main` (so the links in the comment below resolve).
2. A separate owner approval that names OC-3. The OC-2 apply authorization does not cover it,
   and this proposal does not cover OC-2.
3. Step 0 re-reads; stop if any answer differs:

```sh
gh api repos/iampmpksamy/OpTermix/milestones/1 --jq '[.title,.state,.open_issues,.closed_issues] | @tsv'
# expected: M08 Unified ecosystem Hub (0.8.0)  open  0  32
gh issue view 19 -R iampmpksamy/OpTermix --json state,title,comments --jq '[.state,.title,(.comments|length)] | @tsv'
# expected: OPEN  [M10] Android  0
```

### 4.2 Close the M08 milestone object

```sh
gh api -X PATCH repos/iampmpksamy/OpTermix/milestones/1 -f state=closed
```

A milestone object takes no comment. Expected after: `state` closed, `open_issues` 0,
`closed_issues` 32. Undo: `gh api -X PATCH repos/iampmpksamy/OpTermix/milestones/1 -f state=open`.

### 4.3 Close issue #19 as completed, with one comment

Save the text below to `<file>`, then:

```sh
gh issue close 19 -R iampmpksamy/OpTermix --reason completed --comment "$(cat <file>)"
```

(`gh issue close` in gh 2.45.0 has `--comment <string>` and `--reason`, no comment-file flag.)

```text
M10 is released. OpTermix 0.10.0 (2026-12-09), 0.11.0 and 0.12.0 (2026-12-10) ship the Android
app for phones and tablets as a client of the Hub, with a signed APK on each release
(PRs #68, #69, #70, #74). The record and its gate results are in docs/MILESTONE-10-PLAN.md.

Gates: 15 of 16 met. Gate 11 (step-up from the phone) is not met as worded: the Hub side exists
and is tested, but no screen of the app needs step-up yet, so the app has none. Not tested:
Android 11, 12 and 13, battery use.
A credential for a watch is not built; Wear OS is M27 in design/ROADMAP-v2.md.

Remaining Android parity (start, Files, Git, tasks, approval inbox) is M25-S1 of
design/ROADMAP-v2.md. Closed as part of the Milestone 11 review (owner decision OC-3).
```

Expected after: #19 closed, reason completed, one new comment. Undo: `gh issue reopen 19 -R
iampmpksamy/OpTermix` (the comment stays; it is history).

If the OC-2 apply has already created the M25-S1 issue, the owner may replace "M25-S1 of
design/ROADMAP-v2.md" with its issue number before running the command.

### 4.4 Project 8 card of #19 (not proposed)

This proposal does not edit any card. The card of #19 (item `PVTI_lAHOBtIwuM4Bs79XzhLZ9AU`)
stays "In progress" unless GitHub's built-in "Item closed" workflow of Project 8 moves it to
Done when the issue is closed. Whether that workflow is on is **NOT CONFIRMED**: reading it needs
a GraphQL call, which this read-only task did not make. If the owner later wants the card set by
hand, the read-only lookups gave: project `PVT_kwHOBtIwuM4Bs79X`, Status field
`PVTSSF_lAHOBtIwuM4Bs79XzhrHu1o`, option Done `98236657`; the command would be
`gh project item-edit --project-id PVT_kwHOBtIwuM4Bs79X --id PVTI_lAHOBtIwuM4Bs79XzhLZ9AU
--field-id PVTSSF_lAHOBtIwuM4Bs79XzhrHu1o --single-select-option-id 98236657` (NOT RUN, not
part of OC-3).

### 4.5 What is NOT changed

- No issue is edited, retitled, relabelled, deleted or moved to another milestone. #19 keeps its
  title, body (including its old links), label and history.
- No existing comment is edited or deleted. #30's closing comment stays as written.
- No Project 8 card is added, removed or edited by these commands (see 4.4 for GitHub's own
  automation).
- No release, tag, branch or label changes. The M08 gate record and the M08/M10 documents in the
  repository stay as written.
- The 22 M08 cards stay Done; the M08 issues stay closed.

## 5. Wiki: what it holds today

Read from the clone (11 files, 282 lines, commit `144b79ec` "OpTermix 0.9.0 wiki: install,
upgrade, Hub, usage, FAQ, roadmap, build", 2026-12-08). It was written for 0.9.0 and has not
changed since.

| Page | Summary | Stale against v0.12.0 and ROADMAP-v2 |
|---|---|---|
| `Home.md` | product line, what it does, start-here table, about and licence | "Latest release: OpTermix 0.9.0" (`:13`); says desktop app for Windows and Linux with browser access (`:5`), no Android app |
| `Install-Windows.md` | MSI install, checksum, unsigned warning, uninstall, connector autostart | example file name `OpTermix-0.9.0-x64.msi` (`:6`); "Upgrading from 0.8.0: run the 0.9.0 MSI" (`:16`) still correct for that path |
| `Install-Linux.md` | deb and tar.gz, checksums, notes | file names name 0.9.0 (`:12`, `:20-21`) |
| `Upgrading-from-0.8.0.md` | the rename upgrade: what changes, what stays, how | correct as a page about 0.8.0 to 0.9.0; no later upgrade notes (0.10.0 moves the Hub database to schema 3, `CHANGELOG.md` 0.10.0) |
| `Self-hosted-Hub.md` | what the Hub serves, install, safety model, docs links | no pairing of phones and tablets (0.10.0, off until `REA_HUB_MOBILE=1`); names a NAS/CasaOS tile folder |
| `Using-OpTermix.md` | basics, shortcuts, files/editor/Git, agents, settings | desktop only; nothing on the Android app |
| `Troubleshooting-FAQ.md` | FAQ on origin, SmartScreen, the 0.9.0 upgrade, terminals, Hub warning, Linux logs | 0.9.0-specific answers; nothing on phones |
| `Releases-and-Roadmap.md` | release table 0.3.0 to 0.9.0; roadmap table M01-M15 | release table misses 0.9.1, 0.10.0, 0.11.0, 0.12.0; roadmap uses the **old numbering**: "M10 Android: planned", "M11 OpTermix Wear", "M12 iOS", "M13 Customization", "M14–M15 Launch" (`:22-26`). ROADMAP-v2 has M10 released, M11 architecture, M12-M30 new (Wear OS M27, iOS in M25, customization in M24, launch in M30) |
| `Build-from-source.md` | Windows and Linux build commands, contributor docs | no Android build; pins core 0.1.22 (still the shipped baseline, correct) |
| `_Sidebar.md` | navigation | no Android page |
| `_Footer.md` | licence line, releases link | current |

## 6. Wiki: proposed minimal changes (NOT APPLIED)

The smallest change that removes the wrong roadmap and the wrong "latest release":

1. **`Releases-and-Roadmap.md`, Releases table:** add four rows above 0.9.0 (dates are the GitHub
   publish dates in UTC):

   ```text
   | **0.12.0** | 2026-12-10 | Android 10 and 32-bit ARM phones; web pages scroll again |
   | 0.11.0 | 2026-12-10 | Pair a phone or tablet by QR code; Get the apps |
   | 0.10.0 | 2026-12-09 | OpTermix for Android (phones and tablets) as a client of the Hub |
   | 0.9.1 | 2026-12-08 | Brings in herdr-app 0.1.18-0.1.20; terminals in WSL on Windows |
   ```

   and change `**0.9.0**` to `0.9.0`.
2. **`Releases-and-Roadmap.md`, Roadmap section:** replace the table (`:19-26`) and the line
   under it with:

   ```text
   | Milestone | What | Status |
   |---|---|---|
   | M01–M10 | Windows app, desktop UX, SSH, agents, reliability, Linux, web, Hub, rename, Android | released (0.3.0–0.12.0) |
   | M11 | Architecture reconciliation and design (documents only) | partially complete |
   | M12–M30 | Upstream runtime, data, authorization, vault, relay, multi-user, activity, clients, Wear OS, launch | planned |

   Details: [ROADMAP-v2.md](https://github.com/iampmpksamy/OpTermix/blob/main/design/ROADMAP-v2.md) · history: [MASTER-ROADMAP.md](https://github.com/iampmpksamy/OpTermix/blob/main/docs/MASTER-ROADMAP.md)
   ```

   No separate "Roadmap" page: the existing page already has that role and the sidebar links it.
   A new page would leave two roadmaps to keep in step.
3. **`Home.md:13`:** "Latest release: OpTermix 0.12.0 (2026-12-10)", keeping the sentence about
   the former name and the upgrade link. Optional in the same edit: add "and **Android** phones
   and tablets" to `:5`.

Not proposed now (each is a content change, better done with a later release): an
"Install on Android" page from `docs/ANDROID-APP.md`; version-free file names on the install
pages; a phones section on the Hub page; an "Upgrading to 0.10.0" note on the Hub database.

How it would be applied, after the M11 merge and with the owner's separate word (NOT RUN; an
outward write):

```sh
git clone https://github.com/iampmpksamy/OpTermix.wiki.git <scratch>/wiki
# edit the two pages as above
git -C <scratch>/wiki commit -am "Releases and roadmap for 0.12.0 and ROADMAP-v2"
git -C <scratch>/wiki push
```

The wiki text must not name a host, address, domain or the owner's NAS; the proposed lines do not.

## 7. NOT CONFIRMED

- Whether Project 8's built-in "Item closed" workflow moves #19's card to Done on close (4.4).
- Whether a watch can use the M10 mobile credential (criterion 3; M27 decides).
- Whether the old repository links in #19's body still redirect (not requested; the wiki says
  old links redirect, `Upgrading-from-0.8.0.md:16`).
- Whether anything on GitHub changed after 2026-12-11T03:53Z; step 0 re-reads it.
- The M10 gate verdicts rest on recorded results; no test was run for this file.
