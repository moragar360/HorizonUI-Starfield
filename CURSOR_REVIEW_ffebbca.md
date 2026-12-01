# CURSOR REVIEW ffebbca

Narrow re-review of `0183015..ffebbca` on `cursor/l10n-plan-cf98`. One commit, `ffebbca`. This reviewer did not write the code. No product code was edited. The pack was not run. The production function was run here, and then every suite in `tests/` was run. A passing suite was not the proof.

## Verdict

**PASS**

Must-fix: none.

P2: none. The empty-color bug and the two P2s from `0183015` are fixed. Leftover wording is left for release prep.

## Empty color

`hzObjRingHexTake` trims the value. An empty result sets `hzObjRingHex` to -1. A six-digit color is stored. Any other non-empty value, including `#GG0000`, leaves the field alone. The function does not read or write `hzAccentHex`.

The ini case `objectringcustomcolor` calls it. `hzOnIni` already trims the value, and the helper trims again, so a whitespace-only value is empty. `hzSetLive` calls the same helper when the key is present. Apply, Restore, and Undo set `hz37Refresh` and call `hz37Load(1)`. That reads the file through `hzOnIni`, then builds the current snapshot from the field and passes it to `hzSetLive`. After an empty re-read the snapshot is `""`, so the second call stays at -1. The writer emits `ObjectRingCustomColor=` when the field is -1, so the old color is not written back. `#GG0000` keeps `#FF8800`, and the save writes `#FF8800`.

The production bodies of `hzParseHex`, `hzObjRingHexTake`, and `hzHex` were run on that sequence: accept `#FF8800`, empty ini, spaces, `#GG0000`, clear, then the Apply/Restore/Undo order. The field ended at -1 and the save string was empty. `#GG0000` left `0xFF8800`. `settings2_qmreach_test.js` compiles those same bodies and checks `#FF8800`, then empty, then spaces, then `#GG0000`, plus the two call sites.

## The two P2s

Section 13 now says scanner names are measured on the pooled field (`numLines` and `textHeight`) when the card content changes, with no scratch clip and no per-frame measure. It says Weapon drawn only follows the reticle the crosshair event already delivered, that a weapon reticle counts while the HUD crosshair is off, that unarmed does not, and that there is no weapon poll. It says an empty `ObjectRingCustomColor` clears to the built-in accent and that `#GG0000` keeps the last good color.

`INI_REFERENCE_CHANGES_0440.md` records the same three facts. The custom-color comment there matches `default.ini` and the `hzBuildIniText` line.

The afflictions scan now skips a line only when that line's start offset sits inside `hzRingPaint`. A copy of `getChildAt` placed after the function is still in the scanned text. The two `getChildAt` lines inside the painter are inside the span. The rest of the added-line ban is unchanged.

## No regression

The diff is the helper, the two call sites, the comments, section 13, the INI reference, and the two tests. No new `ENTER_FRAME`, timer, poll, or UI-thread file read. The helper runs on the ini load and on `hzSetLive`, not on a tick. The window ring call is not in the diff. The added lines have no machine path, no username, and no `.pdb` path.

Every suite was run from this commit: 97 JavaScript files and 11 C++ files. 108 passed, 0 failed. That includes the quick-menu reach suite (138 expects) and the afflictions scope check.

## Left for release prep

The F11 hex commit still treats an empty buffer as invalid and restores the previous digits, the same way Accent does. It does not call `hzObjRingHexTake`. Clearing is the re-read of an empty key. The Setting Details text still says an incomplete color keeps the last good one, and does not say an empty value clears.

## Scope

| Item | Value |
|---|---|
| Reviewed commit | `ffebbcaf609bf2a34f8e5402c3129e6bbba23bc9` |
| Range | `0183015bcc19d954de71dbeded4ed0a94e8a9d97..ffebbcaf609bf2a34f8e5402c3129e6bbba23bc9` |
| Branch / PR | `cursor/l10n-plan-cf98` / [#16](https://github.com/moragar360/HorizonUI-Starfield/pull/16) |
| Diff | 8 files, `+86 / −22` |
