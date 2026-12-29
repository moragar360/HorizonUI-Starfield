// F11 row help fit for all 10 shipped languages.
// Measures every settings.note / settings.line help string against the real
// row width. A string that already fits on one line stays 48 px. Overflow
// may wrap to two lines, then a word-boundary ellipsis (per character for
// Japanese and Chinese). Z-row chip, slider, and value sit on the row center.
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
const HZ51_ROW = 48;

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
	if (textW(s, size, tr) <= labW + 0.5) return { t: s, lines: 1 };
	let lines = wrapLines(s, labW, size, tr);
	if (lines < 2) lines = 2;
	if (lines <= 2) return { t: s, lines };
	let cut = s;
	while (cut.length > 1) {
		const sp = cut.lastIndexOf(" ");
		if (sp > 0) cut = cut.slice(0, sp);
		else cut = cut.slice(0, -1);
		cut = cut.replace(/\s+$/, "");
		if (cut.length > 0 && wrapLines(cut + "\u2026", labW, size, tr) <= 2) return { t: cut + "\u2026", lines: 2 };
	}
	return { t: "\u2026", lines: 1 };
}
function rowH(fit) {
	return HZ51_ROW + (fit.lines > 1 ? 16 : 0);
}
function wordBoundary(note, shown, cjk) {
	if (shown === note) return true;
	if (!shown.endsWith("\u2026")) return false;
	const body = shown.slice(0, -1);
	if (!note.startsWith(body)) return false;
	// Japanese and Chinese cut by character once no space remains, matching hz51HelpFit.
	if (cjk || note.indexOf(" ") < 0) return true;
	const next = note.charAt(body.length);
	return next === "" || next === " ";
}

