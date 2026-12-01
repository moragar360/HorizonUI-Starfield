# CURSOR REVIEW 7b026b0

Independent review of `7b026b0eafe57562b1b0d0253bdd392a74a0ef2a` on `cursor/location-name-fit-cf98`. The parent is `2c876e81`, which is the tip of `feature/settings-2.0`. One commit. The commit author is Moragar. This reviewer did not write the code. The coder's branch was not changed. Nothing was packed or built.

## Verdict

**PASS WITH WARNINGS**

Must-fix: none.

A short name stays at 392 (strip 490) and uses the same clock placement as before. In the default top-left slot, with the compass showing, a longer name grows only up to the compass gap. The warning is the other cap: once the card has an ARRANGE position, or the compass is hidden, the card may grow to 720 (840 as a strip) and that cap does not look at the compass, the enemy card, or the quest card.

## Width

`hzPpLayout` measures the clock rows first, then the cased title, with `hzTW`. A name that already fits the old room keeps the floor from `hz31PpWidth` (392, or 490 as a strip; never below 336 / 420 when the compass gap is tighter). A longer name asks for `ceil(nameX + naturalWidth + 4 + clockPad)`. `hzPpNameCap` limits that. In the default slot the limit is `floor(hz31PpMax)`, which `hz31PpFit` sets so the card's right edge stays 16 scale-pixels left of the compass. Compass off leaves that max at 9999, so the limit is 720 or 840. An `hzLay["Planet"]` entry does the same. Only a name past the limit goes through `hzFitText`. The settings key that allows a shrink packs compact, time mode, clock format, header style, the CJK flag, text scale, and font face in non-overlapping bits (13,056 combinations, no clash). Language and the live font are stored beside it.

`ECS CONSTANT` at the test's 176 px title grows and is not cut while a 544 px gap remains. `MARS`, and a title that already fit, stay at 392 with no ellipsis. Clocks off use a 16 px pad, the same as the old empty time column, so that same ship name fits in 392 again. Text scale 0.80 through 1.30 is applied by the existing `hzApplyTypo` call into this layout. A language apply calls it from `hzL10nApplyHud`. All 10 tables have both clock labels, including the Japanese and Chinese strings, and those labels are measured on the live fields rather than given a fixed column.

A name that fits is not passed through `hzFitText`. `hzFontText` is a no-op except on Orbitron, and only for four punctuation marks. A short title with none of those marks is the same string as before.

## Overlap, arrange, and the minute

Default slot, compass on: the grown width cannot pass the compass gap, so it also stays clear of the enemy card (centered under the compass) and the quest card (top-right). The hazard card and the character card stay under the location card, at its left edge. The hazard card's own max width follows the location width and still sizes to its text.

The warning: with an ARRANGE position, or with the compass hidden, the cap is 720 local pixels (840 for the strip). At 1920 and scale 1 that right edge is x=760, which is 120 px past the compass's left edge (x=640). If the compass card is in compact form, the enemy card's top is high enough to meet that rectangle (about 40 px of horizontal overlap at width 720). At 1280 and HudScale 1.3 the same cap also reaches the quest card. Reset clears `hzLay` and lays out again, so the compass gap returns. Leave lays out once with whatever position was kept. Enter does not change the cap; the cap changes when a position is stored.

A clock minute is not part of the width key. A narrower digit does not shrink the card. A wider digit may grow it once, then it stays. `hzSetSz` returns immediately when the width and height are unchanged, so a minute that does not change the width does not move the card.

## 13. Performance against 0.43.4

The plan paragraph was not extended. The code adds no poll, no per-frame work, no UI-thread file read, and no clip.

The new arithmetic is inside `hzPpLayout`, which already ran on a place-name change, a clock-minute change, and a text-setting change. It still does not run from the frame tick. Each clock sprite is cleared once per layout, as before. No new `TextField`, no `ENTER_FRAME`, no `setInterval`. The width memory is a number and the last title, written when the title or the settings change, not on a minute that only gets narrower. Arrange leave and reset call the layout once each.

## Suites

102 top-level JavaScript files and 11 C++ files, all exit 0. `location_name_fit_test.js` is 132 expects. It pins the production formulas and runs a model of the width decision; it does not compile `hzPpLayout`. The model matches the source, including the integer-width cancellation for the compact time column. The new test does not use `/tmp`. Added lines have no machine path, no username, and no `.pdb`.
