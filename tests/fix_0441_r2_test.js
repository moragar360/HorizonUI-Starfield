// 0.44.1 round 2: M-1 the hover icon matches the game's verbs in every language (generic for a verb no list knows),
// S-3 a bare ENTER is not a vehicle verb. (S-2, the distance column width, is in tests/quest_wrap_test.js.)
// Runs the production AS bodies on mock hosts and reads the real language tables. HZ_FIX_REV=<rev> reads the AS from
// that git revision (the blocks fail there). Run: node tests/fix_0441_r2_test.js
// Author: Moragar. Last modified: 2026-12-06.
"use strict";

const fs = require("fs");
const path = require("path");
const cp = require("child_process");
const R = require("./lib/r3");

const root = R.root;
const REV = process.env.HZ_FIX_REV || "";
function src(rel) {
	if (REV) return cp.execFileSync("git", ["show", REV + ":" + rel], { cwd: root, encoding: "utf8", maxBuffer: 1 << 27 }).replace(/\r\n/g, "\n");
	return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n");
}
const AS = R.stripComments(src("actionscript/horizon_block.as"));
const expect = R.expect;
function constOf(n) { const m = AS.match(new RegExp("const " + n + ":(?:String|Number|Array|Boolean) = ([^;]*);")); return m ? eval(m[1]) : undefined; }
function body(n) { const f = R.fnText(AS, n); return f ? f.body : ""; }
function block(name, fn) { try { fn(); } catch (e) { expect(false, name + ": threw " + String(e && e.message || e).split("\n")[0]); } }

const LOC = path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization");
const LANGS = ["en", "de", "fr", "es", "es-mx", "it", "ja", "pl", "pt-br", "zh-cn"];
function flat(o, pre, out) { for (const k of Object.keys(o)) { const v = o[k]; if (v && typeof v === "object") flat(v, pre + k + ".", out); else out[pre + k] = String(v); } return out; }
const en = flat(JSON.parse(fs.readFileSync(path.join(LOC, "en.json"), "utf8")), "", {});
function table(lang) { return Object.assign({}, en, flat(JSON.parse(fs.readFileSync(path.join(LOC, lang + ".json"), "utf8")), "", {})); }   // English, then the overlay (as the DLL sends it)

// type -> [list key, the pick the icon must make]
const TYPES = { ship: "ship", vehicle: "vehicle", person: "person", box: "container", take: "item", terminal: "terminal" };

