// Purpose: splice the thin scanner host into both MonocleMenu movies, and splice
// the scanner drawing block into the persistent HUD source.
// __HZS_LRG__ becomes false (standard) or true (lrg). Hosts keep CRLF.
// Author: Moragar. Last modified: 2026-12-20.
"use strict";
const fs = require("fs");
const path = require("path");
const ROOT = path.join(__dirname, "..");
const HOST = fs.readFileSync(path.join(ROOT, "actionscript", "scanner", "hzs_host.as"), "utf8").replace(/\r\n/g, "\n");
const DRAW = fs.readFileSync(path.join(ROOT, "actionscript", "scanner", "hzs_block.as"), "utf8").replace(/\r\n/g, "\n");
const START = "      // ===================== Horizon UI Scanner (monoclemenu) =====================";
const END = "      // =================== end shared settings reader ===================";
const HUD_END = "      // =================== end Horizon UI (HUD module) ===================";
const hosts = [
	["actionscript/imp/simp_monoclemenu/MonocleMenu.as", "false"],
	["actionscript/imp/simp_monoclemenu_lrg/MonocleMenu.as", "true"],
];
if (!HOST.includes(START) || !HOST.includes(END) || !DRAW.includes(START) || !DRAW.includes(END)) {
	console.error("scanner block markers missing");
	process.exit(1);
}
const hostInner = HOST.slice(HOST.indexOf(START), HOST.indexOf(END) + END.length);
for (const [rel, lrg] of hosts) {
	const p = path.join(ROOT, rel);
	let text = fs.readFileSync(p, "utf8");
	const nl = text.indexOf("\r\n") >= 0 ? "\r\n" : "\n";
	const src = text.replace(/\r\n/g, "\n");
	const a = src.indexOf(START);
	const b = src.indexOf(END);
	if (a < 0 || b < 0 || b <= a) {
		console.error("host markers missing: " + rel);
		process.exit(1);
	}
	const spliced = src.slice(0, a) + hostInner.replace(/__HZS_LRG__/g, lrg) + src.slice(b + END.length);
	fs.writeFileSync(p, spliced.replace(/\n/g, nl));
	console.log("spliced host " + rel + " (HZS_LRG=" + lrg + ")");
}
const hudPath = path.join(ROOT, "actionscript", "horizon_block.as");
let hud = fs.readFileSync(hudPath, "utf8").replace(/\r\n/g, "\n");
const drawInner = DRAW.slice(DRAW.indexOf(START), DRAW.indexOf(END) + END.length).replace(/__HZS_LRG__/g, "HZ_SCALE > 1");
const mark = "      // ===================== Horizon UI Scanner layer (HUD) =====================";
if (hud.includes(mark)) {
	const a = hud.indexOf(mark);
	const b = hud.indexOf(END, a);
	if (a < 0 || b < 0) {
		console.error("hud scanner markers missing");
		process.exit(1);
	}
	hud = hud.slice(0, a) + hud.slice(b + END.length);
}
const end = hud.lastIndexOf(HUD_END);
if (end < 0) {
	console.error("hud end marker missing");
	process.exit(1);
}
const after = end + HUD_END.length;
hud = hud.slice(0, after) + "\n" + mark + "\n" + drawInner + "\n" + hud.slice(after);
fs.writeFileSync(hudPath, hud);
console.log("spliced scanner layer into horizon_block.as");
