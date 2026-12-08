// 0.44.1 round 7: the key cap's RIGHT edge. An in-game capture of the mission toast shows the cap's 1 px right column at
// the fill level for the whole straight part between the corner arcs (22 of 22 rows) while the left column is at ring
// level on every row: the ring's right edge is not drawn. The renderer loses the closing segment of a stroked
// drawRoundRect (the v0.40.2 note at the scanner key cap says the same), and the closing segment of that shape is its
// right edge. This test replays the cap drawing (production hzcKeyBox + hzcCapDraw) on a recording graphics object
// with that renderer rule, at HUD scales 0.75 to 1.5 and at fractional cap origins, and checks that every edge of the
// ring is still drawn when the renderer drops the first or the last segment of an open path.
// HZ_FIX_REV=<rev> reads the sources from that git revision (HZ_FIX_REV=edeab0e node tests/fix_0441_r7_test.js must fail).
// Block 2 is evidence only (the scanner name inputs are the same in 95752f3 and 68ee91d) and passes on every revision.
// Run: node tests/fix_0441_r7_test.js
// Author: Moragar. Last modified: 2026-12-07.
"use strict";

const fs = require("fs");
const path = require("path");
const cp = require("child_process");
const R = require("./lib/r3");

const root = R.root;
const REV = process.env.HZ_FIX_REV || "";
function git(args) {
	try { return cp.execFileSync("git", args, { cwd: root, encoding: "utf8", maxBuffer: 1 << 27, stdio: ["ignore", "pipe", "ignore"] }); } catch (e) { return null; }
}
function srcAt(rev, rel) {
	if (rev) { const t = git(["show", rev + ":" + rel]); return t == null ? "" : t.replace(/\r\n/g, "\n"); }
	return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n");
}
const HZC = R.stripComments(srcAt(REV, "actionscript/comms/hzc_block.as"));
const expect = R.expect;
function body(s, n) { const f = R.fnText(s, n); return f ? f.body : ""; }
function block(name, fn) {
	try { fn(); } catch (e) { expect(false, name + ": threw " + String(e && e.message || e).split("\n")[0]); }
}
const EPS = 1e-6;
const close = (a, b) => Math.abs(a - b) < EPS;

// ---- the recording graphics object and the renderer rule ----
// A stroked path is a list of segments {k: "line" | "arc", a: [x, y], b: [x, y]}. Rule 1 (observed in the capture): a
// stroked drawRoundRect loses its right straight edge. Rule 2 (conservative): an open path loses its first or its last
// segment (each case is tested alone).
function recorder() {
	const g = { fills: [], strokes: [], style: null, cur: null, pen: null, calls: [] };
	g.lineStyle = function (w) { g.style = (w === undefined || !(w > 0)) ? null : { w: w }; g.cur = null; };
	g.beginFill = function () { g.calls.push("beginFill"); };
	g.endFill = function () { g.calls.push("endFill"); };
	g.moveTo = function (x, y) { g.pen = [x, y]; g.cur = null; g.calls.push("moveTo"); };
	g.lineTo = function (x, y) { seg("line", [x, y]); g.calls.push("lineTo"); };
	g.curveTo = function (cx, cy, x, y) { seg("arc", [x, y]); g.calls.push("curveTo"); };
	function seg(k, to) {
		if (g.style) {
			if (!g.cur) { g.cur = { open: true, segs: [] }; g.strokes.push(g.cur); }
			g.cur.segs.push({ k: k, a: g.pen, b: to });
		}
		g.pen = to;
	}
	g.drawRoundRect = function (x, y, w, h, ew, eh) {
		g.calls.push("drawRoundRect");
		g.fills.push({ x: x, y: y, w: w, h: h, c: ew / 2 });
		if (!g.style) return;
		// a stroked drawRoundRect: closed path on the rect, the right straight edge is the lost closing segment
		const c = ew / 2, l = x, rt = x + w, t = y, b = y + h;
		const segs = [
			{ k: "line", a: [l + c, t], b: [rt - c, t] }, { k: "arc", a: [rt - c, t], b: [rt, t + c] },
			{ k: "arc", a: [rt, b - c], b: [rt - c, b] }, { k: "line", a: [rt - c, b], b: [l + c, b] }, { k: "arc", a: [l + c, b], b: [l, b - c] },
			{ k: "line", a: [l, b - c], b: [l, t + c] }, { k: "arc", a: [l, t + c], b: [l + c, t] },
		];
		g.strokes.push({ open: false, segs: segs, lostRight: { k: "line", a: [rt, t + c], b: [rt, b - c] } });
	};
	return g;
}
const samePt = (p, q) => close(p[0], q[0]) && close(p[1], q[1]);
const covers = (s, a, b) => (samePt(s.a, a) && samePt(s.b, b)) || (samePt(s.a, b) && samePt(s.b, a));
// the drawn segments of a stroke after the renderer rule: mode "first" / "last" drops that segment of an open path
function drawn(stroke, mode) {
	if (!stroke.open) return stroke.segs.slice();   // the closed drawRoundRect keeps all but its right edge (never in the list)
	const s = stroke.segs.slice();
	if (mode === "first") s.shift(); else if (mode === "last") s.pop();
	return s;
}
// the six pieces of the ring that must stay drawn: 4 straight edges, and the 4 corner arcs (each as end points)
function required(f) {
	const c = f.c, l = f.x, rt = f.x + f.w, t = f.y, b = f.y + f.h;
	return {
		right: [[rt, t + c], [rt, b - c]], left: [[l, b - c], [l, t + c]], top: [[l + c, t], [rt - c, t]], bottom: [[rt - c, b], [l + c, b]],
	};
}
const rtc = (f) => f.x + f.w - f.c;
// the stroked ring edges that stay drawn
function ringDrawn(g, mode) {
	const all = [];
	for (const s of g.strokes) for (const e of drawn(s, mode)) all.push(e);
	return all;
}
// top edge: the open path covers it with 2 pieces (mid to right end, and left end to mid)
function edgeCovered(segs, a, b) {
	if (segs.some((s) => covers(s, a, b))) return true;
	if (close(a[1], b[1])) {   // a horizontal edge may be split at the middle point
		const y = a[1], lo = Math.min(a[0], b[0]), hi = Math.max(a[0], b[0]);
		const hs = segs.filter((s) => s.k === "line" && close(s.a[1], y) && close(s.b[1], y));
		let x = lo;
		for (let i = 0; i < 4 && x < hi - EPS; i++) {
			const nx = hs.filter((s) => Math.min(s.a[0], s.b[0]) <= x + EPS && Math.max(s.a[0], s.b[0]) > x + EPS).map((s) => Math.max(s.a[0], s.b[0]));
			if (!nx.length) return false;
			x = Math.max.apply(null, nx);
		}
		return x >= hi - EPS;
	}
	return false;
}

