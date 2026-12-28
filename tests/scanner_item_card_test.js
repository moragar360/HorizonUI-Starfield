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
const NEW_FNS = ["hzScOwn", "hzScMode", "hzScCfg", "hzScM", "hzScK", "hzScAdd", "hzScPX", "hzScMovedY", "hzScPY", "hzScBand", "hzScVit", "hzScFits", "hzScCardAt", "hzScUserAt", "hzScTry", "hzScLeast"];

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
		const hostRaw = rd("actionscript/scanner/hzs_host.as");
		const want = hostRaw.slice(hostRaw.indexOf(S), hostRaw.indexOf(E) + E.length).split("__HZS_LRG__").join(lrg);
		const name = rel.split("/")[2];
		expect(t.indexOf(want) > 0, name + " carries the thin scanner host exactly (spliced)");
		expect(HUD_RAW.indexOf(HZS_RAW.slice(HZS_RAW.indexOf(S), HZS_RAW.indexOf(E) + E.length).split("__HZS_LRG__").join("HZ_SCALE > 1")) > 0, "the HUD carries the scanner drawing block exactly (spliced)");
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
	expect(/if\(scCard && vr\)[\s\S]*?this\.hzScCardAt\(W, H, s, vr\)/.test(t), "the scanner card is placed by hzScCardAt");
	expect(/if\(sig != this\.hzT19Sig\)/.test(t) && /this\.hzT19Content\(kind,show \? a : null,aw,sel,start\)/.test(t), "the scanner item card and container list rebuild on the content-change edge only");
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

