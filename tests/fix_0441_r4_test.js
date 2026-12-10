// 0.44.1 round 4: one block per item (1 ship icon, 2 long F11 dropdowns scroll, 3 full interact card icon,
// 4 mission toast hold cap, 5 tutorial hint card, 6 even gap around the toast divider).
// Runs the production AS bodies on mock hosts. HZ_FIX_REV=<rev> reads the sources from that git revision instead
// (used to show each block fails on the revision before the fix: HZ_FIX_REV=6ffcf7a node tests/fix_0441_r4_test.js).
// Run: node tests/fix_0441_r4_test.js
// Author: Moragar. Last modified: 2026-12-07.
"use strict";

const fs = require("fs");
const path = require("path");
const cp = require("child_process");
const R = require("./lib/r3");

const root = R.root;
const REV = process.env.HZ_FIX_REV || "";
function src(rel) {
	if (REV) {
		try { return cp.execFileSync("git", ["show", REV + ":" + rel], { cwd: root, encoding: "utf8", maxBuffer: 1 << 27, stdio: ["ignore", "pipe", "ignore"] }).replace(/\r\n/g, "\n"); } catch (e) { return ""; }
	}
	return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n");
}
const AS = R.stripComments(src("actionscript/horizon_block.as"));
const HZC = R.stripComments(src("actionscript/comms/hzc_block.as"));
const INI = src("Interface/HorizonUI/HorizonUI.default.ini");
const expect = R.expect;
function body(s, n) { const f = R.fnText(s, n); return f ? f.body : ""; }
function block(name, fn) {
	try { fn(); } catch (e) { expect(false, name + ": threw " + String(e && e.message || e).split("\n")[0]); }
}
function bindX(h, s, n, fix) {
	const f = R.fnText(s, n);
	if (!f) throw new Error("missing function " + n);
	h[n] = R.mkFn(h, R.argNames(f.sig), fix ? fix(f.body) : f.body);
}
const NO_POLL = /ENTER_FRAME|addEventListener|new Timer|setTimeout|setInterval|getTimer|getBounds/;

