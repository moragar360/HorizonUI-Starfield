// Purpose: F11 header boxes fit the glyphs that will be drawn. Widths come from
// the Bold DefineFont3 advances in fonts_horizon.swf, plus letter spacing and
// every TEXT SIZE step. Japanese and Chinese use a full-em game-face stand-in
// (the game fonts are not in this repo). The layout function is the source
// hz51HeadSlots, so a stubbed measure still runs the real boxes.
// Run: node tests/f11_header_layout_test.js
// Author: Moragar. Last modified: 2026-11-28.
"use strict";
const fs = require("fs");
const path = require("path");
const swf = require("./lib/swf_font");
const root = path.join(__dirname, "..");

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; return; }
	failed++;
	console.error("FAIL " + msg);
}

const BOLD = { Exo2: 3, Saira: 9, HorizonStellar: 12, Titillium: 15 };
const LATIN = ["en", "de", "fr", "it", "es", "es-mx", "pl", "pt-br"];
const SCALES = [];
for (let i = 0; i <= 10; i++) SCALES.push(Math.round((0.8 + i * 0.05) * 100) / 100);
const WIDTHS = [1260, 1000];
const TABS = [0, 1, 2, 3, 4];

function drawnSize(fs, scale) {
	const ts = Math.max(0.9, Math.min(1.15, scale));
	let sz = Math.max(9, Math.round(fs * ts));
	const minPx = Math.round(fs);
	if (minPx > sz) sz = minPx;
	return sz;
}

expect(drawnSize(11, 0.9) === 11, "TextScale 0.90 draws the 11px header label, not 10");
expect(drawnSize(11, 0.95) === 11, "TextScale 0.95 draws the 11px header label, not 10");
expect(drawnSize(11, 1) === 11, "TextScale 1.00 draws 11px");
expect(drawnSize(11, 1.05) === 12, "TextScale 1.05 draws 12px");
expect(drawnSize(11, 1.15) === 13, "TextScale 1.15 draws 13px");
expect(drawnSize(11, 0.8) === 11, "TextScale 0.80 is clamped and still draws 11px");
expect(drawnSize(11, 1.3) === 13, "TextScale 1.30 is clamped to the 1.15 draw size");

function fnText(src, name) {
	const re = new RegExp("(?:private|public) function " + name + "\\([^)]*\\)[^{]*\\{");
	const m = re.exec(src);
	if (!m) throw new Error("missing " + name);
	let depth = 0;
	const brace = m.index + m[0].length - 1;
	for (let p = brace; p < src.length; p++) {
		if (src[p] === "{") depth++;
		else if (src[p] === "}") {
			depth--;
			if (depth === 0) return src.slice(brace + 1, p);
		}
	}
	throw new Error("unbalanced " + name);
}
function asJs(body) {
	return body.replace(/var (\w+):[\w.*]+/g, "let $1");
}

const insert = fs.readFileSync(path.join(root, "actionscript", "hz51_insert.as"), "utf8").replace(/\r\n/g, "\n");
const block = fs.readFileSync(path.join(root, "actionscript", "horizon_block.as"), "utf8").replace(/\r\n/g, "\n");
const resolve = fnText(insert, "hzWtResolve");
const measure = fnText(insert, "hz51StrW");
const wt = fnText(block, "hzWT");
expect(fnText(insert, "hz51HeadSlots") === fnText(block, "hz51HeadSlots"), "header slots match in both hosts");
expect(resolve === fnText(block, "hzWtResolve"), "shared resolver matches in both hosts");
expect(measure === fnText(block, "hz51StrW"), "header measure matches in both hosts");
expect(/hzCjkFont\(slot\)/.test(resolve) && /cjk \? 0 : ls/.test(resolve) && /if\(minPx > sz\)/.test(resolve),
	"resolver uses the CJK face, zero letter spacing, and the drawn minPx");
