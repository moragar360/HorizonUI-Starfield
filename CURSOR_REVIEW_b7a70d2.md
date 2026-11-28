# CURSOR REVIEW b7a70d2

Independent review of the `1222d2e` FAIL items. This reviewer did not write the code. No product code was edited. The font SWF was parsed. The pack was not run.

## Verdict

**PASS**

The four FAIL items from `1222d2e` are closed in the committed tree. Exo 2 Regular, SemiBold, and Bold in `fonts_horizon.swf` are 364 glyphs and the same code set. Every glyph used by the six Latin JSON files, plus the ActionScript chrome marks and the Orbitron substitutes, is in each offered face at all three weights. German and Polish now offer Exo 2, so the default stays Exo 2. Setting Details no longer say Polish Orbitron draws Exo 2. The personal SWF path is gone. `tools/pack.ps1` cannot finish without the trait test and the compiled-ABC check.

## MUST-FIX

None.

## P2

1. **The coverage check reads Regular slots only** (ids 1, 7, 10, 13). This SWF’s Exo 2 SemiBold and Bold match Regular exactly, and the pack replaces ids 1–3 in one ffdec call. A later replace that updated only id 1 would still pass `--check`.
2. **`--check` does not read the `imp/` copies.** All 13 ActionScript files that carry `HZ_FONT_COVER` match today. The movies are compiled from `imp/`. A hand edit there would not fail the font check.
3. **`tools/build_favorites.sh` still importScripts without `pack.ps1`.** The gate is mandatory inside `pack.ps1`. A favorites-only rebuild can skip it. Scope movies are not in the ABC file list.
4. **`tools/build_fonts_horizon.ps1` still defaults ffdec and a JRE to two machine paths.** They fail closed when missing. They are not a user-profile path. The `l10n_g` profile path is gone.
5. **The “788,211 → 869,809” delta is not in git.** This commit adds the SWF. The file on this commit is 869,809 bytes. The old size is the pack log, not a parent blob.

---

## Scope