// ---- item 1: the ship icon ----
block("item 1", () => {
	const h = R.baseHost({ hzTgCtxScanR: null });
	h.hzTgCtxLiveOf = () => true;
	let scan = {};
	h.hzTgCtxScan = () => scan;
	R.bind(h, AS, "hzTgCtxPick");
	// the ship's ramp / hatch is a load door (uDoorIcon 1): the old order drew the door rectangle for it
	scan = { ship: true };
	expect(h.hzTgCtxPick({ uMode: 0, uDoorIcon: 1 }, false) === "ship", "item 1: a ship prompt that is also a load door (BOARD on the ramp) is the ship icon, not the door rectangle");
	scan = { ship: true, locked: true };
	expect(h.hzTgCtxPick({ uMode: 0, uDoorIcon: 2 }, false) === "ship", "item 1: a locked ship hatch is still the ship icon");
	scan = {};
	expect(h.hzTgCtxPick({ uMode: 0, uDoorIcon: 1 }, false) === "door" && h.hzTgCtxPick({ uMode: 0, uDoorIcon: 1 }, false) !== "ship", "item 1: a plain door stays the door icon");
	scan = { locked: true };
	expect(h.hzTgCtxPick({ uMode: 0, uDoorIcon: 1 }, false) === "doorLock", "item 1: a locked plain door stays the locked door icon");
	// the drawing: one filled outline with wings and engines inside the 18 unit box
	const g = { pts: [], fills: 0, subpaths: 0, beginFill() { this.fills++; }, endFill() {}, lineStyle() {}, moveTo(x, y) { this.subpaths++; this.pts.push([x, y]); }, lineTo(x, y) { this.pts.push([x, y]); },
		curveTo(a, b, x, y) { this.pts.push([a, b], [x, y]); }, drawCircle(x, y, r) { this.subpaths++; this.pts.push([x - r, y - r], [x + r, y + r]); }, drawRect(x, y, w, hh) { this.subpaths++; this.pts.push([x, y], [x + w, y + hh]); },
		drawRoundRect(x, y, w, hh) { this.subpaths++; this.pts.push([x, y], [x + w, y + hh]); } };
	const fh = R.baseHost({});
	R.bind(fh, AS, "hzT19CtxFill");
	fh.hzT19CtxFill(g, "ship", 0, 0, 18, 0xffffff);
	const xs = g.pts.map((p) => p[0]), ys = g.pts.map((p) => p[1]);
	const w = Math.max(...xs) - Math.min(...xs), hh = Math.max(...ys) - Math.min(...ys);
	expect(g.fills === 1 && g.pts.length >= 14, "item 1: the ship is one filled outline with " + g.pts.length + " points (the old art was a 3 point triangle)");
	expect(w >= 14 && hh >= 14 && w <= 18.01 && hh <= 18.01 && Math.max(...xs.map(Math.abs)) <= 9.01 && Math.max(...ys.map(Math.abs)) <= 9.01, "item 1: the silhouette is " + w.toFixed(1) + " x " + hh.toFixed(1) + " inside the 18 unit box, centered on the slot");
	const xsym = xs.slice().sort((a, b) => a - b), mirrored = xsym.every((x, i) => Math.abs(x + xsym[xsym.length - 1 - i]) < 0.01);
	expect(mirrored, "item 1: the outline is left-right symmetric (nose up)");
	expect(g.subpaths === 2, "item 1: the cockpit is a cut-out in the same fill (2 subpaths, even-odd), no extra shape");
	// widest row (wings) is near the back; the nose is narrow
	const nose = g.pts.filter((p) => p[1] < -5 * 18 / 14).map((p) => Math.abs(p[0]));
	expect(nose.length > 0 && Math.max(...nose) < 2.5 && Math.max(...xs) > 8, "item 1: a narrow nose and wide swept wings (reads as a ship, not a box)");
	// cached: drawn only when the sprite is (re)built, never on a hover tick
	expect(body(AS, "hzT19Tick").indexOf("hzT19CtxFill") < 0 && body(AS, "hzTgCtxApply").indexOf("hzT19CtxFill") < 0, "item 1: the ship is drawn into the cached sprite, never on a tick");
});

