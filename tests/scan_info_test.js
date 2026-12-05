// Scanned flora and fauna card: only a scanned plant or creature, from fields
// the game already sent. The card is not on the 6-frame poll.
// Run: node tests/scan_info_test.js
// Author: Moragar. Last modified: 2026-12-05.
"use strict";
const fs = require("fs");
const path = require("path");
const root = path.resolve(__dirname, "..");
function read(rel) { return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n"); }
const hzs = read("actionscript/scanner/hzs_block.as");
const hud = read("actionscript/horizon_block.as");

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; return; }
	failed++;
	console.error("FAIL " + msg);
}
function fnText(src, name) {
	const re = new RegExp("(?:private|public) function " + name + "\\(([^)]*)\\)[^{]*\\{");
	const m = re.exec(src);
	if (!m) throw new Error("missing " + name);
	const brace = m.index + m[0].length - 1;
	let depth = 0;
	for (let p = brace; p < src.length; p++) {
		if (src[p] === "{") depth++;
		else if (src[p] === "}") { depth--; if (depth === 0) return { params: m[1], body: src.slice(brace + 1, p) }; }
	}
	throw new Error("unbalanced " + name);
}
function asToJs(body) {
	return body
		.replace(/for each\(var (\w+):[\w.*]+ in /g, "for (const $1 of ")
		.replace(/catch\((\w+):\w+\)/g, "catch($1)")
		.replace(/var (\w+):[\w.*]+/g, "let $1")
		.replace(/ as [A-Za-z0-9_.]+/g, "");
}
const PRE = "function uint(n){return Number(n)>>>0;} function int(n){return Math.trunc(Number(n));}\n";
function compile(src, name) {
	const f = fnText(src, name);
	const params = [];
	for (const raw of f.params.split(",")) {
		const p = raw.trim();
		if (!p) continue;
		params.push(p.split(":")[0].split("=")[0].trim());
	}
	return new Function(...params, PRE + asToJs(f.body));
}

const host = {
	PICK_TYPE_FLORA: 2,
	PICK_TYPE_FAUNA: 3,
	PICK_TYPE_OBJECT: 4,
	CurrentPickRefType: 2,
	hzsPA: null,
	show: true,
	hzsOn: function (k) { return k === "ScanShowInfo" ? this.show : true; },
	hzsTr: function (s) { return s === "$TERRITORIAL" ? "Territorial" : String(s); }
};
host.hzsTrim = compile(hzs, "hzsTrim");
host.hzsInfoLine = compile(hzs, "hzsInfoLine");
host.hzsMInfo = compile(hzs, "hzsMInfo");
for (const k of Object.keys(host)) if (typeof host[k] === "function") host[k] = host[k].bind(host);

host.hzsPA = { bIsDiscovered: false, sTemperment: "Territorial", PickRefDetailsA: ["Hide"], bIsHarvestable: true, sHarvestableString: "Fiber" };
expect(host.hzsMInfo() == null, "an unscanned plant shows nothing");
host.hzsPA.bIsDiscovered = true;
host.CurrentPickRefType = 4;
expect(host.hzsMInfo() == null, "a scanned object that is not flora or fauna shows nothing");
host.CurrentPickRefType = 3;
host.hzsPA.uRarity = 4;
let m = host.hzsMInfo();
expect(m && m.temp === "Territorial" && m.lines.length === 1 && m.lines[0] === "Hide" && m.hv === "Fiber" && m.rar === "", "a scanned creature shows temperament, the note, and the harvest, and does not use the flora rarity frame");
host.hzsPA.PickRefDetailsA = ["Territorial", "Territorial", "Fiber"];
m = host.hzsMInfo();
expect(m && m.temp === "Territorial" && m.lines.length === 1 && m.lines[0] === "Fiber" && m.hv === "", "the temperament is not repeated, and a harvest name already listed is not repeated");
host.hzsPA.sTemperment = "$TERRITORIAL";
host.hzsPA.PickRefDetailsA = [];
host.hzsPA.bIsHarvestable = false;
host.hzsPA.sHarvestableString = "$HARVEST";
m = host.hzsMInfo();
expect(m && m.temp === "Territorial" && m.hv === "", "a $ temperament is translated and an unresolved harvest token is omitted");
host.hzsPA.sHarvestableString = "Sealant";
m = host.hzsMInfo();
expect(m && m.hv === "Sealant", "a plain harvest name is shown even when the fauna action is not the harvest button");
host.CurrentPickRefType = 2;
host.hzsPA.uRarity = 0;
m = host.hzsMInfo();
expect(m && m.rar === "", "the standard flora frame (0) is not a rarity line");
host.hzsPA.uRarity = 2;
m = host.hzsMInfo();
expect(m && m.rar === "EPIC", "flora rarity 2 is the Epic name-plate frame");
host.hzsPA.uRarity = 1;
m = host.hzsMInfo();
expect(m && m.rar === "RARE", "flora rarity 1 is Rare");
host.hzsPA.uRarity = 3;
m = host.hzsMInfo();
expect(m && m.rar === "LEGENDARY", "flora rarity 3 is Legendary");
host.hzsPA.uRarity = 4;
m = host.hzsMInfo();
expect(m && m.rar === "EXOTIC", "flora rarity 4 is Exotic");
host.show = false;
expect(host.hzsMInfo() == null, "the F11 switch hides the card");
host.show = true;
host.hzsAim = false;
expect(host.hzsMInfo() == null, "the card hides when the cached aim flag says the crosshair is off the object");
host.hzsAim = true;
expect(host.hzsMInfo() != null, "the card shows again when the cached aim flag is on");
const aimSrc = ["hzsOnRoll", "hzsOnActAim", "hzsAimFromPick", "hzsAimNear", "hzsAimBodyY", "hzsAimApply"].map((n) => fnText(hzs, n).body).join("\n");
expect(!/ENTER_FRAME|setInterval|aScannableMarkers|getLineMetrics/.test(aimSrc), "the aim check is not a frame loop, a marker search, or a text measure");
expect(fnText(hzs, "hzsAimApply").body.indexOf("hzsRollShow") < 0, "the activate flag does not force the card on");
expect(fnText(hzs, "hzsAimBodyY").body.indexOf("PICK_TYPE_NPC") >= 0 && fnText(hzs, "hzsAimBodyY").body.indexOf("HZS_AIM_LIFT_CAP") >= 0, "only an actor is lifted, and the lift is capped");
expect(!/\bvar x\s*:/.test(fnText(hzs, "hzsOnRoll").body), "hzsOnRoll does not declare x (AS3 function scope would collide with catch)");
expect(fnText(hzs, "hzsTick").body.indexOf("hzsAim") < 0, "the frame tick does not run the aim check");
expect(hzs.indexOf('this.hzsSub("HUDRolloverData",this.hzsOnRoll)') >= 0 && hzs.indexOf('this.hzsSub("HUDRolloverActivationData",this.hzsOnActAim)') >= 0, "the aim check listens to the hover card's existing providers");
global.HZS_AIM_FRAC = 0.08;
const near = compile(hzs, "hzsAimNear").bind({ stage: { stageWidth: 1920, stageHeight: 1080 } });
expect(near(960, 540) === true, "a target under the crosshair is inside the fixed angle");
expect(near(960 + 1920 * 0.2, 540) === false, "a target well off center is outside the fixed angle at the same distance");
expect(near(0.5, 0.5) === true && near(0.5 + 0.2, 0.5) === false, "a 0..1 screen position uses the same fixed fraction");
expect(near(0, 0) === true, "a zeroed rollover position is not read as off-angle");
global.HZS_AIM_BODY = 1.4;
global.HZS_AIM_VFOV = 0.951;
global.HZS_AIM_LIFT_CAP = 1;
const PICK_NPC = 4;
const bodyY = compile(hzs, "hzsAimBodyY");
const apply = compile(hzs, "hzsAimApply");
function aimHost(extra) {
	const h = {
		PICK_TYPE_NPC: PICK_NPC,
		CurrentPickRefType: 2,
		hzsFD: { iScanDistance: 2 },
		hzsRollHave: true,
		hzsRollX: 960,
		hzsRollY: 540,
		hzsAim: true,
		hzsReady: false,
		stage: { stageWidth: 1920, stageHeight: 1080 }
	};
	Object.assign(h, extra || {});
	h.hzsAimNear = near;
	h.hzsAimBodyY = bodyY.bind(h);
	h.hzsAimApply = apply.bind(h);
	return h;
}
const feetY = 540 + Math.atan(1.4 / 2) / 0.951 * 1080;
const onChest = aimHost({ CurrentPickRefType: PICK_NPC, hzsRollY: feetY });
onChest.hzsAimApply();
expect(onChest.hzsAim === true, "an actor root one torso-height below the crosshair at 2 m still counts as aimed");
const beside = aimHost({ CurrentPickRefType: PICK_NPC, hzsRollX: 960 + 400, hzsRollY: feetY });
beside.hzsAimApply();
expect(beside.hzsAim === false, "an actor well to the side stays hidden after the torso lift");
const plantLow = aimHost({ CurrentPickRefType: 2, hzsRollY: 540 + 400 });
plantLow.hzsAimApply();
expect(plantLow.hzsAim === false, "a plant below the crosshair is not given the actor lift");
const flagged = aimHost({ CurrentPickRefType: 2, hzsRollShow: true, hzsRollX: 960 + 400, hzsRollY: 540 });
flagged.hzsAimApply();
expect(flagged.hzsAim === false, "the activate flag cannot keep a card whose screen point is outside the fixed angle");
const gamePoint = aimHost({ CurrentPickRefType: PICK_NPC, hzsRollX: 960, hzsRollY: 540 });
gamePoint.hzsAimApply();
expect(gamePoint.hzsAim === true, "an actor whose game point is already on the crosshair stays up");
const capped = aimHost({ CurrentPickRefType: PICK_NPC, hzsFD: { iScanDistance: 0.5 }, hzsRollX: 960 + 400, hzsRollY: 540 + 1080 });
capped.hzsAimApply();
expect(capped.hzsAim === false, "a capped body lift does not pull a sideways actor into the angle");
const noDist = aimHost({ CurrentPickRefType: PICK_NPC, hzsFD: null, hzsRollY: feetY });
noDist.hzsAimApply();
expect(noDist.hzsAim === false, "an actor root with no scan distance is not lifted");
expect(/sx == 0 && sy == 0/.test(fnText(hzs, "hzsOnRoll").body) && /px == 0 && py == 0/.test(fnText(hzs, "hzsAimFromPick").body), "a (0, 0) rollover or pick is ignored before the angle check");
expect(fnText(hzs, "hzsMInfo").body.indexOf("hzAccentHex") < 0, "the card does not read the HUD accent");

const drawAll = fnText(hzs, "hzsDrawAll").body;
expect(drawAll.indexOf('n == "Info"') >= 0 && drawAll.indexOf("!ev") >= 0, "the info card is skipped on the 6-frame poll");
expect((hzs.match(/addEventListener\(Event\.ENTER_FRAME/g) || []).length === 1, "the scanner still has one frame listener");
expect(fnText(hzs, "hzsDInfo").body.indexOf("new Sprite") < 0 && fnText(hzs, "hzsMInfo").body.indexOf("ENTER_FRAME") < 0, "the card does not make a scratch clip or its own frame listener");
expect(fnText(hzs, "hzsDInfo").body.indexOf('hzsCs("RARITY")') >= 0 && fnText(hzs, "hzsDInfo").body.indexOf('hzsCs("RESOURCES")') >= 0, "the card labels rarity and the resource lines");
expect(fnText(hzs, "hzsMInfo").body.indexOf("PICK_TYPE_FLORA") >= 0 && fnText(hzs, "hzsMInfo").body.indexOf("uRarity") >= 0, "rarity is read from the flora pick the game already sent");

function keysOf(src, name) {
	const m = src.match(new RegExp("private static const " + name + ":Array = (\\[.*\\]);"));
	if (!m) throw new Error("no " + name);
	return JSON.parse(m[1]).map((d) => d[0]);
}
const a = keysOf(hzs, "HZS_KEYS");
const b = keysOf(hud, "HZ40_SCAN_KEYS");
for (const k of ["ScanShowInfo", "ScanInfoX", "ScanInfoY", "ScanInfoScale"]) {
	expect(a.indexOf(k) >= 0 && b.indexOf(k) >= 0, k + " is in the scanner table and the HUD table");
}
expect(a[a.indexOf("ScanShowWorldTags") + 1] === "ScanShowInfo" && b[b.indexOf("ScanShowWorldTags") + 1] === "ScanShowInfo", "ScanShowInfo follows the world-tag switch in both tables");
expect(a[a.indexOf("ScanHintsY") + 1] === "ScanInfoX" && b[b.indexOf("ScanHintsY") + 1] === "ScanInfoX", "the info position follows the hint position");
expect(a[a.indexOf("ScanHintsScale") + 1] === "ScanInfoScale" && b[b.indexOf("ScanHintsScale") + 1] === "ScanInfoScale", "the info size follows the hint size");
expect(hud.indexOf('"Info","Vitals"') >= 0 && hud.indexOf('"SCANNED INFO","VITALS"') >= 0, "ARRANGE SCANNER includes the info card");
expect(hud.indexOf('{"k":"ScanShowInfo"') >= 0, "F11 has the show switch");

if (failed) { console.error(failed + " FAILED"); process.exit(1); }
console.log("scan_info_test passed (" + passed + ")");
