# CURSOR REVIEW 1870885

Independent review of `1870885` against `b7a70d2`. This reviewer did not write the code. No product code was edited. The pack was not run. Widths below are glyph advances read from the committed `fonts_horizon.swf` Bold faces (DefineFont3 ids 3, 9, 12, 15), scaled from the twip em (ascent 20460). Titillium Bold “ARRANGE CARDS” at 11px is 82.12px in the SWF and 82.16px in `TitilliumWeb-Bold.ttf`. The host layout test was not used as proof.

## Verdict

**FAIL**

The Latin Arrange button is fixed at the default text scale, the bar is the same shape on every tab, the offset shadow is gone, the file version is 0.44.0.0, and all ten tables have 1730 keys. The new width function does not measure the font Japanese actually draws, so the Arrange label clips again on the language this commit adds.

## MUST-FIX

1. **Japanese Arrange is measured in Exo 2 and drawn in the game’s Japanese face.** `hz51StrW` calls `hzFontName`. That function switches to a CJK face only when `DFZongYi-GB` probes, which is the Chinese FontLib. `hz51T` / `hzWT` draws with `hzCjkFont`, and for `ja` that prefers `JP_NB Architekt Light Regular`, with letter spacing forced to 0. Exo 2 Regular contains 0 of the 665 Japanese codepoints in `ja.json`. Missing embed glyphs measure near empty, so the button stays at the 88px floor. The scanner label is `スキャナーを配置` (9 characters). At 11px on a full-width game face that is about 99px of ink inside an 80px field. Chinese still matches its own path, because a Chinese game loads `DFZongYi` and both sides use it.

## P1

1. **Text scale 0.90 and 0.95 measure one pixel smaller than the draw.** `hz51StrW` uses `round(11 * hzTextScale)` (10 at 0.90). `hzWT` then applies `minPx` and draws at 11. With Scaleform’s usual `textWidth` (letter spacing not included; `hzTW` adds it, this measure does not), French Exo 2 Bold `DISPOSER LE SCANNER` fits at scale 1.0 by about 3px and clips by about 9px at 0.90. The same clip shows up for en, de, es, es-mx, it, pl, and pt-br on Exo 2, Saira, Orbitron, and Titillium Bold. Default scale 1.0 does not clip.
2. **The 1000px F11 floor can overlap.** The old shrink-to-fit is gone. Search stays centered. At 1260 the narrowest Latin gap is still about 130px (Orbitron, Spanish). At 1000, Orbitron plus `ORGANIZAR TARJETAS` has about 1px of clearance when letter spacing is omitted from `textWidth`, and overlaps the search by about 25px when spacing is included.

## P2

1. **`tools/subset_exo2.py` still scans only en, de, fr, es, es-mx, and pl.** Italian and Portuguese glyphs are already in the shipped faces (zero misses on Regular and Bold). A later Exo 2 rebuild from that script can drop a new Italian or Portuguese mark.
2. **Setting Details still say Exo 2 is the default for English, German, French, Spanish, and Polish.** Italian and Portuguese also offer it (bits 15). The Italian and Japanese help strings translate `$Horizon_Font` and `$EMPTY SLOT` into words. pt-br keeps the tokens. Nothing in the ActionScript reads those help keys as format tokens. `{0}` placeholders match English in all ten files.
3. **`hz51Draw` still says last modified 2026-11-27.** The shadow removal is in this commit. Author on the commit and on the new JSON `_meta` blocks is Moragar.

---

## Scope

