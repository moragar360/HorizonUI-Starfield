// Crew Phase 1 pins: fail-safe assign path, three views, native 3D preview,
// no frame timers, localization keys, FOMOD optional module, closed-menu idle.
// Run: node tests/crew_roster_test.js
// Author: Moragar. Last modified: 2026-12-26.
"use strict";
const fs = require("fs");
const path = require("path");
const { root, expect, finish, stripComments } = require("./lib/r3");

function rd(rel) {
	return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n");
}

const as = rd("actionscript/crew/hzcr_block.as");
const asBody = stripComments(as);
const cpp = rd("src/hz_crew.cpp");
const hdr = rd("src/hz_crew.h");
const main = rd("src/main.cpp");
const hud = rd("actionscript/horizon_block.as");
const cfg = rd("fomod/ModuleConfig.xml");
const splice = rd("tools/splice_crew.js");

expect(as.indexOf("public function hzcrSetL10n") >= 0, "movie accepts hzcrSetL10n");
expect(as.indexOf("public function hzcrSnapshot") >= 0, "movie accepts hzcrSnapshot");
expect(as.indexOf("public function hzcrSetStyle") >= 0, "movie accepts hzcrSetStyle");
expect(as.indexOf("#crew1") >= 0, "movie parses the fail-safe crew snapshot");
expect(as.indexOf("viewRoster") >= 0 && as.indexOf("viewBoard") >= 0 && as.indexOf("viewMatrix") >= 0, "Roster, Board, and Matrix views exist");
expect(as.indexOf("ShipCrewMenu_OpenAssignMenu") >= 0, "Assign and Unassign open the native popup");
expect(as.indexOf("ShipCrewAssignMenu_Assign") < 0 && as.indexOf("ShipCrewAssignMenu_Unassign") < 0, "overlay never confirms a native assign from a snapshot");
expect(as.indexOf("PreviewSceneRect_mc") >= 0 && as.indexOf("hzcrPlacePreview") < 0, "Phase 1.1 hides the 3D preview and does not place PreviewSceneRect_mc");
expect(as.indexOf("hzcrSkillActive") >= 0 && as.indexOf("sk.uAssignmentType") >= 0, "skill Active uses crew.uAssignmentType == skill.uAssignmentType");
expect(as.indexOf("CREW_TYPE_NONE") >= 0, "crew type 0 maps with the native CrewListEntry rule");
expect(as.indexOf("function hzcrIcon") >= 0 && as.indexOf("new SkillClip()") < 0, "skill icons never instantiate the full SkillClip row");
expect(as.indexOf("SKILL_PATCHES_LIBRARY_CONFIG") >= 0 && as.indexOf("hzcrAttachSkillArt") >= 0 && as.indexOf("function hzcrRankPill") >= 0, "native SkillPatches art is scaled into the well, with rank pills and a vector fallback");
expect(as.indexOf("hzcrClearBtn") >= 0 && as.indexOf("hzcrResetBtn") >= 0 && as.indexOf("hzcrPressStillHit") >= 0, "Crew search has a clear control, Reset Filters, and a press that survives a neighbor hit");
expect(as.indexOf("hzcrFootCard") >= 0 && as.indexOf("skillHelp") >= 0 && as.indexOf("hzcrSkillAct") >= 0, "Crew footer, skill help, and unknown activation state are present");
expect(as.indexOf("titleSize") >= 0, "HORIZON UI and CREW ROSTER share one title size");
expect(as.indexOf("hzcrSearchBox") >= 0 && as.indexOf("hzcrOnStageDown") >= 0, "search captures on click and releases on click-outside");
expect(as.indexOf("ADDED_TO_STAGE") >= 0 && as.indexOf("hzcrBindStage") >= 0, "search stage listeners bind when the menu is on stage");
expect(as.indexOf("mouseChildren = false") >= 0 && as.indexOf("hzcrSetMode") >= 0, "hidden vanilla clips cannot swallow Board and Matrix clicks");
expect(as.indexOf("p.length > 8") >= 0, "crew style parser reads the nine-field Horizon payload");
expect(as.indexOf("0x3FD0E0") < 0, "crew overlay has no hardcoded cyan accent");
expect(as.indexOf("globalToLocal") >= 0, "crew overlay fits the live stage");
expect(as.indexOf("colName") >= 0 && as.indexOf("colAssign") >= 0 && as.indexOf("colSkills") >= 0, "roster shows Name, Assignment, and Skills columns");
expect(asBody.indexOf("ENTER_FRAME") < 0 && asBody.indexOf("setInterval") < 0 && asBody.indexOf("setTimeout") < 0, "Crew block has no ENTER_FRAME, setInterval, or setTimeout");
expect(as.indexOf("scrollRect") >= 0 && as.indexOf("hzcrSkillWell") >= 0 && as.indexOf("hzcrSkillKind") >= 0, "skill icons are clamped in a well with a fallback category mark");
expect(as.indexOf("0x142D33") >= 0 && as.indexOf("function hzcrEdge") >= 0, "Crew keeps a neutral edge and a dark selected row");
expect(as.indexOf("hzcrHeadCard") >= 0 && as.indexOf("hzcrSortBtn") >= 0, "Crew header, search, views, and filters sit inside one card");
expect(as.indexOf("hzcrSkillOk") >= 0 && as.indexOf("hzcrSearchSync") >= 0, "blank skill slots are skipped and search keys update the field in place");
expect(as.indexOf("scavenge") >= 0 && as.indexOf("kind == \"lift\"") >= 0 && as.indexOf("kind == \"astro\"") >= 0 && as.indexOf("kind == \"demo\"") >= 0, "Scavenging, Weight Lifting, Astrodynamics, and Demolitions have distinct marks");
expect(as.indexOf("hzcrSearchRedraw") >= 0 && as.indexOf("MouseEvent.CLICK, this.hzcrClickSearch") >= 0, "search focuses on click and does not redraw away the control being pressed");
expect(as.indexOf("hzcrActivatePress") >= 0 && as.indexOf("hzcrMouseActed") >= 0 && as.indexOf("hzcrPressSearch") >= 0, "a Search press activates the control on mouse up and ignores the trailing click");
expect(as.indexOf("First explicit press focuses Search") >= 0, "Search focuses on the first explicit press");
expect(as.indexOf("hzcrPtrDown") >= 0 && as.indexOf("hzcrHitWalk") >= 0 && as.indexOf("hzcrSearchSync();") >= 0, "Search and filters survive a mid-click redraw and a missed event target");
expect(as.indexOf("hzcrOrbit") >= 0 && as.indexOf("hzcrPlusMinus") >= 0 && as.indexOf("0x04070B") >= 0, "Crew cards use Horizon craft marks and the deep canvas");
expect(as.indexOf("kind == \"pain\"") >= 0 && as.indexOf("kind == \"robot\"") >= 0 && as.indexOf("kind == \"shotgun\"") >= 0 && as.indexOf("kind == \"energy\"") >= 0, "Pain Tolerance, Robotics, Energy Weapons, and Shotgun Certification have distinct marks");
expect(as.indexOf("active ? this.hzcrAccent") < 0 && as.indexOf("0x6FE3A6") >= 0, "active skills use a green badge, not a gold icon or rank dot");
expect(as.indexOf("skillCombat") >= 0 && as.indexOf("hzcrSortOpen") >= 0 && as.indexOf("HORIZON UI") >= 0, "toolbar has skill filters, a sort dropdown, and the Horizon header");
expect(as.indexOf("function hzcrGlass") >= 0 && as.indexOf("function hzcrPanel") < 0 && as.indexOf("private var hzcrPanel:uint") >= 0 && as.indexOf("0.07") >= 0 && as.indexOf("drawRoundRect(0, 0, w, h, 28, 28)") >= 0, "Crew major cards use the radius-14 five-step shadow");
expect(as.indexOf("hzcrT(\"sortBy\", \"SORT BY\")") >= 0 && as.indexOf("hzcrDrawSortMenu") >= 0, "sort control is a SORT BY dropdown drawn as a layered menu");
expect(as.indexOf("hzcrSearchRefresh") >= 0 && as.indexOf("picked.length == 1") >= 0 && as.indexOf("this.hzcrPtrDown || this.hzcrMouseActed") >= 0, "search refreshes Crew Profile, one result selects by handle, and a mouse Accept cannot open Assign");
expect(as.indexOf("hzcrTintSkill") >= 0 && as.indexOf("new ColorTransform(0, 0, 0, 5") >= 0 && as.indexOf("clip.gotoAndStop(1)") >= 0, "native skill icons stay on the glyph frame and are colorized opaque with the live accent");
expect(as.indexOf("6.7,6.7,2.1") >= 0, "Crew reuses the Horizon HUD ship mark");
expect(splice.indexOf("hz_emblem.as") >= 0 && splice.indexOf("ColorTransform") >= 0, "crew splice injects the shared emblem and imports ColorTransform");
expect(as.indexOf("leftW) * 0.22") >= 0 && as.indexOf("skillRoom") >= 0, "Skills column receives the rebalanced roster width");
expect(as.indexOf("bCurrent") >= 0, "Current Outpost filter uses payload bCurrent");
expect(as.indexOf("kPlayerTeammate") < 0, "overlay does not label a follower from an unverified handle");
expect(as.indexOf("%") < 0 || as.indexOf("toFixed") < 0, "overlay does not invent skill percentages");
expect(!/skill[^\n]{0,40}\*\s*100/.test(asBody), "overlay does not convert skill values to percentages");
expect(as.indexOf("HZCR_BUILD:String = \"0.45.0\"") >= 0, "movie build stamp is 0.45.0");
expect(as.indexOf("#l10n1") >= 0, "hzcrSetL10n requires the Horizon #l10n1 payload");
expect(as.indexOf("$Horizon_Font") >= 0, "Crew roster resolves $Horizon_Font");
expect(splice.indexOf("this.hzcrBoot();") >= 0 && splice.indexOf("Register3DSceneRect") >= 0, "splice boots after the native 3D registration");
const asg = rd("actionscript/crew/hzca_block.as");
expect(asg.indexOf("6.7,6.7,2.1") >= 0, "Assign reuses the Horizon HUD ship mark");
expect(asg.indexOf("uHandle") >= 0 && asg.indexOf("hzcaAlready") >= 0, "assign confirm syncs by handle and blocks the current assignment");
expect(asg.indexOf("alreadyAssigned") >= 0, "assign popup labels Already Assigned");
expect(asg.indexOf("hzcaConfirmBtn") >= 0 && asg.indexOf("hzcaClickConfirm") >= 0 && asg.indexOf("setChildIndex") >= 0, "Assign Confirm mouse uses the same validated path as Enter");
expect(asg.indexOf("0.07") >= 0 && asg.indexOf("28, 28") >= 0, "Assign dialog uses the radius-14 five-step shadow");
expect(splice.indexOf("hzcaBoot") >= 0 && splice.indexOf("shipcrewassignmenu") >= 0, "splice also builds the Horizon assign popup");
expect(splice.indexOf("hzcrTakeCrew") >= 0 && splice.indexOf("hzcrProcess") >= 0 && splice.indexOf("hzcrDrop") >= 0, "splice hooks payload, input, and close");

