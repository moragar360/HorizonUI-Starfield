# Changelog

All notable changes to Horizon UI are listed here, newest first. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Horizon UI is in alpha, so settings and layouts may still change before 1.0.

Only published releases are listed. 0.40.0, 0.40.1 and 0.40.3 were never published; 0.41.0 replaced 0.40.3, and its entry includes the changes prepared for 0.40.3.

## [0.45.0.0-alpha] - 2026-12-24

Planet Quests card. On a planet, moon, or station the quest tracker can list the local quests, keep an off-planet tracked quest pinned with OFF PLANET, and fall back to the classic tracked card in orbit, in space, or when nothing local is active. F11 ships Planet Quests on, with Detailed and Simple. The settings schema stays 0.43.5.0. This build also includes the 0.44.3.2 scanner cards fix.

Crew Roster keeps every row after the SkillPatches library loads, and a pill or row click keeps its press through mouse up. Board and Matrix clicks are taken on the stage before the vanilla tab bar can swallow them, and a release on a different control is dropped. A typed Crew search looks across every crew member while a skill pill stays selected, and that skill filter returns when the query is cleared. The list header shows the search match count. Search typing installs the window keyboard hook when Crew or the Mission Log opens, not only after the HUD-ready poll. That install stays on the first live game window and does not subclass it again or move the hook to another window while that game window is still open. A gated in-memory mouse trace records left clicks from the window and the Crew stage listener, then writes that ring when Crew closes. The ring holds 256 clicks, and a missed Crew click records the clip that received the event. Roster, Board, Matrix, assignment pills, and skill pills show a hover ring without redrawing the header. Clear stops the click before Search can turn typing back on. The mouse trace also records `WM_LBUTTONDBLCLK`. Simple Planet Quests mode returns to the compact classic card height after Detailed. The 0.45.0 installer also offers Horizon Ship Builder 0.2.0.0 as a recommended optional module.

Optional Mission Log module. The installer checkbox follows the Comms pattern: ticked by default, and not pre-selected when a loose `missionmenu.swf` or `missionmenu_lrg.swf` is already present. The module replaces those two movies and ships `mission_log.marker`. Unticked, vanilla or another Mission Log mod stays in place. The Horizon Mission Log groups quests by planet and system, with live search, category and location filters, and the vanilla Track / Show on Map / Set Course / Show All Targets / Reject actions. Location grouping reuses the Planet Quests snapshot. If that snapshot has not arrived yet, location pills stay hidden.

## [0.44.3.2-alpha] - 2026-12-24

File version, F11 header, movie build labels, and the FOMOD read 0.44.3.2. The settings schema (`HZF::kVersion` and `HZ_VERSION`) stays 0.43.5.0, so existing `HorizonUI.user.ini` files and saved presets are not marked older. A preset saved in game still records that schema version.

This hotfix restores the scanner Planet, Bioscan, Traits, SIGNALS `IN RANGE` count, RANGE, world markers, and social spells that 0.44.3.1 left empty. HUDMenu still owns compass, environment, location, and frequent env, and those five providers stay on the HUD with no bridge traffic. The scanner movie reads the four Monocle providers HUDMenu does not receive, and packs planet, freq, pick, and known-resource content only when that content changes. Heading, marker screen percents, and scan distance do not bump the host revision. The 0.44.3.1 hover path stays the same: no new per-frame work, timers, polling, or full dumps on hover. The scanner-open log records pack length, planet, and target before the HUD can accept the pack, so `HorizonUI.log` no longer prints a misleading `len=0` line.

## [0.44.3.1-alpha] - 2026-12-23

File version, F11 header, movie build labels, and the FOMOD read 0.44.3.1. The settings schema (`HZF::kVersion` and `HZ_VERSION`) stays 0.43.5.0, so existing `HorizonUI.user.ini` files and saved presets are not marked older. A preset saved in game still records that schema version.

This hotfix stops the hand-scanner stutter from 0.44.3.0. While the scanner stays open, the HUD reads the live scanner data itself. Heading, marker positions, and scan distance update in place. The scanner movie still sends pick fields, buttons, the close flag, the applied pick, and the marker-holder transform, and only when those values change. Unused legendary-mod rows stay off that pack. Scanner cards, the compass, and world markers keep the 0.44.3.0 look. The scanner item card and container list still rebuild when the target changes.

## [0.44.3.0-alpha] - unreleased

File version, F11 header, movie build labels, and the FOMOD read 0.44.3.0. The settings schema (`HZF::kVersion` and `HZ_VERSION`) stays 0.43.5.0, so existing `HorizonUI.user.ini` files and saved presets are not marked older. A preset saved in game still records that schema version.

The hand scanner draws on the persistent HUD. The scanner item card and container list stay available, and ARRANGE SCANNER hides the game's own item card. Subtitles, Dialogue, and Scanner FONT offer the same faces as STYLE -> FONT, and a chosen face changes that movie only. Advanced performance timing off also turns off its sub-options. Speaker name color Custom has a hex field.

Moragar's Choice is the author's 2026-12-22 layout. `[Comms] HzRev` stays `0`.

## [0.44.2.0-alpha] - unreleased

File version, F11 header, movie build labels, and the FOMOD read 0.44.2.0. The settings schema (`HZF::kVersion` and `HZ_VERSION`) stays 0.43.5.0, so existing `HorizonUI.user.ini` files and saved presets are not marked older.

The hand scanner draws on the persistent HUD. Panels, the text pool, the cached `[Scanner]` settings, font probes, and translations are built when the HUD is ready. Opening the scanner shows that layer. The scanner movie hides the game clips and passes the current pick, markers, and buttons to the HUD. The scanner item card and container list keep ARRANGE SCANNER `ScanCardX` / `ScanCardY`, and the container list finds its row count without stepping down one row at a time.

F11 names the two custom affliction colors Debuff color and Buff color. Debuff color (`AfflictionColorHex`) is injuries, hazards, debuffs, and overweight. Buff color (`AfflictionColorGoodHex`) is benefits other than sustenance. The Sustenance list says Buff & Debuff instead of Good & Bad. The setting keys and the saved values are unchanged.

Pointing at an Entangled power interlock keeps the laser number. Vanilla draws that number in the header badge (or on a second line of the name or the activate label). The target card keeps a 1-2 digit badge, and the activate label keeps a numeric second line only for that interlock. A name that merely contains those digits, such as Sector 17, still shows laser 7. A resource element symbol is not added to the name.

F11 puts Sustenance color and Custom sustenance color directly under Sustenance. The setting keys and the saved values are unchanged.

The global COMPACT switch at the top of F11 keeps the affliction card and shows its chips as an icon row. The F11 preview shows that same icon row while Compact is on. Turning that switch off uses the saved layout again. The saved layout value is not changed. The planet card's own compact does not do this.

Looking at an owned outpost turret uses the turret icon. The hover payload has no form type and no keyword, and a turret sends no activate verb, so the icon used to fall through to the old circle. The name already on that payload is matched when the target changes. Doors, containers, people, ships, and terminals keep their icons.

## [0.44.1.0-alpha] - unreleased

File version, F11 header, movie build labels, and the FOMOD read 0.44.1.0. The settings schema (`HZF::kVersion` and `HZ_VERSION`) stays 0.43.5.0, so existing `HorizonUI.user.ini` files and saved presets are not marked older.

