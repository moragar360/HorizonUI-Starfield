// The mission toast's hold hint. Vanilla shows one "$SET MISSION ACTIVE" hold, on the first new quest
// that is not already active. Horizon copies that hint onto the matching toast and does not send the event.
// Run: node tests/quest_hold_hint_test.js
"use strict";

const fs = require("fs");
const path = require("path");
const { root, stripComments, fnText, bind, baseHost, expect, finish } = require("./lib/r3");

const src = stripComments(fs.readFileSync(path.join(root, "actionscript", "comms", "hzc_block.as"), "utf8").replace(/\r\n/g, "\n"));

function body(name) {
	const f = fnText(src, name);
	expect(!!f, "function " + name);
	return f ? f.body : "";
}

const hint = body("hzcHoldHint");
const eligible = body("hzcHoldEligible");
const frame = body("hzcToastFrame");
const draw = body("hzcToastDraw");
const from = body("hzcToastFrom");
const alpha = body("hzcAlphaFor");

expect(hint.indexOf("IsShowingThisQuest") >= 0 && hint.indexOf("IsShowingInputButton") >= 0, "the hint is the quest the game's button is showing");
expect(body("hzcHoldKey").indexOf("PCButtonInstance_mc") >= 0 && hint.indexOf("hzcHoldKey") >= 0 && hint.indexOf("Label_tf") >= 0, "the key and the label come from the game's button, and a shown PC key wins");
expect(hint.indexOf("dispatchEvent") < 0 && hint.indexOf("Quest.SetActive") < 0, "the toast does not send the event and does not call Quest.SetActive");
expect(hint.indexOf("One Small Step") < 0 && eligible.indexOf("One Small Step") < 0, "the hold is not limited to One Small Step");
expect(eligible.indexOf("QUEST_ADDED") >= 0 && eligible.indexOf("OBJECTIVE_ADDED") >= 0 && eligible.indexOf("bIsMiscQuest") >= 0 && eligible.indexOf("bActiveQuest") >= 0, "a new quest or a new miscellaneous objective can grow the hint, unless it is already active");
expect(from.indexOf("hzcHoldHint") >= 0 && from.indexOf("hzcHoldTaken") >= 0 && draw.indexOf("e.hint") >= 0, "the toast stores the hint and draws it");
expect(from.indexOf("QUEST_SET_ACTIVE") >= 0 && from.indexOf("HDT_QUEST_TEXT_UPDATED") >= 0 && from.indexOf("st = 0") >= 0, "a quest marked active and a quest-text update use the mission toast");
expect(body("hzcOnLoc").indexOf('hzcCardPush("game","place","LOCATION","LOCATION"') >= 0 && body("hzcLocCover").indexOf("hzcBanHold(false, on)") >= 0 && body("hzcBanApply").indexOf("b.alpha = 0") >= 0 && body("hzcBanner").indexOf("hzcBanHold(true, want)") >= 0 && src.indexOf("hzcLocA") < 0, "a planet location and a scan share one saved alpha");
expect(frame.indexOf("holdN) < 8") >= 0 && frame.indexOf("hzcHoldTaken") >= 0 && frame.indexOf("addEventListener") < 0, "a missing key is retried on the existing toast frame, and another quest's button stops the look");
expect(frame.indexOf("holdKey.length > 0 || int(e.holdN) >= 8") >= 0, "an empty key keeps the retry until the key arrives or the 8 frames end");
expect(frame.indexOf('holdKey = this.hzcKbm() ? "L" : "MENU"') >= 0 && frame.indexOf("holdKey.length == 0 && int(e.holdN) >= 8") >= 0, "an empty key falls back to QuickMission's default for the last input device (L on keyboard, MENU on a controller) when the look ends");
expect(frame.indexOf("holdKey.length > 0 || this.hzcHoldTaken()") < 0, "a showing button with an empty key does not end the retry");
expect(from.indexOf("hintKey.length == 0") >= 0, "a toast does not commit the hold line while the key text is empty");
expect(frame.indexOf("drawRoundRect") < 0 && frame.indexOf("hzcHoldRow") < 0, "the toast frame does not draw the hold line");
expect(alpha.indexOf("hzcToastOn") < 0 && alpha.indexOf("HideQuestPopupsWhileScanning) == 1) { return 0; }") >= 0, "a mission toast does not zero the banner; scanning can still hide it");
expect(body("hzcMuteBanner").indexOf("SetMissionActiveButton_mc") >= 0 && body("hzcMuteBanner").indexOf("ch.alpha = 1") >= 0, "the set-active button stays at alpha 1 so the game's hold still arrives");

