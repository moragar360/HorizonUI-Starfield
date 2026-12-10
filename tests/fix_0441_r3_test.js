// 0.44.1 round 3: S-A all shipped languages' verbs are in the lists (a game-language
// prompt still matches when Horizon's Language setting differs); S-B typographic
// apostrophes fold to ASCII. The generated HZ_TG_VERB_* constants stay in sync with
// the language tables. HZ_FIX_REV=<rev> reads the AS from that revision (the blocks
// fail there). Run: node tests/fix_0441_r3_test.js
// Author: Moragar. Last modified: 2026-12-06.
"use strict";

const fs = require("fs");
const path = require("path");
const cp = require("child_process");
const R = require("./lib/r3");
const verbs = require("../tools/build_target_verbs.js");

const root = R.root;
const REV = process.env.HZ_FIX_REV || "";
function src(rel) {
	if (REV) return cp.execFileSync("git", ["show", REV + ":" + rel], { cwd: root, encoding: "utf8", maxBuffer: 1 << 27 }).replace(/\r\n/g, "\n");
	return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n");
}
const RAW = src("actionscript/horizon_block.as");
const AS = R.stripComments(RAW);
const expect = R.expect;
function constOf(n) { const m = AS.match(new RegExp("const " + n + ":(?:String|Number|Array|Boolean) = ([^;]*);")); return m ? eval(m[1]) : undefined; }
function body(n) { const f = R.fnText(AS, n); return f ? f.body : ""; }
function block(name, fn) { try { fn(); } catch (e) { expect(false, name + ": threw " + String(e && e.message || e).split("\n")[0]); } }

const LOC = path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization");
const LANGS = verbs.LANGS;
const TYPES = { ship: "ship", vehicle: "vehicle", person: "person", box: "container", take: "item", terminal: "terminal" };
function flat(o, pre, out) { for (const k of Object.keys(o)) { const v = o[k]; if (v && typeof v === "object") flat(v, pre + k + ".", out); else out[pre + k] = String(v); } return out; }
const en = flat(JSON.parse(fs.readFileSync(path.join(LOC, "en.json"), "utf8")), "", {});
function table(lang) { return Object.assign({}, en, flat(JSON.parse(fs.readFileSync(path.join(LOC, lang + ".json"), "utf8")), "", {})); }
const title = (w) => w.charAt(0) + w.slice(1).toLowerCase();
const btn = (t) => ({ bVisible: true, bEnabled: true, sTextPressAndRelease: t, sTextHold: "" });
const act = (b) => ({ bShowRolloverActivation: true, uMode: 0, aButtons: b, uDoorIcon: 0 });

function mkHost(tab) {
	const h = R.baseHost({
		HZ_TG_CTX_PERSON: constOf("HZ_TG_CTX_PERSON"), HZ_TG_CTX_SHIP: constOf("HZ_TG_CTX_SHIP"), HZ_TG_CTX_BOX: constOf("HZ_TG_CTX_BOX"), HZ_TG_CTX_VEHICLE: constOf("HZ_TG_CTX_VEHICLE"),
		HZ_TG_CTX_TAKE: constOf("HZ_TG_CTX_TAKE"), HZ_TG_CTX_TERMINAL: constOf("HZ_TG_CTX_TERMINAL"),
		HZ_TG_VERB_SHIP: constOf("HZ_TG_VERB_SHIP") || constOf("HZ_TG_CTX_SHIP"), HZ_TG_VERB_VEHICLE: constOf("HZ_TG_VERB_VEHICLE") || constOf("HZ_TG_CTX_VEHICLE"),
		HZ_TG_VERB_PERSON: constOf("HZ_TG_VERB_PERSON") || constOf("HZ_TG_CTX_PERSON"), HZ_TG_VERB_BOX: constOf("HZ_TG_VERB_BOX") || constOf("HZ_TG_CTX_BOX"),
		HZ_TG_VERB_TAKE: constOf("HZ_TG_VERB_TAKE") || constOf("HZ_TG_CTX_TAKE"), HZ_TG_VERB_TERMINAL: constOf("HZ_TG_VERB_TERMINAL") || constOf("HZ_TG_CTX_TERMINAL"),
		HZ_TG_VERB_DOOR: constOf("HZ_TG_VERB_DOOR") || "|CLOSE|",
		hzTgVSh: constOf("HZ_TG_CTX_SHIP"), hzTgVVe: constOf("HZ_TG_CTX_VEHICLE"), hzTgVPe: constOf("HZ_TG_CTX_PERSON"),
		hzTgVBx: constOf("HZ_TG_CTX_BOX"), hzTgVTk: constOf("HZ_TG_CTX_TAKE"), hzTgVTe: constOf("HZ_TG_CTX_TERMINAL"),
		hzTgVDo: constOf("HZ_TG_VERB_DOOR") || "|CLOSE|",
		hzTgCtxScanR: null, hzTgCtxPay: "stamp", hzL10n: tab || null
	});
	for (const n of ["hzL", "hzTgCtxLiveOf", "hzTgCtxLockText", "hzTgCtxVerb", "hzTgCtxVerbFlag", "hzTgCtxVerbHit", "hzTgCtxScan", "hzTgCtxPick"]) {
		if (R.fnText(AS, n)) R.bind(h, AS, n);
	}
	if (R.fnText(AS, "hzTgApos")) R.bind(h, AS, "hzTgApos");
	else h.hzTgApos = function (x) { return x; };
	if (R.fnText(AS, "hzTgVerbMerge")) { R.bind(h, AS, "hzTgVerbMerge"); R.bind(h, AS, "hzTgVerbBuild"); }
	else { h.hzTgVerbBuild = function () {}; h.hzTgVerbMerge = function () {}; }
	return h;
}

