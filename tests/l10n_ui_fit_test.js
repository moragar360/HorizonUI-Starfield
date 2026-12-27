// HUD, F11, and Arrange fit check for all 10 shipped languages.
// Measures the live slots at TextScale 1.0 and 1.15. English copy and locked
// Vitals / Affliction sizes stay unchanged. A translation may be shorter than
// English; it must not clip a slot that English still fits.
// Run: node tests/l10n_ui_fit_test.js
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

function isCjk(ch) {
	const c = ch.codePointAt(0);
	return (c >= 0x2E80 && c <= 0x9FFF) || (c >= 0x3040 && c <= 0x30FF) || (c >= 0xFF00 && c <= 0xFFEF);
}
function hasCjk(s) {
	for (const ch of String(s)) if (isCjk(ch)) return true;
	return false;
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
function f11Sz(design, ts) {
	const t = Math.max(0.9, Math.min(1.15, ts));
	let sz = Math.max(9, Math.round(design * t));
	const minPx = Math.round(design);
	if (minPx > sz) sz = minPx;
	return sz;
}
function hudS(design, ts) {
	const t = Math.max(0.9, Math.min(1.15, ts));
	let sz = Math.round(design * t);
	if (13 > sz) sz = 13;
	return sz;
}
function vitSz(ts) { return Math.max(9, Math.round(13 * ts)); }
function slug(s) {
	let o = "", prev = false;
	for (let i = 0; i < s.length && o.length < 48; i++) {
		const code = s.charCodeAt(i);
		const ok = (code >= 48 && code <= 57) || (code >= 65 && code <= 90) || (code >= 97 && code <= 122);
		if (ok) { o += s.charAt(i).toLowerCase(); prev = false; }
		else if (o.length && !prev) { o += "_"; prev = true; }
	}
	if (o.endsWith("_")) o = o.slice(0, -1);
	return o;
}
function flatten(obj, prefix, out) {
	if (obj == null || typeof obj !== "object" || Array.isArray(obj)) {
		if (prefix) out[prefix] = obj;
		return;
	}
	for (const k of Object.keys(obj)) {
		if (k === "_meta") continue;
		flatten(obj[k], prefix ? prefix + "." + k : k, out);
	}
}
function lookup(table, en) {
	if (table[en]) return table[en];
	const sl = slug(en);
	const pfx = ["settings.ui.", "settings.chrome.", "settings.language.", "settings.tabs.", "hud.hud_label.", "hud.option.", "hud.help.", "hud."];
	for (const p of pfx) if (table[p + sl]) return table[p + sl];
	return en;
}
function shown(lang, s) {
	return (lang === "ja" || lang === "zh-cn" || hasCjk(s)) ? String(s) : String(s).toUpperCase();
}

const en = JSON.parse(fs.readFileSync(path.join(locDir, "en.json"), "utf8"));
expect(en.hud.hud_label.health === "HEALTH", "English HUD HEALTH stays HEALTH");
expect(en.hud.hud_label.oxygen === "OXYGEN", "English HUD OXYGEN stays OXYGEN");
expect(en.hud.hud_label.boost === "BOOST", "English HUD BOOST stays BOOST");
expect(en.hud.arrange.sample_scan === "sample layout, not a live scan", "English arrange sample line stays unchanged");
expect(en.hud.hud_label.reset === "RESET", "English RESET stays RESET");
expect(en.hud.hud_label.save === "SAVE", "English SAVE stays SAVE");

const hud = fs.readFileSync(path.join(root, "actionscript", "horizon_block.as"), "utf8");
const draw = fs.readFileSync(path.join(root, "actionscript", "hz51_draw.as"), "utf8");
expect(/r\.t == "z" \? HZ51_Z_RESERVE : \(r\.t == "b" \? HZ51_SW_W \+ 22 : 220\)/.test(draw)
	&& /r\.t == "z" \? HZ51_Z_RESERVE : \(r\.t == "b" \? HZ51_SW_W \+ 22 : 220\)/.test(hud),
	"toggle rows reserve the 42 px switch instead of the old 220 px column");
expect(/hzT\(p,this\.hzLt\(i == 0 \? "HEALTH" : "OXYGEN"\),50,y \+ 9,150,13,"sb","acc",2\)/.test(hud),
	"HUD vitals HEALTH / OXYGEN keep the locked 13 px size and 150 px slot");
expect(!/ENTER_FRAME|setInterval|new Timer/.test(draw.slice(draw.indexOf("private function hz51DrawList"), draw.indexOf("private function hz51DrawList") + 2500)),
	"F11 row draw stays on the existing path");

const tables = {};
const raw = {};
for (const lang of langs) {
	const buf = fs.readFileSync(path.join(locDir, lang + ".json"));
	expect(!(buf[0] === 0xEF && buf[1] === 0xBB && buf[2] === 0xBF), lang + " JSON is UTF-8 without BOM");
	raw[lang] = JSON.parse(buf.toString("utf8"));
	const flat = {};
	flatten(raw[lang], "", flat);
	tables[lang] = flat;
}
const enKeys = Object.keys(tables.en).sort();
for (const lang of langs) {
	const keys = Object.keys(tables[lang]).sort();
	expect(keys.length === enKeys.length && keys.every((k, i) => k === enKeys[i]), lang + " keeps 100% key parity with English");
}

const insert = fs.readFileSync(path.join(root, "actionscript", "hz51_insert.as"), "utf8");
const src = insert + "\n" + hud + "\n" + draw;
const rows = [];
src.replace(/\{[^{}]*"l"\s*:\s*"([^"]+)"[^{}]*"t"\s*:\s*"([^"]+)"[^{}]*\}/g, (m, l, t) => { rows.push({ l, t }); return m; });
src.replace(/\{[^{}]*"t"\s*:\s*"([^"]+)"[^{}]*"l"\s*:\s*"([^"]+)"[^{}]*\}/g, (m, t, l) => { rows.push({ l, t }); return m; });
const sides = [];
insert.replace(/"s"\s*:\s*"([^"]+)"/g, (_, v) => { sides.push(v); return ""; });
const sideLabs = [];
insert.replace(/"l"\s*:\s*"([^"]+)"\s*,\s*"s"\s*:/g, (_, v) => { sideLabs.push(v); return ""; });

