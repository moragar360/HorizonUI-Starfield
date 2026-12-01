# CURSOR REVIEW 3dbfe0b

Independent review of `3dbfe0b882f1c7fe3d4c7512dd77c1e61a0a2cdb` on `cursor/l10n-plan-cf98`. Parent is `ffebbca`. The commit author is Moragar. This reviewer did not write the code. The coder's branch was not changed. Nothing was packed or built. The production functions were run here, and then every suite in `tests/` was run. A passing suite was not the proof.

## Verdict

**PASS WITH WARNINGS**

Must-fix: none.

## Warnings

1. A blank hex field still does not clear. Footer OK now calls `hz51HexCommit` before it saves, which is the same function Enter uses. That function parses the buffer. A value that does not parse, including an empty buffer, puts the previous digits back and returns without writing. OK then saves the pending object, which still holds the last good color. Typing `FF8800` and pressing OK stores `#FF8800`. Deleting those digits and pressing OK stores `#FF8800` again. The same is true for Accent and for `AfflictionColorHex`. An empty string that is already in the saved value still clears: `hzObjRingHexTake("")` and `hzAfColHexTake("")` set the field to -1, including a whitespace-only string, and `#GG0000` keeps the last good color. Setting Details already say an incomplete color keeps the last good one. The new `ring_hex_ok_test.js` checks `FF8800` and `GG0000`. It does not press OK on an empty buffer.

2. Dynamic mode changes two text colors. A benefit title stays green and an injury title stays red. An environmental or overweight title used to stay the default text color when the chip had no subtitle string (`(two && !hasSub) ? null`). It now uses the chip color, amber under 66 percent soak and red at 66 percent or more, amber for overweight. A personal-effect subtitle used to stay the default color. It now uses the chip color. An environmental subtitle in Dynamic mode stays the default color, and an overweight subtitle stays amber. Chip positions, the title inset, the disc, and the glyph are unchanged. Icons-only mode still hides the text. The settings preview of the sample hazard title is colored now too. It used to be untinted.

The INI reference says "[Scanner] scanned flora and fauna" is three new keys, then names `ScanShowInfo`, `ScanInfoX`, `ScanInfoY`, and `ScanInfoScale`. That is four keys. The keys themselves are documented and match `default.ini`.

## 1. Object ring hex on OK

`hzSetApply` commits the open hex field, then calls `hzSetLive` and writes the ini text. The production bodies of `hzParseHex`, `hz51HexCommit`, `hzSetApply`, `hzRingTint`, and `hzObjRingHexTake` were run on a host that recorded the save string.

`FF8800` then OK stored `0xFF8800`, wrote `ObjectRingCustomColor=#FF8800`, and left the accent at `0x112233`. Custom index 15 tinted `0xFF8800`. Accent index 1 stayed `0x112233`. `GG0000` with a previous `0xFF8800` saved `#FF8800`. AccentHex `00FF00` on OK wrote `AccentHex=#00FF00`. `AfflictionColorHex` `FF8800` on OK stored `0xFF8800` and set `AfflictionColorMode` to 1. Cancel calls `hzSetLive` with the snapshot taken at open and does not call `hz51HexCommit`. A typed `FF8800` was discarded and the ring stayed `0x112233`.

## 2. Scanned info

`hzsMInfo` returns null unless `ScanShowInfo` is on, the pick exists, `CurrentPickRefType` is flora (2) or fauna (3), and `bIsDiscovered` is strictly true. An unscanned flora with notes and a harvest string returned null. A scanned object (type 5) returned null. A discovered fauna with `$TERRITORIAL` returned the translated temperament, dropped the duplicate of that line, kept the first eight `PickRefDetailsA` lines, and kept the harvest line only because `bIsHarvestable` was true. A second call with a different pick replaced the temperament and the notes and dropped the harvest. `ScanShowInfo` off returned null.

Both scanner movies contain the same `hzsInfoLine`, `hzsMInfo`, and `hzsDInfo` bodies as `actionscript/scanner/hzs_block.as`. The pick hook draws Info immediately when the pick identity changes, and it sets the dirty flag first, so a later update of the same target (scan complete) is drawn on the next event walk. `hzsDrawAll(false)` skips Info the same way it skips Bioscan. The card draws through `hzsT` after `hzsTPBegin`. `hzsDInfo` does not create a Sprite or a TextField. The scanner file still has one `ENTER_FRAME`.

Arrange Scanner includes Info before Vitals, at 340 by 120. Reset goes through `hz40Reset`, whose layout pattern matches `ScanInfoX`, `ScanInfoY`, and `ScanInfoScale` and writes the table defaults back. Placement reads `Scan` plus the panel name plus `X` / `Y`, so a saved spot is restored and `-1` keeps the left stack. There is no new listener and no new timer.