block("S-A generated lists stay in sync", () => {
	expect(!!R.fnText(AS, "hzTgVerbBuild") && /HZ_TG_VERB_SHIP/.test(body("hzTgVerbBuild")), "S-A: hzTgVerbBuild merges the generated all-language lists");
	const live = verbs.unionFrom(root, RAW);
	const got = verbs.extract(RAW);
	expect(!!got, "S-A: the generated HZ_TG_VERB_* constants are present");
	const bad = verbs.KEYS.filter((k) => !got || got[k] !== live[k]);
	expect(bad.length === 0, "S-A: HZ_TG_VERB_* matches the union of the English lists and all 10 language tables" + (bad.length ? " (stale " + bad.join(",") + ")" : ""));
	const i0 = RAW.indexOf(verbs.START), i1 = RAW.indexOf(verbs.END);
	expect(i0 >= 0 && i1 > i0 && !/[^\n\x20-\x7E]/.test(RAW.slice(i0, i1)), "S-A: the generated block is ASCII (non-ASCII stored as \\u escapes)");
	expect(/this\.hzTgVerbMerge\(HZ_TG_VERB_SHIP,"ship"\)/.test(body("hzTgVerbBuild")), "S-A: the build starts from the all-language ship list, not the English-only const");
});

block("S-A game language differs from Horizon language", () => {
	// representative pairs: Horizon table vs a different game language's verbs
	const pairs = [
		["en", "de"], ["en", "fr"], ["en", "ja"], ["en", "zh-cn"], ["en", "pl"],
		["de", "fr"], ["fr", "es"], ["es", "it"], ["it", "pt-br"], ["pt-br", "de"],
		["ja", "en"], ["zh-cn", "es-mx"], ["pl", "ja"], ["es-mx", "fr"]
	];
	for (const [hz, game] of pairs) {
		const h = mkHost(table(hz));
		h.hzTgVerbBuild();
		let bad = "";
		let n = 0;
		const t = table(game);
		for (const type of Object.keys(TYPES)) {
			for (const w of String(t["hud.target_verb." + type] || "").split("|")) {
				if (!w) continue;
				n++;
				const p = h.hzTgCtxPick(act([btn(title(w))]), false);
				if (p !== TYPES[type]) bad = bad || (hz + " HUD / " + game + " game: '" + w + "' (" + type + ") -> " + p);
			}
		}
		expect(!bad && n > 10, "S-A: Horizon " + hz + " still matches " + game + " game verbs (" + n + ")" + (bad ? " -- " + bad : ""));
	}
});

block("S-A every language vs English Horizon table", () => {
	const h = mkHost(table("en"));
	h.hzTgVerbBuild();
	let bad = "", n = 0;
	for (const lang of LANGS) {
		const t = table(lang);
		for (const type of Object.keys(TYPES)) {
			for (const w of String(t["hud.target_verb." + type] || "").split("|")) {
				if (!w) continue;
				n++;
				const p = h.hzTgCtxPick(act([btn(w)]), false);
				if (p !== TYPES[type]) bad = bad || (lang + " '" + w + "' (" + type + ") -> " + p);
			}
		}
	}
	expect(!bad && n > 80, "S-A: with the English table loaded, every language's verbs still pick the right type (" + n + ")" + (bad ? " -- " + bad : ""));
});

