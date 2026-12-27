// Purpose: splice hzcr_block.as into the vanilla ShipCrewMenu hosts and write
// compile-ready ShipCrewMenu.as copies. Does not compile SWFs.
// Author: Moragar. Last modified: 2026-12-26.
"use strict";
const fs = require("fs");
const path = require("path");
const root = path.join(__dirname, "..");
const blockPath = path.join(root, "actionscript", "crew", "hzcr_block.as");
const startMark = "      // ===================== Horizon UI Crew Roster (0.45.0 Phase 1) =====================";
const endMark = "      // =================== end Horizon UI Crew Roster ===================";

function spliceHost(hostRel, lrg) {
	const hostPath = path.join(root, hostRel);
	let w = fs.readFileSync(hostPath, "utf8").replace(/\r\n/g, "\n");
	let blk = fs.readFileSync(blockPath, "utf8").replace(/\r\n/g, "\n");
	blk = blk.replace(/__HZCR_LRG__/g, lrg ? "true" : "false");
	if (blk.indexOf("__HZCR_LRG__") >= 0) throw new Error("token remains");
	const imports = [
		"   import flash.display.Sprite;",
		"   import flash.events.KeyboardEvent;",
		"   import flash.events.MouseEvent;",
		"   import flash.geom.Rectangle;",
		"   import flash.text.TextField;",
		"   import flash.text.TextFormat;",
		"   import flash.ui.Keyboard;"
	].join("\n");
	if (w.indexOf("import flash.display.Sprite;") < 0) {
		w = w.replace("   import flash.display.MovieClip;", "   import flash.display.MovieClip;\n" + imports);
	}
	if (w.indexOf("this.hzcrBoot();") < 0) {
		w = w.replace(
			"         BS3DSceneRectManager.Register3DSceneRect(this.PreviewSceneRect_mc);\n      }",
			"         BS3DSceneRectManager.Register3DSceneRect(this.PreviewSceneRect_mc);\n         this.hzcrBoot();\n      }"
		);
	}
	if (w.indexOf("this.hzcrTakeCrew(this.CrewData);") < 0) {
		w = w.replace(
			"         this.CrewData = param1.data;\n         this.UpdateCategoryData();\n         this.SelectedEntry = this.CrewList_mc.selectedEntry;",
			"         this.CrewData = param1.data;\n         this.UpdateCategoryData();\n         this.SelectedEntry = this.CrewList_mc.selectedEntry;\n         if(this.hzcrOn) { this.hzcrTakeCrew(this.CrewData); this.hzcrHideVanilla(); this.hzcrDraw(); }"
		);
	}
	if (w.indexOf("this.hzcrProcess(param1,param2)") < 0) {
		w = w.replace(
			"         var _loc3_:Boolean = false;\n         if(!_loc3_)\n         {\n            _loc3_ = this.TabBar_mc.ProcessUserEvent(param1,param2);",
			"         var _loc3_:Boolean = false;\n         if(this.hzcrOn && this.hzcrProcess(param1,param2)) { return true; }\n         if(!_loc3_)\n         {\n            _loc3_ = this.TabBar_mc.ProcessUserEvent(param1,param2);"
		);
	}
	if (w.indexOf("this.hzcrDrop();") < 0) {
		w = w.replace(
			"         BSUIDataManager.dispatchEvent(new Event(ShipCrewMenu_Close));",
			"         this.hzcrDrop();\n         BSUIDataManager.dispatchEvent(new Event(ShipCrewMenu_Close));"
		);
	}
	const close = "\n   }\n}\n";
	const idx = w.lastIndexOf(close);
	if (idx < 0) throw new Error("class end missing in " + hostRel);
	if (w.indexOf(startMark) < 0) {
		w = w.slice(0, idx) + "\n" + blk + "\n   }\n}\n";
	}
	const outDir = path.join(root, "movie-work", lrg ? "crew_lrg" : "crew", "scripts");
	fs.mkdirSync(outDir, { recursive: true });
	const dest = path.join(outDir, "ShipCrewMenu.as");
	fs.writeFileSync(dest, w.replace(/\n/g, "\r\n"));
	return dest;
}

const a = spliceHost("actionscript/crew/imp/shipcrewmenu/scripts/ShipCrewMenu.as", false);
const b = spliceHost("actionscript/crew/imp/shipcrewmenu_lrg/scripts/ShipCrewMenu.as", true);
console.log("spliced " + a);
console.log("spliced " + b);