### Fixed
- **Context icon:** with the target card on, the filled accent icon sits in the compact prompt, before the name, in place of the circle. It is the same height as the name. The types are still person, item, container, locked container, door, locked door, and ship. The chest ring no longer draws one. The type is still chosen only when the target changes. Turning the card off from F11 hides that icon with the card. The buttons are not walked again.
- **Equipment card shadow:** the weapon card no longer draws the stacked black drop shadow. The panel, the border, the size, and the text stay. Every other card still draws its shadow. The body is painted by the same equipment draw as before, not on an idle frame.
- **Holstered corner shadow:** the faint dark patch that stays in the bottom-right when the weapon is holstered is the game's own blurred backing on the right meters. That symbol has no instance name, so it was never in the hide list. It is hidden with the vanilla ammo readouts, on the same rebuild as those readouts. The named health, ammo, power, and grenade clips are unchanged.
- **Affliction chips:** Fed and Hydrated stay green with Dynamic Afflictions on. Their icons are `SustenanceFood_Positive_1` and `SustenanceDrink_Positive_1`, and the rank after Positive was read as an injury. The subtitle drops that rank. A named affliction uses its own treatment mark instead of the injury mark on every chip: a drop for drink, a fork and knife for food, a bone, an ointment flame, a head, a pair of lungs, a bandage, a stomach, an infection, and a capsule. Environmental hazards keep the thermal, radiation, airborne, and corrosive marks. A body-group label that does not match the name is replaced. A real symptom such as Blisters is kept. The chip text size is unchanged. The chip is still built when the alert or the effect list changes, not on a frame.
- **Affliction layout:** F11 and `AfflictionLayout` now have four choices. 0 is a column of cards, 1 is a row of cards, 2 is a column of icons, and 3 is a row of icons. A saved 2 stays a column of icons. The chip text size does not change. The choice is applied when the setting changes.
- **Scanner loot box:** looking at a container or a loose item no longer leaves the game's empty loot frame up beside the scan. Horizon closes that frame on the pick, and when the scanner finishes opening, including an open that does not read the settings files again. A later object is not judged by the point that frame left off the crosshair, so its name stays. A point that is still fresh and off the crosshair still hides the tag. The close is not sent on a frame.
- **Equipment "Weapon drawn only":** a gun that never shows a HUD reticle still counts as drawn while its ammo counter is on. Magpulse and Magstorm are that case (the barrel laser leaves the reticle on none, and `IsWeaponOut` is 2). That decision is stored with the other weapon reticles, so looking at a person, a door, or a container, or giving an order, keeps the gun drawn. A rifle, pistol, shotgun, laser, or cutter reticle still counts, including when the HUD crosshair is off. Unarmed, fists, and a tool stay hidden. The latch updates on the crosshair event and, while the reticle is still none, on the weapon event that already stores the ammo counter. The plugin still does not poll weapon state. A holster whose reticle becomes none before that ammo flag clears still counts as drawn until the weapon update. The equipped-weapon feed does not say whether the gun is in hand.
- **Long target names:** the compact prompt keeps the name at least 180 px wide and at most two lines, then an ellipsis. A long verb no longer squeezes the name into a one- or two-character column. A name the font never breaks, such as a long German compound or CJK on a build that does not break it, still stops at two lines and ends in an ellipsis. A name that fits on one line still gets the Horizon Stellar punctuation substitution. The width and the wrap are cached for that name, the resolved font face, and the language. They are measured again only when that identity or the assigned width changes. Idle frames do not measure text.
- **Target card off:** turning the target card off restores the game's own prompt and then leaves `Header_mc` and `RolloverActivationHolder_mc` alone. Horizon no longer stores those two as forced visible with alpha 1, which left the name plate faded and left a ghost of the name after you looked away. A clip Horizon had zeroed while the game still has it showing is put back to full alpha once. A clip the game has already hidden is not written. The item card, the container list, and the value line stay in the state the game had. The frame tick does not walk the prompt again after that.
- **Quest card on a new game:** "Mission started" is the game's quest-added toast. When several quests start and none is tracked, the card shows the last one. An earlier quest the game marks active stays, and a later start does not replace it. The card does not set the game's active quest. The game's own hold does that: user event `SetMissionActive`, hold (the tap is hidden), event `HUDNotification_SetMissionActive` with that quest's id. Horizon's mission toast copies that hold hint, including the bound key, onto the quest the game's button is offering. The toast does not send the event. The banner art is hidden, and the set-active button stays live, so holding that button is the game's own hold instead of falling through to jump.
- **Scanner name rows:** a person's name is on the world tag again, next to PERSON SCAN and the range. It is also the first row of the person card. A second line pushes PERSON, the social skills, and the bounty, and the world tag's type line, down by the measured height. The cards grow with that text. The measurement runs when the card is drawn, which is when the target changes, not on an idle frame.
- **Scanner info card:** the center scanned card (world tag, scanned plant or creature, and the person strip) stays up only while the object's screen point is inside a small fixed angle. That angle does not grow when you stand close, and it is not widened by the object's bounds. The activate prompt stays true across a person's whole body, so it no longer forces the card on. A person is accepted from the feet up to the head (chest at 1.4 m, head at 1.7 m) using perspective projection, inside the same horizontal angle. The lift is capped at the head's size at 1 m, so a chest at arm's length still counts and a nearer body does not cover the screen. A lifted point of (0, 0) is not a hit. A plant or a crate keeps the game's point with no lift. A rollover position of (0, 0) is not a position, so it does not count as off-angle. The decision runs on the hover card's existing position and activation events, and on a pick. Idle frames only read the cached flag.

### Added
- **Hover context icon:** with the target card on, the compact prompt draws a filled accent icon before the name, the same height as the name, in place of the circle. The types are person, item, container, locked container, door, locked door, and ship. The type is chosen when the target changes, from the activation data the HUD already has: the door icon, the mode (item or container list), a lock level after a line break on the button, and the button verb. An unknown prompt keeps the circle. A plant or a living creature does not get an icon here. Harvest and the living scan are the scanner's own card, and that card is unchanged. A dead creature you can loot is a container. Idle frames do not draw it. The old chest-ring host stays hidden.
- **Planet time, two lines:** F11 CLOCKS replaces the single planet-time list with Time Line 1 and Time Line 2. Each line is Off, Local, UT, or PC. The card labels those clocks LOCAL, UT, and PC/REAL. Both Off hides the time. The same clock on both lines shows once. When there is no local day, including on a ship, Local shows the UT clock and labels it UT. If the other line is already UT, that clock is drawn once. A saved TimeDisplay value still loads as the same clocks: off, local, PC, local then PC, UT, local then UT, or UT then PC. The new keys are TimeLine1 and TimeLine2. The default is still local, then the PC clock.
- **Mission toast hold hint:** the key is a small key cap, the same kind of pill as the Settings footer, so the line reads HOLD, the key, then SET MISSION ACTIVE. The cap is drawn with `hzcSet` on the player's Font setting, at the toast's 13 px text size, and the format is applied again after the field is sized so the button clip's own face cannot replace it. The pill adds horizontal and vertical padding around the measured glyph. On PC, Starfield 1.16.244 maps this hold to QuickMission. The compiled default is keyboard L and the gamepad Menu/Start button. The cap shows the keyboard key the game resolved (L unless you changed it). A gamepad field shows the Menu/Start glyph, never A. If the PC field is still empty when the eight-frame look ends, the cap shows L. The toast does not send the event. Holding L reaches the game's hold button: `ProcessUserEvent` forwards that user event while the button is showing, and the button stays at alpha 1. A thin rule in the card's edge color sits between the objective and that line, and only when the line is there. The toast grows by that row. A toast with no hold line stays the same height. The row is drawn when the line is committed, not on the frames in between.
- **Messages that stayed vanilla:** a quest the game marks active, and a quest-text update, use the same mission toast as a new objective. A planet location uses a Horizon card. The vanilla location plate has one owner: the scanner and the location card are two holds on one saved alpha, so a scan that starts during a location card cannot restore 0, and a location card during a scan cannot show the plate. The ninth card shifting the oldest out, turning the reaction cards off, and two or three location cards ending in the same pass release that hold. The hold is the cards still showing, so each ending card is marked ended before the check. A reaction or a crew line is matched on the original text, or only on its last line, so a prefix on the line above does not join the name. The line break is folded only for the generic game card. The message log still keeps the original text. Skill-challenge flyouts are a separate clip with no event this movie already receives, so they stay the game's.

## [0.44.0.0-alpha] - unreleased

File version, F11 header, movie build labels, and the FOMOD read 0.44.0.0. The settings schema (`HZF::kVersion` and `HZ_VERSION`) stays 0.43.5.0, so existing `HorizonUI.user.ini` files and saved presets are not marked older.

### Changed
- **F11 top bar:** ARRANGE CARDS (and ARRANGE SCANNER) is as wide as the longer full label at the current font, plus padding, so the label is not clipped. The search box stays centered. The same Compact and Arrange boxes stay on every tab, including SYSTEM. The Compact control's bar label is the short word COMPACT (localized). COMPACT MODE (STRIPS) remains the setting name and Setting Details. The INI key is still `Compact`.
- **Settings window:** the dark band under the panel is gone. It was a black rounded rect drawn 12 px below the panel.
- **Languages:** Italian, Brazilian Portuguese, and Japanese ship beside English, German, French, Spanish (Spain), Spanish (Latin America), Polish, and Simplified Chinese. Japanese uses the game's Japanese font, the same way Simplified Chinese uses the game's Chinese font.

### Fixed
- **Scanner card names wrap:** POI marker names, fauna/flora world tags, full planet names, full Signals rows and bioscan biome lines wrap onto extra lines at the same size. Those cards, pills and row highlight boxes grow down by the extra lines. The extra height is measured on the pooled text field (numLines and textHeight). Compact 44 px strips, resource chips, social rows and hint labels stay one line and use "..." when they do not fit. Horizon labels on those cards still come from the language files.
- **Equipment "Weapon drawn only":** the card shows when a weapon reticle is up (rifle, pistol, shotgun, laser, cutter), even if the HUD crosshair is turned off. Unarmed and fists stay hidden. The plugin does not poll weapon state. ALWAYS and COMBAT ONLY are unchanged. The F11 note is localized.
- **Object ring Custom color:** F11 shows the same hex field Custom Accent uses. The color is saved as `ObjectRingCustomColor`, not as `AccentHex`, so the HUD accent stays put. An empty value clears a color that was already saved. An invalid color such as `#GG0000` keeps the last good one. The ring is recolored when this changes or when the ring appears, not every frame. Footer OK commits the hex field that is still being typed, so a color such as FF8800 is saved instead of being dropped when the window closes.

### Added
- **Scanned flora and fauna:** the scanner can show the temperament, the scanned resource lines, the harvest name when the game sent one, and the plant rarity when the name plate is not the standard frame. It stays hidden until that target is scanned, and it hides when there is nothing to show. F11 > SCANNER has SCANNED FLORA AND FAUNA. The card moves in ARRANGE SCANNER. It updates when the scanner target changes or that target's scan data changes, not on a timer.
- **Affliction color:** F11 > CARDS > AFFLICTIONS has AFFLICTION COLOR. Dynamic (the default) uses green for a benefit such as Fed or Hydrated, red for an injury, and amber for a mild environmental hazard or being overweight. Fed and Hydrated are not base-game afflictions. The green benefit chips apply when a survival or needs mod adds those positive effects. Vanilla afflictions use red or amber. Single color uses one hex, or the accent when the hex is empty. Vanilla red paints every chip red. The color is applied when the list or the setting changes.

### Notes
- **Scanner outline flash:** flora and fauna world outlines that flash when the scanner opens or closes are engine highlight decals, not Horizon Scaleform. Opening the scanner with nothing drifted stays read-only. A fade or falloff write on every open is not shipped.

## [0.43.5.0-alpha] - unreleased (TESTONLY)

