// HUD Quest Card repeated activation and destination planet pins.
// Run: node tests/hud_quest_activation_test.js
// Author: Moragar. Last modified: 2026-12-27.
"use strict";
const fs = require("fs");
const path = require("path");
const { root, expect, finish, fnText } = require("./lib/r3");

const as = fs.readFileSync(path.join(root, "actionscript", "horizon_block.as"), "utf8").replace(/\r\n/g, "\n");
const cpp = fs.readFileSync(path.join(root, "src", "hz_planet_quests.cpp"), "utf8").replace(/\r\n/g, "\n");
const main = fs.readFileSync(path.join(root, "src", "main.cpp"), "utf8").replace(/\r\n/g, "\n");
const mission = fs.readFileSync(path.join(root, "actionscript", "missionlog", "hzm_block.as"), "utf8").replace(/\r\n/g, "\n");

const encode = cpp.slice(cpp.indexOf("std::string Encode(const Snap& a_snap)"), cpp.indexOf("std::string EncodeMissionLog"));
expect(encode.indexOf("q.destBody") >= 0 && encode.indexOf("q.destPlace") >= 0 && encode.indexOf("q.destSystem") >= 0, "HUD snapshot publishes the active objective destination");
expect(cpp.indexOf("CollectTargetLocs") >= 0 && cpp.indexOf("not the player's current system") >= 0, "destination comes from the objective target walk");
expect(as.indexOf("destBody:p.length > 9") >= 0 && as.indexOf("function hzPqDestLabel") >= 0, "HUD parses destination fields and labels the planet");
expect(as.indexOf("function hzPqPinTitle") >= 0 && as.indexOf("providerChanged") >= 0, "the card title follows the live provider quest Mission Log shows");
expect(as.indexOf("The live objective is never copied into the title") >= 0, "classic mode does not copy the objective into the title");
expect(as.indexOf("function hzPqPinDest") >= 0 && as.indexOf("return \"SHIP\"") >= 0, "SHIP is used only for a live ship objective marker");
expect(cpp.indexOf("a_snap.trackedObj") >= 0 && cpp.indexOf(" obj=") >= 0, "the snapshot log records the tracked objective separately from the title");
expect(as.indexOf("this.hzQsOk = false") >= 0 && fnText(as, "hzPlanetQuests").body.indexOf("this.hzPqSig = \"\"") >= 0, "every snapshot push clears the classic and Detailed skip caches");
expect(main.indexOf("DataMenu closed, snapshot marked dirty") >= 0 && cpp.indexOf("TESQuestEvent") >= 0, "activation still dirties the snapshot from the quest event and DataMenu close");
expect(as.indexOf("OFF PLANET") >= 0, "unknown off-world destinations still fall back to OFF PLANET");
expect(mission.indexOf("function hzmSearchKey") >= 0, "Mission Log source stays present and was not replaced by the HUD fix");
expect(fnText(as, "hzPqSync").body.indexOf("ENTER_FRAME") < 0 && fnText(as, "hzPqSync").body.indexOf("setInterval") < 0, "quest card sync adds no polling");

finish();
