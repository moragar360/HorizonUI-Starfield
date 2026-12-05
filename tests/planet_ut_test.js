// Planet-card universal time (TimeDisplay 4 and 5).
// Pins the dropdown, the saved INI numbers, the row choice, and the game's UT format.
// Run: node tests/planet_ut_test.js
// Author: Moragar. Last modified: 2026-12-05.
"use strict";

const fs = require("fs");
const path = require("path");

const root = path.join(__dirname, "..");
function readText(p) {
	return fs.readFileSync(p, "utf8").replace(/\r\n/g, "\n").replace(/\r/g, "\n");
}
const as = readText(path.join(root, "actionscript", "horizon_block.as"));
const ini = readText(path.join(root, "Interface", "HorizonUI", "HorizonUI.default.ini"));
const insert = readText(path.join(root, "actionscript", "hz51_insert.as"));

let failed = 0;
let passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; console.log("ok  " + msg); return; }
	failed++;
	console.error("FAIL " + msg);
}
function fnText(src, name) {
	const re = new RegExp("(?:private|public) function " + name + "\\(([^)]*)\\)[^{]*\\{");
	const m = re.exec(src);
	if (!m) throw new Error("missing function " + name);
	const brace = m.index + m[0].length - 1;
	let depth = 0;
	for (let p = brace; p < src.length; p++) {
		if (src[p] === "{") depth++;
		else if (src[p] === "}") { depth--; if (depth === 0) return src.slice(brace + 1, p); }
	}
	throw new Error("unbalanced " + name);
}

const names = '["OFF","LOCAL / GAME","PC/REAL","LOCAL / GAME + PC/REAL","UNIVERSAL/UT","LOCAL / GAME + UNIVERSAL/UT"]';
expect(as.indexOf("private static const HZ_TIME_NAMES:Array = " + names + ";") >= 0,
	"dropdown keeps 0-3 and appends Universal and Local + Universal");