function mkHost(tab) {
	const h = R.baseHost({
		HZ_TG_CTX_PERSON: constOf("HZ_TG_CTX_PERSON"), HZ_TG_CTX_SHIP: constOf("HZ_TG_CTX_SHIP"), HZ_TG_CTX_BOX: constOf("HZ_TG_CTX_BOX"), HZ_TG_CTX_VEHICLE: constOf("HZ_TG_CTX_VEHICLE"),
		HZ_TG_CTX_TAKE: constOf("HZ_TG_CTX_TAKE"), HZ_TG_CTX_TERMINAL: constOf("HZ_TG_CTX_TERMINAL"),
		HZ_TG_VERB_SHIP: constOf("HZ_TG_VERB_SHIP") || constOf("HZ_TG_CTX_SHIP"), HZ_TG_VERB_VEHICLE: constOf("HZ_TG_VERB_VEHICLE") || constOf("HZ_TG_CTX_VEHICLE"),
		HZ_TG_VERB_PERSON: constOf("HZ_TG_VERB_PERSON") || constOf("HZ_TG_CTX_PERSON"), HZ_TG_VERB_BOX: constOf("HZ_TG_VERB_BOX") || constOf("HZ_TG_CTX_BOX"),
		HZ_TG_VERB_TAKE: constOf("HZ_TG_VERB_TAKE") || constOf("HZ_TG_CTX_TAKE"), HZ_TG_VERB_TERMINAL: constOf("HZ_TG_VERB_TERMINAL") || constOf("HZ_TG_CTX_TERMINAL"),
		HZ_TG_VERB_DOOR: constOf("HZ_TG_VERB_DOOR") || "|CLOSE|",
		hzTgVSh: constOf("HZ_TG_CTX_SHIP"), hzTgVVe: constOf("HZ_TG_CTX_VEHICLE"), hzTgVPe: constOf("HZ_TG_CTX_PERSON"), hzTgVBx: constOf("HZ_TG_CTX_BOX"), hzTgVTk: constOf("HZ_TG_CTX_TAKE"), hzTgVTe: constOf("HZ_TG_CTX_TERMINAL"),
		hzTgVDo: constOf("HZ_TG_VERB_DOOR") || "|CLOSE|",
		hzTgCtxScanR: null, hzTgCtxPay: "stamp", hzL10n: tab || null, builds: 0,
	});
	for (const n of ["hzL", "hzTgCtxLiveOf", "hzTgCtxLockText", "hzTgCtxVerb", "hzTgCtxVerbFlag", "hzTgCtxVerbHit", "hzTgCtxScan", "hzTgCtxPick"]) R.bind(h, AS, n);
	if (R.fnText(AS, "hzTgApos")) R.bind(h, AS, "hzTgApos");
	else h.hzTgApos = function (x) { return x; };
	if (R.fnText(AS, "hzTgVerbMerge")) { R.bind(h, AS, "hzTgVerbMerge"); R.bind(h, AS, "hzTgVerbBuild"); }
	else { h.hzTgVerbBuild = function () {}; h.hzTgVerbMerge = function () {}; }   // a revision before round 2 has no lists to build
	return h;
}
const btn = (t) => ({ bVisible: true, bEnabled: true, sTextPressAndRelease: t, sTextHold: "" });
const act = (b) => ({ bShowRolloverActivation: true, uMode: 0, aButtons: b, uDoorIcon: 0 });
const title = (w) => w.charAt(0) + w.slice(1).toLowerCase();   // the game's own casing: "Reden", "Öffnen"

block("M-1 tables", () => {
	for (const lang of LANGS) {
		const t = table(lang);
		const miss = Object.keys(TYPES).filter((k) => !(t["hud.target_verb." + k] && t["hud.target_verb." + k].length));
		expect(miss.length === 0, "M-1: " + lang + " has hud.target_verb for every type" + (miss.length ? " (missing " + miss.join(",") + ")" : ""));
	}
});

block("M-1 per language", () => {
	for (const lang of LANGS) {
		const t = table(lang);
		const h = mkHost(t);
		h.hzTgVerbBuild();
		let bad = "", n = 0;
		for (const type of Object.keys(TYPES)) {
			for (const w of t["hud.target_verb." + type].split("|")) {
				for (const text of [title(w), w, "$" + w]) {
					if (text.charAt(0) === "$" && lang !== "en") continue;   // $ keys are English tokens
					n++;
					const p = h.hzTgCtxPick(act([btn(text)]), false);
					if (p !== TYPES[type]) bad = bad || (lang + ": '" + text + "' (" + type + ") -> " + p);
				}
			}
		}
		expect(!bad && n > 20, "M-1: " + lang + " (" + n + " forms): each localized verb picks its own type, never generic" + (bad ? " -- " + bad : ""));
	}
});

block("M-1 english and $ keys in every language", () => {
	const cases = [["Board", "ship"], ["$Board", "ship"], ["Drive", "vehicle"], ["$Drive", "vehicle"], ["Talk", "person"], ["$TRADE", "person"], ["Take", "item"], ["Open", "container"], ["Activate", "terminal"], ["$Use", "terminal"], ["Sit", "terminal"]];
	for (const lang of LANGS) {
		const h = mkHost(table(lang)); h.hzTgVerbBuild();
		const bad = cases.filter(([v, want]) => h.hzTgCtxPick(act([btn(v)]), false) !== want).map((c) => c[0]);
		expect(bad.length === 0, "M-1: " + lang + " still matches the English verbs and $ keys" + (bad.length ? " -- " + bad.join(",") : ""));
	}
});

