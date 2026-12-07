// Purpose: build or check the compiled target-verb lists (the union of the
// English built-in words and hud.target_verb.* from every shipped language
// table). The HUD movie cannot read the other language files at runtime: the
// language payload carries only the one resolved table. These constants let a
// game-language prompt still match when Horizon's Language setting differs.
// Apostrophes are stored in the ASCII form; typographic ones are accepted at
// match time. Run from the repository root:
//   node tools/build_target_verbs.js          write the constant block
//   node tools/build_target_verbs.js --check  exit 1 when the block is stale
// Author: Moragar. Last modified: 2026-12-06.
"use strict";

const fs = require("fs");
const path = require("path");

const ROOT = path.join(__dirname, "..");
const AS_REL = "actionscript/horizon_block.as";
const LOC_REL = path.join("Data", "SFSE", "Plugins", "HorizonUI", "Localization");
const START = "// ---- generated target verbs (tools/build_target_verbs.js) ----";
const END = "// ---- end generated target verbs ----";
const KEYS = ["ship", "vehicle", "person", "box", "take", "terminal"];
const EN_CONST = {
	ship: "HZ_TG_CTX_SHIP",
	vehicle: "HZ_TG_CTX_VEHICLE",
	person: "HZ_TG_CTX_PERSON",
	box: "HZ_TG_CTX_BOX",
	take: "HZ_TG_CTX_TAKE",
	terminal: "HZ_TG_CTX_TERMINAL"
};
const OUT_CONST = {
	ship: "HZ_TG_VERB_SHIP",
	vehicle: "HZ_TG_VERB_VEHICLE",
	person: "HZ_TG_VERB_PERSON",
	box: "HZ_TG_VERB_BOX",
	take: "HZ_TG_VERB_TAKE",
	terminal: "HZ_TG_VERB_TERMINAL"
};
const LANGS = ["en", "de", "fr", "es", "es-mx", "it", "ja", "pl", "pt-br", "zh-cn"];

function apos(s) {
	s = String(s);
	if (s.indexOf("\u2019") >= 0) s = s.split("\u2019").join("'");
	if (s.indexOf("\u02BC") >= 0) s = s.split("\u02BC").join("'");
	return s;
}

function constString(src, name) {
	const m = src.match(new RegExp("const " + name + ":String = \"([^\"]*)\""));
	if (!m) return "";
	return JSON.parse("\"" + m[1] + "\"");
}

function add(out, raw) {
	let w = apos(String(raw).replace(/^\s+|\s+$/g, "").toUpperCase());
	if (w.length > 0 && out.indexOf("|" + w + "|") < 0) out += w + "|";
	return out;
}

function unionFrom(root, asSrc) {
	const result = {};
	for (const k of KEYS) {
		let out = apos(constString(asSrc, EN_CONST[k]) || "|");
		if (out.charAt(0) !== "|") out = "|" + out;
		if (out.charAt(out.length - 1) !== "|") out += "|";
		for (const lang of LANGS) {
			const j = JSON.parse(fs.readFileSync(path.join(root, LOC_REL, lang + ".json"), "utf8"));
			const loc = (j.hud && j.hud.target_verb && j.hud.target_verb[k]) || "";
			for (const part of String(loc).split("|")) out = add(out, part);
		}
		result[k] = out;
	}
	return result;
}

function asEscape(s) {
	let o = "";
	for (let i = 0; i < s.length; i++) {
		const c = s.charAt(i), n = s.charCodeAt(i);
		if (c === "\\") o += "\\\\";
		else if (c === "\"") o += "\\\"";
		else if (n >= 32 && n <= 126) o += c;
		else o += "\\u" + ("0000" + n.toString(16).toUpperCase()).slice(-4);
	}
	return o;
}

function render(u) {
	const lines = [
		"      " + START,
		"      // Union of the English lists and every shipped language table. Rebuilt by the tool;",
		"      // a test checks it stays in sync. Apostrophes are stored as the ASCII mark.",
		"      private static const " + OUT_CONST.ship + ":String = \"" + asEscape(u.ship) + "\";",
		"      private static const " + OUT_CONST.vehicle + ":String = \"" + asEscape(u.vehicle) + "\";",
		"      private static const " + OUT_CONST.person + ":String = \"" + asEscape(u.person) + "\";",
		"      private static const " + OUT_CONST.box + ":String = \"" + asEscape(u.box) + "\";",
		"      private static const " + OUT_CONST.take + ":String = \"" + asEscape(u.take) + "\";",
		"      private static const " + OUT_CONST.terminal + ":String = \"" + asEscape(u.terminal) + "\";",
		"      " + END
	];
	return lines.join("\n");
}

function extract(src) {
	const out = {};
	for (const k of KEYS) {
		out[k] = constString(src, OUT_CONST[k]);
		if (!out[k]) return null;
	}
	return out;
}

function same(a, b) {
	return KEYS.every((k) => a[k] === b[k]);
}

function apply(src, block) {
	const s = src.indexOf(START), e = src.indexOf(END);
	if (s >= 0 && e > s) {
		const lineStart = src.lastIndexOf("\n", s) + 1;
		const lineEnd = e + END.length;
		let next = lineEnd;
		if (src.charAt(next) === "\r") next++;
		if (src.charAt(next) === "\n") next++;
		return src.slice(0, lineStart) + block + "\n" + src.slice(next);
	}
	const needle = "private static const HZ_TG_CTX_TERMINAL:String = ";
	const i = src.indexOf(needle);
	if (i < 0) throw new Error("missing HZ_TG_CTX_TERMINAL");
	const end = src.indexOf("\n", i);
	return src.slice(0, end + 1) + block + "\n" + src.slice(end + 1);
}

function main() {
	const check = process.argv.indexOf("--check") >= 0;
	const asPath = path.join(ROOT, AS_REL);
	const src = fs.readFileSync(asPath, "utf8").replace(/\r\n/g, "\n");
	const live = unionFrom(ROOT, src);
	const block = render(live);
	if (check) {
		const got = extract(src);
		if (!got || !same(got, live)) {
			console.error("generated target verbs are stale; run node tools/build_target_verbs.js");
			process.exit(1);
		}
		const body = src.slice(src.indexOf(START), src.indexOf(END));
		if (/[^\n\x20-\x7E]/.test(body)) {
			console.error("generated target verb block is not ASCII");
			process.exit(1);
		}
		console.log("ok target verbs in sync");
		return;
	}
	const next = apply(src, block);
	if (next !== src) fs.writeFileSync(asPath, next);
	if (process.argv.indexOf("--check") < 0) console.log("wrote " + AS_REL);
}

if (require.main === module) main();

module.exports = { LANGS, KEYS, EN_CONST, OUT_CONST, START, END, apos, constString, unionFrom, render, extract, same, apply, AS_REL, ROOT };
