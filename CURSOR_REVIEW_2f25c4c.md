# CURSOR REVIEW 2f25c4c

Independent review of `2656980`, `40b7dee`, `4286173`, and `2f25c4c` on `cursor/l10n-plan-cf98`, against `09c88e0`. This reviewer did not write the code. No product code was edited. The pack was not run. The results below come from reading the production functions in `horizon_block.as` and from compiling those bodies and driving them. The repo tests were read. Their pass lines were not the proof.

## Verdict

**PASS**

Must-fix: none. P1: none.

P2:

- `hzBuildIniText` still writes the old Object Ring Color comment, the one that names only vanilla and the HUD accent. `HorizonUI.default.ini`, the F11 details, and `hz_version.h` describe the swatches. A saved user ini does not. The value on an F11 save is the live index: pending is copied from `hzSetCurrent`, which stores `hzObjRingCol` after the load clamp.
- The `hzRingTint` header says a repeat call builds no array. Index 1 still calls `hzAccentOf`, which builds `hzAccPal`, on every ring show, before the change check. That call was already in the previous paint. Indices 2 and up read `HZ_ACCENTS` directly. The color transform is still written only when the key or the first child changes.

## What was checked

Line End places the card on `ContainerLineAnchor_mc`. `hzTgFitLine` puts the anchor at the vertical middle of the left edge, so the card grows right. When that card would leave the safe rect, it flips and the anchor is the middle of the right edge. Compiled from the live function: a point at (400, 300) with a 280 by 160 card returns (400, 220), and the card's left edge and vertical middle are the point. A point at (1800, 300) against a right edge of 1912 returns (1520, 220), and the card's right edge and vertical middle are the point. When the middle itself would leave the rect, the chosen side stays on the point and y is clamped inside the rect. A point at (400, 1000) stays on x 400 with the card bottom on the rect bottom. A point at (1800, 1000) stays on the right edge with the same vertical clamp. Both axes clamp only when neither side fits. The existing device-pixel snap still runs after that fit.

The read does not look at `visible` or `alpha`. `hzTgLineEnd` is called only when the anchor is 2, and it returns the clip's x/y through the rollover widget. Hiding the circle and the line does not move that clip, so the same point is used while they are hidden.

Each anchor owns its point. Compiled `hzTgAim`: anchor 0 returns the reticle and `line` false, and it ignores the object point and the line point. Anchor 1 returns the object point. Anchor 2 returns the line point and `line` true. A missing line falls back to the reticle. In the tick, Crosshair and Follow add `26 * scale` and still call `hz38RingClear`. Line End does not add 26 and does not call `hz38RingClear`. The line-end read is inside `if (hzTgAnchor == 2)`.

With a Vanilla ring, `hzTgRingShow` returns 2 only for Line End. Crosshair and Follow return 1, which calls `hzT19ShowReticle(rw, false)`. That pushes `Reticle_mc` onto the reused restore list and sends the other non-container, non-text children through `hzT19HideA`. The circle is restored. The line shapes go to alpha 0. `hzT19HideA` snapshots a clip once. On a later call, if the clip is already tracked, it writes alpha 0 only when alpha is not already 0, so a timeline that puts the alpha back is corrected on the next existing show and a steady 0 is not written again. The child loop is the one `hzT19ShowReticle` already had. The prompt-tree walk stays behind `hzT19HcOk`. Ring mode 0 still hides the circle and the line, and Line End still reads the anchor.

Object Ring Color keeps the old ends. `hzRingMax` is 15 (`HZ_ACCENTS.length + 2`). Compiled `hzRingTint`: 0 and every negative index return -1, which is vanilla and writes no tint. Index 1 returns the live accent from `hzAccentOf`. Index 2 is the first accent swatch, `0x3FD0E0`. Index 14 is the last swatch, `0x1E4A8C`. Index 15 and every index above it return the custom color. The picker palette is the white stand-in, the live accent, then `hzAccPal` (the 13 swatches, Custom last), 16 entries, in the same order as the names. Load and `hzSetLive` clamp with `Math.max(0, Math.min(hzRingMax(), int))`. `hzRingPaint` returns before `new ColorTransform` when the key and the first child match, and the first vanilla show still does not write.

`settings.details.ObjectRingColor` is present in en, de, es, es-mx, fr, it, ja, pl, pt-br, and zh-cn. Each string names vanilla, the live accent, the same swatches as Accent Color including Custom, and change-only paint. The details key count is 177 in every file, the same as English. `settings.details.TargetAnchor` in those ten files describes the three points, the hidden circle and line, the side middle, and the hidden leader line.

On a 120 px tile, compiled `hz51QmNameBox` returns x 30, line-1 width 82, line-2 width 104. The icon is the 14 px box at the 8 px inset, so the name origin is 8 px after the icon. Both lines end at x 112, which is 8 px before the tile edge and the same right edge as the key chip (`xx + 8`, width `tw - 16`). The draw and Setting Details both measure with that `w1` and `w2` through `hz51QmName`, and `hz51T` is given the same width. At text scale 1.15 the line-1 field ends at 39 and the line-2 field ends at 55. The chip on a 112 px tile starts at 82, and on an 84 px tile at 54. The one-line field ends at 43. The minimum drawn tile is 72, where line-1 width is 34, so the 8 px floor does not push the field past the chip.

The well, the column count, follow, the wheel, and the tile height are the same function bodies as `09c88e0`. The production draw was then walked for every height 560–726, every width 1000–1260, and 4/6/8 per row, with and without the lock note and the clash warning. 523,044 cells. Height holes 0. Tiles outside the column 0. The old hole heights draw all 12 tiles. Eight per row still draws as six at width 1000 and 1129, with the saved value left at 8, and draws eight at 1130 and 1260.

## No regression

The window ring is still the one `hz34Ring(win, 0, 0, W, H, ...)` on the settings window. The diff does not change that call, the schema `0.43.5.0`, or the file version `0.44.0.0`. `TargetAnchor` and `ObjectRingColor` still default to 0. Section 13 now describes the 8 px name gap, the side-middle line end, the per-anchor points, the hidden leader line, and swatch colors written only on change. The new hover work reuses `hzTgAimR` and the existing reticle list. The new `Point` from the line-end fit is the same kind of placement allocation the old fit returned, and only when the anchor is Line End. No new `ENTER_FRAME`, timer, or poll. The diff of the tests has no machine path and no username.

## Scope

| Item | Value |
|---|---|
| Reviewed commit | `2f25c4c680377c56042b8d3e7d99097125d68840` |
| Range | `09c88e06368543e4497cb61539cb5383aceea696..2f25c4c680377c56042b8d3e7d99097125d68840` (`2656980`, `40b7dee`, `4286173`, `2f25c4c`) |
| Branch / PR | `cursor/l10n-plan-cf98` / [#16](https://github.com/moragar360/HorizonUI-Starfield/pull/16) |
| Diff | 19 files, `+357 / −142`. No SWF, no pack script, no `main.cpp`. |