TESTONLY build on `test/0.43.5-all`, from `release/0.43.4.0`, with the Extended Quick Menu, the new HUD message card, and the 0.43.5 scanner work. The file version, F11 header and movie build labels read 0.43.5.0. The settings schema (HZF::kVersion and the HUD's HZ_VERSION) is 0.43.5.0 because of the new SCAN REACH setting. Existing `HorizonUI.user.ini` files and saved presets carry over; on the first start the plugin makes the usual one-time `HorizonUI.user.bak.ini` update backup, and presets saved before show "Made for 0.43.3.0: new settings use defaults." New Quick Menu keys default with Extended Mode off.

### Added
- **Quick Menu Extended Mode:** an F11 toggle adds Horizon slots 13-24. CROSS + BARS (the default) keeps the vanilla T for slots 1-12 and puts the extra slots in bars underneath. BARS is an F11 alternate that draws every slot in rows. Slot count defaults to 24 when Extended Mode is first turned on, and SLOTS PER ROW stays 4 / 6 / 8 (default 6). Keys for slots 13-24 start empty; you assign them in F11. Item assignments are stored per character. The game's own 12 favorites are unchanged. Controller support for the extra slots is later. Extended Mode locks if the Quick Menu module is not installed, or if Favorites Menu Extended or Favorites Banks is found. Assigning from Inventory to slots 13-24 uses the inventory row's uint handle/FormID (the same IDs the Favorite button sends). The selected-slot accent is a filled 2 px border (the same construction as the key chips), not a stroke-only outline, so all four sides show. Extra slots match the vanilla 1-12 Horizon cards (58 px at Slot Scale 1.0) with the real game item icon (fitted inside the card after it loads, same as slots 1-12) and a key chip (the name is on the highlight info panel). The extra grid sits in a dark rounded window titled EXTENDED FAVORITES, with a left accent strip and an occupied counter, in the same F11 Font as the rest of the menu. The item info panel is a Horizon card at the center-right of the screen.
- **SCAN REACH (changes gameplay):** F11 > SCANNER > SCAN REACH (`ScanReach` under `[Scanner]`, default 0 = VANILLA). 2X / 3X / 5X multiply the game's hand scanner highlight distance (50 m in the game) and scan distance (10 m in the game; the Surveying bonus still adds on top), capped at 500 m. The multiplier works on your game's current values, so another range mod's values are multiplied, not replaced. VANILLA changes nothing; going back to VANILLA restores the values Horizon found. If another mod, a startup bat or the console changes the range after Horizon set it, Horizon logs one line, gives back only the setting that still holds its own multiplied value, and leaves the rest alone until you pick another SCAN REACH. A long reach can cost FPS in busy areas. Applies the next time you open the scanner.

### Changed
- **F11 FONT:** APPEARANCE has one FONT dropdown (Game font, Exo 2, Saira, Horizon Stellar, Titillium Web, plus Roboto and Game font semibold). FONT FAMILY is gone as a separate row. `FontFace` and `[Style] Font=` still load and save; old INIs and presets map to the same look. Default remains Exo 2, including English, German, French, Spanish, and Polish. The pack subsets Exo 2 (Latin-1, Latin Extended-A, punctuation, Latin JSON glyphs) into FontLib ids 1–3 and rebuilds the coverage table from that SWF. A stale table fails the pack. Horizon Stellar stays hidden for Polish. An uncovered saved face keeps the INI and draws Saira, then Titillium Web. That face is resolved once at startup and only when Language or Font is applied in F11. The pack also fails if a packed HUD or menu movie has a slot/method name collision.
- **New HUD message card:** the cards Comms draws for game messages (credits, crew, medical, crime, "unavailable" notices, generic game notices) and the companion reaction card (LIKED THAT and the others) now share one look, the mission toast's: a 460 wide card with a round icon tile, a small colored header, a large uppercase title and up to two lines of text. The left bar is your accent color. The fill follows the F11 CARD OPACITY (HUD CARDS) and CARD BACKGROUND % settings; the card as a whole (fill and text) fades with the game's HUD opacity once, like the game's own messages, and out with the game's own message line. There is no timer line. The font and every F11 setting are unchanged.
- **At most 3 cards at once:** only the newest three message cards show. A card that has been pushed out stays hidden and its game line stays hidden too, so you never see the plain game text pop back; when a newer card ends, the older one shows again.
- **Generic game notices:** the old INFO and GAME type labels are gone, so the card is just the message. The F11 row is now GENERIC NOTICE LABEL: NONE (default), DATA or MISC. ARTIFACT cards keep their label. A saved GAME (3) from an older INI reads as NONE.
- **Compact:** The global COMPACT MODE setting now also makes the message cards one line tall (56): the title and, only when it fits whole, a short muted snippet (never a cut-off one).
- **Reaction card:** the companion reaction card ("Sarah liked that.") uses the same card. The reaction is the header, the name is the title (in the speaker color only if you picked one in F11 > COMMS; the default is the title white). The text-only form (card off) looks the same; on a message with no game line it now also fades with the game's HUD opacity.
- **ARRANGE CARDS:** the HUD MESSAGES box is 460 by 88 (it was 360 by 56) to match the new card. Saved positions keep their anchored edge. A card with no saved position still starts at the upper right.
- **HIGHLIGHT AREA:** the levels are now SMALL, VANILLA, LARGE, WIDE and FULL SCREEN (`ScanHighlightArea` 0, 1, 4, 5, 2). The old MAX (3) reads as FULL SCREEN. VANILLA writes nothing (the game, StarfieldCustom.ini or another highlight-radius mod stays). The Core DLL applies SMALL / LARGE / WIDE / FULL SCREEN only while the Scanner module is installed.
- **Presets keep your scanner choices:** applying a preset no longer puts HIGHLIGHT AREA, OUTLINE THICKNESS or SCAN REACH back to the default; a saved preset leaves them out.
- **OUTLINE THICKNESS** now also covers bounty targets.

### Fixed
- **Scanner card names wrap:** POI marker names, fauna/flora world tags, full planet names, full Signals rows and bioscan biome lines wrap onto extra lines at the same Exo 2 size. Those cards, pills and row highlight boxes grow down by the extra lines (measured on the pooled field; no throwaway clips per row). Compact 44 px strips, resource chips, social rows and hint labels stay one line and use "..." when they do not fit. German and Spanish long names stay whole where they wrap.
- **Equipment "Weapon drawn only":** the card shows when a weapon reticle is up (rifle, pistol, shotgun, laser, cutter), even if the HUD crosshair is turned off. Unarmed / fists stay hidden. The plugin does not poll `IsWeaponOut` (CommonLibSF has no usable weapon-state event). ALWAYS and COMBAT ONLY are unchanged.
- **Highlight area Vanilla is a passthrough:** VANILLA writes nothing (same as Outline Thickness Vanilla). A leftover Full screen (`ScanHighlightArea=2`) in the user ini is not applied when the Scanner module is off, so getini keeps the game / StarfieldCustom.ini / other-mod values. Saved ids keep their meaning (0 Small, 1 Vanilla, 2 Full screen, 3 Max reads as 2, 4 Large, 5 Wide). Full screen is still 0.45 / 4.0 / fade 1.0. A change writes once; opening the scanner does not rewrite Vanilla.
- **Container STEAL chip:** the STEAL tag on the full container list card (for example a first-aid kit) no longer overlaps the title or the ITEMS count. Room math uses the 140-wide ITEMS field; layout still runs only when the card content changes.
- **Hover + Container off:** turning the setting off restores the game's stock prompt the same frame (it used to stay hidden until a save and reload). Alpha and visible of every vanilla prompt clip Horizon changed are snapshotted before the first write and restored together. An alpha-hide that ran while vanilla rollOn / Header AnimIn still had the clip at 0 restores 1 (the shown state), so the name, panel and TALK / TRADE row come back with the leader line; unused key boxes keep visible=false. When the setting is off the hover tick does not touch those clips. The restore runs on that setting edge only; the hide list is not walked every frame.
- **Scanner signals on snow:** undiscovered world markers and Signals rows use a brighter cool gray with a small dark backing, so they stay readable on snow and bright ground. Redraws only when the marker or row data changes; no glow filter, and the marker layers are not torn down.
- **Highlight area sticks:** each time you open the scanner Horizon checks the cone and outline values it set and sets them again if something changed them (one log line). If something keeps changing them (three resets), Horizon gives back what it set and stops managing HIGHLIGHT AREA until you pick another level, so it never fights another mod. The log also notes once at load when your INI or another mod already widens the scanner.
- **Quick Menu extra icons:** an item icon on slots 13-24 no longer draws at native size over the card. It uses the vanilla 60 px BoundClip sizer and the same after-load fit as slots 1-12, so it stays inside the extra card below the key chip.
- **Quick Menu extra title font:** EXTENDED FAVORITES uses the same F11 Font helper as the rest of the menu (it could stay on the game face if it was drawn before the Horizon font loaded).
- **Quick Menu weapon icon tint:** weapon icons on slots 1-12 and 13-24 take the player's F11 accent the same way the HUD equipment card tints its weapon symbol (`hzIconCol` plus `ColorTransform(0,0,0,1, r, g, b, 0)`). Aid and power icons are unchanged. The tint follows a live accent change on the next Quick Menu redraw (not a poll).
- **Quick Menu extra window:** extra slots match the vanilla 1-12 Horizon cards (58 px at Slot Scale 1.0: radius 8, keychip at +5,+5, icon pad 4). The extra grid sits in a dark rounded window (#161A20) with a 1 px gray filled border and a left accent strip (no accent ring around the panel), titled EXTENDED FAVORITES, with an occupied counter `NN / 12`. Empty extras show a faint plus (HIDE leaves them undrawn; assign mode still shows them). F11 > CARDS > QUICK MENU adds EMPTY SLOTS, PANEL OPACITY and SLOT SCALE (`QuickMenuExtEmptySlots`, `QuickMenuExtPanelOpacity`, `QuickMenuExtSlotScale` under `[Cards Extra]`). Saved in the INI; the movie reads them the next time the Quick Menu opens (no game restart). Extra icons stay the real `LoadImageFixtureFromUIData` fixtures with the weapon accent tint.
- **Quick Menu hide-empty arrows:** when EMPTY SLOTS is Hide, keyboard and controller arrows skip hidden empty extras. Down from the T lands on the first occupied extra, or stays on the T if none are filled. Left / Right / Up / Down in the extra grid skip hidden cells. Inventory assign still visits empty extras while they are shown. Arrow-driven only (no per-frame scan).
- **Quick Menu extra key chips:** on extra slots, the key chip (box, padding, and font) follows Slot Scale. Long names (Home, End, PgUp, Insert, NUM keys) shrink the chip font to the slot width minus padding, down to 8 px, so the chip stays on the card. The +5,+5 inset scales with the slot. Extra chip text uses the same Exo 2 `hzqFace` / `embedFonts` path as vanilla 1-12 (a Scaleform `defaultTextFormat` copy had dropped the face and color, so extras drew as dark bars). Vanilla 1-12 chips are unchanged. Extra item icons still fit inside the card at Slot Scale 0.7 and 1.4.

### Notes
- This is a private TESTONLY build. It is not a public release.
- **Scanner outline flash:** flora/fauna world outlines that flash when the scanner opens or closes are engine highlight decals, not Horizon Scaleform. Opening the scanner with nothing drifted stays read-only. A fade/falloff write on every open, or a Vanilla look change, is not shipped. Flying creatures still flash on Full screen; that path is not the ResourceVeins falloff.


## [0.43.4.0-alpha] - 2026-11-23

Released as v0.43.4.0-alpha, Performance Update Pass 3. The SFSE plugin, its file version, the F11 header and the movie build labels read 0.43.4.0. 0.43.4 adds no settings, so only the settings schema (HZF::kVersion and the HUD's HZ_VERSION) stays 0.43.3.0: existing `HorizonUI.user.ini` files and saved presets carry over unchanged, there is no update backup of `HorizonUI.user.ini`, and presets saved in 0.43.3 are not shown as made for an older version.

### Performance
- **Comms hover stutter:** with Comms installed, hovering items or containers no longer causes repeated 60 to 120 ms freezes. Comms no longer reads its settings files during HUD mode changes, scanner opens or dialogue updates; it rereads them only after an F11 save. In testing on an older PC, these freezes became much rarer.
- **Scanner frame rate:** while the hand scanner is open, its markers, compass labels and range tags are no longer torn down and rebuilt almost every frame while you move or turn. Text pieces are created once and reused, markers that only move are just moved, and each part redraws only when its own information changes. The look and every F11 SCANNER setting are unchanged.
- **Scanner open hitch:** opening the scanner no longer reads the settings files twice.

### Changed
- **Quick Menu is optional:** the Horizon quick menu (`favoritesmenu.swf` and `favoritesmenu_lrg.swf`) moved out of Core into its own **Quick Menu (Favorites)** module on the Optional Modules page. It is ticked by default; untick it to keep the game's quick menu or another mod's. Unticked, F11 > CARDS > QUICK MENU > HORIZON STYLE appears locked, and your saved value is kept.

### Upgrade note
- **Vortex:** an update or reinstall that reuses your earlier installer choices may bring Quick Menu (Favorites) up unticked, because it is a new option. Re-tick it to keep Horizon's quick menu. For a manual install or an MO2 merge, remove any leftover `Interface\favoritesmenu.swf` and `favoritesmenu_lrg.swf` if you untick it.

## [0.43.3.0-alpha] - 2026-11-19

Released as v0.43.3.0-alpha. The settings schema (HZF::kVersion and the HUD's HZ_VERSION) is 0.43.3.0 (it was 0.42.0). An existing `HorizonUI.user.ini` and saved presets still carry over. On the first start of this DLL the plugin copies `HorizonUI.user.ini` to `HorizonUI.user.bak.ini` once (the usual update backup; it replaces an older backup), new saved presets read Version=0.43.3.0, and a preset saved with 0.42.0 shows "Made for 0.42.0: new settings use defaults." in F11 (it still applies as before).

### Added
- **Quick menu (Core in 0.43.3.0; optional from 0.43.4):** the game's quick menu (the favorites cross) draws each of the 12 slots as a Horizon card in your card style (accent, card color, opacity, shadow, text tone, font, text size, header case; read when the menu opens). All 12 slots use the same box size, and each slot's icon is scaled down to fit inside its box (it keeps its shape, is never enlarged, and stays clear of the key). Each slot shows the key you bound to it (keyboard and mouse; a controller shows no slot key text, like the game), a QUICK MENU header shows your bound close key (on a controller: the button mapped to Cancel, or no hint when that button is not known), and the selected slot gets the F11 selected look. The info card shows only what the game sends: the item name (and count), AMMO (name and count), DAMAGE (physical / EM / energy values) and SLOT (the selected slot's key, keyboard and mouse). The game sends no magazine / reserve split, so there is none. The game's icons, mouse, controller, assigning a slot and the close animation are the game's own code. Off switch: F11 > CARDS > QUICK MENU > HORIZON STYLE (`QuickMenuHorizon` under `[Cards Extra]`, default 1). Shipped `favoritesmenu.swf` and `favoritesmenu_lrg.swf` in Core in this release (an optional Quick Menu module from 0.43.4); another mod that replaces the same movie conflicts with it. *(Play-tested in the 20261119c test build: keyboard and mouse slot keys, the same box size for all 12 slots, weapon icons inside their boxes, and the controller Cancel hint on the QUICK MENU header.)*

### Fixed
- **Vehicle exit pill:** after you placed it in ARRANGE CARDS, the pill no longer jumps to the bottom left of the screen. Its default spot is now worked out from the visible screen area only (bottom right, where the game shows its exit prompt), never from the game's button, so ARRANGE CARDS on foot and the pill in a vehicle use the same spot. Dragging, the arrow keys, RESET and the saved spot all keep it there, and the whole pill stays on screen. The pill is placed only when something changes (shown, a new spot, a new screen area); nothing is measured every frame. Saved `VehicleExitX` / `VehicleExitY` values are kept and now count from that default spot.
- **Hazard Status:** when the hazard (or the suit-protection restore) leaves the game's effect list, the card turns green for about 4 seconds and then hides, instead of going from red straight to hidden. A hazard that comes back turns it red at once. No extra sound.
- **Locked containers:** long prompt labels such as "STEAL FROM [MASTER]" are no longer cut off at the edge of the label, on the full and compact cards, for every locked container (owned or not). The font size is unchanged; the card grows to fit.
- **Ship HUD mode:** the HORIZON DIGITAL / HORIZON ANALOG watch now hides in ship HUD mode (and any HUD mode where the game hides its own bottom-left watch) and comes back when you leave it. It follows the game's existing HUD mode signal; nothing new runs per frame.
- Name hover pill: a long name (for example a creature name next to a [R] TRANSFER key) was cut with "...". It now wraps to a second line at the same font size and the pill grows by one line, only when it wraps. Past two lines the second line ends in "...". The layout is still computed only when the hover content changes.
- Name hover pill: a very long name could still be cut at the end of the second line. It now gets up to three lines at the same font size; the pill grows only by the lines the name needs, and only past three lines does the last one end in "...".

### Changed
- **HORIZON DIGITAL / HORIZON ANALOG watch (performance):** the watch face no longer re-writes its size and visibility every frame; it writes them only when they change (F11 size, style switch). The clock already redrew only on a minute change. The look is unchanged. *(Frame time not measured in game.)*
- **Scanner (performance):** marker names and bioscan types are translated once per scanner open instead of creating a text field for every discovered marker every frame; the compass check runs once per frame (it ran twice on full-redraw frames); the compass marker list is rebuilt only when new compass data arrives (it was rebuilt every frame). What the scanner shows is unchanged. *(Frame time not measured in game.)*
- **Performance pass 2 (since 0.43.2.0):**
  - **Scanner:** the hand scanner no longer re-reads the settings every 2 seconds while it is open; settings apply the next time it opens (F11 opens from the main HUD only). In a FrameView test the scanner frame rate matched the vanilla game and the periodic scanner lag spikes were gone.
  - **HUD hide list:** one listed vanilla HUD piece is never placed by the game, which forced a full HUD walk every 90 frames for the whole session. That retry now stops after 6 tries; a real change still walks at once.
  - **Compass card:** ticks and labels redraw only when the heading moves enough (0.25 degrees, at most half a pixel); markers and quest rows redraw only on a real change. *(Frame time not measured in game.)*
  - **Menu checks (SFSE plugin):** the plugin keeps the set of open menus from the game's menu open / close events instead of asking the game about dozens of menus about twice every frame. *(Frame time not measured in game.)*
  - **Vanilla and Vanilla + Horizon watch:** the watch pieces are shown again only on a change (style switch, layout, or a piece found out of state), not every frame. *(Frame time not measured in game.)*
  - **Hover / interact prompt:** the card re-reads the game's prompt and hides the vanilla prompt pieces only when the prompt changes (plus a short follow-up), and keeps the converted visible area. *(Frame time not measured in game.)*
  - **Comms:** F11 settings reach Comms right after a save; the 5 second settings re-read timer runs only with an older plugin that does not announce saves.
  - **Quick menu:** the Horizon look is updated only on an edge (open, data, selection, assign, device or binding change); nothing runs per frame.
- **Equipment rule, crosshair off:** F11 > RULES > EQUIPMENT has a note under the rule, 'Crosshair off? Set this to ALWAYS or COMBAT ONLY.' With the game's crosshair turned off, WEAPON DRAWN ONLY cannot see a drawn weapon, so the card stays hidden.
- **Scanner highlight area:** the F11 > SCANNER > HIGHLIGHT AREA note now says what it changes (how much of the screen the scanner picks up and outlines) and what each position does. Behavior and the DLL are unchanged.
- Scanner highlight area: FULL SCREEN is wider (cone 0.45, was 0.59 / 2.6; the outline radius 4.0 and outline fade 1.0 are an inference, not measured in game) so it should also cover wide screens and a high FOV, and a new MAX position (0.2 / 10 / 10, the values the published whole-screen scanner mods use) was added. The DLL now also sets the outline fade (fResourceDecalRenderRadiusFalloffPct) for these two positions; VANILLA writes back all three of the game's own values, read once before the first change. Needs an SFSE plugin built from this source (file version 0.43.3.0); an older 0.43.3.1 test plugin does not know MAX. *(Not tested in game yet.)*
- F11 > CARDS is grouped into one section per card (GENERAL, VITALS, JETPACK, EQUIPMENT, COMPASS, QUEST TRACKER, PLANET, HAZARD STATUS, CHARACTER, WATCH, AFFLICTIONS, ENEMY HEALTH, STEALTH, VEHICLE, HOVER + CONTAINER, NOTIFICATIONS, and SCOPE when installed). Each card's SIZE and extras are indented under its main switch. COMPACT STRIPS: SIZE moved to GENERAL and XP TOAST: SIZE to NOTIFICATIONS next to MISSION TOAST. Same rows, labels, INI keys and defaults; saved settings and presets are unchanged.
- F11 > CARDS: the yellow help text under the rows moved into each row's (i) popup (first, then the longer info), so the list is just rows. Rows, keys, defaults and keyboard / gamepad navigation are unchanged. A disabled row (for example MISSION TOAST SIZE without Comms) still shows why under it.

### Added
- **Scanner:** F11 > SCANNER > BIOSCAN > HIDE WHEN FULLY SCANNED ([Scanner] ScanHideBioscanDone, off by default). On: no Bioscan card once every fauna, flora, resource and trait of the planet is found (after the scan-complete flash). Checked when the card is drawn; nothing new per frame.
- **Scanner outline thickness:** F11 > SCANNER > OUTLINE THICKNESS ([Scanner] ScanOutlineThickness): VANILLA (default, nothing is changed, your own ini tweaks stay), THICK (1.5x) or THICKER (2x) for the outlines around highlighted minerals, flora, fauna and items. Set by the SFSE plugin (the ten game [Monocle] outline settings), so it needs a new plugin build; applied at load and after each F11 save, nothing per frame. *(Not tested in game yet.)*
- Vehicle exit pill: ARRANGE CARDS can move it (VEHICLE EXIT PILL entry: drag, arrows, RESET, CANCEL). The spot is saved as [Cards Extra] VehicleExitX / VehicleExitY (offset from the default bottom-right spot in HUD units, X + = right, Y + = up; 0 / 0 = the default spot) in settings and presets. The editor on foot and the pill in a vehicle use the same spot (see Fixed above).

### Removed
- **Active Buffs card:** the card from the earlier test builds (labeled 0.43.3.1 and 0.43.3.2) is removed: its F11 > CARDS section, its F11 > RULES row, its ARRANGE CARDS entry and the card on the HUD. The HUD no longer subscribes to the Status menu data for it, and nothing of it runs per frame. The Afflictions card (injuries, illnesses, hazards and its green Buff chips) and the Hazard Status card are unchanged. Settings left over from a test build (`[ActiveBuffs]`, `BuffsScale` / `BuffsCompact` under `[Cards]`, `BuffsX` / `BuffsY` under `[Layout]`, `BuffsRule`) are ignored: no error and no extra backup. The next F11 save drops the leftover keys under `[Cards]` and `[Layout]`; a leftover `[ActiveBuffs]` section is kept as it is and is not used. Applying a preset writes none of them.

## [0.43.3.1-alpha] - test label (ships as part of 0.43.3.0)

This work ships as part of 0.43.3.0-alpha (the earlier test label). The settings schema in this entry was still 0.42.0, so an existing `HorizonUI.user.ini` carries over; the new settings start at their defaults, and with them the quest tracker keeps today's width and the scanner keeps the game's own highlight area.

### Added
- **Hazard Status card:** the hazard chip under the planet card is now its own card. Move it in ARRANGE CARDS (HAZARD STATUS), and turn it on or off, size it and pick its compact form in F11 > CARDS > HAZARD STATUS CARD. It follows the card style (font, text tone, accent, card color, opacity, shadow, header case). Red while a hazard hurts you, green while suit protection restores. Default spot: under the planet card. New keys: `HazardScale` and `HazardCompact` under `[Cards]`, `HazardX` and `HazardY` under `[Layout]`. `HazardStatus` stays under `[Effects]`.
- **Quest tracker text wrap:** long quest names and objectives wrap onto new lines at the same font size instead of ending in "...". Only text still too long at the max height ends in "..." on its last line. F11 > CARDS > QUEST TRACKER: WIDTH (`QuestsWidth`, 380 - 660, default 380), MAX HEIGHT (`QuestsMaxHeight`, 100 - 300, default 160) and TEXT WRAP (`QuestsWrap`, default on). The compact form shows the quest name with the objective wrapping under it. `QuestsWrap=0` keeps the one-line card.
- **Scanner highlight area:** F11 > SCANNER > HIGHLIGHT AREA picks the hand scanner's highlight cone: HORIZON DOT (smaller than the game), VANILLA (default, the game's own values, nothing is changed) or FULL SCREEN. New key `ScanHighlightArea` under `[Scanner]` (0, 1 default, 2). It needs the 0.43.3.1 SFSE plugin (with the 0.43.3.0 plugin the row is saved but does nothing) and applies the next time you open the scanner. *(Not tested in game yet.)*

### Changed
- **SFSE plugin** file and product version are 0.43.3.1 (0.43.3.0 since the version alignment above).
- **Prompt keycaps on a controller** show the button you bound (for example Y when Activate and Jump are swapped), with 3 or 4 options too. Stick-click keycaps show as LS / RS; the PlayStation touchpad shows the default letter.
- **Equipment card:** a long weapon name wraps onto a second line at the same font size, and the card grows to fit. Before, the full name showed only for a few seconds after a weapon swap. The compact form stays one line.

### Fixed
- **Afflictions card:** buffs (effects ending in `_Positive`, such as Fed and Hydrated) are their own green Buff chip with a plus glyph instead of a red Affliction; they sort after afflictions and hazards, do not count as afflicted (AfflictionsRule 6) and are left out of the classic card text (personal effects only; the environment hazard text is unchanged). Chips and alerts match the exact effect, suffix included, so a buff and its debuff no longer merge. An alert stays while its own effect is listed and drops on the first effect update without it (a needs mod's Hungry alert no longer stays forever after eating); an alert whose effect was never listed keeps the 90 s expiry. Chips that tie sort by key, so their order no longer swaps between updates. *(Not tested in game yet.)*
- **Hazard Status** now turns green while suit protection restores. Before, it went from red straight to hidden. While a hazard is still listed, it is green while the soak goes back down and red while it builds; it never flickers on a single update. The soak-direction green is not tested in game yet.
- **Locked containers:** the prompt label keeps the text after a line break, so the lock level shows on the full and compact container cards. *(Not tested in game yet.)*
- **Loot card after a kill:** looting a killed enemy no longer shows its red health bar across the top of the container card until a save reload.

## [0.43.2.0-alpha] - 2026-11-11

Released as v0.43.2.0-alpha. The settings schema stays 0.42.0, so an existing `HorizonUI.user.ini` carries over. `HideWatchWhileScanning` stays at its default until you change it.

### Added
- **Hide watch while scanning** in F11 > SCANNER. `HideWatchWhileScanning` under `[Scanner]`: 0 shown (default), 1 the watch hides while the hand scanner is open, in every WatchStyle that shows one, and comes back when the scanner closes. With ENEMY HEALTH BAR, STEALTH METER or EDGE PULSE on, the whole bottom-left watch corner hides, planet and bio alerts and the game's enemy ring too. With all three off, only the watch pieces and the environment and bio alert text hide; the alert icons and the enemy ring still show. It needs the Scanner module.

### Changed
- **SFSE plugin** file and product version are 0.43.2.0.
- **Hover cards (source, unproven in-game):** an unchanged activation or item payload no longer forces a full card rebuild. Fingerprints are length-prefixed and include every field the card draws (list stolen/contraband, press/hold flags, compare gate, weight precision, resolved font). Foe HP/ghost and hold meters update on retained sprites. `hzTW` reuses a field's last width while text, size, tracking, and resolved face stay the same. Fade, fonts, colors, and live F11 apply are unchanged. Frametime is **NOTRUN**. Source rebuild cost is not a verified hitch cause.
- **HUD performance diagnostics** are off by default (`[Debug] PerfDiag=0`). `PerfMode` A–G, `PerfDump` 0→1 (one log line after intro-resolved + `PerfSettleMs` + `PerfDumpWait` seconds), and `PerfScan` isolate native vs GFx vs scanner. Native `movieAdvance` is `ASMovieRootBase::AdvanceFrame(bool)` root-maintenance only, split `rootT`/`rootF`; it is not whole-HUD or ENTER_FRAME. Perf helpers use `getTimer` (still 1 ms); splash/alerts keep `hz41Now` (Date). No per-frame log, no new thread. Mode A can leave the vanilla rollover visible; Mode B still draws the scanner. A dump Invoke can hitch and is not FPS proof.
- **Vanilla and Vanilla + Horizon watch** show the game's bio alert, enemy detection ring, and scan-time planet name again, the same as the game's own watch.
- **Watch Off:** when Horizon cards replace the whole lower-left corner (the AFFLICTIONS card, the planet card or pill, and an enemy cue), the game's lower-left group is made fully transparent instead of hidden, so the game's warning sounds still play. In that setup the game's landing alert and positive environment alert do not show; there is no Horizon version of them yet.
- **Moved vanilla watch (Arrange, Vanilla and Vanilla + Horizon):** the planet name, the environment alert text, and the bio alert text follow the watch and keep their fades. The INFO ticks, the planet-info ring, disc, band and bar, and the location name play their animations on the moved watch instead of at the lower-left home. The environment alert lines and the planet-info bar settle where the watch is and no longer drift to the right.
- **Moved vanilla watch:** the hazard icon rows, the alert icons, and the bio flash hide while the watch is away from its home spot. They come back when the watch returns home or you switch to another watch style.
- **Moved Horizon Digital and Analog:** the planet name shown on landing follows the face instead of playing at the lower-left home.
- **Comms:** identical HUD messages that arrive while one is still up show as one card with an xN count, instead of a stack of the same card.

### Fixed
- **Watch ghost:** landing or scanning with a moved watch no longer leaves a second planet name, ring, disc, or band at the lower-left home spot, and the planet-info art no longer drifts further each time the game swaps it.
- **Watch Off, Horizon Digital, and Horizon Analog:** the game's globe, off-planet, autopilot, and location name pieces no longer come back after a location update. With Hide watch while scanning on, the globe stays hidden for the whole scan in the vanilla styles too.
- **Horizon Digital and Analog:** after a scan with a moved face, the nearby, mission, and enemy markers stay on the face instead of jumping by a second offset.
- **Settings:** a `[Debug]` key you add yourself, such as `WatchLog`, is no longer dropped by an F11 save or a preset apply.

## [0.43.1.0-alpha] - 2026-11-07

Released as v0.43.1.0-alpha.

The settings schema stays 0.42.0, so an existing `HorizonUI.user.ini` carries over. `WatchStyle` and `CrosshairRule` stay at their defaults until you change them.

### Added
- **Watch** in F11 > CARDS. Helper caption is `Original Vanilla Watch or Horizon Watch`. `WatchStyle` under `[Cards Extra]`: 0 off (default), 1 the game's watch, 2 the game's watch tinted with your card color and accent, 3 Horizon digital, 4 Horizon analog. Off matches the previous HUD. Every watch face is an Arrange card. Styles 1 and 2 move the game's watch clips only, and leave the rest of the lower-left group where it is. `WatchX` and `WatchY` save the spot (`-1` is the lower-left home). `WatchScale` is the size (`-1` is HudScale). While the Horizon watch is still at the home, a showing card in that corner lifts it 8 px. A saved spot stays put. `hudmenu` and `hudmenu_lrg` share the watch, so both use the same spot. F11 save writes those watch keys in the full merged text; the DLL keeps only diffs. Absent `WatchScale` is HudScale. Preset files drop Hotkeys and ScreenHeight. Moragar's Choice leaves the watch off at the default spot.
- **Crosshair visibility** in F11 > RULES. `CrosshairRule` under `[Rules]`: 0 always (default), 1 only with a weapon drawn, 2 off. This hides the aiming dot or reticle only. The center interact ring and its glyph stay. A restore puts back only a hide this rule made, and it leaves an iron-sights hide alone. `CrosshairStyle` is unchanged.

### Changed
- **SFSE plugin** file and product version are 0.43.1.0.
- **Watch styles 1 and 2** show the game's watch again, as one assembly. Arrange moves that whole watch together, including the top bar, the ring, the face, the heading chevron, and the in-face markers. The character card, alerts, detection, and autopilot stay put. Style 2 still tints that watch and does not add a second planet name.
- **Horizon Digital and Analog** match the round faces: O2 runs clockwise from 7 o'clock, CO2 counter-clockwise from 5 o'clock, and empty segments are gray. Analog no longer draws the 6 o'clock day sub-dial or the PM/DAY readout. Digital has no day dial, and its times sit in the center of the face (local at 16 px, PC at 13 px). Both faces draw the same top-arc compass, with heading ticks and N / NE / E letters. The analog planet name sits below those letters. The local and PC labels sit above their times. Analog hands are white, with a gold hub. The live nearby, mission, and enemy markers stay on these faces. The vanilla bezel and heading outline stay hidden. ClockFormat (12H / 24H) applies to LOCAL, GAME, and PC on the planet card, the F11 STYLE live preview, and the digital watch. GAME 24H still appends UT.
- **Crosshair Off, and Weapon drawn while holstered,** keep the aiming dot hidden when the game shows it again on a target, an NPC, or while you walk. The interact ring and glyph stay while you are looking at something you can use. After you look away, the leftover center circle hides too.
- The watch no longer shows a line that names its place on the screen.

### Fixed
- **Quest tracker:** steps come only from the selected quest's open objectives. Compass markers supply a distance for those steps and do not add another quest's marker. A step update that arrives before the title, or a title that arrives before the steps, still fills that quest's card. A later name-only update still applies. The title and the steps refresh together when the selected quest changes. Sub-lines are 13 px.
- **Afflictions and the detection ring** no longer follow the watch style. The bio popup hides while the afflictions card is on. The red ring hides while the stealth pill, the enemy bar, or the edge pulse is on.
- **Watch PC time** keeps the last good reading when the clock throws, or the planet card's real time when this face has none yet. A failed read does not build a new clock every frame.
- **Watch Off** hides the leftover inner radar, nearby markers, heading outline, unnamed cap art, and the filled gray annulus. The character card stays. r12 Off saved-on-load and Vanilla then Off still show the native 221px stroke ring; heading-outline hide is not that visual fix. Actual r12 dumps (token `r12-pointer-mark-20261107`, SFSE SHA `c323f1d36e65cf92874c12eef5fed3601f29506529c075cf17cb930e8af9a6f6`) have Pointer vis=false on Off/Digital/Analog (`hidN=12`) while the empty ring remains. r13 owns that leftover as the unnamed filled annulus (`#B7B7B7` DefineShape3 1236 on normal PHC, same pixels as lrg 1114/1115). Do not copy normal symbol or depth ids onto large. r14 keeps that captured object across WatchScale 0.8 (live 88.4) and 1.2, and style 2 tints unnamed cap and annulus RGB while preserving both CT alpha fields. Actual r13 runtime (SFSE SHA `91c6c8fde4092069cef16a64506c607a3af9b24e124e980877a0968899d3d12f`, token `r14-annulus-obj-20261107` ×89) hides that annulus on Off `hidN=13`. Dump vis is not a screenshot. Do not map first vs second WatchShow Vanilla onto 18514/19545 (same full-chrome header). Early 17280 and HUD2 53968 are the outer-ring-like vis (named chrome false, annulus true, hidN=0); 55918 is not Off-hide proof. r15 (`r15-vanilla-restore-20261108`) restores named chrome on Vanilla even when the hid list is empty, including after HUD recreate, and does not write alpha.
- **Vanilla watch** is a passthrough of the game's watch, including the thick top cap / outer bar. Arrange moves BottomLeftGroup watch siblings together and does not double-write nested `O2Anim_mc`. Saved Arrange waits until native FadeIn has advanced outline / O2 / cap alpha, or 16 HUD `hzFrameN` ticks (fail-open if BottomLeftGroup is not playing), and skips identical writes. r10 correlated written chrome staying at `ctA=0` with those writes at medium causal confidence; that is not causal proof that transform writes freeze native FadeIn. Capture does not reset that tick count unless `numChildren` changes. Style 2 still assigns RGB `colorTransform` during wait and copies through both alpha fields. Screenshot exclusive compositing of the filled annulus vs WatchOutline stroke remains unresolved. Off and custom hide the watch assembly, including that annulus, with `visible=false` only, so native FadeIn can finish. Styles 1 and 2 undo that visible-hide without writing a stored alpha. Day cycle, off-planet, autopilot, and location name restore from the last LocalEnvironmentData formulas, including boarding, landing, cruise, and language during Off. Temperature, oxygen, and gravity undo Off vis only and keep native FadeInPlanetInfo alpha; vis-true does not display them at alpha 0. Independently hidden health, ammo, and boost are not on the watch hid list and stay hidden through Vanilla, Off, custom, F11, and exitFrame place. Style 2 tints the same face pieces by RGB only, leaves native alpha (including the thin bar at 0), and does not tint those info clips. Horizon does not draw watch text onto that face. Unnamed watch chrome is restored and moved with the named clips.
- **Horizon Digital and Analog** keep live nearby, mission, and enemy markers on the Horizon face. The heading outline (`WatchPointerOutline_mc`) is chrome, not a keep-mark, so custom no longer force-shows or marker-follows it. Hide-cache names rebuild when WatchStyle changes, so Off after Digital still owns that heading outline. Custom hide of native chrome does not wait on Arrange capture. If Vanilla Arrange already wrote, custom restores native sibling locals first, then marker widgets follow the face from the native outline center at scale 1; cap, O2, and outline locals are not fit-scaled. Digital then Vanilla is that same vis undo: inner chrome returns at native FadeIn alpha, INFO is not force-shown. The native depth-1 cap (characterId 926 at (0, -0.25) beside the outline) is hide/restore/Arrange chrome. The filled annulus between `EnvConditionBase_mc` and `EnemyDetectionAnim_mc` is too: unnamed, outline-centered at 110.5, not cap pose, not collapsed INFO ticks. INFO ticks characterId 1271 stay unowned. Off still hides those marker widgets with the rest of the watch. r12 Off leftover-ring pixels remain after the heading-outline hide; native empty-ring stroke is `WatchOutline_mc` sprite 928 / shape 927 hollow `#676767` 3 px. Extracted DefineShape3 1236 is a filled gray annulus `#B7B7B7` alpha 76/255 with a white highlight wedge, bounds ±109 px, no stroke. Large PHC uses the same pixels as shape 1114 / sprite 1115 at depth 272; do not copy normal 1237/278 onto lrg (lrg 1237 is a red arc; lrg depth 278 is `O2CO2_mc`). PlaceObject `alphaMultTerm` 0 vs dump a=1 is the FadeIn CXFORM curve on that depth, same as the pointer; FadeOk still waits on outline/O2/cap only. Runtime `instance550` === normal depth 278 remains unresolved. This does not force native alpha, does not hide by instance name, and does not claim Digital/Analog or the analog sun card from r12.
- **Outpost beacon hold:** an enabled Hold key stays in its normal color. The vanilla hold path stays at full alpha so the game receives the hold. Prompt art is still hidden, so a second vanilla bar does not sit on the Horizon card. A filling meter draws on the Horizon keycap. A hold the game marks disabled stays gray.

## [0.43.0.33-alpha] - 2026-11-04

Released as v0.43.0.33-alpha.

### Changed
- **Moragar's Choice** is the author's current in-game layout. The file is `preset/HorizonUI.moragars-choice.ini` (the installer still adds it as `moragars_choice.ini`). `[Comms] HzRev` stays `0`, the default save counter.
- **SFSE plugin** rebuilt for 0.43.0.33 (`HorizonUI.dll`, file and product version 0.43.0.33).

## [0.43.0.32-alpha] - 2026-11-03

Released as v0.43.0.32-alpha.

### Fixed
- **Compact name pill:** every verb shows in full (Use, Recycle, Talk, Trade, Steal, Search, Open, and the rest). A long name is the part that shortens, and the pill grows as needed so verbs are never cut. The name stays in the accent color, and in red on a steal prompt.
- **SCANNER and COMMS:** the module status box starts collapsed every time F11 opens. The chevron still expands it for that visit.

### Added
- **WELCOME INTRO** in F11 > EFFECTS turns the save-load intro on or off. It reads and writes the existing `[UI] StartupIntro` setting (`1` on, `0` off). It saves with the other rows, and it is included in presets and Restore Defaults. The ini key still works. Off still logs that the intro was skipped.

### Changed
- **SFSE plugin** rebuilt for 0.43.0.32 (`HorizonUI.dll`, file and product version 0.43.0.32).

## [0.43.0.31-alpha] - 2026-11-03

Released as v0.43.0.31-alpha.

Alpha pre-release. This entry covers everything since 0.42.0.13-alpha. The settings schema stays 0.42.0, so your `HorizonUI.user.ini` carries over.

### Added
- **Message Log (optional):** a searchable history of the messages Horizon shows on your HUD. Open it from F11 > CONTROLS > MESSAGE LOG > OPEN. It has a log with a time, message and place for each entry, a chip with a count for each message type, a find box (press `/` to jump to it), an ALL TIME switch (off = this play session only), pins (up to 50), CLEAR SESSION with a confirmation, and a SETTINGS page with RECORD MESSAGES, SAVE TO DISK, FOLDER, HISTORY (100 to 1000, 500 by default), a switch for each message type and OLD CHARACTERS.
  - History is saved per character (one file per character, not per save) under `Documents\My Games\Starfield\SFSE\HorizonUI\MessageLog\`. Messages from a later point of an earlier save are kept and shown dimmed as "from a later point".
  - Message types you turn off are never recorded, and they still show on screen.
  - The Message Log starts empty and records messages from the moment it's enabled. Messages from before you installed Horizon UI can't be recovered.
  - Recording is controlled by `Record` under `[MessageLog]` in the ini (`Record=0` stops recording). `Persist=0` keeps the log in memory only. Horizon UI never deletes log files, retries a failed save, and never replaces an existing log with an empty one.
  - Types: Medical, Crew, Reactions, Busy, Crime, Credits, Quest, Location, Game and XP. Quest, Location and XP come from Comms. "CALMED" lines aren't saved. Each message is kept up to about 256 characters.
  - New installer option on the Optional Modules page (ticked by default). Without it, the F11 row is grayed out and reads "needs Notifications".
- **Comms (subtitles and dialogue):** the F11 COMMS tab has a full-width SUBTITLES / DIALOGUE selector at the top. Comms replaces any dialogue menu mod, such as Enhanced Dialogue Interface (uninstall it first), and subtitle mods such as Enhanced Subtitles.
- **Compact vitals card:** new HEALTH AND O2 BARS setting in F11 > CARDS (FULL by default, or COMPACT). COMPACT uses the same merged boost, health and oxygen card as COMPACT MODE. That card follows your jetpack and vitals show rules, and ARRANGE CARDS can move it when either compact setting is on. New setting: `[Cards] VitalsBars`.
- **Compact name hover:** the target card can be one slim line with an icon, the name and the key. The name is drawn in your accent color, and in red when the prompt is for stealing. F11 > CARDS > NAME HOVER switches between COMPACT and FULL. New setting: `[Cards] NameHover`.
- **Welcome intro:** after a save load, Horizon plays the HORIZON UI wordmark, one star sweep of about 2 seconds, then a line with your loaded preset's name, and ends at about 6 seconds. Accent color, no panel; it never pauses the game or takes input. New setting: `[UI] StartupIntro` (`1`; `0` turns it off).
- **Card looks in F11 > STYLE:** CARD BACKGROUND % (`[Style] CardBgOpacity`, 92), CARD SHADOW % (`[Style] CardShadow`, 12) and SETTINGS WINDOW % (`[Style] SettingsOpacity`, 93).
- **GAME and ARTIFACT cards (Comms):** other notices the game shows become a generic GAME card, and a notice that contains Artifact becomes an ARTIFACT card. Notices over 200 characters show shortened with "..." on the card. They use the COMPANION REACTION CARD switch.
- New `[MessageLog]` section: `Record` (`1`), `LogTypes`, `HistorySize` (`500`), `Persist` (`1`) and `MissedBadge` (`1`, reserved; nothing is drawn for it yet).

### Changed
- **Name hover is Compact by default.** Moragar's Choice keeps Compact. The full card is still available in F11 > CARDS > NAME HOVER.
- **Boost row reflow:** when the boost row on the merged card is hidden, the card closes up around the rows that remain.
- **Card background and the F11 window** now map their percent sliders straight to opacity. At the defaults, cards on dark card colors look a little more solid than in 0.42, and cards on light card colors a little lighter.
- **F11 key handling:** one press opens F11 and the next closes it.
- **TAKE card and jetpack card:** the key letter and HOLD text stay at least 13 px, and the jetpack card keeps its gap above Vitals.
- **Moragar's Choice** preset updated for 0.43 (Compact name hover, the card looks at their defaults and the welcome intro on).
- **SFSE plugin** rebuilt for 0.43.0.31 (`HorizonUI.dll`, file and product version 0.43.0.31).

### Fixed
- F11 lets go cleanly when a full-screen menu such as the character screen covers the HUD.

### Known issues
- An arranged compact card near the bottom of the screen can shift when the boost row hides.
- The welcome intro may sit slightly left of center.
- There's no F11 switch for the welcome intro yet. Use `StartupIntro` in the ini.
- Still true from 0.42.0.13: the blue quest diamond in the world and on the HUD compass uses the game's own style; the companion reaction card recognizes only English game text and names of up to 4 words; and the Scope chip's HOLDING BREATH label is inferred from O2 going down.

### Assets
| File | SHA-256 |
| --- | --- |
| `HorizonUI-0.43.0.31-FOMOD.zip` | `154007587aab97d156e0e1922940783c220cff05d06a2c6e011e44e35c1576e3` |

## [0.42.0.13-alpha] - 2026-10-25

### Behavior changes from 0.41.0
- **F11 now opens from the main HUD only (no longer over the scanner).** This is an intended change, not a bug. F11 doesn't open while the hand scanner is open, and opening the scanner closes the settings window. Set up the Scanner in F11 > SCANNER from the main HUD; changes apply the next time you open the scanner.

### Added
- **Vitals layout:** the Vitals card can stack health above O2 (VERTICAL, the default) or put them side by side in one row (HORIZONTAL). Set it with VITALS LAYOUT in F11 > CARDS, or press **L** with the Vitals card selected in Arrange Cards. New setting: `[Cards] VitalsLayout`.
- **Vehicle exit pill:** the hold-to-exit prompt in a vehicle becomes a Horizon pill with a key cap, EXIT and a fill that sweeps while you hold. Turn it off with VEHICLE EXIT PILL in F11 > CARDS. New setting: `[Cards] VehicleExitPill`.
- **Temperature units:** the planet card and the scanner show the temperature in Celsius (default) or Fahrenheit. New setting: `[Style] TempUnit`.
- **HUD Messages box (Comms):** Horizon's message cards share one box you can move in Arrange Cards. New settings: `[Layout] HudMessagesX` and `HudMessagesY`.
- **Companion reaction card (Comms):** a companion's reaction line ("<Name> loved / liked / disliked / hated that.") becomes a Horizon card in the same spot, with the name, the reaction in its own color and an up or down arrow icon. On by default; turn it off with COMPANION REACTION CARD in F11 > COMMS (SUBTITLES page). New setting: `[Comms] ReactionCard`.
- **More message cards (Comms):** crew, companion and follower changes, affinity, busy and calmed, afflictions, crime (CRIME, ALARM, CAUGHT, PICKPOCKET, TRESPASS, WITNESS, BOUNTY, BOUNTY PAID), CREDITS and KID STUFF.
- **Persuasion meter (Comms dialogue):** your score, the highlighted reply's points, the turns left, and a PERSUADED or FAILED title. Turn it off with PERSUASION METER in F11 > COMMS. New setting: `[Comms] DlgPersuasionMeter`.
- **Scope module (optional, new):** the scope's hold-breath prompt becomes a Horizon chip with a target icon, the label and an O2 meter that turns yellow below 35% O2 and red below 15%. Move and resize it in Arrange Cards; turn it on or off, size it and reset it at the bottom of F11 > CARDS (shown when Scope is installed). The game's prompt is only hidden, never removed. Scope is ticked by default; if you use another scope mod, untick it. New `[Scope]` section: `ScopeHoldBreathChip`, `ScopeChipX`, `ScopeChipY`, `ScopeChipScale`.

### Changed
- **F11 stays closed in more menus,** including dialogue, the mission board, pickpocketing, sleeping or waiting, books, data slates, message boxes, favorites, weapon groups, takeoff, ship refueling, the outpost quick menus, videos and the credits, and while you aim down a scope or inspect an item.
- **Stealth pill:** the game's own stealth meter stays hidden while the Horizon pill is showing.
- **Planet card:** the time labels read LOCAL/GAME and PC/REAL.
- **Scanner:** text stays at least 13 px, and YOUR SHIP is recognized only by the game's own marker for your ship.
- **Presets:** each preset shows once in the list, and saved names drop the characters that could break the settings file.
- **Arrange Cards bar:** larger hint line and buttons; the hint line lists the **L** key.
- **F11 header** shows the exact build.
- **Moragar's Choice** updated for 0.42.0.

### Fixed
- Going from Arrange Cards to the scanner no longer leaves cards on screen.
- The game's planet name no longer shows again after you open and close the scanner quickly, or after you land.
- The TAKE card shows weapon or armor rows only for weapons and armor.
- Repeated crime lines no longer show a doubled card.
- The compact bioscan strip no longer cuts its counts short at large text sizes.

### Removed
- F11 over the scanner (see Behavior changes).

### Known issues
- The blue quest diamond in the world and on the HUD compass still uses the game's own style.
- The companion reaction card only recognizes English game text and names of up to 4 words.
- The Scope chip's HOLDING BREATH label is inferred from O2 going down.

## [0.41.0-alpha] - 2026-10-19 - Arrange Scanner

### Added
- **Arrange Scanner** (F11 > SCANNER > LAYOUT): drag the scanner panels, the person card and your kept vitals into place on a mock scanner. Arrow keys nudge, **C** toggles compact, **L** switches the vitals layout, **R** resets, ENTER saves, ESC cancels. Presets carry the layout.
- **Keep vitals while scanning, one by one:** KEEP HEALTH, KEEP O2 and KEEP BOOST keep health, O2 and boost on screen while the scanner hides the HUD, plus COMPACT VITALS and VITALS LAYOUT (stacked or in a row). They sit at the bottom center by default.
- **Signals:** a green row for your companion, a violet **Companion ship** row, and YOUR VEHICLE / VEHICLE rows. Ownership is shown by label and icon as well as color.
- **Fauna tags** show when a creature is dead or diseased.
- **People** get a name-only world tag next to the bounty / social skill strip.
- **F11 over the scanner:** the settings window opens while you scan (replaced in 0.42.0).
- **Moragar's Choice** on its own as a release file (`HorizonUI.moragars-choice-0.41.0.ini`).

### Changed
- **EXPOSURE instead of SOAK** on the scanner's hazard rows, the Afflictions card and F11 (AMBER AT EXPOSURE %, RED AT EXPOSURE %). Your values are unchanged.
- **Quest diamond** is gold in the Signals list and on the scanner's compass.
- **SHOW RESOURCES** makes the Resources card pulse briefly.
- **YOUR SHIP ROW** now covers your vehicle too, and POI MARKERS off also hides the HUD's floating quest markers while you scan.
- The bottom-left planet alert and the game's location banner stay hidden while the scanner is open.
- **F11 stays closed** in full-screen game menus like the inventory, starmap, photo mode and the ship and outpost builders.
- Map-marker world tags use the game's own marker details or type; undiscovered markers show their Signals type plus UNDISCOVERED.
- All scanner panel sizes allow 0.60 to 1.60.
- The compact bioscan strip grows with the text size, so its counts fit at large text sizes.
- Markers within 24 px of the screen edge are hidden.
- **Moragar's Choice** now also turns on POI MARKERS (`ScanWorldMarkers=1`).
- **SFSE plugin** rebuilt for 0.41.0 (FileVersion 0.41.0.0).

### Fixed
- The planet name no longer shows behind the scanner while you switch scanner tools.
- Name tags clear as soon as you aim away, and ships and markers no longer show a leftover character name.
- Kept vitals are no longer covered by the scanner's left column at the default layout.
- On-screen ship markers draw the Horizon ship icon.
- Clipped frame edges in Comms subtitles, the dialogue menu and HUD alerts.

### Removed
- The scanner debug overlay and its `ScanDebug` setting.

### Known issues
- The blue quest diamond in the world and on the HUD compass still uses the game's own style.

## [0.40.2-alpha] - 2026-10-18 - Scanner module

### Added
- **Scanner module (optional):** Horizon's own hand scanner screen, with a planet card, bioscan, signals, traits + resources, compass, a mode pill, a hints bar and world tags with point-of-interest markers.
- **Scanner extras:** a scan-complete flash, "left to find" counts, a resource rarity filter, NEAREST UNDISCOVERED in Signals and compact mode.
- **People:** a strip with your social skills and the bounty prompt for whoever you're aiming at.
- **F11 SCANNER tab:** panels, sizes, look, extras, hazard levels and reset buttons.
- **HIDE HORIZON HUD WHILE SCANNING** (on by default, with Horizon's scanner only). Combat feedback, the item card, container list and activate prompt stay visible.
- **Installer:** a Scanner checkbox on the Optional Modules page, ticked by default. New download: `HorizonUI-Scanner-0.40.2.zip`.

### Changed
- The scanner popup options moved from the COMMS tab to the SCANNER tab (they still need Comms).
- Quest popups stay hidden for the whole scan by default, and with Comms they also wait while the ship scanner is open.
- The F11 key is ignored while the scanner is open.
- With Horizon Font, the game's floating quest-marker labels use the Horizon font.
- The HUD and quest popups always come back when a scan ends, including loading screens, fast travel, death and menus.
- Presets save and restore every Scanner setting.
- **SFSE plugin** rebuilt (FileVersion 0.40.2.0).

### Fixed
- The stealth meter ring and outline-only cards no longer lose part of their border.

### Known issues
- The blue quest diamond in the world still uses the game's own style.

## [0.39.0-alpha] - 2026-10-17 - First public alpha

### Added
- **Card-based HUD:** Planet / Ship with in-game and real PC clocks, Vitals with warnings and edge pulse, Jetpack, Afflictions, Character with XP toast, Equipment with weapon icon, grenades and Starborn power, Quest tracker and Compass.
- **Crosshair & interaction:** a container window with rarity colors, a centered Horizon version of the game's prompt, item, compare and enemy hover cards, a top-of-screen enemy health bar, crosshair styles, hit markers, damage numbers and a damage direction ring.
- **Adaptive:** per-card visibility rules, so cards appear when they matter.
- **Customizable:** the F11 live settings window with more than 100 settings, Arrange Cards, colors, fonts and sizes.
- **Presets:** apply, save, delete and undo presets from F11, including Moragar's Choice.
- **Settings that survive updates:** `HorizonUI.user.ini`, with an automatic backup per update and RESTORE UPDATE BACKUP.
- **Horizon Comms (optional):** subtitles and a dialogue menu in Horizon's own cards; the choices card shows who you're talking to.
- **FOMOD installer** with Font, Settings Preset and optional Comms modules.
- **SFSE plugin** (`HorizonUI.dll`): F11 window input, mouse wheel, settings files and presets.
- **Requirements:** SFSE and Address Library for SFSE Plugins, both required.

[0.43.4.0-alpha]: https://github.com/moragar360/HorizonUI-Starfield/releases/tag/v0.43.4.0-alpha
[0.43.3.0-alpha]: https://github.com/moragar360/HorizonUI-Starfield/releases/tag/v0.43.3.0-alpha
[0.43.2.0-alpha]: https://github.com/moragar360/HorizonUI-Starfield/releases/tag/v0.43.2.0-alpha
[0.43.1.0-alpha]: https://github.com/moragar360/HorizonUI-Starfield/releases/tag/v0.43.1.0-alpha
[0.43.0.32-alpha]: https://github.com/moragar360/HorizonUI-Starfield/releases/tag/v0.43.0.32-alpha
[0.43.0.31-alpha]: https://github.com/moragar360/HorizonUI-Starfield/releases/tag/v0.43.0.31-alpha
[0.42.0.13-alpha]: https://github.com/moragar360/HorizonUI-Starfield/releases/tag/v0.42.0.13-alpha
[0.41.0-alpha]: https://github.com/moragar360/HorizonUI-Starfield/releases/tag/v0.41.0-alpha
[0.40.2-alpha]: https://github.com/moragar360/HorizonUI-Starfield/releases/tag/v0.40.2-alpha
[0.39.0-alpha]: https://github.com/moragar360/HorizonUI-Starfield/releases/tag/v0.39.0-alpha
