// 0.44.1 round 7b/7c: the scanned person's name on a plain hover with auto scan. The mode row reads PERSON SCAN and
// RANGE shows, so the game has applied a person pick, yet neither the person card nor the world tag drew. Both read
// one cached aim flag (hzsAim, from the HUD hover point, HUDRolloverData) that v0.44.0 did not have, while the mode
// row and the range only read the pick. The flag is decided when a hover or pick event arrives and is not retested
// when the scan distance arrives later, so a person picked before the first distance stays hidden until the hover
// point moves. Runs the production AS bodies (events, aim, models, the tag decision, the panel draw) on a mock host
// with the game's own payload shapes, and checks both names show: the tag over the person and the card.
// Round 7d: the person's span covers the body on either side of the hover point (feet, chest or head).
// Round 7c: the person's aim gate is kept (card and tag); the scan distance retests it, and a new person with no hover
// point since the previous pick is not judged by the previous target's point.
// 0.44.3: the scanner no longer closes the game's item card or container list (MonocleMenu_StopContainerView). That
// card carries TAKE and TRANSFER in the scanner. The stale-point rule that kept later names is unchanged.
// HZ_FIX_REV=<rev> reads the sources from that git revision (edeab0e, 7ede440 and b912f3c must fail).
// Run: node tests/fix_0441_r7b_test.js
// Author: Moragar. Last modified: 2026-12-17.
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
const HZS = R.stripComments(srcAt(REV, "actionscript/scanner/hzs_block.as"));
const expect = R.expect;
function body(s, n) { const f = R.fnText(s, n); return f ? f.body : ""; }
function block(name, fn) {
	try { fn(); } catch (e) { expect(false, name + ": threw " + String(e && e.message || e).split("\n")[0]); }
}
const NO_POLL = /ENTER_FRAME|addEventListener|new Timer|setTimeout|setInterval|getTimer|getBounds|getChildAt|getChildByName/;

