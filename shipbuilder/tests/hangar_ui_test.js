// Purpose: tests for the hangar page (the first Ship Services screen), for the system
//    strip of the Upgrade Ship screen and for the Rename Ship card. They run the movie's
//    own code (HsbHangar.as, HsbUpgrade.as, HsbRename.as, HsbKit.as, HsbBox.as and their
//    wiring in HorizonShipBuilder.as) under Node on a stand-in screen with a toy game.
// What is proven:
//    1. the page is drawn only with the setting on and when every clip and field its cards
//       read is there; anything missing, another page on top, the game's Repair hold
//       button or its wait spinner, or a card that fails to draw leaves the whole page to
//       the game, with one log line that says why; the vehicle page, which the game shows
//       on the same panel, is always the game's own;
//    2. the cards show what the game sent: the ship header, the system rows with the
//       game's selected one marked, the overview rows, credits, prompts, and the system
//       card, which is drawn from the game's module feed and only in place of the game's
//       own module card;
//    3. the pointer drives the game's own controls: a row rolls onto and clicks the game's
//       meter, a prompt or a ship key sends the game's own event; no key is taken, and
//       the plugin is told to leave the wheel over the cards to the game;
//    4. only the cards a feed changed are repainted, and nothing is drawn or kept while
//       the page is not shown;
//    5. the Probe=1 lines carry field and clip names only, never a value;
//    6. the Upgrade Ship screen's strip is drawn only over the game's own strip and from
//       complete data, follows the game's entries (its window, its selected and disabled
//       ones), hands a press to the game's own entry or prompt event, repaints only when
//       the game's entries changed, and goes back to the game when it cannot be drawn;
//    7. in the builder the hub keeps the Selected Module card up for a part Horizon
//       describes itself, paints it when that part changes, and never on this page;
//    8. the Selected Module card follows the game's own card: it shows what the game
//       describes and hides when the game hides its card;
//    9. the Rename Ship card is drawn only over the game's own rename screen and when
//       its name field can be read; it shows the game's name, caret, marked letters and
//       letter limit, and its three prompts with the keys of the device in use; a press
//       goes to the game's own rename event or places the game's caret; no key is taken,
//       so typing stays the game's; it listens on the game's screen only while it is up
//       and repaints only when the name or the typing state changed; nothing behind it
//       takes a press; it ignores Hide all; a fault or a missing piece gives the screen
//       back to the game; no log line holds the name.
// Inputs: HSB_AS_DIR, the folder with the .as files (default: ../actionscript).
// Run: node shipbuilder/tests/hangar_ui_test.js
// Dependencies: lib/as_harness.js, lib/as_screen.js. Text is measured by a fixed rule
//    there, so these are layout rules, not pixel positions in the game. The toy game's
//    clip and field names are the ones the page expects. They were checked against the
//    scripts of the current movie; what the game sends is checked in game
//    (docs/mockups/ship_services_plan.md).
// Author: Moragar. Last modified: 2026-12-12.
"use strict";

const path = require("path");
const harness = require("./lib/as_harness.js");
const screen = require("./lib/as_screen.js");

const asDir = process.env.HSB_AS_DIR || path.join(__dirname, "..", "actionscript");

let failed = 0;
let passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; console.log("ok   " + msg); return; }
	failed++;
	console.log("FAIL " + msg);
}
function same(a, b) {
	return JSON.stringify(a) === JSON.stringify(b);
}
function scenario(name, fn) {
	console.log("# " + name);
	try {
		fn();
	} catch (err) {
		failed++;
		console.log("FAIL " + name + ": threw " + (err && err.message ? err.message : err));
	}
}

const METERS = ["ComponentMeter1_mc", "ComponentMeter2_mc", "ComponentMeter3_mc", "ComponentMeter4_mc", "ComponentMeter5_mc", "ComponentMeter6_mc"];
const SELECTABLES = METERS.concat(["ShipPower_mc", "ShipOverview_mc"]);

// Purpose: the real classes on a stand-in screen. Inputs: true for the large-text movie.
// Outputs: the loaded classes, one kit and the environment.
function load(large) {
	const env = screen.screenEnv({
		HsbPillModel: {
			MAX_COLUMNS: 4,
			columnId: (s) => String(s).replace(/[^A-Za-z0-9]/g, "").toLowerCase(),
			tabKey: (s) => String(s).replace(/[^A-Za-z0-9]/g, ""),
			spokenName: (s) => String(s),
			words: (s) => String(s),
		},
		MouseEvent: function (type) { this.type = type; },
	});
	env.MouseEvent.ROLL_OVER = "rollOver";
	env.MouseEvent.CLICK = "click";
	env.GlobalFunc.DoSubstitutions = (text, values) => String(text).replace("#", String(values[0]));
	const Kit = harness.loadClass(path.join(asDir, "HsbKit.as"), env);
	const Box = harness.loadClass(path.join(asDir, "HsbBox.as"), env);
	const Hub = harness.loadClass(path.join(asDir, "HorizonShipBuilder.as"), env);
	const Hangar = harness.loadClass(path.join(asDir, "HsbHangar.as"), env);
	const kit = Kit.create();
	if (large) kit.lrg = true;
	return { env, Kit, Box, Hub, Hangar, kit };
}

// Purpose: the game's side of the hangar page, as plain objects. Outputs: the document
//    with HangarInfoPanel_mc and the other pages' clips, each with its parent, so the
//    hub's "is it shown" walk works as on the real movie. A meter keeps the events it got
//    and answers a roll over the way the game does: it becomes the selected one.
function toyGame() {
	const host = { visible: true, parent: null, name: "root" };
	const clip = (parent, name, visible) => {
		const c = { visible: visible !== false, parent, name, alpha: 1, currentFrameLabel: null, events: [] };
		parent[name] = c;
		return c;
	};
	const panel = clip(host, "HangarInfoPanel_mc");
	clip(panel, "ShipSelector_mc");
	const power = clip(panel, "PowerPanel_mc");
	clip(panel, "Content_mc");
	clip(panel, "ContentBackground_mc");
	panel.numChildren = 4;
	panel.getChildAt = (i) => [panel.ShipSelector_mc, panel.PowerPanel_mc, panel.Content_mc, panel.ContentBackground_mc][i];
	for (const name of SELECTABLES) {
		const c = clip(power, name);
		c.dispatchEvent = (ev) => {
			c.events.push(ev.type);
			if (ev.type === "rollOver") {
				for (const other of SELECTABLES) power[other].currentFrameLabel = null;
				c.currentFrameLabel = "Highlight";
			}
			return true;
		};
	}
	power.numChildren = SELECTABLES.length;
	power.getChildAt = (i) => power[SELECTABLES[i]];
	power.ShipOverview_mc.currentFrameLabel = "Highlight";
	for (const name of ["CostSummary_mc", "ButtonBar_mc"]) clip(host, name);
	// The document lists its clips too; a test adds one this page does not know.
	const docClips = [panel, host.CostSummary_mc, { name: "NewTabs_mc" }];
	host.numChildren = docClips.length;
	host.getChildAt = (i) => docClips[i];
	for (const name of ["PowerAllocation_mc", "ModulePalette_mc", "ModuleInfoCard_mc", "ShipStatsFooter_mc", "ColorPicker_mc", "FlightCheck_mc", "SystemUpgrade_mc", "ShipRename_mc", "ExitConfirmation_mc", "Spinner_mc"]) clip(host, name, false);
	// The game's Repair hold button: off by its own flag and faded out until the game offers a repair.
	clip(host, "RepairMeter_mc", false).alpha = 0;
	return host;
}

// The feeds of a ship with two weapon groups, an engine, a shield and a grav drive.
function toyFeeds() {
	return {
		name: { sShipName: "Test Ship", sShipCallsign: "", bIsHomeShip: true },
		count: { uCurrentShipCount: 4, uCurrentShipIndex: 1 },
		stats: {
			iFuel: 50, iMaxFuel: 50, iHullHealth: 300, iHullRepairAmount: 0, iMaxHullHealth: 366, iCargo: 120, iMaxCargo: 450,
			bIsHomeShip: true, iShieldedCargo: 0, iReactorPower: 16, iReactorPowerDiff: 0, iPowerClass: 3, iCrew: 2, iCrewDiff: 0,
			iJumpRange: 16, iJumpRangeDiff: 0, iShield: 340, iShieldDiff: 0, aWeaponGroupNames: ["Las", "Bal", ""],
			aWeaponGroupsDPS: [10, 5, 0], aWeaponGroupsDPSDiff: [0, 0, 0], iValue: 28500, iMass: 512, bRegistered: true, bShowNoShip: false,
		},
		power: {
			iReactor: 16, iWeapon1: 3, iWeapon1Diff: 0, iWeapon2: 2, iWeapon2Diff: 0, iWeapon3: 0, iWeapon3Diff: 0,
			iEngine: 4, iEngineDiff: 0, iShield: 3, iShieldDiff: 0, iGravDrive: 2, iGravDriveDiff: 0,
		},
		hangar: { bMenuVisible: true, bShowBuilder: false, bShowSpinner: false, bVehicleMode: false },
		cost: { uVendorCredits: 72000, uPlayerCredits: 148250, uTotalCredits: 0, bBuying: false },
		help: [
			{ sText: "Inspect", sEvent: "Inspect", sHoldText: "", bDisplayed: true },
			{ sText: "Ship Builder", sEvent: "ShipBuilder", sHoldText: "", bDisplayed: true },
			{ sText: "Upgrade Ship", sEvent: "UpgradeShip", sHoldText: "", bDisplayed: true },
			{ sText: "Hidden", sEvent: "Hidden", sHoldText: "", bDisplayed: false },
			{ sText: "Exit", sEvent: "Cancel", sHoldText: "", bDisplayed: true },
		],
	};
}

// The game's module feed for a selected system, as its module card reads it.
function toyModule() {
	return {
		bShowWidget: true, bInBuilderMode: false, sModuleName: "Test Engine", iModuleCost: 4200, iModuleMass: 28, sDescription: "A test engine.", sLogoID: "",
		aStats: [{ text: "Max Power", fValue: 4, fDiff: 0, bPercentage: false }, { text: "Engine Thrust", fValue: 12000, fDiff: 0, bPercentage: false }],
		aRequiredAttributes: [{ sName: "Test Skill", uRank: 2, bHasSkill: false }],
	};
}

const KEYS = { PreviousShip: "Q", NextShip: "T", Inspect: "V", ShipBuilder: "B", UpgradeShip: "U", Cancel: "Tab" };

// Purpose: the hangar page with a stand-in hub. Inputs: the loaded classes, the toy game
//    and its feeds. Outputs: the page, and what it asked the hub to do.
function page(t, host, feeds, keys) {
	const calls = [];
	const hub = {
		dShipName: feeds.name, dShipCount: feeds.count, dShipStats: feeds.stats, dHangarPower: feeds.power, dHangarInfo: feeds.info || null,
		dModule: feeds.module || null,
		dCost: feeds.cost, dHelp: feeds.help,
		keyName: (ev) => (keys || KEYS)[ev] || "",
		hostClip: () => host,
		sendHint: (ev) => calls.push("hint:" + ev),
		overNative: (clip) => { if (!clip) return false; clip.dispatchEvent({ type: "rollOver" }); calls.push("over:" + clip.name); return true; },
		clickNative: (clip) => { if (!clip) return false; clip.dispatchEvent({ type: "click" }); calls.push("click:" + clip.name); return true; },
		mark: (key) => calls.push("mark:" + key),
	};
	const h = screen.build(t.Box, t.Hangar, [t.kit], false);
	h.name = "HsbHangarSystems";
	h.hsb = hub;
	h.nameBox = screen.build(t.Box, null, [t.kit]);
	h.creditsBox = screen.build(t.Box, null, [t.kit]);
	h.infoBox = screen.build(t.Box, null, [t.kit]);
	h.promptBox = screen.build(t.Box, null, [t.kit]);
	h.stale = {};
	h.creditsOn = true;
	h.promptsOn = true;
	// The real attach puts the five cards on the hub's panel layer.
	const layer = new screen.Sprite();
	h.attach(layer);
	return { h, hub, calls, layer };
}

function shownPage(t, host, feeds, keys) {
	const p = page(t, host, feeds, keys);
	p.h.show(true);
	p.h.paintPage();
	return p;
}

function words(box) {
	return screen.textsOf(box).map((f) => f.text);
}
function hitsOf(box, id) {
	return box.hits.filter((r) => r.id === id);
}
// The filled rectangles of one color a box drew.
function fills(box, color) {
	return screen.shapesOf(box).filter((s) => s.op === "rect" && s.fill !== null && s.fill.color === color);
}

// ---- 1. the gate: draw only from complete data ---------------------------------------------

scenario("the gate passes with every clip and field, and names the first thing missing", () => {
	const t = load();
	const gate = t.Hangar.statics.gate;
	const host = toyGame();
	const f = toyFeeds();
	expect(gate(host.HangarInfoPanel_mc, f.name, f.count, f.stats, f.power, f.hangar) === "", "complete data: the page is drawn");
	expect(gate(null, f.name, f.count, f.stats, f.power, f.hangar) === "clip:ShipSelector_mc", "no hangar panel: the game's page");
	for (const name of ["ShipSelector_mc", "PowerPanel_mc", "Content_mc"]) {
		const h2 = toyGame();
		delete h2.HangarInfoPanel_mc[name];
		expect(gate(h2.HangarInfoPanel_mc, f.name, f.count, f.stats, f.power, f.hangar) === "clip:" + name, "a panel without " + name + " keeps the game's page");
	}
	for (const name of METERS.concat(["ShipPower_mc", "ShipOverview_mc"])) {
		const h2 = toyGame();
		delete h2.HangarInfoPanel_mc.PowerPanel_mc[name];
		expect(gate(h2.HangarInfoPanel_mc, f.name, f.count, f.stats, f.power, f.hangar) === "clip:" + name, "a power panel without " + name + " keeps the game's page");
	}
	const hidden = toyGame();
	hidden.HangarInfoPanel_mc.ShipSelector_mc.visible = false;
	expect(gate(hidden.HangarInfoPanel_mc, f.name, f.count, f.stats, f.power, f.hangar) === "hidden:ShipSelector_mc", "a ship header the game hid keeps the game's page");
	const card = toyGame();
	card.HangarInfoPanel_mc.Content_mc.visible = false;
	expect(gate(card.HangarInfoPanel_mc, f.name, f.count, f.stats, f.power, f.hangar) === "", "the game hides its overview while a system card is up: still drawn");
	expect(gate(host.HangarInfoPanel_mc, null, f.count, f.stats, f.power, f.hangar) === "name:-", "no ship name feed yet: the game's page");
	expect(gate(host.HangarInfoPanel_mc, f.name, null, f.stats, f.power, f.hangar) === "count:-", "no ship count feed yet: the game's page");
	expect(gate(host.HangarInfoPanel_mc, f.name, f.count, null, f.power, f.hangar) === "stats:-", "no ship stats feed yet: the game's page");
	expect(gate(host.HangarInfoPanel_mc, f.name, f.count, f.stats, null, f.hangar) === "power:-", "no power feed yet: the game's page");
	for (const field of t.Hangar.statics.STATS_FIELDS) {
		const f2 = toyFeeds();
		delete f2.stats[field];
		expect(gate(host.HangarInfoPanel_mc, f2.name, f2.count, f2.stats, f2.power, f.hangar) === "stats:" + field, "stats without " + field + " keep the game's page");
	}
	for (const field of t.Hangar.statics.POWER_FIELDS) {
		const f2 = toyFeeds();
		delete f2.power[field];
		expect(gate(host.HangarInfoPanel_mc, f2.name, f2.count, f2.stats, f2.power, f.hangar) === "power:" + field, "power without " + field + " keeps the game's page");
	}
	const f3 = toyFeeds();
	delete f3.name.sShipName;
	expect(gate(host.HangarInfoPanel_mc, f3.name, f3.count, f3.stats, f3.power, f.hangar) === "name:sShipName", "no ship name keeps the game's page");
	const f4 = toyFeeds();
	f4.stats.aWeaponGroupNames = "Las";
	expect(gate(host.HangarInfoPanel_mc, f4.name, f4.count, f4.stats, f4.power, f.hangar) === "stats:weapons", "weapon groups that are not a list keep the game's page");
	const f5 = toyFeeds();
	f5.stats.bShowNoShip = true;
	expect(gate(host.HangarInfoPanel_mc, f5.name, f5.count, f5.stats, f5.power, f.hangar) === "noship", "no ship: the game's own card");
	const f6 = toyFeeds();
	f6.count.uCurrentShipCount = 0;
	expect(gate(host.HangarInfoPanel_mc, f6.name, f6.count, f6.stats, f6.power, f.hangar) === "noship", "a ship count of 0: the game's own card");
	expect(gate(host.HangarInfoPanel_mc, f.name, f.count, f.stats, f.power, null) === "", "no page feed kept yet: the other checks decide");
});

scenario("the gate stands down on the vehicle page, before anything else is looked at", () => {
	const t = load();
	const gate = t.Hangar.statics.gate;
	const vehiclePage = t.Hangar.statics.vehiclePage;
	const host = toyGame();
	const f = toyFeeds();
	// Each of the game's three vehicle flags is enough on its own.
	const byPage = Object.assign({}, f.hangar, { bVehicleMode: true });
	const byName = Object.assign({}, f.name, { bDisplayingVehicles: true });
	const byCount = Object.assign({}, f.count, { bDisplayVehicles: true });
	expect(gate(host.HangarInfoPanel_mc, f.name, f.count, f.stats, f.power, byPage) === "vehicle", "the page feed says vehicles: the game's own page");
	expect(gate(host.HangarInfoPanel_mc, byName, f.count, f.stats, f.power, f.hangar) === "vehicle", "the name feed says vehicles: the game's own page");
	expect(gate(host.HangarInfoPanel_mc, f.name, byCount, f.stats, f.power, f.hangar) === "vehicle", "the count feed says vehicles: the game's own page");
	// The ship data of the last ship is still there and complete: it must not be drawn.
	expect(gate(host.HangarInfoPanel_mc, f.name, f.count, f.stats, f.power, f.hangar) === "", "the same data without a vehicle flag is drawn");
	// The reason is "vehicle" whatever else is missing or hidden, as the game hides its panels there.
	const hidden = toyGame();
	hidden.HangarInfoPanel_mc.PowerPanel_mc.visible = false;
	hidden.HangarInfoPanel_mc.Content_mc.visible = false;
	expect(gate(hidden.HangarInfoPanel_mc, f.name, f.count, f.stats, f.power, byPage) === "vehicle", "with the game's power panel hidden the reason is still vehicle");
	expect(gate(hidden.HangarInfoPanel_mc, f.name, f.count, f.stats, f.power, f.hangar) === "hidden:PowerPanel_mc", "a hidden power panel alone keeps the game's page too");
	expect(gate(null, null, null, null, null, byPage) === "vehicle", "with nothing else known the reason is still vehicle");
	expect(vehiclePage(null, null, null) === false && vehiclePage({}, {}, {}) === false && vehiclePage(f.hangar, f.name, f.count) === false, "no flag, or every flag false: ships");
	expect(vehiclePage({ bVehicleMode: 0 }, { bDisplayingVehicles: null }, { bDisplayVehicles: false }) === false, "a flag that is not true is not a vehicle page");
	const thrower = {};
	Object.defineProperty(thrower, "bVehicleMode", { get() { throw new Error("gone"); } });
	expect(vehiclePage(thrower, null, null) === false, "a flag that cannot be read counts as ships");
});

// ---- 2. what the game sent, as rows ---------------------------------------------------------

scenario("the system rows follow the game's meters", () => {
	const t = load();
	const f = toyFeeds();
	const rows = t.Hangar.statics.systemRows(f.stats, f.power);
	expect(same(rows.map((r) => r.clip), ["ComponentMeter1_mc", "ComponentMeter2_mc", "ComponentMeter4_mc", "ComponentMeter5_mc", "ComponentMeter6_mc"]), "a system with no power is left out, the rest keep the game's order");
	expect(same(rows.map((r) => r.label || r.word), ["Las", "Bal", "ENG", "SHD", "GRV"]), "weapon groups carry their own names, the others the game's labels");
	expect(same(rows.map((r) => r.value), [3, 2, 4, 3, 2]), "each row's number is the game's value");
	expect(rows.every((r) => r.lit === r.value && r.add === 0 && r.remove === 0), "no previewed change: only lit bars");
	f.power.iEngine = 6;
	f.power.iEngineDiff = 2;
	f.power.iShield = 3;
	f.power.iShieldDiff = -2;
	const changed = t.Hangar.statics.systemRows(f.stats, f.power);
	expect(changed[2].lit === 4 && changed[2].add === 2 && changed[2].remove === 0, "an upgrade the game previews shows as added bars");
	expect(changed[3].lit === 3 && changed[3].add === 0 && changed[3].remove === 2, "a downgrade shows as removed bars");
	f.power.iEngine = 40;
	f.power.iEngineDiff = 0;
	expect(t.Hangar.statics.systemRows(f.stats, f.power)[2].lit === 12, "a value past the meter stops at its 12 bars");
	expect(same(t.Hangar.statics.systemRows(null, null), []), "no data: no rows");
});

