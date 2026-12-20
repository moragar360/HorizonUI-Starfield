// 0.44.1 round 6: one block per item (1 kiosk icon on both cards, 2 the scanned person's name, 3 the mission toast
// key cap). Runs the production AS bodies on mock hosts with the game's own payload shapes.
// HZ_FIX_REV=<rev> reads the sources from that git revision (HZ_FIX_REV=fc1b79e node tests/fix_0441_r6_test.js
// must fail; 68ee91d and 888295f are compared in block 1 when git history is present).
// Run: node tests/fix_0441_r6_test.js
// Author: Moragar. Last modified: 2026-12-07.
"use strict";

const fs = require("fs");
const path = require("path");
const cp = require("child_process");
const R = require("./lib/r3");

const root = R.root;
const REV = process.env.HZ_FIX_REV || "";
function srcAt(rev, rel) {
	if (rev) {
		try { return cp.execFileSync("git", ["show", rev + ":" + rel], { cwd: root, encoding: "utf8", maxBuffer: 1 << 27, stdio: ["ignore", "pipe", "ignore"] }).replace(/\r\n/g, "\n"); } catch (e) { return ""; }
	}
	return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n");
}
const src = (rel) => srcAt(REV, rel);
const AS = R.stripComments(src("actionscript/horizon_block.as"));
const HZC = R.stripComments(src("actionscript/comms/hzc_block.as"));
const HZS = R.stripComments(src("actionscript/scanner/hzs_block.as"));
const expect = R.expect;
function body(s, n) { const f = R.fnText(s, n); return f ? f.body : ""; }
function block(name, fn) {
	try { fn(); } catch (e) { expect(false, name + ": threw " + String(e && e.message || e).split("\n")[0]); }
}
const NO_POLL = /ENTER_FRAME|addEventListener|new Timer|setTimeout|setInterval|getTimer|getBounds|getChildAt|getChildByName/;

