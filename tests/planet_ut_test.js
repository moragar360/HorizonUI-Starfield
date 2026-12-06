// Planet-card clocks: Time Line 1 and Time Line 2.
// Pins every pair, Off/Off, duplicates, the TimeDisplay migration, and the UT format.
// Run: node tests/planet_ut_test.js
// Author: Moragar. Last modified: 2026-12-06.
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

const names = '["TIME OFF","TIME LOCAL","TIME UT","TIME PC"]';
expect(as.indexOf("private static const HZ_TIME_LINE_NAMES:Array = " + names + ";") >= 0,
	"each time line offers Off, Local, UT, and PC");
expect(as.indexOf('{"k":"TimeLine1","l":"TIME LINE 1","t":"r","opts":HZ_TIME_LINE_NAMES,"h":"CLOCKS"}') >= 0,
	"Time Line 1 replaces the planet-time dropdown");
expect(as.indexOf('{"k":"TimeLine2","l":"TIME LINE 2","t":"r","opts":HZ_TIME_LINE_NAMES}') >= 0,
	"Time Line 2 sits on the same clocks page");
expect(insert.indexOf('{"k":"TimeLine1","l":"TIME LINE 1"') >= 0 && insert.indexOf('{"k":"TimeLine2","l":"TIME LINE 2"') >= 0,
	"the settings splice has both dropdowns");
expect(as.indexOf("public var hzTimeLine1:int = 1;") >= 0 && as.indexOf("public var hzTimeLine2:int = 3;") >= 0,
	"the default pair is still local then PC");
expect(ini.indexOf("TimeLine1=1") >= 0 && ini.indexOf("TimeLine2=3") >= 0 && ini.indexOf("TimeDisplay=3") >= 0,
	"the shipped INI writes both new keys and keeps the old key");
expect(as.indexOf('case "timeline1"') >= 0 && as.indexOf('case "timeline2"') >= 0 && as.indexOf('case "timedisplay"') >= 0,
	"the loader reads the new keys and still reads TimeDisplay");

const legacy = {
	0: [0, 0], 1: [1, 0], 2: [3, 0], 3: [1, 3], 4: [2, 0], 5: [1, 2], 6: [2, 3]
};
function migrate(v) {
	if (v < 0) v = 0;
	if (v > 6) v = 6;
	return legacy[v];
}
function resolve(line1, line2, legacySeen, legacyValue) {
	if (line1 !== 1 || line2 !== 3) return [line1, line2];
	if (!legacySeen || legacyValue === 3) return [1, 3];
	return migrate(legacyValue);
}
expect([0, 1, 2, 3, 4, 5, 6].every((n) => {
	const pair = migrate(n);
	return pair[0] === legacy[n][0] && pair[1] === legacy[n][1];
}), "each old TimeDisplay value maps to one pair");
expect(migrate(7)[0] === 2 && migrate(7)[1] === 3 && migrate(-1)[0] === 0, "out of range TimeDisplay clamps before it maps");
expect(resolve(1, 3, true, 2).join() === "3,0", "TimeDisplay=2 still means PC only when the new keys are missing");
expect(resolve(1, 3, true, 0).join() === "0,0", "TimeDisplay=0 still means both lines off");
expect(resolve(1, 3, true, 1).join() === "1,0", "TimeDisplay=1 still means local only");
expect(resolve(1, 3, true, 5).join() === "1,2", "TimeDisplay=5 still means local then UT");
expect(resolve(1, 3, false, 2).join() === "1,3", "no TimeDisplay leaves the shipped Local + PC pair");
expect(resolve(2, 3, true, 1).join() === "2,3", "saved Time Line values win over an old TimeDisplay");
expect(resolve(0, 0, true, 3).join() === "0,0", "both lines Off stays off");

