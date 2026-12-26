// Scanner card / vitals fit check for all 10 shipped languages.
// Catches BIOSCAN left-to-find, biome, person-note, and compact vitals labels
// that would clip or collide at the locked Horizon sizes.
// Run: node tests/l10n_scanner_fit_test.js
// Author: Moragar. Last modified: 2026-12-26.
"use strict";

const fs = require("fs");
const path = require("path");
const { loadFace, width } = require("./lib/font_advance");

const root = path.join(__dirname, "..");
const locDir = path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization");
const langs = ["en", "de", "fr", "es", "es-mx", "it", "ja", "pl", "pt-br", "zh-cn"];
const face = loadFace(path.join(root, "Interface", "HorizonUI", "fonts", "exo2", "Exo2-Variable.ttf"));

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; console.log("ok  " + msg); return; }
	failed++;
	console.error("FAIL " + msg);
}

function ls(size, tr) { return Math.round(size * tr * 10) / 10; }
function isCjk(ch) {
	const c = ch.codePointAt(0);
	return (c >= 0x2E80 && c <= 0x9FFF) || (c >= 0x3040 && c <= 0x30FF) || (c >= 0xFF00 && c <= 0xFFEF);
}
function textW(text, size, tr) {
	const tracking = ls(size, tr);
	let w = 0;
	const chars = [...String(text)];
	for (let i = 0; i < chars.length; i++) {
		const ch = chars[i];
		w += isCjk(ch) ? size : width(face, ch, size);
		if (i > 0 && tracking) w += tracking;
	}
	return w;
}
function vitalsLabW(text, size) {
	// hzSText role "lbl" uses letterSpacing 0.4, not em tracking.
	return textW(text, size, 0) + Math.max(0, [...String(text)].length - 1) * 0.4;
}
function up(s) { return String(s).toUpperCase(); }

const en = JSON.parse(fs.readFileSync(path.join(locDir, "en.json"), "utf8"));
expect(en.scan.hud_label.health === "HEALTH", "English scanner HEALTH stays HEALTH");
expect(en.scan.hud_label.boost === "BOOST", "English scanner BOOST stays BOOST");
expect(en.scan.hud_label.fauna_left === "FAUNA LEFT", "English FAUNA LEFT stays FAUNA LEFT");
expect(en.scan.hud_label.flora_left === "FLORA LEFT", "English FLORA LEFT stays FLORA LEFT");
expect(en.scan.hud_label.still_some_to_find_here === "still some to find here", "English biome line stays still some to find here");
expect(en.scan.hud_label.no_bounty === "No bounty", "English No bounty stays No bounty");
expect(en.scan.hud_label.no_social_skill_to_use === "no social skill to use", "English social-skill note stays no social skill to use");
expect(en.hud.hud_label.health === "HEALTH", "English HUD HEALTH stays HEALTH");
expect(en.scan.hud_label.scan_range === "SCAN RANGE", "English SCAN RANGE stays SCAN RANGE");
expect(en.scan.hud_label.trait_sites === "TRAIT SITES", "English TRAIT SITES stays TRAIT SITES");
expect(en.scan.hud_label.scanned === "SCANNED", "English SCANNED stays SCANNED");
expect(en.scan.hud_label.bounty_accepted === "BOUNTY ACCEPTED", "English BOUNTY ACCEPTED stays BOUNTY ACCEPTED");
expect(en.scan.hud_label.uncommon === "UNCOMMON", "English UNCOMMON stays UNCOMMON");

const hud = fs.readFileSync(path.join(root, "actionscript", "horizon_block.as"), "utf8");
const scan = fs.readFileSync(path.join(root, "actionscript", "scanner", "hzs_block.as"), "utf8");
expect(/scan\.hud_label\./.test(hud) && /lw = 58/.test(hud) && /vw = 44/.test(hud),
	"compact scanner vitals read scan.hud_label and split the 100 px pill into label / percent");
expect(/leftWrap/.test(scan) && /wrapNote/.test(scan),
	"BIOSCAN left-to-find and the person note can wrap instead of clipping");
expect(!/ENTER_FRAME|setInterval|new Timer/.test(scan.slice(scan.indexOf("private function hzsDBio"), scan.indexOf("private function hzsDBioC"))),
	"BIOSCAN wrap stays on the existing draw path");
expect(/Math\.min\(140,col\)/.test(scan) && /Math\.min\(140,col\)/.test(hud),
	"rarity column can grow to 140 so long localized rarity words stay readable");
expect(/bMax/.test(scan) && /BOUNTY ACCEPTED/.test(scan) && /bMax/.test(hud),
	"BOUNTY ACCEPTED is capped before the amount so a long translation cannot collide");

const IW = 362;          // HZS_CW 400 - pad 18 - x0 20
const BIOME_MAX = IW - 88;
const NOTE_GAP = 16;
const VIT_PILL = 100;
const VIT_LAB = 58;
const VIT_VAL = 44;
const COND_COL = IW / 2 - 8;

