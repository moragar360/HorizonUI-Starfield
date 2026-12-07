// Hover + Container off must restore the game's stock prompt the same frame, without a save/reload.
// Round 2: forcing holder/activation to alpha 1 left a white unstyled bar with empty key boxes (KeepHold had
// set unused Button1_mc visible=true without a snapshot, and restore only wrote alpha, not visible). Horizon
// snapshots alpha+visible before every write (HideA, Hide, KeepHold) and restores both.
// Round 3 (qmfix_0435n in game): only the leader line came back. Vanilla holder rollOn / Header AnimIn
// still had Header / glyphs at alpha 0 when HideA first ran, so restore wrote 0. HideA now stores 1 for
// that case (the shown state). Restore applies orig only (no second hidden-list write). When the feature
// is off the tick never touches those clips.
// Run: node tests/hover_vanilla_restore_test.js
// 0.44.1: the hide is a mask now (see hz38HideVanilla); the full on -> live off vs fresh-off check is in fix_0441_test.js.
// Author: Moragar. Last modified: 2026-12-06.
"use strict";
const fs = require("fs");
const path = require("path");
const root = path.join(__dirname, "..");
const SRC = fs.readFileSync(path.join(root, "actionscript", "horizon_block.as"), "utf8").replace(/\r\n/g, "\n");
let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; console.log("ok  " + msg); return; }
	failed++;
	console.error("FAIL " + msg);
}
function fnText(src, name) {
	const re = new RegExp("(?:private|public) function " + name + "\\(([^)]*)\\)[^{]*\\{");
	const m = re.exec(src); if (!m) throw new Error("missing function " + name);
	const brace = m.index + m[0].length - 1; let depth = 0;
	for (let p = brace; p < src.length; p++) { if (src[p] === "{") depth++; else if (src[p] === "}") { depth--; if (depth === 0) return { params: m[1], body: src.slice(brace + 1, p) }; } }
	throw new Error("unbalanced " + name);
}
function toJs(src, name) {
	const f = fnText(src, name);
	const params = f.params.split(",").map((p) => p.trim().split(":")[0].split("=")[0].trim()).filter(Boolean);
	const defs = f.params.split(",").map((p) => p.trim()).filter((p) => /=/.test(p)).map((p) => { const n = p.split(":")[0].trim(); const v = p.split("=")[1].trim(); return "if(" + n + " === undefined) " + n + " = " + v + ";"; }).join("\n");
	const body = f.body
		.replace(/for each\(var (\w+):[\w*]+ in /g, "for (var $1 of ")
		.replace(/var (\w+):[\w*]+/g, "var $1")
		.replace(/([\w.\]\)]+) as (?:Array|MovieClip|Object|DisplayObject|DisplayObjectContainer|TextField|Sprite)\b/g, "$1")
		.replace(/([\w.]+) is Array/g, "Array.isArray($1)")
		.replace(/([\w.]+) is DisplayObjectContainer/g, "($1 && $1.numChildren !== undefined && $1.getChildAt)")
		.replace(/([\w.]+) is TextField/g, "($1 && $1.text !== undefined && $1.numChildren === undefined)")
		.replace(/catch\((\w+):\w+\)/g, "catch($1)")
		.replace(/(^|[^.\w])(HZ\w*)\b/g, "$1this.$2");
	return new Function(...params, defs + "\n" + body);
}