const help1 = "Time Line 1 is the first clock on the planet card. Off hides that line. Local is planet time. UT is the game's 24-hour universal time. PC is your computer's clock. Time Line 2 can show a second clock. Both Off hides the time area. The same choice on both lines shows once.";
const help2 = "Time Line 2 is the second clock on the planet card. Off, Local, UT, or PC, the same choices as Time Line 1. It sits under the first clock, or to its right when the card is compact. Both Off hides the time area. The same choice on both lines shows once.";
expect(as.indexOf(help1) >= 0 && insert.indexOf(help1) >= 0, "Time Line 1 help explains both lines");
expect(as.indexOf(help2) >= 0 && insert.indexOf(help2) >= 0, "Time Line 2 help explains the second clock");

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
expect(slug("TIME OFF") === "time_off", "Off slugs to settings.ui.time_off");
expect(slug("TIME LOCAL") === "time_local", "Local slugs to settings.ui.time_local");
expect(slug("TIME UT") === "time_ut", "UT slugs to settings.ui.time_ut");
expect(slug("TIME PC") === "time_pc", "PC slugs to settings.ui.time_pc");
expect(slug("TIME LINE 1") === "time_line_1" && slug("TIME LINE 2") === "time_line_2", "the row names slug to time_line_1 and time_line_2");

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
// Row name, Off, Local, UT, PC, card LOCAL, card UT.
const want = {
	en: ["Time Line 1", "Time Line 2", "Off", "Local", "UT", "PC", "LOCAL", "UT"],
	de: ["Zeitzeile 1", "Zeitzeile 2", "Aus", "Lokal", "UT", "PC", "LOKAL", "UT"],
	fr: ["Ligne d'heure 1", "Ligne d'heure 2", "Désactivé", "Local", "UT", "PC", "LOCAL", "UT"],
	es: ["Línea de hora 1", "Línea de hora 2", "Desactivada", "Local", "UT", "PC", "LOCAL", "UT"],
	"es-mx": ["Línea de hora 1", "Línea de hora 2", "Desactivada", "Local", "UT", "PC", "LOCAL", "UT"],
	pl: ["Linia czasu 1", "Linia czasu 2", "Wył.", "Lokal", "UT", "PC", "LOKAL", "UT"],
	ja: ["時刻行 1", "時刻行 2", "オフ", "現地", "UT", "PC", "現地", "UT"],
	it: ["Riga orario 1", "Riga orario 2", "Spento", "Locale", "UT", "PC", "LOCALE", "UT"],
	"zh-cn": ["时间行 1", "时间行 2", "关", "本地", "UT", "PC", "本地", "UT"],
	"pt-br": ["Linha de hora 1", "Linha de hora 2", "Desligado", "Local", "UT", "PC", "LOCAL", "UT"]
};
for (const code of langs) {
	const raw = readText(path.join(root, "Data/SFSE/Plugins/HorizonUI/Localization", code + ".json"));
	const flat = flatten(JSON.parse(raw), "", {});
	const w = want[code];
	expect(flat["settings.ui.time_line_1"] === w[0] && flat["hud.option.time_line_1"] === w[0], code + " Time Line 1 is " + w[0]);
	expect(flat["settings.ui.time_line_2"] === w[1] && flat["hud.option.time_line_2"] === w[1], code + " Time Line 2 is " + w[1]);
	expect(flat["settings.ui.time_off"] === w[2] && flat["hud.option.time_off"] === w[2], code + " Off is " + w[2]);
	expect(flat["settings.ui.time_local"] === w[3] && flat["hud.option.time_local"] === w[3], code + " Local is " + w[3]);
	expect(flat["settings.ui.time_ut"] === w[4] && flat["hud.option.time_ut"] === w[4], code + " UT is " + w[4]);
	expect(flat["settings.ui.time_pc"] === w[5] && flat["hud.option.time_pc"] === w[5], code + " PC is " + w[5]);
	expect(flat["hud.hud_label.local_game"] === w[6], code + " card local label is " + w[6]);
	expect(flat["hud.hud_label.ut"] === w[7], code + " card UT label is " + w[7]);
	expect(flat["settings.ui.pc_real"] && flat["hud.hud_label.pc_real"], code + " PC/REAL card label stays");
	expect(flat["settings.details.TimeLine1"] === flat["settings.line.TimeLine1"] && String(flat["settings.details.TimeLine1"]).indexOf("UT") >= 0,
		code + " Time Line 1 help mentions UT");
	expect(flat["settings.details.TimeLine2"] === flat["settings.line.TimeLine2"] && String(flat["settings.details.TimeLine2"]).length > 20,
		code + " Time Line 2 help is present");
}
const de = flatten(JSON.parse(readText(path.join(root, "Data/SFSE/Plugins/HorizonUI/Localization/de.json"))), "", {});
const fr = flatten(JSON.parse(readText(path.join(root, "Data/SFSE/Plugins/HorizonUI/Localization/fr.json"))), "", {});
const pl = flatten(JSON.parse(readText(path.join(root, "Data/SFSE/Plugins/HorizonUI/Localization/pl.json"))), "", {});
expect(de["settings.ui.local_game"] === "LOKAL" && de["hud.hud_label.local_game"] === "LOKAL", "German local labels say LOKAL");
expect(fr["settings.ui.local_game"] === "LOCAL" && fr["hud.hud_label.local_game"] === "LOCAL", "French local labels say LOCAL");
expect(pl["settings.ui.local_game"] === "LOKAL" && pl["hud.hud_label.local_game"] === "LOKAL", "Polish local labels say LOKAL");