// ---- hosts ----
const ADV = { L: 6.68, W: 12.32, E: 7.28, ENTER: 39.31, TAB: 23.7, MENU: 36.5, SPACE: 37.74, F1: 12.18, LMB: 26.14, M: 11.4 };   // 13 px advances of the shipped font
function capHost(g, z) {
	global.flash = { text: { TextFieldAutoSize: { NONE: "none", LEFT: "left" } } };
	const h = R.baseHost({ flash: global.flash, Math: Math });
	h.hzcSet = (t, s, role, size) => { t.text = s; t.textWidth = (ADV[s] || 7 * String(s).length) * size / 13 + 0.4 * String(s).length; t.textHeight = Math.ceil(size * 1.2); if (t.autoSize === "left") t.height = t.textHeight + 4; };
	R.bind(h, HZC, "hzcKeyBox");
	R.bind(h, HZC, "hzcCapDraw");
	if (R.fnText(HZC, "hzcCapRing")) R.bind(h, HZC, "hzcCapRing");
	return h;
}
function mkField() {
	const kt = { autoSize: "left", textWidth: 0, height: 21, x: 0, y: 0 };
	Object.defineProperty(kt, "width", { get() { return this.autoSize === "none" ? this._w : this.textWidth + 4; }, set(v) { this._w = v; } });
	return kt;
}

