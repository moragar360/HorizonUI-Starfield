# Horizon Ship Builder 0.2.0.0

Horizon Ship Builder is a standalone SFSE plugin and a pair of spliced menu movies. It needs no other Horizon mod. Version 0.2.0.0 draws the whole ship builder from the approved gold mocks 1 to 17: power, the selected module card, credits, the parts browser with makers, variants, find, pills, sort and columns, the pill editor, pill import and export, the category grid, collapsed panels, colors with schemes, Flight Check, Settings, the More menu, the StarUI notice, and Arrange. The game's own builder keeps running underneath: its panels stay on the menu at alpha 0, so their data, focus, controller routing and engine events keep working, and every ship action is the game's own event.

The player file is `Documents\My Games\Starfield\Data\Interface\HorizonUI\shipbuilder\HorizonShipBuilder.user.ini`. The log is `Documents\My Games\Starfield\SFSE\Logs\HorizonShipBuilder_probe.log`. A ping of 0.2.0.0 in the log means the 0.2 splice is live.

## Why the 0.1 buttons were dead (p5)

In the p5 session (0.1.1.0, game 1.16.244) Settings opened from the gear, and then 23 left-button press and release pairs reached the plugin's window procedure (`WM_LBUTTONDOWN` and `WM_LBUTTONUP`, `swallowed=0`). None of them produced a Horizon note: no swatch, CUSTOM, ARRANGE or key line. The 0.1 Settings buttons were Scaleform sprites waiting for `MouseEvent.CLICK`. The plugin passed every click on to the game, and the ship editor consumed the press for the 3D view before Scaleform raised a mouse event for the sprite under the cursor. So the window saw the click, the game saw the click, and no Horizon control ever did. The hook only ate mouse input while Arrange was open.

0.2 stops depending on Scaleform mouse events:

- The movie publishes the rectangles of its visible panels each frame (`HOT x,y,w,h;...`), or `HOT all` while a popup, dialog, text field, the category grid or Arrange is open, or while the keys stand on a Moved-here row of the parts list.
- The plugin converts every left press, release and move to stage units and feeds it to the movie (`M D`, `M U`, `M M`), with the wheel as `W`. A press inside a published rectangle is swallowed, and its release goes with it, so the game gets both halves of a click or neither. A wheel step inside a rectangle is swallowed in the builder, whose lists scroll. On the hangar page the cards take presses only: the movie says so in its STATE line (`wheel=0`), and the wheel over a card goes to the game as it does beside it (`hsb::WheelInside`).
- The movie hit-tests the fed point against its own boxes and runs the control. No Horizon class adds a `MouseEvent` listener, and none asks Scaleform what is under the pointer: with `Probe=1` a press is logged as `PRESS x,y box=<panel> hit=<control>` from those same boxes.
- A control that opens a popup, a panel or a dialog only asks for it (`later` in `HorizonShipBuilder.as`). The press or key arrives inside a call from the plugin (`hsbFeed`, `hsbFiles`) or from the game's input chain, and nothing new is built or put on screen inside that call: the next settle frame, which the movie runs itself, builds and opens it. This covers every menu (`HsbDialog.menuLater`), the confirm, name and export dialogs, Assign, Assign parts on this tab, the pill editor and import, the column chooser, Settings and Arrange, and it is the same for the mouse, the keyboard and the controller. Until that frame the movie holds the input as if the popup were open and drops what arrives, so a second press cannot act on what the popup will cover. A request that throws is logged as `LATER fault <error number>` and the others still run. No timer and no new listener: the settle's own.
- The plugin calls `hsbIndex`, `hsbApply`, `hsbFeed` and `hsbFiles` through one guarded call (`GuardedInvoke` in `probe.cpp`). A native fault inside the game's Scaleform code during such a call no longer ends the game: it is logged once per visit and method as `FACT movie | invoke fault hsbFeed` (the method's name, never the text sent), and the log is written out at once. It is a last guard, not a repair: after that line the builder's screen may be wrong until it is closed and opened again.
- Keys follow the same rule. While a popup, text field, the category grid or Arrange is open, or the keys stand on a Moved-here row, the plugin swallows keys and feeds navigation tokens (`K ok`, `K cancel`, arrows, Tab, Page Up and Down, Backspace, Delete) and typed characters (`C`). Otherwise it takes only Horizon's own keys: Ctrl+L for Arrange, and the Hide all and Find keys from Settings. Alt combinations, the Windows keys and Print Screen always reach the game and Windows.
- Controller buttons still arrive through `ProcessUserEvent`. While Horizon captures input it consumes them; Accept and Cancel act on release, and a cancel that arrives both as a key token and as the game's event acts once. The left stick arrives through `OnLeftStickInput`; while Horizon captures input it is consumed too, so it does not scroll the hidden lists.
- Moved-here rows and the keys. The game's hidden list does not hold the Moved-here rows, so its own Up and Down never land on them. The game moves that list from two places, neither of them `ProcessUserEvent`: the list's own arrow-key handler and `OnLeftStickInput`; and the list wraps from its last row to its first unless the player turned list wrap off. A Down on the last game row of a tab that lists Moved-here rows is therefore taken before the list moves, and the keys stand on the first Moved-here row instead of wrapping. It is taken on three roads: the arrow key, heard on the list's parent in the capture phase (one `keyDown` listener, the only key listener a Horizon class adds outside the `Probe=1` probe); a stick step, which the splice hands over with the game's own two values (`wantsStick(param4, param6)`); and the `Down` user event, for a D-pad the game does not also send as an arrow key. On that third road the list may already have moved for the same press, so the first Down on the last game row only opens the Moved here group and the next one moves the keys. While the keys stand on a Moved-here row the browser holds the input like the category grid does and the game's list is paused: Up, Down and the stick walk those rows, Accept opens the row's menu with its first row focused, and Up on the first row, B, Esc, any pointer press, a tab change, Flight Check, or a folded or hidden browser gives the keys back. One press is one step, whichever roads it arrives by. While the keys are held the same press also reaches the movie as the plugin's key token, as the `Down` or `Up` user event and as a stick step, in no fixed order, so every step down or up, on the way in, on the rows and on the way out, is stamped with its direction, and the same step again within six frames is not taken (as for Accept and Cancel). A step the other way is never the same press. A held arrow key repeats faster than that and walks one row per six frames. An Up that gave the keys back is kept from the game when it arrives a second time, so the game's list does not move for it; any other arrow is the list's at once. Where the D-pad is only a user event and the list wraps to its first row for the first Down, the second Down still moves the keys, and the game's selection then stays on its first row. The list's input switch (`disableInput`) has one writer: the list is paused while the tab has no game rows or the keys stand on a Moved-here row, through a feed and on a list clip the game replaced, and a pause that could not be lifted is tried again when the key state next ends and on the next rebuild. Standing down for another ship builder, or losing the native callback, gives the keys back too. Nothing is sent to the game on the way. A movie spliced with the earlier stick line (`wantsStick()` with no arguments) still works; the stick then takes no part and the D-pad or the arrow keys are used. Log lines: `MOVED keys armed`, `MOVED keys on rows=N`, `MOVED keys off why=<up|cancel|press|press outside|place|tab|hidden|read only|list|gone|stand down|callback>`, `MOVED menu from=<tab>`, and with `Probe=1` `MOVED step dir=<1|-1> echo=<0|1>` (`echo=0` a step taken, `echo=1` the same press arriving again and not acted on); no part name is logged.

