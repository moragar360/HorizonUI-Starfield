// 0.44.4.0 scanner POI camera-turn drift.
// POI markers are drawn on MonocleMenu from the live freq payload.
// A camera turn must not bump the content revision or rebuild scanner cards.
// A still camera must not rewrite marker sprites. RANGE distance stays on the HUD.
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

expect(!/public function hzsHostMotRev\(/.test(HOST) && !/public function hzsHostMotion\(/.test(HOST), "the host does not answer a marker motion snapshot");
expect(/public function hzsHostDistRev\(/.test(HOST) && /public function hzsHostDist\(/.test(HOST), "the host answers RANGE distance");
expect(/public function hzHudScanDist\(/.test(DRAW) && !/function hzHudScanMotion\(/.test(DRAW), "the HUD answers RANGE distance and not a marker motion snapshot");
expect(/hzsHostDistRev/.test(DLL) && /hzHudScanDist/.test(DLL) && !/hzHudScanMotion/.test(DLL) && !/ScanHostMotionPush/.test(DLL), "the DLL copies RANGE distance and does not push marker motion");
expect(!/this\.hzsDirty = true/.test(R.fnText(DRAW, "hzHudScanDist").body), "distance apply does not dirty the scanner");
expect(!/ENTER_FRAME|setTimeout|setInterval/.test(R.fnText(DRAW, "hzHudScanDist").body), "distance apply adds no frame listener or timer");
expect(!/iScanDistance/.test(R.fnText(HOST, "hzsHostFdSigOf").body) && !/fScreenXPct/.test(R.fnText(HOST, "hzsHostFdSigOf").body) && !/uRangeM/.test(R.fnText(HOST, "hzsHostFdSigOf").body), "the content signature still ignores scan distance, marker screen percents, and one-meter ranges");
expect(/public function hzsHostRangeRev\(/.test(HOST) && /public function hzsHostRanges\(/.test(HOST) && /public function hzHudScanRanges\(/.test(DRAW), "the host answers compact marker ranges and the HUD applies them");
expect(!/this\.hzsDirty = true/.test(R.fnText(DRAW, "hzHudScanRanges").body), "range apply does not dirty the scanner");
expect(/hzsHostMarksI/.test(HOST) && /c !== this\.hzsHostMkI/.test(R.fnText(HOST, "hzsHideVanilla").body), "marker layers are named and skipped by the unnamed-clip hide");

class Sprite {
	constructor() { this.x = 0; this.y = 0; this.visible = true; this.alpha = 1; this.name = null; this.kids = []; this.parent = null; this.writes = 0; this.graphics = { ops: [], clears: 0, clear() { this.ops = []; this.clears++; }, lineStyle() {}, beginFill() {}, endFill() {}, moveTo() {}, lineTo() { this.ops.push(["lt"]); }, drawCircle() {}, drawRoundRect() { this.ops.push(["rr"]); }, drawRect() {} }; this.mouseEnabled = true; this.mouseChildren = true; this.scaleX = 1; this.scaleY = 1; }
	get numChildren() { return this.kids.length; }
	addChild(c) { this.kids.push(c); c.parent = this; return c; }
	getChildAt(i) { return this.kids[i]; }
	removeChildAt(i) { return this.kids.splice(i, 1)[0]; }
	removeChild(c) { const i = this.kids.indexOf(c); if (i >= 0) this.kids.splice(i, 1); c.parent = null; return c; }
}
function TextField() { this.width = 24; this.text = ""; this.textWidth = 30; this.textHeight = 16; this.mouseEnabled = true; this.selectable = true; this.embedFonts = false; this.setTextFormat = function () {}; Object.defineProperty(this, "width", { get() { return Math.max(24, String(this.text || "").length * 8); }, set() {} }); }
function TextFormat(font, size, color) { this.font = font; this.size = size; this.color = color; }
const TextFieldAutoSize = { CENTER: "center" };
function Point(x, y) { this.x = x || 0; this.y = y || 0; }

{
	const host = R.baseHost({
		hzsHostRevN: 4,
		hzsHostDistN: -1,
		hzsHostDistRevN: 0,
		hzsHostFdSig: "",
		hzsHostFD: null,
		hzsHostCache: "old",
		hzsHostRangeSig: "",
		hzsHostRangeRevN: 0,
		hzsHostRangeCache: null,
		hzsHostRangeCacheRev: -1,
		hzsHostBump() { this.hzsHostRevN++; this.hzsHostCache = null; },
		CurrentPickRefType: 1,
		PICK_TYPE_NPC: 4,
		aimN: 0,
		hzsHostAimApply() { this.aimN++; },
	});
	for (const n of ["hzsHostOnFD", "hzsHostFdSigOf", "hzsHostDistSample", "hzsHostRangeSample", "hzsHostMkKey", "hzsHostRev", "hzsHostDistRev", "hzsHostDist", "hzsHostRangeRev", "hzsHostRanges"]) R.bind(host, HOST, n);

	const first = {
		iScanDistance: 12,
		aScannableMarkers: [{ uiHandle: 7, uRangeM: 42, bIsDiscovered: false, uCategory: 1, uType: 2, uLocationMarkerState: 0, fScreenXPct: 0.40, fScreenYPct: 0.50 }],
	};
	host.hzsHostOnFD({ data: first });
	const contentRev = host.hzsHostRev();
	expect(contentRev > 0 && host.hzsHostDist() === 12, "the first freq payload bumps content and stores RANGE distance");

	const turned = {
		iScanDistance: 18,
		aScannableMarkers: [{ uiHandle: 7, uRangeM: 42, bIsDiscovered: false, uCategory: 1, uType: 2, uLocationMarkerState: 0, fScreenXPct: 0.62, fScreenYPct: 0.31 }],
	};
	host.hzsHostOnFD({ data: turned });
	expect(host.hzsHostRev() === contentRev, "a camera turn does not bump the content revision");
	expect(host.hzsHostDist() === 18, "a walk updates RANGE distance without a content bump");
	const rangeRev0 = host.hzsHostRangeRev();
	const liveWalk = {
		iScanDistance: 18,
		aScannableMarkers: [{ uiHandle: 7, uRangeM: 43, bIsDiscovered: false, uCategory: 1, uType: 2, uLocationMarkerState: 0, fScreenXPct: 0.62, fScreenYPct: 0.31 }],
	};
	host.hzsHostOnFD({ data: liveWalk });
	expect(host.hzsHostRev() === contentRev, "a one-meter marker range change does not bump the content revision");
	expect(host.hzsHostRangeRev() === rangeRev0 + 1 && host.hzsHostRanges().indexOf("7:43") >= 0, "a one-meter marker range change bumps only the compact range snapshot");
	host.hzsHostFD = {
		iScanDistance: 21,
		aScannableMarkers: [
			{ uiHandle: 0, uRangeM: 11, bIsDiscovered: true, uCategory: 1, uType: 2, uLocationMarkerState: 0, fScreenXPct: 0.4, fScreenYPct: 0.5 },
			{ uiHandle: 7, uRangeM: 22, bIsDiscovered: true, uCategory: 1, uType: 2, uLocationMarkerState: 0, fScreenXPct: 0.5, fScreenYPct: 0.5 },
			{ uiHandle: 7, uRangeM: 33, bIsDiscovered: true, uCategory: 1, uType: 2, uLocationMarkerState: 0, fScreenXPct: 0.6, fScreenYPct: 0.5 },
		],
	};
	host.hzsHostRangeSample();
	const keyed = host.hzsHostRanges();
	expect(keyed.indexOf("fb_0:11") >= 0 && keyed.indexOf("7:22") >= 0 && keyed.indexOf("7#1:33") >= 0, "missing and duplicate uiHandle values get distinct range keys");
	host.hzsHostFD = liveWalk;
	host.hzsHostRangeSample();

	const live = host.hzsHostFD;
	live.aScannableMarkers[0].uRangeM = 42;
	live.iScanDistance = 21;
	live.aScannableMarkers[0].fScreenXPct = 0.71;
	live.aScannableMarkers[0].fScreenYPct = 0.22;
	const contentBeforeLive = host.hzsHostRev();
	host.hzsHostDistSample();
	expect(host.hzsHostRev() === contentBeforeLive, "a live percent change without a new freq event does not bump the content revision");
	expect(host.hzsHostDist() === 21, "a live distance change updates RANGE without a content bump");
	host.CurrentPickRefType = 4;
	live.iScanDistance = 22;
	host.hzsHostDistSample();
	expect(host.aimN === 1 && host.hzsHostDist() === 22, "an NPC distance change re-evaluates body aim");

	const hud = R.baseHost({
		hzsScanOn: true,
		hzsDirty: false,
		hzsFD: { iScanDistance: 12, aScannableMarkers: [{ uiHandle: 7, uRangeM: 42, bIsDiscovered: true, fScreenXPct: 0.40, fScreenYPct: 0.50, n: "Outpost" }] },
		hzsGot: { fd: 1 },
		hzsFDDist: 12,
		hzsPickType() { return 1; },
		hzsPickNpc() { return 4; },
		hzsAimApply() {},
	});
	bindKeepNew(hud, DRAW, "hzHudScanDist");
	bindKeepNew(hud, DRAW, "hzHudScanRanges");
	bindKeepNew(hud, DRAW, "hzsHudMkKey");
	expect(hud.hzHudScanDist(21) === true, "the open layer accepts the RANGE distance");
	hud.hzsFD.aScannableMarkers = [
		{ uiHandle: 0, uRangeM: 1 },
		{ uiHandle: 7, uRangeM: 2 },
		{ uiHandle: 7, uRangeM: 3 },
	];
	expect(hud.hzHudScanRanges("fb_0:11;7:22;7#1:33;") === true && hud.hzsFD.aScannableMarkers[0].uRangeM === 11 && hud.hzsFD.aScannableMarkers[1].uRangeM === 22 && hud.hzsFD.aScannableMarkers[2].uRangeM === 33, "HUD range apply uses the same missing and duplicate handle keys");
	expect(hud.hzsDirty === false, "distance apply leaves hzsDirty false");
	expect(Number(hud.hzsFD.iScanDistance) === 21, "distance apply updates RANGE");

	for (const n of ["hzsHostDrawMarks", "hzsHostMkKey", "hzsHostMkDrop", "hzsHostMkNew", "hzsHostMkSlot", "hzsHostMkPaint", "hzsHostMkText", "hzsHostMkKind", "hzsHostDistText", "hzsHostFaceOf", "hzsHostFontOk", "hzsHostFontListed", "hzsHostFontDiag", "hzsHideVanilla", "hzsHostSetStyle", "hzsHostDiag"]) bindKeepNew(host, HOST, n);
	host.hzsHostFontOkMap = {};
	host.flash = { text: { Font: { enumerateFonts: function () { return [{ fontName: "$MAIN_Font" }]; } } } };
	host.hzsHostGameFont = function () { return "$MAIN_Font"; };
	host.Math = Math;
	host.MapMarkerUtils = { LMS_UNKNOWN: 0, MARKER_VEHICLE: 9, MARKER_TYPE_SHIP: 8 };
	host.hzsHostAcc = 0x3FD0E0;
	host.hzsHostFace = null;
	host.hzsHostUnitM = "m";
	host.hzsHostUnitKm = "km";
	host.hzsHostUnits = 0;
	host.hzsHostMkD = [];
	host.hzsHostMkShown = 0;
	host.Sprite = Sprite;
	host.Point = Point;
	host.TextField = TextField;
	host.TextFormat = TextFormat;
	host.TextFieldAutoSize = TextFieldAutoSize;
	host.stage = { stageWidth: 1920, stageHeight: 1080 };
	host.ScanMapMarkerHolder_mc = { localToGlobal(p) { return { x: p.x + 960, y: p.y + 540 }; } };
	host.addChild = function (c) {
		c.parent = host;
		if (!c.name) c.name = "instance" + (this._n = (this._n || 0) + 1);
		this._kids = this._kids || [];
		this._kids.push(c);
		return c;
	};
	host.numChildren = 0;
	host.getChildAt = function (i) { return this._kids[i]; };
	host.HZS_HIDE = [];
	host.hzsHostMkI = null;
	host.hzsHostMkT = null;
	host.hzsHostMkMap = {};
	host.hzsHostMarksOn = true;
	host.isMenuClosing = false;
	host.hzsHostMoveN = 0;
	host.hzsHostRebuildN = 0;
	host.hzsHostXMin = -1;
	host.hzsHostXMax = -1;
	host.hzsHostPt = null;
	host.hzsHostFD = live;
	host.hzsHostDrawMarks();
	expect(host.hzsHostMkI.name === "hzsHostMarksI" && host.hzsHostMkT.name === "hzsHostMarksT", "marker layers get names that the unnamed-clip hide leaves alone");
	host.hzsHostMkI.alpha = 1;
	host.hzsHideVanilla();
	expect(host.hzsHostMkI.alpha === 1 && host.hzsHostMkT.alpha === 1, "the unnamed-clip hide does not set marker-layer alpha to 0");
	const hostSlot = host.hzsHostMkI.getChildAt(0);
	const hostX0 = hostSlot.x;
	const rebuilds0 = host.hzsHostRebuildN;
	const moves0 = host.hzsHostMoveN;
	const clears0 = hostSlot.graphics.clears;
	host.hzsHostDrawMarks();
	expect(hostSlot.x === hostX0 && host.hzsHostMoveN === moves0 && host.hzsHostRebuildN === rebuilds0 && hostSlot.graphics.clears === clears0, "a still camera writes no marker sprite fields and redraws nothing");
	live.aScannableMarkers[0].fScreenXPct = 0.33;
	live.aScannableMarkers[0].fScreenYPct = 0.44;
	host.hzsHostDrawMarks();
	expect(hostSlot.x === Math.round((0.33 - 0.5) * 1920 + 960) && hostSlot.y === Math.round((0.44 - 0.5) * 1080 + 540), "the scanner movie moves the POI marker from the live freq payload");
	expect(hostSlot.x !== hostX0, "the scanner-movie marker coordinates changed after the camera turn");
	expect(host.hzsHostMkI.getChildAt(0) === hostSlot, "a move-only frame reuses the existing marker sprite");
	expect(host.hzsHostRebuildN === rebuilds0 && hostSlot.graphics.clears === clears0, "a move-only frame does not rebuild marker graphics or text");
	expect(host.hzsHostMoveN === moves0 + 1, "a camera turn counts one marker move");
	const tf = host.hzsHostMkT.getChildAt(0).getChildAt(0);
	expect(tf.embedFonts === true && tf.defaultTextFormat.font === "$MAIN_Font", "marker distance text embeds the scanner face");
	expect(String(tf.text) === "42 m", "marker distance text uses the 0.43.4 meter form");
	expect(hostSlot.graphics.ops.some((op) => op[0] === "lt"), "a normal POI marker draws the 0.43.4 hex");
	live.aScannableMarkers[0].uRangeM = 43;
	host.hzsHostDrawMarks();
	expect(String(tf.text) === "43 m" && host.hzsHostMkT.getChildAt(0).getChildAt(0) === tf, "a whole-meter change updates the existing distance field");
	expect(host.hzsHostRebuildN === rebuilds0 && hostSlot.graphics.clears === clears0, "a whole-meter change does not rebuild marker graphics");
	live.aScannableMarkers = [
		{ uiHandle: 7, uRangeM: 43, bIsDiscovered: false, uCategory: 1, uType: 2, uLocationMarkerState: 0, fScreenXPct: 0.33, fScreenYPct: 0.44 },
		{ uiHandle: 8, uRangeM: 20, bIsDiscovered: true, uCategory: 1, uType: 2, uLocationMarkerState: 0, fScreenXPct: 0.55, fScreenYPct: 0.55 },
	];
	host.hzsHostDrawMarks();
	const second = host.hzsHostMkMap["8"].si;
	const rebuildsEdge = host.hzsHostRebuildN;
	const clearsSecond = second.graphics.clears;
	live.aScannableMarkers[0].fScreenXPct = 0.001;
	live.aScannableMarkers[0].fScreenYPct = 0.001;
	host.hzsHostDrawMarks();
	expect(host.hzsHostMkMap["8"].si === second && second.graphics.clears === clearsSecond && host.hzsHostRebuildN === rebuildsEdge, "an edge skip does not reshuffle or rebuild the later marker");
	const keptSlot = host.hzsHostMkMap["8"].si;
	const kidsBeforeStyle = host.hzsHostMkI.numChildren;
	host.hzsHostSetStyle("4182240\t$Horizon_Font\tm\tkm\t0");
	expect(host.hzsHostMkMap["8"].si === keptSlot && host.hzsHostMkMap["8"].key == null && host.hzsHostMkI.numChildren === kidsBeforeStyle, "a style change reuses marker sprites and does not orphan them");
	host.hzsHostDrawMarks();
	expect(host.hzsHostMkMap["8"].si === keptSlot && host.hzsHostMkI.getChildAt(host.hzsHostMkI.numChildren - 1) === keptSlot, "the next draw repaints the reused marker sprite");
	host.hzsHostFontOkMap = { "$Horizon_Font": 0, "$MAIN_Font": 1 };
	expect(host.hzsHostFaceOf() === "$MAIN_Font", "a HUD face that MonocleMenu cannot embed falls back to the vanilla scanner font");
	expect(host.hzsHostFontDiag().indexOf("$MAIN_Font,1,1,$Horizon_Font,0") === 0, "the font diagnostic records the chosen face, enumerateFonts hit, and embedFonts");
	host.isMenuClosing = true;
	host.hzsHostDrawMarks();
	expect(host.hzsHostMkI.visible === false && host.hzsHostDiag().split(",")[5] === "1", "the close snapshot still reports that markers were shown during the scan");

	const rng = "RANGE " + String(hud.hzsFD.iScanDistance).toUpperCase();
	expect(rng.indexOf("21") >= 0, "RANGE reads the distance");

	bindKeepNew(host, HOST, "hzsHostPlaceCard");
	host.hzsHostMargin = 40;
	host.Math = Math;
	const info = { x: 0, y: 0, scaleX: 1, scaleY: 1 };
	host.hzsHostPlaceCard(info, 340, 100, "-1", "-1", 1, false);
	expect(info.x === 40 && info.y === Math.round(1080 - 40 - 100 - 220), "default ScanInfo sits above the bottom-left Planet and Bioscan cards");
	host.hzsHostPlaceCard(info, 340, 100, "L20", "-1", 1, false);
	expect(info.x === 60 && info.y === Math.round(1080 - 40 - 100 - 220), "a custom ScanInfo X keeps the stacked default Y");
	host.hzsHostPlaceCard(info, 340, 100, "-1", "B10", 1, false);
	expect(info.x === 40 && info.y === Math.round(1080 - 40 - 10 - 100), "a custom ScanInfo Y keeps the stacked default X");
	const social = { x: 0, y: 0, scaleX: 1, scaleY: 1 };
	host.hzsHostPlaceCard(social, 320, 80, "-1", "-1", 1, true);
	expect(social.x === Math.round(1920 - 40 - 320) && social.y === Math.round(1080 - 40 - 80), "default Social stays at the bottom-right corner");
	host.hzsHostPlaceCard(social, 400, 52, "C-229", "B230", 0.7, true);
	expect(social.x === Math.round(1920 * 0.5 - 400 * 0.7 * 0.5 - 229) && social.y === Math.round(1080 - 40 - 230 - 52 * 0.7), "saved ScanSocial C-229 / B230 keeps the arranged person-strip spot");

	for (const n of ["hzsHostBox", "hzsHostLabel", "hzsHostRight", "hzsHostClearSpr", "hzsHostPaintSocial", "hzsHostTr", "hzsHostFaceOf", "hzsHostBtn", "hzsHostNum", "hzsHostDur"]) bindKeepNew(host, HOST, n);
	host.hzsHostFaceOf = function () { return "$MAIN_Font"; };
	host.hzsHostTr = function (s) { return s; };
	host.hzsHostBtn = function () { return { vis: false, en: false, lab: "", key: "", font: null }; };
	host.hzsHostLabPerson = "PERSON";
	host.hzsHostLabNoBounty = "NO BOUNTY";
	host.hzsHostLabNoSkill = "NO SOCIAL SKILL TO USE";
	host.hzsHostLabSkills = "SOCIAL SKILLS";
	host.hzsHostLabBounty = "BOUNTY";
	host.hzsHostLabBountyOn = "BOUNTY ACCEPTED";
	host.hzsHostUnitCr = "CR";
	host.hzsHostSocX = "-1";
	host.hzsHostSocY = "-1";
	host.hzsHostSocK = 1;
	host.hzsAim = true;
	host.bDoingSocialScan = false;
	host.bPickHasBounty = false;
	host.bPickBountyAccepted = false;
	host.CurrentPickRefType = 4;
	host.PICK_TYPE_NPC = 4;
	host.hzsHostPA = { sName: "Ship Services Technician", uPickRefType: 4, bIsAlive: true, uBountyAmount: 0 };
	host.hzsHostMD = { aSocialSpells: [] };
	host.hzsHoverSoc = new Sprite();
	host.hzsHostPaintSocial();
	const socTexts = host.hzsHoverSoc.kids.map((k) => k.text);
	expect(socTexts.indexOf("Ship Services Technician") >= 0 && socTexts.indexOf("PERSON") >= 0 && socTexts.some((t) => String(t).indexOf("NO BOUNTY") >= 0), "a scanned person with no bounty shows PERSON and NO BOUNTY");
	expect(host.hzsHoverSoc.graphics.ops.some((op) => op[0] === "rr") && !host.hzsHoverSoc.graphics.ops.some((op) => op[0] === "lt"), "the person strip uses a rounded fill, not a chamfered line");
	host.bPickHasBounty = true;
	host.hzsHostPA.uBountyAmount = 650;
	host.hzsHostPaintSocial();
	const bountyTexts = host.hzsHoverSoc.kids.map((k) => k.text);
	expect(bountyTexts.indexOf("BOUNTY") >= 0 && bountyTexts.some((t) => String(t).indexOf("650") >= 0), "a bounty target shows BOUNTY and the credit amount");
}

R.finish("scanner_motion");