// ---- item 2: long F11 dropdowns ----
function ddHost(n, ctrlY) {
	const names = Array.from({ length: n }, (_, i) => "C" + i);
	const row = { k: "ObjectRingColor", t: "a", pal: names.map(() => 0), names: names };
	const h = R.baseHost({ HZ51_DROP_ITEM: 24, HZ51_CTRL_W: 148, HZ51_DD_H: 28, HZ51_FOOT: 46, HZ_SET_TOP: 90, HZ_SET_KEYS: [], HZ_RULE_NAMES: [],
		hzSetDrop: -1, hzSetDropHi: 0, hzSetDropScroll: 0, hzSetDropVis: 0, hzSetFocus: 0, hzSetPend: { ObjectRingColor: 0 }, hzSetHits: [], hzSetFindOn: false, hzSetHexK: "", hzSetDropDrag: false, hzVehPad: 0, hz51Pad: false,
		hzSetTab: 0, hzSetRows: () => [row], hz51TypeChar: () => "", hz51FindOpen: () => false, hz51DropText: (r, s) => s, hz51T() {}, hz51Stroke() {}, hzSetLive() {}, hz51ListBox: () => ({ r: 900, y: 200 }),
		hzSetDropBox: { x: 700, y: ctrlY, w: 148, h: 28 }, Math: Math, commits: 0 });
	h.hz51HexCommit = () => { h.commits++; };
	for (const fnn of ["hz51OpenDrop", "hz51Key", "hz51DropWheel", "hz51DrawDrop", "hz51DropRect", "hz51DropOpts", "hz51DropPick", "hz51NotePad", "hz51DropTrack", "hz51HitAt"]) R.bind(h, AS, fnn);
	const g = { beginFill() {}, drawRoundRect() {}, endFill() {}, drawRect() {}, lineStyle() {}, moveTo() {}, lineTo() {} };
	h.draw = () => { h.hzSetHits = []; h.hz51DrawDrop(null, g, { fill: 0, txt: 0 }, 0, [row], 1260, 726); };
	h.row = row;
	return h;
}
block("item 2", () => {
	// a 15 item list whose control sits low in the window: the old rule opened it below in 5 rows
	const r15 = ddHost(15, 500).hz51DropRect(700, 500, 148, 28, 148, 15 * 24 + 8, 1260, 726, 46, 90);
	expect(r15.vis >= 15 && r15.y >= 90 && r15.y + r15.h <= 500, "item 2: a 15 item list near the bottom opens above, whole (" + r15.vis + " rows at y " + r15.y + ")");
	const r3 = ddHost(3, 300).hz51DropRect(700, 300, 148, 28, 148, 3 * 24 + 8, 1260, 726, 46, 90);
	expect(r3.y === 332 && r3.vis >= 3, "item 2: a short list with room below still opens below the control");
	// a 30 item list: the bigger side, and it scrolls by wheel, keys, LB / RB and the scroll bar
	const h = ddHost(30, 500);
	h.hz51OpenDrop(0, [h.row]); h.draw();
	const vis = h.hzSetDropVis;
	expect(vis >= 10 && vis < 30, "item 2: a 30 item list takes the bigger side and scrolls (" + vis + " of 30)");
	for (let i = 0; i < 40; i++) { h.hz51Key("wheeldown"); h.draw(); }
	expect(h.hzSetDropScroll === 30 - vis, "item 2: the mouse wheel reaches the last row (scroll " + h.hzSetDropScroll + ")");
	for (let i = 0; i < 40; i++) { h.hz51Key("wheelup"); h.draw(); }
	expect(h.hzSetDropScroll === 0, "item 2: and back to the top");
	h.hzSetDropHi = 0; h.draw();
	for (let i = 0; i < 29; i++) { h.hz51Key("down"); h.draw(); }
	expect(h.hzSetDropHi === 29 && h.hzSetDropScroll === 30 - vis, "item 2: keyboard / D-pad down walks to the last row and the list follows");
	h.hz51Key("tabprev"); h.draw();
	expect(h.hzSetDropHi === 29 - (vis - 1) && h.hzSetDropHi >= h.hzSetDropScroll, "item 2: LB pages the open list up by one screen (" + (vis - 1) + " rows)");
	h.hz51Key("tabnext"); h.draw();
	expect(h.hzSetDropHi === 29, "item 2: RB pages it back down");
	const trk = h.hzSetHits.filter((x) => x && x.id === "dtrk")[0];
	expect(!!trk && trk.n === 30 && trk.vis === vis, "item 2: the scroll bar is a hit target while the list scrolls");
	expect(h.hz51HitAt(trk.x + 2, trk.y + 2) === trk, "item 2: a click on the scroll bar hits the bar, not a row behind it");
	h.hz51DropTrack(trk, trk.ty); expect(h.hzSetDropScroll === 0, "item 2: dragging the bar to the top shows the first row");
	h.hz51DropTrack(trk, trk.ty + trk.th); expect(h.hzSetDropScroll === 30 - vis && h.hzSetDropHi >= h.hzSetDropScroll && h.hzSetDropHi < h.hzSetDropScroll + vis, "item 2: dragging it to the bottom shows the last row and keeps the highlight on screen");
	const short = ddHost(4, 300); short.hz51OpenDrop(0, [short.row]); short.draw();
	expect(short.hzSetHits.filter((x) => x && x.id === "dtrk").length === 0, "item 2: a list that fits has no scroll bar hit");
	// the hex field next to Object Ring Color swallowed every key and wheel notch while it had focus
	const hx = ddHost(30, 500);
	hx.hzSetHexK = "ObjectRingCustomColor";
	hx.hz51OpenDrop(0, [hx.row]); hx.draw();
	expect(hx.commits === 1 && hx.hzSetHexK === "", "item 2: opening a list commits and closes an open hex field");
	for (let i = 0; i < 5; i++) { hx.hz51Key("wheeldown"); hx.draw(); }
	expect(hx.hzSetDropScroll > 0, "item 2: so the wheel scrolls the list right after the hex field was used");
	const mouse = body(AS, "hzSettingsMouse");
	expect(/hzSetDropDrag/.test(mouse) && /"dtrk"/.test(mouse) && /hz51DropTrack/.test(mouse), "item 2: press on the bar starts a drag; move and release drive it (mouse events only)");
	expect(!NO_POLL.test(body(AS, "hz51DropTrack") + body(AS, "hz51DropRect") + body(AS, "hz51OpenDrop")), "item 2: change-driven: no timer, frame hook or getBounds");
});

