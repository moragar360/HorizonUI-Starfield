// Extended-slot tiles 13-24 stay reachable at every F11 window in the fit range,
// and the line-end card keeps an edge on the anchor.
// Heights 560-726, widths 1000-1260, slots per row 4, 5, and 6 (5 is stored as 6).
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
function num(src, name) {
	const m = new RegExp("const " + name + ":Number = (\\d+(?:\\.\\d+)?)").exec(src);
	if (!m) throw new Error("missing " + name);
	return Number(m[1]);
}

const as = rd("actionscript/horizon_block.as");
const draw = rd("actionscript/hz51_draw.as");
const ins = rd("actionscript/hz51_insert.as");
const ver = rd("src/hz_version.h");
const plan = rd("docs/localization/LOCALIZATION_PLAN.md");

const FOOT = num(as, "HZ51_FOOT");
const TOP = num(as, "HZ_SET_TOP");
const SEC = num(as, "HZ51_SEC");
const HEAD = num(as, "HZ51_QM_HEAD");
const LOCK = num(as, "HZ51_QM_LOCK");
const GAP = num(as, "HZ51_QM_GAP");
const WARN = num(as, "HZ51_QM_WARN");
const TH2 = num(as, "HZ51_QM_TH2");
const TH1 = num(as, "HZ51_QM_TH1");
const SIDE = num(as, "HZ51_SIDE_W");
const PREV = num(as, "HZ51_PREV_W");
const ROW = num(as, "HZ51_ROW");

expect(num(ins, "HZ51_QM_TH2") === TH2 && num(ins, "HZ51_QM_TH1") === TH1, "insert and the live copy use the same tile heights");
expect(/HZ51_QM_TH2/.test(draw) && /r\.t == \"kg\" && li == this\.hzSetScroll/.test(draw) && /r\.t == \"kg\" && li == this\.hzSetScroll/.test(as),
	"the draw fragment and the live copy both keep an overflowing grid once it is the first row");

function well(H) { return (H - FOOT - 8) - (TOP + 64); }
function avail(H) { return H - FOOT - TOP - 64; }
function clampPer(per) { return (per === 4 || per === 6 || per === 8) ? per : 6; }
function linesOf(per) { return Math.ceil(12 / clampPer(per)); }
function body(per, tile, lock, warn) {
	let h = HEAD + linesOf(per) * (tile + GAP) + 8;
	if (lock) h += LOCK;
	if (warn) h += WARN;
	return h;
}
function tileH(H, per, lock, warn) {
	const row2 = SEC + body(per, TH2, lock, warn);
	if (row2 - 4 <= well(H)) return TH2;
	return TH1;
}
function rowH(H, per, lock, warn) { return SEC + body(per, tileH(H, per, lock, warn), lock, warn); }
function overPx(H, per, lock, warn) {
	const room = well(H) - SEC;
	const over = body(per, tileH(H, per, lock, warn), lock, warn) - room;
	return over <= 4 ? 0 : over;
}
function offsets(over, step) {
	const out = [0];
	let o = 0;
	let guard = 0;
	while (o < over - 1e-6 && guard < 80) {
		o = Math.min(over, o + step);
		out.push(o);
		guard++;
	}
	return out;
}
function maxScroll(heights, room) {
	let tot = 0;
	let ms = 0;
	for (let i = heights.length - 1; i >= 0; i--) {
		const rh = heights[i];
		tot += rh;
		if (tot > room) {
			ms = (i === heights.length - 1 && rh > room) ? i : (i + 1);
			break;
		}
	}
	return ms;
}
function slotsReachable(H, per, lock, warn) {
	const th = tileH(H, per, lock, warn);
	const p = clampPer(per);
	const gh = body(per, th, lock, warn);
	const room = well(H) - SEC;
	const over = overPx(H, per, lock, warn);
	const offs = offsets(over, th + GAP);
	const missed = [];
	for (let n = 13; n <= 24; n++) {
		const line = Math.floor((n - 13) / p);
		const top = (lock ? LOCK : 0) + HEAD + line * (th + GAP);
		const bot = top + th;
		let hit = false;
		if (over === 0) hit = bot > 0 && top < gh;
		else {
			for (let k = 0; k < offs.length; k++) {
				const off = offs[k];
				if (bot > off && top < off + room) { hit = true; break; }
			}
		}
		if (!hit) missed.push(n);
	}
	return missed;
}
function innerW(W) { return (W - PREV - 14) - (SIDE + 20); }
function tileW(W, per) {
	const p = clampPer(per);
	let t = (innerW(W) - 20 - (p - 1) * GAP) / p;
	if (t < 72) t = 72;
	return t;
}
function rightEdge(W, per) {
	const p = clampPer(per);
	const t = tileW(W, per);
	return 10 + (p - 1) * (t + GAP) + t;
}