// ---------------------------------------------------------------- ScanCard keys, Arrange Scanner, languages
block("ini, arrange, languages", () => {
	const langs = ["de", "en", "es-mx", "es", "fr", "it", "ja", "pl", "pt-br", "zh-cn"];
	const ini = rd("Interface/HorizonUI/HorizonUI.default.ini");
	expect(/\nScanCardX=-1\nScanCardY=-1\n/.test(ini), "default ini has ScanCardX / ScanCardY at -1 (the free spot, on by default)");
	expect(ini.indexOf("ScanVitalsY=-1\n; ScanCardX") >= 0, "ScanCard keys follow ScanVitalsY, matching the HUD writer order");
	expect(/\["ScanCardX","p","-1",0,0\],\["ScanCardY","p","-1",0,0\]/.test(HUD_RAW), "HUD [Scanner] table saves and loads ScanCardX / ScanCardY");
	expect(HUD_RAW.indexOf('"ScanCardX":["ScanCardX / ScanCardY') >= 0, "the user.ini writer comments ScanCardX / ScanCardY");
	expect(/\/\^Scan\\w\+\(X\|Y\|Scale\|Compact\)\$\//.test(body(HUD, "hz40Reset")), "RESET SCANNER LAYOUT restores ScanCardX / ScanCardY with the other Scan*X/Y keys");
	expect(HUD_RAW.indexOf('"Info","Card","Vitals"') >= 0 && HUD_RAW.indexOf('"ITEM CARD"') >= 0, "ARRANGE SCANNER lists the item card");
	expect(/pn == "Social" \|\| pn == "Card"/.test(body(HUD, "hz41SAOn")), "the item card mock is always shown in ARRANGE SCANNER");
	expect(/hzScCardAt\(/.test(body(HUD, "hz41SALayout")) && /hz41Pos\("Card"/.test(body(HUD, "hz41SALayout")), "ARRANGE SCANNER places the mock card from the live spot, then ScanCardX / ScanCardY");
	expect(/hzSetPend\["Scan" \+ pn \+ "X"\]/.test(body(HUD, "hz41SAStore")), "a drag stores ScanCardX / ScanCardY through the shared Arrange Scanner writer");
	expect(HUD_RAW.indexOf("Opens a mock scanner on the HUD so you can drag panels, the kept vitals, and the item card, then save.") >= 0, "F11 Arrange Scanner help names the item card");
	const item = { en: "ITEM CARD", de: "GEGENSTANDSKARTE", fr: "CARTE D'OBJET", it: "SCHEDA OGGETTO", es: "TARJETA DE OBJETO", "es-mx": "TARJETA DE OBJETO", ja: "アイテムカード", pl: "KARTA PRZEDMIOTU", "pt-br": "CARTÃO DE ITEM", "zh-cn": "物品卡片" };
	for (const l of langs) {
		const j = JSON.parse(rd("Data/SFSE/Plugins/HorizonUI/Localization/" + l + ".json"));
		expect(j.hud.hud_label.item_card === item[l], l + " has ITEM CARD");
		const line = j.settings.line._hz41arrscan || "";
		const det = j.settings.details._hz41arrscan || "";
		const help = (j.hud.help && j.hud.help.opens_a_mock_scanner_on_the_hud_so_you_can_drag) || "";
		expect(line.length > 20 && det === line && help === line, l + " Arrange Scanner help is updated and consistent");
		if (l !== "en") expect(line.indexOf("item card") < 0 && det.indexOf("kept vitals, then save") < 0, l + " Arrange Scanner help is translated");
	}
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

// ---------------------------------------------------------------- layout: zero overlap with everything Horizon's scanner draws
// Hard requirement: the placed card (after any shrink) never meets a scanner side panel, the top stack (compass,
// heading, mode, hints), the world tag with its flag chips, the reticle ring, the RANGE pill, or the kept vitals strip,
// and stays on screen. Obstacles come from the scanner's own hzsAt / hzsPlace on realistic panel sizes. Every case is
// required; there is no known-limit bucket.
const HC = consts(HUD_RAW, "HZ_SC_\\w+");
function vrect(w, h) { w = w || 1920; h = h || 1080; return { x: 0, y: 0, width: w, height: h, left: 0, top: 0, right: w, bottom: h }; }
class Point { constructor(x, y) { this.x = x; this.y = y; } }
const POS_DEF = {};
for (const n of ["Planet", "Bioscan", "Signals", "Traits", "Social", "Compass", "Mode", "Hints", "Info", "Card"]) { POS_DEF["Scan" + n + "X"] = "-1"; POS_DEF["Scan" + n + "Y"] = "-1"; }
const NEW2 = ["hzScOwn", "hzScMode", "hzScCfg", "hzScM", "hzScK", "hzScAdd", "hzScPX", "hzScMovedY", "hzScPY", "hzScBand", "hzScVit", "hzScFits", "hzScCardAt", "hzScUserAt", "hzScTry", "hzScLeast"];
function hudHost(scale, hudScale, cfg) {
	const h = R.baseHost(Object.assign({ HZ_SCALE: scale, hzHudScale: hudScale, hzMargin: 40, Math, Number, String, Point, Array,
		hz30Mod: { scanner: 1 }, hzScO: null, hzScV: null, hzScN: 0, hzScBC: null, hzScBV: null, hzScBH: NaN, hzScBM: NaN, hzScPt: null,
		hzScFit: 1, hzScFitA: 1, hzScPW: NaN, hzScPH: NaN, hzScPS: NaN, hzScPKX: "", hzScPKY: "", hzScPVx: NaN, hzScPVy: NaN, hzScPVw: NaN, hzScPVh: NaN, hzScPVv: false, hzScPOk: false, hzScLeastOn: false,
		hz41SA: false, hzSetPend: null, hz41V: null, hz41VBox: null }, HC));
	h.hz40C = Object.assign({ ScanMargin: -1 }, POS_DEF, cfg || {});
	h.hz40Cfg = () => h.hz40C;
	for (const n of NEW2) R.bind(h, HUD, n);
	return h;
}
// the scanner's own placement, run from the shipped hzsAt / hzsPlace
function scanRects(lrg, hudScale, cfg, vw) {
	const k0 = lrg ? 1.07 : 1;
	const P = {};
	for (const n of ["Planet", "Bioscan", "Signals", "Traits", "Social", "Compass", "Head", "Mode", "Hints", "Info"]) P[n] = { x: 0, y: 0, scaleX: 1, scaleY: 1, visible: true };
	const h = R.baseHost({ HZS_SCALE: k0, HZS_LRG: lrg, HZS_GAP: 14, HZS_CW: 400, HZS_KMIN: 0.78, Math, Number, String, hzsP: P, hzsVr: vrect(vw),
		hzsS: { HudScale: hudScale, Margin: 40 }, hzsC: Object.assign({ ScanMargin: -1 }, POS_DEF, cfg || {}) });
	for (const n of ["hzsF", "hzsK", "hzsMargin", "hzsKeyOf", "hzsAt", "hzsPlace"]) R.bind(h, HZS, n);
	// generous panel sizes (8 signals, long trait lists), stacked as the scanner stacks them
	const sizes = { Planet: [400, 250], Bioscan: [400, 210], Signals: [400, 300], Traits: [400, 260], Social: null, Info: null, Compass: [640, 58], Head: [80, 28], Mode: [220, 32], Hints: [760, 40] };
	h.hzsSz = sizes;
	h.hzsPlace();
	const out = [];
	for (const n of ["Planet", "Bioscan", "Signals", "Traits", "Compass", "Head", "Mode", "Hints"]) {
		const sz = sizes[n], k = n === "Head" ? h.hzsK("Compass") : h.hzsK(n);
		out.push({ n, x: P[n].x, y: P[n].y, w: sz[0] * k, h: sz[1] * k });
	}
	// world tag (with its flag chips, 28 above, and one wrapped name line), reticle ring, RANGE pill (hzsDrawRet)
	const cx = (vw || 1920) / 2, cy = 540, tk = h.hzsK("WorldTag");
	out.push({ n: "WorldTag", x: Math.round(Math.max(8, cx - 370 * k0)), y: Math.round(cy + 34 * k0) - 52 * tk, w: 250 * tk, h: 52 * tk + 96 * tk });
	out.push({ n: "Reticle", x: cx - 53 * k0, y: cy - 53 * k0, w: 106 * k0, h: 106 * k0 });
	out.push({ n: "Range", x: cx - 110 * k0, y: cy + 88 * k0, w: 220 * k0, h: 28 * k0 });
	return out;
}
function hit(a, b) { return a.x < b.x + b.w - 0.01 && b.x < a.x + a.w - 0.01 && a.y < b.y + b.h - 0.01 && b.y < a.y + a.h - 0.01; }
const LAYOUT = { cases: 0, shrunk: 0, least: 0, worst: [] };
let SILENT = false;
function layoutCase(lrg, hs, cfg, vp, kind, W, Hh, sc, vw) {
	vw = vw || 1920;
	const k0 = lrg ? 1.07 : 1;
	const H = hudHost(k0, hs, cfg);
	const obs = scanRects(lrg, hs, cfg, vw);
	const vscale = k0 * hs, vwid = 420 * vscale, vh = 64 * vscale;
	if (vp !== "none") {
		H.hz41V = { visible: true };
		H.hz41VBox = { x: vw / 2 - vwid / 2, y: vp === "bottom" ? 1080 - 40 - vh : 40, width: vwid, height: vh };
		obs.push({ n: "Vitals", x: H.hz41VBox.x, y: H.hz41VBox.y, w: vwid, h: vh });
	}
	const s = k0 * sc;
	const p = H.hzScCardAt(W, Hh, s, vrect(vw));
	const f = H.hzScFit;
	const c = { x: p.x, y: p.y, w: W * s * f, h: Hh * s * f };
	const bad = obs.filter((o) => hit(c, o)).map((o) => o.n);
	const M = 40;
	const inside = c.x >= M - 0.01 && c.y >= M - 0.01 && c.x + c.w <= vw - M + 0.01 && c.y + c.h <= 1080 - M + 0.01;
	const floor = s > 1 ? 1 / s : 1;
	const tag = (vw !== 1920 ? vw + "w " : "") + (lrg ? "lrg" : "std") + " HudScale " + hs + " " + JSON.stringify(cfg) + " vitals " + vp + " " + kind + ": card at " + Math.round(c.x) + "," + Math.round(c.y) + " " + Math.round(c.w) + "x" + Math.round(c.h) + " fit " + f.toFixed(3);
	LAYOUT.cases++;
	if (f < 0.9999) LAYOUT.shrunk++;
	if (!SILENT) expect(bad.length === 0 && inside, tag + " inside the edge distance, clear of the scanner panels, top stack, world tag, reticle, RANGE pill and vitals" + (bad.length ? " (hits " + bad.join(",") + ")" : "") + (inside ? "" : " (flush with the bezel)"));
	if (!SILENT) expect(f >= floor - 0.0001 && f <= 1.0001, tag + ": shrink stays at or above the 13 px floor (" + floor.toFixed(3) + ")");
	return { H, c, f, tag };
}
// round 3: scanner cards wider than the 270 wrap width are drawn 270 wide (long key rows wrap, the card grows taller).
// A wrapped wide list is modeled with its key rows on extra rows: +32 per extra key row (one keycap row 24 + gap 6,
// rounded up), for 1 and 2 extra rows. A container list that finds no free spot shows fewer rows (28 per row).
const WRAPW = 270;
function wrapped(kind, W, Hh, sc) {
	const w = Math.min(W, WRAPW);
	const wide = W > WRAPW;
	if (!/list/.test(kind) || !wide) return [[kind + (wide ? " wrapped" : ""), w, Hh, sc, /list/.test(kind)]];
	return [[kind + " wrapped, 1 extra key row", w, Hh + 32, sc, true], [kind + " wrapped, 2 extra key rows", w, Hh + 64, sc, true]];
}
const ROWCUT = { cases: 0, cut: 0, minVis: 5 };
block("layout", () => {
	const cards = [["item", 300, 150, 1], ["compare", 330, 260, 1], ["list", 340, 290, 1.125], ["wide list", 420, 290, 1.125], ["list at max size", 360, 290, 1.6], ["wide list at max size", 460, 290, 1.6], ["wide item", 420, 150, 1], ["wide compare", 460, 260, 1.6]];
	const layouts = [{}, { ScanTraitsX: "C+300" }, { ScanSignalsScale: 1.4 }, { ScanSignalsX: "C+120", ScanTraitsX: "C+120" }, { ScanSignalsScale: 1.6, ScanTraitsScale: 1.6 }, { ScanWorldTagScale: 1.6 }, { ScanSignalsY: "T+300" }];
	const run = (lrg, hs, cfg, vp, kind, W, Hh, sc, vw) => {
		let vis = 5, h = Hh, r;
		for (;;) {
			SILENT = true;
			r = layoutCase(lrg, hs, cfg, vp, kind + (vis < 5 ? " (" + vis + " rows)" : ""), W, h, sc, vw);
			if (!r.H.hzScLeastOn || vis <= 1 || !/list/.test(kind)) break;
			vis--; h -= 28; ROWCUT.cut++;
		}
		SILENT = false;
		r = layoutCase(lrg, hs, cfg, vp, kind + (vis < 5 ? " (" + vis + " rows)" : ""), W, h, sc, vw);
		ROWCUT.minVis = Math.min(ROWCUT.minVis, vis);
		return r;
	};
	for (const vw of [1920]) for (const lrg of [false, true]) for (const hs of [0.7, 0.8, 1, 1.25, 1.4]) for (const cfg of layouts) for (const vp of ["bottom", "top"]) for (const c of cards) for (const [kind, W, Hh, sc] of wrapped(c[0], c[1], c[2], c[3])) run(lrg, hs, cfg, vp, kind, W, Hh, sc, vw);
	const d = layoutCase(false, 1, {}, "bottom", "list", 340, 290, 1.125);
	expect(d.f === 1 && d.c.x >= 960 + 53, "default list keeps its own size, right of the reticle (" + d.tag + ")");
	const e = layoutCase(true, 1, {}, "bottom", "wide list wrapped", WRAPW, 290, 1.125);
	expect(e.c.x + e.c.w <= 1920, "default large UI wide list is on screen (" + e.tag + ")");
	expect(e.f === 1, "default large UI wide list keeps its own size (" + e.tag + ")");
	console.log("layout cases " + LAYOUT.cases + ", shrunk " + LAYOUT.shrunk + ", row cuts " + ROWCUT.cut + ", fewest rows " + ROWCUT.minVis);
});

// ---------------------------------------------------------------- copied sizes: the HZ_SC_* constants match the scanner source
block("constants", () => {
	const num = (re, src) => { const m = src.match(re); return m ? Number(m[1]) : NaN; };
	const S = HZS_RAW;
	const has = (re) => re.test(S);
	const C = HC;
	expect(C.HZ_SC_CW === num(/HZS_CW:Number = ([\d.]+)/, S), "HZ_SC_CW = HZS_CW (" + C.HZ_SC_CW + ")");
	expect(C.HZ_SC_KMIN === num(/HZS_KMIN:Number = ([\d.]+)/, S), "HZ_SC_KMIN = HZS_KMIN (" + C.HZ_SC_KMIN + ")");
	expect(C.HZ_SC_GAP === num(/HZS_GAP:Number = ([\d.]+)/, S), "HZ_SC_GAP = HZS_GAP (" + C.HZ_SC_GAP + ")");
	const rr = num(/Math.cos\(an\);\s*var ay:Number = c.y \+ ([\d.]+) \* k \* Math.sin/, S);
	expect(C.HZ_SC_RR >= rr && C.HZ_SC_RR <= rr + 2 && has(/g.lineStyle\(2,acc,200 \/ 255,true\);\s*var st:int = 0;/), "HZ_SC_RR covers the reticle ring radius " + rr + " and its stroke (" + C.HZ_SC_RR + ")");
	const HOST = rd("actionscript/scanner/hzs_host.as");
	const pt = num(/p.y = Math.round\(this.stage.stageHeight \* 0.5 \+ ([\d.]+) \* k\);/, HOST);
	expect(C.HZ_SC_PT === pt, "HZ_SC_PT = RANGE pill top " + pt);
	expect(C.HZ_SC_PH === 28 && /this\.hzsHostBox\(p,w,24,14,/.test(HOST), "HZ_SC_PH = RANGE pill height " + C.HZ_SC_PH);
	expect(C.HZ_SC_TAGX === num(/c.x - ([\d.]+) \* k\)\);/, S), "HZ_SC_TAGX = world tag left offset");
	expect(C.HZ_SC_TAGY === num(/var tpy:Number = Math.round\(c.y \+ ([\d.]+) \* k\);/, S), "HZ_SC_TAGY = world tag top offset");
	expect(C.HZ_SC_TAGW === num(/var tw:Number = ([\d.]+);/, S), "HZ_SC_TAGW = world tag width");
	const chip = num(/this.hzsRR\(tg,fx0,(-?[\d.]+),fcw,[\d.]+,/, S);
	expect(C.HZ_SC_TAGUP >= -chip + 20, "HZ_SC_TAGUP covers the flag chips (" + chip + ") and a wrapped line (" + C.HZ_SC_TAGUP + ")");
	expect(C.HZ_SC_TOP === num(/y = vr.top \+ ([\d.]+);/, S), "HZ_SC_TOP = compass top");
	const cmp = num(/var hh:Number = cmp \? [\d.]+ : ([\d.]+);/, S);
	const stack = S.match(/y \+= \(sz\[1\] \+ ([\d.]+) \+ ([\d.]+) \+ ([\d.]+)\) \* k;/);
	expect(C.HZ_SC_CMP === cmp + Number(stack[1]) + Number(stack[2]), "HZ_SC_CMP = compass " + cmp + " + gaps and heading (" + C.HZ_SC_CMP + ")");
	expect(C.HZ_SC_CMPW === num(/var wd:Number = ([\d.]+);/, S), "HZ_SC_CMPW = compass width");
	const modeH = num(/this.hzsCard\(g,w,([\d.]+),HZS_R_SMALL,-1\);/, S);
	expect(C.HZ_SC_MODEH === modeH, "HZ_SC_MODEH = mode height " + modeH);
	const mg = S.match(/y \+= \(sz\[1\] \+ ([\d.]+)\) \* k;/);
	expect(C.HZ_SC_MODEG === Number(mg[1]), "HZ_SC_MODEG = mode gap " + mg[1]);
	const hintH = num(/this.hzsCard\(p.graphics,w,([\d.]+),HZS_R_STRIP,-1\);/, S);
	expect(C.HZ_SC_HINTH === hintH, "HZ_SC_HINTH = hints height " + hintH);
	expect(C.HZ_SC_TAGH >= 52 + 30, "HZ_SC_TAGH covers the tag with its sub line (" + C.HZ_SC_TAGH + ")");
});

// ---------------------------------------------------------------- change-driven: cached obstacles and placement
block("cache", () => {
	const H = hudHost(1, 1, {});
	const vr = vrect();
	let n = 0;
	const k = H.hzScK;
	H.hzScK = function () { n++; return k.apply(H, arguments); };
	let tries = 0;
	const tr = H.hzScTry;
	H.hzScTry = function () { tries++; return tr.apply(H, arguments); };
	H.hzScCardAt(340, 290, 1.125, vr);
	const first = n, t1 = tries;
	const p1 = H.hzScPt;
	const p2 = H.hzScCardAt(340, 290, 1.125, vr);
	expect(first > 0 && n === first && t1 > 0 && tries === t1 && p1 === p2, "placement is computed once and reused while nothing changed (" + first + " size reads, " + t1 + " searches, then 0)");
	H.hzScCardAt(341, 290, 1.125, vr);
	expect(tries === t1 + 1 && n === first, "a card size change (list size) runs the placement again, not the obstacle rebuild");
	H.hzHudScale = 1.25;
	const t2 = tries;
	H.hzScCardAt(341, 290, 1.125, vr);
	expect(n > first && tries === t2 + 1, "a HudScale change rebuilds the obstacles and the placement");
	const m = n;
	H.hz40C = Object.assign({ ScanMargin: -1 }, POS_DEF);
	H.hzScCardAt(341, 290, 1.125, vr);
	expect(n > m, "a settings reload (new [Scanner] values) rebuilds the obstacles");
	const q = n;
	H.hzScCardAt(341, 290, 1.125, vrect());
	expect(n > q, "a new visible rect rebuilds the obstacles");
	const t3 = tries;
	H.hz41V = { visible: true };
	H.hz41VBox = { x: 700, y: 40, width: 400, height: 64 };
	H.hzScCardAt(341, 290, 1.125, H.hzScBV);
	expect(tries === t3 + 1, "a vitals strip that appears (here moved above center) runs the placement again");
	const t4 = tries;
	H.hz40C.ScanCardY = "B80";
	H.hzScCardAt(341, 290, 1.125, H.hzScBV);
	expect(tries === t4 + 1, "a saved ScanCardY runs the placement again");
	const t5 = tries;
	H.hzScCardAt(341, 290, 1.125, H.hzScBV);
	expect(tries === t5, "the saved spot is reused while ScanCardX / ScanCardY stay the same");
});

// ---------------------------------------------------------------- raised default Y, Moragar flush case, Arrange persist / reset
block("raised default and arrange", () => {
	const MORAGAR = {
		ScanPlanetX: "L0", ScanPlanetY: "C139", ScanBioscanX: "L0", ScanBioscanY: "B0",
		ScanSignalsX: "R0", ScanSignalsY: "C119", ScanTraitsX: "R0", ScanTraitsY: "B15",
		ScanSocialX: "C-240", ScanSocialY: "C110", ScanModeX: "C-14", ScanModeY: "B63",
		ScanHintsX: "C5", ScanHintsY: "T80", ScanVitalsX: "C-30", ScanVitalsY: "B0",
		ScanPlanetScale: 0.7, ScanBioscanScale: 0.7, ScanSignalsScale: 0.7, ScanTraitsScale: 0.7, ScanCompassScale: 0.7,
		ScanCardX: "C83", ScanCardY: "C85", ScanVitalsCompact: 1
	};
	// FIRST AID-sized container list at ContainerScale 1.125: the in-game card that sat on the bottom edge next to BIOSCAN.
	const W = 270, Hh = 210, sc = 1.125;
	const stock = hudHost(1, 1, {});
	const sp = stock.hzScCardAt(W, Hh, sc, vrect());
	const sh = Hh * sc * stock.hzScFit;
	expect(sp.y + sh <= 1080 - 40 + 0.01 && sp.y >= 40 - 0.01, "stock FIRST AID card stays inside the 40 px edge distance (y " + Math.round(sp.y) + ", bottom " + Math.round(sp.y + sh) + ")");
	expect(sp.x >= 40 - 0.01 && sp.x + W * sc * stock.hzScFit <= 1920 - 40 + 0.01, "stock FIRST AID card stays inside the side edge distance");

	const mora = hudHost(1, 0.8, MORAGAR);
	mora.hz41V = { visible: true };
	mora.hz41VBox = { x: 960 - 168, y: 1080 - 40 - 51, width: 336, height: 51 };
	// ContainerScale stays 1.125; HudScale 0.8 sizes the scanner panels, not this card.
	const mp = mora.hzScCardAt(W, Hh, sc, vrect());
	const mh = Hh * sc * mora.hzScFit;
	const mw = W * sc * mora.hzScFit;
	expect(mp.y + mh <= 1080 - 40 + 0.01, "Moragar's Choice FIRST AID card is raised off the bottom bezel (old bottom 1080, now " + Math.round(mp.y + mh) + ")");
	expect(mp.y >= 40 - 0.01, "Moragar's Choice FIRST AID card stays below the top edge distance");
	expect(mp.y + mh < 1080 - 8, "the raised card is not flush against the bottom beside BIOSCAN (y " + Math.round(mp.y) + ")");
	expect(mp.x >= 40 + 400 * 0.7 - 1, "the raised card stays clear of the left BIOSCAN stack (" + Math.round(mp.x) + ")");
	const saved = hudHost(1, 0.8, { ScanCardX: "C83", ScanCardY: "C85" }).hzScCardAt(W, Hh, sc, vrect());
	expect(Math.abs(mp.x - saved.x) < 0.6 && Math.abs(mp.y - saved.y) < 0.6, "Moragar's Choice uses the saved ScanCardX / ScanCardY spot (got " + Math.round(mp.x) + "," + Math.round(mp.y) + ")");
	expect(mp.x + mw <= mora.hz41VBox.x + 0.01 || mp.x >= mora.hz41VBox.x + mora.hz41VBox.width - 0.01 || mp.y + mh <= mora.hz41VBox.y + 0.01, "the raised card stays clear of the kept vitals strip");
	expect(mp.x >= 40 - 0.01 && mp.x + mw <= 1920 - 40 + 0.01, "the saved Moragar card stays inside the side edge distance");

	// 1440p uses the same 1920x1080 HUD units (pu = 1080 / ScreenHeight). Placement math is that rect.
	const p1440 = hudHost(1, 1, {}).hzScCardAt(W, Hh, sc, vrect());
	expect(p1440.y + Hh * sc <= 1040.01, "16:9 / 1440p HUD units keep the card above the bottom edge distance");

	const moved = hudHost(1, 1, { ScanCardX: "L120", ScanCardY: "T200" });
	const up = moved.hzScCardAt(W, Hh, sc, vrect());
	expect(Math.abs(up.x - (40 + 120)) < 0.6 && Math.abs(up.y - (40 + 200)) < 0.6, "ARRANGE SCANNER ScanCardX / ScanCardY place the card (got " + Math.round(up.x) + "," + Math.round(up.y) + ")");
	expect(moved.hzScFit === 1, "a saved spot keeps the card at its own size");
	moved.hz40C.ScanCardX = "-1";
	moved.hz40C.ScanCardY = "-1";
	moved.hzScPOk = false;
	const reset = moved.hzScCardAt(W, Hh, sc, vrect());
	expect(Math.abs(reset.x - sp.x) < 0.6 && Math.abs(reset.y - sp.y) < 0.6, "resetting ScanCardX / ScanCardY to -1 restores the default spot");

	const pending = hudHost(1, 1, {});
	pending.hz41SA = true;
	pending.hzSetPend = Object.assign({}, pending.hz40C, { ScanCardX: "R80", ScanCardY: "B60" });
	const live = pending.hzScCardAt(W, Hh, sc, vrect());
	expect(Math.abs(live.x - (1920 - 40 - 80 - W * sc)) < 0.6 && Math.abs(live.y - (1080 - 40 - 60 - Hh * sc)) < 0.6, "ARRANGE SCANNER pending ScanCardX / ScanCardY move the card before SAVE");
});

R.finish("scanner_item_card");
