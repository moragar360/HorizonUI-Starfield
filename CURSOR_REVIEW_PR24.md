# CURSOR REVIEW PR 24

Independent review of draft pull request #24, head `c8e4e9bfb8c15f1cf2a5c5e91297d9f33f2c5737` on `cursor/license-compliance-0440-d846`. Base is `main` at `bbfa413`. Two commits: `62ea409` and `c8e4e9b`. The commit author is Moragar. This reviewer did not write the code. That branch was not pushed to, merged, tagged, or released.

## Verdict

**PASS**

MUST-FIX: none.

The sections below describe `c8e4e9b` only. The re-review at the end covers `e083001`, `39a5b47`, and `0634ee8`.

## 1. License texts

`packaging/notices/COMMONLIBSF-COPYING` and `COMMONLIBSF-EXCEPTIONS` are byte-exact copies of `COPYING` and `EXCEPTIONS` from CommonLibSF `9d090c4c521f4f2c1aa00bb05923c380d47ae596`. SHA256 `f817886ee6bb65ed3098a7987b1e9781653d15c71f85589ce0d2af663c66d373` and `649272d176502ce31cd1314810f4b27035bf08417b4f09c6a2971d13ea4a7aba`.

`OFL-Roboto.txt` starts with `Copyright 2011 The Roboto Project Authors (https://github.com/googlefonts/roboto-classic)` and the SIL Open Font License 1.1 text dated 26 February 2007. That license body matches the Exo 2, Saira, Orbitron, and Titillium Web `OFL.txt` files in the repo.

`THIRD-PARTY-NOTICES.txt` names spdlog 1.16.0 and includes the MIT grant from that tag's `LICENSE` (copyright 2016 Gabi Melman through the disclaimer). It names commonlib-shared `9fbb74d628134ab4ea3a3cf5c0ed3f7eeabbd01d`, which is the gitlink inside that CommonLibSF commit. commonlib-shared's `LICENSE` and `EXCEPTIONS` at that commit match this repo's `LICENSE` and `EXCEPTIONS`. The CommonLibSSE historical MIT text matches `res/license/commonlibsse` at the same CommonLibSF commit, including the "CommonLibSSE and its variant CommonLibSSE-NG" line. Upstream's README at that commit says the MIT text is historical and the GPL governs. All five families are named, and Orbitron's reserved name matches `orbitron/OFL.txt`. The notices file has no machine path, no username, no bot name, and no owner account name. New script headers name Moragar and are American English.

## 2. FOMOD pack

`tools/pack_fomod.ps1` refuses an existing output folder, refuses a dirty tree and a submodule pin mismatch unless `-TestOnly`, and refuses a release pack whose HEAD is not the named tag. It copies `LICENSE`, `EXCEPTIONS`, both CommonLibSF files, `THIRD-PARTY-NOTICES.txt`, and a generated `SOURCE.txt` into `00 Core/SFSE/Plugins/HorizonUI/`. It copies the five OFL files into `00 Core/Interface/HorizonUI/` and copies the Saira, Orbitron, and Titillium notices into `01 Horizon Font/Interface/HorizonUI/`. It does not edit the DLL, the movies, or `ModuleConfig.xml`. It runs `tools/check_fomod_notices.js` on the zip it just wrote. It has no `Remove-Item`. Copies land in the new output folder, not back into the staging folder.

`tools/pack_source.ps1` deletes only the tar, `source-tree`, and `download` directory it created inside that new output folder, and only the tar after a successful extract and the other two after the zip check passes.

## 3. Validator

`check_fomod_notices.js` reads the zip central directory and inflates each entry. Removing any one of the required notice files, the five Core OFLs, the three font-module OFLs, the DLL, either movie, or `ModuleConfig.xml` makes `checkEntries` fail and name that item. A `.pdb` entry fails. `requiredInstallFiles` must be the single source `00 Core`, which is what `fomod/ModuleConfig.xml` says. `SOURCE.txt` must contain a 40-hex string.

## 4. Source archive

`pack_source.ps1` archives the Horizon commit, then CommonLibSF and commonlib-shared at the commits `Get-PackIdentity` checked against `9d090c4c521f4f2c1aa00bb05923c380d47ae596` and `9fbb74d628134ab4ea3a3cf5c0ed3f7eeabbd01d`. It downloads spdlog `v1.16.0` and requires SHA256 `3d25808d2fc4db86621a46855800c99ab5734999b61c4cbf9470edf631555397`. That hash matches the tag archive downloaded for this review. commonlib-shared's xmake file at the pin requires `spdlog v1.16.0` with `std_format = true`. fmt is not added.

