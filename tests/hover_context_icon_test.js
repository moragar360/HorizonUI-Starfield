// Hover-ring context icon. Runs the production pickers from horizon_block.as.
// Run: node tests/hover_context_icon_test.js
// The type comes from HUDRolloverActivationData the HUD already stores:
// uDoorIcon, uMode, a lock level after a line break, and the button verb.
// Flora and fauna stay on the scanner card. A dead lootable creature is a container.
// Author: Moragar. Last modified: 2026-12-06.
"use strict";

const fs = require("fs");
const path = require("path");

const root = path.join(__dirname, "..");
const as = fs.readFileSync(path.join(root, "actionscript", "horizon_block.as"), "utf8").replace(/\r\n/g, "\n");
const scan = fs.readFileSync(path.join(root, "actionscript", "scanner", "hzs_block.as"), "utf8");
const mono = fs.readFileSync(path.join(root, "actionscript", "imp", "simp_monoclemenu", "MonocleMenu.as"), "utf8");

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
		.replace(/catch\s*\(\s*([A-Za-z_]\w*)\s*:\s*Error\s*\)\s*\{/g, "catch($1) {")
		.replace(/([A-Za-z0-9_.]+)\s+is Array/g, "Array.isArray($1)")
		.replace(/\s+as\s+Array/g, "")
		.replace(/\s+as\s+Sprite/g, "")
		.replace(/\s+as\s+DisplayObjectContainer/g, "")
		.replace(/\s+as\s+DisplayObject/g, "")
		.replace(/var\s+([A-Za-z_]\w*)\s*:\s*[\w.*]+/g, "var $1")
		.replace(/\bint\(/g, "(");
}
function argNames(sig) {
	const m = sig.match(/\(([^)]*)\)/);
	if (!m || !m[1].trim()) return [];
	return m[1].split(",").map((a) => a.trim().split(":")[0].trim().split("=")[0].trim());
}
function constString(name) {
	const m = as.match(new RegExp("const " + name + ":String = \"([^\"]*)\""));
	if (!m) throw new Error("missing const " + name);
	return m[1];
}

const H = {
	HZ_TG_CTX_PERSON: constString("HZ_TG_CTX_PERSON"),
	HZ_TG_CTX_SHIP: constString("HZ_TG_CTX_SHIP"),
	HZ_TG_CTX_BOX: constString("HZ_TG_CTX_BOX"),
	HZ_HCT_COMMAND: 8,
	hzTgCtxScanR: null,
	hzObjRing: 0,
	hzTgHpV: -1,
	hzTgOnScr: false,
	hzCrossType: 0,
	hzT19ActCached: "",
	hzTgAct: null,
	hzTgCtxPay: null,
	hzTgCtxDoor: -999,
	hzTgCtxFoe: -1,
	hzTgCtxKind: "",
	hzTgCtxLive: false,
	setN: 0
};
function bind(name) {
	const f = fnText(as, name);
	H[name] = Function.apply(null, argNames(f.sig).concat(["with(this){\n" + toJs(f.body) + "\n}"])).bind(H);
}
["hzTgCtxFoeNow", "hzTgCtxLiveOf", "hzTgCtxLockText", "hzTgCtxVerb", "hzTgCtxVerbFlag", "hzTgCtxScan", "hzTgCtxPick", "hzTgCtxOwnRing", "hzTgCtxWant", "hzTgCtxOnAct"].forEach(bind);
H.hzTgCtxSet = function (kind, live) { this.setN++; this.hzTgCtxKind = kind; this.hzTgCtxLive = live; };

function btn(text, extra) {
	return Object.assign({ bVisible: true, bEnabled: true, bPressAndRelease: true, sTextPressAndRelease: text, sTextHold: "" }, extra || {});
}
function act(mode, buttons, extra) {
	return Object.assign({ bShowRolloverActivation: true, uMode: mode, aButtons: buttons || [], uDoorIcon: 0 }, extra || {});
}

