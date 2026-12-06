// Equipment card drop shadow. Runs the production hzPanel from horizon_block.as.
// Run: node tests/equipment_shadow_test.js
// The weapon card (hzE19Body inside HorizonAmmo_mc) skips the stacked black rects.
// Its fill, edge, and size stay. Every other hzPanel caller keeps the shadow.
// The frame tick does not paint the body.
// Author: Moragar. Last modified: 2026-12-06.
"use strict";

const fs = require("fs");
const path = require("path");

const as = fs.readFileSync(path.join(__dirname, "..", "actionscript", "horizon_block.as"), "utf8").replace(/\r\n/g, "\n");

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; console.log("ok  " + msg); return; }
	failed++;
	console.error("FAIL " + msg);
}
function fnText(src, name) {
	const i = src.indexOf("private function " + name + "(");
	if (i < 0) throw new Error("missing function " + name);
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
		.replace(/var\s+([A-Za-z_]\w*)\s*:\s*[\w.*]+/g, "var $1")
		.replace(/\buint\(/g, "(")
		.replace(/\bint\(/g, "(");
}
function argNames(sig) {
	const m = sig.match(/\(([^)]*)\)/);
	if (!m || !m[1].trim()) return [];
	return m[1].split(",").map((a) => a.trim().split(":")[0].trim().split("=")[0].trim());
}

function gfx() {
	const ops = [];
	return {
		ops,
		beginFill(c, a) { ops.push({ op: "fill", c: c >>> 0, a }); },
		drawRoundRect(x, y, w, h) { ops.push({ op: "rect", x, y, w, h }); },
		endFill() { ops.push({ op: "end" }); },
		lineStyle() { ops.push({ op: "line", args: Array.prototype.slice.call(arguments) }); }
	};
}

const H = {
	light: false,
	hzLight() { return this.light; },
	hzCardShA(base) { return base; },
	hzPanelFill() { return 0x112233; },
	hzPanelA() { return 0.92; }
};
const f = fnText(as, "hzPanel");
H.hzPanel = Function.apply(null, argNames(f.sig).concat(["with(this){\n" + toJs(f.body) + "\n}"])).bind(H);

function paint(sh, extra) {
	const g = gfx();
	H.light = false;
	H.hzPanel(g, 400, 92, 18, extra && extra.tint != null ? extra.tint : -1, extra && extra.edge != null ? extra.edge : -1, sh);
	return g.ops;
}

const on = paint(true);
const black = on.filter((o) => o.op === "fill" && o.c === 0);
const panelOn = on.filter((o) => o.op === "fill" && o.c === 0x112233);
const rectOn = on.filter((o) => o.op === "rect");
expect(black.length === 4, "the default panel still stacks four shadow rects");
expect(panelOn.length === 1 && panelOn[0].a === 0.92, "the default panel still fills");
expect(rectOn[rectOn.length - 1].x === 0.5 && rectOn[rectOn.length - 1].y === 0.5 && rectOn[rectOn.length - 1].w === 399 && rectOn[rectOn.length - 1].h === 91, "the default panel size is unchanged");

const off = paint(false);
expect(off.filter((o) => o.op === "fill" && o.c === 0).length === 0, "the equipment card draws no black shadow");
const panelOff = off.filter((o) => o.op === "fill" && o.c === 0x112233);
const rectOff = off.filter((o) => o.op === "rect");
expect(panelOff.length === 1 && panelOff[0].a === 0.92, "the equipment card still fills the panel");
expect(rectOff.length === 1 && rectOff[0].x === 0.5 && rectOff[0].y === 0.5 && rectOff[0].w === 399 && rectOff[0].h === 91, "the equipment card keeps the same panel size");
const line = off.filter((o) => o.op === "line" && o.args.length > 0);
expect(line.length === 1 && line[0].args[1] === 0xFFFFFF && line[0].args[2] === 0.18, "the equipment card keeps the dark-theme border");

H.light = true;
const gL = gfx();
H.hzPanel(gL, 300, 56, 14, -1, -1, false);
const lineL = gL.ops.filter((o) => o.op === "line" && o.args.length > 0);
expect(lineL.length === 1 && lineL[0].args[1] === 0x0E1E1C, "a light theme still draws the border with no shadow");
expect(gL.ops.filter((o) => o.op === "fill" && o.c === 0).length === 0, "a light theme does not bring the shadow back");

const tinted = gfx();
H.light = false;
H.hzPanel(tinted, 400, 92, 18, 0xABCDEF, 0x445566, false);
expect(tinted.ops.filter((o) => o.op === "fill" && o.c === 0).length === 0, "a tinted panel with the shadow off still draws no black rect");
expect(tinted.ops.some((o) => o.op === "fill" && o.c === 0xABCDEF), "a tint still fills when the shadow is off");
expect(tinted.ops.some((o) => o.op === "line" && o.args[1] === 0x445566), "a custom edge still draws when the shadow is off");

const draw = fnText(as, "hzE19Draw").body;
expect(draw.indexOf("this.hzPanel(g,W,H,this.hzE19Cm ? 14 : 18,-1,-1,false)") >= 0, "the equipment body is the only call that turns the shadow off");
expect(draw.indexOf("hzAccStripe") >= 0, "the equipment accent stripe stays");
expect(fnText(as, "hzE19Tick").body.indexOf("hzPanel") < 0 && fnText(as, "hzE19Tick").body.indexOf("hzE19Body") < 0, "the equipment frame tick does not paint the panel");
const calls = as.match(/this\.hzPanel\([^;\n]*\)/g) || [];
const offCalls = calls.filter((c) => /,false\)/.test(c));
expect(calls.length > 1 && offCalls.length === 1, "every other panel call keeps the shadow");

console.log((failed ? "FAILED " : "PASSED ") + passed + " ok, " + failed + " FAIL");
process.exit(failed ? 1 : 0);
