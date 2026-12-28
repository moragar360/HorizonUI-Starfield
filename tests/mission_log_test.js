// Mission Log Option B pins: FOMOD independence, snapshot reuse, no frame timers,
// localization keys, vanilla MissionMenu events, and the compact icon list.
// Run: node tests/mission_log_test.js
// Author: Moragar. Last modified: 2026-12-26.
"use strict";
const fs = require("fs");
const path = require("path");
const { root, expect, finish, stripComments } = require("./lib/r3");

function rd(rel) {
	return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n");
}

const as = rd("actionscript/missionlog/hzm_block.as");
const asBody = stripComments(as);
const cpp = rd("src/hz_planet_quests.cpp");
const hdr = rd("src/hz_planet_quests.h");
const main = rd("src/main.cpp");
const cfg = rd("fomod/ModuleConfig.xml");
const splice = rd("tools/splice_mission_log.js");

expect(as.indexOf("public function hzmSetL10n") >= 0, "movie accepts hzmSetL10n");
expect(as.indexOf("public function hzmPlanetQuests") >= 0, "movie accepts hzmPlanetQuests");
expect(as.indexOf("ml1") >= 0, "movie parses the ml1 Mission Log payload");
expect(as.indexOf("THIS PLANET") >= 0 && as.indexOf("THIS SYSTEM") >= 0 && as.indexOf("OFF PLANET") >= 0, "location pills include THIS PLANET, THIS SYSTEM, and OFF PLANET");
expect(as.indexOf("if(!this.hzmPqReady)") >= 0, "location pills stay hidden until a snapshot arrives");
expect(asBody.indexOf("ENTER_FRAME") < 0 && asBody.indexOf("setInterval") < 0 && asBody.indexOf("setTimeout") < 0, "Mission Log block has no ENTER_FRAME, setInterval, or setTimeout");
expect(as.indexOf("MissionMenu_ToggleTrackingQuest") >= 0, "Track uses the vanilla MissionMenu_ToggleTrackingQuest event");
expect(as.indexOf("MissionMenu_ShowItemLocation") >= 0, "Show on Map uses MissionMenu_ShowItemLocation");
expect(as.indexOf("MissionMenu_PlotToLocation") >= 0, "Set Course uses MissionMenu_PlotToLocation");
expect(as.indexOf("MissionMenu_ToggleQTDisplay") >= 0, "Show All Targets uses MissionMenu_ToggleQTDisplay");
expect(as.indexOf("MissionMenu_RejectQuest") >= 0, "Reject uses MissionMenu_RejectQuest");
expect(as.indexOf("HZM_BUILD:String = \"0.45.0\"") >= 0, "movie build stamp is 0.45.0");
expect(as.indexOf("#l10n1") >= 0, "hzmSetL10n requires the Horizon #l10n1 payload");
expect(as.indexOf("hzmRowsVis:int = 15") >= 0, "the compact list keeps a 15-row visible window");
expect(as.indexOf("questsDrawn < this.hzmRowsVis") < 0 && as.indexOf("hzmDrawBar") >= 0 && as.indexOf("hzmClampScroll") >= 0, "the list scrolls every matching row and draws a scrollbar");
expect(as.indexOf("0x142D33") >= 0 && as.indexOf("0xD8DEE2") < 0 && as.indexOf("sel ? this.hzmSelBg") < 0, "the selected row uses the Ship Builder dark accent fill, not the light row");
expect(as.indexOf("0x2A3A44") >= 0 && as.indexOf("0x1A242C") >= 0 && as.indexOf("0x181E24") >= 0 && as.indexOf("0x192027") >= 0, "panels, group headers, and alternating rows use Ship Builder dark neutral surfaces");
expect(as.indexOf("0x3A4652") >= 0 && as.indexOf("thumb:Sprite = this.hzmBox(track, 1, thumbY, 10, thumbH, this.hzmAccent") < 0, "the scrollbar thumb stays a restrained neutral, not a solid accent bar");
expect(as.indexOf("hzmGroupFaction") >= 0 && as.indexOf("sortFaction") >= 0 && as.indexOf("unknownFaction") >= 0, "Group by Faction uses native faction ids and an unknown bucket");
expect(as.indexOf("destPlace") >= 0 && as.indexOf("destSystem") >= 0, "the detail header reads the objective destination fields");
expect(as.indexOf("do not redraw. A redraw here destroys") >= 0 && as.indexOf("hzmSearchOff(false)") >= 0, "a search click releases typing on mouse down and does not redraw before CLICK");
expect(as.indexOf("hzmActivatePress") >= 0 && as.indexOf("hzmPressSearch") >= 0 && as.indexOf("Keyboard Enter never arrives here") >= 0 && as.indexOf("this.hzmSearchRedraw = true;") >= 0, "a search match activates on mouse up, and Accept does not redraw away the pressed row");
expect(as.indexOf("hzmKeycap") >= 0 && as.indexOf("0.07") >= 0 && as.indexOf("hzmPlusMinus") >= 0, "detail actions use Ship Builder keycaps, and cards use the Ship Builder shadow alpha");
expect(as.indexOf("function hzmRing") >= 0 && as.indexOf("drawRoundRect(x + 1, y + 1, w - 2, 18, 8, 8)") < 0, "Mission Log keycaps use a closed filled ring");
expect(as.indexOf("Reading defaultTextFormat.color back") >= 0 && as.indexOf("planetLab") >= 0, "the location column rebuilds the embedded face with an explicit color");
expect(as.indexOf("hzmHideBtn") >= 0 && as.indexOf("hzmBox(head, 1560, 40, 286, 32") < 0, "Hide Completed stays a compact toolbar toggle");
expect(as.indexOf("hzmFootCard") >= 0 && as.indexOf("hzmTakeQtState") >= 0 && as.indexOf("ShowOnlyActiveQTs") >= 0 && as.indexOf("showOnlyActiveTargets") >= 0, "Show All Targets lives in the footer and mirrors the native map-marker flag");
expect(as.indexOf("vat.y = 110") < 0 && as.indexOf("hzmQtBtn") >= 0, "the redundant top Show All Targets toggle is gone");
expect(as.indexOf("listW - 344") >= 0 && as.indexOf("1788, 176") < 0, "Show Detail sits in the list header and no longer overlaps Collapse All");
expect(as.indexOf("function hzmLocInk") >= 0 && as.indexOf("hzmAlignRight(tf:TextField, col:uint)") >= 0, "location text keeps an explicit readable color instead of a Scaleform color readback");
expect(as.indexOf("function hzmMetaPill") >= 0, "Mission Detail metadata uses compact content-sized pills");
expect(as.indexOf("titleSize") >= 0 && as.indexOf(" | ") >= 0, "HORIZON UI and MISSION LOG share one title size, and the location header is right-aligned");
expect(as.indexOf("facName.toUpperCase() != catLab.toUpperCase()") >= 0, "Mission Detail does not repeat the category badge as a faction badge");
expect(as.indexOf(" | ") >= 0 && as.indexOf("hzmPlain") >= 0 && as.indexOf("GlobalFunc.SetText") >= 0, "the location header uses an ASCII separator and faction tokens are resolved");
expect(as.indexOf("hzmPlusMinus") >= 0 && as.indexOf("function hzmGlass") >= 0 && as.indexOf("function hzmPanel") < 0 && as.indexOf("private var hzmPanel:uint") >= 0 && as.indexOf("icon.mouseEnabled = false") >= 0, "group headers use a shared vector plus/minus slot, and major cards use Ship Builder shadow panels");
expect(as.indexOf("charAt(0) == \"q\"") < 0 && as.indexOf("hzmIsSearchControl") >= 0, "search mouse-down no longer ignores tabs by a q/h name prefix");
expect(as.indexOf("MissionsList_mc.mouseEnabled = false") >= 0 && as.indexOf("mouseChildren = false") >= 0, "hidden vanilla MissionMenu clips cannot keep mouse hits");
expect(main.indexOf("ArmMissionLogMenuOpen") >= 0 && main.indexOf("Does not touch Crew search state") >= 0, "cached Mission Log reopen re-arms snapshot and search without touching Crew");
expect(as.indexOf("28, 186, listW, 818") >= 0 && as.indexOf("1248, 186, 644, 818") >= 0 && as.indexOf("hzmDetailOpen") >= 0, "the mission list sits on the left and the detail card sits on the right with a collapse toggle");
expect(as.indexOf("hzmCountCatScoped") >= 0 && as.indexOf("hzmCountLocScoped") >= 0 && as.indexOf("sortPlanetShort") >= 0, "filter pill counts follow search and the cross filter, and Sort By uses a short label");
expect(as.indexOf("actX") >= 0 && as.indexOf("iconX = 70") < 0, "the ACTIVE pill sits after the quest name and does not shift the quest icon");
expect(as.indexOf("hzmHeadCard") >= 0 && as.indexOf("hzmSearchBox") >= 0 && as.indexOf("drawCircle") >= 0, "the header, search, and filters sit inside a Ship Builder card");
expect(as.indexOf("hzmGroupCategory") >= 0 && as.indexOf("depth:2") >= 0 && as.indexOf("0x2A3238") >= 0, "every grouping mode uses nested headers, child indent, and a hierarchy line");
expect(as.indexOf("hzmAttachListIcon") >= 0 && as.indexOf("QuestUtils.ShowFactionIcon") >= 0, "each list row draws the vanilla faction/quest icon");
expect(as.indexOf("getBounds") >= 0 && as.indexOf("icon.y = 17 - mid") >= 0, "list row icons are centered in the 34 px row");
expect(as.indexOf("$Horizon_Font") >= 0 && as.indexOf("hzmFontProbe") >= 0 && as.indexOf("enumerateFonts") < 0 && as.indexOf("Exo 2") < 0, "Mission Log resolves $Horizon_Font and never the device Exo face");
expect(as.indexOf("tf.embedFonts = true") >= 0 && as.indexOf("tf.setTextFormat(fmt)") >= 0, "Mission Log text fields embed the Scaleform face and apply the format after the text");
expect(as.indexOf("HorizonMissionLog_mc") >= 0 && as.indexOf("this.hzmHideVanilla();") >= 0, "the Horizon overlay re-hides vanilla MissionMenu clips");
expect(splice.indexOf("this.hzmHideVanilla(); this.hzmDraw();") >= 0 && splice.indexOf("ButtonBar_mc.visible = true;") >= 0, "QuestData and the vanilla button bar re-hide the vanilla clips");
expect(splice.indexOf("this.hzmTakeQtState(); this.hzmDraw();") >= 0, "MissionMenuStateData refreshes the Horizon Show All Targets state");
expect(as.indexOf("MissionInfo.GetQuestColorIcon") >= 0 && as.indexOf("FactionUtils.GetFactionName") >= 0, "the detail card uses the vanilla color icon and faction subtitle");
expect(as.indexOf("card.graphics.drawRect(4, 6, 3, 20)") >= 0 && as.indexOf("hzmT(\"active\", \"ACTIVE\")") >= 0, "the selected row keeps an inset accent rail, and the active mission keeps an ACTIVE pill");
expect(as.indexOf("hzDrawEmblem") >= 0 && as.indexOf("missionsHere") >= 0 && as.indexOf("hzmDrawSortMenu") >= 0, "Mission Log draws the shared emblem, the current-body count, and a layered sort menu");
expect(as.indexOf("hzmKeyName(\"XButton\"") >= 0 && as.indexOf("hzmKeyName(\"YButton\"") >= 0 && as.indexOf("GetButtonNameForEvent") >= 0 && as.indexOf("[R]") < 0, "Set Course and Show on Map use the current keybind names");
expect(as.indexOf("hzmSearchCapture") >= 0 && as.indexOf("hzmSearchKey") >= 0 && main.indexOf("g_missionSearch") >= 0, "Mission Log search uses the F11 key queue and releases it when search ends");
expect(as.indexOf("hzmClickSearch") >= 0 && as.indexOf("ROLL_OVER") < 0 && as.indexOf("MOUSE_OVER") < 0 && as.indexOf("hzmOnStageDown") >= 0, "search starts only on click, never hover, and a click outside releases it");
expect(as.indexOf("hzmSearchRelease") >= 0 && as.indexOf("code == \"tabnext\"") >= 0 && main.indexOf("WM_KILLFOCUS") >= 0 && main.indexOf("hzmSearchRelease") >= 0, "Esc, Tab Back, and lost focus release Mission Log search capture");
expect(main.indexOf("Must run on BSMissionMenu AdvanceFrame") >= 0 && main.indexOf("FlushMissionSearch();") >= 0, "search keys flush on the Mission Log AdvanceFrame, not only the HUD poll");
expect(main.indexOf("CacheMenuStyleFromHud") >= 0 && main.indexOf("PushCachedMenuStyle") >= 0 && main.indexOf("refuse Invoke hzMissionLogStyle") < 0, "Mission Log style is cached on the HUD and pushed without invoking HUDMenu from the covered movie");
expect(as.indexOf("hzmAttachDetailIcon(well, q)") >= 0 && as.indexOf("icon.y = 48;") < 0, "the detail icon is clamped inside the icon well beside the title");
expect(as.indexOf("hzmPlotIndex") >= 0 && as.indexOf("return -1;") >= 0, "Set Course and Show on Map pass the selected objective or -1 for the mission row");
expect(main.indexOf("hzmSetStyle") >= 0 && main.indexOf("hzMissionLogStyle") >= 0, "the DLL pushes the live HUD font and colors into the Mission Log");
expect(as.indexOf("hzmCountCat(0)") >= 0 && as.indexOf("hzmCountCat(7)") >= 0 && as.indexOf("catUnclassified") >= 0, "the Mission Log active total matches ALL and unclassified types stay out of Activities");
expect(as.indexOf("strFactionIconName") >= 0, "quest rows keep the vanilla Creations faction icon name");