const NPC = 4, FLORA = 2, OBJECT = 5, NONE = 0;
// The game's pick payload for a person (MonoclePickRefData as onPickDataUpdate reads it): no screen position.
function personPick() {
	return { uPickRefType: NPC, sName: "Ship Services Technician", uFormID: 0x0021A3F4, uHandle: 0x00100A2C, bIsAlive: true,
		bIsDiscovered: true, bIsScannable: true, bCanCastSocialSpells: false, bHasBounty: false, bBountyAccepted: false,
		uScanType: 0, uSocialType: 0, bShouldApplyPickFrameDelay: true, PickRefDetailsA: [] };
}
// One scanner movie: the shipped event handlers, aim gate, models and tag decision. The card draw is the shipped
// hzsDrawPanel with a stub body draw that records the name it was given.
function scanner() {
	const h = R.baseHost({
		PICK_TYPE_NONE: NONE, PICK_TYPE_RESOURCE: 1, PICK_TYPE_FLORA: FLORA, PICK_TYPE_FAUNA: 3, PICK_TYPE_NPC: NPC, PICK_TYPE_OBJECT: OBJECT, PICK_TYPE_MAP_MARKER: 6,
		PICK_TYPE_CONTAINER: 7, PICK_TYPE_LOOSE_ITEM: 8, STOP_CONTAINER_VIEW: "MonocleMenu_StopContainerView", UseItemCard: false,
		Event: function(type) { this.type = type; }, lootStops: [], uint: (v) => Number(v) >>> 0,
		HZS_AIM_FRAC: 0.08, HZS_AIM_TAN_HH: 0.916331177, HZS_AIM_CHEST: 1.4, HZS_AIM_HEAD: 1.7, HZS_AIM_LIFT_NEAR: 1,
		Math: Math, Number: Number, String: String,
		stage: { stageWidth: 1920, stageHeight: 1080 },
		CurrentPickRefType: NONE, bDoingSocialScan: false, bPickHasBounty: false, bPickBountyAccepted: false, socialSpellList: null,
		hzsAim: true, hzsRollHave: false, hzsRollShow: false, hzsRollX: 0, hzsRollY: 0, hzsReady: false, hzsVr: null, hzsL: null,
		hzsPA: null, hzsPD: null, hzsPAKey: "", hzsFD: null, hzsMD: { aSocialSpells: [] }, hzsGot: {},
		hzsRollFresh: false, hzsAimStale: false, hzsPAId: "", hzsFDDist: -1, hzsSocNm: "", hzsSocId: 0, hzsSocShown: "", hzsDirty: false, hzsRetSig: "x", hzsCfgRev: 1, hzsVrRev: 1,
		hzsSig: {}, hzsSz: {}, hzsTk: 1,
		hzsP: { Social: { visible: false, drawnN: null }, Info: { visible: false, drawnN: null }, Ret: {}, Frame: {}, Tag: { visible: false } },
		hzsAccent: () => 0x3FD0E0, hzsTr: (s) => s, hzsCs: (s) => String(s).toUpperCase(), hzsGs: (s) => String(s).toUpperCase(),
		hzsPickMarkName: () => "", hzsPickDisc: () => true, hzsDist: (d) => d + " m", hzsSer: (m) => (m == null ? "~" : JSON.stringify(m)),
		hzsClr() {}, hzsTPBegin() {}, hzsTPEnd() {}, hzsK: () => 1, hzsKeyOf: (n) => n, hzsInfoLine: (s) => s, hzsNum: (n) => String(n),
		hzsBtnInfo: () => ({ vis: false, en: false, key: "", lab: "", font: "" }),
		hzsHostLive: true, hzsPickType() { return this.CurrentPickRefType; }, hzsPickNone: () => 0, hzsPickRes: () => 1, hzsPickFlo: () => 2, hzsPickFau: () => 3, hzsPickNpc: () => 4, hzsPickMrk: () => 6,
		hzsSocialScan() { return this.bDoingSocialScan === true; }, hzsHasBounty() { return this.bPickHasBounty === true; }, hzsBountyAcc() { return this.bPickBountyAccepted === true; }, hzsSpellSel: () => -1,
		hzsDSocial(p, m) { p.drawnN = m.n; return [312, 61]; },
		hzsDInfo(p, m) { p.drawnN = m.n; return [340, 146]; },
	});
	h.hzsOn = (k) => k === "ScanShowWorldTags" || k === "ScanShowInfo" || k === "ScanShowMode";
	h.BSUIDataManager = { dispatchEvent: (ev) => { h.lootStops.push(ev.type); } };
	for (const n of ["hzsOnRoll", "hzsOnActAim", "hzsAimFromPick", "hzsAimNear", "hzsAimLift", "hzsAimBody", "hzsAimApply",
		"hzsOnPD", "hzsOnFD", "hzsOnPickApplied", "hzsSocialOn", "hzsPickSettled", "hzs51PickLive",
		"hzsMTag", "hzsMSocial", "hzsMMode", "hzsMInfo", "hzsDrawPanel"]) R.bind(h, HZS, n);
	// older revisions carry the person-name memory and the tag skip: bind them so those revisions run to the end
	for (const n of ["hzsSocRemember", "hzsSocKey", "hzsSocShownFor"]) { if (R.fnText(HZS, n)) R.bind(h, HZS, n); }
	// the shipped hzsDrawRet from its start to the serialization: the range text and the tag it will draw
	const ret = R.fnText(HZS, "hzsDrawRet");
	const cut = ret.body.indexOf("var ser:String = this.hzsSer(tag);");
	h.retDecision = R.mkFn(h, [], ret.body.slice(0, cut) + "\nreturn {rng:rng, tag:tag};");
	// the game's hover provider and its pick hook
	h.roll = (x, y) => h.hzsOnRoll({ data: { fScreenX: x, fScreenY: y } });
	h.act = (on) => h.hzsOnActAim({ data: { bShowRolloverActivation: on } });
	h.pick = (d) => { h.CurrentPickRefType = d.uPickRefType; h.hzsOnPD({ data: d }); h.hzsOnPickApplied(d); };
	h.freq = (m) => h.hzsOnFD({ data: { iScanDistance: m } });
	// one tick: cards first, then the tag (hzsTick's order)
	h.tick = () => {
		h.hzsDrawPanel("Social"); h.hzsDrawPanel("Info");
		const r = h.retDecision();
		h.hzsP.Tag.visible = r.tag != null; h.tagName = r.tag != null ? String(r.tag.n) : null; h.rng = r.rng;
		const md = h.hzsMMode();
		h.mode = md ? md.m : "";
	};
	return h;
}
const NAME = "SHIP SERVICES TECHNICIAN";
function seen(h) {
	return { mode: h.mode, rng: h.rng, card: h.hzsP.Social.visible && h.hzsP.Social.drawnN === NAME, tag: h.hzsP.Tag.visible && h.tagName === NAME, aim: h.hzsAim };
}
const show = (v) => "mode " + JSON.stringify(v.mode) + ", " + JSON.stringify(v.rng) + ", card " + v.card + ", tag " + v.tag + ", aim " + v.aim;