## 3. Affliction color

`hzAfIsPos` is true only when the icon ends in `_Positive`. `hzAfChipCol` was run on the production body. Dynamic mode: a benefit is green, an injury is red, soak 0.40 is amber, soak 0.66 is red, and overweight is amber even when the chip is also marked environmental. Mode 2 returns red for a benefit and for a hazard. Mode 1 with an empty hex returns the accent (`0x112233` in the run) and does not change `hzAccentHex`. Mode 1 with `0xFF8800` uses that color for a benefit too. `#GG0000` through `hzAfColHexTake` keeps the last good color. A whitespace-only hex clears to -1.

`hzSetLive` calls `hzAfSync` when the mode changes, and when the hex take changes the stored color. It does not call it when the value is unchanged. The color function is used by the chip layout and by the settings preview. It does not add a frame listener. The existing list updates (`hzAfSetPers`, the environment update, and personal alerts) already called `hzAfSync`. That is the recolor path.

## Labels, keys, and the three edited tests

All ten language files have Setting Details and the short row line for `AfflictionColorMode`, `AfflictionColorHex`, and `ScanShowInfo`. The row labels `SCANNED FLORA AND FAUNA`, `AFFLICTION COLOR`, `CUSTOM AFFLICTION COLOR`, `DYNAMIC`, `SINGLE COLOR`, `VANILLA RED`, and `SCANNED INFO` are under `hud.hud_label`, which is the prefix `hzLt` searches. The card strings `SCAN INFO`, `TEMPERAMENT`, and `HARVEST` are under `scan.hud_label`, which is the prefix `hzsLt` searches. German, Spanish, Latin American Spanish, French, Italian, Japanese, Polish, Brazilian Portuguese, and Simplified Chinese values for those strings differ from the English source. Each file's `_meta.author` is Moragar. The new help text is in `hz51_insert.as` as well as `horizon_block.as`.

Every key that was in `HorizonUI.default.ini`, `HZ40_SCAN_KEYS`, and `HZS_KEYS` at `ffebbca` is still there. The new keys are `AfflictionColorMode` (default 0), `AfflictionColorHex` (empty), `ScanShowInfo` (1), and `ScanInfoX` / `ScanInfoY` / `ScanInfoScale` (-1). `Font` is still `"Exo2"`. The signals page still lists signals, the ship row, the compass, and place names, and adds `ScanShowInfo` and `ScanInfoScale`. Added lines have no machine path, no username, no `.pdb`, and no `/tmp`. The wording is American English. The one "organise" hit is the French verb in "Organiser le scanner".

Three existing tests changed, and none of them dropped a check:

- `f11_cards_layout_test.js` removes the two new defaults from the comparison, then still compares the rest of `HZ_SET_DEF` with the 0.43.3 table. The Font strip still requires the literal `"Font":"Exo2"`. A different affliction default would not match the strip and the comparison would fail.
- `scanner_perf_0434_test.js` adds Info to the event walk and leaves it out of the 6-frame list. The planet, bioscan, and frequent-env checks are still there.
- `afflictions_p0_test.js` moved the green/red pair into `hzAfChipCol`. The layout must still call that function, tint the ring with it, and tint the title with it. A layout that stopped coloring the title would fail.

There is no fourth edited expectation. The signals page change is in the HUD and the insert, not in a test that used to pin the old key list. `settings2_round_f_test.js` still requires `ScanShowSignals`, `ScanMaxSignals`, and `ScanShowWorldTags`, and it was not edited.

## 13. Performance against 0.43.4

Section 13 now says footer OK commits the hex field before it saves, that the scanned card is drawn when the pick event is dirty and skipped on the 6-frame poll, and that affliction color is chosen inside the existing chip layout. Those three sentences match the code.

Against the 0.43.4 bar there is no new poll, no new per-frame work, no new UI-thread file read, and no per-row clip. The diff's only `ENTER_FRAME`, `addEventListener`, and `new Sprite` additions are test lines asserting those calls are absent. The scanner still registers one frame listener. Info is one more name in the panel list that already creates a single sprite at init, and the text is taken from the existing pool when the signature changes. A same-target scan completion sets the dirty flag and is drawn on the next event walk, not on the 6-frame poll. `hzAfChipCol` returns a color and allocates nothing. The 60-frame affliction retry that already called `hzAfSync` is unchanged. Hex commit runs only while F11 is applying or while the hex field takes Enter.

## Suites

100 JavaScript files and 11 C++ files, all exit 0. The three new files are `ring_hex_ok_test.js`, `scan_info_test.js`, and `affliction_color_test.js`.