expect(hdr.indexOf("MissionLogPayload") >= 0 && hdr.indexOf("MissionLogRev") >= 0, "Planet Quests header exposes Mission Log payload and revision");
expect(cpp.indexOf("EncodeMissionLog") >= 0 && cpp.indexOf("mlQuests") >= 0, "Mission Log rows are kept from the existing Planet Quests walk");
expect(cpp.indexOf("out += \"v1|\"") >= 0, "HUD Planet Quests snapshot still starts with v1");
expect(cpp.indexOf("ml1|") >= 0, "Mission Log payload starts with ml1");
expect(cpp.indexOf("q.destPlace") >= 0 && cpp.indexOf("NoteDest") >= 0, "Mission Log rows carry the objective destination, not the player system");
expect(cpp.indexOf("a_snap.mlQuests.push_back(row)") >= 0, "every displayed quest is copied into the Mission Log index");
expect(cpp.indexOf("if (kept < kMaxQuests)") >= 0, "HUD card cap does not stop the Mission Log walk");
expect((cpp.match(/GetForms/g) || []).length >= 1, "Planet Quests still walks forms once");

expect(main.indexOf("kL10nPendMission") >= 0, "BSMissionMenu l10n stamp is armed");
expect(main.indexOf("hzmSetL10n") >= 0, "DLL invokes hzmSetL10n");
expect(main.indexOf("hzmPlanetQuests") >= 0, "DLL invokes hzmPlanetQuests");
expect(main.indexOf("PushMissionLogOnAdvance") >= 0, "Mission Log snapshot is pushed on the movie AdvanceFrame");
expect(main.indexOf("hzpq::TakePush()") >= 0, "HUD still owns the Planet Quests walk");
expect(main.indexOf("MenuMovieCreated is not inside AdvanceFrame") >= 0, "create-time Invoke rule is unchanged");