for (const lang of langs) {
	const j = raw[lang];
	const cjk = lang === "ja" || lang === "zh-cn";
	for (const ts of [1, 1.15]) {
		const vit = vitSz(ts);
		for (const key of ["health", "oxygen", "boost"]) {
			const lab = shown(lang, j.hud.hud_label[key] || j.hud[key]);
			expect(textW(lab, vit, cjk ? 0 : 2) <= 150, lang + " ts" + ts + ": HUD " + key + " '" + lab + "' fits the 150 px vitals slot");
		}
		const ow = shown(lang, j.hud.hud_label.overweight);
		expect(textW(ow, Math.max(9, Math.round(11 * ts)), cjk ? 0 : 1.6) <= 160,
			lang + " ts" + ts + ": OVERWEIGHT fits the character card");
		for (const key of ["hidden", "detected", "caution", "evading", "danger"]) {
			const lab = shown(lang, j.hud.stealth[key]);
			expect(textW(lab, Math.max(9, Math.round(14 * ts)), cjk ? 0 : 1.8) <= 160,
				lang + " ts" + ts + ": stealth " + key + " fits");
		}
		const sample = j.hud.arrange.sample_scan;
		expect(textW(sample, hudS(13, ts), 0.4) <= 238,
			lang + " ts" + ts + ": arrange sample line fits the 270 px card mock");
		for (const key of ["RESET", "SAVE", "OK", "CANCEL"]) {
			const lab = lookup(tables[lang], key);
			expect(textW(lab, hudS(13, ts), 0) <= 88, lang + " ts" + ts + ": arrange " + key + " '" + lab + "' fits the 88 px button");
		}
		const hint = tables[lang]["hud.arrange.hint"];
		const scanHint = tables[lang]["hud.arrange.scan_hint"];
		const scopeHint = tables[lang]["hud.arrange.scope_hint"];
		expect(textW(hint, hudS(13, ts), 0.4) <= 580 - 42, lang + " ts" + ts + ": arrange cards hint fits");
		expect(textW(scanHint, hudS(13, ts), 0.4) <= 720 - 42, lang + " ts" + ts + ": arrange scanner hint fits");
		expect(textW(scopeHint, hudS(13, ts), 0.4) <= 580 - 42, lang + " ts" + ts + ": arrange scope hint fits");

		const subSz = f11Sz(10, ts);
		for (const enSide of sides) {
			const loc = lookup(tables[lang], enSide);
			const w = textW(loc, subSz, (cjk || hasCjk(loc)) ? 0 : 0.1);
			if (lang === "en") continue;
			expect(w <= 224.4, lang + " ts" + ts + ": sidebar subtitle fits 224 px [" + loc + "]");
		}
		const labSz = f11Sz(11, ts);
		for (const enLab of sideLabs) {
			const loc = lookup(tables[lang], enLab);
			const enW = textW(enLab, labSz, 0.8);
			if (enW > 224.4) continue;
			const w = textW(loc, labSz, (cjk || hasCjk(loc)) ? 0 : 0.8);
			expect(w <= 224.4, lang + " ts" + ts + ": sidebar label fits 224 px [" + loc + "]");
		}

		const rowSz = f11Sz(12, ts);
		for (const win of [1000, 1260]) {
			const boxW = win === 1000 ? 522 : 782;
			const seen = new Set();
			for (const r of rows) {
				const id = r.l + "|" + r.t;
				if (seen.has(id)) continue;
				seen.add(id);
				const loc = lookup(tables[lang], r.l);
				const enW = textW(r.l, rowSz, 0.8);
				const w = textW(loc, rowSz, (cjk || hasCjk(loc)) ? 0 : 0.8);
				const reserve = r.t === "z" ? 320 : (r.t === "b" ? 64 : 220);
				const labW = Math.max(80, boxW - reserve);
				if (enW > labW + 0.4) continue;
				expect(w <= labW + 0.4, lang + " ts" + ts + " F11 " + win + " " + r.t + ": '" + loc + "' fits " + labW.toFixed(0) + " px");
			}
		}
	}
}

if (failed) {
	console.error("\n" + failed + " failed, " + passed + " passed");
	process.exit(1);
}
console.log("\n" + passed + " passed");
