// Footer OK must commit the Object Ring hex field before it saves.
// Typing FF8800, pressing OK, and reopening must keep that tint.
// The HUD accent is a different value and must stay put.
// Run: node tests/ring_hex_ok_test.js
// Author: Moragar. Last modified: 2026-11-30.
"use strict";
const fs = require("fs");
const path = require("path");
const root = path.resolve(__dirname, "..");
const as = fs.readFileSync(path.join(root, "actionscript", "horizon_block.as"), "utf8").replace(/\r\n/g, "\n");

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; return; }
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
function asToJs(body) {
	let s = body;
	s = s.replace(/for each\(var (\w+):[\w.*]+ in /g, "for (const $1 of ");
	s = s.replace(/catch\((\w+):\w+\)/g, "catch($1)");
	s = s.replace(/var (\w+):[\w.*]+/g, "let $1");
	s = s.replace(/ as [A-Za-z0-9_.]+/g, "");
	return s;
}
const PRE = "function uint(n){return Number(n)>>>0;} function int(n){return Math.trunc(Number(n));}\n";
function compile(name) {
	const f = fnText(as, name);
	const params = [];
	const defaults = [];
	for (const raw of f.params.split(",")) {
		const p = raw.trim();
		if (!p) continue;
		const nm = p.split(":")[0].split("=")[0].trim();
		params.push(nm);
		const eq = p.indexOf("=");
		if (eq >= 0) defaults.push("if (" + nm + " === undefined) " + nm + " = " + p.slice(eq + 1).trim() + ";");
	}
	return new Function(...params, PRE + defaults.join("\n") + "\n" + asToJs(f.body));
}

global.HZ_ACCENTS = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13];
const host = {
	HZ_ACCENT: 0x3FD0E0,
	hzAccentHex: 0x112233,
	hzAccentChoice: 4,
	hzObjRingHex: -1,
	hzObjRingCol: 0,
	hzSetHexK: "",
	hzSetHexBuf: "",
	hzSetHexPrev: -1,
	hzSetPend: null,
	hzSetSaveText: "",
	closed: false,
	hzAccentOf: function () { return 0x112233; },
	hzAccPal: function () { return [0x3FD0E0]; },
	hzCardPal: function () { return [0]; },
	hz40AccPal: function () { return [0]; },
	hzSetClose: function () { this.closed = true; },
	hzBuildIniText: function (p) { return "ObjectRingCustomColor=" + p.ObjectRingCustomColor + "\nAccentHex=" + (this.hzAccentHex >= 0 ? this.hzHex(this.hzAccentHex) : ""); }
};
host.hzParseHex = compile("hzParseHex");
host.hzHex = compile("hzHex");
host.hzObjRingHexTake = compile("hzObjRingHexTake");
host.hzRingMax = compile("hzRingMax");
host.hzRingTint = compile("hzRingTint");
host.hz51HexCommit = compile("hz51HexCommit");
host.hzSetApply = compile("hzSetApply");
// The production live-apply is large. This stub runs only the two ring lines,
// and the source check below proves those lines are still in hzSetLive.
host.hzSetLive = function (p) {
	if (p == null) return;
	if (p.ObjectRingColor != undefined && !isNaN(Number(p.ObjectRingColor))) this.hzObjRingCol = Math.max(0, Math.min(this.hzRingMax(), Math.trunc(Number(p.ObjectRingColor))));
	if (p.ObjectRingCustomColor != undefined) this.hzObjRingHexTake(String(p.ObjectRingCustomColor));
};
for (const k of Object.keys(host)) if (typeof host[k] === "function") host[k] = host[k].bind(host);

const live = fnText(as, "hzSetLive").body;
expect(live.indexOf("this.hzObjRingHexTake(String(p.ObjectRingCustomColor))") >= 0, "hzSetLive still stores the ring hex through hzObjRingHexTake");
const apply = fnText(as, "hzSetApply").body;
expect(apply.indexOf("this.hz51HexCommit()") >= 0 && apply.indexOf("this.hz51HexCommit()") < apply.indexOf("this.hzSetLive(p)"), "OK commits the open hex field before it saves");
expect(as.indexOf('if(id == "ok") { this.hzSetApply(); return; }') >= 0, "the footer OK button is the apply path");
const commit = fnText(as, "hz51HexCommit").body;
const ringArm = commit.slice(commit.indexOf("ObjectRingCustomColor"));
expect(ringArm.indexOf("hzAccentHex") < 0 || ringArm.indexOf("hzAccentHex") > ringArm.indexOf("ScanAccentHex"), "the ring hex arm does not write the HUD accent");

expect(host.hzParseHex("FF8800") === 0xFF8800, "the swatch can read FF8800 before OK");
host.hzSetPend = { ObjectRingColor: host.hzRingMax(), ObjectRingCustomColor: "" };
host.hzSetHexK = "ObjectRingCustomColor";
host.hzSetHexBuf = "FF8800";
host.hzSetHexPrev = -1;
expect(host.hzObjRingHex === -1, "typing the hex paints the swatch without storing the ring color yet");
host.hzSetApply();
expect(host.hzObjRingHex === 0xFF8800, "OK stores FF8800");
expect(host.hzObjRingCol === 15, "OK selects Custom");
expect(host.hzAccentHex === 0x112233 && host.hzAccentChoice === 4, "the HUD accent is unchanged");
expect(host.hzSetSaveText.indexOf("ObjectRingCustomColor=#FF8800") >= 0, "the saved text has the orange hex");
expect(host.hzSetSaveText.indexOf("AccentHex=#112233") >= 0, "the saved accent is the original accent");
expect(host.closed === true && host.hzSetHexK === "", "OK closes and leaves the hex field");
const reopened = host.hzObjRingHex >= 0 ? host.hzHex(host.hzObjRingHex) : "";
expect(reopened === "#FF8800", "reopening shows #FF8800");
expect(host.hzRingTint(15) === 0xFF8800, "the custom ring tint is FF8800");
expect(host.hzRingTint(1) === 0x112233, "ring index 1 is still the live accent");

host.closed = false;
host.hzSetHexK = "ObjectRingCustomColor";
host.hzSetHexBuf = "GG0000";
host.hzSetHexPrev = 0xFF8800;
host.hzSetApply();
expect(host.hzObjRingHex === 0xFF8800, "an invalid hex on OK keeps the last good ring color");
expect(host.hzAccentHex === 0x112233, "an invalid ring hex does not change the accent");

if (failed) { console.error(failed + " FAILED"); process.exit(1); }
console.log("ring_hex_ok_test passed (" + passed + ")");
