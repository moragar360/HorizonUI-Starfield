# CURSOR REVIEW d28ec69

Independent review of `d28ec69` against `c054d84`. This reviewer did not write the code. No product code was edited. The pack was not run. The repo's JavaScript tests were not treated as proof. Geometry, the measure call chain, the ring draw, the paint skip, the defaults, and the ten language files were checked by reading `horizon_block.as` and by a separate script that recomputed the grid from the constants in that file. The leader-line endpoint was checked against the game's `HUDRolloverWidget` and `RolloverReticle` (Creation-Hub Interface sources for the shipping HUD), not against the comment in this commit.

## Verdict

**FAIL**

Must-fix: one. P1: none.

## MUST-FIX

1. At the window height floor, four slots per row, the extended-slot row is no longer drawn. `hz51Fit` allows height 560. The list draws a row only when `y + rowHeight - 4` is still above the footer (`bottom = H - 46 - 8`). The row starts at y 154, so the well is 352 px. The row is the section title (36) plus the grid. With slots 13-24 and 4 per row that grid is three lines of a 100 px tile: `36 + 3 * (100 + 8) + 8 = 368`, and the row is 404. `154 + 404 - 4 = 554`, which is past 506, so the loop breaks and the tiles are never shown. Scrolling starts that same row at y 154 again, so it still does not fit. At the previous 84 px tile the same row was 356 and `154 + 356 - 4 = 506`, so it was drawn. Six and eight per row are two lines (row 296) and still fit in the 352 px well. The default six-across grid also fits the 1000 px width floor (tile 77, row 512 inside a 522 px column). Eight per row still raises the tile to the old 72 px floor and the row runs 120 px past that column. That overflow is unchanged from `c054d84`.

## P1

None.

## P2

1. A key clash draws `CLASH` on the second name line. Line 2 is placed at `yy + 38`. `hzWT` gives a 9 px label a field of height `sz + 10` (19 at TextScale 1.0) starting about 3 px above that, so the field runs to about `yy + 54`. The clash label is at `yy + 52` and its field starts near `yy + 49`. The chip starts at `yy + 70`, so the clash clears the chip and covers the second line. The full name is in Setting Details only when the measure set `cut`.

2. The safe-zone clamp can slide the card off the line end. The point from `hzTgLineEnd` is correct (see section 3). After that, the existing `hzVis` clamp pulls the top-left inside `visibleRect` minus the card size. A card that would leave the rect no longer sits on the endpoint. The same clamp already applied to the crosshair offset.

3. `src/hz_version.h` still says the schema stays `0.43.5.0` because there are no new INI keys. This commit adds `ObjectRingColor`. The schema string in `HZF::kVersion` is still `0.43.5.0`, and a preset or `user.ini` that omits the key leaves `hzObjRingCol` at 0. Presets are not marked older. The comment is stale. The file version stays `0.44.0.0`.

---

## Scope