{
	const gb = fnText(SRC, "hz38GiveBackVanilla").body;
	expect(/this\.hzT19Off\(\)/.test(gb) && /this\.hzT19GiveRing\(\)/.test(gb) && !/\.alpha = 1/.test(gb) && !/RolloverActivation/.test(gb), "GiveBackVanilla: hide Horizon's card, restore snapshots, and show the live vanilla ring; it does not force holder/activation to alpha 1");
	expect(!/hzT19HidePromptTree|hzT19HideA|hz38HideVanilla|for each/.test(gb), "GiveBackVanilla does not walk the hide list");
	expect(!/ENTER_FRAME|getTimer|addEventListener/.test(gb), "GiveBackVanilla adds no per-frame work");
	const tick = fnText(SRC, "hzT19Tick").body;
	expect(!/hz38GiveBackVanilla/.test(tick), "the per-frame hover tick never calls GiveBackVanilla");
	expect((SRC.match(/this\.hz38GiveBackVanilla\(\)/g) || []).length === 2, "GiveBackVanilla runs on the two ShowTarget falling edges only");
	expect(/if\(this\.hzShowTarget && !bv\) \{ this\.hz38GiveBackVanilla\(\); \}/.test(SRC), "F11 live toggle: falling edge restores vanilla this frame");
	expect(/if\(this\.hzShowTarget && !wantTg\) \{ this\.hz38GiveBackVanilla\(\); \}/.test(SRC), "settings apply: falling edge restores vanilla this frame");
	expect(/if\(!this\.hzShowTarget\)/.test(tick) && tick.indexOf("if(!this.hzShowTarget)") < tick.indexOf("hzT19BtnSync"), "when the feature is off the tick returns before any vanilla prompt clip read or hide");
	const firstOff = tick.slice(tick.indexOf("if(!this.hzShowTarget)"), tick.indexOf("return;"));
	expect(/hzTgOrig/.test(firstOff) && /hzT19Off/.test(firstOff) && /hzT19GiveRing/.test(firstOff),
		"Hover-off tick restores orig and the live ObjectRing clips (not only the hide list or Horizon card)");
	const apply = fnText(SRC, "hzL10nApplyHud").body;
	expect(/hzT19Sig = ""/.test(apply) && /if\(!this\.hzShowTarget\)/.test(apply) && /hzT19Off\(\)/.test(apply) && /hzT19GiveRing\(\)/.test(apply),
		"language apply / rebuild with Hover off restores vanilla and the live ring, and does not add a third GiveBackVanilla");
	expect(!/hz38GiveBackVanilla/.test(apply), "language apply uses hzT19Off, not a third GiveBackVanilla");
	const tgTick = fnText(SRC, "hzTgTick").body;
	const offBlk = tgTick.slice(tgTick.indexOf("if(!on)"), tgTick.indexOf("if(!on)") + 280);
	expect(/hzTgOrig/.test(offBlk) && /hzTgRestore/.test(offBlk),
		"Container-off / !on restores orig snapshots so the stock prompt comes back");
	const van = fnText(SRC, "hz38Vanilla").body;
	expect(!/\.alpha\s*=[^=]|\.visible\s*=[^=]/.test(van.replace(/^\s*\/\/.*$/gm, "")), "0.44.1: the per-frame vanilla rule writes no alpha or visible on the game's prompt (a script alpha write takes a clip off its timeline)");
	expect(!/hz38GiveBackVanilla/.test(van), "the per-frame vanilla rule does not double as the off-edge restore");
}

{
	const snap = fnText(SRC, "hzTgSnap").body;
	expect(/hzTgOrigD\.indexOf\(d\)/.test(snap) && !/vis = true/.test(snap) && /\.push\(\{"d":d,"v":vis,"a":a,"sx":sx,"sy":sy\}\)/.test(snap),
		"hzTgSnap records the game's alpha, visible, and scale once per clip and does not pin a shown state");
	expect(/hideA:Boolean = false/.test(fnText(SRC, "hzTgSnap").params), "hzTgSnap hideA defaults false so KeepHold / Hide keep the real visible flag");
	expect(!/ENTER_FRAME|getTimer|addEventListener/.test(snap), "hzTgSnap adds no per-frame work");
	const hideA = fnText(SRC, "hzT19HideA").body;
	expect(hideA.indexOf("this.hzTgSnap(d, true)") >= 0 && hideA.indexOf("this.hzTgSnap(d, true)") < hideA.indexOf("d.alpha = 0"), "HideA snapshots the name row before it writes alpha");
	expect(!/\(nameRow \|\| shell\) && d\.alpha < 0\.05\) \? 1 : d\.alpha/.test(hideA), "HideA does not upgrade a roll-on alpha of 0 into a stored shown alpha");
	expect(/hz38PromptShell\(dd\) \|\| this\.hz38NameRow\(dd\)/.test(fnText(SRC, "hzTgRestore").body) && /dd\.visible && dd\.alpha < 0\.05/.test(fnText(SRC, "hzTgRestore").body) && !/dd\.visible = true/.test(fnText(SRC, "hzTgRestore").body.match(/hz38PromptShell[\s\S]*?continue/)[0]), "restore does not write visible on the name row or the activation holder");
	expect(/hz38NameRow/.test(hideA) && /hz38PromptShell/.test(hideA) && /d\.name == "Header_mc"/.test(fnText(SRC, "hz38NameRow").body) && /d\.name == "RolloverActivationHolder_mc"/.test(fnText(SRC, "hz38PromptShell").body), "the timeline-owned clips are Header_mc and the activation holder");
	const hide = fnText(SRC, "hzTgHide").body;
	expect(hide.indexOf("this.hzTgSnap(d)") >= 0 && hide.indexOf("this.hzTgSnap(d)") < hide.indexOf("d.visible = false"), "Hide snapshots before it writes visible");
	const kh = fnText(SRC, "hzT19KeepHold").body;
	expect(/this\.hzTgSnap\(d\)/.test(kh) && /this\.hzTgSnap\(p\)/.test(kh) && kh.indexOf("this.hzTgSnap(d)") < kh.indexOf("d.visible = true"), "KeepHold snapshots the button and each parent before visible/alpha writes");
	const rest = fnText(SRC, "hzTgRestore").body;
	expect(/dd\.alpha = Number\(s\.a\)/.test(rest) && /dd\.visible = Boolean\(s\.v\)/.test(rest) && /s\.d as DisplayObject/.test(rest), "restore writes both snapshotted properties (alpha and visible)");
	expect(/if\(hadOrig\)/.test(rest) && /else[\s\S]*this\.hzTgHidden/.test(rest), "restore applies orig and does not replay the hide-walk list over it");
	expect(/hzT19HcValid = false/.test(rest), "restore invalidates the hide-walk cache so the next off frame cannot re-zero art");
	for (const n of ["hzT19HideA", "hzT19KeepHold", "hzTgHide"]) {
		const b = fnText(SRC, n).body;
		expect(!/textColor|setTextFormat|defaultTextFormat|colorTransform|gotoAndStop|gotoAndPlay|filters\s*=/.test(b), n + " only writes alpha/visible on vanilla prompt clips");
	}
}

