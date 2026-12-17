// 0.44.3: the scanner item card and container list.
// The scanner movie no longer closes the game's item card or container list (MonocleMenu_StopContainerView), so the
// game's own card, with TAKE and TRANSFER (QCAButton / QCXButton), is back in the scanner. The HUD draws that card as
// Horizon's target card (item card for uMode 3, container list for uMode 5) while the scanner module is installed,
// right of the scanner reticle, in a band that keeps clear of the scanner's side panels, the world tag, the reticle
// with its RANGE pill, and the kept vitals strip. Runs the production AS bodies on a mock host: the HUD's band and
// placement, and the scanner's own panel placement (hzsAt / hzsPlace) for the obstacles.
// Run: node tests/scanner_item_card_test.js
// Author: Moragar. Last modified: 2026-12-17.
"use strict";

const fs = require("fs");
const path = require("path");
const R = require("./lib/r3");
const G = require("./lib/git_base");

const root = R.root;
const expect = R.expect;
const BASE = "94bd318";
function rd(rel) { return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n"); }
const HUD_RAW = rd("actionscript/horizon_block.as");
const HUD = R.stripComments(HUD_RAW);
const HZS_RAW = rd("actionscript/scanner/hzs_block.as");
const HZS = R.stripComments(HZS_RAW);
function body(s, n) { const f = R.fnText(s, n); return f ? f.body : ""; }
function block(name, fn) { try { fn(); } catch (e) { expect(false, name + ": threw " + String(e && e.message || e).split("\n")[0]); } }
function consts(src, re) {
	const o = {};
	let m;
	const rx = new RegExp("private static const (" + re + "):\\w+ = ([^;]+);", "g");
	while ((m = rx.exec(src))) { o[m[1]] = Function("return " + m[2])(); }
	return o;
}
const NO_POLL = /ENTER_FRAME|addEventListener|Timer|setTimeout|setInterval|getTimer|getBounds|getRect|getChildAt|getChildByName|URLLoader|URLRequest|\.load\(|Subscribe|hzL\(|hzLt\(/;
const NEW_FNS = ["hzScOwn", "hzScMode", "hzScK", "hzScBand", "hzScCardAt"];

// ---------------------------------------------------------------- scanner movie: the close is gone
block("scanner close", () => {
	expect(R.fnText(HZS, "hzsCloseLoot") == null, "hzsCloseLoot is gone from the scanner block");
	expect(!/STOP_CONTAINER_VIEW|StopContainerView/.test(HZS), "the scanner block sends no MonocleMenu_StopContainerView");
	expect(!/START_CONTAINER_VIEW|StartContainerView/.test(HZS), "the scanner block does not open the container view itself either (the game does)");
	expect(body(HZS, "hzsOnOpened").indexOf("Loot") < 0 && body(HZS, "hzsOnPickApplied").indexOf("Loot") < 0, "neither the open frame nor the pick hook closes anything");
	expect(/if\(idNew && !this\.hzsRollFresh\) \{ this\.hzsAimStale = true; this\.hzsAim = true; this\.hzsRetSig = null; \}/.test(body(HZS, "hzsOnPickApplied")), "the missing-name fix stays (a new pick is not judged by an older hover point)");
	const S = "      // ===================== Horizon UI Scanner (monoclemenu) =====================";
	const E = "      // =================== end shared settings reader ===================";
	for (const [rel, lrg] of [["actionscript/imp/simp_monoclemenu/MonocleMenu.as", "false"], ["actionscript/imp/simp_monoclemenu_lrg/MonocleMenu.as", "true"]]) {
		const t = rd(rel);
		const want = HZS_RAW.slice(HZS_RAW.indexOf(S), HZS_RAW.indexOf(E) + E.length).split("__HZS_LRG__").join(lrg);
		const name = rel.split("/")[2];
		expect(t.indexOf(want) > 0, name + " carries the scanner block exactly (spliced)");
		const hz = t.slice(t.indexOf(S), t.indexOf(E));
		expect(!/StopContainerView|STOP_CONTAINER_VIEW|hzsCloseLoot/.test(R.stripComments(hz)), name + ": Horizon's part sends no StopContainerView");
		const van = R.stripComments(t.slice(0, t.indexOf(S)));
		expect((van.match(/dispatchEvent\(new Event\(this\.START_CONTAINER_VIEW\)\)/g) || []).length === 3, name + ": the game's own three START_CONTAINER_VIEW calls are untouched");
		expect(/if\(param1 != "QCAButton" && param1 != "QCXButton"\)/.test(van), name + ": the game still leaves QCAButton / QCXButton to the HUD card (input not rerouted)");
	}
});

// ---------------------------------------------------------------- HUD: the restyle hooks
block("hud hooks", () => {
	const t = body(HUD, "hzT19Tick");
	expect(/var scCard:Boolean = show && this\.hzScOwn\(m\);/.test(t) && /if\(scCard\) \{ m = this\.hzScMode\(m\); \}/.test(t), "hzT19Tick draws an owned scanner card as the item card / container list");
	expect(/var scan:Boolean = \(lastMode == 3 \|\| lastMode == 5\) && !this\.hzScOwn\(lastMode\);/.test(t), "an owned scanner card is Horizon's (masked vanilla); without the module it stays vanilla");
	expect(/if\(scCard && vr\)[\s\S]*?this\.hzScCardAt\(W \* s, H \* s, vr\)/.test(t), "the scanner card is placed by hzScCardAt");
	expect(/if\(!onLine && !scCard\)/.test(t), "the scanner card skips the object-ring push (the game hides that ring in the scanner modes)");
	expect(/private static const HZ_SCALE:Number = __HZ_SCALE__;/.test(HUD), "one HUD source for hudmenu and hudmenu_lrg (HZ_SCALE token: 1 and 1.07), so both get the scanner card");
	expect(t.indexOf("hz38Vanilla(rw,aw,kind,prompt,okCard)") >= 0 && body(HUD, "hz38HideVanilla").indexOf("hzVanMaskOn") >= 0, "the game's widget is hidden by the existing mask only (it is not replaced and still takes input)");
	for (const n of NEW_FNS) {
		const f = R.fnText(HUD, n);
		expect(f != null, n + " exists");
		expect(f != null && !NO_POLL.test(f.body), n + ": no frame hook, timer, polling, bounds, search, file read or new string");
	}
	expect(!NO_POLL.test(t.slice(t.indexOf("var scCard"), t.indexOf("var rb:Boolean"))), "the hzT19Tick lines add no frame hook, timer or search");
	expect((HUD.match(/addEventListener\(Event\.ENTER_FRAME/g) || []).length === (HUD_BASE_ENTER()), "no new ENTER_FRAME listener in the HUD block");
});
function HUD_BASE_ENTER() {
	const b = G.readBase(root, BASE);
	if (b.skip || b.src == null) return (HUD.match(/addEventListener\(Event\.ENTER_FRAME/g) || []).length;
	return (R.stripComments(b.src).match(/addEventListener\(Event\.ENTER_FRAME/g) || []).length;
}

// ---------------------------------------------------------------- no new ini key, no new string
block("no ini key, no string", () => {
	const langs = ["de", "en", "es-mx", "es", "fr", "it", "ja", "pl", "pt-br", "zh-cn"];
	const ini = G.readBase(root, BASE, "Interface/HorizonUI/HorizonUI.default.ini");
	if (ini.skip) { expect(true, "SKIP base compare: " + ini.why); return; }
	expect(ini.src != null, "base default ini readable (" + ini.why + ")");
	const keys = (s) => s.split("\n").filter((l) => /^\s*[A-Za-z]\w*\s*=/.test(l)).map((l) => l.split("=")[0].trim()).join(",");
	expect(keys(ini.src) === keys(rd("Interface/HorizonUI/HorizonUI.default.ini")), "the default ini has the same keys (no new switch: on by default)");
	const bk = G.readBase(root, BASE).src || "";
	const k40 = (s) => { const m = s.match(/private static const HZ40_SCAN_KEYS:Array = [^\n]*/); return m ? m[0] : ""; };
	expect(k40(bk) === k40(HUD_RAW) && k40(HUD_RAW).length > 0, "the [Scanner] key table is unchanged");
	let same = 0;
	for (const l of langs) {
		const rel = "Data/SFSE/Plugins/HorizonUI/Localization/" + l + ".json";
		const b = G.readBase(root, BASE, rel);
		if (b.src != null && b.src === rd(rel)) same++;
	}
	expect(same === 10, "all 10 language files are unchanged: no new user-facing string (" + same + "/10)");
});

// ---------------------------------------------------------------- mode mapping
block("modes", () => {
	const mk = (mod) => {
		const h = R.baseHost({ hz30Mod: mod });
		for (const n of ["hzScOwn", "hzScMode", "hzTgCtxLiveOf"]) R.bind(h, HUD, n);
		return h;
	};
	const on = mk({ scanner: 1 }), off = mk({});
	expect(on.hzScOwn(3) && on.hzScOwn(5) && !on.hzScOwn(2) && !on.hzScOwn(4) && !on.hzScOwn(0), "with the scanner module, only uMode 3 and 5 are scanner cards");
	expect(on.hzScMode(3) === 2 && on.hzScMode(5) === 4 && on.hzScMode(1) === 1 && on.hzScMode(4) === 4, "3 is drawn as the item card, 5 as the container list");
	expect(!off.hzScOwn(3) && !off.hzScOwn(5) && off.hzScMode(3) === 3 && off.hzScMode(5) === 5, "without the scanner module the game's scanner card is left alone");
	const act = (m) => ({ bShowRolloverActivation: true, uMode: m });
	expect(on.hzTgCtxLiveOf(act(3)) && on.hzTgCtxLiveOf(act(5)), "the context icon is live on an owned scanner card");
	expect(!off.hzTgCtxLiveOf(act(3)) && !off.hzTgCtxLiveOf(act(5)) && off.hzTgCtxLiveOf(act(2)) && off.hzTgCtxLiveOf(act(4)), "without the module scanner modes stay off; other modes unchanged");
	expect(!on.hzTgCtxLiveOf({ bShowRolloverActivation: false, uMode: 5 }), "no card when the game hides the prompt");
});

// ---------------------------------------------------------------- layout: no overlap with the scanner's own placement
const HC = consts(HUD_RAW, "HZ_SC_\\w+");
const SC = consts(HZS_RAW, "HZS_(?:GAP|CW|KMIN)");
function vrect() { return { x: 0, y: 0, width: 1920, height: 1080, left: 0, top: 0, right: 1920, bottom: 1080 }; }
class Point { constructor(x, y) { this.x = x; this.y = y; } }
function hudHost(scale, hudScale, cfg) {
	const h = R.baseHost(Object.assign({ HZ_SCALE: scale, hzHudScale: hudScale, hzMargin: 40, Math, Number, String, Point,
		hz30Mod: { scanner: 1 }, hzScB: null, hzScBC: null, hzScBV: null, hzScBH: NaN, hzScBM: NaN, hzScPt: null, hz41V: null, hz41VBox: null }, HC));
	h.hz40C = Object.assign({ ScanMargin: -1 }, cfg || {});
	h.hz40Cfg = () => h.hz40C;
	for (const n of NEW_FNS) R.bind(h, HUD, n);
	return h;
}
// the scanner's own placement, run from the shipped hzsAt / hzsPlace with realistic panel sizes
function scanRects(lrg, hudScale, cfg) {
	const k0 = lrg ? 1.07 : 1;
	const P = {};
	for (const n of ["Planet", "Bioscan", "Signals", "Traits", "Social", "Compass", "Head", "Mode", "Hints", "Info"]) P[n] = { x: 0, y: 0, scaleX: 1, scaleY: 1, visible: true };
	const h = R.baseHost(Object.assign({ HZS_SCALE: k0, HZS_LRG: lrg, Math, Number, String, hzsP: P, hzsVr: vrect(),
		hzsS: { HudScale: hudScale, Margin: 40 }, hzsC: Object.assign({ ScanMargin: -1 }, cfg || {}),
		hzsSz: { Planet: [400, 236], Bioscan: [400, 190], Signals: [400, 250], Traits: [400, 230], Social: null, Info: null, Compass: [560, 44], Head: [80, 28], Mode: [220, 32], Hints: [640, 40] } }, SC));
	for (const n of ["hzsF", "hzsK", "hzsMargin", "hzsKeyOf", "hzsAt", "hzsPlace"]) R.bind(h, HZS, n);
	h.hzsPlace();
	const out = [];
	for (const n of ["Planet", "Bioscan", "Signals", "Traits", "Compass", "Head", "Mode", "Hints"]) {
		const sz = h.hzsSz[n], k = n === "Head" ? h.hzsK("Compass") : h.hzsK(n);
		out.push({ n, x: P[n].x, y: P[n].y, w: sz[0] * k, h: sz[1] * k });
	}
	// world tag, reticle ring and RANGE pill (hzsDrawRet): generous boxes
	const cx = 960, cy = 540, tk = h.hzsK("WorldTag");
	out.push({ n: "WorldTag", x: Math.round(Math.max(8, cx - 370 * k0)), y: Math.round(cy + 34 * k0), w: 250 * tk, h: 90 * tk });
	out.push({ n: "Reticle", x: cx - 54 * k0, y: cy - 54 * k0, w: 108 * k0, h: 108 * k0 });
	out.push({ n: "Range", x: cx - 110 * k0, y: cy + 88 * k0, w: 220 * k0, h: 28 * k0 });   // room for a long localized label
	return out;
}
function hit(a, b) { return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h; }
// Hard: never over the scanner's panels, top stack, world tag or the kept vitals strip, on screen, in every case.
// Soft: clear of Horizon's reticle ring and RANGE pill too. Required for the default layout (std and lrg, HudScale
// 0.8 and 1) with the item, compare and five-row list cards; elsewhere listed as a known limit when room runs out.
const SOFT = ["Reticle", "Range"];
const limits = [];
block("layout", () => {
	const cards = [["item", 300, 150, 1], ["compare", 330, 260, 1], ["list", 340, 290, 1.125], ["wide list", 400, 290, 1.125]];   // list: 48 + 5 rows x 28 + 10 + 42 + keys + 14, at ContainerScale 1.125; wide = long key row
	for (const lrg of [false, true]) {
		for (const hs of [0.8, 1, 1.25]) {
			for (const cfg of [{}, { ScanTraitsX: "C+300" }, { ScanSignalsScale: 1.4 }]) {
				const H = hudHost(lrg ? 1.07 : 1, hs, cfg);
				const obs = scanRects(lrg, hs, cfg);
				// the kept vitals strip (HUD): bottom center
				const vw = 420 * (lrg ? 1.07 : 1) * hs, vh = 64 * (lrg ? 1.07 : 1) * hs;
				H.hz41V = { visible: true };
				H.hz41VBox = { x: 960 - vw / 2, y: 1080 - 40 - vh, width: vw, height: vh };
				obs.push({ n: "Vitals", x: H.hz41VBox.x, y: H.hz41VBox.y, w: vw, h: vh });
				for (const [kind, W, Hh, sc] of cards) {
					const s = (lrg ? 1.07 : 1) * sc;
					const p = H.hzScCardAt(W * s, Hh * s, vrect());
					const c = { x: p.x, y: p.y, w: W * s, h: Hh * s };
					const all = obs.filter((o) => hit(c, o)).map((o) => o.n);
					const hard = all.filter((n) => SOFT.indexOf(n) < 0);
					const inside = c.x >= 0 && c.y >= 0 && c.x + c.w <= 1920 && c.y + c.h <= 1080;
					const tag = (lrg ? "lrg" : "std") + " HudScale " + hs + " " + JSON.stringify(cfg) + " " + kind + ": card at " + Math.round(c.x) + "," + Math.round(c.y) + " " + Math.round(c.w) + "x" + Math.round(c.h);
					expect(hard.length === 0 && inside, tag + " on screen, clear of the scanner panels, top stack, world tag and vitals" + (hard.length ? " (hits " + hard.join(",") + ")" : ""));
					const must = Object.keys(cfg).length === 0 && hs <= 1 && kind !== "wide list";
					if (must) expect(all.length === 0, tag + " also clear of the reticle and RANGE pill" + (all.length ? " (hits " + all.join(",") + ")" : ""));
					else if (all.length) limits.push(tag + " touches " + all.join(","));
				}
			}
		}
	}
	const H = hudHost(1, 1, {});
	const p = H.hzScCardAt(300, 150, vrect());
	expect(p.x >= 960 + 64 && Math.abs(p.y + 150 / 2 - 540) < 1, "default item card: right of the reticle, vertically centered on it (" + Math.round(p.x) + "," + Math.round(p.y) + ")");
	const q = H.hzScCardAt(340 * 1.125, 290 * 1.125, vrect());
	expect(q.x >= 960 + 64 && q.y + 290 * 1.125 <= 540 + 80 + 0.5, "default list: right of the reticle, its bottom above the RANGE pill (" + Math.round(q.x) + "," + Math.round(q.y) + ")");
	console.log("known limit (" + limits.length + " of 72 cases, reticle / RANGE only):");
	for (const l of limits) console.log("  " + l);
});

// ---------------------------------------------------------------- change-driven: cached band, reused point
block("cache", () => {
	const H = hudHost(1, 1, {});
	const vr = vrect();
	let n = 0;
	const k = H.hzScK;
	H.hzScK = function () { n++; return k.apply(H, arguments); };
	const b1 = H.hzScBand(vr);
	const first = n;
	const b2 = H.hzScBand(vr);
	expect(first > 0 && n === first && b1 === b2, "the band is computed once and reused while nothing changed (" + first + " size reads, then 0)");
	const p1 = H.hzScCardAt(300, 150, vr), p2 = H.hzScCardAt(310, 160, vr);
	expect(p1 === p2 && n === first, "placement reuses one Point and the cached band (no allocation per frame)");
	H.hzHudScale = 1.25;
	H.hzScBand(vr);
	expect(n > first, "a HudScale change recomputes the band");
	const m = n;
	H.hz40C = { ScanMargin: -1 };
	H.hzScBand(vr);
	expect(n > m, "a settings reload (new [Scanner] values) recomputes the band");
	const q = n;
	H.hzScBand(vrect());
	expect(n > q, "a new visible rect recomputes the band");
});

R.finish("scanner_item_card");
