# OpTermix UI/UX v2 (Milestone 11, stage E)

**Design only.** Every board shows sample data; nothing on them is built. They follow the v1
canvas's visual language ([../../uiux-v1/](../../uiux-v1/)) and the designs in `design/` (each
board's source documents are listed in the canvas notes and in the stage reports in
[../../../docs/milestones/M11/BUILD-ACTIVITY-LOG.md](../../../docs/milestones/M11/BUILD-ACTIVITY-LOG.md)),
under the owner's decisions OD-1 to OD-12 ([../../ARCHITECTURE-DECISIONS.md](../../ARCHITECTURE-DECISIONS.md)).

| What | Where |
|---|---|
| Boards (static HTML, same format as v1) | `project/*.dc.html` (92 boards) |
| Canvas: pages, positions, notes | `project/canvas.json` (12 pages, 29 notes) |
| Canvas parts as each design group wrote them | `parts/*.json` |
| Editable FigCraft file | [../../OpTermix-Master-v2.figcraft](../../OpTermix-Master-v2.figcraft) |
| FigCraft build (copy of the v1 pipeline, pointed here) | [../../figcraft-uiux-v2/](../../figcraft-uiux-v2/) |
| All boards as one searchable PDF | `UI-UX-v2-boards.pdf` (93 pages, one board per page; rebuilt 2026-12-11) |

## Rebuild

From the repository root (one heavy job at a time on the homelab):

```
HEAVY_WAIT_LOCK=14400 scripts/heavy.sh 4000 bash design/figcraft-uiux-v2/build.sh
```

It renders every board in headless Chromium, emits FigCraft commands, runs them with
`figcraft-cli run` into `design/OpTermix-Master-v2.figcraft`, exports every page to PNG and
compares each export with the browser render (`score.json`).

## Validation (2026-12-11)

| Check | Result |
|---|---|
| Canvas merge: every board file exists, every page exists, no two boards overlap on a page, each board once in `order` | PASS: 12 pages, 92 boards, 29 notes |
| FigCraft build (FigCraft 0.20.0, `figcraft-cli run`) | PASS: 22,654 steps; 92 board frames and 29 note frames on 12 pages; 23,857 layers |
| Reopen: `figcraft-cli convert` to JSON and back, `figcraft-cli diff` | PASS: "same counts: 23857 layers, 0 styles, 0 variables, 0 images" |
| Export every page and compare with the browser render (`score.py`, share of pixels off by more than 40) | 92 of 92 exported; mean 2.83 %, median 1.65 %; the five Wear OS boards differ by about 23 % only because the FigCraft frames are square and the browser render is round (the corners); v1 scored a mean of 1.51 % |
| Searchable PDF | PASS: `pdftotext` finds board titles |

Not validated: opening the file in the FigCraft desktop window (the command-line tool reopened it).

## M11 final corrections and validation (2026-12-11)

Full record: [../../../docs/milestones/M11/evidence/final-figcraft/FIGCRAFT-VALIDATION.md](../../../docs/milestones/M11/evidence/final-figcraft/FIGCRAFT-VALIDATION.md)
and [WEAR-SAFE-AREA.md](../../../docs/milestones/M11/evidence/final-figcraft/WEAR-SAFE-AREA.md).
Still 92 boards on 12 pages with 29 notes; `canvas.json` and `parts/` unchanged.

What changed on the boards (30 of 92 regenerated, same format and visual language):