scenario("the overview rows follow the game's card", () => {
	const t = load();
	const f = toyFeeds();
	const rows = t.Hangar.statics.overviewRows(f.stats);
	expect(same(rows.map((r) => r.word), ["FUEL", "HULL", "CARGO", "REACTOR", "CREW", "JUMP", "SHIELD", "WEAPONS", "REGISTERED", "VALUE", "MASS"]), "the rows are the mockup's, in its order");
	const by = {};
	for (const r of rows) by[r.word] = r;
	expect(by.FUEL.value === "50", "a full tank is one number");
	expect(by.HULL.value === "300 / 366", "a damaged hull shows current and full");
	expect(by.CARGO.value === "120 / 450", "the home ship shows its load");
	expect(by.REACTOR.value === "16" && by.REACTOR.chip.word === "CLASS" && by.REACTOR.chip.tail === " A" && by.REACTOR.id === "reactor", "the reactor row has its power, its class and selects the reactor");
	expect(by.JUMP.value === "16" && by.JUMP.unit === "LY", "jump range is in light years");
	expect(same(by.WEAPONS.pairs, [{ name: "Las", value: "10" }, { name: "Bal", value: "5" }]), "a weapon group with no name is left out");
	expect(by.REGISTERED.chip.word === "YES" && by.REGISTERED.chip.tone === "ok", "a registered ship says YES");
	expect(by.VALUE.value === "28500" && by.VALUE.unit === "CR", "value is in credits");
	f.stats.bIsHomeShip = false;
	f.stats.bRegistered = false;
	f.stats.iShieldedCargo = 40;
	f.stats.iHullRepairAmount = 100;
	f.stats.iCrewDiff = 2;
	f.stats.iPowerClass = 9;
	const other = {};
	for (const r of t.Hangar.statics.overviewRows(f.stats)) other[r.word] = r;
	expect(other.CARGO.value === "450", "another ship shows only its capacity, as the game does");
	expect(other.SHIELDED !== undefined && other.SHIELDED.value === "40", "shielded cargo is a row only when the ship has some");
	expect(other.HULL.value === "366", "a repair in progress counts, and stops at the full hull");
	expect(other.REGISTERED.chip.word === "NO" && other.REGISTERED.chip.tone === "warn", "an unregistered ship says NO");
	expect(other.CREW.diff === 2, "a change the game previews is kept");
	expect(other.REACTOR.chip === null, "an unknown reactor class draws no class chip");
	expect(t.Hangar.statics.powerClass(0) === "M" && t.Hangar.statics.powerClass(1) === "C" && t.Hangar.statics.powerClass(2) === "B" && t.Hangar.statics.powerClass(3) === "A" && t.Hangar.statics.powerClass(null) === "" && t.Hangar.statics.powerClass(-1) === "", "the class letters are the game's");
});

scenario("the selected system is read from the game's own meters", () => {
	const t = load();
	const host = toyGame();
	const power = host.HangarInfoPanel_mc.PowerPanel_mc;
	expect(t.Hangar.statics.selectedClip(power) === "", "the overview selected: no row is marked");
	power.ShipOverview_mc.currentFrameLabel = null;
	power.ComponentMeter4_mc.currentFrameLabel = "Highlight";
	expect(t.Hangar.statics.selectedClip(power) === "ComponentMeter4_mc", "a meter on its Highlight frame is the selected one");
	power.ComponentMeter4_mc.currentFrameLabel = null;
	power.ComponentMeter4_mc.currentLabel = "Highlight";
	expect(t.Hangar.statics.selectedClip(power) === "ComponentMeter4_mc", "the label of an earlier frame counts too");
	power.ComponentMeter4_mc.currentLabel = "Normal";
	power.ShipPower_mc.currentFrameLabel = "Highlight";
	expect(t.Hangar.statics.selectedClip(power) === "ShipPower_mc", "the reactor can be the selected one");
	expect(t.Hangar.statics.selectedClip(null) === "", "no power panel: nothing is marked");
});

// ---- 3. the cards ---------------------------------------------------------------------------

scenario("the ship header shows the name, the ship's place, the home mark and the ship keys", () => {
	const t = load();
	const p = shownPage(t, toyGame(), toyFeeds());
	const texts = words(p.h.nameBox);
	expect(texts.includes("TEST SHIP"), "the ship name is in capitals");
	expect(texts.includes("SHIP 2 / 4"), "the ship's place counts from 1");
	expect(texts.includes("HOME SHIP"), "the home ship is marked");
	expect(texts.includes("Q") && texts.includes("T"), "the bound ship keys are shown");
	expect(same(hitsOf(p.h.nameBox, "hint").map((r) => r.data), ["PreviousShip", "NextShip"]), "each ship key is a control for the game's own event");
	const dots = fills(p.h.nameBox, t.kit.accent).concat(fills(p.h.nameBox, 0x3A444B)).filter((s) => s.h === 6);
	expect(dots.length === 4 && dots.filter((s) => s.w === 18).length === 1, "one dot per ship, the current one wide");
	const nameField = screen.textsOf(p.h.nameBox).find((f) => f.text === "TEST SHIP");
	const caps = hitsOf(p.h.nameBox, "hint");
	expect(nameField.x >= caps[0].x + caps[0].w && nameField.x + nameField.width <= caps[1].x, "the name sits between the two keys");
	expect(p.h.nameBox.boxW === 560 && p.h.nameBox.boxH > 0, "the card is the mockup's 560 wide");

	const f = toyFeeds();
	f.count.uCurrentShipCount = 1;
	f.count.uCurrentShipIndex = 0;
	f.name.bIsHomeShip = false;
	const one = shownPage(t, toyGame(), f);
	expect(hitsOf(one.h.nameBox, "hint").length === 0 && !words(one.h.nameBox).includes("Q"), "one ship: no ship keys");
	expect(!words(one.h.nameBox).includes("HOME SHIP"), "another ship has no home mark");
	expect(fills(one.h.nameBox, 0x3A444B).filter((s) => s.h === 6).length === 0, "one ship: no dots");

	// The home mark asks for the game's own string key, so a game that knows the key
	// shows its own words (here a stand-in translation), and the mark stays in the card.
	expect(t.Hangar.statics.HOME_KEY === "$ShipInfo_HomeShip", "the home mark uses the string key of the game's own home ship label");
	const realPut = t.kit.put;
	t.kit.put = function (field, text, size) {
		return realPut.call(this, field, text === "$ShipInfo_HomeShip" ? "Vaisseau principal" : text, size);
	};
	const translated = shownPage(t, toyGame(), toyFeeds());
	delete t.kit.put;
	const mark = screen.textsOf(translated.h.nameBox).find((fld) => fld.text === "VAISSEAU PRINCIPAL");
	expect(mark !== undefined && !words(translated.h.nameBox).includes("HOME SHIP"), "a game that knows the key shows its own words, in capitals");
	expect(mark !== undefined && mark.x + mark.width <= translated.h.nameBox.boxW, "and they stay inside the card");

	const unbound = shownPage(t, toyGame(), toyFeeds(), {});
	expect(hitsOf(unbound.h.nameBox, "hint").length === 2, "no key bound: the two controls stay for the mouse");

	const long = toyFeeds();
	long.name.sShipName = "A very long ship name that would never fit in the card at this size";
	const fit = shownPage(t, toyGame(), long);
	const longField = screen.textsOf(fit.h.nameBox).find((fld) => fld.text.endsWith("\u2026"));
	const longCaps = hitsOf(fit.h.nameBox, "hint");
	expect(longField !== undefined && longField.x + longField.width <= longCaps[1].x, "a long name ends in an ellipsis before the next-ship key");
});

scenario("the Ship Systems card shows a row per system and marks the game's selection", () => {
	const t = load();
	const host = toyGame();
	const p = shownPage(t, host, toyFeeds());
	const texts = words(p.h);
	expect(texts[0] === "SHIP SYSTEMS", "the card has its title");
	for (const label of ["LAS", "BAL", "ENG", "SHD", "GRV"]) expect(texts.includes(label), "a row for " + label);
	expect(texts.includes("3 / 12") && texts.includes("4 / 12") && texts.filter((x) => x === "2 / 12").length === 2, "each row shows the game's number of 12");
	expect(texts.includes("SELECT SYSTEM"), "the select hint is shown");
	expect(same(hitsOf(p.h, "sys").map((r) => r.data), ["ComponentMeter1_mc", "ComponentMeter2_mc", "ComponentMeter4_mc", "ComponentMeter5_mc", "ComponentMeter6_mc"]), "each row is a control for the game's own meter");
	const lit = fills(p.h, t.kit.accent).filter((s) => s.h === 12);
	const empty = fills(p.h, 0x1D2328);
	expect(lit.length === 3 + 2 + 4 + 3 + 2 && lit.length + empty.length === 5 * 12, "each row has 12 bars, the game's number of them lit");
	expect(fills(p.h, 0x142D33).length === 0, "the overview selected: no row is marked");
	expect(p.h.boxW === 380, "the card is the mockup's 380 wide");

	host.HangarInfoPanel_mc.PowerPanel_mc.ShipOverview_mc.currentFrameLabel = null;
	host.HangarInfoPanel_mc.PowerPanel_mc.ComponentMeter4_mc.currentFrameLabel = "Highlight";
	expect(p.h.selectionMoved() === true, "a selection the game changed is noticed");
	p.h.paintPage();
	const marked = fills(p.h, 0x142D33);
	const row = hitsOf(p.h, "sys").find((r) => r.data === "ComponentMeter4_mc");
	expect(marked.length === 1 && marked[0].y === row.y && marked[0].h === row.h, "the game's selected system is the marked row");
	expect(p.h.selectionMoved() === false, "the same selection asks for no repaint");

	const f = toyFeeds();
	f.power.iEngine = 6;
	f.power.iEngineDiff = 2;
	const up = shownPage(t, toyGame(), f);
	expect(fills(up.h, t.Kit.statics.GREEN).filter((s) => s.h === 12).length === 2 && fills(up.h, t.kit.accent).filter((s) => s.h === 12).length === 3 + 2 + 4 + 3 + 2, "the two bars an upgrade adds are green, after the lit ones");
});

scenario("the Ship Overview card shows the game's numbers", () => {
	const t = load();
	const p = shownPage(t, toyGame(), toyFeeds());
	const texts = words(p.h.infoBox);
	expect(texts[0] === "SHIP OVERVIEW", "the card has its title");
	for (const label of ["FUEL", "HULL", "CARGO", "REACTOR", "CREW", "JUMP", "SHIELD", "WEAPONS", "REGISTERED", "VALUE", "MASS"]) expect(texts.includes(label), "a row for " + label);
	for (const value of ["50", "300 / 366", "120 / 450", "CLASS A", "LY", "340", "LAS", "10", "BAL", "5", "YES", "28500", "CR", "512"]) expect(texts.includes(value), "the card shows " + value);
	expect(hitsOf(p.h.infoBox, "reactor").length === 1, "the reactor row is a control");
	const fields = screen.textsOf(p.h.infoBox);
	expect(fields.every((fld) => fld.x >= 0 && fld.x + fld.width <= p.h.infoBox.boxW + 0.01 && fld.y >= 0 && fld.y + fld.height <= p.h.infoBox.boxH + 0.01), "every text sits inside the card");

	const f = toyFeeds();
	f.stats.iCrewDiff = 2;
	f.stats.iShieldDiff = -40;
	const changed = shownPage(t, toyGame(), f);
	expect(words(changed.h.infoBox).includes("+2") && words(changed.h.infoBox).includes("-40"), "a change the game previews is shown beside its label");
	const crew = screen.textsOf(changed.h.infoBox).find((fld) => fld.text === "CREW");
	const chip = screen.textsOf(changed.h.infoBox).find((fld) => fld.text === "+2");
	const two = screen.textsOf(changed.h.infoBox).filter((fld) => fld.text === "2" && Math.abs(fld.y - crew.y) < 12)[0];
	expect(chip.x >= crew.x + crew.width && two !== undefined && chip.x + chip.width <= two.x, "the change sits between the label and the value");
});

scenario("a selected system shows the system card in place of the overview", () => {
	const t = load();
	const f = toyFeeds();
	// The game's answer to a selection: its hangar feed says the overview is hidden, and
	// its module feed carries the system, which the hub found drawable (cardOn).
	f.info = { bShowWidget: true };
	f.module = toyModule();
	const p = page(t, toyGame(), f);
	p.h.cardOn = true;
	p.h.show(true);
	p.h.paintPage();
	const texts = words(p.h.infoBox);
	expect(texts[0] === "TEST ENGINE", "the card is titled with the system's name");
	expect(!texts.includes("SHIP OVERVIEW") && !texts.includes("FUEL"), "the overview rows are gone");
	expect(texts.includes("MAX POWER") && texts.includes("ENGINE THRUST") && texts.includes("MASS") && texts.includes("28") && texts.includes("VALUE") && texts.includes("4200"), "the system's stats, mass and value are shown");
	expect(texts.includes("A test engine.") && texts.includes("Test Skill"), "the description and the required skill are shown");
	expect(hitsOf(p.h.infoBox, "reactor").length === 0, "the system card has no reactor control");
	expect(p.h.infoBox.boxW === 380 && p.h.infoBox.boxH > 0, "the card keeps the overview's width");
	p.hub.dHangarInfo = { bShowWidget: false };
	p.h.cardOn = false;
	p.h.touch("info");
	p.h.paintPage();
	expect(words(p.h.infoBox)[0] === "SHIP OVERVIEW", "back on the overview, its card returns");
	// The game hid its overview and there is no system card to draw: no card, as in the game.
	p.hub.dHangarInfo = { bShowWidget: true };
	p.h.touch("info");
	p.h.paintPage();
	expect(words(p.h.infoBox).length === 0 && p.h.infoBox.hits.length === 0 && p.h.infoBox.boxW === 0 && p.h.infoBox.boxH === 0, "the game shows neither card: the info card is empty and takes no pointer");
	// The system is read from the module feed only: module fields on the hangar feed are not drawn.
	p.hub.dHangarInfo = { bShowWidget: true, sModuleName: "Other Source", aStats: [], iModuleCost: 1, iModuleMass: 1 };
	p.h.touch("info");
	p.h.paintPage();
	expect(words(p.h.infoBox).length === 0, "a system named only by the hangar feed is not drawn");
	p.hub.dHangarInfo = null;
	p.h.touch("info");
	p.h.paintPage();
	expect(words(p.h.infoBox)[0] === "SHIP OVERVIEW", "no hangar feed yet: the overview");
	const mode = t.Hangar.statics.infoMode;
	expect(mode(true, { bShowWidget: true }) === "system" && mode(true, null) === "system" && mode(true, { bShowWidget: false }) === "system", "the system card is up whenever the hub says it replaces the game's module card");
	expect(mode(false, { bShowWidget: true }) === "none", "the game hid its overview and no system card can be drawn: nothing");
	expect(mode(false, { bShowWidget: false }) === "overview" && mode(false, null) === "overview" && mode(false, {}) === "overview", "otherwise the overview");
});

scenario("the credits card shows the game's credits and is empty when they are not there", () => {
	const t = load();
	const p = shownPage(t, toyGame(), toyFeeds());
	const texts = words(p.h.creditsBox);
	expect(same(texts.filter((x) => x !== "CR").sort(), ["148250", "72000", "VENDOR CREDITS", "YOUR CREDITS"]) && texts.filter((x) => x === "CR").length === 2, "vendor credits and the player's credits, each in CR");
	const mine = screen.textsOf(p.h.creditsBox).find((fld) => fld.text === "148250");
	expect(mine.format.color === t.kit.accent, "the player's credits are in the accent color");
	const f = toyFeeds();
	delete f.cost.uVendorCredits;
	const solo = shownPage(t, toyGame(), f);
	expect(!words(solo.h.creditsBox).includes("VENDOR CREDITS") && words(solo.h.creditsBox).includes("YOUR CREDITS"), "no vendor credits from the game: only the player's row");
	expect(solo.h.creditsBox.boxH < p.h.creditsBox.boxH, "the card is shorter with one row");
	const off = page(t, toyGame(), toyFeeds());
	off.h.creditsOn = false;
	off.h.show(true);
	off.h.paintPage();
	expect(off.h.creditsBox.boxW === 0 && off.h.creditsBox.visible === false && words(off.h.creditsBox).length === 0, "credits the game does not show: no card, the game's own stays");
});

scenario("the prompt bar shows the game's prompts with their keys", () => {
	const t = load();
	const p = shownPage(t, toyGame(), toyFeeds());
	const texts = words(p.h.promptBox);
	expect(same(texts, ["V", "INSPECT", "B", "SHIP BUILDER", "U", "UPGRADE SHIP", "Tab", "EXIT"]), "the displayed prompts in the game's order, each with its key");
	expect(same(hitsOf(p.h.promptBox, "hint").map((r) => r.data), ["Inspect", "ShipBuilder", "UpgradeShip", "Cancel"]), "each prompt is a control for the game's own event");
	const hits = hitsOf(p.h.promptBox, "hint");
	expect(hits.every((r, i) => i === 0 || r.x >= hits[i - 1].x + hits[i - 1].w - 0.01), "the prompts' controls do not overlap");
	expect(hits[hits.length - 1].x + hits[hits.length - 1].w <= p.h.promptBox.boxW, "the last prompt ends inside the bar");
	const f = toyFeeds();
	f.help[0].sHoldText = "Repair";
	expect(words(shownPage(t, toyGame(), f).h.promptBox).includes("INSPECT / REPAIR"), "a hold action is named with its prompt");
	const none = toyFeeds();
	none.help = none.help.map((x) => Object.assign({}, x, { bDisplayed: false }));
	expect(shownPage(t, toyGame(), none).h.promptBox.boxW === 0, "no displayed prompt: no bar");
});

// ---- 4. the pointer -------------------------------------------------------------------------

scenario("a system row rolls onto and clicks the game's own meter", () => {
	const t = load();
	const host = toyGame();
	const power = host.HangarInfoPanel_mc.PowerPanel_mc;
	const p = shownPage(t, host, toyFeeds());
	p.h.x = 40;
	p.h.y = 190;
	const row = hitsOf(p.h, "sys").find((r) => r.data === "ComponentMeter4_mc");
	const at = { x: p.h.x + row.x + 5, y: p.h.y + row.y + 5 };
	p.h.onHover(at.x, at.y);
	expect(same(p.calls, ["over:ComponentMeter4_mc", "mark:Hangar"]), "entering a row rolls onto the game's meter and asks for a repaint");
	expect(same(power.ComponentMeter4_mc.events, ["rollOver"]), "the game's meter got the roll over");
	p.h.onHover(at.x + 20, at.y + 2);
	expect(p.calls.length === 2, "moving inside the same row sends nothing more");
	p.h.paintPage();
	expect(fills(p.h, 0x142D33).length === 1, "the row is marked once the game selected it");
	p.h.onHover(-1, -1);
	p.h.onHover(at.x, at.y);
	expect(p.calls.filter((c) => c === "over:ComponentMeter4_mc").length === 2, "leaving and coming back rolls on again");
	p.calls.length = 0;
	p.h.onAct("sys", "ComponentMeter5_mc");
	expect(same(p.calls, ["over:ComponentMeter5_mc", "mark:Hangar", "click:ComponentMeter5_mc"]), "a press selects the system, then clicks the game's meter");
	expect(same(power.ComponentMeter5_mc.events, ["rollOver", "click"]), "the game's meter got both");
	p.calls.length = 0;
	p.h.onAct("overview", null);
	expect(same(p.calls, ["over:ShipOverview_mc", "mark:Hangar"]), "the select hint goes back to the overview");
	p.calls.length = 0;
	p.h.onAct("reactor", null);
	expect(same(p.calls, ["over:ShipPower_mc", "mark:Hangar"]), "the reactor row selects the reactor");
	delete power.ComponentMeter6_mc;
	p.calls.length = 0;
	p.h.onAct("sys", "ComponentMeter6_mc");
	expect(p.calls.length === 0, "a meter the game no longer has: nothing is sent");
});

scenario("a prompt and a ship key send the game's own event", () => {
	const t = load();
	const p = shownPage(t, toyGame(), toyFeeds());
	p.h.onAct("hint", "ShipBuilder");
	p.h.onAct("hint", "NextShip");
	expect(same(p.calls, ["hint:ShipBuilder", "hint:NextShip"]), "the event goes to the game as its own button would send it");
	expect(p.h.owns(p.h.nameBox) && p.h.owns(p.h.promptBox) && p.h.owns(p.h.infoBox) && p.h.owns(p.h.creditsBox) && !p.h.owns(p.h), "the page owns its four plain cards");
	const own = (name) => Object.prototype.hasOwnProperty.call(t.Hangar.proto, name);
	expect(own("onHover") && own("onAct") && !own("onKey") && !own("onChar") && !own("onWheel") && !own("onPress"), "the page takes no key, character or wheel: they stay with the game");
	expect(same(p.layer.children.map((c) => c.name), ["HsbBox", "HsbBox", "HsbHangarSystems", "HsbBox", "HsbBox"]) && p.layer.children[2] === p.h, "the five cards are on the panel layer");
});

// ---- 5. change-driven painting ---------------------------------------------------------------