expect(hdr.indexOf("IdentityKey") >= 0 && hdr.indexOf("BuildSnapshot") >= 0, "crew header exposes identity keys and the fail-safe snapshot");
expect(cpp.indexOf("0xFFu") >= 0 && cpp.indexOf("never name") >= 0, "identity distinguishes FF refs and never uses a display name");
expect(cpp.indexOf("safeDest") >= 0 && cpp.indexOf("slotCost") >= 0, "snapshot records fail-safe destination and slot-cost rules");
expect(cpp.indexOf("LookupByID") >= 0, "identity keys resolve forms by id");
expect(main.indexOf("kL10nPendCrew") >= 0 && main.indexOf("hzcrSetL10n") >= 0, "ShipCrewMenu l10n stamp is armed");
expect(main.indexOf("PushCrewOnAdvance") >= 0 && main.indexOf("g_crewMenuLive") >= 0, "closed crew menu does no crew work");
expect(main.indexOf("ArmCrewMenu") >= 0 && main.indexOf("ArmCrewMenuOpen") >= 0, "crew snapshot and search capture arm on every crew open");
expect(main.indexOf("RequestSearchSubclass") >= 0 && main.indexOf("void ArmCrewMenuOpen()") >= 0, "Crew open requests the search window hook");
expect(main.indexOf("current == &HzWndProc") >= 0 && main.indexOf("prev == &HzWndProc") >= 0, "WndProc subclass install is idempotent and never stores itself as the original proc");
expect(main.indexOf("if (hooked && IsWindow(hooked))") >= 0 && main.indexOf("Keep the live game window") >= 0, "a live hooked HWND is not subclassed again and is not abandoned for another window");
expect(main.indexOf("g_origProc.store(current, std::memory_order_release)") >= 0 && main.indexOf("g_origProc.store(current, std::memory_order_release)") < main.indexOf("SetWindowLongPtrW(a_wnd, GWLP_WNDPROC"), "the saved window proc is published before the subclass install");
expect(main.indexOf("pid != GetCurrentProcessId()") >= 0 && main.indexOf("g_subclassPend.store(false, std::memory_order_release);\n\t\t\treturn;\n\t\t}\n\t\t// Keep the live game window") >= 0, "a foreign-process HWND clears the pending subclass flag");
expect(main.indexOf("kCrewMouseTrace") >= 0 && main.indexOf("kCrewMouseCap = 256") >= 0 && main.indexOf("FlushCrewMouseTrace") >= 0, "Crew mouse trace is gated, holds 256 clicks, and flushes on close");
expect(main.indexOf("kCrewMouseDetail = 192") >= 0, "a stage miss detail is long enough to keep the clip chain");
expect(main.indexOf("crew mouse: flush") >= 0 && main.indexOf("NoteCrewWinMouse") >= 0, "mouse trace records the Windows boundary and flushes off the click path");
expect(main.indexOf("HookedCrewButton") < 0 && main.indexOf("EnsureCrewMouseTrace") < 0, "Crew open does not patch the ShipCrewMenu input vtable");
const wnd = main.slice(main.indexOf("LRESULT CALLBACK HzWndProc"), main.indexOf("void EnsureSubclass"));
expect(wnd.indexOf("REX::INFO") < 0 && wnd.indexOf("ofstream") < 0 && wnd.indexOf("fopen") < 0, "WndProc mouse trace does not write the log or a file");
const winNote = main.slice(main.indexOf("void NoteCrewWinMouse"), main.indexOf("std::atomic<std::uint32_t> g_crewMouseSfx"));
expect(winNote.indexOf("ui->menuStack") < 0 && winNote.indexOf("GetSingleton") < 0 && winNote.indexOf("g_coverName") >= 0, "WndProc mouse trace reads the UI-thread covering-menu name, not the live menu stack");
expect(main.indexOf("seq=%u %s") >= 0, "stage hits are stamped with the click sequence");
const profRead = main.slice(main.indexOf("hzcrProfile"), main.indexOf("hzcrProfile") + 900);
expect(profRead.indexOf("if (s_crewProf != text)") >= 0 && profRead.indexOf("NoteCrewStageHit(text)") > profRead.indexOf("if (s_crewProf != text)") && profRead.indexOf("NoteCrewStageHit(text)") < profRead.indexOf("} else if"), "a stage hit is recorded only when the Crew profile text changes");
expect(main.indexOf("RestoreCrewAfterAssign") >= 0, "closing Assign restores crew input");
expect(main.indexOf("PushCachedMenuStyle(a_menu, \"hzcrSetStyle\"") >= 0 || main.indexOf("hzcrSetStyle") >= 0, "crew style uses the cached HUD style push");
expect(main.indexOf("hzcaSetStyle") >= 0 && main.indexOf("ShipCrewAssignMenu") >= 0, "assign popup receives the cached HUD style");
expect(hud.indexOf("hzCrewStyle") >= 0 && hud.indexOf("[\"CARDS\",\"APPEARANCE\",\"SCANNER\",\"COMMS\",\"MENUS\",\"SYSTEM\"]") >= 0, "F11 has a MENUS tab and crew style");
expect(hud.indexOf("crew_roster") >= 0 && hud.indexOf("mission_log") >= 0, "F11 MENUS lists Mission Log and Crew");
expect(hud.indexOf("compact Horizon assign popup") >= 0 && hud.indexOf("live 3D preview is omitted") >= 0, "F11 Crew description drops the live 3D preview");

