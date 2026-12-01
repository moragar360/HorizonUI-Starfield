# CURSOR REVIEW 0183015

Independent review of `2f25c4c..0183015` on `cursor/l10n-plan-cf98`. That range includes `74046d1`, the merge `2cc1db2` of `cursor/qmfix2-scanner-equip` (`c6cea32`), and `0183015`. This reviewer did not write the code. No product code was edited. The pack was not run. The repo tests were read and then run. Their pass lines were not the proof.

## Verdict

**FAIL**

Must-fix:

- An empty `ObjectRingCustomColor` does not clear a color that was already accepted. `hzParseHex` returns -1 for an empty string and for any value that is not six hex digits. The ini case `objectringcustomcolor` and `hzSetLive` write `hzObjRingHex` only when that parse is 0 or higher. `AccentHex` on the same ini pass assigns the parse result, so an empty accent becomes -1. A fresh movie starts at -1, so the first read of an empty key is the built-in accent. Apply, Restore, and Undo call `hzOnIni` again through `hz37OnApplyTxt`. After `#FF8800`, a second read of `ObjectRingCustomColor=` leaves `0xFF8800`. The same second read clears `AccentHex`. `#GG0000` also leaves `0xFF8800`, which is the requested keep-last behavior for an invalid color. `default.ini`, `hzBuildIniText`, and `hz_version.h` say an empty value means none and that Custom then uses the built-in accent. A later save writes `hzObjRingHex`, so the stuck color is written back over the empty key.

P2:

- Section 13 of `LOCALIZATION_PLAN.md` still ends at the swatch tint. It does not record the pooled scanner wrap, the reticle weapon-drawn rule, or `ObjectRingCustomColor`. `docs/nexus/INI_REFERENCE_CHANGES_0440.md`, added in this range against `2f25c4c`, still stops at `ObjectRingColor`.
- `afflictions_p0_test.js` drops every added line whose text also appears inside `hzRingPaint`. The ring show is not an affliction tick, and `getChildAt` there is the existing change-only paint. The drop is by line text, so a new tick line that matches a ring-paint line, including `getChildAt`, is no longer reported. The rest of the added-line ban still runs.

## What was checked

The merge kept every function from both parents. The only blended body is `hzsTSet`. It calls `hzsFontText` first, then wraps or ellipsizes that string. `hzsT`, `hzsTNew`, `hzsTOne`, and `hzsTExtra` came from the scanner side. `hzsCs`, `hzsFontText`, `hzsFace`, and the ship, vehicle, follower, and signals label rows stayed with the localization side. The localized `hzsCs` and `hzsGs` strings in the wrapping cards are the same set as before the merge. Both `MonocleMenu.as` copies contain the scanner block with the same function bodies as `hzs_block.as`. Wrap defaults to false. Extra lines are `numLines` and `textHeight` on the pooled field. Planet, bioscan, and signals wrap do not allocate a `Sprite`. The traits-card scratch sprite and the two marker `Point`s are the same counts as the pre-merge block. Redraw still waits on the panel signature, the tag signature, or the marker key.

`hzWeaponOut` uses `hzSetWeaponDrawn` when the plugin has called it, and otherwise the last weapon reticle. Pistol, cutter, shotgun, rifle, and laser count. Unarmed, tool, none, and unknown do not. Interact and command keep the last decision. The HUD crosshair flag and the ammo counter are no longer required, so a rifle reticle still counts while the HUD reticle is off. `main.cpp` is not in the diff. Nothing calls `PlayerSetWeaponStateEvent::GetEventSource`. The decision is one assignment on the existing crosshair event.

`74046d1` makes the saved Object Ring Color comment match `default.ini`, and the tint note now says index 1 builds the accent palette. `0183015` adds `ObjectRingCustomColor` on the same hex row type as Accent (`t: "h"`). A valid commit writes `hzObjRingHex` and selects the Custom ring index. It does not write `hzAccentHex` and it does not call the HUD accent apply. The Custom chip is replaced on the ring palette copy. Index 15 reads `hzObjRingHex`, and an unset hex uses `HZ_ACCENT`. Named swatches still read `HZ_ACCENTS`. The transform is still written only when the tint or the first child changes. The key, the comment, and the empty default are in `default.ini` and in `hzBuildIniText`, and those two comments match. All 10 language files have a translated details string, a short row line, and `hud.hud_label.custom_ring_color`.

The changed suites were run here. JavaScript: afflictions, arch fix 3, equipment crosshair note, F11 cards layout, group hide, perf round 2 fix 5, round 3 E, scanner perf, scanner wrap, settings page audit, quick-menu reach, and the weapon-drawn feed. All exited 0. C++: weapon out (18), scan highlight (84), preset list, and message log. All exited 0. The file-version macros now expect `0.44.0.0`, and the schema expect stays `0.43.5.0`. The preset file reads are binary, so the CRLF checks still fail a file that lost its CR. The `minPx` comparison moved to `hzWtResolve`, where that exact line still is, and `hzWT` still passes `minPx` in. The message-log callgraph still has to exit 0. The arch and equipment tests changed the expected result to the new reticle rule, and a mutant that puts the old crosshair-and-ammo formula back still fails. Scanner perf skips the world-tag drawing identity because wrap is a look change. The pool still has to make fewer fields than `3ee48a4`, and the wrap suite checks the pooled extra, the missing scratch clip, and `hzsFontText` before the measure. None of those runs re-read an empty custom color over a color already accepted.

## Section 13

The new work stays inside the 0.43.4 rules. Scanner wrap and ellipsis run when the card or marker content changes, on fields the text pool already reuses. There is no new `ENTER_FRAME`, timer, poll, or per-row clip. Weapon drawn is the existing crosshair callback. The ring color is still one write on show when the color or the shape changes. Index 1 still builds the accent palette on that show, which the tint note now says. Custom does not. No UI-thread file read was added. The plan's section 13 paragraph was not updated for any of this. That is the P2 above, not a new hot-path cost.

## No regression

The settings window ring call is not in the diff. The schema string stays `0.43.5.0`. The file version stays `0.44.0.0`. The added diff lines have no machine path, no username, and no `.pdb` path.

## Scope

| Item | Value |
|---|---|
| Reviewed commit | `0183015bcc19d954de71dbeded4ed0a94e8a9d97` |
| Range | `2f25c4c680377c56042b8d3e7d99097125d68840..0183015bcc19d954de71dbeded4ed0a94e8a9d97` |
| Branch / PR | `cursor/l10n-plan-cf98` / [#16](https://github.com/moragar360/HorizonUI-Starfield/pull/16) |
| Diff | 41 files, `+1795 / −256`. No SWF, no pack script, no `main.cpp`. |