// ---- item 3: the full interact card ----
block("item 3", () => {
	const c = body(AS, "hzT19Content");
	expect(c.indexOf("this.hzT19Tile(g,Math.round(W / 2),Number(L38.icy),HZ_ACCENT);") > 0, "item 3: the full card still draws its tile at the same spot");
	const tile = body(AS, "hzT19Tile");
	expect(/this\.hzTgCtxSlot\(true,cx,cy,HZ_TG_CTX_FULL_K\);/.test(tile), "item 3: the tile shows the cached context icon (hzTgCtxSlot at the tile center)");
	expect(tile.length > 0 && !/hzT19CtxFill|moveTo|lineTo|beginFill|drawCircle\(cx,cy,7/.test(tile.replace("this.hzTileDisc(g,cx,cy,rad,col,0.67);", "")), "item 3: the tile draws only the disc and ring; no per-type or neutral glyph on the card");
	const gen = [];
	const gg = { beginFill() {}, endFill() {}, lineStyle() {}, moveTo() {}, lineTo() {}, curveTo() {}, drawCircle(x, y, r) { gen.push(r); }, drawRect() {}, drawRoundRect() {} };
	const fh = R.baseHost({ HZ_TG_CTX_S: 18 }); R.bind(fh, AS, "hzTgCtxGenericArt"); fh.hzTgCtxGenericArt(gg, 0xffffff);
	expect(gen.length === 3 && /HZ_TG_CTX_GENERIC_ICON:Boolean = true;/.test(AS) && /: "generic"\) : "";/.test(body(AS, "hzTgCtxApply")), "item 3: unmatched targets get the cached generic sprite (the neutral ring and dot)");
	const m = AS.match(/HZ_TG_CTX_FULL_K:Number = ([\d.]+);/);
	expect(!!m && Number(m[1]) > 1 && Number(m[1]) <= 1.6, "item 3: the icon is scaled once to the tile (" + (m ? m[1] : "?") + "), from the same cached sprites");
	// the slot writes the scale only when it changes
	let writes = 0;
	const sp = { x: 0, y: 0, _s: 1 };
	Object.defineProperty(sp, "scaleX", { get() { return sp._s; }, set(v) { sp._s = v; writes++; } });
	Object.defineProperty(sp, "scaleY", { get() { return sp._s; }, set(v) { sp._s = v; writes++; } });
	const h = R.baseHost({ hzTgCtx: sp, hzTgCtxOn: false, hzTgCtxEnsure() {}, hzTgCtxApply() {} });
	R.bind(h, AS, "hzTgCtxSlot");
	h.hzTgCtxSlot(true, 100, 50, 1.3); const w1 = writes;
	for (let i = 0; i < 50; i++) h.hzTgCtxSlot(true, 100, 50, 1.3);
	expect(w1 === 2 && writes === 2 && sp._s === 1.3, "item 3: a steady card writes the scale once (2 writes, then none over 50 calls)");
	h.hzTgCtxSlot(true, 20, 10, 1); expect(sp._s === 1 && /k:Number = 1\)/.test(R.fnText(AS, "hzTgCtxSlot").sig), "item 3: the compact pill (default k = 1) puts the scale back to 1");
	const pick = body(AS, "hzTgCtxPick");
	expect(/return "generic";\s*$/.test(pick.trim() + "\n") || /return "generic";/.test(pick), "item 3: unmatched targets fall to the generic (neutral circle) icon");
});