expect(well(560) === 352, "the 560px height floor leaves a 352px list well");
expect(avail(560) === well(560) + 8, "scroll room is the list well plus the 8px the draw keeps above the footer");

const reviewRow = SEC + HEAD + 3 * (100 + GAP) + 8;
expect(reviewRow === 404 && reviewRow > well(560), "the old 100px tile at 4 per row was the 404px row that the well could not show");
expect(tileH(560, 4, false, false) === TH1, "at 560px and 4 per row the tile drops to one line");
expect(rowH(560, 4, false, false) - 4 <= well(560), "that one-line row fits the 352px well");
expect(tileH(726, 4, false, false) === TH2, "at the 726px window, 4 per row keeps two name lines");
expect(clampPer(5) === 6, "5 per row is not a setting; it uses the same layout as 6");

let reachMiss = 0;
const heights = [];
for (let H = 560; H <= 726; H++) heights.push(H);
const widths = [];
for (let W = 1000; W <= 1260; W += 20) widths.push(W);
const pers = [4, 5, 6, 8];
const flags = [[false, false], [true, false], [false, true], [true, true]];
for (let hi = 0; hi < heights.length; hi++) {
	const H = heights[hi];
	for (let pi = 0; pi < pers.length; pi++) {
		const per = pers[pi];
		for (let fi = 0; fi < flags.length; fi++) {
			const lock = flags[fi][0];
			const warn = flags[fi][1];
			const rh = rowH(H, per, lock, warn);
			const page = [76, ROW, ROW, ROW, ROW, ROW, ROW, rh];
			const parked = rh - 4 <= well(H) || maxScroll(page, avail(H)) >= page.length - 1;
			const missed = slotsReachable(H, per, lock, warn);
			if (!parked || missed.length) {
				reachMiss++;
				if (reachMiss < 8) {
					console.error("FAIL slots " + missed.join(",") + " at H=" + H + " per=" + per + " lock=" + lock + " warn=" + warn + " parked=" + parked + " over=" + overPx(H, per, lock, warn));
				}
			}
		}
	}
}
expect(reachMiss === 0, "slots 13-24 are reachable for heights 560-726, 4/5/6/8 per row, with and without the lock note and the clash warning (" + reachMiss + " misses)");

let wideMiss = 0;
for (let wi = 0; wi < widths.length; wi++) {
	const W = widths[wi];
	for (let per = 4; per <= 6; per++) {
		const edge = rightEdge(W, per);
		const box = innerW(W);
		if (!(tileW(W, per) >= 72 && edge <= box - 9)) {
			wideMiss++;
			if (wideMiss < 6) console.error("FAIL tile row overflows at W=" + W + " per=" + per + " edge=" + edge + " box=" + box);
		}
	}
}
expect(wideMiss === 0, "at widths 1000-1260 and 4/5/6 per row the tile row stays inside the list");

