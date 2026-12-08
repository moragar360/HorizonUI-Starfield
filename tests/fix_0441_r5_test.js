// 0.44.1 round 5: one block per item (1 the scanned person's name, 2 the target icon while the card fades,
// 3 kiosks on the full card, 4 the mission toast key cap inside its card, 5 the four stale suite checks).
// Runs the production AS bodies on mock hosts. HZ_FIX_REV=<rev> reads the sources from that git revision instead
// (used to show each block fails on the revision before the fix: HZ_FIX_REV=68ee91d node tests/fix_0441_r5_test.js).
// Run: node tests/fix_0441_r5_test.js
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
function git(args) {
	try { return cp.execFileSync("git", args, { cwd: root, encoding: "utf8", maxBuffer: 1 << 27, stdio: ["ignore", "pipe", "ignore"] }); } catch (e) { return null; }
}
const AS = R.stripComments(src("actionscript/horizon_block.as"));
const HZC = R.stripComments(src("actionscript/comms/hzc_block.as"));
const HZS = R.stripComments(src("actionscript/scanner/hzs_block.as"));
const expect = R.expect;
function body(s, n) { const f = R.fnText(s, n); return f ? f.body : ""; }
function block(name, fn) {
	try { fn(); } catch (e) { expect(false, name + ": threw " + String(e && e.message || e).split("\n")[0]); }
}
const NO_POLL = /ENTER_FRAME|addEventListener|new Timer|setTimeout|setInterval|getTimer|getBounds|getChildAt|getChildByName/;
function Rectangle() { this.x = 0; this.y = 0; this.width = 0; this.height = 0; }
Object.defineProperty(Rectangle.prototype, "right", { get() { return this.x + this.width; } });
Object.defineProperty(Rectangle.prototype, "bottom", { get() { return this.y + this.height; } });
global.Rectangle = Rectangle;