const row = body("hzcHoldRow") + (src.indexOf("private function hzcCapDraw(") >= 0 ? body("hzcCapDraw") : "");   // 0.44.1 round 5: the cap drawing is shared
expect(row.indexOf("hzcKeyBox") >= 0 && row.indexOf('this.hzcSet(kt,key,"hnm"') >= 0 && row.indexOf("textWidth") >= 0 && row.indexOf("textHeight") >= 0 && row.indexOf('font = "Exo') < 0 && row.indexOf('"$Horizon') < 0, "the key cap uses hzcSet and the measured text, not a hardcoded face");
expect(draw.indexOf("if(hasHint)") >= 0 && draw.indexOf("HZC_EDGE") >= 0 && draw.indexOf("g.moveTo(tx,divY)") >= 0, "the divider is the edge color and only the hold branch draws it");
expect(draw.indexOf("Math.round((hasLine ? 88 : 66) * z + (hasSub ? 22 * z : 0))") >= 0, "a toast with no hold line keeps its height");
expect(draw.indexOf('this.hzcSet(hd,this.hzcLt(String(HZC_TST_HEAD[st])),"nm",13 * z') >= 0, "the header stays 13 px before scale");
expect(draw.indexOf('this.hzcSet(tt,String(e.title).toUpperCase(),"nm",19 * z') >= 0, "the title stays 19 px before scale");
expect(draw.indexOf('this.hzcSet(ln,String(e.line),"rg",16 * z') >= 0, "the objective line stays 16 px before scale");
expect(row.indexOf("this.hzcHoldFs()") >= 0 && /hzcHoldFs\(\) : Number \{ return 13; \}/.test(src) && row.indexOf("drawRoundRect") >= 0 && row.indexOf("embedFonts = true") >= 0 && row.indexOf('this.hzcSet(kt,key,"hnm",hs') >= 0, "the hold row is the agreed 13 px (not scaled with the toast), re-applies hzcSet after the field is sized, and is a rounded cap");
expect(body("hzcToastDraw").indexOf("var hsH:Number = this.hzcHoldFs();") >= 0 && body("hzcToastDraw").indexOf('this.hzcSet(probe,hintKey,"hnm",hsH') >= 0, "the toast height measures the same 13 px HUD-font cap the row draws");
expect(row.indexOf('this.hzcSet(hold,this.hzcLt("HOLD"),"hrg"') >= 0 && row.indexOf("if(key != null && key.length > 0)") >= 0, "HOLD and the label stay, and the cap is skipped when the game gave no key");
expect(hint.indexOf('["A","X","Y","B"]') < 0 && row.indexOf('["A","X","Y","B"]') < 0, "the toast does not invent a controller letter");

function toastH(z, hasLine, hasSub, hasHint) {
	let h = Math.round((hasLine ? 88 : 66) * z + (hasSub ? 22 * z : 0));
	if (hasHint) {
		const hs = 13;
		const hintH = hs + Math.max(6, Math.round(hs * 0.5)) * 2;
		h += Math.round(hintH + 12 * z);
	}
	return h;
}
expect(toastH(1, true, false, false) === 88 && toastH(1, false, false, false) === 66, "no hold line leaves the 88 and 66 heights");
expect(toastH(1, true, true, false) === 110, "an optional line still adds 22 and no more");
expect(toastH(1, true, false, true) === 88 + Math.round((13 + Math.max(6, Math.round(13 * 0.5)) * 2) + 12), "the hold line grows the toast by the divider and the row");
expect(toastH(0.6, true, false, true) > toastH(0.6, true, false, false), "a small scale still grows only the toast that has a hold line");

// ctl: the game's last input device (IMenu.uiController). Omitted = keyboard and mouse (0).
function menu(children, ctl) {
	const h = baseHost({
		uiController: ctl === undefined ? 0 : ctl,
		IsControllerValueValid() { return true; },
		QuestMessage: { QUEST_ADDED: 3, OBJECTIVE_ADDED: 8 },
		kids: children,
		get numChildren() { return this.kids.length; },
		getChildAt(i) { return this.kids[i]; },
		hzcLt(s) { return s; },
	});
	h.HZC_PADK = {
		A: "A", B: "B", C: "X", D: "Y", E: "VIEW", O: "MENU", G: "LB", L: "RB", I: "LT", N: "RT", Y: "LT", X: "RT",
		F: "LS", H: "LS", K: "RS", M: "RS", 1: "LB+RB", J: "LT+RT",
		a: "A", d: "B", c: "X", b: "Y", z: "VIEW", p: "MENU", g: "LB", m: "RB", j: "LT", o: "RT", y: "LT", x: "RT",
		i: "LS", f: "LS", n: "RS", l: "RS", h: "LB+RB", k: "LT+RT",
		T: "LEFT", U: "RIGHT", V: "DOWN", W: "UP", t: "LEFT", u: "RIGHT", v: "DOWN", w: "UP", q: "D-PAD", r: "D-PAD", s: "D-PAD",
	};
	for (const n of ["hzcBtnText", "hzcKeyText", "hzcPadKey", "hzcConsoleOn", "hzcShownIn", "hzcKbm", "hzcHoldKey", "hzcHoldEligible", "hzcHoldHint", "hzcHoldTaken"]) bind(h, src, n);
	return h;
}

function quest(id, showing, label, key) {
	return {
		IsShowingInputButton: () => showing,
		IsShowingThisQuest: (p) => p && String(p.uQuestID) === String(id),
		SetMissionActiveButton_mc: {
			HoldButton_mc: {
				LabelInstance_mc: { Label_tf: { text: label } },
				PCButtonInstance_mc: { PCButton_tf: { text: key } },
			},
		},
	};
}

const added = (name, id, extra) => Object.assign({ strQuestName: name, uQuestID: id, uType: 3, bActiveQuest: false }, extra || {});
const h0 = menu([]);
expect(h0.hzcHoldEligible(added("One Small Step", 3448)) === true, "One Small Step is eligible the same way as any other new quest");
expect(h0.hzcHoldEligible(added("VIGILANCE: The Signal", 101)) === true, "a mod quest added at the start is eligible");
expect(h0.hzcHoldEligible(added("VIGILANCE: The Signal", 101, { bActiveQuest: true })) === false, "an already active quest does not get the hold");
expect(h0.hzcHoldEligible({ uType: 8, bIsMiscQuest: true }) === true, "a new miscellaneous objective gets the hold");
expect(h0.hzcHoldEligible({ uType: 8, bIsMiscQuest: false }) === false, "a normal new objective does not get the hold");
expect(h0.hzcHoldEligible({ uType: 1, bActiveQuest: true }) === false, "the set-active update itself is not a new hold");