function clip(name, vis, a, parent) {
	return { name: name, visible: vis, alpha: a, parent: parent || null };
}

function makeHost() {
	const hud = { name: "hud" };
	const holder = clip("holder", true, 1, hud);
	const header = clip("headerBg", true, 1, holder);   // dark name-bar fill
	const used = clip("Button2_mc", true, 1, holder);    // TALK
	const unused = clip("Button1_mc", false, 1, holder); // empty key box if KeepHold sticks
	const glyph = clip("PCButton_mc", true, 1, used);    // the E / A glyph inside TALK
	const h = {
		RolloverWidget_mc: { RolloverActivationHolder_mc: holder, RolloverActivation_mc: holder },
		hzTgHidden: [],
		hzTgHidA: [],
		hzTgOrig: [],
		hzTgOrigD: [],
		hzT19HcRec: false,
		HorizonTarget_mc: { visible: true },
		hzTg19: { visible: true },
		hzT19ActCached: "x", hzT19ItemsCached: "y", hzT19Sig: "z", hzT19BarSig: "b", hzT19HoldSig: "h",
		hzT19BarOn: false, hzT19BarG: null,
		hzT19HcValid: true, hzT19HcDue: false, hz38VanShown: false,
		hzShowTarget: true,
		hzVanMasks: [], hzVanPool: [], hzRingTintKey: -1, hzRingTintMark: null,
		hzT19BtnClip: function(_aw, t) { return t === 0 ? used : (t === 1 ? unused : null); },
	};
	for (const n of ["hzTgSnap", "hzTgRestore", "hzT19HideA", "hzT19KeepHold", "hzT19ResetPay", "hzT19Off", "hzT19GiveRing", "hzVanUnmaskAll", "hzRingUntint", "hz38GameOwns", "hz38SnapGame", "hz38NameRow", "hz38PromptShell", "hz38StockKids", "hz38StockLive", "hz38GiveBackVanilla"]) h[n] = toJs(SRC, n).bind(h);
	return { h, holder, header, used, unused, glyph };
}