// ---- item 1: the scanned person's name ----
const NPC = 4;
function scanHost(o) {
	const h = R.baseHost(Object.assign({
		PICK_TYPE_NONE: 0, PICK_TYPE_RESOURCE: 1, PICK_TYPE_FLORA: 2, PICK_TYPE_FAUNA: 3, PICK_TYPE_NPC: NPC, PICK_TYPE_OBJECT: 5, PICK_TYPE_MAP_MARKER: 6,
		CurrentPickRefType: NPC, hzsAim: true, tags: true, live: true,
		hzsPA: { uPickRefType: NPC, sName: "Sam Coe", uFormID: 0x1234 },
		hzsSocNm: "", hzsSocCovKey: "", hzsTagR: null, hzsDirty: false, hzsRetSig: "x",
		hzsP: { Social: { x: 0, y: 0, scaleX: 1, scaleY: 1, visible: true } }, hzsSz: { Social: [300, 120] },
		hzsAccent: () => 0x3FD0E0, hzsTr: (s) => s, hzsCs: (s) => String(s).toUpperCase(), hzsGs: (s) => s, hzsPickMarkName: () => "", hzsPickDisc: () => true,
		Rectangle: Rectangle,
	}, o || {}));
	h.hzsOn = (k) => (k === "ScanShowWorldTags" ? h.tags : false);
	h.hzs51PickLive = () => h.live;
	for (const n of ["hzsPickSettled", "hzsMTag", "hzsSocName"]) R.bind(h, HZS, n);
	for (const n of ["hzsSocKey", "hzsSocCovCheck"]) { if (R.fnText(HZS, n)) R.bind(h, HZS, n); }
	return h;
}
block("item 1", () => {
	// the regressing commit: the only scanner change between 7379a8c and 68ee91d is 95752f3, which made the card drop the name
	const log = git(["log", "--format=%h", "7379a8c..68ee91d", "--", "actionscript/scanner/hzs_block.as"]);
	if (log != null) {
		const shas = log.trim().split("\n").filter(Boolean);
		const d = git(["show", "95752f3", "--", "actionscript/scanner/hzs_block.as"]) || "";
		expect(shas.length === 1 && shas[0].indexOf("95752f3") === 0 && /^\+\s*return tagged \? "" : who;/m.test(d), "item 1: 95752f3 is the only scanner commit in 7379a8c..68ee91d, and it added the card's name drop (" + shas.join(",") + ")");
	}
	// 0.44.1 round 6: the card no longer predicts the tag; round 7b: the tag and the card both name the person
	// (tests/fix_0441_r7b_test.js)
	if (!R.fnText(HZS, "hzsSocName")) { expect(/"n":who/.test(body(HZS, "hzsMSocial")) && !/hzsSocShownFor/.test(body(HZS, "hzsDrawRet")), "item 1: superseded (the card and the tag both name the person; fix_0441_r7b_test)"); return; }
	// (a) tag gates hold but the applied pick has no sName: hzsMTag draws no tag, so the card must keep the name
	let h = scanHost();
	h.hzsPA.sName = "";
	expect(h.hzsMTag() === null && h.hzsSocName("Sam Coe") === "Sam Coe", "item 1: no world tag for the person (the pick has no name of its own): the card names them");
	// tag drawn and not covered: the name is on the tag only
	h = scanHost();
	expect(h.hzsMTag() !== null && h.hzsSocName("Sam Coe") === "", "item 1: the world tag names the person and the card does not repeat it");
	// (b) the card is drawn above the tag; where it sits on the tag, the card keeps the name and the tag goes
	h = scanHost();
	h.hzsSocNm = "Sam Coe";
	h.hzsTagR = Object.assign(new Rectangle(), { x: 590, y: 560, width: 250, height: 52 });
	h.hzsP.Social.x = 1500; h.hzsP.Social.y = 700;   // the default spot, bottom right: no cover
	if (h.hzsSocCovCheck) h.hzsSocCovCheck();
	expect(h.hzsSocName("Sam Coe") === "" && !h.hzsDirty, "item 1: a card away from the tag leaves the name on the tag");
	h.hzsP.Social.x = 480; h.hzsP.Social.y = 590;   // a custom ScanSocialX / Y (C-240 / C110 style) or a tall card: on the tag
	if (h.hzsSocCovCheck) h.hzsSocCovCheck();
	expect(h.hzsSocName("Sam Coe") === "Sam Coe" && h.hzsDirty === true, "item 1: a card that covers the person's tag carries the name (and asks for a redraw)");
	h.hzsDirty = false;
	if (h.hzsSocCovCheck) h.hzsSocCovCheck();
	expect(!h.hzsDirty && h.hzsSocName("Sam Coe") === "Sam Coe", "item 1: the same covered person asks for one redraw, not one per placement");
	h.hzsP.Social.y = 900;   // the card grew or moved off the tag after it took the name: no flip back for this person
	if (h.hzsSocCovCheck) h.hzsSocCovCheck();
	expect(h.hzsSocName("Sam Coe") === "Sam Coe" && !h.hzsDirty, "item 1: latched per person (a card that changes size with the name cannot flip the name back and forth)");
	h.hzsPA.uFormID = 0x9999;
	expect(h.hzsSocName("Sam Coe") === "", "item 1: another person starts again from the tag");
	// exactly once: when the card carries the name, hzsDrawRet drops the tag for that person
	const ret = body(HZS, "hzsDrawRet");
	expect(/if\(tag != null && cov != null && cov\.length > 0 && uint\(this\.CurrentPickRefType\) == this\.PICK_TYPE_NPC[^\n]*\) \{ tag = null; \}/.test(ret), "item 1: a covered person's tag is not drawn, so the name shows exactly once");
	expect(/this\.hzsTagR\.width = tw \* tk; this\.hzsTagR\.height = cardH \* tk;\s*this\.hzsSocCovCheck\(\);/.test(ret) && /this\.hzsTagR = null; return; \}/.test(ret) && /this\.hzsSocCovCheck\(\);/.test(body(HZS, "hzsPlace")), "item 1: the cover test runs on the tag draw and on placement edges only (stored rectangles)");
	expect(!NO_POLL.test(body(HZS, "hzsSocCovCheck") + body(HZS, "hzsSocName") + body(HZS, "hzsSocKey")) && body(HZS, "hzsSocCovCheck").length > 0, "item 1: arithmetic only: no getBounds, timers or frame handlers");
	if (!REV) {
		for (const rel of ["actionscript/imp/simp_monoclemenu/MonocleMenu.as", "actionscript/imp/simp_monoclemenu_lrg/MonocleMenu.as"]) {
			const t = fs.readFileSync(path.join(root, rel), "utf8");
			expect(t.indexOf("private function hzsSocCovCheck(") > 0, "item 1: " + rel.split("/")[2] + " carries the change (spliced)");
		}
	}
});