expect(H.hzTgCtxPick(act(0, [btn("Talk")]), false) === "person", "TALK is a person");
expect(H.hzTgCtxPick(act(0, [btn("$TRADE")]), false) === "person", "$TRADE is a person");
expect(H.hzTgCtxPick(act(0, [btn("Reden")]), false) === "" && H.hzTgCtxLiveOf(act(0, [btn("Reden")])), "an unrecognized verb stays the plain ring");
expect(H.hzTgCtxPick(act(0, [btn("Sit")]), false) === "", "SIT is not a context type");
expect(H.hzTgCtxPick(act(0, [btn("Sit")]), true) === "", "a chair in front of an enemy stays the plain ring");
expect(H.hzTgCtxPick(act(0, []), true) === "person", "a foe prompt with no other verb is a person");
expect(H.hzTgCtxPick(act(1, [btn("Take")]), false) === "item", "single item mode is an item");
expect(H.hzTgCtxPick(act(2, [btn("Take")]), false) === "item", "item card mode is an item");
expect(H.hzTgCtxPick(act(0, [btn("Take")]), false) === "item", "TAKE on a basic prompt is an item");
expect(H.hzTgCtxPick(act(0, [btn("Take All")]), false) === "container", "TAKE ALL is a container");
expect(H.hzTgCtxPick(act(4, [btn("Open")]), false) === "container", "inventory mode is a container");
expect(H.hzTgCtxPick(act(4, []), false) === "container", "a loot list with no verb is a container");
expect(H.hzTgCtxPick(act(4, [btn("Unlock\nNovice")]), false) === "containerLock", "a lock level on a container list is the locked container");
expect(H.hzTgCtxPick(act(0, [btn("Unlock\nFortgeschritten")]), false) === "containerLock", "the lock level after the break is not an English word");
expect(H.hzTgCtxPick(act(0, [btn("Open")]), false) === "container", "OPEN is a container");
expect(H.hzTgCtxPick(act(0, [btn("Open"), btn("Unlock\r\nMaster")]), false) === "containerLock", "a hold line can carry the lock level");
expect(H.hzTgCtxPick(act(0, [btn("Open")], { uDoorIcon: 1 }), false) === "door", "uDoorIcon 1 is a load door");
expect(H.hzTgCtxPick(act(0, [btn("Ouvrir\nExpert")], { uDoorIcon: 2 }), false) === "doorLock", "uDoorIcon 2 plus a lock level is a locked door");
expect(H.hzTgCtxPick(act(0, [btn("Talk")], { uDoorIcon: 1 }), false) === "door", "a door icon wins over TALK");
expect(H.hzTgCtxPick(act(0, [btn("Board")]), false) === "ship", "BOARD is a ship");
expect(H.hzTgCtxPick(act(0, [btn("$HAIL")]), false) === "ship", "$HAIL is a ship");
expect(!H.hzTgCtxLiveOf(act(3, [btn("$HARVEST")])) && H.hzTgCtxPick(act(3, [btn("$HARVEST")]), false) === "", "scanner item mode is not the hover card");
expect(!H.hzTgCtxLiveOf(act(5, [btn("Open")])) && H.hzTgCtxPick(act(5, [btn("Open")]), false) === "", "scanner inventory mode is not the hover card");
expect(H.hzTgCtxPick(act(0, [btn("Harvest")]), false) === "", "a harvest verb does not grow a flora icon");
expect(H.hzTgCtxPick(act(0, [btn("Bioscan")]), false) === "", "a bioscan verb does not grow a fauna icon");
expect(H.hzTgCtxPick(act(0, [btn("Talk", { bVisible: false }), btn("Sit")]), false) === "", "a hidden TALK button is not a person");
expect(!H.hzTgCtxLiveOf({ bShowRolloverActivation: false, uMode: 0, aButtons: [btn("Talk")] }), "a hidden prompt has no ring");
expect(!H.hzTgCtxLockText("Open") && H.hzTgCtxLockText("Unlock\nNovice") && H.hzTgCtxLockText("Unlock\n") === false, "only a line break with text after it is a lock level");

H.hzCrossType = 8;
H.hzTgHpV = 1;
H.hzTgOnScr = true;
expect(H.hzTgCtxFoeNow() === 0, "giving an order is not the foe person bit");
H.hzCrossType = 0;
expect(H.hzTgCtxFoeNow() === 1, "a crosshair enemy with health is the foe bit");

H.hzObjRing = 0;
expect(H.hzTgCtxOwnRing("") && H.hzTgCtxOwnRing("person") && H.hzTgCtxOwnRing("container"), "Object Ring off draws Horizon's ring for every type");
H.hzObjRing = 2;
expect(!H.hzTgCtxOwnRing("person") && !H.hzTgCtxOwnRing(""), "Object Ring vanilla keeps the game's ring");
H.hzObjRing = 1;
expect(!H.hzTgCtxOwnRing("container") && !H.hzTgCtxOwnRing("containerLock") && H.hzTgCtxOwnRing("door") && H.hzTgCtxOwnRing(""), "Containers only keeps the game's ring on a container");
H.hzObjRing = 0;
expect(H.hzTgCtxWant(true, true, false, false, "") === true, "an unknown type shows Horizon's plain ring when the game ring is hidden");
H.hzObjRing = 2;
expect(H.hzTgCtxWant(true, true, false, false, "") === false, "an unknown type adds nothing on top of the game's ring");
expect(H.hzTgCtxWant(true, true, false, false, "ship") === true, "a known type still shows its icon on the game's ring");
H.hzObjRing = 0;
expect(H.hzTgCtxWant(false, true, false, false, "person") === false, "no live target hides the icon");
expect(H.hzTgCtxWant(true, false, false, false, "person") === false, "target card off hides the icon");
expect(H.hzTgCtxWant(true, true, true, false, "person") === false, "hide-all hides the icon");
expect(H.hzTgCtxWant(true, true, false, true, "person") === false, "arrange hides the icon");