// ---- item 4: the mission toast hold cap ----
block("item 4", () => {
	const h = R.baseHost({});
	R.bind(h, HZC, "hzcKeyBox");
	for (const [tw, th] of [[8, 16], [9, 17], [30, 16], [5, 13]]) {
		const b = h.hzcKeyBox({ textWidth: tw, textHeight: th }, 13);
		const line = Math.max(Math.ceil(th), 13);
		// 0.44.1 round 5: 2 px above and below and 6 px at the sides (the ring is now drawn 0.5 px inside, hzcCapDraw)
		expect(b.h === line + 4 && b.h <= Math.ceil(13 * 1.25) + 4, "item 4: key " + tw + "x" + th + ": the cap is " + b.h + " px tall, the 13 px line plus 2 px (was about 30)");
		expect(b.w === Math.max(b.h, Math.ceil(tw) + 12), "item 4: key " + tw + "x" + th + ": an even 6 px at each side (" + b.w + " wide)");
	}
	const row = body(HZC, "hzcHoldRow") + body(HZC, "hzcCapDraw");
	expect(/var pillH:Number = Math\.ceil\(hs \* 1\.25\) \+ 4;/.test(row) && /var r:Number = Math\.min\(kh,8\) \/ 2;/.test(row) && /this\.hzcCapDraw\(g,kt,hx,y,kw,pillH,/.test(row), "item 4: a row with no cap is the same line height, and the cap corners follow its height");
	expect(body(HZC, "hzcHoldFs").indexOf("return 13;") >= 0, "item 4: the hold text stays 13 px");
});

// ---- item 6: even gap around the divider ----
function toastRun(e) {
	const sets = [], lines = [];
	let rowY = null;
	const g = { beginFill() {}, endFill() {}, drawCircle() {}, lineStyle() {}, moveTo(x, y) { lines.push(y); }, lineTo() {}, drawRoundRect() {}, drawRect() {} };
	const mk = () => ({ kids: [], addChild(k) { this.kids.push(k); }, removeChildAt() { this.kids.shift(); }, get numChildren() { return this.kids.length; }, graphics: g });
	const h = R.baseHost({ HZC_TST_HEAD: ["A", "B", "C", "D", "E"], HZC_EDGE: 0.1, Shape: function () { return mk(); }, Math: Math,
		hzcToastScale: () => 1, hzcToastCol: () => 0xffffff, hzcHoldFs: () => 13, hzcLt: (s) => s, hzcFit() {}, hzcCard() {}, hzcToastIcon() {}, hzcToastBar() {},
		hzcField: () => ({ textWidth: 40, textHeight: 16, y: 0 }), hzcSet: (tf, t, role, size) => { sets.push(size); tf.textHeight = Math.ceil(size * 1.2); },
		hzcHoldRow: (s, gg, x, y) => { rowY = y; } });
	R.bind(h, HZC, "hzcKeyBox");
	bindX(h, HZC, "hzcToastDraw", (b) => b.replace(/Sprite\(e\.s\)/, "e.s"));
	const s = mk();
	const ev = Object.assign({ s: s, st: 0, title: "T", line: "", sub: "", hint: "", hintKey: "" }, e);
	h.hzcToastDraw(ev);
	return { H: ev.h, rowY: rowY, div: lines.length ? lines[lines.length - 1] : null, sets: sets };
}
block("item 6", () => {
	for (const [name, ev, base] of [["line", { line: "Go there" }, 73], ["line + sub", { line: "Go", sub: "Sub" }, 93], ["title only", {}, 48]]) {
		const a = toastRun(ev), b = toastRun(Object.assign({ hint: "SET MISSION ACTIVE", hintKey: "L" }, ev));
		const up = b.div - base, down = b.rowY - b.div;
		expect(up === down && up >= 9 && up <= 12, "item 6 (" + name + "): the divider has the same gap above and below (" + up + " / " + down + " px; was 2 / 6)");
		expect(a.rowY === null && a.H === (ev.line ? 88 : 66) + (ev.sub ? 22 : 0), "item 6 (" + name + "): with no hold row the toast keeps its height (" + a.H + ")");
		const capH = Math.ceil(13 * 1.2) + 4;   // 0.44.1 round 5: 2 px cap padding
		expect(b.H - a.H === capH + 12 + (2 * up - 8), "item 6 (" + name + "): with the hold row the card grows by the row plus the wider gaps (" + (b.H - a.H) + " px)");
		// before: H = base height + row + 12 and the row at base + 8, so the space under the row was base height + 4 - base
		expect(b.H - (b.rowY + capH) === a.H + 4 - base, "item 6 (" + name + "): the margin under the row is unchanged (" + (b.H - (b.rowY + capH)) + " px)");
		const bs = b.sets.slice(1, 1 + a.sets.length);   // b's first set is the key-cap probe
		expect(JSON.stringify(a.sets) === JSON.stringify(bs) && a.sets[0] === 13 && a.sets[1] === 19 && b.sets[0] === 13, "item 6 (" + name + "): no text size changes (" + a.sets.join(" / ") + ", hold 13)");
	}
});

// ---- item 5: the tutorial hint card ----
function tutHost(cfg) {
	let maskWrites = 0, sprites = 0, tipWrites = 0, builds = 0;
	const kids = [];
	const menu = R.baseHost({ hzcCfg: Object.assign({ TutorialCard: 1, Margin: 40 }, cfg || {}), hzcIniState: 1, hzcTutText: "", hzcTutCard: null, hzcTutLayer: null, hzcTutClip: null, hzcTutMask: null,
		hzcTutPrev: null, hzcTutMasked: false, hzcTutOk: false, Math: Math, isNaN: (v) => Number.isNaN(Number(v)) });
	menu.numChildren = 0;
	const addChild = (k) => { if (k.parent && k.parent.kids) k.parent.kids.splice(k.parent.kids.indexOf(k), 1); k.parent = menu; kids.push(k); menu.numChildren = kids.length; return k; };
	menu.kids = kids; menu.addChild = addChild; menu.getChildAt = (i) => kids[i];
	menu.removeChild = (k) => { kids.splice(kids.indexOf(k), 1); k.parent = null; menu.numChildren = kids.length; };
	function Spr() { sprites++; const s = { kids: [], parent: null, x: 0, y: 0, width: 300, graphics: { beginFill() {}, drawRect() {}, endFill() {} } }; s.addChild = (k) => { k.parent = s; s.kids.push(k); }; s.removeChild = (k) => { s.kids.splice(s.kids.indexOf(k), 1); k.parent = null; }; return s; }
	menu.NewSprite = Spr;
	menu.Point = function (x, y) { this.x = x; this.y = y; };
	menu.globalToLocal = (p) => p;
	menu.hzcVis = () => ({ x: 0, y: 0, width: 1920, height: 1080, bottom: 1080 });
	menu.hzcSnap = (v) => Math.round(v);
	menu.hzcTutDraw = () => { builds++; return Spr(); };
	const tip = { parent: null, _m: null, TipText_mc: {}, TipTextBox_mc: {}, __mc: true, localToGlobal: () => ({ x: 694, y: 61 }) };
	Object.defineProperty(tip, "mask", { get() { return tip._m; }, set(v) { tip._m = v; maskWrites++; } });
	for (const p of ["alpha", "visible", "scaleX", "scaleY"]) Object.defineProperty(tip, p, { get() { return 1; }, set() { tipWrites++; } });
	addChild({ parent: null, other: true });
	addChild(tip);
	const fix = (b) => b.replace(/c is MovieClip/g, "(c && c.__mc)").replace(/new Sprite\(\)/g, "NewSprite()").replace(/\bObject\(c\)/g, "(c)").replace(/(?<![.\w])getChildAt\(/g, "this.getChildAt(").replace(/(?<![.\w])numChildren\b/g, "this.numChildren").replace(/(?<![.\w])addChild\(/g, "this.addChild(");
	for (const n of ["hzcOnTut", "hzcTutOn", "hzcTutFind", "hzcTutPlain", "hzcTutApply", "hzcTutBuild", "hzcTutMaskOn", "hzcTutUnmask", "hzcTutFail"]) bindX(menu, HZC, n, fix);
	menu.stat = () => ({ maskWrites, sprites, tipWrites, builds });
	menu.tip = tip;
	return menu;
}
block("item 5", () => {
	expect(/BSUIDataManager\.Subscribe\("TutorialTips",this\.hzcOnTut\)/.test(body(HZC, "hzcInit")), "item 5: the card listens to the game's own TutorialTips data (every tip the TutorialTip clip shows)");
	const P = tutHost();
	expect(P.hzcTutPlain("USE [W][A][S][D] TO MOVE.") === "USE [W][A][S][D] TO MOVE." && P.hzcTutPlain("<font color='#fff'>PRESS</font> [E]<br>to use") === "PRESS [E] to use", "item 5: the tip text is read as plain text (tags and line breaks dropped)");
	expect(P.hzcTutPlain("PRESS <img src='Btn_A'> TO JUMP") === "" && P.hzcTutPlain("$TUTORIAL_MOVE") === "", "item 5: a button glyph or an unresolved $ key is left to the game's tip");
	const ph = R.baseHost({});
	R.bind(ph, HZC, "hzcTutWords"); R.bind(ph, HZC, "hzcTutParts");
	const parts = ph.hzcTutParts("USE [W][A][S][D] TO MOVE.");
	expect(parts.map((p) => (p.k ? "[" + p.s + "]" : p.s)).join(" ") === "USE [W] [A] [S] [D] TO MOVE." && parts.filter((p) => p.k).length === 4 && !parts[2].sp && parts[1].sp, "item 5: [W][A][S][D] are four key caps, the words stay words");
	// change-driven, mask-only
	const h = tutHost();
	h.hzcOnTut({ data: { sText: "USE [W][A][S][D] TO MOVE." } });
	let st = h.stat();
	expect(h.hzcTutCard != null && st.builds === 1 && h.tip.mask === h.hzcTutMask && h.hzcTutMask.x === -20000, "item 5: a tip builds one card and hides the game's clip with one off-screen mask");
	expect(h.hzcTutCard.y === 61 && h.hzcTutCard.x === Math.round((1920 - 300) / 2), "item 5: the card sits centered at the top of the game's tip");
	for (let i = 0; i < 100; i++) h.hzcOnTut({ data: { sText: "USE [W][A][S][D] TO MOVE." } });
	st = h.stat();
	expect(st.builds === 1 && st.maskWrites === 1, "item 5: the same text again does nothing (100 repeats: 1 build, 1 mask write)");
	const texts = ["PRESS [E] TO TALK", "", "HOLD [R] TO RELOAD", "PRESS [I] FOR INVENTORY", "", "SPRINT WITH [SHIFT]"];
	for (let r = 0; r < 20; r++) for (const t of texts) h.hzcOnTut({ data: { sText: t } });
	st = h.stat();
	expect(st.tipWrites === 0, "item 5: no alpha, visible or scale write on the game's tip (its open / dismiss timeline keeps running)");
	expect(st.sprites === 1 + 1 + st.builds && h.hzcTutMask != null, "item 5: one mask Sprite and one layer ever made (" + st.sprites + " Sprites for " + st.builds + " cards)");
	h.hzcOnTut({ data: { sText: "" } });
	expect(h.hzcTutCard == null && h.tip.mask === h.hzcTutMask, "item 5: an empty text (the game's dismiss) removes the card; the game's closing tip stays hidden");
	h.hzcOnTut({ data: { sText: "PRESS <img src='Btn_A'> TO JUMP" } });
	expect(h.hzcTutCard == null && h.tip.mask === null, "item 5: a tip the card cannot draw shows the game's clip again");
	h.hzcOnTut({ data: { sText: "PRESS [E] TO TALK" } });
	h.hzcCfg.TutorialCard = 0; h.hzcTutApply();
	expect(h.hzcTutCard == null && h.tip.mask === null, "item 5: F11 off (live apply) removes the card and gives the clip its old mask back");
	h.hzcCfg.TutorialCard = 1; h.hzcTutApply();
	expect(h.hzcTutCard != null && h.tip.mask === h.hzcTutMask, "item 5: F11 on again redraws the current tip");
	const f = tutHost();
	f.hzcOnTut({ data: { sText: "PRESS [E] TO TALK" } });
	expect(f.hzcTutCard != null && f.tip.mask === f.hzcTutMask, "item 5: setup for the error path: a tip is showing");
	f.hzcTutDraw = () => { throw new Error("x"); };
	f.hzcOnTut({ data: { sText: "PRESS [R] TO RELOAD" } });
	expect(f.hzcTutCard == null && f.tip.mask === null, "item 5: an error in the draw leaves the game's tip showing (never a hidden hint)");
	const n0 = tutHost({ TutorialCard: 1 }); n0.hzcIniState = 0; n0.hzcOnTut({ data: { sText: "PRESS [E]" } });
	expect(n0.tip.mask === null, "item 5: before the settings are read the game's tip shows");
	const all = ["hzcOnTut", "hzcTutOn", "hzcTutFind", "hzcTutPlain", "hzcTutParts", "hzcTutWords", "hzcTutApply", "hzcTutBuild", "hzcTutDraw", "hzcTutMaskOn", "hzcTutUnmask", "hzcTutFail"].map((n) => body(HZC, n)).join("\n");
	expect(all.length > 2000 && !NO_POLL.test(all), "item 5: no timer, listener, frame hook or getBounds in the tutorial card");
	expect(!/\.alpha\s*=[^=]|\.visible\s*=[^=]|gotoAnd|\.stop\(\)|\.play\(\)/.test(body(HZC, "hzcTutBuild") + body(HZC, "hzcTutMaskOn") + body(HZC, "hzcTutUnmask") + body(HZC, "hzcTutFind")), "item 5: the vanilla clip is hidden by the mask only (no alpha / visible / timeline call)");
	const draw = body(HZC, "hzcTutDraw");
	expect(/this\.hzcKeyBox\(tf,hs\)/.test(draw) && /var hs:Number = this\.hzcHoldFs\(\);/.test(draw) && /"hnm",hs/.test(draw) && /this\.hzcCard\(g,/.test(draw) && /hzcV3Icon\(g,"info"/.test(draw), "item 5: Horizon message-card style with 13 px key caps from the toast cap (hzcKeyBox)");
	// default on, F11 toggle, ini, l10n
	expect(/"TutorialCard":1/.test(HZC.match(/private var hzcCfg:Object = \{[^\n]*/)[0]), "item 5: default on in the Comms config");
	expect(/\["TutorialCard","b",1,0,1,"comms"\]/.test(AS) && /HZ31_DEF:Object = \{[^\n]*"TutorialCard":1/.test(AS), "item 5: the F11 setting is a comms switch, default 1");
	expect((AS.match(/\{"k":"TutorialCard","l":"TUTORIAL HINT CARD","t":"b"/g) || []).length === 2, "item 5: the toggle is on the message-card page and in the Comms list");
	expect(/\[Comms\][\s\S]*\nTutorialCard=1\r?\n/.test(INI), "item 5: the default ini has TutorialCard=1 under [Comms]");
	const langs = ["en", "de", "fr", "es", "es-mx", "it", "ja", "pl", "pt-br", "zh-cn"];
	let have = 0;
	for (const l of langs) {
		const t = src("Data/SFSE/Plugins/HorizonUI/Localization/" + l + ".json");
		try { const d = JSON.parse(t); if (d.settings.details.TutorialCard && d.settings.line.TutorialCard && d.hud.hud_label.tutorial_hint_card && d.hud.hud_label.tutorial_hints && d.hud.help.shows_the_game_s_tutorial_and_help_tips_as_a_hor && d.hud.help.horizon_card_for_the_game_s_tutorial_and_help_ti) have++; } catch (e) { }
	}
	expect(have === 10, "item 5: all 10 languages have the new strings (" + have + "/10)");
	for (const rel of ["actionscript/imp/imp/scripts/HUDMessagesMenu.as", "actionscript/imp/imp-Lrg/scripts/HUDMessagesMenu.as"]) {
		const t = src(rel);
		expect(t.indexOf("private function hzcTutBuild(") > 0 && t.indexOf("Subscribe(\"TutorialTips\"") > 0, "item 5: " + rel.split("/")[2] + " carries the card (spliced)");
	}
});

R.finish("fix_0441_r4");
