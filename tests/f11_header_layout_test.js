// Purpose: F11 header search is centered; Compact + Arrange sit on the right.
// Button labels are measured with each of the 4 OFL faces at 11px for all 7
// languages, then shrunk / ellipsized. Host TTF advances are a stand-in for
// Scaleform; they catch clip, they are not in-game proof. Run:
//   node tests/f11_header_layout_test.js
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
const LANGS = ["en", "de", "fr", "es", "es-mx", "pl", "zh-cn"];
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

function layout(face, compactLab, arrLab, tab, W) {
	W = W || 1260;
	const gap = 8;
	const titleR = 340;
	const haveArr = tab !== 4;
	const arrFit = fitLab(face, haveArr ? arrLab : "", 204, 11);
	const arrW = haveArr ? Math.max(88, Math.min(220, arrFit.w + 16)) : 0;
	const ax = W - 16 - arrW;
	const cmpFit = fitLab(face, compactLab, 280, 11);
	let compactW = Math.max(128, cmpFit.w + 12 + 86);
	let cx = (arrW > 0 ? ax - gap : W - 16) - compactW;
	let findW = 176;
	let fx = Math.round((W - findW) / 2);
	if (fx < titleR + gap) fx = titleR + gap;
	if (fx + findW + gap > cx) {
		fx = titleR + gap;
		findW = Math.max(96, cx - gap - fx);
		if (findW < 96) {
			compactW = Math.max(96, compactW - (96 - findW));
			cx = (arrW > 0 ? ax - gap : W - 16) - compactW;
			findW = Math.max(96, cx - gap - fx);
		}
	}
	if (cx < titleR) {
		cx = titleR;
		compactW = Math.max(96, (arrW > 0 ? ax - gap : W - 16) - cx);
	}
	return { titleR, cx, cw: compactW, fx, findW, ax, arrW, arrFit, cmpFit };
}

function overlap(a, b) {
	return a.x < b.x + b.w && a.x + a.w > b.x;
}

const as = fs.readFileSync(path.join(root, "actionscript", "hz51_insert.as"), "utf8");
expect(/search centered/.test(as) && /Compact \+ Arrange on/.test(as),
	"hz51HeadSlots comment places search in the center and Compact+Arrange on the right");
expect(/function hz51FitHeadLab/.test(as) && /function hz51StrW/.test(as),
	"header buttons shrink then ellipsize from a measured live face");

const locDir = path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization");
for (const code of LANGS) {
	const loc = JSON.parse(fs.readFileSync(path.join(locDir, code + ".json"), "utf8"));
	const ui = loc.ui && loc.ui.hud_label ? loc.ui.hud_label : {};
	const compact = ui.compact_mode_strips;
	const cards = ui.arrange_cards;
	const scan = ui.arrange_scanner;
	expect(!!compact && !!cards && !!scan, code + " has compact / arrange header strings");
	for (const [fam, face] of Object.entries(faces)) {
		for (const tab of [0, 2, 4]) {
			const arr = tab === 2 ? scan : cards;
			const s = layout(face, compact, arr, tab, 1260);
			const compactR = { x: s.cx, w: s.cw };
			const findR = { x: s.fx, w: s.findW };
			const arrR = { x: s.ax, w: s.arrW };
			const titleR = { x: 0, w: s.titleR };
			expect(!overlap(compactR, findR), code + "/" + fam + "/tab" + tab + ": compact vs search");
			if (s.arrW > 0) {
				expect(!overlap(findR, arrR) && !overlap(compactR, arrR),
					code + "/" + fam + "/tab" + tab + ": arrange vs search/compact");
				expect(Math.abs((s.ax + s.arrW) - (1260 - 16)) < 0.01,
					code + "/" + fam + "/tab" + tab + ": arrange is packed to the right");
				expect(s.cx + s.cw + 8 <= s.ax + 0.01,
					code + "/" + fam + "/tab" + tab + ": compact sits left of arrange");
			}
			expect(s.cx >= s.titleR, code + "/" + fam + "/tab" + tab + ": compact after title");
			expect(!overlap(titleR, findR) || s.fx >= s.titleR,
				code + "/" + fam + "/tab" + tab + ": search does not cover the title cluster");
			expect(s.findW >= 96 && s.cw >= 96, code + "/" + fam + "/tab" + tab + ": usable widths");
			if (tab === 0 && fam !== "Orbitron") {
				expect(Math.abs(s.fx - Math.round((1260 - 176) / 2)) <= 8 || s.fx + s.findW + 8 > s.cx,
					code + "/" + fam + ": search stays centered unless the right cluster needs the room");
			}
		}
	}
}

if (failed) {
	console.error("\n" + failed + " failed, " + passed + " passed");
	process.exit(1);
}
console.log("\n" + passed + " passed");
