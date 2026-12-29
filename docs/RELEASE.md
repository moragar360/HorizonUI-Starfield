# Releasing Horizon UI

This is the packaging checklist for one Nexus upload. The file version this checklist packs is 0.44.3.2 (`HZ_FILE_VERSION_STR`). The settings schema (`HZF::kVersion` and `HZ_VERSION`) stays 0.43.5.0. This page does not build the DLL, the movies, or the zip. Build those first (`docs/BUILD_DLL.md`, then `tools/pack.ps1` for the movie gate). The pack scripts only copy notices and zip what you already staged.

One annotated tag per upload. Do not move a tag after that upload is public. Do not edit an older GitHub release or an older Nexus file from this checklist.

## Before the tag

The work tree has to be clean, and the submodules have to be the commits the plugin was linked against:

- CommonLibSF `9d090c4c521f4f2c1aa00bb05923c380d47ae596`
- commonlib-shared `9fbb74d628134ab4ea3a3cf5c0ed3f7eeabbd01d`

`git status` should print nothing, and `git submodule status --recursive` should print those commits with no leading `+` or `-`. If you change the pin later, copy that commit's `COPYING` and `EXCEPTIONS` over `packaging/notices/COMMONLIBSF-COPYING` and `packaging/notices/COMMONLIBSF-EXCEPTIONS` and update the two commits in `tools/license_pack_common.ps1`.

Create the tag on the commit you built:

```powershell
git tag -a v0.44.3.2 -m "Horizon UI 0.44.3.2"
git switch --detach v0.44.3.2
```

Use the file version from `HZ_FILE_VERSION_STR` in the tag name. Push the tag only when you are ready to publish the GitHub release. This repository's release steps do not create the tag for you.

## FOMOD zip

Stage a folder that contains `00 Core` (with `SFSE\Plugins\HorizonUI.dll`, `Interface\hudmenu.gfx`, and `Interface\hudmenu_lrg.gfx`) and the optional module folders you are shipping, including `01 Horizon Font` and `fomod`. Do not put a `.pdb` in that folder.

`<staging>` is that folder. `<new-folder>` is a folder that does not exist yet. The script refuses to reuse an existing folder or zip.

```powershell
powershell -NoProfile -File tools\pack_fomod.ps1 -StagingDir "<staging>" -OutDir "<new-folder>" -Tag v0.44.3.2
```

The script copies into the tree it zips:

- `LICENSE`, `EXCEPTIONS`, `COMMONLIBSF-COPYING`, `COMMONLIBSF-EXCEPTIONS`, `THIRD-PARTY-NOTICES.txt`, and a generated `SOURCE.txt` to `00 Core\SFSE\Plugins\HorizonUI\`
- `OFL-Exo2.txt`, `OFL-Roboto.txt`, `OFL-Saira.txt`, `OFL-HorizonStellar.txt`, `OFL-TitilliumWeb.txt`, and `CC0-HorizonAerospace.txt` to `00 Core\Interface\HorizonUI\`
- when the staging folder already contains `01 Horizon Font`, those six license files again, plus `THIRD-PARTY-NOTICES.txt` and the seven font attribution READMEs (`README-Exo2.md`, `README-HorizonAerospace.md`, `README-HorizonStellar.md`, `README-Nasal.md`, `README-Roboto.md`, `README-Saira.md`, `README-TitilliumWeb.md`) to `01 Horizon Font\Interface\HorizonUI\`
- `CC0-HorizonAerospace.txt` is CC0 1.0 Universal, not OFL. Font source files such as `nasal.otf` stay in the source tree and are not copied into the FOMOD.

`SOURCE.txt` names the tag, the full commit, both submodule commits, the release page (taken from the `origin` remote at pack time), and `docs/BUILD_DLL.md`. The script then runs `node tools\check_fomod_notices.js` on the zip and exits non-zero if a required file is missing, a license file does not match the repo bytes, `requiredInstallFiles` installs anything other than `00 Core`, the `Commit:` line is not the Horizon UI commit, or a `.pdb` is inside the zip.

The zip name is `HorizonUI-0.44.3.2-FOMOD.zip`.

A local check of a tree that is not the tag uses `-TestOnly` and no `-Tag`. That zip is named `HorizonUI-0.44.3.2-TESTONLY-FOMOD.zip`, and its `SOURCE.txt` begins with `TESTONLY, not a release`. Do not upload it.

```powershell
powershell -NoProfile -File tools\pack_fomod.ps1 -StagingDir "<staging>" -OutDir "<new-folder>" -TestOnly
```

You can re-check a zip on its own:

```powershell
node tools\check_fomod_notices.js "<path to the zip>"
```

`node tests\fomod_notices_test.js` packs a tiny staging tree under `build\` and runs the same check, including a zip that must fail.

## Source archive

The git host's automatic source download does not contain submodules, so it is not the source that matches the DLL. `tools\pack_source.ps1` archives the tag, then archives CommonLibSF and commonlib-shared at the pinned commits, then adds spdlog 1.16.0.

spdlog is included on purpose. GPL section 1's Corresponding Source is the source needed to generate, install, and run the work and to modify it. Section 6 requires that source alongside the binary. spdlog is statically linked into `HorizonUI.dll`. It is part of the work. It is not a System Library, and it is not a general-purpose tool used unchanged to build the work. The archive downloads `v1.16.0` and checks SHA256 `3d25808d2fc4db86621a46855800c99ab5734999b61c4cbf9470edf631555397`.

fmt is not included. The CommonLibSF build sets `std_format=true`, which defines `SPDLOG_USE_STD_FORMAT`, and that build does not compile fmt into the DLL. xmake and the compiler are general-purpose tools and are excluded under section 1. SFSE and the Address Library are separate programs the player installs. They are not in this archive.

```powershell
powershell -NoProfile -File tools\pack_source.ps1 -OutDir "<another new folder>" -Tag v0.44.3.2
```

The zip is `HorizonUI-0.44.3.2-source.zip`. It contains `SOURCE-REVISION.txt` with the Horizon UI commit, both submodule commits, and the spdlog SHA256. The script runs `node tools\check_source_archive.js` before it finishes. `-TestOnly` writes `HorizonUI-0.44.3.2-TESTONLY-source.zip` and is not a release. That archive is still the committed tree: uncommitted edits are not included.

Attach the source zip to the GitHub release for the tag, next to the FOMOD zip. `SOURCE.txt` inside the FOMOD points at that release.

## Notes

The GitHub release notes and the Nexus description should name the tag and the full commit, not a short id from an older rewritten history. One line on the Nexus page is enough to point at the tag:

```text
Source for this upload, including CommonLibSF and spdlog: <repository>/releases/tag/v0.44.3.2
```

The release page is the one `SOURCE.txt` names. Do not point that line at the automatic source download, because that download omits the submodules.