{
	const { h, holder, header, used, unused, glyph } = makeHost();
	h.hzT19HideA(header);
	h.hzT19HideA(glyph);
	h.hzT19KeepHold(null);
	expect(header.alpha === 0 && glyph.alpha === 0, "HideA zeros the name-bar fill and the key glyph");
	expect(unused.visible === true && unused.alpha === 1, "KeepHold forces the unused key box visible (the empty rounded box)");
	expect(used.visible === true, "the used TALK button stays visible for the hold meter");
	expect(h.hzTgOrig.length >= 4, "every modified clip is in the snapshot (header, glyph, used, unused, parents)");
	const origUnused = h.hzTgOrig.filter((o) => o.d === unused)[0];
	const origGlyph = h.hzTgOrig.filter((o) => o.d === glyph)[0];
	const origHeader = h.hzTgOrig.filter((o) => o.d === header)[0];
	expect(origUnused && origUnused.v === false && origUnused.a === 1, "unused key box was snapshotted at visible false before KeepHold");
	expect(origGlyph && origGlyph.a === 1 && origGlyph.v === true, "glyph was snapshotted at alpha 1 before HideA");
	expect(origHeader && origHeader.a === 1 && origHeader.v === true, "name-bar fill was snapshotted at alpha 1 before HideA");
	h.hz38GiveBackVanilla();
	expect(header.alpha === 1 && header.visible === true, "name-bar fill is back (not a plain white unstyled bar)");
	expect(glyph.alpha === 1 && glyph.visible === true, "TALK glyph is back (not an empty rounded key box)");
	expect(unused.visible === false && unused.alpha === 1, "unused key box is hidden again (the two empty boxes on the row below)");
	expect(used.visible === true && used.alpha === 1, "used TALK button is still visible");
	expect(holder.alpha === 1 && holder.visible === true, "holder stays at its snapshotted 1 (not force-written)");
	expect(h.hzTgOrig.length === 0 && h.hzTgHidden.length === 0, "snapshot and hide list are cleared");
	expect(!h.HorizonTarget_mc.visible && !h.hzTg19.visible, "Horizon's card is off");
	expect(h.hz38VanShown === true, "vanilla is marked shown so the next tick does not hide it again");
	expect(h.hzT19HcValid === false && h.hzT19HcDue === true, "hide cache is invalidated (no stale hide walk)");
	expect(h.hzT19Sig === "", "payload fingerprints reset with the card");
}

{
	const { h, unused } = makeHost();
	h.hzT19KeepHold(null);
	h.hzTgHidden = [];
	expect(unused.visible === true, "KeepHold alone shows the unused key box");
	h.hzT19Off();
	expect(unused.visible === false, "Off restores KeepHold snapshots even when the hide list is empty");
}

{
	const { h, holder } = makeHost();
	holder.alpha = 0.4;
	h.hzTgSnap(holder);
	holder.alpha = 1;
	h.hz38GiveBackVanilla();
	expect(holder.alpha === 0.4, "GiveBackVanilla restores the snapshotted holder alpha; it does not force 1");
}

{
	const { h, unused, glyph } = makeHost();
	h.hzT19HideA(glyph);
	h.hzT19KeepHold(null);
	h.hzTgSnap(glyph);
	h.hzTgSnap(unused);
	expect(h.hzTgOrig.filter((o) => o.d === glyph).length === 1 && h.hzTgOrig.filter((o) => o.d === unused).length === 1, "a second snap of the same clip does not replace the original");
}

{
	const { h, header, unused, glyph } = makeHost();
	header.alpha = 0;
	glyph.alpha = 0;
	const nameRow = clip("Header_mc", true, 0);
	h.hzT19HideA(header);
	h.hzT19HideA(glyph);
	h.hzT19HideA(nameRow);
	h.hzT19KeepHold(null);
	const origHeader = h.hzTgOrig.filter((o) => o.d === header)[0];
	const origGlyph = h.hzTgOrig.filter((o) => o.d === glyph)[0];
	const origName = h.hzTgOrig.filter((o) => o.d === nameRow)[0];
	expect(origHeader && origHeader.a === 0 && origGlyph && origGlyph.a === 0, "a faded plate and a faded glyph keep the game's alpha 0");
	expect(origName && origName.a === 0 && origName.v === true, "Header_mc during rollOn stores the game's alpha 0, not a pinned shown alpha");
	h.hz38GiveBackVanilla();
	expect(header.alpha === 0 && glyph.alpha === 0, "the plate and the glyph stay faded, the way vanilla left them");
	expect(nameRow.alpha === 1 && nameRow.visible === true, "a name row Horizon zeroed while the game still has it showing comes back at full alpha");
	expect(unused.visible === false, "unused key box stays hidden");
}

{
	const { h, holder } = makeHost();
	holder.alpha = 0.4;
	h.hzTgSnap(holder);
	holder.alpha = 1;
	h.hz38GiveBackVanilla();
	expect(holder.alpha === 0.4, "KeepHold / generic snap still restores the real captured alpha, not a forced 1");
}