block("M-1 german vanilla prompts", () => {
	const h = mkHost(table("de")); h.hzTgVerbBuild();
	const want = { "Reden": "person", "Einsteigen": "ship", "Fliegen": "vehicle", "Nehmen": "item", "Alles nehmen": "container", "Benutzen": "terminal", "Hinsetzen": "terminal", "Schlafen": "terminal" };
	const bad = Object.keys(want).filter((v) => h.hzTgCtxPick(act([btn(v)]), false) !== want[v]);
	expect(bad.length === 0, "M-1: German game prompts pick the right icon" + (bad.length ? " -- " + bad.join(",") : ""));
	const g = ["Ernten", "Bioscan", "", "Foo"].filter((v) => h.hzTgCtxPick(act([btn(v)]), false) !== "generic");
	expect(g.length === 0, "M-1: a verb no list knows (and an empty one) is generic, not terminal" + (g.length ? " -- " + g.join(",") : ""));
});

block("M-1 vehicle and terminal never generic", () => {
	for (const lang of LANGS) {
		const t = table(lang); const h = mkHost(t); h.hzTgVerbBuild();
		let bad = "";
		for (const type of ["vehicle", "terminal"]) for (const w of t["hud.target_verb." + type].split("|")) { const p = h.hzTgCtxPick(act([btn(title(w))]), false); if (p !== TYPES[type] || p === "generic") bad = bad || (lang + " " + w + " -> " + p); }
		expect(!bad, "M-1: " + lang + ": a vehicle or terminal verb never resolves to generic" + (bad ? " -- " + bad : ""));
	}
});

