# CURSOR REVIEW 1222d2e

Independent review. This reviewer did not write the code. No product code was edited. No pack was built. Host tests passing is not treated as proof.

## Verdict

**FAIL**

The one FONT dropdown, the once-per-apply cache, the F11 header math, and leaving scanner `$` tokens alone match the claims. The must-check does not: the next pack will not embed a full Exo 2, and the coverage table will stay the current Latin-1 snapshot. German and Polish therefore keep `Font=Exo2` in the INI and draw Saira. The OFL Exo 2 TTF already covers both languages. That is the face the user wants as the default wherever it can be drawn.

## MUST-FIX

1. **The next pack does not embed full Exo 2, and coverage is not regenerated from a new embed.** `tools/instantiate_ofl_fonts.py` only writes twelve static TTFs into a directory the caller passes. Nothing in the repo calls it. Nothing runs ffdec-replace on FontLib ids 1-3. `tools/build_font_coverage.js` reads the committed `font_embed_codes.json` snapshot. It does not read a SWF the pack just wrote, and no pack script calls it. `HZ_FONT_COVER` is spliced from that snapshot (`de` bits 14, `pl` bits 10). A later hand edit of `fonts_horizon.swf` would not change the HUD table. `tests/font_coverage_test.js` currently requires the hole (`packed Exo 2 Regular is missing Polish`, `packed Exo 2 is missing German „`) and only compares the snapshot to a SWF when one happens to be on disk. Wire the pack so it instantiates the OFL faces, replaces FontLib ids 1-3, dumps the new DefineFont3 codes, reruns coverage, and then offers Exo 2 for `de` and `pl`. Until that lands, Exo 2 is not the default for those languages.

2. **Setting Details in all 7 JSON files say Polish Orbitron draws Exo 2.** Live fallback is Saira, then Titillium Web. Packed Exo 2 is hidden for Polish (16 letters) and for German (U+201E). The F11 row note is the Saira sentence. The long `settings.details.FontFace` paragraph is the old story. Update it to the live face, and mention that German Exo 2 is hidden on the current embed.

3. **Remove the local build path from `tests/lib/swf_font.js`.** `findSwf` hardcodes a `C:\Users\...\build\l10n_g\swf\fonts_horizon.swf` path. This commit added it. `HORIZON_FONT_SWF` is already the override. No personal paths in the tree.

4. **The next pack has no trait-collision or compiled-ABC gate.** This commit adds no `.swf` or `.abc` (the claim "no new packed HUD ABC" is true). No pack script runs `tests/as_trait_collision_test.js` or checks the ABC after `-importScript`. The `hzDot` crash was a compile-into-the-movie failure host JS cannot see. The next pack must run that check on the files it actually compiles, including `imp/` hosts, before the SWF is shipped.

## P2

- Header fit was measured with source TTF advances, not Scaleform `textWidth`, and Chinese was not measured on DFZongYi. At the 1260 cap and the 1000 floor the strings fit; that is not an in-game pass.
- `hzFontText` still keys off `hzFontLive == "Orbitron"` even when FontFace is 0/2/3 and `Font=` was left behind. Game font can then lose „ / « / ».
- `font_family` row is gone. The details paragraph above is the leftover that still lies.

---

## Scope