const opt = /<installStep name="Optional Modules">([\s\S]*?)<\/installStep>/.exec(cfg);
expect(!!opt, "Optional Modules install step exists");
const plug = /<plugin name="Horizon Crew Roster">([\s\S]*?)<\/plugin>/.exec(opt ? opt[1] : "");
expect(!!plug, "Optional Modules has the plugin Horizon Crew Roster");
expect(/<group name="Menu Modules"/.test(opt ? opt[1] : ""), "Crew Roster is listed under Menu Modules");
const body = plug ? plug[1] : "";
expect(/<folder\s+source="60 Crew Roster"\s+destination=""\s+priority="0"\s*\/>/.test(body), "Crew Roster installs the folder 60 Crew Roster");
expect(/<defaultType name="Recommended"\s*\/>/.test(body), "Crew Roster default type is Recommended and stays optional");
expect(as.indexOf("code == \"ok\"") >= 0 && as.indexOf("FlushCrewSearch calls hzcrSearchKey") >= 0, "Crew Enter releases search through hzcrSearchKey ok");
expect(as.indexOf("function hzcrRing") >= 0 && as.indexOf("drawRoundRect(x + 1, y + 1, w - 2, 18, 8, 8)") < 0, "Crew keycaps and wells use a closed filled ring");
expect(/fileDependency file="Interface\\shipcrewmenu\.swf" state="Active"/.test(body), "Crew conflict check looks for loose shipcrewmenu.swf");
expect(/fileDependency file="Interface\\shipcrewmenu_lrg\.swf" state="Active"/.test(body), "Crew conflict check looks for loose shipcrewmenu_lrg.swf");
expect(/fileDependency file="Interface\\shipcrewassignmenu\.swf" state="Active"/.test(body), "Crew conflict check looks for loose shipcrewassignmenu.swf");
expect(/fileDependency file="Interface\\shipcrewassignmenu_lrg\.swf" state="Active"/.test(body), "Crew conflict check looks for loose shipcrewassignmenu_lrg.swf");
expect(!/shipcrewmenu/.test((/<requiredInstallFiles>([\s\S]*?)<\/requiredInstallFiles>/.exec(cfg) || ["",""])[1]), "required Core install does not include shipcrewmenu");
expect(/<plugin name="Horizon Mission Log">/.test(opt ? opt[1] : ""), "Mission Log optional module is still present");

