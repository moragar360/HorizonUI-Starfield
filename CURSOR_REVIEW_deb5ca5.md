# CURSOR REVIEW deb5ca5

Independent re-check of `deb5ca5b5ee3c6723618b32161b340345fec0849` on `cursor/location-name-fit-cf98`. Its parent is `7b026b0`. Pull request #21 targets `main` at `bbfa413`. The commit author is Moragar. This reviewer did not write the code. The coder's branch was not changed. Nothing was packed or built.

## Verdict

**PASS**

Must-fix: none.

The 720 / 840 overlap is gone. At 1920, scale 1, an arranged card and a compass-hidden card both stay clear of the compass, the enemy bar, and the quest card. At 1280 and HUD scale 1.3, the same two modes stay clear of the quest card. A short name is still 392 (strip 490).

The card that was cutting the name (`ECS Cont...`) is this same planet card. `7b026b0` and `deb5ca5` widen only that card. Together they are a **PASS**. The warning on `7b026b0` was the 720 / 840 cap, and `deb5ca5` removes it.

## Which card

`HorizonEnv_mc` is the planet card. Its pill is `hzPlanPill`. The title field is `hzPpName`. `hzOnLocalEnv` copies `sBodyName` into `hzPpBodyName`, and uses `sLocationName` when the body name is empty. That string is the station, planet, or ship name. `hzFitText` is the function that appends `...` when the field is narrower than the title.

The product diff from `2c876e81` to `deb5ca5` is that card's width and nothing else. It edits `hzPpLayout`, adds `hzPpNameCap` and `hzPpClear`, calls `hzPpLayout` once when ARRANGE is left and once when ARRANGE is reset, and adds one comment on the existing floor. `tests/location_name_fit_test.js` is the only other file. No other card's layout function is in the diff.

A title whose measured width fits beside the clocks, under the cap, is written in full. `hzFitText` runs only when the title is still wider than that room. The cap is 1.4 times the base width, then the compass gap when that is smaller, then the screen edge and any visible card that shares this card's height (16 scale-pixels). It never goes below the old floor, so a short name stays put.

The hazard strip already reads `hzPpW` as a ceiling and still draws to its own text. A hazard line that fit before stays the same width. The settings preview is a scaled copy of this same card.

## Cap

`hzPpNameCap` starts at 1.4 times the base width (548.8 on the card, 686 on the strip) and keeps a smaller compass gap when `hz31PpMax` is below 9000. ARRANGE no longer skips that gap. `hzPpClear` then walks the existing size table by index. A visible card to the right that shares the location card's height pulls the cap in, leaving 16 scale-pixels. The screen's right edge does the same with no extra inset. The result is never below the old floor, so a short name does not move.

At margin 40 and scale 1 the live compass gap is 584, not the 544 named in the comment. 1.4 times 392 is 548, which is inside that gap. The card's right edge is x=588. The compass starts at x=640 (52 pixels clear) and the enemy bar at x=720. The old 720-wide card ended at x=760.

At 1280 and HUD scale 1.3, compass hidden, the quest card's left edge is x=746. The neighbor clamp stops the location card at local width 527, and the on-screen gap is 20.9 pixels (16 times 1.3). The old 720-wide card ended at x=976. An arranged card uses the same clamp from its real x. A hidden neighbor is ignored. A narrower clock digit still does not shrink the stored width; the cap is applied after that ratchet, on the same layout as before.

On a 1280-wide view at HUD scale 1.3 the compass is wider than the space to its left, so the old floor (336, or 392 when the compass is hidden or the card is arranged) still meets the compass. That floor is unchanged. The growth past it does not add to the overlap. With the compass hidden and in compact form, that same floor can meet the enemy bar. The new cap does not grow into it, because the floor wins when the free space is smaller.

## 13. Performance against 0.43.4

The plan paragraph was not extended. The code adds no poll, no per-frame work, no UI-thread file read, and no clip.

`hzPpClear` runs only from `hzPpNameCap`, which runs only from `hzPpLayout`. That layout already ran when the place name, the clock minute, or a text setting changed. The walk reads the size table that already exists. It allocates no array and creates no text field. Clock sprites are still cleared once per layout. No `ENTER_FRAME` and no `setInterval`.

## Suites

102 top-level JavaScript files, all exit 0. `location_name_fit_test.js` is 145 expects, including the 1920 and 1280 cases. No C++ file changed. Added lines have no machine path, no username, and no `/tmp`.
