# CURSOR REVIEW 09c88e0

Independent re-review of `09c88e0` against `da279ac`. This reviewer did not write the code. No product code was edited. The pack was not run. The reachability result below comes from compiling the production function bodies in `horizon_block.as` and driving `hzSetFollow`, `hzSetScrollBy`, `hzSetWheel`, and `hz51DrawList`. The repo test was read. Its pass line was not the proof.

## Verdict

**PASS**

Must-fix: none. P1: none. P2: none.

## What was checked

Scroll and draw now share `hz51QmWell`. At height 560 that well is 352. The old scroll ceiling was `H - 200`, which is 360 at that height. The draw bottom is `listTop + well` (506 at height 560), the same edge the draw used before. `hzSetFollow` and `hzSetScrollBy` both call `hz51QmWell`. The list bottom and the grid's clip bottom do too. When the last row is taller than that well, max scroll is that row, so the grid can be the first visible row and the in-row scroll can run.

The same production functions were then walked for every height 560–726, every width 1000–1260, 4/6/8 per row, with and without the lock note and the clash warning. 523,044 cells. Every slot 13–24 had at least 8 px inside the list, and every tile stayed inside the column. The heights that failed last time (568–571, 604–607, 616–619, 688–691, 700–703) draw all 12 tiles. At 568 with 6 per row, max scroll is the grid itself.

`tests/settings2_qmreach_test.js` compiles those same bodies with `new Function` and drives the draw. It does not keep a second copy of the well or the column math. The fragment copies of `hz51QmWell`, `hz51QmCols`, `hz51QmBody`, `hz51QmTileH`, `hz51DrawQmGrid`, `hz51ListBox`, and `hz51DrawList` match the live block.

Eight per row is only the drawn column count. `hz51QmCols` returns 6 when a tile would be under 72 px, and 8 again at width 1130 where the natural tile is 72. The pending `QuickMenuSlotsPerRow` stayed 8 after every draw in the sweep. Nothing in the new functions writes it back.

## No regression

The diff does not touch the window ring, `hzTgLineOn`, `hzTgLineEnd`, `hzTgFitLine`, `hzRingPaint`, the Line End default, or `hz_version.h`. The schema file is not in the diff. The wheel still enters only from the F11 `wheelup` and `wheeldown` cases. The scrollbar still sets the inner offset from the F11 hit. The draw only clamps that offset.

Section 13 now says the scroll ceiling is the same well, and that eight per row draws as six across when a 72 px tile would leave the column. New comments name Moragar and 2026-11-28. The diff has no machine path and no username.

## Scope

| Item | Value |
|---|---|
| Reviewed commit | `09c88e06368543e4497cb61539cb5383aceea696` |
| Parent | `da279acdedf4c37f6aa2e35ccda8284f8dcf89b7` |
| Branch / PR | `cursor/l10n-plan-cf98` / [#16](https://github.com/moragar360/HorizonUI-Starfield/pull/16) |
| Diff | 6 files, `+292 / −167`. No SWF, no pack script, no `main.cpp`. |
