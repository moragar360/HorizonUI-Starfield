// Affliction color mode. Dynamic uses the icon suffix. Custom color uses the
// bad hex, the good hex, or the accent. Vanilla red is red for every non-sustenance chip. Nothing here is per frame.
// Run: node tests/affliction_color_test.js
// Author: Moragar. Last modified: 2026-12-14.
"use strict";
const fs = require("fs");
const path = require("path");
const root = path.resolve(__dirname, "..");
const as = fs.readFileSync(path.join(root, "actionscript", "horizon_block.as"), "utf8").replace(/\r\n/g, "\n");

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; return; }
	failed++;
	console.error("FAIL " + msg);
}
function fnText(src, name) {
	const re = new RegExp("(?:private|public) function " + name + "\\(([^)]*)\\)[^{]*\\{");
	const m = re.exec(src);
	if (!m) throw new Error("missing " + name);
	const brace = m.index + m[0].length - 1;
	let depth = 0;
	for (let p = brace; p < src.length; p++) {
		if (src[p] === "{") depth++;
		else if (src[p] === "}") { depth--; if (depth === 0) return { params: m[1], body: src.slice(brace + 1, p) }; }
	}
	throw new Error("unbalanced " + name);
}
function asToJs(body) {
	return body
		.replace(/var (\w+):[\w.*]+/g, "let $1")
		.replace(/ as [A-Za-z0-9_.]+/g, "");
}
const PRE = "function uint(n){return Number(n)>>>0;} function int(n){return Math.trunc(Number(n));}\n";
global.HZ_RED = 0xFF5B5B;
global.HZ_GREEN = 0x5EE3A1;
global.HZ_AMB = 0xF2A93B;
function compile(name) {
	const f = fnText(as, name);
	const params = [];
	for (const raw of f.params.split(",")) {
		const p = raw.trim();
		if (!p) continue;
		params.push(p.split(":")[0].split("=")[0].trim());
	}
	return new Function(...params, PRE + asToJs(f.body));
}

const host = {
	hzAfColMode: 0,
	hzAfColHex: -1,
	hzAfColGood: -1,
	hzAfSusCol: 0,
	hzAfSusHex: -1,
	hzAfSoak: 0.4,
	hzAccentChoice: 4,
	hzAccentHex: 0x112233,
	hzAccentOf: function () { return 0x112233; },
	hzAfIsSust: function (o) {
		if (!o || o.env || o.ow) return false;
		const k = o.kind != null ? String(o.kind) : "";
		if (k === "food" || k === "drink") return true;
		const n = String(o.name || "").toLowerCase();
		return n === "hydrated" || n === "fed" || n === "dehydrated" || n === "malnourished";
	}
};
host.hzParseHex = compile("hzParseHex");
host.hzAfHexKeep = compile("hzAfHexKeep");
host.hzAfChipCol = compile("hzAfChipCol");
host.hzAfColHexTake = compile("hzAfColHexTake");
host.hzAfColGoodTake = compile("hzAfColGoodTake");
host.hzAfSusHexTake = compile("hzAfSusHexTake");
for (const k of Object.keys(host)) if (typeof host[k] === "function") host[k] = host[k].bind(host);

const pos = { pos: true, env: false, ow: false };
const neg = { pos: false, env: false, ow: false };
const env = { pos: false, env: true, ow: false };
const ow = { pos: false, env: false, ow: true };
expect(host.hzAfChipCol(pos) === 0x5EE3A1, "dynamic: a _Positive benefit is green");
expect(host.hzAfChipCol(neg) === 0xFF5B5B, "dynamic: an injury is red");
expect(host.hzAfChipCol(env) === 0xF2A93B, "dynamic: a mild environmental hazard is amber");
host.hzAfSoak = 0.8;
expect(host.hzAfChipCol(env) === 0xFF5B5B, "dynamic: a heavy environmental hazard is red");
expect(host.hzAfChipCol(ow) === 0xF2A93B, "dynamic: overweight is amber");
host.hzAfColMode = 2;
expect(host.hzAfChipCol(pos) === 0xFF5B5B && host.hzAfChipCol(env) === 0xFF5B5B, "vanilla red paints a benefit and a hazard red");
host.hzAfColMode = 1;
host.hzAfColHex = -1;
host.hzAfColGood = -1;
expect(host.hzAfChipCol(neg) === 0x112233, "custom color with an empty bad hex uses the accent");
host.hzAfColHexTake("#FF8800");
expect(host.hzAfColHex === 0xFF8800 && host.hzAfChipCol(pos) === 0xFF8800, "an empty good color keeps the saved bad color on a benefit");
host.hzAfColGoodTake("#44CC88");
expect(host.hzAfChipCol(pos) === 0x44CC88 && host.hzAfChipCol(neg) === 0xFF8800 && host.hzAfChipCol(env) === 0xFF8800, "custom color splits a benefit from an injury and a hazard");
const sust = { pos: true, env: false, ow: false, kind: "drink", name: "Hydrated" };
const thirst = { pos: false, env: false, ow: false, kind: "drink", name: "Dehydrated" };
expect(host.hzAfChipCol(sust) === 0x5EE3A1 && host.hzAfChipCol(thirst) === 0xFF5B5B, "sustenance stays dynamic green and red while afflictions are custom");
host.hzAfSusCol = 1;
host.hzAfSusHex = -1;
expect(host.hzAfChipCol(sust) === 0x112233 && host.hzAfChipCol(thirst) === 0x112233, "custom sustenance uses one color, or the accent when the hex is empty");
host.hzAfSusHexTake("#3DDCFF");
expect(host.hzAfSusHex === 0x3DDCFF && host.hzAfChipCol(sust) === 0x3DDCFF && host.hzAfChipCol(neg) === 0xFF8800, "the sustenance color does not change an injury");
host.hzAfSusCol = 0;
expect(host.hzAccentHex === 0x112233, "the affliction hex does not change the HUD accent");
host.hzAfColHexTake("#GG0000");
expect(host.hzAfColHex === 0xFF8800, "an invalid affliction hex keeps the last good color");
host.hzAfColHexTake("  ");
expect(host.hzAfColHex === -1, "an empty affliction hex clears back to the accent");