const batch = [
	added("VIGILANCE: The Signal", 101),
	{ strQuestName: "VIGILANCE: The Signal", uQuestID: 101, uType: 8, ObjectiveDataA: [{ strObjectiveText: "Investigate the SOS signal." }] },
	added("Salvage Runner Resupply Contracts", 202),
	added("One Small Step", 3448),
];
let owner = null;
for (const d of batch) {
	if (owner) break;
	if (h0.hzcHoldEligible(d)) owner = d;
}
expect(owner && owner.strQuestName === "VIGILANCE: The Signal", "when several new quests arrive together, the game's one hold button is the first");

const shown = menu([
	quest(101, true, "SET MISSION ACTIVE", "R"),
	quest(202, false, "SET MISSION ACTIVE", "R"),
	quest(3448, false, "SET MISSION ACTIVE", "R"),
]);
const hit = shown.hzcHoldHint(101);
expect(hit && hit.key === "R" && hit.label === "SET MISSION ACTIVE", "the toast for the quest the button is showing copies the key and the label");
expect(shown.hzcHoldHint(202) == null && shown.hzcHoldHint(3448) == null, "the other new quests do not show a hold the game is not offering");
expect(shown.hzcHoldTaken() === true, "a showing button stops the other toasts from looking");

const untranslated = menu([quest(101, true, "$SET MISSION ACTIVE", "$R")]);
const blankKey = untranslated.hzcHoldHint(101);
expect(blankKey && blankKey.key === "" && blankKey.label === "SET MISSION ACTIVE", "an untranslated token is not shown as the key");

const nested = menu([{
	IsShowingInputButton: () => true,
	IsShowingThisQuest: (p) => p && p.uQuestID === 7,
	SetMissionActiveButton_mc: {
		HoldButton_mc: {
			LabelInstance_mc: { Label_tf: { text: "SET MISSION ACTIVE" } },
			PCButtonInstance_mc: { numChildren: 1, getChildAt: () => ({ text: "F" }) },
		},
	},
}]);
const nestedHit = nested.hzcHoldHint(7);
expect(nestedHit && nestedHit.key === "F" && nestedHit.label === "SET MISSION ACTIVE", "a key drawn as a child of the PC button is still read");

const pad = menu([{
	IsShowingInputButton: () => true,
	IsShowingThisQuest: (p) => p && p.uQuestID === 9,
	SetMissionActiveButton_mc: {
		HoldButton_mc: {
			LabelInstance_mc: { Label_tf: { text: "SET MISSION ACTIVE" } },
			PCButtonInstance_mc: { PCButton_tf: { text: "J" } },
			ConsoleButton_mc: { visible: true, ButtonInstance_mc: { ConsoleButton_tf: { text: "a" } } },
		},
	},
}]);
const padHit = pad.hzcHoldHint(9);
expect(padHit && padHit.key === "J" && padHit.label === "SET MISSION ACTIVE", "a shown keyboard key wins over a console clip that is also flagged visible");

const padOnly = menu([{
	IsShowingInputButton: () => true,
	IsShowingThisQuest: (p) => p && p.uQuestID === 9,
	SetMissionActiveButton_mc: {
		HoldButton_mc: {
			LabelInstance_mc: { Label_tf: { text: "SET MISSION ACTIVE" } },
			ConsoleButton_mc: { visible: true, ButtonInstance_mc: { ConsoleButton_tf: { text: "a" } } },
		},
	},
}], 1);
expect(padOnly.hzcHoldHint(9).key === "MENU", "a gamepad Accept glyph is Menu/Start for this hold, never A");

const resolvedL = menu([{
	IsShowingInputButton: () => true,
	IsShowingThisQuest: (p) => p && p.uQuestID === 9,
	SetMissionActiveButton_mc: {
		HoldButton_mc: {
			LabelInstance_mc: { Label_tf: { text: "SET MISSION ACTIVE" } },
			PCButtonInstance_mc: { PCButton_tf: { text: "L" } },
			ConsoleButton_mc: { visible: true, ButtonInstance_mc: { ConsoleButton_tf: { text: "a" } } },
		},
	},
}]);
expect(resolvedL.hzcHoldHint(9).key === "L", "the keyboard cap shows the key the game resolved, L by default");

function padQuest(glyph) {
	return menu([{
		IsShowingInputButton: () => true,
		IsShowingThisQuest: (p) => p && p.uQuestID === 9,
		SetMissionActiveButton_mc: {
			HoldButton_mc: {
				LabelInstance_mc: { Label_tf: { text: "SET MISSION ACTIVE" } },
				ConsoleButton_mc: { visible: true, ButtonInstance_mc: { ConsoleButton_tf: { text: glyph } } },
			},
		},
	}], 1);
}
expect(padQuest("p").hzcHoldHint(9).key === "MENU" && padQuest("O").hzcHoldHint(9).key === "MENU", "the gamepad Menu glyph is MENU");
expect(padQuest("MENU").hzcHoldHint(9).key === "MENU" && padQuest("START").hzcHoldHint(9).key === "MENU", "a Menu or Start label is the Menu button");
expect(padQuest("a").hzcHoldHint(9).key !== "A", "the set-active cap never shows A");

