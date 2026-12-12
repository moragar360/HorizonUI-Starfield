# Ship Services first screen in the Horizon style: mapping, what was built, what to check

Last modified: 2026-12-12.

- Mockup: `docs/mockups/ship_services_hangar.html` (open it in a browser; one file, styles inside it).
- Render of the mockup: `docs/mockups/ship_services_hangar.png` (1920 x 1080).
- Code: `shipbuilder/actionscript/HsbHangar.as` (the cards), `HsbUpgrade.as` (the Upgrade
  Ship screen's system strip), `HsbRename.as` (the Rename Ship screen) and their wiring in
  `shipbuilder/actionscript/HorizonShipBuilder.as`.
- Tests: `shipbuilder/tests/hangar_ui_test.js`, and `CheckHangar` in
  `shipbuilder/tests/probe_logic_test.cpp`.

Every number and name on the mockup is sample data.

## In plain words

The screen you see before the builder is not a separate menu. It is the same movie as the ship
builder, showing its "hangar" page. Horizon already runs inside that movie and used to switch
itself off on that page. It now draws its own cards there, the same way it does in the builder:
the ship name, the ship's systems, the ship overview, the credits and the prompt bar.

Horizon only draws. Every key still goes to the game, and a mouse click on a Horizon card is
handed to the game's own control. If anything Horizon needs is not there, it draws nothing and
the game's own screen shows, exactly as before.

The game shows your vehicles on the same page. Horizon's cards are for ships only: on the
vehicle page it draws nothing and the game's own page shows.

The page is on by default. To get the game's own screen back, add `HangarRestyle=0` under
`[Layout]` in `HorizonShipBuilder.user.ini`. It was written and tested outside the game
(see "What is not verified"), so the checklist at the end is still the proof in the game.

## Where the data comes from (field-source mapping)

Source of the mapping: it was first written from a public community decompile of the game's
interface scripts from May 2024, an older game version. It has since been checked name by
name against the scripts of the current movie: the vanilla `spaceshipeditormenu.swf` the
build is pinned to (game 1.16.244.0; its size and hash are in `shipbuilder/README_P0.md`).
The classes read for the check were the movie's document class and its power panel, ship
header, ship overview and color picker classes. The repository holds no game script: the
export was read outside it, and nothing of it is copied or quoted here.

What the check found:

- Every clip, provider, field, event and frame label the page reads from those classes is in
  the current movie under the same name. The table below is the checked mapping.
- The current movie has a vehicle mode on this same page, which the 2024 scripts lack.
  `HangarData.bVehicleMode` turns it on; the game then hides its power panel, its ship
  overview and its credits, and its ship header names and counts vehicles
  (`ShipNameData.bDisplayingVehicles`, `ShipCountData.bDisplayVehicles`). The page stands
  down there (see "Fallback", reason `vehicle`).
- The game's label for the home ship has its own string key in the ship header. The Home
  Ship mark now asks for that key; before, it asked for one the header does not use.
- The card for a selected system was mapped to the wrong provider. In this movie
  `ShipHangarModuleInfoData` only tells the page to hide the ship overview. The card the
  game shows is the document's `ModuleInfoCard_mc`, filled from `ModuleInfo`, the provider
  the builder's module panel already reads. The system card now reads `ModuleInfo`.
- There is no ship menu tab list and no tab provider in this movie. An earlier version of
  this document expected one from type names in the vendored library; that was wrong for
  this movie and has been removed.

The page is the hangar state of `SpaceshipEditorMenu` (`spaceshipeditormenu.swf`, and
`_lrg.swf` for large text). The game switches pages with `HangarData`: `bMenuVisible` shows
the hangar panel, `bShowBuilder` shows the builder, `bShowSpinner` the wait spinner.

| On screen | Game clip | Provider and fields | Game action |
|---|---|---|---|
| Ships or vehicles | `HangarInfoPanel_mc` (the same panel for both) | `HangarData.bVehicleMode`, `ShipNameData.bDisplayingVehicles`, `ShipCountData.bDisplayVehicles`: any one true means vehicles, and the page is the game's own | none |
| Ship name, Home Ship | `HangarInfoPanel_mc.ShipSelector_mc` | `ShipNameData`: `sShipName`, `bIsHomeShip` (`sShipCallsign` is not drawn). The Home Ship mark uses the string key of the game's own label, `$ShipInfo_HomeShip` | none |
| SHIP n / m, page dots | same clip | `ShipCountData`: `uCurrentShipIndex` (from 0), `uCurrentShipCount` | none |
| Previous and next ship keys | same clip | `ControlMapData` for the keys bound to `PreviousShip` and `NextShip` | `ShipEditor_OnHintButtonActivated` with `buttonAction` `PreviousShip` or `NextShip` |
| Ship Systems rows | `HangarInfoPanel_mc.PowerPanel_mc`: `ComponentMeter1_mc` to `ComponentMeter6_mc` | `ShipHangarPowerAllocationData`: `iWeapon1`, `iWeapon2`, `iWeapon3`, `iEngine`, `iShield`, `iGravDrive`, each with a `...Diff`. The value is the number of bars lit, of 12; 0 means the ship lacks the system | roll over the meter selects it (`HangarShipSelection_ChangeSystemDisplay`); a click opens its upgrades (`HangarShipSelection_UpgradeSystem`) |
| Weapon row labels | same | `ShipStatsData.aWeaponGroupNames[0..2]` | none |
| Selected system | same, plus `ShipPower_mc` (reactor) and `ShipOverview_mc` (no system) | not a provider: the game keeps it in its own script and puts the selected meter on its `Highlight` frame | the game's keys: up and down enter and leave the systems, left and right step through them |
| Ship Overview rows | `HangarInfoPanel_mc.Content_mc` | `ShipStatsData`: `iFuel`, `iMaxFuel`, `iHullHealth`, `iHullRepairAmount`, `iMaxHullHealth`, `iCargo`, `iMaxCargo`, `bIsHomeShip`, `iShieldedCargo`, `iReactorPower`, `iPowerClass` (0 M, 1 C, 2 B, 3 A), `iCrew`, `iJumpRange`, `iShield` (the last four with a `...Diff`), `aWeaponGroupNames`, `aWeaponGroupsDPS`, `iValue`, `iMass`, `bRegistered`, `bShowNoShip` | none |
| System card (a system is selected) | `ModuleInfoCard_mc`, on the document beside the hangar panel | `ModuleInfo`: `sModuleName`, `aStats` (`text`, `fValue`, `bPercentage`), `iModuleMass`, `iModuleCost`, `sDescription`, `aRequiredAttributes` (`sName`, `uRank`, `bHasSkill`), the fields the builder's module panel reads. `ShipHangarModuleInfoData.bShowWidget` only says that the game hid its ship overview | none |
| Vendor and your credits | `CostSummary_mc` (shown in vendor mode) | `CostSummaryData`: `uVendorCredits`, `uPlayerCredits` | none |
| Inspect, Ship Builder, Upgrade Ship, Exit | `ButtonBar_mc` | `ShipBuilderHelpList.aHelpList`: `sText`, `sEvent`, `sHoldText`, `bDisplayed`; `ControlMapData` for the keys | `ShipEditor_OnHintButtonActivated` with the prompt's own `sEvent` |
| Repair (hold) | `RepairMeter_mc` | `RepairButtonData` | stays the game's own control: while the game shows it, the whole page is the game's own (see "Fallback", reason `page:RepairMeter_mc`) |
| Wait spinner | `Spinner_mc` | `HangarData.bShowSpinner` | stays the game's own: while it shows, the whole page is the game's own (reason `page:Spinner_mc`) |
| Upgrade Ship: the strip of systems | `SystemUpgrade_mc` on the document, with `SystemEntry1_mc` to `SystemEntry5_mc` (each says which system it shows with `Index`; the selected one is on its `Selected` frame) | `SystemUpgradeData`: `aSystemEntries` (`sSystemName`, `sSystemType`, `bSystemDisabled`) | a click on an entry selects that system and opens its upgrades (the game's own handler sends `ShipEditor_SystemSelected`); the keys bound to `PrevCategory` and `NextCategory` step through the systems. See "The Upgrade Ship screen" |

## What was built

- Five cards, placed as on the mockup: ship name (top left), credits (top right), Ship Systems
  (left), Ship Overview or the selected system's card (right), prompt bar (bottom left). They
  use the builder's kit, so the face (Exo 2), colors, accent, key caps, UI scale, screen margin
  and the large-text movie all follow the builder.
- The hub subscribes to the five hangar providers and reuses four the builder already reads
  (`CostSummaryData`, `ShipBuilderHelpList`, `ModuleInfo`, `HangarData`). A provider repaints
  only the cards that show it, and only while the page is drawn.
- While Horizon draws the page it covers `HangarInfoPanel_mc` and, only while the game shows
  them, `CostSummary_mc`, `ButtonBar_mc` and `ModuleInfoCard_mc`, with alpha 0 as in the
  builder. The clips stay visible to the game's own code, so the game's keys keep working on
  them.
- The right card follows the game's own two cards. While the game shows its module card and
  `ModuleInfo` has the system's name, Horizon covers that card and draws the system card.
  If the game shows its module card and the name is missing, the game's own card stays in
  view and Horizon draws no card there. While the game shows its ship overview, Horizon
  draws the overview.
- Input: Horizon takes no key, character or wheel step on this page; the plugin is told to
  leave the wheel over a card to the game (`STATE ... wheel=0`). The pointer works on the
  cards: entering a system row rolls onto the game's own meter, a click on it clicks that meter,
  a click on a prompt or a ship key cap sends the game's own hint event, the Select System line
  goes back to the overview, and the REACTOR row selects the reactor.

## The Upgrade Ship screen

"Upgrade Ship" on the hangar page opens the builder in its upgrade mode. The builder's panels
there were already Horizon's. The row of the ship's systems at the bottom (weapon groups,
engine, shield, grav drive and so on) was still the game's own strip, `SystemUpgrade_mc`.

- `HsbUpgrade.as` now draws that row as one Horizon card: one cell per system the game has
  in view, with the system's type over its name, the selected one marked with the accent, a
  disabled one dimmed. A name that does not fit takes a second line.
- Which systems are in view and which one is selected is read from the game's own entry
  clips, so the game still scrolls its own window and Horizon only follows it. It is read
  when the feed arrives and on the passes after an input event, never on an idle frame.
- A click on a cell clicks the game's own (hidden) entry. The two step keys at the ends of
  the card are drawn only when the game's prompt list offers `PrevCategory` and
  `NextCategory`; a click on one sends that prompt's own event, as the prompt bar does.
  Keys stay with the game.
- The game's strip is covered (alpha 0) only while Horizon's is drawn. The strip sits in the
  middle of the row above the stats bar and moves left when the prompt bar is in its way.
- Fallback, with one log line when the answer changes, `UPGRADE styled` or `UPGRADE vanilla
  why=<reason>`: `off` (`HangarRestyle=0` turns the strip off with the hangar page),
  `clip:<name>`, `data:-`, `data:aSystemEntries`, `empty`, `index:<entry>` (an entry that
  does not say which system it shows), `range:<entry>`, `entry:sSystemName`, `noentry` and
  `fault` (`UPGRADE fault <error number>`, the strip then stays the game's until the menu
  closes). With `Probe=1` the log also has the clip names of the game's strip and one line
  per paint with counts only: `UPGRADE drawn hits=<n> w=<n> prompts=<0|1> bar=<alpha>`
  (`prompts`: Horizon's prompt bar is drawn; `bar`: the alpha of the game's own, 0 while it
  is covered).
- Not verified in the game: the entry clip names, `Index` and the `Selected` frame label
  are checked at run time only. If this game version names them differently the log says
  `UPGRADE vanilla why=...` and the game's strip shows as before.

### The list of upgrades

Once a system is picked on that strip the game sends its upgrades for it (`UpgradeEntries`)
into the same hidden list the Add Parts tabs use (`ModulePalette_mc`), and the parts browser
(`HsbBrowser.as`) shows them. Add Parts has a ring of categories; the upgrade list is one
list with no ring. Which parts are in it is the game's decision.

- Every entry the game sent is a row, and the rows go back into the game's list in the order
  shown, so the game's own keys reach each one. Moving the selection makes the game preview
  that upgrade and fill the Selected Module card with the changes; a press applies it through
  the game's own handler.
- Nothing of the Add Parts view carries over (`upgradeList` in `HsbBrowser.as`): a saved tab
  or a custom category in view, the category grid, a scan of the category ring and a pick that
  waited for its tab are put away when the list arrives. Find is emptied for a new upgrade
  list and on the first Add Parts list after it, and looks in the upgrades only there. An
  upgrade is listed whatever category the player gave the part. Groups are open until closed.
  The category hint is not drawn.
- Pills stay as the player left them. A pill that is on narrows the list, the status line
  counts what it hides and Clear turns it off.
- The log has `PARTS upgrade tab=<list> game=<n> listed=<n> shown=<n> closed=<n> pills=<n>`
  once per list (counts only; `game` is what the game sent) and `PARTS upgrade put away
  <what>` when something of Add Parts was put away.
- Not verified in the game: how many upgrades the game sends for a system. Gate 24 of
  `shipbuilder/README_P0.md` has the steps and what to send back.
- Tests: section 13 of `shipbuilder/tests/parts_view_test.js`, section 4b of
  `shipbuilder/tests/builder_ui_test.js` and `CheckUpgradeList` in
  `shipbuilder/tests/probe_logic_test.cpp`.

## The Rename Ship screen

The game asks for a ship's new name on its own small screen, `ShipRename_mc`: a header, the
name, and the prompts Rename, Confirm and Cancel. It shows it over the builder and over the
hangar page, and it was still the game's own gray box among Horizon's cards.

In plain words: Horizon now draws that box in its own look, and the game still does the
renaming. The game's box stays where it is, only unseen, so the keyboard still types into the
game's own name field and the game's keys still confirm and cancel. Horizon's card shows what
that field shows.

- `HsbRename.as` draws one card in the middle of the screen: the game's header in the
  accent color, the name in a rounded field with the diamond mark, and the three prompts as
  key caps with the game's words, on a sheet that dims the rest of the screen. While the
  player types, the field's edge is lit, the caret or the marked part of the name shows, and
  the letters used of the game's limit (`n / 14`).
- The card holds no text of its own. It reads the game's name field
  (`ShipName_mc.Text_mc.text_tf`): its text, whether the game made it an input field, its
  caret, its marked part and its limit.
- When it is repainted: on the feeds `ShipRenameInitialization`, `ShipRenameData` and
  `ShipRenameDisplayUpdate`, and, while the card is up, after a `keyDown`, `keyUp` or
  `change` event that passes through the game's screen. Those three listeners are added
  when the card comes up and taken off when it goes; each only arms the hub's settle, and
  the card is painted again only when the field no longer shows what was drawn. Nothing
  runs on an idle frame, on a timer or per frame, and no file is read.
- Keys: Horizon takes none (`STATE capture=0`, and its own hotkeys are off while the screen
  is up, as before). Rename, Confirm, Cancel, Enter and Esc are the game's, on the keyboard
  and on a controller.
- Pointer: a click on a prompt hands the game's screen that prompt's own user event through
  its `ProcessUserEvent` (`Rename`, `Accept`, `Cancel`: the press, then the release, on
  which the game's button acts). A click on the name starts the rename, or, while the player
  types, puts the game's caret at the clicked letter. The plugin is told to hold every click
  while the card is up (`HOT all`), so none reaches a panel, the ship or the game's field.
- The game's screen is covered (alpha 0) only while Horizon's card is drawn. Hide all does
  not hide the card.
- On the hangar page the page stays Horizon's under Horizon's card. Under the game's own
  rename screen it goes back to the game (`page:ShipRename_mc`), as before.
- Fallback, with one log line when the answer changes, `RENAME styled` or `RENAME vanilla
  why=<reason>`: `off` (`HangarRestyle=0` turns the card off with the hangar page),
  `clip:<name>`, `field:text`, `field:type`, `call:ProcessUserEvent` and `fault`
  (`RENAME fault <error number>`, the screen then stays the game's until the menu closes).
  With `Probe=1` the log also has the clip names of the game's screen, one line per paint
  with counts only, `RENAME drawn edit=<0|1> len=<n> hits=<n>`, and `NATIVE event <name>`
  for a click handed to the game. No line holds the ship's name.
- Not verified in the game: that the game's field keeps the keyboard while its screen is at
  alpha 0, and that every key and change in the field reaches the three listeners. If a
  letter shows late or not at all, the game's own screen is one line away
  (`HangarRestyle=0`). A click cannot mark a part of the name by dragging; the keyboard can.

## Fallback

The page is drawn only when all of this holds; otherwise Horizon shows nothing there and the
game's own page is in view, as before. The log gets one line when the answer changes:
`HANGAR styled` or `HANGAR vanilla why=<reason>`.

| Reason | Meaning |
|---|---|
| `off` | `HangarRestyle` is 0 in the player file. With `Probe=1` the line goes on with `gate=ok` or `gate=<reason>`: what the check below would answer |
| `vehicle` | the game is showing vehicles on this page (checked first). The cards are for ships |
| `clip:<name>` | the game's panel lacks a clip the cards rely on |
| `hidden:<name>` | the game hid its ship header or its power panel (it hides the header when you have no ship) |
| `name:<field>`, `count:<field>`, `stats:<field>`, `power:<field>` | a provider did not send a field the cards read (`-`: the provider never sent anything) |
| `stats:weapons` | the weapon groups are not lists |
| `noship` | the game says there is no ship; it has its own card for that |
| `page:<clip>` | another page or control of the game is up: the Upgrade Ship strip, the game's own rename screen (not Horizon's rename card, which sits on Horizon's page), the exit question, a builder page, the Repair hold button (`page:RepairMeter_mc`, while the game offers a repair) or the wait spinner (`page:Spinner_mc`, while the game loads a ship). Horizon's cards take every press on them and are drawn over the game's clips, so under a card the Repair button could not be held and the spinner could not be seen |
| `fault` | a card failed to draw (`HANGAR fault <error number>`); the page stays the game's until the menu closes |

A provider the game does not have at all is logged once as `LISTEN miss <name>`.

Switch: `[Layout] HangarRestyle` in `HorizonShipBuilder.user.ini`. 1 draws the Horizon page,
0 keeps the game's own. The default is 1. It is set in two places, `kHangarRestyleDefault` in
`shipbuilder/src/hsb_settings.h` and the `HangarRestyle` line of the shipped default ini (a
test keeps the two equal and at 1). Settings has no switch for it. The check above and the
game's own page as the fallback stay as they are.

## Where the mockup could not be matched exactly

| Mockup | Built | Why |
|---|---|---|
| System values such as "3 / 4" | "N / 12" with 12 bars | The game sends one number per system: the bars lit of 12. It sends no allocated-of-maximum pair on this page |
| A vendor name row | not drawn | No field with the vendor's name was found |
| Up and down arrows beside Select System | the keys bound to the game's up and down events, else its stick control, else the two arrows | The game enters and leaves the systems with up and down, and steps through them with left and right |
| Overview only | the overview is replaced by a system card while a system is selected | The game does the same with its own card; the style is the overview's |
| Fuel, hull and cargo as one number | "current / full" when they differ, one number when equal | The game sends both |
| JUMP | the game's own label for jump range | Its string key is used so it is translated; "JUMP" is the fallback |
| Text of 11 and 12 px | 13 px | The builder's kit draws nothing smaller (15 px in the large-text movie) |
| Four ship dots | one dot per ship, left out above 12 ships | "SHIP n / m" always says it |

Also not on the mockup: a SHIELDED row appears only when the ship has shielded cargo, and a
change the game previews (a `...Diff`) shows as a green or red chip, or as green or red bars.

## What is not verified

Nothing here was compiled into the movie or run in the game. The names were checked against
the current movie's scripts (see "Where the data comes from"). Open points, each covered by the
fallback or the checklist:

1. Whether the game fills and shows its module card when a system is selected on this page.
   The scripts show that the document fills that card from `ModuleInfo` on every page and
   that the feed says whether it is for the builder; what the game sends on this page is only
   seen in the game. If it does not, no system card is drawn, the game's own stays in view and
   the rest of the page is unaffected.
2. Three classes of the movie were not part of the check: the module card, the credits
   summary and the shared code that reads the key map. Their providers (`ModuleInfo`,
   `CostSummaryData`, `ControlMapData`) are read with the same field names by the builder's
   own panels, which run in the current game. The module card class (`ModuleInfoCard.as` in
   the same export) would settle point 1's field names without a game session.
3. What sits on the movie's timeline and not in its scripts: where the game's clips are, the
   place of its Repair hold button relative to the cards, and the words behind string keys.
   The keys for YES, NO, WEAPONS, CLASS, the two card titles, SELECT SYSTEM and the two
   credit labels are not in the checked classes; where the game has no such key the English
   word is drawn.
4. Only the normal movie was exported. The large-text movie is checked at run time by the
   same gate.
5. Which user event the Ship Builder prompt carries. The code assumes `ShipBuilder` only to
   draw that prompt as the main action; a different name just leaves it in the normal style.
6. How the game's keys feel on a top-to-bottom list. In the game, up enters the systems from
   the overview, left and right step through them, and down goes back to the overview and
   then to the reactor. Horizon takes no key, so this is the game's own behavior under
   Horizon's cards.

Not drawn, by the mockup: the call sign, the previewed change of a weapon group's damage, and
the reactor's own meter (the REACTOR row shows its number and class). A ship that is not the
home ship shows its cargo capacity under the label CARGO; the game words that label
differently for such a ship.

Two ways to check again, after a game update for example:

- On the build desktop, the script export the movie build already does, from the vanilla
  movie: `ffdec -export script shipbuilder\work\normal shipbuilder\work\ba2\spaceshipeditormenu.swf`.
  The classes to read are `SpaceshipEditorMenu.as`, `PowerDisplay.as`, `ShipNameCallSign.as`,
  `ShipInfoCard.as` and `ModuleInfoCard.as`. The exported scripts are the game's code: read
  them on the desktop or send them privately, and do not
  add them to the repository.
- Or one session with `Probe=1` on this page (select a system once, and open the vehicle page
  if you have a vehicle), with the switch off (`HangarRestyle=0`), so nothing of Horizon is drawn. The log
  then has `HANGAR vanilla why=off gate=ok` when every clip and field the cards read is there,
  `gate=vehicle` on the vehicle page, or `gate=<what is missing>` as in the table above; one
  `HANGAR data <provider> keys=<field names>` line for each set of field names a provider
  sends (`ModuleInfo` among them once a system was selected); and the lines
  `HANGAR clips panel=<names>`, `HANGAR clips power=<names>` and `HANGAR clips doc=<names>`.
  They hold names only, never a ship name or an amount.

## Performance

Same rules as the builder (0.43.4 baseline). Nothing runs on an idle frame, on a timer or from
a listener, and nothing reads or writes a file.

- A provider update marks its cards and arms the hub's existing short settle pass.
- On a settle pass while the hangar page is up, the hub checks the gate (three vehicle flags,
  then the clips and fields listed above, about fifty property reads), asks whether the game
  shows its module card, and compares the game's selected meter (seven label reads). Nothing
  is drawn unless something changed.
- `ModuleInfo` also arrives in the builder, for every part under the pointer. There it only
  marks the hangar's info card as stale (one property write); nothing is painted or logged
  for the hangar page.
- A repaint redraws only the marked cards. Leaving the page empties all five.

## In-game checklist

Use a throwaway save. Do each step on the normal movie and on the large-text movie.

1. First with `Probe=1` under `[Debug]` and `HangarRestyle=0` under `[Layout]` in
   `HorizonShipBuilder.user.ini`: open Ship Services at a technician, choose to
   view your ships, select a system once and go back to the overview, and open the vehicle
   page if you have one. Send the `HANGAR` and `LISTEN miss` lines of the log.
   Go on only when one reads `HANGAR vanilla why=off gate=ok`. On the vehicle page the line must
   read `gate=vehicle`.
   Then take the `HangarRestyle=0` line out again and open the page again. The five cards show, the game's own panels do not, and the log has
   `HANGAR styled`. If the log has `HANGAR vanilla why=...` instead, send that line; the
   game's own screen is expected then.
2. Compare every number with the game's own screen (add `HangarRestyle=0` to see it): name,
   ship count, each system's bars, each overview row, credits. Note anything the game's
   screen has that the Horizon page lacks.
3. Previous and next ship with the keys and by clicking the two key caps: the cards follow.
   On your home ship the HOME SHIP mark shows, in the game's language.
4. Select a system with the game's keys or stick: the row is marked and the right card shows
   that system in the Horizon style, with the same name, stats, mass, value and description
   as the game's own card. There must be exactly one card on the right: never the game's card
   and Horizon's together, and never the overview under the game's card. If the game's own
   card shows there instead of Horizon's, send the `HANGAR data ModuleInfo` line. Go back to
   the overview. Hover and click a row with the mouse.
5. Inspect, Ship Builder, Upgrade Ship, rename and Exit, each by key and by clicking its
   prompt. Each does what it does with the switch off. Rename: Horizon's rename card shows
   over Horizon's page (gate 23 of `shipbuilder/README_P0.md` has the steps).
   Repair, with a damaged ship: while the game offers the repair the page is the game's own
   (the log has `HANGAR vanilla why=page:RepairMeter_mc`), so the Repair button shows and can
   be held with the key and with the mouse. After the repair the cards return. If the cards
   never show although the ship is not damaged, send the `HANGAR` lines.
   Switching ships: while the game's wait spinner shows, the page is the game's own
   (`page:Spinner_mc`), then the cards return. Note whether this is seen as a flicker.
6. Enter the builder and come back: the builder is unchanged (its module panel still shows
   the part under the pointer), and the hangar cards return.
7. Controller: the key caps show controller buttons and every button works as with the switch off.
8. With no vendor credits on screen (your own landing pad), no credits card shows.
9. The vehicle page, if you have a vehicle: it must be the game's own page, with nothing of
   Horizon on it, and the log has `HANGAR vanilla why=vehicle`. Switch between your vehicles,
   then go back to your ships: the ship cards return and the log has `HANGAR styled`. Ship
   cards over a vehicle page are a fail.
10. With `HangarRestyle=0`: the game's own screen, nothing of Horizon on it. Without the line,
    or with 1: Horizon's page.
11. With StarUI Ship Builder installed, Horizon stands down here too.

## Not in scope

No change to what the screen does: no new actions, no change to prices, repair, ship switching or
registration.
