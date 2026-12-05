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
expect(frame.indexOf("holdN) < 8") >= 0 && frame.indexOf("hzcHoldTaken") >= 0 && frame.indexOf("addEventListener") < 0, "a missing key is retried on the existing toast frame, and it stops once a button is showing");
expect(alpha.indexOf("c is QuestUpdate && this.hzcToastOn()) { return 0; }") >= 0, "the vanilla banner stays hidden while the hold input keeps running");

function menu(children) {
	const h = baseHost({
		QuestMessage: { QUEST_ADDED: 3, OBJECTIVE_ADDED: 8 },
		kids: children,
		get numChildren() { return this.kids.length; },
		getChildAt(i) { return this.kids[i]; },
		hzcLt(s) { return s; },
	});
	for (const n of ["hzcBtnText", "hzcKeyText", "hzcHoldEligible", "hzcHoldHint", "hzcHoldTaken"]) bind(h, src, n);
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
expect(shown.hzcHoldHint(101) === "HOLD R  SET MISSION ACTIVE", "the toast for the quest the button is showing copies the key and the label");
expect(shown.hzcHoldHint(202) === "" && shown.hzcHoldHint(3448) === "", "the other new quests do not show a hold the game is not offering");
expect(shown.hzcHoldTaken() === true, "a showing button stops the other toasts from looking");

const untranslated = menu([quest(101, true, "$SET MISSION ACTIVE", "$R")]);
expect(untranslated.hzcHoldHint(101) === "HOLD  SET MISSION ACTIVE", "an untranslated token is not shown as the key");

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
expect(nested.hzcHoldHint(7) === "HOLD F  SET MISSION ACTIVE", "a key drawn as a child of the PC button is still read");

const none = menu([quest(101, false, "SET MISSION ACTIVE", "R")]);
expect(none.hzcHoldHint(101) === "" && none.hzcHoldTaken() === false, "a hidden button has no hint yet");

finish("quest_hold_hint_test");