## 5. README

The install and log lines now say `0.44.0.0`, which is `HZ_FILE_VERSION_STR` and `set_version` in `xmake.lua`. The settings-schema sentence now says `0.43.5.0`, which is `HZF::kVersion` in `src/main.cpp`. The credit lines add the five OFL families, Orbitron is covered by the notices' reserved-name line, spdlog 1.16.0, and the two full submodule commits. The surrounding install prose is the previous text with those stale version numbers and credits updated.

## 6. Untouched trees

The diff against `main` is 16 files. None are under `src/`, `actionscript/`, `fomod/`, a font library, or a movie path.

## 7. Tests and `/tmp`

`tests/fomod_notices_test.js` and `tests/source_archive_test.js` keep scratch under `build/license-pack-test` and `build/license-source-test`. They do not use `/tmp`. The only deletes are that scratch and a dirty-tree file the test itself created.

## 8. grouphide

`tests/grouphide_test.js` passes on this commit (exit 0, "grouphide tests passed"). That test and `actionscript/horizon_block.as` are identical to `main` at `bbfa413`. There is no current failure to call pre-existing.

## Nits

1. The 40-hex check accepts any 40-hex string. `SOURCE.txt` always contains the submodule commits, so a file that dropped the Horizon commit and kept a submodule hash would still pass. The pack script writes the real HEAD, and the test rejects a file that has no 40-hex string at all.
2. spdlog's `LICENSE` ends with a note that a default build depends on fmt. The notices include the MIT grant and then summarize that note. They do not paste the note's fmt URL.
3. `pack_fomod.ps1` creates `01 Horizon Font` when staging did not have it, and the checker does not require `fonts_horizon.swf`.
4. The submodule-mismatch refusal is in `Get-PackIdentity` and is not covered by a test. The dirty-tree refusal is.

## 13. Performance against 0.43.4

No plugin, movie, or interface file changed. The new programs run only when someone starts `pack_fomod.ps1` or `pack_source.ps1`. They add no HUD tick, no poll, no per-frame allocation, and no clip churn. The plan's section 13 paragraph was not extended, and this change does not belong on that tick path.

# Re-review of e083001, 39a5b47, and 0634ee8

Head is `0634ee84a7e15877374c664b2933c38d664a2346` on `cursor/license-compliance-0440-d846`, on top of the passed `c8e4e9b`. Parents are `39a5b47` (Horizon commit line and optional font module) and `e083001` (Horizon Stellar rename). This reviewer did not write those commits. That branch was not pushed to, merged, tagged, or released. The font library was parsed independently. The rename script was not treated as proof.

## Verdict

**PASS**

MUST-FIX: none.

## 1. fonts_horizon.swf

`origin/main` is uncompressed FWS, version 15, 869809 bytes. This head is the same signature and version, 870100 bytes. Both header length fields equal the file size. Both movies are 35 tags, the walk ends on the End tag, and no tag overruns its length field. The body grew by 291 bytes, which is the sum of the tag-length changes.

Fifteen DefineFont3 faces were parsed. For each face the glyph outlines, character codes, advances, bounds, and kerning records were hashed separately from the name. Kerning tables are empty on every face, and the empty tables match. Twelve faces are byte-identical, including Saira and Titillium Web. The three modified faces change only the name:

| id | main | this head | glyphs |
| --- | --- | --- | --- |
| 10 | Orbitron Regular | Horizon Stellar Regular | 255 |
| 11 | Orbitron SemiBold | Horizon Stellar SemiBold | 255 |
| 12 | Orbitron Bold | Horizon Stellar Bold | 255 |

Everything after each of those names is byte-identical, so the offset table, outlines, codes, advances, bounds, and kerning did not move. Flags and language bytes are unchanged.

The other changed tags are nine DefineFontName records and one ExportAssets record. Saira, Horizon Stellar, and Titillium Web copyright strings replace the Exo 2 copyright that those faces were carrying. Exo 2 and Roboto copyright records are unchanged. Export character ids stay 10, 11, and 12. The three export names change from `$Horizon_Font_Orbitron`, `_Regular`, and `_Bold` to `$Horizon_Font_Stellar`, `_Regular`, and `_Bold`. No other tag differs.