| Item | Value |
|---|---|
| Reviewed commit | `1222d2eb4c0224e9b5f4773a1c554cda2e65e4ec` |
| Parent | `6ba38c96bec1e6f6b608d2f16a65b38255807471` |
| Branch / PR | `cursor/l10n-plan-cf98` / [#16](https://github.com/moragar360/HorizonUI-Starfield/pull/16) |
| In-game context | l10n_g: Polish tofu on packed Exo 2; French F11 header had clipped |

43 files, `+1310 / −268`. No DLL, no SWF, no gfx in the diff. Review file only in this commit. No game.

---

## 1. One FONT dropdown and old INIs

**PASS.**

`HZ_FONT_PICK_IDS` is `Game, Exo2, Saira, Orbitron, Titillium, Roboto, Semi`. APPEARANCE > TYPE has one row, `k: "FontFace"`, label `FONT`. There is no second Font-family row. `font_family` is gone from all 7 JSON files.

`hzFontPickId`: FontFace 0 → Game, 2 → Roboto, 3 → Semi, 1 → normalized `Font=`. `hzFontPickApply` writes FontFace 1 and `Font=` for the four families. Game / Roboto / Semi write FontFace only and leave `Font=` so a later family pick can restore it. Default remains `FontFace=1` and `Font=Exo2` in `HorizonUI.default.ini`.

Hidden saved choice: `hz30FontRows` keeps `savedPick` in `vals` even when `hzFontCovered` is false. `hzSetRowVal` returns `hzFontPickCur()` (the token), not the raw FontFace int. `hzSetListIdx` matches that string. Uncovered Orbitron or Exo 2 therefore paints its own name, not index 0. Game and Semi stay offered with no pack.

---

## 2. Fallback, INI kept, resolve once

**PASS** (the resolve rule). The face it resolves to for `de`/`pl` is must-fix 1, not a per-frame bug.

`HZ_FONT_FALLBACK` is `Saira, Titillium, Exo2, Orbitron`. `hzFontFamLive` returns the saved family when the bitmask offers it, otherwise the first covering fallback, otherwise `"Saira"`. It does not write `hzFontFam` or the INI.

`hzFontFamLive` is called only from `hzFontApply`. HUD call sites:

- end of INI apply (config load)
- `hzSetL10n` after `used` is stored
- `hzSetLive` only when FontFace, Font, or Language actually changed

Comms, dialogue, scanner, and quick menu do the same: `*FontApply` from their INI-text handler and from `*SetL10n`. `*FontText` and `*FontHorizonBase` read `*FontLive`. They do not call `*FontFamLive`.

`hz30FontRows` calls `hzFontCovered` while F11 is building the list. That is a bitmask compare on an already-filled const, not a second resolve of the live face, and not a HUD tick.

English note: `hz51FontUnavailNote` is `hzLt("Not available for this language.")` plus a space plus `hzLt("Using {font}.")` with the live name from `HZ_FONT_FAM_NAMES`. For Saira that is `Not available for this language. Using SAIRA.` All 7 JSON files have both keys. en.json is American English (`Using {font}.`). The diff adds no colour/favour spellings.

---

## 3. Polish tofu and whether the next pack fixes Exo 2

**FAIL.** Must-fix 1 and 2.

Independent `font_cover.compute` on this tree (DefineFont3 snapshot vs source TTF, not the test's pass/fail wrapper):

| Face | de embed miss | de TTF miss | pl embed miss | pl TTF miss |
|---|---|---|---|---|
| Exo 2 | 1 (U+201E „) | 0 | 16 (Ąą Ćć Ęę Łł Ńń Śś Źź Żż) | 0 |
| Saira | 0 | 0 | 0 | 0 |
| Orbitron | 0 after punct sub | 0 | 16 | 16 |
| Titillium Web | 0 | 0 | 0 | 0 |

Exo 2 Regular in the snapshot is 209 glyphs. The source variable TTF has „ and Latin Extended-A. Orbitron's TTF does not have the Polish letters, so hiding Orbitron for Polish stays correct even after a full Exo 2 embed.

`instantiate_ofl_fonts.py` instances Exo 2 / Saira / Orbitron at weights 400/600/700 and copies Titillium Web statics. It does not open a SWF. No other file calls it. No script ffdec-replaces ids 1, 2, or 3. Coverage generation is a manual `node tools/build_font_coverage.js` against the old snapshot. The next pack, as the repo is wired, ships the same Latin-1 Exo 2 and the same `HZ_FONT_COVER`. German and Polish default text stays Saira.

`docs/localization/LOCALIZATION_PLAN.md` still says FontFace 1 must remain the Exo 2 look for `de` and `pl`, and also says the packed face is Latin-1 until a replace that the pack does not perform.

---

## 4. F11 top bar

**PASS** on the layout math. Not an in-game proof.

`hz51HeadSlots` puts the title at the left (340), search at the center (`HZ51_FIND_W` 176), Compact then Arrange packed from the right. Labels go through `hz51FitHeadLab`: measure with one hidden TextField at the live face, shrink from 11px down to 8, then ellipsize. F11 draw only.

`hz51Fit` caps width at 1260 and will not go below 1000 when `visibleRect` is usable. The host test reimplements that math. Independent run of the same math on `hud.hud_label` (the key `hzLt` hits: `settings.ui` has no such key, `hud.hud_label` does, and `ui.hud_label` matches it) for 7 languages × 4 OFL faces × tabs 0 and 2, at 1260 and at 1000: 0 overlaps, 0 ellipses. French Exo 2 at 11px: `MODE COMPACT (BANDES)` is 134px, full string, search stays at x=542 width 176. That is the clip that used to eat the French header, on paper.

Caveat: advances are source TTF units, not Scaleform `textWidth`. Chinese was measured on Exo 2 (about 55px for the compact label), not on DFZongYi. Short enough that a heavier CJK face still fits the 280px cap, but this VM did not draw it.

---

## 5. Scanner SOCIAL / OUTPOST / SURFACE MAP

**PASS.**

Vanilla `MonocleMenu` still constructs `ButtonBaseData("$SOCIAL")`, `ButtonBaseData("$OUTPOST")`, and `ButtonBaseData("$SURFACE MAP")`. The `1222d2e` diff does not touch those lines. Horizon does not translate them. `SOCIAL SKILLS` in `hzs_block.as` is a Horizon section title, not those button tokens.

---

## 6. No new packed HUD ABC

**PASS** for this commit's diff. Must-fix 4 for the next pack.

Diff has no `.swf`, `.abc`, or `.gfx`. `tests/lib/swf_font.js` is a reader, not a movie. Nothing in `tools/` runs `as_trait_collision_test.js` after importScript.

---

## 7. JSON, English, secrets

**PASS** on keys and American English. **FAIL** on the local path (must-fix 3) and the stale details sentence (must-fix 2).

All 7 files drop `font_family` / `FONT FAMILY` and add `using_font`. en.json `_meta.notes` still says American English. No `HUSD`, `.pdb`, or `/tmp` in the hunks. The new `findSwf` candidate is a personal Windows build path.

---

## 13. Performance summary (0.43.4 baseline)

| # | Rule | This commit |
|---|---|---|
| 1 | Insert/draw add no per-frame timers. No new `ENTER_FRAME`, `setInterval`, or language poll. | Pass. Existing `hzPbFrame` is unchanged. Font resolve is not on that listener. |
| 2 | L10n push on movie load / Favorites open / F11 OK language change. | Pass. `hzSetL10n` / module `*SetL10n` call `*FontApply` once per payload. |
| 3 | No UI-thread file I/O. | Pass. No TTF, SWF, or `font_cover.json` read at runtime. |
| 4 | `hzL` / `hzLt` stay hash lookups. | Pass. Note strings are two lookups plus a `{font}` replace. |
| 5 | No extra Invoke on HUD / scanner / QM ticks. | Pass. |
| 6 | No clip churn for string resolution. | Pass. Set-text reads `hzFontLive`. Header measure TextField is F11-only and reused. |
| 7 | F11 search index on open / drop on close. | Pass. |
| 8 | Language override on F11 OK. | Pass. `hzSetLive` sets `fontDirty` when Language changes; the stamp calls `hzFontApply` again after `used` updates. |
| 9 | CJK probe on set-text only. | Pass. Unchanged Option A. |
| 10 | Quick Menu edge-driven. | Pass. `hzqFontApply` on INI text and `hzqSetL10n`. |
| 11 | Watch / vitals ticks do not call `hzL` or re-resolve coverage. | Pass. |
| 13 | Effective font resolved once after config + language, and only again when F11 Language or Font is applied. | Pass for the call graph. The resolved face for `de`/`pl` is Saira because the table is the old embed (must-fix 1). |

Pass versus 0.43.4 on idle cost. Fail on the shipped default face for German and Polish.