scenario("only the cards a feed changed are repainted, and a hidden page keeps nothing", () => {
	const t = load();
	const p = shownPage(t, toyGame(), toyFeeds());
	const before = { name: p.h.nameBox.gfx, credits: p.h.creditsBox.gfx, systems: p.h.gfx, info: p.h.infoBox.gfx, prompts: p.h.promptBox.gfx };
	p.h.paintPage();
	expect(p.h.nameBox.gfx === before.name && p.h.gfx === before.systems && p.h.infoBox.gfx === before.info && p.h.creditsBox.gfx === before.credits && p.h.promptBox.gfx === before.prompts, "nothing changed: nothing is repainted");
	p.h.touch("name");
	p.h.paintPage();
	expect(p.h.nameBox.gfx !== before.name, "a name feed repaints the ship header");
	expect(p.h.gfx === before.systems && p.h.infoBox.gfx === before.info && p.h.creditsBox.gfx === before.credits && p.h.promptBox.gfx === before.prompts, "and no other card");
	p.h.show(false);
	for (const box of [p.h, p.h.nameBox, p.h.creditsBox, p.h.infoBox, p.h.promptBox]) {
		expect(box.visible === false && box.boxW === 0 && box.boxH === 0 && words(box).length === 0 && box.hits.length === 0, box.name + " is hidden and empty when the page is not shown");
	}
	expect(p.h.selectionMoved() === false, "a hidden page does not look at the game's meters");
	p.h.show(true);
	p.h.paintPage();
	expect(words(p.h.nameBox).includes("TEST SHIP") && words(p.h)[0] === "SHIP SYSTEMS", "showing the page again draws every card");
});

scenario("the cards sit where the mockup puts them", () => {
	const t = load();
	const p = shownPage(t, toyGame(), toyFeeds());
	const view = { x: 0, y: 0, width: 1920, height: 1080 };
	p.h.layout(view, 0, 1, 0);
	expect(p.h.nameBox.x === 40 && p.h.nameBox.y === 36, "the ship header is top left, 40 by 36 in");
	expect(p.h.creditsBox.x + p.h.creditsBox.boxW === 1880 && p.h.creditsBox.y === 36, "the credits are top right");
	expect(p.h.x === 40 && p.h.y === 36 + 154, "Ship Systems is under the header, at the mockup's 190");
	expect(p.h.infoBox.x + p.h.infoBox.boxW === 1880 && p.h.infoBox.y === p.h.y, "Ship Overview is on the right, level with Ship Systems");
	expect(p.h.promptBox.x === 40 && p.h.promptBox.y + p.h.promptBox.boxH === 1080 - 36, "the prompt bar is bottom left");
	expect(p.h.y + p.h.boxH <= p.h.promptBox.y && p.h.infoBox.y + p.h.infoBox.boxH <= 1080, "the cards fit a 1080 screen and clear the prompt bar");
	expect(p.h.nameBox.y + p.h.nameBox.boxH <= p.h.y, "the header does not overlap Ship Systems");
	p.h.layout({ x: 240, y: 0, width: 1440, height: 1080 }, 0, 1, 0);
	expect(p.h.nameBox.x === 280 && p.h.infoBox.x + p.h.infoBox.boxW === 1640, "a narrower view keeps the same edges");
	p.h.layout(view, 20, 1, 0);
	expect(p.h.nameBox.x === 60 && p.h.nameBox.y === 56 && p.h.infoBox.x + p.h.infoBox.boxW === 1860, "the screen margin setting moves the cards in");
	p.h.layout(view, 0, 1.25, 0);
	expect(p.h.scaleX === 1.25 && p.h.infoBox.scaleX === 1.25 && Math.abs(p.h.infoBox.x + p.h.infoBox.boxW * 1.25 - 1880) < 0.01, "the UI scale keeps the right edge");
	expect(p.h.nameBox.y + p.h.nameBox.boxH * 1.25 <= p.h.y, "a scaled header still clears Ship Systems");
});

scenario("the large-text movie grows the cards without overlap", () => {
	const t = load(true);
	const p = shownPage(t, toyGame(), toyFeeds());
	p.h.layout({ x: 0, y: 0, width: 1920, height: 1080 }, 0, 1, 0);
	const sizes = screen.textsOf(p.h).concat(screen.textsOf(p.h.infoBox), screen.textsOf(p.h.nameBox), screen.textsOf(p.h.promptBox), screen.textsOf(p.h.creditsBox)).map((f) => Number(f.format.size));
	expect(Math.min(...sizes) >= 15, "no text is under the large movie's 15 px floor");
	expect(p.h.boxW > 380 && p.h.nameBox.boxW > 560, "the cards are wider");
	expect(p.h.nameBox.y + p.h.nameBox.boxH <= p.h.y && p.h.y + p.h.boxH <= p.h.promptBox.y, "the left column still stacks without overlap");
	expect(p.h.nameBox.x + p.h.nameBox.boxW <= p.h.creditsBox.x, "the header and the credits do not meet");
	for (const box of [p.h, p.h.infoBox, p.h.nameBox, p.h.creditsBox]) {
		expect(screen.textsOf(box).every((f) => f.x >= 0 && f.x + f.width <= box.boxW + 0.01), "every text of " + box.name + " stays inside its card");
	}
});

scenario("no text is under the 13 px floor in the normal movie", () => {
	const t = load();
	const p = shownPage(t, toyGame(), toyFeeds());
	const sizes = screen.textsOf(p.h).concat(screen.textsOf(p.h.infoBox), screen.textsOf(p.h.nameBox), screen.textsOf(p.h.promptBox), screen.textsOf(p.h.creditsBox)).map((f) => Number(f.format.size));
	expect(Math.min(...sizes) >= 13, "the smallest text is 13 px");
	const all = words(p.h).concat(words(p.h.infoBox), words(p.h.nameBox), words(p.h.promptBox), words(p.h.creditsBox));
	expect(all.length > 40 && all.every((x) => x.length > 0 && !/undefined|null|NaN|\$/.test(x)), "no card shows an empty text, a missing value or a raw string key");
});

// ---- 6. log lines carry names only -----------------------------------------------------------

scenario("the Probe=1 lines carry field and clip names, never a value", () => {
	const t = load();
	const f = toyFeeds();
	const shape = t.Hangar.statics.shapeOf(f.name);
	expect(shape === "bIsHomeShip,sShipCallsign,sShipName", "a feed's shape is its sorted field names");
	expect(shape.indexOf("Test Ship") < 0, "the ship name is not in it");
	expect(t.Hangar.statics.shapeOf(null) === "(null)", "no data is said so");
	const many = {};
	for (let i = 0; i < 80; i++) many["f" + i] = i;
	expect(t.Hangar.statics.shapeOf(many).split(",").length === 48, "a very wide feed is cut at 48 names");
	const host = toyGame();
	expect(t.Hangar.statics.childNames(host.HangarInfoPanel_mc) === "ShipSelector_mc,PowerPanel_mc,Content_mc,ContentBackground_mc", "a clip's children are listed by name");
	expect(t.Hangar.statics.childNames(null) === "" && t.Hangar.statics.childNames({}) === "", "no clip: no names");
});

// ---- 7. the hub's side: fallback, covers, feeds ----------------------------------------------

// Purpose: the hub with the real hangar wiring (adapt, hangarReady, coverAll, paintHangar,
//    hangarFeed, listenHangar, overNative, act) and stand-ins for the rest of the builder.
// Outputs: the hub, the page, the toy game, the log, the covers set and the feed handlers.
function hubWith(t, feeds, settingOn) {
	const host = toyGame();
	const notes = [];
	const covers = {};
	const subs = {};
	t.env.BSUIDataManager = { Subscribe: (name, fn) => { subs[name] = fn; } };
	const hub = t.Hub.create();
	const p = page(t, host, feeds || toyFeeds());
	const h = p.h;
	h.hsb = hub;
	h.creditsOn = false;
	h.promptsOn = false;
	h.show(false);
	hub.host = host;
	hub.hangar = h;
	hub.kit = t.kit;
	hub.conflict = false;
	hub.callbackHeld = false;
	// The page is off until the plugin's settings turn it on.
	if (settingOn !== false) t.Hub.proto.applyKey.call(hub, "hangar", "1");
	hub.debugOn = false;
	hub.hangarShapes = {};
	hub.wantVis = { Power: false, Module: false, Credits: false, Browser: false, Stats: false, Hints: false, Cluster: false, Colors: false, Flight: false, Hangar: false };
	hub.vis = {};
	hub.dirty = {};
	hub.dControls = Object.keys(KEYS).map((ev) => ({ strUserEventName: ev, strButtonName: KEYS[ev], aButtonName: [KEYS[ev]] }));
	// standDown gives the keys back from a Moved-here row; the stand-in holds none.
	hub.browser = { setReadOnly: () => {}, tick: () => {}, invalidate: () => {}, endFind: () => {}, endKeys: () => {}, previewMoved: () => false, previewRow: () => null };
	hub.colors = { tick: () => {}, paint: () => {} };
	hub.flight = { paint: () => {} };
	hub.collapsed = {};
	hub.hideAll = false;
	hub.note = (line) => notes.push(line);
	hub.settle = () => { hub.settles = (hub.settles || 0) + 1; };
	hub.place = () => { hub.places = (hub.places || 0) + 1; };
	hub.exchange = () => {};
	hub.cover = (name, on) => { covers[name] = on; };
	hub.notePaletteLost = () => {};
	hub.keyName = (ev) => KEYS[ev] || "";
	// The other panels are not under test: their paints are stand-ins.
	for (const name of ["paintPower", "paintCard", "paintCredits", "paintBrowser", "paintStats", "paintHints", "paintCluster", "paintColors", "paintFlight", "paintNotice"]) {
		if (t.Hub.has(name)) hub[name] = () => {};
	}
	const send = (provider, data) => subs[provider]({ data });
	const setFeeds = (f) => {
		hub.dShipName = f.name; hub.dShipCount = f.count; hub.dShipStats = f.stats; hub.dHangarPower = f.power; hub.dHangar = f.hangar; hub.dCost = f.cost; hub.dHelp = f.help;
		hub.dHangarInfo = f.info || null; hub.dModule = f.module || null;
	};
	// The module feed as the hub's own subscription handles it: kept, then handed to the hangar page.
	const sendModule = (data) => { hub.dModule = data; t.Hub.proto.hangarModule.call(hub, data); };
	setFeeds(feeds || toyFeeds());
	return { hub, h, host, notes, covers, subs, send, sendModule, setFeeds };
}

scenario("the hub draws the page from complete data and covers the game's clips", () => {
	const t = load();
	const w = hubWith(t);
	w.hub.adapt();
	expect(w.hub.vis.Hangar === true && w.h.visible === true, "the page is drawn");
	expect(same(w.notes, ["HANGAR styled"]), "one log line says so");
	expect(w.covers.HangarInfoPanel_mc === true && w.covers.CostSummary_mc === true && w.covers.ButtonBar_mc === true, "the game's hangar panel, credits and prompt bar are covered");
	expect(words(w.h.nameBox).includes("TEST SHIP") && words(w.h.promptBox).includes("SHIP BUILDER") && words(w.h.creditsBox).includes("YOUR CREDITS"), "every card is painted");
	for (const key of ["Power", "Module", "Credits", "Browser", "Stats", "Hints", "Cluster", "Colors", "Flight"]) expect(w.hub.vis[key] === false, "the builder's " + key + " panel stays off on this page");
	w.notes.length = 0;
	w.hub.adapt();
	w.hub.adapt();
	expect(w.notes.length === 0, "later passes log nothing");
	expect(t.Hub.proto.hotkeysAllowed.call(w.hub) === false, "Horizon's own hotkeys stay off on this page: the game owns the keys");
});

scenario("anything missing leaves the whole page to the game", () => {
	const t = load();
	const cases = [
		["a feed that never came", (w) => { w.hub.dShipStats = null; }, "HANGAR vanilla why=stats:-"],
		["a field this game version lacks", (w) => { delete w.hub.dHangarPower.iGravDrive; }, "HANGAR vanilla why=power:iGravDrive"],
		["a clip this game version lacks", (w) => { delete w.host.HangarInfoPanel_mc.PowerPanel_mc.ComponentMeter3_mc; }, "HANGAR vanilla why=clip:ComponentMeter3_mc"],
		["no ship", (w) => { w.hub.dShipStats.bShowNoShip = true; }, "HANGAR vanilla why=noship"],
		["the setting turned off", (w) => { t.Hub.proto.applyKey.call(w.hub, "hangar", "0"); }, "HANGAR vanilla why=off"],
		["a setting value that is not 1", (w) => { t.Hub.proto.applyKey.call(w.hub, "hangar", "yes"); }, "HANGAR vanilla why=off"],
		["the upgrade list on top", (w) => { w.host.SystemUpgrade_mc.visible = true; }, "HANGAR vanilla why=page:SystemUpgrade_mc"],
		["the rename screen on top", (w) => { w.host.ShipRename_mc.visible = true; }, "HANGAR vanilla why=page:ShipRename_mc"],
		["the exit question on top", (w) => { w.host.ExitConfirmation_mc.visible = true; }, "HANGAR vanilla why=page:ExitConfirmation_mc"],
		["the game's Repair hold button", (w) => { w.host.RepairMeter_mc.visible = true; w.host.RepairMeter_mc.alpha = 1; }, "HANGAR vanilla why=page:RepairMeter_mc"],
		["the game's wait spinner", (w) => { w.host.Spinner_mc.visible = true; }, "HANGAR vanilla why=page:Spinner_mc"],
	];
	for (const [what, breakIt, line] of cases) {
		const w = hubWith(t);
		breakIt(w);
		w.hub.adapt();
		expect(w.hub.vis.Hangar === false && w.h.visible === false && w.h.nameBox.visible === false && w.h.promptBox.visible === false, what + ": no Horizon card is shown");
		expect(w.covers.HangarInfoPanel_mc === false && w.covers.CostSummary_mc === false && w.covers.ButtonBar_mc === false, what + ": the game's panel, credits and prompts stay in view");
		expect(same(w.notes, [line]), what + ": one log line names the reason");
		expect(w.notes.join(" ").indexOf("Test Ship") < 0, what + ": the ship name is not logged");
	}
});

scenario("the wheel over the hangar cards is the game's", () => {
	const t = load();
	const w = hubWith(t);
	const ours = () => t.Hub.proto.wheelOurs.call(w.hub);
	expect(ours() === 1, "before the page is drawn the plugin is told the wheel over a box is Horizon's, as in the builder");
	w.hub.adapt();
	expect(w.hub.vis.Hangar === true && ours() === 0, "while the cards are drawn it is told the wheel is the game's");
	// The cards scroll nothing themselves: a wheel step that still arrives changes nothing.
	const before = words(w.h).join("|");
	w.h.onWheel(-3, 200, 400);
	expect(words(w.h).join("|") === before && w.hub.vis.Hangar === true, "a wheel step handed to a card does nothing");
	// Back to the game's own page (the upgrade list on top), then to the builder.
	w.host.SystemUpgrade_mc.visible = true;
	w.hub.adapt();
	expect(w.hub.vis.Hangar === false && ours() === 1, "with the page given back the answer is the builder's again");
	const none = hubWith(t);
	none.hub.hangar = null;
	expect(t.Hub.proto.wheelOurs.call(none.hub) === 1, "a hub without the page answers as the builder does");
});

scenario("the Repair hold button and the wait spinner are the game's: the page stands aside and comes back", () => {
	const t = load();
	const w = hubWith(t);
	w.hub.adapt();
	expect(w.hub.vis.Hangar === true && same(w.notes, ["HANGAR styled"]), "with neither showing the page is drawn");
	// A button the game left visible but faded out is not on screen: the page stays.
	w.host.RepairMeter_mc.visible = true;
	w.host.RepairMeter_mc.alpha = 0;
	w.hub.adapt();
	expect(w.hub.vis.Hangar === true && w.notes.length === 1, "a Repair button that is faded out does not take the page down");
	// The game offers a repair: its own page shows, so the button can be seen and held.
	w.host.RepairMeter_mc.alpha = 1;
	w.hub.adapt();
	expect(w.hub.vis.Hangar === false && w.h.visible === false && w.covers.HangarInfoPanel_mc === false && w.covers.ButtonBar_mc === false, "while the game shows its Repair button the page is the game's own");
	expect(w.notes[w.notes.length - 1] === "HANGAR vanilla why=page:RepairMeter_mc", "and the log names it");
	// Repaired: the game takes the button away and the cards return.
	w.host.RepairMeter_mc.visible = false;
	w.host.RepairMeter_mc.alpha = 0;
	w.hub.adapt();
	expect(w.hub.vis.Hangar === true && w.h.visible === true && w.notes[w.notes.length - 1] === "HANGAR styled", "after the repair the cards return");
	// The wait spinner, while the game loads a ship.
	w.host.Spinner_mc.visible = true;
	w.hub.adapt();
	expect(w.hub.vis.Hangar === false && w.notes[w.notes.length - 1] === "HANGAR vanilla why=page:Spinner_mc", "while the game's wait spinner shows the page is the game's own");
	w.host.Spinner_mc.visible = false;
	w.hub.adapt();
	expect(w.hub.vis.Hangar === true && w.notes[w.notes.length - 1] === "HANGAR styled" && words(w.h.nameBox).includes("TEST SHIP"), "and the cards return, painted, when it is gone");
	// A game version without either clip: nothing changes.
	const v = hubWith(t);
	delete v.host.RepairMeter_mc;
	delete v.host.Spinner_mc;
	v.hub.adapt();
	expect(v.hub.vis.Hangar === true && same(v.notes, ["HANGAR styled"]), "a movie without these two clips draws the page as before");
});

scenario("the vehicle page is always the game's own, and the ship cards come back after it", () => {
	const t = load();
	const w = hubWith(t);
	w.hub.adapt();
	expect(w.hub.vis.Hangar === true && words(w.h.nameBox).includes("TEST SHIP"), "the ship page is drawn first");
	// The game switches the same panel to vehicles: it hides its power panel and overview,
	// and the ship feeds still hold the last ship.
	const power = w.host.HangarInfoPanel_mc.PowerPanel_mc;
	const content = w.host.HangarInfoPanel_mc.Content_mc;
	w.hub.dHangar = Object.assign({}, toyFeeds().hangar, { bVehicleMode: true });
	power.visible = false;
	content.visible = false;
	w.host.CostSummary_mc.visible = false;
	w.notes.length = 0;
	w.hub.adapt();
	expect(w.hub.vis.Hangar === false && w.h.visible === false, "on the vehicle page the page is off");
	for (const box of [w.h, w.h.nameBox, w.h.creditsBox, w.h.infoBox, w.h.promptBox]) {
		expect(box.visible === false && words(box).length === 0 && box.hits.length === 0, box.name + " shows nothing on the vehicle page");
	}
	expect(w.covers.HangarInfoPanel_mc === false && w.covers.CostSummary_mc === false && w.covers.ButtonBar_mc === false, "none of the game's clips is covered there");
	for (const key of ["Power", "Module", "Credits", "Browser", "Stats", "Hints", "Cluster", "Colors", "Flight"]) expect(w.hub.vis[key] === false, "the builder's " + key + " panel is not drawn there either");
	expect(same(w.notes, ["HANGAR vanilla why=vehicle"]), "one log line says why");
	// The flag alone is enough, even if this game version kept its panels in view.
	power.visible = true;
	content.visible = true;
	w.hub.adapt();
	expect(w.hub.vis.Hangar === false && w.covers.HangarInfoPanel_mc === false && w.notes.length === 1, "the flag alone keeps the page the game's, with no second log line");
	// The header feeds can say it too.
	w.hub.dHangar = toyFeeds().hangar;
	w.hub.dShipCount = Object.assign({}, toyFeeds().count, { bDisplayVehicles: true });
	w.hub.adapt();
	expect(w.hub.vis.Hangar === false, "a count feed that counts vehicles keeps the page the game's");
	w.hub.dShipCount = toyFeeds().count;
	w.hub.dShipName = Object.assign({}, toyFeeds().name, { bDisplayingVehicles: true });
	w.hub.adapt();
	expect(w.hub.vis.Hangar === false, "a name feed that names a vehicle keeps the page the game's");
	// Back to ships.
	w.setFeeds(toyFeeds());
	w.host.CostSummary_mc.visible = true;
	w.hub.adapt();
	expect(w.hub.vis.Hangar === true && w.covers.HangarInfoPanel_mc === true && words(w.h.nameBox).includes("TEST SHIP"), "back on the ship page the cards are drawn again");
	expect(w.notes[w.notes.length - 1] === "HANGAR styled", "and the change is logged");
});

scenario("the page is off until the plugin's settings turn it on", () => {
	const t = load();
	const w = hubWith(t, null, false);
	w.hub.adapt();
	expect(w.hub.vis.Hangar === false && w.h.visible === false && w.covers.HangarInfoPanel_mc === false && same(w.notes, ["HANGAR vanilla why=off"]), "before any setting arrives the page is the game's own");
	t.Hub.proto.applyKey.call(w.hub, "hangar", "1");
	w.hub.adapt();
	expect(w.hub.vis.Hangar === true && w.covers.HangarInfoPanel_mc === true && same(w.notes, ["HANGAR vanilla why=off", "HANGAR styled"]), "hangar=1 from the plugin draws it");
});

