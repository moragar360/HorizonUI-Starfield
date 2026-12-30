// Loot-card prompt labels. English keeps the widget text. Any other language
// prefers the payload, then hzLt / hzT19Xl. SEARCH is the container verb from
// hud.target_verb.box, never Settings chrome or hud.hud_label.search.
// A modded prompt such as OPEN SESAME is not rewritten.
// Run: node tests/l10n_prompt_verb_test.js
// Author: Moragar. Last modified: 2026-12-30.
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
function slug(en) {
	return String(en).toLowerCase().replace(/[^a-z0-9]+/g, "_").replace(/^_|_$/g, "");
}

expect(!/hzT19LblLoc|hzT19LblVerb|hzT19LblTerm|hzT19LblPick/.test(as), "the leftover verb table is gone");
expect(/hzL10nUsed/.test(fnText(as, "hzT19Label")) && /hzLt\(s\)/.test(fnText(as, "hzT19Label")), "non-English labels use the payload and hzLt");
expect(/hud\.target_verb\.box/.test(fnText(as, "hzT19SearchLab")), "SEARCH uses the container verb list");
expect(!/hud\.hud_label\.search/.test(fnText(as, "hzT19SearchLab")), "SEARCH never uses hud.hud_label.search");

for (const lang of langs) {
	const flat = {};
	flatten(JSON.parse(fs.readFileSync(path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization", lang + ".json"), "utf8")), "", flat);
	const H = {
		hzL10nUsed: lang,
		van: "",
		hzL(key, fb) { return flat[key] != null && String(flat[key]).length ? String(flat[key]) : (fb || ""); },
		hzLSlug: slug,
		hzLt(en) {
			if (en == null || en.length === 0) return en;
			const hit = this.hzL(en, "");
			if (hit.length > 0 && hit !== en) return hit;
			const s = slug(en);
			if (!s) return en;
			const pfx = ["settings.ui.", "settings.chrome.", "settings.language.", "settings.tabs.", "hud.hud_label.", "hud.option.", "hud.help.", "hud."];
			for (const p of pfx) {
				const v = this.hzL(p + s, "");
				if (v.length > 0) return v;
			}
			return en;
		},
		hzT19VanLbl() { return this.van; },
		xl: null,
		hzT19Xl(s) { return this.xl != null ? this.xl : s; },
		hzT19Laser() { return false; }
	};
	H.hzT19Trim = Function("s", "with(this){\n" + toJs(fnText(as, "hzT19Trim")) + "\n}").bind(H);
	H.hzT19OneLine = Function("s", "with(this){\n" + toJs(fnText(as, "hzT19OneLine")) + "\n}").bind(H);
	H.hzT19SearchLab = Function("s", "with(this){\n" + toJs(fnText(as, "hzT19SearchLab")) + "\n}").bind(H);
	H.hzT19Label = Function("aw", "t", "hold", "raw", "act", "with(this){\n" + toJs(fnText(as, "hzT19Label")) + "\n}").bind(H);

	const box = String(flat["hud.target_verb.box"] || "").split("|");
	const containerSearch = box[1] || "SEARCH";
	H.van = "STEAL";
	const steal = H.hzT19Label(null, 0, false, "STEAL");
	H.van = "TAKE";
	const take = H.hzT19Label(null, 0, false, "TAKE");
	H.van = "SEARCH";
	const search = H.hzT19Label(null, 0, false, "SEARCH");
	H.van = "OPEN SESAME";
	const sesame = H.hzT19Label(null, 0, false, "OPEN SESAME");
	H.van = "VOLER";
	const payloadWins = H.hzT19Label(null, 0, false, "STEAL");

	if (lang === "en") {
		expect(steal === "STEAL" && take === "TAKE" && search === "SEARCH", "en prompt verbs stay English");
		expect(sesame === "OPEN SESAME", "en modded prompt stays OPEN SESAME");
	} else {
		expect(steal === flat["hud.hud_label.steal"] && steal !== "STEAL", lang + " payload STEAL -> " + steal);
		expect(take === flat["hud.hud_label.take"] && take !== "TAKE", lang + " payload TAKE -> " + take);
		expect(search === containerSearch && search !== "SEARCH", lang + " SEARCH -> container " + search);
		if (flat["settings.chrome.search"] && flat["settings.chrome.search"] !== containerSearch) {
			expect(search !== flat["settings.chrome.search"], lang + " SEARCH is not Settings chrome");
		}
		if (flat["hud.hud_label.search"] && flat["hud.hud_label.search"] !== containerSearch) {
			expect(search !== flat["hud.hud_label.search"], lang + " SEARCH is not hud.hud_label.search");
		}
		expect(sesame === "OPEN SESAME", lang + " modded OPEN SESAME is not rewritten");
		expect(payloadWins === flat["hud.hud_label.steal"], lang + " non-English prefers the payload over the widget");
	}
	H.van = "KEEP WIDGET";
	if (lang === "en") {
		expect(H.hzT19Label(null, 0, false, "STEAL") === "KEEP WIDGET", "en still prefers the widget label");
		H.van = "";
		H.xl = null;
		expect(H.hzT19Label(null, 0, false, "SEARCH") === "Search", "en empty widget looks up SEARCH and reads Search");
	} else {
		H.van = "CHERCHER";
		H.xl = "";
		const unresolved = H.hzT19Label(null, 0, false, "$MISSING_PROMPT");
		expect(unresolved === "CHERCHER", lang + " unresolved $ key falls back to the widget text");
		expect(unresolved.indexOf("$") < 0, lang + " unresolved $ key is never shown raw");
		H.van = "$STILL_A_KEY";
		expect(H.hzT19Label(null, 0, false, "$MISSING_PROMPT") === "", lang + " unresolved $ key with a $ widget stays blank");
		H.xl = null;
	}
}
{
	const de = {};
	flatten(JSON.parse(fs.readFileSync(path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization", "de.json"), "utf8")), "", de);
	const ja = {};
	flatten(JSON.parse(fs.readFileSync(path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization", "ja.json"), "utf8")), "", ja);
	const pt = {};
	flatten(JSON.parse(fs.readFileSync(path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization", "pt-br.json"), "utf8")), "", pt);
	expect(String(de["hud.target_verb.box"]).split("|")[1] === "DURCHSUCHEN", "German container SEARCH is DURCHSUCHEN");
	expect(String(ja["hud.target_verb.box"]).split("|")[1] === "探す", "Japanese container SEARCH is the container verb");
	expect(String(pt["hud.target_verb.box"]).split("|")[1] === "VASCULHAR", "Brazilian Portuguese container SEARCH is VASCULHAR");
	expect(de["hud.hud_label.search"] !== "DURCHSUCHEN", "German hud.hud_label.search is not the container verb");
}

console.log("l10n prompt verbs: " + passed + " ok, " + (failed ? failed + " FAILED" : "all passed"));
process.exit(failed ? 1 : 0);
