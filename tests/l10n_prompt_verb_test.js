// Leftover English loot-card prompt verbs localize from the shipped tables.
// Vanilla widget text wins when the game already translated it. English stays English.
// Run: node tests/l10n_prompt_verb_test.js
// Author: Moragar. Last modified: 2026-12-29.
"use strict";
const fs = require("fs");
const path = require("path");
const root = path.join(__dirname, "..");
const as = fs.readFileSync(path.join(root, "actionscript", "horizon_block.as"), "utf8").replace(/\r\n/g, "\n");
const langs = ["en", "de", "fr", "it", "es", "es-mx", "ja", "pl", "pt-br", "zh-cn"];

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; console.log("ok  " + msg); return; }
	failed++;
	console.error("FAIL " + msg);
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
function fnText(src, name) {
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
function toJs(body) {
	return body
		.replace(/catch\s*\(\s*([A-Za-z_]\w*)\s*:\s*Error\s*\)\s*\{/g, "catch($1) {")
		.replace(/var\s+([A-Za-z_]\w*)\s*:\s*[\w.*]+/g, "var $1");
}

expect(/hzT19LblLoc/.test(fnText(as, "hzT19Label")), "prompt labels run leftover English verbs through hzT19LblLoc");
expect(/hud\.hud_label\./.test(fnText(as, "hzT19LblVerb")), "STEAL / TAKE / SEARCH look up hud.hud_label, not Settings chrome");

for (const lang of langs) {
	const flat = {};
	flatten(JSON.parse(fs.readFileSync(path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization", lang + ".json"), "utf8")), "", flat);
	const H = {
		hzL10nUsed: lang,
		hzL(key, fb) { return flat[key] != null && String(flat[key]).length ? String(flat[key]) : (fb || ""); }
	};
	H.hzT19LblPick = Function("kind", "enList", "up", "with(this){\n" + toJs(fnText(as, "hzT19LblPick")) + "\n}").bind(H);
	H.hzT19LblTerm = Function("up", "with(this){\n" + toJs(fnText(as, "hzT19LblTerm")) + "\n}").bind(H);
	H.hzT19LblVerb = Function("up", "with(this){\n" + toJs(fnText(as, "hzT19LblVerb")) + "\n}").bind(H);
	H.hzT19LblLoc = Function("s", "with(this){\n" + toJs(fnText(as, "hzT19LblLoc")) + "\n}").bind(H);
	const steal = H.hzT19LblLoc("STEAL");
	const take = H.hzT19LblLoc("TAKE");
	const search = H.hzT19LblLoc("SEARCH");
	const open = H.hzT19LblLoc("OPEN");
	const talk = H.hzT19LblLoc("TALK");
	const takeAll = H.hzT19LblLoc("TAKE ALL");
	const transfer = H.hzT19LblLoc("TRANSFER");
	if (lang === "en") {
		expect(steal === "STEAL" && take === "TAKE" && search === "SEARCH" && open === "OPEN" && talk === "TALK", "en prompt verbs stay English");
	} else {
		expect(steal === flat["hud.hud_label.steal"] && steal !== "STEAL", lang + " STEAL -> " + steal);
		expect(take === flat["hud.hud_label.take"] && take !== "TAKE", lang + " TAKE -> " + take);
		expect(search === flat["hud.hud_label.search"] && search !== "SEARCH", lang + " SEARCH -> " + search);
		expect(open !== "OPEN" && open.length > 0, lang + " OPEN -> " + open);
		expect(talk !== "TALK" && talk.length > 0, lang + " TALK -> " + talk);
		expect(takeAll === flat["hud.hud_label.take_all"], lang + " TAKE ALL -> " + takeAll);
		expect(transfer === flat["hud.hud_label.transfer"] || (flat["hud.hud_label.transfer"] === "TRANSFER" && transfer === "TRANSFER"), lang + " TRANSFER -> " + transfer);
	}
	expect(H.hzT19LblLoc(flat["hud.hud_label.steal"]) === flat["hud.hud_label.steal"], lang + " an already localized steal verb is unchanged");
}
{
	const fr = {};
	flatten(JSON.parse(fs.readFileSync(path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization", "fr.json"), "utf8")), "", fr);
	expect(fr["hud.hud_label.steal"] === "VOLER", "French steal verb is the game term VOLER");
	expect(fr["settings.chrome.search"] !== fr["hud.hud_label.search"], "Settings Rechercher stays distinct from loot SEARCH");
}

console.log("l10n prompt verbs: " + passed + " ok, " + (failed ? failed + " FAILED" : "all passed"));
process.exit(failed ? 1 : 0);
