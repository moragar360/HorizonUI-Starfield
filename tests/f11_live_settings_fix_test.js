// Live F11 / scanner settings fixes after the a4a909e scanner-card test.
// 1. ARRANGE SCANNER hides the vanilla container / item card on the existing target tick.
// 2. Subtitles FONT lists the same faces as STYLE -> FONT, and a subtitle override draws that face.
// 3. Turning Advanced performance timing off clears PerfMode and Arm perf dump.
// 4. Speaker name color Custom has a hex row, live preview, and INI persistence.
// Run: node tests/f11_live_settings_fix_test.js
// Author: Moragar. Last modified: 2026-12-20.
"use strict";
const fs = require("fs");
const path = require("path");
const root = path.join(__dirname, "..");

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; console.log("ok  " + msg); return; }
	failed++;
	console.error("FAIL " + msg);
}
function rd(rel) {
	return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n");
}
function fnText(src, name) {
	const re = new RegExp("(?:private|public) function " + name + "\\(([^)]*)\\)[^{]*\\{");
	const m = re.exec(src);
	if (!m) throw new Error("missing function " + name);
	const brace = m.index + m[0].length - 1;
	let depth = 0;
	for (let p = brace; p < src.length; p++) {
		if (src[p] === "{") depth++;
		else if (src[p] === "}") { depth--; if (depth === 0) return { params: m[1], body: src.slice(brace + 1, p) }; }
	}
	throw new Error("unbalanced " + name);
}

const hud = rd("actionscript/horizon_block.as");
const insert = rd("actionscript/hz51_insert.as");
const draw = rd("actionscript/hz51_draw.as");
const hzc = rd("actionscript/comms/hzc_block.as");
const msg = rd("actionscript/imp/imp/scripts/HUDMessagesMenu.as");
const msgL = rd("actionscript/imp/imp-Lrg/scripts/HUDMessagesMenu.as");
const ini = rd("Interface/HorizonUI/HorizonUI.default.ini");

const tick = fnText(hud, "hzT19Tick").body;
expect(/if\(this\.hz41SA\)/.test(tick) && /hz41SAHideVanilla/.test(tick),
	"ARRANGE SCANNER hides the vanilla rollover on the existing target tick");
expect(tick.indexOf("if(this.hz41SA)") >= 0 && tick.indexOf("if(this.hz41SA)") < tick.indexOf("hzT19BtnSync"),
	"Arrange hide runs on the target tick before the vanilla card can be shown");
expect(!/ENTER_FRAME|setInterval|setTimeout|addEventListener/.test(fnText(hud, "hz41SAHideVanilla").body),
	"Arrange hide adds no listener, timer, or poll");
expect(/hz38HideVanilla/.test(fnText(hud, "hz41SAHideVanilla").body),
	"Arrange hide uses the existing vanilla mask");
expect(/hz41SAHideVanilla/.test(fnText(hud, "hzTgTick").body),
	"legacy target tick also hides the vanilla card during ARRANGE SCANNER");
expect(/hz38VanillaRule/.test(hud) && /return prompt \? "show" : "hide"/.test(fnText(hud, "hz38VanillaRule").body),
	"leaving Arrange still uses the normal vanilla rule on the next tick");

const pick = fnText(hud, "hz31FontPick").body;
for (const face of ["GAME FONT", "EXO 2", "SAIRA", "HORIZON STELLAR", "TITILLIUM WEB", "HORIZON AEROSPACE", "ROBOTO", "GAME FONT (SEMIBOLD)", "GLOBAL"]) {
	expect(pick.indexOf(face) >= 0, "subtitle FONT offers " + face);
}
expect(/hzFontCovered/.test(pick), "subtitle FONT respects language coverage");
expect(/r\.k != "SubFont" && r\.k != "DlgFont"/.test(fnText(hud, "hz31CommsRows").body),
	"Dialogue FONT uses the same face list as Subtitles");