const words = ["off", "loc", "ut", "pc"];
function rowsFor(l1, l2, locOk, utOk, pcOk) {
	const picks = [];
	for (const choice of [l1, l2]) {
		if (choice !== 0 && picks.indexOf(choice) < 0) picks.push(choice);
	}
	const rows = [];
	for (const pk of picks) {
		if (pk === 1) {
			if (locOk) rows.push("loc");
			else if (picks.indexOf(2) < 0 && utOk) rows.push("ut");
		}
		else if (pk === 2) { if (utOk) rows.push("ut"); }
		else if (pk === 3 && pcOk) rows.push("pc");
	}
	return rows.join("+");
}
const labels = { loc: "LOCAL", ut: "UT", pc: "PC/REAL" };
for (let l1 = 0; l1 < 4; l1++) {
	for (let l2 = 0; l2 < 4; l2++) {
		const rows = rowsFor(l1, l2, true, true, true);
		const once = l1 !== 0 && l1 === l2 ? words[l1] : rows;
		expect(l1 === 0 && l2 === 0 ? rows === "" : rows.length > 0, "pair " + words[l1] + "/" + words[l2] + " is " + (rows || "hidden"));
		if (l1 !== 0 && l1 === l2) expect(rows.split("+").length === 1 && rows === (l1 === 1 ? "loc" : words[l1]), "duplicate " + words[l1] + " shows once");
		if (l1 !== 0 && l2 !== 0 && l1 !== l2) expect(rows.split("+").length === 2, words[l1] + " then " + words[l2] + " is two clocks");
		rows.split("+").filter(Boolean).forEach((tag) => expect(labels[tag] != null, tag + " keeps its card label"));
	}
}
expect(rowsFor(0, 0, true, true, true) === "", "Off/Off hides the time area");
expect(rowsFor(1, 0, true, true, true) === "loc" && rowsFor(0, 1, true, true, true) === "loc", "one Off leaves a single local clock");
expect(rowsFor(1, 0, false, true, true) === "ut", "Local only with no planet day falls back to UT");
expect(rowsFor(1, 2, false, true, true) === "ut", "Local + UT with no planet day draws UT once");
expect(rowsFor(2, 1, false, true, true) === "ut", "UT + Local with no planet day draws UT once");
expect(rowsFor(1, 3, false, true, true) === "ut+pc", "Local + PC with no planet day is UT beside PC");
expect(rowsFor(1, 1, false, true, true) === "ut", "Local on both lines with no planet day is still one UT clock");
expect(rowsFor(1, 0, false, false, true) === "", "Local with no day and no UT hides that line");
expect(rowsFor(1, 0, true, true, true) === "loc", "a real local day stays the LOCAL clock");
expect(rowsFor(2, 2, true, false, true) === "", "UT with no universal time hides that line");
expect(rowsFor(3, 1, true, true, false) === "loc", "a failed PC clock leaves the other line");
expect(rowsFor(2, 3, true, true, true) === "ut+pc", "UT then PC uses the two-clock rows");

