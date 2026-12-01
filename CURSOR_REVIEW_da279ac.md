# CURSOR REVIEW da279ac

Independent re-review of `da279ac` against `d28ec69`. This reviewer did not write the code. No product code was edited. The pack was not run. `tests/settings2_qmreach_test.js` was read and not used as proof. Reachability was replayed from the list gate in `horizon_block.as`: the real Quick Menu row heights, `hzSetFollow`'s scroll ceiling, and the draw rule that skips a row unless it fits.

## Verdict

**FAIL**

Must-fix: one. P1: none.

## MUST-FIX

1. Slots 13-24 are still not drawn at heights inside 560-726. The old cell is fixed: at height 560 and 4 per row the tile drops to 84, the row is 356, and `154 + 356 - 4` meets the draw bottom of 506, so the row is shown. The scroll ceiling and the draw well are still 8 px apart. `hzSetFollow` uses `H - 200`. The draw stops at `H - 54` and starts at y 154, so it has `H - 208` plus a 4 px slop. A 48 px row can remain above the grid at the maximum scroll while the grid is a few pixels too tall to draw, and the new exception (`kg` and first visible row) does not run.

   Installed Quick Menu, no lock note, no clash warning, 6 per row (112 px tiles, row 320). The scroll ceiling keeps the 48 px Slot Scale row on screen with the grid when their sum fits `H - 200`. The draw then starts the grid at y 202. At height 568 that is `202 + 320 - 4 = 518`, and the draw bottom is 514, so the loop breaks and the tiles are never created. The same 4 px window repeats as the window grows and another row fits above the grid: heights 568-571, 616-619, and 700-703. Eight per row matches those heights. Four per row (84 px until the tall row fits) misses 604-607 and 688-691. A wheel notch at that ceiling does not open the in-row scroll, because `hz51QmOver` is 0 whenever the grid would fit if it were the first row. `hzSetScrollBy` cannot move past the ceiling.

   The new test does not catch this. It rebuilds the math in the test file. Its parked check is true when `rowHeight - 4` fits the full well, which these rows do. It never draws from the scroll ceiling with the 48 px row still above the grid. `fnText` reads `hzSetWheel` only to look for a string.

## P1

None.

## P2

1. Eight per row still raises the tile to 72 px when the natural width is smaller. The last tile of each line is fully inside the list column only from width 1120 up. At 1000 it starts at x 570 in a 522 px column, so slots 20 and 24 sit outside the column. The new width loop stops at 6 per row. This floor is unchanged from `d28ec69`.

---

## Scope

| Item | Value |
|---|---|
| Reviewed commit | `da279acdedf4c37f6aa2e35ccda8284f8dcf89b7` |
| Parent | `d28ec6961f3de2a3b4c0724ba66030a5102071ff` |
| Branch / PR | `cursor/l10n-plan-cf98` / [#16](https://github.com/moragar360/HorizonUI-Starfield/pull/16) |
| Diff | 9 files, `+720 / −64`. No SWF, no pack script, no `main.cpp`. |

`hz51QmTileH`, `hz51QmOver`, `hz51QmStep`, `hz51QmWell`, and `hz51DrawQmGrid` match between `hz51_draw.as` and `horizon_block.as`. The list-gate exception is in both. `hzSetWheel` and `hzTgFitLine` live on the HUD block.

## 1. Reachability

**FAIL.** See the must-fix. What did land:

The tile is 112 when `section + body - 4` fits the full well, and 84 otherwise. `hz51QmTileH` calls `hz51StrW` only through `hz51QmName` on the redraw, same as before. A short tile passes a second-line width of 0, so a name that does not fit the first line is ellipsized and `cut` stays true for Setting Details.

When the grid is the first visible row and its body is more than 4 px taller than the leftover well, the draw does not break. It clips the body to that leftover and shifts it by `hzQmOff`. The wheel, while F11 is open, adds one tile row to that offset once the list is already at its ceiling, and subtracts on the way up. The scrollbar maps the extra steps the same way. Both are input handlers (`wheelup` / `wheeldown`, and the `strk` hit). The draw only clamps the offset. Nothing in the HUD tick changes it. Five per row is not a choice. `hz51QmPer` stores 4, 6, or 8, and any other value becomes 6.

The original 560 / 4-per-row cell is drawn, including with the lock note (inner scroll 28 px) and with the lock note plus the clash warning (inner scroll 72 px). The holes above are the ones that remain.

## 2. CLASH label

**PASS.**

On the 112 px tile, `CLASH` is at `yy + 64`. At text scale 1.15 the second name field ends at 55 and the clash field runs 61-80. The key chip starts at 82. On the 84 px tile, `CLASH` is on the slot row at `yy + 6`, and only when `hz51StrW` says it fits beside the slot label. That field ends at 22. The name field starts at 23 and ends at 43. The chip starts at 54. The old `yy + 52` placement is gone.

## 3. Line End flip

**PASS.**

`hzTgFitLine` tries the anchor as the card's top-left, then as its bottom-left (flip up), then as its top-right (flip left), then as its bottom-right. The first placement that sits inside the safe rect, already inset by 8, is kept, so the line end stays on a corner of the card. Clamp runs only when none of the four fit, which is a card larger than the rect. Crosshair and Follow still use the old clamp. The vanilla line path and anchor 2 both call this before the clamp. `TargetAnchor` stays 0 in the default INI and in `HZ_SET_DEF`.

## 4. Version comment

**PASS.**

`src/hz_version.h` no longer says there are no new INI keys. It names `TargetAnchor` value 2 as Line End and `ObjectRingColor` 0 as vanilla, 1 as the HUD accent. The schema string stays `0.43.5.0`. The file version stays `0.44.0.0`. `main.cpp` is not in this diff, so `HZF::kVersion` is unchanged.

## 5. No regression from d28ec69

The window ring is still the one `hz34Ring` on `HorizonSettings_mc` after the masked body, with no filter. `hzTgLineOn` is still Vanilla for every card, and Containers only for `list`. `hzTgLineEnd` still converts `ContainerLineAnchor_mc.x/y` through the rollover widget. `hzRingPaint` still returns before a write when the color key and the first child are unchanged, and the first vanilla show still does not write. `ObjectRingColor` still defaults to 0.

## 6. Gates, baseline, rules

The pack script is not in the diff. File version `0.44.0.0`. Schema `0.43.5.0`.

Section 13 says the grid scrolls inside the row when the row is taller than the well, and that this is not a HUD tick. The tick claim matches the code. The scroll claim does not cover the heights in the must-fix, where the row is not drawn and `hz51QmOver` stays 0.

New comments name Moragar and 2026-11-28. The diff has no machine path and no username. The English strings that remain are American English.
