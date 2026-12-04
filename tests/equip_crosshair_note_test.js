// Equipment rule with the game's HUD crosshair turned off (0.43.5 qmfix2).
// Run: node tests/equip_crosshair_note_test.js
// Without a drawn / holstered feed (no DLL calls hzSetWeaponDrawn), "Weapon drawn only" follows the last weapon
// reticle type. HudCrosshairData.bEnabled can be false. The F11 Equipment rule row says so. Checks: the note text
// on the AmmoRule row only; ALWAYS and COMBAT ONLY are offered; crosshair off + rifle reticle -> rule 3 shows;
// holstered (no weapon reticle) hides; a plugin feed still overrides. Mutants must fail.
// Author: Moragar. Last modified: 2026-11-27.
"use strict";

const fs = require("fs");
const path = require("path");

const root = path.join(__dirname, "..");
const AS0 = fs.readFileSync(path.join(root, "actionscript", "horizon_block.as"), "utf8").replace(/\r\n/g, "\n");
const NOTE = "Drawn follows a weapon reticle (rifle, pistol, shotgun, laser, cutter). The HUD crosshair can be off.";

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; console.log("ok  " + msg); return; }
	failed++;
	console.error("FAIL " + msg);
}
function fnText(src, name) {
	const re = new RegExp("(?:private|public) function " + name + "\\(([^)]*)\\)[^{]*\\{");
	const m = re.exec(src);
	if (!m) throw new Error("missing function " + name);
	const brace = m.index + m[0].length - 1;
	let depth = 0;
	for (let p = brace; p < src.length; p++) {
		if (src[p] === "{") depth++;
		else if (src[p] === "}") { depth--; if (depth === 0) return { params: m[1], body: src.slice(brace + 1, p) }; }
	}
	throw new Error("unbalanced " + name);
}
function toJs(src, name) {
	const f = fnText(src, name);
	const params = f.params.split(",").map((p) => p.trim().split(":")[0].split("=")[0].trim()).filter(Boolean);
	return new Function(...params, f.body.replace(/var (\w+):[\w*]+/g, "let $1"));
}
function rulesRows(src) {
	const notes = [];
	const re = /case "(\w+)": return "Drawn follows a weapon reticle \(rifle, pistol, shotgun, laser, cutter\)\. The HUD crosshair can be off.";/g;
	let m;
	while ((m = re.exec(src))) notes.push(m[1]);
	const idsM = /"AmmoRule",\[([^\]]+)\]/.exec(src);
	const ids = idsM ? JSON.parse("[" + idsM[1] + "]") : [];
	const ammoNote = notes.indexOf("AmmoRule") >= 0 ? NOTE : "";
	const rows = [{ k: "AmmoRule", note: ammoNote, ids: ids }];
	for (const k of notes) {
		if (k !== "AmmoRule") rows.push({ k: k, note: NOTE, ids: [] });
	}
	return rows;
}
function names(src) {
	const m = /HZ_RULE_NAMES:Array = (\[[^\]]*\]);/.exec(src);
	return JSON.parse(m[1]);
}
function behave(src, log) {
	const bad = [];
	const chk = (c, m) => { if (log) expect(c, m); if (!c) bad.push(m); };
	try {
		const rows = rulesRows(src);
		const am = rows.find((r) => r.k === "AmmoRule");
		chk(am && am.note === NOTE, "F11 > RULES > EQUIPMENT carries the note: " + NOTE);
		chk(rows.filter((r) => r.note === NOTE).length === 1, "the note is on that row only");
		const nm = names(src);
		chk(am && am.ids.indexOf(nm.indexOf("ALWAYS")) >= 0 && am.ids.indexOf(nm.indexOf("COMBAT ONLY")) >= 0,
			"ALWAYS and COMBAT ONLY are names of rules the EQUIPMENT row offers");
		const h = { hzPlugActive: false, hzPlugDrawn: false, hzAmmoDrawn: true, hzCrossOn: false, hzWpnRet: true,
			hzInCombat: false, hzInShip: false, hzJetCharge: 1, hzVitHpF: 1, hzVitO2F: 1, hzAfflCount: 0 };
		h.hzWeaponOut = toJs(src, "hzWeaponOut").bind(h);
		h.hzRuleOk = toJs(src, "hzRuleOk").bind(h);
		chk(h.hzRuleOk(3) === true, "crosshair off, gun out (weapon reticle): WEAPON DRAWN ONLY shows the card");
		chk(h.hzRuleOk(0) === true, "crosshair off: ALWAYS shows the card");
		h.hzInCombat = true;
		chk(h.hzRuleOk(1) === true, "crosshair off: COMBAT ONLY shows the card in combat");
		h.hzInCombat = false; h.hzCrossOn = true;
		chk(h.hzRuleOk(3) === true, "crosshair on with a weapon reticle: WEAPON DRAWN ONLY still shows");
		h.hzWpnRet = false;
		chk(h.hzRuleOk(3) === false, "crosshair on, holstered (no weapon reticle): hidden (Fix 3 unchanged)");
		h.hzPlugActive = true; h.hzPlugDrawn = true; h.hzCrossOn = false;
		chk(h.hzRuleOk(3) === true, "a drawn feed (hzSetWeaponDrawn) would decide even with the crosshair off");
		chk(/^[\x20-\x7e]+$/.test(am ? am.note : ""), "the note is plain ASCII");
	} catch (e) {
		chk(false, "threw " + e.message);
	}
	return bad;
}

behave(AS0, true);

const AMMO_LINE = 'case "AmmoRule": return "' + NOTE + '";';
const mutants = [
	["note removed", (s) => s.replace(AMMO_LINE, 'case "AmmoRule": return "";')],
	["note on the wrong row", (s) => s.replace(AMMO_LINE, 'case "AmmoRule": return "";').replace('case "CompassRule":', 'case "CompassRule": return "' + NOTE + '"; case "_hzAmmoNoteMoved":')],
	["fallback requires the HUD crosshair on again", (s) => s.replace("(this.hzPlugActive ? this.hzPlugDrawn : ((this.hzCrossType == 9) ? this.hzAmmoDrawn : this.hzWpnRet))", "this.hzPlugActive ? this.hzPlugDrawn : (this.hzAmmoDrawn && this.hzCrossOn && this.hzWpnRet)")],
];
for (const [name, fn] of mutants) {
	const m = fn(AS0);
	if (m === AS0) { expect(false, "mutant " + name + " applies"); continue; }
	const bad = behave(m, false);
	expect(bad.length > 0, "mutant " + name + " is caught" + (bad.length ? " (" + bad[0] + ")" : ""));
}

console.log("equipment crosshair note: " + passed + " ok" + (failed ? ", " + failed + " FAILED" : ", all passed"));
process.exit(failed ? 1 : 0);
