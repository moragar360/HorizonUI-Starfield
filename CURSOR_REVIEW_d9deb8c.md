# CURSOR REVIEW d9deb8c

Independent review of `d9deb8c420ce049b96fe5694ddbbcec5c63c7a62` on `cursor/l10n-plan-cf98`. The parent is `0372e1e2b08274086c114cf3b059916cc47a7336`, not `bd47cd0`. `bd47cd0` is the parent of that INI-reference commit. This review is the TextOpacity commit only. The commit author is Moragar. This reviewer did not write the code. The coder's branch was not changed. Nothing was packed or built. The production percent functions were run here, and then every top-level suite in `tests/` was run. A passing suite was not the proof.

## Verdict

**PASS WITH WARNINGS**

Must-fix: none.

## Warnings

1. The v19 formatter now writes text alpha, and the compass letter fade is stored in that alpha. `hzCmpLbl19` is built with `hzT`, so those fields are in `hzTexts`. `hzCmpTick19` then sets each letter to a distance fade, and that write does not multiply `TextOpacity`. `hzApplyFmt19` used to leave alpha alone. It now sets `hzTextA()` on every format. The change walk sets the same alpha on every registered field. A text-size, shadow, card-color, or opacity change flattens the N/E/S/W fade until the heading moves enough for the next compass tick (0.25 degrees). After that tick the fade returns and still ignores the percent, so compass letters do not keep a non-100 opacity. At 100, with no reformat, the fade is not touched.

2. Section 13 and `docs/nexus/INI_REFERENCE_0.44.0.bbcode` do not mention `TextOpacity`. The default INI comment and the F11 writer do. The bbcode was added in the parent commit and still stops at `TextScale=1.0`.

## 1. 100 matches the previous look

`hzTextOpacity` starts at 100. `hzTextA()` returns 1. `hzPctOr` of `100` is 100, and `hzTakeTextOpacity("100")` returns before the walk, so existing fields are not rewritten on load. The production functions were run on that path.

The role formatter used to assign `tf.alpha = al` with `al` always 1. Muted roles still mix toward the panel color. At 100 the new assignment is 1. `hzApplyFmt19` did not assign alpha before. At 100 it now assigns 1, which is the TextField default, so a field that had not set its own alpha looks the same. The card fill path is not in the diff. Card fade and combat dim still write the card sprite in `hzTickFades`.

The message log uses `(later ? 0.45 : 1) * hzTextA()`. At 100 that is 0.45 and 1, then written onto the row fields after `hzWT`. Those fields are not in `hzTexts`. The kind icon stays at 0.45 or 0.9, as before. A disabled scanner key still passes 0.63 into `hzsT`. At 100 the multiply is 1, so that 0.63 is unchanged. Both Monocle copies use the same multiply as `hzs_block.as`.

## 2. Empty, non-numeric, and the clamp

`hzPctOr` trims, returns 100 for null, empty, and non-numeric, and clamps a number to 20..100. The production body returned 100 for `""`, `"   "`, null, `"nope"`, and `"50%"`. It returned 20 for `"15"`, `"0"`, and `"-4"`, 100 for `"140"` and `"100.4"`, and 55 for `"55"`. A value below 20 becomes 20, not 100. The INI comment says the same thing. The scanner parse leaves the default 100 when the value is empty or non-numeric, and clamps a number the same way. Loading 100, or loading empty while the live value is already 100, does not walk. Changing 100 to 80 walks once. Setting 80 again does not walk.

## 3. What the formatters do not fade

F11 text is `hzWT` / `hz51T`. Arrange ghosts and the arrange toolbar are `hzSText`. None of those register in `hzTexts`, and none call `hzTextA`. `hzSText` still uses the old role alphas: header 0.85, label 0.6, section 0.78, and 1 otherwise. That dim is unchanged, and the new slider does not add to it. The XP toast show and hide still goes through `hzShow` on the card sprite. Hidden vanilla prompt clips are not in `hzTexts`.

The one registered field that keeps a non-1 alpha is the compass letter fade in warning 1.

## 4. Presets, labels, and the default file

`TextOpacity` is in `hzSetCurrent`, in `HZ_SET_DEF` at 100, in the INI reader (`case "textopacity"`), in `hzSetLive`, and in the writer next to the same comment as `HorizonUI.default.ini`. A user file that omits the key keeps the default line, because the overlay replaces a key only when the user file has it. `hz51PvKind` in `horizon_block.as` and `hz51_draw.as` returns `theme` for `TextOpacity`, next to `TextScale`. The slider row is under Text size in both the HUD and `hz51_insert.as`, from 20 to 100, step 1. The schema string is still `0.43.5.0`.

All ten language files have `hud.hud_label.text_opacity`, Setting Details, and the short row line. The details name 20 and 100 and say the card fill is unchanged. German, Spanish, Latin American Spanish, French, Italian, Japanese, Polish, Brazilian Portuguese, and Simplified Chinese are translated. Spanish and Latin American Spanish use the same sentence. Each `_meta.author` is Moragar. Added lines have no machine path, no username, no `.pdb`, and no `/tmp`. `tests/text_opacity_test.js` does not use `/tmp`. The wording is American English.

`f11_cards_layout_test.js` removes only `"TextOpacity":100` before the old default comparison. `changeonly_model_test.js` adds `hzTextA` at 100 so that host still sees alpha 1.

## 13. Performance against 0.43.4

Section 13 was not edited. The code matches the existing rule.

There is no new poll, no new per-frame work, no new UI-thread file read, and no per-row clip. `hzApplyTextAlpha` walks `hzTexts` only after the stored percent changes by more than 0.001. It writes alpha when the field's alpha differs, and it does not create a TextField. `hzTextA` is a clamp and a divide, called from that walk and from the two formatters. The formatters already ran when text was formatted. The 15-frame color guard is unchanged and still reformats only a field whose color or shadow flag disagrees. The scanner reads `TextOpacity` in `hzsParse`, which runs when the ini text changes, and `hzsTick` does not read it. `hzsT` multiplies the alpha it was already assigning. The diff adds no `ENTER_FRAME`, no `setInterval`, and no `new TextField`.

## Suites

101 top-level JavaScript files and 11 C++ files, all exit 0. `text_opacity_test.js` is new. No C++ file changed.
