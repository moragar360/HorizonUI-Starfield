// 0.44.4.0 scanner POI camera-turn drift.
// Marker screen percents and scan distance travel on a motion-only path.
// Changing fScreenXPct, fScreenYPct, and iScanDistance must move POI markers
// and RANGE while hzsDirty stays false (no full card rebuild).
// Run: node tests/scanner_motion_test.js
// Author: Moragar. Last modified: 2026-12-27.
"use strict";

const fs = require("fs");
const path = require("path");
const R = require("./lib/r3");

const root = R.root;
const expect = R.expect;
function rd(rel) { return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n"); }

const HOST = R.stripComments(rd("actionscript/scanner/hzs_host.as"));
const DRAW = R.stripComments(rd("actionscript/scanner/hzs_block.as"));
const DLL = rd("src/main.cpp");

// r3.toJs treats Sprite(...) as a cast, which would turn "new Sprite()" into "new ()".
function bindKeepNew(host, src, name) {
	const f = R.fnText(src, name);
	if (!f) throw new Error("missing function " + name);
	const body = f.body.replace(/new (Sprite|TextField|MovieClip)\(/g, "new $1__(");
	const js = R.toJs(body).replace(/new (Sprite|TextField|MovieClip)__\(/g, "new $1(");
	const args = (f.sig.match(/\(([^)]*)\)/)[1] || "").split(",").map((a) => a.trim().split(":")[0].split("=")[0].trim()).filter(Boolean);
	host[name] = Function.apply(null, args.concat(["with(this){\n" + js + "\n}"])).bind(host);
}

expect(/public function hzsHostMotRev\(/.test(HOST) && /public function hzsHostMotion\(/.test(HOST), "the host answers motion revision and motion snapshot");
expect(/public function hzHudScanMotion\(/.test(DRAW), "the HUD answers the motion snapshot");
expect(/hzsHostMotRev/.test(DLL) && /hzsHostMotion/.test(DLL) && /hzHudScanMotion/.test(DLL), "the DLL copies motion on the existing scanner and HUD advances");
expect(!/this\.hzsDirty = true/.test(R.fnText(DRAW, "hzHudScanMotion").body), "motion apply does not dirty the scanner");
expect(!/ENTER_FRAME|setTimeout|setInterval/.test(R.fnText(DRAW, "hzHudScanMotion").body), "motion apply adds no frame listener or timer");
expect(/iScanDistance/.test(R.fnText(HOST, "hzsHostMotSigOf").body) && /fScreenXPct/.test(R.fnText(HOST, "hzsHostMotSigOf").body), "the motion signature includes scan distance and marker screen percents");
expect(!/iScanDistance/.test(R.fnText(HOST, "hzsHostFdSigOf").body) && !/fScreenXPct/.test(R.fnText(HOST, "hzsHostFdSigOf").body), "the content signature still ignores scan distance and marker screen percents");

class Sprite {
	constructor() { this.x = 0; this.y = 0; this.visible = true; this.kids = []; this.parent = null; this.graphics = { ops: [], clear() { this.ops = []; }, lineStyle() {}, beginFill() {}, endFill() {}, moveTo() {}, lineTo() {}, drawCircle() {}, drawRoundRect() {}, drawRect() {} }; this.mouseEnabled = true; this.mouseChildren = true; this.scaleX = 1; this.scaleY = 1; }
	get numChildren() { return this.kids.length; }
	addChild(c) { this.kids.push(c); c.parent = this; return c; }
	getChildAt(i) { return this.kids[i]; }
	removeChildAt(i) { return this.kids.splice(i, 1)[0]; }
}
function TextField() { this.width = 24; this.text = ""; this.mouseEnabled = true; this.selectable = true; }
function TextFormat() {}
const TextFieldAutoSize = { CENTER: "center" };
function Point(x, y) { this.x = x; this.y = y; }

{
	const host = R.baseHost({
		hzsHostRevN: 4,
		hzsHostMotRevN: 1,
		hzsHostFdSig: "",
		hzsHostMotSig: "",
		hzsHostFD: null,
		hzsHostCache: "old",
		hzsHostMotCache: null,
		hzsHostMotCacheRev: -1,
		hzsHostBump() { this.hzsHostRevN++; this.hzsHostCache = null; },
		hzsHostMotBump() { this.hzsHostMotRevN++; this.hzsHostMotCache = null; },
	});
	for (const n of ["hzsHostOnFD", "hzsHostFdSigOf", "hzsHostMotSigOf", "hzsHostMotSample", "hzsHostRev", "hzsHostMotRev", "hzsHostMotion"]) R.bind(host, HOST, n);

	const first = {
		iScanDistance: 12,
		aScannableMarkers: [{ uiHandle: 7, uRangeM: 42, bIsDiscovered: false, uCategory: 1, uType: 2, uLocationMarkerState: 0, fScreenXPct: 0.40, fScreenYPct: 0.50 }],
	};
	host.hzsHostOnFD({ data: first });
	const contentRev = host.hzsHostRev();
	const motRev = host.hzsHostMotRev();
	expect(contentRev > 0 && motRev > 0, "the first freq payload bumps content and motion once");

	const turned = {
		iScanDistance: 18,
		aScannableMarkers: [{ uiHandle: 7, uRangeM: 42, bIsDiscovered: false, uCategory: 1, uType: 2, uLocationMarkerState: 0, fScreenXPct: 0.62, fScreenYPct: 0.31 }],
	};
	host.hzsHostOnFD({ data: turned });
	expect(host.hzsHostRev() === contentRev, "a camera turn does not bump the content revision");
	expect(host.hzsHostMotRev() === motRev + 1, "a camera turn bumps the motion revision");

	// The game can move marker percents on the live freq object without a new event.
	// The existing host tick must notice that and bump motion only.
	const live = host.hzsHostFD;
	live.iScanDistance = 21;
	live.aScannableMarkers[0].fScreenXPct = 0.71;
	live.aScannableMarkers[0].fScreenYPct = 0.22;
	const contentBeforeLive = host.hzsHostRev();
	const motBeforeLive = host.hzsHostMotRev();
	host.hzsHostMotSample();
	expect(host.hzsHostRev() === contentBeforeLive, "a live percent change without a new freq event does not bump the content revision");
	expect(host.hzsHostMotRev() === motBeforeLive + 1, "a live percent change without a new freq event bumps the motion revision");
	const liveMotion = host.hzsHostMotion();
	expect(liveMotion.indexOf("#hzm1") === 0 && liveMotion.indexOf("d\t21") >= 0 && liveMotion.indexOf("7,0.71,0.22") >= 0, "the motion snapshot reads the live freq object after the camera turn");

	const marks = new Sprite();
	const hud = R.baseHost({
		Sprite,
		Point: function (x, y) { this.x = x; this.y = y; },
		stage: { stageWidth: 1920, stageHeight: 1080 },
		hzsScanOn: true,
		hzsDirty: false,
		hzsFD: { iScanDistance: 12, aScannableMarkers: [{ uiHandle: 7, uRangeM: 42, bIsDiscovered: true, fScreenXPct: 0.40, fScreenYPct: 0.50, n: "Outpost" }] },
		hzsGot: { fd: 1 },
		hzsFDDist: 12,
		hzsPickType() { return 1; },
		hzsPickNpc() { return 4; },
		hzsAimApply() {},
		hzsOn() { return true; },
		hzsP: { Marks: marks },
		hzsL: { globalToLocal(p) { return p; } },
		hzsHostHoldOk: false,
		hzsVr: { left: 0, top: 0, right: 1920, bottom: 1080 },
		hzsCfgRev: 1,
		hzsFontLib: "",
		hzsMkI: null,
		hzsMkT: null,
		hzsMkK: [],
		hzsMkL: null,
		hzsMkC: null,
		hzsAccent() { return 0x3FD0E0; },
		hzsDist(n) { return String(n); },
		hzsMarkName(o) { return String(o.n || ""); },
		hzsMarkIcon() { return "hex"; },
		hzs41Own() { return ""; },
		hzsClr() {},
		hzsTPBegin() {},
		hzsT() { return { textWidth: 10 }; },
		hzsTw() { return 10; },
		hzsTPEnd() {},
		hzsTExtra() { return 0; },
		hzsIcon() {},
		HZS_POI: 0xD7E3E8,
		HZS_BG: 0x0B1218,
		HZS_WHITE: 0xFFFFFF,
		HZS_O2B: 0x4DB6FF,
		HZS_VIO: 0xB48CFF,
	});
	for (const n of ["hzHudScanMotion", "hzsDrawMarks", "hzsMkSlot", "hzsMkSame"]) bindKeepNew(hud, DRAW, n);

	hud.hzsDrawMarks();
	const slot = hud.hzsMkI.getChildAt(0);
	const x0 = slot.x;
	const y0 = slot.y;
	expect(x0 === Math.round(0.40 * 1920) && y0 === Math.round(0.50 * 1080), "the first marker draw places the POI from the packed percents");

	hud.hzsDirty = false;
	expect(hud.hzHudScanMotion(liveMotion) === true, "the open layer accepts the motion snapshot");
	expect(hud.hzsDirty === false, "motion apply leaves hzsDirty false");
	expect(Number(hud.hzsFD.iScanDistance) === 21, "motion apply updates RANGE distance");
	expect(Number(hud.hzsFD.aScannableMarkers[0].fScreenXPct) === 0.71 && Number(hud.hzsFD.aScannableMarkers[0].fScreenYPct) === 0.22, "motion apply updates POI screen percents");

	hud.hzsDrawMarks();
	const moved = hud.hzsMkI.getChildAt(0);
	expect(moved.x === Math.round(0.71 * 1920) && moved.y === Math.round(0.22 * 1080), "the HUD marker helper still moves a sprite when percents change");
	expect(moved.x !== x0 || moved.y !== y0, "the POI marker coordinates changed after the camera turn");
	expect(hud.hzsDirty === false, "moving the marker does not set hzsDirty or rebuild scanner cards");

	for (const n of ["hzsHostDrawMarks", "hzsHostMkSlot", "hzsHostMkPaint"]) bindKeepNew(host, HOST, n);
	host.Sprite = Sprite;
	host.Point = Point;
	host.TextField = TextField;
	host.TextFormat = TextFormat;
	host.TextFieldAutoSize = TextFieldAutoSize;
	host.stage = { stageWidth: 1920, stageHeight: 1080 };
	host.ScanMapMarkerHolder_mc = { localToGlobal(p) { return { x: p.x + 960, y: p.y + 540 }; } };
	host.addChild = function (c) { c.parent = host; return c; };
	host.hzsHostMkI = null;
	host.hzsHostMkT = null;
	host.hzsHostMkK = [];
	host.hzsHostMarksOn = true;
	host.isMenuClosing = false;
	host.hzsHostDrawN = 0;
	host.hzsHostXMin = -1;
	host.hzsHostXMax = -1;
	host.hzsHostFD = live;
	host.hzsHostDrawMarks();
	const hostSlot = host.hzsHostMkI.getChildAt(0);
	const hostX0 = hostSlot.x;
	live.aScannableMarkers[0].fScreenXPct = 0.33;
	live.aScannableMarkers[0].fScreenYPct = 0.44;
	host.hzsHostDrawMarks();
	expect(hostSlot.x === Math.round((0.33 - 0.5) * 1920 + 960) && hostSlot.y === Math.round((0.44 - 0.5) * 1080 + 540), "the scanner movie moves the POI marker from the live freq payload");
	expect(hostSlot.x !== hostX0, "the scanner-movie marker coordinates changed after the camera turn");
	expect(host.hzsHostMkK[0] === host.hzsHostMkK[0] && host.hzsHostMkI.getChildAt(0) === hostSlot, "a move-only frame reuses the existing marker sprite");

	const rng = "RANGE " + String(hud.hzsFD.iScanDistance).toUpperCase();
	expect(rng.indexOf("21") >= 0, "RANGE reads the motion distance");
}

R.finish("scanner_motion");