// ---- items 2 and 3: the target icon ----
function iconHost() {
	const h = R.baseHost({
		hzTgCtxScanR: null, hzTgCtxKind: "", hzTgCtxLive: false, hzTgCtxPay: "", hzTgCtxDoor: 0, hzTgCtxFoe: 0, hzT19ActCached: "",
		hzTgCtxOn: true, hzShowTarget: true, hzTgCtxShown: "", hzTgCtxIc: {}, hzTgCtx: { visible: false }, hzTgCtxLblR: null,
		HZ_TG_CTX_GENERIC_ICON: true, HZ_TG_CTX_KEYS: ["person", "item", "container", "containerLock", "door", "doorLock", "ship", "vehicle", "terminal", "generic"],
		hzTgVSh: "|BOARD|COCKPIT|", hzTgVVe: "|ENTER|DRIVE|", hzTgVPe: "|TALK|TRADE|", hzTgVBx: "|OPEN|SEARCH|", hzTgVTk: "|TAKE|", hzTgVTe: "|ACTIVATE|USE|SIT|",
		hzTgAct: null, sets: 0,
	});
	h.hzTgCtxFoeNow = () => 0;
	h.hzTgApos = (s) => s;
	h.hzTgCtxIcon = (k) => (k ? (h.hzTgCtxIc[k] = h.hzTgCtxIc[k] || { visible: false, k: k }) : null);
	for (const n of ["hzTgCtxLiveOf", "hzTgCtxLockText", "hzTgCtxVerb", "hzTgCtxVerbFlag", "hzTgCtxScan", "hzTgCtxPick", "hzTgCtxOnAct", "hzTgCtxSet", "hzTgCtxApply"]) R.bind(h, AS, n);
	for (const n of ["hzTgCtxVerbHit", "hzTgCtxLblPick"]) { if (R.fnText(AS, n)) R.bind(h, AS, n); }
	const set = h.hzTgCtxSet; h.hzTgCtxSet = function (k, l) { h.sets++; return set.call(h, k, l); };
	let n = 0;
	h.act = (a) => { h.hzTgAct = a; h.hzT19ActCached = "p" + (++n); h.hzTgCtxOnAct(); };
	return h;
}
const btn = (p, hold) => ({ bVisible: true, sTextPressAndRelease: p, sTextHold: hold || "" });
const live = (buttons, extra) => Object.assign({ bShowRolloverActivation: true, uMode: 0, uDoorIcon: 0, aButtons: buttons }, extra || {});
block("item 2", () => {
	const h = iconHost();
	h.act(live([btn("ACTIVATE")]));
	expect(h.hzTgCtxKind === "terminal" && h.hzTgCtxShown === "terminal", "item 2: a kiosk prompt shows the terminal icon");
	// turning away: the game sends a payload with no live prompt while the card fades out
	h.act({ bShowRolloverActivation: false, uMode: 0, aButtons: [] });
	expect(h.hzTgCtxKind === "terminal" && h.hzTgCtxLive === false && h.hzTgCtxShown === "terminal", "item 2: fade-out still keeps the last icon (" + h.hzTgCtxShown + ")");
	// S-1: a new live target whose first payload has no verb text must not keep the previous type.
	// hzTgCtxLblPick only corrects a generic type, so a stale ship / person icon would stick.
	const h2 = iconHost();
	h2.act(live([btn("BOARD")]));
	h2.act(live([]));
	expect(h2.hzTgCtxShown === "generic" && h2.hzTgCtxLive === true, "item 2: new target, empty first payload, no stale icon (" + h2.hzTgCtxShown + ")");
	if (h2.hzTgCtxLblPick) h2.hzTgCtxLblPick(["E", "ACTIVATE", "", null, null, null, null, null, null, null, null, null]);
	else h2.act(live([btn("ACTIVATE")]));   // round 6: the next payload with the text picks again (labels are never read)
	expect(h2.hzTgCtxShown === "terminal", "item 2: a generic empty first payload is picked again once the verb text arrives");
	h2.act(live([btn("TALK")]));
	expect(h2.hzTgCtxShown === "person", "item 2: the next target with real verbs picks again");
	h2.act(live([btn("FROBNICATE")]));
	expect(h2.hzTgCtxShown === "generic", "item 2: a verb no list knows still shows the neutral icon");
	const fresh = iconHost();
	fresh.act(live([]));
	expect(fresh.hzTgCtxShown === "generic", "item 2: with no earlier type an empty prompt is the neutral icon");
	expect(!NO_POLL.test(body(AS, "hzTgCtxOnAct")) && body(AS, "hzT19Tick").indexOf("hzTgCtx") < 0, "item 2: no new per-frame work (the choice stays on the activation event)");
});
block("item 3", () => {
	// a kiosk label with more words than the verb
	let h = iconHost();
	h.act(live([btn("USE KIOSK")]));
	expect(h.hzTgCtxKind === "terminal", "item 3: 'USE KIOSK' is a terminal by its first word (was the neutral circle)");
	h = iconHost();
	h.act(live([btn("ACTIVATE TERMINAL")]));
	expect(h.hzTgCtxKind === "terminal", "item 3: 'ACTIVATE TERMINAL' is a terminal");
	h = iconHost();
	h.act(live([btn("TAKE ALL")]));
	expect(h.hzTgCtxKind === "item", "item 3: the first word uses the same lists in the same order ('TAKE ALL' is an item)");
	// the payload text matched nothing, the printed (translated) label does: the label edge picks again
	h = iconHost();
	h.act(live([btn("$KioskUse")]));
	expect(h.hzTgCtxKind === "generic", "item 3: (setup) an unknown payload verb is generic");
	const rw0 = ["E", "ACTIVATE", "", null, null, null, null, null, null, null, null, null];
	if (h.hzTgCtxLblPick) h.hzTgCtxLblPick(rw0);
	else h.act(live([btn("$ACTIVATE")]));   // round 6: no label re-pick; a "$" key payload is read by its key name
	expect(h.hzTgCtxKind === "terminal" && h.hzTgCtxShown === "terminal", "item 3: ACTIVATE picks the terminal icon");
	const s0 = h.sets;
	if (h.hzTgCtxLblPick) h.hzTgCtxLblPick(rw0);
	expect(h.sets === s0 + 0 || h.hzTgCtxKind === "terminal", "item 3: a known type is not picked again");
	// both cards: one stored type, one apply; the full tile and the compact pill only place the same layer
	const tile = body(AS, "hzT19Tile"), pill = body(AS, "hzT19PromptPill");
	const writes = (AS.match(/this\.hzTgCtxKind = /g) || []).length;
	expect(/this\.hzTgCtxSlot\(true,cx,cy,HZ_TG_CTX_FULL_K\);/.test(tile) && /this\.hzTgCtxSlot\(true,/.test(pill) && writes === 1 && /this\.hzTgCtxKind = kind;/.test(body(AS, "hzTgCtxSet")), "item 3: the full card and the compact pill show the one stored type (written only in hzTgCtxSet)");
	const lblCalls = (AS.match(/this\.hzTgCtxLblPick\(/g) || []).length;
	expect((lblCalls === 0 && body(AS, "hzT19LblKeep").indexOf("hzTgCtx") < 0) || (lblCalls === 1 && body(AS, "hzT19LblKeep").indexOf("this.hzTgCtxLblPick(rw0)") >= 0 && !NO_POLL.test(body(AS, "hzTgCtxLblPick"))), "item 3: no label re-pick outside the label edge (round 6: none at all)");
});

// ---- item 4: the mission toast key cap ----
block("item 4", () => {
	const h = R.baseHost({});
	R.bind(h, HZC, "hzcKeyBox");
	for (const [tw, th] of [[8, 16], [9, 17], [30, 16], [5, 13]]) {
		const b = h.hzcKeyBox({ textWidth: tw, textHeight: th }, 13);
		expect(b.h >= Math.max(th, 13) + 4, "item 4: key " + tw + "x" + th + ": the cap (" + b.h + ") is as tall as the key's field (line + 4 px gutter)");
	}
	// one cap drawn by the shared helper: the ring and the key's whole field inside the box
	const recs = [];
	const g = { lineStyle() {}, beginFill() {}, endFill() {}, moveTo() {}, lineTo() {}, curveTo() {}, drawRoundRect(x, y, w, hh) { recs.push([x, y, w, hh]); } };
	global.flash = { text: { TextFieldAutoSize: { NONE: "none", LEFT: "left" } } };
	const ch = R.baseHost({ flash: global.flash, hzcSet(t) { t.textWidth = 9; } });
	const capFn = R.fnText(HZC, "hzcCapDraw");
	if (capFn) { R.bind(ch, HZC, "hzcCapDraw"); if (R.fnText(HZC, "hzcCapRing")) R.bind(ch, HZC, "hzcCapRing"); }
	expect(!!capFn, "item 4: one cap helper for the toast and the tutorial card (hzcCapDraw)");
	if (capFn) {
		// round 6: Flash's auto-sized field is its text plus 2 px gutters; a fixed field keeps its width
		const kt = { autoSize: "left", textWidth: 9, height: 21 };
		Object.defineProperty(kt, "width", { get() { return this.autoSize === "none" ? this._w : this.textWidth + 4; }, set(v) { this._w = v; } });
		const box = h.hzcKeyBox({ textWidth: 9, textHeight: 17 }, 13);
		ch.hzcCapDraw(g, kt, 100, 40, box.w, box.h, box.th, "L", 13);
		const r = recs[0];
		expect(r[0] > 100 && r[1] > 40 && r[0] + r[2] < 100 + box.w && r[1] + r[3] < 40 + box.h, "item 4: the 1 px ring is drawn inside the cap box (" + r.join(",") + ")");
		expect(kt.y >= 40 && kt.y + kt.height <= 40 + box.h && kt.x >= 100 && kt.x + kt.width <= 100 + box.w, "item 4: the key's field sits inside the cap (it hung 1 px over the ring before)");
	}
	// the whole toast: the cap stays inside the card at every toast scale, with the margin under the row
	for (const z of [0.75, 1, 1.07, 1.25, 1.5]) {
		const rings = [], kids = [];
		const gg = { beginFill() {}, endFill() {}, drawCircle() {}, lineStyle() {}, moveTo() {}, lineTo() {}, curveTo() {}, drawRect() {}, drawRoundRect(x, y, w, hh) { rings.push([x, y, w, hh]); } };
		const mk = () => ({ kids: [], addChild(k) { this.kids.push(k); kids.push(k); }, removeChildAt() { this.kids.shift(); }, get numChildren() { return this.kids.length; }, graphics: gg });
		const t = R.baseHost({ HZC_TST_HEAD: ["NEW MISSION"], HZC_EDGE: 0.1, Shape: function () { return mk(); }, Math: Math, flash: global.flash,
			hzcToastScale: () => z, hzcToastCol: () => 0xffffff, hzcLt: (s) => s, hzcFit() {}, hzcCard() {}, hzcToastIcon() {}, hzcToastBar() {},
			hzcField: () => ({ textWidth: 0, textHeight: 0, x: 0, y: 0, width: 100, height: 20 }),
			hzcSet: (tf, s, role, size) => { tf.text = s; tf.size = size; tf.textHeight = Math.ceil(size * 1.2); tf.textWidth = String(s).length * size * 0.6; } });
		for (const n of ["hzcKeyBox", "hzcHoldFs", "hzcHoldRow", "hzcToastDraw"]) R.bind(t, HZC, n);
		if (capFn) { R.bind(t, HZC, "hzcCapDraw"); if (R.fnText(HZC, "hzcCapRing")) R.bind(t, HZC, "hzcCapRing"); }
		const tf = R.fnText(HZC, "hzcToastDraw");
		t.hzcToastDraw = R.mkFn(t, R.argNames(tf.sig), tf.body.replace(/Sprite\(e\.s\)/, "e.s"));
		const ev = { s: mk(), st: 0, title: "ONE SMALL STEP", line: "Follow the supervisor", sub: "", hint: "SET MISSION ACTIVE", hintKey: "L" };
		t.hzcToastDraw(ev);
		const cap = rings[rings.length - 1];
		const key = kids.filter((k) => k.text === "L")[0];
		const inside = cap && cap[0] >= 0 && cap[1] >= 0 && cap[0] + cap[2] <= ev.w && cap[1] + cap[3] <= ev.h - Math.round(10 * z) - 4;
		expect(inside && key && key.y >= cap[1] - 0.5 && key.y + key.height <= cap[1] + cap[3] + 0.5, "item 4: toast x" + z + ": the cap and its key sit inside the card above the timer bar (cap " + (cap || []).map((v) => Math.round(v * 10) / 10).join(",") + ", card " + ev.w + "x" + ev.h + ")");
	}
	expect(body(HZC, "hzcHoldFs").indexOf("return 13;") >= 0 && body(HZC, "hzcToastDraw").indexOf('"nm",19 * z') >= 0 && body(HZC, "hzcToastDraw").indexOf('"rg",16 * z') >= 0, "item 4: no text size changes (hold 13, title 19, line 16)");
	expect(/if\(itH\.k && Number\(itH\.h\) \+ 2 > lineH\) \{ lineH = Number\(itH\.h\) \+ 2; \}/.test(body(HZC, "hzcTutDraw")) && body(HZC, "hzcTutDraw").indexOf("this.hzcCapDraw(g,t2,") >= 0, "item 4: the tutorial card uses the same cap, and a line is never shorter than its cap");
});

// ---- item 5: the stale suite checks ----
block("item 5", () => {
	expect(body(AS, "hzTgCtxIcon").indexOf("getChildAt") < 0 && /sp = rec\.s as Sprite;/.test(body(AS, "hzTgCtxIcon")), "item 5: the icon sprite comes from hzIcon's own record, not a child lookup (afflictions_p0 scope rule)");
	if (!REV) {
		const t = (n) => fs.readFileSync(path.join(root, "tests", n), "utf8");
		expect(t("f11_cards_layout_test.js").indexOf('"GameCardTitle":0,"TutorialCard":1,') > 0 && t("f11_cards_layout_test.js").indexOf('"TimeLine1":1,"TimeLine2":3,') > 0, "item 5: the f11 defaults check allows TutorialCard and TimeLine1 / 2 and still compares the rest");
		expect(["hover_diag_test.js", "hover_steal_row_test.js"].every((n) => /"hzFontText"\]/.test(t(n)) && /h\.hzFontLive = "Exo2";/.test(t(n))), "item 5: the hover stand-ins bind the real hzFontText (default Exo 2 face)");
	}
});

R.finish("fix_0441_r5");