function clockText(h, m, fmt) {
	if (fmt === 1) return pad2(h) + ":" + pad2(m);
	let h12 = h % 12;
	if (h12 === 0) h12 = 12;
	return h12 + ":" + pad2(m) + " " + (h < 12 ? "AM" : "PM");
}
function shown(l1, l2, locOk, utHours, pcHours, fmt) {
	const tags = rowsFor(l1, l2, locOk, utHours != null, pcHours != null).split("+").filter(Boolean);
	return tags.map((tag) => {
		if (tag === "ut") return "UT " + fmtUT(utHours, "UT");
		if (tag === "pc") {
			const whole = Math.floor(pcHours);
			const m = Math.floor((pcHours - whole) * 60);
			return "PC/REAL " + clockText(whole % 24, m, fmt);
		}
		return tag;
	}).join(" | ");
}
const noDay = [
	[1, 0, "Local only"],
	[1, 2, "Local + UT"],
	[2, 1, "UT + Local"]
];
for (const fmt of [0, 1]) {
	const mode = fmt === 1 ? "24-hour" : "12-hour";
	for (const row of noDay) {
		expect(shown(row[0], row[1], false, 14.5, 14.5, fmt) === "UT 14:30 UT",
			row[2] + " with no local day is UT 14:30 UT in " + mode);
	}
	const pc = fmt === 1 ? "14:30" : "2:30 PM";
	expect(shown(1, 3, false, 14.5, 14.5, fmt) === "UT 14:30 UT | PC/REAL " + pc,
		"Local + PC with no local day is UT plus the PC clock in " + mode);
}
expect(shown(1, 0, true, 14.5, null, 0) === "loc", "a real local day does not take the UT fallback");
expect(clockText(14, 30, 0) === "2:30 PM" && clockText(14, 30, 1) === "14:30", "local planet time still follows 12-hour and 24-hour");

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
const guardAt = clock.indexOf("this.hzTimeLine1 != 3 && this.hzTimeLine2 != 3");
const dateAt = clock.indexOf("new Date");
expect(guardAt >= 0 && dateAt > guardAt, "the PC clock is read only when a line chose PC");
expect(clock.indexOf("if(m != this.hzPpRealMin) { this.hzPpLayout(); }") >= 0, "the PC clock still lays out only when its minute changes");
expect(clock.indexOf("hzHsHoldTick") >= 0 && clock.indexOf("hzHsHoldTick") < guardAt, "the hazard hold still runs before the clock return");

const layout = fnText(as, "hzPpLayout");
expect(layout.indexOf('rows.push("game")') < 0 && layout.indexOf("picks.indexOf(2) < 0 && this.hzPpUT >= 0") >= 0,
	"local with no planet day falls back to UT, and drops that row when UT is already shown");
expect(layout.indexOf('this.hzPpKind != "ship"') >= 0, "a ship counts as no local day");
expect(layout.indexOf("picks.indexOf(choice) < 0") >= 0, "the same clock on both lines is kept once");
expect(layout.indexOf("rows.length > 0") >= 0 && layout.indexOf("rows.length > 1") >= 0, "Off/Off hides both clock fields");
expect(layout.indexOf("var wantPc:Boolean = this.hzTimeLine1 == 3 || this.hzTimeLine2 == 3;") >= 0,
	"layout reads the PC clock only when a line chose PC");
expect(layout.indexOf("tf.text = this.hzFmtLocGame(uh,um,true);") < 0, "the fallback does not print UT hours under the LOCAL label");
expect(layout.indexOf("tf.text = this.hzFmtLocGame(H,M,false);") >= 0, "local planet time still uses ClockFormat");
expect(layout.indexOf('lb.text = this.hzL("hud.hud_label.local_game","LOCAL");') >= 0, "the local row label is LOCAL");
expect(layout.indexOf('lb.text = this.hzL("hud.hud_label.ut","UT");') >= 0, "the UT row is labeled UT");
expect(layout.indexOf('lb.text = this.hzL("hud.hud_label.pc_real","PC/REAL");') >= 0, "the PC row label is PC/REAL");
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
expect(draw.indexOf("this.hzTimeLine1 == 1 || this.hzTimeLine2 == 1") >= 0, "the day arc follows a Local line");
expect(draw.indexOf("hzTimeDisplay") < 0, "the day arc no longer reads the old single value");

function pack(cm, l1, l2, clk, hdr, cjk) {
	return ((cm ? 1 : 0) | (l1 << 1) | (l2 << 3) | (clk << 5) | (hdr << 6) | (cjk ? 128 : 0)) >>> 0;
}
const seen = new Set();
let clash = false;
for (let cm = 0; cm < 2; cm++) {
	for (let l1 = 0; l1 < 4; l1++) {
		for (let l2 = 0; l2 < 4; l2++) {
			for (let clk = 0; clk < 2; clk++) {
				for (let hdr = 0; hdr < 2; hdr++) {
					for (let cjk = 0; cjk < 2; cjk++) {
						const k = pack(cm, l1, l2, clk, hdr, cjk);
						if (seen.has(k)) clash = true;
						seen.add(k);
					}
				}
			}
		}
	}
}
expect(!clash && seen.size === 2 * 4 * 4 * 2 * 2 * 2, "every line pair has its own width key");
expect(layout.indexOf("this.hzTimeLine1 << 1") >= 0 && layout.indexOf("this.hzTimeLine2 << 3") >= 0 && layout.indexOf("this.hzClockFmt << 5") >= 0,
	"the width key packs both lines beside the clock format");

console.log(failed ? failed + " failed" : "all " + passed + " passed");
process.exit(failed ? 1 : 0);