block("S-B typographic apostrophes", () => {
	const h = mkHost(table("en"));
	h.hzTgVerbBuild();
	const typo = "S\u2019ASSEOIR";      // typographic right single quotation mark
	const typoCase = "S\u2019asseoir";
	const mod = "S\u02BCASSEOIR";       // modifier letter apostrophe
	const ascii = "S'ASSEOIR";
	expect(h.hzTgCtxPick(act([btn(ascii)]), false) === "terminal", "S-B: the ASCII form S'ASSEOIR is a terminal verb");
	expect(h.hzTgCtxPick(act([btn(typo)]), false) === "terminal", "S-B: U+2019 S'ASSEOIR is a terminal verb");
	expect(h.hzTgCtxPick(act([btn(typoCase)]), false) === "terminal", "S-B: mixed-case U+2019 S'asseoir is a terminal verb");
	expect(h.hzTgCtxPick(act([btn(mod)]), false) === "terminal", "S-B: U+02BC S'ASSEOIR is a terminal verb");
	expect(h.hzTgApos(typo) === ascii && h.hzTgApos(mod) === ascii, "S-B: hzTgApos folds both typographic marks to the ASCII apostrophe");
	const folded = h.hzTgVerbMerge("|Z\u2019QQ|","nonesuch");
	expect(folded.indexOf("|Z'QQ|") >= 0 && folded.indexOf("\u2019") < 0, "S-B: a typographic apostrophe in the starting list is stored as the ASCII mark");
	expect(h.hzTgCtxVerb(typo) === ascii && h.hzTgCtxVerb(mod) === ascii, "S-B: hzTgCtxVerb returns the ASCII form");
	// list-build side: a typographic-only extra word in the loaded table matches the ASCII incoming form
	const extra = mkHost(Object.assign({}, table("en"), { "hud.target_verb.ship": "X\u2019YZZ" }));
	extra.hzTgVerbBuild();
	expect(extra.hzTgVSh.indexOf("|X'YZZ|") >= 0 && extra.hzTgVSh.indexOf("X\u2019YZZ") < 0, "S-B: the list build stores the ASCII form of a typographic word from the table");
	expect(extra.hzTgCtxPick(act([btn("X'YZZ")]), false) === "ship" && extra.hzTgCtxPick(act([btn("X\u2019YZZ")]), false) === "ship", "S-B: a typographic table word matches both incoming forms");
	expect(!/RegExp|new RegExp|\.replace\(\//.test(body("hzTgApos") + body("hzTgCtxVerb")), "S-B: apostrophe folding uses indexOf / split-join, not a per-hover regex");
});

block("S-A/S-B hover path builds nothing", () => {
	const h = mkHost(table("en"));
	let merges = 0, builds = 0;
	const realB = h.hzTgVerbBuild, realM = h.hzTgVerbMerge;
	h.hzTgVerbBuild = function () { builds++; return realB.apply(this, arguments); };
	h.hzTgVerbMerge = function () { merges++; return realM.apply(this, arguments); };
	h.hzTgVerbBuild();
	const m0 = merges, b0 = builds;
	const sample = ["Reden", "Parler", "Fliegen", "S'ASSEOIR", "S\u2019ASSEOIR", "Talk", "Drive", "\u4e57\u308b", "Foo"];
	for (let i = 0; i < 5000; i++) h.hzTgCtxPick(act([btn(sample[i % sample.length])]), i % 7 === 0);
	expect(builds === b0 && merges === m0, "S-A/S-B: 5000 hover picks build nothing (merges " + merges + ", all at the language change)");
	const flag = body("hzTgCtxVerbFlag") + body("hzTgCtxVerbHit") + body("hzTgCtxScan") + body("hzTgCtxPick");
	expect(!/hzTgVerbMerge|hzTgVerbBuild|hzL\(|hzTgApos\(/.test(flag), "S-A/S-B: the hover flag/scan/pick path calls no list building and no table lookup");
});

R.finish("fix_0441_r3");