| Item | Value |
|---|---|
| Reviewed commit | `18708858501531000cbf8d0ba8f682ebbf8d7f09` |
| Parent | `b7a70d2aaca6e4cd3d98101162936819a110e0af` |
| Branch / PR | `cursor/l10n-plan-cf98` / [#16](https://github.com/moragar360/HorizonUI-Starfield/pull/16) |
| Diff | 54 files, `+5660 / −192`. No new SWF, DLL, or packed movie. |

---

## 1. Arrange width

**FAIL** (must-fix 1, P1 #1 and #2).

`hz51HeadSlots` no longer caps the button at 220 or ellipsizes. Width is the longer of `ARRANGE CARDS` and `ARRANGE SCANNER`, measured with face `bd`, size 11, letter spacing 1.2, plus 36px, and at least 88px. The field is `arrW - 8`, centered. Compact uses the short bar label, face `bd`, letter spacing 0.8, plus the switch slot.

At text scale 1.0, Bold advances, letter spacing added on the draw side only:

| Language | Wider label | Exo 2 Bold slack inside the field |
|---|---|---|
| en | ARRANGE SCANNER | fits |
| de | SCANNER ANORDNEN | fits |
| fr | DISPOSER LE SCANNER | about +3px (tightest Latin Exo 2) |
| it | DISPONI SCANNER | fits |
| es / es-mx | ORGANIZAR TARJETAS | fits |
| pl | ROZMIEŚĆ SKANER | fits |
| pt-br | ORGANIZAR ESCÂNER | fits |

Saira, Orbitron, and Titillium Bold also fit those Latin labels at scale 1.0. Search `x` is `round((1260 - 176) / 2)` = 542. Nothing overlaps the search or the 340px title cluster at 1260.

`tests/f11_header_layout_test.js` measures source TTF advances at 11px with no letter spacing and no text scale, and it loads Titillium Regular, not Bold. It cannot see the Japanese font split or the 0.90 clip.

## 2. Compact label

**PASS.**

The bar reads `settings.chrome.compactBar` (`COMPACT` in English). The setting name stays `COMPACT MODE (STRIPS)` / `KOMPAKTMODUS (LEISTEN)` / `MODE COMPACT (BANDES)` / `MODALITÀ COMPATTA (STRISCE)` / `MODO COMPACTO (BARRAS)` / `コンパクトモード（帯）` / `TRYB KOMPAKTOWY (PASKI)` / `MODO COMPACTO (FAIXAS)` / `紧凑模式（细条）`. The short labels are `COMPACT`, `KOMPAKT`, `COMPATTO`, `COMPACTO`, `コンパクト`, `紧凑`.

## 3. Same bar on all 5 tabs

**PASS.**

`hzSetTab != 4` is gone. Arrange, Compact, and the search box are laid out from the same function on every tab. The scanner tab changes the Arrange words to `ARRANGE SCANNER`. The box width is the max of both labels, so the boxes do not move.

## 4. Shadow strip

**PASS.**

`hz51Draw` no longer paints a black round rect at y=12. The body fill is the panel at (0, 0). That was the 12px band under the window.

## 5. Version 0.44.0.0

**PASS.**

File version is `0.44.0.0` in `src/hz_version.h` (`HZ_FILE_VERSION_STR`, minor 44, patch 0), both `set_version` calls in `xmake.lua`, the FOMOD name and `info.xml`, the `HorizonUI.default.ini` header, `HZ_BUILD`, `HZS_VERSION`, `HZP_VERSION`, `HZP_BUILD`, and `HZC_BUILD` (source and the `imp/` copies the stamp list names). F11 shows that build, or the DLL file version when the DLL passes one.

The settings schema stays `0.43.5.0`: `HZF::kVersion` in `src/main.cpp`, `HZ_VERSION` in `horizon_block.as`, and `Version=` in `preset/HorizonUI.moragars-choice.ini`. Remaining `0.43.5` hits are comments, the changelog’s older section, and that schema. No user-visible `0.43.5` was left on a movie stamp.

## 6. Ten languages

**PASS** (P2 #2).

Files: `en`, `de`, `fr`, `it`, `es`, `es-mx`, `ja`, `pl`, `pt-br`, `zh-cn`. Each flattened table has 1730 keys, none missing, none extra. `es-419` maps to `es-mx`. `zh-hans` / `zhhans` map to `zh-cn`. `jp` maps to `ja`. There is no separate `es-419.json` or `zh-hans.json`.

`{…}` placeholders match English in every file. No `%s` drift. Italian, Portuguese, and Japanese are translated (Italian health is `SALUTE`, Portuguese `SAÚDE`, Japanese `体力`). Identical leftovers are font names, language names, and debug tokens, not English sentences. Japanese has 1654 strings with kana or kanji and no long Latin sentence that differs from English.

Coverage, from the SWF code tables, Regular and Bold, Orbitron substitutes applied: Italian and Portuguese miss nothing in Exo 2, Saira, Orbitron, or Titillium Web. Polish still misses the 16 letters on Orbitron only, and the bitmask stays `pl = 11` (Orbitron hidden). Every other language, including `it`, `pt-br`, `ja`, and `zh-cn`, is bits 15. zh-cn still has 778 CJK codepoints and Exo 2 contains none. Japanese draw uses `JP_NB` when it probes, then `DFZongYi`, then `$MAIN_Font`. `hzHasCjk` now includes hiragana, katakana, and the small-kana block. No CJK face was embedded.

## 7. Gates, secrets, English

**PASS** (P2 #3).

`tools/pack.ps1` still calls `pack_gate.ps1 -RequireMovies`, which runs the trait-collision test (including `imp/`) and `dump_abc_traits.cjs`. This commit adds no packed movie, so the ABC parser was not run on a new HUD. The ActionScript diff adds no `private var`. `hz51StrW` does not shadow a function.

No profile path, box path, bot name, or `/tmp` in the diff. The Portuguese word `TODOS` is “all”, not a marker. New user-facing English (“the dark band under the panel is gone”, “Italian, Brazilian Portuguese, and Japanese”) is American. Commit and JSON `_meta` author are Moragar.

## 13. Performance summary (0.43.4 baseline)

| # | Rule | This commit |
|---|---|---|
| 1 | No new per-frame timer, `ENTER_FRAME`, or language poll. | Pass. `hz51StrW` runs only from `hz51HeadSlots`, which runs from `hz51Draw` / `hzSetDraw`. Callers are F11 open, keys, apply, and typography apply. Not the HUD tick. |
| 2 | L10n push on movie load / Favorites open / F11 OK. | Pass. Three more language files. No new poll. |
| 3 | No UI-thread file I/O. | Pass. Coverage is still the compiled bitmask. |
| 4 | `hzL` / `hzLt` stay hash lookups. | Pass. The short Compact label is one `hzL`. |
| 5 | No extra Invoke on ticks. | Pass. |
| 6 | No clip churn for string resolution. | Pass. One reused measure field, F11 redraw only. A redraw measures the two Arrange labels and Compact four times (head, compact, arrange, and one more caller). That is not a tick. |
| 7–11 | F11 index, language OK, CJK probe, Quick Menu, watch ticks. | Pass. The CJK probe grew by the kana ranges. Still per string at set-text, not per frame. |
| 13 | Resolve the covering face once. | Pass. `hzFontApply` is unchanged. `it` and `pt-br` hit the Exo 2 bit. |

Pass versus 0.43.4. The extra work is TextField measurement while F11 is being redrawn.
