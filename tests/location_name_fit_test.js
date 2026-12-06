// Location card width. A normal ship or planet name stays whole. The card grows
// to fit that name plus the measured time column, and ellipsizes only past the cap.
// A short name stays at 392 (strip 490). The clock minute does not resize the card.
// Run: node tests/location_name_fit_test.js
// Author: Moragar. Last modified: 2026-12-01.
"use strict";
const fs = require("fs");
const path = require("path");
const root = path.resolve(__dirname, "..");
function rd(rel) { return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n"); }
const as = rd("actionscript/horizon_block.as");
const langs = ["en", "de", "fr", "es", "es-mx", "it", "ja", "pl", "pt-br", "zh-cn"];

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; return; }
	failed++;
	console.error("FAIL " + msg);
}
function fnText(src, name) {
	const re = new RegExp("(?:private|public) function " + name + "\\(([^)]*)\\)[^{]*\\{");
	const m = re.exec(src);
	if (!m) throw new Error("missing " + name);
	const brace = m.index + m[0].length - 1;
	let depth = 0;
	for (let p = brace; p < src.length; p++) {
		if (src[p] === "{") depth++;
		else if (src[p] === "}") { depth--; if (depth === 0) return src.slice(brace + 1, p); }
	}
	throw new Error("unbalanced " + name);
}

function ppWidth(cm, ppMax, moved) {
	let w = cm ? 490 : 392;
	const lo = cm ? 420 : 336;
	if (!moved && ppMax < w) w = Math.max(lo, Math.floor(ppMax));
	return w;
}
// Same rule as hzPpNameCap / hzPpClear. o.left set means also clamp to the screen edge and to visible cards.
function nameCap(cm, floorW, ppMax, o) {
	let hard = (cm ? 490 : 392) * 1.4;
	if (ppMax < 9000) {
		const lim = Math.floor(ppMax);
		if (lim < hard) hard = lim;
	}
	if (o && o.left != null) {
		const sc = o.scale > 0 ? o.scale : 1;
		const left = o.left;
		const top = o.top == null ? 40 : o.top;
		const bot = top + (cm ? 36 : 84) * sc;
		if (o.right != null) {
			const edge = (o.right - left) / sc;
			if (edge < hard) hard = edge;
		}
		const cards = o.cards || [];
		for (let i = 0; i < cards.length; i++) {
			const c = cards[i];
			if (!c || c.visible === false) continue;
			if (!(c.x > left + 0.5)) continue;
			const sy = c.scaleY == null ? 1 : c.scaleY;
			const ch = c.h * sy;
			if (!(ch > 1) || !(c.y < bot && c.y + ch > top)) continue;
			const room = (c.x - 16 * sc - left) / sc;
			if (room < hard) hard = room;
		}
	}
	if (hard > floorW) hard = Math.floor(hard);
	if (hard < floorW) hard = floorW;
	return hard;
}
// The old right-edge cursor. blockW does not depend on an integer card width.
function historicalBlock(W, cm, chips) {
	let r = W - 16;
	let blockW = 0;
	for (let i = 0; i < chips.length; i++) {
		const c = chips[i];
		const gx = Math.round(r - c.tw - 6 - c.lw - 10);
		if (cm) {
			blockW = W - 16 - (gx - 9) + 2;
			r = gx - 9 - 14;
		} else blockW = Math.max(blockW, c.tw + 6 + c.lw + 10 + 9);
	}
	return blockW;
}
function measuredBlock(cm, chips) {
	if (!chips.length) return 0;
	if (!cm) {
		let blockW = chips[0].tw + 6 + chips[0].lw + 10 + 9;
		if (chips.length > 1) {
			const b2 = chips[1].tw + 6 + chips[1].lw + 10 + 9;
			if (b2 > blockW) blockW = b2;
		}
		return blockW;
	}
	let rM = -16;
	let blockW = 0;
	for (let i = 0; i < chips.length; i++) {
		const c = chips[i];
		const gxM = Math.round(rM - c.tw - 6 - c.lw - 10);
		blockW = -16 - (gxM - 9) + 2;
		rM = gxM - 9 - 14;
	}
	return blockW;
}
function fresh() { return { w: 0, name: "", key: -1, lang: "", live: "", fam: "" }; }
function layout(st, o) {
	const cm = !!o.cm;
	const moved = !!o.moved;
	const ppMax = o.ppMax == null ? 544 : o.ppMax;
	const base = ppWidth(cm, ppMax, moved);
	const nameX = cm ? 40 : 86;
	const blockW = o.blockW || 0;
	const pad = blockW > 0 ? blockW + 8 + 10 : 16;
	const shown = o.shown == null ? "ECS CONSTANT" : o.shown;
	const nat = o.nat;
	const room = base - nameX - pad;
	const cap = nameCap(cm, base, ppMax, o);
	let want = base;
	if (shown.length >= 2 && nat > room - 4) {
		want = Math.ceil(nameX + nat + 4 + pad);
		if (want < base) want = base;
	}
	const key = o.key == null ? 1 : o.key;
	const lang = o.lang == null ? "en" : o.lang;
	const live = o.live == null ? "Exo2" : o.live;
	const fam = o.fam == null ? "Exo2" : o.fam;
	if (st.key !== key || st.name !== shown || st.lang !== lang || st.live !== live || st.fam !== fam) {
		st.key = key; st.name = shown; st.lang = lang; st.live = live; st.fam = fam; st.w = want;
	} else if (want > st.w) st.w = want;
	let W = st.w;
	if (W < base) W = base;
	if (W > cap) W = cap;
	const nameW = W - nameX - pad;
	const ellipsis = shown.length >= 2 && nat > nameW - 4;
	return { W: W, nameW: nameW, cap: cap, base: base, ellipsis: ellipsis, want: want, room: room };
}