- **Orchestrator corrections** of [../../orchestration/BOARD-CORRECTIONS.md](../../orchestration/BOARD-CORRECTIONS.md)
  (from ORCHESTRATOR-DESIGN.md section 20) on the workflow builder and run, task queue, task detail,
  approval inbox, failures, usage, providers, history and templates, agent dashboard, the Windows
  orchestrator panel, the macOS menu bar, the phone-to-watch flow, tablet run graph and inbox, Android
  task detail and the Wear OS approval and usage boards: six labelled edge conditions with failure,
  timeout and approval-denied branches; `read_only` only when earned ("Run the test suite" is a
  `command` step, option B, on every board); runs pinned to a commit SHA; typed outputs (commit SHAs,
  artifact digests); approvals that show the whole binding before Approve and are replaced when it
  changes, expire as a deny, and are revocable; view-only replay and "run again"; schedules; agent
  templates; reset counters "not reported"; machine limits with worktrees, disk and `heavy`.
- The "Needs you" strip in the Windows, Linux and macOS sidebars keeps only "Open to decide" (no
  Approve without the binding).
- **Wear OS**: everything inside the round safe circle (0.9 R); touch targets at least 48; footer
  moved up.
- Sample person names replaced by role labels on the boards changed here; other boards still carry
  invented sample names (owner decision).

FigCraft file and build: `emit.py` now turns parts drawn identically in several places into **61 main
components with 172 instances** (the file had none) and keeps round Wear boards round; `score.py`
compares on white. Rebuild 2026-12-10T22:45Z: 92 of 92 boards, 24,385 layers, render difference mean
**1.73 %** (was 2.83 %), Wear boards 0.9 % to 3.0 % (were about 23 %).

| Check (2026-12-11) | Result |
|---|---|
| `figcraft-cli info` | 12 pages, 92 board frames, 29 notes, 24,385 layers, 0 styles, 0 variables |
| Round trips `.figcraft → .json → .figcraft`, `--strict`, `.fig` and back, `diff` | same counts in all three |
| Text | 8,612 text layers with their characters; no outlined text |
| Components | 61 mains, 172 instances; no variants, styles or variables (gap) |
| Diagram lines | vectors and imported SVG, not connector objects (FigCraft connectors exist only in board documents) |
| Native GUI test on a virtual display (Xvfb, copy of the file, scratch HOME, software rendering) | PASS: 12 pages loaded, one text edited and one frame moved in the app, saved to another copy; `diff` and a field-by-field comparison show exactly those changes |
| Layout check of all 92 boards in Chromium | changed boards clean; minor pre-existing findings recorded |
| `UI-UX-v2-boards.pdf` | rebuilt: 93 pages |

The line above ("Not validated: opening the file in the FigCraft desktop window") is superseded by the
GUI test. Not confirmed: the Wear OS unit (1 px = 1 dp is assumed; a 192 dp watch at 2× would fail
targets and text sizes), the GUI on Windows and macOS.

## What is not drawn

Collected from the design groups' reports: Spaces on phone and tablet; loading and empty states on
most admin, phone and tablet screens (the shared state boards cover them); a phone workflow
builder, provider registry and prompt history (web only); phone and tablet administration;
dialogs for emergency access requests and service identities (grants: M14, vault recovery kit: M15, below); the
Mode B allow-list editor; Windows and macOS headless agent screens; iOS add-machine and task
detail; a tablet held upright. The macOS, iOS and Wear OS boards are marked "design only": those
apps do not exist.

## Board inventory