What a log cannot prove yet: whether a swallowed window message is enough to keep a click from the 3D editor. If the game reads buttons through raw input or DirectInput instead of window messages, the editor could still react under a Horizon panel, while the Horizon control still works. The close line `FACT input | ... raw=` counts `WM_INPUT` messages so the desktop run shows whether the raw input path exists. This is the first desktop gate below.

## What the panels read and send

| Panel | Game data | Game action |
| --- | --- | --- |
| Power (mock 1) | `PowerAllocation`, `ShipStats` | none; pips show the game's values |
| Selected module (mock 1) | `ModuleInfo`, `ModuleVariant`, `CostSummaryData` | none |
| Credits (mock 1) | `CostSummaryData` | none |
| Parts browser (mocks 1, 4, 5) | `PartEntries`, `UpgradeEntries`, `ModuleInfo` | `ShipEditor_PreviewShipPart`, `ShipEditor_SelectedShipPart`, `ShipEditor_ChangeModuleCategory` |
| Hints (mock 1) | `ShipBuilderHelpList`, `ControlMapData` | `ShipEditor_OnHintButtonActivated` with the hint's own event |
| Stats footer (mock 1) | `ShipStats` | none |
| Colors (mocks 6, 7) | `ColorInitializationData`, `ColorSelectionData`, `ColorSwatchesHue`, `ColorSwatchesSaturation`, `ColorSwatchesBrightness`, `ColorSwatchesRecentUI` | `ShipEditor_OnColorPickerTabChanged`, `ShipEditor_OnColorPickerControlChanged`, `ShipEditor_OnColorSliderMouseInput`, `ShipEditor_OnRecentColorSwatchClicked`, and the hint event for accept |
| Flight Check (mock 13) | `FlightCheckData` | `ShipEditor_OnFlightCheckTabChanged` |
| Hangar page (Ship Services first screen, on by default) | `ShipNameData`, `ShipCountData`, `ShipStatsData`, `ShipHangarPowerAllocationData`, `ShipHangarModuleInfoData`, `HangarData`, `ModuleInfo`, `CostSummaryData`, `ShipBuilderHelpList` | `ShipEditor_OnHintButtonActivated` with the hint's own event; a system row passes the mouse to the game's own meter, which sends the game's events |

Every event name is one the vanilla menu sends, with the same parameters. The movie never writes the parts array or category data, so categories another mod adds, such as a shared category plugin (ESM only), come from the game as before.

The game panels the Horizon panels stand in for are hidden with alpha 0 and `mouseChildren = false`, never with `visible = false` and never moved or reparented. No plate is drawn behind a game panel. Arrow keys still move the game's hidden parts list; the browser re-feeds it in Horizon's filtered and sorted order. Flight Check's Weapons tab shows the game's own weapon groups panel, because Horizon has no data for it.

The hangar page (`HsbHangar.as`) is the screen with your ships that Ship Services shows before the builder. It is drawn unless the player file has `HangarRestyle=0` under `[Layout]`: the default is 1, and Settings has no switch for it. Its names were checked against the scripts of the current movie (game 1.16.244.0). Before each draw it checks every clip and field its cards read. The game's own page shows instead on the vehicle page (the game shows its vehicles on the same panel), when a clip or field is missing, when another page is on top, while the game shows its Repair hold button or its wait spinner (`page:RepairMeter_mc`, `page:Spinner_mc`: under a Horizon card the button could not be held and the spinner could not be seen) and when a card fails to draw, and the log says why: `HANGAR vanilla why=<reason>` (`off`, `fault`, `page:<clip>`, `vehicle`, `clip:<clip>`, `hidden:<clip>`, `name:`, `count:`, `stats:` or `power:` with the missing field, `noship`), or `HANGAR styled` when Horizon draws it. The card of a selected system is drawn from `ModuleInfo` in place of the game's own module card, and only while the game shows that card. With `Probe=1` and `HangarRestyle=0` the log also says, while the page is off, whether everything is there (`HANGAR vanilla why=off gate=ok` or `gate=<reason>`), and has `HANGAR data <provider> keys=<field names>` and `HANGAR clips panel=`, `power=` and `doc=` with clip names. These lines hold names only, never a ship name or an amount. The page takes no key: the game's own keys and controller buttons work as before. The mapping, the limits and the in-game checklist are in `docs/mockups/ship_services_plan.md`.

## Backend gaps, shown in the UI

These mock features have no game data or action. Each is drawn as in the mock and marked in place, never faked:

- Colors: the game applies colors to the parts selected before color mode, so there is no "apply to" choice (`Not in the game: colors go to the parts you selected before Colors`). The game cannot read a part that is not selected, so TAKE FROM PART copies the colors of the parts selected now, and APPLY TAKEN previews them on the parts selected later (ACCEPT keeps them). A hex code is worked out from the game's hue, saturation and brightness, so it is shown with `~`.
- Pills: `Fits reactor` and `On my ship` have no game data (`No game data`), so pills with those rules match nothing. Value, class and card stats are known only for parts already previewed this visit.
- Settings: `Open Flight Check on errors` has no game signal (`No game signal`) and stays off.
- Flight Check messages have no fix actions in the game, so none are drawn.

## Files

