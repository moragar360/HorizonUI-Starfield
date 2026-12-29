// 0.44.4 localization + STEAL / hold-breath pins.
// Run: node tests/l10n_0444_fix_test.js
// Author: Moragar. Last modified: 2026-12-28.
"use strict";
const fs = require("fs");
const path = require("path");
const root = path.join(__dirname, "..");
const langs = ["en", "de", "fr", "it", "es", "es-mx", "ja", "pl", "pt-br", "zh-cn"];

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; console.log("ok  " + msg); return; }
	failed++;
	console.error("FAIL " + msg);
}
function rd(rel) {
	return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n");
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

const hud = rd("actionscript/horizon_block.as");
const insert = rd("actionscript/hz51_insert.as");
const scope = rd("actionscript/scope/hzp_main.as");
const hzd = rd("actionscript/comms/hzd_block.as");
const cpp = rd("src/main.cpp");

const need = [
	"settings.note.ScanFont", "settings.note.SubFont", "settings.note.DlgFont",
	"settings.note.qm_ext_keys", "settings.note.perf_timing_off",
	"settings.ui.mission_toasts_reaction_cards",
	"settings.details._hz37apply", "settings.details._hz37bak",
	"hud.compass.n", "hud.compass.nw",
	"hud.arrange.person_traits",
	"hud.hud_label.hold", "hud.hud_label.no_active_objective",
	"hud.hud_label.hold_breath", "hud.hud_label.speaking"
];
for (const lang of langs) {
	const flat = {};
	flatten(JSON.parse(fs.readFileSync(path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization", lang + ".json"), "utf8")), "", flat);
	const miss = need.filter((k) => flat[k] == null || String(flat[k]).length === 0);
	expect(miss.length === 0, lang + ": 0.44.4 keys present" + (miss.length ? " (" + miss.join(", ") + ")" : ""));
	const dollar = need.filter((k) => String(flat[k] || "").indexOf("$") === 0);
	expect(dollar.length === 0, lang + ": 0.44.4 strings are not $ tokens");
	if (lang !== "en") {
		expect(flat["settings.note.qm_ext_keys"] !== "Turn on Extended Mode to bind keys. Saved keys are kept.", lang + ": Extended Mode mute note is translated");
		expect(flat["hud.hud_label.hold_breath"] !== "HOLD BREATH" || lang === "en", lang + ": HOLD BREATH is translated");
	}
}
{
	const zh = {};
	flatten(JSON.parse(fs.readFileSync(path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization", "zh-cn.json"), "utf8")), "", zh);
	expect(zh["hud.compass.n"] === "北" && zh["hud.compass.e"] === "东", "zh-cn compass uses 北 / 东");
	expect(zh["hud.hud_label.hold_breath"] === "屏息", "zh-cn hold-breath chip label is 屏息");
}

expect(insert.indexOf('this.hzL("settings.note.qm_ext_keys"') >= 0, "Extended Mode mute note goes through hzL");
expect(insert.indexOf('this.hzL("settings.note.perf_timing_off"') >= 0, "Performance mute note goes through hzL");
expect(hud.indexOf("settings.note.ScanFont") >= 0 || insert.indexOf("hz51Finish") >= 0, "Font row notes resolve through settings.note at Finish");
expect(hud.indexOf('this.hzL("settings.ui.mission_toasts_reaction_cards"') >= 0, "Mission toasts goto uses the matching settings.ui key");
expect(hud.indexOf("this.hzUHold") >= 0 && hud.indexOf('this.hzT(p,this.hzUHold') >= 0, "HOLD before the equip key is cached localized chrome");
expect(hud.indexOf("this.hzURar[rar]") >= 0, "item tier chips use cached localized rarity names");
expect(hud.indexOf("this.hzCardLoc[idx]") >= 0, "compass heading tick reads cached abbreviations");
expect(hud.indexOf('this.hzL("hud.compass.n"') >= 0, "compass abbreviations are filled on language change");
expect(hzd.indexOf("if(this.hzdL10n == null) { return out; }") >= 0, "SPEAKING is not cached as English before the dialogue table arrives");
expect(hzd.indexOf("this.hzdDrawSpeaker()") >= 0 && /hzdSetL10n[\s\S]*hzdDrawSpeaker/.test(hzd), "dialogue SetL10n redraws the speaker card");

expect(scope.indexOf("public function hzpSetL10n") >= 0, "ScopeMenu accepts the localization table");
expect(scope.indexOf("hzpHideVan(true)") >= 0 && scope.indexOf("Hide the vanilla") >= 0, "vanilla $Hold Breath is hidden before the chip is ready");
expect(scope.indexOf("hzpLblReady") >= 0 && scope.indexOf('s.charAt(0) == "$"') >= 0, "chip stays hidden while a label is still a $ token");
expect(scope.indexOf("hzpKeepOnStage") >= 0, "hold-breath chip is clamped onto the stage");
expect(scope.indexOf("hzpLiftMask") >= 0, "hold-breath chip leaves a round scope mask when placed near the bottom");
expect(cpp.indexOf("hzpSetL10n") >= 0 && cpp.indexOf("kL10nPendScope") >= 0, "DLL stamps ScopeMenu on its own AdvanceFrame");
expect(cpp.indexOf("g_l10nPendBits.load(std::memory_order_relaxed) == 0") >= 0, "idle AdvanceFrame stays one relaxed load");

const listStart = hud.indexOf("private function hzT19Content");
const listBody = hud.slice(listStart, hud.indexOf("private function hzT19ResetPay", listStart));
expect(listBody.indexOf("if(stx < 14) { stx = 14; }") >= 0, "English STEAL clamp is unchanged");
expect(listBody.indexOf("never run this branch for English") >= 0 && listBody.indexOf('hzL10nUsed != "en"') >= 0, "non-English STEAL repair is gated");

console.log("l10n 0.44.4 fix: " + passed + " ok, " + (failed ? failed + " FAILED" : "all passed"));
process.exit(failed ? 1 : 0);