scenario("the page follows the game in and out of its own state", () => {
	const t = load();
	const w = hubWith(t);
	w.hub.dShipStats = null;
	w.hub.adapt();
	expect(w.hub.vis.Hangar === false, "before the stats feed: the game's page");
	w.setFeeds(toyFeeds());
	w.hub.adapt();
	expect(w.hub.vis.Hangar === true && same(w.notes, ["HANGAR vanilla why=stats:-", "HANGAR styled"]), "once the data is there the page is drawn, and the change is logged");
	w.host.SystemUpgrade_mc.visible = true;
	w.hub.adapt();
	expect(w.hub.vis.Hangar === false && w.covers.HangarInfoPanel_mc === false && words(w.h).length === 0, "the upgrade list opens: the cards are emptied and the game's panel is back");
	w.host.SystemUpgrade_mc.visible = false;
	w.hub.adapt();
	expect(w.hub.vis.Hangar === true && words(w.h)[0] === "SHIP SYSTEMS", "it closes: the page is drawn again");
	// Into the builder.
	w.host.HangarInfoPanel_mc.visible = false;
	w.host.PowerAllocation_mc.visible = true;
	w.notes.length = 0;
	w.hub.adapt();
	expect(w.hub.vis.Hangar === false && w.h.visible === false && w.covers.HangarInfoPanel_mc === false, "in the builder the page is off and its panel is uncovered");
	expect(w.hub.vis.Power === true && w.covers.PowerAllocation_mc === true && w.covers.CostSummary_mc === true, "the builder's own panels and covers work as before");
	expect(w.notes.length === 0, "leaving the page logs nothing");
	w.host.HangarInfoPanel_mc.visible = true;
	w.host.PowerAllocation_mc.visible = false;
	w.hub.adapt();
	expect(w.hub.vis.Hangar === true && same(w.notes, ["HANGAR styled"]), "back on the page it is drawn again, logged once per visit");
});

scenario("the credits and the prompt bar are replaced only while the game shows them", () => {
	const t = load();
	const w = hubWith(t);
	w.host.CostSummary_mc.visible = false;
	w.hub.adapt();
	expect(w.hub.vis.Hangar === true && w.h.creditsBox.visible === false && w.covers.CostSummary_mc === false, "no vendor: no credits card, the game's clip is left alone");
	expect(w.h.promptBox.visible === true && w.covers.ButtonBar_mc === true, "the prompt bar is still Horizon's");
	w.host.CostSummary_mc.visible = true;
	w.hub.adapt();
	expect(w.h.creditsBox.visible === true && w.covers.CostSummary_mc === true && words(w.h.creditsBox).includes("YOUR CREDITS"), "the game shows its credits: the card appears");
	w.hub.dHelp = [];
	w.hub.adapt();
	expect(w.h.promptBox.visible === false && w.covers.ButtonBar_mc === false, "no prompts from the game: its own bar stays in view");
	delete w.hub.dCost.uPlayerCredits;
	w.hub.adapt();
	expect(w.h.creditsBox.visible === false && w.covers.CostSummary_mc === false, "credits without the player's amount: the game's own stay in view");
});

scenario("the system card replaces the game's module card only while the game shows it", () => {
	const t = load();
	const w = hubWith(t);
	t.Hub.proto.listenHangar.call(w.hub);
	w.hub.adapt();
	expect(words(w.h.infoBox)[0] === "SHIP OVERVIEW" && w.covers.ModuleInfoCard_mc === false && w.h.cardOn === false, "no system selected: the overview, and the game's module card is left alone");
	// A system is selected: the game hides its overview and fills and shows its module card.
	w.send("ShipHangarModuleInfoData", { bShowWidget: true });
	w.sendModule(toyModule());
	w.host.ModuleInfoCard_mc.visible = true;
	w.hub.adapt();
	expect(w.h.cardOn === true && words(w.h.infoBox)[0] === "TEST ENGINE" && words(w.h.infoBox).includes("ENGINE THRUST"), "the system card is drawn from the module feed");
	expect(w.covers.ModuleInfoCard_mc === true && w.covers.HangarInfoPanel_mc === true, "and the game's own module card is covered, so there is one card, not two");
	expect(w.hub.vis.Module === false && w.hub.vis.Hangar === true, "the builder's module panel stays off on this page");
	const drawn = w.h.infoBox.gfx;
	w.hub.adapt();
	expect(w.h.infoBox.gfx === drawn, "a pass with nothing new repaints nothing");
	// Another system: the module feed alone repaints the card.
	const other = toyModule();
	other.sModuleName = "Test Shield";
	w.sendModule(other);
	w.hub.adapt();
	expect(words(w.h.infoBox)[0] === "TEST SHIELD" && w.h.infoBox.gfx !== drawn, "a new module feed repaints the system card");
	// The game's card is up with a feed the system card cannot be titled from: the game's own card stays in view.
	w.sendModule({ bShowWidget: true });
	w.hub.adapt();
	expect(w.h.cardOn === false && w.covers.ModuleInfoCard_mc === false && words(w.h.infoBox).length === 0 && w.hub.vis.Hangar === true, "a module feed without a name: the game's own card is in view and Horizon draws no card over it");
	expect(words(w.h)[0] === "SHIP SYSTEMS" && w.covers.HangarInfoPanel_mc === true, "the rest of the page stays Horizon's");
	// The game hides its overview and shows no module card: no card on either side.
	w.sendModule(toyModule());
	w.host.ModuleInfoCard_mc.visible = false;
	w.hub.adapt();
	expect(w.h.cardOn === false && w.covers.ModuleInfoCard_mc === false && words(w.h.infoBox).length === 0, "the game shows no module card: none is drawn from data it left behind");
	// Back to the overview.
	w.send("ShipHangarModuleInfoData", { bShowWidget: false });
	w.hub.adapt();
	expect(words(w.h.infoBox)[0] === "SHIP OVERVIEW", "the overview returns when the game shows its own again");
	// Another page on top while a system card is up: everything goes back to the game.
	w.send("ShipHangarModuleInfoData", { bShowWidget: true });
	w.host.ModuleInfoCard_mc.visible = true;
	w.hub.adapt();
	expect(w.covers.ModuleInfoCard_mc === true, "the system card is up again");
	w.host.SystemUpgrade_mc.visible = true;
	w.hub.adapt();
	expect(w.hub.vis.Hangar === false && w.covers.ModuleInfoCard_mc === false && w.covers.HangarInfoPanel_mc === false && w.h.cardOn === false && words(w.h.infoBox).length === 0, "the upgrade list opens: the game's module card and panel are uncovered");
	w.host.SystemUpgrade_mc.visible = false;
	// On the vehicle page nothing of the game's is covered either.
	w.hub.dHangar = Object.assign({}, toyFeeds().hangar, { bVehicleMode: true });
	w.hub.adapt();
	expect(w.hub.vis.Hangar === false && w.covers.ModuleInfoCard_mc === false, "on the vehicle page the game's module card is not covered");
	w.hub.dHangar = toyFeeds().hangar;
	// In the builder the module card is the builder's own panel, as before.
	w.host.HangarInfoPanel_mc.visible = false;
	w.host.PowerAllocation_mc.visible = true;
	w.hub.adapt();
	expect(w.hub.vis.Module === true && w.covers.ModuleInfoCard_mc === true && w.hub.vis.Hangar === false && w.h.cardOn === false, "in the builder the module panel and its cover work as before");
});

scenario("the module feed's field names are logged on the hangar page only, each set once", () => {
	const t = load();
	const w = hubWith(t, toyFeeds(), false);
	t.Hub.proto.listenHangar.call(w.hub);
	w.hub.debugOn = true;
	const lines = () => w.notes.filter((n) => n.indexOf("HANGAR data") === 0);
	w.sendModule(toyModule());
	expect(same(lines(), ["HANGAR data ModuleInfo keys=aRequiredAttributes,aStats,bInBuilderMode,bShowWidget,iModuleCost,iModuleMass,sDescription,sLogoID,sModuleName"]), "on the hangar page, with the page off, the module feed's field names are logged");
	w.sendModule({ bShowWidget: false });
	w.sendModule(toyModule());
	w.sendModule({ bShowWidget: false });
	expect(lines().length === 2 && lines()[1] === "HANGAR data ModuleInfo keys=bShowWidget", "a feed that goes back and forth between two sets of names logs each once");
	expect(w.notes.join("\n").indexOf("Test Engine") < 0 && w.notes.join("\n").indexOf("4200") < 0, "no system name and no amount reaches the log");
	// In the builder the same feed arrives on every part: nothing is logged there.
	w.host.HangarInfoPanel_mc.visible = false;
	w.host.PowerAllocation_mc.visible = true;
	w.sendModule({ sModuleName: "Some Part", bShowWidget: true, iNew: 1 });
	expect(lines().length === 2, "in the builder the module feed adds no line");
	w.host.HangarInfoPanel_mc.visible = true;
	w.host.PowerAllocation_mc.visible = false;
	// The log's size is bounded whatever a game version sends.
	for (let i = 0; i < 60; i++) w.send("ShipCountData", { ["field" + i]: 1 });
	expect(lines().length === 24, "a session logs at most 24 such lines");
	w.hub.debugOn = false;
	w.notes.length = 0;
	// Without Probe=1 the feed must not walk the game's clips: it only marks the card.
	let looked = 0;
	const realClip = t.Hub.proto.clip;
	w.hub.clip = function (name) { looked++; return realClip.call(this, name); };
	w.sendModule(toyModule());
	delete w.hub.clip;
	expect(w.notes.length === 0 && looked === 0, "without Probe=1 nothing is logged and no clip of the game is read for the feed");
});

scenario("a card that fails to draw gives the page back to the game", () => {
	const t = load();
	const w = hubWith(t);
	w.hub.adapt();
	expect(w.hub.vis.Hangar === true, "the page is drawn first");
	// The game sends something that passes the field check and that the card cannot draw.
	const bad = toyFeeds();
	bad.name.sShipName = { toString() { const e = new Error("bad"); e.errorID = 1009; throw e; } };
	w.hub.dShipName = bad.name;
	w.h.touch("name");
	w.hub.dirty.Hangar = true;
	w.notes.length = 0;
	w.hub.adapt();
	expect(w.h.visible === false && w.h.nameBox.visible === false && w.hub.settles > 0, "the cards are taken down at once and another pass is armed");
	w.hub.adapt();
	expect(w.hub.vis.Hangar === false && w.h.visible === false && w.h.infoBox.visible === false, "no Horizon card is left on screen");
	expect(w.covers.HangarInfoPanel_mc === false && w.covers.ButtonBar_mc === false && w.covers.CostSummary_mc === false, "the game's clips are back in view");
	expect(same(w.notes, ["HANGAR fault 1009", "HANGAR vanilla why=fault"]), "the fault and the fallback are each logged once");
	w.setFeeds(toyFeeds());
	w.hub.adapt();
	expect(w.hub.vis.Hangar === false && w.notes.length === 2, "the page stays with the game for the rest of the visit");
	expect(words(w.h).length === 0 && words(w.h.infoBox).length === 0, "the half-drawn cards are emptied");
});

scenario("each hangar feed repaints only its cards, and only while the page is drawn", () => {
	const t = load();
	const w = hubWith(t);
	t.Hub.proto.listenHangar.call(w.hub);
	expect(same(Object.keys(w.subs).sort(), ["ShipCountData", "ShipHangarModuleInfoData", "ShipHangarPowerAllocationData", "ShipNameData", "ShipStatsData"]), "the five hangar feeds are subscribed");
	// In the builder: the data is kept, nothing is painted.
	w.host.HangarInfoPanel_mc.visible = false;
	w.host.PowerAllocation_mc.visible = true;
	w.hub.adapt();
	w.hub.dirty = {};
	const f = toyFeeds();
	f.name.sShipName = "Second Ship";
	w.send("ShipNameData", f.name);
	expect(w.hub.dShipName === f.name && w.hub.dirty.Hangar !== true, "off the page a feed is kept and no paint is asked for");
	w.host.HangarInfoPanel_mc.visible = true;
	w.host.PowerAllocation_mc.visible = false;
	w.hub.adapt();
	expect(words(w.h.nameBox).includes("SECOND SHIP"), "entering the page draws the latest data");
	const before = { name: w.h.nameBox.gfx, systems: w.h.gfx, info: w.h.infoBox.gfx, prompts: w.h.promptBox.gfx, credits: w.h.creditsBox.gfx };
	const g = toyFeeds();
	g.count.uCurrentShipIndex = 2;
	w.send("ShipCountData", g.count);
	expect(w.hub.dirty.Hangar === true, "on the page a feed asks for a paint");
	w.hub.adapt();
	expect(words(w.h.nameBox).includes("SHIP 3 / 4") && w.h.nameBox.gfx !== before.name, "the ship header is repainted");
	expect(w.h.gfx === before.systems && w.h.infoBox.gfx === before.info && w.h.promptBox.gfx === before.prompts && w.h.creditsBox.gfx === before.credits, "and no other card");
	const p2 = toyFeeds().power;
	p2.iEngine = 5;
	w.send("ShipHangarPowerAllocationData", p2);
	w.hub.adapt();
	expect(words(w.h).includes("5 / 12") && w.h.infoBox.gfx === before.info, "a power feed repaints Ship Systems only");
	// The game's answer to a selection: both feeds, and its module card comes up.
	w.send("ShipHangarModuleInfoData", { bShowWidget: true });
	w.sendModule(toyModule());
	w.host.ModuleInfoCard_mc.visible = true;
	w.hub.adapt();
	expect(words(w.h.infoBox)[0] === "TEST ENGINE", "the game's answer to a selection shows the system card");
	const s2 = toyFeeds().stats;
	s2.iMass = 777;
	w.send("ShipHangarModuleInfoData", { bShowWidget: false });
	w.sendModule({ bShowWidget: false });
	w.host.ModuleInfoCard_mc.visible = false;
	w.send("ShipStatsData", s2);
	w.hub.adapt();
	expect(words(w.h.infoBox).includes("777"), "a stats feed repaints the overview");
	expect(w.notes.every((n) => n.indexOf("HANGAR data") !== 0), "without Probe=1 no feed is logged");
});

scenario("with Probe=1 each feed's field names are logged once, and no value", () => {
	const t = load();
	const w = hubWith(t);
	t.Hub.proto.listenHangar.call(w.hub);
	w.hub.debugOn = true;
	const f = toyFeeds();
	w.send("ShipNameData", f.name);
	w.send("ShipNameData", Object.assign({}, f.name, { sShipName: "Other Ship" }));
	const lines = w.notes.filter((n) => n.indexOf("HANGAR data") === 0);
	expect(same(lines, ["HANGAR data ShipNameData keys=bIsHomeShip,sShipCallsign,sShipName"]), "one line with the feed's field names; the same shape is not logged again");
	w.hub.adapt();
	const clips = w.notes.filter((n) => n.indexOf("HANGAR clips") === 0);
	expect(same(clips.slice(0, 2), ["HANGAR clips panel=ShipSelector_mc,PowerPanel_mc,Content_mc,ContentBackground_mc", "HANGAR clips power=" + SELECTABLES.join(",")]), "the clip names of the game's hangar panel and power panel are logged");
	expect(clips.length === 3 && clips[2] === "HANGAR clips doc=HangarInfoPanel_mc,CostSummary_mc,NewTabs_mc", "and the document's, where a clip a game update added would show");
	w.hub.adapt();
	expect(w.notes.filter((n) => n.indexOf("HANGAR clips") === 0).length === 3, "once per change, not per pass");
	expect(w.notes.join("\n").indexOf("Test Ship") < 0 && w.notes.join("\n").indexOf("Other Ship") < 0 && w.notes.join("\n").indexOf("148250") < 0, "no ship name and no amount reaches the log");
	const longNames = [];
	for (let i = 0; i < 80; i++) longNames.push("SomeLongClipName" + i + "_mc");
	w.notes.length = 0;
	t.Hub.proto.noteNames.call(w.hub, "HANGAR clips doc=", longNames.join(","));
	expect(w.notes.length > 1 && w.notes.every((n) => n.length <= 420 && n.indexOf("HANGAR clips doc=") === 0) && w.notes.map((n) => n.substring(17)).join(",") === longNames.join(","),
		"a long list is split between names into lines the log does not cut");
});

scenario("with Probe=1 and the page off, the log says what the gate would answer, and nothing is drawn", () => {
	const t = load();
	const w = hubWith(t, toyFeeds(), false);
	w.hub.debugOn = true;
	w.hub.dShipStats = Object.assign({}, toyFeeds().stats);
	delete w.hub.dShipStats.iFuel;
	w.hub.adapt();
	expect(w.notes[0] === "HANGAR vanilla why=off gate=stats:iFuel", "a missing field is named while the page is off");
	expect(w.notes.filter((n) => n.indexOf("HANGAR clips") === 0).length === 3, "and the clip names are logged");
	w.hub.dShipStats = toyFeeds().stats;
	w.notes.length = 0;
	w.hub.adapt();
	expect(w.notes[0] === "HANGAR vanilla why=off gate=ok", "complete data reads gate=ok");
	w.hub.dHangar = Object.assign({}, toyFeeds().hangar, { bVehicleMode: true });
	w.notes.length = 0;
	w.hub.adapt();
	expect(w.notes[0] === "HANGAR vanilla why=off gate=vehicle", "on the vehicle page the line reads gate=vehicle");
	w.hub.dHangar = toyFeeds().hangar;
	w.hub.adapt();
	w.notes.length = 0;
	w.hub.adapt();
	expect(w.notes.length === 0, "nothing more is logged while nothing changes");
	expect(w.hub.vis.Hangar === false && w.h.visible === false && w.covers.HangarInfoPanel_mc === false && words(w.h.infoBox).length === 0 && words(w.h).length === 0, "the page stays the game's own and no card is drawn");
	w.hub.debugOn = false;
	w.notes.length = 0;
	w.hub.adapt();
	expect(same(w.notes, ["HANGAR vanilla why=off"]), "without Probe=1 the reason is just off, and the gate is not read");
});

scenario("the hub hands the page's presses on and rolls onto the game's clips", () => {
	const t = load();
	const w = hubWith(t);
	w.hub.adapt();
	const sent = [];
	w.hub.sendHint = (ev) => sent.push(ev);
	t.Hub.proto.act.call(w.hub, w.h.promptBox, "hint", "ShipBuilder");
	t.Hub.proto.act.call(w.hub, w.h.nameBox, "hint", "PreviousShip");
	expect(same(sent, ["ShipBuilder", "PreviousShip"]), "a press on a prompt or a ship key reaches the game as its own event");
	const meter = w.host.HangarInfoPanel_mc.PowerPanel_mc.ComponentMeter1_mc;
	expect(t.Hub.proto.overNative.call(w.hub, meter) === true && same(meter.events, ["rollOver"]), "overNative gives the game's clip a roll over");
	expect(t.Hub.proto.overNative.call(w.hub, null) === false, "no clip: nothing is sent");
	const broken = { dispatchEvent: () => { const e = new Error("x"); e.errorID = 1; throw e; } };
	expect(t.Hub.proto.overNative.call(w.hub, broken) === false && w.notes.some((n) => n.indexOf("NATIVE over fault") === 0), "a clip that throws is logged, not fatal");
	t.Hub.proto.act.call(w.hub, w.h.infoBox, "reactor", null);
	expect(w.host.HangarInfoPanel_mc.PowerPanel_mc.ShipPower_mc.events.length === 1, "the overview's reactor row selects the game's reactor");
});

scenario("a selection the game changed by key is followed on the next pass", () => {
	const t = load();
	const w = hubWith(t);
	w.hub.adapt();
	expect(fills(w.h, 0x142D33).length === 0, "the overview is selected at first");
	const power = w.host.HangarInfoPanel_mc.PowerPanel_mc;
	power.ShipOverview_mc.currentFrameLabel = null;
	power.ComponentMeter5_mc.currentFrameLabel = "Highlight";
	const info = w.h.infoBox.gfx;
	w.hub.adapt();
	expect(fills(w.h, 0x142D33).length === 1, "the row the game selected is marked");
	expect(w.h.infoBox.gfx === info, "only Ship Systems is repainted for it");
	const systems = w.h.gfx;
	w.hub.adapt();
	expect(w.h.gfx === systems, "a pass with nothing new repaints nothing");
});

// ---- 8. the Upgrade Ship screen's system strip ---------------------------------------------

const ENTRIES = ["SystemEntry1_mc", "SystemEntry2_mc", "SystemEntry3_mc", "SystemEntry4_mc", "SystemEntry5_mc"];

// The strip's class, read on top of the page's classes. A source tree without it fails here,
// inside the scenario that asked.
function loadUpgrade(large) {
	const t = load(large);
	t.Upgrade = harness.loadClass(path.join(asDir, "HsbUpgrade.as"), t.env);
	return t;
}

// The systems of a ship as the game lists them for an upgrade; the fourth is one it disabled.
function toySystems(count) {
	const all = [
		{ sSystemName: "Test Laser", sSystemType: "Weapon Zero", bSystemDisabled: false },
		{ sSystemName: "Test Cannon", sSystemType: "Weapon One", bSystemDisabled: false },
		{ sSystemName: "Test Engine", sSystemType: "Engine", bSystemDisabled: false },
		{ sSystemName: "Test Shield Generator", sSystemType: "Shield", bSystemDisabled: true },
		{ sSystemName: "Test Grav Drive", sSystemType: "Grav Drive", bSystemDisabled: false },
		{ sSystemName: "Test Reactor", sSystemType: "Reactor", bSystemDisabled: false },
		{ sSystemName: "Test Tank", sSystemType: "Fuel Tank", bSystemDisabled: false },
	];
	return { bShowUpgrades: true, aSystemEntries: all.slice(0, count === undefined ? 5 : count), uSelectedSystem: 0 };
}