const marker = path.join(root, "Interface", "HorizonUI", "modules", "crew_roster.marker");
expect(fs.existsSync(marker), "the repo has Interface/HorizonUI/modules/crew_roster.marker");
expect(fs.existsSync(path.join(root, "Interface", "HorizonUI", "modules", "mission_log.marker")), "Mission Log marker is unchanged");

const langs = ["en","de","fr","it","es","es-mx","ja","pl","pt-br","zh-cn"];
const en = JSON.parse(rd("Data/SFSE/Plugins/HorizonUI/Localization/en.json"));
expect(en.crew && en.crew.title === "CREW ROSTER", "English crew.title is CREW ROSTER");
expect(en.settings && en.settings.tabs && en.settings.tabs.menus === "MENUS", "English MENUS tab label exists");
expect(en.missionLog && en.missionLog.title === "MISSION LOG", "Mission Log English strings are still present");
const used = [...as.matchAll(/hzcrT\("([A-Za-z0-9_]+)"/g)].map((m) => m[1]);
const missing = [...new Set(used)].filter((k) => !en.crew[k]);
expect(missing.length === 0, "every hzcrT key exists in crew" + (missing.length ? " (" + missing.join(", ") + ")" : ""));
for (const lang of langs) {
	const j = JSON.parse(rd("Data/SFSE/Plugins/HorizonUI/Localization/" + lang + ".json"));
	const miss = Object.keys(en.crew).filter((k) => !j.crew || !j.crew[k]);
	expect(miss.length === 0, lang + " has every crew key");
	expect(j.missionLog && j.settings && j.settings.tabs && j.settings.tabs.menus, lang + " keeps Mission Log strings and the MENUS tab");
}

finish();