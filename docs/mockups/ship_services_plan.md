# Ship Services first screen in the Horizon style: mapping, what was built, what to check

Last modified: 2026-12-09.

- Mockup: `docs/mockups/ship_services_hangar.html` (open it in a browser; one file, styles inside it).
- Render of the mockup: `docs/mockups/ship_services_hangar.png` (1920 x 1080).
- Code: `shipbuilder/actionscript/HsbHangar.as` (the cards) and the hangar wiring in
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

Not checked in the game yet: this was written and tested outside the game (see "What is not
verified"). For that reason it is switched off by default. To try it, add `HangarRestyle=1`
under `[Layout]` in `HorizonShipBuilder.user.ini`, then follow the checklist at the end.

## Where the data comes from (field-source mapping)

Source of the mapping: a public community decompile of the game's interface scripts from May
2024, which is an older game version than 1.16.244. The repository holds no decompiled game
script, so none was copied in. The names were cross-checked against the type and event names
of the current game in the vendored library (`lib/commonlibsf`), which still has the hangar's
data types and its three hangar events. Field and clip names can still differ in the current
movie; that is why every one of them is checked at run time (see "Fallback").

The same library also names hangar types the 2024 scripts do not have: a ship menu tab list
(`ShipHangar::ShipMenuTab_DS`, `ShipMenuUpdateData`), vehicle data (`VehicleInfo_DS`) and
vehicle hangar states. So the current page very likely has parts this mapping does not cover,
such as a tab row or a vehicle page. What they are called and where they sit is not known here.

The page is the hangar state of `SpaceshipEditorMenu` (`spaceshipeditormenu.swf`, and
`_lrg.swf` for large text). The game switches pages with `HangarData`: `bMenuVisible` shows
the hangar panel, `bShowBuilder` shows the builder, `bShowSpinner` the wait spinner.

| On screen | Game clip | Provider and fields | Game action |
|---|---|---|---|
| Ship name, Home Ship | `HangarInfoPanel_mc.ShipSelector_mc` | `ShipNameData`: `sShipName`, `bIsHomeShip` (`sShipCallsign` is not drawn) | none |
| SHIP n / m, page dots | same clip | `ShipCountData`: `uCurrentShipIndex` (from 0), `uCurrentShipCount` | none |
| Previous and next ship keys | same clip | `ControlMapData` for the keys bound to `PreviousShip` and `NextShip` | `ShipEditor_OnHintButtonActivated` with `buttonAction` `PreviousShip` or `NextShip` |
| Ship Systems rows | `HangarInfoPanel_mc.PowerPanel_mc`: `ComponentMeter1_mc` to `ComponentMeter6_mc` | `ShipHangarPowerAllocationData`: `iWeapon1`, `iWeapon2`, `iWeapon3`, `iEngine`, `iShield`, `iGravDrive`, each with a `...Diff`. The value is the number of bars lit, of 12; 0 means the ship lacks the system | roll over the meter selects it (`HangarShipSelection_ChangeSystemDisplay`); a click opens its upgrades (`HangarShipSelection_UpgradeSystem`) |
| Weapon row labels | same | `ShipStatsData.aWeaponGroupNames[0..2]` | none |
| Selected system | same, plus `ShipPower_mc` (reactor) and `ShipOverview_mc` (no system) | not a provider: the game keeps it in its own script and puts the selected meter on its `Highlight` frame | the game's keys: up and down enter and leave the systems, left and right step through them |
| Ship Overview rows | `HangarInfoPanel_mc.Content_mc` | `ShipStatsData`: `iFuel`, `iMaxFuel`, `iHullHealth`, `iHullRepairAmount`, `iMaxHullHealth`, `iCargo`, `iMaxCargo`, `bIsHomeShip`, `iShieldedCargo`, `iReactorPower`, `iPowerClass` (0 M, 1 C, 2 B, 3 A), `iCrew`, `iJumpRange`, `iShield` (the last four with a `...Diff`), `aWeaponGroupNames`, `aWeaponGroupsDPS`, `iValue`, `iMass`, `bRegistered`, `bShowNoShip` | none |
| System card (a system is selected) | inside `HangarInfoPanel_mc` | `ShipHangarModuleInfoData`: `bShowWidget`, `sModuleName`, `aStats` (`text`, `fValue`, `bPercentage`), `iModuleMass`, `iModuleCost`, `sDescription`, `aRequiredAttributes` (`sName`, `uRank`, `bHasSkill`) | none |
| Vendor and your credits | `CostSummary_mc` (shown in vendor mode) | `CostSummaryData`: `uVendorCredits`, `uPlayerCredits` | none |
| Inspect, Ship Builder, Upgrade Ship, Exit | `ButtonBar_mc` | `ShipBuilderHelpList.aHelpList`: `sText`, `sEvent`, `sHoldText`, `bDisplayed`; `ControlMapData` for the keys | `ShipEditor_OnHintButtonActivated` with the prompt's own `sEvent` |
| Repair (hold) | `RepairMeter_mc` | `RepairButtonData` | stays the game's own control |
| Upgrade Ship list | `SystemUpgrade_mc` | `SystemUpgradeData` | stays the game's own page |

## What was built

- Five cards, placed as on the mockup: ship name (top left), credits (top right), Ship Systems
  (left), Ship Overview or the selected system's card (right), prompt bar (bottom left). They
  use the builder's kit, so the face (Exo 2), colors, accent, key caps, UI scale, screen margin
  and the large-text movie all follow the builder.
- The hub subscribes to the five hangar providers and reuses the two the builder already reads
  (`CostSummaryData`, `ShipBuilderHelpList`). A provider repaints only the cards that show it,
  and only while the page is drawn.
- While Horizon draws the page it covers `HangarInfoPanel_mc` and, only while the game shows
  them, `CostSummary_mc` and `ButtonBar_mc`, with alpha 0 as in the builder. The clips stay
  visible to the game's own code, so the game's keys keep working on them.
- Input: Horizon takes no key, character or wheel step on this page. The pointer works on the
  cards: entering a system row rolls onto the game's own meter, a click on it clicks that meter,
  a click on a prompt or a ship key cap sends the game's own hint event, the Select System line
  goes back to the overview, and the REACTOR row selects the reactor.

## Fallback

The page is drawn only when all of this holds; otherwise Horizon shows nothing there and the
game's own page is in view, as before. The log gets one line when the answer changes:
`HANGAR styled` or `HANGAR vanilla why=<reason>`.

| Reason | Meaning |
|---|---|
| `off` | `HangarRestyle` is not 1 (the default). With `Probe=1` the line goes on with `gate=ok` or `gate=<reason>`: what the check below would answer |
| `clip:<name>` | the game's panel lacks a clip the cards rely on |
| `hidden:<name>` | the game hid its ship header or its power panel |
| `name:<field>`, `count:<field>`, `stats:<field>`, `power:<field>` | a provider did not send a field the cards read (`-`: the provider never sent anything) |
| `stats:weapons` | the weapon groups are not lists |
| `noship` | the game says there is no ship; it has its own card for that |
| `page:<clip>` | another page is on top: the Upgrade Ship list, rename, the exit question, or a builder page |
| `fault` | a card failed to draw (`HANGAR fault <error number>`); the page stays the game's until the menu closes |

A provider the game does not have at all is logged once as `LISTEN miss <name>`.

Switch: `[Layout] HangarRestyle` in `HorizonShipBuilder.user.ini`. 1 draws the Horizon page,
0 keeps the game's own. The default is 0 until the page has passed the in-game checklist;
turning it on for everyone is then `kHangarRestyleDefault` in `shipbuilder/src/hsb_settings.h`
and the `HangarRestyle` line of the shipped default ini (a test keeps the two equal). Settings
has no switch for it.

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

Nothing here was compiled into the movie or run in the game. Open points, each covered by the
fallback or the checklist:

1. Whether 1.16.244 still uses these provider, field and clip names. If not, the log says which
   one is missing and the page stays the game's.
2. What the current page has that the 2024 scripts lack (the ship menu tabs and the vehicle
   page named above). The fallback catches a missing clip or field; it cannot catch an extra
   one. A new control inside `HangarInfoPanel_mc` would be covered and not redrawn (its keys
   still work); one outside it would show beside the Horizon cards.
3. Whether the vehicle page uses the same clips and providers. If it does, the Horizon cards
   could show the last ship's data there. This is the main reason the switch is off by default.
4. Which user event the Ship Builder prompt carries. The code assumes `ShipBuilder` only to
   draw that prompt as the main action; a different name just leaves it in the normal style.
5. Where the game's Repair hold button sits relative to the cards.

Two ways to close points 1 to 3. The first is the reliable one and needs no game session:

- On the build desktop, the script export the movie build already does, from the vanilla
  movie: `ffdec -export script shipbuilder\work\normal shipbuilder\work\ba2\spaceshipeditormenu.swf`.
  Wanted from the export folder: `SpaceshipEditorMenu.as`, `PowerDisplay.as`,
  `ShipNameCallSign.as`, and every class whose text contains `ShipStatsData`,
  `ShipHangarModuleInfoData`, `ShipMenuTab`, `ShipMenuUpdateData` or `Vehicle`. The exported
  scripts are the game's code: read them on the desktop or send them privately, and do not
  add them to the repository.
- Or one session with `Probe=1` on this page (and on the vehicle page), with the switch still
  off, so nothing of Horizon is drawn. The log then has `HANGAR vanilla why=off gate=ok` when
  every clip and field the cards read is there, or `gate=<what is missing>` as in the table
  above; one `HANGAR data <provider> keys=<field names>` line per provider; and the lines
  `HANGAR clips panel=<names>`, `HANGAR clips power=<names>` and `HANGAR clips doc=<names>`
  (the document's clips, where a tab row or a vehicle panel would show). They hold names only,
  never a ship name or an amount. A provider this page does not subscribe to (the tab list,
  the vehicle data) does not appear in the log; the export shows it.

## Performance

Same rules as the builder (0.43.4 baseline). Nothing runs on an idle frame, on a timer or from
a listener, and nothing reads or writes a file.

- A provider update marks its cards and arms the hub's existing short settle pass.
- On a settle pass while the hangar page is up, the hub checks the gate (the clips and fields
  listed above, about fifty property reads) and compares the game's selected meter (seven label
  reads). Nothing is drawn unless something changed.
- A repaint redraws only the marked cards. Leaving the page empties all five.

## In-game checklist

Use a throwaway save. Do each step on the normal movie and on the large-text movie.

1. First with `Probe=1` under `[Debug]` only: open Ship Services at a technician, choose to
   view your ships, and open the vehicle page if you have one. Send the `HANGAR` lines of the
   log. Go on only when one reads `HANGAR vanilla why=off gate=ok`.
   Then add `HangarRestyle=1` under `[Layout]` in `HorizonShipBuilder.user.ini` and open the
   page again. The five cards show, the game's own panels do not, and the log has
   `HANGAR styled`. If the log has `HANGAR vanilla why=...` instead, send that line; the
   game's own screen is expected then.
2. Compare every number with the game's own screen (`HangarRestyle=0`): name, ship count, each
   system's bars, each overview row, credits. Note anything the game's screen has that the
   Horizon page lacks, such as a tab row.
3. Previous and next ship with the keys and by clicking the two key caps: the cards follow.
4. Select a system with the game's keys or stick: the row is marked and the right card shows the
   system. Go back to the overview. Hover and click a row with the mouse.
5. Inspect, Ship Builder, Upgrade Ship, Repair (hold), rename and Exit, each by key and by
   clicking its prompt. Each does what it does with the switch off.
6. Enter the builder and come back: the builder is unchanged, and the hangar cards return.
7. Controller: the key caps show controller buttons and every button works as with the switch off.
8. With no vendor credits on screen (your own landing pad), no credits card shows.
9. The vehicle page, if you have a vehicle: it must be the game's own page, or look right. Ship
   cards over a vehicle page are a fail.
10. Without the `HangarRestyle` line, or with 0: the game's own screen, nothing of Horizon on it.
11. With StarUI Ship Builder installed, Horizon stands down here too.

## Not in scope

No change to what the screen does: no new actions, no change to prices, repair, ship switching or
registration.
