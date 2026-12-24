// Planet Quests card pins: settings, snapshot entry, no new frame timer, localization keys.
// Run: node tests/planet_quests_test.js
"use strict";
const fs = require("fs");
const path = require("path");
const root = path.join(__dirname, "..");
const as = fs.readFileSync(path.join(root, "actionscript", "horizon_block.as"), "utf8");
const cpp = fs.readFileSync(path.join(root, "src", "hz_planet_quests.cpp"), "utf8");
const ini = fs.readFileSync(path.join(root, "Interface", "HorizonUI", "HorizonUI.default.ini"), "utf8");
let failed = 0;
function expect(cond, msg) {
	if (cond) { console.log("ok  " + msg); return; }
	failed++;
	console.error("FAIL " + msg);
}
expect(as.indexOf("public function hzPlanetQuests(") >= 0, "HUD accepts the Planet Quests snapshot");
expect(as.indexOf("PlanetQuestsMode") >= 0 && as.indexOf("COMPACT STRIP") >= 0, "F11 has Expanded, Compact Strip, and Classic");
expect(as.indexOf("OFF PLANET") >= 0 && as.indexOf("hzPqSync") >= 0, "off-planet tracked quest stays on the planet card");
expect(as.indexOf("ENTER_FRAME") < 0 || as.indexOf("hzPqSync") >= 0, "planet card sync is event driven");
expect(cpp.indexOf("0xC0") >= 0 && cpp.indexOf("63412") >= 0 && cpp.indexOf("0xED8") < 0, "native reads use verified 1.16.244 location path");
expect(cpp.indexOf("kTargetCount = 0x00") >= 0 && cpp.indexOf("kTargetArray = 0x08") >= 0, "resolved targets use the verified count and array");
expect(cpp.indexOf("QuestRunning") >= 0 && cpp.indexOf("kIdIsRunning") < 0, "running quests use verified flag reads");
expect(cpp.indexOf("64160") >= 0 && cpp.indexOf("64162") >= 0 && cpp.indexOf("68395") >= 0, "quest event sinks use verified sources");
expect(cpp.indexOf("ENTER_FRAME") < 0 && cpp.indexOf("setInterval") < 0, "C++ snapshot has no timer");
expect(as.indexOf("hzPqSize") >= 0 && as.indexOf("hzPqHidePlanet") >= 0, "planet card redraws its panel and hides on fallback");
expect(/PlanetQuests=1/.test(ini) && /PlanetQuestsMode=0/.test(ini) && /PlanetQuestsMax=12/.test(ini), "default ini ships Planet Quests on");
const en = JSON.parse(fs.readFileSync(path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization", "en.json"), "utf8"));
expect(en.settings.details.PlanetQuests && en.hud.hud_label.quests === "QUESTS", "English Planet Quests strings exist");
if (failed) process.exit(1);