expect((as.match(/hzTimeDisplay = Math\.max\(0,Math\.min\(5,int\(/g) || []).length === 2,
	"INI load and settings apply both accept 0-5");
expect(as.indexOf('case "timedisplay": if(!isNaN(nv)) { this.hzTimeDisplay = Math.max(0,Math.min(3,int(nv))); }') < 0,
	"the INI reader no longer stops at 3");
expect(as.indexOf("public var hzTimeDisplay:int = 3;") >= 0, "the default is still local plus PC");
expect(ini.indexOf("TimeDisplay=3") >= 0, "the shipped INI default is still 3");
expect(ini.indexOf("4 UNIVERSAL") >= 0 && ini.indexOf("5 LOCAL + UNIVERSAL") >= 0, "the INI comment names 4 and 5");

function clampTime(n) {
	const v = n < 0 ? Math.ceil(n) : Math.floor(n);
	return Math.max(0, Math.min(5, v));
}
expect([0, 1, 2, 3, 4, 5].every((n) => clampTime(n) === n), "saved 0 through 5 load as themselves");
expect(clampTime(6) === 5 && clampTime(-1) === 0 && clampTime(3.9) === 3, "out of range clamps, and 3 still means both");

const help = "Time on the planet card: off, local planet time, your PC clock, both, universal time (UT), or local time plus universal time. Universal time is the game's 24-hour clock.";
expect(as.indexOf(help) >= 0 && insert.indexOf(help) >= 0, "F11 help names universal time and the 24-hour clock");
expect(as.indexOf("Time on the planet card: off, local planet time, your PC clock, or both.") < 0, "the old help sentence is gone from the HUD");

function slug(s) {
	let o = "";
	let prev = false;
	for (let i = 0; i < s.length && o.length < 48; i++) {
		const code = s.charCodeAt(i);
		const ok = (code >= 48 && code <= 57) || (code >= 65 && code <= 90) || (code >= 97 && code <= 122);
		if (ok) { o += s.charAt(i).toLowerCase(); prev = false; }
		else if (o.length > 0 && !prev) { o += "_"; prev = true; }
	}
	if (o.endsWith("_")) o = o.slice(0, -1);
	return o;
}
expect(slug("UNIVERSAL/UT") === "universal_ut", "Universal slugs to settings.ui.universal_ut");
expect(slug("LOCAL / GAME + UNIVERSAL/UT") === "local_game_universal_ut", "the combo slugs to settings.ui.local_game_universal_ut");

function flatten(obj, prefix, out) {
	for (const k of Object.keys(obj)) {
		if (k === "_meta" || k === "_comment") continue;
		const dotted = prefix ? prefix + "." + k : k;
		const v = obj[k];
		if (v && typeof v === "object" && !Array.isArray(v)) flatten(v, dotted, out);
		else out[dotted] = v;
	}
	return out;
}
const langs = ["en", "de", "fr", "es", "es-mx", "pl", "ja", "it", "zh-cn", "pt-br"];
// Dropdown names, then the planet-card local label, then the planet-card UT label.
const want = {
	en: ["LOCAL", "UNIVERSAL", "LOCAL + PC", "LOCAL + UNIVERSAL", "LOCAL", "UNIVERSAL/UT"],
	de: ["LOKAL", "UNIVERSAL", "LOKAL + PC", "LOKAL + UNIVERSAL", "LOKAL", "UNIVERSAL/UT"],
	fr: ["LOCAL", "UNIVERSEL", "LOCAL + PC", "LOCAL + UNIVERSEL", "LOCAL", "UNIV./UT"],
	es: ["LOCAL", "UNIVERSAL", "LOCAL + PC", "LOCAL + UNIVERSAL", "LOCAL", "UNIVERSAL/UT"],
	"es-mx": ["LOCAL", "UNIVERSAL", "LOCAL + PC", "LOCAL + UNIVERSAL", "LOCAL", "UNIVERSAL/UT"],
	pl: ["LOKAL", "UNIWERSALNY", "LOKAL + PC", "LOKAL + UNIWERSALNY", "LOKAL", "UNIW./UT"],
	ja: ["現地", "世界時", "現地 + PC", "現地 + 世界時", "現地", "世界時/UT"],
	it: ["LOCALE", "UNIVERSALE", "LOCALE + PC", "LOCALE + UNIVERSALE", "LOCALE", "UNIVERSALE/UT"],
	"zh-cn": ["本地", "世界时", "本地 + PC", "本地 + 世界时", "本地", "世界时/UT"],
	"pt-br": ["LOCAL", "UNIVERSAL", "LOCAL + PC", "LOCAL + UNIVERSAL", "LOCAL", "UNIVERSAL/UT"]
};
for (const code of langs) {
	const raw = readText(path.join(root, "Data/SFSE/Plugins/HorizonUI/Localization", code + ".json"));
	const flat = flatten(JSON.parse(raw), "", {});
	const w = want[code];
	expect(flat["settings.ui.local_game"] === w[0] && flat["hud.option.local_game"] === w[0], code + " local option is " + w[0]);
	expect(flat["settings.ui.universal_ut"] === w[1] && flat["hud.option.universal_ut"] === w[1], code + " universal option is " + w[1]);
	expect(flat["hud.option.local_game_pc_real"] === w[2], code + " local plus PC is " + w[2]);
	expect(flat["settings.ui.local_game_universal_ut"] === w[3] && flat["hud.option.local_game_universal_ut"] === w[3],
		code + " local plus universal is " + w[3]);
	expect(flat["hud.hud_label.local_game"] === w[4], code + " card local label is " + w[4]);
	expect(flat["hud.hud_label.universal_ut"] === w[5], code + " card UT label stays " + w[5]);
	expect(flat["settings.ui.pc_real"] && flat["hud.option.pc_real"] && flat["hud.hud_label.pc_real"], code + " PC/REAL strings stay");
	expect(String(flat["settings.details.TimeDisplay"] || "").indexOf("UT") >= 0
		&& flat["settings.line.TimeDisplay"] === flat["settings.details.TimeDisplay"]
		&& String(flat["hud.help.time_on_the_planet_card_off_local_planet_time_yo"] || "").indexOf("UT") >= 0,
		code + " help mentions UT");
	expect((raw.match(/"universal_ut"/g) || []).length === 3, code + " has the dropdown, option, and card keys");
}
const de = flatten(JSON.parse(readText(path.join(root, "Data/SFSE/Plugins/HorizonUI/Localization/de.json"))), "", {});
const fr = flatten(JSON.parse(readText(path.join(root, "Data/SFSE/Plugins/HorizonUI/Localization/fr.json"))), "", {});
const pl = flatten(JSON.parse(readText(path.join(root, "Data/SFSE/Plugins/HorizonUI/Localization/pl.json"))), "", {});
expect(de["settings.ui.local_game"] === "LOKAL" && de["hud.hud_label.local_game"] === "LOKAL", "German local labels say LOKAL");
expect(fr["settings.ui.local_game"] === "LOCAL" && fr["hud.hud_label.local_game"] === "LOCAL", "French local labels say LOCAL");
expect(pl["settings.ui.local_game"] === "LOKAL" && pl["hud.hud_label.local_game"] === "LOKAL", "Polish local labels say LOKAL");

function rowsFor(td, locOk, utOk) {
	const showUT = !locOk && utOk && (td === 1 || td === 3);
	const showLoc = (locOk && (td === 1 || td === 3 || td === 5)) || showUT;
	const showUniv = utOk && (td === 4 || td === 5);
	const showReal = td === 2 || td === 3;
	const rows = [];
	if (showLoc) rows.push(showUT ? "game" : "loc");
	if (showUniv) rows.push("ut");
	if (showReal) rows.push("real");
	return rows.join("+");
}
expect(rowsFor(0, true, true) === "", "off shows no clock");
expect(rowsFor(1, true, true) === "loc", "local planet time stays the local row");
expect(rowsFor(1, false, true) === "game", "no local day still falls back to GAME on the local row");
expect(rowsFor(2, true, true) === "real", "PC only stays the PC clock");
expect(rowsFor(3, true, true) === "loc+real", "local plus PC stays two rows");
expect(rowsFor(3, false, true) === "game+real", "local plus PC still falls back to GAME plus PC");
expect(rowsFor(4, true, true) === "ut" && rowsFor(4, false, true) === "ut", "Universal is UT only");
expect(rowsFor(4, true, false) === "", "Universal hides when the game sent no UT");
expect(rowsFor(5, true, true) === "loc+ut", "local plus Universal is the same two-row pair");
expect(rowsFor(5, false, true) === "ut", "local plus Universal shows only UT when there is no local day");
expect(rowsFor(5, true, false) === "loc", "local plus Universal keeps local time when UT is missing");

function pad2(n) { return n < 10 ? "0" + n : String(n); }
function fmtUT(hours, suffix) {
	const whole = Math.floor(hours);
	const h = ((whole % 24) + 24) % 24;
	const m = Math.floor((hours - whole) * 60);
	return pad2(h) + ":" + pad2(m) + " " + suffix;
}
expect(fmtUT(14.5, "UT") === "14:30 UT", "14.5 hours is 14:30 UT");
expect(fmtUT(0, "UT") === "00:00 UT", "midnight is 00:00 UT");
expect(fmtUT(23.999, "UT") === "23:59 UT", "the last minute of the day stays 23:59");
expect(fmtUT(1.5, "UT") === "01:30 UT", "the stored hour is already wrapped to 0-24");

const env = fnText(as, "hzOnEnvFreq");
expect(env.indexOf("fGalacticStandardTime") >= 0 && env.indexOf("ut % 24") >= 0 && env.indexOf("this.hzPpUT = nu;") >= 0,
	"UT is the game's galactic standard time, stored once");
expect((as.match(/this\.hzPpUT = /g) || []).length === 1, "only the environment update writes UT");
expect(env.indexOf("utChg") >= 0 && env.indexOf("this.hzPpLayout()") >= 0, "the card updates when the UT minute changes");
expect(env.indexOf("setInterval") < 0 && env.indexOf("ENTER_FRAME") < 0 && env.indexOf("new Date") < 0,
	"the environment update adds no timer and does not read the PC clock");

const clock = fnText(as, "hzPpClock");
const guardAt = clock.indexOf("this.hzTimeDisplay != 2 && this.hzTimeDisplay != 3");
const dateAt = clock.indexOf("new Date");
expect(guardAt >= 0 && dateAt > guardAt, "the PC clock is read only for modes 2 and 3");
expect(clock.indexOf("if(m != this.hzPpRealMin) { this.hzPpLayout(); }") >= 0, "the PC clock still lays out only when its minute changes");
expect(clock.indexOf("hzHsHoldTick") >= 0 && clock.indexOf("hzHsHoldTick") < guardAt, "the hazard hold still runs before the clock return");

const layout = fnText(as, "hzPpLayout");
expect(layout.indexOf("var showUT:Boolean = !locOk && this.hzPpUT >= 0 && (td == 1 || td == 3);") >= 0,
	"modes 1 and 3 still fall back to GAME on the local row");
expect(layout.indexOf("tf.text = this.hzFmtLocGame(uh,um,true);") >= 0, "that fallback still uses ClockFormat");
expect(layout.indexOf("tf.text = this.hzFmtLocGame(H,M,false);") >= 0, "local planet time still uses ClockFormat");
expect(layout.indexOf('this.hzPpLocL.text = this.hzL("hud.hud_label.local_game","LOCAL");') >= 0,
	"the local row label is LOCAL");
expect(layout.indexOf('lb.text = this.hzL("hud.hud_label.universal_ut","UNIVERSAL/UT");') >= 0, "the UT row is labeled UNIVERSAL/UT");
expect(as.indexOf('r - 80,21,80,8,"sb","dim",0.8,"right"') >= 0, "the local label keeps its 80 by 8 field");
expect(layout.indexOf("tf.text = this.hzFmtUT(uh,um);") >= 0, "the UT row uses the game format");
expect(layout.indexOf('uo.fs = 13; uo.size = 13; uo.face = "sb";') >= 0, "universal time is 13 px semibold");
expect(layout.indexOf('po.fs = 12; po.size = 12; po.face = "rg";') >= 0, "the PC clock returns to its 12 px field");
expect(layout.indexOf('rows.push("ut")') >= 0 && layout.indexOf("rows.length == 2 ? [17,42] : [29]") >= 0,
	"two clocks use the same full-card rows as local plus PC");
expect(layout.indexOf("setInterval") < 0 && layout.indexOf("ENTER_FRAME") < 0, "layout adds no timer");

const fmt = fnText(as, "hzFmtUT");
expect(fmt.indexOf("hzClockFmt") < 0 && fmt.indexOf('this.hzPad2(h) + ":" + this.hzPad2(m)') >= 0,
	"universal time is zero-padded 24-hour and ignores ClockFormat");
expect(fmt.indexOf("hzUtSuffix()") >= 0, "the suffix is the game's UT word");
expect(fnText(as, "hzUtSuffix").indexOf('this.hzT19Xl("$$UT")') >= 0, "the suffix asks the game for $$UT once");
expect((as.match(/hzFmtUT\(/g) || []).length === 2, "UT text is built from the layout only");

const draw = fnText(as, "hzPpDrawIcon");
expect(draw.indexOf("this.hzTimeDisplay == 1 || this.hzTimeDisplay == 3 || this.hzTimeDisplay == 5") >= 0,
	"the day arc follows local time, including local plus Universal");
expect(draw.indexOf("hzTimeDisplay == 4") < 0, "Universal alone does not add a day arc");

function pack(cm, td, clk, hdr, cjk) {
	return ((cm ? 1 : 0) | (td << 1) | (clk << 4) | (hdr << 5) | (cjk ? 64 : 0)) >>> 0;
}
const seen = new Set();
let clash = false;
for (let cm = 0; cm < 2; cm++) {
	for (let td = 0; td < 6; td++) {
		for (let clk = 0; clk < 2; clk++) {
			for (let hdr = 0; hdr < 2; hdr++) {
				for (let cjk = 0; cjk < 2; cjk++) {
					const k = pack(cm, td, clk, hdr, cjk);
					if (seen.has(k)) clash = true;
					seen.add(k);
				}
			}
		}
	}
}
expect(!clash && seen.size === 2 * 6 * 2 * 2 * 2, "modes 4 and 5 do not share a width key with clock format");
expect(layout.indexOf("this.hzClockFmt << 4") >= 0 && layout.indexOf("this.hzL10nCjk ? 64 : 0") >= 0,
	"the width key gives time display three bits");

console.log(failed ? failed + " failed" : "all " + passed + " passed");
process.exit(failed ? 1 : 0);