// The person at 4 m. The hover point is his root (his feet), 1920x1080 stage units: x 905 (55 px left of the
// crosshair), y 731 (191 px under it): outside the plain 8 percent box, inside the root-to-head span at 4 m.
const ROOT = [905, 731];
const KIOSK = { uPickRefType: OBJECT, sName: "Trade Kiosk", uFormID: 0x31, uHandle: 0x32 };
function ticks(h, n) { for (let f = 0; f < (n || 6); f++) h.tick(); return seen(h); }

block("still hover, auto scan: shown", () => {
	// A: the hover point arrives, the person pick is applied (its delay), and the scan distance comes after it.
	// No social payload (no spells, no bounty): a plain hover, no full scan.
	const a = scanner();
	a.roll(ROOT[0], ROOT[1]);
	a.act(true);
	a.pick(personPick());
	const before = ticks(a, 2);
	expect(!before.aim, "A: with no distance yet the span cannot be tested (aim " + before.aim + ")");
	a.freq(4);
	const va = ticks(a);
	expect(va.mode === "PERSON SCAN" && va.rng === "RANGE 4 M", "A: the game's state of the capture: mode PERSON SCAN and the range (" + show(va) + ")");
	expect(va.tag, "A: the distance arrives after the pick: the person's name tag shows (" + show(va) + ")");
	expect(va.card, "A: and the person card with the name (" + show(va) + ")");
	// A2: a distance from the previous target is already there (valid, 12 m); the point is far enough below the
	// crosshair that the 12 m span misses it and the 4 m span holds it
	const a2 = scanner();
	a2.freq(12);
	a2.roll(960, 900);
	a2.pick(personPick());
	expect(!ticks(a2, 2).tag, "A2: tested at the old distance (12 m) the point is outside the span (" + show(seen(a2)) + ")");
	a2.freq(4);
	const v2 = ticks(a2);
	expect(v2.tag && v2.card, "A2: the distance changes to 4 m after the pick: both show (" + show(v2) + ")");
	// B: the distance already known when the pick arrives
	const b = scanner();
	b.freq(4);
	b.roll(ROOT[0], ROOT[1]);
	b.pick(personPick());
	const vb = ticks(b);
	expect(vb.tag && vb.card, "B: distance first: tag and card both name the person (" + show(vb) + ")");
	// C: the hover point is left from the previous target (a kiosk, x 1650) and no point is sent for the person:
	// the person is not judged by it, so both show; the next point decides
	const c = scanner();
	c.freq(12);
	c.roll(1650, 520);
	c.pick(KIOSK);
	c.freq(4);
	c.pick(personPick());
	const vc = ticks(c);
	expect(vc.mode === "PERSON SCAN" && vc.tag && vc.card, "C: a hover point left from the previous target: tag and card both name the person (" + show(vc) + ")");
	c.freq(5);
	expect(ticks(c).tag, "C: a distance change while the point is not the person's does not hide him");
	c.roll(1700, 520);
	const vc2 = ticks(c);
	expect(!vc2.tag && !vc2.card, "C: a point for him that is off the crosshair hides both (" + show(vc2) + ")");
	c.roll(960, 540);
	expect(ticks(c).tag && seen(c).card, "C: and the crosshair back on him shows both");
	// D: the crosshair right on him: both, every tick
	const d = scanner();
	d.freq(4);
	d.roll(960, 540);
	d.pick(personPick());
	let both = 0;
	for (let f = 0; f < 6; f++) { d.tick(); const v = seen(d); if (v.tag && v.card) both++; }
	expect(both === 6, "D: crosshair on him: the tag and the card show together on every tick (" + both + " of 6)");
	// E: another person next: the tag and the card follow the new name at once
	d.pick(Object.assign(personPick(), { sName: "Port Authority Officer", uFormID: 0x55, uHandle: 0x66 }));
	d.tick();
	expect(d.hzsP.Tag.visible && d.tagName === "PORT AUTHORITY OFFICER" && d.hzsP.Social.drawnN === "PORT AUTHORITY OFFICER", "E: a new person: tag " + d.tagName + ", card " + d.hzsP.Social.drawnN);
	// F: the pick leaves the person (PLANET SCAN): no person card, no person tag
	d.pick({ uPickRefType: NONE, sName: "", uFormID: 0, uHandle: 0 });
	d.tick();
	expect(d.mode === "PLANET SCAN" && !d.hzsP.Social.visible && !d.hzsP.Tag.visible, "F: off the person: no card and no tag (" + show(seen(d)) + ")");
});