const pcTf = { text: "J" };
const pcInst = { visible: false, PCButton_tf: pcTf };
pcTf.parent = pcInst;
const pcHiddenBtn = {
	LabelInstance_mc: { Label_tf: { text: "SET MISSION ACTIVE" } },
	PCButtonInstance_mc: pcInst,
	ConsoleButton_mc: { visible: true, ButtonInstance_mc: { ConsoleButton_tf: { text: "a" } } },
};
pcInst.parent = pcHiddenBtn;
const pcHidden = menu([{
	IsShowingInputButton: () => true,
	IsShowingThisQuest: (p) => p && p.uQuestID === 9,
	SetMissionActiveButton_mc: { HoldButton_mc: pcHiddenBtn },
}], 1);
expect(pcHidden.hzcHoldHint(9).key === "MENU", "on a controller, a keyboard field the game has hidden does not replace the Menu button, and the cap is never A");
// 0.44.1: the playtest showed [MENU] on keyboard. The device is the game's last-input signal, not which clip is flagged visible.
const kbHidden = menu([{
	IsShowingInputButton: () => true,
	IsShowingThisQuest: (p) => p && p.uQuestID === 9,
	SetMissionActiveButton_mc: { HoldButton_mc: pcHiddenBtn },
}], 0);
expect(kbHidden.hzcHoldHint(9).key === "J", "on keyboard and mouse the cap is the PC key the game resolved, even when the console clip is the one flagged visible");
const kbNoPc = menu([{
	IsShowingInputButton: () => true,
	IsShowingThisQuest: (p) => p && p.uQuestID === 9,
	SetMissionActiveButton_mc: { HoldButton_mc: { LabelInstance_mc: { Label_tf: { text: "SET MISSION ACTIVE" } }, ConsoleButton_mc: { visible: true, ButtonInstance_mc: { ConsoleButton_tf: { text: "a" } } } } },
}], 0);
expect(kbNoPc.hzcHoldHint(9).key === "", "on keyboard and mouse a controller glyph is never the cap (empty, so the toast falls back to L)");
const kbUnset = menu([{
	IsShowingInputButton: () => true,
	IsShowingThisQuest: (p) => p && p.uQuestID === 9,
	SetMissionActiveButton_mc: { HoldButton_mc: { LabelInstance_mc: { Label_tf: { text: "SET MISSION ACTIVE" } }, ConsoleButton_mc: { visible: true, ButtonInstance_mc: { ConsoleButton_tf: { text: "p" } } } } },
}], 0);
kbUnset.IsControllerValueValid = () => false;
expect(kbUnset.hzcHoldHint(9).key === "", "before the game sends a controller value, the toast assumes keyboard (no MENU)");

const unknown = menu([{
	IsShowingInputButton: () => true,
	IsShowingThisQuest: () => true,
	SetMissionActiveButton_mc: {
		HoldButton_mc: {
			LabelInstance_mc: { Label_tf: { text: "SET MISSION ACTIVE" } },
			ConsoleButton_mc: { visible: true, ConsoleButton_tf: { text: "Q" } },
		},
	},
}], 1);
const unknownHit = unknown.hzcHoldHint(9);
expect(unknownHit && unknownHit.key === "" && unknownHit.label === "SET MISSION ACTIVE", "an unknown controller glyph leaves the label and no key");

const none = menu([quest(101, false, "SET MISSION ACTIVE", "R")]);
expect(none.hzcHoldHint(101) == null && none.hzcHoldTaken() === false, "a hidden button has no hint yet");

