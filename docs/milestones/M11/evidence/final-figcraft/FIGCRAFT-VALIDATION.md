# FigCraft and UI/UX v2 boards: final validation (M11)

**Date:** 2026-12-11. **Agent run:** board corrections, Wear OS safe area, render check of all boards,
FigCraft rebuild and validation, native GUI test, boards PDF. Repository at `e9e2501d` plus the
uncommitted changes listed in section 9 (the main session commits). All times UTC.
**Tools:** FigCraft 0.20.0 (`/usr/bin/figcraft`, package `figcraft 0.20.0-1`), `figcraft-cli 0.20.0`,
Playwright 1.65.1 with its bundled Chromium (repository `web/` install), Xvfb, ImageMagick `import`.
Every browser run, the build and the GUI test ran through `scripts/heavy.sh`.

## 1. Summary

| Check | Result |
|---|---|
| Board corrections of BOARD-CORRECTIONS.md (task 1) | DONE: 30 of 92 boards regenerated; checklist 7 of 8 PASS, item 8 partly (section 2) |
| Wear OS round safe area (task 2) | PASS after fixes, all 5 boards (WEAR-SAFE-AREA.md) |
| Render check of all 92 boards (task 3) | PASS for every changed board; pre-existing minor findings on 8 boards and 10 false positives recorded, none hides needed content (section 3) |
| FigCraft rebuild (`build.sh`) | PASS: 92 of 92 boards extracted and exported; 24,385 layers on 12 pages |
| `figcraft-cli info` | PASS: 12 pages with the expected names, 92 board frames, 29 notes |
| Round trip `.figcraft → .json → .figcraft`, `--strict`, `.fig` export and re-import, `diff` | PASS: "same counts: 24385 layers, 0 styles, 0 variables, 0 images" in all three |
| Frame hierarchy | PASS: page → 92 top-level board frames (+ 29 note frames) → children |
| Text editable | PASS: 8,612 own text layers, every one a TEXT layer with its characters; no outlined text; edited in the GUI |
| Components and instances | NEW: 61 main components and 172 instances (was 0 and 0) |
| Styles and variables | 0 and 0 (gap, unchanged) |
| Page navigation | PASS: 12 pages, 12 prototype flows (one per page, starting at its first board); 0 click links between boards (gap, unchanged) |
| Diagram connections | GAP: lines and arrows are vectors, frames and imported SVG, not connector objects (connectors exist only in FigCraft board documents) |
| Render difference (`score.py`) | mean 2.83 % → 1.73 %, max 23.67 % → 4.09 %; the remaining worst boards are text anti-aliasing and 1 to 2 px baseline differences (section 5) |
| Native GUI test | PASS (run on a virtual display, not on the owner's desktop): file opened, 12 pages and frames loaded, one text edited and one frame moved through the GUI, saved to another copy, `diff` and a JSON comparison show exactly those changes (section 7) |
| Boards PDF | PASS: 93 pages (index + 92 boards), 15.0 MB, searchable index |

## 2. Orchestrator board corrections (task 1)

Source: [design/orchestration/BOARD-CORRECTIONS.md](../../../../../design/orchestration/BOARD-CORRECTIONS.md).
Option chosen for "Run the test suite": **B** (command step `cargo test --workspace`, `read_only · earned`,
retry 1×) on every board that shows the step.

How the boards were changed: each board is produced by a small Python generator kept in the M11
scratchpad (stage E). Before any change, every generator was run into a scratch folder and its output
compared byte for byte with the 92 committed boards: all 92 were identical. The corrections were then
made in copies of the generators, the boards regenerated into a scratch folder, rendered and checked,
and only the changed files copied into `design/ui-ux/v2/project/`. The board format (`<x-dc><helmet>`,
inline styles), sizes, page positions, `canvas.json` and `parts/*.json` are unchanged (the regenerated
`parts` files are byte-identical to the committed ones). 30 of 92 boards changed; none added or removed.

| ID | Board | Applied |
|---|---|---|
| WB-1 | Workflow builder | Edge-condition picker with the six conditions (second canvas toolbar row), edge legend, new nodes "Report test failure" (Hub step, `read_only`) on `on_failure` and `on_timeout` from "Run the test suite", and "Keep branch, notify owner" (Hub step) on `on_approval_denied` from "Approve merge". Non-default edges are dashed and carry a text label |
| WB-2 | Workflow builder | Option B: "Run the test suite · command · `read_only · earned` · retry 1×", note "`cargo test --workspace` on dev-laptop · earned: disposable worktree, network none, no credentials, sandbox verified" |
| WB-3 | Workflow builder | "Review the branch · Codex · effectful · no retry" with the note "read_only not earned: Codex read-only mode documented, not verified for 0.169.0" |
| WB-4 | Workflow builder | Legend line for `read_only` replaced; fourth line "Unknown commands, tests and builds: effectful unless earned" |
| WB-5 | Workflow builder | Inspector: "Declared class" buttons, "Effective on build-01: effectful · prompt submission to an agent (read from the machine)", "Isolation on build-01" group R1 to R5 with "sandbox verified on this machine: no" |
| WB-6 | Workflow builder | Start node "inputs: issue (integer), repo (repository), ref → pinned to one commit SHA when the run starts"; inspector "Inputs and outputs" with types, outputs `result_commit_sha: commit SHA`, `diff_summary: untrusted text ≤ 4 KB` |
| WB-7 | Workflow builder | "at the pinned SHA · one worktree per task" on Prepare worktree |
| WB-8 | Workflow builder | Gate action `git.merge` into main; line "binds at run time: repository, branch main, commit from Implement fix, task, machine, workflow version, actor". The approvers "Owner, Admin" moved into that line (they were drawn outside the node before, a rendering defect) |
| WB-9 | Workflow builder | "v3 published · sha256:…sample", "v4 draft", "Save draft", "Publish v4 (step-up)", "Start run (v3, pins one commit SHA)" |
| WB-10 | Workflow builder | Validation strip "Valid DAG · 9 of 50 tasks · fan-out 2 of 10 · contracts ok · edge conditions ok · 1 step cannot earn read_only on any machine". Deviation: the task count reads 9 (was 7) because the sample DAG now has 9 task nodes |
| WB-11 | Workflow builder | Palette adds "Command" and "Knowledge (Second Brain)"; node "Find past fixes · Knowledge" (starter's audience · Personal only · every hit has sources · max 20 hits) runs beside Prepare worktree and feeds Implement fix; `knowledge_context` is listed as a quoted-data input of Implement fix |
| WB-12 | Workflow builder | Machine rows show slots, worktrees, disk and "declaration covers this version" / "not covered: interactive only" |
| WR-1 | Workflow run | Header line 2 "optermix-core @ 3f9a1c2 (from main, pinned at start)"; "v3 sha256:…sample" |
| WR-2 | Workflow run | Option B texts (node note, canvas note, message at 14:15) |
| WR-3 | Workflow run | Edge labels; failure, timeout and approval-denied edges drawn as pending (dashed grey) with a note |
| WR-4 | Workflow run | "effectful" on Review the branch |
| WR-5 | Workflow run | Child node: "Works in its parent's worktree: not isolated (observed child)" |
| WR-6 | Workflow run | 13:52 message: Prepare worktree created Implement fix's own worktree at 3f9a1c2; no path is passed |
| WR-7 | Workflow run | 14:06 message: `result_commit_sha` 9c1e5a0 and `diff_summary`; branch shown for reference; Review's own worktree; bundle for dev-laptop |
| WR-8 | Workflow run | Tab "Artifacts 2" and an "Artifacts · by digest" list (test report sha256:6b2e…a410, build log sha256:c81d…07f9) |
| WR-9 | Workflow run | Visible note "Cancel run stops its tasks; it fires no on_cancel edge" plus a tooltip on the button |
| WP-1 | Windows panel (and every desktop sidebar strip) | Strip shows "optermix-web · release · 7d41c0a" and only one button, "Open to decide". The same strip is drawn on the Windows, Linux and macOS workspace boards, so it was changed there too (G5: no Approve without the binding) |
| WP-2 | Windows panel | Binding line as specified; "This exact request only · replaced if anything changes · expires 9:56 · revocable until used" (the card's expiry time changed from 9:41 to 9:56 to match) |
| WP-3 | Windows panel | "Expired = denied (on_approval_denied). Starting it again makes a new attempt with a new approval request." |
| WP-4 | Windows panel | "After Approve: Approved · use by 9:51 · Revoke" inside the request card |
| EW-1 to EW-10 | Flow · Workflow, phone to watch | All ten applied. To fit the text: lanes 6 px taller, the watch card two columns wide, the decision line routed along the right margin, "Machine selection" moved to the win-02 lane, new "Branches" card in the build-01 lane |
| AI-1 to AI-5 | Approval inbox, Tablet approval inbox | Binding block of eight rows shown before Approve; "action digest"; new texts; decided rows "invalidated", "revoked", "expired = denied → on_approval_denied"; approved state "Approved · use by 14:51 · Revoke" |
| Wear | Wear OS · Approval | "website · a41f9c0 · docs-sync v1" and "actor: Administrator of run #40" in the command box; second state "Other state: Request replaced · new commit, decide again"; "Options listed by the request (glance_ok)" kept |
| Mac | macOS · Menu-bar approvals | Binding added ("optermix-web · release · 7d41c0a · release-check v2 · for Owner (you)"), "This exact request only · replaced if anything changes · expires 9:41 · revocable until used", expired row "not approved = denied" |
| TD-1 to TD-4 | Task detail | Source field, "Class: declared → effective" (effectful → effectful), own worktree line, artifact digests, "End reason · edges" field ("not final yet; when final: end reason, then edges") |
| Android | Android · Task detail (and Agents list) | Option B text "exit 101 · retry 2 of 2 (read_only, earned on dev-laptop)"; "result commit 9c1e5a0 and diff summary passed as typed outputs · 1 line redacted"; pinned SHA; Agents list row "Command · read_only (earned)" instead of OpenCode |
| Tablet DAG | Tablet · Workflow run graph | Full edge legend with the six labels; option B in node, panel and attempts; "Implement fix (output result commit 9c1e5a0, received as a verified bundle)"; run header shows the pinned SHA; gate `git.merge` |
| TQ-1, TQ-2 | Task queue | "read_only (earned)"; per machine "worktrees · disk · heavy" and "max_tasks 1 (set by machine policy)" |
| TF-1 to TF-3 | Failures and retries | Option B row; "approval expired 09:15 (= denied)" and "on_approval_denied edge taken"; "read_only only when the machine verified the isolation" |
| HT-1 to HT-6 | History and templates | dep-audit `effectful` (fetches advisories over the network); templates "vN published · sha256:…" and "v4 draft"; tab and list "Agent templates"; Source and Trigger columns ("schedule weekly-nas-check"); "Schedules 3" tab with a schedules table (cron, UTC, overlap skip, missed runs, authority person, next fire, one row "suspended · authority person lost the grant on nas-01"); per row "View replay · Run again" and, for the selected run, "View replay (read-only)" and "Run again (new run, new approvals)"; footer sentence added |
| US-1 to US-3 | Usage (web), Wear usage | Header sentence; "Reset: not reported by this provider" on every provider card; Gemini line; Wear "no reset time reported" |
| PR-1, PR-2 | Provider registry | Matrix row "Reset counter" (— for all); machines card "sandbox for read_only: verified (sample) / not verified" with last checked; per machine "covered / not covered" chips with a footnote |
| AD-1 | Agent dashboard | Machine rows add worktrees, disk, `heavy` and "set by machine" |
| extra | Agent dashboard, Tablet workspace | Same option B wording where those boards showed the test step as an OpenCode agent; Tablet workspace queue `git.merge` |

### Section 4 checklist of BOARD-CORRECTIONS.md

| # | Check | Result | How checked |
|---|---|---|---|
| 1 | No `read_only` on a test, build, audit or agent step without the G1 details | PASS | text scan of all 92 boards (every `read_only` occurrence listed with context, `textcheck.py`); test step shows "earned" everywhere; the agent steps show `effectful`; dep-audit is `effectful`. Hub steps (Find past fixes, Report test failure, Keep branch) keep `read_only` (ORCH 20.2 rule 8, and WB-1 asks for it) |
| 2 | Every approval surface shows repository, branch, commit, machine, workflow version, actor before Approve and says it is replaced if anything changes | PASS | inbox, tablet inbox, Windows panel, macOS menu bar, Wear approval, flow board (watch face + caption). The desktop sidebar strips have no Approve any more (only "Open to decide") |
| 3 | Builder and Tablet DAG legends list all six conditions with text labels; builder DAG has `on_failure`, `on_timeout`, `on_approval_denied` edges | PASS | render + text scan |
| 4 | Runs show a pinned commit SHA; no output passes a branch name or worktree path | PASS | run, tablet DAG, Android, history (Source column); text scan for "outputs branch", "worktree passed", "passed as quoted data:" finds nothing |
| 5 | History offers view-only replay and run again; nothing offers retry or resume from history | PASS | text scan for "Retry from", "Resume", "Send again", "re-run" finds only the capability-matrix row "Resume and recovery" and "never re-run" on the loading-states board |
| 6 | Usage surfaces show "Reset: not reported by this provider" | PASS | web usage (all 7 cards), Wear usage |
| 7 | Same option on Builder, Run, Tablet DAG, Task queue, Failures, Android | PASS (option B) | text scan "OpenCode" near "test" finds nothing after the change |
| 8 | Sample person names | PARTLY DONE | sample first names replaced by role labels ("an Administrator", "Administrator") on Approval inbox, Tablet inbox, History, Tablet workspace. Invented sample first names remain on about 20 boards this task did not otherwise touch (admin, web activity, file manager, command history, tenancy, Denied viewer, Android activity, Windows org switcher). NOT CONFIRMED whether the "no personal names" rule applies to invented sample data on boards; owner decision |

## 3. Render check of all boards (task 3)

Command (2026-12-10T22:46:45Z, exit 0): `scripts/heavy.sh … node check.mjs design/ui-ux/v2/project <scratch>/check-final`.
For each of the 92 boards at its canvas size: content larger than the board, clipping boxes whose
content is larger than the box, text hidden by a clipping parent, elements painted outside the board,
text cut with an ellipsis, and the round checks of WEAR-SAFE-AREA.md for round boards. The FigCraft
build's own extract also reports content height = frame height for all 92 boards (no overflow).

| Platform | Size | Boards | Result |
|---|---|---|---|
| Web (orchestrator, web app, admin, states, flows) | 1440×900 or 1440×760 | 58 | all changed boards clean; findings below are pre-existing |
| Windows, Linux, macOS desktop | 1440×900 | 14 | clean except the pre-existing ellipsis in the sidebar agent list ("Claude Code · dev-lap…", visible ellipsis, intended) |
| Android, iOS phone | 390×844 | 11 | clean; Android activity: a screen-reader-only label (false positive) |
| Tablet | 1180×820 | 4 | clean |
| Wear OS round | 384×384 | 5 | clean, inside the safe circle |

Pre-existing findings (all present before this task; recorded, not fixed: none hides content a
reader needs):

| Board | Finding | Judgement |
|---|---|---|
| Ecosystem · Map v2 (6), Pairing vs enrollment (3), Organizations and clients (1), States · Loading (1) | card content 3 to 17 px taller than its fixed-height card | only bottom padding is clipped; no text is hidden (the hidden-text check finds none) |
| Web · Terminal replay | the rotated "Viewed by Owner (you)" watermark is cut 3 px at the player edge | intended watermark |
| Web · Infrastructure health | table 3 px wider than its card: the header "Collect." loses its full stop | cosmetic |
| Web · Import SSH key | "deploy@build-03.example" cut in a fixed-width field | reads as a field value that scrolls |
| Admin boards (8), macOS onboarding, Android activity | labels at x = −9999 px | screen-reader-only labels, not visible: false positives |
| Provider registry | "opencode --prompt <task>" truncated in the command column | pre-existing (also before this task) |

## 4. FigCraft rebuild

Command: `scripts/heavy.sh 6000 bash <scratch>/all.sh`, which runs `bash design/figcraft-uiux-v2/build.sh`
(start 2026-12-10T22:45:06Z, real time 1 min 39 s, exit 0). `build.sh` itself is unchanged.

| Step | Result |
|---|---|
| `extract.mjs` (headless Chromium) | 92 of 92 boards, 0 overflow |
| `emit.py` | `{"steps": 19346, "frames": 5705, "texts": 8583, "svgs": 1581, "links": 0, "notes": 29, "components": 61, "instances": 172}` |
| `figcraft-cli run full.json --out ../OpTermix-Master-v2.figcraft` | "wrote ../OpTermix-Master-v2.figcraft", 1,501,251 bytes, sha256 `1dfa57b9…266a5` |
| Export of the 12 pages to PNG, `score.py` | 92 of 92 exported; mean 1.73 % |

Changes to the build scripts (both in `design/figcraft-uiux-v2/`):

- `emit.py`: (a) **components**: a frame subtree that the browser drew identically (same boxes,
  paints, text and relative positions, at least 4 layers, no link to another board inside) in two or
  more places becomes a main component where it first appears (`component.create`) and every later
  copy an instance (`instance.create`); a dry run in emission order keeps only subtrees that are really
  placed twice. `--no-components` turns this off. (b) **round boards**: a board whose root has a 50 %
  radius keeps the radius, fill and border on its frame, so nothing is painted in the corners.
- `score.py`: the FigCraft export is composited on white before the comparison, because the browser
  render has the page's white background where a board paints nothing (the corners of a round board);
  before, the transparent corners counted as differences.

Compared with the previous file (`figcraft-cli diff <previous> <new>`, exit 1 as expected): layers
23,857 → 24,385; COMPONENT 0 → 105 and INSTANCE 0 → 209 (these counts include the copies of nested
mains and instances inside instances; `component.list` shows 61 mains with instances, 172 placed
instances); TEXT 9,740 → 10,111 (new board text plus text shown inside instances).

## 5. figcraft-cli validation

Script `val/validate.sh` (scratchpad), run 2026-12-10T22:48:17Z inside the same heavy job, every
command exit 0 unless stated.

| Check | Command | Result |
|---|---|---|
| Info | `figcraft-cli info design/OpTermix-Master-v2.figcraft` | "24385 nodes, 0 styles, 0 variables, 0 images"; 12 pages: Ecosystem v2 (8 top-level), States & design system (8), Orchestrator (web) (15), Web app v2 (17), Administration v2 (20), Windows app v2 (12), Linux app v2 (8), macOS app v2 (8), Android v2 (9), iOS v2 (5), Tablet v2 (5), Wear OS v2 (6) |
| Round trip (native JSON) | `convert F rt.json`; `convert rt.json rt.figcraft`; `diff F rt.figcraft` | "same counts: 24385 layers, 0 styles, 0 variables, 0 images", diff exit 0 |
| Round trip (strict) | `convert --strict F rt-strict.figcraft`; `diff` | same counts, exit 0 |
| Export | `export F --page "Wear OS v2" --format png` and `--format svg` | 6 files each (5 boards + 1 note) |
| `.fig` export and back (experimental format) | `export F --out rt.fig --format fig`; `convert rt.fig rt-from-fig.figcraft`; `diff` | same counts, exit 0. Only counts were compared for this path |
| Frame hierarchy | parse of `rt.json` | 12 pages; each page's top-level layers are its board frames (92 in all, type FRAME, named by board title) and note frames (29); each board frame holds 3 to 61 direct children (sections, panels, cards, text) |
| Text | parse of `rt.json` | 8,612 TEXT layers, all with `characters` and a font style; no vector stands in for text. Editability shown in the GUI test (section 7) |
| Components | `figcraft-cli run comp.json --in F` (`component.list`, nothing saved) | 105 entries: 61 main components with 1 to 12 instances each (209 instance layers, 172 placed directly); the other 44 entries are the copies of nested mains inside instances. Examples: "Header · OpTermix Web P Personal ▾ Ho" (the orchestrator web header, 11 instances), "Button · Switch organization" (12) |
| Styles, variables | same run (`style.list`, `variable.list`) | 0 styles, 0 variable collections |
| Page navigation | `page.list`; flows in `rt.json` | 12 pages with the names of `canvas.json`; 12 flows, one per page, starting at its first board; 0 interactions |

Render differences (`score.py`: share of pixels whose difference is over 40 of 255):

| | Before (previous build) | After |
|---|---|---|
| Mean, median | 2.83 %, 1.65 % | 1.73 %, 1.61 % |
| Wear OS boards | 22.58 % to 23.67 % (painted corners) | 0.86 % to 3.03 % |
| Boards above 2.83 % | 10 | 8: iOS terminal 4.09, Linux agent status 3.52, Android task detail 3.49, Admin Second Brain 3.23, Task detail 3.03, Wear approval 3.03, Tablet approval inbox 2.93, Tablet workspace 2.92 |

The eight remaining boards were inspected as browser render / FigCraft export / difference
triplets: every difference is glyph edges of small and monospaced text (anti-aliasing and baselines
up to 1 to 2 px apart between Chromium and FigCraft's text engine) and the 1 px edge of round shapes;
no missing layer, wrong colour or wrong position. The cause is the two text rasterizers, not
`extract.mjs` or `emit.py`, so they were not changed further. Example:
![iOS terminal: browser, FigCraft, difference](score-diff-ios-terminal.png)

## 6. Components, connections and the "component editability" requirement

- **Components**: before this task the file had 0 components: every board was flat frames. Now
  repeated identical parts are main components with instances (61 mains, 172 instances): the web
  header, buttons, navigation groups, sidebars and panels that recur across boards and pages. Editing
  a main in FigCraft changes all its instances; instance text can be overridden per instance. This
  meets component editability for repeated parts. Gaps: components are detected from identical
  renders, so near-identical parts (for example a sidebar whose active item differs) stay separate
  frames; there are no variants, no component properties, no styles and no variables (colours and
  type sizes are literal values on each layer).
- **Diagram connections**: the flow and DAG boards draw their lines as vectors, one-sided borders
  (rules) and imported SVG. `board.connector` exists in FigCraft 0.20.0 but only in board documents:
  on this design file it is refused ("this is for boards: make one with File ▸ New board", probe run
  in the scratchpad). The connection lines therefore do not follow their nodes when a node is moved.
  Recorded as a gap; converting the flow pages to a board document is a separate decision.
- **Prototype links**: board-to-board links on the boards are `href="#"` placeholders, so the build
  makes 0 interactions; each page has one flow for presenting its boards in order.

## 7. Native GUI test (task 5)

**Status: RUN, PASS.** The FigCraft desktop app has no `--help`, but accepts
`figcraft [--control PORT] [--automation-read-root DIR]… [--automation-write-root DIR]… FILE`, and
`figcraft-cli mcp --attach PORT` drives the running app (tools `inspect_ui`, `inspect_document`,
`type_text`, `key`, `select`, `save_file`, …).

Isolation from the owner's desktop session:
- `xvfb-run -a -s "-screen 0 1600x1000x24 -nolisten tcp"` (it picked display `:99`); `WAYLAND_DISPLAY`
  and `DBUS_SESSION_BUS_ADDRESS` unset, so no window could reach the owner's session;
- `HOME` and the XDG folders pointed into the scratchpad, so the owner's FigCraft preferences, recent
  files and saved session were not read or written;
- software rendering only (`LIBGL_ALWAYS_SOFTWARE=1`, Vulkan ICD forced to lavapipe): the app log
  reports "Software rasterizer detected … llvmpipe";
- the app opened a **copy** (`gui/ro/gui-copy.figcraft`, copied from the rebuilt file); the repository
  file was never opened by the app; the control port listened on 127.0.0.1 only.

Steps (script `gui/gui-test.sh` and `gui/gui_driver.py` in the scratchpad; run 2026-12-10T22:48:29Z
to 22:48:47Z, driver exit 0):

| Step | Result |
|---|---|
| Start the app on the copy | "FigCraft control server listening on 127.0.0.1:47861"; window title "gui-copy – FigCraft" |
| `inspect_ui`, `page.list` | 12 pages with the expected names and top-level counts (8, 8, 15, 17, 20, 12, 8, 8, 9, 5, 5, 6) |
| Go to "Wear OS v2", `node.find` | board "Wear OS · Approval" (FRAME, 384×384, `cornerRadius 192`, `clip`, 14 children) and its text "Push docs branch" (Inter Bold 17) |
| Edit text in the GUI (`type_text`: starts editing the layer, types, stops editing) | characters "Push docs branch" → "Push docs branch (GUI edit)" |
| Move the frame in the GUI (select it, Shift+ArrowRight five times) | x 464 → 514 |
| Save to another copy (`save_file`) | `gui/rw/gui-edited.figcraft`, 1,501,251 bytes |
| `figcraft-cli diff gui-copy.figcraft gui-edited.figcraft` | "same counts: 24385 layers, 0 styles, 0 variables, 0 images", exit 0 (nothing added or lost) |
| Content comparison (both converted to JSON, compared field by field, `gui/jsondiff.py`) | exactly 5 differences: the document name (follows the file name), `nodes.24945.transform[4]` 464 → 514 (the frame's x), and on text layer 24957 `characters` and its auto `name` "Push docs branch" → "Push docs branch (GUI edit)" and its auto width 149 → 232 |

Screenshots of the virtual display (`import -window root`):
![FigCraft opened the copy on the Wear OS page](gui-01-opened-xvfb.png)
![After the text edit and the move: the frame is selected at X 514](gui-03-after-edit-xvfb.png)

Not covered by this test: pointer-drag moves, editing inside an instance, editing a main component and
seeing its instances update in the window, and the app on Windows or macOS.

## 8. Boards PDF

`python3 <scratch>/pdf/boards_html.py <repo> boards.html` (images from the build's fresh
`ex/*.browser.png`) and `node <scratch>/pdf/topdf.mjs boards.html design/ui-ux/v2/UI-UX-v2-boards.pdf landscape`
(2026-12-10T22:48:24Z, exit 0). `pdfinfo`: 93 pages, 15,049,166 bytes. `pdftotext` finds the index text
("OpTermix UI/UX v2: 92 boards", page and board titles). Format unchanged (A4 landscape, index page,
one board per page with title, page, size and file name).

## 9. Files changed or written by this task

| File | Change |
|---|---|
| `design/ui-ux/v2/project/` 30 boards | regenerated with the corrections (list in section 2); `canvas.json` and `parts/*.json` unchanged |
| `design/figcraft-uiux-v2/emit.py` | components and round boards |
| `design/figcraft-uiux-v2/score.py` | compare on white |
| `design/figcraft-uiux-v2/score.json` | rebuilt (tracked) |
| `design/OpTermix-Master-v2.figcraft` | rebuilt |
| `design/ui-ux/v2/UI-UX-v2-boards.pdf` | rebuilt |
| `design/ui-ux/v2/README.md` | M11 final section |
| `docs/milestones/M11/evidence/final-figcraft/` | this file, WEAR-SAFE-AREA.md, 6 PNG screenshots |

The modified board generators, the check scripts and all raw outputs stay in the M11 scratchpad
(`final/figcraft/`); they are not part of the repository.

## 10. Not confirmed

- Whether the Wear OS boards are meant at 1 px = 1 dp or as a 192 dp watch at 2× (WEAR-SAFE-AREA.md section 4).
- Whether the "no personal names" rule applies to invented sample names on boards (about 20 untouched boards still show invented first names).
- The GUI on Windows and macOS; GPU rendering (the test used a software renderer); pointer-drag editing.
- The `.fig` round trip beyond layer counts.
- The sample state "sandbox verified (sample)" on dev-laptop is sample data only: ORCHESTRATOR-DESIGN.md 20.2 says no sandbox capability is verified on any machine today.