const layoutBody = fnText(as, "hzPpLayout");
const capBody = fnText(as, "hzPpNameCap");
const clockBody = fnText(as, "hzPpClock");
expect(as.indexOf("private static const HZ_PP_W:Number = 392;") >= 0, "a short name still starts from 392");
expect(as.indexOf("private static const HZ_PP_CW:Number = 490;") >= 0, "a short strip name still starts from 490");
expect(capBody.indexOf("(cm ? HZ_PP_CW : HZ_PP_W) * 1.4") >= 0, "compass off stops at 1.4x the base width");
expect(capBody.indexOf("this.hz31PpMax") >= 0 && capBody.indexOf('this.hzLay["Planet"]') < 0, "ARRANGE uses the compass gap too");
const clearBody = fnText(as, "hzPpClear");
expect(clearBody.indexOf("this.hzLayBR") >= 0, "the cap stops at the screen edge");
expect(clearBody.indexOf("16 * sc") >= 0 && clearBody.indexOf("c.visible") >= 0 && clearBody.indexOf("this.hzSz") >= 0, "a visible card to the right keeps a 16px gap");
expect(capBody.indexOf("720") < 0 && capBody.indexOf("840") < 0, "the old 720 / 840 cap is gone");
expect(layoutBody.indexOf("this.hzPpNameCap(cm,base)") >= 0, "layout asks for the cap");
expect(layoutBody.indexOf("Math.ceil(nameX + nat + 4 + pad)") >= 0, "the grown width is the name plus the time column plus the fit slack");
expect(layoutBody.indexOf("private static const HZ_PP_NAME_GAP:Number = 10;") < 0 && as.indexOf("private static const HZ_PP_NAME_GAP:Number = 10;") >= 0, "the name-to-clock gap is 10 local px");
expect(layoutBody.indexOf("blockW + 8 + HZ_PP_NAME_GAP") >= 0, "that gap is added only while a clock column is showing");
expect(layoutBody.indexOf("this.hzTW(this.hzPpName)") >= 0, "the name is measured, not given a fixed field");
expect(layoutBody.indexOf("this.hzUC(this.hzPpBodyName") >= 0, "the measured string is the same cased title the card shows");
expect(/hzFitText\(this\.hzPpName,shown,nameW\)/.test(layoutBody), "a name past the cap still uses the shared ellipsis");
expect(layoutBody.indexOf("if(shown.length < 2 || nat <= nameW - 4)") >= 0, "a name that fits is not sent through the ellipsis search");
expect((layoutBody.match(/gl\.clear\(\)/g) || []).length === 1, "the local clock sprite is cleared once per layout");
expect((layoutBody.match(/gr\.clear\(\)/g) || []).length === 1, "the real clock sprite is cleared once per layout");
expect(layoutBody.indexOf("setInterval") < 0 && layoutBody.indexOf("ENTER_FRAME") < 0, "the name fit adds no timer and no frame listener");
expect(capBody.indexOf("setInterval") < 0 && capBody.indexOf("ENTER_FRAME") < 0, "the cap adds no timer");
const decide = layoutBody.slice(layoutBody.indexOf("var want:Number = base;"), layoutBody.indexOf("this.hzPpW = W;"));
expect(decide.indexOf("hzPpRealMin") < 0 && decide.indexOf("hzFrameN") < 0, "the width decision does not read the clock minute or the frame");
expect(decide.indexOf("this.hzTextScale") >= 0 && decide.indexOf("this.hzHeaderStyle") >= 0 && decide.indexOf("this.hzFontFace") >= 0, "text size, header style, and font face start the width over");
expect(decide.indexOf("this.hzTimeLine1") >= 0 && decide.indexOf("this.hzTimeLine2") >= 0 && decide.indexOf("this.hzClockFmt") >= 0 && decide.indexOf("this.hzL10nCjk") >= 0, "time lines, clock format, and CJK start the width over");
expect(decide.indexOf("this.hzL10nUsed") >= 0 && decide.indexOf("this.hzFontLive") >= 0 && decide.indexOf("this.hzFontFam") >= 0, "language and the live font start the width over");
expect(decide.indexOf("else if(want > this.hzPpGrowW)") >= 0, "a narrower clock digit does not shrink the card");
expect(clockBody.indexOf("if(m != this.hzPpRealMin) { this.hzPpLayout(); }") >= 0, "the half-second clock still lays out only when the minute changes");
expect(fnText(as, "hzArrExit").indexOf("this.hzPpLayout()") >= 0, "leaving ARRANGE applies the cap once");
expect(fnText(as, "hzArrReset").indexOf("this.hzPpLayout()") >= 0, "ARRANGE reset applies the default-slot cap once");