{
	const { h, header, glyph } = makeHost();
	h.hzT19HideA(header);
	h.hzT19HideA(glyph);
	h.hzTgHidden = [];
	header.alpha = 0;
	glyph.alpha = 0;
	h.hzShowTarget = false;
	h.HorizonTarget_mc.visible = false;
	h.hzTg19.visible = false;
	expect(h.hzTgOrig.length > 0 && h.hzTgHidden.length === 0, "orig-only: hide-walk list empty, snapshots remain");
	h.hzT19Off();
	expect(header.alpha === 1 && glyph.alpha === 1 && header.visible === true && glyph.visible === true,
		"orig-only Off brings TALK/TRADE art back (the path the first tick gate now takes)");
	expect(!h.HorizonTarget_mc.visible && !h.hzTg19.visible, "Horizon card stays off after orig-only restore");
}

{
	const { h, header, unused, glyph } = makeHost();
	h.hzT19HideA(header);
	h.hzT19HideA(glyph);
	h.hzT19KeepHold(null);
	h.hzShowTarget = false;
	h.hzT19Sig = "stale-trade";
	h.hzT19Off();
	expect(header.alpha === 1 && glyph.alpha === 1, "language apply with Hover off restores name bar and TALK/TRADE glyph");
	expect(unused.visible === false, "language apply with Hover off restores unused key boxes");
	expect(!h.HorizonTarget_mc.visible && !h.hzTg19.visible, "language apply with Hover off hides Horizon's circle");
	expect(h.hzT19Sig === "", "language apply / Off clears the pill signature so TRADE restamps when Hover is on again");
}

{
	const { h, header, glyph } = makeHost();
	header.visible = false;
	header.alpha = 0;
	glyph.visible = false;
	glyph.alpha = 0;
	const nameRow = clip("Header_mc", false, 0);
	h.hzT19HideA(header);
	h.hzT19HideA(glyph);
	h.hzT19HideA(nameRow);
	const origHeader = h.hzTgOrig.filter((o) => o.d === header)[0];
	const origGlyph = h.hzTgOrig.filter((o) => o.d === glyph)[0];
	const origName = h.hzTgOrig.filter((o) => o.d === nameRow)[0];
	expect(origHeader && origHeader.v === false && origGlyph && origGlyph.v === false, "a hidden plate and a hidden glyph keep visible false");
	expect(origName && origName.v === false && origName.a === 0, "HideA during AnimIn stores the name row hidden when the game has not shown it");
	h.hzShowTarget = false;
	h.HorizonTarget_mc.visible = false;
	h.hzTg19.visible = false;
	h.hzT19Off();
	expect(header.visible === false && glyph.visible === false, "the plate and the extra glyph stay hidden");
	expect(nameRow.visible === false, "Hover-off does not pin a name row the game had already hidden");
}

{
	const { h } = makeHost();
	const reticle = clip("Reticle_mc", true, 1);
	const stale = clip("staleLine", true, 1);
	const live = clip("liveLine", true, 1);
	const rw = { Reticle_mc: reticle, numChildren: 1, getChildAt: function () { return live; } };
	h.RolloverWidget_mc = rw;
	h.hzT19HideA(reticle);
	h.hzT19HideA(stale);
	live.alpha = 0;
	live.visible = false;
	const m1 = { name: "m1" }, m2 = { name: "m2" };
	reticle.mask = m1; live.mask = m2;
	h.hzVanMasks.push({ d: reticle, m: m1, p: null }, { d: live, m: m2, p: null });
	h.hz38GiveBackVanilla();
	expect(reticle.mask === null && live.mask === null && h.hzVanMasks.length === 0 && h.hzVanPool.length === 2, "0.44.1: live toggle-off takes Horizon's masks off Reticle_mc and the leader line, once");
	expect(reticle.alpha === 1 && reticle.visible === true, "Reticle_mc keeps the state the game gave it (an old snapshot still restores)");
	expect(live.alpha === 0 && live.visible === false, "0.44.1: live toggle-off does not force the game's hidden leader line shown (the ghost leader)");
	expect(stale.alpha === 1, "orig restore still writes the snapshotted stale Shape");
	const give = fnText(SRC, "hzT19GiveRing").body;
	expect(!/ENTER_FRAME|getTimer|addEventListener/.test(give), "GiveRing adds no per-frame work");
	expect(!/RolloverActivation/.test(give), "GiveRing does not touch the activation widget");
	expect(!/\.visible\s*=|\.alpha\s*=/.test(give + fnText(SRC, "hzRingUntint").body), "0.44.1: GiveRing writes no visible or alpha (it only removes masks and undoes a ring tint Horizon made)");
}