const opt = /<installStep name="Optional Modules">([\s\S]*?)<\/installStep>/.exec(cfg);
expect(!!opt, "Optional Modules install step exists");
const plug = /<plugin name="Horizon Mission Log">([\s\S]*?)<\/plugin>/.exec(opt ? opt[1] : "");
expect(!!plug, "Optional Modules has the plugin Horizon Mission Log");
expect(/<group name="Menu Modules"/.test(opt ? opt[1] : ""), "Mission Log is listed under Menu Modules");
const body = plug ? plug[1] : "";
expect(/<folder\s+source="50 Mission Log"\s+destination=""\s+priority="0"\s*\/>/.test(body), "Mission Log installs the folder 50 Mission Log");
expect(/<defaultType name="Recommended"\s*\/>/.test(body), "Mission Log default type is Recommended");
expect(/fileDependency file="Interface\\missionmenu\.swf" state="Active"/.test(body), "Mission Log conflict check looks for loose missionmenu.swf");
expect(/fileDependency file="Interface\\missionmenu_lrg\.swf" state="Active"/.test(body), "Mission Log conflict check looks for loose missionmenu_lrg.swf");
expect(/<type name="CouldBeUsable"\/>/.test(body), "a detected Mission Log conflict marks the plugin CouldBeUsable");
expect(/untick Horizon Mission Log|Unticked, the game Mission Log/.test(body), "the plugin description says unticking leaves vanilla or another Mission Log mod");
expect(!/missionmenu/.test((/<requiredInstallFiles>([\s\S]*?)<\/requiredInstallFiles>/.exec(cfg) || ["",""])[1]), "required Core install does not include missionmenu");

