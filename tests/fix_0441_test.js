// 0.44.1 fix batch: one block per item (1 context icon cost, 2 icon size, 3 vehicle / terminal icons, 4 scanner name once,
// 5 Target card OFF after a live F11 toggle equals a fresh load with it off, 6 quest off-planet line, 7 mission toast hold cap).
// Runs the production AS bodies on mock hosts. HZ_FIX_REV=<rev> reads the AS sources from that git revision instead
// (used to show each block fails on the revision before the fix).
// Run: node tests/fix_0441_test.js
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
const HZS = R.stripComments(src("actionscript/scanner/hzs_block.as"));
const HZC = R.stripComments(src("actionscript/comms/hzc_block.as"));
const expect = R.expect;
function body(s, n) { const f = R.fnText(s, n); return f ? f.body : ""; }
function constOf(s, n) { const m = s.match(new RegExp("const " + n + ":(?:String|Number|Array|Boolean) = ([^;]*);")); return m ? eval(m[1]) : undefined; }
function block(name, fn) {
	try { fn(); } catch (e) { expect(false, name + ": threw " + String(e && e.message || e).split("\n")[0]); }
}
// r3's toJs reads Sprite(x) as a cast; a constructor call is renamed first
function bindAs(h, s, n) {
	const f = R.fnText(s, n);
	if (!f) throw new Error("missing function " + n);
	h[n] = R.mkFn(h, R.argNames(f.sig), f.body.replace(/new (Sprite|ColorTransform)\(/g, "new New$1("));
}
function rng(seed) { let s = seed >>> 0 || 1; return () => { s = (s * 1664525 + 1013904223) >>> 0; return s / 4294967296; }; }

// ---- mock display objects: script writes to alpha / visible / transform / scale are counted, the game's own writes
// go through g*(), and a script alpha / transform write takes the clip off its timeline (Scaleform AcceptAnimMoves) ----
let SCRIPT_WRITES = 0;
function Clip(name, doc) {
	const c = { name: name, parent: null, kids: [], __doc: !!doc, mask: null, detached: false, writes: 0, _a: 1, _v: true, _sx: 1, _ct: null };
	Object.defineProperty(c, "alpha", { get() { return c._a; }, set(v) { c._a = v; c.writes++; c.detached = true; SCRIPT_WRITES++; } });
	Object.defineProperty(c, "visible", { get() { return c._v; }, set(v) { c._v = v; c.writes++; SCRIPT_WRITES++; } });
	Object.defineProperty(c, "scaleX", { get() { return c._sx; }, set(v) { c._sx = v; c.writes++; c.detached = true; SCRIPT_WRITES++; } });
	Object.defineProperty(c, "transform", { get() { return { set colorTransform(v) { c._ct = v; c.writes++; c.detached = true; SCRIPT_WRITES++; } }; } });
	Object.defineProperty(c, "numChildren", { get() { return c.kids.length; } });
	c.getChildAt = (i) => c.kids[i];
	c.addChild = (k) => { if (k.parent && k.parent.kids) k.parent.kids.splice(k.parent.kids.indexOf(k), 1); k.parent = c; c.kids.push(k); return k; };
	c.removeChild = (k) => { c.kids.splice(c.kids.indexOf(k), 1); k.parent = null; return k; };
	c.gA = (v) => { if (!c.detached) c._a = v; };   // the timeline
	c.gV = (v) => { c._v = v; };                    // the game's own visible write
	return c;
}
function mkSprite() {
	const s = { parent: null, kids: [], x: 0, y: 0, visible: true, mouseEnabled: true, mouseChildren: true, draws: 0 };
	s.graphics = { clear() {}, beginFill() { s.draws++; }, endFill() {}, drawRect() { s.draws++; }, drawCircle() { s.draws++; }, drawRoundRect() { s.draws++; }, moveTo() {}, lineTo() { s.draws++; }, curveTo() { s.draws++; }, lineStyle() {} };
	Object.defineProperty(s, "numChildren", { get() { return s.kids.length; } });
	s.getChildAt = (i) => s.kids[i];
	s.addChild = (k) => { k.parent = s; s.kids.push(k); return k; };
	return s;
}

// ============ items 1-3: the target card context icon ============
block("item 1", () => {
	expect(!/hzT19Sig/.test(body(AS, "hzTgCtxSet")), "item 1: a type change does not clear hzT19Sig (no full card content rebuild for the icon)");
	let sprites = 0;
	const h = R.baseHost({
		HZ_TG_CTX_S: constOf(AS, "HZ_TG_CTX_S"), HZ_TG_CTX_KINDS: constOf(AS, "HZ_TG_CTX_KINDS"), HZ_TG_CTX_KEYS: constOf(AS, "HZ_TG_CTX_KEYS"), HZ_TG_CTX_GENERIC_ICON: constOf(AS, "HZ_TG_CTX_GENERIC_ICON"), HZ_ACCENT: 0xffffff,
		hzTgCtx: null, hzTgCtxIc: null, hzTgCtxOn: false, hzTgCtxKind: "", hzTgCtxShown: "", hzTgCtxLive: false, hzShowTarget: true,
		hzIcons: [], hzT19Sig: "sig", hzIconCol: (c) => c,
		NewSprite: function () { sprites++; return mkSprite(); },
	});
	h.hzT19G = mkSprite();
	["hzTgCtxEnsure", "hzTgCtxIcon", "hzTgCtxApply", "hzTgCtxSlot", "hzTgCtxSet", "hzIcon", "hzIconDraw", "hzTgCtxArt", "hzTgCtxGenericArt", "hzT19CtxFill"].forEach((n) => bindAs(h, AS, n));
	h.hzTgCtxSlot(true, 21, 20);
	const keys = h.HZ_TG_CTX_KEYS.concat([""]);
	const r = rng(441);
	let bad = "", maxVisW = 0;
	for (let i = 0; i < 3000 && !bad; i++) {
		const k = keys[Math.floor(r() * keys.length)];
		const before = h.hzTgCtx.kids.map((s) => s.visible).join();
		const drawsBefore = h.hzTgCtx.kids.reduce((a, s) => a + s.draws, 0), nBefore = h.hzTgCtx.kids.length;
		h.hzTgCtxSet(k, true);
		const after = h.hzTgCtx.kids.map((s) => s.visible);
		const flips = after.filter((v, j) => j < nBefore && String(v) !== before.split(",")[j]).length;
		maxVisW = Math.max(maxVisW, flips);
		const want = k.length ? k : "generic";   // round 2: the empty fallback is the generic type
		const shown = Object.keys(h.hzTgCtxIc).filter((x) => h.hzTgCtxIc[x].visible);
		if (shown.length !== 1 || shown[0] !== want) bad = "step " + i + " want " + want + " shown " + shown.join("+");
		if (h.hzTgCtx.kids.length === nBefore && h.hzTgCtx.kids.reduce((a, s) => a + s.draws, 0) !== drawsBefore) bad = "step " + i + ": a cached sprite was drawn again";
		if (h.hzT19Sig !== "sig") bad = "step " + i + ": hzT19Sig changed";
		if (h.hzTgCtx.kids.length > 10) bad = "step " + i + ": " + h.hzTgCtx.kids.length + " sprites (a type sprite was made again)";
	}
	expect(!bad, "item 1: 3000 random type changes show exactly the stored type's sprite, never redraw a cached one, never touch hzT19Sig" + (bad ? " -- " + bad : ""));
	expect(h.hzTgCtx.kids.length <= 10 && sprites === 1 + h.hzTgCtx.kids.length, "item 1: one sprite per type, made once (" + h.hzTgCtx.kids.length + " type sprites + 1 layer)");
	expect(maxVisW <= 2, "item 1: a type change is at most two visibility writes (old off, new on)");
	h.hzShowTarget = false; h.hzTgCtxApply();
	expect(!h.hzTgCtx.visible && Object.keys(h.hzTgCtxIc).every((x) => !h.hzTgCtxIc[x].visible), "item 1: Show Target off hides the icon layer");
	expect(h.hzT19G.kids.length === 1, "item 1: the icon layer is the only child added, on Horizon's card sprite");
	const pill = body(AS, "hzT19PromptPill");
	expect(/var nameX:Number = padL \+ iconS \+ 10;/.test(pill) && /var iconS:Number = HZ_TG_CTX_S;/.test(pill), "item 1: the name sits at one fixed x for every type (a type change never moves it)");
	expect(!/hzT19CtxFill|hzT19Tile|hzTileDisc|setTextFormat|new TextFormat/.test(pill.slice(pill.indexOf("hzTgCtxSlot") - 400, pill.indexOf("hzTgCtxSlot") + 60)), "item 1: the pill draws no icon and makes no text format at the icon slot");
	expect(!/ENTER_FRAME|addEventListener|Timer|setTimeout|setInterval/.test(body(AS, "hzTgCtxApply") + body(AS, "hzTgCtxSet") + body(AS, "hzTgCtxIcon") + body(AS, "hzTgCtxSlot")), "item 1: no listener, timer, or frame hook");
});

block("item 2", () => {
	expect(constOf(AS, "HZ_TG_CTX_S") === 18, "item 2: the icon is 18 card units (the name's cap height)");
	expect(/this\.hzTgCtxSlot\(true,padL \+ iconS \/ 2,/.test(body(AS, "hzT19PromptPill")), "item 2: the icon slot is centered before the name (padL + 9, name at padL + 28)");
	const g = { pts: [], beginFill() {}, endFill() {}, moveTo(x, y) { this.pts.push([x, y]); }, lineTo(x, y) { this.pts.push([x, y]); }, curveTo(a, b, x, y) { this.pts.push([a, b], [x, y]); },
		drawCircle(x, y, r) { this.pts.push([x - r, y - r], [x + r, y + r]); }, drawRect(x, y, w, hh) { this.pts.push([x, y], [x + w, y + hh]); }, drawRoundRect(x, y, w, hh) { this.pts.push([x, y], [x + w, y + hh]); } };
	const h = R.baseHost({ HZ_TG_CTX_S: 18 });
	R.bind(h, AS, "hzTgCtxArt"); R.bind(h, AS, "hzT19CtxFill");
	h.hzTgCtxArt(g, "ctxPerson", 0xffffff);
	const ys = g.pts.map((p) => p[1]), xs = g.pts.map((p) => p[0]);
	const hgt = Math.max(...ys) - Math.min(...ys);
	expect(hgt >= 12 && hgt <= 18.01 && Math.max(...xs.map(Math.abs)) <= 9.01, "item 2: the drawn person glyph is " + hgt.toFixed(1) + " units tall inside an 18 unit box centered on the slot");
});

block("item 3", () => {
	const h = R.baseHost({ HZ_TG_CTX_PERSON: constOf(AS, "HZ_TG_CTX_PERSON"), HZ_TG_CTX_SHIP: constOf(AS, "HZ_TG_CTX_SHIP"), HZ_TG_CTX_BOX: constOf(AS, "HZ_TG_CTX_BOX"), HZ_TG_CTX_VEHICLE: constOf(AS, "HZ_TG_CTX_VEHICLE"), HZ_TG_CTX_TAKE: constOf(AS, "HZ_TG_CTX_TAKE"), HZ_TG_CTX_TERMINAL: constOf(AS, "HZ_TG_CTX_TERMINAL"), hzTgVSh: constOf(AS, "HZ_TG_CTX_SHIP"), hzTgVVe: constOf(AS, "HZ_TG_CTX_VEHICLE"), hzTgVPe: constOf(AS, "HZ_TG_CTX_PERSON"), hzTgVBx: constOf(AS, "HZ_TG_CTX_BOX"), hzTgVTk: constOf(AS, "HZ_TG_CTX_TAKE"), hzTgVTe: constOf(AS, "HZ_TG_CTX_TERMINAL"), hzTgCtxScanR: null });
	["hzTgCtxLiveOf", "hzTgCtxLockText", "hzTgApos", "hzTgCtxVerb", "hzTgCtxVerbFlag", "hzTgCtxVerbHit", "hzTgCtxScan", "hzTgCtxPick"].forEach((n) => R.bind(h, AS, n));
	const btn = (t) => ({ bVisible: true, bEnabled: true, sTextPressAndRelease: t, sTextHold: "" });
	const act = (m, b, x) => Object.assign({ bShowRolloverActivation: true, uMode: m, aButtons: b, uDoorIcon: 0 }, x || {});
	expect(h.hzTgCtxPick(act(0, [btn("Drive")]), false) === "vehicle" && h.hzTgCtxPick(act(0, [btn("Enter Vehicle")]), false) === "vehicle", "item 3: the DRIVE / ENTER VEHICLE prompt is the vehicle icon (round 2: bare ENTER dropped, S-3)");
	expect(h.hzTgCtxPick(act(0, [btn("Activate")]), false) === "terminal" && h.hzTgCtxPick(act(0, [btn("Sit")]), false) === "terminal" && h.hzTgCtxPick(act(0, [btn("Use")]), false) === "terminal", "item 3: terminals, kiosks, furniture and other activators are the terminal icon");
	const r = rng(3); const verbs = ["Talk", "Take", "Open", "Board", "Enter", "Sit", "Use", "Reden", "Harvest", "Unlock\nNovice", ""];
	let empty = 0;
	for (let i = 0; i < 2000; i++) { const b = []; const n = Math.floor(r() * 3); for (let j = 0; j < n; j++) b.push(btn(verbs[Math.floor(r() * verbs.length)])); if (h.hzTgCtxPick(act([0, 1, 2, 4][Math.floor(r() * 4)], b, { uDoorIcon: r() < 0.1 ? 1 : 0 }), r() < 0.2) === "") empty++; }
	expect(empty === 0, "item 3: 2000 random live prompts never pick \"\" (empty is the cached generic type)");
	{ let gen = 0, bad = 0; const r2 = rng(33); for (let i = 0; i < 2000; i++) { const vs2 = verbs.concat(["Drive", "Activate"]); const v = vs2[Math.floor(r2() * vs2.length)]; const p = h.hzTgCtxPick(act(0, [btn(v)]), false); if (["Drive", "Activate", "Sit", "Use"].indexOf(v) >= 0 && p === "generic") bad++; if (p === "generic") gen++; }
		expect(bad === 0 && gen > 0, "item 3: a vehicle or terminal verb never resolves to generic (only unmatched verbs do)"); }
	expect(constOf(AS, "HZ_TG_CTX_KEYS").indexOf("vehicle") >= 0 && constOf(AS, "HZ_TG_CTX_KEYS").indexOf("terminal") >= 0, "item 3: vehicle and terminal are cached sprite types");
	const cnt = (kind) => { let n = 0; const g = new Proxy({}, { get: () => () => { n++; } }); R.bind(h, AS, "hzT19CtxFill"); h.hzT19CtxFill(g, kind, 0, 0, 18, 0); return n; };
	expect(cnt("vehicle") > 4 && cnt("terminal") > 4, "item 3: the vehicle and terminal glyphs have their own drawing");
});

// ============ item 4: the scanned person's name, once ============
block("item 4", () => {
	const h = R.baseHost({ PICK_TYPE_NPC: 7, CurrentPickRefType: 7, hzsAim: true, tags: true, settled: true, live: true });
	h.hzsOn = (k) => (k === "ScanShowWorldTags" ? h.tags : false);
	h.hzsPickSettled = () => h.settled; h.hzs51PickLive = () => h.live;
	// 0.44.1 round 5: hzsSocName asks hzsMTag itself; this stand-in has hzsMTag's gates for a person
	h.hzsMTag = () => (h.hzsAim !== false && h.tags && h.settled && h.live && h.CurrentPickRefType !== 0 ? { n: "Sam Coe" } : null);
	h.hzsSocCovKey = ""; h.hzsPA = { uFormID: 1 };
	if (HZS.indexOf("private function hzsSocKey(") >= 0) R.bind(h, HZS, "hzsSocKey");
	R.bind(h, HZS, "hzsSocName");
	let bad = "";
	for (let m = 0; m < 32; m++) {
		h.tags = !!(m & 1); h.settled = !!(m & 2); h.live = !!(m & 4); h.CurrentPickRefType = m & 8 ? 7 : 3; h.hzsAim = m & 16 ? true : false;
		const tagShows = h.hzsAim !== false && h.tags && h.settled && h.live && h.CurrentPickRefType !== 0;   // hzsMTag's gates for a person
		const tagNamesPerson = tagShows && h.CurrentPickRefType === 7;
		const card = h.hzsSocName("Sam Coe");
		const count = (tagNamesPerson ? 1 : 0) + (card.length ? 1 : 0);
		if (h.CurrentPickRefType === 7 && count !== 1) bad = "mask " + m + ": the name is drawn " + count + " times";
	}
	expect(!bad, "item 4: for every tag / pick / aim state the person's name is drawn exactly once (tag or card)" + (bad ? " -- " + bad : ""));
	const soc = body(HZS, "hzsMSocial");
	expect((soc.match(/"n":this\.hzsSocName\(who\)/g) || []).length === 2 && !/"n":who/.test(soc), "item 4: both person card returns use hzsSocName");
	expect(/tp\.y = Math\.round\(tpy - Math\.max\(0,cardH - 52\) \* tk\);/.test(HZS), "item 4: a two-line world tag grows upward from its one-line footprint, so it cannot cover the card under it");
	const mono = fs.readFileSync(path.join(root, "actionscript", "imp", "simp_monoclemenu", "MonocleMenu.as"), "utf8");
	expect(REV || mono.indexOf("private function hzsSocName(") >= 0, "item 4: the scanner movie twin carries the change (spliced)");
});

// ============ item 5: Target card OFF after a live F11 toggle == a fresh load with it off ============
function vanillaTree(r, awInHolder) {
	const rw = Clip("RolloverWidget_mc", true);
	const ret = rw.addChild(Clip("Reticle_mc", true));
	rw.addChild(Clip("line", false));
	const hd = rw.addChild(Clip("RolloverActivationHolder_mc", true));
	const aw = Clip("RolloverActivation_mc", true);
	(awInHolder ? hd : rw).addChild(aw);
	const head = aw.addChild(Clip("Header_mc", true));
	head.addChild(Clip("BGAnim1_mc", false)); head.addChild(Clip("Name_mc", false));
	for (let i = 1; i <= 4; i++) { const b = aw.addChild(Clip("Button" + i + "_mc", true)); b.addChild(Clip("HoldMeter_mc", false)); b._v = r() < 0.5; }
	rw.Reticle_mc = ret; rw.RolloverActivationHolder_mc = hd;
	return { rw, aw, hd, r: rng(r() * 1e9) };
}
function walk(c, out) { out.push(c); for (const k of c.kids || []) walk(k, out); return out; }
// one game frame: rollOn / rollOff timelines, the game's own visible flags, and a re-created leader line now and then
function gameFrame(t, f, r) {
	const all = walk(t.rw, []);
	const phase = (f % 40) / 40;
	for (const c of all) { if (c.__doc) c.gA(phase < 0.5 ? phase * 2 : 2 - phase * 2); else c.gA(phase); }
	if (f % 17 === 0 || f % 17 === 12) t.rw.Reticle_mc.gV(f % 17 === 0 ? t.r() < 0.5 : false);   // keyframes only
	if (f % 23 === 0) { const old = t.rw.kids.filter((c) => c.name === "line")[0]; if (old) t.rw.removeChild(old); t.rw.kids.splice(1, 0, Object.assign(Clip("line", false), { parent: t.rw })); }
}
function state(t) { return walk(t.rw, []).map((c) => c.name + ":" + c._a.toFixed(3) + ":" + c._v + ":" + (c.mask ? "M" : "-") + ":" + (c.detached ? "D" : "-") + ":" + c.kids.length).join("|"); }
function horizonHost(ringMode) {
	const layer = [];
	const h = R.baseHost({
		hzVanMasks: [], hzVanPool: [], hzVanLayer: null, hzTgHidden: [], hzTgHidA: [], hzTgOrig: [], hzTgOrigD: [],
		hzT19HcValid: true, hzT19HcDue: false, hz38VanShown: false, hzRingTintKey: -1, hzRingTintMark: null, hzObjRingCol: 0,
		HorizonTarget_mc: { visible: true }, hzTg19: { visible: true }, sprites: 0,
		NewSprite: function () { h.sprites++; return mkSprite(); }, NewColorTransform: function () {}, addChild: (k) => { layer.push(k); k.parent = h; return k; },
		hzTgRingShow: () => h.ringMode, ringMode: ringMode, hzRingTint: () => -1, hzT19ResetPay: () => {},
	});
	["hzVanMaskOn", "hzVanMaskOff", "hzVanUnmaskAll", "hzVanUnder", "hzVanRing", "hz38HideVanilla", "hzRingPaint", "hzRingUntint", "hzT19GiveRing", "hz38GiveBackVanilla", "hzT19Off", "hzTgRestore", "hz38PromptShell", "hz38NameRow"].forEach((n) => bindAs(h, AS, n));
	h.layer = layer;
	return h;
}
block("item 5", () => {
	let bad = "", maxMasks = 0, maxSprites = 0, scriptW = 0;
	for (let seed = 1; seed <= 40 && !bad; seed++) {
		const inHolder = seed % 3 !== 0;
		const A = vanillaTree(rng(seed), inHolder), B = vanillaTree(rng(seed), inHolder);   // A: card on then live off; B: fresh load, off
		const h = horizonHost(seed % 3);
		h.RolloverWidget_mc = A.rw;
		const r = rng(seed * 7);
		const onFrames = 30 + Math.floor(r() * 200);
		SCRIPT_WRITES = 0;
		for (let f = 0; f < onFrames; f++) {
			gameFrame(A, f, r); gameFrame(B, f, r);
			if (r() < 0.05) h.ringMode = Math.floor(r() * 3);
			h.hz38HideVanilla(A.rw, A.aw, "prompt");   // Horizon's card is up: every frame
			maxMasks = Math.max(maxMasks, h.hzVanMasks.length); maxSprites = Math.max(maxSprites, h.sprites);
			if (!A.hd.mask) { bad = "seed " + seed + " frame " + f + ": the holder is not hidden while the card is up"; break; }
		}
		h.hz38GiveBackVanilla();   // the live F11 toggle-off edge (once)
		if (state(A) !== state(B)) { bad = "seed " + seed + ": right after the off edge, live-off differs from fresh-off"; break; }
		for (let f = onFrames; f < onFrames + 60; f++) { gameFrame(A, f, r); gameFrame(B, f, r); }
		scriptW += SCRIPT_WRITES;
		if (!bad && state(A) !== state(B)) bad = "seed " + seed + ": live-off differs from fresh-off";
		if (!bad && h.hzVanMasks.length !== 0) bad = "seed " + seed + ": masks left after the off edge";
	}
	expect(!bad, "item 5: 40 runs (card on 30-230 frames, ring modes changing, leader line re-created) then a live toggle-off: every vanilla clip's alpha, visible, mask, timeline state and child count equal a fresh load with the card off" + (bad ? " -- " + bad : ""));
	expect(scriptW === 0, "item 5: no script write to alpha, visible, scale or colorTransform on any vanilla clip (" + scriptW + "), so no clip leaves its timeline");
	expect(maxMasks <= 6 && maxSprites <= 7, "item 5: the mask list stays at the live clip count (max " + maxMasks + " masks, " + maxSprites + " Sprites ever made) even when the game re-creates the leader line");
	const t = vanillaTree(rng(9), true); const h = horizonHost(0);
	h.hz38HideVanilla(t.rw, t.aw, "prompt"); const m0 = t.hd.mask;
	let realloc = 0; for (let f = 0; f < 100; f++) { const s0 = h.sprites; h.hz38HideVanilla(t.rw, t.aw, "prompt"); realloc += h.sprites - s0; }
	expect(realloc === 0 && t.hd.mask === m0 && !t.aw.mask, "item 5: a steady card makes no Sprite and does not re-mask; the activation widget inside the holder is not masked twice");
	const live = body(AS, "hzSetLive"), chg = AS;
	expect(/if\(this\.hzShowTarget && !wantTg\) \{ this\.hz38GiveBackVanilla\(\); \}/.test(live) && /if\(this\.hzShowTarget && !bv\) \{ this\.hz38GiveBackVanilla\(\); \}/.test(chg), "item 5: the restore runs on the Show Target falling edge only (F11 live toggle and settings apply)");
	expect(!/hz38GiveBackVanilla/.test(body(AS, "hzT19Tick")), "item 5: no polling: the frame tick never runs the restore");
});

// ============ item 6: quest card off-planet line ============
block("item 6", () => {
	const objs = new Map();
	const tf = (y) => { const t = { y: y, visible: false, text: "" }; objs.set(t, { y0: y }); return t; };
	const h = R.baseHost({ hzTextScale: 1, hzQOffDy: 0, hzQOMv: false, hzQOY0: undefined });
	h.hzQ19L = tf(0); h.hzQ19O = tf(37);
	h.hzTxtTop = (t, y) => { t.y = y; objs.get(t).y0 = y; };
	h.hzTxtObj = (t) => objs.get(t);
	R.bind(h, AS, "hzQOneOff");
	const o0 = { y: h.hzQ19O.y, y0: objs.get(h.hzQ19O).y0 };
	h.hzQOffDy = 15; h.hzQOneOff(false);
	expect(h.hzQ19L.y === 28 - 7.5 + 15 + 3 && h.hzQ19O.y === 52, "item 6: the off-planet line sits under the quest name and the objective moves down by its height");
	h.hzQOffDy = 0; h.hzQOneOff(false);
	expect(h.hzQ19O.y === o0.y && objs.get(h.hzQ19O).y0 === o0.y0, "item 6: when the quest is back on planet the objective's top is exactly what it was");
	const sync = body(AS, "hzQSync");
	expect(/var offL:Boolean = this\.hz27ActHas && this\.hz27ActOff && dist\.length > 0 && this\.hzQ19L != null;/.test(sync) && /var distS:String = offL \? "" : dist;/.test(sync), "item 6: off planet, the tag leaves the 84 px distance column (which cut it off) for its own line");
	expect(/this\.hzQ19L = this\.hzT\(p,"",74,30,HZ_Q19_W - 74 - 14,11,"sb","acc",1\);/.test(body(AS, "hzBuildQuest19")), "item 6: the line is smaller (11) in the card's own style family (semibold, accent)");
	expect(/off \? this\.hzLt\("OFF PLANET"\)/.test(body(AS, "hz27QActiveDist")), "item 6: the wording is the localized hud.hud_label.off_planet");
	const dir = path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization");
	const langs = fs.readdirSync(dir).filter((f) => f.endsWith(".json"));
	const ok = langs.filter((f) => { const j = JSON.parse(fs.readFileSync(path.join(dir, f), "utf8")); const v = j.hud && j.hud.hud_label && j.hud.hud_label.off_planet; return typeof v === "string" && v.length > 0; });
	expect(langs.length === 10 && ok.length === 10, "item 6: all 10 languages have the off-planet wording (" + ok.length + "/" + langs.length + ")");
});

// ============ item 7: mission toast hold cap ============
block("item 7", () => {
	const mk = (ctl, valid) => {
		const h = R.baseHost({ uiController: ctl, IsControllerValueValid: () => valid });
		h.hzcBtnText = (btn, p) => btn[p.join(".")] || "";
		h.hzcKeyText = () => { throw new Error("none"); };
		h.hzcShownIn = (f) => !!(f && f.shown);
		h.hzcPadKey = (cs) => (cs === "Menu" ? "A" : "");
		["hzcKbm", "hzcHoldKey"].forEach((n) => R.bind(h, HZC, n));
		return h;
	};
	// the game left its console glyph clip flagged visible and the PC field hidden while the player is on keyboard
	const btn = { "PCButtonInstance_mc.PCButton_tf": "L", "ConsoleButtonInstance_mc.ConsoleButton_tf": "Menu",
		PCButtonInstance_mc: { PCButton_tf: { shown: false } }, ConsoleButtonInstance_mc: { ConsoleButton_tf: { shown: true } } };
	expect(mk(0, true).hzcHoldKey(btn) === "L", "item 7: on keyboard (uiController 0) the cap is the PC key L even when the console clip is flagged visible");
	expect(mk(1, true).hzcHoldKey(btn) === "MENU", "item 7: on a gamepad the cap is the controller button");
	expect(mk(5, false).hzcHoldKey(btn) === "L", "item 7: before the game has sent a device the cap is the keyboard key");
	const draw = body(HZC, "hzcToastDraw") + body(HZC, "hzcFrame");
	expect(/holdKey = this\.hzcKbm\(\) \? "L" : "MENU";/.test(HZC), "item 7: the late-key fallback follows the device (L on keyboard)");
	const row = body(HZC, "hzcHoldRow") + (HZC.indexOf("private function hzcCapDraw(") >= 0 ? body(HZC, "hzcCapDraw") : "");   // 0.44.1 round 5: the cap drawing is shared
	expect(/var hs:Number = this\.hzcHoldFs\(\);/.test(row) && /private function hzcHoldFs\(\) : Number \{ return 13; \}/.test(HZC), "item 7: the hold row is 13 px");
	expect((row.match(/"hnm"|"hrg"/g) || []).length === 4 && !/"nm"|"rg"/.test(row) && /role == "hnm" \|\| role == "hrg"/.test(body(HZC, "hzcSet")) && /this\.hzcFontOf\(int\(this\.hzcCfg\.FontFace\),role\)/.test(body(HZC, "hzcSet")), "item 7: the hold row uses the Horizon HUD font ([Style] FontFace), not the subtitle font");
	expect(/kt\.width = kw;/.test(row) && /kt\.x = Math\.round\((hx|x)\);/.test(row), "item 7: the key is centered once in its box (the box is sized from the measured key)");
});

R.finish("fix_0441");