The plugin reads and writes only these, all under `Documents\My Games\Starfield\Data\Interface\HorizonUI\shipbuilder\`:

- `HorizonShipBuilder.user.ini`: settings and Arrange spots. A value equal to its default is removed. Unknown lines and comments are kept.
- `ShipBuilderPills.json`: the pill profile. Each save first copies the old profile, read back in full, to `ShipBuilderPills.bak`, unless the old profile is empty or blank.
  - A profile that is not valid pill JSON, or holds NUL bytes, is renamed to `ShipBuilderPills.bad.json` and kept, and pill saves wait for the rename. The rename never replaces an existing `ShipBuilderPills.bad.json`: when one is there, or the rename fails, pill saves stay off until the builder is reopened, and the browser says why.
  - A profile that cannot be read (locked, a read error, or over 256 KiB), is too long for the movie, comes from a newer version or that the movie fails to take in stays as it is, and pill saves stay off with a line in the browser.
  - A pill change made before the profile has loaded waits for it. It is saved when there is no profile, an empty one or one just renamed. When a profile loads, its pills replace the change, and the browser says the change was not kept.
  - A visit that starts without a loaded profile (none, an empty or blank one, or one just renamed) keeps `ShipBuilderPills.bak` as it was until the builder closes, because it may hold the last good pills. After an empty or renamed profile the browser says so and names `ShipBuilderPills.bak`.
  - To go back to the pills in `ShipBuilderPills.bak`, close the builder, keep a copy of `ShipBuilderPills.json` if you want it, then copy `ShipBuilderPills.bak` over it. The backup is one copy deep: the first save of the next visit that loads a profile replaces it.
- `pills\user\*.json` and `schemes\user\*.ini`: exported pills and color schemes. A file already there is never replaced. An export or a saved scheme whose name is taken gets the next free number, up to 9 (`Desert 2.ini`, holding `Name=Desert 2`), and the builder shows the name it wrote. When all nine names are taken, nothing is written and the builder says so. EXPORT asks for a name first. Exporting a scheme from `schemes\user` under its own name writes nothing and names its file. Pill and scheme names keep at most 24 and 32 characters, and typing skips control characters and `" \ | ; = [ ] #`.

