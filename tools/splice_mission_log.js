// Purpose: splice hzm_block.as into the vanilla MissionMenu hosts and write
// compile-ready MissionMenu.as copies. Does not compile SWFs.
// Author: Moragar. Last modified: 2026-12-26.
"use strict";
const fs = require("fs");
const path = require("path");
const root = path.join(__dirname, "..");
const blockPath = path.join(root, "actionscript", "missionlog", "hzm_block.as");
const startMark = "      // ===================== Horizon UI Mission Log (0.45.0 Option B) =====================";
const endMark = "      // =================== end Horizon UI Mission Log ===================";

function spliceHost(hostRel, lrg) {
	const hostPath = path.join(root, hostRel);
	let w = fs.readFileSync(hostPath, "utf8").replace(/\r\n/g, "\n");
	let blk = fs.readFileSync(blockPath, "utf8").replace(/\r\n/g, "\n");
	const emblem = fs.readFileSync(path.join(root, "actionscript", "shared", "hz_emblem.as"), "utf8").replace(/\r\n/g, "\n");
	if (blk.indexOf("function hzDrawEmblem") < 0) blk = blk.replace("      // =================== end Horizon UI Mission Log ===================", emblem + "\n      // =================== end Horizon UI Mission Log ===================");
	blk = blk.replace(/__HZM_LRG__/g, lrg ? "true" : "false");
	if (blk.indexOf("__HZM_LRG__") >= 0) throw new Error("token remains");
	const imports = [
		"   import flash.display.Sprite;",
		"   import flash.events.KeyboardEvent;",
		"   import flash.events.MouseEvent;",
		"   import flash.text.Font;",
		"   import flash.text.TextField;",
		"   import flash.text.TextFormat;",
		"   import flash.ui.Keyboard;",
		"   import Shared.FactionUtils;"
	].join("\n");
	if (w.indexOf("import flash.display.Sprite;") < 0) {
		w = w.replace("   import flash.display.MovieClip;", "   import flash.display.MovieClip;\n" + imports);
	}
	if (w.indexOf("this.hzmBoot();") < 0) {
		w = w.replace(
			"         this.KeyHelper = new ButtonKeyHelper();\n      }",
			"         this.KeyHelper = new ButtonKeyHelper();\n         this.hzmBoot();\n      }"
		);
	}
	if (w.indexOf("this.hzmTakeQtState();") < 0) {
		w = w.replace(
			"         this.SetQTDisplayFlag(param1.data.bShowOnlyActiveQTs);\n         this.InitializeLastState();",
			"         this.SetQTDisplayFlag(param1.data.bShowOnlyActiveQTs);\n         this.InitializeLastState();\n         if(this.hzmOn) { this.hzmTakeQtState(); this.hzmDraw(); }"
		);
	}
	if (w.indexOf("this.hzmTakeQuests(this.QuestData);") < 0) {
		w = w.replace(
			"         this.InitializeLastState();\n      }\n      \n      public function onStickDataChanged",
			"         this.InitializeLastState();\n         if(this.hzmOn) { this.hzmTakeQuests(this.QuestData); this.hzmHideVanilla(); this.hzmDraw(); }\n      }\n      \n      public function onStickDataChanged"
		);
	}
	if (w.indexOf("this.hzmProcess(param1,param2)") < 0) {
		w = w.replace(
			"         var _loc3_:Boolean = false;\n         if(param1 == \"ReturnToStarMap\" && param2 == false)",
			"         var _loc3_:Boolean = false;\n         if(this.hzmOn && this.hzmProcess(param1,param2)) { return true; }\n         if(param1 == \"ReturnToStarMap\" && param2 == false)"
		);
	}
	if (w.indexOf("this.hzmDrop();") < 0) {
		w = w.replace(
			"         this.SaveMissionMenuState();\n         GlobalFunc.PlayMenuSound(\"UIMenuMissionsMenuExit\");",
			"         this.SaveMissionMenuState();\n         this.hzmDrop();\n         GlobalFunc.PlayMenuSound(\"UIMenuMissionsMenuExit\");"
		);
	}
	if (w.indexOf("ButtonBar_mc.visible = true;\n         if(this.hzmOn) { this.hzmHideVanilla(); }") < 0) {
		w = w.split("this.ButtonBar_mc.visible = true;").join("this.ButtonBar_mc.visible = true;\n         if(this.hzmOn) { this.hzmHideVanilla(); }");
	}
	const close = "\n   }\n}\n";
	const idx = w.lastIndexOf(close);
	if (idx < 0) throw new Error("class end missing in " + hostRel);
	if (w.indexOf(startMark) < 0) {
		w = w.slice(0, idx) + "\n" + blk + "\n   }\n}\n";
	}
	const outDir = path.join(root, "movie-work", lrg ? "mission_lrg" : "mission", "scripts");
	fs.mkdirSync(outDir, { recursive: true });
	const dest = path.join(outDir, "MissionMenu.as");
	fs.writeFileSync(dest, w.replace(/\n/g, "\r\n"));
	return dest;
}

const a = spliceHost("actionscript/missionlog/imp/missionmenu/scripts/MissionMenu.as", false);
const b = spliceHost("actionscript/missionlog/imp/missionmenu_lrg/scripts/MissionMenu.as", true);
console.log("spliced " + a);
console.log("spliced " + b);