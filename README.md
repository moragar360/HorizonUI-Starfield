# Horizon UI for Starfield

![Status: alpha](https://img.shields.io/badge/status-alpha-orange) ![Game: Starfield PC](https://img.shields.io/badge/game-Starfield%20PC-blue) ![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-green)

> **Alpha:** Horizon UI is in public testing before 1.0. Things may still change between builds. Your settings carry over in `HorizonUI.user.ini`.

Horizon UI is an adaptive, dynamic, customizable and modular HUD replacement for Starfield. It uses translucent pill cards in Exo 2, with a cyan accent by default, and you set everything up live in game with F11.

This repository holds the source of **`HorizonUI.dll`**, the SFSE plugin that powers the mod. The HUD itself ships as interface files in the release downloads.

## Features at a glance
- **Adaptive:** every card has its own visibility rule, so cards appear when they matter. Warnings react to your health and oxygen, and the Planet card lights up in hazards.
- **Dynamic:** cards update live, including XP, carry weight, ammo, the Starborn power meter, and two clocks (in-game time and your real PC time). You also get combat feedback and live previews in F11.
- **Customizable:** more than 100 settings, Arrange Cards and Arrange Scanner to move anything (the scope's hold-breath chip included), a vertical or horizontal Vitals card, colors, fonts, sizes, and presets you can save and switch.
- **Modular:** a core HUD plus optional **Horizon Font**, the optional **Quick Menu** (the favorites cross as Horizon cards), **Comms** (subtitles, dialogue and companion reactions), the **Message Log** (a searchable history of your HUD messages), the optional **Scanner**, Horizon's own hand scanner screen, and the optional **Scope** module, a Horizon hold-breath chip for weapon scopes. Core is always installed; the modules are optional parts of the same FOMOD installer and need Core.

## Language
Horizon labels, Settings, and the Quick Menu follow the game language, or F11 > SYSTEM > LANGUAGE. The ten game languages are English, German, French, Italian, Spanish (Spain), Spanish (Latin America), Japanese, Polish, Brazilian Portuguese, and Simplified Chinese. **Japanese text requires Starfield itself to be set to Japanese, and Simplified Chinese text requires Starfield itself to be set to Simplified Chinese; otherwise those characters cannot render.** Horizon uses the game's face for those languages when that FontLib is loaded. It does not embed a CJK font.

F11 > APPEARANCE > FONT is one dropdown: Game font, Exo 2 (default for English, German, French, Spanish, and Polish), Saira, Horizon Stellar, Titillium Web, Horizon Aerospace, plus Roboto and Game font (semibold). The INI still stores `FontFace` (0 game / 1 Horizon family / 2 Roboto / 3 semibold) and `[Style] Font=` (`Exo2` / `Saira` / `HorizonStellar` / `Titillium`). An older `Font=Orbitron` value loads as Horizon Stellar, and the next save writes `HorizonStellar`. Old files load to the same look. Faces the packed FontLib cannot cover for the active language are hidden; a saved uncovered face still shows with a short note and draws the first covering face (Saira, then Titillium Web). Polish does not offer Horizon Stellar. That covering face is chosen once after config and language load, then only when you change Language or Font in F11.

## New in 0.44.0 (unreleased)

The file version, F11 header, and FOMOD read 0.44.0. The settings schema stays 0.43.5.0, so your `HorizonUI.user.ini` and saved presets carry over. The full list is in [CHANGELOG.md](CHANGELOG.md).

## New in 0.43.5 (TESTONLY, unreleased)

A private 0.43.5.0 TESTONLY build on `feature/0.43.5-quickmenu24` adds Quick Menu Extended Mode (up to 24 slots). CROSS + BARS is the default layout; BARS is an F11 alternate. The settings schema still stays 0.43.3.0, so 0.43.3 and 0.43.4 settings carry over with Extended Mode off. This is not a public release. The full list is in [CHANGELOG.md](CHANGELOG.md).

## New in 0.43.4 (alpha)

Released as v0.43.4.0-alpha, Performance Update Pass 3. The plugin, the F11 header and the log read 0.43.4.0. 0.43.4 adds no settings, so the settings schema stays 0.43.3.0, and your `HorizonUI.user.ini` and saved presets carry over unchanged. The full list is in [CHANGELOG.md](CHANGELOG.md).

- **Comms hover performance:** with Comms installed, hovering items or containers no longer causes repeated short freezes. Comms now rereads its settings only after an F11 save.
- **Scanner frame rate:** while the hand scanner is open, its marker labels, compass labels and range tags are no longer rebuilt almost every frame; they are reused and redrawn only when their information changes. Opening the scanner also no longer reads the settings files twice. The look and every F11 SCANNER setting are unchanged.
- **Quick Menu is optional:** the Horizon quick menu is now its own **Quick Menu (Favorites)** module on the installer's Optional Modules page, ticked by default. Untick it to keep the game's quick menu or another mod's. In Vortex, an update or reinstall that reuses your earlier installer choices may untick it; re-tick it to keep Horizon's quick menu.

## New in 0.43.3.0 (alpha)

Released as v0.43.3.0-alpha. The settings schema (HZF::kVersion) is 0.43.3.0 (it was 0.42.0); your `HorizonUI.user.ini` and saved presets carry over, and the first start backs up `HorizonUI.user.ini` to `HorizonUI.user.bak.ini` once. The full list is in [CHANGELOG.md](CHANGELOG.md).

- **Quick menu (Core in 0.43.3.0):** the favorites cross is drawn as Horizon cards in your card style, with your bound keys and an item info card. F11 > CARDS > QUICK MENU > HORIZON STYLE turns the Horizon look off. Play-tested in the 20261119c test build (keyboard keys, same-size slot boxes, weapon icons inside their boxes, controller Cancel hint). From 0.43.4 this is an optional FOMOD module: untick Quick Menu (Favorites) to keep the game's quick menu or another mod's.
- **Hazard Status:** turns green for about 4 seconds after you leave a hazard, then hides.
- **Locked containers:** the full prompt with the lock level (for example "STEAL FROM [MASTER]") shows instead of being cut off.
- **Horizon watch:** HORIZON DIGITAL / HORIZON ANALOG no longer re-write the face every frame, and the face hides in ship HUD mode.
- **Scanner:** marker names and the compass list are cached (same output, less work per frame). New option F11 > SCANNER > BIOSCAN > HIDE WHEN FULLY SCANNED (off by default).
- **F11 notes:** EQUIPMENT rule: "Drawn follows a weapon reticle (rifle, pistol, shotgun, laser, cutter). The HUD crosshair can be off." HIGHLIGHT AREA now says what it changes.
- **Scanner highlight area:** FULL SCREEN is wider and a new MAX position was added. **Scanner outline thickness:** F11 > SCANNER > OUTLINE THICKNESS (VANILLA by default, THICK, THICKER). Both need an SFSE plugin built from this source (file version 0.43.3.0); not tested in game yet.
- **Name hover pill:** a long name wraps onto up to three lines at the same font size instead of being cut off.
- **Active Buffs card removed:** the card from the earlier test builds is gone from F11, ARRANGE CARDS and the HUD. Settings left over from a test build are ignored. The Afflictions and Hazard Status cards are unchanged.
- **Vehicle exit pill:** move it in ARRANGE CARDS; the spot is saved with your settings and presets (default: bottom right, where the game shows its exit prompt). It no longer jumps to the bottom left after you arrange it.
- **Performance:** the scanner no longer re-reads settings while it is open, a leftover HUD hide-list retry stops after 6 tries, and the compass, vanilla watch pieces, hover prompt and the plugin's menu checks update only when something changes. Details in [CHANGELOG.md](CHANGELOG.md).
- **F11 > CARDS:** one section per card, and the help text moved into each row's (i) popup.

## Earlier in 0.43.3.0

This work was first labeled 0.43.3.1; it is part of 0.43.3.0.

- **Hazard Status card:** the hazard chip is now its own card. Move it in ARRANGE CARDS and set it up in F11 > CARDS. It follows your card style, shows red while a hazard hurts you and green while suit protection restores (the green while a hazard is still listed is not tested in game yet).
- **Quest tracker:** long quest names and objectives wrap at the same font size instead of being cut off. F11 > CARDS > QUEST TRACKER adds WIDTH, MAX HEIGHT and TEXT WRAP.
- **Equipment card:** long weapon names wrap onto a second line, and the card grows to fit.
- **Scanner highlight area** (F11 > SCANNER > HIGHLIGHT AREA): Horizon dot, Vanilla (default) or Full screen. It needs an SFSE plugin built from this source (0.43.3.0); not tested in game yet.
- **Controller:** prompt keycaps show the button you bound.
- **Afflictions card:** buffs show as their own green Buff chips, a buff and its debuff no longer merge, and a needs alert clears once its effect ends. Fed and Hydrated are not base-game afflictions. The green benefit chips apply when a survival or needs mod adds those positive effects. Vanilla afflictions use red or amber. Not tested in game yet.
- **Fixed:** looting a killed enemy no longer shows its red health bar on the loot card. Locked containers should show their lock level (not tested in game yet).
- The full list is in [CHANGELOG.md](CHANGELOG.md).

## New in 0.43.2.0 (alpha)

- **Hide watch while scanning** (F11 > SCANNER): Off (default) or On. On hides the watch while the hand scanner is open, in every watch style, and brings it back when the scanner closes. It needs the Scanner module.
- **Moved watch:** with the watch moved in Arrange, the planet name and the alert text follow it, and the watch's planet-info animations play where the watch is. Landing or scanning no longer leaves a ghost copy at the lower-left home spot. On the Vanilla watches, the hazard and alert icons hide while the watch is away from home.
- **Vanilla and Vanilla + Horizon** show the game's bio alert and enemy ring again, like the game's own watch.
- **Comms:** identical HUD messages that arrive while one is still up show as one card with an xN count.
- The full list is in [CHANGELOG.md](CHANGELOG.md).

## New in 0.43.1.0 (alpha)
- **Watch** (F11 > CARDS > WATCH): Off (default, same as today), Vanilla, Vanilla + Horizon (your card color and accent), Horizon Digital, or Horizon Analog. Off hides the whole game watch, including the inner radar and nearby markers; the character card stays. Vanilla is the game's watch, including the thick top cap. Native temperature, gravity, oxygen, and off-planet clips follow the game. After Off, day cycle, off-planet, autopilot, and location name return to the last visibility the game had. Horizon does not draw extra watch text onto that face. Vanilla + Horizon tints that same face (RGB only, native alpha stays, including the thin bar) and does not add a second planet name. Independently hidden health, ammo, and boost stay hidden when the watch is restored. Both Horizon faces are round, with no card behind them and no planet art. Digital is a segmented O2 / CO2 ring (O2 clockwise from 7 o'clock, CO2 counter-clockwise from 5 o'clock, empty segments gray), a top compass arc, local and PC time in the center with the labels above the times, and the planet name and temperature. It has no day dial. Analog uses those arcs flush on the rim, the same top-arc compass as digital, white hour and minute hands, a gold hub, and the day dial at 6 o'clock. Move any watch face in Arrange Cards. Styles 1 and 2 move the game's watch as one piece, including the top bar, and leave the character card and the other lower-left alerts where they are. Horizon Digital and Analog keep the live nearby, mission, and enemy markers on the Horizon face. `WatchX` and `WatchY` save that spot, and `-1` is the lower-left home. `WatchScale` sets the size. Until you save a spot, a showing card in that corner lifts the watch above the card. A saved spot stays put. The face does not label its own place on the screen.
- **Crosshair** (F11 > RULES > CROSSHAIR): Always (default), Weapon drawn, or Off. Only the aiming dot or reticle is gated, and it stays gated when you look at a person or a target. The center interact ring and its glyph stay, including while the weapon is holstered and while the rule is Off. Iron sights are left to the game. Prompts, target cards, hit markers, the kill X, the damage ring, and the stealth pill stay. Crosshair Style is a separate setting.

## New in 0.43.0.33 (alpha)
- **Moragar's Choice** matches the author's current in-game layout, including the scanner card positions. The source file is `preset/HorizonUI.moragars-choice.ini`. The installer still places it at `Interface\HorizonUI\presets\moragars_choice.ini`.

## New in 0.43.0.32 (alpha)
- **Compact name pill:** verbs such as Use and Recycle always show in full. A long name is the part that shortens, and the pill grows as needed so verbs are never cut. The accent name and the red steal name are unchanged.
- **SCANNER and COMMS:** the module status box starts collapsed every time F11 opens. The chevron still expands it.
- **Welcome intro switch:** F11 > EFFECTS > **WELCOME INTRO** turns the save-load intro on or off. It uses the existing `[UI] StartupIntro` setting (`1` on, `0` off). The ini key still works, and off still logs that the intro was skipped.

## New in 0.43.0.31 (alpha)
This covers everything since 0.42.0.13. The full list is in [CHANGELOG.md](CHANGELOG.md).

- **Message Log (new, optional):** a searchable history of the messages Horizon shows on your HUD. Open it from **F11 > CONTROLS > MESSAGE LOG > OPEN**. See [Message Log](#message-log) below.
- **Comms module (subtitles and dialogue):** Comms gives you Horizon subtitles and the Horizon dialogue menu together. It replaces any dialogue menu mod, such as Enhanced Dialogue Interface, so uninstall that mod first. In F11, the **COMMS** tab now has a full-width **SUBTITLES / DIALOGUE** selector at the very top. Pick the one you want to edit; the settings under it change only that page.
- **Compact vitals card:** the new **HEALTH AND O2 BARS** setting (F11 > CARDS) can be **FULL** (the separate cards, still the default) or **COMPACT**. COMPACT shows boost, health and oxygen together on the same merged card that **COMPACT MODE** uses. That card follows your jetpack and vitals show rules, and **ARRANGE CARDS** can move it whenever either compact setting is on.
- **Compact name hover (now the default):** the name you look at shows as a slim one-line card with an icon, the name and the key. The name is drawn in your accent color, and in red when the prompt is for stealing. The taller card is still there: F11 > CARDS > **NAME HOVER** > **FULL**. Moragar's Choice uses Compact.
- **Welcome intro:** after you load a save, Horizon plays a short welcome: the HORIZON UI wordmark, one star sweep of about 2 seconds, then a line with the name of your loaded preset. It's drawn in your accent color with no panel, ends at about 6 seconds, never pauses the game and never takes input. It plays after a save load only, not on fast travel. Turn it off with **WELCOME INTRO** in F11 > EFFECTS, or with `StartupIntro=0` under `[UI]` in `HorizonUI.user.ini`.
- **Boost row reflow:** when the boost row on the merged card is hidden (for example, when boost is full under the default jetpack rule), the card closes up around the rows that remain.
- **More card looks in F11 > STYLE:** **CARD BACKGROUND %** (0 is clear, 100 is solid), **CARD SHADOW %** and **SETTINGS WINDOW %** (how see-through the F11 window is). These settings map straight to opacity. At the defaults, cards on dark card colors look a little more solid than in 0.42, and cards on light card colors a little lighter.
- **More messages become cards (Comms):** other notices the game shows get a generic **GAME** card, and a notice that contains Artifact gets an **ARTIFACT** card. A notice longer than 200 characters shows shortened with "..." on the card; the Message Log keeps up to about 256 characters of it. These use the same **COMPANION REACTION CARD** switch in F11 > COMMS (SUBTITLES page).
- **Other fixes:**
  - F11 opens and closes more reliably (one press opens it, the next closes it), and it lets go cleanly when a full-screen menu such as the character screen covers the HUD.
  - The TAKE card's key letter and HOLD text stay at least 13 px, and the jetpack card keeps its gap above Vitals.
  - The Message Log never deletes files, retries a failed save, and never replaces an existing log with an empty one.
- **New settings** (all start at their defaults when you update): `[Cards]` `NameHover` (`0` = compact, `1` = full) and `VitalsBars` (`0` = full, `1` = compact); `[Style]` `CardBgOpacity` (`92`), `CardShadow` (`12`) and `SettingsOpacity` (`93`); `[UI]` `StartupIntro` (`1`); and the new `[MessageLog]` section with `Record` (`1`), `LogTypes`, `HistorySize` (`500`), `Persist` (`1`) and `MissedBadge` (`1`, reserved: nothing is drawn for it yet).

### Known issues
- An arranged compact card near the bottom of the screen can shift when the boost row hides.
- The welcome intro may sit slightly left of center.
- Still true from 0.42.0.13: the blue quest diamond in the world and on the HUD compass uses the game's own style; the companion reaction card recognizes only English game text and names of up to 4 words; and the Scope chip's HOLDING BREATH label is inferred from your O2 going down, so it can show whenever O2 is draining.

### Planned (not released)
Inventory and Ship UI modules are planned. They aren't in this build or in any release yet.

## Message Log
The Message Log is a history of the messages Horizon shows on your HUD, so you can read one again after it fades.

- **Open it:** F11 > CONTROLS > **MESSAGE LOG** > **OPEN**. It opens from the keyboard only; a controller can move around once it's open. If the row is grayed out and reads "needs Notifications", the installer's Message Log option isn't installed.
- **Start empty:** The Message Log starts empty and records messages from the moment it's enabled. Messages from before you installed Horizon UI can't be recovered.
- **Message types:** Medical, Crew, Reactions (companion reactions), Busy, Crime, Credits, Quest, Location, Game and XP. Quest, Location and XP messages come from the Comms module, so they're recorded only when Comms is installed. "CALMED" lines aren't saved.
- **Filters:** a chip for each type, with a count, shows or hides that type in the log. Hiding a type this way doesn't delete anything.
- **Search:** the find box at the top filters the log as you type. Press **/** to jump to it.
- **ALL TIME:** on shows everything stored for the character; off shows only this play session.
- **Pins:** **PIN** (or **UNPIN**) keeps the selected message at the top, up to 50 pins. Pins sit on top of your history size, so history never pushes them out.
- **CLEAR SESSION:** removes the unpinned messages of this play session that are showing, after you confirm.
- **SETTINGS** (inside the log): **RECORD MESSAGES**, **SAVE TO DISK**, **FOLDER** (shown when SAVE TO DISK is off), **HISTORY** (100 to 1000 messages, in steps of 100, 500 by default), a switch for each message type, and **OLD CHARACTERS** (the log files of other characters).
- **Recording:** message types you turn off are never recorded. They still show on screen as usual. To stop recording completely, turn off **RECORD MESSAGES** or set `Record=0` under `[MessageLog]` in `HorizonUI.user.ini`.
- **History per character:** one file per character (not per save) in `Documents\My Games\Starfield\SFSE\HorizonUI\MessageLog\`, named `MessageLog_<character>.json`. The character is a hex ID, not your character's name. A new game plus that changes the character ID starts a new log.
- **Save to disk off:** `Persist=0` keeps the log in memory only, so nothing survives a restart. It only stops writing; Horizon UI never deletes files, and existing log files stay where they are.
- **Earlier saves:** if you load an earlier save, the messages from the later point are kept and shown dimmed, with "from a later point". The history size still drops the oldest unpinned messages.
- **Privacy:** the places and real-world times saved with each message stay on your PC.

## Requirements
- **Starfield** (PC). Tested on game version 1.16.244.
- **[Starfield Script Extender (SFSE)](https://sfse.silverlock.org/)** for that game version. SFSE isn't included, so install it separately and launch with `sfse_loader.exe`.
- **[Address Library for SFSE Plugins](https://www.nexusmods.com/starfield/mods/3256)** for that game version (required). It isn't included; `HorizonUI.dll` needs it to load.
- **Horizon UI Core**, always required. The FOMOD (`HorizonUI-0.44.3.2-FOMOD.zip`) installs it automatically; Quick Menu, Comms, the Message Log, the Scanner and Scope are optional modules inside it, not separate mods. They all need Core's `HorizonUI.dll`, settings files, F11 menu and HUD.
- **Loose files enabled** in `Documents\My Games\Starfield\StarfieldCustom.ini` (create it if missing):

  ```ini
  [Archive]
  bInvalidateOlderFiles=1
  sResourceDataDirsFinal=
  ```

  Without this, Starfield ignores loose interface files and you'll see the vanilla HUD.

## Install
Download the one **FOMOD installer**, `HorizonUI-0.44.3.2-FOMOD.zip`, from [Releases](https://github.com/moragar360/HorizonUI-Starfield/releases), and install it with Vortex or Mod Organizer 2. **Core** (the HUD, the settings files, the F11 menu and `HorizonUI.dll`) is always required and installs automatically. The installer then walks you through Font, Settings Preset and the optional modules: Quick Menu (Favorites), Comms (subtitles and dialogue), Scanner, Scope, Message Log, and Mission Log. Those modules are part of the same download, not separate mods, and they need Core.

**Scope:** the Scope module changes the scope view and is ticked by default. If you use another scope mod, untick Scope.

**Comms:** Comms replaces subtitle mods (such as Enhanced Subtitles) and dialogue menu mods (such as Enhanced Dialogue Interface). Uninstall yours first. **StarUI HUD** replaces the same HUD file as Horizon UI, so uninstall it too.

**Mission Log:** Mission Log replaces `Interface\missionmenu.swf` and `missionmenu_lrg.swf`. If you use another Mission Log mod, untick Mission Log. Unchecked, the installer leaves vanilla or the other Mission Log mod untouched.

**Updating from 0.42.x or 0.44.0.0:** install 0.44.3.2 over your existing Horizon UI. Your `HorizonUI.user.ini` and saved presets are kept, and the new settings start at their defaults. The name hover is now Compact by default; to get the taller card back, choose **FULL** under NAME HOVER in F11 > CARDS. In Vortex, an update reuses your earlier installer choices; to change them, right-click the mod and choose Reinstall.

**Updating to 0.44.0.0:** Quick Menu (Favorites) is a new optional module and is ticked on a fresh install. In Vortex, an update or reinstall that reuses your earlier installer choices may untick it; re-tick Quick Menu (Favorites) to keep Horizon's quick menu.

For a manual install, extract the zip and copy the contents of its `00 Core` folder into `Data\`, then the folders of any parts you want (`01 Horizon Font`, `02 Preset - Moragars Choice`, `05 Quick Menu`, `10 Comms`, `11 Comms Dialogue`, `20 Scanner`, `30 Scope`, `40 Notifications` for the Message Log, `50 Mission Log`). Skip the `fomod` folder, and don't create `HorizonUI.user.ini` yourself; F11 makes it.

If you untick Quick Menu (Favorites), or skip `05 Quick Menu` on a manual install or an MO2 Merge upgrade, also remove any leftover `Interface\favoritesmenu.swf` and `favoritesmenu_lrg.swf` left from Core. Otherwise Horizon's quick menu stays in place while F11 shows the style setting locked.

## Tip: the COMMS tab in F11
Subtitles and dialogue share one tab in F11. At the top of the **COMMS** tab, a full-width **SUBTITLES / DIALOGUE** selector switches between the two pages. The settings below it change only the page you've picked, so check which one is selected before you edit.

## Accessibility: ships in the scanner
In the Horizon Scanner's Signals list, ship ownership is shown by the row label and icon as well as color (YOUR SHIP, YOUR VEHICLE, Companion ship), so colorblind players can tell them apart.

## What the plugin does
`HorizonUI.dll` is a small SFSE plugin that runs alongside the HUD's interface files:
- **F11 live settings window:** opens the settings menu from your key (F11 by default, rebindable) and handles its input. It opens from the main HUD only (not inside the hand scanner, and pulling out the scanner closes it) and stays closed in full-screen game menus like the inventory, starmap, builders, dialogue, the mission board and books, and while you aim down a scope or inspect an item. It also passes the **+** key on to Arrange Cards, for the scope chip's size.
- **Mouse wheel** support in Horizon's menus.
- **Settings files:** reads the shipped `HorizonUI.default.ini` and your `HorizonUI.user.ini`, saves changes safely, and keeps one backup per update (`HorizonUI.user.bak.ini`).
- **Presets:** lists, applies, saves, hides, and undoes presets in `Interface\HorizonUI\presets\` (your own go in `presets\user\`). Remove from list hides a saved preset; the file stays in `Data\Interface\HorizonUI\presets\user\`. Horizon UI never deletes files.
- **Message Log:** records your HUD messages per character, keeps the history and your pins, and writes them to disk safely. It never deletes files.
- **Welcome intro:** tells the HUD when a save is loading so the intro can play after the load. Turn it off with WELCOME INTRO in F11 > EFFECTS, or with `StartupIntro=0` under `[UI]`. Off still logs that the intro was skipped.
- **Scanner state:** tells the HUD and Comms while the hand scanner is open, so they stay hidden for the whole scan, even while you switch scanner tools.

Plugin log file: `Documents\My Games\Starfield\SFSE\Logs\HorizonUI.log`

## Building from source
**Requirements**
- Windows with **Visual Studio 2022** (MSVC, C++23)
- **[xmake](https://xmake.io)** 3.0.0 or newer
- **[CommonLibSF](https://github.com/libxse/commonlibsf)** (libxse), commit `9d090c4c521f4f2c1aa00bb05923c380d47ae596`, included as a git submodule in `lib/commonlibsf`, with `lib/commonlib-shared` at `9fbb74d628134ab4ea3a3cf5c0ed3f7eeabbd01d`. Clone with `git clone --recurse-submodules https://github.com/moragar360/HorizonUI-Starfield`

**Build**
1. Open a **Developer PowerShell for VS 2022** in the repo folder.
2. Run:

   ```powershell
   xmake f -c -y -m releasedbg
   xmake build -y
   ```

3. The plugin is written to `build\windows\x64\releasedbg\HorizonUI.dll`.
4. HUD movies are not produced by xmake. Splice `actionscript/horizon_block.as` into HUDMenu (`hudmenu` and `hudmenu_lrg`) and follow the **Mandatory GFX splice gate** in `docs/research/0.43.1.0_perf_investigation.md`: add `import flash.utils.getTimer;` on the host class, then export FFDec P-code and confirm the import exists and `hzPerfNow` resolves `getTimer`. Do not package gfx that fail that gate.
5. Before a pack, run `tools/pack.ps1 -MovieDir <folder of the packed HUD and menu movies>`. It rebuilds `fonts_horizon.swf` (Exo 2 ids 1–3), fails if the committed coverage table does not match that SWF, and fails if the trait-collision test or the compiled ABC check hits. It does not zip a FOMOD. The FOMOD zip, the license notices, and the source archive are `tools/pack_fomod.ps1` and `tools/pack_source.ps1`, described in `docs/RELEASE.md`.

Copy it to `Data\SFSE\Plugins\` and check the log for `HorizonUI 0.44.3.2 loaded`.

### Debug traces (developers)
Release builds keep the extra debug traces off: `HZ_HUD_MSG_CAPTURE` is `0`, `HZ_COMMS_MSG_LOG` is `0`, `HZC_MSG_LOG` is `false` and `hzcRxDbgOn` defaults to `false`. The one-line `comms reaction:` status and the one-time `comms reaction selftest:` lines stay on. To turn the traces back on for an in-game check:

1. `src/hz_version.h`: set `HZ_HUD_MSG_CAPTURE` to `1` for the unfiltered `hud capture:` line.
2. `src/hz_version.h`: set `HZ_COMMS_MSG_LOG` to `1` for the `hud message:` line and the `comms msg:` lines.
3. `actionscript/comms/hzc_block.as`: set `HZC_MSG_LOG` to `true` for the movie's verbose queue.
4. In that same file, change the `hzcRxDbgOn` default from `false` to `true`.
5. Update the test pins that expect the traces to be off: `tests/reaction_match_test.js` (`HZC_MSG_LOG` is `false`) and `tests/preset_list_test.cpp` (`HZ_COMMS_MSG_LOG == 0` and `HZ_HUD_MSG_CAPTURE == 0`).

`Debug=0` in the ini only stops the movie queue. It doesn't turn off the one-line status. These steps don't change the settings schema (`0.43.5.0`).

## Repository layout
```
src/main.cpp      plugin source
src/pch.h         precompiled header
lib/commonlibsf   CommonLibSF (git submodule)
xmake.lua         build script
res/HorizonUI.rc.in  version resource template (file version, company and copyright)
LICENSE           GPL-3.0
EXCEPTIONS        modding exception to the GPL
```

The `actionscript/` folder includes Horizon's own scripts and, under `actionscript/imp/` and `actionscript/scope/imp/`, decompiled ActionScript from Starfield's interface menus (HUDMenu, DialogueMenu, HUDMessagesMenu, MonocleMenu and ScopeMenu) that Horizon builds on. Those game scripts belong to their owners and aren't covered by this repository's license. The repository doesn't include any other game files.

## License
The plugin source is licensed under the **GNU General Public License v3.0** (see `LICENSE`). Like CommonLibSF, it includes the modding exception in `EXCEPTIONS`.

## Credits
- **Author:** [moragar](https://www.nexusmods.com/profile/moragar)
- **License:** GNU General Public License, version 3, or any later version, plus the additional permissions in `EXCEPTIONS`. CommonLibSF is included under GPL-3.0-or-later with its own modding exception and linking exception.
- **Exo 2** by Natanael Gama, **Roboto** by Christian Robertson (with ParaType and Font Bureau), **Saira** by the Saira Project Authors, and **Titillium Web** by Accademia di Belle Arti di Urbino. Each of these is licensed under the SIL Open Font License 1.1.
- **Horizon Stellar:** Based on Orbitron, originally designed by Matt McInerney. Modified and adapted for Horizon UI's Scaleform interface. Distributed under the SIL Open Font License 1.1. Horizon Stellar is not endorsed by the original author. Copyright 2018 The Orbitron Project Authors (https://github.com/theleagueof/orbitron), with Reserved Font Name: "Orbitron". The full license is in `packaging/notices/OFL-HorizonStellar.txt`. Version 0.44.3 adds Polish letters, guillemets, low quotes and the middle dot; see `Interface/HorizonUI/fonts/horizon-stellar/README.md`.
- **Horizon Aerospace:** Based on Nasal by Raymond Larabie of Typodermic Fonts, modified by Moragar for the Horizon UI project. Nasal and Horizon Aerospace are under CC0 1.0 Universal, not under the GPL above, which covers Horizon UI's code. The notice is `packaging/notices/CC0-HorizonAerospace.txt`; every change is listed in `Interface/HorizonUI/fonts/horizon-aerospace/README.md`. Horizon Aerospace is not affiliated with or endorsed by NASA or Typodermic Fonts.
- **spdlog** 1.16.0 by Gabi Melman, MIT License. This build uses the C++ standard library for formatting, so fmt is not compiled in.
- **SFSE team**, for the Starfield Script Extender
- **CommonLibSF** commit `9d090c4c521f4f2c1aa00bb05923c380d47ae596` and **commonlib-shared** commit `9fbb74d628134ab4ea3a3cf5c0ed3f7eeabbd01d` ([libxse/commonlibsf](https://github.com/libxse/commonlibsf), [libxse/commonlib-shared](https://github.com/libxse/commonlib-shared))
- **AEGIS** by [Jaderay](https://www.nexusmods.com/profile/jaderay?gameId=4187) (no longer publicly listed): thanks for showing how the scanner's data works. Horizon includes none of its code or art.
- **HONKCORE** by beepcmyk: thanks for showing how the scanner's data works. Horizon includes none of its code or art.
- Game icons (weapon outlines, Starborn powers) are loaded from your game at runtime and aren't bundled.

## Links
- Nexus: link coming with the Nexus release. Author profile: [moragar](https://www.nexusmods.com/profile/moragar)
- Bugs and feedback: [GitHub Issues](https://github.com/moragar360/HorizonUI-Starfield/issues)