// ---------------------------------------------------------------- item 1: kiosks
function verbConst(asSrc, name) {
	const m = asSrc.match(new RegExp("const " + name + ":String = \"([^\"]*)\""));
	return m ? JSON.parse("\"" + m[1] + "\"") : "";
}
// The icon host runs the shipped pick chain with the shipped compiled verb lists of that revision.
function iconHost(asSrc) {
	const h = R.baseHost({
		hzTgCtxScanR: null, hzTgCtxKind: "", hzTgCtxLive: false, hzTgCtxPay: "", hzTgCtxDoor: 0, hzTgCtxFoe: 0, hzT19ActCached: "",
		hzTgCtxOn: true, hzShowTarget: true, hzTgCtxShown: "", hzTgCtxIc: {}, hzTgCtx: { visible: false }, hzTgCtxLblR: null, hzT19LblC: null,
		HZ_TG_CTX_GENERIC_ICON: true,
		hzTgVSh: verbConst(asSrc, "HZ_TG_VERB_SHIP"), hzTgVVe: verbConst(asSrc, "HZ_TG_VERB_VEHICLE"), hzTgVPe: verbConst(asSrc, "HZ_TG_VERB_PERSON"),
		hzTgVBx: verbConst(asSrc, "HZ_TG_VERB_BOX"), hzTgVTk: verbConst(asSrc, "HZ_TG_VERB_TAKE"), hzTgVTe: verbConst(asSrc, "HZ_TG_VERB_TERMINAL"),
		hzTgAct: null,
	});
	h.hzTgCtxFoeNow = () => 0;
	h.hzTgApos = (s) => String(s).split("\u2019").join("'");
	h.hzTgCtxIcon = (k) => (k ? (h.hzTgCtxIc[k] = h.hzTgCtxIc[k] || { visible: false, k: k }) : null);
	for (const n of ["hzTgCtxLiveOf", "hzTgCtxLockText", "hzTgCtxVerb", "hzTgCtxVerbFlag", "hzTgCtxScan", "hzTgCtxPick", "hzTgCtxOnAct", "hzTgCtxSet", "hzTgCtxApply", "hzT19LblKeep"]) R.bind(h, asSrc, n);
	for (const n of ["hzTgCtxVerbHit", "hzTgCtxLblPick"]) { if (R.fnText(asSrc, n)) R.bind(h, asSrc, n); }
	let n = 0;
	// one HUDRolloverActivationData event (hzOnTgAct stores the payload and a new identity, then calls hzTgCtxOnAct)
	h.act = (a) => { h.hzTgAct = a; h.hzT19ActCached = "p" + (++n); h.hzTgCtxOnAct(); };
	// one label-read frame (hzT19LblKeep, the hover edge and the 2 frames after it): the 12 printed reads
	h.labels = (pairs) => { const rw = new Array(12).fill(null); pairs.forEach((p, i) => { rw[i * 3] = "E"; rw[i * 3 + 1] = p[0]; rw[i * 3 + 2] = p[1] || ""; }); h.hzT19LblKeep(rw); };
	return h;
}
// The game's payload: HUDRolloverActivationData. aButtons has 4 slots (BuildButtonInfo walks 4 and skips iType -1);
// the button text is the record's activate text (ATTX) as the game sends it, before the widget strips leading breaks.
const slot = (press, hold, type) => ({ iType: type == null ? 0 : type, bVisible: true, bEnabled: true, sTextPressAndRelease: press, sTextHold: hold || "", uiButtonID: 0 });
const unused = () => ({ iType: -1, bVisible: false, bEnabled: false, sTextPressAndRelease: "", sTextHold: "" });
const payload = (header, buttons, extra) => Object.assign({ bShowRolloverActivation: true, uMode: 0, uDoorIcon: 0, sHeaderText: header, aButtons: buttons.concat([unused(), unused(), unused(), unused()]).slice(0, 4) }, extra || {});
// game strings (Starfield string tables, all shipped languages): kiosk activate texts
const KIOSK = {
	en: ["Sell", "Browse Ships", "Buy ships", "View and modify ships"],
	de: ["Verkaufen", "Schiffe durchsuchen", "Schiffe kaufen", "Schiffe zeigen und modifizieren"],
	fr: ["Vendre", "Parcourir les vaisseaux", "Acheter des vaisseaux", "Voir et modifier des vaisseaux"],
	es: ["Vender", "Examinar naves", "Comprar naves", "Ver y modificar naves"],
	"es-mx": ["Vender", "Examinar naves", "Comprar naves", "Ver y modificar naves"],
	it: ["Vendi", "Sfoglia le navi", "Compra navi", "Vedi e modifica navi"],
	ja: ["\u58f2\u308b", "\u8239\u3092\u898b\u308b", "\u8239\u3092\u8cfc\u5165", "\u8239\u3092\u8868\u793a\u304a\u3088\u3073\u6539\u9020"],
	pl: ["Sprzedaj", "Przegl\u0105daj statki", "Kup statki", "Przegl\u0105daj i modyfikuj statki"],
	"pt-br": ["Vender", "Ver Naves", "Comprar naves", "Ver e modificar naves"],
	"zh-cn": ["\u51fa\u552e", "\u6d4f\u89c8\u98de\u8239", "\u8d2d\u4e70\u98de\u8239", "\u67e5\u770b\u548c\u6539\u88c5\u98de\u8239"],
};
// the sequence seen in game: talk to a vendor, turn to the Trade Authority kiosk. The game applies the new label text
// on its next redraw (SetButtonData -> invalidate -> Event.RENDER), so the first label read after the event still
// prints the previous target's labels; the fresh ones follow a frame later.
function kioskSequence(asSrc, kioskText) {
	const h = iconHost(asSrc);
	const seen = [];
	h.act(payload("Vendor", [slot("Talk"), slot("Trade", "", 1)]));
	h.labels([["TALK"], ["TRADE"]]);
	h.act(payload("Trade Authority Kiosk", [slot(kioskText)]));
	seen.push(h.hzTgCtxShown);
	h.labels([["TALK"], ["TRADE"]]);   // edge frame: stale printed labels
	seen.push(h.hzTgCtxShown);
	h.labels([[String(kioskText).toUpperCase()]]);   // the 2 frames after it: fresh labels
	seen.push(h.hzTgCtxShown);
	h.labels([[String(kioskText).toUpperCase()]]);
	seen.push(h.hzTgCtxShown);
	return seen;
}
block("item 1", () => {
	// the revisions named in the report, same payload sequence (informational when history is not available)
	for (const rev of ["68ee91d", "888295f", "fc1b79e"]) {
		const a = R.stripComments(srcAt(rev, "actionscript/horizon_block.as"));
		if (!a) continue;
		const seen = kioskSequence(a, "Sell");
		const board = iconHost(a); board.act(payload("Mission Board", [slot("Use")]));
		console.log("info " + rev + ": Trade Authority kiosk 'Sell' after a vendor shows " + seen.join(" > ") + "; mission board 'Use' shows " + board.hzTgCtxShown);
	}
	// this revision: every kiosk text in every shipped language is the terminal icon, from the first frame, with no
	// detour through the previous target's icon
	for (const lang of Object.keys(KIOSK)) {
		for (const t of KIOSK[lang]) {
			const seen = kioskSequence(AS, t);
			expect(seen.every((k) => k === "terminal"), "item 1: " + lang + " kiosk '" + t + "' after a vendor: terminal on every frame (" + seen.join(" > ") + ")");
		}
	}
	// the stale-label mechanism alone: an unlisted verb after a person must not take the person's icon from old labels
	const h = iconHost(AS);
	h.act(payload("Vendor", [slot("Talk")]));
	h.act(payload("Gizmo", [slot("Frobnicate")]));
	h.labels([["TALK"]]);
	h.labels([["FROBNICATE"]]);
	expect(h.hzTgCtxShown === "generic", "item 1: an unlisted verb stays the neutral icon; the previous target's printed labels never set the type (" + h.hzTgCtxShown + ")");
	expect(!/this\.hzTgCtxLblPick\(/.test(AS) && body(AS, "hzT19LblKeep").indexOf("hzTgCtx") < 0, "item 1: no type is picked from the printed labels (they lag the payload by one redraw)");
	// a leading break (the game's widget strips it, so the payload can carry it) is not a lock level
	let k = iconHost(AS); k.act(payload("Mission Board", [slot("\nUse")]));
	expect(k.hzTgCtxShown === "terminal", "item 1: '\\nUse' is the terminal icon, not the locked container (" + k.hzTgCtxShown + ")");
	k = iconHost(AS); k.act(payload("Trade Authority Kiosk", [slot("\r\n Sell ")]));
	expect(k.hzTgCtxShown === "terminal", "item 1: leading breaks and spaces around 'Sell' (" + k.hzTgCtxShown + ")");
	k = iconHost(AS); k.act(payload("Shipbuilder Kiosk", [slot("\nBuy ships "), slot(" View and modify ships\t", "", 1)]));
	expect(k.hzTgCtxShown === "terminal", "item 1: multi-word kiosk texts with stray breaks and spaces (" + k.hzTgCtxShown + ")");
	k = iconHost(AS); k.act(payload("Locker", [slot("Unlock\nNovice")]));
	expect(k.hzTgCtxShown === "containerLock", "item 1: a real lock level after the verb still reads as locked (" + k.hzTgCtxShown + ")");
	k = iconHost(AS); k.act(payload("Mission Board", [slot("Use")]));
	expect(k.hzTgCtxShown === "terminal", "item 1: mission boards ('Use') keep the terminal icon");
	// S-1 pin: new target, empty first payload, no stale icon; and the fade-out keeps the last icon
	k = iconHost(AS);
	k.act(payload("Frontier", [slot("Board")]));
	k.act(payload("Door", []));
	expect(k.hzTgCtxShown === "generic" && k.hzTgCtxLive === true, "item 1 (S-1 pin): new target, empty first payload, no stale icon (" + k.hzTgCtxShown + ")");
	k.act(payload("Trade Authority Kiosk", [slot("Sell")]));
	expect(k.hzTgCtxShown === "terminal", "item 1 (S-1 pin): the kiosk's text payload picks again (" + k.hzTgCtxShown + ")");
	k.act({ bShowRolloverActivation: false, uMode: 0, aButtons: [] });
	expect(k.hzTgCtxShown === "terminal" && k.hzTgCtxLive === false, "item 1 (S-1 pin): turning away keeps the last icon while the card fades");
	// both cards show the one stored type: the tile and the pill only place the same layer
	const tile = body(AS, "hzT19Tile"), pill = body(AS, "hzT19PromptPill");
	expect(/this\.hzTgCtxSlot\(true,cx,cy,HZ_TG_CTX_FULL_K\);/.test(tile) && /this\.hzTgCtxSlot\(true,/.test(pill) && (AS.match(/this\.hzTgCtxKind = /g) || []).length === 1, "item 1: the full card and the compact pill show the one stored type");
	// the shipped tables carry the same words (the movie merges the active language at runtime)
	if (!REV) {
		for (const lang of Object.keys(KIOSK)) {
			const j = JSON.parse(fs.readFileSync(path.join(root, "Data/SFSE/Plugins/HorizonUI/Localization/" + lang + ".json"), "utf8").replace(/^\uFEFF/, ""));
			const list = "|" + j.hud.target_verb.terminal + "|";
			expect(KIOSK[lang].every((t) => list.indexOf("|" + t.toUpperCase() + "|") >= 0), "item 1: " + lang + ".json hud.target_verb.terminal has the kiosk texts");
		}
		const chk = cp.spawnSync(process.execPath, [path.join(root, "tools", "build_target_verbs.js"), "--check"], { cwd: root, encoding: "utf8" });
		expect(chk.status === 0, "item 1: the compiled verb constants match the language tables");
	}
	expect(!NO_POLL.test(body(AS, "hzTgCtxOnAct") + body(AS, "hzTgCtxVerb") + body(AS, "hzTgCtxLockText")), "item 1: event-only (no frame work, timers or bounds)");
});

// ---------------------------------------------------------------- item 2: the scanned person's name
function Rectangle() { this.x = 0; this.y = 0; this.width = 0; this.height = 0; }
Object.defineProperty(Rectangle.prototype, "right", { get() { return this.x + this.width; } });
Object.defineProperty(Rectangle.prototype, "bottom", { get() { return this.y + this.height; } });
global.Rectangle = Rectangle;
const NPC = 4;
// A custom preset at 1920x1080: the tag is at x 590..790, y 574..616 (hzsDrawRet's formula); the person card is
// placed by hzsPlace from ScanSocialX / Y (C-240 / C110 => 564, 630) or, at -1, from the traits card (R0 / B15).
const LAYOUT = { vanilla: { x: 1508, y: 905 }, custom: { x: 564, y: 630 }, onTag: { x: 600, y: 590 } };
function scanScene(hzs, layout, tagFails) {
	const h = R.baseHost({
		PICK_TYPE_NONE: 0, PICK_TYPE_RESOURCE: 1, PICK_TYPE_FLORA: 2, PICK_TYPE_FAUNA: 3, PICK_TYPE_NPC: NPC, PICK_TYPE_OBJECT: 5, PICK_TYPE_MAP_MARKER: 6,
		CurrentPickRefType: NPC, hzsAim: true, bDoingSocialScan: false, bPickHasBounty: false, bPickBountyAccepted: false,
		hzsPA: { uPickRefType: NPC, sName: "Sam Coe", uFormID: 0x1234, bIsAlive: true },
		hzsMD: { aSocialSpells: [] }, hzsFD: { iScanDistance: 4 },
		hzsSocNm: "", hzsSocId: 0, hzsSocCovKey: "", hzsTagR: null, hzsSocShown: "", hzsDirty: false, hzsRetSig: "x", hzsCfgRev: 1, hzsVrRev: 1,
		hzsSig: {}, hzsSz: {}, hzsP: { Social: { x: 0, y: 0, scaleX: 1, scaleY: 1, visible: false, drawnN: null }, Ret: {}, Frame: {}, Tag: { visible: false } },
		hzsAccent: () => 0x3FD0E0, hzsTr: (s) => s, hzsCs: (s) => String(s).toUpperCase(), hzsGs: (s) => s, hzsPickMarkName: () => "", hzsPickDisc: () => true,
		hzsDist: (d) => d + " m", hzsSer: (m) => (m == null ? "~" : JSON.stringify(m)), hzsClr() {}, hzsTPBegin() {}, hzsTPEnd() {}, hzsK: () => 1, hzsKeyOf: (n) => n,
		hzsBtnInfo: () => ({ vis: false, en: false, key: "", lab: "", font: "" }), hzsNum: (n) => String(n),
		hzsHostLive: true, hzsPickType() { return this.CurrentPickRefType; }, hzsPickNone: () => 0, hzsPickRes: () => 1, hzsPickNpc: () => 4, hzsPickFlo: () => 2, hzsPickFau: () => 3, hzsPickMrk: () => 6,
		hzsSocialScan() { return this.bDoingSocialScan === true; }, hzsHasBounty() { return this.bPickHasBounty === true; }, hzsBountyAcc() { return this.bPickBountyAccepted === true; }, hzsSpellSel: () => -1,
		Rectangle: Rectangle, Sprite: Object,
		hzsDSocial(p, m) { p.drawnN = m.n; return [312, 40]; },
		socialSpellList: null, tagName: null,
	});
	h.hzsOn = (k) => k === "ScanShowWorldTags";
	h.hzs51PickLive = () => true;
	for (const n of ["hzsSocialOn", "hzsPickSettled", "hzsMTag", "hzsMSocial", "hzsDrawPanel"]) R.bind(h, hzs, n);
	for (const n of ["hzsSocName", "hzsSocKey", "hzsSocCovCheck", "hzsSocShownFor"]) { if (R.fnText(hzs, n)) R.bind(h, hzs, n); }
	// the real tag decision: hzsDrawRet from its start to the tag serialization
	const ret = R.fnText(hzs, "hzsDrawRet");
	const cut = ret.body.indexOf("var ser:String = this.hzsSer(tag);");
	h.tagDecision = R.mkFn(h, [], ret.body.slice(0, cut) + "\nreturn tag;");
	h.place = () => {
		const sp = h.hzsP.Social;
		if (h.hzsSz.Social == null) { sp.visible = false; } else { sp.x = layout.x; sp.y = layout.y; }
		if (h.hzsSocCovCheck) h.hzsSocCovCheck();
	};
	h.drawRet = () => {
		const tag = h.tagDecision();
		const tp = h.hzsP.Tag;
		if (tag == null) { tp.visible = false; h.tagName = null; h.hzsTagR = null; return; }
		if (tagFails) { tp.visible = false; h.tagName = null; return; }   // a tag that did not reach the screen
		tp.visible = true; h.tagName = String(tag.n);
		h.hzsTagR = Object.assign(new Rectangle(), { x: 590, y: 574, width: 200, height: 41.6 });
		if (h.hzsSocCovCheck) h.hzsSocCovCheck();
	};
	h.tick = () => { h.hzsDrawPanel("Social"); h.place(); h.drawRet(); };
	return h;
}
function names(h) {
	const card = h.hzsP.Social.visible && h.hzsP.Social.drawnN === "Sam Coe";
	const tag = h.hzsP.Tag.visible && h.tagName === "Sam Coe";
	return { card, tag, n: (card ? 1 : 0) + (tag ? 1 : 0) };
}
block("item 2", () => {
	for (const lay of Object.keys(LAYOUT)) {
		for (const fails of [false, true]) {
			const h = scanScene(HZS, LAYOUT[lay], fails);
			h.tick(); h.tick(); h.tick();
			const v = names(h);
			const what = lay + " layout, tag " + (fails ? "not drawn" : "drawn");
			expect(v.card, "item 2: " + what + ": the person card names the person (card " + v.card + ", tag " + v.tag + ")");
			// round 7b: the world tag names the person as well (no skip); a tag that did not draw leaves the card's
			expect(v.n === (fails ? 1 : 2), "item 2: " + what + ": the name shows on the card" + (fails ? "" : " and on the tag") + " (" + v.n + ")");
		}
	}
	// the card hidden (Traits / Social off-screen or not drawn): the tag keeps the name
	const h = scanScene(HZS, LAYOUT.vanilla, false);
	h.hzsDSocial = () => null;
	h.tick(); h.tick();
	const v = names(h);
	expect(!v.card && v.tag, "item 2: a person card that is not drawn leaves the name on the tag (card " + v.card + ", tag " + v.tag + ")");
	// another person: the tag and the card follow the new person (round 7b: the tag is never skipped)
	const h2 = scanScene(HZS, LAYOUT.vanilla, false);
	h2.tick(); h2.tick();
	h2.hzsPA = { uPickRefType: NPC, sName: "Andreja", uFormID: 0x55, bIsAlive: true };
	h2.drawRet();
	expect(h2.hzsP.Tag.visible && h2.tagName === "Andreja", "item 2: before the card redraws for a new person, that person's tag shows");
	h2.tick();
	expect(h2.hzsP.Social.drawnN === "Andreja" && h2.hzsP.Tag.visible && h2.tagName === "Andreja", "item 2: once the card names the new person, the tag still names them");
	const soc = body(HZS, "hzsMSocial");
	expect((soc.match(/"n":who/g) || []).length === 2, "item 2: both person card models carry the name");
	expect(!NO_POLL.test(body(HZS, "hzsDrawRet") + body(HZS, "hzsDrawPanel")), "item 2: no bounds, timers or frame handlers");
	if (!REV) {
		const blk = fs.readFileSync(path.join(root, "actionscript/scanner/hzs_block.as"), "utf8").replace(/\r\n/g, "\n");
		const S = "      // ===================== Horizon UI Scanner (monoclemenu) =====================";
		const E = "      // =================== end shared settings reader ===================";
		for (const [rel, lrg] of [["actionscript/imp/simp_monoclemenu/MonocleMenu.as", "false"], ["actionscript/imp/simp_monoclemenu_lrg/MonocleMenu.as", "true"]]) {
			const t = fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n");
			const hostBlk = fs.readFileSync(path.join(root, "actionscript/scanner/hzs_host.as"), "utf8").replace(/\r\n/g, "\n");
			const want = hostBlk.slice(hostBlk.indexOf(S), hostBlk.indexOf(E) + E.length).split("__HZS_LRG__").join(lrg);
			expect(t.indexOf(want) > 0, "item 2: " + rel.split("/")[2] + " carries the thin host exactly (spliced)");
		}
	}
});

// ---------------------------------------------------------------- item 3: the toast key cap
// Flash TextField model: a 2 px gutter on each side; autoSize LEFT sizes the box to the text; autoSize NONE keeps the
// box and cuts glyphs past width - 2 (text wider than the box is laid out from the left, so the cut is on the right).
// The drawn key can be wider than the measuring pass saw (face resolution, hinting): "grow" models that.
function mkField(grow) {
	const f = { x: 0, y: 0, _w: 0, height: 20, autoSize: "left", text: "", textWidth: 0, textHeight: 0, drawnW: 0 };
	Object.defineProperty(f, "width", { get() { return this.autoSize === "none" ? this._w : this.textWidth + 4; }, set(v) { this._w = v; } });
	f.set = (s, size, measured) => { f.text = s; f.textHeight = Math.ceil(size * 1.2); f.textWidth = String(s).length * size * 0.62 + 0.37; f.drawnW = f.textWidth + (measured ? 0 : grow); if (f.autoSize !== "none") f.textWidth = f.drawnW; };
	return f;
}
function toast(z, grow, hintKey, hint) {
	const rings = [], kids = [];
	const gg = { beginFill() {}, endFill() {}, drawCircle() {}, lineStyle() {}, moveTo() {}, lineTo() {}, curveTo() {}, drawRect() {}, drawRoundRect(x, y, w, hh) { rings.push([x, y, w, hh]); } };
	const mk = () => ({ kids: [], addChild(k) { this.kids.push(k); kids.push(k); }, removeChildAt() { this.kids.shift(); }, get numChildren() { return this.kids.length; }, graphics: gg });
	global.flash = { text: { TextFieldAutoSize: { NONE: "none", LEFT: "left" } } };
	let measuring = true;
	const t = R.baseHost({ HZC_TST_HEAD: ["NEW MISSION"], HZC_EDGE: 0.1, Shape: function () { return mk(); }, Math: Math, flash: global.flash,
		hzcToastScale: () => z, hzcToastCol: () => 0xffffff, hzcLt: (s) => s, hzcCard() {}, hzcToastIcon() {}, hzcToastBar() {},
		hzcFit(tf, w) { if (tf.textWidth > w) { tf.text = tf.text.slice(0, Math.max(1, Math.floor(w / (13 * 0.62)))) + "..."; tf.textWidth = w; } },
		hzcField: () => mkField(grow),
		hzcSet: (tf, s, role, size) => tf.set(s, size, measuring) });
	for (const n of ["hzcKeyBox", "hzcHoldFs", "hzcHoldRow", "hzcToastDraw", "hzcCapDraw", "hzcCapRing"]) { if (R.fnText(HZC, n)) R.bind(t, HZC, n); }
	const cap = t.hzcCapDraw;
	t.hzcCapDraw = function () { measuring = false; const r = cap.apply(t, arguments); measuring = true; return r; };
	const tf = R.fnText(HZC, "hzcToastDraw");
	t.hzcToastDraw = R.mkFn(t, R.argNames(tf.sig), tf.body.replace(/Sprite\(e\.s\)/, "e.s"));
	const ev = { s: mk(), st: 0, title: "ONE SMALL STEP", line: "Follow the supervisor", sub: "", hint: hint, hintKey: hintKey };
	t.hzcToastDraw(ev);
	const ring = rings[rings.length - 1];
	const key = kids.filter((k) => k.text === hintKey)[0];
	const lab = kids[kids.indexOf(key) + 1];
	return { ev, ring, key, lab, z };
}
block("item 3", () => {
	for (const z of [0.75, 1, 1.07, 1.25, 1.5]) {
		for (const [hk, grow] of [["L", 0], ["L", 3], ["ENTER", 0], ["ENTER", 10], ["LMB", 9]]) {
			const r = toast(z, grow, hk, "SET MISSION ACTIVE");
			const what = "toast x" + z + " key " + hk + (grow ? " (drawn " + grow + " px wider than measured)" : "");
			// the key's visible text: from x + 2 for drawnW; the box cuts at x + width - 2 when it is a fixed box
			const k = r.key;
			const textR = k.x + 2 + k.drawnW;
			const cutR = k.autoSize === "none" ? k.x + k.width - 2 : Infinity;
			expect(textR <= cutR + 0.01, "item 3: " + what + ": no part of the key is cut on the right (text ends " + textR.toFixed(1) + ", field cuts " + (cutR === Infinity ? "never" : cutR.toFixed(1)) + ")");
			const ringL = r.ring[0], ringR = r.ring[0] + r.ring[2];
			if (!grow) expect(k.x + 2 >= ringL && textR <= ringR, "item 3: " + what + ": the key sits inside the ring (" + (k.x + 2).toFixed(1) + ".." + textR.toFixed(1) + " in " + ringL.toFixed(1) + ".." + ringR.toFixed(1) + ")");
			expect(Math.abs(ringL - 0.5 - Math.round(ringL - 0.5)) < 1e-9, "item 3: " + what + ": the cap starts on a whole pixel (ring at " + ringL + ")");
			const capL = ringL - 0.5, capR = capL + r.ring[2] + 1;
			const keyMid = k.x + (k.autoSize === "none" ? k.width : k.width) / 2;
			if (!grow) expect(Math.abs(keyMid - (capL + capR) / 2) <= 0.5, "item 3: " + what + ": the key is centered on the cap (" + keyMid.toFixed(1) + " vs " + ((capL + capR) / 2).toFixed(1) + ")");
			const tx = Math.round(80 * z), maxW = r.ev.w - tx - 18 * z;
			expect(Number.isInteger(r.lab.x) && r.lab.x - capR === Math.round(6 * z), "item 3: " + what + ": the label starts on a whole pixel, the same gap after the cap (" + r.lab.x + ")");
			expect(capR <= tx + maxW && r.lab.x + r.lab.width <= tx + maxW + 0.01 && r.lab.x >= capR, "item 3: " + what + ": cap and label stay in the text column (cap ends " + capR.toFixed(1) + ", label ends " + (r.lab.x + r.lab.width).toFixed(1) + ", column ends " + (tx + maxW).toFixed(1) + ")");
		}
	}
	// a label longer than the column is shortened; the cap never moves or shrinks
	const r = toast(0.75, 0, "L", "SET THIS VERY LONG MISSION ACTIVE AND TRAVEL TO THE MARKED LOCATION NOW");
	const tx = Math.round(80 * 0.75), maxW = r.ev.w - tx - 18 * 0.75;
	expect(r.lab.x + r.lab.width <= tx + maxW + 0.01, "item 3: a long label is shortened to the column at x0.75 (ends " + (r.lab.x + r.lab.width).toFixed(1) + " of " + (tx + maxW).toFixed(1) + ")");
	expect(body(HZC, "hzcHoldFs").indexOf("return 13;") >= 0 && body(HZC, "hzcToastDraw").indexOf('"nm",19 * z') >= 0 && body(HZC, "hzcToastDraw").indexOf('"rg",16 * z') >= 0 && body(HZC, "hzcCapDraw").indexOf('"hnm",hs,') >= 0, "item 3: no text size changes (hold 13, title 19, line 16, key 13)");
	expect(body(HZC, "hzcCapDraw").indexOf("TextFieldAutoSize.NONE") < 0, "item 3: the key's field is never a fixed box");
	if (!REV) {
		const S = fs.readFileSync(path.join(root, "actionscript/comms/hzc_block.as"), "utf8").replace(/\r\n/g, "\n");
		const cap = S.slice(S.indexOf("      private function hzcCapDraw("), S.indexOf("      private function hzcHoldRow("));
		for (const rel of ["actionscript/imp/imp/scripts/HUDMessagesMenu.as", "actionscript/imp/imp-Lrg/scripts/HUDMessagesMenu.as"]) {
			const t = fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n");
			expect(t.indexOf(cap) > 0, "item 3: " + rel.split("/")[2] + " carries the cap change (spliced)");
		}
	}
});

R.finish("fix_0441_r6");