It reads, and never writes, `pills\packs\*.json` and `schemes\packs\*.ini` in that folder and in `<Starfield>\Data\Interface\HorizonUI\shipbuilder\`, where a mod manager installs packs. It reads the HUD's `HorizonUI.user.ini` and `HorizonUI.default.ini` in `<Starfield>\Data\Interface\HorizonUI\`, read-only and only for "follow the HUD accent": the user file wins key by key, and a missing key takes the HUD's own default, cyan. With neither file, Settings shows `HUD not found` and following falls back to gold. File names are letters, digits, space, dash and underscore. Shared files are capped at 64 KiB and the profile at 256 KiB. Nothing is deleted, and `ShipBuilderPills.bad.json` is never replaced. Every write goes to a `.tmp` file that is flushed to disk and then renamed: over the old file for the settings and the profile, and never over any file for an export or a scheme. A settings save waits, and is retried, while the player file exists but cannot be read in full. A pill profile save is skipped, and the browser says so, when the old profile cannot be read in full, holds a NUL byte, or cannot be copied to `.bak`.

The movie shows these paths relative to `Documents\My Games\Starfield`, for example `Data\Interface\HorizonUI\shipbuilder\schemes\user\`. Mock 7 shows `shipschemes`; the real folder is `shipbuilder\schemes`, next to the pills.

The log holds counts, ids and tokens only. It never holds key names, typed characters, pill or scheme names, or file contents.

When the builder opens, the plugin reads the ship module recipes once and frees that copy when the builder closes. It reads the category list `ShipModuleRecipeCategories`, the workbench keyword `WorkbenchShipBuildingKeyword`, and the recipes that use that keyword. It does not write a form, a keyword, or that list. An editor id is taken from the form virtual first. A keyword then uses its own editor-id field, and a ship part uses the generic-base editor-id field that follows the navmesh base. A constructible object and a form list have no editor-id field. With `Probe=1`, one line per open reports whether the first category keyword and the first ship part returned an editor id, which read produced it (`v` virtual, `m` the embedded field), and that part's maker. The line does not include the editor id. A generic base form has no keyword component, and the recipe's undocumented keyword member is not read. If the part's editor id names no maker, a recipe-filter keyword that does is used. The card logo still names one previewed part. Confirm that Probe line in game 1.16.244 before relying on grouping. A manufacturer is taken from the part's editor id (`_Mfr_<token>`, a `ShipModuleManufacturer` logo name, or a known token such as Deimos or Nova). The parts list the game sends has no manufacturer field, and a part's display name is its model name, so grouping by that name left nearly every part under Other until its card had been opened. The index groups those parts immediately. If the read fails, the browser keeps learning categories by stepping through the menu and makers from the card, the bracketed category name, and the name prefix.

## Build the plugin

On the HorizonUI-Desktop builder, from the repo root:

```
xmake f -c -y -m releasedbg
xmake build -y HorizonShipBuilder
```

The target is `HorizonShipBuilder`. It does not link Horizon UI. The host logic test is `xmake build probe_logic_test`; on Linux, `g++ -std=c++20 -Ishipbuilder/src -DHSB_REPO_ROOT='"<repo>"' shipbuilder/tests/probe_logic_test.cpp -o plt && ./plt`. The Windows disk test, `xmake build profile_disk_test`, runs the plugin's own file code on a temp folder: real renames, sharing locks, read-only files and folders in a file's place. It must print `profile_disk_test passed`.

## Desktop builder: produce the two movies

The player does not compile these. Quit Starfield first. A stock install keeps `spaceshipeditormenu.swf` and `spaceshipeditormenu_lrg.swf` inside `Data\Starfield - Interface.ba2`, not as loose files. The builder extracts those two movies from the archive, splices the Horizon classes, and writes loose movies under `shipbuilder\Interface`. A from-scratch SWF would replace the builder, so do not make one. Compile against the classes already inside each vanilla movie: the Horizon classes import `Shared.AS3.Data.BSUIDataManager`, `Shared.AS3.Events.CustomEvent` and `Shared.GlobalFunc`, which the vanilla movie already contains.

`<Starfield>` below is the game folder, for example `C:\Program Files (x86)\Steam\steamapps\common\Starfield`.

If a loose movie is already in `Data\Interface`, check it against the stock SHA-256 values below. A stock copy can be spliced. Anything else came from another mod: stop and report it. Check the `Data\Interface` folder under `Documents\My Games\Starfield` too.

A plugin can also carry these movies in its own `.ba2`, and a Creation is a plugin. A Creation's files may sit in the `Data` folder under `Documents\My Games\Starfield` rather than the game folder. Before you splice, open or unpack each enabled plugin's `.ba2` with the archive tool below and look for `interface/spaceshipeditormenu.swf` and `interface/spaceshipeditormenu_lrg.swf`, and for the game card's library, `interface/spaceshipeditormenu_assetlibrary2.swf` and `interface/spaceshipeditormenu_assetlibrary2_lrg.swf`. A loose movie made from the game's archive would cover that plugin's menu movie. If one has any of them, stop and report which plugin. Do not change the other plugin's files.

If `dir` lists nothing and no plugin archive has the movies, extract from the game's archive:

```
dir /b "<Starfield>\Data\Interface\spaceshipeditormenu*.swf"
mkdir shipbuilder\work\ba2 shipbuilder\work\normal shipbuilder\work\lrg shipbuilder\Interface
bsarch unpack "<Starfield>\Data\Starfield - Interface.ba2" shipbuilder\work\ba2
```

`bsarch` may be `Archive2` with `-extract=shipbuilder\work\ba2` instead. Copy `spaceshipeditormenu.swf` and `spaceshipeditormenu_lrg.swf` out of the extract folder. Those copies are the ffdec inputs below. Do not write back into the `.ba2`.

For game version 1.16.244 the stock movies have these SHA-256 values. Check both copies before ffdec, for example with `certutil -hashfile shipbuilder\work\ba2\spaceshipeditormenu.swf SHA256`. `certutil` prints lower case, so compare without regard to case:

- `spaceshipeditormenu.swf`, 260994 bytes: `6A66089EE9410ECB126B4BEDE8BED81551E5661555AA1F50FA217C495404C2EC`
- `spaceshipeditormenu_lrg.swf`, 260965 bytes: `3457A49CF9B79A346C4B3FCFA7EF360B10CCC86D41899B6D8004DF12E90F2C67`

The `dir` line above also lists the builder's libraries. For game version 1.16.244, from one extract, a loose library is stock only with these values:

- `spaceshipeditormenu_assetlibrary2.swf`, 151358 bytes: `2B6D854C3C66973C2948246D1D1DA21A3ADA314B5FDD1899DA375FBCCB8052BC`
- `spaceshipeditormenu_assetlibrary2_lrg.swf`, 152427 bytes: `4793E8C3D710647D53D0C91333162E158DE7E1F70D1671A28A53F27A67F5370B`
- `spaceshipeditormenu_assetlibrary.swf`, 8335 bytes: `9352241D92EE288D6F4D1457E82F2F2CCD842CF9D4F1353EFD29DC38471DF624`

A different value means another mod's movie or another game version. Stop and report it rather than splicing.

```
ffdec -export script shipbuilder\work\normal shipbuilder\work\ba2\spaceshipeditormenu.swf
ffdec -export script shipbuilder\work\lrg shipbuilder\work\ba2\spaceshipeditormenu_lrg.swf
copy /Y shipbuilder\actionscript\HorizonShipBuilder.as shipbuilder\work\normal\
copy /Y shipbuilder\actionscript\HorizonShipBuilderProbe.as shipbuilder\work\normal\
copy /Y shipbuilder\actionscript\Hsb*.as shipbuilder\work\normal\
copy /Y shipbuilder\actionscript\HorizonShipBuilder.as shipbuilder\work\lrg\
copy /Y shipbuilder\actionscript\HorizonShipBuilderProbe.as shipbuilder\work\lrg\
copy /Y shipbuilder\actionscript\Hsb*.as shipbuilder\work\lrg\
```

When the source was a loose file, point ffdec at that loose path instead of `shipbuilder\work\ba2\...`.

Edit the exported `SpaceshipEditorMenu.as` in both work folders using `shipbuilder/actionscript/document_splice.as`: both imports, the member, the `onAddedToStage` lines (or the override when the decompile has none), the `hsb*` methods, the `ProcessUserEvent` early return, and the `OnLeftStickInput` early return. Every one of those methods must be present: the plugin calls `hsbProbePing`, `hsbTakeLines`, `hsbProbeStage`, `hsbSetDebug`, `hsbApply`, `hsbFeed`, `hsbSaved`, `hsbTakeFiles`, `hsbFiles` and `hsbIndex`. The movie calls `hsbDll` when a panel is drawn, a file is requested, or the log must be written. The plugin does not poll the movie. The document class is not dynamic, so `hsbDll` and `hsbWake` are real methods on it. The stock movie has no code object: add `public var BGSCodeObj:Object`. In the constructor, `super()` comes first, then the vanilla RepairButtonHintData assignment, then `this.BGSCodeObj = new Object()`. The decompile prints that vanilla assignment above `super()`; a `this` line before `super()` does not construct. That is when menus which call native functions create theirs, and it runs while the movie is created. `hsbDll` forwards to the native function the plugin puts on that object. If the function is missing, the Horizon layer hides and the vanilla clips stay clickable. A splice script that lists the `hsb*` methods has to include `hsbIndex`, `hsbDll` and `hsbWake`.

```
ffdec -importScript shipbuilder\work\ba2\spaceshipeditormenu.swf shipbuilder\Interface\spaceshipeditormenu.swf shipbuilder\work\normal
ffdec -importScript shipbuilder\work\ba2\spaceshipeditormenu_lrg.swf shipbuilder\Interface\spaceshipeditormenu_lrg.swf shipbuilder\work\lrg
```

Those two outputs are the movies. Before you package them, export each spliced movie's script and run the font marker gate. It only checks that the spliced script still contains the marker strings for `hasGlyphs`, the embedded-font list, and the native-field draw check. It does not open the SWF.

```
ffdec -export script shipbuilder\work\check-normal shipbuilder\Interface\spaceshipeditormenu.swf
ffdec -export script shipbuilder\work\check-lrg shipbuilder\Interface\spaceshipeditormenu_lrg.swf
python shipbuilder\font_marker_gate.py --script shipbuilder\work\check-normal
python shipbuilder\font_marker_gate.py --script shipbuilder\work\check-lrg
```

The same command with no `--script` checks the source in this repo. Pass `--dom` with the stock movie's `DOMDocument.xml` when you have the decompile: the gate then also reports how many of the mapped faces that file exports by name. Do not add a font import to either movie to satisfy the gate.

## Install and restore

Quit Starfield before every copy, delete, or move.

Loose paths the game prefers over the archive:

`<Starfield>\Data\Interface\spaceshipeditormenu.swf`

`<Starfield>\Data\Interface\spaceshipeditormenu_lrg.swf`

Named backup, used only when a loose movie is already there:

`%USERPROFILE%\Documents\My Games\Starfield\HorizonShipBuilder_vanilla_backup`

See whether loose movies exist:

```
dir /b "<Starfield>\Data\Interface\spaceshipeditormenu*.swf"
```

No file name means a stock archive install. Back up nothing. A listed name means a loose vanilla or another mod. Back that file up before you replace it:

```
mkdir "%USERPROFILE%\Documents\My Games\Starfield\HorizonShipBuilder_vanilla_backup"
copy /Y "<Starfield>\Data\Interface\spaceshipeditormenu.swf" "%USERPROFILE%\Documents\My Games\Starfield\HorizonShipBuilder_vanilla_backup\spaceshipeditormenu.swf"
copy /Y "<Starfield>\Data\Interface\spaceshipeditormenu_lrg.swf" "%USERPROFILE%\Documents\My Games\Starfield\HorizonShipBuilder_vanilla_backup\spaceshipeditormenu_lrg.swf"
```

Skip a `copy` whose source is missing. Then install the DLL and the loose movies:

```
copy /Y "build\windows\x64\releasedbg\HorizonShipBuilder.dll" "<Starfield>\Data\SFSE\Plugins\HorizonShipBuilder.dll"
mkdir "<Starfield>\Data\Interface"
copy /Y "shipbuilder\Interface\spaceshipeditormenu.swf" "<Starfield>\Data\Interface\spaceshipeditormenu.swf"
copy /Y "shipbuilder\Interface\spaceshipeditormenu_lrg.swf" "<Starfield>\Data\Interface\spaceshipeditormenu_lrg.swf"
```

With an older movie, or none, the plugin feeds no input and swallows nothing: it only logs the menu, window and HUD-message checks.

Restore, after you quit the game.

Stock archive install: delete the loose movies so the archive copies load again. Move them out instead of deleting if you want to keep them:

```
del "<Starfield>\Data\Interface\spaceshipeditormenu.swf"
del "<Starfield>\Data\Interface\spaceshipeditormenu_lrg.swf"
dir /b "<Starfield>\Data\Interface\spaceshipeditormenu*.swf"
```

The check passes when that `dir` prints no file name.

Loose movie that you backed up: put those files back, then confirm they match the backup:

```
copy /Y "%USERPROFILE%\Documents\My Games\Starfield\HorizonShipBuilder_vanilla_backup\spaceshipeditormenu.swf" "<Starfield>\Data\Interface\spaceshipeditormenu.swf"
copy /Y "%USERPROFILE%\Documents\My Games\Starfield\HorizonShipBuilder_vanilla_backup\spaceshipeditormenu_lrg.swf" "<Starfield>\Data\Interface\spaceshipeditormenu_lrg.swf"
fc /b "%USERPROFILE%\Documents\My Games\Starfield\HorizonShipBuilder_vanilla_backup\spaceshipeditormenu.swf" "<Starfield>\Data\Interface\spaceshipeditormenu.swf"
fc /b "%USERPROFILE%\Documents\My Games\Starfield\HorizonShipBuilder_vanilla_backup\spaceshipeditormenu_lrg.swf" "<Starfield>\Data\Interface\spaceshipeditormenu_lrg.swf"
```

`fc` prints no differences when the pair matches.

You can leave `HorizonShipBuilder.dll` in `Data\SFSE\Plugins` or remove that one file yourself. The plugin does not delete it.

## Desktop gates

Use a throwaway save: every ship action here is the game's own action. Run each gate on the normal movie, then on `spaceshipeditormenu_lrg.swf`. Log lines look like `FACT movie | ...`.

1. Clicks stay with Horizon. Open the builder: `FACT F19 | invoke=1 ping=0.2.0.0`, then `FACT movie | BUILDER 0.2.0.0`. Click a parts browser row, a pill, the gear, and a Settings switch with a part selected on the ship. Each control acts, and the ship does not deselect, select, or place anything under the panel. On close, `FACT input | presses=N eaten=M ... raw=R`: `eaten` counts presses inside Horizon panels. If the 3D editor still reacts to clicks on panels, the game reads the mouse another way (raw input when `raw` is above 0, otherwise likely DirectInput), and swallowing window messages is not enough. Report it with the log.
2. Clicks over the ship still build. Outside the panels, click, drag and use the wheel on the ship: the camera, selection and placement work as with this mod removed.
3. Keys. With nothing open, H folds every panel to its tab and the header button reads SHOW ALL (mock 12); H, or opening any tab, brings them all back. `/` opens Find in the browser. Type in Find: the letters go to the field and no builder hotkey fires. Esc closes the innermost thing first (Find, then a dialog, then Settings), one step per press, and never opens the exit prompt while Horizon has something open. Alt+Tab and Alt+F4 still work with a popup open.
4. Controller. With the pad, open Settings from the gear: Up and Down move the focus ring, A activates, B closes. With nothing open, every pad button does what it does with this mod removed, with one exception: on a tab that lists Moved-here rows, Down past the last game row walks into those rows instead of wrapping to the first row (gate 16).
5. Text. Open the builder and read one line from `Documents\My Games\Starfield\SFSE\Logs\HorizonShipBuilder_probe.log` (the Documents folder Windows gives this user). The summary line is `FACT movie | FONT try=<n> pick=<list|0> bold=<0|1> fallback=<0|1> list=<count> body=<fontName> why=<glyphs|width|none> head=<fontName> headWhy=<glyphs|width|none> draw=<1|0|empty|err|skip|na>`. `why=glyphs` means `hasGlyphs` covered `ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789`. `why=width` means that probe failed and W and i still measured apart from a missing name. A face that failed `hasGlyphs` is not kept just because it was listed. `pick=0` means text uses the default face. A turned category tab whose picture has no ink is drawn upright instead. Startup also logs `INIT kit begin` / `INIT kit end`, `INIT face begin` / `INIT face end`, and `INIT build begin` / `INIT build end`, and the font proof logs `FONT phase=list begin` through `FONT phase=pick end`. A failed phase logs `FONT err=` and the builder still opens. When `enumerateFonts(false)` returns any face, the body is the first of `NB Grotesk R Semibold`, `NB Architekt`, `NB Architekt Light`, `Roboto Regular`, and `Exo 2 Regular` whose `hasGlyphs` passes, and the heading is the first of `NB Grotesk R Bold`, `Roboto Bold`, and `Exo 2 Bold` whose `fontStyle` contains `bold` and whose glyphs pass. A face that failed `hasGlyphs` is not kept. A mapped `$` name is not used while the list is non-empty. A dark strip along the top of the visible area draws `Ab12` plus a short tag for each probe face, once with `embedFonts` true and once with it false, and three more columns for `NB Grotesk R Bold`, `Roboto Bold` and `Exo 2 Bold` with bold and italic set. The strip is off unless `FontStrip=1`. The repo default is `FontStrip=0`. The private test package rewrites the installed default ini to `FontStrip=1`; the player file `HorizonShipBuilder.user.ini` wins when it sets the key. Heading, button and active-tab fields set bold and italic from the chosen face's `fontStyle`. The font list is logged on the first try. A full log queue logs `FONT drop n=` with the number of lines dropped. The log lines are `FONT field kind=<body|head|tab|button> font=<name> embed=<0|1> w=<textWidth> n=<text.length>`, `FONT vanilla font=...`, and `FONT probe ask=<name> embed=<0|1> font=<name> w=<textWidth> n=<text.length>`. Each face is its own line, `FACT movie | FONT list[n]=<fontName> type=<fontType> style=<fontStyle>`, kept under the 480-character cap. The summary line names the chosen body and bold faces and why (`glyphs` or `width`). `draw=skip` means `BitmapData.draw` threw error 2077 and that sample did not choose a face. When the list is empty, the summary can show `fallback=1`. The last `begin` without its `end` is the phase that failed. The BUILDER line ends with `built=0` when the kit or the panels failed, and `built=1` when they were created. A throw while publishing state logs `INIT err=state` once, and the lines already queued still come out. Report the whole `FONT` line with a screenshot of the power card, the module card, the parts list, Settings, and a category tab. Every custom label is a word. A box, dot, or dash in place of a letter is a miss. Body text is 13 px on the normal movie and 16 px on the large movie, and captions are 12 px and 15 px. Check every language you use.
6. Data. A hab, a weapon and a reactor or shield: the Selected Module card matches the game's card with this mod removed and every other mod, Creations included, left as it is. Power pips, credits, and the stats footer match the game's numbers.
7. Categories. The browser's category tabs and the grid (mock 4) list the names the ship builder menu itself reports on `PartEntries` (`sCategoryName` with its `iCategoryIndex`, and the previous and next names beside it). That is the category provider the movie already receives. There is no array of every tab. The recipe-keyword list is a different set of names, so `CATEGORIES index ignored n=` is not the tile count. Every time the parts palette opens, the browser sends the menu's own next-category event once round the ring and keeps each tab's name under the index the game reports (`CATEGORIES lap start`, then `CATEGORIES lap end closed tabs=`). The banner reads Scanning parts... until the tab it started on is back, and the list is not drawn or fed during the lap. The lap is bounded: it ends when the start tab returns, after 512 steps, or when the game has not answered for four seconds, and no more than three laps run for one palette show. Closing the palette while it scans does not use those up: the next show starts counting again. With a part selected on the ship the game offers a shorter ring, and that ring is what the tiles show. Upgrade mode and a ring of one tab are not walked. When the open tab and both its neighbors carry one name, the browser sends that event once (`CATEGORIES probe`): if the index the game reports stays the same, the ring has one tab and nothing more is sent; if it changes, the tabs share a name and the lap goes on from there. No part is selected, previewed or placed while the lap runs. The tile strings are the menu's own, including a parenthetical such as `Habs (Misc)` and a bracket the menu actually shows, and two tabs with the same name are two tiles. A click sends one category event: the offset is the tile's index minus the open tab's index. When the game lands on another tab, the ring is read once more and the click is sent once more; after that a line says the tab is not offered for the selected part. With two tabs of one name, that second click and a saved part or Find result go to the tab by its index, not to the first tab of that name. A tab that is saved from an earlier visit and is not on the ring now keeps a tile and opens from the saved list. Your own categories keep their saved part lists and sit beside the game's tabs. The plugin does not write another mod's categories. Find searches the maker list across categories. A result is labeled with its category, and choosing it jumps with the same category event. Typing waits a few frames before the list rebuilds, and that search does not open a file.
8. Colors (mocks 6, 7). Select parts, enter color mode, move a slot's sliders, pick a recent swatch, preview a scheme and accept or cancel. Export a scheme and find it in `schemes\user`. Save a scheme under the name of one already in `schemes\user`: a new `<name> 2.ini` appears, and the first file is unchanged. The applied colors match the game's own picker.
9. Pills (mocks 2, 3, 5, 14, 15, 16). Make a pill, edit it, export it (`pills\user`) and export it again: the second export is `<name> 2.json`, and the first file is unchanged. Import a pack, delete a pill. Close and reopen the builder: pills are kept, and `ShipBuilderPills.bak` exists after the second save. Close the builder, note the size of `ShipBuilderPills.bak`, delete the last `}` of `ShipBuilderPills.json` and reopen: the browser says `The damaged pills file is kept as ShipBuilderPills.bad.json` and `An older copy may be in ShipBuilderPills.bak`, and that file holds the broken text. Edit a pill twice: `ShipBuilderPills.bak` keeps its size. Edit a pill, close, break the new `ShipBuilderPills.json` the same way and reopen: the browser says `Move ShipBuilderPills.bad.json away, then reopen the builder`, pill edits are not saved, and none of the three pill files changes. Close the builder, move `ShipBuilderPills.bad.json` away, empty `ShipBuilderPills.json` (0 bytes) and reopen: the browser says `The pills file was empty, so the starter pills are shown`, and two pill edits leave `ShipBuilderPills.bak` as it was.
10. Columns, sort, density, group by maker (mocks 5, 8): each survives a reopen. With the recipe list available, parts group by manufacturer before any part is previewed. A previewed card's logo still names that one part. The column chooser never grows past the screen: when a tab offers more columns than fit, the AVAILABLE list shows a window of them with a scrollbar and a row count, and the mouse wheel, a drag on the scrollbar, Page Up and Page Down, the arrow keys or D-pad (from the first or last row of the window) and the shoulder buttons reach the rest. A column is listed once, also on a tab whose own stat is the value. Tag (the text set in Assign) is one of the columns. Each column of the list can be made wider or narrower by dragging the thin divider at its left edge in the header, from 48 to 220 units; the name always keeps at least 40% of the row, so on a narrow browser the other columns give way. The widths are saved per tab in `[Columns]` under `<tab>_ColW` (for example `Habs_ColW=massw115`), written once when the divider is released, and Reset to defaults in the chooser clears them. The underscore keeps a width key apart from every tab's own key, which is letters and digits only: a tab named `Deck ColW` keeps its column set under `DeckColW` and its widths under `DeckColW_ColW`. A file that holds widths under the first form of the key, `<tab>ColW`, still loads; the next width change or Reset to defaults on that tab writes the new key and removes the old line. To check: put `HabsColW=massw90` in the player file, open Habs and see that width; drag a divider there and see `Habs_ColW` written and the old line gone.
11. Arrange (mock 17), from Ctrl+L or the gear: drag panels, arrows nudge, Shift+arrows nudge further, Enter saves, Esc cancels, Reset puts panels home. Saved spots survive a reopen and a resolution change.
12. Flight Check (mock 13): the browser list turns read-only as soon as Flight Check opens; tabs switch with the mouse and with the game's keys; the Weapons tab shows the game's own panel.
13. Settings (mock 9): every switch and slider changes the builder at once and survives a reopen.
14. HUD message. Close the builder once with `Probe=1` in the player file: `FACT F31 | ... thread=menu-close`.
15. Key hints. With a hab that has variants selected, the Previous Variant and Next Variant hints in the bottom bar show an arrow in each key cap, on the keyboard and on the controller (D-pad), for stock and modded parts alike. The label face has no arrow or PlayStation symbol, so a key cap draws those as shapes; a key name the face cannot show is never put in a text field (a key named by a single character outside the face shows its hint without a cap and without an empty box), and a key the game labels only with a letter of its own glyph font is shown by its name. In the Colors scheme preview, the Tab and Enter labels sit inside the CANCEL and ACCEPT buttons.
16. Moved parts. Assign a part to another category (for example an engine to Habs). On that tab it is listed with the Moved here mark. Select it there: a menu offers Place part, Assign..., Move back to its own tab, and Reset part. Move back clears only the category; Reset clears the maker, type, tag and category you set. With the mouse everything is as before. Then the keys, with `Probe=1` in the player file and at least three parts moved to one tab, once with the keyboard and once with the controller (D-pad and left stick): (a) Move down to the last part the game lists on that tab and press Down once more, or push the stick one notch: the first Moved-here row is marked and the game's selection stays where it was. With the D-pad, note whether the first press only opens the Moved here group (`MOVED keys armed`) and the second moves the keys; if the list jumps to its first row on that first press, the second press must still move the keys. (b) From there each Down, each Up and each stick notch moves exactly one row, never two. The log has one `MOVED step dir=... echo=0` line per press; `echo=1` lines beside it, or an `INPUT ev=Down` line, show that the press came by more than one road, which is the case this checks. Holding an arrow key walks about ten rows a second. (c) A opens the same menu with Place part focused, so A again places the part; D-pad Down then A picks another row of the menu. In the Assign panel, Accept on Reset restores the shipped part; Esc while a tag is being typed puts the tag back, and the next Esc closes the panel. (d) Up on the first Moved-here row, B, Esc, a click on a game row, a click outside the browser, a tab change, opening Flight Check and folding the browser each log `MOVED keys off why=...`, and after each the game's list moves again from the selection it had. An Up that gives the keys back does not also move the list one row up. (e) A tab that holds only a Moved-here part: Down moves the keys there, and after Up the game's empty list stays still. (f) Find, the category grid, a field of the Assign panel and a popup still take their own keys, and an arrow pressed there does not wrap the hidden list behind them.
17. Hangar page. Without a `HangarRestyle` line the first Ship Services screen is Horizon's. With `HangarRestyle=0` under `[Layout]` in the player file it is the game's own, and with `Probe=1` as well the log has `HANGAR vanilla why=off gate=ok` (or `gate=` and what is missing, `gate=vehicle` on the vehicle page). Without the `HangarRestyle=0` line, follow the checklist in `docs/mockups/ship_services_plan.md`: the log has `HANGAR styled` or one `HANGAR vanilla why=` line, every number matches the game's own screen, the game's keys and prompts work, a selected system shows exactly one card, and a vehicle page never shows ship cards (`HANGAR vanilla why=vehicle`). Bring back the `HANGAR` and `LISTEN miss` lines.

Bring back the log and a screenshot of each mock's screen on both movies.

## Unknowns

- Whether swallowed window messages keep clicks from the 3D editor (gate 1).
- Which road the D-pad takes to the game's parts list (an arrow key to the focused list, a `Down` user event, or both), whether Scaleform runs the capture phase for key presses, and whether the stick's fourth argument is true once per step. The walk into the Moved-here rows listens on all three roads and acts once per press, on the way in, on the rows and on the way out, so each answer only decides which road fires; with `Probe=1` the `MOVED step ... echo=` lines show how many roads one press came by. If none fires, nothing changes and the pointer still opens the menu (gate 16).
- Whether a device-face category tab stays sharp after it is drawn into a picture (gate 5). The words have to be there either way.
- StarUI detection is by file name only. `StarUIShipBuilder.dll` loaded means Horizon stands down (mock 10). A file named `StarUI*` in `Data\SFSE\Plugins` or `Data\Interface`, or `StarUI*Ship*` in `Data`, shows the notice (mock 11). The StarUI Ship Builder 1.4 copy checked for this work is staged in Vortex, not deployed, and only its `Interface` movies were listed. So neither check is known to fire for it. Do not enable StarUI Ship Builder with this mod.
- The hangar page's names were checked against the scripts of the current movie, not in the game. Open: whether the game fills its module card from `ModuleInfo` when a system is selected on that page (if not, the game's own card stays in view), and what sits on the movie's timeline. `HangarRestyle` is 1 by default; gate 17 is still the in-game proof, and `HangarRestyle=0` in the player file gives the game's own screen back.
- Color slider steps are sent one per frame; whether the game applies each step before the next is untested.
- How fonts draw other scripts' glyphs is untested. Every stock language config maps all three face candidates (`$NB_Grotesk_Semibold`, `$MAIN_Font_Bold`, `$MAIN_Font`). Embedded text is used only when `Font.hasGlyphs` covers the probe alphabet. The module-name face is used when that probe passes, or when its name is not in the embedded list and the field's sample has ink. A listed face that lacks a probe glyph is not used. Otherwise the font library draws the text. `list=` in the FONT line logs the real embedded font names.

## Vortex FOMOD

This package is Horizon Ship Builder alone. It is a FOMOD installer, the same kind of installer as Horizon UI, and it has no component picker. It does not install any HUD files. Quit the game first. The two movies in the zip must be the spliced movies, not stock archive copies, so neither matches a stock SHA-256 value above. The default ini ships with the mod and documents every key. The plugin reads the player file under Documents when that file exists.

StarUI Ship Builder ships its own `spaceshipeditormenu.swf`, `spaceshipeditormenu_lrg.swf`, and game card library. With both mods enabled, Vortex reports a file conflict, and either winner leaves a mix the checks above did not cover. Do not enable StarUI Ship Builder with this mod.

From the repo root, after the desktop builder has produced the DLL and both movies, and after `font_marker_gate.py` has passed on both spliced movies, run the packager. It refuses a movie whose SHA-256 is the stock value above. It inflates a compressed movie before it looks for the `HorizonShipBuilder` splice marker, so a marker that exists only in the compressed bytes does not pass:

```
sh shipbuilder/package_vortex.sh build\windows\x64\releasedbg\HorizonShipBuilder.dll shipbuilder\Interface\spaceshipeditormenu.swf shipbuilder\Interface\spaceshipeditormenu_lrg.swf HorizonShipBuilder-0.2.0.0.zip
```

That command is the public package. The installed default keeps `FontStrip=0`. `--private-test` before the DLL path is the only switch that rewrites the staged default to `FontStrip=1`.

The script writes `fomod/info.xml` and `fomod/ModuleConfig.xml` into the zip. The author in `fomod/info.xml` is Moragar. The version is the plugin version. The script refuses to write the zip if those two files are missing, if the author or version does not match, or if the staged tree is anything other than the install files plus those two FOMOD files.

The zip contains only:

```
fomod/info.xml
fomod/ModuleConfig.xml
00 Ship Builder/SFSE/Plugins/HorizonShipBuilder.dll
00 Ship Builder/SFSE/Plugins/HorizonShipBuilder/makers.json
00 Ship Builder/Interface/spaceshipeditormenu.swf
00 Ship Builder/Interface/spaceshipeditormenu_lrg.swf
00 Ship Builder/Interface/HorizonUI/shipbuilder/HorizonShipBuilder.default.ini
```

`ModuleConfig.xml` installs the `00 Ship Builder` folder into the Data folder of the game root. That is the builder DLL, the maker list, both editor movies, and the default ini. There is no HUD plugin and no HUD movie. In Vortex, install that zip from file. Do not merge this zip with the HUD package.

`makers.json` maps a part to a manufacturer and a part type. `plugin` plus `form` is the load-order-safe key: `form` is eight hex digits with the load-order byte cleared. `plugin` is a plain file name of up to 80 printable ASCII characters; a path, or a name with one of `\ / : * ? " < > |`, is skipped. `name` is optional and matches the part name exactly. `maker` is the manufacturer. `group` is optional and defaults to `maker`. `type` is the kind of part: Hab, Cockpit, Reactor, Engine, Grav Drive, Fuel Tank, Shield, Weapon, Structural, Landing Gear, Docker, Bay, Cargo, or Equipment. `subtype` splits a kind. A weapon subtype is Ballistic, Laser, Particle, Missile, or EM. A hab subtype is the room, such as Living Quarters, Workshop, Armory, Battle Stations, Infirmary, Science Lab, Control Station, Companionway, Captain's Quarters, or All-in-One. `type` comes from the ship-builder recipe category when the part has one, and otherwise from the type token in the editor id. `subtype` comes from the editor id (the weapon class, or the hab room token). A hab whose editor id has no room token takes the room from its display name when that name contains one. `tab` is optional and is only there so the list can be sorted. You can reorder the `parts` array and edit any value. The same fields are described in the `about` string at the top of the file. The plugin reads this file once, on a background task, the first time it runs. It does not read it again per click, and grouping does not run every frame. It runs when the list is rebuilt. Known gap: a part that a DLC defines and a patch plugin both overrides and renames is not matched by its `plugin` plus `form` row, because the plugin only turns the base game's load-order byte into a file name; it is matched by `name` when the name is unchanged. Assign such a part once and it is stored under the patch's file, which is always found. A part whose keywords the game could not read is still answered from the maker list, and those keywords are not read again until the builder closes.