const lay = fnText(as, "hzAfLayoutChips").body;
expect(lay.indexOf("ENTER_FRAME") < 0 && lay.indexOf("setInterval") < 0, "chip layout is not a frame poll");
expect(lay.indexOf('this.hzUExposure + " " + Math.round(this.hzAfSoak * 100) + "%"') >= 0, "exposure percent text is the stored soak");
expect(lay.indexOf("if(this.hzAfSoak > 0.005)") >= 0 && lay.indexOf("bw * this.hzAfSoak") >= 0, "the bar fill width is the soak, and a zero soak draws no fill");
expect(fnText(as, "hzAfBarTop").body.indexOf("hzAfSoak") < 0, "bar placement does not read or write the soak");
expect(fnText(as, "hzAfSetEnv").body.indexOf("this.hzAfSoak = isNaN(soak) ? 0 : Math.max(0,Math.min(1,soak))") >= 0, "soak is the game value, clamped from 0 to 1");
expect(fnText(as, "hzSetLive").body.indexOf("AfflictionColorMode") >= 0 && fnText(as, "hzSetLive").body.indexOf("hzAfColHexTake") >= 0, "OK and live apply store the mode and the hex");
expect(as.indexOf('{"k":"AfflictionColorMode"') >= 0 && as.indexOf('{"k":"AfflictionColorHex"') >= 0 && as.indexOf('{"k":"AfflictionColorGoodHex"') >= 0 && as.indexOf('{"k":"AfflictionSustenanceColor"') >= 0 && as.indexOf('"CUSTOM COLOR"') >= 0 && as.indexOf('"DEBUFF COLOR"') >= 0 && as.indexOf('"BUFF COLOR"') >= 0 && as.indexOf('"BAD COLOR"') < 0 && as.indexOf('"GOOD COLOR"') < 0, "F11 has custom color, debuff color, buff color, and sustenance color");
expect(as.indexOf("hzAfColPeek") >= 0 && fnText(as, "hz51PvCard").body.indexOf("hzAfChipCol") >= 0, "the live preview paints the pending colors");

// The Sustenance list is the same choice the color rows name Buff and Debuff.
// A leftover Good/Bad option, in the movie or in any of the ten languages, fails here.
const insert = fs.readFileSync(path.join(root, "actionscript", "hz51_insert.as"), "utf8");
const ini = fs.readFileSync(path.join(root, "Interface", "HorizonUI", "HorizonUI.default.ini"), "utf8");
expect(as.indexOf('"BUFF & DEBUFF"') >= 0 && insert.indexOf('"BUFF & DEBUFF"') >= 0, "the Sustenance list says BUFF & DEBUFF");
expect(as.indexOf("GOOD & BAD") < 0 && insert.indexOf("GOOD & BAD") < 0, "the movie no longer offers GOOD & BAD");
expect(as.indexOf("Good and bad shows") < 0 && insert.indexOf("Good and bad shows") < 0, "the Sustenance help no longer says Good and bad");
expect(ini.indexOf("0 buff and debuff") >= 0 && ini.indexOf("0 good and bad") < 0, "the default.ini comment names buff and debuff");
const sustOpt = {
	en: "BUFF & DEBUFF",
	de: "BUFF & DEBUFF",
	fr: "BUFF ET DEBUFF",
	es: "BUFF Y DEBUFF",
	"es-mx": "BUFF Y DEBUFF",
	it: "BUFF E DEBUFF",
	"pt-br": "BUFF E DEBUFF",
	pl: "BUFF I DEBUFF",
	ja: "バフとデバフ",
	"zh-cn": "增益和减益",
};
const oldOpt = ["GOOD & BAD", "GUT & SCHLECHT", "BON ET MAUVAIS", "BUENO Y MALO", "BENE E MALE", "BOM E RUIM", "DOBRE I ZŁE", "良いと悪い", "好坏都显示"];
for (const code of Object.keys(sustOpt)) {
	const table = JSON.parse(fs.readFileSync(path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization", code + ".json"), "utf8"));
	const flat = JSON.stringify(table);
	expect(table.hud.option.buff_debuff === sustOpt[code] && table.hud.hud_label.buff_debuff === sustOpt[code], code + " Sustenance option is " + sustOpt[code]);
	expect(flat.indexOf('"good_bad"') < 0, code + " has no leftover good_bad key");
	for (const old of oldOpt) expect(flat.indexOf(old) < 0, code + " does not still say " + old);
}

function sustOrder(src) {
	const re = /\{"k":"(AfflictionSustenance|AfflictionSustenanceColor|AfflictionSustenanceColorHex|AfflictionColorMode)"/g;
	const hits = [];
	let m;
	while ((m = re.exec(src))) hits.push(m[1]);
	return hits.join(",");
}
const wantOrder = "AfflictionSustenance,AfflictionSustenanceColor,AfflictionSustenanceColorHex,AfflictionColorMode,AfflictionSustenance,AfflictionSustenanceColor,AfflictionSustenanceColorHex,AfflictionColorMode";
expect(sustOrder(as) === wantOrder && sustOrder(insert) === wantOrder, "Sustenance color sits directly under Sustenance, ahead of Affliction color");

if (failed) { console.error(failed + " FAILED"); process.exit(1); }
console.log("affliction_color_test passed (" + passed + ")");
