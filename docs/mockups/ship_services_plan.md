# Ship Services first screen in the Horizon style: findings and plan

Research and mockup only. No code was written for this. Last modified: 2026-12-09.

- Mockup: `docs/mockups/ship_services_hangar.html` (open it in a browser; one file, styles inside it).
- Render of the mockup: `docs/mockups/ship_services_hangar.png` (1920 x 1080).

Every number and name on the mockup is sample data.

## In plain words

The screen you see before the builder is not a separate menu. It is the same movie as the ship
builder, showing its "hangar" page. Horizon already runs inside that movie, and today it
deliberately switches itself off on that page. So restyling it needs no new plugin and no new
movie: Horizon would draw its own cards on the hangar page, the same way it does in the builder.
What is still missing is the exact list of data fields behind the Ship Overview rows and the ship
name header. That needs one export from the game's movie on the build desktop before any code.

## What draws the screen

- Menu and movie: `SpaceshipEditorMenu` (`spaceshipeditormenu.swf`, and `_lrg.swf` for large
  text). The hangar page and the builder are two states of this one movie.
- The game switches the page with the `HangarData` provider: `bMenuVisible` shows the hangar
  panels, `bShowBuilder` shows the builder, `bShowSpinner` shows the wait spinner.
- Clips of the hangar page, all owned by the movie's document class:

| On screen | Clip | Fed by |
|---|---|---|
| Ship name, SHIP 1/6, Home Ship, Q / T | `HangarInfoPanel_mc.ShipSelector_mc` | not established yet (see "Open question") |
| Ship Systems bars PAR / BAL / ENG / SHD / GRV | `HangarInfoPanel_mc.PowerPanel_mc` | not established yet |
| Ship Overview rows | inside `HangarInfoPanel_mc` (`ContentBackground_mc` is its backdrop) | not established yet |
| Select System, Upgrade Ship list | `SystemUpgrade_mc` | `SystemUpgradeData`: `bShowUpgrades`, `aSystemEntries`, `uSelectedSystem` |
| Vendor and your credits | `CostSummary_mc` | `CostSummaryData`; shown when `StaticData.bVendorMode` |
| Inspect / Ship Builder / Upgrade Ship / Exit | `ButtonBar_mc` | `ShipBuilderHelpList.aHelpList` |
| Repair (hold) | `RepairMeter_mc` | `RepairButtonData`: `uRepairKitQuantity`, `bShowWidget` |
| Part card while inspecting | module info card | `ShipHangarModuleInfoData.bShowWidget` |

- What Horizon does there today: the hub's `adapt()` sees `HangarInfoPanel_mc` on screen, hides
  every Horizon panel, uncovers the game's own clips, and turns its hotkeys off. The plugin is
  told `keys=0 hide=0`, so the game owns all input.
- What Horizon already reads and can reuse: `ShipStats` (hull, shield, cargo, crew, jump range,
  mass, reactor and more, already drawn by the builder's Stats card), `CostSummaryData`
  (player and vendor credits), `StaticData`, `HangarData`, and the help list with the bound keys.

## Open question (needed before any code)

The scratch copy used for this research holds only the movie's document class. The classes
behind `ShipSelector_mc`, `PowerPanel_mc` and the overview list are not in it, so three things
are not known yet:

1. Which provider and fields carry the ship name, the ship index and count, and the Home Ship
   flag, and which event Q / T send to step through ships.
2. Which fields carry the per-system power for the PAR / BAL / ENG / SHD / GRV bars on this page.
3. Whether the overview rows (fuel, registered, value, weapon totals) come from `ShipStats` or
   from a provider of their own.

How to close it: on the build desktop, export the scripts of the vanilla movie (the existing
`ffdec -export script` step into `shipbuilder\work\normal`) and read those three classes. As a
cross-check, one `Probe=1` session on the hangar page logs the provider payloads.

## Plan

1. Close the open question (read only, no code).
2. Add a `Hangar` state to the hub: when the hangar page is up, cover the game's hangar clips
   the same way the builder's are covered, and draw four cards with the existing kit: ship
   header, Ship Systems, Ship Overview, credits. The prompt bar reuses the builder's Hints bar.
3. Leave input with the game. The cards only display. Q / T, X, B, E, Tab and Select System keep
   working as they do now, and the key caps show whatever is bound (keyboard or controller)
   through the builder's `keyName`. Mouse clicks on the prompt bar send the same hint events the
   game's bar sends.
4. A setting to turn the restyle off (default on only after the in-game check), in the same
   settings file and whitelist the builder uses.
5. Tests in the existing harnesses: page switch hangar to builder and back, every card from toy
   provider data, missing or partial data, large-text movie, controller labels, the off switch.

## Risks

| Risk | Why | Guard |
|---|---|---|
| Wrong or missing data fields | The three child classes have not been read | Step 1 first; any row without data falls back to the game's own clip |
| Covering the 3D ship or the inspect card | The ship is drawn behind the movie; inspect shows a part card | Cards stay at the edges as in the mockup; stand down while `bShowWidget` is on |
| Sub-states of the page | Upgrade Ship, repair hold, rename, exit confirmation and the spinner live on the same page | Restyle the base page first; in each sub-state Horizon stands down until that state is styled |
| Input | Taking keys here could break Q / T, repair hold or controller navigation | Horizon takes no keys on this page (`keys=0` stays) |
| Page switch flicker | The game shows and hides clips when the page changes | Re-run `adapt()` on the `HangarData` change only, as the builder does |
| Other mods | StarUI or a mod that replaces this movie | The existing stand-down rule applies to the hangar page too |
| Large text and 16:10, 21:9, 32:9 | Two movies, several aspect ratios | Use the builder's `viewRect()` and scale; check both movies |
| Performance | The page is open while the game renders the ship | Same baseline as the builder: paint on data change only; no polling, no per-frame work, no timers, no file reads on the UI thread |
| Game updates | Clip and field names can change | A missing clip or field means Horizon stands down on this page and logs one line |

## Not in scope

No change to what the screen does: no new actions, no change to prices, repair, ship switching or
registration. The mockup shows layout and style only.
