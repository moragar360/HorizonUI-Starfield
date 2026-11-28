# CURSOR REVIEW 4f1adcb

Independent re-review of `4f1adcb` against `1870885`. This reviewer did not write the code. No product code was edited. The pack was not run. Box positions below come from executing the `hz51HeadSlots` body extracted from `hz51_insert.as`. Ink widths come from Bold advances in the committed `fonts_horizon.swf`, not from the host test’s pass line.

## Verdict

**PASS**

The `1870885` must-fix and both P1s are closed. Measure and draw share `hzWtResolve`. At the 1000px floor the worst Latin case shifts and shrinks the search and does not overlap. Nothing else from `1870885` moved.

## MUST-FIX

None.

## P1

None.

## P2

None.

---

## Scope

| Item | Value |
|---|---|
| Reviewed commit | `4f1adcb0a78ea5d8e4d2d2cb96942d3b3f4a2335` |
| Parent | `18708858501531000cbf8d0ba8f682ebbf8d7f09` |
| Branch / PR | `cursor/l10n-plan-cf98` / [#16](https://github.com/moragar360/HorizonUI-Starfield/pull/16) |
| Diff | 6 files, `+297 / −109`. No SWF, DLL, JSON, or packed movie. |

---

## 1. Shared face, size, and spacing

**PASS.** Closes the `1870885` must-fix and P1 #1.

`hzWtResolve` is the only place that picks the font, the pixel size, and the letter spacing. `hz51StrW` calls it and then `hzTW`. `hzWT` calls it and draws that object. The same function is in `hz51_insert.as` and `horizon_block.as` (the two copies match). Header buttons still go through `hz51T`, which passes `minPx = round(fs)`, the same floor `hz51StrW` passes.

For Japanese and Chinese, `hzL10nCjk` or `hzHasCjk` selects `hzCjkFont` and forces letter spacing to 0. `hzCjkFont` still tries `JP_NB Architekt Light Regular` when the stem is `ja` or `jp`, then `DFZongYi-GB`, then `$MAIN_Font`. A Japanese Arrange label is no longer measured in Exo 2 and painted in the game face.

Size is `max(9, round(design * clamp(TextScale, 0.9, 1.15)))`, then the minPx floor. The TEXT SIZE slider is still 0.80 to 1.30 in steps of 0.05 (`mn:0.8`, `mx:1.3`, `st:0.05`). The header clamp is 0.90–1.15 on both sides. For an 11px header label the drawn size is:

| Slider | Drawn px |
|---|---|
| 0.80, 0.85, 0.90, 0.95, 1.00 | 11 |
| 1.05, 1.10 | 12 |
| 1.15, 1.20, 1.25, 1.30 | 13 |

0.90 no longer measures at 10 and draws at 11.

## 2. 1000px floor

**PASS.** Closes P1 #2.

`hz51HeadSlots` keeps the 176px search centered when it fits between the title reserve and Compact. When it does not, the width becomes the gap and the box shifts into that gap. Arrange and Compact stay packed to the right. The tab only changes the Arrange words. The boxes do not.

Independent grid: 8 Latin languages, 4 Bold faces (Polish skips Orbitron), 11 slider steps, widths 1000 and 1260, 5 tabs. Advances divided by the SWF ascent (20460) and again by the twip em (20480). Zero overlaps. The tightest cell is Orbitron Bold, Spanish, scale 1.15, 1000px wide:

| | 1000px | 1260px |
|---|---|---|
| Ink, `ORGANIZAR TARJETAS` at 13px plus 1.2 spacing | 207px | 207px |
| Arrange box | 244px, right edge 984 | 244px, right edge 1244 |
| Compact | 212px | 212px |
| Search | x 348, width 164 (shifted and shrunk) | x 542, width 176 (centered) |
| Gap from search to Compact | 8px, the designed gap | 54px |
| Spare inside the Arrange field after a 4px gutter | about 24px | about 24px |

The search meets the gap. It does not cross Compact, Arrange, or the 340px title reserve.

## 3. The host test

**PASS**, as a runner of the production box function. Not as proof of Scaleform `textWidth`.

`tests/f11_header_layout_test.js` reads `hz51HeadSlots` from `hz51_insert.as`, strips `var name:Type`, and runs that body with `new Function`. It checks the same body in `horizon_block.as`. The measure callback is a stub. A run of that file reports 36966 passed expects. This review extracted the same body (no leftover type annotations) and fed it SWF advances. The layout above is that run, not the test’s own ink helper.

The test’s Latin ink divides advance by the font ascent and adds letter spacing. That matches `hzTW` when `textWidth` omits spacing, which is the mode `hzTW` assumes until its probe says otherwise. Japanese and Chinese ink in the test is one em per character.

## 4. Full-em CJK stand-in

**PASS.** Enough for these labels.

`JP_NB` is not in the repo. The header strings were measured in Droid Sans Fallback, the CJK face installed here. Every glyph in `カードを配置`, `スキャナーを配置`, `コンパクト`, `排列扫描仪`, and `紧凑` is in that font, and each advance is exactly 1.0 em. The stand-in matches that fullwidth face. It is not a padded overestimate.

At 13px the longest Japanese label is 9 characters, 117px of ink if the game face is also 1 em (the 11px floor makes 0.80–1.00 the same 11px size, 99px). The Arrange field is that ink plus 28px. After the 4px TextField gutter, about 24px remains, roughly 23% of the 13px label. A game face that wide would still fit, and the 1000px search stays at 176px under the full-em width. A proportional kana face narrower than 1 em only makes the button looser.

## 5. Nothing else moved

**PASS.**

| Check | Result |
|---|---|
| Same bar on all 5 tabs | The slot function still ignores the tab except for which Arrange words to show. `hzSetTab != 4` is still gone. |
| Shadow strip | `hz51_draw.as` was not in this diff. The fill is still the panel at (0, 0). The y=12 rect is still gone. |
| 0.44.0.0 | `HZ_FILE_VERSION_STR`, `HZ_BUILD`, and `HZF::kVersion` were not edited. File version stays `0.44.0.0`. Schema stays `0.43.5.0`. |
| 10 languages | No JSON in this diff. Stems stay `en de fr it es es-mx ja pl pt-br zh-cn`. |
| Gates | `tools/pack.ps1` still calls `pack_gate.ps1 -RequireMovies`. |
| Rules | New comments name Moragar, 2026-11-28. American English. No profile path, box path, bot name, or `/tmp`. |

## 13. Performance summary (0.43.4 baseline)

| # | Rule | This commit |
|---|---|---|
| 1 | No new per-frame timer or language poll. | Pass. `hzWtResolve` runs from `hz51StrW` and `hzWT`. Header measure still runs only from `hz51HeadSlots` during `hzSetDraw`. |
| 2–6 | L10n push, no UI-thread font I/O, hash lookups, no extra Invoke, no tick clip churn. | Pass. One reused measure field. The new work is a few arithmetic lines on that redraw. |
| 7–12 | F11, CJK probe, Quick Menu, watch. | Pass. Unchanged. |
| 13 | Resolve the covering face once. | Pass. `hzFontApply` was not edited. The plan’s section 13 now names `hzWtResolve` and still marks the header measure as F11-only. |

Pass versus 0.43.4.
