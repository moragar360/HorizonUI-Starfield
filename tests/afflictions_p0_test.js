// Afflictions P0 tests for actionscript/horizon_block.as: buff polarity, exact effect matching, and alert clearing.
// Run: node tests/afflictions_p0_test.js
// The production AS bodies (hzAfSetPers, hzAfIsPos, hzAfSync, hzJoinEffects, hz27OnPersAlerts, hz27PersMerge) run
// here as JavaScript. The same scenarios also run on the 591d340 bodies (git show), which must show each old bug.
// Author: Moragar. Last modified: 2026-11-28 (the ring-paint exclusion is by function location).
"use strict";

const fs = require("fs");
const path = require("path");
const cp = require("child_process");

const root = path.join(__dirname, "..");
const as = fs.readFileSync(process.env.HZ_AS || path.join(root, "actionscript", "horizon_block.as"), "utf8").replace(/\r\n/g, "\n");
const BASE = process.env.HZ_AFF_BASE || "591d340";
const gitBase = require("./lib/git_base.js");
const baseRes = gitBase.readBase(root, BASE);   // S-1b: SKIP only without a repository or in a shallow clone
let base = baseRes.src;

let failed = 0;
function expect(cond, msg) {
	if (cond) { console.log("ok  " + msg); return; }
	failed++;
	console.error("FAIL " + msg);
}
function fnText(src, name) {
	let i = src.indexOf("private function " + name + "(");
	if (i < 0) i = src.indexOf("public function " + name + "(");
	if (i < 0) return null;
	const brace = src.indexOf("{", i);
	let depth = 0;
	for (let p = brace; p < src.length; p++) {
		if (src[p] === "{") depth++;
		else if (src[p] === "}") { depth--; if (depth === 0) return { sig: src.slice(i, brace), body: src.slice(brace + 1, p) }; }
	}
	throw new Error("unbalanced " + name);
}
function toJs(body) {
	return body
		.replace(/for each\s*\(\s*var\s+(\w+)\s*:\s*[\w.*]+\s+in\s+/g, "for (var $1 of ")
		.replace(/for\s*\(\s*var\s+(\w+)\s*:\s*String\s+in\s+/g, "for (var $1 in ")
		.replace(/catch\s*\(\s*([A-Za-z_]\w*)\s*:\s*Error\s*\)\s*\{/g, "catch($1) { if (!($1 instanceof Error)) throw $1;")
		.replace(/var\s+([A-Za-z_]\w*)\s*:\s*[\w.*]+/g, "var $1")
		.replace(/\s+as\s+[A-Za-z_][\w.]*/g, "");
}
function argNames(sig) {
	const m = sig.match(/\(([^)]*)\)/);
	if (!m || !m[1].trim()) return [];
	return m[1].split(",").map((a) => a.trim().split(":")[0].trim().split("=")[0].trim());
}
function bindAll(h, src, names) {
	const wrap = new Proxy(h, { get(t, k) { return k in t ? t[k] : undefined; }, has(t, k) { return k in t; } });
	for (const n of names) {
		const f = fnText(src, n);
		if (!f) continue;   // the base has no hzAfIsPos
		h[n] = Function.apply(null, argNames(f.sig).concat(["with(this){\n" + toJs(f.body) + "\n}"])).bind(wrap);
	}
	return h;
}
const common = { int: (n) => { n = Number(n); return isNaN(n) ? 0 : (n < 0 ? Math.ceil(n) : Math.floor(n)); }, Number: Number, String: String, Math: Math, Boolean: Boolean, RegExp: RegExp, Error: Error };
const FN = ["hzAfSetPers", "hzAfIsPos", "hzAfIconKind", "hzAfSustName", "hzAfMark", "hzAfNameKey", "hzAfNamePos", "hzAfNameKind", "hzAfGroupSub", "hzAfAlertSub", "hzAfLayClamp", "hzAfMaxClamp", "hzAfSusClamp", "hzAfShownCount", "hzAfIsSust", "hzAfSusKeep", "hzAfPvList", "hzGlyph", "hzAfSync", "hzAfSortFn", "hzPretty", "hzSplitCamel", "hzJoinEffects", "hz27OnPersAlerts", "hz27PersMerge", "hz27PersSafe", "hzRuleOk"];

// one host = the card state; clock in ms
function host(src) {
	const h = Object.assign({}, common, {
		clock: 0, laid: null, hzAfEnv: [], hzAfPers: [], hzAfSeen: {}, hzAfSoak: 0, hzFrameN: 1, hzAfflCount: 0, hzAfMax: 4, hzAfSus: 0, hzAfPosShow: false, HZ_AF_CAP: 10, hz27Alerts: [], hzAfNew: {}, hzDebug: false, hz26Dbg: {},
		hz26Now: function() { return this.clock; }, hz26Log: () => {}, hz26OwInAffl: () => false, hzV19: () => true, hzRefreshVisibility: () => {},
		hzLt: (s) => s,   // English identity: alert subtitles localize body-system labels on sync
		hzAfLayoutChips: function(a) { this.laid = a; }
	});
	bindAll(h, src, FN);
	h.effects = (icons) => { h.hzAfSetPers(icons.map((i) => ({ sEffectIcon: i }))); };
	h.alerts = (list) => { h.hz27OnPersAlerts({ data: { aPersonalAlerts: list.map((x) => ({ sEffectIcon: x[0], sAlertText: x[1], sAlertSubText: x[2] || "" })) } }); };
	h.names = () => (h.laid || []).map((o) => o.name + (o.sub ? "/" + o.sub : ""));
	return h;
}

const F_POS = "PersonalEffect_Food_Positive", F_NEG = "PersonalEffect_Food_Negative";
const W_POS = "PersonalEffect_Water_Positive", W_NEG = "PersonalEffect_Water_Negative";
const SKIN = "PersonalEffect_Skin_Negative";

// ---- (a) buffs are not afflictions ----
{
	const h = host(as);
	h.effects([F_POS, W_POS]);
	const L = h.laid;
	expect(L.length === 2 && L.every((o) => o.pos === true && o.name === "Buff") && L[0].kind === "food" && L[1].kind === "drink", "(a) Food and Water positives are a fork and a drop, both still buffs");
	expect(h.hzAfflCount === 0, "(a) buffs alone do not increment the affliction count");
	expect(h.hzAfPosShow === true && h.hzRuleOk(6) === true, "(a) Good and bad sustenance benefits open Only when afflicted while they are active");
	h.effects([F_POS, SKIN]);
	expect(h.hzAfflCount === 1, "(a) one affliction next to a buff counts 1");
	expect(h.laid[0].icon === SKIN && h.laid[1].icon === F_POS, "(a) the affliction sorts before the buff (buffs go to +N MORE first)");
	const neg = h.laid.find((o) => o.icon === SKIN);
	expect(neg.name === "Skin" && (neg.sub == null || neg.sub === "") && neg.kind === "injury" && neg.pos === false, "(a) a body-group injury uses the category as the title and does not repeat it");
	expect(h.hzJoinEffects([{ sEffectIcon: F_POS }, { sEffectIcon: SKIN }], true) === "Skin", "(a) the classic card text lists afflictions only");
	expect(h.hzJoinEffects([{ sEffectIcon: F_POS }], true) === "None", "(a) classic card text with only a buff reads None");
	h.hzV19 = () => false; h.effects([W_POS]);
	expect(h.hzAfflCount === 0, "(a) classic card: a buff alone does not count");
	h.effects([W_NEG]);
	expect(h.hzAfflCount === 1, "(a) classic card: a debuff counts");
	// Draw path: green for buffs, red for afflictions. The choice moved into hzAfChipCol
	// so F11 can pick Dynamic, Custom color, or Vanilla red. Dynamic still uses this
	// same green/red pair. The layout asks for that color once and uses it for the
	// ring and the title, instead of repeating the pair in the layout body.
	const lay = fnText(as, "hzAfLayoutChips").body;
	const col = fnText(as, "hzAfChipCol").body;
	expect(col.indexOf("(a != null && a.pos === true) ? HZ_GREEN : HZ_RED") >= 0, "(a) dynamic mode paints a buff green and an affliction red");
	expect(lay.indexOf("this.hzAfChipCol(a)") >= 0 && lay.indexOf("this.hzIconCol(col)") >= 0 && lay.indexOf("this.hzTxtTint(lb,col)") >= 0, "(a) the chip ring and the title use that one color");
	expect(/case "buff":/.test(fnText(as, "hzGlyph").body), "(a) buff chips have their own glyph");
}
{
	const h = host(as);
	for (const [ic, want] of [[F_POS, true], [F_NEG, false], ["PersonalEffect_Food", false], ["_Positive", false], ["X_Positive_2", true], ["PersonalEffect_SustenanceDrink_Positive_1", true], ["PersonalEffect_Sustenance_Food_Positive_1", true], ["PersonalEffect_SustenanceFood_Negative_1", false], ["PersonalEffect_Food_positive", false], ["", false]]) {
		expect(h.hzAfIsPos(ic) === want, "(a) hzAfIsPos(\"" + ic + "\") = " + want);
	}
}

// ---- (b) exact names: a buff and its debuff never merge ----
{
	const h = host(as);
	h.effects([F_POS, F_NEG, W_POS, W_NEG, F_NEG]);
	const keys = h.laid.map((o) => o.key);
	expect(h.laid.length === 4, "(b) Fed, Malnourished, Hydrated, Dehydrated: four chips (exact icon), the repeated Malnourished once");
	expect(new Set(keys).size === 4 && keys.indexOf("p:" + F_POS) >= 0 && keys.indexOf("p:" + F_NEG) >= 0, "(b) chip keys are the full icon, suffix included");
	expect(h.laid.filter((o) => o.pos).length === 2 && h.laid.filter((o) => !o.pos).length === 2, "(b) polarity is kept per chip");
	// order independence: whichever comes first, both stay
	const h2 = host(as); h2.effects([F_NEG, F_POS]);
	expect(h2.laid.length === 2 && h2.laid[0].icon === F_NEG, "(b) debuff first or buff first, both chips stay and the debuff sorts first");
	// an alert replaces only the chip of its own exact icon, never the buff of the same need
	const h3 = host(as); h3.effects([F_POS, F_NEG]); h3.alerts([[F_NEG, "Hungry"]]);
	expect(h3.names().join("|") === "Hungry/Food|Buff/Food", "(b) a Hungry alert replaces the Malnourished chip only; the Fed buff stays");
}

// ---- (c) clearing on change / removal ----
function alertNames(h) { return h.hz27Alerts.map((a) => a.txt).join("|"); }
{
	// always-active stage effect (needs mod): Hungry stage listed, then eating swaps it for the Satiated buff
	const h = host(as);
	h.effects([F_NEG]); h.alerts([[F_NEG, "Hungry"]]);
	expect(alertNames(h) === "Hungry", "(c) Hungry alert while the Hungry stage is listed");
	h.clock = 200000; h.effects([F_NEG]);
	expect(alertNames(h) === "Hungry", "(c) still listed after 200 s: the alert stays (no 90 s expiry while its effect is active)");
	h.clock = 201000; h.effects([F_POS]);
	expect(alertNames(h) === "", "(c) the stage changes to Satiated (always-active buff): Hungry clears on that update");
	expect(h.names().join("|") === "Buff/Food", "(c) only the buff chip is left");
}
{
	// stage change to a different negative stage icon
	const h = host(as);
	h.effects([F_NEG]); h.alerts([[F_NEG, "Hungry"]]);
	h.clock = 5000; h.effects(["PersonalEffect_FoodStarving_Negative"]);
	expect(alertNames(h) === "", "(c) the effect changes to another stage icon: the old alert clears");
}
{
	// effect goes away entirely (sleep removes Fed; vanilla cure)
	const h = host(as);
	h.effects([SKIN]); h.alerts([[SKIN, "Lacerations"]]);
	h.clock = 1000; h.effects([]);
	expect(alertNames(h) === "" && h.laid.length === 0, "(c) the effect is removed: its alert clears at once");
}
{
	// alert whose effect is never listed while a same-need buff is always listed: expires at 90 s (was kept forever)
	const h = host(as);
	h.effects([F_POS]); h.alerts([[F_NEG, "Hungry"]]);
	h.clock = 89000; h.effects([F_POS]);
	expect(alertNames(h) === "Hungry", "(c) never-listed alert: kept before 90 s");
	h.clock = 91000; h.effects([F_POS]);
	expect(alertNames(h) === "", "(c) never-listed alert: the always-active buff no longer keeps it; it expires after 90 s");
}
{
	// listed later than the alert, then gone
	const h = host(as);
	h.effects([]); h.alerts([[F_NEG, "Hungry"]]);
	h.clock = 2000; h.effects([F_NEG]);
	h.clock = 3000; h.effects([F_NEG, W_NEG]);
	expect(alertNames(h) === "Hungry", "(c) an unrelated change keeps the alert while its effect is listed");
	h.clock = 4000; h.effects([W_NEG]);
	expect(alertNames(h) === "", "(c) listed after the alert arrived, then gone: clears");
}
{
	// a positive alert of the same need still drops its debuff alerts (treated / cured) and is never kept itself
	const h = host(as);
	h.effects([F_NEG]); h.alerts([[F_NEG, "Hungry"], [W_NEG, "Thirsty"]]);
	h.alerts([[F_POS, "Satiated"]]);
	expect(alertNames(h) === "Thirsty", "(c) a _Positive alert drops that need's debuff alerts only, and is not kept");
	// a repeated alert refreshes its time
	h.clock = 80000; h.alerts([[W_NEG, "Thirsty"]]);
	h.clock = 150000; h.effects([F_NEG]);
	expect(alertNames(h) === "Thirsty", "(c) a repeated alert refreshes its 90 s window");
}
{
	// two afflictions sharing one exact icon with different text both stay (no information loss)
	const h = host(as);
	h.effects([SKIN]); h.alerts([[SKIN, "Lacerations"], [SKIN, "Burns"]]);
	expect(alertNames(h) === "Lacerations|Burns", "(c) two alerts on one icon with different text both stay while listed");
}
{
	// 0.44.2: sustenance icons carry a rank after Positive, and an alert chip was always the injury glyph.
	// Concussion and Burns arrive on the wrong body-group icon. A real symptom is kept.
	const h = host(as);
	const drink = "PersonalEffect_SustenanceDrink_Positive_1";
	const food = "PersonalEffect_Sustenance_Food_Positive_1";
	const dig = "PersonalEffect_DigestiveImmune_Negative";
	const skel = "PersonalEffect_SkeletalMuscular_Negative";
	expect(h.hzPretty(drink) === "Sustenance Drink" && h.hzPretty(food) === "Sustenance Food", "a ranked Positive icon drops the rank from the label");
	h.effects([drink, food, dig, skel]);
	h.alerts([[dig, "Concussion"], [skel, "Burns", "Blisters"], [drink, "Hydrated"], [food, "Fed"]]);
	const by = {};
	for (const o of h.laid) by[o.name] = o;
	expect(by.Hydrated && by.Hydrated.pos === true && by.Hydrated.kind === "drink" && by.Hydrated.sub === "Sustenance Drink", "Hydrated is a green drop, subtitle Sustenance Drink");
	expect(by.Fed && by.Fed.pos === true && by.Fed.kind === "food" && by.Fed.sub === "Sustenance Food", "Fed is a green fork, subtitle Sustenance Food");
	expect(by.Concussion && by.Concussion.pos === false && by.Concussion.kind === "nerve" && by.Concussion.sub === "Nervous System", "Concussion is the nervous-system glyph, not Digestive Immune");
	expect(by.Burns && by.Burns.kind === "burn" && by.Burns.sub === "Blisters", "Burns keeps the symptom Blisters and is not the bone glyph");
	const h2 = host(as);
	h2.effects([skel]);
	h2.alerts([[skel, "Burns"]]);
	expect(h2.laid[0].name === "Burns" && h2.laid[0].kind === "burn" && (h2.laid[0].sub == null || h2.laid[0].sub === ""), "Burns with only the skeletal label drops that wrong line");
	const h3 = host(as);
	h3.effects([drink, food, dig, skel]);
	h3.alerts([[dig, "Concussion", "Digestive Immune"], [skel, "Burns", "Skeletal Muscular"], [drink, "Hydrated", "Sustenance Drink Positive 1"], [food, "Fed", "Sustenance Food Positive 1"]]);
	const raw = {};
	for (const o of h3.laid) raw[o.name] = o;
	expect(raw.Hydrated.pos === true && raw.Hydrated.sub === "Sustenance Drink", "the Positive rank on the game subtitle is not the chip line");
	expect(raw.Fed.pos === true && raw.Fed.sub === "Sustenance Food", "Fed drops Positive 1 from the game subtitle");
	expect(raw.Concussion.kind === "nerve" && raw.Concussion.sub === "Nervous System", "the Digestive Immune subtitle is replaced for Concussion");
	expect(raw.Burns.kind === "burn" && (raw.Burns.sub == null || raw.Burns.sub === ""), "the Skeletal Muscular subtitle is dropped for Burns");
	const kinds = {
		Hydrated: "drink", Dehydrated: "drink", Fed: "food", Malnourished: "food",
		Burns: "burn", Frostbite: "burn", Concussion: "nerve", "Lung Damage": "lung",
		Lacerations: "bandage", "Fractured Limb": "bone", Gastroenteritis: "gut",
		"Bone Infection": "infect", Addiction: "pill"
	};
	for (const nm of Object.keys(kinds)) expect(h.hzAfNameKind(nm) === kinds[nm], nm + " uses the " + kinds[nm] + " mark");
	expect(h.hzAfNameKind("Hydrated") !== h.hzAfNameKind("Fed"), "Hydrated and Fed do not share a mark");
	expect(h.hzAfIconKind("HazardEffect_Thermal_Negative") === "injury", "a hazard icon is not a body-group mark");
	const lay = fnText(as, "hzAfLayoutChips").body;
	expect(/var icons:Boolean = mode >= 2;/.test(lay) && /mode == 1 \|\| mode == 3/.test(lay), "icon column and icon row hide the title; icon row sits beside the card row");
	expect(/this\.hzAfLayNow\(\)/.test(lay), "the chip layout reads the compact helper");
	const layNow = fnText(as, "hzAfLayNow").body;
	expect(/this\.hzCompact/.test(layNow) && !/PlanetCompact|hz34C\(/.test(layNow), "global Compact chooses the icon row; the planet card compact does not");
	{
		const now = host(as);
		bindAll(now, as, ["hzAfLayNow"]);
		now.hzCompact = false;
		now.hzAfLayout = 0;
		expect(now.hzAfLayNow() === 0, "compact off keeps the saved column");
		now.hzAfLayout = 1;
		expect(now.hzAfLayNow() === 1, "compact off keeps the saved row of cards");
		now.hzCompact = true;
		expect(now.hzAfLayNow() === 3 && now.hzAfLayout === 1, "compact shows an icon row and does not write the saved layout");
		now.hzAfLayout = 2;
		expect(now.hzAfLayNow() === 3, "compact stays an icon row when the saved layout is an icon column");
	}
	expect(/cmAf != this\.hzCompact\) \{ try \{ this\.hzAfSync\(\)/.test(fnText(as, "hzSetLive").body), "a compact click relayouts the chips once");
	const pvDraw = fnText(as, "hzSetPvAfDraw").body;
	expect(/var mode:int = this\.hzAfLayNow\(\)/.test(pvDraw), "the F11 preview uses the live compact layout, including the icon row");
	expect(!/AfflictionLayout\s*=/.test(pvDraw), "the preview does not write AfflictionLayout");
	expect(/case "Afflictions": ok = this\.hzShowAfflictions;/.test(fnText(as, "hzArrList").body), "arrange still lists the affliction card while compact is on");
	expect(lay.indexOf("hzAf13Sz") >= 0 && !/\.size\s*=/.test(lay), "the layout still uses the existing chip text size");
	expect(h.hzAfLayClamp(2) === 2 && h.hzAfLayClamp(3) === 3 && h.hzAfLayClamp(9) === 3 && h.hzAfLayClamp(-1) === 0, "a saved icons-only value stays the icon column, and 3 is the icon row");
	expect(h.hzAfMaxClamp(4) === 4 && h.hzAfMaxClamp(1) === 1 && h.hzAfMaxClamp(10) === 10 && h.hzAfMaxClamp(0) === 1 && h.hzAfMaxClamp(99) === 10, "max shown stays inside 1 through 10, and the shipped card is 4");
	expect(h.hzAfSusClamp(0) === 0 && h.hzAfSusClamp(1) === 1 && h.hzAfSusClamp(2) === 2 && h.hzAfSusClamp(-3) === 0 && h.hzAfSusClamp(8) === 2, "sustenance stays inside good and bad, debuffs only, and off");
	expect(h.hzAfShownCount(6) === 4 && h.hzAfShownCount(6, 10) === 6 && h.hzAfShownCount(2, 10) === 2, "the cap hides the tail, and a higher cap shows it");
	expect(/this\.hzAfShownCount\(all\.length\)/.test(lay) && !/Math\.min\(4,\s*all\.length\)/.test(lay), "the card uses the max-shown setting instead of a fixed 4");
	{
		const cap = host(as);
		cap.hzAfMax = 10;
		cap.effects([F_POS, F_NEG, W_POS, W_NEG, SKIN, dig]);
		expect(cap.laid.length === 6 && cap.hzAfShownCount(cap.laid.length) === 6, "ten slots show six chips with no remainder");
		cap.hzAfMax = 4;
		expect(cap.hzAfShownCount(cap.laid.length) === 4, "the default cap of 4 leaves the last two for +N more");
		cap.hzAfSus = 1;
		cap.effects([F_POS, F_NEG, W_POS, W_NEG, SKIN]);
		const names = cap.laid.map((o) => o.icon);
		expect(names.indexOf(F_POS) < 0 && names.indexOf(W_POS) < 0 && names.indexOf(F_NEG) >= 0 && names.indexOf(W_NEG) >= 0 && names.indexOf(SKIN) >= 0, "debuffs only hides Fed and Hydrated and keeps the sustenance problems and the injury");
		expect(cap.hzAfPosShow === false && cap.hzAfflCount === 3 && cap.hzRuleOk(6) === true, "debuffs only: hidden benefits do not open the card; the problems do");
		cap.effects([F_POS, W_POS]);
		expect(cap.laid.length === 0 && cap.hzAfPosShow === false && cap.hzRuleOk(6) === false, "debuffs only: benefits alone do not appear and do not open the card");
		cap.hzAfSus = 2;
		cap.effects([F_POS, F_NEG, W_NEG, SKIN]);
		expect(cap.laid.length === 1 && cap.laid[0].icon === SKIN && cap.hzAfflCount === 1, "off hides every sustenance chip and the injury still opens the card");
		cap.effects([F_NEG, W_POS]);
		expect(cap.laid.length === 0 && cap.hzRuleOk(6) === false, "off: sustenance alone does not appear and does not open the card");
		cap.hzAfSus = 0;
		cap.effects(["PersonalEffect_Misc_Positive"]);
		expect(cap.laid.length === 1 && cap.laid[0].kind === "buff" && cap.hzAfPosShow === false && cap.hzRuleOk(6) === false, "a body-system benefit is not sustenance and does not open Only when afflicted");
		const pv = cap.hzAfPvList();
		expect(pv.length === 10, "the live preview has one sample for every slot at the maximum");
		cap.hzAfSus = 2;
		expect(pv.filter((o) => cap.hzAfSusKeep(o)).every((o) => o.kind !== "food" && o.kind !== "drink"), "the preview drops sustenance samples when sustenance is off");
	}
	function Gfx() { this.ops = []; }
	const n = (v) => Math.round(Number(v));
	const rec = (name) => function() { this.ops.push(name); };
	Gfx.prototype.beginFill = rec("f");
	Gfx.prototype.endFill = rec("e");
	Gfx.prototype.lineStyle = rec("s");
	Gfx.prototype.moveTo = function(x, y) { this.ops.push("m" + n(x) + "," + n(y)); };
	Gfx.prototype.lineTo = function(x, y) { this.ops.push("l" + n(x) + "," + n(y)); };
	Gfx.prototype.curveTo = function(x1, y1, x2, y2) { this.ops.push("c" + n(x2) + "," + n(y2)); };
	Gfx.prototype.drawCircle = function(x, y, r) { this.ops.push("o" + n(x) + "," + n(y) + "," + n(r)); };
	Gfx.prototype.drawRoundRect = function(x, y, w, h) { this.ops.push("r" + n(w) + "x" + n(h)); };
	Gfx.prototype.drawRect = function(x, y, w, h) { this.ops.push("b" + n(w) + "x" + n(h)); };
	const marks = ["drink", "thirst", "food", "hunger", "bone", "burn", "nerve", "lung", "bandage", "gut", "infect", "pill", "injury", "buff", "thermal", "radiation", "airborne", "corrosive"];
	const drawn = {};
	for (const k of marks) { const g = new Gfx(); h.hzGlyph(g, k, 24, 24, 1, 0); drawn[k] = g.ops.join(""); }
	const uniq = new Set(Object.values(drawn));
	expect(uniq.size === marks.length && drawn.drink !== drawn.food && drawn.drink !== drawn.thirst && drawn.food !== drawn.hunger && drawn.bone !== drawn.injury && drawn.burn !== drawn.drink && drawn.lung !== drawn.bandage && drawn.infect !== drawn.gut && drawn.infect !== drawn.radiation, "each affliction category draws a different mark, including the two sustenance pairs");
	expect(h.hzAfMark("drink", true) === "drink" && h.hzAfMark("drink", false) === "thirst" && h.hzAfMark("food", true) === "food" && h.hzAfMark("food", false) === "hunger" && h.hzAfMark("bone", false) === "bone", "icon-only mode picks a shape from the sustenance polarity");
	const named = host(as);
	named.effects(["PersonalEffect_SustenanceDrink_Positive_1", "PersonalEffect_SustenanceDrink_Negative", "PersonalEffect_SustenanceFood_Positive_2", "PersonalEffect_Sustenance_Food_Negative_1"]);
	const byIcon = {};
	for (const o of named.laid) byIcon[o.icon] = o;
	expect(byIcon["PersonalEffect_SustenanceDrink_Positive_1"].name === "Hydrated" && byIcon["PersonalEffect_SustenanceDrink_Positive_1"].pos === true && byIcon["PersonalEffect_SustenanceDrink_Positive_1"].kind === "drink", "a drink benefit is Hydrated before any popup");
	expect(byIcon["PersonalEffect_SustenanceDrink_Negative"].name === "Dehydrated" && byIcon["PersonalEffect_SustenanceDrink_Negative"].pos === false, "a drink problem is Dehydrated before any popup");
	expect(byIcon["PersonalEffect_SustenanceFood_Positive_2"].name === "Fed" && byIcon["PersonalEffect_Sustenance_Food_Negative_1"].name === "Malnourished", "food benefit and problem use Fed and Malnourished");
	named.alerts([["PersonalEffect_SustenanceDrink_Positive_1", "Refreshed"]]);
	const after = {};
	for (const o of named.laid) after[o.icon] = o;
	expect(after["PersonalEffect_SustenanceDrink_Positive_1"].name === "Refreshed" && after["PersonalEffect_SustenanceFood_Positive_2"].name === "Fed", "a live alert replaces only its own sustenance title");
	const nerve = host(as);
	nerve.effects(["PersonalEffect_NervousSystem_Negative"]);
	expect(nerve.laid.length === 1 && nerve.laid[0].name === "Nervous System" && (nerve.laid[0].sub == null || nerve.laid[0].sub === "") && nerve.laid[0].kind === "nerve", "a save reload titles a nervous-system icon with the category, not Affliction");
	nerve.alerts([["PersonalEffect_NervousSystem_Negative", "Sprain"]]);
	expect(nerve.laid[0].name === "Sprain", "a live Sprain alert still replaces the category title");
}

{
	// incoming alerts match on the exact icon too: the same text under another icon is its own alert
	const h = host(as);
	h.alerts([["PersonalEffect_Food", "Hungry"], [F_NEG, "Hungry"]]);
	expect(h.hz27Alerts.length === 2 && h.hz27Alerts[1].icon === F_NEG, "(b) the same alert text under two different icons stays two alerts (exact icon)");
	h.effects([F_NEG]); h.clock = 1000; h.effects([]);
	expect(alertNames(h) === "Hungry" && h.hz27Alerts[0].icon === "PersonalEffect_Food", "(c) only the alert whose exact effect went away clears");
}
{
	// overweight in the card still counts as afflicted next to a buff
	const h = host(as); h.hz26OwInAffl = () => true;
	h.effects([F_POS]);
	expect(h.hzAfflCount === 1, "(a) Overweight on the card counts as afflicted; the buff does not");
}

// ---- N-1: the buff filter is for the personal list only; the environment text is the old behavior exactly ----
{
	const h = host(as);
	expect(h.hzJoinEffects([{ sEffectIcon: "HazardEffect_Thermal_Positive" }]) === "Thermal", "N-1: env text: HazardEffect_Thermal_Positive alone still reads Thermal (not None)");
	expect(h.hzJoinEffects([{ sEffectIcon: "HazardEffect_Thermal_Positive" }, { sEffectIcon: "HazardEffect_Radiation" }]) === "Thermal, Radiation", "N-1: env text: a _Positive env icon is still listed next to another hazard");
	const pb = fnText(as, "hzOnPersonalEffects").body, eb = fnText(as, "hzOnEnvEffects").body;
	expect(/this\.hzJoinEffects\(e\.data\.aPersonalEffects as Array,true\)/.test(pb), "N-1: the personal effects call asks for the buff filter");
	expect(/this\.hzJoinEffects\(a\)/.test(eb) && !/hzJoinEffects\([^)]*,/.test(eb), "N-1: the environment call passes one argument (filter off)");
	if (base) {
		const o = host(base);
		const pool = ["HazardEffect_Thermal_Positive", "HazardEffect_Thermal_Negative", "HazardEffect_Radiation", "HazardEffect_Airborne", "HazardEffect_Corrosive_Negative", "HazardEffect_RestoreSoak", "HazardEffect_Cold_Positive", "PersonalEffect_Food_Positive", "Hazard_Toxic_Positive", "", "X_Positive"];
		let s0 = 7, bad = "", n = 0;
		const r = () => { s0 = (s0 * 1664525 + 1013904223) >>> 0; return s0 / 4294967296; };
		for (let t = 0; t < 3000 && !bad; t++) {
			const len = Math.floor(r() * 6); const a = [];
			for (let k = 0; k < len; k++) a.push({ sEffectIcon: pool[Math.floor(r() * pool.length)] });
			const x = h.hzJoinEffects(a), y = o.hzJoinEffects(a); n++;
			if (x !== y) bad = JSON.stringify(a) + " new=" + x + " old=" + y;
		}
		expect(!bad, "N-1: env text equals the 591d340 helper on " + n + " random env lists with _Positive icons" + (bad ? " -- " + bad : ""));
		let nb = 0, ob = 0;
		try { h.hzJoinEffects([null]); } catch (e) { nb = 1; }
		try { o.hzJoinEffects([null]); } catch (e) { ob = 1; }
		expect(nb === ob, "N-1: env text handles a null entry the same way as 591d340");
		expect(h.hzJoinEffects(null) === o.hzJoinEffects(null) && h.hzJoinEffects([]) === o.hzJoinEffects([]), "N-1: empty and missing env lists read the same as 591d340");
	}
}

// ---- N-5: tied chips keep one order between updates ----
{
	const h = host(as);
	const mk = () => [{ key: "p:B", sev: 0, seen: 5 }, { key: "p:A", sev: 0, seen: 5 }, { key: "p:C", sev: 0, seen: 5 }, { key: "a:X:Hungry", sev: 3, seen: 5 }, { key: "e:Thermal", sev: 1, seen: 5 }];
	const perms = [[0, 1, 2, 3, 4], [4, 3, 2, 1, 0], [2, 0, 4, 1, 3], [1, 4, 0, 3, 2], [3, 2, 1, 4, 0]];
	const orders = new Set(perms.map((p) => { const b = mk(); return p.map((i) => b[i]).sort(h.hzAfSortFn).map((o) => o.key).join(","); }));
	expect(orders.size === 1 && [...orders][0] === "a:X:Hungry,e:Thermal,p:A,p:B,p:C", "N-5: tied chips sort by key, the same for every input order (" + [...orders].join(" / ") + ")");
	expect(h.hzAfSortFn({ key: "k", sev: 1, seen: 1 }, { key: "k", sev: 1, seen: 1 }) === 0, "N-5: the same key compares equal");
}

// ---- the same scenarios on the old bodies show each bug (the tests can tell old from new) ----
if (base) {
	const o1 = host(base); o1.effects([F_POS]);
	expect(o1.laid.length === 1 && o1.laid[0].name === "Affliction" && o1.laid[0].kind === "injury", "base " + BASE + " shows bug (a): Fed is a red Affliction");
	const o2 = host(base); o2.effects([F_POS, F_NEG]);
	expect(o2.laid.length === 1, "base " + BASE + " shows bug (b): Fed and Malnourished merge into one chip");
	const o3 = host(base); o3.effects([F_NEG]); o3.alerts([[F_NEG, "Hungry"]]); o3.clock = 600000; o3.effects([F_POS]);
	expect(alertNames(o3) === "Hungry", "base " + BASE + " shows bug (c): Hungry never clears while the Satiated buff is listed (10 min)");
} else {
	gitBase.report(baseRes, BASE, "old-bug and scope checks", expect);
}

// ---- scope: edge-only, Hazard Status interface untouched ----
// The hazard card has its own commit on the combined branch (0.43.3.1 soak green: hzHsFx / hzHsSync and the hzHsFx call
// line in hzOnEnvEffects; 0.43.3.2 green hold: hzHsHoldT), so the reference for these lines is the newest of those
// commits that HEAD contains (found by the field each added, so a rebase or cherry-pick still finds it), else BASE. Each afflictions commit is also checked against its own
// parent: the affliction work never changes these lines. The old-bug checks above still run on BASE.
const SCOPE_FNS = ["hzOnEnvEffects", "hzAfSetEnv", "hzHsSync", "hzHsCat", "hz27Tick"];
// hzHsDraw is allowed to call hzLt on the state-change redraw. Compare every other
// Hazard Status line against the hazard-card reference; the language-change cache
// (hzHsWordLoc) is also P1-only.
const hs = (src) => {
	const draw = fnText(src, "hzHsDraw");
	let s = src;
	if (draw && draw.body) {
		const i = s.indexOf(draw.body);
		if (i >= 0) s = s.slice(0, i) + s.slice(i + draw.body.length);
	}
	return s.split("\n").filter((l) => /hzHs|green hold/i.test(l) && !/hzHsWordLoc/.test(l) && !/catch\(eHsL:Error\)/.test(l)).join("\n");
};
const gitOut = (args) => { try { return cp.execFileSync("git", args, { cwd: root, encoding: "utf8", maxBuffer: 1 << 26, stdio: ["ignore", "pipe", "ignore"] }); } catch (e) { return null; } };
const asAt = (rev) => { const t = gitOut(["show", rev + ":actionscript/horizon_block.as"]); return t == null ? null : t.replace(/\r\n/g, "\n"); };
const scopeSame = (x, y) => SCOPE_FNS.every((n) => { const a = fnText(x, n), b = fnText(y, n); return (!a && !b) || (a && b && a.body === b.body); }) && hs(x) === hs(y);
if (base) {
	const hzRevOf = (field) => (gitOut(["log", "-1", "--format=%H", "-S", field, "HEAD", "--", "actionscript/horizon_block.as"]) || "").trim();
	const hzRev = hzRevOf("hzHsHoldT") || hzRevOf("hzHsSkGrn");
	const refName = hzRev ? "the hazard card commit " + hzRev.slice(0, 7) : BASE;
	const ref = hzRev ? asAt(hzRev) : base;
	expect(ref != null, "scope: the reference " + refName + " is readable through git show");
	if (ref != null) {
		for (const n of SCOPE_FNS) {
			const a = fnText(as, n), b = fnText(ref, n);
			if (!a && !b) continue;
			expect(a && b && a.body === b.body, "scope: " + n + " is unchanged from " + refName);
		}
		expect(hs(as) === hs(ref), "scope: every Hazard Status line (hzHs*, green hold) except hzHsDraw / language-change cache is unchanged from " + refName);
		const drawNow = fnText(as, "hzHsDraw");
		expect(drawNow && /this\.hzLt\(/.test(drawNow.body) && /this\.hzLt\("HAZARD"\)/.test(drawNow.body)
			&& /this\.hzLt\("RADIATION HAZARD"\)/.test(drawNow.body),
			"scope: hzHsDraw looks up labels on the state-change redraw");
		expect((as.match(/this\.hzHsDraw\(\)/g) || []).length === 2
			&& /this\.hzHsDraw\(\);/.test(fnText(as, "hzHsSync").body)
			&& /this\.hzHsDraw\(\);/.test(fnText(as, "hzL10nApplyHud").body),
			"scope: hzHsDraw is called from hzHsSync (state change) and once from language apply, not from ticks");
		const vit = fnText(as, "hzTickVitals");
		expect(vit && !/hzLt\(/.test(vit.body) && !/this\.hzL\(/.test(vit.body) && !/hzHsDraw\(/.test(vit.body),
			"scope: vitals tick does not look up translations");
	}
	const affl = (gitOut(["log", "--format=%H", "-i", "--grep=afflictions", BASE + "..HEAD", "--", "actionscript/horizon_block.as"]) || "").split("\n").filter(Boolean);
	expect(affl.length > 0, "scope: the afflictions commits since " + BASE + " are found (" + affl.length + ")");
	for (const c of affl) {
		const x = asAt(c), y = asAt(c + "^");
		expect(x != null && y != null && scopeSame(x, y), "scope: afflictions commit " + c.slice(0, 7) + " leaves hzOnEnvEffects, hzAfSetEnv, hzHsSync, hz27Tick and every hzHs* line as its parent had them");
	}
	const added = as.length - base.length;
	// 0.43.6 round 3 G: the private census (PerfDiag=1 only, once per session) walks the display tree on purpose; its
	// walker's lines are the one exception to the tree-lookup rule below
	const censusWalk = (() => { const i = as.indexOf("private function hzCensusWalk("); if (i < 0) return new Set(); const j = as.indexOf("\n      }\n", i); return new Set(as.slice(i, j).split("\n")); })();
	// 2026-11-28: hzRingPaint reads the ring clip once, when the ring is shown,
	// to see if the vanilla shape was recreated. That is not an affliction tick.
	// Skip only lines whose start offset sits inside that function. A later
	// added line that says getChildAt is still banned, even when its text
	// matches a line inside the painter. The ban still applies to every other
	// line added since 591d340.
	const ringAt = (() => {
		const i = as.indexOf("private function hzRingPaint(");
		if (i < 0) return null;
		const brace = as.indexOf("{", i);
		let depth = 0;
		for (let p = brace; p < as.length; p++) {
			if (as[p] === "{") depth++;
			else if (as[p] === "}") { depth--; if (depth === 0) return { start: i, end: p + 1 }; }
		}
		return null;
	})();
	const addedText = (() => {
		const A = as.split("\n"), B = new Set(base.split("\n"));
		let pos = 0;
		const kept = [];
		const scanAt = as.indexOf("// ===================== Horizon UI Scanner layer (HUD) =====================");
		for (const l of A) {
			const inside = ringAt && pos >= ringAt.start && pos < ringAt.end;
			const inScan = scanAt >= 0 && pos >= scanAt;
			if (!B.has(l) && !censusWalk.has(l) && !inside && !inScan) kept.push(l);
			pos += l.length + 1;
		}
		return kept.join("\n");
	})();
	expect(!/addEventListener|enterFrame|ENTER_FRAME|new Timer|setInterval|setTimeout|getChildByName|getChildAt/.test(addedText), "scope: no new listeners, timers, frame handlers or tree lookups in the added lines (" + added + " chars)");
	expect(!/hzFrameN\s*%/.test(addedText), "scope: no new frame-count polling in the added lines");
}

if (failed) { console.error(failed + " FAILED"); process.exit(1); }
console.log("afflictions_p0_test passed");
