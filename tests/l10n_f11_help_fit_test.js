// F11 row help fit for all 10 shipped languages.
// Measures every settings.note / settings.line help string against the real
// row width, including rows that have a slider, dropdown, toggle, or z-control.
// A string may wrap to two lines. Anything longer must end with a clean ellipsis.
// Run: node tests/l10n_f11_help_fit_test.js
// Author: Moragar. Last modified: 2026-12-29.
"use strict";

const fs = require("fs");
const path = require("path");
const { loadFace, width } = require("./lib/font_advance");

const root = path.join(__dirname, "..");
const locDir = path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization");
const langs = ["en", "de", "fr", "it", "es", "es-mx", "ja", "pl", "pt-br", "zh-cn"];
const face = loadFace(path.join(root, "Interface", "HorizonUI", "fonts", "exo2", "Exo2-Variable.ttf"));

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; return; }
	failed++;
	console.error("FAIL " + msg);
}

function isCjk(ch) {
	const c = ch.codePointAt(0);
	return (c >= 0x2E80 && c <= 0x9FFF) || (c >= 0x3040 && c <= 0x30FF) || (c >= 0xFF00 && c <= 0xFFEF);
}
function textW(text, size, tr) {
	const chars = [...String(text)];
	let w = 0;
	for (let i = 0; i < chars.length; i++) {
		w += isCjk(chars[i]) ? size : width(face, chars[i], size);
		if (i > 0 && tr) w += tr;
	}
	return w;
}
function helpW(boxW, t) {
	let reserve = 220;
	if (t === "z") reserve = 320;
	else if (t === "b") reserve = 64;
	else if (t === "r" || t === "q" || t === "l" || t === "c" || t === "a" || t === "p" || t === "h" || t === "x") reserve = 304;
	return Math.max(80, boxW - reserve);
}
function wrapLines(text, maxW, size, tr) {
	const words = String(text).split(" ");
	let lines = 1, cur = 0;
	const spaceW = textW(" ", size, tr);
	for (const word of words) {
		const ww = textW(word, size, tr);
		if (ww > maxW + 0.5) {
			if (cur > 0) { lines++; cur = 0; }
			for (const ch of word) {
				const cw = textW(ch, size, tr);
				if (cur > 0 && cur + cw > maxW + 0.5) { lines++; cur = 0; }
				cur += cw;
			}
		} else if (cur <= 0) cur = ww;
		else if (cur + spaceW + ww > maxW + 0.5) { lines++; cur = ww; }
		else cur += spaceW + ww;
	}
	return Math.max(1, lines);
}
function helpFit(s, labW, size, tr) {
	const lines = wrapLines(s, labW, size, tr);
	if (lines <= 2) return { t: s, lines };
	let cut = s;
	while (cut.length > 1) {
		cut = cut.slice(0, -1).replace(/\s+$/, "");
		if (wrapLines(cut + "\u2026", labW, size, tr) <= 2) return { t: cut + "\u2026", lines: 2 };
	}
	return { t: "\u2026", lines: 1 };
}

const hud = fs.readFileSync(path.join(root, "actionscript", "horizon_block.as"), "utf8");
const draw = fs.readFileSync(path.join(root, "actionscript", "hz51_draw.as"), "utf8");
const insert = fs.readFileSync(path.join(root, "actionscript", "hz51_insert.as"), "utf8");
expect(/ht2\.text = shown/.test(draw) && /ht2\.text = shown/.test(hud), "row help reassigns text after wrap, same as Setting Details");
expect(/hz51HelpFitRow/.test(draw) && /hz51HelpRowH/.test(draw) && /hz51HelpW/.test(insert), "row help uses the shared fit and row-height helpers");
expect(/\\u2026/.test(insert) && /\\u2026/.test(hud), "overflow help ends with a clean ellipsis");
expect(!/hzFitText\(ht2/.test(draw), "row help does not chop with hzFitText");

function rowTypes(src) {
	const out = {};
	src.replace(/\{[^{}]*"k"\s*:\s*"([^"]+)"[^{}]*"t"\s*:\s*"([^"]+)"[^{}]*\}/g, (_, k, t) => { out[k] = t; return _; });
	src.replace(/\{[^{}]*"t"\s*:\s*"([^"]+)"[^{}]*"k"\s*:\s*"([^"]+)"[^{}]*\}/g, (_, t, k) => { if (!out[k]) out[k] = t; return _; });
	return out;
}
const types = Object.assign(rowTypes(insert), rowTypes(hud));

const reported = ["QuickMenuExtEmptySlots", "QuickMenuExtPanelOpacity", "QuickMenuExtSlotScale", "QuickMenuSlotCount", "QuickMenuSlotsPerRow", "QuickMenuExtendedLayout", "QuickMenuExtended"];

for (const lang of langs) {
	const j = JSON.parse(fs.readFileSync(path.join(locDir, lang + ".json"), "utf8"));
	const cjk = lang === "ja" || lang === "zh-cn";
	const tr = cjk ? 0 : 0.1;
	const keys = new Set([...Object.keys(j.settings.note || {}), ...Object.keys(j.settings.line || {})]);
	for (const win of [1000, 1260]) {
		const boxW = win === 1000 ? 522 : 782;
		for (const k of keys) {
			const note = (j.settings.note && j.settings.note[k]) || (j.settings.line && j.settings.line[k]) || "";
			if (!note) continue;
			const t = types[k] || "n";
			const labW = helpW(boxW, t);
			const fit = helpFit(String(note), labW, 11, tr);
			const shownLines = wrapLines(fit.t, labW, 11, tr);
			expect(shownLines <= 2, lang + " win" + win + " " + k + " help fits in 2 lines at " + labW.toFixed(0) + " px");
			expect(fit.lines <= 2, lang + " win" + win + " " + k + " fit reports at most 2 lines");
			if (wrapLines(String(note), labW, 11, tr) > 2) {
				expect(fit.t.endsWith("\u2026"), lang + " win" + win + " " + k + " overflow ends with ellipsis");
			} else {
				expect(fit.t === String(note), lang + " win" + win + " " + k + " full help is kept when it fits in 2 lines");
			}
		}
		for (const k of reported) {
			const note = (j.settings.note && j.settings.note[k]) || (j.settings.line && j.settings.line[k]) || "";
			expect(note.length > 0, lang + " has help for reported row " + k);
		}
	}
}

if (failed) {
	console.error("\n" + failed + " failed, " + passed + " passed");
	process.exit(1);
}
console.log(passed + " passed");