block("still hover on the hip, any body point", () => {
	// The capture: 4 m, the crosshair on his right hip. The payload's body point is not known from source; at 4 m
	// in 1920x1080 units he spans y 315 (head) to 731 (feet), x 905 at his center. Each point, every event order
	// tested in notes, here the capture's: hover point, pick, then the distance.
	for (const [what, y] of [["feet", 731], ["chest", 384], ["head", 315], ["middle", 523]]) {
		const h = scanner();
		h.roll(905, y);
		h.pick(personPick());
		h.freq(4);
		const v = ticks(h);
		expect(v.mode === "PERSON SCAN" && v.tag && v.card, "hip: the hover point at his " + what + " (y " + y + "): tag and card show (" + show(v) + ")");
		h.roll(905 + 1920 * 0.25, y);
		const off = ticks(h);
		expect(!off.tag && !off.card, "hip: the same point 480 px to the side: hidden (" + show(off) + ")");
	}
});

block("crosshair off the person: hidden", () => {
	// a: the point is far to the side, the distance known: a person picked there shows neither card nor tag
	const a = scanner();
	a.freq(4);
	a.roll(960 + 1920 * 0.25, 540);
	a.pick(personPick());
	const va = ticks(a);
	expect(va.mode === "PERSON SCAN" && !va.card && !va.tag && !va.aim, "a: the pick is a person but the crosshair is off him: no card, no tag (" + show(va) + ")");
	// a2: the same with the distance arriving after the pick
	const a2 = scanner();
	a2.roll(960 - 1920 * 0.25, 540);
	a2.pick(personPick());
	a2.freq(4);
	const v2 = ticks(a2);
	expect(!v2.card && !v2.tag, "a2: the distance arrives later and the point is still off him: no card, no tag (" + show(v2) + ")");
	// a3: the crosshair leaves him while the pick is still the person (the point moves away)
	const a3 = scanner();
	a3.freq(4);
	a3.roll(960, 540);
	a3.pick(personPick());
	expect(ticks(a3).tag, "a3: on him: shown");
	a3.roll(960 + 1920 * 0.3, 540);
	const v3 = ticks(a3);
	expect(!v3.card && !v3.tag, "a3: the point moves off him: both hidden (" + show(v3) + ")");
	// a4: at 10 m (his height is 178 px) the crosshair 304 px above or below the point is off him, whichever body
	// point the hover payload carries
	for (const y of [540 - 304, 540 + 304]) {
		const a4 = scanner();
		a4.freq(10);
		a4.roll(960, y);
		a4.pick(personPick());
		expect(!ticks(a4).tag && !seen(a4).card, "a4: 10 m, point at y " + y + ": more than his height from the crosshair: hidden (" + show(seen(a4)) + ")");
	}
});

block("other picks keep the aim gate", () => {
	// a plant whose hover point is well off the crosshair: its card and tag stay hidden (unchanged)
	const p = scanner();
	p.freq(6);
	p.roll(960 + 1920 * 0.25, 540);
	p.pick({ uPickRefType: FLORA, sName: "Bladder Grass", uFormID: 0x77, uHandle: 0x78, bIsDiscovered: true, PickRefDetailsA: ["Fiber"], sTemperment: "" });
	p.tick();
	expect(p.hzsAim === false && !p.hzsP.Tag.visible && !p.hzsP.Info.visible, "a plant off the crosshair: no tag and no info card (aim " + p.hzsAim + ")");
	p.roll(960, 540);
	p.tick();
	expect(p.hzsP.Tag.visible && p.hzsP.Info.visible, "the same plant under the crosshair: tag and info card");
	const o = scanner();
	o.freq(3);
	o.roll(960 - 1920 * 0.3, 540);
	o.pick({ uPickRefType: OBJECT, sName: "Crate", uFormID: 0x88, uHandle: 0x89 });
	o.tick();
	expect(!o.hzsP.Tag.visible, "an object off the crosshair: no tag");
	// a loot-box point off the crosshair, then a new object with no newer point: the name stays
	const stuck = scanner();
	stuck.roll(960 + 1920 * 0.3, 540);
	stuck.pick({ uPickRefType: OBJECT, sName: "First Aid Box", uFormID: 0x91, uHandle: 0x92 });
	stuck.tick();
	expect(!stuck.hzsP.Tag.visible, "the loot-box point is off the crosshair: that box has no name tag");
	stuck.pick({ uPickRefType: OBJECT, sName: "Dead Spacer", uFormID: 0x93, uHandle: 0x94 });
	stuck.tick();
	expect(stuck.hzsAim === true && stuck.hzsP.Tag.visible && stuck.tagName === "DEAD SPACER", "the next object is not judged by the loot-box point");
	const box = scanner();
	box.pick({ uPickRefType: 7, sName: "First Aid Box", uFormID: 1, uHandle: 2 });
	expect(box.lootStops.length === 0, "a container pick leaves the game's container list open (no StopContainerView)");
	const who = scanner();
	who.pick(personPick());
	expect(who.lootStops.length === 0, "a person pick sends no StopContainerView");
	const loose = scanner();
	loose.pick({ uPickRefType: 8, sName: "Med Pack", uFormID: 3, uHandle: 4, bUseItemCard: true });
	expect(loose.lootStops.length === 0, "a loose item that uses the item card keeps the game's item card (no StopContainerView)");
	// A normal open already read settings in hzsInit, a few frames before this frame, so both early
	// returns are live. Nothing is closed. The settings files are not opened again.
	const opened = scanner();
	R.bind(opened, HZS, "hzsOnOpened");
	opened.HZS_REREAD_MS = 3000;
	opened.now = 400;
	opened.getTimer = () => opened.now;
	let reads = 0;
	opened.hzsRead = () => { reads++; };
	opened.hzsHudOpen = () => {};
	opened.CurrentPickRefType = 7;
	opened.hzsReading = true;
	opened.hzsReadT = 100;
	opened.hzsOpenReads = 0;
	opened.hzsOnOpened();
	expect(opened.lootStops.length === 0, "open while a settings read is running leaves the container list open");
	expect(reads === 0 && opened.hzsOpenReads === 0, "open while a settings read is running does not start another read");
	opened.lootStops.length = 0;
	opened.hzsReading = false;
	opened.hzsOnOpened();
	expect(opened.lootStops.length === 0, "open inside the reread window leaves the container list open");
	expect(reads === 0 && opened.hzsOpenReads === 0, "open inside the reread window does not start another read");
});