const marker = path.join(root, "Interface", "HorizonUI", "modules", "mission_log.marker");
expect(fs.existsSync(marker), "the repo has Interface/HorizonUI/modules/mission_log.marker");
expect(splice.indexOf("hzmBoot") >= 0 && splice.indexOf("hzmTakeQuests") >= 0, "splice hooks boot and QuestData");
expect(splice.indexOf("Shared.FactionUtils") >= 0, "splice imports Shared.FactionUtils for the detail faction subtitle");

const en = JSON.parse(rd("Data/SFSE/Plugins/HorizonUI/Localization/en.json"));
expect(en.missionLog && en.missionLog.title === "MISSION LOG", "English missionLog.title is MISSION LOG");
expect(en.missionLog.locPlanet === "THIS PLANET" && en.missionLog.locSystem === "THIS SYSTEM" && en.missionLog.locOff === "OFF PLANET", "English location pills match the Option B labels");
expect(as.indexOf("MissionMenu_ToggleTrackingQuest") >= 0 && as.indexOf("MAKE ACTIVE") >= 0 && as.indexOf("hzmDblRow") >= 0, "Make Active uses the native tracking toggle, and double-click activates the selected mission");
expect(as.indexOf("hzmToggle") >= 0 && as.indexOf("hzmOrbit") >= 0 && as.indexOf("iRemainingTime") >= 0, "Mission Log uses Horizon toggles, a static orbital mark, and native remaining time");
expect(as.indexOf("hzmSearchCapture") >= 0 && as.indexOf("hzmSearchRelease") >= 0 && as.indexOf("hzmOnSearchUp") >= 0 && as.indexOf("hzmActivatePress") >= 0, "Search capture, release, and mouse-up ownership stay in place");
const used = [...as.matchAll(/hzmT\("([A-Za-z0-9_]+)"/g)].map((m) => m[1]);
const missing = [...new Set(used)].filter((k) => !en.missionLog[k]);
expect(missing.length === 0, "every hzmT key exists in missionLog" + (missing.length ? " (" + missing.join(", ") + ")" : ""));

finish();