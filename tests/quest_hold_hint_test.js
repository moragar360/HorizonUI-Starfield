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
expect(hint.indexOf("PCButtonInstance_mc") >= 0 && hint.indexOf("Label_tf") >= 0, "the key and the label come from the game's button");
expect(hint.indexOf("dispatchEvent") < 0 && hint.indexOf("Quest.SetActive") < 0, "the toast does not send the event and does not call Quest.SetActive");
expect(hint.indexOf("One Small Step") < 0 && eligible.indexOf("One Small Step") < 0, "the hold is not limited to One Small Step");
expect(eligible.indexOf("QUEST_ADDED") >= 0 && eligible.indexOf("OBJECTIVE_ADDED") >= 0 && eligible.indexOf("bIsMiscQuest") >= 0 && eligible.indexOf("bActiveQuest") >= 0, "a new quest or a new miscellaneous objective can grow the hint, unless it is already active");
expect(from.indexOf("hzcHoldHint") >= 0 && from.indexOf("hzcHoldTaken") >= 0 && draw.indexOf("e.hint") >= 0, "the toast stores the hint and draws it");
expect(frame.indexOf("holdN) < 8") >= 0 && frame.indexOf("hzcHoldTaken") >= 0 && frame.indexOf("addEventListener") < 0, "a missing key is retried on the existing toast frame, and another quest's button stops the look");
expect(frame.indexOf("holdKey.length > 0 || int(e.holdN) >= 8") >= 0, "an empty key keeps the retry until the key arrives or the 8 frames end");
expect(frame.indexOf("holdKey.length > 0 || this.hzcHoldTaken()") < 0, "a showing button with an empty key does not end the retry");
expect(from.indexOf("hintKey.length == 0") >= 0, "a toast does not commit the hold line while the key text is empty");
expect(frame.indexOf("drawRoundRect") < 0 && frame.indexOf("hzcHoldRow") < 0, "the toast frame does not draw the hold line");
expect(alpha.indexOf("c is QuestUpdate && this.hzcToastOn()) { return 0; }") >= 0, "the vanilla banner stays hidden while the hold input keeps running");

const row = body("hzcHoldRow");
expect(draw.indexOf("if(hasHint)") >= 0 && draw.indexOf("HZC_EDGE") >= 0 && draw.indexOf("g.moveTo(tx,divY)") >= 0, "the divider is the edge color and only the hold branch draws it");
expect(draw.indexOf("Math.round((hasLine ? 88 : 66) * z + (hasSub ? 22 * z : 0))") >= 0, "a toast with no hold line keeps its height");
expect(draw.indexOf('this.hzcSet(hd,this.hzcLt(String(HZC_TST_HEAD[st])),"nm",13 * z') >= 0, "the header stays 13 px before scale");
expect(draw.indexOf('this.hzcSet(tt,String(e.title).toUpperCase(),"nm",19 * z') >= 0, "the title stays 19 px before scale");
expect(draw.indexOf('this.hzcSet(ln,String(e.line),"rg",16 * z') >= 0, "the objective line stays 16 px before scale");
expect(row.indexOf("Math.max(13,Math.round(14 * z))") >= 0 && row.indexOf("drawRoundRect") >= 0, "the hold line stays 14 px and never drops under 13, and the key is a rounded cap");
expect(row.indexOf('this.hzcSet(hold,this.hzcLt("HOLD"),"rg"') >= 0 && row.indexOf("if(key != null && key.length > 0)") >= 0, "HOLD and the label stay, and the cap is skipped when the game gave no key");
expect(hint.indexOf('["A","X","Y","B"]') < 0 && row.indexOf('["A","X","Y","B"]') < 0, "the toast does not invent a controller letter");

function toastH(z, hasLine, hasSub, hasHint) {
	let h = Math.round((hasLine ? 88 : 66) * z + (hasSub ? 22 * z : 0));
	if (hasHint) {
		const hs = Math.max(13, Math.round(14 * z));
		h += Math.round(Math.max(22, hs + 8) + 12 * z);
	}
	return h;
}
expect(toastH(1, true, false, false) === 88 && toastH(1, false, false, false) === 66, "no hold line leaves the 88 and 66 heights");
expect(toastH(1, true, true, false) === 110, "an optional line still adds 22 and no more");
expect(toastH(1, true, false, true) === 88 + Math.round(Math.max(22, 14 + 8) + 12), "the hold line grows the toast by the divider and the row");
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
	for (const n of ["hzcBtnText", "hzcKeyText", "hzcPadKey", "hzcConsoleOn", "hzcHoldEligible", "hzcHoldHint", "hzcHoldTaken"]) bind(h, src, n);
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
expect(padHit && padHit.key === "A" && padHit.label === "SET MISSION ACTIVE", "a visible controller button uses the game's glyph, not the keyboard letter");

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