// The cap is sized from whatever hzcSet measured. Each entry is one Font setting's
// advance and line height, plus a CJK face that is taller than the Latin ones.
function drawHold(advance, lineH, key, zz) {
	const gops = [];
	const kids = [];
	const g = { lineStyle() {}, beginFill() {}, endFill() {}, moveTo() {}, lineTo() {}, curveTo() {}, drawRoundRect() { gops.push([].slice.call(arguments)); } };
	const s = { addChild(c) { kids.push(c); return c; } };
	const h = baseHost({
		hzcLt(v) { return v; },
		// 0.44.1 round 6: Flash's auto-sized field is its text plus the 2 px gutters; a fixed one keeps the width it was given
		hzcField() { const f = { text: "", textWidth: 0, textHeight: 12, _w: 0, height: 0, autoSize: "left", x: 0, y: 0 }; Object.defineProperty(f, "width", { get() { return this.autoSize === "none" ? this._w : this.textWidth + 4; }, set(v) { this._w = v; } }); return f; },
		hzcSet(t, str, role, size, col, spacing, align) {
			t.text = str; t.role = role; t.size = size; t.align = align; t.spacing = spacing;
			t.sets = (t.sets || 0) + 1;
			t.getTextFormat = () => ({ font: "Exo 2" });
			t.textWidth = String(str).length * advance; t.textHeight = lineH;
		},
		hzcFit() {},
	});
	bind(h, src, "hzcKeyBox");
	bind(h, src, "hzcHoldFs");
	bind(h, src, "hzcHoldRow");
	if (src.indexOf("private function hzcCapDraw(") >= 0) bind(h, src, "hzcCapDraw");
	if (src.indexOf("private function hzcCapRing(") >= 0) bind(h, src, "hzcCapRing");
	h.hzcHoldRow(s, g, 0, 0, 400, zz === undefined ? 1 : zz, key, "SET MISSION ACTIVE");
	return { gops, kids };
}
function ColorTransform(rm, gm, bm, am, ro, go, bo, ao) {
	this.redMultiplier = rm; this.greenMultiplier = gm; this.blueMultiplier = bm; this.alphaMultiplier = am;
	this.redOffset = ro; this.greenOffset = go; this.blueOffset = bo; this.alphaOffset = ao;
}
global.flash = { text: { TextFieldAutoSize: { NONE: "none", LEFT: "left" } }, geom: { ColorTransform: ColorTransform } };
const faces = [
	["Game font", 7, 14],
	["Exo 2", 8, 16],
	["Saira", 8.5, 17],
	["Horizon Stellar", 9, 18],
	["Titillium Web", 7.5, 15],
	["CJK", 16, 24],
];
for (const face of faces) {
	for (const zz of [1, 1.5]) {
	const drawn = drawHold(face[1], face[2], face[0] === "CJK" ? "\u6C7A\u5B9A" : "MENU", zz);
	const keyField = drawn.kids.filter((k) => k.role === "hnm")[0];
	const holdField = drawn.kids.filter((k) => k.text === "HOLD")[0];
	// 0.44.1 round 5: the ring is drawn 0.5 px inside the cap box (hzcCapDraw); the box is the ring plus that inset
	const ring = drawn.gops[0];
	const ins = src.indexOf("private function hzcCapDraw(") >= 0 ? 0.5 : 0;
	const pill = ring ? [ring[0] - ins, ring[1] - ins, ring[2] + 2 * ins, ring[3] + 2 * ins] : null;
	expect(!!keyField && keyField.role === "hnm" && holdField && holdField.role === "hrg", face[0] + ": the key and HOLD go through hzcSet in the HUD font roles");
	// 0.44.1 round 6: the key's field sizes itself (no fixed box that cuts the key on the right) and is centered by position
	const auto = keyField.autoSize !== "none";
	expect(keyField.sets >= 2 && (auto || keyField.align === "center") && keyField.embedFonts === true, face[0] + ": after the cap is sized, hzcSet is applied again with embedFonts (" + (auto ? "auto-sized field" : "centered fixed field") + ")");
	expect(keyField.size === 13 && holdField.size === 13, face[0] + " x" + zz + ": the hold row is 13 px at every toast scale");
	// 0.44.1 round 4: the cap is the text line's height (1 px above and below) with an even 5 px at the sides.
	// The old rule (11 px sides, 7 px top and bottom at 13 px) made the cap about twice the line.
	// 0.44.1 round 5: 2 px above and below, 6 px at the sides, so the key's field (line + 4) fits inside the ring.
	const padX = 6;
	const padY = 2;
	expect(pill && pill[2] >= keyField.textWidth + padX * 2 && pill[3] === Math.max(Math.ceil(keyField.textHeight), 13) + padY * 2, face[0] + ": the pill is the measured text plus horizontal and vertical padding (box height = the line height + 4)");
	expect(keyField.y >= pill[1] && keyField.y + keyField.height <= pill[1] + pill[3] && ring[1] > pill[1] && ring[1] + ring[3] < pill[1] + pill[3], face[0] + ": the key's whole field and the ring sit inside the cap box (round 5: nothing hangs over the border)");
	// 0.44.1: the centered field spans the pill, so the glyph center is the pill center (the old code shifted it right by half the slack)
	const textL = keyField.x + 2 + (keyField.width - 4 - keyField.textWidth) / 2;
	const centered = auto ? Math.abs(keyField.x + keyField.width / 2 - (pill[0] + pill[2] / 2)) <= 0.5 && keyField.x >= pill[0] && keyField.x + keyField.width <= pill[0] + pill[2]
		: keyField.x === Math.round(pill[0]) && keyField.width === pill[2] && Math.abs(textL + keyField.textWidth / 2 - (pill[0] + pill[2] / 2)) <= 1;
	expect(centered, face[0] + ": the key text is centered in its pill, not pushed into the right edge");
	expect(textL >= pill[0] + padX - 1 && textL + keyField.textWidth <= pill[0] + pill[2] - padX + 1, face[0] + ": the key keeps its padding on both sides inside the pill");
	const glyphMid = keyField.y + 2 + keyField.textHeight / 2;
	expect(Math.abs(glyphMid - (pill[1] + pill[3] / 2)) <= 1, face[0] + ": the key text is centered vertically in the pill");
	}
}