{
	const { h, unused } = makeHost();
	const box = clip("Background_mc", true, 0);
	box.scaleX = 0;
	box.scaleY = 0;
	const panel = {
		name: "RolloverActivation_mc",
		visible: true,
		alpha: 1,
		scaleX: 1,
		scaleY: 1,
		numChildren: 2,
		getChildAt: function (i) { return i === 0 ? box : unused; }
	};
	unused.alpha = 1;
	unused.visible = false;
	unused.scaleX = 1;
	unused.scaleY = 1;
	h.RolloverWidget_mc = { RolloverActivation_mc: panel, RolloverActivationHolder_mc: panel };
	h.hz38GiveBackVanilla();
	expect(box.alpha === 0 && box.visible === true && box.scaleX === 0 && box.scaleY === 0, "a faded collapsed box the snapshot missed stays faded");
	expect(unused.visible === false && unused.alpha === 1, "an unused key box that is already hidden stays hidden");
	const live = fnText(SRC, "hz38StockLive").body + fnText(SRC, "hz38StockKids").body;
	expect(!/alpha = 1|visible = true|scaleX = 1/.test(live), "the stock pass does not force a faded child shown");
	expect(!/ENTER_FRAME|getTimer|addEventListener|GSN|getLineMetrics/.test(live), "the stock-card pass is not a frame loop and does not look for a mod");
	const tick = fnText(SRC, "hzT19Tick").body;
	const off = tick.indexOf("if(!this.hzShowTarget)");
	const ret = tick.indexOf("return;", off);
	expect(off >= 0 && ret > off && tick.slice(off, ret).indexOf("hzT19Off") >= 0, "the off tick restores snapshots only on the edge that still has a card or a snapshot");
	expect(tick.indexOf("hz38StockKids", ret) < 0, "later frames of the hover tick do not walk the prompt");
	const tree = fnText(SRC, "hzT19HidePromptTree").body;
	expect(/hz38GameOwns\(ch\)/.test(tree) && /hzT19HideA\(ch, true\)/.test(tree), "the hide walk alpha-hides the game's item card without treating it as prompt art");
}

function panelChild(name, vis, alpha, text) {
	const c = clip(name, vis, alpha);
	c.scaleX = 1;
	c.scaleY = 1;
	c.text = text;
	c.numChildren = 0;
	c.getChildAt = function () { return null; };
	return c;
}

function activation(parts) {
	return {
		name: "RolloverActivation_mc",
		visible: true,
		alpha: 1,
		scaleX: 1,
		scaleY: 1,
		numChildren: parts.length,
		getChildAt: function (i) { return parts[i]; }
	};
}

function stockHost(parts) {
	const { h } = makeHost();
	const aw = activation(parts);
	h.RolloverWidget_mc = { RolloverActivation_mc: aw, RolloverActivationHolder_mc: aw, visible: true };
	h.hzT19HoldMeterName = function () { return false; };
	h.hzT19IsHoldBtn = function () { return false; };
	h.hzT19OnHoldPathA = function () { return false; };
	h.hzT19HcBox = function () {};
	h.hzT19HidePromptTree = toJs(SRC, "hzT19HidePromptTree").bind(h);
	return { h, aw };
}