// Purpose: the game's own strip on the toy document, as plain objects: five entry clips that
//    show a window of the list (first: the index of the first one in view) and mark the
//    selected one with the game's frame label. A click on an entry selects it, as the game's
//    handler does. Inputs: the toy document, the feed, the selected index, the window start.
function toyStrip(host, data, picked, first) {
	const strip = host.SystemUpgrade_mc;
	strip.visible = true;
	const start = first || 0;
	const kids = [];
	ENTRIES.forEach((name, i) => {
		const at = start + i;
		const c = { name, parent: strip, visible: at < data.aSystemEntries.length, Index: at, currentFrameLabel: at === picked ? "Selected" : "Unselected", events: [] };
		if (data.aSystemEntries[at] && data.aSystemEntries[at].bSystemDisabled) c.currentFrameLabel = "Disabled";
		c.dispatchEvent = (ev) => {
			c.events.push(ev.type);
			if (ev.type === "click") {
				for (const other of ENTRIES) if (strip[other].currentFrameLabel === "Selected") strip[other].currentFrameLabel = "Unselected";
				c.currentFrameLabel = "Selected";
			}
			return true;
		};
		strip[name] = c;
		kids.push(c);
	});
	kids.push({ name: "LeftArrow_mc" }, { name: "RightArrow_mc" });
	strip.numChildren = kids.length;
	strip.getChildAt = (i) => kids[i];
	return strip;
}

const STEP_HELP = [
	{ sText: "Previous Category", sEvent: "PrevCategory", sHoldText: "", bDisplayed: true },
	{ sText: "Next Category", sEvent: "NextCategory", sHoldText: "", bDisplayed: true },
	{ sText: "Exit", sEvent: "Cancel", sHoldText: "", bDisplayed: true },
];
const STEP_KEYS = { PrevCategory: "A", NextCategory: "D", Cancel: "Tab" };

// Purpose: the strip with a stand-in hub. Outputs: the strip, the toy game, and what the
//    strip asked the hub to do.
function strip(t, data, picked, first, help, keys) {
	const host = toyGame();
	toyStrip(host, data, picked === undefined ? 0 : picked, first);
	const calls = [];
	const hub = {
		dUpgrade: data, dHelp: help === undefined ? STEP_HELP : help,
		keyName: (ev) => (keys || STEP_KEYS)[ev] || "",
		hostClip: () => host,
		sendHint: (ev) => calls.push("hint:" + ev),
		clickNative: (clip) => { if (!clip) return false; clip.dispatchEvent({ type: "click" }); calls.push("click:" + clip.name); return true; },
		mark: (key) => calls.push("mark:" + key),
	};
	const s = screen.build(t.Box, t.Upgrade, [t.kit], false);
	s.name = "HsbUpgrade";
	s.hsb = hub;
	s.drawn = "";
	s.showing = false;
	return { s, hub, host, calls };
}

scenario("the strip's gate passes with every entry clip and field, and names the first thing missing", () => {
	const t = loadUpgrade();
	const gate = t.Upgrade.statics.gate;
	const data = toySystems();
	const host = toyGame();
	const clip = toyStrip(host, data, 0);
	expect(gate(clip, data) === "", "complete data: the strip is drawn");
	expect(gate(null, data) === "clip:SystemUpgrade_mc", "no strip clip: the game's strip");
	expect(gate(clip, null) === "data:-", "no feed yet: the game's strip");
	expect(gate(clip, { bShowUpgrades: true }) === "data:aSystemEntries" && gate(clip, { aSystemEntries: "x" }) === "data:aSystemEntries", "a feed without a list of systems: the game's strip");
	expect(gate(clip, { aSystemEntries: [] }) === "empty", "an empty list: the game's strip");
	for (const name of ENTRIES) {
		const h2 = toyGame();
		const c2 = toyStrip(h2, data, 0);
		delete c2[name];
		expect(gate(c2, data) === "clip:" + name, "a strip without " + name + " stays the game's");
	}
	const noIndex = toyStrip(toyGame(), data, 0);
	delete noIndex.SystemEntry2_mc.Index;
	expect(gate(noIndex, data) === "index:SystemEntry2_mc", "an entry that does not say which system it shows: the game's strip");
	const thrower = toyStrip(toyGame(), data, 0);
	Object.defineProperty(thrower.SystemEntry1_mc, "Index", { get() { throw new Error("gone"); } });
	expect(gate(thrower, data) === "index:SystemEntry1_mc", "an index that cannot be read counts as missing");
	const far = toyStrip(toyGame(), data, 0);
	far.SystemEntry5_mc.Index = 9;
	expect(gate(far, data) === "range:SystemEntry5_mc", "an entry that names a system the list lacks: the game's strip");
	const noName = toySystems();
	delete noName.aSystemEntries[2].sSystemName;
	expect(gate(toyStrip(toyGame(), noName, 0), noName) === "entry:sSystemName", "a system without a name: the game's strip");
	const three = toySystems(3);
	expect(gate(toyStrip(toyGame(), three, 0), three) === "", "three systems: the two entries the game hides are not looked at");
	const none = toyStrip(toyGame(), data, 0);
	for (const name of ENTRIES) none[name].visible = false;
	expect(gate(none, data) === "noentry", "no entry in view: the game's strip");
	const noType = toySystems();
	delete noType.aSystemEntries[0].sSystemType;
	expect(gate(toyStrip(toyGame(), noType, 0), noType) === "", "a system without a type is still drawn");
});

scenario("the cells follow the game's entries: its window, its selected one, its disabled ones", () => {
	const t = loadUpgrade();
	const rows = t.Upgrade.statics.rows;
	const stamp = t.Upgrade.statics.stamp;
	const data = toySystems(7);
	const clip = toyStrip(toyGame(), data, 1);
	const list = rows(clip, data);
	expect(same(list.map((r) => r.index), [0, 1, 2, 3, 4]) && same(list.map((r) => r.clip), ENTRIES), "five systems are in view, in the game's order");
	expect(same(list.map((r) => r.name), ["Test Laser", "Test Cannon", "Test Engine", "Test Shield Generator", "Test Grav Drive"]) && list[0].type === "Weapon Zero", "each cell has its system's name and type");
	expect(same(list.map((r) => r.on), [false, true, false, false, false]), "the game's selected entry is the marked one");
	expect(same(list.map((r) => r.off), [false, false, false, true, false]), "a system the game disabled is told apart");
	expect(stamp(list) === "0,1+,2,3-,4", "the strip's stamp names the window, the selected and the disabled");
	// The game scrolled its window to the last five.
	const scrolled = toyStrip(toyGame(), data, 6, 2);
	const late = rows(scrolled, data);
	expect(same(late.map((r) => r.index), [2, 3, 4, 5, 6]) && late[4].name === "Test Tank" && late[4].on === true, "a window the game scrolled is followed by its entries' indexes");
	const three = toySystems(3);
	expect(rows(toyStrip(toyGame(), three, 2), three).length === 3, "entries the game hides are left out");
	expect(same(rows(null, data), []) && same(rows(clip, null), []) && stamp([]) === "", "no clip or no feed: no cells");
	const byLabel = toyStrip(toyGame(), data, 0);
	byLabel.SystemEntry1_mc.currentFrameLabel = null;
	byLabel.SystemEntry3_mc.currentLabel = "Selected";
	expect(same(rows(byLabel, data).map((r) => r.on), [false, false, true, false, false]), "the label of an earlier frame counts too");
});

scenario("the strip draws one cell per system in view, with the step keys at its ends", () => {
	const t = loadUpgrade();
	const p = strip(t, toySystems(), 2);
	p.s.show(true);
	p.s.paintStrip();
	const w = words(p.s);
	expect(same(w.filter((x) => x !== "A" && x !== "D"), ["WEAPON ZERO", "TEST LASER", "WEAPON ONE", "TEST CANNON", "ENGINE", "TEST ENGINE", "SHIELD", "TEST SHIELD", "GENERATOR", "GRAV DRIVE", "TEST GRAV DRIVE"]),
		"each cell shows the type over the name, in capitals, and a long name takes two lines (" + w.join("|") + ")");
	expect(w.includes("A") && w.includes("D"), "the two step keys are the ones the game has bound");
	const cells = hitsOf(p.s, "sys");
	expect(same(cells.map((r) => r.data), ["SystemEntry1_mc", "SystemEntry2_mc", "SystemEntry3_mc", "SystemEntry5_mc"]), "every system takes a press except the one the game disabled");
	expect(same(hitsOf(p.s, "step").map((r) => r.data), ["PrevCategory", "NextCategory"]), "each step key takes a press");
	expect(fills(p.s, 0x142D33).length === 1 && fills(p.s, 0x142D33)[0].x === cells[2].x, "only the game's selected cell is marked, and it is the third");
	expect(p.s.boxW > 0 && p.s.boxH > 0 && cells.every((r) => r.x >= 0 && r.x + r.w <= p.s.boxW && r.y >= 0 && r.y + r.h <= p.s.boxH), "every cell lies inside the strip's card");
	for (let i = 1; i < cells.length; i++) expect(cells[i].x >= cells[i - 1].x + cells[i - 1].w, "cell " + (i + 1) + " does not overlap the one before it");
	const texts = screen.textsOf(p.s);
	const widest = Math.max(...texts.map((f) => f.x + f.width));
	expect(widest <= p.s.boxW, "no text runs past the card");
	const dim = texts.filter((f) => f.text === "TEST SHIELD" || f.text === "GENERATOR");
	expect(dim.length === 2 && dim.every((f) => (f.format.color >>> 0) === 0x5C646A) && dim[1].y > dim[0].y && dim[1].x === dim[0].x, "the disabled system's name is dimmed, its second line under the first");
	const rowsOfText = texts.filter((f) => f.text !== "A" && f.text !== "D");
	expect(rowsOfText.every((f) => f.y >= cells[0].y && f.y + f.height <= cells[0].y + cells[0].h + 1), "every line of text lies inside its cell's height");
});

scenario("a name is one line when it fits, two when it does not, and only then ends in an ellipsis", () => {
	const t = loadUpgrade();
	const short = strip(t, toySystems(3), 0);
	short.s.show(true);
	short.s.paintStrip();
	const data = toySystems(3);
	data.aSystemEntries[0].sSystemName = "An Extremely Long Test Weapon Name That Cannot Fit Even Two Lines Of One Cell";
	data.aSystemEntries[1].sSystemName = "Unbreakablesingletestwordthatiswiderthanthecell";
	const p = strip(t, data, 0);
	p.s.show(true);
	p.s.paintStrip();
	expect(p.s.boxH > short.s.boxH, "a strip with a two-line name is taller than one without");
	const cells = hitsOf(p.s, "sys");
	const texts = screen.textsOf(p.s);
	const first = texts.filter((f) => f.text.indexOf("AN EXTREMELY") === 0)[0];
	const rest = texts.filter((f) => f.x === first.x && f.y > first.y)[0];
	expect(first !== undefined && !first.text.endsWith("\u2026") && rest !== undefined && rest.text.endsWith("\u2026"), "the first line breaks between words; the second ends in an ellipsis");
	expect(first.x + first.width <= cells[0].x + cells[0].w && rest.x + rest.width <= cells[0].x + cells[0].w, "both lines stay in their cell");
	const word = texts.filter((f) => f.text.indexOf("UNBREAKABLE") === 0);
	expect(word.length === 1 && word[0].text.endsWith("\u2026") && word[0].x + word[0].width <= cells[1].x + cells[1].w, "one word wider than the cell is one line with an ellipsis");
	expect(cells.every((r) => r.h === cells[0].h), "every cell has the same height");
});

scenario("the step keys are drawn only for steps the game's prompts offer", () => {
	const t = loadUpgrade();
	const none = strip(t, toySystems(), 0, 0, [{ sText: "Exit", sEvent: "Cancel", bDisplayed: true }]);
	none.s.show(true);
	none.s.paintStrip();
	expect(hitsOf(none.s, "step").length === 0 && !words(none.s).includes("A"), "no step prompt: no step key, and nothing to press for it");
	const hidden = strip(t, toySystems(), 0, 0, STEP_HELP.map((h) => Object.assign({}, h, { bDisplayed: false })));
	hidden.s.show(true);
	hidden.s.paintStrip();
	expect(hitsOf(hidden.s, "step").length === 0, "a prompt the game does not display counts as not offered");
	const noList = strip(t, toySystems(), 0, 0, null);
	noList.s.show(true);
	noList.s.paintStrip();
	expect(hitsOf(noList.s, "step").length === 0 && hitsOf(noList.s, "sys").length === 4, "no prompt list at all: the cells are still drawn");
	const unbound = strip(t, toySystems(), 0, 0, STEP_HELP, {});
	unbound.s.show(true);
	unbound.s.paintStrip();
	expect(hitsOf(unbound.s, "step").length === 2, "a step with no key bound still gives the mouse a target");
});

scenario("a press goes to the game's own entry or sends the game's own event", () => {
	const t = loadUpgrade();
	const p = strip(t, toySystems(), 0);
	p.s.show(true);
	p.s.paintStrip();
	p.s.onAct("sys", "SystemEntry3_mc");
	expect(same(p.calls, ["click:SystemEntry3_mc", "mark:Upgrade"]) && same(p.host.SystemUpgrade_mc.SystemEntry3_mc.events, ["click"]), "a press on a cell clicks the game's entry, and the strip is marked for a repaint");
	expect(p.s.selectionMoved() === true, "the game selected it: the strip no longer shows what the game does");
	p.s.paintStrip();
	expect(p.s.selectionMoved() === false && fills(p.s, 0x142D33)[0].x === hitsOf(p.s, "sys")[2].x, "after the repaint the third cell is the marked one");
	p.calls.length = 0;
	p.s.onAct("step", "NextCategory");
	p.s.onAct("step", "PrevCategory");
	expect(same(p.calls, ["hint:NextCategory", "mark:Upgrade", "hint:PrevCategory", "mark:Upgrade"]), "a press on a step key sends that prompt's own event");
	p.calls.length = 0;
	p.s.onAct("sys", "SystemEntry9_mc");
	expect(p.calls.length === 0, "an entry the game does not have: nothing is sent");
	p.s.onAct("other", null);
	expect(p.calls.length === 0, "an id the strip does not know does nothing");
});

scenario("a hidden strip keeps nothing and takes no press", () => {
	const t = loadUpgrade();
	const p = strip(t, toySystems(), 0);
	p.s.show(true);
	p.s.paintStrip();
	expect(p.s.visible === true && p.s.hits.length > 0, "shown: drawn");
	p.s.show(false);
	expect(p.s.visible === false && p.s.hits.length === 0 && p.s.boxW === 0 && p.s.boxH === 0 && words(p.s).length === 0, "hidden: emptied");
	expect(p.s.selectionMoved() === false, "and the game's entries are not read for it");
});

scenario("the large-text movie grows the cells with the text", () => {
	const small = strip(loadUpgrade(), toySystems(), 0);
	small.s.show(true);
	small.s.paintStrip();
	const big = strip(loadUpgrade(true), toySystems(), 0);
	big.s.show(true);
	big.s.paintStrip();
	expect(big.s.boxW > small.s.boxW && big.s.boxH > small.s.boxH, "the strip is wider and taller there");
	const cells = hitsOf(big.s, "sys");
	expect(cells.every((r) => r.x + r.w <= big.s.boxW), "and its cells still lie inside the card");
});

// Purpose: the hub in the builder with the game's system strip up, and the real strip.
// Outputs: hubWith's world plus the strip (u) and the feed.
function upgradeWorld(t, data, picked, settingOn) {
	const w = hubWith(t, undefined, settingOn);
	const feed = data || toySystems();
	w.host.HangarInfoPanel_mc.visible = false;
	w.host.PowerAllocation_mc.visible = true;
	toyStrip(w.host, feed, picked === undefined ? 0 : picked);
	const u = screen.build(t.Box, t.Upgrade, [t.kit], false);
	u.name = "HsbUpgrade";
	u.hsb = w.hub;
	u.drawn = "";
	u.showing = false;
	u.visible = false;
	w.hub.upgrade = u;
	w.hub.dUpgrade = feed;
	w.hub.dHelp = STEP_HELP;
	w.hub.keyName = (ev) => STEP_KEYS[ev] || "";
	w.hub.upgradeWhy = "-";
	w.hub.upgradeFault = false;
	w.u = u;
	w.feed = feed;
	return w;
}

scenario("in the builder the Selected Module card stays up for a part Horizon describes itself", () => {
	const t = loadUpgrade();
	const w = upgradeWorld(t);
	let paints = 0;
	w.hub.paintCard = () => { paints++; };
	w.hub.adapt();
	expect(w.hub.vis.Module === false, "with no card from the game and no row under the pointer the card is off");
	// The pointer comes onto a saved row: the browser reports it once.
	const row = { id: "find:c0", formId: "32" };
	let told = true;
	w.hub.browser.previewRow = () => row;
	w.hub.browser.previewMoved = () => { const was = told; told = false; return was; };
	paints = 0;
	w.hub.adapt();
	expect(w.hub.vis.Module === true && paints === 1, "the card comes up and is painted once (" + paints + ")");
	w.hub.adapt();
	w.hub.adapt();
	expect(paints === 1, "later passes with the same row paint nothing");
	// The game shows its own card: the row under the pointer still decides, and the card is painted again when it changes.
	w.host.ModuleInfoCard_mc = { visible: true, parent: w.host, name: "ModuleInfoCard_mc", alpha: 1 };
	w.hub.browser.previewRow = () => null;
	told = true;
	w.hub.adapt();
	expect(w.hub.vis.Module === true && paints === 2, "off the row the card is painted again and stays for the game's card");
	w.host.ModuleInfoCard_mc.visible = false;
	w.hub.adapt();
	expect(w.hub.vis.Module === false, "and goes when the game hides its card");
	// Never on the hangar page.
	w.host.HangarInfoPanel_mc.visible = true;
	w.hub.browser.previewRow = () => row;
	w.hub.adapt();
	expect(w.hub.vis.Module === false, "on the hangar page the builder's card stays off whatever the list says");
});

// Purpose: a hub in the builder with the Selected Module card on screen and a pointer.
//    Outputs: the world, with move/press (the plugin's pointer tokens), feed (the
//    game's ModuleInfo) and the card's box at 40,300 sized 350 x 400.
function cardWorld(t) {
	const w = upgradeWorld(t);
	const hub = w.hub;
	w.host.ModuleInfoCard_mc = { visible: true, parent: w.host, name: "ModuleInfoCard_mc", alpha: 1 };
	w.learned = [];
	Object.assign(hub.browser, { learn: (data) => { w.learned.push(data); }, previewCard: () => null });
	hub.card = { x: 40, y: 300, boxW: 350, boxH: 400, scaleX: 1, scaleY: 1, visible: true, contains2(x, y) { return this.visible && x >= this.x && x < this.x + this.boxW && y >= this.y && y < this.y + this.boxH; } };
	hub.pops = [];
	hub.dueLater = [];
	hub.boxAt = () => null;
	hub.debugOn = true;
	t.env.clock = 10000;
	w.move = (x, y, ms) => { t.env.clock += ms === undefined ? 16 : ms; t.Hub.proto.onPointer.call(hub, "M", x, y, false); };
	w.press = (x, y) => { t.Hub.proto.onPointer.call(hub, "D", x, y, false); };
	w.feed = (data, ms) => { t.env.clock += ms === undefined ? 16 : ms; t.Hub.proto.onModuleInfo.call(hub, data); };
	w.shown = () => { const d = hub.cardData(); return d && d.bShowWidget ? String(d.sModuleName) : ""; };
	hub.adapt();
	return w;
}
const moduleOf = (name) => ({ bShowWidget: true, sModuleName: name, aStats: [] });
const HIDE = { bShowWidget: false };

scenario("the Selected Module card follows the game: it hides when the game hides its card", () => {
	const t = loadUpgrade();
	const w = cardWorld(t);
	// The pointer is on a module on the ship: the game describes it.
	w.move(900, 500);
	w.feed(moduleOf("Hab A"));
	w.hub.adapt();
	expect(w.shown() === "Hab A" && w.hub.vis.Module === true, "the card shows the module the pointer is on");
	expect(w.learned.length === 1 && w.hub.dirty.Module !== true, "the feed is learned and painted");
	// The pointer leaves the module toward the card: the game hides its card, and so does Horizon.
	w.move(820, 500);
	w.feed(HIDE);
	w.host.ModuleInfoCard_mc.visible = false;
	w.hub.adapt();
	expect(w.shown() === "" && w.hub.vis.Module === false && w.hub.dModule === HIDE, "the game hides its card when the pointer leaves the module: Horizon's goes with it (" + w.shown() + ")");
	// Under Horizon's card the game finds another module: the card describes that one.
	w.move(200, 520);
	w.feed(moduleOf("Engine B"));
	w.host.ModuleInfoCard_mc.visible = true;
	w.hub.adapt();
	expect(w.shown() === "Engine B" && w.hub.vis.Module === true, "a module the game describes next is what the card shows (" + w.shown() + ")");
	// A pointer move or a press changes nothing about the card by itself.
	w.hub.dirty = {};
	w.move(440, 520);
	w.press(900, 900);
	expect(w.shown() === "Engine B" && w.hub.dirty.Module !== true, "the pointer alone never repaints or keeps the card");
	expect(w.notes.filter((n) => n.indexOf("CARD ") === 0).length === 0 && w.hub.cardPin === undefined, "nothing is held and nothing about a hold is logged");
});