| Item | Value |
|---|---|
| Reviewed commit | `b7a70d2aaca6e4cd3d98101162936819a110e0af` |
| Parent | `1222d2eb4c0224e9b5f4773a1c554cda2e65e4ec` |
| Branch / PR | `cursor/l10n-plan-cf98` / [#16](https://github.com/moragar360/HorizonUI-Starfield/pull/16) |
| Closes | `CURSOR_REVIEW_1222d2e.md` must-fix 1–4 |

41 files, `+913 / −70`, plus `fonts_horizon.swf` (869,809 bytes). No DLL. No game. No pack run here.

---

## 1. Exo 2 embed and coverage read-back

**PASS** (P2 #1, #5).

Parsed the committed SWF with a DefineFont3 walk, not the coverage test’s pass/fail wrapper.

| id | Name in the SWF | Glyphs |
|---|---|---|
| 1 | Exo 2 Regular | 364 |
| 2 | Exo 2 SemiBold | 364, same codes as id 1 |
| 3 | Exo 2 Bold | 364, same codes as id 1 |
| 7–9 | Saira Regular / SemiBold / Bold | 680 each |
| 10–12 | Orbitron Regular / SemiBold / Bold | 255 each |
| 13–15 | Titillium Web Regular / SemiBold / Bold | 416 each |

`fontconfig_horizon_families.txt` maps `$Horizon_Font` to `Exo 2 SemiBold`, plus Regular and Bold, and the same three weights for Saira, Orbitron, and Titillium Web. All 12 names exist as DefineFont3 names. Ids 1–3 are still Exo 2. That is the lookup the HUD uses. It is not a trait-slot clash.

Latin glyphs, counted from the six JSON files plus the compass middot and degree, then checked on Regular, SemiBold, and Bold. Orbitron uses the committed substitutes (·→•, „ « » → `"`):

| Language | Offered on all three weights |
|---|---|
| en, de, fr, es, es-mx | Exo 2, Saira, Orbitron, Titillium Web |
| pl | Exo 2, Saira, Titillium Web. Orbitron misses Ąą Ćć Ęę Łł Ńń Śś Źź Żż on all three weights |

`font_embed_codes.json` matches SWF ids 1, 7, 10, and 13. `font_cover.json` and every `HZ_FONT_COVER` (including `imp/`) are `en/de/fr/es/es-mx/zh-cn = 15`, `pl = 11`. German „ and the 16 Polish letters are in Exo 2, so `Font=Exo2` stays the live face.

`tools/build_fonts_horizon.ps1` instantiates the OFL faces, runs `subset_exo2.py`, ffdec-replaces ids 1–3, then runs `build_font_coverage.js --swf <new> --check` unless `-Update` is set. `--check` exits 1 when the snapshot, `font_cover.json`, or the five block bitmasks disagree with that SWF, when Exo 2 is missing for a Latin language, or when Polish still offers Orbitron. `pack.ps1` calls that script and throws on a non-zero exit. Without `-Update` the new SWF is checked and not copied back; the file in git is the one this review parsed.

`subset_exo2.py` refuses to subset if the source Exo 2 TTF lacks a Latin JSON glyph, „, or a Polish letter. It does not add CJK.

---

## 2. Setting Details

**PASS.**

All 7 JSON `settings.details.FontFace` strings, and the English fallback in `horizon_block.as` and `hz51_insert.as`, now say Exo 2 is the default for English, German, French, Spanish, and Polish; a saved face the language cannot draw keeps the setting and uses Saira, then Titillium Web; Polish does not offer Orbitron. The old “Polish Orbitron draws Exo 2” sentence is gone. en.json is American English. zh-cn still says Simplified Chinese uses the game face and Exo 2 has no Chinese characters.

---

## 3. Personal path

**PASS** (P2 #4).

`tests/lib/swf_font.js` `findSwf` is `HORIZON_FONT_SWF` or `Interface/HorizonUI/fonts/fonts_horizon.swf`. No `C:\Users`, no `l10n_g`, no `rschr` / `HUSD` in the new tools. Two machine defaults remain in `build_fonts_horizon.ps1` (ffdec under `C:\HorizonUI\tools`, and a JRE path).

---

## 4. Pack gate

**PASS** (P2 #2, #3).

`tools/pack.ps1` always calls `pack_gate.ps1 -MovieDir ... -RequireMovies`. An empty or missing movie directory throws before a success line. The gate runs `tests/as_trait_collision_test.js`, whose walker no longer skips `imp/` (it still skips `HUDMenu_1*`). Then `tools/dump_abc_traits.cjs --dir` requires these packed movies: `hudmenu.gfx`, `hudmenu_lrg.gfx`, `favoritesmenu.swf` and `_lrg`, `monoclemenu.swf` and `_lrg`, `hudmessagesmenu.gfx` and `_lrg`, `dialoguemenu.swf` and `_lrg`. A missing file exits 1. Any class with a slot or const and a method, getter, or setter of the same name exits 1. HUDMenu must have slot `hzMid`, method `hzDot`, and must not have slot `hzDot`.

This review did not compile movies, so the ABC parser was not executed on a packed HUD. The fail-closed paths are in the script `pack.ps1` actually calls.

---

## 5. Chinese (Option A)

**PASS.**

zh-cn JSON has 778 CJK codepoints. Exo 2 Regular contains none of them. The ActionScript diff does not touch `hzCjkFont` or the DFZongYi probe. Coverage for zh-cn stays bits 15 for the Latin overlay only. No CJK font was embedded.

---

## 6. Secrets and English

**PASS** (P2 #4).

No bot names, profile paths, `.pdb`, or `/tmp` in the new hunks. The new English details sentence uses “uses” and “setting”, not British spellings.

---

## 13. Performance summary (0.43.4 baseline)

| # | Rule | This commit |
|---|---|---|
| 1 | No new per-frame timer, `ENTER_FRAME`, or language poll. | Pass. Runtime diff is the coverage bitmask (`de` 14→15, `pl` 10→11) and the details sentence. |
| 2 | L10n push on movie load / Favorites open / F11 OK. | Pass. Unchanged. |
| 3 | No UI-thread file I/O. | Pass. The SWF is a FontLib loaded by the game at startup. The HUD still does not read `font_cover.json` or a TTF. |
| 4 | `hzL` / `hzLt` stay hash lookups. | Pass. |
| 5 | No extra Invoke on ticks. | Pass. |
| 6 | No clip churn for string resolution. | Pass. Set-text still reads `hzFontLive`. |
| 7–11 | F11 index, language OK, CJK probe, Quick Menu, watch ticks. | Pass. Unchanged. |
| 13 | Resolve the covering face once, and again only when Language or Font changes. | Pass. Same call sites. For `de` and `pl`, `Font=Exo2` now hits the Exo 2 bit, so the live face is Exo 2 instead of Saira. That compare is still one bitmask read at apply time. |

Pass versus 0.43.4. The extra SWF bytes are load-time FontLib data, not a HUD tick.