{
	const nameLine = panelChild("NameLine1_tf", true, 1, "$NAME_LINE1");
	const stat = panelChild("Stat1_tf", true, 0, "$STAT $000");
	const dmg = panelChild("Dmg_tf", true, 1, "$DMG $000");
	const card = panelChild("RolloverItemCard_mc", false, 1, "");
	card.numChildren = 3;
	card.getChildAt = function (i) { return [nameLine, stat, dmg][i]; };
	const header = panelChild("Header_mc", true, 1, "Sarah Morgan");
	const talk = panelChild("Button2_mc", true, 1, "TALK");
	const { h, aw } = stockHost([header, card, talk]);
	h.hzShowTarget = true;
	h.hzT19HidePromptTree(aw, []);
	expect(card.alpha === 0 && card.visible === false, "while the Horizon card is up, the NPC item card is alpha-hidden and stays not visible");
	expect(stat.alpha === 0 && stat.text === "$STAT $000", "the stat grid is not rewritten and is not forced shown while the card is up");
	h.hzShowTarget = false;
	h.hz38GiveBackVanilla();
	expect(card.visible === false && card.alpha === 1, "Target card off restores the NPC item card to the hidden state the game had");
	expect(nameLine.text === "$NAME_LINE1" && stat.alpha === 0 && dmg.text === "$DMG $000", "placeholder lines stay unbound and the faded stat cell stays faded");
	expect(header.alpha === 1 && header.visible === true && talk.visible === true, "the NPC name row and TALK button come back");
	aw.visible = false;
	h.hz38StockKids(aw, 0);
	expect(card.visible === false, "after the target goes away, the stock pass does not show the item card");
	aw.visible = true;
	card.visible = false;
	card.alpha = 1;
	h.hz38StockKids(aw, 0);
	expect(card.visible === false && stat.alpha === 0, "a later NPC prompt does not gain the placeholder panel");
}

{
	const dmg = panelChild("Dmg_tf", true, 1, "12");
	const card = panelChild("RolloverItemCard_mc", true, 1, "");
	card.numChildren = 1;
	card.getChildAt = function () { return dmg; };
	const list = panelChild("ContainerList_mc", true, 1, "");
	const value = panelChild("ItemValueWeight_mc", true, 1, "10");
	const header = panelChild("Header_mc", true, 0, "");
	const { h, aw } = stockHost([header, card, list, value]);
	h.hzT19HidePromptTree(aw, []);
	expect(card.alpha === 0 && list.alpha === 0 && value.alpha === 0, "a weapon and a container panel are alpha-hidden while Horizon's card is up");
	expect(dmg.alpha === 1 && dmg.text === "12", "the weapon's filled damage line is not walked or cleared");
	h.hz38GiveBackVanilla();
	expect(card.visible === true && card.alpha === 1, "Target card off puts the weapon stats panel back the way the game was showing it");
	expect(list.visible === true && list.alpha === 1, "Target card off puts the container list back the way the game was showing it");
	expect(value.visible === true && value.alpha === 1 && value.text === "10", "the value line comes back with the game's text");
	expect(header.visible === true && header.alpha === 1, "the name header still comes back from a mid-rollOn alpha of 0");
	expect(dmg.text === "12" && dmg.alpha === 1, "the filled weapon stat stays filled");
}

{
	const bar = panelChild("BGAnim1_mc", true, 0, "");
	const shadow = panelChild("Shadow_tf", false, 0, "SARAH");
	const header = panelChild("Header_mc", true, 1, "SARAH MORGAN");
	header.numChildren = 2;
	header.getChildAt = function (i) { return i === 0 ? bar : shadow; };
	const backer = panelChild("Background_mc", true, 0, "");
	const talk = panelChild("Button2_mc", true, 1, "TALK");
	talk.numChildren = 1;
	talk.getChildAt = function () { return backer; };
	const empty = panelChild("DirectionButton_mc", false, 0, "");
	const door = panelChild("DoorIcon_mc", true, 1, "");
	const { h, aw } = stockHost([header, talk, empty, door]);
	h.hzT19IsHoldBtn = function (d) { return d === talk; };
	h.hzT19HideBtnArt = toJs(SRC, "hzT19HideBtnArt").bind(h);
	h.hzT19HidePromptTree(aw, [talk]);
	expect(backer.alpha === 0 && empty.visible === false, "while the card is up, the TALK plate and the empty box are not forced on");
	h.hz38GiveBackVanilla();
	expect(header.alpha === 1 && header.visible === true && header.text === "SARAH MORGAN", "an NPC name comes back as one string");
	expect(bar.alpha === 0 && bar.visible === true && shadow.visible === false && shadow.alpha === 0, "the white name bar and the second copy of the first word stay as vanilla left them");
	expect(backer.alpha === 0 && backer.visible === true, "TALK has no extra plate behind it");
	expect(talk.visible === true && talk.alpha === 1, "TALK stays shown");
	expect(empty.visible === false && empty.alpha === 0, "the empty outlined box under TRADE stays hidden");
	expect(door.visible === true && door.alpha === 1, "a door icon the game was showing stays showing");
}