const chips = [
	[{ tw: 78, lw: 64 }],
	[{ tw: 78.4, lw: 64.2 }, { tw: 70, lw: 48 }],
	[{ tw: 120.5, lw: 90.2 }, { tw: 88, lw: 40.7 }],
	[{ tw: 10, lw: 4 }, { tw: 33.3, lw: 12.5 }],
	[{ tw: 0, lw: 0 }]
];
for (let i = 0; i < chips.length; i++) {
	for (let cm = 0; cm < 2; cm++) {
		const measured = measuredBlock(cm === 1, chips[i]);
		for (const W of [336, 392, 420, 490, 544, 720]) {
			expect(historicalBlock(W, cm === 1, chips[i]) === measured, "time column width is independent of card width " + W + (cm ? " strip" : " card"));
		}
	}
}

// The reported card: caps title, two stacked clocks, room left of the time column too small.
const shipBlock = measuredBlock(false, [{ tw: 78, lw: 64 }, { tw: 70, lw: 48 }]);
const st = fresh();
const ship = layout(st, { nat: 176, blockW: shipBlock, ppMax: 544, shown: "ECS CONSTANT" });
expect(ship.base === 392 && ship.room < 176 && ship.W > 392 && ship.W <= ship.cap && ship.ellipsis === false, "ECS CONSTANT grows the card and is not cut");
expect(ship.W <= 544, "the grown card stays clear of a 544 px compass gap");
const mars = layout(fresh(), { nat: 90, blockW: shipBlock, ppMax: 544, shown: "MARS" });
expect(mars.W === 392 && mars.ellipsis === false, "a short name keeps the 392 card");
const exact = layout(fresh(), { nat: ship.room - 4, blockW: shipBlock, ppMax: 544, shown: "EXACT FIT" });
expect(exact.W === 392 && exact.ellipsis === false, "a name that already fit is not grown");
const oldRoom = 392 - 86 - (shipBlock + 8);
const edge = layout(fresh(), { nat: oldRoom - 4, blockW: shipBlock, ppMax: 544, shown: "EDGE NAME" });
expect(edge.W === 402 && edge.ellipsis === false, "a name that filled the old gap grows by the extra 10 px");
const oneOver = layout(fresh(), { nat: ship.room - 3, blockW: shipBlock, ppMax: 544, shown: "ONE OVER" });
expect(oneOver.W > 392 && oneOver.ellipsis === false, "one pixel past the old field grows instead of ellipsizing");
const huge = layout(fresh(), { nat: 900, blockW: shipBlock, ppMax: 544, shown: "A VERY LONG CUSTOM SHIP NAME THAT CANNOT FIT" });
expect(huge.W === huge.cap && huge.ellipsis === true, "a name past the cap is the only one that ellipsizes");
const timesOff = layout(fresh(), { nat: 176, blockW: 0, ppMax: 544, shown: "ECS CONSTANT" });
expect(timesOff.W === 392 && timesOff.ellipsis === false, "with the clocks hidden the same name fits in the 392 card");
const timesOffLong = layout(fresh(), { nat: 340, blockW: 0, ppMax: 544, shown: "THE ELEOS RETREAT" });
expect(timesOffLong.W > 392 && timesOffLong.ellipsis === false && timesOffLong.W <= 544, "clocks off still grows a long place name");