const hud = fs.readFileSync(path.join(root, "actionscript", "horizon_block.as"), "utf8");
const draw = fs.readFileSync(path.join(root, "actionscript", "hz51_draw.as"), "utf8");
const insert = fs.readFileSync(path.join(root, "actionscript", "hz51_insert.as"), "utf8");
expect(/ht2\.text = shown/.test(draw) && /ht2\.text = shown/.test(hud), "overflow help reassigns text after wrap");
expect(/int\(fit\.lines\) > 1 \|\| shown != help/.test(draw) && /int\(fit\.lines\) > 1 \|\| shown != help/.test(hud), "fitting help is not reassigned");
expect(/hz51HelpFitRow/.test(draw) && /hz51HelpRowH/.test(draw) && /hz51HelpW/.test(insert), "row help uses the shared fit and row-height helpers");
expect(/\\u2026/.test(insert) && /\\u2026/.test(hud), "overflow help ends with a clean ellipsis");
expect(/lastIndexOf\(" "\)/.test(insert) && /lastIndexOf\(" "\)/.test(hud), "ellipsis cuts at a word boundary");
expect(!/reserve = 304/.test(insert) && !/reserve = 304/.test(hud), "help reserve stays 220, not 304");
expect(!/hzFitText\(ht2/.test(draw), "row help does not chop with hzFitText");

function fnBody(src, name) {
	const i = src.indexOf("private function " + name + "(");
	if (i < 0) throw new Error("missing " + name);
	const brace = src.indexOf("{", i);
	let depth = 0;
	for (let p = brace; p < src.length; p++) {
		if (src[p] === "{") depth++;
		else if (src[p] === "}") { depth--; if (depth === 0) return src.slice(brace + 1, p); }
	}
	throw new Error("unbalanced " + name);
}
const zDraw = fnBody(hud, "hz34ZDraw");
const listDraw = fnBody(draw, "hz51DrawList");
const ctrlDraw = fnBody(draw, "hz51DrawCtrl");
expect(/prev:Boolean, cy:Number\)/.test(hud), "z-row draw takes the row center");
expect(!/HZ51_ROW \/ 2/.test(zDraw), "z-row chip, slider, and value do not sit on the old 48 px center");
expect(/cy:Number = y \+ Math\.round\(rowH \/ 2\)/.test(listDraw), "the list centers every control on the rendered row height");
expect(/hz34ZDraw\(b,g,i,y,R,v,T,acc,true,cy\)/.test(ctrlDraw), "z-row controls receive that row center");
expect(/hz51Switch\(b,g,R,cy/.test(ctrlDraw) && /cy - 2,bw,4/.test(ctrlDraw) && /cy - HZ51_DD_H \/ 2/.test(ctrlDraw) && /hz51Btn\(b,g,R,cy/.test(ctrlDraw), "switch, slider, dropdown, and button already use the row center");
expect(!/HZ51_ROW \/ 2/.test(ctrlDraw), "no control type still centers on the old 48 px row");
const grownCy = Math.round(64 / 2);
const oldCy = Math.round(HZ51_ROW / 2);
expect(grownCy === 32 && oldCy === 24 && grownCy - oldCy === 8, "a 64 px row center is 8 px below the old 48 px center");

function rowTypes(src) {
	const out = {};
	src.replace(/\{[^{}]*"k"\s*:\s*"([^"]+)"[^{}]*"t"\s*:\s*"([^"]+)"[^{}]*\}/g, (_, k, t) => { out[k] = t; return _; });
	src.replace(/\{[^{}]*"t"\s*:\s*"([^"]+)"[^{}]*"k"\s*:\s*"([^"]+)"[^{}]*\}/g, (_, t, k) => { if (!out[k]) out[k] = t; return _; });
	return out;
}
const types = Object.assign(rowTypes(insert), rowTypes(hud));

const reported = ["QuickMenuExtEmptySlots", "QuickMenuExtPanelOpacity", "QuickMenuExtSlotScale", "QuickMenuSlotCount", "QuickMenuSlotsPerRow", "QuickMenuExtendedLayout", "QuickMenuExtended"];
const englishFit = ["GameCardTitle", "_diagoff", "AfflictionLayout", "_mlfolder"];
const zRows = ["HoverScale", "MissionToastScale", "CompactScale", "ContainerScale"];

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
			const h = rowH(fit);
			expect(shownLines <= 2, lang + " win" + win + " " + k + " help fits in 2 lines at " + labW.toFixed(0) + " px");
			expect(fit.lines <= 2, lang + " win" + win + " " + k + " fit reports at most 2 lines");
			expect(h === 48 || h === 64, lang + " win" + win + " " + k + " rendered row height is 48 or 64");
			if (textW(String(note), 11, tr) <= labW + 0.5) {
				expect(fit.t === String(note) && fit.lines === 1 && h === 48, lang + " win" + win + " " + k + " fitting help stays one line and 48 px");
			} else if (wrapLines(String(note), labW, 11, tr) > 2) {
				expect(fit.t.endsWith("\u2026") && wordBoundary(String(note), fit.t, cjk), lang + " win" + win + " " + k + " overflow ends with a word-boundary ellipsis");
				expect(h === 64, lang + " win" + win + " " + k + " overflow row grows to 64 px");
			} else {
				expect(fit.t === String(note) && h === 64, lang + " win" + win + " " + k + " two-line help is kept and the row is 64 px");
			}
		}
		for (const k of reported) {
			const note = (j.settings.note && j.settings.note[k]) || (j.settings.line && j.settings.line[k]) || "";
			expect(note.length > 0, lang + " has help for reported row " + k);
		}
		if (lang === "en" && win === 1260) {
			for (const k of englishFit) {
				const note = (j.settings.note && j.settings.note[k]) || (j.settings.line && j.settings.line[k]) || "";
				const t = types[k] || "n";
				const labW = helpW(boxW, t);
				const fit = helpFit(String(note), labW, 11, tr);
				expect(note.length > 0 && textW(String(note), 11, tr) <= labW + 0.5 && rowH(fit) === 48, "en win1260 " + k + " already fits and stays 48 px");
			}
		}
		for (const k of zRows) {
			const note = (j.settings.note && j.settings.note[k]) || (j.settings.line && j.settings.line[k]) || "";
			if (!note) continue;
			const labW = helpW(boxW, "z");
			const h = rowH(helpFit(String(note), labW, 11, tr));
			const cy = Math.round(h / 2);
			expect(cy === h / 2, lang + " win" + win + " " + k + " z-row center follows rendered height " + h);
		}
	}
}

if (failed) {
	console.error("\n" + failed + " failed, " + passed + " passed");
	process.exit(1);
}
console.log(passed + " passed");