scenario("the hub draws the strip over the game's own, from complete data only", () => {
	const t = loadUpgrade();
	const w = upgradeWorld(t);
	w.hub.adapt();
	expect(w.hub.vis.Upgrade === true && w.u.visible === true && hitsOf(w.u, "sys").length === 4, "the strip is drawn");
	expect(w.notes.includes("UPGRADE styled") && w.notes.filter((n) => n.indexOf("UPGRADE") === 0).length === 1, "one log line says so");
	expect(w.covers.SystemUpgrade_mc === true, "the game's own strip is covered");
	expect(w.hub.vis.Hangar === false && w.h.visible === false, "the hangar page is not drawn in the builder");
	const drawn = w.u.gfx;
	w.notes.length = 0;
	w.hub.adapt();
	w.hub.adapt();
	expect(w.notes.length === 0 && w.u.gfx === drawn, "later passes log nothing and repaint nothing");
	const cases = [
		["no feed yet", (x) => { x.hub.dUpgrade = null; }, "UPGRADE vanilla why=data:-"],
		["an empty list", (x) => { x.hub.dUpgrade = { aSystemEntries: [] }; }, "UPGRADE vanilla why=empty"],
		["a missing entry clip", (x) => { delete x.host.SystemUpgrade_mc.SystemEntry4_mc; }, "UPGRADE vanilla why=clip:SystemEntry4_mc"],
		["an entry without its index", (x) => { delete x.host.SystemUpgrade_mc.SystemEntry1_mc.Index; }, "UPGRADE vanilla why=index:SystemEntry1_mc"],
		["the setting turned off", (x) => { t.Hub.proto.applyKey.call(x.hub, "hangar", "0"); }, "UPGRADE vanilla why=off"],
	];
	for (const [what, breakIt, line] of cases) {
		const x = upgradeWorld(t);
		x.hub.adapt();
		x.notes.length = 0;
		breakIt(x);
		x.hub.adapt();
		expect(x.hub.vis.Upgrade === false && x.u.visible === false && x.covers.SystemUpgrade_mc === false && x.u.hits.length === 0, what + ": the game's own strip is in view, uncovered, and Horizon draws none");
		expect(same(x.notes.filter((n) => n.indexOf("UPGRADE") === 0), [line]), what + ": one line says why (" + line + ")");
	}
});

scenario("the strip is drawn only while the game shows its own strip in the builder", () => {
	const t = loadUpgrade();
	const w = upgradeWorld(t);
	w.host.SystemUpgrade_mc.visible = false;
	w.hub.adapt();
	expect(w.hub.vis.Upgrade === false && w.u.visible === false && w.covers.SystemUpgrade_mc === false && !w.notes.some((n) => n.indexOf("UPGRADE") === 0), "the game shows no strip: nothing is drawn, covered or logged");
	w.host.SystemUpgrade_mc.visible = true;
	w.hub.adapt();
	expect(w.hub.vis.Upgrade === true && w.covers.SystemUpgrade_mc === true, "the game shows its strip: Horizon's is drawn over it");
	// The game closes the strip: Horizon's goes with it and its cover is lifted.
	w.host.SystemUpgrade_mc.visible = false;
	w.hub.adapt();
	expect(w.hub.vis.Upgrade === false && w.u.visible === false && w.u.hits.length === 0 && w.covers.SystemUpgrade_mc === false, "the game hides its strip: Horizon's is emptied and the cover lifted");
	// Back on the hangar page with the game's strip still up, the hangar rule stands: the game's own page.
	w.host.SystemUpgrade_mc.visible = true;
	w.host.HangarInfoPanel_mc.visible = true;
	w.host.PowerAllocation_mc.visible = false;
	w.notes.length = 0;
	w.hub.adapt();
	expect(w.hub.vis.Upgrade === false && w.covers.SystemUpgrade_mc === false && w.hub.vis.Hangar === false, "on the hangar page neither the strip nor the page is drawn over the game's strip");
	expect(same(w.notes, ["HANGAR vanilla why=page:SystemUpgrade_mc"]), "and the hangar page says why, as before");
});

scenario("a system the game selected by key is followed on the next pass, and an idle pass reads on", () => {
	const t = loadUpgrade();
	const w = upgradeWorld(t);
	w.hub.adapt();
	const cells = hitsOf(w.u, "sys");
	expect(fills(w.u, 0x142D33)[0].x === cells[0].x, "the first system is selected at first");
	const game = w.host.SystemUpgrade_mc;
	game.SystemEntry1_mc.currentFrameLabel = "Unselected";
	game.SystemEntry3_mc.currentFrameLabel = "Selected";
	w.hub.adapt();
	expect(fills(w.u, 0x142D33).length === 1 && fills(w.u, 0x142D33)[0].x === hitsOf(w.u, "sys")[2].x, "the cell the game selected is the marked one");
	const drawn = w.u.gfx;
	w.hub.adapt();
	expect(w.u.gfx === drawn, "a pass with nothing new repaints nothing");
	// The game scrolls its window (more systems than entries): the cells follow.
	const seven = toySystems(7);
	const x = upgradeWorld(t, seven, 0);
	x.hub.adapt();
	expect(words(x.u).includes("TEST LASER") && !words(x.u).includes("TEST TANK"), "the first five of seven are in view");
	toyStrip(x.host, seven, 6, 2);
	x.hub.adapt();
	expect(words(x.u).includes("TEST TANK") && !words(x.u).includes("TEST LASER"), "after the game scrolled, the last five are");
});

scenario("the upgrade feed repaints the strip, and a press reaches the game through the hub", () => {
	const t = loadUpgrade();
	const w = upgradeWorld(t);
	t.Hub.proto.listenUpgrade.call(w.hub);
	expect(typeof w.subs.SystemUpgradeData === "function", "the hub listens to the game's upgrade feed");
	w.hub.mark = function (key) { this.dirty[key] = true; };
	w.hub.adapt();
	const other = toySystems(3);
	toyStrip(w.host, other, 1);
	w.send("SystemUpgradeData", other);
	expect(w.hub.dUpgrade === other && w.hub.dirty.Upgrade === true, "a feed is kept and marks the strip");
	w.hub.adapt();
	expect(hitsOf(w.u, "sys").length === 3 && fills(w.u, 0x142D33)[0].x === hitsOf(w.u, "sys")[1].x, "the strip is redrawn from the new list");
	const sent = [];
	w.hub.sendHint = (ev) => sent.push(ev);
	t.Hub.proto.act.call(w.hub, w.u, "sys", "SystemEntry3_mc");
	expect(same(w.host.SystemUpgrade_mc.SystemEntry3_mc.events, ["click"]), "a press on a cell clicks the game's own entry");
	t.Hub.proto.act.call(w.hub, w.u, "step", "NextCategory");
	expect(same(sent, ["NextCategory"]), "a press on a step key sends the game's own event");
	w.hub.adapt();
	expect(fills(w.u, 0x142D33)[0].x === hitsOf(w.u, "sys")[2].x, "the next pass shows the game's new selection");
});

scenario("a strip that fails to draw goes back to the game for the rest of the visit", () => {
	const t = loadUpgrade();
	const w = upgradeWorld(t);
	w.u.paintStrip = () => { const e = new Error("x"); e.errorID = 1009; throw e; };
	w.hub.adapt();
	expect(w.notes.includes("UPGRADE fault 1009") && w.u.visible === false, "the fault is logged once and the strip is hidden");
	w.hub.adapt();
	expect(w.hub.vis.Upgrade === false && w.covers.SystemUpgrade_mc === false && w.notes.includes("UPGRADE vanilla why=fault"), "the game's own strip is uncovered, with the reason");
	w.notes.length = 0;
	w.hub.adapt();
	expect(w.notes.length === 0, "and nothing more is logged");
});

scenario("Hide all hides the strip with the other panels, and Probe=1 logs counts only", () => {
	const t = loadUpgrade();
	const w = upgradeWorld(t);
	w.hub.adapt();
	w.hub.hideAll = true;
	w.hub.dirty.Upgrade = true;
	w.hub.adapt();
	expect(w.u.visible === false && w.u.hits.length === 0, "Hide all: the strip is hidden and takes no press");
	w.hub.hideAll = false;
	w.hub.dirty.Upgrade = true;
	w.hub.adapt();
	expect(w.u.visible === true && hitsOf(w.u, "sys").length === 4, "Show all: it is back");
	const p = upgradeWorld(t);
	p.hub.debugOn = true;
	p.hub.adapt();
	const lines = p.notes.filter((n) => n.indexOf("UPGRADE") === 0);
	expect(lines[0] === "UPGRADE styled" && lines[1] === "UPGRADE clips strip=SystemEntry1_mc,SystemEntry2_mc,SystemEntry3_mc,SystemEntry4_mc,SystemEntry5_mc,LeftArrow_mc,RightArrow_mc", "Probe=1 lists the game strip's clip names");
	expect(/^UPGRADE drawn hits=\d+ w=\d+ prompts=[01] bar=\S+$/.test(lines[2]) && lines.length === 3, "and one line of counts per paint (" + lines[2] + ")");
	expect(!lines.some((n) => /Test|TEST/.test(n)), "no system name is logged");
});

scenario("the strip sits in the middle above the stats bar and clears the prompt bar", () => {
	const t = loadUpgrade();
	const w = upgradeWorld(t);
	w.hub.adapt();
	const view = { x: 0, y: 0, width: 1920, height: 1080 };
	w.hub.stats = { visible: true, x: 424, y: 947, boxW: 1464, boxH: 96 };
	w.hub.hints = { visible: false, x: 0, y: 0, boxW: 0, boxH: 0 };
	const placeUpgrade = t.Hub.proto.placeUpgrade;
	placeUpgrade.call(w.hub, view, 33, 1043, 1);
	expect(Math.abs(w.u.x + w.u.boxW / 2 - 960) < 1, "with no prompt bar the strip is centered");
	expect(w.u.y + w.u.boxH === 947 - t.Hub.statics.BAR_GAP, "its bottom is one bar gap above the stats bar");
	w.hub.hints = { visible: true, x: 1298, y: 893, boxW: 590, boxH: 43 };
	placeUpgrade.call(w.hub, view, 33, 1043, 1);
	expect(w.u.x + w.u.boxW <= 1298 - t.Hub.statics.BAR_GAP && w.u.x >= 33, "beside an open prompt bar it moves left, clear of the bar");
	w.hub.hints = { visible: true, x: 600, y: 893, boxW: 1288, boxH: 43 };
	placeUpgrade.call(w.hub, view, 33, 1043, 1);
	expect(w.u.x === 33, "it never moves past the left edge");
	w.hub.collapsed = { Stats: true };
	w.hub.hints = { visible: false, x: 0, y: 0, boxW: 0, boxH: 0 };
	placeUpgrade.call(w.hub, view, 33, 1043, 1);
	expect(w.u.y + w.u.boxH === 1043, "with the stats bar folded it sits on the bottom edge");
	placeUpgrade.call(w.hub, view, 33, 1043, 1.2);
	expect(w.u.scaleX === 1.2 && Math.abs(w.u.x + w.u.boxW * 1.2 / 2 - 960) < 1, "the UI scale is applied and the strip stays centered");
	w.u.visible = false;
	const before = w.u.x;
	placeUpgrade.call(w.hub, { x: 0, y: 0, width: 1280, height: 720 }, 33, 683, 1);
	expect(w.u.x === before, "a hidden strip is not placed");
});

// ---- 9. the Rename Ship screen ---------------------------------------------------------------

// The card's class, read on top of the page's classes. A source tree without it fails here,
// inside the scenario that asked.
function loadRename(large) {
	const t = load(large);
	t.Rename = harness.loadClass(path.join(asDir, "HsbRename.as"), t.env);
	return t;
}

const RENAME_KEYS = { Rename: "G", Accept: "E", Cancel: "Esc" };
const RENAME_PAD = { Rename: "X", Accept: "A", Cancel: "B" };
// The most letters the game takes for a name while the player types.
const NAME_LIMIT = 14;

// Purpose: the game's own rename screen on the toy document, as plain objects: the name
//    field inside ShipName_mc.Text_mc, and the screen's ProcessUserEvent, which answers the
//    way the game does on the release of a prompt's event: Rename starts typing (an input
//    field with the whole name marked and the game's limit), Confirm and Cancel end it
//    (Cancel puts the old name back). It keeps every event it got and its listeners.
// Inputs: the toy document and the ship's name. Outputs: the screen, shown.
function toyRename(host, shipName) {
	const modal = host.ShipRename_mc;
	modal.visible = true;
	const field = { name: "text_tf", text: shipName, type: "dynamic", caretIndex: 0, selectionBeginIndex: 0, selectionEndIndex: 0, maxChars: 0, selections: [] };
	field.setSelection = (a, b) => { field.selectionBeginIndex = a; field.selectionEndIndex = b; field.caretIndex = b; field.selections.push([a, b]); };
	modal.Header_mc = { name: "Header_mc", text_tf: { text: "NAME" } };
	modal.ShipName_mc = { name: "ShipName_mc", Text_mc: { name: "Text_mc", text_tf: field } };
	modal.ButtonBar_mc = { name: "ButtonBar_mc" };
	modal.FullscreenBG_mc = { name: "FullscreenBG_mc" };
	const kids = [modal.FullscreenBG_mc, modal.Header_mc, modal.ShipName_mc, modal.ButtonBar_mc];
	modal.numChildren = kids.length;
	modal.getChildAt = (i) => kids[i];
	modal.listeners = {};
	modal.addEventListener = (type, fn) => { (modal.listeners[type] = modal.listeners[type] || []).push(fn); };
	modal.removeEventListener = (type, fn) => { modal.listeners[type] = (modal.listeners[type] || []).filter((f) => f !== fn); };
	modal.fire = (type) => { for (const fn of (modal.listeners[type] || []).slice()) fn({ type }); };
	modal.listening = () => Object.keys(modal.listeners).filter((type) => modal.listeners[type].length > 0).sort();
	let before = shipName;
	modal.ProcessUserEvent = (ev, pressed) => {
		modal.events.push(ev + (pressed ? ":down" : ":up"));
		if (pressed) return true;
		const typing = field.type === "input";
		if (ev === "Rename" && !typing) {
			before = field.text;
			field.type = "input";
			field.maxChars = NAME_LIMIT;
			field.setSelection(0, field.text.length);
		} else if ((ev === "Accept" || ev === "Cancel") && typing) {
			if (ev === "Cancel") field.text = before;
			field.type = "dynamic";
			field.maxChars = 0;
			field.setSelection(0, 0);
		}
		return true;
	};
	return modal;
}

// What the player does in the game's field: the game changes the field, then its clip
// passes the event on, which is all the card hears.
function typeInto(modal, text, caret) {
	const field = modal.ShipName_mc.Text_mc.text_tf;
	field.text = text;
	field.caretIndex = caret === undefined ? text.length : caret;
	field.selectionBeginIndex = field.caretIndex;
	field.selectionEndIndex = field.caretIndex;
	modal.fire("change");
}

// Purpose: the card with a stand-in hub. Outputs: the card, the toy game with its rename
//    screen up, and what the card asked the hub to do.
function renameCard(t, shipName, keys) {
	const host = toyGame();
	const modal = toyRename(host, shipName === undefined ? "Test Ship" : shipName);
	const calls = [];
	const hub = {
		keyName: (ev) => (keys || RENAME_KEYS)[ev] || "",
		hostClip: () => host,
		pressNative: (clip, ev) => { if (!clip) return false; calls.push("press:" + ev); clip.ProcessUserEvent(ev, true); clip.ProcessUserEvent(ev, false); return true; },
		mark: (key) => calls.push("mark:" + key),
		settle: () => calls.push("settle"),
	};
	const c = screen.build(t.Box, t.Rename, [t.kit, hub]);
	// The hub puts the card on its panel layer.
	new screen.Sprite().addChild(c);
	return { c, hub, host, modal, calls, field: modal.ShipName_mc.Text_mc.text_tf };
}

const VIEW = { x: 0, y: 0, width: 1920, height: 1080 };

function shownCard(t, shipName, keys) {
	const r = renameCard(t, shipName, keys);
	r.c.show(true);
	r.c.paintCard(VIEW.width, VIEW.height);
	return r;
}

scenario("the rename card's gate passes with the name field and the screen's call, and names the first thing missing", () => {
	const t = loadRename();
	const gate = t.Rename.statics.gate;
	const fresh = () => toyRename(toyGame(), "Test Ship");
	expect(gate(fresh()) === "", "everything is there: the card may be drawn");
	const cases = [
		["no rename screen", () => null, "clip:ShipRename_mc"],
		["no name holder", () => { const m = fresh(); delete m.ShipName_mc; return m; }, "clip:ShipName_mc"],
		["no text holder", () => { const m = fresh(); delete m.ShipName_mc.Text_mc; return m; }, "clip:Text_mc"],
		["no name field", () => { const m = fresh(); delete m.ShipName_mc.Text_mc.text_tf; return m; }, "clip:text_tf"],
		["a field without text", () => { const m = fresh(); delete m.ShipName_mc.Text_mc.text_tf.text; return m; }, "field:text"],
		["a field that does not say whether it is typed into", () => { const m = fresh(); delete m.ShipName_mc.Text_mc.text_tf.type; return m; }, "field:type"],
		["a screen that takes no user event", () => { const m = fresh(); delete m.ProcessUserEvent; return m; }, "call:ProcessUserEvent"],
	];
	for (const [what, make, word] of cases) expect(gate(make()) === word, what + ": " + word);
	const empty = fresh();
	empty.ShipName_mc.Text_mc.text_tf.text = "";
	expect(gate(empty) === "", "an empty name is still a name field");
});

scenario("the card reads the game's own field: the name, typing, the caret and the mark", () => {
	const t = loadRename();
	const state = t.Rename.statics.state;
	const modal = toyRename(toyGame(), "Test Ship");
	const field = modal.ShipName_mc.Text_mc.text_tf;
	expect(same(state(modal), { text: "Test Ship", edit: false, caret: -1, begin: 0, end: 0, max: 0 }), "before typing: the name, no caret, nothing marked, no limit");
	modal.ProcessUserEvent("Rename", false);
	expect(same(state(modal), { text: "Test Ship", edit: true, caret: 9, begin: 0, end: 9, max: NAME_LIMIT }), "the game started typing: the whole name is marked and the game's limit is read");
	field.setSelection(4, 4);
	expect(same(state(modal), { text: "Test Ship", edit: true, caret: 4, begin: 4, end: 4, max: NAME_LIMIT }), "the caret where the game has it");
	field.caretIndex = 99; field.selectionBeginIndex = -3; field.selectionEndIndex = 99;
	expect(same(state(modal), { text: "Test Ship", edit: true, caret: 9, begin: 0, end: 9, max: NAME_LIMIT }), "an index outside the name is kept inside it");
	delete field.caretIndex; delete field.selectionBeginIndex; delete field.selectionEndIndex; delete field.maxChars;
	expect(same(state(modal), { text: "Test Ship", edit: true, caret: 9, begin: 9, end: 9, max: 0 }), "a field that names no caret: the caret is at the end, nothing marked, no limit shown");
	expect(same(state(null), { text: "", edit: false, caret: -1, begin: 0, end: 0, max: 0 }), "no screen: an empty answer, no fault");
	const stamp = t.Rename.statics.stamp;
	modal.ProcessUserEvent("Cancel", false);
	const a = stamp(state(modal));
	field.text = "Test Shi";
	expect(stamp(state(modal)) !== a, "another name gives another stamp");
});

scenario("the card shows the game's header, the name in a field and the three prompts with their keys", () => {
	const t = loadRename();
	const r = shownCard(t);
	const c = r.c;
	const texts = words(c);
	expect(texts[0] === "NAME", "the header is the game's own word, in capitals");
	expect(texts.includes("Test Ship"), "the name is drawn as the game has it, not in capitals");
	expect(same(texts.filter((x) => ["RENAME", "CONFIRM", "CANCEL"].includes(x)), ["RENAME", "CONFIRM", "CANCEL"]), "the three prompts, in the game's order");
	expect(same(texts.filter((x) => ["G", "E", "ESC"].includes(x.toUpperCase())).map((x) => x.toUpperCase()), ["G", "E", "ESC"]), "each with the key the game has it on");
	expect(same(hitsOf(c, "press").map((h) => h.data), ["Rename", "Accept", "Cancel"]) && hitsOf(c, "field").length === 1, "the name and each prompt take a press");
	expect(!texts.some((x) => x.indexOf("|") >= 0) && !texts.some((x) => x.indexOf(" / ") >= 0), "before typing: no caret and no letter count");
	const header = screen.textsOf(c)[0];
	expect(header.format.color === t.kit.accent && header.format.size >= 13, "the header is in the accent color, as on the builder's cards");
	// The dark rounded card, with the sheet under it.
	const own = c.graphics.shapes();
	const sheet = own[0];
	expect(sheet.op === "rect" && sheet.fill.color === 0 && sheet.fill.alpha > 0 && sheet.fill.alpha < 1 && !sheet.round, "a translucent dark sheet is drawn first");
	expect(sheet.w === VIEW.width && sheet.h === VIEW.height && Math.abs(sheet.x + sheet.w / 2 - c.boxW / 2) < 0.01 && Math.abs(sheet.y + sheet.h / 2 - c.boxH / 2) < 0.01, "it is the whole screen around the card's middle");
	const body = own.filter((s) => s.round && s.fill && s.fill.color === t.Kit.statics.FILL && s.x === 0 && s.y === 0);
	expect(body.length === 1 && body[0].w === c.boxW && body[0].h === c.boxH && body[0].fill.alpha < 1, "then the builder's translucent rounded card");
	const fieldHit = hitsOf(c, "field")[0];
	const box = fills(c, t.Kit.statics.FIELD).filter((s) => s.round);
	expect(box.length === 1 && box[0].x === fieldHit.x && box[0].w === fieldHit.w, "the name sits in a rounded field");
	expect(fills(c, t.Kit.statics.EDGE_HI).length > 0 && fills(c, t.kit.accent).filter((s) => s.y === Math.round(fieldHit.y)).length === 0, "the field has the quiet edge while nobody types");
	for (const f of screen.textsOf(c)) expect(f.x >= 0 && f.x + f.width <= c.boxW + 0.5 && f.y >= 0 && f.y + f.height <= c.boxH + 0.5, "\"" + f.text + "\" is inside the card");
	for (const h of c.hits) expect(h.x >= 0 && h.x + h.w <= c.boxW && h.y >= 0 && h.y + h.h <= c.boxH, "the " + h.id + " control is inside the card");
	const prompts = hitsOf(c, "press");
	expect(prompts[0].x + prompts[0].w <= prompts[1].x + 0.01 && prompts[1].x + prompts[1].w <= prompts[2].x + 0.01, "the prompts do not overlap");
	expect(Math.abs((prompts[0].x + prompts[2].x + prompts[2].w) / 2 - c.boxW / 2) < 0.01, "and stand in the middle of the card");
});