function clipNode(alpha) {
	const ct = { redMultiplier: 1, greenMultiplier: 1, blueMultiplier: 1, alphaMultiplier: 1, redOffset: 0, greenOffset: 0, blueOffset: 0, alphaOffset: 0 };
	const n = { alpha: alpha, visible: true, kids: [], parent: null, transform: { colorTransform: ct } };
	Object.defineProperty(n, "numChildren", { get() { return n.kids.length; } });
	n.getChildAt = (i) => n.kids[i];
	return n;
}
const glyph = clipNode(1);
const holdBtn = clipNode(1);
holdBtn.kids.push(glyph);
const setBtn = clipNode(0.6);
const otherArt = clipNode(0.8);
setBtn.kids.push(holdBtn, otherArt);
setBtn.HoldButton_mc = holdBtn;
const banner = clipNode(1);
const questUp = clipNode(1);
questUp.kids.push(banner, setBtn);
questUp.SetMissionActiveButton_mc = setBtn;
const muteHost = baseHost({ hzcArt: null });
for (const n of ["hzcMuteBanner", "hzcMuteBtn", "hzcMuteKids", "hzcArtSave", "hzcHideArt", "hzcArtBack", "hzcIsQuest", "hzcQuestHost", "hzcOnAdded"]) bind(muteHost, src, n);
muteHost.hzcMuteBanner(questUp);
expect(questUp.alpha === 1, "the quest banner itself is not forced to alpha 0");
expect(banner.alpha === 0 && otherArt.alpha === 0 && glyph.alpha === 0, "banner art and the key graphic are hidden");
expect(banner.visible === false && banner.transform.colorTransform.alphaMultiplier === 0, "a fade that writes alpha back still cannot show the banner art");
expect(setBtn.alpha === 1 && setBtn.visible === true && holdBtn.alpha === 1 && holdBtn.visible === true && setBtn.transform.colorTransform.alphaMultiplier === 1, "the hold button stays live so the game's hold can set the quest active");
banner.alpha = 1;
banner.visible = true;
expect(banner.transform.colorTransform.alphaMultiplier === 0, "NEW MISSION / MISSION UPDATED writing alpha back leaves the art transparent");
muteHost.hzcArtBack();
expect(banner.alpha === 1 && banner.visible === true && banner.transform.colorTransform.alphaMultiplier === 1 && glyph.alpha === 1 && otherArt.alpha === 0.8 && setBtn.alpha === 0.6, "turning the toast off puts the banner art back");
const late = clipNode(1);
late.parent = questUp;
questUp.kids.push(late);
questUp.parent = muteHost;
muteHost.hzcCfg = { MissionToast: 1, HideQuestPopupsWhileScanning: 1 };
muteHost.hzcIniState = 1;
muteHost.hzcScan = false;
muteHost.hzcOpacity = 1;
muteHost.hzcToastOn = function () { return true; };
muteHost.hzcAlphaFor = function () { return 1; };
muteHost.hzcOnAdded({ target: late });
expect(late.alpha === 0 && late.visible === false && late.transform.colorTransform.alphaMultiplier === 0 && setBtn.alpha === 1 && holdBtn.visible === true, "art added after the first mute, the Mission Updated show, is hidden and the hold stays live");
expect(body("hzcToastDraw").indexOf("this.hzcFit(ln,maxW)") >= 0 && body("hzcMuteBanner").indexOf(".width") < 0, "the toast objective stays one line, and muting the banner does not resize the vanilla objective");

expect(body("hzcCardPush").indexOf("this.hzcLocEnded(old)") >= 0 && body("hzcRxOffer").indexOf("this.hzcLocEnded(old)") >= 0 && body("hzcRxAll").indexOf("e.st = 0; this.hzcLocEnded(e)") >= 0, "the ninth-card shift and turning cards off release a location hold");

function plateHost() {
	const plate = { alpha: 1 };
	const h = baseHost({
		Location_mc: { PlanetLocationTextAnim_mc: plate },
		hzcBanA: NaN,
		hzcBanScan: false,
		hzcBanPlace: false,
		hzcScan: false,
		hzcProbe: { scan: 0 },
		hzcRx: [],
		hzcRxOff: false,
		hzcRxGone: [],
		hzcRxPendN: 0,
		hzcRxDupN: 0,
		hzcCfg: { ReactionCard: 1 },
		hzcIniState: 1,
		Messages_mc: {},
		now: 1000,
		getTimer() { return this.now; },
		hzcRxShow() {},
		hzcRxEnd() {},
		hzcRxDrop() {},
		hzcRxWhyText() { return "off"; },
		hzcRxOn() { return true; },
		hzcRxKey(t) { return String(t).toLowerCase(); },
		hzcRxSame() { return null; },
		hzcRxMatch() { return { n: "Sam", k: 1 }; },
		hzcRxPairGone() { return false; },
	});
	h.plate = plate;
	for (const n of ["hzcBanApply", "hzcBanHold", "hzcBanner", "hzcLocCover", "hzcLocLive", "hzcLocSync", "hzcLocEnded", "hzcCardPush", "hzcRxOffer", "hzcRxAll"]) bind(h, src, n);
	return h;
}

const over = plateHost();
over.hzcLocCover(true);
expect(over.plate.alpha === 0 && over.hzcBanA === 1 && over.hzcBanPlace === true, "a location card saves the original alpha once");
over.hzcScan = true;
over.hzcProbe = { scan: 1 };
over.hzcBanner();
expect(over.plate.alpha === 0 && over.hzcBanA === 1 && over.hzcBanScan === true, "a scan that starts during a location card does not save 0");
over.plate.alpha = 1;
over.hzcBanner();
expect(over.plate.alpha === 0 && over.hzcBanA === 1, "the scan frame hides the plate again without replacing the saved alpha");
over.hzcLocCover(false);
expect(over.plate.alpha === 0 && over.hzcBanA === 1 && over.hzcBanPlace === false, "the location card ending during a scan does not show the vanilla plate");
over.hzcScan = false;
over.hzcBanner();
expect(over.plate.alpha === 1 && Number.isNaN(over.hzcBanA) && over.hzcBanScan === false, "the last hold restores the original alpha");

const during = plateHost();
during.hzcScan = true;
during.hzcProbe = { scan: 1 };
during.hzcBanner();
expect(during.plate.alpha === 0 && during.hzcBanA === 1, "a scan saves the original alpha");
during.hzcLocCover(true);
expect(during.plate.alpha === 0 && during.hzcBanA === 1 && during.hzcBanPlace === true, "a location card during a scan does not save 0");
during.hzcScan = false;
during.hzcBanner();
expect(during.plate.alpha === 0 && during.hzcBanA === 1, "the scan ending during a location card does not show the vanilla plate");
during.hzcLocCover(false);
expect(during.plate.alpha === 1 && Number.isNaN(during.hzcBanA), "releasing the location card restores the original alpha");

