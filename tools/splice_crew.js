// Purpose: splice hzcr_block.as into ShipCrewMenu and hzca_block.as into
// ShipCrewAssignMenu, then write compile-ready host copies. Does not compile SWFs.
// Author: Moragar. Last modified: 2026-12-26.
"use strict";
const fs = require("fs");
const path = require("path");
const root = path.join(__dirname, "..");

function readUtf8(p) {
	return fs.readFileSync(p, "utf8").replace(/^\uFEFF/, "").replace(/\r\n/g, "\n");
}

function spliceCrew(hostRel, lrg) {
	const hostPath = path.join(root, hostRel);
	let w = readUtf8(hostPath);
	let blk = readUtf8(path.join(root, "actionscript", "crew", "hzcr_block.as"));
	const emblem = readUtf8(path.join(root, "actionscript", "shared", "hz_emblem.as"));
	if (blk.indexOf("function hzDrawEmblem") < 0) blk = blk.replace("      // =================== end Horizon UI Crew Roster ===================", emblem + "\n      // =================== end Horizon UI Crew Roster ===================");
	blk = blk.replace(/__HZCR_LRG__/g, lrg ? "true" : "false");
	if (blk.indexOf("__HZCR_LRG__") >= 0) throw new Error("crew token remains");
	const imports = [
		"   import Shared.Components.ContentLoaders.LibraryLoader;",
		"   import flash.display.Sprite;",
		"   import flash.events.KeyboardEvent;",
		"   import flash.events.MouseEvent;",
		"   import flash.geom.ColorTransform;",
		"   import flash.geom.Point;",
		"   import flash.geom.Rectangle;",
		"   import flash.text.TextField;",
		"   import flash.text.TextFormat;",
		"   import flash.ui.Keyboard;",
		"   import flash.utils.getQualifiedClassName;",
		"   import flash.utils.getTimer;"
	].join("\n");
	if (w.indexOf("import flash.display.Sprite;") < 0) {
		w = w.replace("   import flash.display.MovieClip;", "   import flash.display.MovieClip;\n" + imports);
	}
	if (w.indexOf("import flash.geom.Point;") < 0) {
		w = w.replace("   import flash.geom.Rectangle;", "   import flash.geom.Point;\n   import flash.geom.Rectangle;");
	}
	if (w.indexOf("import flash.geom.ColorTransform;") < 0) {
		w = w.replace("   import flash.events.MouseEvent;", "   import flash.events.MouseEvent;\n   import flash.geom.ColorTransform;");
	}
	if (w.indexOf("import flash.utils.getTimer;") < 0) {
		w = w.replace("   import flash.ui.Keyboard;", "   import flash.ui.Keyboard;\n   import flash.utils.getTimer;");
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
			"         this.CrewData = param1.data;\n         this.UpdateCategoryData();\n         this.SelectedEntry = this.CrewList_mc.selectedEntry;\n         if(this.hzcrOn) { this.hzcrTakeCrew(this.CrewData); this.hzcrHideVanilla(); }"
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
	const startMark = "      // ===================== Horizon UI Crew Roster (0.45.0 Phase 1.2) =====================";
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

function spliceAssign(hostRel, lrg) {
	const hostPath = path.join(root, hostRel);
	let w = readUtf8(hostPath);
	let blk = readUtf8(path.join(root, "actionscript", "crew", "hzca_block.as"));
	blk = blk.replace(/__HZCA_LRG__/g, lrg ? "true" : "false");
	if (blk.indexOf("__HZCA_LRG__") >= 0) throw new Error("assign token remains");
	const imports = [
		"   import flash.display.Sprite;",
		"   import flash.events.Event;",
		"   import flash.events.MouseEvent;",
		"   import flash.geom.Point;",
		"   import flash.text.TextField;",
		"   import flash.text.TextFormat;"
	].join("\n");
	if (w.indexOf("import flash.display.Sprite;") < 0) {
		w = w.replace("   import Shared.GlobalFunc;", "   import Shared.GlobalFunc;\n" + imports);
	}
	if (w.indexOf("this.hzcaBoot();") < 0) {
		w = w.replace(
			"         this.PopupAssign_mc.visible = false;\n      }",
			"         this.PopupAssign_mc.visible = false;\n         this.hzcaBoot();\n      }"
		);
	}
	if (w.indexOf("this.hzcaCats") < 0) {
		w = w.replace(
			"         this.PopupAssign_mc.UpdateData(_loc2_.AssignmentCategoryA);",
			"         this.hzcaCats = _loc2_.AssignmentCategoryA;\n         this.PopupAssign_mc.UpdateData(_loc2_.AssignmentCategoryA);"
		);
	}
	if (w.indexOf("this.hzcaDraw();") < 0) {
		w = w.replace(
			"               this.PopupUnassign_mc.Show();\n            }\n         }\n      }",
			"               this.PopupUnassign_mc.Show();\n            }\n            if(this.hzcaOn) { this.hzcaDraw(); }\n         }\n      }"
		);
	}
	if (w.indexOf("this.hzcaProcess(param1,param2)") < 0) {
		w = w.replace(
			"         var _loc3_:Boolean = false;\n         if(this.PopupUnassign_mc.visible)",
			"         if(this.hzcaOn && this.hzcaProcess(param1,param2)) { return true; }\n         var _loc3_:Boolean = false;\n         if(this.PopupUnassign_mc.visible)"
		);
	}
	const startMark = "      // ===================== Horizon UI Crew Assign (0.45.0 Phase 1.2) =====================";
	const close = "\n   }\n}\n";
	const idx = w.lastIndexOf(close);
	if (idx < 0) throw new Error("class end missing in " + hostRel);
	if (w.indexOf(startMark) < 0) {
		w = w.slice(0, idx) + "\n" + blk + "\n   }\n}\n";
	}
	const outDir = path.join(root, "movie-work", lrg ? "crew_assign_lrg" : "crew_assign", "scripts");
	fs.mkdirSync(outDir, { recursive: true });
	const dest = path.join(outDir, "ShipCrewAssignMenu.as");
	fs.writeFileSync(dest, w.replace(/\n/g, "\r\n"));
	return dest;
}

const a = spliceCrew("actionscript/crew/imp/shipcrewmenu/scripts/ShipCrewMenu.as", false);
const b = spliceCrew("actionscript/crew/imp/shipcrewmenu_lrg/scripts/ShipCrewMenu.as", true);
const c = spliceAssign("actionscript/crew/imp/shipcrewassignmenu/scripts/ShipCrewAssignMenu.as", false);
const d = spliceAssign("actionscript/crew/imp/shipcrewassignmenu_lrg/scripts/ShipCrewAssignMenu.as", true);
console.log("spliced " + a);
console.log("spliced " + b);
console.log("spliced " + c);
console.log("spliced " + d);