| File | Title | Page | Size |
|---|---|---|---|
| `V2-Eco-Map.dc.html` | Ecosystem · Map v2 | Ecosystem v2 | 1440×900 |
| `V2-Eco-Pair-vs-Enroll.dc.html` | Flow · Pairing vs enrollment | Ecosystem v2 | 1440×900 |
| `V2-Eco-Add-Machine-Once.dc.html` | Flow · Add a machine once | Ecosystem v2 | 1440×760 |
| `V2-Eco-SSH-Onboarding.dc.html` | Flow · SSH onboarding and key import | Ecosystem v2 | 1440×900 |
| `V2-Eco-Workflow-Phone-Watch.dc.html` | Flow · Workflow, phone to watch | Ecosystem v2 | 1440×900 |
| `V2-Eco-Activity-To-Memory.dc.html` | Flow · Activity to memory | Ecosystem v2 | 1440×760 |
| `V2-Eco-Tenancy.dc.html` | Ecosystem · Organizations and clients | Ecosystem v2 | 1440×900 |
| `V2-State-Design-System.dc.html` | States · Design system v2 | States & design system | 1440×900 |
| `V2-State-Loading-Empty-Offline.dc.html` | States · Loading, empty, offline | States & design system | 1440×900 |
| `V2-State-Errors-Denied.dc.html` | States · Errors and permission denied | States & design system | 1440×900 |
| `V2-State-Recording.dc.html` | States · Recording and private session | States & design system | 1440×900 |
| `V2-State-Sync-Conflict.dc.html` | States · Sync conflict resolution | States & design system | 1440×900 |
| `V2-State-Expired-Revoked.dc.html` | States · Expired and revoked | States & design system | 1440×900 |
| `V2-State-Upgrade-Recovery.dc.html` | States · Upgrade, migration, recovery | States & design system | 1440×900 |
| `V2-Orch-Agent-Dashboard.dc.html` | Web · Agent dashboard | Orchestrator (web) | 1440×900 |
| `V2-Orch-Providers.dc.html` | Web · Provider registry | Orchestrator (web) | 1440×900 |
| `V2-Orch-Workflow-Builder.dc.html` | Web · Workflow builder | Orchestrator (web) | 1440×900 |
| `V2-Orch-Workflow-Run.dc.html` | Web · Workflow run | Orchestrator (web) | 1440×900 |
| `V2-Orch-Task-Queue.dc.html` | Web · Task queue | Orchestrator (web) | 1440×900 |
| `V2-Orch-Task-Detail.dc.html` | Web · Task detail and timeline | Orchestrator (web) | 1440×900 |
| `V2-Orch-Approval-Inbox.dc.html` | Web · Approval inbox | Orchestrator (web) | 1440×900 |
| `V2-Orch-Failures.dc.html` | Web · Failure and retry | Orchestrator (web) | 1440×900 |
| `V2-Orch-Prompt-History.dc.html` | Web · Prompt history | Orchestrator (web) | 1440×900 |
| `V2-Orch-Usage.dc.html` | Web · Usage and rate limits | Orchestrator (web) | 1440×900 |
| `V2-Orch-History-Templates.dc.html` | Web · Workflow history and templates | Orchestrator (web) | 1440×900 |
| `V2-Orch-Empty-No-Providers.dc.html` | Web · Empty: no providers | Orchestrator (web) | 1440×900 |
| `V2-Orch-Denied-Viewer.dc.html` | Web · Denied: Viewer | Orchestrator (web) | 1440×900 |
| `V2-Web-Machine-Registry.dc.html` | Web · Machine registry | Web app v2 | 1440×900 |
| `V2-Web-Machine-Detail.dc.html` | Web · Machine detail | Web app v2 | 1440×900 |
| `V2-Web-Machine-Access.dc.html` | Web · Machine access | Web app v2 | 1440×900 |
| `V2-Web-Grant-Access.dc.html` | Web · Give access to a machine | Web app v2 | 1440×900 |
| `V2-Web-Access-Cases.dc.html` | Web · Access: special cases | Web app v2 | 1440×900 |
| `V2-Web-Add-Machine.dc.html` | Web · Add machine | Web app v2 | 1440×900 |
| `V2-Web-Enroll-Machine.dc.html` | Web · Enroll a machine | Web app v2 | 1440×900 |
| `V2-Web-SSH-Vault.dc.html` | Web · SSH vault | Web app v2 | 1440×900 |
| `V2-Web-Import-SSH-Key.dc.html` | Web · Import SSH key and config | Web app v2 | 1440×900 |
| `V2-Web-Activity-Timeline.dc.html` | Web · Activity timeline | Web app v2 | 1440×900 |
| `V2-Web-Command-History.dc.html` | Web · Command history | Web app v2 | 1440×900 |
| `V2-Web-Terminal-Replay.dc.html` | Web · Terminal replay | Web app v2 | 1440×900 |
| `V2-Web-NAS-Dashboard.dc.html` | Web · NAS dashboard | Web app v2 | 1440×900 |
| `V2-Web-File-Manager.dc.html` | Web · File manager | Web app v2 | 1440×900 |
| `V2-Web-Infra-Health.dc.html` | Web · Infrastructure health | Web app v2 | 1440×900 |
| `V2-Web-Infra-States.dc.html` | Web · States | Web app v2 | 1440×900 |
| `V2-Admin-First-Run.dc.html` | Admin · First-run setup | Administration v2 | 1440×900 |
| `V2-Admin-Connect-Hub.dc.html` | Admin · Connect an app to the Hub | Administration v2 | 1440×900 |
| `V2-Admin-Sign-In.dc.html` | Admin · Sign in: passkey, password + code | Administration v2 | 1440×900 |
| `V2-Admin-Organizations.dc.html` | Admin · Organizations and client groups | Administration v2 | 1440×900 |
| `V2-Admin-Org-Switcher.dc.html` | Admin · Organization switcher open | Administration v2 | 1440×900 |
| `V2-Admin-Users-Roles.dc.html` | Admin · Users and roles | Administration v2 | 1440×900 |
| `V2-Admin-User-Detail.dc.html` | Admin · User detail | Administration v2 | 1440×900 |
| `V2-Admin-Security.dc.html` | Admin · Security settings | Administration v2 | 1440×900 |
| `V2-Admin-Recording-Policy.dc.html` | Admin · Recording policies | Administration v2 | 1440×900 |
| `V2-Admin-Storage-Retention.dc.html` | Admin · Storage and retention | Administration v2 | 1440×900 |
| `V2-Admin-Backup.dc.html` | Admin · Security and backup | Administration v2 | 1440×900 |
| `V2-Admin-Memory.dc.html` | Admin · OpTermix Memory search | Administration v2 | 1440×900 |
| `V2-Admin-Knowledge.dc.html` | Admin · Knowledge and daily journals | Administration v2 | 1440×900 |
| `V2-Admin-Second-Brain.dc.html` | Admin · Second Brain connection | Administration v2 | 1440×900 |
| `V2-Admin-Updates.dc.html` | Admin · Updates: runtime and dependencies | Administration v2 | 1440×900 |
| `V2-Admin-About.dc.html` | Admin · About and licences | Administration v2 | 1440×900 |
| `V2-Admin-Audit.dc.html` | Admin · Audit log v2 | Administration v2 | 1440×900 |
| `V2-Admin-Denied-Auditor.dc.html` | Admin · Permission denied (Auditor) | Administration v2 | 1440×900 |
| `V2-Win-Workspace.dc.html` | Windows · Workspace v2 | Windows app v2 | 1440×900 |
| `V2-Win-Org-Switcher.dc.html` | Windows · Organization switcher | Windows app v2 | 1440×900 |
| `V2-Win-Orchestrator-Panel.dc.html` | Windows · Orchestrator panel | Windows app v2 | 1440×900 |
| `V2-Win-Add-Machine-Import-Key.dc.html` | Windows · Add machine, import key | Windows app v2 | 1440×900 |
| `V2-Win-Settings-Ecosystem.dc.html` | Windows · Settings, Ecosystem v2 | Windows app v2 | 1440×900 |
| `V2-Win-Settings-Updates.dc.html` | Windows · Settings, Updates | Windows app v2 | 1440×900 |
| `V2-Linux-Workspace.dc.html` | Linux · Workspace v2 | Linux app v2 | 1440×900 |
| `V2-Linux-Keyring.dc.html` | Linux · Device key in the keyring | Linux app v2 | 1440×900 |
| `V2-Linux-Agent-Status.dc.html` | Linux · optermix-agent status | Linux app v2 | 1440×900 |
| `V2-Linux-Hub-Offline.dc.html` | Linux · Hub offline, local mode | Linux app v2 | 1440×900 |
| `V2-Mac-Workspace.dc.html` | macOS · Workspace | macOS app v2 | 1440×900 |
| `V2-Mac-Onboarding.dc.html` | macOS · Onboarding with Hub | macOS app v2 | 1440×900 |
| `V2-Mac-Command-Palette.dc.html` | macOS · Command palette | macOS app v2 | 1440×900 |
| `V2-Mac-MenuBar-Approvals.dc.html` | macOS · Approvals in the menu bar | macOS app v2 | 1440×900 |
| `V2-Android-Machines.dc.html` | Android · Machines | Android v2 | 390×844 |
| `V2-Android-Machine-Detail.dc.html` | Android · Machine detail | Android v2 | 390×844 |
| `V2-Android-Add-Machine.dc.html` | Android · Add machine | Android v2 | 390×844 |
| `V2-Android-Agents.dc.html` | Android · Agents and approvals | Android v2 | 390×844 |
| `V2-Android-Task-Detail.dc.html` | Android · Task detail | Android v2 | 390×844 |
| `V2-Android-Activity.dc.html` | Android · Activity search | Android v2 | 390×844 |
| `V2-Android-Settings.dc.html` | Android · Settings | Android v2 | 390×844 |
| `V2-iOS-Machines.dc.html` | iOS · Machines | iOS v2 | 390×844 |
| `V2-iOS-Agents.dc.html` | iOS · Agents and approvals | iOS v2 | 390×844 |
| `V2-iOS-Terminal.dc.html` | iOS · Terminal (observing) | iOS v2 | 390×844 |
| `V2-iOS-Settings.dc.html` | iOS · Settings | iOS v2 | 390×844 |
| `V2-Tablet-Workspace.dc.html` | Tablet · Workspace | Tablet v2 | 1180×820 |
| `V2-Tablet-DAG-Run.dc.html` | Tablet · Workflow run graph | Tablet v2 | 1180×820 |
| `V2-Tablet-Approvals.dc.html` | Tablet · Approval inbox | Tablet v2 | 1180×820 |
| `V2-Tablet-NAS.dc.html` | Tablet · NAS dashboard | Tablet v2 | 1180×820 |
| `V2-Wear-Needs-You.dc.html` | Wear OS · Needs you | Wear OS v2 | 384×384 |
| `V2-Wear-Approval.dc.html` | Wear OS · Approval | Wear OS v2 | 384×384 |
| `V2-Wear-Agent-Tile.dc.html` | Wear OS · Agent status tile | Wear OS v2 | 384×384 |
| `V2-Wear-Usage.dc.html` | Wear OS · Usage counters | Wear OS v2 | 384×384 |
| `V2-Wear-Offline.dc.html` | Wear OS · Connection lost | Wear OS v2 | 384×384 |

## M14 additions (accepted by the owner, 2026-12-26)

Three boards for the grant dialogs (#117): the Access tab of a machine, giving access, and the special cases (another client, taking access
away, NAS management, nobody yet). `V2-Web-Add-Machine` now shows the SSH host key as Q14 asks: the `SHA256:` text first, with a grid of the same
text. The FigCraft file and the PDF are not built again yet.

## M15 additions (accepted by the owner, 2026-12-27)

`V2-Web-Vault-Recovery-Kit`, `V2-Web-Vault-Kit-Steps` and `V2-Web-Vault-Kit-Cases`: the recovery kit dialog (#124), with its loading, error and empty
states. Accepted with them: the vault takes no key until the saved kit was opened once, and a new kit comes with a new vault key, so older backups
still need the older kit. `V2-Android-Line-Unsure` and `V2-Android-Line-Again`: the app says when a line may not have run because the connection
broke right after it (#230); it never sends the line again by itself.