const scales = [0.8, 1.0, 1.15, 1.3];
for (let i = 0; i < scales.length; i++) {
	const nat = Math.round(176 * scales[i]);
	const lay = layout(fresh(), { nat: nat, blockW: shipBlock, ppMax: 640, shown: "ECS CONSTANT", key: 100 + i });
	expect(lay.ellipsis === false && lay.W <= lay.cap, "text scale " + scales[i] + " keeps ECS CONSTANT whole");
	expect(scales[i] === 1 || lay.W !== ship.W || nat === 176, "a different measured width is allowed to choose a different card");
}

for (let cm = 0; cm < 2; cm++) {
	const block = measuredBlock(cm === 1, cm ? [{ tw: 78, lw: 70 }, { tw: 70, lw: 55 }] : [{ tw: 78, lw: 64 }]);
	const lay = layout(fresh(), { cm: cm === 1, nat: cm ? 140 : 176, blockW: block, ppMax: 640, shown: "ECS CONSTANT" });
	expect(lay.ellipsis === false && lay.W >= lay.base && lay.W <= lay.cap, (cm ? "compact" : "full") + " fits the ship name");
}

const arranged = layout(fresh(), { nat: 400, blockW: shipBlock, ppMax: 400, moved: true, shown: "ECS CONSTANT" });
expect(arranged.cap === 400 && arranged.W === 400 && arranged.ellipsis === true, "an arranged card stops at the same compass gap");
const parked = layout(fresh(), { nat: 400, blockW: shipBlock, ppMax: 400, moved: false, shown: "ECS CONSTANT" });
expect(parked.cap === arranged.cap && parked.W === arranged.W, "ARRANGE does not get a wider cap than the default slot");
const tight = layout(fresh(), { nat: 200, blockW: shipBlock, ppMax: 360, shown: "ECS CONSTANT" });
expect(tight.base === 360 && tight.cap === 360 && tight.W === 360, "a compass gap under the old floor does not grow the card");
const compassOff = layout(fresh(), { nat: 176, blockW: shipBlock, ppMax: 9999, shown: "ECS CONSTANT" });
expect(compassOff.cap === Math.floor(392 * 1.4) && compassOff.W > 392 && compassOff.W < compassOff.cap && compassOff.ellipsis === false, "compass off uses 1.4x the base and this name fits under it");
const compassOffStrip = nameCap(true, 490, 9999, {});
expect(compassOffStrip === Math.floor(490 * 1.4), "compass off on the strip is 1.4x 490");

const sticky = fresh();
const wideClock = layout(sticky, { nat: 176, blockW: shipBlock + 12, ppMax: 640, shown: "ECS CONSTANT", key: 7 });
const narrowClock = layout(sticky, { nat: 176, blockW: shipBlock - 10, ppMax: 640, shown: "ECS CONSTANT", key: 7 });
expect(narrowClock.W === wideClock.W && narrowClock.ellipsis === false, "the next minute does not shrink the card");
const widerClock = layout(sticky, { nat: 176, blockW: shipBlock + 30, ppMax: 640, shown: "ECS CONSTANT", key: 7 });
expect(widerClock.W > wideClock.W && widerClock.ellipsis === false, "a wider clock grows the card once");
const renamed = layout(sticky, { nat: 70, blockW: shipBlock, ppMax: 640, shown: "MARS", key: 7 });
expect(renamed.W === 392 && renamed.ellipsis === false, "a new short name returns to 392");
const scaled = layout(sticky, { nat: Math.round(176 * 1.3), blockW: shipBlock, ppMax: 640, shown: "MARS", key: 8 });
expect(scaled.W >= 392 && scaled.ellipsis === false, "a text scale change measures again");

