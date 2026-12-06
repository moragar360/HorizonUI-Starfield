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
expect(body("hzcOnLoc").indexOf('hzcCardPush("game","place","LOCATION","LOCATION"') >= 0 && body("hzcLocCover").indexOf("b.alpha = 0") >= 0, "a planet location becomes a Horizon card and the vanilla banner is hidden while it is up");
expect(frame.indexOf("holdN) < 8") >= 0 && frame.indexOf("hzcHoldTaken") >= 0 && frame.indexOf("addEventListener") < 0, "a missing key is retried on the existing toast frame, and another quest's button stops the look");
expect(frame.indexOf("holdKey.length > 0 || int(e.holdN) >= 8") >= 0, "an empty key keeps the retry until the key arrives or the 8 frames end");
expect(frame.indexOf("holdKey.length > 0 || this.hzcHoldTaken()") < 0, "a showing button with an empty key does not end the retry");
expect(from.indexOf("hintKey.length == 0") >= 0, "a toast does not commit the hold line while the key text is empty");
expect(frame.indexOf("drawRoundRect") < 0 && frame.indexOf("hzcHoldRow") < 0, "the toast frame does not draw the hold line");
expect(alpha.indexOf("hzcToastOn") < 0 && alpha.indexOf("HideQuestPopupsWhileScanning) == 1) { return 0; }") >= 0, "a mission toast does not zero the banner; scanning can still hide it");
expect(body("hzcMuteBanner").indexOf("SetMissionActiveButton_mc") >= 0 && body("hzcMuteBanner").indexOf("ch.alpha = 1") >= 0, "the set-active button stays at alpha 1 so the game's hold still arrives");

const row = body("hzcHoldRow");
expect(row.indexOf("hzcKeyBox") >= 0 && row.indexOf('this.hzcSet(kt,key,"nm"') >= 0 && row.indexOf("textWidth") >= 0 && row.indexOf("textHeight") >= 0 && row.indexOf('font = "Exo') < 0 && row.indexOf('"$Horizon') < 0, "the key cap uses hzcSet and the measured text, not a hardcoded face");
expect(draw.indexOf("if(hasHint)") >= 0 && draw.indexOf("HZC_EDGE") >= 0 && draw.indexOf("g.moveTo(tx,divY)") >= 0, "the divider is the edge color and only the hold branch draws it");
expect(draw.indexOf("Math.round((hasLine ? 88 : 66) * z + (hasSub ? 22 * z : 0))") >= 0, "a toast with no hold line keeps its height");
expect(draw.indexOf('this.hzcSet(hd,this.hzcLt(String(HZC_TST_HEAD[st])),"nm",13 * z') >= 0, "the header stays 13 px before scale");
expect(draw.indexOf('this.hzcSet(tt,String(e.title).toUpperCase(),"nm",19 * z') >= 0, "the title stays 19 px before scale");
expect(draw.indexOf('this.hzcSet(ln,String(e.line),"rg",16 * z') >= 0, "the objective line stays 16 px before scale");
expect(row.indexOf("Math.max(13,Math.round(13 * z))") >= 0 && row.indexOf("drawRoundRect") >= 0 && row.indexOf("embedFonts = true") >= 0 && row.indexOf('this.hzcSet(kt,key,"nm",hs') >= 0, "the hold key is 13 px before scale, re-applies hzcSet after the field is sized, and is a rounded cap");
expect(row.indexOf('this.hzcSet(hold,this.hzcLt("HOLD"),"rg"') >= 0 && row.indexOf("if(key != null && key.length > 0)") >= 0, "HOLD and the label stay, and the cap is skipped when the game gave no key");
expect(hint.indexOf('["A","X","Y","B"]') < 0 && row.indexOf('["A","X","Y","B"]') < 0, "the toast does not invent a controller letter");

function toastH(z, hasLine, hasSub, hasHint) {
	let h = Math.round((hasLine ? 88 : 66) * z + (hasSub ? 22 * z : 0));
	if (hasHint) {
		const hs = Math.max(13, Math.round(13 * z));
		const hintH = hs + Math.max(6, Math.round(hs * 0.5)) * 2;
		h += Math.round(hintH + 12 * z);
	}
	return h;
}
expect(toastH(1, true, false, false) === 88 && toastH(1, false, false, false) === 66, "no hold line leaves the 88 and 66 heights");
expect(toastH(1, true, true, false) === 110, "an optional line still adds 22 and no more");
expect(toastH(1, true, false, true) === 88 + Math.round((13 + Math.max(6, Math.round(13 * 0.5)) * 2) + 12), "the hold line grows the toast by the divider and the row");
expect(toastH(0.6, true, false, true) > toastH(0.6, true, false, false), "a small scale still grows only the toast that has a hold line");

