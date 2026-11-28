# CURSOR REVIEW c054d84

Independent re-review of `c054d84` against `4119149`. This reviewer did not write the code. No product code was edited. The pack was not run. The language gate and the slot-name string were checked with a small program that calls `Load` and `AssignNames` directly. The German leftover was checked by reading the static option array and the copy that `hz51Finish` localizes.

## Verdict

**PASS**

Must-fix: none. P1: none.

## MUST-FIX

None.

## P1

None.

## P2

1. A failed face probe now drops Japanese or Chinese for the rest of the session. `hzSetL10n` calls the existing `hzFontProbe`, which measures the Latin string `WMW` and caches a miss. `hzCjkFont` used to treat that miss as "try `$MAIN_Font`". This commit treats it as "the face is missing", deletes CJK table values, and serves English until the next language reload. The saved INI pick is kept. This only runs when `jaok` or `zhok` is 1. `JP_NB` is not in this repo, so this review could not measure whether that face advances `W` and `M`.

2. The extended-slot name is drawn in the leftover of the tile (`tw - 34` at 9px) with no ellipsis. A long item name clips. Empty slots still say Empty.

---

## Scope

| Item | Value |
|---|---|
| Reviewed commit | `c054d844247205fd961f09fa72bb43ab6a21fe2e` |
| Parent | `4119149daf9961bccb5e34aec1540da4bccffff6` |
| Branch / PR | `cursor/l10n-plan-cf98` / [#16](https://github.com/moragar360/HorizonUI-Starfield/pull/16) |
| Diff | 12 files, `+338 / −34`. No SWF, JSON, or packed movie. |

The new settings functions in `hz51_insert.as` and `horizon_block.as` match (`hz51Copy`, `hz51DropText`, `hz51LangName`, `hz51LangBlocked`, `hzSetL10n`, `hzL10nDropCjk`). `hzQmSetAssign` lives only on the HUD block, next to the other Quick Menu state.

---

## 1. Japanese and Chinese while the game is English

**PASS.**

`GameFontFor` allows `ja` only when the game code is `ja`, and `zh-cn` only when it is `zh-cn`. `Load` maps the game token first (`jp` to `ja`, `zhhans` and `schinese` to `zh-cn`), then applies that gate. A saved Japanese or Chinese pick is left in `overrideCode`. The table that is actually served is English, and the notice says the saved pick needs the game language. An independent `Load` of a tiny `en.json` plus `ja.json` confirmed: override `ja`, game `en`, used `en`, `jaok` 0, `zhok` 0, and the Japanese health string is not in the payload. The same save with game `jp` maps to `ja`, sets `jaok` 1, and applies the overlay. A German override still loads while the game is Japanese.

The DLL does not write the INI. `hzLanguage` is still the settings value (`hzSetLive` / `hzSetCurrent`). Fallback does not replace a saved `ja` or `zh-cn` with `en`. The next launch, once the game language matches, loads that file. `L10nReloadIfLanguage` compares the override the player saved, not the English fallback.

On the HUD, `hzSetL10n` probes `JP_NB Architekt Light Regular` only when `jaok` is 1, and `DFZongYi-GB Otf W5 Regular` only when `zhok` is 1. `hzFontProbe` returns the cached result after the first call. An English game does not probe. If the used code is `ja` or `zh-cn` and that probe fails, CJK values are deleted once and the used code becomes `en`, so `hzL` falls back to the English literal. `hzL10nCjk` is true only when the used code and the probe both say so.

The language list still contains both rows. Without the face, the labels are `Japanese (set the game to Japanese)` and `Simplified Chinese (set the game to Chinese)`. Those strings are ASCII, then passed through the Exo 2 filter, so they do not tofu. `hz51DropPick` returns without writing `hzSetPend` when `hz51LangBlocked` is true, so a click does not select them. With the face loaded, the row keeps the normal English name.

`hzL10nStemCjk` is no longer called. The used-code check in `hzSetL10n` replaced it.

## 2. GROSS + GESPERRT

**PASS.** Not a per-frame allocation.

`hud.option.caps_spaced` in `de.json` is `GROSS + GESPERRT`. The English source is the static `HZ_HDRSTYLE_NAMES` (`CAPS + SPACED`, `TITLE CASE`), passed as `opts` on the Header Style row. `hz51LocArr` writes the translation into the array it is given. The old `hz51Copy` copied the array reference, so the first German draw stored the German words in that static array. A later language had no English key for `GROSS + GESPERRT` and kept it.

`hz51Copy` now copies every top-level array. `hz51Finish` copies each row, then `hz51LocRows` translates the copy. The same pattern covers the other static lists used as options or names (`HZ_TONE_NAMES`, `HZ_FONT_PICK_NAMES`, `HZ_TIME_NAMES`, `HZ_CLOCK_NAMES`, `HZ_TEMP_NAMES`, `HZ_SET_ACCNAMES`, `HZ_FOL_NAMES`, `HZ51_PERF_NAMES`, `HZ31_FONT_OPTS`, `HZ40_OPA_N`, `HZ40_MAR_N`, `HZ_SET_SCRH_N`). A shallow copy of Header Style leaves the static array in German. A deep copy leaves it as `CAPS + SPACED`.

`hz51Draw` still rebuilds the page on every Settings redraw, so the new arrays are allocated then, not on a HUD tick. That redraw already destroys the display list. The extra cost is one small array per option list on the open page. `HZ_SET_KEYS` is still returned by reference for the key-capture row, and nothing writes into it.

`hz51DropText` keeps Language and Font names on the Exo 2 filter. Other dropdowns keep their translation only while `hzL10nCjk` is on, so a Japanese option is not stripped down to a Latin leftover.

## 3. Extended-slot item name

**PASS.** The tile reads the character store, not a placeholder.

`AssignNames` walks slots 13 through 24 (`kExtFirst` through `kMaxSlots`) on the in-memory `g_qmStore`. It emits `slot|name` for a slot whose `formId` is non-zero and whose `name` is non-empty. That `name` is the field `QmAssign` stores from the inventory row, or from the form display name, and the same field `ParseStore` reads back from the character file (`"name"`). Semicolons and pipes in the name become slashes, so they cannot split the record. An independent store with Med Pack in 13, `Cutter;a|b` in 15, a zero form in 14, and a blank name in 16 produced `13|Med Pack;15|Cutter/a/b`.

`hzQmSetAssign` splits that string and stores `hzQmItem[String(slot)]`. The grid loop starts at `n = 13` and looks up `hzQmItem[String(n)]`. The keys match. A missing entry still draws Empty.

The flag `g_qmNamesPush` is set when `QmMarkStoreDirty` sees a store change (assign and stale-clear both call that), when a character file is applied, and when F11 opens. `QmPushNames` exchanges the flag. If it is clear, the HUD tick returns without reading the store. If it is set, it builds the string from memory and invokes `hzQmSetAssign` once. F11 sets the flag and pushes before `hzToggleSettings`, on the same AdvanceFrame path as the other HUD invokes, so the first draw has the names. There is no new timer and no inventory walk.

## 4. Gates, baseline, rules

**PASS.**

| Check | Result |
|---|---|
| Pack gate | `tools/pack.ps1` was not in this diff. It still runs `pack_gate.ps1 -RequireMovies` (trait collision, then compiled ABC when movies exist). |
| 0.44.0.0 | Version files were not edited. File version stays `0.44.0.0`. Schema stays `0.43.5.0`. |
| Rules | New comments name Moragar and 2026-11-28. American English. No profile path, box path, bot name, or `/tmp`. |

## 13. Performance summary (0.43.4 baseline)

| # | Rule | This commit |
|---|---|---|
| 1 | No new per-frame timer or language poll. | Pass. `jaok` / `zhok` are decided in `Load`, which runs at startup and on a Language reload. The HUD probe is inside `hzSetL10n`, once per payload, and cached. |
| 2–6 | L10n push, no UI-thread font I/O, hash lookups, no extra Invoke, no tick clip churn. | Pass. One `hzSetL10n` per generation. The name push is one Invoke when the flag is set, not every frame. |
| 7–9 | F11 redraw, CJK per string, no new tick scan. | Pass. Option arrays are copied on the F11 page rebuild. `hzL10nDropCjk` runs only inside `hzSetL10n` when the probe missed. |
| 10 | Quick Menu stays edge-driven. | Pass. Names are pushed on store load, assignment change, and F11 open. The tick only exchanges `g_qmNamesPush`, the same latch as `hzQmSetConflict`. |
| 11–12 | Watch, anything that cannot meet the bar. | Pass. Unchanged. |
| 13 | Resolve the covering face once. | Pass. `hzFontApply` was not edited. The plan's section 13 names the game-language gate and the one probe. |

Pass versus 0.43.4.
