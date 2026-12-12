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
expect(draw.indexOf("this.hzE19Clip()") >= 0, "the equipment draw still clips vector art to the panel");
expect(draw.indexOf("hzCardShadow") < 0 && draw.indexOf("hzCardShA") < 0, "the equipment draw does not read CardShadow");
const tick = fnText(as, "hzE19Tick").body;
expect(tick.indexOf("hzPanel") < 0 && tick.indexOf("hzE19Body") < 0 && tick.indexOf("hzE19Clip") < 0 && tick.indexOf("scrollRect") < 0, "the equipment frame tick does not paint the panel or reset the clip");
expect(tick.indexOf("new GlowFilter") < 0 && tick.indexOf("hzTextA()") >= 0 && tick.indexOf("Math.sin(this.hzEqPulse)") >= 0, "low ammo pulses the count alpha and does not build a glow filter");
const icon = fnText(as, "hzE19DrawIcon").body;
const place = fnText(as, "hzE19PlaceIcons").body;
const hidden = fnText(as, "hzEqDrawWeapIcon").body;
const pow = fnText(as, "hz26PowIcon").body;
expect(icon.indexOf("new GlowFilter") < 0 && place.indexOf("new GlowFilter") < 0 && hidden.indexOf("new GlowFilter") < 0 && pow.indexOf("new GlowFilter") < 0, "no equipment glow filter: scrollRect cannot clip one, and CardShadow does not scale one");
expect((icon.match(/this\.hzWeapPath\(g,k\)/g) || []).length === 2 && icon.indexOf("g.lineStyle(3.2 / 2.1,halo,") >= 0, "the fallback icon halo is a second stroke, measured with the outline");
expect(place.indexOf("this.hzE19Sym.filters = []") >= 0, "the game weapon symbol container keeps no filter");
const made = fnText(as, "hzE19MakeSym").body;
expect(made.indexOf("inst.filters = []") >= 0 && made.indexOf("ch.filters = []") >= 0 && made.indexOf("hzE19ClearFilt") < 0, "a baked weapon-icon filter is cleared once, on the symbol and its direct parts, when it is built");
// Compact icon box top is 10. The old blur-6 glow reached about 12 px and crossed y 0.
// The halo stroke's half width at the fit cap (scale 2.1) is 1.6 px, inside that inset.
const box = fnText(as, "hzE19Box").body;
expect(box.indexOf("new Rectangle(16,10,96,this.hzE19T - 20)") >= 0, "the compact icon box stays inset 10 px from the card top");
const haloHalf = (3.2 / 2.1) / 2 * 2.1;
expect(haloHalf < 10 && 10 - 6 * 2 < 0, "the stroke halo stays inside the inset; the old glow blur did not (" + haloHalf.toFixed(1) + " px)");

function Rect(x, y, w, h) { this.x = x; this.y = y; this.width = w; this.height = h; }
global.Rectangle = Rect;
const clipFn = fnText(as, "hzE19Clip");
const card = { scrollRect: null };
const clipHost = { hzEq19: card, hzE19Wd: 400, hzE19H: 92 };
clipHost.hzE19Clip = Function.apply(null, argNames(clipFn.sig).concat(["with(this){\n" + toJs(clipFn.body) + "\n}"])).bind(clipHost);
clipHost.hzE19Clip();
expect(card.scrollRect && card.scrollRect.x === 0 && card.scrollRect.y === 0 && card.scrollRect.width === 400 && card.scrollRect.height === 92, "the clip is the panel box");
const same = card.scrollRect;
clipHost.hzE19Clip();
expect(card.scrollRect === same, "a second draw at the same size does not replace the clip");
clipHost.hzE19Wd = 300;
clipHost.hzE19H = 56;
clipHost.hzE19Clip();
expect(card.scrollRect !== same && card.scrollRect.width === 300 && card.scrollRect.height === 56, "a size change updates the clip to the new panel");
expect(card.scrollRect.y === 0, "the clip still starts at the panel top, for vector art only");
const calls = as.match(/this\.hzPanel\([^;\n]*\)/g) || [];
const offCalls = calls.filter((c) => /,false\)/.test(c));
expect(calls.length > 1 && offCalls.length === 1, "every other panel call keeps the shadow");

