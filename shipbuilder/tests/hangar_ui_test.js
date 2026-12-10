// Purpose: tests for the hangar page (the first Ship Services screen). They run the movie's
//    own code (HsbHangar.as, HsbKit.as, HsbBox.as and the hangar wiring of
//    HorizonShipBuilder.as) under Node on a stand-in screen with a toy game.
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
//    5. the Probe=1 lines carry field and clip names only, never a value.
// Inputs: HSB_AS_DIR, the folder with the .as files (default: ../actionscript).
// Run: node shipbuilder/tests/hangar_ui_test.js
// Dependencies: lib/as_harness.js, lib/as_screen.js. Text is measured by a fixed rule
//    there, so these are layout rules, not pixel positions in the game. The toy game's
//    clip and field names are the ones the page expects. They were checked against the
//    scripts of the current movie; what the game sends is checked in game
//    (docs/mockups/ship_services_plan.md).
// Author: Moragar. Last modified: 2026-12-10.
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
	hub.browser = { setReadOnly: () => {}, tick: () => {}, invalidate: () => {}, endFind: () => {}, endKeys: () => {} };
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

console.log("");
if (failed > 0) {
	console.log("hangar_ui_test FAILED (" + failed + " of " + (failed + passed) + " checks)");
	process.exit(1);
}
console.log("hangar_ui_test passed (" + passed + " checks)");