scenario("while the player types, the field is lit and shows the mark or the caret, and the letter count", () => {
	const t = loadRename();
	const r = shownCard(t);
	const c = r.c;
	r.modal.ProcessUserEvent("Rename", false);
	c.paintCard(VIEW.width, VIEW.height);
	const fieldHit = hitsOf(c, "field")[0];
	expect(fills(c, t.kit.accent).some((s) => s.y === Math.round(fieldHit.y)), "the field's edge is in the accent color");
	const markColor = t.kit.accentDim(0.45);
	let mark = fills(c, markColor);
	const nameField = () => screen.textsOf(c).find((f) => f.text.replace("|", "") === r.field.text);
	expect(mark.length === 1 && Math.abs(mark[0].w - 2 - nameField().textWidth) < 0.01, "the whole name is marked, as the game marks it when typing starts");
	expect(mark[0].x >= nameField().x && mark[0].y > fieldHit.y && mark[0].y + mark[0].h < fieldHit.y + fieldHit.h, "the mark is behind the name, inside the field");
	expect(!words(c).some((x) => x.indexOf("|") >= 0), "a marked name shows no caret");
	expect(words(c).includes("9 / 14"), "the letters used of the game's limit are shown");
	r.field.setSelection(2, 6);
	c.paintCard(VIEW.width, VIEW.height);
	mark = fills(c, markColor);
	const letter = nameField().textWidth / 9;
	expect(mark.length === 1 && Math.abs(mark[0].w - 2 - 4 * letter) < 0.01 && Math.abs(mark[0].x + 1 - (nameField().x + 2 + 2 * letter)) < 0.01, "a part of the name marked: the mark is behind those letters only");
	typeInto(r.modal, "Test Shi");
	c.paintCard(VIEW.width, VIEW.height);
	expect(words(c).includes("Test Shi|") && fills(c, markColor).length === 0 && words(c).includes("8 / 14"), "after a letter was deleted: the caret at the end, no mark, the new count");
	typeInto(r.modal, "Test Shi", 4);
	c.paintCard(VIEW.width, VIEW.height);
	expect(words(c).includes("Test| Shi"), "the caret stands where the game's caret is");
	typeInto(r.modal, "");
	c.paintCard(VIEW.width, VIEW.height);
	expect(words(c).includes("|") && words(c).includes("0 / 14"), "an empty name shows the caret alone");
	r.modal.ProcessUserEvent("Cancel", false);
	c.paintCard(VIEW.width, VIEW.height);
	expect(words(c).includes("Test Ship") && !words(c).some((x) => x.indexOf("|") >= 0) && !words(c).includes("9 / 14") && !fills(c, t.kit.accent).some((s) => s.y === Math.round(hitsOf(c, "field")[0].y)), "typing ended: the plain field with the game's name again");
});

scenario("the prompts show the controller's buttons with a controller, and stay without a key cap when the game names none", () => {
	const t = loadRename();
	const pad = shownCard(t, "Test Ship", RENAME_PAD);
	const caps = words(pad.c).filter((x) => ["X", "A", "B"].includes(x));
	expect(same(caps, ["X", "A", "B"]), "with a controller the three prompts show its buttons");
	expect(same(hitsOf(pad.c, "press").map((h) => h.data), ["Rename", "Accept", "Cancel"]), "and send the same three events");
	const bare = shownCard(t, "Test Ship", { Accept: "E", Cancel: "Esc" });
	expect(words(bare.c).includes("RENAME") && !words(bare.c).includes("G"), "an event the control map does not name is drawn without a key cap");
	expect(hitsOf(bare.c, "press").length === 3 && hitsOf(bare.c, "press")[0].w > 0, "and still takes a press");
});

scenario("a press on a prompt or on the name goes to the game's own screen", () => {
	const t = loadRename();
	const r = shownCard(t);
	const c = r.c;
	c.onAct("press", "Accept");
	expect(same(r.modal.events, ["Accept:down", "Accept:up"]), "CONFIRM hands the game's screen its own event, the press and then the release");
	c.onAct("press", "Cancel");
	expect(same(r.modal.events.slice(2), ["Cancel:down", "Cancel:up"]), "CANCEL does the same");
	expect(same(r.calls, ["press:Accept", "mark:Rename", "press:Cancel", "mark:Rename"]), "each press goes through the hub and marks the card, so it follows the game's answer");
	r.modal.events.length = 0;
	c.onAct("field", undefined);
	expect(same(r.modal.events, ["Rename:down", "Rename:up"]) && r.field.type === "input", "a press on the name starts the rename, as the RENAME prompt does");
	// While the player types, a press on the name moves the game's caret and sends nothing.
	r.modal.events.length = 0;
	r.field.selections.length = 0;
	typeInto(r.modal, "Test Ship", 9);
	c.paintCard(VIEW.width, VIEW.height);
	const drawn = screen.textsOf(c).find((f) => f.text === "Test Ship|");
	const letter = drawn.textWidth / 10;
	const hit = hitsOf(c, "field")[0];
	const pressAt = (lx) => { c.onPress(hit, c.x + lx, c.y + hit.y + 5); c.onAct("field", undefined); };
	pressAt(drawn.x + 2 + 4 * letter + 1);
	expect(same(r.field.selections, [[4, 4]]) && r.modal.events.length === 0, "a press between the fourth and the fifth letter puts the game's caret there, and sends no event");
	pressAt(drawn.x - 20);
	expect(same(r.field.selections[1], [0, 0]), "a press left of the name puts the caret before the first letter");
	pressAt(hit.x + hit.w - 2);
	expect(same(r.field.selections[2], [9, 9]), "a press right of the name puts it after the last");
	// With the caret drawn inside the name, a letter after it is still found.
	typeInto(r.modal, "Test Ship", 2);
	c.paintCard(VIEW.width, VIEW.height);
	const mid = screen.textsOf(c).find((f) => f.text === "Te|st Ship");
	r.field.selections.length = 0;
	pressAt(mid.x + 2 + 7 * letter);
	expect(same(r.field.selections, [[6, 6]]), "the drawn caret is not counted as a letter of the name");
	expect(c.onPress(hit, 0, 0) === false, "a press never starts a drag");
	// A screen that is gone takes nothing and faults nothing.
	delete r.host.ShipRename_mc;
	const before = r.calls.length;
	c.onAct("press", "Accept");
	expect(r.calls.length === before, "with the game's screen gone a press does nothing");
});

scenario("the card listens to the game's screen only while it is up, and a heard event only wakes the hub", () => {
	const t = loadRename();
	const r = renameCard(t);
	expect(r.modal.listening().length === 0 && r.c.visible === false, "a card that is not shown listens to nothing");
	r.c.show(true);
	expect(same(r.modal.listening(), ["change", "keyDown", "keyUp"]), "shown: it hears the keys and the changes of the game's screen");
	r.c.show(true);
	r.c.paintCard(VIEW.width, VIEW.height);
	expect(["change", "keyDown", "keyUp"].every((type) => r.modal.listeners[type].length === 1), "shown again: still one listener each");
	const drawn = r.c.gfx;
	r.calls.length = 0;
	r.modal.fire("keyDown");
	r.modal.fire("keyUp");
	r.modal.fire("change");
	expect(same(r.calls, ["settle", "settle", "settle"]) && r.c.gfx === drawn, "a key or a change arms the hub's settle and nothing else: no paint, no event to the game");
	expect(r.modal.events.length === 0, "nothing is sent to the game for a heard key");
	r.c.show(false);
	expect(r.modal.listening().length === 0, "hidden: every listener is taken off the game's screen");
	expect(r.c.visible === false && r.c.hits.length === 0 && words(r.c).length === 0 && r.c.boxW === 0, "and the card keeps no name and takes no press");
	r.calls.length = 0;
	r.modal.fire("keyDown");
	expect(r.calls.length === 0, "a key after that reaches nothing of Horizon");
});

scenario("the card is repainted only when the game's field no longer shows what was drawn", () => {
	const t = loadRename();
	const r = renameCard(t);
	expect(r.c.moved() === false, "a hidden card never asks for a paint");
	r.c.show(true);
	r.c.paintCard(VIEW.width, VIEW.height);
	expect(r.c.moved() === false, "just painted: nothing moved");
	r.modal.ProcessUserEvent("Rename", false);
	expect(r.c.moved() === true, "the game started typing: the card must follow");
	r.c.paintCard(VIEW.width, VIEW.height);
	expect(r.c.moved() === false, "painted again: in step");
	r.field.setSelection(3, 3);
	expect(r.c.moved() === true, "the caret moved");
	r.c.paintCard(VIEW.width, VIEW.height);
	typeInto(r.modal, "Test Ships");
	expect(r.c.moved() === true, "a letter was typed");
	r.c.paintCard(VIEW.width, VIEW.height);
	expect(r.c.moved() === false && words(r.c).includes("Test Ships|"), "and the card shows it after the paint");
});

scenario("the large-text movie grows the rename card with the text", () => {
	const t = loadRename();
	const big = loadRename(true);
	const a = shownCard(t).c;
	const b = shownCard(big).c;
	expect(b.boxW > a.boxW && b.boxH > a.boxH, "the card is larger");
	expect(hitsOf(b, "field")[0].h > hitsOf(a, "field")[0].h, "and so is its field");
	for (const f of screen.textsOf(b)) expect(f.x >= 0 && f.x + f.width <= b.boxW + 0.5 && f.y + f.height <= b.boxH + 0.5, "\"" + f.text + "\" is inside the larger card");
	for (const f of screen.textsOf(a)) expect(f.format.size >= 13, "\"" + f.text + "\" is not under the 13 px floor");
});

// Purpose: the hub with the game's rename screen up and the real card: in the builder, or
//    on the hangar page (onHangar). Outputs: hubWith's world plus the card (c), the game's
//    screen (modal) and its name field.
function renameWorld(t, onHangar, settingOn) {
	const w = hubWith(t, undefined, settingOn);
	if (!onHangar) {
		w.host.HangarInfoPanel_mc.visible = false;
		w.host.PowerAllocation_mc.visible = true;
	}
	w.modal = toyRename(w.host, "Test Ship");
	w.field = w.modal.ShipName_mc.Text_mc.text_tf;
	w.hub.keyName = (ev) => RENAME_KEYS[ev] || KEYS[ev] || "";
	w.hub.viewRect = () => VIEW;
	w.hub.uiScale = 1;
	w.hub.pops = [];
	w.hub.dueLater = [];
	w.hub.textOwner = null;
	w.hub.arrange = null;
	w.hub.browserKeys = () => false;
	const c = screen.build(t.Box, t.Rename, [t.kit, w.hub]);
	new screen.Sprite().addChild(c);
	w.hub.rename = c;
	w.hub.renameWhy = "-";
	w.hub.renameFault = false;
	w.c = c;
	return w;
}

const renameLines = (w) => w.notes.filter((n) => n.indexOf("RENAME") === 0);

scenario("the hub draws the rename card over the game's own screen, from a complete screen only", () => {
	const t = loadRename();
	const w = renameWorld(t);
	w.hub.adapt();
	expect(w.hub.vis.Rename === true && w.c.visible === true && words(w.c).includes("Test Ship") && hitsOf(w.c, "press").length === 3, "the card is drawn");
	expect(same(renameLines(w), ["RENAME styled"]), "one log line says so");
	expect(w.covers.ShipRename_mc === true, "the game's own screen is covered");
	expect(w.modal.visible === true, "and stays shown to the game, so its field keeps the keyboard and its keys work");
	expect(same(w.modal.listening(), ["change", "keyDown", "keyUp"]), "the card hears the game's screen");
	const drawn = w.c.gfx;
	w.notes.length = 0;
	w.hub.adapt();
	w.hub.adapt();
	expect(w.notes.length === 0 && w.c.gfx === drawn, "later passes log nothing and repaint nothing");
	const cases = [
		["no name field", (x) => { delete x.modal.ShipName_mc.Text_mc.text_tf; }, "RENAME vanilla why=clip:text_tf"],
		["a screen that takes no user event", (x) => { delete x.modal.ProcessUserEvent; }, "RENAME vanilla why=call:ProcessUserEvent"],
		["the setting turned off", (x) => { t.Hub.proto.applyKey.call(x.hub, "hangar", "0"); }, "RENAME vanilla why=off"],
	];
	for (const [what, breakIt, line] of cases) {
		const x = renameWorld(t);
		x.hub.adapt();
		x.notes.length = 0;
		breakIt(x);
		x.hub.adapt();
		expect(x.hub.vis.Rename === false && x.c.visible === false && x.covers.ShipRename_mc === false && x.c.hits.length === 0, what + ": the game's own screen is in view, uncovered, and Horizon draws none");
		expect(x.modal.listening().length === 0, what + ": the game's screen is no longer listened to");
		expect(same(renameLines(x), [line]), what + ": one line says why (" + line + ")");
		expect(x.notes.join(" ").indexOf("Test Ship") < 0, what + ": the ship name is not logged");
	}
	const off = renameWorld(t, false, false);
	off.hub.adapt();
	expect(off.hub.vis.Rename === false && off.covers.ShipRename_mc === false && same(renameLines(off), ["RENAME vanilla why=off"]), "with the setting never turned on the screen is the game's own from the start");
});

scenario("the rename card comes and goes with the game's screen", () => {
	const t = loadRename();
	const w = renameWorld(t);
	w.modal.visible = false;
	w.hub.adapt();
	expect(w.hub.vis.Rename === false && w.c.visible === false && w.covers.ShipRename_mc === false && renameLines(w).length === 0 && w.modal.listening().length === 0, "the game shows no rename screen: nothing is drawn, covered, heard or logged");
	w.modal.visible = true;
	w.hub.adapt();
	expect(w.hub.vis.Rename === true && w.covers.ShipRename_mc === true && w.hub.places > 0, "the game opens it: Horizon's card is drawn over it and placed");
	w.modal.visible = false;
	w.hub.adapt();
	expect(w.hub.vis.Rename === false && w.c.visible === false && w.c.hits.length === 0 && words(w.c).length === 0 && w.covers.ShipRename_mc === false, "the game closes it: the card is emptied and the cover lifted");
	expect(w.modal.listening().length === 0, "and the game's screen is no longer listened to");
	w.notes.length = 0;
	w.modal.visible = true;
	w.hub.adapt();
	expect(same(renameLines(w), ["RENAME styled"]), "opened again: drawn again, and logged again for the new visit");
});

scenario("what the player types in the game's field shows on the card on the next pass", () => {
	const t = loadRename();
	const w = renameWorld(t);
	w.hub.adapt();
	const settles = w.hub.settles || 0;
	// The game starts typing on its own key (G): nothing of Horizon is asked.
	w.modal.ProcessUserEvent("Rename", false);
	w.modal.fire("keyUp");
	expect(w.hub.settles === settles + 1, "the key the game's screen heard arms one settle");
	w.hub.adapt();
	expect(words(w.c).includes("9 / 14") && fills(w.c, t.kit.accentDim(0.45)).length === 1, "the pass after it shows the field being typed into, the name marked");
	typeInto(w.modal, "N");
	w.hub.adapt();
	expect(words(w.c).includes("N|") && words(w.c).includes("1 / 14"), "a typed letter replaces the marked name, as in the game's field");
	typeInto(w.modal, "New Name");
	w.hub.adapt();
	expect(words(w.c).includes("New Name|"), "and the card follows letter by letter");
	const drawn = w.c.gfx;
	w.modal.fire("keyUp");
	w.hub.adapt();
	expect(w.c.gfx === drawn, "a key that changed nothing repaints nothing");
	// The game accepts on its own key (E or Enter).
	w.modal.ProcessUserEvent("Accept", false);
	w.modal.fire("keyUp");
	w.hub.adapt();
	expect(words(w.c).includes("New Name") && !words(w.c).some((x) => x.indexOf("|") >= 0), "after the game's Confirm the card shows the new name, no longer typed into");
	expect(same(w.modal.events, ["Rename:up", "Accept:up"]), "the game's screen got only the game's own events: the card sent none");
	expect(t.Hub.proto.capturing.call(w.hub) === false, "Horizon holds no key while the card is up: typing stays the game's");
	expect(t.Hub.proto.hotkeysAllowed.call(w.hub) === false, "and Horizon's own hotkeys stay off, so their letters reach the name");
});

scenario("the rename feeds mark the card, and a press reaches the game through the hub", () => {
	const t = loadRename();
	const w = renameWorld(t);
	t.Hub.proto.listenRename.call(w.hub);
	const feeds = ["ShipRenameInitialization", "ShipRenameData", "ShipRenameDisplayUpdate"];
	expect(feeds.every((f) => typeof w.subs[f] === "function"), "the hub listens to the three feeds the game's own screen reads");
	w.hub.mark = function (key) { this.dirty[key] = true; };
	w.hub.adapt();
	for (const f of feeds) {
		w.hub.dirty = {};
		const settles = w.hub.settles || 0;
		w.send(f, { bVisible: true, bEditText: false, sShipName: "Other Name" });
		expect(w.hub.dirty.Rename === true && w.hub.settles === settles + 1, f + " marks the card and arms a settle");
	}
	// A name the game set itself (a controller's keyboard): the card reads the game's field.
	w.field.text = "Pad Name";
	w.send("ShipRenameDisplayUpdate", { sShipName: "Pad Name" });
	w.hub.adapt();
	expect(words(w.c).includes("Pad Name") && !words(w.c).includes("Other Name"), "the card shows what the game's field shows after the feed");
	t.Hub.proto.act.call(w.hub, w.c, "press", "Rename");
	expect(same(w.modal.events, ["Rename:down", "Rename:up"]), "a press on RENAME reaches the game's own screen as its event");
	w.hub.adapt();
	expect(words(w.c).includes("8 / 14"), "and the next pass shows the game's answer: the field is typed into");
	t.Hub.proto.act.call(w.hub, w.c, "press", "Cancel");
	w.hub.adapt();
	expect(same(w.modal.events.slice(2), ["Cancel:down", "Cancel:up"]) && !words(w.c).includes("8 / 14"), "CANCEL ends the typing through the game's screen");
	expect(w.notes.join(" ").indexOf("Pad Name") < 0 && w.notes.join(" ").indexOf("Test Ship") < 0, "no ship name is logged");
	// A screen that faults on the event: logged with the event's name, nothing else happens.
	w.modal.ProcessUserEvent = () => { const e = new Error("x"); e.errorID = 1006; throw e; };
	w.notes.length = 0;
	expect(t.Hub.proto.pressNative.call(w.hub, w.modal, "Accept") === false && same(w.notes, ["NATIVE event fault Accept 1006"]), "a fault in the game's handler is logged once, with the event's name");
	expect(t.Hub.proto.pressNative.call(w.hub, null, "Accept") === false && t.Hub.proto.pressNative.call(w.hub, w.modal, "") === false, "no screen or no event: nothing is sent");
});