## 2. ActionScript, fontconfig, and remaining Orbitron hits

Every live movie source that selected the old family now uses `HorizonStellar` and `$Horizon_Font_Stellar`. The same normalizer is in all 13 copies: `horizon_block.as`, `hzc_block.as`, `hzd_block.as`, `hzq_main.as`, `hzs_block.as`, and the spliced Favorites, HUD messages, dialogue, and monocle hosts (both sizes). `hz51_insert.as` and `hz51_draw.as` use the HUD class. They do not keep a second name. `fontconfig_horizon_families.txt` maps `$Horizon_Font_Stellar`, `_Regular`, and `_Bold` to `Horizon Stellar SemiBold`, `Regular`, and `Bold`, which are the DefineFont3 names.

Scope (`hzp_main.as` and both `ScopeMenu.as` copies) never named Orbitron. FontFace 1 there is still `$Horizon_Font` (Exo 2) and FontFace 2 is still Roboto. That is unchanged, so the scope chip does not follow a Horizon Stellar pick. It did not follow an Orbitron pick either.

Remaining `Orbitron` text, all allowed:

- `Interface/HorizonUI/fonts/orbitron/` and `Orbitron-Variable.ttf`, the upstream font. Name id 9 is Matt McInerney. Name id 0 is the Orbitron copyright.
- The copyright line in `OFL-HorizonStellar.txt`, `orbitron/OFL.txt`, the notices, the SWF DefineFontName copyright, and the rename script's copyright constant.
- Attribution sentences in `OFL-HorizonStellar.txt`, `THIRD-PARTY-NOTICES.txt`, `fomod/info.xml`, and `README.md`.
- Legacy load path and comments: `hzFontFamNorm` compares `orbitron`, the INI comment, the saved-INI comment, `HorizonUI.default.ini`, and the fontconfig folder comment.
- Build comments in `rename_horizon_stellar.js`, `build_fonts_horizon.ps1`, `instantiate_ofl_fonts.py`, and `tests/lib/font_cover.js`.

No `$Horizon_Font_Orbitron` remains in ActionScript or in the font library exports.

## 3. INI compatibility

`hzFontFamNorm` runs when the INI is read, when F11 applies a font or language change, when the settings text is written, and when the F11 typography preview is painted. It is not called from the HUD tick. `hzFontApply` still caches the covering face. The 13 copies of the normalizer are the same function. It strips space, tab, hyphen, and underscore, then lowercases. Checked results: empty, `Exo2`, and an unknown token return `Exo2`. `Orbitron`, `ORBITRON`, `Orbitron `, and a tab-padded `orbitron` return `HorizonStellar`. `Horizon Stellar`, `HORIZON STELLAR`, `horizon-stellar`, and `Horizon_Stellar` return `HorizonStellar`. The save line writes `Font=` plus that token, so the stored value is `HorizonStellar`.

Default stays `Font=Exo2` and `FontFace=1`. Dropdown order stays Game, Exo 2, Saira, Horizon Stellar, Titillium Web, Roboto, Game font semibold. Polish coverage stays bits 11 (Exo 2, Saira, Titillium Web). `font_cover.json` still hides `HorizonStellar` for `pl` and offers it for the other nine languages. `tests/font_family_test.js` passed (96). `tests/font_coverage_test.js` passed (110).

## 4. Localization

All 10 JSON files parse. Against `c8e4e9b`, each file changes only `settings.ui.orbitron` to `settings.ui.horizon_stellar` (`ORBITRON` to `HORIZON STELLAR`) and the `settings.details.FontFace` paragraph, where the only wording change is Orbitron to Horizon Stellar. The dropdown slug of `HORIZON STELLAR` is `horizon_stellar`, so the key matches `hzLSlug`.

## 5. Attribution and OFL condition 3

`packaging/notices/OFL-HorizonStellar.txt` line 1 is exactly: Horizon Stellar: Based on Orbitron, originally designed by Matt McInerney. Modified and adapted for Horizon UI's Scaleform interface. Distributed under the SIL Open Font License 1.1. Horizon Stellar is not endorsed by the original author.