function fillNine(h, firstRaw, firstSub) {
	expect(h.hzcCardPush("game", firstSub, "LOCATION", "LOCATION", firstRaw) === "queued", "the first card queues");
	for (let i = 1; i <= 8; i++) expect(h.hzcCardPush("game", "notice", "GAME", "GAME", "line-" + i) === "queued", "card " + i + " queues");
}

const shifted = plateHost();
shifted.hzcLocCover(true);
fillNine(shifted, "place-shift", "place");
expect(shifted.hzcRx.length === 8 && shifted.hzcBanPlace === false && shifted.plate.alpha === 1 && Number.isNaN(shifted.hzcBanA), "hzcCardPush shifting the oldest location card restores the plate");

const offered = plateHost();
offered.hzcLocCover(true);
expect(offered.hzcCardPush("game", "place", "LOCATION", "LOCATION", "place-offer") === "queued", "the location card is the oldest");
for (let i = 1; i <= 8; i++) expect(offered.hzcRxOffer("Sam liked " + i) === "queued", "offer " + i + " queues");
expect(offered.hzcRx.length === 8 && offered.hzcBanPlace === false && offered.plate.alpha === 1, "hzcRxOffer shifting the oldest location card restores the plate");

const kept = plateHost();
kept.hzcLocCover(true);
expect(kept.hzcCardPush("game", "place", "LOCATION", "LOCATION", "place-a") === "queued", "the first location card queues");
expect(kept.hzcCardPush("game", "place", "LOCATION", "LOCATION", "place-b") === "queued", "a second location card queues");
for (let i = 1; i <= 7; i++) kept.hzcCardPush("game", "notice", "GAME", "GAME", "keep-" + i);
expect(kept.hzcRx.length === 8 && kept.plate.alpha === 0 && kept.hzcBanPlace === true && kept.hzcBanA === 1, "shifting one location card leaves the plate hidden while another remains");

const off = plateHost();
off.hzcLocCover(true);
expect(off.hzcCardPush("game", "place", "LOCATION", "LOCATION", "place-off") === "queued", "the location card is in the list");
off.hzcRxAll();
expect(off.hzcRx.length === 0 && off.hzcBanPlace === false && off.plate.alpha === 1 && Number.isNaN(off.hzcBanA), "turning the reaction cards off restores the plate");

const offScan = plateHost();
offScan.hzcLocCover(true);
offScan.hzcScan = true;
offScan.hzcProbe = { scan: 1 };
offScan.hzcBanner();
offScan.hzcCardPush("game", "place", "LOCATION", "LOCATION", "place-scan-off");
offScan.hzcRxAll();
expect(offScan.hzcBanPlace === false && offScan.hzcBanScan === true && offScan.plate.alpha === 0 && offScan.hzcBanA === 1, "turning cards off during a scan releases only the location hold");
offScan.hzcScan = false;
offScan.hzcBanner();
expect(offScan.plate.alpha === 1 && Number.isNaN(offScan.hzcBanA), "the scan ending after the cards are off restores the original alpha");

expect(body("hzcRxStep").indexOf("e0.st = 0; this.hzcRxShow(e0); this.hzcRxRemember(e0); this.hzcRxEnd(e0); this.hzcRxDrop(e0); this.hzcLocEnded(e0);") >= 0, "a linked line is marked ended before the location hold is checked");
expect(body("hzcRxStep").indexOf("e0.st = 0; this.hzcRxShow(e0); this.hzcRxEnd(e0); this.hzcRxDrop(e0); this.hzcLocEnded(e0);") >= 0, "a visible-time end is marked ended before the location hold is checked");
expect(body("hzcRxStep").indexOf("if(dropped) { this.hzcLocSync(); }") >= 0 && body("hzcLocSync").indexOf("if(this.hzcBanPlace == live) { return; }") >= 0, "after a pass that removed cards, the hold is the cards still live, and an unchanged hold does not write the plate");

function stepHost() {
	const plate = { alpha: 1 };
	const h = baseHost({
		Location_mc: { PlanetLocationTextAnim_mc: plate },
		hzcBanA: NaN,
		hzcBanScan: false,
		hzcBanPlace: false,
		hzcScan: false,
		hzcProbe: { scan: 0 },
		hzcRx: [],
		hzcRxLast: 0,
		hzcRxDupN: 0,
		hzcRxDirty: false,
		hzcRxDbgOn: false,
		hzcRxFail: 0,
		hzcMsgBox: null,
		HZC_RX_VIS: 4000,
		HZC_V3_MAX: 3,
		Messages_mc: { ShownMessageArray: [], visible: true },
		hzcRxLayer: {},
		now: 5000,
		getTimer() { return this.now; },
		hzcRxSlot() { return true; },
		hzcRxOn() { return true; },
		hzcMsgLayout() {},
		hzcRxLink() {},
		hzcRxClaim() { return null; },
		hzcRxReveal() {},
		hzcRxShow() {},
		hzcRxRemember() {},
		hzcRxEnd() {},
		hzcRxDrop() {},
		hzcRxPlace() {},
		hzcRxStack() {},
		hzcRxArrPlace() {},
	});
	h.plate = plate;
	for (const n of ["hzcBanApply", "hzcBanHold", "hzcBanner", "hzcLocCover", "hzcLocLive", "hzcLocSync", "hzcLocEnded", "hzcRxStep"]) bind(h, src, n);
	return h;
}
function placeCard(raw, vis, linked) {
	return { st: 1, sub: "place", kind: "game", n: "LOCATION", vis: vis || 0, linked: linked === true, it: { parent: null }, tx: raw, key: raw };
}
function hidePlate(h) {
	h.hzcLocCover(true);
}