function fieldBox(y, fs) {
	const sz = Math.max(9, Math.round(fs * 1.15));
	const top = Math.round(y - (3 + (sz - fs) / 2));
	return { top: top, bot: top + sz + 10 };
}
const name2 = fieldBox(38, 9);
const clash2 = fieldBox(64, 8);
const chip2 = TH2 - 22 - 8;
expect(name2.bot <= clash2.top && clash2.bot <= chip2, "on a two-line tile, CLASH sits below the second name line and above the key chip");
const name1 = fieldBox(26, 9);
const clash1 = fieldBox(6, 8);
const chip1 = TH1 - 22 - 8;
expect(clash1.bot <= name1.top && name1.bot <= chip1, "on a one-line tile, CLASH stays on the slot row and the name stays above the chip");
const grid = fnText(as, "hz51DrawQmGrid").body;
expect(/yy \+ 64/.test(grid) && !/yy \+ 52/.test(grid), "the grid no longer draws CLASH on the second name line");

function fitLine(ax, ay, cw, ch, left, top, right, bot) {
	const xs = [ax, ax - cw];
	const ys = [ay, ay - ch];
	for (let i = 0; i < 2; i++) {
		for (let j = 0; j < 2; j++) {
			const x = xs[i];
			const y = ys[j];
			if (x >= left && y >= top && x + cw <= right && y + ch <= bot) return { x: x, y: y };
		}
	}
	let cx = cw < right - left ? Math.max(left, Math.min(right - cw, ax)) : left;
	let cy = ch < bot - top ? Math.max(top, Math.min(bot - ch, ay)) : top;
	return { x: cx, y: cy, clamped: true };
}
const mid = fitLine(400, 300, 280, 160, 8, 8, 1912, 1072);
expect(mid.x === 400 && mid.y === 300, "a line-end card that fits keeps its top-left on the anchor");
const right = fitLine(1800, 300, 280, 160, 8, 8, 1912, 1072);
expect(right.x === 1800 - 280 && right.y === 300 && right.x + 280 === 1800, "a card past the right edge flips left and keeps the anchor on that edge");
const low = fitLine(400, 1000, 280, 160, 8, 8, 1912, 1072);
expect(low.x === 400 && low.y === 1000 - 160 && low.y + 160 === 1000, "a card past the bottom edge flips up and keeps the anchor on that edge");
const corner = fitLine(1800, 1000, 280, 160, 8, 8, 1912, 1072);
expect(corner.x + 280 === 1800 && corner.y + 160 === 1000, "a card past both edges flips both ways and the anchor stays on the corner");
const huge = fitLine(400, 300, 4000, 3000, 8, 8, 1912, 1072);
expect(huge.x === 8 && huge.y === 8, "a card larger than the safe rect is clamped, and only then");
const tick = fnText(as, "hzT19Tick").body;
expect(/linePt != null/.test(tick) && /hzTgFitLine\(sx, sy/.test(tick) && /function hzTgFitLine/.test(as),
	"the live hover path flips around the line end before it clamps");

expect(/TargetAnchor value 2 is Line End/.test(ver) && /ObjectRingColor 0 is vanilla/.test(ver) && !/no new INI keys/.test(ver),
	"the version header lists TargetAnchor=2 and ObjectRingColor and does not say there are no new INI keys");
expect(/schema stays 0\.43\.5\.0/.test(ver) && /0\.44\.0\.0/.test(ver), "the schema stays 0.43.5.0 and the file version stays 0.44.0.0");
expect(/scrolls inside that row/.test(plan) && /No HUD tick work/.test(plan), "section 13 records the in-well scroll and that it is not a HUD tick");

const wheel = fnText(as, "hzSetWheel").body;
expect(/hzQmOff/.test(wheel) && /hz51QmOver/.test(wheel) && !/ENTER_FRAME/.test(wheel + grid), "inner scroll is a wheel step, not a per-frame poll");

if (failed) { console.error(failed + " failed, " + passed + " passed"); process.exit(1); }
console.log(passed + " passed");