scenario("under the rename card no panel takes a press, and no press reaches the game", () => {
	const t = loadRename();
	const w = renameWorld(t);
	const other = screen.build(t.Box, null, [t.kit]);
	new screen.Sprite().addChild(other);
	other.boxW = 300; other.boxH = 200; other.x = 30; other.y = 30;
	// The builder's other panels, none of them under the pointer.
	for (const name of ["cluster", "browser", "colors", "credits", "card", "flight", "hints", "stats"]) w.hub[name] = Object.assign(w.hub[name] || {}, { visible: false, contains2: () => false });
	w.hub.power = other;
	const boxAt = (x, y) => t.Hub.proto.boxAt.call(w.hub, x, y);
	const hot = () => t.Hub.proto.hotText.call(w.hub);
	w.hub.localToGlobal = (p) => p;
	expect(boxAt(100, 100) === other && hot() !== "all" && hot() !== "none", "before the game asks: a panel takes its press and only the panels' rectangles are held");
	const hovers = [];
	other.onHover = (x, y) => hovers.push([x, y]);
	w.hub.hoverBox = other;
	w.hub.adapt();
	w.hub.dirty.Rename = true;
	w.hub.adapt();
	t.Hub.proto.placeRename.call(w.hub, VIEW, 1);
	expect(Math.abs(w.c.x + w.c.boxW / 2 - 960) < 0.01 && Math.abs(w.c.y + w.c.boxH / 2 - 540) < 0.01, "the card is placed in the middle of the screen");
	const sheet = w.c.graphics.shapes()[0];
	expect(Math.abs(w.c.x + sheet.x) < 0.01 && Math.abs(w.c.y + sheet.y) < 0.01 && sheet.w === 1920 && sheet.h === 1080, "from there its sheet covers the whole screen");
	expect(boxAt(960, 540) === w.c, "a press on the card is the card's");
	expect(same(hovers, [[-1, -1]]) && w.hub.hoverBox === null, "the panel the pointer rested on was told the pointer left when the card came up, once");
	expect(boxAt(100, 100) === null, "a press on a panel behind it is nobody's");
	expect(hot() === "all", "the plugin is told to hold every press, so none reaches the ship or the game's field");
	expect(t.Hub.proto.capturing.call(w.hub) === false, "keys are not held with them");
	t.Hub.proto.placeRename.call(w.hub, VIEW, 1.2);
	expect(w.c.scaleX === 1.2 && Math.abs(w.c.x + w.c.boxW * 1.2 / 2 - 960) < 0.01, "the UI scale is applied and the card stays in the middle");
	// The plugin's callback is down: the game's own screen is uncovered and takes its presses itself.
	w.hub.callbackHeld = true;
	expect(hot() !== "all" && boxAt(100, 100) === other, "while the plugin's callback is down the card holds nothing");
	w.hub.callbackHeld = false;
	w.modal.visible = false;
	w.hub.adapt();
	expect(boxAt(100, 100) === other && hot() !== "all", "the game closes its screen: the panels take presses again");
	const before = w.c.x;
	t.Hub.proto.placeRename.call(w.hub, { x: 0, y: 0, width: 1280, height: 720 }, 1);
	expect(w.c.x === before, "a hidden card is not placed");
});

scenario("a rename card that fails to draw goes back to the game for the rest of the visit", () => {
	const t = loadRename();
	const w = renameWorld(t);
	w.c.paintCard = () => { const e = new Error("x"); e.errorID = 1009; throw e; };
	w.hub.adapt();
	expect(w.notes.includes("RENAME fault 1009") && w.c.visible === false && w.modal.listening().length === 0, "the fault is logged once, the card is hidden and stops listening");
	w.hub.adapt();
	expect(w.hub.vis.Rename === false && w.covers.ShipRename_mc === false && w.notes.includes("RENAME vanilla why=fault"), "the game's own screen is uncovered, with the reason");
	w.notes.length = 0;
	w.hub.adapt();
	expect(w.notes.length === 0, "and nothing more is logged");
});

scenario("Hide all leaves the rename card up, and Probe=1 logs counts only", () => {
	const t = loadRename();
	const w = renameWorld(t);
	w.hub.adapt();
	w.hub.hideAll = true;
	w.hub.dirty.Rename = true;
	w.hub.adapt();
	expect(w.c.visible === true && hitsOf(w.c, "press").length === 3 && w.covers.ShipRename_mc === true, "Hide all: the question the game asks stays on the screen, in Horizon's look");
	const p = renameWorld(t);
	p.hub.debugOn = true;
	p.hub.adapt();
	p.modal.ProcessUserEvent("Rename", false);
	p.hub.adapt();
	t.Hub.proto.act.call(p.hub, p.c, "press", "Accept");
	const lines = p.notes.filter((n) => n.indexOf("RENAME") === 0 || n.indexOf("NATIVE") === 0);
	expect(lines[0] === "RENAME styled" && lines[1] === "RENAME clips screen=FullscreenBG_mc,Header_mc,ShipName_mc,ButtonBar_mc", "Probe=1 lists the game screen's clip names");
	expect(lines[2] === "RENAME drawn edit=0 len=9 hits=4" && lines[3] === "RENAME drawn edit=1 len=9 hits=4", "one line of counts per paint (" + lines[2] + " / " + lines[3] + ")");
	expect(lines[4] === "NATIVE event Accept" && lines.length === 5, "and the name of an event a press handed to the game");
	expect(!p.notes.some((n) => /Test Ship/i.test(n)), "the ship's name is in no line");
});

scenario("on the hangar page the page stays Horizon's under Horizon's rename card, and goes back to the game under the game's", () => {
	const t = loadRename();
	const w = renameWorld(t, true);
	w.hub.adapt();
	expect(w.hub.vis.Hangar === true && w.h.visible === true && w.hub.vis.Rename === true && w.c.visible === true, "both are Horizon's: the page and the card over it");
	expect(w.covers.HangarInfoPanel_mc === true && w.covers.ShipRename_mc === true, "the game's page and its rename screen are both covered");
	expect(w.notes.includes("HANGAR styled") && w.notes.includes("RENAME styled") && !w.notes.some((n) => n.indexOf("vanilla") >= 0), "and the log says so");
	t.Hub.proto.placeRename.call(w.hub, VIEW, 1);
	w.h.nameBox.x = 33; w.h.nameBox.y = 38;
	expect(w.h.nameBox.visible === true && w.h.nameBox.contains2(40, 45) && t.Hub.proto.boxAt.call(w.hub, 40, 45) === null, "the page's cards take no press under the card");
	// The game's screen lacks what the card reads: the two are the game's own, as before.
	const x = renameWorld(t, true);
	delete x.modal.ShipName_mc.Text_mc;
	x.hub.adapt();
	expect(x.hub.vis.Rename === false && x.hub.vis.Hangar === false && x.h.visible === false, "a rename screen Horizon cannot draw: neither the card nor the page is drawn");
	expect(x.covers.ShipRename_mc === false && x.covers.HangarInfoPanel_mc === false, "nothing of the game is covered");
	expect(x.notes.includes("RENAME vanilla why=clip:Text_mc") && x.notes.includes("HANGAR vanilla why=page:ShipRename_mc"), "and both lines say why");
	// The game closes its screen: the page is Horizon's again.
	x.modal.visible = false;
	x.hub.adapt();
	expect(x.hub.vis.Hangar === true && x.notes.includes("HANGAR styled"), "after the game closes its screen the page is drawn again");
});

scenario("when Horizon stands down the rename card goes with the panels", () => {
	const t = loadRename();
	const w = renameWorld(t);
	w.hub.adapt();
	const covers = [];
	w.hub.cover = (name, on) => { covers.push(name + ":" + on); };
	w.hub.layer = new screen.Sprite();
	w.hub.notice = screen.build(t.Box, null, [t.kit]);
	w.hub.layer.addChild(w.c);
	w.hub.paintStepAside = () => {};
	w.hub.stoodDown = false;
	t.Hub.proto.standDown.call(w.hub);
	expect(covers.includes("ShipRename_mc:false"), "the game's rename screen is uncovered with every other game clip");
	expect(w.c.visible === false && w.c.hits.length === 0 && w.modal.listening().length === 0, "the card is emptied, hidden and stops listening");
	expect(t.Hub.proto.renameUp.call(w.hub) === false, "and holds no press");
});

// ---- 10. the exit question -------------------------------------------------------------------

// The card's class, on top of the page's classes.
function loadExit(large) {
	const t = load(large);
	t.Exit = harness.loadClass(path.join(asDir, "HsbExit.as"), t.env);
	return t;
}

const EXIT_KEYS = { Accept: "E", Exit: "R", Cancel: "Esc" };

// Purpose: the game's exit question on the toy document. The message fields hold the
//    words the game already translated. ProcessUserEvent records the press and the
//    release and does not save or leave: that is the game's button, and the test
//    checks only that the card asked it.
function toyExit(host, message) {
	const modal = host.ExitConfirmation_mc;
	modal.visible = true;
	const msg = message || {};
	modal.Header_mc = { name: "Header_mc", text_tf: { text: msg.title != null ? msg.title : "CONFIRM" } };
	modal.Content_mc = {
		name: "Content_mc",
		ExitConfirmMessage_mc: {
			name: "ExitConfirmMessage_mc",
			Header_mc: { name: "Header_mc", text_tf: { text: msg.head != null ? msg.head : "Unsaved changes" } },
			Body_mc: { name: "Body_mc", text_tf: { text: msg.body != null ? msg.body : "Save the ship before leaving?" } },
		},
		ButtonBar_mc: { name: "ButtonBar_mc" },
	};
	modal.FullscreenBG_mc = { name: "FullscreenBG_mc" };
	const kids = [modal.FullscreenBG_mc, modal.Header_mc, modal.Content_mc];
	modal.numChildren = kids.length;
	modal.getChildAt = (i) => kids[i];
	modal.events = [];
	modal.ProcessUserEvent = (ev, pressed) => {
		modal.events.push(ev + (pressed ? ":down" : ":up"));
		return true;
	};
	return modal;
}

function exitCard(t, message, data, keys) {
	const host = toyGame();
	const modal = toyExit(host, message);
	const calls = [];
	const hub = {
		keyName: (ev) => (keys || EXIT_KEYS)[ev] || "",
		hostClip: () => host,
		dExit: data || { uType: 0, sHeaderText: "", sBodyText: "" },
		pressNative: (clip, ev) => {
			if (!clip || typeof clip.ProcessUserEvent !== "function") return false;
			calls.push("press:" + ev);
			clip.ProcessUserEvent(ev, true);
			clip.ProcessUserEvent(ev, false);
			return true;
		},
		mark: (key) => calls.push("mark:" + key),
	};
	const c = screen.build(t.Box, t.Exit, [t.kit, hub]);
	new screen.Sprite().addChild(c);
	return { c, hub, host, modal, calls };
}

function shownExit(t, message, data, keys) {
	const r = exitCard(t, message, data, keys);
	r.c.show(true);
	r.c.paintCard(VIEW.width, VIEW.height);
	return r;
}

function exitWorld(t, onHangar, data) {
	const w = hubWith(t);
	if (!onHangar) {
		w.host.HangarInfoPanel_mc.visible = false;
		w.host.PowerAllocation_mc.visible = true;
	}
	w.modal = toyExit(w.host, data && data.message);
	w.hub.dExit = { uType: data && data.uType != null ? data.uType : 0, sHeaderText: "Unsaved changes", sBodyText: "Save the ship before leaving?" };
	w.hub.keyName = (ev) => EXIT_KEYS[ev] || KEYS[ev] || "";
	w.hub.viewRect = () => VIEW;
	w.hub.uiScale = 1;
	w.hub.pops = [];
	w.hub.dueLater = [];
	w.hub.textOwner = null;
	w.hub.arrange = null;
	w.hub.browserKeys = () => false;
	w.hub.heldEvents = {};
	w.hub.exitWhy = "-";
	w.hub.exitFault = false;
	const c = screen.build(t.Box, t.Exit, [t.kit, w.hub]);
	new screen.Sprite().addChild(c);
	w.hub.exit = c;
	w.c = c;
	return w;
}

const exitLines = (w) => w.notes.filter((n) => n.indexOf("EXIT") === 0);

scenario("the exit card's gate passes with the message fields, the call and a message type", () => {
	const t = loadExit();
	const gate = t.Exit.statics.gate;
	const fresh = () => toyExit(toyGame(), {});
	const data = { uType: 0 };
	expect(gate(fresh(), data) === "", "everything is there: the card may be drawn");
	const cases = [
		["no question", () => null, "clip:ExitConfirmation_mc"],
		["no header", () => { const m = fresh(); delete m.Header_mc; return m; }, "clip:Header_mc"],
		["no message", () => { const m = fresh(); delete m.Content_mc.ExitConfirmMessage_mc; return m; }, "clip:ExitConfirmMessage_mc"],
		["no message body", () => { const m = fresh(); delete m.Content_mc.ExitConfirmMessage_mc.Body_mc; return m; }, "clip:Body_mc"],
		["a field without text", () => { const m = fresh(); delete m.Header_mc.text_tf.text; return m; }, "field:text"],
		["a question that takes no user event", () => { const m = fresh(); delete m.ProcessUserEvent; return m; }, "call:ProcessUserEvent"],
	];
	for (const [what, make, word] of cases) expect(gate(make(), data) === word, what + ": " + word);
	expect(gate(fresh(), null) === "data", "no feed: data");
	expect(gate(fresh(), {}) === "data:uType", "a feed with no message type: data:uType");
	expect(gate(fresh(), { uType: 2 }) === "", "an error is still a message type");
});

scenario("the card reads the game's message and offers Accept only when the game does", () => {
	const t = loadExit();
	const state = t.Exit.statics.state;
	const modal = toyExit(toyGame(), { title: "QUITTER", head: "Modifications non enregistrees", body: "Enregistrer avant de quitter?" });
	expect(same(state(modal, { uType: 0, sHeaderText: "$IGNORED", sBodyText: "$IGNORED" }), {
		kind: 0, save: true, title: "QUITTER", head: "Modifications non enregistrees", body: "Enregistrer avant de quitter?",
	}), "the game's own words win, and a nominal message keeps Accept");
	expect(state(modal, { uType: 1 }).save === true && state(modal, { uType: 2 }).save === false, "a warning keeps Accept; an error does not");
	expect(state(modal, { uType: 9 }).kind === 2 && state(modal, {}).kind === 2, "any other type, and a missing type, is the game's error case");
	modal.Content_mc.ExitConfirmMessage_mc.Body_mc.text_tf.text = "";
	expect(state(modal, { uType: 0, sBodyText: "$LeaveBody" }).body === "$LeaveBody", "an empty field falls back to the feed, which may still be a string key");
});

scenario("the exit card uses the builder's card, the flight-check message colors, and the game's words", () => {
	const t = loadExit();
	const r = shownExit(t, { title: "QUITTER", head: "Modifications", body: "Enregistrer?" }, { uType: 1 });
	const texts = words(r.c);
	expect(texts.includes("QUITTER") && texts.includes("Modifications") && texts.includes("Enregistrer?"), "the header and the message are the game's own words");
	expect(same(texts.filter((x) => ["ACCEPT", "CANCEL MODIFICATION", "BACK"].includes(x)), ["ACCEPT", "CANCEL MODIFICATION", "BACK"]), "the three choices, in the game's order, from the game's string keys");
	expect(same(hitsOf(r.c, "press").map((h) => h.data), ["Accept", "Exit", "Cancel"]), "each choice takes a press for the game's own user event");
	expect(same(texts.filter((x) => ["E", "R", "ESC"].includes(x.toUpperCase())).map((x) => x.toUpperCase()), ["E", "R", "ESC"]), "each with the key the game bound");
	const head = screen.textsOf(r.c).find((f) => f.text === "QUITTER");
	expect(head.format.color === t.kit.accent, "the header is the builder's accent");
	const msg = screen.textsOf(r.c).find((f) => f.text === "Modifications");
	expect(msg.format.color === t.Kit.statics.ORANGE, "a warning uses the flight-check orange");
	const own = r.c.graphics.shapes();
	expect(own[0].op === "rect" && own[0].fill.color === 0 && own[0].fill.alpha > 0 && own[0].fill.alpha < 1, "a translucent dark sheet is drawn first");
	const body = own.filter((s) => s.round && s.fill && s.fill.color === t.Kit.statics.FILL && s.x === 0 && s.y === 0);
	expect(body.length === 1 && body[0].w === r.c.boxW, "then the builder's rounded card");
	for (const f of screen.textsOf(r.c)) expect(f.x >= -8 && f.x + f.width <= r.c.boxW + 8 && f.y >= 0 && f.y + f.height <= r.c.boxH + 0.5, "\"" + f.text + "\" stays on the card");

	const realPut = t.kit.put;
	t.kit.put = function (field, text, size) {
		const map = { "$ExitConfirmHeader": "Quitter", "$ACCEPT": "Valider", "$CANCEL MODIFICATION": "Annuler la modification", "$BACK": "Retour", "$LeaveBody": "Parte ora" };
		return realPut.call(this, field, map[text] || text, size);
	};
	const translated = shownExit(t, { title: "", head: "", body: "" }, { uType: 0, sHeaderText: "", sBodyText: "$LeaveBody" });
	delete t.kit.put;
	const got = words(translated.c);
	expect(got.includes("QUITTER") && got.includes("VALIDER") && got.includes("ANNULER LA MODIFICATION") && got.includes("RETOUR") && got.includes("Parte ora"), "a game that knows the keys shows its own words (" + got.join(" | ") + ")");
	expect(!got.includes("EXIT") && !got.includes("ACCEPT") && !got.includes("BACK") && !got.includes("CANCEL MODIFICATION"), "and not the English fallback");

	const err = shownExit(t, { head: "Cannot save", body: "A part is missing." }, { uType: 2 });
	expect(same(hitsOf(err.c, "press").map((h) => h.data), ["Exit", "Cancel"]), "an error hides Accept, which the game has disabled");
	expect(screen.textsOf(err.c).find((f) => f.text === "Cannot save").format.color === t.Kit.statics.RED, "and the message is the flight-check red");
	expect(!words(err.c).includes("ACCEPT"), "Accept's label is not drawn");
});

scenario("a press hands the game its own user event and does not save or leave by itself", () => {
	const t = loadExit();
	const r = shownExit(t);
	for (const ev of ["Accept", "Exit", "Cancel"]) {
		r.modal.events = [];
		r.calls.length = 0;
		r.c.onAct("press", ev);
		expect(same(r.modal.events, [ev + ":down", ev + ":up"]) && same(r.calls, ["press:" + ev, "mark:Exit"]), ev + " is the press and the release of the game's own event");
	}
	expect(!r.calls.some((c) => c.indexOf("ShipEditor_") >= 0) && !r.modal.events.some((e) => e.indexOf("ShipEditor_") >= 0), "the card sends no exit event of its own");
});

scenario("the hub draws the exit card over the game's question and leaves a broken one to the game", () => {
	const t = loadExit();
	const w = exitWorld(t, false);
	w.hub.adapt();
	expect(w.hub.vis.Exit === true && w.c.visible === true && hitsOf(w.c, "press").length === 3, "the card is drawn with the three choices");
	expect(same(exitLines(w), ["EXIT styled"]), "one log line says so");
	expect(w.covers.ExitConfirmation_mc === true && w.modal.visible === true, "the game's question is covered and stays visible, so its keys still reach it");
	expect(!w.notes.some((n) => n.indexOf("Unsaved") >= 0 || n.indexOf("Save the ship") >= 0), "the message is not logged");
	const drawn = w.c.gfx;
	w.notes.length = 0;
	w.hub.adapt();
	expect(w.notes.length === 0 && w.c.gfx === drawn, "later passes log nothing and repaint nothing");
	w.hub.hideAll = true;
	w.hub.dirty.Exit = true;
	w.hub.adapt();
	expect(w.c.visible === true && hitsOf(w.c, "press").length === 3, "Hide all does not hide the game's question");
	expect(t.Hub.proto.capturing.call(w.hub) === false, "the card holds no key");
	w.hub.debugOn = false;
	w.hub.textOwner = null;
	w.hub.lastCancel = 0;
	w.hub.lastOk = 0;
	w.hub.lastTextEnd = -1000;
	w.hub.assignOn = false;
	w.hub.padAssignEvent = "";
	const took = t.Hub.proto.wantsEvent.call(w.hub, "Accept", true);
	expect(took === false, "Accept still belongs to the game's question");

	const broken = exitWorld(t, true);
	delete broken.modal.ProcessUserEvent;
	broken.hub.adapt();
	expect(broken.hub.vis.Exit === false && broken.c.visible === false && broken.covers.ExitConfirmation_mc === false, "a question Horizon cannot read stays the game's, uncovered");
	expect(broken.hub.vis.Hangar === false && broken.notes.includes("EXIT vanilla why=call:ProcessUserEvent") && broken.notes.includes("HANGAR vanilla why=page:ExitConfirmation_mc"), "and the hangar page yields to it, with both reasons");

	const styled = exitWorld(t, true, { uType: 2 });
	styled.hub.adapt();
	expect(styled.hub.vis.Hangar === true && styled.hub.vis.Exit === true && styled.c.visible === true, "a question Horizon draws sits on Horizon's hangar page");
	expect(same(hitsOf(styled.c, "press").map((h) => h.data), ["Exit", "Cancel"]), "the error type still hides Accept");
	expect(styled.covers.HangarInfoPanel_mc === true && styled.covers.ExitConfirmation_mc === true && styled.modal.visible === true, "the page and the question are covered, and the question stays visible");
});

scenario("when Horizon stands down the exit card goes with the panels", () => {
	const t = loadExit();
	const w = exitWorld(t, false);
	w.hub.adapt();
	const covers = [];
	w.hub.cover = (name, on) => { covers.push(name + ":" + on); };
	w.hub.layer = new screen.Sprite();
	w.hub.notice = screen.build(t.Box, null, [t.kit]);
	w.hub.layer.addChild(w.c);
	w.hub.paintStepAside = () => {};
	w.hub.stoodDown = false;
	t.Hub.proto.standDown.call(w.hub);
	expect(covers.includes("ExitConfirmation_mc:false"), "the game's question is uncovered with every other game clip");
	expect(w.c.visible === false && w.c.hits.length === 0, "the card is emptied and hidden");
	expect(t.Hub.proto.exitUp.call(w.hub) === false, "and holds no press");
});

console.log("");
if (failed > 0) {
	console.log("hangar_ui_test FAILED (" + failed + " of " + (failed + passed) + " checks)");
	process.exit(1);
}
console.log("hangar_ui_test passed (" + passed + " checks)");