for (let i = 0; i < langs.length; i++) {
	const code = langs[i];
	const doc = JSON.parse(rd("Data/SFSE/Plugins/HorizonUI/Localization/" + code + ".json"));
	const local = doc.hud && doc.hud.hud_label ? doc.hud.hud_label.local_game : "";
	const real = doc.hud && doc.hud.hud_label ? doc.hud.hud_label.pc_real : "";
	expect(typeof local === "string" && local.length > 0 && typeof real === "string" && real.length > 0, code + " has both clock labels");
	const cjk = code === "ja" || code === "zh-cn";
	if (cjk) expect(/[^\u0000-\u007f]/.test(local), code + " clock label is not Latin");
	// Longer labels take more of the row. The width is the measured label, so each language
	// is just a different blockW. CJK glyphs are wider per character than the Latin stand-in.
	const labelPx = cjk ? local.length * 16 : local.length * 7;
	const block = measuredBlock(false, [{ tw: 78, lw: labelPx }, { tw: 70, lw: (cjk ? real.length * 16 : real.length * 7) }]);
	const namePx = cjk ? 8 * 24 : 176;
	const lay = layout(fresh(), { nat: namePx, blockW: block, ppMax: 700, shown: cjk ? "ECS Constant" : "ECS CONSTANT", lang: code, key: 3 });
	expect(lay.ellipsis === false && lay.W <= lay.cap && lay.W >= 392, code + " fits the ship name beside its own clock labels");
}

const jaWide = layout(fresh(), { nat: 8 * 28, blockW: measuredBlock(false, [{ tw: 90, lw: 96 }]), ppMax: 700, shown: "新アトランティス", lang: "ja", key: 4 });
expect(jaWide.ellipsis === false && jaWide.W > 392 && jaWide.W <= Math.floor(392 * 1.4), "a CJK place name is measured and kept whole");
const jaHuge = layout(fresh(), { nat: 24 * 28, blockW: 180, ppMax: 9999, shown: "これはカードの上限を超える非常に長い地名です", lang: "ja", key: 5 });
expect(jaHuge.W === Math.floor(392 * 1.4) && jaHuge.ellipsis === true, "a CJK name past 1.4x the base still ellipsizes");

// 1920, scale 1, margin 40. A 720-wide card ends 120px past the compass and 40px into the enemy bar.
{
	const left = 40;
	const compassX = 960 - 320;
	const enemyX = 960 - 240;
	const oldRight = left + 720;
	expect(oldRight - compassX === 120, "the old 720 cap passes the compass by 120px at 1920 scale 1");
	expect(oldRight - enemyX === 40, "the old 720 cap covers 40px of the enemy bar");
	const cap = nameCap(false, 392, 544, {
		left: left, top: 40, scale: 1, right: 1920,
		cards: [
			{ x: compassX, y: 28, h: 90, visible: true },
			{ x: enemyX, y: 100, h: 62, visible: true }
		]
	});
	expect(cap === 544 && left + cap <= compassX - 16 && left + cap <= enemyX - 16, "scale 1 stops at the compass gap, clear of the compass and the enemy bar");
}
// 1280-wide screen, HUD scale 1.3, compass hidden. The quest card is at the top-right.
{
	const left = 40;
	const scale = 1.3;
	const right = 1280 - 40;
	const questX = right - 380 * scale;
	const cap = nameCap(false, 392, 9999, {
		left: left, top: 40, scale: scale, right: 1280,
		cards: [{ x: questX, y: 40, h: 78, scaleY: scale, visible: true }]
	});
	const grownRight = left + cap * scale;
	expect(grownRight <= questX - 16 * scale + 0.01, "HUD scale 1.3 on a 1280 screen stops before the quest card");
	expect(left + 720 * scale > questX, "the old 720 cap would reach that quest card");
	expect(cap >= 392 && cap < Math.floor(392 * 1.4), "the quest card is tighter than 1.4x the base");
}
{
	const cap = nameCap(false, 392, 9999, { left: 40, top: 40, scale: 1, right: 500, cards: [] });
	expect(cap === 460 && 40 + cap === 500, "the grown card stops at the screen edge");
	const parkedEdge = nameCap(false, 392, 9999, { left: 1100, top: 40, scale: 1, right: 1280, cards: [] });
	expect(parkedEdge === 392, "a short name is not shrunk to meet the screen edge");
	const hidden = nameCap(false, 392, 9999, {
		left: 40, top: 40, scale: 1, right: 1920,
		cards: [{ x: 720, y: 100, h: 62, visible: false }]
	});
	expect(hidden === Math.floor(392 * 1.4), "a hidden card does not narrow the location card");
}

if (failed) {
	console.error(failed + " failed, " + passed + " passed");
	process.exit(1);
}
console.log(passed + " passed");