block("item 1", () => {
	const keys = ["L", "W", "E", "ENTER", "TAB", "MENU", "SPACE", "F1", "LMB", "M"];
	const scales = [0.75, 1, 1.07, 1.25, 1.5];
	const origins = [0, 0.3, 0.5, 0.7];
	let boxes = 0, minRightGap = 1e9;
	for (const z of scales) {
		for (const key of keys) {
			for (const fx of origins) {
				const g = recorder();
				const h = capHost(g, z);
				const hs = 13;
				const kt = mkField();
				kt.textWidth = (ADV[key] || 7 * key.length) + 0.4 * key.length;
				const box = h.hzcKeyBox({ textWidth: kt.textWidth, textHeight: Math.ceil(hs * 1.2) }, hs);
				const x = Math.round(118 * z) + fx, y = Math.round(40 * z) + fx;
				h.hzcCapDraw(g, kt, x, y, box.w, box.h, box.th, key, hs);
				boxes++;
				const f = g.fills[0];
				const what = "x" + z + " key " + key + " origin +" + fx;
				// the fill never carries a stroke (a stroked drawRoundRect loses its right edge), the ring is not a drawRoundRect stroke
				const stroked = g.strokes.filter((s) => !s.open).length;
				if (fx === 0 && (key === "L" || key === "ENTER") && (z === 1 || z === 1.07)) expect(stroked === 0, "item 1: " + what + ": no stroked drawRoundRect on the cap (" + stroked + ")");
				for (const mode of ["first", "last"]) {
					const segs = ringDrawn(g, mode), q = required(f);
					const missing = Object.keys(q).filter((k) => !edgeCovered(segs, q[k][0], q[k][1]));
					const cornerPts = [[rtc(f), f.y], [f.x + f.w, f.y + f.c], [f.x + f.w, f.y + f.h - f.c], [f.x + f.w - f.c, f.y + f.h], [f.x + f.c, f.y + f.h], [f.x, f.y + f.h - f.c], [f.x, f.y + f.c], [f.x + f.c, f.y]];
					const noArc = cornerPts.filter((p) => !segs.some((e) => e.k === "arc" && (samePt(e.a, p) || samePt(e.b, p)))).length;
					expect(noArc === 0, "item 1: " + what + ": all four corners are curved (" + noArc + " corner ends without an arc, " + mode + " segment dropped)");
					expect(missing.length === 0, "item 1: " + what + ": every ring edge is drawn when the renderer drops the " + mode + " segment" + (missing.length ? " (missing: " + missing.join(",") + ")" : ""));
				}
				// the whole ring, stroke half-width included, stays in the cap box [x0, x0 + kw] x [y0, y0 + kh]
				const x0 = Math.round(x), y0 = Math.round(y);
				const pts = [];
				for (const s of g.strokes) for (const e of s.segs) { pts.push(e.a, e.b); }
				if (g.strokes.length) {
					const maxX = Math.max.apply(null, pts.map((p) => p[0])) + 0.5, minX = Math.min.apply(null, pts.map((p) => p[0])) - 0.5;
					const maxY = Math.max.apply(null, pts.map((p) => p[1])) + 0.5, minY = Math.min.apply(null, pts.map((p) => p[1])) - 0.5;
					expect(minX >= x0 - EPS && maxX <= x0 + box.w + EPS && minY >= y0 - EPS && maxY <= y0 + box.h + EPS, "item 1: " + what + ": the ring with its stroke is inside the cap box (" + minX + ".." + maxX + " of " + x0 + ".." + (x0 + box.w) + ")");
					minRightGap = Math.min(minRightGap, x0 + box.w - maxX);
				}
				// the key's field and the ring edge: the field stays clear of the ring columns
				expect(kt.x >= x0 + 1 && kt.x + kt.width <= x0 + box.w - 1, "item 1: " + what + ": the key's field stays inside the ring columns");
			}
		}
	}
	expect(boxes === scales.length * keys.length * origins.length, "item 1: " + boxes + " cap boxes modeled (5 scales x 10 keys x 4 origins)");
	// source pins
	const cap = body(HZC, "hzcCapDraw");
	expect(/this\.hzcCapRing\(/.test(cap) && !/lineStyle\(1,/.test(cap), "item 1: hzcCapDraw draws the ring through hzcCapRing and never strokes the fill");
	const ring = body(HZC, "hzcCapRing");
	expect(ring.length > 0 && !/drawRoundRect|beginFill|ENTER_FRAME|addEventListener|new Timer|setTimeout|setInterval|getTimer|getBounds|getChildAt/.test(ring), "item 1: hzcCapRing is an open path, edge-driven (no fill, no listener, timer or getBounds)");
	expect(/"hnm",hs,0xF4F8FA/.test(cap) && body(HZC, "hzcHoldFs").indexOf("return 13;") >= 0, "item 1: no text size changes (key 13 px, hold line unchanged)");
	if (!REV) {
		const S = fs.readFileSync(path.join(root, "actionscript/comms/hzc_block.as"), "utf8").replace(/\r\n/g, "\n");
		const a = S.indexOf("      private function hzcCapDraw("), b = S.indexOf("      private function hzcHoldRow(");
		for (const rel of ["actionscript/imp/imp/scripts/HUDMessagesMenu.as", "actionscript/imp/imp-Lrg/scripts/HUDMessagesMenu.as"]) {
			const t = fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n");
			expect(t.indexOf(S.slice(a, b)) > 0, "item 1: " + rel.split("/")[2] + " carries the cap change (spliced)");
		}
	}
});

// ---- evidence only: the scanner name inputs between the build where it showed and the first build where it did not ----
block("scanner evidence", () => {
	if (git(["rev-parse", "--verify", "95752f3^{commit}"]) == null || git(["rev-parse", "--verify", "68ee91d^{commit}"]) == null) { console.log("skip scanner evidence (no git history)"); return; }
	const same = (rel) => git(["show", "95752f3:" + rel]) === git(["show", "68ee91d:" + rel]);
	expect(same("actionscript/scanner/hzs_block.as"), "scanner: hzs_block.as is byte-identical in 95752f3 and 68ee91d");
	expect(same("actionscript/imp/simp_monoclemenu/MonocleMenu.as") && same("actionscript/imp/simp_monoclemenu_lrg/MonocleMenu.as"), "scanner: both MonocleMenu hosts are byte-identical in 95752f3 and 68ee91d");
	const srcDiff = git(["diff", "--name-only", "95752f3", "68ee91d", "--", "src"]);
	expect(srcDiff === "", "scanner: the DLL sources (src/) are unchanged in 95752f3..68ee91d");
});

R.finish("fix_0441_r7");
