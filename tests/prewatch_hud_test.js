// Pre-watch HUD: each card follows its own HudModeData bit. The watch bit stays
// on the compass, the planet card, and the watch face. A new game parks the
// previous character on the loading-menu edge that already exists.
// Run: node tests/prewatch_hud_test.js
// Author: Moragar. Last modified: 2026-12-05.
"use strict";

const fs = require("fs");
const path = require("path");

const root = path.join(__dirname, "..");
const as = fs.readFileSync(path.join(root, "actionscript", "horizon_block.as"), "utf8");
const cpp = fs.readFileSync(path.join(root, "src", "main.cpp"), "utf8");
const hosts = [
	"actionscript/HUDMenu_1.as",
	"actionscript/HUDMenu_1.07.as",
	"actionscript/imp/himp1/scripts/HUDMenu.as",
	"actionscript/imp/himp1.07/scripts/HUDMenu.as",
].map((rel) => ({ rel, text: fs.readFileSync(path.join(root, rel), "utf8") }));

let failed = 0;
function expect(cond, msg) {
	if (cond) { console.log("ok  " + msg); return; }
	failed++;
	console.error("FAIL " + msg);
}
function fnText(src, name) {
	let i = src.indexOf("private function " + name + "(");
	if (i < 0) i = src.indexOf("public function " + name + "(");
	if (i < 0) throw new Error("missing " + name);
	const brace = src.indexOf("{", i);
	let depth = 0;
	for (let p = brace; p < src.length; p++) {
		if (src[p] === "{") depth++;
		else if (src[p] === "}") { depth--; if (depth === 0) return src.slice(i, p + 1); }
	}
	throw new Error("unbalanced " + name);
}
function between(src, a, b) {
	const i = src.indexOf(a);
	const j = src.indexOf(b, i + a.length);
	return i >= 0 && j > i ? src.slice(i, j) : "";
}

const vis = fnText(as, "hzRefreshVisibility");
expect(vis.indexOf("this.hz44GrpTick(false);") >= 0, "group hide still runs at the start of the refresh");
expect(/this\.hzHsCard\(cardBase\); this\.hzHsSync\(\)/.test(vis), "hazard status still follows the watch base");
expect(/HorizonEnv_mc[\s\S]{0,180}cardBase/.test(vis), "planet card still follows the watch base");
expect(/HorizonCompass_mc,cardBase/.test(vis), "compass still follows the watch base");
expect(/HorizonAffl_mc,full/.test(vis), "afflictions stay on the watch base");
expect(/hzFootOk\(this\.hzHudRight\)/.test(vis), "jetpack and vitals follow the right-meter bit");
expect(/hzFootOk\(this\.hzHudQuest\)/.test(vis) && /questBase && this\.hzShowQuests/.test(vis), "quests follow the quest-marker bit");
expect(/hzFootOk\(this\.hzHudCenter\)/.test(vis) && /ammoBase && this\.hzShowAmmo/.test(vis), "ammo follows the center bit");
expect(/if\(this\.hzArrange\) \{ this\.hzArrShowAll\(\); return; \}/.test(vis), "ARRANGE still returns before the bit gates");

const face = fnText(as, "hz43Want");
expect(/\(this\.hzGroupVisible \|\| this\.hzArrange\)/.test(face), "watch face still follows the watch bit or ARRANGE");

const tick = fnText(as, "hz26Tick");
expect(/var base:Boolean = this\.hzFootOk\(this\.hzHudHit\)/.test(tick), "hit marks follow the hit-indicator bit");
expect(/this\.hz26Vis\(base,now\)/.test(tick), "the frame clock handoff into hz26Vis is unchanged");
const vis26 = fnText(as, "hz26Vis");
expect(/hzFootOk\(this\.hzHudCenter\) && !this\.hz40Hide && this\.hzShowChar/.test(vis26), "credits follow the center bit and still hide in the hand scanner");
expect(/hzFootOk\(this\.hzHudEnemy\) && this\.hzEnemyBarOn/.test(vis26), "enemy bar follows the enemy-health bit");
expect(/hzFootOk\(this\.hzHudCenter\) && this\.hzStealthOn/.test(vis26), "stealth follows the center bit");
expect(!/hz40Hide && this\.hzFootOk\(this\.hzHudEnemy\)/.test(vis26), "the enemy bar is not given a new scanner hide");

const t19 = fnText(as, "hzT19Tick");
expect(/hzFootOk\(this\.hzHudQuick\)/.test(t19), "target tags follow the quick-container bit");
expect(/base && show && this\.hzTgPressLive/.test(t19), "a tag with a prompt also requires an enabled button");
expect(/bShowRolloverActivation/.test(t19), "the prompt still requires bShowRolloverActivation");
expect(/hzFootOk\(this\.hzHudEnemy\)/.test(t19), "a foe tag with no prompt follows the enemy bit");
expect(!/OpenContainer|SetCharGenHUDMode/.test(t19 + fnText(as, "hzHudMode")), "the plugin does not open a container or force chargen HUD mode");

const scan = fnText(as, "hz41VitTick");
expect(/this\.hz40Hide && this\.hzFootOk\(this\.hzHudRight\)/.test(scan), "scanner-kept vitals still require the scanner hide and now the vitals bit");

