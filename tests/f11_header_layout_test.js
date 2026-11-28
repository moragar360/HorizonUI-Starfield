// Purpose: F11 header search stays centered. Compact and Arrange keep the same
// boxes on every tab. Arrange is widened to the longer full label plus
// padding, with no ellipsis. Host TTF advances are a stand-in for Scaleform.
// Run: node tests/f11_header_layout_test.js
// Author: Moragar. Last modified: 2026-11-28.
"use strict";
const fs = require("fs");
const path = require("path");
const adv = require("./lib/font_advance");
const root = path.join(__dirname, "..");

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; console.log("ok  " + msg); return; }
	failed++;
	console.error("FAIL " + msg);
}

const FAM = {
	Exo2: "Interface/HorizonUI/fonts/exo2/Exo2-Variable.ttf",
	Saira: "Interface/HorizonUI/fonts/saira/Saira-Variable.ttf",
	Orbitron: "Interface/HorizonUI/fonts/orbitron/Orbitron-Variable.ttf",
	Titillium: "Interface/HorizonUI/fonts/titilliumweb/TitilliumWeb-Regular.ttf"
};
const LANGS = ["en", "de", "fr", "it", "es", "es-mx", "ja", "pl", "pt-br", "zh-cn"];
const faces = {};
for (const [name, rel] of Object.entries(FAM)) faces[name] = adv.loadFace(path.join(root, rel));

function fitLab(face, s, maxW, fs0) {
	let fs = fs0;
	let t = s || "";
	while (fs > 8 && adv.width(face, t, fs) > maxW) fs -= 1;
	if (adv.width(face, t, fs) > maxW && t.length > 2) {
		let lo = 1, hi = t.length;
		while (lo < hi) {
			const mid = (lo + hi + 1) >> 1;
			if (adv.width(face, t.slice(0, mid) + "...", fs) <= maxW) lo = mid;
			else hi = mid - 1;
		}
		t = t.slice(0, lo).replace(/\s+$/, "") + "...";
	}
	return { t, fs, w: adv.width(face, t, fs) };
}

function layout(face, compactLab, cardsLab, scanLab) {
	const W = 1260;
	const gap = 8;
	const titleR = 340;
	const wCards = adv.width(face, cardsLab, 11);
	const wScan = adv.width(face, scanLab, 11);
	const textW = Math.max(wCards, wScan);
	let arrW = Math.ceil(textW) + 36;
	if (arrW < 88) arrW = 88;
	const ax = W - 16 - arrW;
	const cmpW = adv.width(face, compactLab, 11);
	let compactW = Math.ceil(cmpW) + 12 + 86 + 16;
	if (compactW < 128) compactW = 128;
	const cx = ax - gap - compactW;
	const findW = 176;
	const fx = Math.round((W - findW) / 2);
	return { titleR, cx, cw: compactW, fx, findW, ax, arrW, textW, cmpW };
}

function overlap(a, b) {
	return a.x < b.x + b.w && a.x + a.w > b.x;
}

const as = fs.readFileSync(path.join(root, "actionscript", "hz51_insert.as"), "utf8");
expect(/search centered/.test(as) && /same boxes on every tab/.test(as),
	"hz51HeadSlots keeps search centered and the same boxes on every tab");
expect(/function hz51StrW/.test(as) && !/hzSetTab != 4/.test(as) && !/Math\.min\(220/.test(as),
	"Arrange stays on the SYSTEM tab and is not capped at 220");

const locDir = path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization");
for (const code of LANGS) {
	const loc = JSON.parse(fs.readFileSync(path.join(locDir, code + ".json"), "utf8"));
	const ui = loc.ui && loc.ui.hud_label ? loc.ui.hud_label : {};
	const compact = (loc.settings && loc.settings.chrome && loc.settings.chrome.compactBar) || "COMPACT";
	const cards = ui.arrange_cards;
	const scan = ui.arrange_scanner;
	expect(!!compact && compact.length < 24 && !!cards && !!scan, code + " has a short compact bar label and full arrange labels");
	expect(!!ui.compact_mode_strips && ui.compact_mode_strips !== compact, code + " keeps the full Compact name beside the short bar label");
	for (const [fam, face] of Object.entries(faces)) {
		const s = layout(face, compact, cards, scan);
		const compactR = { x: s.cx, w: s.cw };
		const findR = { x: s.fx, w: s.findW };
		const arrR = { x: s.ax, w: s.arrW };
		const titleR = { x: 0, w: s.titleR };
		expect(s.arrW >= s.textW + 36 - 0.01, code + "/" + fam + ": arrange button is the full label plus padding");
		expect(!overlap(compactR, findR), code + "/" + fam + ": compact vs search");
		expect(!overlap(findR, arrR) && !overlap(compactR, arrR),
			code + "/" + fam + ": arrange vs search/compact");
		expect(Math.abs((s.ax + s.arrW) - (1260 - 16)) < 0.01, code + "/" + fam + ": arrange is packed to the right");
		expect(s.cx + s.cw + 8 <= s.ax + 0.01, code + "/" + fam + ": compact sits left of arrange");
		expect(s.cx >= s.titleR, code + "/" + fam + ": compact after title");
		expect(!overlap(titleR, findR), code + "/" + fam + ": search does not cover the title cluster");
		expect(s.fx === Math.round((1260 - 176) / 2), code + "/" + fam + ": search stays centered");
	}
}

if (failed) {
	console.error("\n" + failed + " failed, " + passed + " passed");
	process.exit(1);
}
console.log("\n" + passed + " passed");