{
	const card = panelChild("RolloverItemCard_mc", false, 1, "");
	const { h, aw } = stockHost([card]);
	h.hzT19HidePromptTree(aw, []);
	card.visible = true;
	card.alpha = 1;
	h.hzT19HidePromptTree(aw, []);
	h.hz38GiveBackVanilla();
	expect(card.visible === true && card.alpha === 1, "a weapon looked at after a person restores the panel the game is now showing");
}

{
	// New Atlantis, looking at a person with the target card off: the holder was snapshotted
	// at roll-on alpha 0, so only the leader line (outside the holder) came back.
	const holder = panelChild("RolloverActivationHolder_mc", true, 0, "");
	const header = panelChild("Header_mc", true, 1, "Sarah Morgan");
	const talk = panelChild("Button2_mc", true, 1, "TALK");
	const trade = panelChild("Button1_mc", true, 1, "TRADE");
	const bar = panelChild("BGAnim1_mc", true, 0, "");
	const shadow = panelChild("Shadow_tf", false, 0, "SARAH");
	const backer = panelChild("Background_mc", true, 0, "");
	const empty = panelChild("DirectionButton_mc", false, 1, "");
	const door = panelChild("DoorIcon_mc", true, 1, "");
	const list = panelChild("ContainerList_mc", true, 1, "");
	const item = panelChild("ItemValueWeight_mc", true, 1, "10");
	const { h } = makeHost();
	h.hzT19HideA(holder);
	h.hzT19HideA(header);
	h.hzT19HideA(bar);
	h.hzT19HideA(shadow);
	h.hzT19HideA(backer);
	h.hzT19HideA(talk);
	h.hzT19HideA(trade);
	h.hzT19HideA(empty);
	h.hzT19HideA(door);
	h.hzT19HideA(list);
	h.hzT19HideA(item);
	const origHolder = h.hzTgOrig.filter((o) => o.d === holder)[0];
	const origBar = h.hzTgOrig.filter((o) => o.d === bar)[0];
	const origEmpty = h.hzTgOrig.filter((o) => o.d === empty)[0];
	expect(origHolder && origHolder.a === 0 && origHolder.v === true, "the activation holder stores the roll-on alpha the game had");
	expect(origBar && origBar.a === 0, "the white name bar keeps the game's alpha 0");
	expect(origEmpty && origEmpty.v === false, "the unused box stays hidden in the snapshot");
	h.hz38GiveBackVanilla();
	expect(holder.alpha === 1 && holder.visible === true, "Target card off shows the holder, so the name and the prompts are not left behind the leader line");
	expect(header.alpha === 1 && header.visible === true && header.text === "Sarah Morgan", "the NPC name is visible");
	expect(talk.alpha === 1 && talk.visible === true && talk.text === "TALK", "TALK is visible");
	expect(trade.alpha === 1 && trade.visible === true && trade.text === "TRADE", "TRADE is visible");
	expect(bar.alpha === 0, "the white name bar stays faded");
	expect(shadow.visible === false && shadow.alpha === 0, "the second name stays hidden");
	expect(backer.alpha === 0, "the plate behind the prompts stays faded");
	expect(empty.visible === false, "the empty box stays hidden");
	expect(door.alpha === 1 && door.visible === true, "a door icon the game was showing comes back");
	expect(list.alpha === 1 && list.visible === true, "a container list the game was showing comes back");
	expect(item.alpha === 1 && item.visible === true && item.text === "10", "an item value line the game was showing comes back");
}

{
	const holder = panelChild("RolloverActivationHolder_mc", true, 0, "");
	const { h } = makeHost();
	h.hzTgSnap(holder);
	holder.alpha = 1;
	const orig = h.hzTgOrig.filter((o) => o.d === holder)[0];
	expect(orig && orig.a === 0 && orig.v === true, "a direct snap of the holder stores the roll-on alpha, not a pinned 1");
	h.hz38GiveBackVanilla();
	expect(holder.alpha === 1 && holder.visible === true, "giving the prompt back does not write the holder's roll-on 0 over an alpha the game already raised");
	holder.visible = false;
	holder.alpha = 0.2;
	h.hzTgSnap(holder);
	h.hz38GiveBackVanilla();
	expect(holder.visible === false && holder.alpha === 0.2, "after roll-off, restore does not pin the holder visible or repaint its fade");
}

console.log("hover vanilla restore: " + passed + " ok, " + (failed ? failed + " FAILED" : "all passed"));
process.exit(failed ? 1 : 0);
