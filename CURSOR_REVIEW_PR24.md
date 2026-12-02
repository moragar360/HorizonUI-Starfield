# CURSOR REVIEW PR 24

Independent review of draft pull request #24, head `c8e4e9bfb8c15f1cf2a5c5e91297d9f33f2c5737` on `cursor/license-compliance-0440-d846`. Base is `main` at `bbfa413`. Two commits: `62ea409` and `c8e4e9b`. The commit author is Moragar. This reviewer did not write the code. That branch was not pushed to, merged, tagged, or released.

## Verdict

**PASS**

MUST-FIX: none.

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
