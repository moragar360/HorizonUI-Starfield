// Hover-ring context icon. Runs the production pickers from horizon_block.as.
// Run: node tests/hover_context_icon_test.js
// The type comes from HUDRolloverActivationData the HUD already stores:
// uDoorIcon, uMode, a lock level after a line break, and the button verb.
// Flora and fauna stay on the scanner card. A dead lootable creature is a container.
// Author: Moragar. Last modified: 2026-12-14.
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
	// The game compiles \u escapes. The picker matches the characters, not the source spelling.
	return m[1].replace(/\\u([0-9A-Fa-f]{4})/g, function (_, h) { return String.fromCharCode(parseInt(h, 16)); });
}

const H = {
	HZ_TG_CTX_PERSON: constString("HZ_TG_CTX_PERSON"),
	HZ_TG_CTX_SHIP: constString("HZ_TG_CTX_SHIP"),
	HZ_TG_CTX_BOX: constString("HZ_TG_CTX_BOX"),
	HZ_TG_CTX_VEHICLE: constString("HZ_TG_CTX_VEHICLE"),
	HZ_TG_CTX_TAKE: constString("HZ_TG_CTX_TAKE"),
	HZ_TG_CTX_TERMINAL: constString("HZ_TG_CTX_TERMINAL"),
	hzL: function (k, fb) { return fb; },   // English game: no localized verbs, only the built-in lists
	HZ_HCT_COMMAND: 8,
	hzTgCtxScanR: null,
	hzObjRing: 0,
	hzTgHpV: -1,
	hzTgOnScr: false,
	hzCrossType: 0,
	hzT19ActCached: "",
	hzTgAct: null,
	hzTgCtxPay: null,
	hzTgVSh: constString("HZ_TG_CTX_SHIP"), hzTgVVe: constString("HZ_TG_CTX_VEHICLE"), hzTgVPe: constString("HZ_TG_CTX_PERSON"),
	hzTgVBx: constString("HZ_TG_CTX_BOX"), hzTgVTk: constString("HZ_TG_CTX_TAKE"), hzTgVTe: constString("HZ_TG_CTX_TERMINAL"),
	hzTgVDo: constString("HZ_TG_VERB_DOOR"),
	hzTgVTu: constString("HZ_TG_CTX_TURRET"),
	HZ_TG_CTX_S: 18,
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
["hzTgCtxFoeNow", "hzTgCtxLiveOf", "hzTgCtxLockText", "hzTgApos", "hzTgCtxVerb", "hzTgCtxVerbFlag", "hzTgCtxVerbHit", "hzTgVerbMerge", "hzTgVerbBuild", "hzTgCtxScan", "hzTgCtxPick", "hzTgCtxOnAct"].forEach(bind);
H.hzTgCtxSet = function (kind, live) { this.setN++; this.hzTgCtxKind = kind; this.hzTgCtxLive = live; };

function btn(text, extra) {
	return Object.assign({ bVisible: true, bEnabled: true, bPressAndRelease: true, sTextPressAndRelease: text, sTextHold: "" }, extra || {});
}
function act(mode, buttons, extra) {
	return Object.assign({ bShowRolloverActivation: true, uMode: mode, aButtons: buttons || [], uDoorIcon: 0 }, extra || {});
}

expect(H.hzTgCtxPick(act(0, [btn("Talk")]), false) === "person", "TALK is a person");
expect(H.hzTgCtxPick(act(0, [btn("$TRADE")]), false) === "person", "$TRADE is a person");
expect(H.hzTgCtxPick(act(0, [btn("Reden")]), false) === "generic" && H.hzTgCtxLiveOf(act(0, [btn("Reden")])), "0.44.1 round 2: an unrecognized verb is the generic (neutral) icon, not the terminal");
expect(H.hzTgCtxPick(act(0, [btn("Sit")]), false) === "terminal", "0.44.1: SIT (furniture) is the terminal / activator icon");
expect(H.hzTgCtxPick(act(0, [btn("Sit")]), true) === "terminal", "a chair in front of an enemy is still the activator icon");
expect(H.hzTgCtxPick(act(0, [btn("Activate")]), false) === "terminal" && H.hzTgCtxPick(act(0, [btn("Use")]), false) === "terminal", "0.44.1: a terminal / kiosk activator is the terminal icon");
expect(H.hzTgCtxPick(act(0, [btn("Drive")]), false) === "vehicle" && H.hzTgCtxPick(act(0, [btn("Enter Vehicle")]), false) === "vehicle", "0.44.1: the DRIVE / ENTER VEHICLE prompt is the vehicle icon");
expect(H.hzTgCtxPick(act(0, [btn("Enter")]), false) === "generic", "round 2: a bare ENTER (doors, hatches) is not a vehicle");
expect(H.hzTgCtxPick(act(0, [btn("Board"), btn("Drive")]), false) === "ship", "a ship verb wins over a vehicle verb");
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
expect(H.hzTgCtxPick(act(0, [btn("Close")]), false) === "door", "CLOSE (transit car, elevator, door) is a door even with uDoorIcon 0");
expect(H.hzTgCtxPick(act(0, [btn("Schliessen")]), false) === "door", "German SCHLIESSEN is the same door");
expect(H.hzTgCtxPick(act(0, [btn("Fermer")]), false) === "door" && H.hzTgCtxPick(act(0, [btn("Cerrar")]), false) === "door" && H.hzTgCtxPick(act(0, [btn("Fechar")]), false) === "door", "French, Spanish, and Portuguese CLOSE are doors");
expect(H.hzTgCtxPick(act(0, [btn("Chiudere")]), false) === "door" && H.hzTgCtxPick(act(0, [btn("Zamknij")]), false) === "door", "Italian and Polish CLOSE are doors");
expect(H.hzTgCtxPick(act(0, [btn("\u9589\u3058\u308B")]), false) === "door" && H.hzTgCtxPick(act(0, [btn("\u5173\u95ED")]), false) === "door", "Japanese and Chinese CLOSE are doors");
expect(H.hzTgCtxPick(act(0, [btn("Close\nNovice")]), false) === "doorLock", "CLOSE plus a lock level is a locked door");
expect(H.hzTgCtxPick(act(0, [btn("Board"), btn("Close")]), false) === "ship", "a ship verb still wins over CLOSE");
expect(H.hzTgCtxPick(act(0, [btn("Open")], { uDoorIcon: 1 }), false) === "door", "uDoorIcon 1 is a load door");
expect(H.hzTgCtxPick(act(0, [btn("Open")], { uDoorIcon: 1, sHeaderText: "Abandoned Cryo Lab" }), false) === "door", "a location entrance that says OPEN (a cryo lab) uses the door icon");
expect(H.hzTgCtxPick(act(0, [btn("Open")], { uDoorIcon: 0, sHeaderText: "Abandoned Cryo Lab" }), false) === "container", "OPEN without the door bit stays a container, even when the name is a place");
expect(H.hzTgCtxPick(act(0, [btn("Ouvrir\nExpert")], { uDoorIcon: 2 }), false) === "doorLock", "uDoorIcon 2 plus a lock level is a locked door");
expect(H.hzTgCtxPick(act(0, [btn("Talk")], { uDoorIcon: 1 }), false) === "door", "a door icon wins over TALK");
expect(H.hzTgCtxPick(act(0, [btn("Board")]), false) === "ship", "BOARD is a ship");
expect(H.hzTgCtxPick(act(0, [btn("$HAIL")]), false) === "ship", "$HAIL is a ship");
expect(!H.hzTgCtxLiveOf(act(3, [btn("$HARVEST")])) && H.hzTgCtxPick(act(3, [btn("$HARVEST")]), false) === "", "scanner item mode is not the hover card");
expect(!H.hzTgCtxLiveOf(act(5, [btn("Open")])) && H.hzTgCtxPick(act(5, [btn("Open")]), false) === "", "scanner inventory mode is not the hover card");
expect(H.hzTgCtxPick(act(0, [btn("Harvest")]), false) === "generic", "a harvest verb does not grow a flora icon");
expect(H.hzTgCtxPick(act(0, [btn("Bioscan")]), false) === "generic", "a bioscan verb does not grow a fauna icon");
expect(H.hzTgCtxPick(act(0, [], { sHeaderText: "Ballistic Turret" }), false) === "turret", "an owned outpost turret with no activate verb is the turret icon, not the old circle");
expect(H.hzTgCtxPick(act(0, [], { sHeaderText: "TURRET" }), false) === "turret", "a header that is only TURRET is the turret icon");
expect(H.hzTgCtxPick(act(0, [], { sHeaderText: "Laser Turret Mk I" }), false) === "turret" && H.hzTgCtxPick(act(0, [], { sHeaderText: "Tick Turret" }), false) === "turret", "laser and tick turrets use the same icon");
expect(H.hzTgCtxPick(act(0, [], { sHeaderText: "Tourelle balistique" }), false) === "turret", "a French turret name is the turret icon");
expect(H.hzTgCtxPick(act(0, [], { sHeaderText: "Ballistisches Gesch\u00fctz" }), false) === "turret", "a German turret name is the turret icon");
expect(H.hzTgCtxPick(act(0, [], { sHeaderText: "Torreta bal\u00edstica" }), false) === "turret", "a Spanish or Portuguese turret name is the turret icon");
expect(H.hzTgCtxPick(act(0, [], { sHeaderText: "Torretta balistica" }), false) === "turret", "an Italian turret name is the turret icon");
expect(H.hzTgCtxPick(act(0, [], { sHeaderText: "Wie\u017cyczka balistyczna" }), false) === "turret", "a Polish turret name is the turret icon");
expect(H.hzTgCtxPick(act(0, [], { sHeaderText: "\u30bf\u30ec\u30c3\u30c8" }), false) === "turret", "a Japanese turret name is the turret icon");
expect(H.hzTgCtxPick(act(0, [], { sHeaderText: "\u70ae\u5854" }), false) === "turret", "a Chinese turret name is the turret icon");
expect(H.hzTgCtxPick(act(0, [btn("Use")], { sHeaderText: "Turret Control" }), false) === "terminal", "USE on a turret-control terminal stays the terminal icon");
expect(H.hzTgCtxPick(act(0, [btn("Open")], { sHeaderText: "Turret Crate" }), false) === "container", "OPEN stays a container when the name contains turret");
expect(H.hzTgCtxPick(act(0, [btn("Talk")], { sHeaderText: "Turret" }), false) === "person", "TALK stays a person when the name contains turret");
expect(H.hzTgCtxPick(act(0, [], { sHeaderText: "Turret" }), true) === "person", "a foe with no verb stays a person, even when the name says turret");
expect(H.hzTgCtxPick(act(0, [], { sHeaderText: "Storage Crate" }), false) === "generic", "a prompt with no verb and a name that is not a turret stays the old circle");
expect(H.hzTgCtxPick(act(0, [btn("Harvest")], { sHeaderText: "Wild Root" }), false) === "generic", "a harvest prompt whose name is not a turret stays the old circle");
expect(H.hzTgCtxPick(act(0, [btn("Talk", { bVisible: false }), btn("Sit")]), false) === "terminal", "a hidden TALK button is not a person");
expect(H.hzTgCtxPick({ bShowRolloverActivation: false, uMode: 0, aButtons: [btn("Sit")] }, false) === "", "no live prompt is the only empty result");
expect(!H.hzTgCtxLiveOf({ bShowRolloverActivation: false, uMode: 0, aButtons: [btn("Talk")] }), "a hidden prompt has no ring");
expect(!H.hzTgCtxLockText("Open") && H.hzTgCtxLockText("Unlock\nNovice") && H.hzTgCtxLockText("Unlock\n") === false, "only a line break with text after it is a lock level");

H.hzCrossType = 8;
H.hzTgHpV = 1;
H.hzTgOnScr = true;
expect(H.hzTgCtxFoeNow() === 0, "giving an order is not the foe person bit");
H.hzCrossType = 0;
expect(H.hzTgCtxFoeNow() === 1, "a crosshair enemy with health is the foe bit");

expect(!/hzTgCtxOwnRing|hzTgCtxWant|hzTgCtxRing|hzTgCtxPlace/.test(as), "0.44.1: the chest-ring host and its own ring are gone (no ring drawn on the game's RolloverWidget)");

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
// 0.44.1 round 5: the label re-pick runs only where the labels are read on an edge (hzT19LblKeep, inside the LblDue branch)
{
	const keep = fnText(as, "hzT19LblKeep");
	const calls = (as.match(/this\.hzTgCtxLblPick\(/g) || []).length;
	// 0.44.1 round 6: the re-pick is gone (the printed labels lag the payload by one redraw); the type is never read from labels
	expect(!keep || (calls === 0 && keep.body.indexOf("hzTgCtx") < 0), "the icon type is never picked from the printed labels");
}
const onAct = fnText(as, "hzTgCtxOnAct").body;
expect(onAct.indexOf("hzTgCtxPay") < onAct.indexOf("hzTgCtxPick"), "the stamp compare returns before the button walk");
const enemy = fnText(as, "hzOnTgEnemy").body;
expect(/if\(idCh \|\| foe0 != this\.hzTgCtxFoeNow\(\)\)/.test(enemy), "enemy updates pick only when the target or the foe bit changes");
expect(!/hzTgCtxPick|hzTgCtxScan/.test(enemy), "the enemy handler does not walk buttons itself");
const blockStart = as.indexOf("// ---- Hover-ring context icon");
const blockEnd = as.indexOf("private var hzTgAimR", blockStart);
const block = as.slice(blockStart, blockEnd);
expect(!/addEventListener|Subscribe\(/.test(block), "the icon adds no listener");
{ const cf = fnText(as, "hzT19CtxFill").body; const keys = (as.match(/HZ_TG_CTX_KEYS:Array = \[([^\]]*)\]/) || [, ""])[1].split(",").map((k) => k.replace(/"/g, "").trim());
	expect(keys.length === 11 && keys.indexOf("turret") >= 0 && keys.indexOf("generic") >= 0 && /key == "generic"/.test(fnText(as, "hzTgCtxArt").body) && keys.filter((k) => k !== "generic").every((k) => cf.indexOf('kind == "' + k + '"') >= 0) && /hzT19CtxFill\(g,key,0,0,HZ_TG_CTX_S,col\)/.test(fnText(as, "hzTgCtxArt").body), "each type has its own drawing, including the turret; the generic one has its own draw function"); }
expect(fnText(as, "hzTgCtxGenericArt").body.indexOf("drawCircle") >= 0 && fnText(as, "hzTgCtxGenericArt").body.indexOf("turret") < 0, "the old circle draw is unchanged and is not the turret");
expect(fnText(as, "hzTgCtxPick").body.indexOf('return "turret"') > fnText(as, "hzTgCtxPick").body.indexOf('return "terminal"') && fnText(as, "hzT19Tick").body.indexOf("hzTgVTu") < 0 && /sHeaderText/.test(fnText(as, "hzT19ActPay").body), "the turret name is read only in the change-driven picker; the payload stamp already includes the header");
expect(!/ctxFlora|ctxFauna|flora|fauna/.test(fnText(as, "hzTgCtxArt").body), "the ring art has no flora or fauna icon");
expect(/this\.hzT19G\.addChild\(host\)/.test(fnText(as, "hzTgCtxEnsure").body) && !/RolloverWidget/.test(fnText(as, "hzTgCtxEnsure").body), "0.44.1: the icon layer is a child of Horizon's card sprite, not the game's RolloverWidget");
expect((fnText(as, "hzTgCtxIcon").body.match(/this\.hzIcon\(/g) || []).length === 1 && /if\(sp != null\) \{ return sp; \}/.test(fnText(as, "hzTgCtxIcon").body), "0.44.1: each type sprite is drawn once and then reused");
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
H.hzTgCtxOn = true;   // the compact pill is the card content
H.hzTgCtxIc = { ship: spr(true) };
H.hzT19G = { addChild: function () { throw new Error("no new host"); } };
H.hzIcon = function () { throw new Error("the cached sprite is reused, nothing is drawn"); };
bind("hzTgCtxEnsure");
bind("hzTgCtxIcon");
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
expect(H.hzShowTarget === false && H.hzTgCtx.visible === false && H.hzTgCtxIc.ship.visible === false && H.applyN === 1 && H.giveN === 1 && H.pickN === 0 && H.hzTgCtxKind === "ship", "F11 live off hides the icon layer and does not walk the buttons");
H.hzSetLive({ ShowTarget: false, CardOpacity: 1, AccentColor: 0, CardColor: 0, HudScale: 1, TextScale: 1, HeaderStyle: 0, TextShadow: false });
expect(H.applyN === 1 && H.hzTgCtx.visible === false, "a live edit that leaves Show Target off does not paint the icon again");
H.hzSetLive({ ShowTarget: true, CardOpacity: 1, AccentColor: 0, CardColor: 0, HudScale: 1, TextScale: 1, HeaderStyle: 0, TextShadow: false });
expect(H.hzShowTarget === true && H.hzTgCtx.visible === true && H.hzTgCtxIc.ship.visible === true && H.applyN === 2 && H.giveN === 1 && H.pickN === 0 && H.hzTgCtxKind === "ship", "F11 live on shows the stored type's cached sprite again (visibility only)");
H.hzSetPend = { ShowTarget: false, CardOpacity: 1, AccentColor: 0, CardColor: 0, HudScale: 1, TextScale: 1, HeaderStyle: 0, TextShadow: false };
H.hzSetApply();
expect(H.hzShowTarget === false && H.hzTgCtx.visible === false && H.applyN === 3 && H.pickN === 0 && H.closed === 1, "OK off hides the icon through the same live apply");
H.hzSetPend = { ShowTarget: true, CardOpacity: 1, AccentColor: 0, CardColor: 0, HudScale: 1, TextScale: 1, HeaderStyle: 0, TextShadow: false };
H.hzSetApply();
expect(H.hzShowTarget === true && H.hzTgCtx.visible === true && H.applyN === 4 && H.pickN === 0 && H.hzTgCtxKind === "ship" && H.closed === 2, "OK on shows the cached sprite and does not walk the buttons");
const pill = fnText(as, "hzT19PromptPill").body;
expect(/this\.hzTgCtxSlot\(true,/.test(pill) && !/hzT19CtxFill|hzT19Tile/.test(pill) && /beginFill\(col,1\)/.test(fnText(as, "hzT19CtxFill").body), "0.44.1: the compact prompt shows the cached filled icon in its slot and draws no icon itself");
expect(/HZ_TG_CTX_S:Number = 18;/.test(as) && /var iconS:Number = HZ_TG_CTX_S;/.test(pill), "0.44.1: the icon is 18 card units, the name's cap height");
expect(fnText(as, "hzOnTgRoll").body.indexOf("hzTgCtx") < 0, "a rollover position event does not move the icon");

// Every vanilla activate-icon type. These are vectors. None is a font glyph, and none is one empty rounded rect.
function iconGfx() {
	const ops = [];
	return {
		ops,
		lineStyle() { ops.push("line"); },
		beginFill() { ops.push("fill"); },
		endFill() { ops.push("end"); },
		moveTo() { ops.push("move"); },
		lineTo() { ops.push("lineTo"); },
		curveTo() { ops.push("curve"); },
		drawCircle() { ops.push("circle"); },
		drawRoundRect() { ops.push("round"); },
		drawRect() { ops.push("rect"); },
		drawEllipse() { ops.push("ellipse"); }
	};
}
bind("hzT19CtxFill");
bind("hzTgCtxGenericArt");
const iconKeys = ["person", "item", "container", "containerLock", "door", "doorLock", "ship", "vehicle", "terminal", "generic"];
for (const key of iconKeys) {
	const g = iconGfx();
	if (key === "generic") H.hzTgCtxGenericArt(g, 0xFFFFFF);
	else H.hzT19CtxFill(g, key, 0, 0, 18, 0xFFFFFF);
	const ink = g.ops.filter((o) => o === "lineTo" || o === "circle" || o === "round" || o === "rect" || o === "curve").length;
	expect(g.ops.indexOf("fill") >= 0 && ink > 0, key + " draws filled ink");
}
const doorArt = iconGfx();
H.hzT19CtxFill(doorArt, "door", 0, 0, 18, 1);
expect(doorArt.ops.indexOf("round") < 0 && doorArt.ops.filter((o) => o === "lineTo").length >= 8 && doorArt.ops.filter((o) => o === "end").length >= 2, "the door is a frame, a window, and a handle, not one rounded rect");
expect(H.hzTgCtxPick(act(0, [btn("Transfer")]), false) === "container", "TRANSFER, including a storage crate, is a container");
const fillBody = fnText(as, "hzT19CtxFill").body;
expect(fillBody.indexOf("drawRoundRect") < 0 && fillBody.indexOf("drawRect") < 0, "no activate icon uses drawRoundRect or drawRect");
for (const slab of ["item", "container", "containerLock", "vehicle", "terminal"]) {
	const g = iconGfx();
	H.hzT19CtxFill(g, slab, 0, 0, 18, 1);
	expect(g.ops.indexOf("round") < 0 && g.ops.indexOf("rect") < 0 && g.ops.filter((o) => o === "lineTo").length >= 4, slab + " is a closed line path, not a rounded rect");
}
const crate = iconGfx();
H.hzT19CtxFill(crate, "container", 0, 0, 18, 1);
expect(crate.ops.filter((o) => o === "end").length >= 3, "the crate is a body, a lid, and a clasp");
expect(fnText(as, "hzIconDraw").body.indexOf('if(kind.indexOf("ctx") == 0)') < fnText(as, "hzIconDraw").body.indexOf("lineStyle(1.3"), "context icons return before the shared stroke");

console.log((failed ? "FAILED " : "PASSED ") + passed + " ok, " + failed + " FAIL");
process.exit(failed ? 1 : 0);
