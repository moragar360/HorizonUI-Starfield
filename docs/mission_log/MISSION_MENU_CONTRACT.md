# MissionMenu contract (Starfield 1.16.244.0)

Author: Moragar. Last modified: 2026-12-26.

This note records the live `BSMissionMenu` movie contract used by Horizon Mission Log Option B. Every field and event below was checked on SCHROPE-PC against Starfield 1.16.244.0. Nothing here is copied from Planet Quests RVAs.

## 1. Live extract

| Item | Value |
| --- | --- |
| Game | `Starfield.exe` FileVersion / ProductVersion **1.16.244.0** |
| Archive | `Data\Starfield - Interface.ba2` (BTDX, version 2, GNRL, 426 files, 32-byte header) |
| Extract folder | scratch only: `mission_log_work\vanilla\` (not committed) |
| `Interface\missionmenu.swf` | 713299 bytes, SHA-256 `c34fb50dc668fb8ceb8a163a2170aa8030d9eeb7f1e38ae86f68cfc9007d6360` |
| `Interface\missionmenu_lrg.swf` | 713554 bytes, SHA-256 `120bd319ec9e29e2ba957ce8381500dd330c825f56334bb22e7145e041b9cfab` |

The same hashes match the existing 1.16.244 vanilla Interface extract already on this PC. Loose `Data\Interface\missionmenu.swf` / `_lrg` on this PC are **not** vanilla (different hashes). Horizon Mission Log must not treat those loose files as the contract source.

SWF header (both movies): compression ZLIB (`CWS`), version 12, stage 1920×1080, 1 frame, 30 fps, not GFX.

## 2. Document class and clip hierarchy

Document class: **`MissionMenu`** (SymbolClass). `_lrg` uses the same class name.

`MissionMenu` extends `Shared.AS3.IMenu` and owns these named clips:

| Clip | Class | Role |
| --- | --- | --- |
| `UniversalBackButton_mc` | `Components.BSButton` | mouse back |
| `ButtonBar_mc` | `ButtonBar` / `MissionButtonBar` | Show on Map, Set Course, Reject, Back, Show All Targets |
| `MissionsList_mc` | `MissionsList` (`BSScrollingTree`) | quest / objective tree |
| `MissionInfo_mc` | `MissionInfo` | title, faction, description, remaining time |
| `TabbedFilterSelection_mc` | `MissionTabbedSelection` | category tabs |
| `Vignette_mc` | `MovieClip` | vanilla backdrop |
| `PreviewSceneRect_mc` | `BSAnimating3DSceneRect` | 3D preview |

Open path: constructor `gotoAndPlay("Open")`, stop on frame 9. Close: `gotoAndPlay("Close")`, frame 17 dispatches `TimelineCloseEvent`, then `GlobalFunc.CloseMenu("BSMissionMenu")` or `CloseAllMenus()`.

Opened by `L` / `HUDNotification_OpenMissionMenu`. Native menu name is `BSMissionMenu`. There is no `questmenu.swf`.

## 3. `_lrg` differences

Verified by decompiling both movies:

- Same document class, same data providers, same events.
- `_lrg` constructor sets `MissionsListEntry.largeTextMode = true` (mission title clip 46 chars, objective 56; standard is 67 / 62).
- `_lrg` hold-to-exit token is `$EXIT HOLD_LRG` instead of `$EXIT HOLD`.
- Timeline symbol ids differ (`symbol94` vs `symbol96` for `MissionMenu`). Layout art is the large-text movie; ActionScript contract is otherwise the same.
- Horizon ships both movies. `_lrg` is selected by the same ultrawide / UI-scale path as `favoritesmenu_lrg.swf` and `monoclemenu_lrg.swf`.

## 4. Data providers pushed by `BSMissionMenu`

`MissionMenu.onAddedToStage` subscribes through `BSUIDataManager`:

| Provider | Handler | Fields used by vanilla ActionScript |
| --- | --- | --- |
| `QuestData` | `OnQuestDataUpdate` | `aQuests` array |
| `MissionMenuStickData` | `onStickDataChanged` | `fRInputY` (right-stick description scroll) |
| `MissionMenuStateData` | `onMissionMenuStateData` | `aOpenQuestIds`, `uCategoryIndex`, `bShowOnlyActiveQTs` |
| `FireForgetEventData` | `onFireForgetEvent` | `MissionMenu_TransitionToMap` closes the menu |

### Quest row (`aQuests[]`)

A mission row is any object with `aObjectives`. Vanilla reads:

| Field | Meaning |
| --- | --- |
| `uID` | quest form id |
| `uInstanceID` | quest instance |
| `sName` | title |
| `sDescription` | detail text |
| `iType` | `QuestUtils` type: Activity 0, Main 1, Faction 2, Misc 3, Mission 4. Completed is a filter flag, not a stored type |
| `iFaction` | `FactionUtils` faction index |
| `strFactionIconName` | optional Creations icon |
| `bActive` | tracked |
| `bComplete` / `bFailed` | finished |
| `bCanBeRejected` | Reject is allowed |
| `bIsMiscQuest` | the Misc wrapper row (`uID == 0`) |
| `iRemainingTime` | optional timer; hidden when `< 0` or complete |
| `aObjectives[]` | child rows |

### Objective row

| Field | Meaning |
| --- | --- |
| `sName` | objective text |
| `uIndex` | objective id sent as `objectiveID` |
| `uOwnerQuestFormID` | parent quest |
| `uInstanceID` | instance |
| `bActive` / `bComplete` / `bFailed` | state |
| `bIsMiscObjective` | misc child |
| `bCanShowOnMap` | Show on Map / Set Course enabled from the first objective, or from the objective itself |

### Planet / system / location / NPC names

The inflated 1.16.244 `missionmenu.swf` ABC contains `aQuests`, `sName`, `sDescription`, `aObjectives`, `iType`, `iFaction`, and the other fields above.

It does **not** contain `sPlanet`, `sLocation`, `sSystem`, `planetName`, `locationName`, or `systemName`. Vanilla ActionScript never reads a planet, system, or NPC name from `QuestData`.

`LocationSpacer_mc` in the SWF is a layout spacer, not a location-name field.

Therefore:

- Search can cover title, description, and objective text from the payload.
- Location pills and Option B planet/system grouping **cannot** be filled from `QuestData` alone.
- Horizon Mission Log uses the optional `HorizonUI.dll` Planet Quests snapshot (same TESQuest walk, extra Mission Log rows kept from that walk). If no snapshot has arrived, location pills hide and the list stays ungrouped by world. ActionScript does not walk native forms.

## 5. Category tabs

`PopulateTabs` builds:

| Tab | `$` token | Filter |
| --- | --- | --- |
| ALL | `$ALL` | `0xFFFFFFFF` |
| MAIN | `$Main` | `1 << MAIN_QUEST_TYPE` (1) |
| FACTION | `$Faction` | `1 << FACTION_QUEST_TYPE` (2) |
| MISC | `$Misc` | `1 << MISC_QUEST_TYPE` (3) |
| MISSION | `$MISSION` | `1 << MISSION_QUEST_TYPE` (4) |
| ACTIVITY | `$Activity` | `1 << ACTIVITY_QUEST_TYPE` (0) |
| COMPLETED | `$Completed` | `1 << COMPLETED_QUEST_TYPE` (5); matches `bComplete` |

Keyboard: `Left` / `Right`. Controller: `LShoulder` / `RShoulder` (plus Left/Right).

## 6. `MissionMenu_*` events

Dispatched through `BSUIDataManager`:

| Event | Payload | Vanilla trigger |
| --- | --- | --- |
| `MissionMenu_ToggleTrackingQuest` | `{questID, instanceID}` | activate / Select on a trackable row |
| `MissionMenu_ShowItemLocation` | `{questID, objectiveID}` (`objectiveID` -1 for a mission) | Show on Map (`YButton`) |
| `MissionMenu_PlotToLocation` | `{questID, objectiveID}` | Set Course (`XButton`) |
| `MissionMenu_ToggleQTDisplay` | none (`Event`) | Show All Targets / Show Only Active (`Select` on that bar button) |
| `MissionMenu_RejectQuest` | `{questID, instanceID}` | Reject (`R3`) when `bCanBeRejected` |
| `MissionMenu_SaveCategoryIndex` | `{uValue}` | close |
| `MissionMenu_SaveOpenedId` | `{uValue}` | close, each expanded quest |
| `MissionMenu_ClearState` | none | close, before save |
| `MissionMenu_OnExitMissionMenu` | constant on the class | not dispatched by the movie itself |
| `DataMenu_SetMenuForQuickEntry` | none | hold-to-exit back to game |

Show on Map and Set Course enable only when `MissionsListEntry.CanShowOnMap` is true.

Track is allowed for an incomplete mission, a selected objective’s parent, or an incomplete misc objective. Selecting a mission row expands children; tracking happens on activate when `CanTrackOrUntrack` is true.

## 7. Keyboard and gamepad

`ProcessUserEvent`:

- `ReturnToStarMap` (key up) → cancel / back to DataMenu path
- `Missions` (key up) → close all the way to the game
- then `ButtonBar_mc.ProcessUserEvent`
- then category tabs

Button bar bindings:

| Action | User event | Token |
| --- | --- | --- |
| Show All Targets / Only Active | `Select` | `$ToggleShowAllQTs` / `$ToggleShowOnlyActiveQTs` |
| Show on Map | `YButton` | `$SHOWONMAP` |
| Set Course | `XButton` | `$SET COURSE` |
| Reject | `R3` | `$REJECT` |
| Back | `Cancel` | `$BACK` |
| Hold to exit | hold Cancel | `$EXIT HOLD` / `$EXIT HOLD_LRG` |

PC category tabs use Left/Right. Mouse click on a list row selects; activate tracks.

Horizon Mission Log keeps these named events. Search typing uses `KeyboardEvent` while the search field is focused. `/` focuses search. Escape clears a focused search, otherwise Back.

## 8. Vanilla timers Horizon must not copy

Vanilla `MissionMenu` starts a one-shot 60 ms `Timer` to show the button bar. Vanilla `MissionInfo` adds `ENTER_FRAME` only while the right stick is held for description scroll.

Horizon Mission Log Option B adds **no** `ENTER_FRAME`, `setInterval`, poll, or UI-thread file I/O. Search indexes are built on open, on `QuestData` push, and on player input, and dropped on close.

## 9. Optional DLL bridge

`HorizonUI.dll` may Invoke, on `BSMissionMenu` AdvanceFrame only:

- `hzmSetL10n` — cached Horizon string table
- `hzmSetStyle` — accent / card opacity / font face already in memory
- `hzmPlanetQuests` — Mission Log copy of the Planet Quests walk (`ml1|...`)

Detection is `HasMember`. Missing Invoke leaves built-in cyan `#3FD0E0`, card `#0B1218` at 92%, and Exo 2 when the Horizon face is loaded, otherwise the game font. The movie never reads `HorizonUI.user.ini`.
