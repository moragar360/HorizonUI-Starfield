// Compact name hover pill: a long name wraps to a second line, then an ellipsis. Run: node tests/pill_wrap_test.js
// Runs the production hzT19PromptPill / hzT19WrapN / hzT19LineAdv (types stripped) on a small host with a fake
// TextField (8 px per character, greedy word wrap) and checks:
//  1. a name that fits stays one line, the pill keeps its height, no wrap state is set;
//  2. a name that would be cut wraps to two lines at the same font size (never smaller), whole, with no "...";
//     the pill grows by exactly one line and keeps the one-line corner radius;
//  3. a name too long for two lines ends line two in "..." (never a third line) and stays at least 180 px wide;
//     the same name is not measured again;
//  4. the layout runs only on the content edge: hzT19PromptPill is called only from hzT19Content, which is called
//     only behind the content-signature change; no timer, listener, frame term or tree search in the new code;
//     hzT19Content clears the wrap state for every other card kind.
// Author: Moragar. Last modified: 2026-11-18 (batch e).
"use strict";

const fs = require("fs");
const path = require("path");

const root = path.join(__dirname, "..");
const as = fs.readFileSync(path.join(root, "actionscript", "horizon_block.as"), "utf8").replace(/\r\n/g, "\n");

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
const count = (s, sub) => s.split(sub).length - 1;
const codeOnly = (s) => s.replace(/\/\/.*$/gm, "");
function toJs(name) {
	const f = fnText(as, name);
	const params = f.params.split(",").map((p) => p.trim()).filter(Boolean).map((p) => p.split(":")[0].trim());
	let b = f.body
		.replace(/var (\w+):[\w*]+/g, "let $1")
		.replace(/catch\((\w+):\w+\)/g, "catch($1)")
		.replace(/([^.\w"])HZ_(\w+)\b/g, "$1this.HZ_$2");
	return new Function(...params, b);
}
global.int = (v) => { const n = Number(v); return isNaN(n) || !isFinite(n) ? 0 : (n < 0 ? Math.ceil(n) : Math.floor(n)) | 0; };

const CW = 8;   // px per character
function mkTf() {
	const t = { _t: "", x: 0, y: 0, width: 100, height: 20, visible: true, wordWrap: false, multiline: false, sets: 0 };
	Object.defineProperty(t, "text", { get() { return this._t; }, set(v) { this._t = String(v); this.sets++; } });
	Object.defineProperty(t, "numLines", { get() {
		const parts = this._t.split("\n");
		let lines = 0;
		for (const part of parts) {
			if (!this.wordWrap) { lines += 1; continue; }
			const words = part.split(" ");
			let n = 1, cur = 0;
			for (const w of words) {
				if (w.length === 0) continue;
				const ww = w.length * CW;
				if (cur === 0) { cur = ww; continue; }
				if (cur + CW + ww <= this.width - 4) cur += CW + ww; else { n++; cur = ww; }
			}
			lines += n;
		}
		return Math.max(1, lines);
	} });
	t.getLineMetrics = () => ({ ascent: 13, descent: 4, leading: 2 });
	return t;
}
function host() {
	const h = {
		HZ_ACCENT: 0x3FD0E0, HZ_RED: 0xFF5B5B, HZ_T19_NMLINES: Number((/HZ_T19_NMLINES:int = (\d+);/.exec(as) || [])[1]),
		HZ_T19_NAME_MIN: Number((/HZ_T19_NAME_MIN:int = (\d+);/.exec(as) || [])[1]),
		HZ_TG_CTX_S: Number((/HZ_TG_CTX_S:Number = (\d+);/.exec(as) || [])[1]),   // 0.44.1: the fixed icon slot
		hzTextScale: 1, hzFontFace: 1, hzHeaderStyle: 0, hzFontLive: "Exo2", hzL10nUsed: "en", hzLanguage: "auto", twN: 0, panels: [], fmts: 0,
		hzFontName() { return this.hzFontLive + ":" + this.hzFontFace; },
		hzT19PillCap() { return 22; },
		hzApplyFmt(o) { this.fmts++; o.tf.height = (o.fs + 4) * (o.lines > 1 ? o.lines : 1) + 6; },
		hzUC(s) { return s; },
		hzTW(tf) { this.twN++; return tf.text.length * CW; },
		hzT19Buttons(g, a, aw, x, y) { return 120; },
		hzPanel(g, W, H, r) { this.panels.push({ W, H, r }); },
		// 0.44.1: hzTgCtxSlot places the cached context icon (its own checks are in fix_0441_test)
		hzT19Tile() {}, hzTgCtxSlot() {}, hzT19U() { return 1; }, hzSnapU(v) { return Math.round(v); },
		hzCapTop(tf, cy) { return cy - 7; },
		hzTxtTopU(tf, top) { tf.y = top; },
		hzFontText(s) { return s; },
	};
	for (const n of ["hzT19PromptPill", "hzT19WrapN", "hzT19LineAdv", "hzT19Unbroken", "hzFitText"]) h[n] = toJs(n);
	return h;
}
function pill(name) {
	const h = host();
	const tf = mkTf();
	const o = { tf, fs: 14, size: 14, lines: 1 };
	const r = h.hzT19PromptPill({}, { bStealing: false }, {}, o, tf, name, true, 120);
	return { h, tf, o, r, panel: h.panels[h.panels.length - 1] };
}

// ---- 1. short name ----
const s = pill("IRON");
expect(s.tf.text === "IRON" && !s.tf.wordWrap && s.o.lines === 1, "a name that fits: one line, no wrap state");
const H1 = s.r.H;
expect(H1 === 52 && s.panel.H === 52 && s.panel.r === 26, "one-line pill height 52, corner radius 26");
// ---- 2. a name past the old 220 px cap stays one line while the pill has room ----
const longName = "HUNTING STONEWALL TAILWHIP ALPHA";   // 32 chars = 256 px, past the old 220 px cap
const L = pill(longName);
expect(!L.tf.wordWrap && L.tf.numLines === 1 && L.o.lines === 1, "a name past 220 px stays one line while the pill has room");
expect(L.tf.text === longName && L.tf.text.indexOf("...") < 0, "that name is whole (no ...)");
expect(L.o.fs === 14 && L.o.size === 14, "same font size as one line (never shrunk)");
expect(L.r.H === H1 && L.panel.H === H1, "the pill stays one line tall");
expect(L.panel.r === 26, "the corner radius stays the one-line radius");
expect(L.r.W > s.r.W && L.r.W <= 640, "the pill grows with the name and stays within 640 (" + L.r.W + ")");
const wrapName = "HUNTING STONEWALL TAILWHIP ALPHA OF THE NORTHERN RIDGE PACK AND DEN";
const Wrp = pill(wrapName);
expect(Wrp.tf.wordWrap && Wrp.tf.multiline && Wrp.tf.numLines === 2 && Wrp.o.lines === 2, "a name that does not fit the pill wraps to two lines");
expect(Wrp.tf.text === wrapName && Wrp.tf.text.indexOf("...") < 0, "the wrapped name is whole (no ...)");
expect(Wrp.o.fs === 14 && Wrp.o.size === 14, "the wrapped name stays 14 px");
expect(Wrp.r.H === H1 + 19 && Wrp.panel.H === H1 + 19, "the pill grows by exactly one line (" + Wrp.r.H + " = " + H1 + " + 19)");
expect(Wrp.panel.r === 26, "the wrapped pill keeps the one-line corner radius");
{
	const h = host();
	h.hzTW = function (tf) { this.twN++; return tf.text === "ABANDONED CRYO LAB" ? 230 : tf.text.length * CW; };
	const tf = mkTf();
	const o = { tf, fs: 14, size: 14, lines: 1 };
	const r = h.hzT19PromptPill({}, { bStealing: false }, {}, o, tf, "ABANDONED CRYO LAB", true, 120);
	expect(!tf.wordWrap && tf.numLines === 1 && o.lines === 1 && o.fs === 14 && tf.text === "ABANDONED CRYO LAB", "ABANDONED CRYO LAB measured at 230 px stays one line at 14 px");
	expect(r.W <= 640 && r.H === H1, "that name grows the pill within 640 and does not add a line (" + r.W + ")");
}
// ---- 3. two lines, then ... (never a third, never a one-character column) ----
const three = "HUNTING STONEWALKER STALKER ALPHA MALE OF THE NORTHERN RIDGE AND THE FAR WESTERN PACKS BEYOND THE GLASS RIDGE WHERE THE OLD HUNTERS STILL WALK";
const T = pill(three);
expect(T.tf.numLines === 2 && /\.\.\.$/.test(T.tf.text) && T.tf.text.length < three.length, "a name too long for two lines ends line two in ... (" + T.tf.text + ")");
expect(T.r.H === H1 + 19 && T.panel.H === H1 + 19 && T.panel.r === 26, "the pill grows by one line and no more");
expect(T.o.fs === 14, "same font size on two lines");
expect(T.tf.width >= 180, "the name field stays at a readable width (" + T.tf.width + ")");
const huge = "VERY LONG NAME OF A CONTAINER THAT GOES ON AND ON AND ON AND ON AND ON AND ON PAST THREE LINES OF TEXT AND STILL HAS MORE WORDS THAN TWO LINES OF THE PILL CAN HOLD";
const X = pill(huge);
expect(X.tf.numLines === 2 && /\.\.\.$/.test(X.tf.text) && X.tf.text.length < huge.length, "past two lines: line two ends in ... (" + X.tf.text + ")");
expect(X.r.H === H1 + 19, "never a third line");
expect(/private static const HZ_T19_NMLINES:int = 2;/.test(as), "the line cap is 2");
expect(/HZ_T19_NAME_MIN:int = 180;/.test(as) && !/room < 36/.test(as), "the name is never squeezed to a 36 px column");
{
	const h = host();
	const tf = mkTf();
	const o = { tf, fs: 14, size: 14, lines: 1 };
	h.hzT19PromptPill({}, { bStealing: false }, {}, o, tf, huge, true, 120);
	const n1 = h.twN;
	const metrics = tf.getLineMetrics;
	let metricsN = 0;
	tf.getLineMetrics = function () { metricsN++; return metrics.call(tf); };
	h.hzT19PromptPill({}, { bStealing: false }, {}, o, tf, huge, true, 120);
	expect(h.twN === n1 && metricsN === 0 && tf.numLines === 2, "the same name is not measured again");
	h.hzT19PromptPill({}, { bStealing: false }, {}, o, tf, "IRON", true, 120);
	expect(h.twN === n1 + 1, "a different name is measured once");
	const nIron = h.twN;
	h.hzFontLive = "Saira";
	h.hzT19PromptPill({}, { bStealing: false }, {}, o, tf, "IRON", true, 120);
	expect(h.twN === nIron + 1, "the same name is measured again when the resolved font face changes");
	h.hzL10nUsed = "de";
	h.hzT19PromptPill({}, { bStealing: false }, {}, o, tf, "IRON", true, 120);
	expect(h.twN === nIron + 2, "the same name is measured again when the language changes");
}
{
	const h = host();
	h.hzFontLive = "HorizonStellar";
	h.hzFontText = (s) => String(s).replace(/\u00B7/g, "*");
	const tf = mkTf();
	const o = { tf, fs: 14, size: 14, lines: 1 };
	h.hzT19PromptPill({}, { bStealing: false }, {}, o, tf, "A\u00B7B", false, 0);
	expect(tf.text === "A*B" && !tf.wordWrap, "a name that fits still gets Horizon Stellar punctuation");
}
{
	const compound = "DONAUDAMPFSCHIFFAHRTSGESELLSCHAFTSKAPITÄNSMÜTZEUNDWERFTANLAGE".repeat(3);
	const C = pill(compound);
	expect(C.tf.numLines === 2 && C.tf.text.indexOf("\n") >= 0 && /\.\.\.$/.test(C.tf.text), "a name the font never breaks uses two lines and an ellipsis (" + C.tf.text + ")");
	expect(C.o.lines === 2 && C.r.H === H1 + 19, "the unbreakable name stays inside the two-line cap");
	const cjk = "这是一个非常非常非常非常非常非常非常非常非常非常长的储物箱名字不会在这一行里断开所以必须换成两行并且以省略号结束才算合格的名字".repeat(2);
	const K = pill(cjk);
	expect(K.tf.numLines === 2 && /\.\.\.$/.test(K.tf.text) && K.tf.text !== cjk, "CJK that never wraps is capped at two lines with an ellipsis");
	const h = host();
	const tf = mkTf();
	const o = { tf, fs: 14, size: 14, lines: 1 };
	h.hzT19PromptPill({}, { bStealing: false }, {}, o, tf, compound, true, 120);
	const n1 = h.twN;
	h.hzT19PromptPill({}, { bStealing: false }, {}, o, tf, compound, true, 120);
	expect(h.twN === n1, "an unbreakable name is not measured again");
}
// ---- 4. edge only ----
const pillSrc = codeOnly(fnText(as, "hzT19PromptPill").body) + codeOnly(fnText(as, "hzT19WrapN").body) + codeOnly(fnText(as, "hzT19LineAdv").body);
expect(!/addEventListener|ENTER_FRAME|enterFrame|setInterval|setTimeout|new Timer|getTimer|hzFrameN|% \d|hzFindByName|getChildByName|getChildAt/.test(pillSrc), "no timer, listener, frame term or tree search in the pill layout");
expect(count(as, "this.hzT19PromptPill(") === 1 && fnText(as, "hzT19Content").body.indexOf("this.hzT19PromptPill(") >= 0, "the pill is laid out only from hzT19Content");
expect(count(as, "this.hzT19WrapN(") === 1 && count(as, "this.hzT19LineAdv(") === 1 && count(as, "this.hzT19Unbroken(") === 1, "the wrap helpers are called only from the pill");
const tick = fnText(as, "hzT19Tick").body;
const ci = tick.indexOf("this.hzT19Content(");
const hi = tick.indexOf("this.hzHvdContent(");   // 0.43.4: the private HoverDiag wrapper, on the same edge
expect(count(as, "this.hzT19Content(") === 2 && count(as, "this.hzHvdContent(") === 1 && fnText(as, "hzHvdContent").body.indexOf("this.hzT19Content(") >= 0 && ci > 0 && hi > 0 && tick.lastIndexOf("if(sig != this.hzT19Sig)", ci) > 0 && tick.lastIndexOf("if(sig != this.hzT19Sig)", hi) === tick.lastIndexOf("if(sig != this.hzT19Sig)", ci), "hzT19Content runs only behind the content-signature change (an edge, not per frame)");
const head = fnText(as, "hzT19Content").body;
expect(head.indexOf('o.tone = "main"; o.lines = 1; }') >= 0 && head.indexOf("if(nmTf.wordWrap) { nmTf.wordWrap = false; nmTf.multiline = false; }") >= 0 && head.indexOf("o.lines = 1;") < head.indexOf("this.hzT19PromptPill("), "every redraw clears the wrap state first, so other card kinds stay one line");

console.log("pill_wrap_test " + (failed ? "FAILED" : "passed") + " (" + passed + " ok, " + failed + " FAIL)");
process.exit(failed ? 1 : 0);