expect(/\["DlgFont","i",-1,-1,7,"comms"\]/.test(hud), "DlgFont clamp accepts the new family ids 4-7");
const dlg = rd("actionscript/comms/hzd_block.as");
const dlgFn = fnText(dlg, "hzdFont").body;
expect(/df == 1/.test(dlgFn) && /hzdFontFamOf\("Exo2"/.test(dlgFn),
	"DlgFont 1 forces Exo 2 instead of following the global Font=");
expect(/df < 0/.test(dlgFn) && /FontFace/.test(dlgFn),
	"DlgFont -1 still follows the global HUD font");
expect(/df == 4/.test(dlgFn) && /df == 7/.test(dlgFn),
	"DlgFont 4-7 force the named Horizon families");
expect(/hzdFontFamOf/.test(rd("actionscript/imp/dimp/scripts/DialogueMenu.as"))
	&& /hzdFontFamOf/.test(rd("actionscript/imp/dimp-Lrg/scripts/DialogueMenu.as")),
	"both DialogueMenu twins apply the dialogue font override");
expect(/hz31FontPick\("ScanFont"\)/.test(hud) && /\["ScanFont","i",-1,-1,7\]/.test(hud),
	"Scanner FONT uses the same faces and clamp");
expect(/hzsFontFamOf\("Exo2"/.test(rd("actionscript/scanner/hzs_block.as")),
	"ScanFont 1 forces Exo 2 instead of following the global Font=");
expect(/\["SubFont","i",-1,-1,7,"comms"\]/.test(hud), "SubFont clamp accepts the new family ids 4-7");
expect(/4 Saira, 5 Horizon Stellar, 6 Titillium Web, 7 Horizon Aerospace/.test(ini),
	"default.ini documents the new SubFont values");
const fontFn = fnText(hzc, "hzcFont").body;
expect(/sf == 1/.test(fontFn) && /hzcFontFamOf\("Exo2"/.test(fontFn),
	"SubFont 1 forces Exo 2 instead of following the global Font=");
expect(/sf < 0/.test(fontFn) && /FontFace/.test(fontFn),
	"SubFont -1 still follows the global HUD font");
expect(/sf == 4/.test(fontFn) && /sf == 5/.test(fontFn) && /sf == 6/.test(fontFn) && /sf == 7/.test(fontFn),
	"SubFont 4-7 force Saira, Horizon Stellar, Titillium Web, and Horizon Aerospace");
expect(/hzcFontFamOf\("Exo2"/.test(msg) && /hzcFontFamOf\("Exo2"/.test(msgL),
	"both HUDMessagesMenu twins apply the subtitle font override");
expect(/function hzcFontOf/.test(hzc) && /hzcFontHorizonBase/.test(fnText(hzc, "hzcFontOf").body),
	"HUD FontFace 1 still follows the global Font=");

const change = fnText(hud, "hzSetChange").body;
expect(/k == "PerfDiag"/.test(change) && /PerfDump = false/.test(change) && /PerfMode = 0/.test(change),
	"turning Advanced performance timing off clears Arm perf dump and Perf mode in pending UI state");
const apply = fnText(hud, "hzPerfApply").body;
expect(/hzPerfDumpIni = false/.test(apply) && /hzPerfMode = 0/.test(apply),
	"runtime apply disarms dump and mode when Advanced performance timing is off");
expect(/These turn off with it/.test(insert) && /These turn off with it/.test(hud),
	"muted sub-options no longer say the saved choice is kept");

expect(/"SpeakerHex"/.test(fnText(hud, "hz31CommsRows").body) && /CUSTOM SPEAKER COLOR/.test(hud),
	"Comms rows include the speaker hex field");
expect(/SpeakerHex/.test(insert) && /SpeakerHex/.test(hud),
	"Speaker page lists the hex row");
expect(/a\.push\("CUSTOM"\)/.test(fnText(hud, "hz31SpkNames").body),
	"Custom is always offered for speaker name color");
expect(!/d\[0\] == "SpeakerHex"/.test(fnText(hud, "hz31SetCur").body),
	"settings open copies SpeakerHex into pending");
expect(!/d\[0\] == "SpeakerHex"/.test(fnText(hud, "hz31SetLive").body),
	"live apply writes SpeakerHex");
expect(/hzSetHexK == "SpeakerHex"/.test(insert) && /hzSetHexK == "SpeakerHex"/.test(hud),
	"hex commit selects Custom speaker color");
expect(/si >= 14/.test(draw) && /SpeakerHex/.test(draw) && /si >= 14/.test(hud),
	"live preview paints the custom speaker hex");

function walkAs(dir, out) {
	for (const name of fs.readdirSync(dir)) {
		const p = path.join(dir, name);
		const st = fs.statSync(p);
		if (st.isDirectory()) walkAs(p, out);
		else if (name.endsWith(".as")) out.push(p);
	}
}
const asFiles = [];
walkAs(path.join(root, "actionscript"), asFiles);
let reserved = 0;
for (const p of asFiles) {
	const src = fs.readFileSync(p, "utf8");
	if (/\bvar\s+use\s*:/.test(src)) { reserved++; console.error("reserved use: " + path.relative(root, p)); }
}
expect(reserved === 0, "no ActionScript file declares var use:");

const langs = ["en", "de", "fr", "it", "es", "es-mx", "ja", "pl", "pt-br", "zh-cn"];
for (const lang of langs) {
	const j = JSON.parse(rd("Data/SFSE/Plugins/HorizonUI/Localization/" + lang + ".json"));
	expect(j.settings && j.settings.details && j.settings.details.SpeakerHex,
		lang + " has settings.details.SpeakerHex");
	expect(j.settings && j.settings.line && j.settings.line.SpeakerHex,
		lang + " has settings.line.SpeakerHex");
	expect(j.hud && j.hud.hud_label && j.hud.hud_label.custom_speaker_color === "CUSTOM SPEAKER COLOR",
		lang + " speaker hex label is American English");
	const blob = JSON.stringify(j.settings.details.SpeakerHex) + JSON.stringify(j.hud.hud_label.custom_speaker_color);
	expect(!/Moragar|cursor|5379|\\\\|\/agent/.test(blob), lang + " new strings have no bot names or paths");
}

if (failed) { console.error(failed + " failed, " + passed + " passed"); process.exit(1); }
console.log(passed + " passed");