const person = act(0, [btn("Talk")]);
H.hzTgAct = person;
H.hzT19ActCached = "pay-talk";
H.hzTgCtxPay = null;
H.hzTgCtxDoor = -999;
H.hzTgCtxFoe = -1;
H.hzTgHpV = -1;
H.hzTgOnScr = false;
H.setN = 0;
H.hzTgCtxOnAct();
expect(H.setN === 1 && H.hzTgCtxKind === "person" && H.hzTgCtxLive === true, "the first payload stores the type");
H.hzTgCtxOnAct();
expect(H.setN === 1, "the same payload, door icon, and foe bit do not walk the buttons again");
person.uDoorIcon = 1;
H.hzTgCtxOnAct();
expect(H.setN === 2 && H.hzTgCtxKind === "door", "a door-icon change on the same buttons picks again");

const tick = fnText(as, "hzT19Tick").body;
expect(tick.indexOf("hzTgCtx") < 0, "the frame tick does not read or draw the context icon");
const onAct = fnText(as, "hzTgCtxOnAct").body;
expect(onAct.indexOf("hzTgCtxPay") < onAct.indexOf("hzTgCtxPick"), "the stamp compare returns before the button walk");
const enemy = fnText(as, "hzOnTgEnemy").body;
expect(/if\(idCh \|\| foe0 != this\.hzTgCtxFoeNow\(\)\)/.test(enemy), "enemy updates pick only when the target or the foe bit changes");
expect(!/hzTgCtxPick|hzTgCtxScan/.test(enemy), "the enemy handler does not walk buttons itself");
const blockStart = as.indexOf("// ---- Hover-ring context icon");
const blockEnd = as.indexOf("private var hzTgAimR", blockStart);
const block = as.slice(blockStart, blockEnd);
expect(!/addEventListener|Subscribe\(/.test(block), "the icon adds no listener");
expect(/ctxPerson/.test(fnText(as, "hzTgCtxArt").body) && /ctxContainerLock/.test(fnText(as, "hzTgCtxArt").body) && /ctxDoorLock/.test(fnText(as, "hzTgCtxArt").body) && /ctxShip/.test(fnText(as, "hzTgCtxArt").body), "each type has its own drawing, including the locked door");
expect(!/ctxFlora|ctxFauna|flora|fauna/.test(fnText(as, "hzTgCtxArt").body), "the ring art has no flora or fauna icon");
expect(fnText(as, "hzBuildTarget").body.indexOf("hzTgCtxEnsure") >= 0, "the sprites are built with the target card");
expect((fnText(as, "hzTgCtxEnsure").body.match(/this\.hzIcon\(/g) || []).length === 2 && /while\(i < HZ_TG_CTX_KINDS\.length\)/.test(fnText(as, "hzTgCtxEnsure").body), "the ring is one sprite and the type loop draws each icon once");
expect(scan.indexOf("hzTgCtx") < 0, "the scanner card block is unchanged");
expect(/HarvestButtonData/.test(mono) && /PICK_TYPE_FLORA/.test(mono) && /PICK_TYPE_FAUNA/.test(mono) && /gotoAndStop\("Dead"\)/.test(mono), "harvest and the dead-fauna plate live on the scanner menu");
expect(/MonocleMenu_Harvest/.test(mono), "harvest dispatches the scanner event");

const liveBody = fnText(as, "hzSetLive").body;
const tgAt = liveBody.indexOf("if(p.ShowTarget != undefined)");
const tgBlock = liveBody.slice(tgAt, liveBody.indexOf("if(p.TargetAnchor", tgAt));
expect(/var tgCh:Boolean = wantTg != this\.hzShowTarget;/.test(tgBlock) && tgBlock.indexOf("this.hzShowTarget = wantTg;") < tgBlock.indexOf("if(tgCh) { this.hzTgCtxApply(); }"), "F11 live apply refreshes the icon only after Show Target changes");
expect(!/hzTgCtxPick|hzTgCtxScan|hzTgCtxOnAct/.test(liveBody), "the settings apply does not walk the buttons");
const okBody = fnText(as, "hzSetApply").body;
expect(/if\(p == null\) \{ this\.hzSetClose\(\); return; \}\s*this\.hzSetLive\(p\);/.test(okBody), "OK uses the same live apply");
expect(fnText(as, "hzSetChange").body.indexOf("this.hzSetLive(this.hzSetPend)") >= 0, "a live F11 change pushes the pending settings");

["hzDrawMag", "hzApplyTypo", "hzRedrawBodies", "hzApplyAccentLive", "hzDrawCompassMarkers", "hzApplyScale", "hzLayout", "hz26SetLive", "hz31SetLive", "hz34SetLive", "hz40SetLive", "hz42ScSetLive", "hzRefreshVisibility", "hzFontApply", "hzTakeTextOpacity", "hz51HexCommit", "hz38GiveBackVanilla"].forEach(function (n) {
	H[n] = function () { if (n === "hz38GiveBackVanilla") { this.giveN++; } };
});
H.hzAccentOf = function () { return 1; };
H.HZ_ACCENT = 1;
H.hzAccentChoice = 0;
H.hzCardColor = 0;
H.hzCardOpacity = 1;
H.hzTextScale = 1;
H.hzHeaderStyle = 0;
H.hzTextShadow = false;
H.hzHudScale = 1;
H.hzShowTarget = true;
H.hzUserHidden = false;
H.hzArrange = false;
H.hzObjRing = 0;
H.hzTgCtxKind = "ship";
H.hzTgCtxLive = true;
H.hzTgCtxShown = "ship";
H.hzTgSX = NaN;
H.hzTgSY = NaN;
H.giveN = 0;
H.applyN = 0;
H.pickN = 0;
H.hzEqKind = "";
function spr(vis) { return { visible: vis, x: 0, y: 0 }; }
H.hzTgCtx = spr(true);
H.hzTgCtxRing = spr(true);
H.hzTgCtxIc = { ship: spr(true) };
H.RolloverWidget_mc = { x: 0, y: 0 };
bind("hzTgCtxPlace");
bind("hzTgCtxApply");
bind("hzSetLive");
bind("hzSetApply");
const realApply = H.hzTgCtxApply;
H.hzTgCtxApply = function () { this.applyN++; return realApply.call(this); };
const realPick = H.hzTgCtxPick;
H.hzTgCtxPick = function () { this.pickN++; return realPick.apply(this, arguments); };
H.hzBuildIniText = function () { return ""; };
H.hzSetClose = function () { this.closed = (this.closed || 0) + 1; };
H.hzSetHexK = "";

H.hzSetLive({ ShowTarget: false, CardOpacity: 1, AccentColor: 0, CardColor: 0, HudScale: 1, TextScale: 1, HeaderStyle: 0, TextShadow: false });
expect(H.hzShowTarget === false && H.hzTgCtx.visible === false && H.applyN === 1 && H.giveN === 1 && H.pickN === 0 && H.hzTgCtxKind === "ship", "F11 live off hides the stored icon and does not walk the buttons");
H.hzSetLive({ ShowTarget: false, CardOpacity: 1, AccentColor: 0, CardColor: 0, HudScale: 1, TextScale: 1, HeaderStyle: 0, TextShadow: false });
expect(H.applyN === 1 && H.hzTgCtx.visible === false, "a live edit that leaves Show Target off does not paint the icon again");
H.hzSetLive({ ShowTarget: true, CardOpacity: 1, AccentColor: 0, CardColor: 0, HudScale: 1, TextScale: 1, HeaderStyle: 0, TextShadow: false });
expect(H.hzShowTarget === true && H.hzTgCtx.visible === false && H.hzTgCtxIc.ship.visible === false && H.applyN === 2 && H.giveN === 1 && H.pickN === 0 && H.hzTgCtxKind === "ship", "F11 live on keeps the chest icon hidden; the pill draws the stored type");
H.hzSetPend = { ShowTarget: false, CardOpacity: 1, AccentColor: 0, CardColor: 0, HudScale: 1, TextScale: 1, HeaderStyle: 0, TextShadow: false };
H.hzSetApply();
expect(H.hzShowTarget === false && H.hzTgCtx.visible === false && H.applyN === 3 && H.pickN === 0 && H.closed === 1, "OK off hides the icon through the same live apply");
H.hzSetPend = { ShowTarget: true, CardOpacity: 1, AccentColor: 0, CardColor: 0, HudScale: 1, TextScale: 1, HeaderStyle: 0, TextShadow: false };
H.hzSetApply();
expect(H.hzShowTarget === true && H.hzTgCtx.visible === false && H.applyN === 4 && H.pickN === 0 && H.hzTgCtxKind === "ship" && H.closed === 2, "OK on keeps the chest icon hidden and does not walk the buttons");
expect(/hzT19CtxFill\(g,ctxKind/.test(fnText(as, "hzT19PromptPill").body) && /beginFill\(col,1\)/.test(fnText(as, "hzT19CtxFill").body), "the compact prompt draws a filled icon the height of the name");
expect(fnText(as, "hzOnTgRoll").body.indexOf("hzTgCtxPlace") < 0, "a rollover position event does not move a chest icon");

console.log((failed ? "FAILED " : "PASSED ") + passed + " ok, " + failed + " FAIL");
process.exit(failed ? 1 : 0);