| Item | Value |
|---|---|
| Reviewed commit | `d28ec6961f3de2a3b4c0724ba66030a5102071ff` |
| Parent | `c054d844247205fd961f09fa72bb43ab6a21fe2e` |
| Branch / PR | `cursor/l10n-plan-cf98` / [#16](https://github.com/moragar360/HorizonUI-Starfield/pull/16) |
| Diff | 18 files, `+442 / −54`. No SWF, no `src/`, no pack script. |

`hz51QmName`, `hz51QmDetail`, `hz51Ellip`, and `hz51FitChars` match between `hz51_insert.as` and `horizon_block.as`. The ring move in `hz51_draw.as` matches the block. `hz34Ring`, `hzTgLineEnd`, `hzTgLineOn`, and `hzRingPaint` live on the HUD block.

## 1. Window accent outline

**PASS.** One ring, on the unmasked window, no filter, every tab, both ends of the size range.

`hz51Draw` is the only Settings draw, and it does not branch on the tab. `hz51Fit` runs first and sets width to 1000-1260 and height to 560-726. The body fill and the mask use that same rectangle. The mask is assigned to the body. The accent ring is created after the body, tips, and dropdown, as a child of `HorizonSettings_mc`: `hz34Ring(win, 0, 0, W, H, HZ51_WIN_R, accent, HZ51_WIN_EA, 1)`. The previous ring sprite is removed first, so a redraw does not stack a second edge. `hz51Draw` calls `hz34Ring` once. `hz34Ring` is filled bars and quarter fills. It does not set `filters`, `GlowFilter`, or `lineStyle`. The cursor is raised after the ring. The bottom bar is the 1 px fill at `y + H - 1`, which the body mask can no longer clip.

## 2. Extended-slot names

**FAIL** on fit at the height floor (must-fix). The measure, the two-line ellipsis, the 100 px tile, and Setting Details are in place.

`hz51QmName` calls `hz51StrW` only. `hz51StrW` calls `hzWtResolve`, then measures that face, size, and spacing. Japanese and Chinese still resolve through `hzCjkFont` with letter spacing 0. A name that fits line 1 (`tw - 34`) is one line and `cut` is false. Otherwise the break is the last space whose prefix fits, or a character split when the first word does not. Line 2 (`tw - 16`) is the remainder, or `hz51Ellip` of that remainder. `cut` is true only for the ellipsis case. The tile draws those two strings at `yy + 22` and `yy + 38`. `hz51QmDetail` runs for hover ids `qmk13` through `qmk24`, recomputes `tw` from the same list box (`r - x`, floor 72), and appends the full name only when `cut` is true. Both paths run inside the F11 redraw.

Default 6 per row at the 1000 px floor: inner column 522, tile 77, line widths 43 and 61, two rows, row height 296, well 352. That grid is drawn. Four per row at height 560 is the must-fix.

## 3. Crosshair meets the vanilla leader line

**PASS.** The card's top-left is the point the game's line is drawn to. HUD scale and the safe-zone transform are in that conversion. Containers mode still limits the ring, and the line-end placement, to container lists.

`RolloverReticle` is constructed with the rollover widget and adds its two line shapes as children of that widget. `SetAnchor` stores the numbers it is given. `HUDRolloverWidget.OnActivationDataChanged` calls `SetAnchor(RolloverActivation_mc.ContainerLineAnchor_mc.x, RolloverActivation_mc.ContainerLineAnchor_mc.y)`. `UpdateReticleLine` draws in the widget's space and, once the one-frame reveal finishes, the line ends at `(AnchorX, AnchorY)`. Those are the anchor clip's local x and y, not a point transformed through the activation widget.

`hzTgLineEnd` reads that same `an.x` / `an.y` and converts with `RolloverWidget_mc.localToGlobal` then the HUD's `globalToLocal`. That is the widget-local endpoint, including the widget's position, the HUD movie scale, and a safe-zone offset on an ancestor. `hudmenu` and `hudmenu_lrg` both splice this block. The game class is the shared `RolloverReticle`, so the large movie uses its own clip's x/y and this code reads that clip. A missing clip returns null and the card keeps the old crosshair offset (`+26` on the card scale).

`hzTgLineOn` is true when Object Ring is Vanilla, and when Object Ring is Containers and the card kind is `list`. Crosshair (anchor 0) uses the line end only then. Other Containers cards stay on the crosshair offset. Anchor 1 still follows the object screen point. When the line point is used, `hz38RingClear` is skipped so that nudge does not push the card off the point. The safe-zone clamp after that is P2.

## 4. Line End anchor

**PASS.** `TargetAnchor` 2 is the anchor point, and the default stays 0.

The option list is `CROSSHAIR`, `FOLLOW TARGET`, `LINE END`, so index 2 is Line End. The INI comment, `HorizonUI.default.ini` (`TargetAnchor=0`), and `HZ_SET_DEF` (`"TargetAnchor":0`) keep the default. Live apply and the INI reader clamp to 0..2. Anchor 2 does not read `hzTgSX` / `hzTgSY`. It reads `ContainerLineAnchor_mc.x/y` on the hover tick. The game also treats that pair as a fixed point: `SetAnchor` runs on activation data, and the line is not rebuilt from the activation widget's animated transform. A preset that omits `TargetAnchor` does not change the default.

## 5. Object ring color

**PASS.** The transform is written when the color or the shape changes. Vanilla writes the identity transform once, which restores the game's white line and black shadow. The new key is safe at schema `0.43.5.0`.

`hzRingPaint` is called only from `hzT19ShowReticle`. That runs from `hz38HideVanilla` when Object Ring is Vanilla, or Containers on a list. Object Ring off, and Containers on any other card, hide the ring and do not paint. The hide path already runs on the hover tick, so the paint function is entered every such tick. The write is not. Key `-1` with a stored key still below 0 returns before any `ColorTransform` (a first vanilla show does not touch the clips). An equal color key and the same first child return before the write. A color change, or a new child at index 0, writes once and stores both.

Accent sets multipliers `rgb/255` on `Reticle_mc` and on direct children that are neither containers nor text. The game's line shapes are those children. `UpdateReticleLine` clears and redraws `lineStyle(1, 16777215, 1)` on the line and `lineStyle(1, 0, 1)` on the shadow. It does not set a color transform. The shapes are created once in the constructor, so the first child stays the same object across redraws and the skip holds. White times the accent is the tint. Black times the accent stays black. Turning the setting back to 0 makes the key `-1`, which no longer matches, so one identity transform `(1,1,1,1, offsets 0)` is written. The next tick takes the vanilla early return. Identity times the redrawn white line is the game's color. The game widget does not apply its own transform to these clips, so there is no earlier tint to put back.

`ObjectRingColor=0` is in the default INI and in `HZ_SET_DEF`. The reader clamps 0..1 and leaves the field alone when the key is absent, so an old preset or an old `user.ini` stays Vanilla. `PresetToUser` diffs against the defaults, so a preset that does not mention the key keeps 0. `HZF::kVersion` is still `0.43.5.0`, so the preset is not marked older. All ten language files contain `line_end`, `object_ring_color`, `accent`, `vanilla`, both `TargetAnchor` strings, and both `ObjectRingColor` strings. English is American English (`Vanilla`, `Accent`, `Line end`, `color`). Each file gained the new strings and still has every English key (en, de, fr, it, es, pl, pt-br: 1740; ja: 1741; es-mx and zh-cn: 1742, the extras they already had).

## 6. Gates, baseline, rules

The pack script is not in the diff. `tools/pack.ps1` still calls the gate that checks trait collision and the compiled bytecode. File version `0.44.0.0`. Schema `0.43.5.0`.

Section 13 matches the code on these points: names are measured on the F11 redraw through `hzWtResolve`; the ring is one draw on that redraw; the line end is read inside the existing hover placement and adds no timer; the color transform is written when the color or the shape changes. The paint function is still entered on the hover tick while the ring is shown. The equal-key return is what keeps that from being a write. The new `Point` in `hzTgLineEnd` is allocated on that same tick, not on a new timer.

New comments name Moragar and 2026-11-28. The diff has no machine path and no username. The English strings stay American English.
