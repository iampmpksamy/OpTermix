# Wear OS boards: round safe area check (M11 final)

**Date:** 2026-12-11 (UTC times below). **Scope:** the five round boards on the canvas page "Wear OS v2"
(`design/ui-ux/v2/project/V2-Wear-*.dc.html`, 384×384, design only, sample data).
**Result:** all five boards PASS the checks below after the fixes; before the fixes, all five had text
outside the safe circle and two had touch targets under 48.

## 1. Method

Each board was rendered in headless Chromium (Playwright 1.65.1, the repository's `web/` install) at
its canvas size, with the board's own `<helmet>`, through `scripts/heavy.sh`. A script (`check.mjs`,
kept in the M11 scratchpad under `final/figcraft/`) measured in the page:

| Check | Rule used |
|---|---|
| Inside the round screen | every text line (each client rectangle of each text node), every control and every box with a fill or border: its farthest painted point from the centre (192, 192) must be within R = 192. Rounded corners are taken into account (corner circle centre distance + radius) |
| Safe area | the same farthest point within **0.9 R = 172.8 px** (the usual 10 % inset for round displays) |
| Nothing painted in the corners | the board root is `border-radius: 50%; overflow: hidden`, so anything outside R is not drawn; any element whose box reaches outside R is listed |
| Touch targets | `button`, `a`, `[role=button]`, `input`: width and height ≥ 48 (see section 4 for the unit) |
| Text not cut | clipping boxes whose content is larger than the box, text hidden by a clipping parent, text cut with an ellipsis |
| Scrolling content reachable | content taller than the screen (root `scrollHeight` > 384) |

Exempt by design: the time-left ring on the bezel of "Approval" (an SVG arc at r = 186, a progress
indicator meant to sit on the edge, not interactive and not text).

Commands (from the repository root):

```
scripts/heavy.sh 600 node <scratch>/check.mjs <scratch>/origwear <scratch>/check-orig-wear V2-Wear-*.dc.html   # before: files from git HEAD
scripts/heavy.sh 600 node <scratch>/check.mjs design/ui-ux/v2/project <scratch>/check-final                       # after: all 92 boards
```

Run 2026-12-10T22:46:45Z (inside the combined job that started 22:45:06Z), exit 0.

## 2. Results per board

Distances are the farthest painted point from the centre, in board pixels (R = 192, safe = 172.8).

| Board | Before (git HEAD) | Fix | After |
|---|---|---|---|
| Needs you | footer "v2 design · sample data" at 178.1 (outside safe); "Open" button 90×40 (under 48) | footer raised 12 px (`bottom: 34px`); "Open" 48 high | worst 169.8 (card corner); 0 outside safe; Open 94×48; no clipping |
| Approval | footer 178.1, command box 175.2, top line "git.push · dev-laptop" 174.9 (all outside safe); Deny and Approve 58×58 | footer raised; content re-spaced; binding line and second state added (BOARD-CORRECTIONS 2.5): "website · a41f9c0 · docs-sync v1", "actor: Administrator of run #40", "Other state: Request replaced · new commit, decide again" | worst 167.9; 0 outside safe; Deny, Approve 58×58; no clipping |
| Agent status tile | footer 178.1; top cells at 172.9 (on the edge) | footer raised; cells 116×66 (were 122×70), grid 10 px lower | worst 166.7; 0 outside safe; no controls (the whole tile opens the phone app) |
| Usage counters | "18.2k tokens" 187.1 and "Gemini CLI" 186.6 (5 px from the screen edge), header 178.1, footer 178.1, row line 178.3 | list narrowed to 232 px (the chord of the safe circle at its first row), rows 36 high; "no reset time reported" added (US-3) | worst 169.5; 0 outside safe; no clipping |
| Connection lost | footer 178.1; "Retry" 109×42 (under 48) | footer raised; Retry 48 high | worst 166.7; 0 outside safe; Retry 113×48 |

On every board, before and after: nothing reaches outside R (0 elements), no content taller than the
screen, no clipped or ellipsis-cut text. Smallest text: 10 px (the "design only" footer), 10.5 px for
secondary lines.

Picture (top row before, bottom row after; magenta circle = 0.9 R safe circle):
![Wear OS boards before and after](wear-safe-area-before-after.png)

## 3. Scrolling

All five screens fit one round screen without scrolling, so no `ScalingLazyColumn` or curved list is
drawn. The usage list shows four providers; with more providers the app would need a scrolling list
(`ScalingLazyColumn` with a position indicator): that is a design note for the Wear OS milestone, not
drawn on these boards.

## 4. Unit and device size (not confirmed)

The boards do not state a density. The phone (390×844) and tablet (1180×820) boards are drawn in
logical units (dp/pt), and the Wear boards use text sizes of the same scale (10 to 20 px), so this
check reads **1 board px = 1 dp**: touch targets of 48 px = 48 dp pass.

NOT CONFIRMED: real round Wear OS screens are about 192 to 227 dp across; 384 px is exactly a
192 dp small round screen at 2× (for example 384×384 px panels at density 2.0). If the boards are read
as such a device at 2×, the 58 px and 48 px buttons are 29 dp and 24 dp and the 10 to 12 px text is 5
to 6 sp: both would fail, and each screen holds two to four times what a real watch shows at
readable sizes. Redrawing the Wear boards at true watch density (fewer items per screen, scrolling
lists) is an owner decision for the Wear OS milestone; it was not done here.

## 5. In FigCraft

The FigCraft frames of these boards were square with a dark fill before (the round mask was lost in
`emit.py`), so the corners of the square canvas were painted (score about 23 % off). `emit.py` now
keeps the 50 % corner radius, fill and border on the board frame: in the file each Wear board frame
has `cornerRadius 192`, `clip`, fill `#0F1012`, stroke `#24262B` inside (read back through the GUI test,
see FIGCRAFT-VALIDATION.md), and the corners are empty. Score after: 0.86 % to 3.03 % (text
anti-aliasing only).
