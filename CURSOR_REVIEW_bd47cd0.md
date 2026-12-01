# CURSOR REVIEW bd47cd0

Independent review of `bd47cd0fc1df63ca284ea90efba7c4b1571e7282` on `cursor/l10n-plan-cf98`. Parent is `3dbfe0b882f1c7fe3d4c7512dd77c1e61a0a2cdb`. The commit author is Moragar. This reviewer did not write the code. The coder's branch was not changed. Nothing was packed or built. The production info-card function was run here, and then every suite in `tests/` was run. A passing suite was not the proof.

## Verdict

**PASS**

Must-fix: none.

## 1. Scanned info against the movie

`onPickDataUpdate` in `actionscript/imp/simp_monoclemenu/MonocleMenu.as` (the large copy is the same shape) reads these fields off the pick the game already sent:

- `sHarvestableString` is copied onto the harvest button, and `bIsHarvestable` enables that button, for every pick, before the type switch (lines 550–551).
- `sTemperment` is painted only on the bounty-NPC tracking line (line 605). The flora and fauna branch does not paint it. The field is on the same event object. The card shows it when the game filled it and hides it when it is empty.
- Fauna name plate stops on Alive, Dead, or Diseased (lines 633–646). It does not call `GetFrameLabelFromRarity`. Flora, and the other types in that same switch, do (line 650).
- `PickRefDetailsA` is passed to `CreateInfoTextClips` with no heading (line 680). The card adds a Resources label over those lines.

`GetFrameLabelFromRarity` is `Shared.InventoryItemUtils`. Its body is not in this repo. The card's map matches the HUD's own vanilla frame table `HZ_RARN` (`horizon_block.as` line 14667): 0 is blank, 1 Rare, 2 Epic, 3 Legendary, 4 Exotic. That table is the item name-plate scale. Scanner resource scarcity is a different list (`COMMON` through `UNIQUE` on `uScarcity`). The card uses the name-plate scale, and only for flora.

`hzsMInfo` still returns null unless `ScanShowInfo` is on, the pick exists, the type is flora (2) or fauna (3), and `bIsDiscovered` is strictly true. The production body was run:

- An unscanned flora with notes and a harvest string returned null. An object (type 5) returned null.
- A discovered plant at rarity 0 omitted the rarity line. 1 returned `RARE`, 2 `EPIC`, 3 `LEGENDARY`, 4 `EXOTIC`. 5 was omitted.
- A fauna with `uRarity` 4 left rarity empty.
- An unresolved `$` detail line was dropped. A harvest name already in the detail lines was not repeated. `$HARVEST` with the button off was dropped. A plain name (`Sealant`) was kept even when `bIsHarvestable` was false, which matches the button: the movie still copies that string and only disables the button.

No movie field is named domesticable, ability, or habitat. Those words appear only in the new comment. The card does not read them, and it does not start a timer to look for them.

`hzsDInfo` draws Temperament, then Rarity, then the Resources label and the lines, then Harvest. Every string goes through `hzsT` after the existing pool begin. The function does not create a Sprite or a TextField. `hzsCs("RARE")` and `hzsCs("EXOTIC")` hit `scan.hud_label` first. `EPIC` and `LEGENDARY` are not in that table, so they fall through to `hud.hud_label`. In all ten languages the scan-table rare and exotic strings equal the item-chip strings, and epic and legendary exist on `hud.hud_label`. The whitespace-stripped bodies of `hzsInfoLine`, `hzsMInfo`, and `hzsDInfo` match in `hzs_block.as` and both Monocle copies.

## 2. Survival note and the four scanner keys

Setting Details for `AfflictionColorMode`, in `horizon_block.as` and `hz51_insert.as` and in all ten language files, now say Fed and Hydrated are not base-game afflictions, and that the green benefit chips apply when a survival or needs mod adds those effects. The same sentence is in the README afflictions bullet, the changelog, and `docs/nexus/INI_REFERENCE_CHANGES_0440.md`. The short row line stays "How affliction chips are colored."

The INI reference now says "Four new keys" and names `ScanShowInfo`, `ScanInfoX`, `ScanInfoY`, and `ScanInfoScale`. `ScanShowInfo` there also names temperament, the scanned lines, the harvest name, and plant rarity when the name plate is not the standard frame. `default.ini` was not changed.

## 3. Character and Watch subtitle

The CARDS nav item `chr` still titles `CHARACTER & WATCH`. Its subtitle source changed from `Character · Watch` to `Character and Watch` in both `hz51Side` copies. The slug of the old subtitle was `character_watch`, the same slug as the title, so the subtitle was showing the all-caps title. The new source slugs to `character_and_watch`. English `settings.ui.character_and_watch` is `Character · Watch`. All 36 nav title and subtitle slugs were computed. None collide. No other `Character · Watch` source literal remains in the ActionScript. The other nine languages have their own subtitle, distinct from the title (German `Charakter · Uhr`, Japanese `キャラクター · 腕時計`, and the rest translated the same way).

## Labels and wording

All ten files (`en`, `de`, `es`, `es-mx`, `fr`, `it`, `ja`, `pl`, `pt-br`, `zh-cn`) gained `settings.ui.character_and_watch` and `scan.hud_label.rarity`, and extended the two Setting Details. Display values are translated, not copies of the English. Each `_meta.author` is Moragar. Added lines have no machine path, no username, no `.pdb`, and no `/tmp`. The new prose is American English.

`scan_info_test.js` was extended. It still requires the poll skip, the single `ENTER_FRAME`, and no scratch clip, and it now requires the Rarity and Resources labels and a flora `uRarity` read. A creature with `uRarity` 4 must still leave rarity empty.

## 13. Performance against 0.43.4

Section 13 adds one sentence. The same pick-dirty draw now also shows the flora name-plate rarity (Rare, Epic, Legendary, Exotic; standard omitted) and a harvest name even when that string is not the fauna action button. A name already listed is not repeated. Domesticable, abilities, and habitat are not in the pick payload, so they are not read on a timer. That sentence matches the code. `hzsDrawAll` was not in the diff.

Against the 0.43.4 bar there is no new poll, no new per-frame work, no new UI-thread file read, and no per-row clip. The scanner diff adds no `ENTER_FRAME`, no `new Sprite`, and no `setInterval`. The card still draws when the pick event is dirty and is still skipped on the 6-frame poll. The new labels are pooled `hzsT` calls inside the draw that already runs when the panel signature changes.

## Suites

100 JavaScript files and 11 C++ files, all exit 0. One existing JavaScript file was extended. No C++ file changed.