for (const lang of langs) {
	const j = JSON.parse(fs.readFileSync(path.join(locDir, lang + ".json"), "utf8"));
	const sl = j.scan.hud_label;
	const cjk = lang === "ja" || lang === "zh-cn";
	const fauna = cjk ? sl.fauna_left : up(sl.fauna_left);
	const flora = cjk ? sl.flora_left : up(sl.flora_left);
	const left = "9 " + fauna + "  ·  8 " + flora;
	const leftW = textW(left, 13, 0.1);
	expect(leftW <= IW, lang + ": BIOSCAN left-to-find fits one line (" + leftW.toFixed(1) + " <= " + IW + ") [" + left + "]");

	const biome = cjk ? sl.still_some_to_find_here : up(sl.still_some_to_find_here);
	const biomeW = textW(biome, 13, 0.02);
	expect(biomeW <= BIOME_MAX, lang + ": biome still-to-find fits beside FLORA (" + biomeW.toFixed(1) + " <= " + BIOME_MAX + ")");

	const allFound = cjk ? sl.all_fauna_and_flora_found : up(sl.all_fauna_and_flora_found);
	expect(textW(allFound, 13, 0.1) <= IW, lang + ": ALL FAUNA AND FLORA FOUND fits the BIOSCAN card");

	const person = cjk ? sl.person : up(sl.person);
	const note = (cjk ? sl.no_bounty : up(sl.no_bounty)) + "  ·  " + (cjk ? sl.no_social_skill_to_use : up(sl.no_social_skill_to_use));
	const personW = textW(person, 13, 0.1);
	const noteMax = Math.max(72, IW - personW - NOTE_GAP);
	const noteW = textW(note, 13, 0.02);
	expect(noteW <= noteMax, lang + ": person note fits beside PERSON (" + noteW.toFixed(1) + " <= " + noteMax.toFixed(1) + ") [" + note + "]");

	for (const size of [13, 15]) {
		const hp = sl.health;
		const o2 = sl.o2;
		const bo = sl.boost;
		const valW = textW("100%", size, 0);
		expect(valW <= VIT_VAL, lang + ": 100% fits the compact percent slot at " + size + " px");
		for (const [name, lab] of [["health", hp], ["o2", o2], ["boost", bo]]) {
			const lw = vitalsLabW(lab, size);
			expect(lw <= VIT_LAB, lang + ": scanner vitals " + name + " '" + lab + "' fits the 58 px label slot at " + size + " px (" + lw.toFixed(1) + ")");
			expect(lw + valW + 4 <= VIT_PILL, lang + ": scanner vitals " + name + " '" + lab + "' does not collide with 100% at " + size + " px");
		}
	}

	const range = cjk ? sl.scan_range : up(sl.scan_range);
	expect(textW(range, 13, 0.1) <= COND_COL, lang + ": SCAN RANGE label fits the conditions column");
	const cond = cjk ? sl.conditions : up(sl.conditions);
	expect(textW(cond, 13, 0.14) <= IW, lang + ": CONDITIONS header fits the planet card");
	const sigHead = (cjk ? sl.signals : up(sl.signals)) + "  " + "16 " + (cjk ? sl.in_range : up(sl.in_range));
	expect(textW(cjk ? sl.signals : up(sl.signals), 13, 0.14) + 20 + textW("16 " + (cjk ? sl.in_range : up(sl.in_range)), 13, 0.06) <= IW,
		lang + ": SIGNALS header plus IN RANGE fits the card [" + sigHead + "]");

	// TextScale 1.15 uses hzsFs, so the same slots must be remeasured at the larger size.
	for (const ts of [1, 1.15]) {
		const s13 = Math.max(13, Math.round(13 * ts * 10) / 10);
		const s14 = Math.max(13, Math.round(14 * ts * 10) / 10);
		const rangeS = cjk ? sl.scan_range : up(sl.scan_range);
		expect(textW(rangeS, s13, 0.1) <= COND_COL,
			lang + " ts" + ts + ": SCAN RANGE fits the conditions column");
		const sites = cjk ? sl.trait_sites : up(sl.trait_sites);
		const remain = 400 - 18 - (20 + 236);
		expect(textW(sites, s13, 0.1) <= remain,
			lang + " ts" + ts + ": TRAIT SITES fits beside six trait tiles");
		const scanned = "3 / 6 " + (cjk ? sl.scanned : up(sl.scanned));
		expect(textW(scanned, s14, 0.04) <= remain,
			lang + " ts" + ts + ": scanned count fits beside six trait tiles [" + scanned + "]");
		const bounty = cjk ? sl.bounty_accepted : up(sl.bounty_accepted);
		const amtW = textW("12,000", s14, 0.04);
		expect(textW(bounty, s14, 0.12) + 12 + amtW <= IW,
			lang + " ts" + ts + ": BOUNTY ACCEPTED fits beside a typical amount");
		const unc = cjk ? sl.uncommon : up(sl.uncommon);
		const uw = textW(unc, s13, 0.08);
		const col = Math.min(140, Math.max(96, Math.ceil(uw) + 10));
		expect(uw <= col - 6, lang + " ts" + ts + ": UNCOMMON '" + unc + "' fits the rarity column");
		for (const key of ["planet", "survey", "conditions", "signals", "person", "ship", "flora", "fauna", "resource"]) {
			if (!sl[key]) continue;
			const lab = cjk ? sl[key] : up(sl[key]);
			expect(textW(lab, s13, 0.1) <= IW, lang + " ts" + ts + ": " + key + " fits the scanner card");
		}
	}
}

if (failed) {
	console.error("\n" + failed + " failed, " + passed + " passed");
	process.exit(1);
}
console.log("\n" + passed + " passed");