block("M-1 lists built once", () => {
	const h = mkHost(table("de"));
	let calls = 0; const real = h.hzTgVerbBuild; h.hzTgVerbBuild = function () { calls++; return real.apply(this, arguments); };
	const mergeReal = h.hzTgVerbMerge; let merges = 0; h.hzTgVerbMerge = function () { merges++; return mergeReal.apply(this, arguments); };
	h.hzTgVerbBuild();
	const m0 = merges;
	const verbs = ["Reden", "Einsteigen", "Fliegen", "Nehmen", "Öffnen", "Benutzen", "Foo", "Talk", "Drive"];
	for (let i = 0; i < 5000; i++) h.hzTgCtxPick(act([btn(verbs[i % verbs.length])]), i % 7 === 0);
	expect(calls === 1 && merges === m0, "M-1: 5000 hover picks build nothing (the lists are cached; " + merges + " merges, all at the language change)");
	const flag = body("hzTgCtxVerbFlag") + body("hzTgCtxVerbHit") + body("hzTgCtxScan") + body("hzTgCtxPick");
	expect(!/hzTgVerbMerge|hzTgVerbBuild|hzL\(|split\(|toUpperCase\(\)\s*\+|\.concat\(/.test(flag.replace(/this\.hzTgCtxVerb\(/g, "")), "M-1: the hover path calls no list building, no table lookup, no split");
	const set = body("hzSetL10n");
	expect(set.indexOf("hzTgVerbBuild()") > set.indexOf("this.hzL10n = tab") && set.indexOf("hzTgVerbBuild()") < set.indexOf("hzL10nDropCjk()"), "M-1: hzSetL10n rebuilds the lists once, after the table is stored and before the CJK drop");
	expect((AS.match(/this\.hzTgVerbBuild\(\)/g) || []).length === 1, "M-1: the lists have exactly one build site (the language change)");
	// a language change swaps the words
	const a = mkHost(table("de")); a.hzTgVerbBuild();
	expect(a.hzTgCtxPick(act([btn("Reden")]), false) === "person", "M-1: German list after a German table");
	a.hzL10n = table("fr"); a.hzTgVerbBuild();
	expect(a.hzTgCtxPick(act([btn("Parler")]), false) === "person" && a.hzTgCtxPick(act([btn("Reden")]), false) === "person", "M-1: a language change rebuilds and keeps every language's verbs (French and German both match)");
	expect(a.hzTgCtxPay === null, "M-1: a language change clears the payload stamp so the shown prompt picks again");
});

block("M-1 generic type", () => {
	expect(constOf("HZ_TG_CTX_KEYS").indexOf("generic") >= 0 && constOf("HZ_TG_CTX_KINDS").indexOf("ctxGeneric") >= 0, "M-1: generic is a cached sprite type");
	expect(constOf("HZ_TG_CTX_GENERIC_ICON") === true, "M-1: the generic look defaults to the neutral disc (one constant)");
	expect(!/"terminal"/.test(body("hzTgCtxApply")), "M-1: the empty-kind fallback is no longer the terminal");
	// the one-line switch: false draws nothing for generic
	const sp = () => { const s = { parent: null, kids: [], visible: true, x: 0, y: 0 }; s.graphics = { clear() {}, beginFill() {}, endFill() {}, drawRect() {}, drawCircle() {}, drawRoundRect() {}, moveTo() {}, lineTo() {}, curveTo() {}, lineStyle() {} }; Object.defineProperty(s, "numChildren", { get() { return s.kids.length; } }); s.addChild = (k) => { k.parent = s; s.kids.push(k); return k; }; s.getChildAt = (i) => s.kids[i]; return s; };
	for (const flag of [true, false]) {
		const h = R.baseHost({ HZ_TG_CTX_S: 18, HZ_TG_CTX_KINDS: constOf("HZ_TG_CTX_KINDS"), HZ_TG_CTX_KEYS: constOf("HZ_TG_CTX_KEYS"), HZ_TG_CTX_GENERIC_ICON: flag, HZ_ACCENT: 0xffffff,
			hzTgCtx: null, hzTgCtxIc: null, hzTgCtxOn: true, hzTgCtxKind: "", hzTgCtxShown: "", hzTgCtxLive: false, hzShowTarget: true, hzIcons: [], hzT19Sig: "sig", hzIconCol: (c) => c, NewSprite: function () { return sp(); } });
		h.hzT19G = sp();
		for (const n of ["hzTgCtxEnsure", "hzTgCtxIcon", "hzTgCtxApply", "hzTgCtxSlot", "hzTgCtxSet", "hzIcon", "hzIconDraw", "hzTgCtxArt", "hzTgCtxGenericArt", "hzT19CtxFill"]) { const f = R.fnText(AS, n); h[n] = R.mkFn(h, R.argNames(f.sig), f.body.replace(/new (Sprite|ColorTransform)\(/g, "new New$1(")); }
		h.hzTgCtxSlot(true, 21, 20);
		h.hzTgCtxSet("", true);   // an empty kind falls to generic
		const shown = h.hzTgCtx.kids.filter((s) => s.visible).length;
		expect(flag ? (h.hzTgCtxShown === "generic" && shown === 1) : (h.hzTgCtxShown === "" && shown === 0), "M-1: HZ_TG_CTX_GENERIC_ICON=" + flag + " " + (flag ? "shows the generic icon" : "shows no icon") + " for an unmatched target");
	}
});

block("S-3", () => {
	const veh = constOf("HZ_TG_CTX_VEHICLE");
	expect(veh.indexOf("|ENTER|") < 0 && veh.indexOf("|DRIVE|") >= 0, "S-3: ENTER is not in the vehicle verb list (DRIVE is)");
	for (const lang of LANGS) {
		const h = mkHost(table(lang)); h.hzTgVerbBuild();
		expect(h.hzTgCtxPick(act([btn("Enter")]), false) !== "vehicle" && h.hzTgCtxPick(act([btn("$Enter")]), false) !== "vehicle", "S-3: " + lang + ": a bare ENTER is not a vehicle");
	}
});

R.finish("fix_0441_r2");