const mode = fnText(as, "hzHudMode");
expect(/GetDataFromClient/.test(fnText(as, "hzHudPeek")) && !/Subscribe\(/.test(fnText(as, "hzHudPeek")), "the handoff reads the current payload and does not subscribe again");
expect(/riseRt[\s\S]*HudJetpackData[\s\S]*PlayerFrequentData/.test(mode), "right meters prime jetpack and vitals once on that edge");
expect(/riseQk && this\.hzTgAct == null/.test(mode), "quick container primes the activation payload only when it is empty");
expect(!/\.visible\s*=\s*true/.test(mode), "the mode handler never forces a group visible");
expect(!/Timer|setInterval|ENTER_FRAME|getTimer/.test(mode + fnText(as, "hzSessionClear") + fnText(as, "hzFootOk")), "the new helpers add no timer or per-frame listener");
expect(/this\.hzVanArmHide\(\)/.test(mode), "a HUD mode change arms one re-hide of the vanilla affliction clips");
const vanArm = fnText(as, "hzVanArmHide") + fnText(as, "hzVanArmExit");
expect(/Event\.EXIT_FRAME/.test(vanArm) && /removeEventListener\(Event\.EXIT_FRAME/.test(vanArm) && !/ENTER_FRAME/.test(vanArm), "that re-hide is one exit frame and then the listener is gone");
expect(/this\.hz27BioHide\(\)/.test(vanArm) && /if\(this\.hz47On\) \{ this\.hz47Sync\(true\); \}/.test(vanArm), "the pass re-applies the bio hide, and the condition rows only while that hold is already on");

const clear = fnText(as, "hzSessionClear");
expect(/this\.hz26CharOk = false/.test(clear) && /this\.hzTgAct = null/.test(clear) && /this\.hzHudSaw = false/.test(clear), "a new game drops character payloads and arms one later prime");
expect(/hz27QClearSteps/.test(clear) && /hz27QCache\.length = 0/.test(clear), "a new game drops the previous quest's steps and saved ids");
expect(/hzQTitle\.text = "ACTIVE OBJECTIVE"/.test(clear), "a new game writes the same empty-title placeholder as a cleared quest");
expect(!/File|write|loadIni|trace\(/.test(clear), "the movie clear does no file I/O");

const rx = /BSUIDataManager\.Subscribe\("HudModeData"[\s\S]{0,1600}hzGroupVisible = BottomLeftGroup_mc\.visible; hzRefreshVisibility\(\);/;
for (const h of hosts) {
	expect(rx.test(h.text), h.rel + ": HudModeData still sets the watch bit from BottomLeftGroup and refreshes");
	expect(/hzHudMode\(BottomLeftGroup_mc\.visible,RightMeters_mc\.visible,CenterGroup_mc\.visible,EnemyHealthHolder_mc\.visible,param1\.data\.ModeVisibilityA\[HUDUtils\.QUICK_CONTAINER\]\.bVisible/.test(h.text), h.rel + ": stores each group bit, and the quick-container bit comes from the data");
	expect(fnText(h.text, "hzRefreshVisibility").indexOf("hzFootOk(this.hzHudRight)") >= 0, h.rel + ": the refresh uses the split");
}

const session = between(cpp, "void HzNewGameSession()", "void HzNoteLoadEdge");
const edge = between(cpp, "void HzNoteLoadEdge", "void Poll()");
expect(/QmLoadStoreFor\(hzlog::MakeCharacter\(0, ""\)\)/.test(session), "a new game parks the quick-slot store the way an unknown player id does");
expect(!/g_splashArmed\.store\(true/.test(session), "a new game does not arm the startup splash");
expect(/g_splashArmed\.load/.test(edge) && /g_ngFromMenu \|\| a_menu/.test(edge), "the loading edge skips a save load and a load that did not start at the main menu");
expect(cpp.indexOf("HzNoteLoadEdge(loading, menu)") > cpp.indexOf("void Poll()"), "the edge runs inside the existing job poll");
expect(/hudSafe && g_hzSessionClear\.exchange\(false/.test(cpp) && /HudInvoke\("hzSessionClear"\)/.test(cpp), "the movie clear is one invoke once the HUD is safe");
expect(!/kPostLoadGame|kMessage_NewGame|SetCharGenHUDMode/.test(session + edge), "no new-game message and no chargen HUD call");

// The ship hold and the button rule, as the movie implements them.
function footOk(bit, userHidden, inShip, watch) {
	if (userHidden) return false;
	if (inShip && !watch) return false;
	return bit;
}
function pressOk(a) {
	if (a == null) return false;
	const btns = a.aButtons;
	if (btns == null || btns.length === 0) return true;
	return btns.some((b) => b != null && b.bEnabled !== false);
}
expect(footOk(true, false, false, false) === true, "on foot, a card with its own bit on shows while the watch is hidden");
expect(footOk(false, false, false, false) === false, "a card whose own bit is off stays hidden");
expect(footOk(true, false, true, false) === false, "ship HUD, watch hidden: the other on-foot cards stay hidden");
expect(footOk(true, false, true, true) === true, "in a ship with the watch group up, the card follows its own bit");
expect(footOk(true, true, false, true) === false, "the user hide still hides the card");
expect(pressOk(null) === false, "no activation payload is not a live press");
expect(pressOk({ aButtons: [{ bEnabled: false }] }) === false, "a disabled button is not a Horizon action");
expect(pressOk({ aButtons: [{ bEnabled: false }, { bEnabled: true }] }) === true, "one enabled button is enough");
expect(pressOk({}) === true, "a prompt with no button list is not treated as disabled");

console.log("prewatch hud: " + (failed ? failed + " FAILED" : "all passed"));
process.exit(failed ? 1 : 0);