The parts list groups by the `Layout` setting `GroupByMaker`. `off` (and the older `0`) leaves the list flat. `maker` (and the older `1`) groups by manufacturer. `type` groups by the part type, and by the subtype when the part has one, so habs split into rooms and weapons split into Ballistic, Laser, Particle, Missile, and EM. `both` is the default: type, then manufacturer inside each type. The group switch on the list cycles those four, and Settings has the same choice. A player file that already saved a value keeps it. The choice is saved with the other settings.

`makers_user.json` in the same folder, `Data\SFSE\Plugins\HorizonShipBuilder\`, is your override. A user object replaces `maker`. It replaces `group`, `type`, `subtype`, and `category` only when that object includes the field, so changing the manufacturer keeps the shipped type. `category` is Horizon's own group. A part with a category leaves its game tab's list in Horizon and is listed, and found by Find, under that category instead: a stock tab name such as Habs, or one of your custom categories. The game still places it from its own tab. Moving it in the game itself would mean changing the recipe or the keyword, and this mod does not edit game records. Assign also has a Tag field: any text, stored as the part's `subtype`, and a pill rule can match it (Tag is one of the rule's fields).

The Assign button on the selected module, and Assign parts on this tab in Settings, write this file. Assign acts on the part the Selected Module card shows; when that part cannot be told apart on the open list (two rows with one name), the button is dim and a line asks you to pick the part in the list. A part saved with a type, a tag or a category and no maker is stored with the maker `Unsorted`, which is read as no maker. When a save is not stored, the Assign panel stays open, keeps what was typed and says why in one line above its buttons (the maker files are not loaded yet, the game could not find the part, the part's plugin file name cannot be stored, and so on); Cancel always closes it, and so does Esc: one press, or two while a field is being typed in, where the first Esc puts that field back. With `Probe=1` the log has the same reason as a word and counts, never a part or file name: `ASSIGN open id=<form|other> pick=<source>`, `ASSIGN not stored why=<closed|files|line|form|plugin|store|none> lines=<n>`, `ASSIGN stored lines=<n>`, the plugin's `FACT assign | not stored why=... lines= noform= badplugin=`, and `POP press outside <panel> at x,y box=...` for a press that landed outside an open panel. The plugin never writes `makers.json`. Saving an assignment writes `makers_user.json` only, as one temporary file renamed over the previous one, and a failed save leaves the previous file in place. The zip does not contain `makers_user.json`, and removing the mod does not delete it.

Your own makers live in the same file, in a top-level `"makers"` list. To make one, select a part, open Assign, pick the Maker row and choose Type a new maker... at the top of the menu. A centered dialog asks for the name, up to 64 characters, accented letters included: Enter keeps it and Esc cancels. The new maker is then picked for that part. Your makers are listed under YOUR MAKERS in that menu, with no count limit, and Set Maker in Assign parts on this tab steps through them too. With one of them picked, the same menu offers Rename and Delete. Rename moves every part saved with the old name. Delete takes the name off the list only, and parts keep the maker they were saved with until you assign another. The file is written on the plugin's job tick, like an assignment.

`parts_cache.txt` in the same folder is the saved part list. The game builds a category's parts only when that category is opened, for the part that is selected. Each list it shows is kept here (form id, plugin, name, list stat), so Find searches every category in it, your own categories list their parts from it, and a tab the game is not offering now can still be read. A tab on the game's ring always opens the game's own list. Picking a saved part makes the one category change the game needs and places the part there by its form id; a part the game does not list on that tab is not placed, and a line says it is not offered here. On each visit the plugin checks every row against the loaded game on its job tick, a few hundred rows per tick, so a click or a Find search never waits for it: a row whose form is gone, now comes from another plugin, or has no plugin name is dropped, and the tab is filled again the next time the game shows it. The file stays under 4 MB: when it would grow past that, the categories shown least recently are left out whole. A file that is cut short (no end line) is not read and is rebuilt. The file is written on the plugin's job tick, never while you click, and is safe to remove; it is rebuilt as you browse.

A spreadsheet of the shipped list can be turned into that override with `shipbuilder\import_makers.ps1`. The columns are Plugin, FormID, EditorID, Name, Tab/Category, Maker, Type, HabSubtype, Category, Source, and Notes. Tab/Category is the stock game tab and is not a move. Category is the Horizon group. A row with an empty Maker is skipped. The script writes a new `makers_user.json` and does not overwrite a file that is already there.