The same sentence is in `fomod/info.xml` and `README.md`. The notices file has the same sentence, wrapped across lines. Line 3 of `OFL-HorizonStellar.txt` is byte-exact with line 1 of `orbitron/OFL.txt`: Copyright 2018 The Orbitron Project Authors (https://github.com/theleagueof/orbitron), with Reserved Font Name: "Orbitron". From `This Font Software is licensed under the SIL Open Font License, Version 1.1.` through the end of the file, the license body is byte-exact with `orbitron/OFL.txt`.

The modified faces are named Horizon Stellar. The reserved name remains in the copyright notice and on the unmodified upstream TTF. That satisfies OFL 1.1 condition 3.

## 6. Behavior outside the name

`fomod/ModuleConfig.xml` changes one description string, Orbitron to Horizon Stellar. Install files and flags are unchanged. `info.xml` changes the credit sentence in the description and no installer logic. No `src/` file changed. Coverage, fallback order, and the set-text punctuation substitute are the same work as before, keyed to the new token.

## 7. grouphide

`tests/grouphide_test.js` passes on this head (exit 0, "grouphide tests passed") and on `main` at `bbfa413` (exit 0, same last line). The test never looks up `hz42VehPlace`. `horizon_block.as` has no `hz42VehPlace` on this head or on `main`. `tests/vehicle_arrange_test.js` mentions that old name only to skip it when the function is absent, and that test passed here (60). The earlier pass at `c8e4e9b` still stands. These commits did not add a grouphide failure.

## 8. Movies to rebuild on Windows

These spliced sources changed, and the compiled movies are not in the repo. Rebuild them before the FOMOD is staged:

- `Interface/hudmenu.gfx` and `Interface/hudmenu_lrg.gfx` from `horizon_block.as`, `hz51_insert.as`, and `hz51_draw.as`
- `Interface/favoritesmenu.swf` and `Interface/favoritesmenu_lrg.swf` from `hzq_main.as` and both FavoritesMenu copies
- `Interface/hudmessagesmenu.gfx` and `Interface/hudmessagesmenu_lrg.gfx` from `hzc_block.as` and both HUDMessagesMenu copies
- `Interface/dialoguemenu.swf` and `Interface/dialoguemenu_lrg.swf` from `hzd_block.as` and both DialogueMenu copies
- `Interface/monoclemenu.swf` and `Interface/monoclemenu_lrg.swf` from `hzs_block.as` and both MonocleMenu copies

`fonts_horizon.swf` in the repo is already the renamed library. Ship that file. The staged `Interface/fontconfig_en.txt` has to be merged from `fontconfig_horizon_families.txt`. The repo does not generate that file. An old map that still says `$Horizon_Font_Orbitron` will not bind Horizon Stellar.

Do not rebuild `scopemenu.swf` or `scopemenu_lrg.swf` for this change. Those sources did not change.

## Earlier nits

1. Fixed for the reported hole. The checker now requires a line `Commit: ` plus 40 hex. `Commit: none` fails. A file that has only `CommonLibSF commit:` plus 40 hex fails. A font-module zip without `fonts_horizon.swf` fails. A core-only entry set still passes.
2. Fixed. `THIRD-PARTY-NOTICES.txt` now pastes the spdlog fmt note, including its URL, and then says this build sets `SPDLOG_USE_STD_FORMAT` and does not compile fmt in.
3. Fixed. `pack_fomod.ps1` adds the Saira, Horizon Stellar, and Titillium notices under `01 Horizon Font` only when that folder is already in staging.
4. The refusal is now separate from the dirty-tree message, and `tests/fomod_notices_test.js` expects `Submodule commit mismatch`. PowerShell is not installed in this review environment, and the CommonLibSF checkout is not present, so that pack test was not executed here. The script text matches the test.

## Nits

1. `Commit: ` followed by any 40 hex still passes. A `Commit:` line that carries the CommonLibSF pin, and not the Horizon HEAD, is accepted. The pack script writes HEAD. The test covers a missing Commit line, not a swapped hash.

## 13. Performance against 0.43.4

The HUD tick does not normalize the font name, resolve coverage, or walk the font library. Normalization is the short strip-and-compare above, at INI load, F11 apply, INI save, and the F11 typography preview. `hzFontApply` still runs after INI load, after the language table loads, and when F11 changes font or language. The punctuation substitute remains at set-text time. The font library is 291 bytes larger and is loaded with the movie, not per frame. No new timer, poll, allocation on the tick, or clip churn. `docs/localization/LOCALIZATION_PLAN.md` section 13 was not extended. This rename does not belong on that tick path.