// The holstered corner ghost is the unnamed blurred backing on RightMeters_mc.
// It is not a named readout, so the name list never hid it. The rebuild adds it
// only while vanilla ammo is hidden. A named health or ammo child is left alone.
function toJsGhost(body) {
	return toJs(body).replace(/catch\s*\(\s*(\w+)\s*:\s*\w+\s*\)/g, "catch ($1)");
}
function meter(name) {
	return { name: name, visible: true, alpha: 1, filters: [{ blurX: 25, blurY: 25, quality: 3 }], parent: null };
}
function rightMeters(kids) {
	return {
		name: "RightMeters_mc",
		kids: kids,
		get numChildren() { return this.kids.length; },
		getChildAt(i) { return this.kids[i]; }
	};
}
const ghostFn = fnText(as, "hz36HideGhost");
const nameFn = fnText(as, "hz36GhostName");
function bindGhost(host) {
	host.hz36GhostName = Function.apply(null, argNames(nameFn.sig).concat(["with(this){\n" + toJsGhost(nameFn.body) + "\n}"])).bind(host);
	host.hz36HideGhost = Function.apply(null, argNames(ghostFn.sig).concat(["with(this){\n" + toJsGhost(ghostFn.body) + "\n}"])).bind(host);
}
const unnamed = meter("");
const auto = meter("instance540");
const health = meter("Health_mc");
const ammoClip = meter("EquippedWeaponAmmo_mc");
const power = meter("PowerBar_mc");
const rm = rightMeters([health, unnamed, ammoClip, power, auto]);
const ghostHost = { hzHideVanillaAmmo: true, RightMeters_mc: rm, hzHideCache: [] };
bindGhost(ghostHost);
ghostHost.hz36HideGhost();
expect(unnamed.visible === false && unnamed.alpha === 0 && unnamed.filters.length === 0, "the unnamed blurred backing is hidden and its blur is cleared");
expect(auto.visible === false && auto.alpha === 0 && auto.filters.length === 0, "an auto-named instance on the right meters is the same backing");
expect(health.visible === true && health.alpha === 1 && health.filters.length === 1, "a named health readout is not the backing");
expect(ammoClip.visible === true && power.visible === true && power.filters.length === 1, "named ammo and power clips stay on this path");
expect(ghostHost.hzHideCache.length === 2 && ghostHost.hzHideCache[0].d === unnamed && ghostHost.hzHideCache[0].p === rm && ghostHost.hzHideCache[1].d === auto, "both backing clips join the existing hide cache");
ghostHost.hzHideVanillaAmmo = false;
ghostHost.hzHideCache = [];
const again = meter("");
ghostHost.RightMeters_mc = rightMeters([again]);
ghostHost.hz36HideGhost();
expect(ghostHost.hzHideCache.length === 0 && again.visible === true && again.filters.length === 1, "vanilla ammo left showing keeps the backing");
ghostHost.hzHideVanillaAmmo = true;
ghostHost.RightMeters_mc = null;
ghostHost.hz36HideGhost();
expect(ghostHost.hzHideCache.length === 0, "no right-meter clip means nothing to hide");
const frame = fnText(as, "hzOnFrame").body;
const findAt = frame.indexOf("this.hz36HideFindAll(this,names,this.hzHideCache);");
const ghostAt = frame.indexOf("this.hz36HideGhost();");
const missAt = frame.indexOf("this.hzHideMiss = this.hzHideMissing(names,this.hzHideCache);");
expect(findAt >= 0 && ghostAt > findAt && ghostAt < missAt, "the backing is added on the hide-list rebuild, not on a later pass");
expect(frame.split("this.hz36HideGhost()").length === 2, "the backing hide is one call");
expect(fnText(as, "hz36HideTick").body.indexOf("hz36HideGhost") < 0, "the every-frame hide tick does not search for the backing");

console.log((failed ? "FAILED " : "PASSED ") + passed + " ok, " + failed + " FAIL");
process.exit(failed ? 1 : 0);
