// Slots 13-24 stay reachable, and they stay inside the list column.
// Runs the production draw and scroll functions (the same extract the header
// layout test uses), not a second copy of the geometry.
// Heights 560-726 at 1px, widths 1000-1260, 4/6/8 per row, with and without
// the lock note and the clash warning.
// Run: node tests/settings2_qmreach_test.js
// Author: Moragar. Last modified: 2026-11-28.
"use strict";
const fs = require("fs");
const path = require("path");
const root = path.resolve(__dirname, "..");
const rd = (p) => fs.readFileSync(path.join(root, p), "utf8").replace(/\r\n/g, "\n");

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; return; }
	failed++;
	console.error("FAIL " + msg);
}
function fnText(src, name) {
	const re = new RegExp("(?:private|public) function " + name + "\\(([^)]*)\\)[^{]*\\{");
	const m = re.exec(src);
	if (!m) throw new Error("missing function " + name);
	const brace = m.index + m[0].length - 1;
	let depth = 0;
	for (let p = brace; p < src.length; p++) {
		if (src[p] === "{") depth++;
		else if (src[p] === "}") { depth--; if (depth === 0) return { params: m[1], body: src.slice(brace + 1, p) }; }
	}
	throw new Error("unbalanced " + name);
}
function asToJs(body) {
	let s = body;
	s = s.replace(/for each\(var (\w+):[\w.*]+ in /g, "for (const $1 of ");
	s = s.replace(/catch\((\w+):\w+\)/g, "catch($1)");
	s = s.replace(/var (\w+):[\w.*]+/g, "let $1");
	s = s.replace(/(^|[^.\w])((?:HZ51|HZ_SET)_[A-Z0-9_]+)\b/g, "$1this.$2");
	s = s.replace(/ as [A-Za-z0-9_.]+/g, "");
	return s;
}
const PREAMBLE = [
	"function uint(n) { return Number(n) >>> 0; }",
	"function int(n) { return Math.trunc(Number(n)); }",
	"function Graphics() {",
	"  this.beginFill = function() {};",
	"  this.endFill = function() {};",
	"  this.clear = function() {};",
	"  this.drawRect = function(x, y, w, h) { if (global.__hzRects) global.__hzRects.push({ k: 'r', x: x, y: y, w: w, h: h }); };",
	"  this.drawRoundRect = function(x, y, w, h) { if (global.__hzRects) global.__hzRects.push({ k: 'q', x: x, y: y, w: w, h: h }); };",
	"  this.drawCircle = function() {};",
	"  this.moveTo = function() {};",
	"  this.lineTo = function() {};",
	"}",
	"function Point(x, y) { this.x = x; this.y = y; }",
	"function Sprite() {",
	"  this.graphics = new Graphics();",
	"  this.numChildren = 0;",
	"  this.mouseEnabled = true;",
	"  this.mouseChildren = false;",
	"  this.alpha = 1;",
	"  this.mask = null;",
	"  this.addChild = function(c) { this.numChildren++; return c; };",
	"  this.removeChild = function() {};",
	"  this.removeChildAt = function() {};",
	"}"
].join("\n");
function compile(src, name) {
	const f = fnText(src, name);
	const params = [];
	const defaults = [];
	for (const raw of f.params.split(",")) {
		const p = raw.trim();
		if (!p) continue;
		const nm = p.split(":")[0].split("=")[0].trim();
		params.push(nm);
		const eq = p.indexOf("=");
		if (eq >= 0) defaults.push("if (" + nm + " === undefined) " + nm + " = " + p.slice(eq + 1).trim() + ";");
	}
	return new Function(...params, PREAMBLE + "\n" + defaults.join("\n") + "\n" + asToJs(f.body));
}

const as = rd("actionscript/horizon_block.as");
const draw = rd("actionscript/hz51_draw.as");
const ins = rd("actionscript/hz51_insert.as");
const ver = rd("src/hz_version.h");
const plan = rd("docs/localization/LOCALIZATION_PLAN.md");

const shared = ["hz51QmWell", "hz51QmCols", "hz51QmBody", "hz51QmTileH", "hz51QmOver", "hz51DrawList", "hz51DrawQmGrid", "hz51ListBox"];
for (const name of shared) {
	expect(fnText(draw, name).body === fnText(as, name).body, name + " matches in the draw fragment and the live copy");
}
expect(fnText(ins, "hz51QmDetail").body === fnText(as, "hz51QmDetail").body, "the name-detail measure matches in the insert fragment and the live copy");
expect(/this\.hz51QmWell\(\)/.test(fnText(as, "hzSetFollow").body) && /this\.hz51QmWell\(\)/.test(fnText(as, "hzSetScrollBy").body),
	"the scroll ceiling and the scrollbar span call the same well the draw uses");
expect(!/HZ_SET_H - HZ51_FOOT - HZ_SET_TOP - 64/.test(fnText(as, "hzSetFollow").body + fnText(as, "hzSetScrollBy").body),
	"scroll no longer uses the H-200 ceiling");
expect(/i == list\.length - 1 && rh > avail/.test(fnText(as, "hzSetFollow").body),
	"max scroll can put the last row, the grid, first when it is taller than the well");

const host = {};
const constRe = /const ((?:HZ51|HZ_SET)_[A-Z0-9_]+):(Number|uint|int) = ([^;]+);/g;
let cm;
while ((cm = constRe.exec(as))) {
	const raw = cm[3].trim();
	if (/^-?\d/.test(raw) || raw.indexOf("0x") === 0) host[cm[1]] = Number(raw);
}
const live = ["hz51QmWell", "hz51QmCols", "hz51QmPer", "hz51QmCount", "hz51QmKgDis", "hz51QmBody", "hz51QmTileH", "hz51QmOver", "hz51QmStep", "hz51QmScrollExtra", "hz51QmGridH", "hz51ListBox", "hz51ItemH", "hz51GroupH", "hz51DrawQmGrid", "hz51DrawList", "hzSetRowH", "hzSetFollow", "hzSetWheel", "hzSetScrollBy", "hz51Quick", "hz51ModRow", "hz51QmNameBox"];
for (const name of live) host[name] = compile(as, name);

function field() {
	return { text: "", textHeight: 8, width: 40, height: 12, x: 0, y: 0, wordWrap: false, multiline: false };
}
host.hz51T = function() { return field(); };
host.hzWT = function() { return field(); };
host.hzTW = function() { return 40; };
host.hz51StrW = function() { return 36; };
host.hz51HelpW = function() { return 300; };
host.hz51HelpFit = function(s) { return { t: String(s || ""), lines: 1 }; };
host.hz51HelpFitRow = function(r) { return { t: r && r.note ? String(r.note) : "", lines: 1 }; };
host.hz51HelpRowH = function() { return host.HZ51_ROW || 48; };
host.hzLt = function(s) { return String(s); };
host.hz51Hair = function() {};
host.hz51Stroke = function() {};
host.hz51FillGroup = function() {};
host.hz34Ring = function() {};
host.hz30Lock = function() {};
host.hz51InfoIcon = function() {};
host.hz51DrawCtrl = function() {};
host.hz37DrawWarn = function() {};
host.hz51ModBanner = function() { return 40; };
host.hz35InfoOf = function() { return null; };
host.hzSetRowVal = function() { return 0; };
host.hz51QmName = function(s) { return { a: String(s || ""), b: "", cut: false }; };
host.hzQmNameKind = function() { return ""; };
host.hz51Crumb = function() { return ""; };
host.hz51Pages = function() { return [{ l: "QUICK MENU" }]; };
host.hz51PageClamp = function() { return 0; };
host.hz51Unavail = function(rows) { return rows; };
host.hzSetRows = function() { return host._rows; };
host.hz30Mod = { quickmenu: 1 };
host.hzQmConflict = false;
host.hzSetTab = 0;
host.hzSetFocus = 0;
host.hzSetHover = "";
host.hzSetGlowK = "";
host.hzSetGlowT = 0;
host.hzQmCap = "";
host.hzQmCapCand = "";
host.hzQmCapKind = "";
host.hzQmItem = {};
host.hzSetPend = { QuickMenuSlotCount: 24, QuickMenuSlotsPerRow: 6 };

const T = { txt: 0xffffff, mut: 0xaaaaaa, lab: 0xcccccc, tile: 0x222222, tia: 0.2, fill: 0x111111, line: 0x666666, acc: 0x3ddcff };
const rects = [];
global.__hzRects = rects;
function makeSprite() {
	const g = {
		beginFill() {}, endFill() {}, clear() {}, drawCircle() {}, moveTo() {}, lineTo() {},
		drawRect(x, y, w, h) { rects.push({ k: "r", x: x, y: y, w: w, h: h }); },
		drawRoundRect(x, y, w, h) { rects.push({ k: "q", x: x, y: y, w: w, h: h }); }
	};
	return { graphics: g, numChildren: 0, mouseEnabled: true, mouseChildren: false, alpha: 1, mask: null, addChild(c) { this.numChildren++; return c; }, removeChild() {}, removeChildAt() {} };
}
const b = makeSprite();

function reach(H, W, per, lock, warn) {
	host.HZ_SET_H = H;
	host.HZ_SET_W = W;
	host.hzSetPend.QuickMenuSlotsPerRow = per;
	host.hzSetPend.QuickMenuSlotCount = 24;
	host.hzQmCapWarn = warn ? "clash" : null;
	host.hzQmConflict = false;
	const rows = host.hz51Quick();
	for (let i = 0; i < rows.length; i++) {
		if (rows[i].t === "kg") rows[i].dis = lock === true;
	}
	host._rows = rows;
	host.hzSetScroll = 0;
	host.hzQmOff = 0;
	host.hzSetRow = 0;
	host.hzSetMaxScroll = 0;
	const seen = {};
	let outside = null;
	const box = host.hz51ListBox();
	const tileH = {};
	tileH[host.HZ51_QM_TH1] = true;
	tileH[host.HZ51_QM_TH2] = true;
	let guard = 0;
	while (guard < 80) {
		host.hzSetFollow(rows);
		host.hzSetHits = [];
		rects.length = 0;
		host.hz51DrawList(b, b.graphics, T, 0x3ddcff, rows);
		let clip = null;
		for (let i = 0; i < rects.length; i++) {
			const r = rects[i];
			if (r.k === "r" && r.h > 80 && r.w > 80) clip = r;
		}
		const top = clip ? clip.y : box.y;
		const bot = clip ? clip.y + clip.h : box.y + host.hz51QmWell();
		let slot = 13;
		for (let i = 0; i < rects.length; i++) {
			const r = rects[i];
			if (r.k !== "q" || !tileH[r.h] || r.w < 40) continue;
			const overlap = Math.min(r.y + r.h, bot) - Math.max(r.y, top);
			if (overlap >= 8) seen[slot] = true;
			if (r.x < box.x - 0.01 || r.x + r.w > box.r + 0.01) {
				outside = slot + " x=" + r.x + " w=" + r.w + " right=" + box.r;
			}
			slot++;
		}
		const s0 = host.hzSetScroll;
		const o0 = host.hzQmOff;
		if (host.hzSetScroll < host.hzSetMaxScroll) host.hzSetScrollBy(1);
		else host.hzSetWheel(1);
		if (host.hzSetScroll === s0 && host.hzQmOff === o0) break;
		guard++;
	}
	const missed = [];
	for (let n = 13; n <= 24; n++) if (!seen[n]) missed.push(n);
	return { missed: missed, outside: outside, guard: guard };
}

let reachMiss = 0;
let wideMiss = 0;
let first = "";
const t0 = Date.now();
for (let H = 560; H <= 726; H++) {
	for (let W = 1000; W <= 1260; W++) {
		for (const per of [4, 6, 8]) {
			for (const lock of [false, true]) {
				for (const warn of [false, true]) {
					let got;
					try { got = reach(H, W, per, lock, warn); }
					catch (err) {
						reachMiss++;
						if (!first) first = "throw H=" + H + " W=" + W + " per=" + per + " lock=" + lock + " warn=" + warn + " " + err.message;
						continue;
					}
					if (got.missed.length) {
						reachMiss++;
						if (!first) first = "slots " + got.missed.join(",") + " H=" + H + " W=" + W + " per=" + per + " lock=" + lock + " warn=" + warn;
					}
					if (got.outside) {
						wideMiss++;
						if (!first) first = "outside " + got.outside + " H=" + H + " W=" + W + " per=" + per;
					}
				}
			}
		}
	}
}
if (first) console.error("FAIL " + first);
expect(reachMiss === 0, "slots 13-24 are drawn at a reachable scroll for every height 560-726, width 1000-1260, and 4/6/8 per row, with and without the lock note and the clash warning (" + reachMiss + " misses)");
expect(wideMiss === 0, "those tiles stay inside the list column, including 8 per row at 1000px (" + wideMiss + " overflows)");
console.log("sweep " + ((Date.now() - t0) / 1000).toFixed(1) + "s");

function fieldBox(y, fs) {
	const sz = Math.max(9, Math.round(fs * 1.15));
	const top = Math.round(y - (3 + (sz - fs) / 2));
	return { top: top, bot: top + sz + 10 };
}
const TH2 = host.HZ51_QM_TH2;
const TH1 = host.HZ51_QM_TH1;
const name2 = fieldBox(38, 9);
const clash2 = fieldBox(64, 8);
const chip2 = TH2 - 22 - 8;
expect(name2.bot <= clash2.top && clash2.bot <= chip2, "on a two-line tile, CLASH sits below the second name line and above the key chip");
const name1 = fieldBox(26, 9);
const clash1 = fieldBox(6, 8);
const chip1 = TH1 - 22 - 8;
expect(clash1.bot <= name1.top && name1.bot <= chip1, "on a one-line tile, CLASH stays on the slot row and the name stays above the chip");
const nameBox = host.hz51QmNameBox(120, true);
const nameOne = host.hz51QmNameBox(120, false);
expect(host.HZ51_QM_NMG === 8 && nameBox.x === 30 && nameBox.w1 === 82 && nameBox.w2 === 104, "the name starts 8px after the 14px item box");
expect(nameBox.x + nameBox.w1 === 112 && 8 + nameBox.w2 === 112 && nameOne.w1 === nameBox.w1 && nameOne.w2 === 0, "both lines stop 8px before the tile edge, and a short tile has no second line");
const grid = fnText(as, "hz51DrawQmGrid").body;
expect(/yy \+ 64/.test(grid) && !/yy \+ 52/.test(grid), "the grid no longer draws CLASH on the second name line");
expect(/tw < 72/.test(grid) && /hz51QmCols\(innerW\)/.test(grid), "tiles keep the 72px floor and use the fitted column count");

host.hzTgFitLine = compile(as, "hzTgFitLine");
host.hzTgLineEnd = compile(as, "hzTgLineEnd");
function fitLine(ax, ay, cw, ch, left, top, right, bot) {
	return host.hzTgFitLine(ax, ay, cw, ch, left, top, right, bot);
}
const mid = fitLine(400, 300, 280, 160, 8, 8, 1912, 1072);
expect(mid.x === 400 && mid.y === 300 - 80 && mid.y + 80 === 300, "a line-end card that fits meets the anchor at the middle of its left edge");
const right = fitLine(1800, 300, 280, 160, 8, 8, 1912, 1072);
expect(right.x === 1800 - 280 && right.y === 300 - 80 && right.x + 280 === 1800 && right.y + 80 === 300, "a card past the right edge flips left and the anchor meets the middle of the right edge");
const low = fitLine(400, 1000, 280, 160, 8, 8, 1912, 1072);
expect(low.x === 400 && low.y + 160 === 1072 && low.y > 1000 - 160, "a card past the bottom stays on the left edge and is clamped instead of sitting on its bottom corner");
const corner = fitLine(1800, 1000, 280, 160, 8, 8, 1912, 1072);
expect(corner.x + 280 === 1800 && corner.y + 160 === 1072, "a card past the right and the bottom flips left and clamps vertically, and the anchor stays on the right edge");
const huge = fitLine(400, 300, 4000, 3000, 8, 8, 1912, 1072);
expect(huge.x === 8 && huge.y === 8, "a card larger than the safe rect is clamped, and only then");
const high = fitLine(400, 20, 280, 160, 8, 8, 1912, 1072);
expect(high.x === 400 && high.y === 8, "a card past the top stays on the left edge and clamps to the safe top");
const anchor = { x: 420, y: 180, visible: false, alpha: 0 };
const rw = {
	x: 100,
	y: 200,
	Reticle_mc: { x: 50, y: 60 },
	localToGlobal: function(p) { return { x: this.x + p.x, y: this.y + p.y }; }
};
host.globalToLocal = function(p) { return { x: p.x, y: p.y }; };
const hidden = host.hzTgLineEnd(rw, { ContainerLineAnchor_mc: anchor });
expect(hidden != null && hidden.x === 520 && hidden.y === 380, "Line End uses the anchor even when the circle and line are hidden");
expect(hidden.x !== rw.x + rw.Reticle_mc.x && hidden.y !== rw.y + rw.Reticle_mc.y, "Line End is not the object ring position");
expect(host.hzTgLineEnd(null, { ContainerLineAnchor_mc: anchor }) == null, "a missing rollover widget does not invent a line end");
const endBody = fnText(as, "hzTgLineEnd").body;
expect(/ContainerLineAnchor_mc/.test(endBody) && !/Reticle_mc/.test(endBody) && !/hzTgSX/.test(endBody) && !/\.x\s*=/.test(endBody),
	"the line-end read uses the anchor clip and does not move it or read the ring");
const tick = fnText(as, "hzT19Tick").body;
expect(/if\(this\.hzTgAnchor == 2\)/.test(tick) && /hzTgAim\(/.test(tick) && /hzTgFitLine\(sx, sy/.test(tick) && !/hzTgLineOn/.test(as),
	"only Line End reads the vanilla line end; Crosshair and Follow Target do not");
expect(!/ContainerLineAnchor_mc\.(x|y)\s*=/.test(tick) && !/SetAnchor/.test(tick) && !/SetAnchor/.test(fnText(as, "hzT19ShowReticle").body),
	"the hover tick does not move the vanilla line, and the line is not retargeted");
const showRet = fnText(as, "hzT19ShowReticle").body;
expect(/keepLine/.test(showRet) && /!keepLine && ch != rt/.test(showRet) && /hzT19HideA\(ch\)/.test(showRet),
	"Crosshair and Follow Target hide the leader-line shapes and keep the circle, in the existing reticle walk");
// 0.44.1: the hide is a mask (hz38HideVanilla -> hzVanRing); ring mode 2 (Line End only, hzTgRingShow) leaves the line Shapes unmasked
const ringShow = fnText(as, "hzTgRingShow").body, vanRing = fnText(as, "hzVanRing").body;
expect(/this\.hzVanRing\(rw,this\.hzTgRingShow\(kind\)\)/.test(fnText(as, "hz38HideVanilla").body) && /if\(this\.hzTgAnchor == 2\) \{ return 2; \}/.test(ringShow) && (ringShow.match(/return 2/g) || []).length === 1
	&& /if\(mode == 2\) \{ this\.hzVanMaskOff\(ch\); \} else \{ this\.hzVanMaskOn\(ch\); \}/.test(vanRing), "Line End is the only anchor that keeps the vanilla line");
host.hzTgAim = new Function("anchor", "cx", "cy", "ox", "oy", "lx", "ly", "hasLine", PREAMBLE + "\n" + asToJs(fnText(as, "hzTgAim").body));
host.hzTgRingShow = new Function("kind", PREAMBLE + "\n" + asToJs(fnText(as, "hzTgRingShow").body));
function aimOf(anchor, cx, cy, ox, oy, lx, ly, hasLine) {
	const r = host.hzTgAim(anchor, cx, cy, ox, oy, lx, ly, hasLine);
	return r.x + "," + r.y + "," + r.line;
}
const lineOn = [400, 120];
expect(aimOf(0, 960, 540, 200, 300, lineOn[0], lineOn[1], true) === "960,540,false", "Vanilla line, Crosshair stays on the reticle");
expect(aimOf(1, 960, 540, 200, 300, lineOn[0], lineOn[1], true) === "200,300,false", "Vanilla line, Follow Target stays on the object");
expect(aimOf(2, 960, 540, 200, 300, lineOn[0], lineOn[1], true) === "400,120,true", "Vanilla line, Line End uses the line end");
expect(aimOf(0, 960, 540, 200, 300, lineOn[0], lineOn[1], false) === "960,540,false", "Horizon line hidden, Crosshair stays on the reticle");
expect(aimOf(1, 960, 540, 200, 300, lineOn[0], lineOn[1], false) === "200,300,false", "Horizon line hidden, Follow Target stays on the object");
expect(aimOf(2, 960, 540, 200, 300, lineOn[0], lineOn[1], false) === "960,540,false", "Horizon line hidden, Line End falls back to the reticle when the anchor clip is missing");
expect(aimOf(1, 960, 540, NaN, NaN, lineOn[0], lineOn[1], true) === "960,540,false", "Follow Target with no object point uses the reticle, not the line end");
host.hzObjRing = 2; host.hzTgAnchor = 0;
expect(host.hzTgRingShow("prompt") === 1 && host.hzTgRingShow("list") === 1, "Vanilla ring, Crosshair keeps the circle and hides the line");
host.hzTgAnchor = 1;
expect(host.hzTgRingShow("prompt") === 1, "Vanilla ring, Follow Target keeps the circle and hides the line");
host.hzTgAnchor = 2;
expect(host.hzTgRingShow("prompt") === 2, "Vanilla ring, Line End keeps the circle and the line");
host.hzObjRing = 0; host.hzTgAnchor = 2;
expect(host.hzTgRingShow("prompt") === 0, "Horizon ring off hides the circle and the line, even for Line End");
host.hzObjRing = 1; host.hzTgAnchor = 0;
expect(host.hzTgRingShow("list") === 1, "Containers only, on a list, Crosshair hides the line");
host.hzTgAnchor = 2;
expect(host.hzTgRingShow("list") === 2 && host.hzTgRingShow("prompt") === 0, "Containers only keeps the line on a list for Line End, and hides the ring off a list");

expect(/TargetAnchor value 2 is Line End/.test(ver) && /ObjectRingColor 0 is vanilla/.test(ver) && !/no new INI keys/.test(ver),
	"the version header lists TargetAnchor=2 and ObjectRingColor and does not say there are no new INI keys");
expect(/schema stays 0\.43\.5\.0/.test(ver) && /#define HZ_FILE_VERSION_STR "0\.44\.4\.0"/.test(ver), "the schema stays 0.43.5.0 and the file version is 0.44.4.0");
expect(/same well/.test(plan) && /No HUD tick work/.test(plan) && /six across/.test(plan),
	"section 13 records the shared well, the in-row scroll, the 8-across fit, and that none of it is a HUD tick");
expect(/middle of its left side/.test(plan) && /ContainerLineAnchor/.test(plan) && /no new poll/.test(plan) && /Only Line End uses that point/.test(plan) && /leader line is hidden/.test(plan),
	"section 13 records the side attach, that only Line End uses it, and that the other anchors hide the line");
expect(/Accent Color swatch/.test(plan) && /only when the color or the shape changes/.test(plan),
	"section 13 records the ring swatches as the same change-only tint write");
expect(/pooled text field/.test(plan) && /numLines/.test(plan) && /Weapon drawn only/.test(plan) && /no weapon poll/.test(plan) && /ObjectRingCustomColor/.test(plan) && /#GG0000/.test(plan),
	"section 13 records the pooled scanner wrap, the reticle weapon-drawn rule, and that an empty ring hex clears while an invalid one keeps the last good color");

const accentLine = (as.match(/private static const HZ_ACCENTS:Array = (\[[^\]]+\]);/) || [])[1];
expect(!!accentLine, "the accent palette constant is present");
const HZ_ACCENTS = accentLine ? JSON.parse(accentLine.replace(/0x([0-9A-Fa-f]+)/g, (_, h) => String(parseInt(h, 16)))) : [];
const tintFn = fnText(as, "hzRingTint");
host.hzRingTint = new Function("idx", PREAMBLE + "\nconst HZ_ACCENTS = " + JSON.stringify(HZ_ACCENTS) + ";\n" + asToJs(tintFn.body));
let accentReads = 0;
host.hzAccentChoice = 4;
host.hzAccentHex = -1;
host.hzObjRingHex = -1;
host.HZ_ACCENT = 0x3FD0E0;
host.hzAccentOf = function(i) { accentReads++; return i === 4 ? 0x112233 : 0xABCDEF; };
expect(host.hzRingTint(0) === -1 && host.hzRingTint(-3) === -1, "ObjectRingColor 0 leaves the game color");
expect(host.hzRingTint(1) === 0x112233 && accentReads === 1, "ObjectRingColor 1 still follows the live HUD accent");
accentReads = 0;
expect(host.hzRingTint(2) === HZ_ACCENTS[0] && accentReads === 0, "the first swatch after Accent is the first Accent Color, and it does not follow the live accent");
expect(host.hzRingTint(2 + HZ_ACCENTS.length - 1) === HZ_ACCENTS[HZ_ACCENTS.length - 1], "the last named swatch is the last Accent Color");
// 2026-11-28: Custom used to read AccentHex because that was the only hex the
// ring had. The ring now saves ObjectRingCustomColor and must not follow
// AccentHex, or typing a ring color would recolor the HUD accent.
host.hzAccentHex = 0x111111;
expect(host.hzRingTint(HZ_ACCENTS.length + 2) === host.HZ_ACCENT, "an empty Custom color uses the built-in accent and does not read AccentHex");
host.hzObjRingHex = 0xABCDE;
expect(host.hzRingTint(HZ_ACCENTS.length + 2) === 0xABCDE && host.hzRingTint(2) === HZ_ACCENTS[0], "Custom is ObjectRingCustomColor, and a named swatch still ignores it");
host.hzObjRingHex = -1;
host.hzAccentHex = -1;
expect(host.hzRingTint(99) === host.HZ_ACCENT, "an index past Custom clamps to the ring custom slot");
const ringRow = '{"k":"ObjectRingColor","l":"OBJECT RING COLOR","t":"a","pal":this.hzRingPal(),"names":this.hzRingNames()';
expect(as.indexOf(ringRow) >= 0 && ins.indexOf(ringRow) >= 0, "Object Ring Color uses the accent swatch picker, in both copies");
const hexRow = '{"k":"ObjectRingCustomColor","l":"CUSTOM RING COLOR","t":"h","hex":"ObjectRingCustomColor"';
expect(as.indexOf(hexRow) >= 0 && ins.indexOf(hexRow) >= 0, "Custom reuses the Accent hex entry (t h), in both copies");
expect(/hzSetHexK == "ObjectRingCustomColor"/.test(as) && /hzSetHexK == "ObjectRingCustomColor"/.test(ins) && /ObjectRingCustomColor=/.test(rd("Interface/HorizonUI/HorizonUI.default.ini")),
	"a valid hex selects Custom and is saved as ObjectRingCustomColor");
expect(/function hzRingPaint/.test(as) && !/ENTER_FRAME|setInterval/.test(fnText(as, "hzRingPaint").body + fnText(as, "hzRingTint").body),
	"the custom color is still applied on the existing show path, not a timer");
expect(/\["VANILLA","ACCENT"\]\.concat\(this\.hzAccNames\(\)\)/.test(fnText(as, "hzRingNames").body) && /\.concat\(this\.hzAccPal\(\)\)/.test(fnText(as, "hzRingPal").body),
	"the picker names are Vanilla, Accent, then the existing accent names, and the chips are that same palette");
expect(/return HZ_ACCENTS\.length \+ 2/.test(fnText(as, "hzRingMax").body), "0 and 1 stay, and the new values stop at Custom");
expect(/case "objectringcolor":[^\n]*hzRingMax\(\)/.test(as) && /ObjectRingColor != undefined[\s\S]{0,220}hzRingMax\(\)/.test(as),
	"load and apply clamp with the swatch max, so an old 0 or 1 is unchanged");
const paint = fnText(as, "hzRingPaint").body;
expect(/hzRingTint\(this\.hzObjRingCol\)/.test(paint) && /hzRingTintKey/.test(paint) && !/ENTER_FRAME|setInterval/.test(paint),
	"the ring tint is still one write when the color or the shape changes");
// 2026-11-28 review: an empty ObjectRingCustomColor must clear a color that
// was already accepted. #GG0000 is non-empty and invalid, so it keeps it.
// INI load and hzSetLive (Apply, Restore, Undo) both call hzObjRingHexTake.
host.hzParseHex = compile(as, "hzParseHex");
host.hzObjRingHexTake = compile(as, "hzObjRingHexTake");
host.hzObjRingHex = -1;
host.hzObjRingHexTake("#FF8800");
expect(host.hzObjRingHex === 0xFF8800, "ObjectRingCustomColor accepts #FF8800");
host.hzObjRingHexTake("");
expect(host.hzObjRingHex === -1, "re-reading an empty ObjectRingCustomColor clears the accepted color");
host.hzObjRingHexTake("#FF8800");
host.hzObjRingHexTake("   ");
expect(host.hzObjRingHex === -1, "whitespace-only ObjectRingCustomColor also clears");
host.hzObjRingHexTake("#FF8800");
host.hzObjRingHexTake("#GG0000");
expect(host.hzObjRingHex === 0xFF8800, "#GG0000 keeps the last good ObjectRingCustomColor");
expect(/case "objectringcustomcolor": this\.hzObjRingHexTake\(v\);/.test(as),
	"an INI re-read of ObjectRingCustomColor uses the clear-on-empty helper");
expect(/ObjectRingCustomColor != undefined\) \{ this\.hzObjRingHexTake\(String\(p\.ObjectRingCustomColor\)\); \}/.test(as),
	"Apply, Restore, and Undo re-read ObjectRingCustomColor through the same helper");
const langs = ["en", "de", "fr", "it", "es", "es-mx", "ja", "pl", "pt-br", "zh-cn"];
const oldOnly = "Accent paints both";
	for (const code of langs) {
	const table = JSON.parse(rd("Data/SFSE/Plugins/HorizonUI/Localization/" + code + ".json"));
	const details = table.settings.details;
	expect(typeof details.ObjectRingColor === "string" && details.ObjectRingColor.length > 40 && details.ObjectRingColor.indexOf(oldOnly) < 0, code + " ObjectRingColor details name the swatches");
	expect(typeof details.ObjectRingCustomColor === "string" && details.ObjectRingCustomColor.length > 40, code + " ObjectRingCustomColor details describe the hex field");
	expect(typeof table.settings.line.ObjectRingCustomColor === "string" && table.settings.line.ObjectRingCustomColor.length > 8, code + " ObjectRingCustomColor has a short row line");
	// 2026-11-28: hzLt tries settings.ui, then hud.hud_label, then hud.option.
	// "CUSTOM ACCENT" already lives at hud.hud_label.custom_accent. The ring
	// label was added beside that key, so the same lookup resolves it.
	expect(typeof table.hud.hud_label.custom_ring_color === "string" && table.hud.hud_label.custom_ring_color.length > 2, code + " CUSTOM RING COLOR is localized next to CUSTOM ACCENT");
	expect(typeof details.TargetAnchor === "string" && details.TargetAnchor.length > 80 && details.TargetAnchor.indexOf("the same place every time") < 0, code + " TargetAnchor details no longer say every anchor shares one point");
	if (code !== "en") { expect(details.TargetAnchor.indexOf("Only Line end") < 0, code + " TargetAnchor details are translated"); }
}
expect(JSON.parse(rd("Data/SFSE/Plugins/HorizonUI/Localization/en.json")).settings.details.TargetAnchor.indexOf("Only Line end") >= 0,
	"English details say only Line end uses the vanilla line point");
expect(JSON.parse(rd("Data/SFSE/Plugins/HorizonUI/Localization/en.json")).settings.details.ObjectRingColor.indexOf("Accent Color") >= 0,
	"English details say the swatches are the Accent Color choices");
expect(JSON.parse(rd("Data/SFSE/Plugins/HorizonUI/Localization/de.json")).settings.details.ObjectRingColor.indexOf("Akzentfarbe") >= 0,
	"German details name the accent swatches in German");

const wheel = fnText(as, "hzSetWheel").body;
expect(/hzQmOff/.test(wheel) && /hz51QmOver/.test(wheel) && !/ENTER_FRAME/.test(wheel + grid), "inner scroll is a wheel step, not a per-frame poll");

if (failed) { console.error(failed + " failed, " + passed + " passed"); process.exit(1); }
console.log(passed + " passed");