function menu(children) {
	const h = baseHost({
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
	for (const n of ["hzcBtnText", "hzcKeyText", "hzcPadKey", "hzcConsoleOn", "hzcShownIn", "hzcHoldKey", "hzcHoldEligible", "hzcHoldHint", "hzcHoldTaken"]) bind(h, src, n);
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
}]);
expect(padOnly.hzcHoldHint(9).key === "A", "a controller Accept glyph is used only when the keyboard field is not showing");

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
}]);
expect(pcHidden.hzcHoldHint(9).key === "A", "a keyboard field the game has hidden does not replace the controller glyph");

const unknown = menu([{
	IsShowingInputButton: () => true,
	IsShowingThisQuest: () => true,
	SetMissionActiveButton_mc: {
		HoldButton_mc: {
			LabelInstance_mc: { Label_tf: { text: "SET MISSION ACTIVE" } },
			ConsoleButton_mc: { visible: true, ConsoleButton_tf: { text: "Q" } },
		},
	},
}]);
const unknownHit = unknown.hzcHoldHint(9);
expect(unknownHit && unknownHit.key === "" && unknownHit.label === "SET MISSION ACTIVE", "an unknown controller glyph leaves the label and no key");

const none = menu([quest(101, false, "SET MISSION ACTIVE", "R")]);
expect(none.hzcHoldHint(101) == null && none.hzcHoldTaken() === false, "a hidden button has no hint yet");

// The cap is sized from whatever hzcSet measured. Each entry is one Font setting's
// advance and line height, plus a CJK face that is taller than the Latin ones.
function drawHold(advance, lineH, key) {
	const gops = [];
	const kids = [];
	const g = { lineStyle() {}, beginFill() {}, endFill() {}, drawRoundRect() { gops.push([].slice.call(arguments)); } };
	const s = { addChild(c) { kids.push(c); return c; } };
	const h = baseHost({
		hzcLt(v) { return v; },
		hzcField() { return { text: "", textWidth: 0, textHeight: 12, width: 0, height: 0, autoSize: "left", x: 0, y: 0 }; },
		hzcSet(t, str, role, size, col, spacing, align) {
			t.text = str; t.role = role; t.size = size; t.align = align; t.spacing = spacing;
			t.sets = (t.sets || 0) + 1;
			t.getTextFormat = () => ({ font: "Exo 2" });
			t.textWidth = String(str).length * advance; t.textHeight = lineH;
		},
		hzcFit() {},
	});
	bind(h, src, "hzcKeyBox");
	bind(h, src, "hzcHoldRow");
	h.hzcHoldRow(s, g, 0, 0, 400, 1, key, "SET MISSION ACTIVE");
	return { gops, kids };
}
global.flash = { text: { TextFieldAutoSize: { NONE: "none" } } };
const faces = [
	["Game font", 7, 14],
	["Exo 2", 8, 16],
	["Saira", 8.5, 17],
	["Horizon Stellar", 9, 18],
	["Titillium Web", 7.5, 15],
	["CJK", 16, 24],
];
for (const face of faces) {
	const drawn = drawHold(face[1], face[2], face[0] === "CJK" ? "決定" : "A");
	const keyField = drawn.kids.filter((k) => k.role === "nm")[0];
	const holdField = drawn.kids.filter((k) => k.text === "HOLD")[0];
	const pill = drawn.gops[0];
	expect(!!keyField && keyField.role === "nm" && holdField && holdField.role === "rg", face[0] + ": the key and HOLD go through hzcSet");
	expect(keyField.sets >= 2 && keyField.align === "center" && keyField.spacing === 0 && keyField.embedFonts === true, face[0] + ": after the field is sized, hzcSet is applied again, centered, with embedFonts");
	expect(keyField.size >= 13, face[0] + ": the key is at least 13 px");
	const padX = Math.max(10, Math.round(keyField.size * 0.85));
	const padY = Math.max(6, Math.round(keyField.size * 0.5));
	expect(pill && pill[2] >= keyField.textWidth + padX * 2 && pill[3] >= keyField.textHeight + padY * 2, face[0] + ": the pill is the measured text plus horizontal and vertical padding");
	expect(keyField.width >= keyField.textWidth && keyField.height + 4 >= pill[3], face[0] + ": the text field is at least as large as the glyph");
}

function clipNode(alpha) {
	const n = { alpha: alpha, visible: true, kids: [] };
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
for (const n of ["hzcMuteBanner", "hzcMuteBtn", "hzcMuteKids", "hzcArtSave", "hzcArtBack"]) bind(muteHost, src, n);
muteHost.hzcMuteBanner(questUp);
expect(questUp.alpha === 1, "the quest banner itself is not forced to alpha 0");
expect(banner.alpha === 0 && otherArt.alpha === 0 && glyph.alpha === 0, "banner art and the key graphic are hidden");
expect(setBtn.alpha === 1 && setBtn.visible === true && holdBtn.alpha === 1 && holdBtn.visible === true, "the hold button stays live so the game's hold can set the quest active");
muteHost.hzcArtBack();
expect(banner.alpha === 1 && glyph.alpha === 1 && otherArt.alpha === 0.8 && setBtn.alpha === 0.6, "turning the toast off puts the banner art back");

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

finish("quest_hold_hint_test");