block("source", () => {
	const ret = body(HZS, "hzsDrawRet");
	expect(ret.indexOf("hzsSocShownFor") < 0 && !/if\(tag != null[^\n]*\{ tag = null; \}/.test(ret.slice(0, ret.indexOf("hzsSer(tag)"))), "the world tag is never dropped for the person the card names");
	expect(/hzsAim === false/.test(body(HZS, "hzsMSocial")) && /hzsAim === false/.test(body(HZS, "hzsMTag")), "the person card and the tag keep the aim gate");
	expect(/hzsAimApply\(\)/.test(body(HZS, "hzsOnFD")) && body(HZS, "hzsOnFD").indexOf("hzsFDDist") >= 0, "the scan distance retests the aim once per whole-meter change");
	for (const n of ["hzsSocRemember", "hzsSocNm", "hzsSocId"]) expect(HZS.indexOf(n) < 0, n + " is gone (written, never read)");
	expect(/"n":who/.test(body(HZS, "hzsMSocial")), "the person card model carries the name");
	expect(!NO_POLL.test(body(HZS, "hzsMTag") + body(HZS, "hzsMSocial") + body(HZS, "hzsDrawRet") + body(HZS, "hzsDrawPanel")), "no bounds, timers or frame handlers added");
	expect(body(HZS, "hzsTick").indexOf("hzsAim") < 0, "the frame tick still does not run the aim check");
	expect(R.fnText(HZS, "hzsCloseLoot") == null && HZS.indexOf("STOP_CONTAINER_VIEW") < 0 && HZS.indexOf("StopContainerView") < 0, "0.44.3: the scanner block sends no StopContainerView (hzsCloseLoot is gone)");
	expect(/if\(idNew && !this\.hzsRollFresh\) \{ this\.hzsAimStale = true; this\.hzsAim = true; this\.hzsRetSig = null; \}/.test(body(HZS, "hzsOnPickApplied")), "the missing-name fix stays: a new pick is not judged by an older hover point");
	if (!REV) {
		const blk = fs.readFileSync(path.join(root, "actionscript/scanner/hzs_block.as"), "utf8").replace(/\r\n/g, "\n");
		const S = "      // ===================== Horizon UI Scanner (monoclemenu) =====================";
		const E = "      // =================== end shared settings reader ===================";
		for (const [rel, lrg] of [["actionscript/imp/simp_monoclemenu/MonocleMenu.as", "false"], ["actionscript/imp/simp_monoclemenu_lrg/MonocleMenu.as", "true"]]) {
			const t = fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n");
			const hostBlk = fs.readFileSync(path.join(root, "actionscript/scanner/hzs_host.as"), "utf8").replace(/\r\n/g, "\n");
			const want = hostBlk.slice(hostBlk.indexOf(S), hostBlk.indexOf(E) + E.length).split("__HZS_LRG__").join(lrg);
			expect(t.indexOf(want) > 0, rel.split("/")[2] + " carries the thin host exactly (spliced)");
		}
	}
});

R.finish("fix_0441_r7b");
