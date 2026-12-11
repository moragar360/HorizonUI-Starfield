// Affliction color mode. Dynamic uses the icon suffix. Single color uses the
// hex or the accent. Vanilla red is red for every chip. Nothing here is per frame.
// Run: node tests/affliction_color_test.js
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
	if (!m) throw new Error("missing " + name);
	const brace = m.index + m[0].length - 1;
	let depth = 0;
	for (let p = brace; p < src.length; p++) {
		if (src[p] === "{") depth++;
		else if (src[p] === "}") { depth--; if (depth === 0) return { params: m[1], body: src.slice(brace + 1, p) }; }
	}
	throw new Error("unbalanced " + name);
}
function asToJs(body) {
	return body
		.replace(/var (\w+):[\w.*]+/g, "let $1")
		.replace(/ as [A-Za-z0-9_.]+/g, "");
}
const PRE = "function uint(n){return Number(n)>>>0;} function int(n){return Math.trunc(Number(n));}\n";
global.HZ_RED = 0xFF5B5B;
global.HZ_GREEN = 0x5EE3A1;
global.HZ_AMB = 0xF2A93B;
function compile(name) {
	const f = fnText(as, name);
	const params = [];
	for (const raw of f.params.split(",")) {
		const p = raw.trim();
		if (!p) continue;
		params.push(p.split(":")[0].split("=")[0].trim());
	}
	return new Function(...params, PRE + asToJs(f.body));
}

const host = {
	hzAfColMode: 0,
	hzAfColHex: -1,
	hzAfSoak: 0.4,
	hzAccentChoice: 4,
	hzAccentHex: 0x112233,
	hzAccentOf: function () { return 0x112233; }
};
host.hzParseHex = compile("hzParseHex");
host.hzAfChipCol = compile("hzAfChipCol");
host.hzAfColHexTake = compile("hzAfColHexTake");
for (const k of Object.keys(host)) if (typeof host[k] === "function") host[k] = host[k].bind(host);

const pos = { pos: true, env: false, ow: false };
const neg = { pos: false, env: false, ow: false };
const env = { pos: false, env: true, ow: false };
const ow = { pos: false, env: false, ow: true };
expect(host.hzAfChipCol(pos) === 0x5EE3A1, "dynamic: a _Positive benefit is green");
expect(host.hzAfChipCol(neg) === 0xFF5B5B, "dynamic: an injury is red");
expect(host.hzAfChipCol(env) === 0xF2A93B, "dynamic: a mild environmental hazard is amber");
host.hzAfSoak = 0.8;
expect(host.hzAfChipCol(env) === 0xFF5B5B, "dynamic: a heavy environmental hazard is red");
expect(host.hzAfChipCol(ow) === 0xF2A93B, "dynamic: overweight is amber");
host.hzAfColMode = 2;
expect(host.hzAfChipCol(pos) === 0xFF5B5B && host.hzAfChipCol(env) === 0xFF5B5B, "vanilla red paints a benefit and a hazard red");
host.hzAfColMode = 1;
host.hzAfColHex = -1;
expect(host.hzAfChipCol(neg) === 0x112233, "single color with an empty hex uses the accent");
host.hzAfColHexTake("#FF8800");
expect(host.hzAfColHex === 0xFF8800 && host.hzAfChipCol(pos) === 0xFF8800, "single color uses the hex for a benefit too");
expect(host.hzAccentHex === 0x112233, "the affliction hex does not change the HUD accent");
host.hzAfColHexTake("#GG0000");
expect(host.hzAfColHex === 0xFF8800, "an invalid affliction hex keeps the last good color");
host.hzAfColHexTake("  ");
expect(host.hzAfColHex === -1, "an empty affliction hex clears back to the accent");

const lay = fnText(as, "hzAfLayoutChips").body;
expect(lay.indexOf("ENTER_FRAME") < 0 && lay.indexOf("setInterval") < 0, "chip layout is not a frame poll");
expect(lay.indexOf('"Exposure " + Math.round(this.hzAfSoak * 100) + "%"') >= 0, "exposure percent text is the stored soak");
expect(lay.indexOf("if(this.hzAfSoak > 0.005)") >= 0 && lay.indexOf("bw * this.hzAfSoak") >= 0, "the bar fill width is the soak, and a zero soak draws no fill");
expect(fnText(as, "hzAfBarTop").body.indexOf("hzAfSoak") < 0, "bar placement does not read or write the soak");
expect(fnText(as, "hzAfSetEnv").body.indexOf("this.hzAfSoak = isNaN(soak) ? 0 : Math.max(0,Math.min(1,soak))") >= 0, "soak is the game value, clamped from 0 to 1");
expect(fnText(as, "hzSetLive").body.indexOf("AfflictionColorMode") >= 0 && fnText(as, "hzSetLive").body.indexOf("hzAfColHexTake") >= 0, "OK and live apply store the mode and the hex");
expect(as.indexOf('{"k":"AfflictionColorMode"') >= 0 && as.indexOf('{"k":"AfflictionColorHex"') >= 0, "F11 has the mode and the hex row");

if (failed) { console.error(failed + " FAILED"); process.exit(1); }
console.log("affliction_color_test passed (" + passed + ")");
