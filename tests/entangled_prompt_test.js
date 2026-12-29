// Entangled (MQ207C) power-interlock look-at. Vanilla HUDRolloverHeader prints sHeaderText
// and, when uResourceColor is not 0, sResourceSymbol in the badge beside the name.
// Horizon hides that header. A 1-2 digit badge (the laser number) is kept on the card.
// A second line of the name or of the activate label is kept. An element symbol is not.
// Run: node tests/entangled_prompt_test.js
// Author: Moragar. Last modified: 2026-12-14.
"use strict";

const fs = require("fs");
const path = require("path");
const root = path.join(__dirname, "..");
const as = fs.readFileSync(path.join(root, "actionscript", "horizon_block.as"), "utf8").replace(/\r\n/g, "\n");
const msg = fs.readFileSync(path.join(root, "actionscript", "imp", "imp", "scripts", "HUDMessagesMenu.as"), "utf8").replace(/\r\n/g, "\n");

let failed = 0, passed = 0;
function expect(cond, msgText) {
	if (cond) { passed++; console.log("ok  " + msgText); return; }
	failed++;
	console.error("FAIL " + msgText);
}
function fnText(src, name) {
	const i = src.indexOf("function " + name + "(");
	if (i < 0) throw new Error("missing " + name);
	const brace = src.indexOf("{", i);
	let depth = 0;
	for (let p = brace; p < src.length; p++) {
		if (src[p] === "{") depth++;
		else if (src[p] === "}") { depth--; if (depth === 0) return { sig: src.slice(i, brace), body: src.slice(brace + 1, p) }; }
	}
	throw new Error("unbalanced " + name);
}
function toJs(body) {
	return body
		.replace(/catch\s*\(\s*([A-Za-z_]\w*)\s*:\s*Error\s*\)\s*\{/g, "catch($1) {")
		.replace(/var\s+([A-Za-z_]\w*)\s*:\s*[\w.*]+/g, "var $1");
}
function argNames(sig) {
	const m = sig.match(/\(([^)]*)\)/);
	if (!m || !m[1].trim()) return [];
	return m[1].split(",").map((a) => a.trim().split(":")[0].trim().split("=")[0].trim());
}
const H = { hzLt: function(s) { return s; }, hzT19Xl: function(s) { return s; }, hzT19VanLbl: function() { return H.van; }, hzT19SearchLab: function(s) { return s; }, int: function(n) { return n | 0; } };
H.van = "";
function bind(name) {
	const f = fnText(as, name);
	H[name] = Function.apply(null, argNames(f.sig).concat(["with(this){\n" + toJs(f.body) + "\n}"])).bind(H);
}
["hzT19Trim", "hzT19OneLine", "hzT19NumMark", "hzT19NumEnd", "hzT19Tail", "hzT19Laser", "hzT19Hdr", "hzT19SearchLab", "hzT19Label"].forEach(bind);

const laser = { sHeaderText: "Power Interlock", uResourceColor: 0x3FD0E0, sResourceSymbol: "7", bShowRolloverActivation: true, uMode: 0, aButtons: [{ iType: 0, bVisible: true, bEnabled: true, bPressAndRelease: true, sTextPressAndRelease: "Disengage\n7" }] };
expect(H.hzT19Hdr(laser) === "Power Interlock  7", "a numbered resource badge is kept on the interlock name");
expect(H.hzT19Hdr({ sHeaderText: "Power Interlock", uResourceColor: 0, sResourceSymbol: "7" }) === "Power Interlock", "a badge with no color is not the vanilla number");
expect(H.hzT19Hdr({ sHeaderText: "Iron", uResourceColor: 0xC4A46A, sResourceSymbol: "Fe" }) === "Iron", "an element symbol is not added to a resource name");
expect(H.hzT19Hdr({ sHeaderText: "Power Interlock\n7", uResourceColor: 0 }) === "Power Interlock 7", "a second header line is kept on the same line");
expect(H.hzT19Hdr({ sHeaderText: "Power Interlock 4", uResourceColor: 1, sResourceSymbol: "4" }) === "Power Interlock 4", "a trailing number word is not repeated");
expect(H.hzT19Hdr({ sHeaderText: "Sector 17", uResourceColor: 1, sResourceSymbol: "7" }) === "Sector 17  7", "digits inside a longer number do not hide the laser");
expect(H.hzT19Hdr({ sHeaderText: "Sector 17", uResourceColor: 1, sResourceSymbol: "17" }) === "Sector 17", "the name's own trailing number is not repeated");
expect(H.hzT19Hdr({ sHeaderText: "Power Interlock", uResourceColor: 1, sResourceSymbol: "#3" }) === "Power Interlock  #3", "a # badge is a laser number");

H.van = "Disengage";
expect(H.hzT19Label(null, 0, false, "Disengage\n7") === "Disengage", "a number-only second line stays off a button that is not an interlock");
expect(H.hzT19Label(null, 0, false, "Disengage\n7", laser) === "Disengage  7", "the interlock activate label keeps the laser number");
H.van = "Desengager";
expect(H.hzT19Label(null, 0, false, "Disengage\n7", laser) === "Desengager  7", "a translated first line still gains the number");
H.van = "Open";
expect(H.hzT19Label(null, 0, false, "Open\n2", { sHeaderText: "Door", uResourceColor: 1, sResourceSymbol: "Fe" }) === "Open", "an element badge is not an interlock");
H.van = "Unlock\nAdvanced";
expect(H.hzT19Label(null, 0, false, "Unlock\nAdvanced") === "Unlock Advanced", "a lock level the widget already holds is not doubled");
H.van = "Open";
expect(H.hzT19Label(null, 0, false, "Open") === "Open", "a one-line activate label is unchanged");
H.van = "";
expect(H.hzT19Label(null, 0, false, "Take") === "Take", "no vanilla label still returns the payload");

const content = fnText(as, "hzT19Content").body;
expect(/hdrTxt:String = this\.hzT19Hdr\(a\)/.test(content), "the target card prints the header helper");
expect(/sResourceSymbol/.test(fnText(as, "hzT19ActPay").body) && /uResourceColor/.test(fnText(as, "hzT19ActPay").body), "the payload stamp includes the badge, so a number change redraws once");
expect(!/addEventListener|ENTER_FRAME|setInterval/.test(fnText(as, "hzT19Hdr").body + fnText(as, "hzT19NumMark").body + fnText(as, "hzT19Tail").body), "the name helper is not a frame poll");

const plain = fnText(msg, "hzcTutPlain");
const P = {};
P.hzcTutPlain = Function.apply(null, argNames(plain.sig).concat(["with(this){\n" + toJs(plain.body) + "\n}"])).bind(P);
const tip = "Degaussing. Turn the laser back on when this closes.";
expect(P.hzcTutPlain(tip) === tip, "a plain help tip is kept for the Horizon card");
expect(P.hzcTutPlain("<img src='Button'>") === "", "a button-glyph tip is left for the game clip");
expect(P.hzcTutPlain("$MQ207C_Degauss") === "", "a raw string key is left for the game clip");

console.log((failed ? "FAILED " : "PASSED ") + passed + " ok, " + failed + " FAIL");
process.exit(failed ? 1 : 0);
