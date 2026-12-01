# CURSOR REVIEW b5659f8

Independent check of `b5659f8dc426f300ce1dee823e536465469cac3a` on `cursor/location-name-fit-cf98`. Its parent is `deb5ca5`. Pull request #21 targets `main` at `bbfa413`. The commit author is Moragar. This reviewer did not write the code. The coder's branch was not changed. Nothing was packed or built.

## Verdict

**PASS**

Must-fix: none.

`HZ_PP_NAME_GAP` is 10. It is added in one place: the clock pad inside `hzPpLayout`, and only while a clock column is showing (`blockW > 0`). Clocks hidden keep the old pad of 16. `hzPpNameCap` and `hzPpClear` are not in the diff.

## Short names

The suite's Mars stand-in is 90 px beside a 167 px clock column. The fit limit on the 392 card falls from 127 px to 117 px. 90 is under 117, so the card stays 392 and the name is not cut. Clocks hidden do not add the 10, and that same name stays 392 (the limit is 286 px).

On the strip, those same clock widths sit side by side and leave a 102 px limit inside 490. 90 stays at 490. Clocks hidden stay at 490. A name grows only when it is wider than the room left beside the clocks. The suite's wider compact stand-in (clock column 339 px) would ask a 90 px title for 491. That is the existing grow rule, one pixel over the floor, and still under the cap. The full-card Mars case the suite asserts stays at 392.

A title that already filled the old room grows by the extra 10 (the suite's edge case goes to 402) and is still clamped by the same cap.

## Scale, cap, and the pack

The 10 is in the planet card's local pixels. `hzApplyScale` sets `HorizonEnv_mc` to `hz34S("Planet")`, which is `HZ_SCALE` times HudScale, or that card's own scale when one is set. At HUD scale 1.3 the gap is 13 screen pixels. On the large movie (`HZ_SCALE` 1.07) at HUD scale 1.3 it is 13.9. The text is measured in the same local space, so the gap is not applied a second time.

No pack-gate log and no commit status are on `b5659f8`. The commit does not contain movies. This check cannot confirm a packed `l10n_r` HUD movie matches the source.

## 13. Performance against 0.43.4

The plan paragraph was not extended. The addition is one constant read inside `hzPpLayout`, which already ran for a place name, a clock minute, or a text setting. No poll, no per-frame work, no new text field, and no clip.

## Suite

`tests/location_name_fit_test.js` at this commit: 148 passed. The new expects pin the constant, that it is added only with a clock column, and that a name which filled the old room grows by 10.