const twoOut = stepHost();
hidePlate(twoOut);
twoOut.hzcRx = [placeCard("a", 4000), placeCard("b", 4000)];
twoOut.hzcRxStep();
expect(twoOut.hzcRx.length === 0 && twoOut.hzcBanPlace === false && twoOut.plate.alpha === 1 && Number.isNaN(twoOut.hzcBanA), "two location cards timing out in one pass restore the plate");

const threeOut = stepHost();
hidePlate(threeOut);
threeOut.hzcRx = [placeCard("a", 4000), placeCard("b", 4000), placeCard("c", 4000)];
threeOut.hzcRxStep();
expect(threeOut.hzcRx.length === 0 && threeOut.hzcBanPlace === false && threeOut.plate.alpha === 1 && Number.isNaN(threeOut.hzcBanA), "three location cards timing out in one pass restore the plate");

const oneStays = stepHost();
hidePlate(oneStays);
oneStays.hzcRx = [placeCard("a", 4000), placeCard("b", 0), placeCard("c", 4000)];
oneStays.hzcRxStep();
expect(oneStays.hzcRx.length === 1 && oneStays.hzcRx[0].tx === "b" && oneStays.hzcBanPlace === true && oneStays.plate.alpha === 0 && oneStays.hzcBanA === 1, "a location card that is still in that pass keeps the plate hidden");

const linked = stepHost();
hidePlate(linked);
linked.hzcRx = [placeCard("a", 0, true), placeCard("b", 0, true)];
linked.hzcRxStep();
expect(linked.hzcRx.length === 0 && linked.hzcBanPlace === false && linked.plate.alpha === 1 && Number.isNaN(linked.hzcBanA), "two linked location cards whose lines left in one pass restore the plate");

const scanThenOut = stepHost();
hidePlate(scanThenOut);
scanThenOut.hzcScan = true;
scanThenOut.hzcProbe = { scan: 1 };
scanThenOut.hzcBanner();
scanThenOut.hzcRx = [placeCard("a", 4000), placeCard("b", 4000), placeCard("c", 4000)];
scanThenOut.hzcRxStep();
expect(scanThenOut.hzcBanPlace === false && scanThenOut.hzcBanScan === true && scanThenOut.plate.alpha === 0 && scanThenOut.hzcBanA === 1, "a scan that is up when the location cards time out keeps the plate hidden");
scanThenOut.hzcScan = false;
scanThenOut.hzcBanner();
expect(scanThenOut.plate.alpha === 1 && Number.isNaN(scanThenOut.hzcBanA), "the scan ending after that pass restores the original alpha");

const scanFirst = stepHost();
scanFirst.hzcScan = true;
scanFirst.hzcProbe = { scan: 1 };
scanFirst.hzcBanner();
hidePlate(scanFirst);
scanFirst.hzcRx = [placeCard("a", 0), placeCard("b", 0)];
scanFirst.hzcScan = false;
scanFirst.hzcBanner();
expect(scanFirst.plate.alpha === 0 && scanFirst.hzcBanPlace === true && scanFirst.hzcBanA === 1, "the scan ending while location cards are up leaves the plate hidden");
scanFirst.hzcRx[0].vis = 4000;
scanFirst.hzcRx[1].vis = 4000;
scanFirst.hzcRxStep();
expect(scanFirst.hzcRx.length === 0 && scanFirst.hzcBanPlace === false && scanFirst.plate.alpha === 1 && Number.isNaN(scanFirst.hzcBanA), "those cards timing out together after the scan restore the original alpha");

// The two HUDMessagesMenu movies are splice copies of hzc_block.as. A missed
// tools/splice_module_blocks.js run leaves the old string hold line in the game.
function normAs(rel) {
	return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n");
}
const commsBlock = normAs("actionscript/comms/hzc_block.as").replace(/\s+$/, "");
const menus = [
	["actionscript/imp/imp/scripts/HUDMessagesMenu.as", "false"],
	["actionscript/imp/imp-Lrg/scripts/HUDMessagesMenu.as", "true"],
];
for (const pair of menus) {
	const rel = pair[0];
	const host = normAs(rel);
	const want = commsBlock.split("__HZC_LRG__").join(pair[1]);
	expect(host.indexOf(want) >= 0, rel + " matches hzc_block.as");
	expect(host.indexOf("private function hzcHoldHint(qid:*) : String") < 0, rel + " does not keep the old string hold line");
	expect(host.indexOf("function hzcHoldRow(") >= 0, rel + " draws the key cap");
}
const menuAs = normAs("actionscript/imp/imp/scripts/HUDMessagesMenu.as");
const pueAt = menuAs.indexOf("public function ProcessUserEvent");
const pueEnd = menuAs.indexOf("override protected function OnControlMapChanged", pueAt);
const pue = pueAt >= 0 && pueEnd > pueAt ? menuAs.slice(pueAt, pueEnd) : "";
expect(pue.indexOf("IsShowingInputButton()") >= 0 && pue.indexOf("ProcessUserEvent(param1,param2)") >= 0 && pue.indexOf("param1 !=") < 0, "holding the resolved key reaches the quest button: the movie forwards the user event and does not filter the name");
expect(commsBlock.indexOf("function ProcessUserEvent") < 0, "the comms block does not replace the movie's input path");

finish("quest_hold_hint_test");