expect(/hzWtResolve\(/.test(measure) && /return this\.hzTW\(/.test(measure) && !/hzFontName\(/.test(measure),
	"header measure uses the resolver and hzTW, not hzFontName");
expect(/hzWtResolve\(/.test(wt), "hzWT draws with the shared resolver");
expect(/search centered/.test(insert) && /same boxes on every tab/.test(insert) && /1000 px floor/.test(insert),
	"search stays centered when it fits, and the 1000 px floor gives way");
expect(!/hzSetTab != 4/.test(insert) && !/Math\.min\(220/.test(insert),
	"Arrange stays on the SYSTEM tab and is not capped at 220");

const slotsFn = new Function(
	"const HZ51_HEAD = 52; const HZ51_FIND_H = 30; const HZ51_FIND_W = 176;\n" +
	asJs(fnText(insert, "hz51HeadSlots"))
);

const fonts = swf.dumpSwf(swf.findSwf(root));
const bold = {};
for (const [name, id] of Object.entries(BOLD)) {
	const f = fonts.find((x) => x.id === id);
	if (!f || !f.ascent || f.advances.length !== f.codes.length) throw new Error("Bold face " + name + " has no advances");
	const map = new Map();
	for (let i = 0; i < f.codes.length; i++) map.set(f.codes[i], f.advances[i]);
	bold[name] = { ascent: f.ascent, map, name: f.name };
	expect(/Bold/.test(f.name), name + " Bold slot is " + f.name);
}

function latinInk(face, text, px, ls) {
	let w = 0;
	let miss = 0;
	for (const ch of text) {
		const adv = face.map.get(ch.codePointAt(0));
		if (adv == null) { miss++; continue; }
		w += adv;
	}
	const pxW = w * px / face.ascent;
	const gaps = ls > 0 && text.length > 1 ? ls * (text.length - 1) : 0;
	return { w: pxW + gaps, miss };
}
function emInk(text, px) {
	return { w: text.length * px, miss: 0 };
}
function overlap(a, b) {
	return a.w > 0 && b.w > 0 && a.x < b.x + b.w && a.x + a.w > b.x;
}

const locDir = path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization");
function labelsOf(code) {
	const loc = JSON.parse(fs.readFileSync(path.join(locDir, code + ".json"), "utf8"));
	const ui = loc.ui.hud_label;
	return {
		compact: loc.settings.chrome.compactBar,
		cards: ui.arrange_cards,
		scan: ui.arrange_scanner,
		full: ui.compact_mode_strips
	};
}

function place(W, tab, lab, widthOf) {
	return slotsFn.call({
		HZ_SET_W: W,
		hzSetTab: tab,
		hzLt: function (s) {
			if (s === "ARRANGE CARDS") return lab.cards;
			if (s === "ARRANGE SCANNER") return lab.scan;
			return s;
		},
		hzL: function (k, fb) { return lab.compact || fb; },
		hz51StrW: function (s, fs, face, ls) { return widthOf(s, ls); }
	});
}

function check(tag, W, lab, widthOf) {
	let first = null;
	for (const tab of TABS) {
		const s = place(W, tab, lab, widthOf);
		const title = { x: 0, w: s.titleR };
		const find = { x: s.fx, w: s.findW };
		const compact = { x: s.cx, w: s.cw };
		const arr = { x: s.ax, w: s.arrW };
		expect(!overlap(title, find) && !overlap(find, compact) && !overlap(find, arr) && !overlap(compact, arr),
			tag + " tab " + tab + " boxes do not overlap");
		expect(s.fx >= s.titleR - 0.01 && s.fx + s.findW <= s.cx - 8 + 0.01, tag + " tab " + tab + " search stays in the gap");
		expect(Math.abs((s.ax + s.arrW) - (W - 16)) < 0.01, tag + " tab " + tab + " arrange is packed right");
		expect(Math.abs((s.cx + s.cw + 8) - s.ax) < 0.01, tag + " tab " + tab + " compact sits against arrange");
		expect(s.findW >= 96, tag + " tab " + tab + " search stays usable (" + s.findW + ")");
		const shown = tab === 2 ? lab.scan : lab.cards;
		expect(s.arrLab === shown, tag + " tab " + tab + " shows the tab label");
		expect(widthOf(shown, 1.2) <= s.arrW - 8 + 0.01, tag + " tab " + tab + " arrange field holds the label");
		expect(widthOf(lab.compact, 0.8) <= s.cw - 86 + 0.01, tag + " tab " + tab + " compact field holds the short label");
		const naiveRight = Math.round((W - 176) / 2) + 176;
		if (naiveRight <= s.cx - 8 && Math.round((W - 176) / 2) >= s.titleR + 8) {
			expect(s.findW === 176 && s.fx === Math.round((W - 176) / 2), tag + " tab " + tab + " search stays centered");
		}
		const geo = [s.ax, s.arrW, s.cx, s.cw, s.fx, s.findW].join(",");
		if (first == null) first = geo;
		expect(geo === first, tag + " tab " + tab + " matches the other tabs");
	}
}

for (const code of LATIN) {
	const lab = labelsOf(code);
	expect(lab.compact && lab.compact !== lab.full && lab.cards && lab.scan, code + " has a short compact label and full arrange labels");
	for (const [fam, face] of Object.entries(bold)) {
		if (code === "pl" && fam === "HorizonStellar") continue;
		for (const ch of lab.cards + lab.scan + lab.compact) {
			expect(face.map.has(ch.codePointAt(0)), code + "/" + face.name + " has U+" + ch.codePointAt(0).toString(16));
		}
		for (const scale of SCALES) {
			const sz = drawnSize(11, scale);
			const cache = new Map();
			function widthOf(s, ls) {
				const key = s + "|" + ls + "|" + sz;
				if (!cache.has(key)) cache.set(key, latinInk(face, s, sz, ls).w);
				return cache.get(key);
			}
			for (const W of WIDTHS) check(code + "/" + face.name + "/" + scale + "/" + W, W, lab, widthOf);
		}
	}
}

for (const code of ["ja", "zh-cn"]) {
	const lab = labelsOf(code);
	expect(lab.compact && lab.compact !== lab.full, code + " keeps the full Compact name beside the short bar label");
	for (const face of Object.values(bold)) {
		let miss = 0;
		for (const ch of lab.cards + lab.scan) if (!face.map.has(ch.codePointAt(0))) miss++;
		expect(miss === (lab.cards + lab.scan).length, code + " arrange glyphs are absent from " + face.name + " (" + miss + ")");
	}
	for (const scale of SCALES) {
		const sz = drawnSize(11, scale);
		function widthOf(s) { return emInk(s, sz).w; }
		for (const W of WIDTHS) check(code + "/game-face/" + scale + "/" + W, W, lab, widthOf);
	}
}

if (failed) {
	console.error("\n" + failed + " failed, " + passed + " passed");
	process.exit(1);
}
console.log(passed + " passed");
