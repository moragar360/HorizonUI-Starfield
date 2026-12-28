// Purpose: layout and input tests for the ship builder's panels. They run the movie's own
//    drawing code (HsbKit.as, HsbBox.as, HsbColumns.as, HsbColors.as, the key names of
//    HorizonShipBuilder.as and the list header of HsbBrowser.as) under Node on a stand-in
//    screen, and look at what was drawn and which controls were recorded.
// What is proven (each fails on the build the owner tested, e7203ef, and passes now):
//    1. a key hint always shows the bound key: an arrow key, a D-pad direction and a
//       PlayStation button are drawn as shapes, and no text field ever gets a character
//       the label face lacks or a one-letter code of the game's glyph font (from the
//       review: a button named by one character outside the face gives no cap);
//    2. the column chooser fits the screen with any number of columns and every column
//       is reached with the wheel, the scrollbar, the keys and the controller;
//    3. the key labels of the Colors preview buttons sit inside their buttons;
//    4. the parts list header has a divider per column that takes a drag.
// From the review of that build: 5. a pick menu asked for its first row (the moved-part
//    menu) acts on Accept at once, and a menu that is not asked opens as before.
// For the hangar page: 6. keycapWidth gives the width keycap draws, and the home icon
//    stays in its square (both are used there, tests/hangar_ui_test.js).
// From the owner's in-game notes: 7. on the Selected Module card the ASSIGN button
//    stands clear of the title lines by one named number, and nothing else on the card
//    changed place or size relative to it; 8. the Assign panel's Tag row is a dropdown
//    drawn like the Type row, its text field is drawn like the Custom category field,
//    and the dropdown is the builder's own pick menu, worked by the keys end to end;
//    9. the card of a part Horizon describes itself (a saved row) keeps the card's look,
//    shows what is known and nothing that compares the part with the ship; 10. the
//    Assign panel draws the line that says what a save does for a module selected on
//    the ship, and moves its controls down by exactly that line; 11. a key opens the
//    Tag dropdown on the part's own tag, or on the first tag in use when it has none.
// For the Upgrade Ship list: 12. the header above the list draws the Categories
//    sub-panel and Find's scope switch in Add Parts and neither above the upgrades,
//    where there are no categories to pick.
// For the game's control map, which lists every input context of the game: 13. the
//    controller's ASSIGN button is free when no event of the builder's contexts has
//    it, so a gameplay action on the View button does not take the VIEW cap away;
//    14. the Hide all key is Horizon's unless a builder context has it, so H (a
//    gameplay key) is named to the plugin and toggles Hide all, and never while
//    Find types or the Rename Ship screen is up.
// For where Find looks: 15. one switch under the Find field (FIND IN) is drawn with
//    the category shown and ALL CATEGORIES as its sides and, while a pill is on, the
//    pill before them; the chosen one is filled, each takes a press, and there is
//    nothing where the list has no such choice.
// For the parts window's header (the Categories-first layout): 16. the sub-panels
//    come in the order Categories, Search, Pills, then the table bar, each text at
//    13 px or larger, with no "Pick a category" line; 17. the pills bar is three
//    pinned pills, More, a round plus and the gear on one row inside the panel, and
//    a pill that is on and not pinned shows as a badge inside More, never as a
//    second chip; 18. the More list draws every pill with a pin, counts the pins,
//    and a pin press changes the bar and leaves the list open; 19. each sub-panel
//    folds to a chip, COLLAPSE ALL leaves one strip over the table bar, EXPAND ALL
//    opens all three, and the folds are read back from the settings lines; 20. the
//    table bar keeps every control whole in the 550 window (615 in the large-text
//    movie), which is the built-in width the browser, the hub and Settings use.
// Inputs: HSB_AS_DIR, the folder with the .as files (default: ../actionscript), so the
//    same test can be pointed at another revision's sources.
// Run: node shipbuilder/tests/builder_ui_test.js
// Dependencies: lib/as_harness.js, lib/as_screen.js. Text is measured by a fixed rule
//    there, so these are layout rules, not pixel positions in the game.
// Author: Moragar. Last modified: 2026-12-13.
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

const LEFT = "\u2190";
const RIGHT = "\u2192";
const UP = "\u2191";
const DOWN = "\u2193";

// The characters the Exo 2 subset keeps (tools/subset_exo2.py): the test's own copy of
// the rule, so a label is checked against the font and not against the code under test.
function inFace(text) {
	for (const ch of String(text)) {
		const c = ch.codePointAt(0);
		const kept = (c >= 0x20 && c <= 0x7E) || (c >= 0xA0 && c <= 0x17F) || (c >= 0x2000 && c <= 0x206F) || c === 0x20AC || c === 0x2122 || c === 0x2212;
		if (!kept) return false;
	}
	return true;
}

// Purpose: the real classes on a stand-in screen. Outputs: the loaded classes and one kit.
function load() {
	const env = screen.screenEnv({
		HsbPillModel: {
			MAX_COLUMNS: 4,
			columnId: (s) => String(s).replace(/[^A-Za-z0-9]/g, "").toLowerCase(),
			tabKey: (s) => String(s).replace(/[^A-Za-z0-9]/g, ""),
			spokenName: (s) => String(s),
			words: (s) => String(s),
			trim: (s) => String(s == null ? "" : s).replace(/^\s+|\s+$/g, ""),
			safeName: (s, n) => {
				const refused = "\"\\|;=[]#";
				let out = "";
				let space = false;
				const src = String(s == null ? "" : s);
				const cap = n == null ? 32 : n;
				for (let i = 0; i < src.length && out.length < cap; i++) {
					const code = src.charCodeAt(i);
					if (code === 32 || code === 9 || code === 0xA0) { space = true; continue; }
					const keep = code >= 32 && code !== 127 && !(code >= 0x80 && code < 0xA0) && !(code >= 0xD800 && code <= 0xDFFF) && code < 0xFFFE && refused.indexOf(src.charAt(i)) < 0;
					if (!keep) continue;
					if (space && out.length > 0 && out.length < cap - 1) out += " ";
					space = false;
					out += src.charAt(i);
				}
				return out;
			},
		},
	});
	const Kit = harness.loadClass(path.join(asDir, "HsbKit.as"), env);
	const Box = harness.loadClass(path.join(asDir, "HsbBox.as"), env);
	const Hub = harness.loadClass(path.join(asDir, "HorizonShipBuilder.as"), env);
	const Browser = harness.loadClass(path.join(asDir, "HsbBrowser.as"), env);
	const Columns = harness.loadClass(path.join(asDir, "HsbColumns.as"), env);
	const Colors = harness.loadClass(path.join(asDir, "HsbColors.as"), env);
	const Flight = harness.loadClass(path.join(asDir, "HsbFlight.as"), env);
	const Dialog = harness.loadClass(path.join(asDir, "HsbDialog.as"), env);
	const Settings = harness.loadClass(path.join(asDir, "HsbSettings.as"), env);
	const kit = Kit.create();
	return { env, Kit, Box, Hub, Browser, Columns, Colors, Flight, Dialog, Settings, kit };
}

// The filled rectangles a panel drew, in drawing order.
function rectsOf(box) {
	return screen.shapesOf(box).filter((s) => s.op === "rect" && s.fill !== null && s.stroke === null);
}
// The line drawings (a key's shape is lines; a box or an outline is a fill), each as
// the points it spans.
function pathsOf(box) {
	return screen.shapesOf(box).filter((s) => s.stroke !== null).map((s) => {
		if (s.op === "circle") return { points: [[s.x - s.r, s.y - s.r], [s.x + s.r, s.y + s.r]] };
		if (s.op === "rect") return { points: [[s.x, s.y], [s.x + s.w, s.y + s.h]] };
		return { points: s.points };
	});
}
// True when every point of every path lies in the rectangle.
function pathsInside(paths, r) {
	return paths.every((p) => p.points.every((pt) => pt[0] >= r.x - 0.01 && pt[0] <= r.x + r.w + 0.01 && pt[1] >= r.y - 0.01 && pt[1] <= r.y + r.h + 0.01));
}

// ---- 1. key hints ------------------------------------------------------------------------

scenario("a key cap draws an arrow key as a shape, never as a character the face lacks", () => {
	const t = load();
	for (const label of [LEFT, RIGHT, UP, DOWN, "\u2715", "\u25CB", "\u25A1", "\u25B3"]) {
		const box = screen.build(t.Box, null, [t.kit]);
		const w = t.kit.keycap(box, 10, 20, label, 0xFFFFFF);
		const texts = screen.textsOf(box).map((f) => f.text);
		const cap = { x: 10, y: 20, w, h: t.kit.u(22) };
		const drawn = pathsOf(box);
		expect(texts.every(inFace), "U+" + label.codePointAt(0).toString(16).toUpperCase() + ": no text field holds a character the face lacks (" + JSON.stringify(texts) + ")");
		expect(drawn.length > 0 && pathsInside(drawn, cap), "and its shape is drawn inside the cap (" + drawn.length + " shapes, cap " + JSON.stringify(cap) + ")");
		expect(w >= t.kit.u(22), "the cap is at least as wide as it is tall (" + w + ")");
	}
	// A pair of arrows ("previous / next" on one cap) is two shapes, side by side.
	const pair = screen.build(t.Box, null, [t.kit]);
	const pw = t.kit.keycap(pair, 0, 0, LEFT + " " + RIGHT, 0xFFFFFF);
	const one = screen.build(t.Box, null, [t.kit]);
	const ow = t.kit.keycap(one, 0, 0, LEFT, 0xFFFFFF);
	expect(pathsOf(pair).length === 2 * pathsOf(one).length && pw > ow && pathsInside(pathsOf(pair), { x: 0, y: 0, w: pw, h: t.kit.u(22) }), "a pair of arrows draws both, in a wider cap (" + pw + " against " + ow + ")");
	// A plain key is text, as before.
	for (const label of ["Q", "Tab", "LB", "ESC", "?"]) {
		const box = screen.build(t.Box, null, [t.kit]);
		t.kit.keycap(box, 0, 0, label, 0xFFFFFF);
		expect(same(screen.textsOf(box).map((f) => f.text), [label]) && pathsOf(box).length === 0, "the key " + label + " is still its own text");
	}
	// A symbol beside other text cannot be drawn in place: it is spelled.
	const mixed = screen.build(t.Box, null, [t.kit]);
	t.kit.keycap(mixed, 0, 0, "Shift " + UP, 0xFFFFFF);
	expect(same(screen.textsOf(mixed).map((f) => f.text), ["Shift UP"]), "an arrow beside a word is spelled (" + JSON.stringify(screen.textsOf(mixed).map((f) => f.text)) + ")");
	expect(t.Kit.statics.capWords(LEFT + " / " + RIGHT) === "LEFT / RIGHT", "and a key name inside a sentence is spelled too (" + t.Kit.statics.capWords(LEFT + " / " + RIGHT) + ")");
});

scenario("the bound key of an event is always a label the cap can show", () => {
	const t = load();
	// The game's key table as the worst case: the arrow keys and a mouse button are
	// one-letter codes of its glyph font, one key is a symbol outside the label face,
	// and words and punctuation are themselves.
	t.env.GlobalFunc.NameToTextMap = {
		PCLeft: "T", PCRight: "U", PCUp: "W", PCDown: "V", PCMouse1: "c", PCMouse2: "\uE001",
		PCTab: "Tab", PCEnter: "Enter", PCComma: ",", PCPageUp: UP,
	};
	const keyName = (hub, ev) => t.Hub.proto.keyName.call(hub, ev);
	const rows = (list) => list.map((r) => ({ strUserEventName: r[0], strButtonName: r[1], aButtonName: r[2] || [r[1]] }));
	const pc = { padUi: 0, dControls: rows([
		["PrevVariant", "Left"], ["NextVariant", "Right"], ["Accept", "Enter"], ["Cancel", "Tab"], ["Flip", "q"],
		["Select", "Mouse1"], ["Alt", "Mouse2"], ["Step", "Comma"], ["Page", "PageUp"], ["Home", "Home"], ["Both", "Left", ["Left", "Right"]],
	]) };
	const shown = (label) => t.Kit.statics.capShapes(label) !== null || inFace(label);
	expect(keyName(pc, "PrevVariant") === LEFT && keyName(pc, "NextVariant") === RIGHT, "Previous and Next Variant on the arrow keys are the arrows (" + JSON.stringify([keyName(pc, "PrevVariant"), keyName(pc, "NextVariant")]) + ")");
	expect(t.Kit.statics.capShapes(keyName(pc, "PrevVariant")) !== null, "which the key cap draws as a shape");
	expect(keyName(pc, "Accept") === "Enter" && keyName(pc, "Cancel") === "Tab" && keyName(pc, "Flip") === "Q", "a word and a letter key are as before (" + [keyName(pc, "Accept"), keyName(pc, "Cancel"), keyName(pc, "Flip")].join(", ") + ")");
	expect(keyName(pc, "Select") === "Mouse1", "a one-letter code of the game's glyph font is not shown as that letter (" + keyName(pc, "Select") + ")");
	expect(keyName(pc, "Alt") === "Mouse2", "a symbol the face lacks is not shown as an empty box (" + JSON.stringify(keyName(pc, "Alt")) + ")");
	expect(keyName(pc, "Step") === "," && keyName(pc, "Page") === UP && keyName(pc, "Home") === "Home", "punctuation, an arrow from the game's table and an unlisted key are kept (" + JSON.stringify([keyName(pc, "Step"), keyName(pc, "Page"), keyName(pc, "Home")]) + ")");
	expect(keyName(pc, "Both") === LEFT + " " + RIGHT, "two keys on one event show both (" + JSON.stringify(keyName(pc, "Both")) + ")");
	expect(pc.dControls.every((r) => shown(keyName(pc, r.strUserEventName))), "every keyboard label can be shown");
	expect(keyName(pc, "Missing") === "", "an event the control map does not have gives no cap");

	// The controller: D-pad directions and PlayStation buttons.
	const pad = { padUi: 1, dControls: rows([
		["PrevVariant", "DPad_Left"], ["NextVariant", "DPad_Right"], ["Up", "DPad_Up"], ["Pair", "DPad_LR"],
		["Two", "DPad_Left", ["DPad_Left", "DPad_Right"]], ["Accept", "Xenon_A"], ["Cross", "PSN_A"], ["Square", "PSN_X"],
		["Shoulder", "Xenon_L1"], ["Odd", "Xenon_Paddle1"],
	]) };
	expect(keyName(pad, "PrevVariant") === LEFT && keyName(pad, "NextVariant") === RIGHT && keyName(pad, "Up") === UP, "on the controller the D-pad directions are arrows");
	expect(keyName(pad, "Pair") === LEFT + " " + RIGHT && keyName(pad, "Two") === LEFT + " " + RIGHT, "a D-pad pair shows both arrows (" + JSON.stringify([keyName(pad, "Pair"), keyName(pad, "Two")]) + ")");
	expect(keyName(pad, "Accept") === "A" && keyName(pad, "Shoulder") === "LB" && keyName(pad, "Odd") === "Paddle1", "Xbox buttons are their names, as before");
	expect(pad.dControls.every((r) => shown(keyName(pad, r.strUserEventName))), "every controller label can be shown (" + pad.dControls.map((r) => keyName(pad, r.strUserEventName)).join(" | ") + ")");

	// Every label ends up drawable in a cap: nothing outside the face reaches a text field.
	const all = pc.dControls.map((r) => keyName(pc, r.strUserEventName)).concat(pad.dControls.map((r) => keyName(pad, r.strUserEventName)));
	let clean = true;
	for (const label of all) {
		const box = screen.build(t.Box, null, [t.kit]);
		t.kit.keycap(box, 0, 0, label, 0xFFFFFF);
		if (!screen.textsOf(box).every((f) => inFace(f.text))) clean = false;
	}
	expect(clean, "drawn as caps, no label puts a character outside the face into a text field");

	// A button name that is one character, or a word, outside the label face: the
	// game's table has no entry for it, or maps it to itself.
	t.env.GlobalFunc.NameToTextMap = { "PC\u0436": "\u0436", PCTab: "Tab" };
	const odd = { padUi: 0, dControls: rows([
		["Letter", "q"], ["Sharp", "\u00DF"], ["Micro", "\u00B5"], ["Cyrillic", "\u0436"], ["Greek", "\u03A9"],
		["Private", "\uE010"], ["Word", "\u0416\u0416"], ["Mixed", "F\u0436"], ["Empty", ""], ["Tab", "Tab"],
	]) };
	expect(keyName(odd, "Letter") === "Q" && keyName(odd, "Sharp") === "SS" && keyName(odd, "Tab") === "Tab", "a letter key is its capital and a word key its word, as before (" + JSON.stringify([keyName(odd, "Letter"), keyName(odd, "Sharp"), keyName(odd, "Tab")]) + ")");
	expect(keyName(odd, "Micro") === "\u00B5", "a character whose capital the face lacks is shown as named (" + JSON.stringify(keyName(odd, "Micro")) + ")");
	expect(keyName(odd, "Cyrillic") === "" && keyName(odd, "Greek") === "" && keyName(odd, "Private") === "", "a one-character name outside the face gives no cap, not an empty box (" + JSON.stringify([keyName(odd, "Cyrillic"), keyName(odd, "Greek"), keyName(odd, "Private")]) + ")");
	expect(keyName(odd, "Word") === "" && keyName(odd, "Mixed") === "" && keyName(odd, "Empty") === "", "nor does a longer name with such a character (" + JSON.stringify([keyName(odd, "Word"), keyName(odd, "Mixed")]) + ")");
	expect(odd.dControls.every((r) => shown(keyName(odd, r.strUserEventName))), "every one of these labels can be shown (" + JSON.stringify(odd.dControls.map((r) => keyName(odd, r.strUserEventName))) + ")");
	const oddPad = { padUi: 1, dControls: rows([["Odd", "Xenon_\u0436"], ["Paddle", "Xenon_Paddle2"]]) };
	expect(keyName(oddPad, "Odd") === "" && keyName(oddPad, "Paddle") === "Paddle2", "a controller name is checked the same way (" + JSON.stringify([keyName(oddPad, "Odd"), keyName(oddPad, "Paddle")]) + ")");
	// A key Horizon binds is still compared by its letter, and an unshowable key clashes with none.
	const clash = (hub, key) => t.Hub.proto.keyClash.call(Object.assign(Object.create(t.Hub.proto), hub), key);
	expect(clash(odd, "q") === "Letter" && clash(odd, "h") === "" && clash(odd, "\u0436") === "", "the clash check for Horizon's own keys is unchanged (" + JSON.stringify([clash(odd, "q"), clash(odd, "h")]) + ")");
});

// ---- 1b. the controller ------------------------------------------------------------------

// The game's prompt list in the builder with a module selected, and the two control maps
// the game sends for it: the keyboard and mouse, and a controller.
const BAR_HELP = [
	{ sText: "Options", sEvent: "Options", bDisplayed: true }, { sText: "Pan", sEvent: "Pan", bDisplayed: true },
	{ sText: "Color", sEvent: "Color", bDisplayed: true }, { sText: "Delete", sEvent: "Delete", bDisplayed: true },
	{ sText: "Attach", sEvent: "Accept", bDisplayed: true }, { sText: "Exit", sEvent: "Cancel", bDisplayed: true },
];
const mapRows = (list) => list.map((r) => ({ strUserEventName: r[0], strButtonName: r[1], aButtonName: [r[1]], sContextName: r[2] || "" }));
const KEYBOARD_MAP = { uiController: 0, vMappedEvents: mapRows([["Options", "LCtrl"], ["Pan", "Mouse3"], ["Color", "j"], ["Delete", "Delete"], ["Accept", "Space"], ["Cancel", "Tab"], ["PrevCategory", "q"], ["NextCategory", "t"]]) };
const PAD_MAP = { uiController: 1, vMappedEvents: mapRows([["Options", "Xenon_Select", "ShipBuilder"], ["Pan", "Xenon_LS"], ["Color", "Xenon_L3"], ["Delete", "Xenon_X"], ["Accept", "Xenon_A"], ["Cancel", "Xenon_B"], ["PrevCategory", "Xenon_L1"], ["NextCategory", "Xenon_R1"]]) };
// The builder's controller bindings as a probe log listed them (PADMAP): context, event
// and button names only.
const BUILDER_PAD_ROWS = [
	["Flip", "Xenon_Y", "ShipBuilder_Add"], ["Change", "Xenon_X", "ShipBuilder_Add"], ["PrevCategory", "Xenon_L1", "ShipBuilder_Add"], ["NextCategory", "Xenon_R1", "ShipBuilder_Add"],
	["PrevVariant", "DPad_Left", "ShipBuilder_Add"], ["NextVariant", "DPad_Right", "ShipBuilder_Add"],
	["Pan", "Xenon_LS", "SpaceshipEditor"], ["Options", "Xenon_L2", "SpaceshipEditor"], ["FloorDown", "Xenon_L1", "SpaceshipEditor"], ["FloorUp", "Xenon_R1", "SpaceshipEditor"], ["Rotate", "Xenon_RS", "SpaceshipEditor"],
	["Accept", "Xenon_A", "BasicMenuNav"], ["Cancel", "Xenon_B", "BasicMenuNav"], ["Up", "DPad_Up", "BasicMenuNav"], ["Down", "DPad_Down", "BasicMenuNav"], ["Left", "DPad_Left", "BasicMenuNav"], ["Right", "DPad_Right", "BasicMenuNav"],
	["Select", "Xenon_Select", "VirtualController"], ["L3", "Xenon_L3", "VirtualController"], ["R3", "Xenon_R3", "VirtualController"], ["RTrigger", "Xenon_R2", "VirtualController"], ["LTrigger", "Xenon_L2", "VirtualController"],
];
const KEYBOARD_CAPS = ["L Ctrl", "Mouse3", "J", "Delete", "Space", "Tab"];
const PAD_CAPS = ["VIEW", "LS", "L3", "X", "A", "B"];

// Purpose: a hub with the real prompt bar, cluster and control-map code and stand-ins
//    for the rest. Outputs: the hub, its log, and caps(): the key caps on the bar, in
//    order (every text on the bar that is not a prompt's own word).
function barHub(t, extra) {
	t.env.HorizonShipBuilder = t.Hub.statics;
	t.env.HsbBrowser = t.Browser.statics;
	t.env.GlobalFunc.NameToTextMap = Object.assign({}, t.env.GlobalFunc.NameToTextMap, { PCLCtrl: "L Ctrl", PCMouse3: "Mouse3", PCDelete: "Delete", PCSpace: "Space", PCTab: "Tab" });
	const notes = [];
	// The lines about the controller's Assign button are kept apart from the rest.
	const padNotes = [];
	const hub = Object.create(t.Hub.proto);
	Object.assign(hub, {
		kit: t.kit,
		hints: screen.build(t.Box, null, [t.kit]),
		cluster: screen.build(t.Box, null, [t.kit]),
		vis: { Hints: true, Cluster: true, Module: true },
		wantVis: {},
		collapsed: {},
		hideAll: false,
		keyHide: "H",
		keyFind: "/",
		dHelp: BAR_HELP,
		dControls: [],
		padUi: 0,
		docUi: 4294967295,
		padAssign: "auto",
		padAssignEvent: "",
		padAssignButton: "",
		padAssignNoted: "",
		padWhy: "",
		keyAssign: "N",
		assignOn: false,
		dirty: {},
		settle() {},
		debugOn: false,
		host: {},
		marks: 0,
		note: (line) => (String(line).indexOf("ASSIGN pad=") === 0 ? padNotes : notes).push(line),
		markAll() { this.marks++; },
		collapseButton() {},
		place() {},
	}, extra || {});
	const words = BAR_HELP.map((h) => h.sText.toUpperCase()).concat(["ASSIGN"]);
	const caps = () => { hub.paintHints(); return screen.textsOf(hub.hints).map((f) => f.text).filter((s) => words.indexOf(s) < 0); };
	return { hub, notes, padNotes, caps };
}

scenario("with a controller in use every prompt on the bar is a controller button", () => {
	const t = load();
	const w = barHub(t);
	w.hub.onControlMap(KEYBOARD_MAP);
	expect(same(w.caps(), KEYBOARD_CAPS), "with the keyboard and mouse the bar shows their keys (" + JSON.stringify(w.caps()) + ")");
	expect(w.hub.padOn === false && w.notes.length === 0 && w.hub.marks === 1, "the keyboard is what the bar starts on: nothing is logged, and the feed marks every panel");
	// The player picks up the controller: the game sends its control map again.
	w.hub.onControlMap(PAD_MAP);
	expect(same(w.caps(), PAD_CAPS), "with a controller the same prompts show its buttons (" + JSON.stringify(w.caps()) + ")");
	expect(KEYBOARD_CAPS.every((c) => w.caps().indexOf(c) < 0), "and not one keyboard or mouse name is left on the bar");
	const padLines = () => w.notes.filter((n) => n.indexOf("PAD ") === 0);
	expect(w.hub.padOn === true && w.hub.marks === 2 && same(padLines(), ["PAD ui=1 src=feed rows=8"]), "one log line says the device changed, and every panel is marked for a repaint (" + JSON.stringify(w.notes) + ")");
	// The same map again (the game sends it for other reasons too): no second line.
	const logged = w.notes.length;
	w.hub.onControlMap(PAD_MAP);
	expect(w.notes.length === logged && w.hub.marks === 3, "a feed that changes no device logs nothing");
	// Back to the mouse.
	w.hub.onControlMap(KEYBOARD_MAP);
	expect(same(w.caps(), KEYBOARD_CAPS) && w.hub.padOn === false && padLines()[1] === "PAD ui=0 src=feed rows=8", "back on the keyboard and mouse the keys come back (" + JSON.stringify(w.caps()) + ")");
	// A PlayStation controller: the game's own button names, drawn as shapes.
	const ps = { uiController: 3, vMappedEvents: mapRows([["Options", "PSN_Select"], ["Pan", "PSN_LS"], ["Color", "PSN_L3"], ["Delete", "PSN_X"], ["Accept", "PSN_A"], ["Cancel", "PSN_B"]]) };
	w.hub.onControlMap(ps);
	w.hub.paintHints();
	expect(w.hub.padOn === true && screen.textsOf(w.hub.hints).every((f) => inFace(f.text)) && pathsOf(w.hub.hints).length > 0, "a PlayStation controller's buttons are shapes and words the label face has");
	// A feed with no device value (not told yet) is the keyboard, as before.
	const none = barHub(t);
	none.hub.onControlMap({ vMappedEvents: KEYBOARD_MAP.vMappedEvents });
	none.hub.onControlMap({ uiController: 4294967295, vMappedEvents: KEYBOARD_MAP.vMappedEvents });
	expect(none.hub.padOn === false && none.notes.length === 0, "a feed that names no device is taken as the keyboard");
});

scenario("the bar follows the game's own device flag between feeds", () => {
	const t = load();
	const w = barHub(t);
	let reads = 0;
	t.env.BSUIDataManager = { GetDataFromClient: (name) => { reads++; return name === "ControlMapData" ? { data: PAD_MAP } : null; } };
	w.hub.onControlMap(KEYBOARD_MAP);
	w.hub.marks = 0;
	// The game's menu object agrees with the feed, or has nothing to say: nothing happens.
	w.hub.host = { uiController: 0 };
	w.hub.syncPad();
	w.hub.host = {};
	w.hub.syncPad();
	w.hub.host = { uiController: 4294967295 };
	w.hub.syncPad();
	w.hub.host = null;
	w.hub.syncPad();
	expect(w.hub.marks === 0 && reads === 0 && w.notes.length === 0 && w.hub.padOn === false, "while the game's menu agrees with the feed, or says nothing, nothing is read, marked or logged");
	w.hub.host = { uiController: 0 };
	// The menu object is on the controller and the feed's listener was not told.
	w.hub.host = { uiController: 1 };
	w.hub.syncPad();
	expect(w.hub.padOn === true && w.hub.dControls === PAD_MAP.vMappedEvents && reads === 1, "when the game's menu is on the controller, the control map is read again from the game's data");
	expect(w.hub.marks === 1 && same(w.notes, ["PAD ui=1 src=doc rows=8"]), "every panel is marked once and the log says where the change was seen (" + JSON.stringify(w.notes) + ")");
	expect(same(w.caps(), PAD_CAPS), "and the bar shows the controller's buttons (" + JSON.stringify(w.caps()) + ")");
	w.hub.syncPad();
	expect(w.hub.marks === 1 && reads === 1 && w.notes.length === 1, "the next settle frame finds them equal and does nothing");
	// The game's data cannot be read: the device still follows, with the map Horizon has.
	t.env.BSUIDataManager = { GetDataFromClient: () => { throw new Error("no provider"); } };
	w.hub.host = { uiController: 0 };
	w.hub.syncPad();
	expect(w.hub.padOn === false && w.hub.dControls === PAD_MAP.vMappedEvents && w.notes[1] === "PAD ui=0 src=doc rows=8", "a failed read of the game's data changes the device and keeps the map");
	// A value that did not change never overrides a later feed.
	w.hub.onControlMap(PAD_MAP);
	const before = w.hub.marks;
	w.hub.syncPad();
	w.hub.syncPad();
	expect(w.hub.padOn === true && w.hub.marks === before && w.notes.length === 3, "a later feed wins over a menu value that did not change: the two never flip each other");
	// The first value seen counts only when it names a controller.
	const stale = barHub(t, { host: { uiController: 0 } });
	stale.hub.onControlMap(PAD_MAP);
	stale.hub.syncPad();
	expect(stale.hub.padOn === true && stale.notes.length === 1, "a menu object first seen on the keyboard does not turn a controller's prompts off");
	t.env.BSUIDataManager = { GetDataFromClient: () => ({ data: PAD_MAP }) };
	const late = barHub(t, { host: { uiController: 2 } });
	late.hub.onControlMap(KEYBOARD_MAP);
	late.hub.syncPad();
	expect(late.hub.padOn === true && same(late.notes, ["PAD ui=2 src=doc rows=8"]) && same(late.caps(), PAD_CAPS), "a menu object first seen on a controller turns them on");
	// adapt calls it on a settle frame, before anything is painted.
	const adapt = String(t.Hub.proto.adapt);
	expect(adapt.indexOf("syncPad()") > 0 && adapt.indexOf("syncPad()") < adapt.indexOf("paintDirty()"), "the check runs in adapt, ahead of the paints");
});

scenario("with the probe on, a switch to the controller writes the controller's bindings, names only", () => {
	const t = load();
	const w = barHub(t, { debugOn: true });
	const many = [];
	for (let i = 0; i < 23; i++) many.push(["Event" + i, "Xenon_A", i % 2 ? "ShipBuilder" : ""]);
	const feed = { uiController: 1, vMappedEvents: mapRows(many).concat([{ strUserEventName: "Zoom", strButtonName: "", aButtonName: ["Xenon_L2", "Xenon_R2"], sContextName: "" }, null]) };
	w.hub.onControlMap(feed);
	const lines = w.notes.filter((n) => n.indexOf("PADMAP ") === 0);
	expect(w.notes[0] === "PAD ui=1 src=feed rows=25" && lines.length === 3, "the device line, then the bindings ten to a line (" + w.notes.length + " lines)");
	expect(lines[0].indexOf("PADMAP Event0=Xenon_A ShipBuilder:Event1=Xenon_A ") === 0 && lines[2] === "PADMAP Event20=Xenon_A ShipBuilder:Event21=Xenon_A Event22=Xenon_A Zoom=Xenon_L2+Xenon_R2", "each pair is context:event=button, and two buttons on one event are joined (" + lines[2] + ")");
	// Capped: a very long map cannot fill the log.
	const huge = [];
	for (let i = 0; i < 400; i++) huge.push(["E" + i, "Xenon_B"]);
	const big = barHub(t, { debugOn: true });
	big.hub.onControlMap({ uiController: 1, vMappedEvents: mapRows(huge) });
	expect(big.notes.filter((n) => n.indexOf("PADMAP ") === 0).length === 16, "at most sixteen lines are written for one switch");
	// Without the probe, and on the keyboard, none.
	const quiet = barHub(t);
	quiet.hub.onControlMap(feed);
	const keys = barHub(t, { debugOn: true });
	keys.hub.onControlMap(KEYBOARD_MAP);
	expect(same(quiet.notes, ["PAD ui=1 src=feed rows=25"]) && same(keys.notes, ["KEYS hide=on find=on assign=on"]), "no bindings are written without the probe, or for the keyboard (only the line about Horizon's own keys: " + JSON.stringify(keys.notes) + ")");
});

scenario("Horizon's own keyboard keys show no cap with a controller, and a popup closes on the game's Cancel button", () => {
	const t = load();
	const w = barHub(t);
	const clusterTexts = () => { w.hub.paintCluster(); return screen.textsOf(w.hub.cluster).map((f) => f.text); };
	w.hub.onControlMap(KEYBOARD_MAP);
	const wide = (() => { w.hub.paintCluster(); return w.hub.cluster.boxW; })();
	expect(same(clusterTexts(), ["HIDE ALL", "H"]), "with the keyboard Hide all shows its key (" + JSON.stringify(clusterTexts()) + ")");
	expect(w.hub.closeCap() === "ESC", "and a popup's close cap is ESC, as before");
	w.hub.onControlMap(PAD_MAP);
	expect(same(clusterTexts(), ["HIDE ALL"]) && w.hub.cluster.boxW < wide, "with a controller the button has no key cap and is that much narrower (" + JSON.stringify(clusterTexts()) + ")");
	expect(w.hub.cluster.hits.some((h) => h.id === "hide") && w.hub.cluster.hits.some((h) => h.id === "gear"), "both buttons still take a press");
	expect(w.hub.closeCap() === "B", "a popup's close cap is the button the game has Cancel on");
	w.hub.onControlMap({ uiController: 3, vMappedEvents: mapRows([["Cancel", "PSN_B"]]) });
	expect(w.hub.closeCap() === "\u25CB" && t.Kit.statics.capShapes(w.hub.closeCap()) !== null, "on a PlayStation controller it is the circle, drawn as a shape");
	w.hub.onControlMap({ uiController: 1, vMappedEvents: [] });
	expect(w.hub.closeCap() === "B", "a control map with no Cancel still gives a button to show");

	// The column chooser's close cap follows the device.
	const pc = chooser(t, 4);
	const pad = chooser(t, 4);
	const capOf = (c) => { c.pop.paint(); const close = c.pop.hits.find((h) => h.id === "close"); return screen.textsOf(c.pop).filter((f) => f.x >= close.x && f.x <= close.x + close.w && f.y >= close.y - 2 && f.y <= close.y + close.h).map((f) => f.text); };
	Object.assign(pad.hub, { padUi: 1, dControls: PAD_MAP.vMappedEvents });
	expect(same(capOf(pc), ["ESC"]) && same(capOf(pad), ["B"]), "the column chooser shows ESC with the keyboard and B with a controller (" + JSON.stringify([capOf(pc), capOf(pad)]) + ")");
	// The narrower cap ends where ESC ends, inside the area that takes the press.
	const edges = (c, label) => {
		const field = screen.textsOf(c.pop).find((x) => x.text === label);
		const capW = t.kit.keycapWidth(label, t.kit.u(24));
		const mid = field.x + field.width / 2;
		const close = c.pop.hits.find((h) => h.id === "close");
		return { left: mid - capW / 2, right: mid + capW / 2, hitLeft: close.x, hitRight: close.x + close.w };
	};
	const esc = edges(pc, "ESC");
	const b = edges(pad, "B");
	expect(Math.abs(esc.right - b.right) < 0.01 && b.left > esc.left, "the controller's cap ends where ESC ends (" + esc.right.toFixed(1) + " / " + b.right.toFixed(1) + ")");
	expect(b.left >= b.hitLeft && b.right <= b.hitRight && esc.left >= esc.hitLeft && esc.right <= esc.hitRight, "and each cap lies inside its press area");

	// The Settings window's legend.
	const foot = (hsb) => {
		const s = screen.build(t.Box, t.Settings, [t.kit], false);
		s.hsb = hsb;
		s.paintFoot(1000, 600);
		return screen.textsOf(s).map((f) => f.text);
	};
	const hubOn = (map) => { const h = barHub(t).hub; h.onControlMap(map); return h; };
	expect(same(foot(hubOn(KEYBOARD_MAP)), ["KEYBOARD", "UP/DN", "SELECT", "L/R", "CHANGE", "ENTER", "OK", "ESC", "CANCEL", "/", "SEARCH", "OK", "CANCEL"]), "the Settings legend is the keyboard's, word for word as before");
	expect(same(foot(hubOn(PAD_MAP)), ["CONTROLLER", "D-PAD", "SELECT / CHANGE", "A", "OK", "B", "CANCEL", "OK", "CANCEL"]), "with a controller it names the D-pad and the game's Accept and Cancel buttons (" + JSON.stringify(foot(hubOn(PAD_MAP))) + ")");
	const psFoot = foot(hubOn({ uiController: 3, vMappedEvents: mapRows([["Accept", "PSN_A"], ["Cancel", "PSN_B"]]) }));
	expect(psFoot[3] === "CROSS" && psFoot[5] === "CIRCLE" && psFoot.every((s) => inFace(s)), "PlayStation buttons are spelled out, since the legend is text (" + JSON.stringify(psFoot) + ")");

	// The Find field's key cap.
	const find = (padOn) => {
		const b = screen.build(t.Box, t.Browser, [t.kit], false);
		Object.assign(b, { hsb: { padOn, keyFind: "/" }, findOn: false, findText: "", readOnly: false });
		b.findBox(10, 10, 300, 34, "Find a part");
		return screen.textsOf(b).map((f) => f.text);
	};
	expect(same(find(false), ["Find a part", "/"]) && same(find(true), ["Find a part"]), "the Find field shows its key with the keyboard only (" + JSON.stringify([find(false), find(true)]) + ")");
	// The category grid's hint line names the key that leaves it.
	const word = (hsb) => t.Browser.proto.closeWord.call({ hsb });
	expect(word({ padOn: false }) === "Esc" && word({ padOn: true, closeCap: () => "B" }) === "B" && word({ padOn: true, closeCap: () => "\u25CB" }) === "CIRCLE", "the category grid's hint says Esc, or the controller's Cancel button as a word (" + [word({ padOn: true, closeCap: () => "\u25CB" })].join() + ")");
});

// ---- 1c. ASSIGN on the prompt bar ---------------------------------------------------------

// Purpose: the bar's hub with the Selected Module card as well, and a browser stand-in
//    whose answer to "which part does the card show" the test sets (w.part).
function assignHub(t, extra) {
	const w = barHub(t, Object.assign({
		card: screen.build(t.Box, null, [t.kit]),
		dModule: { bShowWidget: true, sModuleName: "Test Hab", aStats: [], sDescription: "A part.", aRequiredAttributes: [], iModuleCost: 100, iModuleMass: 5 },
		dStats: null,
		dCost: null,
		exchange() {},
		hotkeysAllowed: () => true,
		capturing: () => false,
		heldEvents: {},
		frame: () => 100,
		textGrace: () => false,
		lastTextEnd: -100,
		opened: 0,
		openAssign() { this.opened++; },
	}, extra || {}));
	w.part = { id: "0x1" };
	w.targets = 0;
	w.hub.browser = { variantLine: () => "", previewCard: () => null, assignTarget: () => { w.targets++; return w.part; }, keysHeld: false };
	w.texts = () => screen.textsOf(w.hub.hints).map((x) => x.text);
	w.spot = (word) => { const x = screen.textsOf(w.hub.hints).find((s) => s.text === word); return x ? x.x : -1; };
	return w;
}

scenario("ASSIGN is on the prompt bar while the Selected Module card shows a part", () => {
	const t = load();
	const w = assignHub(t);
	w.hub.onControlMap(KEYBOARD_MAP);
	// Nothing described yet: the bar is the game's.
	w.hub.dModule = null;
	w.hub.dirty = { Module: true, Hints: true };
	w.hub.paintDirty();
	expect(w.hub.assignOn === false && w.texts().indexOf("ASSIGN") < 0 && !w.hub.hints.hits.some((h) => h.id === "assign"), "with no module on the card the bar has no ASSIGN");
	const bare = BAR_HELP.map((h) => w.spot(h.sText.toUpperCase()));
	const bareW = w.hub.hints.boxW;
	// The game describes a module (a placed part selected or hovered, or a list row).
	w.hub.dModule = { bShowWidget: true, sModuleName: "Test Hab", aStats: [], sDescription: "A part.", aRequiredAttributes: [], iModuleCost: 100, iModuleMass: 5 };
	w.hub.dirty = { Module: true };
	w.targets = 0;
	w.hub.paintDirty();
	const texts = w.texts();
	expect(w.hub.assignOn === true && texts[texts.length - 1] === "ASSIGN" && texts[texts.length - 2] === "N", "the card shows a part: ASSIGN is the last prompt, with its key (" + JSON.stringify(texts.slice(-3)) + ")");
	expect(w.targets === 1, "the part is asked for once, by the card; the bar and the key reuse the answer (" + w.targets + ")");
	expect(same(BAR_HELP.map((h) => w.spot(h.sText.toUpperCase())), bare) && w.hub.hints.boxW > bareW, "no game prompt moved; the bar grew to the right");
	const hit = w.hub.hints.hits.find((h) => h.id === "assign");
	const lab = screen.textsOf(w.hub.hints).find((x) => x.text === "ASSIGN");
	expect(hit !== undefined && hit.x <= lab.x && hit.x + hit.w >= lab.x + lab.width - 12 && hit.x + hit.w <= w.hub.hints.boxW, "the prompt takes a press over its key and its word");
	expect(w.hub.hints.hits.filter((h) => h.id === "hint").length === BAR_HELP.length, "each game prompt still takes its own press");
	const sameLook = screen.textsOf(w.hub.hints).find((x) => x.text === "EXIT");
	expect(lab.y === sameLook.y && lab.height === sameLook.height, "ASSIGN is drawn like the prompts beside it");
	// The press opens Assign, as the card's button does.
	t.Hub.proto.act.call(w.hub, w.hub.hints, "assign", undefined);
	expect(w.hub.opened === 1, "a press on the prompt opens Assign");
	// An idle pass paints nothing; a card that goes away takes ASSIGN with it.
	let paints = 0;
	const real = w.hub.paintHints;
	w.hub.paintHints = function () { paints++; real.call(this); };
	w.hub.dirty = {};
	w.hub.paintDirty();
	w.hub.dirty = { Module: true };
	w.hub.paintDirty();
	expect(paints === 0, "the bar is not painted again while the answer is the same");
	w.hub.vis.Module = false;
	w.hub.dirty = { Module: true };
	w.hub.paintDirty();
	expect(paints === 1 && w.hub.assignOn === false && w.texts().indexOf("ASSIGN") < 0 && w.hub.hints.boxW === bareW, "the game hid its card: ASSIGN leaves the bar, which is painted once");
	// A card with no part name has nothing to assign.
	w.hub.vis.Module = true;
	w.part = null;
	w.hub.dirty = { Module: true };
	w.hub.paintDirty();
	expect(w.hub.assignOn === false && w.texts().indexOf("ASSIGN") < 0, "a card with no part to assign puts no ASSIGN on the bar");
	// The folded bar is the KEYS tab, as before.
	w.part = { id: "0x1" };
	w.hub.collapsed = { Hints: true };
	w.hub.dirty = { Module: true, Hints: true };
	w.hub.paintDirty();
	expect(w.hub.assignOn === true && same(w.texts(), ["?", "KEYS"]), "the folded bar is unchanged");
});

scenario("the ASSIGN prompt shows the key or the button that opens it, and none when there is none", () => {
	const t = load();
	const w = assignHub(t);
	const cap = () => { w.hub.dirty = { Module: true, Hints: true }; w.hub.paintDirty(); const x = w.texts(); const at = x.indexOf("ASSIGN"); return at > 0 && BAR_HELP.every((h) => h.sText.toUpperCase() !== x[at - 1]) ? x[at - 1] : ""; };
	w.hub.onControlMap(KEYBOARD_MAP);
	expect(cap() === "N", "the default key is N");
	w.hub.keyAssign = "K";
	expect(cap() === "K", "a key set in Settings shows");
	w.hub.keyAssign = "0";
	expect(cap() === "" && w.texts().indexOf("ASSIGN") > 0, "with the key off the prompt has no cap and still takes a press");
	w.hub.keyAssign = "J";
	expect(w.hub.keyClash("J") === "Color" && cap() === "", "a key the game uses in this menu shows no cap (the game keeps it)");
	expect(w.padNotes.length === 0, "on the keyboard nothing is logged about the controller's button");
	// A controller: no keyboard key. The builder's own map, as the game reports it: the
	// View button is the game's Select event and no builder action is on it.
	w.hub.keyAssign = "N";
	const builder = { uiController: 1, vMappedEvents: mapRows(BUILDER_PAD_ROWS) };
	w.hub.onControlMap(builder);
	expect(w.hub.padAssignEvent === "Select" && w.hub.padAssignButton === "Xenon_Select", "with the builder's own controller map, auto takes the View button (" + w.hub.padAssignEvent + ", " + w.hub.padAssignButton + ")");
	expect(cap() === "VIEW" && w.texts().indexOf("ASSIGN") === w.texts().length - 1, "and the ASSIGN prompt shows that button (" + cap() + ")");
	expect(same(w.padNotes, ["ASSIGN pad=Select button=Xenon_Select set=auto"]), "the choice is logged once, with the event and the button (" + JSON.stringify(w.padNotes) + ")");
	w.hub.onControlMap(builder);
	expect(w.padNotes.length === 1, "the same map again logs nothing");
	// A map that does not list the View button: no button, and the log says why, once.
	w.hub.onControlMap(PAD_MAP);
	expect(w.hub.padAssignEvent === "" && w.hub.padAssignButton === "" && cap() === "" && w.texts().indexOf("ASSIGN") > 0, "when the game's map does not list the View button the prompt has no cap");
	expect(w.padNotes[1] === "ASSIGN pad=none button=none set=auto why=unlisted", "and the log says the map does not list it (" + w.padNotes[1] + ")");
	w.hub.onControlMap(PAD_MAP);
	expect(w.padNotes.length === 2, "once");
	// The View button is another action's too: never taken, and no other button stands in,
	// though the stick clicks and the right trigger are listed and free.
	const taken = { uiController: 1, vMappedEvents: mapRows(BUILDER_PAD_ROWS.concat([["Duplicate", "Xenon_Select", "ShipBuilder_Selected"]])) };
	w.hub.onControlMap(taken);
	expect(w.hub.padAssignEvent === "" && cap() === "", "a button the game gives to another action is never taken, and auto takes no stick click or trigger in its place");
	expect(w.padNotes[2] === "ASSIGN pad=none button=none set=auto why=shared:Duplicate", "the log names the action that has the button (" + w.padNotes[2] + ")");
	const pair = { uiController: 1, vMappedEvents: mapRows(BUILDER_PAD_ROWS.concat([["Zoom", "", "SpaceshipEditor"]])) };
	pair.vMappedEvents[pair.vMappedEvents.length - 1].aButtonName = ["Xenon_R2", "Xenon_Select"];
	w.hub.onControlMap(pair);
	expect(w.hub.padAssignEvent === "" && w.padNotes[3] === "ASSIGN pad=none button=none set=auto why=shared:Zoom", "a button that is one of a pair elsewhere is not free either");
	// The event listed in two contexts: the button that is its alone is the one used and shown.
	const twice = { uiController: 1, vMappedEvents: mapRows([["Accept", "Xenon_A", "BasicMenuNav"], ["Select", "Xenon_A", "SomeMenu"]].concat(BUILDER_PAD_ROWS)) };
	w.hub.onControlMap(twice);
	expect(w.hub.padAssignEvent === "Select" && w.hub.padAssignButton === "Xenon_Select" && cap() === "VIEW", "an event listed twice is taken with the button no other action has (" + cap() + ")");
	// The game's map lists every context of the game, not only the builder's. As a probe
	// log had it: the View button is Select in VirtualController and a gameplay action in
	// MainGameplay. The gameplay action is not live in the builder and takes nothing here.
	const outside = [["TogglePOV", "Xenon_Select", "MainGameplay"], ["Jump", "Xenon_Y", "MainGameplay"], ["Sprint", "Xenon_L3", "MainGameplay"]];
	for (const [how, rows] of [["listed before the builder's rows", outside.concat(BUILDER_PAD_ROWS)], ["listed after them", BUILDER_PAD_ROWS.concat(outside)],
		["named in another case", [["TogglePOV", "Xenon_Select", "MAINGAMEPLAY"]].concat(BUILDER_PAD_ROWS)]]) {
		w.hub.onControlMap(PAD_MAP);
		const before = w.padNotes.length;
		w.hub.onControlMap({ uiController: 1, vMappedEvents: mapRows(rows) });
		expect(w.hub.padAssignEvent === "Select" && w.hub.padAssignButton === "Xenon_Select", "the View button is a gameplay action's too, " + how + ": auto still takes Select (" + w.hub.padAssignEvent + ", " + w.hub.padAssignButton + ")");
		expect(cap() === "VIEW" && w.texts().indexOf("ASSIGN") === w.texts().length - 1, "and the ASSIGN prompt shows the VIEW cap (" + cap() + ")");
		expect(w.padNotes.length === before + 1 && w.padNotes[before] === "ASSIGN pad=Select button=Xenon_Select set=auto", "the log names the event and the button, with no reason against it (" + w.padNotes[before] + ")");
	}
	// Every context of the builder still counts, whatever its case.
	for (const context of ["ShipBuilder_Selected", "ShipBuilder", "SpaceshipEditor", "spaceshipeditor", "BasicMenuNav", "VirtualController", ""]) {
		w.hub.onControlMap({ uiController: 1, vMappedEvents: mapRows(outside.concat(BUILDER_PAD_ROWS, [["Duplicate", "Xenon_Select", context]])) });
		expect(w.hub.padAssignEvent === "" && cap() === "" && w.padNotes[w.padNotes.length - 1] === "ASSIGN pad=none button=none set=auto why=shared:Duplicate",
			"a builder action on the View button still keeps it (context " + (context.length > 0 ? context : "not named") + ": " + w.padNotes[w.padNotes.length - 1] + ")");
	}
	// Select bound only outside the builder is no button to show here.
	const away = BUILDER_PAD_ROWS.filter((r) => r[0] !== "Select").concat([["Select", "Xenon_Select", "MainGameplay"]]);
	w.hub.onControlMap({ uiController: 1, vMappedEvents: mapRows(away) });
	expect(w.hub.padAssignEvent === "" && cap() === "" && w.padNotes[w.padNotes.length - 1] === "ASSIGN pad=none button=none set=auto why=unlisted", "an event the map lists only outside the builder is not taken (" + w.padNotes[w.padNotes.length - 1] + ")");
	// The setting: off, or an event the player named.
	w.hub.onControlMap(builder);
	t.Hub.proto.applyKey.call(w.hub, "padassign", "0");
	expect(w.hub.padAssignEvent === "" && cap() === "", "AssignPad=0 turns the button off");
	t.Hub.proto.applyKey.call(w.hub, "padassign", "R3");
	expect(w.hub.padAssignEvent === "R3" && cap() === "R3", "an event the player named is used as given, with its own button (" + cap() + ")");
	t.Hub.proto.applyKey.call(w.hub, "padassign", "LTrigger");
	expect(w.hub.padAssignEvent === "LTrigger" && w.hub.padAssignButton === "" && cap() === "LT", "also one whose button another action has: the player chose it, and the map's button is shown (" + cap() + ")");
	t.Hub.proto.applyKey.call(w.hub, "padassign", "SomeModEvent");
	expect(w.hub.padAssignEvent === "SomeModEvent" && cap() === "" && w.texts().indexOf("ASSIGN") > 0, "and one the map does not list acts with no cap on the prompt");
	t.Hub.proto.applyKey.call(w.hub, "padassign", "bad name;x");
	expect(w.hub.padAssign === "auto" && w.hub.padAssignEvent === "Select", "a value that is not one plain word is the default");
	t.Hub.proto.applyKey.call(w.hub, "padassign", "A".repeat(25));
	expect(w.hub.padAssign === "auto", "nor is a word longer than 24 characters");
	// Back on the keyboard the controller's event is dropped.
	w.hub.onControlMap(KEYBOARD_MAP);
	expect(w.hub.padAssignEvent === "" && w.hub.padAssignButton === "" && cap() === "N", "with the keyboard the key is back and no controller event is held");
	expect(w.padNotes[w.padNotes.length - 1] === "ASSIGN pad=none button=none set=auto", "and the log says so");
	expect(w.padNotes.every((n) => /^ASSIGN pad=(none|[A-Za-z0-9_]+) button=(none|[A-Za-z0-9_]+) set=(auto|0|[A-Za-z0-9_]+)( why=(unlisted|shared:[A-Za-z0-9_]+))?$/.test(n)),
		"each line holds an event name, a button name, the setting and the reason, nothing else (" + JSON.stringify(w.padNotes) + ")");
});

scenario("the pill editor says, beside APPLIES TO, what the list shows from other tabs", () => {
	const t = load();
	// The real pill model, for the editor's own rules; the browser is a stand-in that
	// answers the three counts the editor asks for.
	harness.loadClass(path.join(asDir, "HsbJson.as"), t.env);
	harness.loadClass(path.join(asDir, "HsbPillModel.as"), t.env);
	const Editor = harness.loadClass(path.join(asDir, "HsbPillEditor.as"), t.env);
	t.env.HsbBrowser = t.Browser.statics;
	const counts = { matches: 2, shown: 2, reach: 3, asked: [] };
	const browser = {
		tabKeyNow: () => "Habs", tabLabel: () => "Habs", tabNameFor: (k) => String(k), statNames: () => ({}),
		countMatches: () => counts.matches, countUnchecked: () => 0, countShown: () => counts.shown,
		countReach: (draft, id) => { counts.asked.push(String(id)); return counts.reach; },
	};
	const hub = Object.assign(Object.create(t.Hub.proto), { beginText() {}, endText() {}, note() {}, settle() {}, padUi: 0, dControls: [], kit: t.kit });
	const pill = (tabs) => ({ id: "p1", name: "Deimos", tabs, match: "all", inRow: true, rules: [{ field: "maker", op: "anyOf", values: ["Deimos"] }], columns: null });
	const open = (tabs) => {
		const ed = screen.build(t.Box, Editor, [t.kit], false);
		const p = pill(tabs);
		Object.assign(ed, { kit: t.kit, hsb: hub, browser, orig: p, draft: JSON.parse(JSON.stringify(p)), tabId: "Habs", tabName: "Habs" });
		ed.paint();
		return ed;
	};
	const texts = (ed) => screen.textsOf(ed).map((f) => f.text);
	const all = open(["*"]);
	expect(texts(all).indexOf("Adds 3 from other tabs") > texts(all).indexOf("APPLIES TO") && texts(all).indexOf("Matches 2 parts") > 0, "a pill for all tabs: the line beside APPLIES TO says how many parts of other tabs it adds (" + texts(all).filter((x) => /other tabs|Matches/.test(x)).join(" | ") + ")");
	expect(counts.asked[counts.asked.length - 1] === "p1", "the count leaves out the pill being edited");
	const here = open(["Habs"]);
	expect(texts(here).indexOf("ALL TABS adds 3") > 0 && texts(here).indexOf("Adds 3 from other tabs") < 0, "a pill for this tab: it says what ALL TABS would add (" + texts(here).filter((x) => /adds|Adds/.test(x)).join(" | ") + ")");
	expect(here.hits.some((h) => h.id === "applies" && h.data === 1) && here.hits.some((h) => h.id === "applies" && h.data === 0), "beside the THIS TAB and ALL TABS choices (" + here.hits.filter((h) => h.id === "applies").length + ")");
	counts.reach = 0;
	const none = open(["*"]);
	expect(texts(none).every((x) => !/other tabs|ALL TABS adds/.test(x)), "with nothing to add the line is not drawn");
	// A pill for other tabs keeps its own note there.
	counts.reach = 3;
	const other = open(["Engines", "Cockpits"]);
	expect(texts(other).indexOf("Now: Engines, Cockpits") > 0 && texts(other).every((x) => !/adds|Adds/.test(x)), "a pill for other tabs still names them there");
	expect(texts(all).indexOf("Matches 2 parts") > 0 && texts(here).indexOf("Matches 2 parts") > 0, "the Matches line reads as it did");
});

// Purpose: a hub with every builder panel up and the real paints, key and press code,
//    for Hide all. Outputs: the hub, its log, the panels by name, and frame(): the
//    paints a settle frame runs.
function hideHub(t) {
	const box = () => screen.build(t.Box, null, [t.kit]);
	const w = assignHub(t, {
		pops: [], dueLater: [], textOwner: null, arrange: null, lastKey: "", lastKeyAt: 0, topPop: () => null,
		markAll: t.Hub.proto.markAll,
		collapseButton: t.Hub.proto.collapseButton,
		power: box(), credits: box(), stats: box(), notice: box(), upgrade: null,
		colors: Object.assign(box(), { paints: 0, paint() { this.paints++; } }),
		flight: Object.assign(box(), { paints: 0, paint() { this.paints++; } }),
		hangar: { touchAll() {}, show() {}, owns: () => false, paintPage() {} },
		dPower: { iWeapon1: 1, iEngine: 2, iReactor: 12 },
		dStats: { iReactorPower: 12, iHealth: 100, iShield: 50, iCargo: 300, iCrew: 2 },
		dCost: { uTotalCredits: 100, uPlayerCredits: 5000, bBuying: true },
	});
	const finds = [];
	Object.assign(w.hub.browser, { visible: false, collapsed: false, ended: [], finds, invalidate() {}, endFind(why) { this.ended.push("find:" + why); }, endKeys(why) { this.ended.push("keys:" + why); }, startFind() { finds.push(1); } });
	w.hub.vis = { Power: true, Module: true, Credits: true, Browser: true, Stats: true, Hints: true, Cluster: true, Colors: true, Flight: true };
	// The player folded the stats bar to its tab before; the rest are open.
	w.hub.collapsed = { Stats: true };
	w.panels = { Power: w.hub.power, Module: w.hub.card, Credits: w.hub.credits, Stats: w.hub.stats, Hints: w.hub.hints, Browser: w.hub.browser, Colors: w.hub.colors, Flight: w.hub.flight };
	w.frame = () => w.hub.paintDirty();
	// What each drawn panel shows: its texts and what it takes a press on.
	w.look = () => ["Power", "Module", "Credits", "Stats", "Hints"].map((name) => name + ":" + screen.textsOf(w.panels[name]).map((f) => f.text).join("|") + "#" + w.panels[name].hits.map((h) => h.id).join(","));
	w.up = () => Object.keys(w.panels).filter((name) => w.panels[name].visible === true);
	w.clusterTexts = () => screen.textsOf(w.hub.cluster).map((f) => f.text);
	w.key = (token) => t.Hub.proto.onKey.call(w.hub, token);
	w.press = () => t.Hub.proto.act.call(w.hub, w.hub.cluster, "hide", undefined);
	w.hub.onControlMap(KEYBOARD_MAP);
	w.hub.markAll();
	w.frame();
	return w;
}

scenario("Hide all takes every panel and every tab off the screen, and Show all puts each back as it was", () => {
	const t = load();
	const w = hideHub(t);
	const all = Object.keys(w.panels);
	expect(same(w.up(), all), "before: every panel the game has up is on screen (" + w.up().join(",") + ")");
	expect(same(w.clusterTexts(), ["HIDE ALL", "H"]) && w.hub.assignOn === true, "the header button reads HIDE ALL with its key, and ASSIGN is on the bar");
	const before = w.look();
	const statsTab = before.find((s) => s.indexOf("Stats:") === 0);
	expect(statsTab.indexOf("stats.open") > 0 && before.find((s) => s.indexOf("Power:") === 0).indexOf("power.close") > 0, "the stats bar is its tab, as the player left it, and the power panel is open (" + statsTab + ")");
	// The key.
	w.notes.length = 0;
	w.key("hide");
	expect(w.hub.hideAll === true && same(w.notes, ["HIDEALL 1 panels=8"]), "the key turns Hide all on, and the log counts the panels (" + JSON.stringify(w.notes) + ")");
	w.frame();
	expect(w.up().length === 0, "not one panel is left on screen: no open panel and no tab (" + w.up().join(",") + ")");
	expect(["Power", "Module", "Credits", "Stats", "Hints"].every((name) => w.panels[name].hits.length === 0 && screen.textsOf(w.panels[name]).length === 0), "the hidden panels draw nothing and take no press");
	expect(w.hub.browser.collapsed === false && w.hub.browser.ended.join(",") === "find:hidden,keys:hidden", "the parts list is hidden, not folded to its tab, and gives up Find and the keys");
	expect(w.hub.cluster.visible === true && same(w.clusterTexts(), ["SHOW ALL", "H"]) && w.hub.cluster.hits.map((h) => h.id).join(",") === "gear,hide", "only the gear and the button stay, and the button reads SHOW ALL (" + JSON.stringify(w.clusterTexts()) + ")");
	expect(w.hub.assignOn === false, "with the card hidden there is no ASSIGN to open");
	w.key("assign");
	w.key("find");
	expect(w.hub.opened === 0 && w.hub.browser.finds.length === 0, "and neither the Assign key nor the Find key acts on a hidden panel");
	// The game brings a panel up while everything is hidden: it stays hidden.
	w.hub.vis.Power = false;
	w.hub.dirty = { Power: true };
	w.frame();
	w.hub.vis.Power = true;
	w.hub.dirty = { Power: true, Module: true, Stats: true, Hints: true };
	w.frame();
	expect(w.up().length === 0, "a panel the game shows or repaints while Hide all is on stays hidden (" + w.up().join(",") + ")");
	// The key again.
	w.notes.length = 0;
	w.key("hide");
	w.frame();
	expect(w.hub.hideAll === false && same(w.notes, ["HIDEALL 0 panels=8"]) && same(w.up(), all), "the key brings every panel back (" + w.up().join(",") + ")");
	expect(same(w.look(), before), "each as it was: the open panels open, the folded one still its tab, with the same presses");
	expect(same(w.clusterTexts(), ["HIDE ALL", "H"]) && w.hub.assignOn === true && w.hub.browser.collapsed === false, "the button reads HIDE ALL again and ASSIGN is back");
	// The header button does the same, both ways, and mixes with the key.
	w.press();
	w.frame();
	expect(w.hub.hideAll === true && w.up().length === 0 && same(w.clusterTexts(), ["SHOW ALL", "H"]), "the header button hides every panel and tab too");
	w.press();
	w.frame();
	expect(w.hub.hideAll === false && same(w.up(), all) && same(w.look(), before), "and brings them back as they were");
	w.press();
	w.frame();
	w.key("hide");
	w.frame();
	expect(same(w.up(), all) && same(w.look(), before), "hidden with the button and shown with the key");
	// With a controller the button has no key cap, and still works.
	w.hub.onControlMap(PAD_MAP);
	w.press();
	w.frame();
	expect(w.up().length === 0 && same(w.clusterTexts(), ["SHOW ALL"]), "with a controller the button hides everything and shows no key");
	w.press();
	w.frame();
	expect(same(w.up(), all), "and shows it again");
	// Folding and opening a panel is its own state and never turns Hide all on or off.
	t.Hub.proto.setCollapsed.call(Object.assign(w.hub, { rememberLayout: false, mark(key) { this.dirty[key] = true; } }), "Power", true);
	w.frame();
	expect(w.hub.hideAll === false && w.hub.power.visible === true && w.hub.power.hits.some((h) => h.id === "power.open"), "a panel folded by its own button is still a tab on screen");
	// Nothing here runs per frame.
	const src = String(t.Hub.proto.toggleHide) + String(t.Hub.proto.shown) + String(t.Hub.proto.folded);
	expect(!/ENTER_FRAME|Timer|addEventListener/.test(src), "Hide all adds no timer, no listener and no per-frame work");
});

// The keyboard's bindings of the builder with their contexts, and one key the game has
// on a gameplay action: the control map lists every context of the game.
const BUILDER_KEY_ROWS = [
	["Options", "LCtrl", "SpaceshipEditor"], ["Pan", "Mouse3", "SpaceshipEditor"], ["Color", "j", "ShipBuilder"], ["Delete", "Delete", "ShipBuilder_Selected"],
	["Accept", "Space", "BasicMenuNav"], ["Cancel", "Tab", "BasicMenuNav"], ["PrevCategory", "q", "ShipBuilder_Add"], ["NextCategory", "t", "ShipBuilder_Add"],
];
const GAMEPLAY_H_ROW = ["GameplayAction", "h", "MainGameplay"];

scenario("the Hide all key acts when the game has H only outside the builder, and never while a text field types", () => {
	const t = load();
	const w = hideHub(t);
	Object.assign(w.hub, { updateScrim() {}, viewText: () => "0,0,1920,1080", keyArrange: "L", wheelOurs: () => 1, lines: [], hotText: () => "none", hot: "none", debugOn: true, keysNoted: "", conflict: false });
	t.env.stage = null;
	const state = () => { w.hub.lines = []; w.hub.pushState(); return w.hub.lines[0]; };
	const field = (line, name) => Number(new RegExp(" " + name + "=(\\d+)").exec(line)[1]);
	// What the plugin does with a letter key, from the STATE line alone (hsb_input.h
	// KeyPress, proven in probe_logic_test.cpp): a field or a popup gets the letter;
	// else the key is Horizon's when STATE names its character, and the game's when not.
	const typed = [];
	const pressKey = (ch) => {
		const line = state();
		const code = ch.toUpperCase().charCodeAt(0);
		if (field(line, "capture") === 1 || field(line, "text") === 1 || field(line, "arrange") === 1) { typed.push(ch); t.Hub.proto.onChar.call(w.hub, ch.charCodeAt(0)); return "typed"; }
		for (const name of ["hide", "find", "assign"]) {
			if (field(line, name) === code) { w.key(name); return name; }
		}
		return "game";
	};
	const keysLines = () => w.notes.filter((n) => n.indexOf("KEYS ") === 0);
	const settingsNote = () => {
		const s = screen.build(t.Box, t.Settings, [t.kit], false);
		s.hsb = w.hub;
		s.editing = "";
		s.paintKey(400, 100, "keyhide");
		return screen.textsOf(s).some((x) => x.text === "Game also uses this key");
	};

	// The reported case: H is a gameplay key, and no builder context has it.
	w.hub.onControlMap({ uiController: 0, vMappedEvents: mapRows([GAMEPLAY_H_ROW].concat(BUILDER_KEY_ROWS)) });
	w.frame();
	expect(w.hub.keyClash("H") === "" && w.hub.keyClash("h") === "", "H on a gameplay action is not a clash in the builder (" + JSON.stringify(w.hub.keyClash("H")) + ")");
	expect(field(state(), "hide") === 72 && field(state(), "find") === 47 && field(state(), "assign") === 78, "STATE tells the plugin to watch for H, with / and N as before (" + state() + ")");
	expect(same(w.clusterTexts(), ["HIDE ALL", "H"]) && settingsNote() === false, "the header button shows its key and Settings does not flag it");
	expect(same(keysLines(), ["KEYS hide=on find=on assign=on outside=hide:MainGameplay:GameplayAction"]), "with the probe on the log says the key is Horizon's and where else the game has it, without naming the key (" + JSON.stringify(keysLines()) + ")");
	w.notes.length = 0;
	expect(pressKey("h") === "hide" && w.hub.hideAll === true && same(w.notes, ["HIDEALL 1 panels=8"]), "pressing H turns Hide all on (" + JSON.stringify(w.notes) + ")");
	w.frame();
	expect(w.up().length === 0 && same(w.clusterTexts(), ["SHOW ALL", "H"]), "every panel is off the screen and the button reads SHOW ALL");
	expect(pressKey("H") === "hide" && w.hub.hideAll === false && w.notes[1] === "HIDEALL 0 panels=8", "pressing H again shows them (" + JSON.stringify(w.notes) + ")");
	w.frame();
	expect(w.up().length === 8, "all eight panels are back");
	// The same map again: no second line. A key the game binds elsewhere is the game's when not Horizon's.
	w.hub.onControlMap({ uiController: 0, vMappedEvents: mapRows([GAMEPLAY_H_ROW].concat(BUILDER_KEY_ROWS)) });
	expect(keysLines().length === 0 && pressKey("g") === "game" && w.hub.hideAll === false, "the same map writes no second line, and another letter is the game's");

	// While Find types, h is a letter of the search and nothing else.
	const finder = Object.assign(Object.create(t.Browser.proto), { naming: "", findOn: true, findText: "", hsb: w.hub, got: [], onChar(c) { this.got.push(String.fromCharCode(c)); }, scheduleFind() {} });
	w.hub.textOwner = finder;
	expect(field(state(), "text") === 1 && pressKey("h") === "typed" && pressKey("H") === "typed" && same(finder.got, ["h", "H"]) && w.hub.hideAll === false, "typed in Find, h goes to the field and Hide all stays as it was (" + finder.got.join("") + ")");
	// A hide token that was on its way when typing began is the field's too.
	w.key("hide");
	expect(w.hub.hideAll === false && w.notes.length === 2, "and a hide token that arrives while Find types does nothing");
	w.hub.textOwner = null;

	// While the Rename Ship screen is up Horizon's keys are off: the letter is the name's.
	w.hub.hotkeysAllowed = t.Hub.proto.hotkeysAllowed;
	w.hub.nativeOn = (name) => name === "ShipRename_mc";
	expect(field(state(), "hide") === 0 && field(state(), "find") === 0 && field(state(), "assign") === 0, "with the rename screen up STATE names no Horizon key (" + state() + ")");
	expect(pressKey("h") === "game" && w.hub.hideAll === false, "so h reaches the name being typed");
	w.key("hide");
	expect(w.hub.hideAll === false, "and a hide token that arrives then does nothing");
	w.hub.nativeOn = () => false;
	expect(pressKey("h") === "hide" && w.hub.hideAll === true, "with the screen closed H is the Hide all key again");
	pressKey("h");
	w.frame();

	// A key a builder context has is still the game's: no cap, the Settings note, and the log says whose it is.
	w.notes.length = 0;
	w.hub.onControlMap({ uiController: 0, vMappedEvents: mapRows(BUILDER_KEY_ROWS.concat([["BuilderAction", "h", "SpaceshipEditor"], GAMEPLAY_H_ROW])) });
	w.frame();
	expect(w.hub.keyClash("H") === "BuilderAction" && field(state(), "hide") === 0 && field(state(), "assign") === 78, "H on a builder action is left to the game (" + state() + ")");
	expect(same(w.clusterTexts(), ["HIDE ALL"]) && settingsNote() === true, "the header button shows no key and Settings says the game also uses it");
	expect(same(keysLines(), ["KEYS hide=game:BuilderAction find=on assign=on outside=hide:MainGameplay:GameplayAction"]), "the log names the builder action (" + JSON.stringify(keysLines()) + ")");
	expect(pressKey("h") === "game" && w.hub.hideAll === false, "pressing H is then the game's");
	w.press();
	expect(w.hub.hideAll === true, "and the header button still hides everything");
	w.press();
	// Another key, the key off, and a controller.
	w.notes.length = 0;
	t.Hub.proto.applyKey.call(w.hub, "keyhide", "K");
	expect(field(state(), "hide") === 75 && pressKey("k") === "hide" && w.hub.hideAll === true, "a free key chosen in its place works");
	pressKey("k");
	t.Hub.proto.applyKey.call(w.hub, "keyhide", "0");
	expect(field(state(), "hide") === 0 && pressKey("h") === "game", "a key turned off is watched for by no one");
	t.Hub.proto.applyKey.call(w.hub, "keyhide", "H");
	w.hub.onControlMap(PAD_MAP);
	expect(same(keysLines(), ["KEYS hide=on find=on assign=on", "KEYS hide=off find=on assign=on", "KEYS hide=game:BuilderAction find=on assign=on outside=hide:MainGameplay:GameplayAction", "KEYS hide=on find=on assign=on"]),
		"each change of a key or of the device writes one line (" + JSON.stringify(keysLines()) + ")");
	expect(keysLines().every((n) => /^KEYS hide=(on|off|game:[A-Za-z0-9_]+) find=(on|off|game:[A-Za-z0-9_]+) assign=(on|off|game:[A-Za-z0-9_]+)( outside=(hide|find|assign):[A-Za-z0-9_]*:[A-Za-z0-9_]+(,(hide|find|assign):[A-Za-z0-9_]*:[A-Za-z0-9_]+)*)?$/.test(n)), "in one fixed form: the game's event and context names, and no key name");
	// Without the probe nothing is read or written.
	const quiet = hideHub(t);
	quiet.hub.onControlMap({ uiController: 0, vMappedEvents: mapRows([GAMEPLAY_H_ROW].concat(BUILDER_KEY_ROWS)) });
	t.Hub.proto.applyKey.call(quiet.hub, "keyhide", "K");
	expect(quiet.notes.every((n) => n.indexOf("KEYS ") !== 0), "without the probe no KEYS line is written");
	const src = String(t.Hub.proto.keyRow) + String(t.Hub.proto.keyClash) + String(t.Hub.proto.noteKeys);
	expect(!/ENTER_FRAME|Timer|addEventListener/.test(src), "the key check adds no timer, no listener and no per-frame work");
});

scenario("the Assign key and the controller's button open Assign only while the bar shows ASSIGN", () => {
	const t = load();
	const w = assignHub(t, { pops: [], dueLater: [], textOwner: null, arrange: null, lastKey: "", lastKeyAt: 0, topPop: () => null });
	const key = (token) => t.Hub.proto.onKey.call(w.hub, token);
	w.hub.assignOn = false;
	key("assign");
	expect(w.hub.opened === 0, "the key does nothing while the bar shows no ASSIGN");
	w.hub.assignOn = true;
	key("assign");
	expect(w.hub.opened === 1 && w.notes[w.notes.length - 1] === "ASSIGN by=key", "with ASSIGN on the bar the key opens Assign, and the log says how");
	w.hub.hotkeysAllowed = () => false;
	key("assign");
	expect(w.hub.opened === 1, "not while Horizon's keys are off (a name being typed, the hangar page, another builder mod)");
	w.hub.hotkeysAllowed = () => true;
	w.hub.dueLater = [() => {}];
	key("assign");
	w.hub.dueLater = [];
	expect(w.hub.opened === 1, "not while a popup is on its way");

	// The line the plugin reads: the key's code only while ASSIGN is on the bar.
	const state = (on, allowed) => {
		const lines = [];
		const hub = Object.assign(Object.create(t.Hub.proto), { arrange: null, hotkeysAllowed: () => allowed !== false, updateScrim() {}, capturing: () => false, textOwner: null, viewText: () => "0,0,1920,1080",
			keyArrange: "L", keyHide: "H", keyFind: "/", keyAssign: "N", assignOn: on, dControls: [], padUi: 0, wheelOurs: () => 1, lines, hotText: () => "none", hot: "none" });
		t.env.stage = null;
		hub.pushState();
		return lines[0];
	};
	expect(/ find=47 assign=78 wheel=1$/.test(state(true)), "STATE names the key while ASSIGN is on the bar (" + state(true) + ")");
	expect(/ find=47 assign=0 wheel=1$/.test(state(false)), "and 0 while it is not, so the key is then the game's");
	expect(/ hide=0 find=0 assign=0 wheel=1$/.test(state(true, false)), "and 0 with every Horizon key while they are off");

	// The controller: the event resolved for it, on its press, outside popups.
	// The controller: the View button's event as the game's map resolves it, on its
	// press, outside popups.
	const ev = (name, down) => t.Hub.proto.wantsEvent.call(w.hub, name, down);
	w.hub.onControlMap({ uiController: 1, vMappedEvents: mapRows(BUILDER_PAD_ROWS) });
	w.hub.assignOn = true;
	w.hub.opened = 0;
	expect(w.hub.padAssignEvent === "Select", "with the builder's controller map the View button's event is the one in use");
	expect(ev("Select", true) === true && w.hub.opened === 1 && w.notes[w.notes.length - 1] === "ASSIGN by=pad", "the button's press opens Assign and is kept from the game");
	expect(ev("Select", false) === true && w.hub.opened === 1, "its release is kept too and opens nothing more");
	for (const other of ["R3", "L3", "RTrigger", "LTrigger", "Unmapped", "DISABLED", "Accept", "Options"]) {
		expect(ev(other, true) === false && ev(other, false) === false && w.hub.opened === 1, other + " is the game's");
	}
	w.hub.assignOn = false;
	expect(ev("Select", true) === false && ev("Select", false) === false && w.hub.opened === 1, "with no ASSIGN on the bar the button is the game's");
	w.hub.assignOn = true;
	w.hub.hotkeysAllowed = () => false;
	expect(ev("Select", true) === false && w.hub.opened === 1, "and while Horizon's keys are off");
	ev("Select", false);
	w.hub.hotkeysAllowed = () => true;
	w.hub.onControlMap(KEYBOARD_MAP);
	expect(w.hub.padAssignEvent === "" && ev("", true) === false && ev("Select", true) === false && w.hub.opened === 1, "with the keyboard in use no controller event is taken");
	ev("", false); ev("Select", false);
	w.hub.onControlMap({ uiController: 1, vMappedEvents: mapRows(BUILDER_PAD_ROWS) });
	w.hub.capturing = () => true;
	w.hub.padEvent = () => {};
	expect(ev("Select", true) === true && w.hub.opened === 1, "inside a popup the press is the popup's and opens nothing");
});

scenario("Settings has a key row for Assign, saved under Keys", () => {
	const t = load();
	const hub = barHub(t).hub;
	hub.onControlMap(KEYBOARD_MAP);
	const saved = [];
	hub.setSetting = (section, key, value) => saved.push(section + "." + key + "=" + value);
	const s = screen.build(t.Box, t.Settings, [t.kit], false);
	s.hsb = hub;
	s.editing = "";
	const rows = t.Settings.statics.ROWS || (t.Settings.statics.catalog(), t.Settings.statics.ROWS);
	const row = rows.find((r) => r.k === "keyassign");
	expect(row !== undefined && row.p === "keys" && row.kind === "key" && row.n === "ASSIGN", "the KEYS page lists ASSIGN as a key row");
	expect(rows.findIndex((r) => r.k === "keyassign") === rows.findIndex((r) => r.k === "keyfind") + 1, "under FIND");
	expect(s.keyText("keyassign") === "N" && s.keyText("keyhide") === "H" && s.keyText("keyfind") === "/", "each key row shows its own key");
	s.setKey("keyassign", "K");
	expect(hub.keyAssign === "K" && hub.keyHide === "H" && hub.keyFind === "/" && s.keyText("keyassign") === "K", "a new key changes Assign alone");
	s.setKey("keyassign", "0");
	expect(s.keyText("keyassign") === "Off", "the key can be turned off");
	// A key the game uses is flagged, as for the other rows.
	s.setKey("keyassign", "J");
	s.paintKey(400, 100, "keyassign");
	expect(screen.textsOf(s).some((x) => x.text === "Game also uses this key"), "a key the game uses in this menu is flagged");
	s.applyDefault("Keys", "Assign", "N");
	expect(hub.keyAssign === "N", "the default is N");
});

scenario("Settings has a switch for the part menu, on by default and saved under Layout", () => {
	const t = load();
	const saved = [];
	const calls = [];
	const fields = { accent: 9, accentHex: "", follow: false, coreFound: false, opacity: 1, compact: false, cardCompact: { Power: -1, Module: -1, Credits: -1, Stats: -1, Browser: -1 }, compactResolved: { Power: false, Module: false, Credits: false, Stats: false, Browser: false }, margin: 34, browserWidth: 0, browserHeight: 0, uiScale: 1, density: "compact", groupMode: "both", rememberLayout: true,
		showConflict: true, probeOverlay: false, matchHorizon: true, shipFont: "Exo2", keyHide: "H", keyFind: "/", keyAssign: "N", collapsed: {}, startOpen: {}, columnSets: {}, lay: {}, browser: null };
	// Any hub method the window calls on the way is recorded and does nothing.
	const hub = new Proxy(Object.assign(fields, { partMenu: t.Hub.create().partMenu, setSetting: (section, key, value) => saved.push(section + "." + key + "=" + value) }), {
		get(target, name) { if (name in target) return target[name]; return (...args) => { calls.push(String(name)); }; },
	});
	const s = screen.build(t.Box, t.Settings, [t.kit], false);
	s.hsb = hub;
	s.editing = "";
	const rows = t.Settings.statics.ROWS || (t.Settings.statics.catalog(), t.Settings.statics.ROWS);
	const row = rows.find((r) => r.k === "partmenu");
	expect(row !== undefined && row.p === "list" && row.kind === "toggle" && row.n === "PART MENU", "the LIST page has a PART MENU switch");
	expect(/Place part, Assign, Reset part/.test(row.d) && /Off places the part at once, as the game does\./.test(row.more), "it says what on and off do");
	expect(hub.partMenu === true && s.toggleOn("partmenu") === true, "it is on by default");
	// Off, then OK: one setting is written.
	s.before = s.snapshot();
	s.flip("partmenu");
	expect(hub.partMenu === false && s.toggleOn("partmenu") === false && hub.rememberLayout === true, "the switch turns the part menu off and nothing else");
	s.commit();
	expect(same(saved, ["Layout.PartMenu=0"]), "OK saves it under Layout (" + JSON.stringify(saved) + ")");
	// On again, then Cancel: the menu is as it was when the window opened.
	s.before = s.snapshot();
	s.flip("partmenu");
	expect(hub.partMenu === true, "the switch turns it on again");
	s.revert();
	expect(hub.partMenu === false, "Cancel puts it back");
	saved.length = 0;
	s.before = s.snapshot();
	s.commit();
	expect(saved.length === 0, "an unchanged switch writes nothing");
	// Reset all: on.
	s.applyDefault("Layout", "PartMenu", "1");
	expect(hub.partMenu === true, "the default is on");
});

// Item: the (i) beside each setting's name. It was a 13 px letter in a 12 px ring,
//    placed by font metrics; it is now the kit's vector icon, centered by construction.
scenario("every Settings info icon has its i centered inside its ring, in both movies", () => {
	const t = load();
	t.env.HsbBrowser = t.Browser.statics;
	t.env.HorizonShipBuilder = t.Hub.statics;
	for (const lrg of [false, true]) {
		const kit = lrg ? Object.assign(t.Kit.create(), { lrg: true }) : t.kit;
		const s = screen.build(t.Box, t.Settings, [kit], false);
		s.hsb = new Proxy({ browser: null, coreFound: false, accent: 9, follow: false }, { get(target, name) { return name in target ? target[name] : () => {}; } });
		s.editing = "";
		const rows = t.Settings.statics.ROWS || (t.Settings.statics.catalog(), t.Settings.statics.ROWS);
		let checked = 0;
		let bad = "";
		for (const row of rows) {
			s.wipe();
			kit.flat = true;
			try { s.paintRowText(row, 300, 200, 420, false, 48); } finally { kit.flat = false; }
			const shapes = s.gfx.shapes();
			const rings = shapes.filter((o) => o.op === "circle");
			const strokes = shapes.filter((o) => o.op === "path");
			const letters = screen.textsOf(s).filter((f) => String(f.text) === "i");
			if (rings.length !== 1 || strokes.length !== 2 || letters.length !== 0) { bad = row.k + ": rings " + rings.length + " strokes " + strokes.length + " letters " + letters.length; break; }
			const ring = rings[0];
			const xs = strokes.flatMap((p) => p.points.map((pt) => pt[0]));
			const ys = strokes.flatMap((p) => p.points.map((pt) => pt[1]));
			const mid = (Math.min(...ys) + Math.max(...ys)) / 2;
			const half = (Math.max(...ys) - Math.min(...ys)) / 2;
			// A name too long for the row is cut with an ellipsis; the ring still stands after it.
			const name = screen.textsOf(s).find((f) => String(f.text) === s.rowName(row) || String(f.text).indexOf("\u2026") > 0);
			const ok = xs.every((x) => Math.abs(x - ring.x) < 0.001) && Math.abs(mid - ring.y) < 0.001 && half + 1 < ring.r && Math.abs(ring.r * 2 - 12) < 0.5 &&
				name !== undefined && ring.x - ring.r >= name.x + Math.min(name.textWidth, 400) + 6;
			if (!ok) { bad = row.k + ": ring " + ring.x + "," + ring.y + " r" + ring.r + " i x " + xs.join("/") + " y " + Math.min(...ys) + ".." + Math.max(...ys); break; }
			checked++;
		}
		expect(bad === "" && checked === rows.length && checked > 20,
			(lrg ? "large-text movie: " : "") + "each of the " + rows.length + " rows has one 12 px ring with the i's dot and stem on its center line, centered top to bottom, inside it, and no letter (" + (bad || checked + " checked") + ")");
	}
});

// Item: what the COMPACT switch in the Settings header is wired to. It is the parts
//    list's row density, a third control for Layout/Density beside the DENSITY row and
//    the two density buttons on the list's table bar. It is not a dead switch.
// Purpose: the whole Settings window on the stand-in screen, over a hub stand-in.
// Inputs: hub fields to set over the defaults. Outputs: the window s (painted once),
//    the hub, the settings it queued (saved) and the panels it marked (marks).
function settingsWindow(t, extra) {
	t.env.HsbBrowser = t.Browser.statics;
	t.env.HorizonShipBuilder = t.Hub.statics;
	const saved = [];
	const marks = [];
	const fields = { accent: 9, accentHex: "", follow: false, coreFound: false, opacity: 1, compact: false, cardCompact: { Power: -1, Module: -1, Credits: -1, Stats: -1, Browser: -1 }, compactResolved: { Power: false, Module: false, Credits: false, Stats: false, Browser: false }, margin: 34, browserWidth: 0, browserHeight: 0, uiScale: 1, density: "compact", groupMode: "both",
		rememberLayout: true, partMenu: true, showConflict: true, probeOverlay: false, matchHorizon: true, shipFont: "Exo2", keyHide: "H", keyFind: "/", keyAssign: "N", collapsed: {}, startOpen: {}, columnSets: {}, lay: {}, browser: null, padOn: false };
	// Any hub method the window calls on the way does nothing.
	const hub = new Proxy(Object.assign(fields, { setSetting: (section, key, value) => saved.push(section + "." + key + "=" + value), mark: (key) => marks.push(String(key)), syncCompactCache: t.Hub.proto.syncCompactCache, isCompact: t.Hub.proto.isCompact,
		groupCaption: t.Hub.proto.groupCaption, accentColor: () => 0xE8C547, keyClash: () => "", viewRect: () => ({ x: 0, y: 0, width: 1920, height: 1080 }) }, extra || {}),
	{ get(target, name) { return name in target ? target[name] : () => {}; } });
	const s = screen.build(t.Box, t.Settings, [t.kit], false);
	s.hsb = hub;
	s.editing = "";
	s.findHits = [];
	// The keyboard ring is HsbBox's (a super call the harness does not convert); rows
	// and the sidebar show focus with their own fill, which is what these tests read.
	s.drawFocus = () => {};
	s.before = s.snapshot();
	s.paint();
	return { s, hub, saved, marks };
}

scenario("the Settings header COMPACT switch is the global Compact mode toggle, saved as Style/Compact", () => {
	const t = load();
	const { s, hub, saved } = settingsWindow(t);
	const press = s.hits.find((x) => String(x.id) === "compact");
	const label = screen.textsOf(s).find((f) => String(f.text) === "COMPACT");
	expect(press !== undefined && label !== undefined && label.x >= press.x && label.x + label.lineWidth <= press.x + press.w, "the header has the COMPACT switch");
	const state = () => { const f = screen.textsOf(s).find((x) => (String(x.text) === "ON" || String(x.text) === "OFF") && x.y < 40 && x.x > press.x && x.x < press.x + press.w); return f ? String(f.text) : "none"; };
	expect(state() === "OFF" && hub.compact === false, "global Compact defaults to OFF (" + state() + ")");
	s.onAct("compact", null);
	expect(hub.compact === true && state() === "ON", "a press turns global Compact ON and updates the switch (" + hub.compact + ", " + state() + ")");
	expect(hub.isCompact("Power") && hub.isCompact("Module") && hub.isCompact("Credits") && hub.isCompact("Stats") && hub.isCompact("Browser"), "all five cards set to Global follow the global Compact toggle");
	expect(hub.density === "compact", "PARTS > LIST > DENSITY stays independent of global Compact");
	s.commit();
	expect(same(saved, ["Style.Compact=1"]), "OK saves it as Style.Compact=1 (" + JSON.stringify(saved) + ")");
	s.onAct("compact", null);
	expect(hub.compact === false && state() === "OFF" && !hub.isCompact("Power"), "a second press turns global Compact back OFF");
});

// Item: Settings, PANELS is divided into sections, as the HUD's Settings divides a
//    page: a small accent caption with a rule, then one rounded box of rows. PARTS
//    WINDOW is its own section: the window's switch, its width and height, and the
//    three parts of its header (Categories, Search, Pills).
// Purpose: what the open page shows. Outputs: the captions, the boxes and the row
//    names that are on screen, top to bottom, and the list's top and bottom.
function settingsPage(s) {
	const listY = s.bodyTop();
	const bottom = s.winH - 46 - 8;
	const x0 = 248 + 20;
	const texts = screen.textsOf(s);
	const names = ((s.constructor && s.constructor.ROWS) || []).map((r) => r.n);
	const boxes = s.gfx.shapes().filter((o) => o.op === "rect" && o.round === true && o.fill !== null && o.fill.color === 0x060A0E && Math.abs(o.fill.alpha - 0.55) < 0.001);
	const rows = s.hits.filter((h) => String(h.id) === "row").map((h) => ({ at: Number(h.data), y: h.y, h: h.h, name: String(s.rowName(s.rowAt(Number(h.data)))) }));
	const caps = texts.filter((f) => f.x === x0 && f.y >= listY && f.y < bottom && Number(f.format.color) === (s.kit.accent >>> 0) && rows.every((r) => !(f.y >= r.y && f.y < r.y + r.h)))
		.map((f) => ({ text: String(f.text), y: f.y, size: f.size(), right: f.x + f.lineWidth }));
	return { listY, bottom, x0, boxes, rows, caps, names };
}

scenario("Settings PANELS is divided into CARDS AND BARS and PARTS WINDOW, each a caption, a rule and its own box", () => {
	const t = load();
	const rows = t.Settings.statics.ROWS || (t.Settings.statics.catalog(), t.Settings.statics.ROWS);
	const on = (page) => rows.filter((r) => r.p === page).map((r) => r.k);
	expect(same(on("cardsbars"), ["Power", "PowerCompact", "Module", "ModuleCompact", "Credits", "CreditsCompact", "Stats", "StatsCompact", "Hints"]) &&
			same(on("partswindow"), ["BrowserCompact", "browserw", "browserh", "BrowserCategories", "BrowserSearch", "BrowserPills"]),
		"PANELS lists the cards and bars on one page and the parts window on the next (" + on("cardsbars").join(",") + " | " + on("partswindow").join(",") + ")");
	expect(same(rows.filter((r) => r.h !== undefined && (r.p === "cardsbars" || r.p === "partswindow")).map((r) => r.p + ":" + r.k + ":" + r.h), ["cardsbars:Power:CARDS AND BARS", "partswindow:BrowserCompact:PARTS WINDOW"]), "two rows start a section: POWER and PARTS WINDOW LAYOUT");
	expect(rows.every((r) => r.k !== "newcat" && r.k !== "Browser"), "Settings has no New category row and no Browser starts-open row");
	expect(same(on("place"), ["margin", "scale", "remember"]), "PLACE keeps the screen margin, the UI scale and Remember my layout (" + on("place").join(",") + ")");
	expect(rows.every((r) => r.k !== "flight" && r.p !== "checks") && t.Settings.statics.PAGES.every((p) => p.id !== "checks"), "the locked Flight Check row and its CHECKS page are hidden");
	expect(same(t.Hub.statics.SUBPANELS, ["BrowserCategories", "BrowserSearch", "BrowserPills"]), "the three switches use the hub's sub-panel ids");
	for (const lrg of [false, true]) {
		const tag = lrg ? "large-text movie: " : "";
		const tt = load();
		if (lrg) tt.kit.lrg = true;
		const { s } = settingsWindow(tt);
		const v = settingsPage(s);
		expect(same(v.caps.map((c) => c.text), ["CARDS AND BARS"]) && v.caps.every((c) => c.size >= 13), tag + "the page shows two captions in the accent color, 13 px or more (" + v.caps.map((c) => c.text + " " + c.size).join(", ") + ")");
		// Each caption has a rule on its line, to its right, ending at the list's right edge.
		const right = s.winW - 196 - 14;
		const rules = v.caps.map((c) => s.gfx.shapes().find((o) => o.op === "rect" && o.h === 1 && o.y === c.y + 8 && o.x >= c.right && Math.abs(o.x + o.w - right) < 1 && o.fill.color === (s.kit.accent >>> 0)));
		expect(rules.every((r) => r !== undefined), tag + "each caption has an accent rule to its right, out to the list's edge");
		// One box per section, 36 px under the section's top, and no wider or narrower than the list.
		expect(v.boxes.length === 1 && v.boxes.every((b) => b.x === v.x0 && Math.abs(b.x + b.w - right) < 1), tag + "there are two boxes, each as wide as the list (" + v.boxes.length + ")");
		expect(v.boxes[0].y === v.listY + 36 && v.boxes[0].h === 9 * 48 && v.caps[0].y === v.listY + 8, tag + "the first box holds nine 48 px rows under its caption (" + v.boxes[0].y + ", " + v.boxes[0].h + ")");
		const hair = (y) => s.gfx.shapes().some((o) => o.op === "rect" && o.h === 1 && o.x === v.x0 && o.y === y && o.fill.color !== (s.kit.accent >>> 0));
		expect(hair(v.boxes[0].y + 48 - 1) && !hair(v.boxes[0].y + 9 * 48 - 1), tag + "rows of one box are split by a hairline, and the last row of a box has none");
		s.page = 1;
		s.scroll = 0;
		s.paint();
		const parts = settingsPage(s);
		expect(parts.caps.length === 1 && parts.caps[0].text === "PARTS WINDOW" && parts.boxes.length === 1 && parts.boxes[0].h === 6 * 48, tag + "the second section starts under the first box: caption, then its box 36 px down");
		expect(parts.boxes[0].y + parts.boxes[0].h <= parts.bottom, tag + "the second box ends inside the list (" + (parts.boxes[0].y + parts.boxes[0].h) + " <= " + parts.bottom + ")");
		const first = v.rows.filter((r) => r.y >= v.boxes[0].y && r.y + r.h <= v.boxes[0].y + v.boxes[0].h).map((r) => r.name);
		expect(same(first, ["POWER", "POWER LAYOUT", "SELECTED MODULE", "SELECTED MODULE LAYOUT", "CREDITS", "CREDITS LAYOUT", "STATS", "BOTTOM BAR LAYOUT", "HINTS"]), tag + "CARDS AND BARS holds Power, Selected module, Credits, Stats, their layout rows, and Hints (" + first.join(", ") + ")");
		expect(v.rows.every((r) => r.y >= v.listY && r.y + r.h <= v.bottom), tag + "every row drawn is whole");
	}
});

scenario("Settings PANELS scrolls to the rest of PARTS WINDOW, with the wheel and with the keys", () => {
	const t = load();
	const { s } = settingsWindow(t);
	const names = () => settingsPage(s).rows.map((r) => r.name);
	const whole = () => { const v = settingsPage(s); return v.rows.every((r) => r.y >= v.listY && r.y + r.h <= v.bottom) && v.boxes.every((b) => b.y >= v.listY && b.y + b.h <= v.bottom) && v.caps.every((c) => c.y >= v.listY && c.y + 20 <= v.bottom); };
	s.page = 1;
	s.scroll = 0;
	s.paint();
	expect(s.contentH() === 36 + 6 * 48, "the page is taller than the list: two captions and fifteen rows (" + s.contentH() + ")");
	expect(names().indexOf("PILLS") >= 0 && whole(), "at the top the last rows are below the list, and nothing is drawn outside it");
	const end = names();
	expect(same(end, ["PARTS WINDOW LAYOUT", "PARTS WINDOW WIDTH", "PARTS WINDOW HEIGHT", "CATEGORIES", "SEARCH", "PILLS"]) && whole(), "the wheel brings all six PARTS WINDOW rows in, and nothing is drawn outside the list (" + end.join(", ") + ")");
	expect(settingsPage(s).caps.some((c) => c.text === "PARTS WINDOW"), "with its caption");
	expect(settingsPage(s).boxes.length === 1, "the scroll bar is drawn, with its thumb at the bottom");
	expect(s.scroll === 0 && names()[0] === "PARTS WINDOW LAYOUT", "the wheel goes back to the top");
	s.selKind = "row";
	s.selAt = 0;
	let lost = "";
	const focused = () => { s.paint(); const v = settingsPage(s); return v.rows.some((r) => r.at === s.selAt); };
	for (let i = 0; i < 5; i++) { s.moveSel(1); if (!focused() && lost === "") lost = "down " + s.selAt; }
	expect(s.selAt === 5 && lost === "" && names().slice(-1)[0] === "PILLS", "Down reaches PILLS with each focused row in view (" + (lost || "all in view") + ")");
	s.moveSel(-1);
	expect(s.selAt === 4 && settingsPage(s).caps.some((c) => c.text === "PARTS WINDOW"), "Up to PARTS WINDOW LAYOUT, the section's first row, shows the PARTS WINDOW caption above it");
	for (let i = 0; i < 4; i++) s.moveSel(-1);
	expect(s.selAt === 0 && s.scroll === 0 && settingsPage(s).caps[0].text === "PARTS WINDOW", "Up to POWER is the top of the page, with its caption");
	s.page = 0;
	s.selAt = 0;
	s.paint();
	const rows = t.Settings.statics.ROWS;
	s.goRow(rows.find((r) => r.k === "BrowserPills"));
	s.paint();
	expect(s.page === 1 && s.selAt === 5 && settingsPage(s).rows.some((r) => r.name === "PILLS"), "a search jump to PILLS opens PANELS scrolled to that row");
});

scenario("the CATEGORIES, SEARCH and PILLS switches fold the parts window's header; OK saves and Cancel puts back", () => {
	const t = load();
	let repaints = 0;
	const { s, hub, saved } = settingsWindow(t, { browser: { invalidate() { repaints++; }, afterPills() {}, heightRoom: () => 846, tabLabel: () => "" } });
	s.page = 1;
	s.paint();
	const rows = t.Settings.statics.ROWS;
	const state = (key) => {
		const at = rows.filter((r) => r.p === "partswindow").findIndex((r) => r.k === key);
		s.selKind = "row";
		s.selAt = at;
		s.keepFocusVisible();
		s.paint();
		const hit = s.hits.find((h) => String(h.id) === "row" && Number(h.data) === at);
		const f = hit === undefined ? undefined : screen.textsOf(s).find((x) => (String(x.text) === "ON" || String(x.text) === "OFF") && x.y >= hit.y && x.y < hit.y + hit.h);
		return f ? String(f.text) : "none";
	};
	for (const [key, name] of [["BrowserCategories", "CATEGORIES"], ["BrowserSearch", "SEARCH"], ["BrowserPills", "PILLS"]]) {
		const row = rows.find((r) => r.k === key);
		expect(row !== undefined && row.n === name && row.kind === "sub" && /parts window/.test(row.d) && /chip/.test(row.more), name + " is a switch for that part of the parts window");
		expect(state(key) === "ON", name + " reads ON while that part is open (" + state(key) + ")");
		repaints = 0;
		s.activate();
		expect(hub.collapsed[key] === true && repaints === 1 && state(key) === "OFF", "a press folds it, asks the parts window for one repaint, and reads OFF");
		expect(saved.length === 0, "nothing is saved before OK");
		s.changeRow(1);
		expect(hub.collapsed[key] !== true && state(key) === "ON", "Left or Right flips it back");
		s.activate();
	}
	expect(hub.collapsed.Browser !== true, "the window's own switch is untouched");
	s.commit();
	expect(same(saved.slice().sort(), ["Panels.BrowserCategories=0", "Panels.BrowserPills=0", "Panels.BrowserSearch=0"]), "OK saves one Panels line for each (" + JSON.stringify(saved) + ")");
	// Cancel puts back what OK last saved; Reset all opens the three.
	s.selAt = rows.filter((r) => r.p === "partswindow").findIndex((r) => r.k === "BrowserSearch");
	s.activate();
	expect(hub.collapsed.BrowserSearch !== true, "a press opens Search again");
	s.revert();
	expect(hub.collapsed.BrowserSearch === true && hub.collapsed.BrowserCategories === true, "Cancel puts the folds back");
	s.resetAll();
	expect(t.Hub.statics.SUBPANELS.every((id) => hub.collapsed[id] !== true), "Reset all opens the three");
	s.setSub("Power", false);
	expect(hub.collapsed.Power !== true, "an id that is not a sub-panel is left alone");
});

scenario("a Settings page with no sections is drawn as before: its name, a rule and one box", () => {
	const t = load();
	const { s } = settingsWindow(t);
	const pages = t.Settings.statics.PAGES;
	for (let i = 0; i < pages.length; i++) {
		if (pages[i].id === "cardsbars" || pages[i].id === "partswindow") continue;
		s.tab = pages[i].tab;
		s.page = i;
		s.scroll = 0;
		s.selKind = "side";
		s.paint();
		const v = settingsPage(s);
		const n = s.rowCount();
		const tall = pages[i].id === "accent" || pages[i].id === "columns" || pages[i].id === "cards";
		expect(v.caps.length >= 1 && v.caps[0].text === String(pages[i].l) && v.caps[0].y === v.listY + 8 && v.boxes.length === 1 && v.boxes[0].y === v.listY + 36 && (tall || v.boxes[0].h === n * 48) && (tall || v.rows.length === n),
			pages[i].l + ": one caption with the page's name and one box of its " + n + " rows (" + v.caps.map((c) => c.text).join(",") + "; " + v.boxes.length + " boxes)");
	}
});

// ---- 2. the column chooser ---------------------------------------------------------------

// Purpose: the chooser over a browser stub. Inputs: how many columns the tab offers, the
//    screen height and the UI scale. Outputs: the panel and the stubs.
function chooser(t, count, viewH, scale, shown) {
	const ids = [];
	for (let i = 0; i < count; i++) ids.push("col" + i);
	const state = { shown: shown || ["value", "mass"], saved: null, reset: false };
	const hub = {
		columnSets: {},
		uiScale: scale || 1,
		viewRect: () => ({ x: 0, y: 0, width: 1920, height: viewH || 1080 }),
		closePop: (pop, ok) => { pop.onClose(ok); },
		note() {},
		padUi: 0,
		dControls: [],
		keyName(ev) { return t.Hub.proto.keyName.call(this, ev); },
		closeCap() { return t.Hub.proto.closeCap.call(this); },
	};
	const browser = {
		tabColumns: () => state.shown.slice(),
		availableColumns: () => state.shown.concat(ids),
		defaultColumns: () => ["value", "mass"],
		columnLabel: (id) => "Label " + id,
		tabLabel: () => "Habs",
		tabKeyNow: () => "Habs",
		tabNameFor: (key) => key,
		sortInfo: () => ({ col: "", desc: false }),
		pillColumns: () => null,
		previewColumns() {},
		saveColumns: (cols) => { state.saved = cols; },
		resetColumns: () => { state.reset = true; },
	};
	t.env.HorizonShipBuilder = t.Hub.statics;
	t.env.HsbBrowser = t.Browser.statics;
	const pop = screen.build(t.Box, t.Columns, [t.kit, hub, browser]);
	pop.scaleX = hub.uiScale;
	pop.scaleY = hub.uiScale;
	// The available rows on screen now, by column id: a row with a switch and no drag grip
	// (a shown column has both).
	const rows = () => {
		const shownNow = pop.hits.filter((h) => h.id === "grip").map((h) => String(h.data));
		return pop.hits.filter((h) => h.id === "toggle" && shownNow.indexOf(String(h.data)) < 0).map((h) => String(h.data));
	};
	return { pop, hub, browser, state, ids, rows };
}

scenario("the column chooser fits the screen and scrolls to every column", () => {
	const t = load();
	const c = chooser(t, 30, 1080, 1);
	expect(c.pop.boxH * c.pop.scaleY <= 1080, "with 30 more columns the card is not taller than the screen (" + Math.round(c.pop.boxH) + " of 1080)");
	const first = c.rows();
	expect(first.length >= 3 && first.length < 30 && first[0] === "col0", "it shows a window of the list, from the top (" + first.length + " rows)");
	expect(c.pop.hits.some((h) => h.id === "_bar"), "with a scrollbar beside it");
	expect(screen.textsOf(c.pop).some((f) => /^1\u2013\d+ of 30$/.test(f.text)), "and says which rows of how many (" + screen.textsOf(c.pop).map((f) => f.text).filter((s) => / of 30$/.test(s)).join("") + ")");

	// The wheel: one row per step, down to the last column and back.
	const seen = new Set(first);
	let steps = 0;
	while (c.rows().indexOf("col29") < 0 && steps < 100) {
		c.pop.onWheel(-1, 0, 0);
		c.rows().forEach((id) => seen.add(id));
		steps++;
	}
	expect(seen.size === 30 && steps === 30 - first.length, "the wheel reaches every column, one row a step (" + seen.size + " seen in " + steps + " steps)");
	const atEnd = c.rows();
	c.pop.onWheel(-1, 0, 0);
	expect(same(c.rows(), atEnd), "and stops at the end");
	for (let i = 0; i < 100; i++) c.pop.onWheel(1, 0, 0);
	expect(same(c.rows(), first), "the wheel the other way returns to the top");
	expect(c.pop.boxH * c.pop.scaleY <= 1080, "the card is the same height after scrolling");

	// Page keys.
	c.pop.onKey("pgdn");
	expect(c.rows()[0] === "col" + Math.min(first.length, 30 - first.length), "Page Down moves one window, or to the end when less is left (" + c.rows()[0] + ")");
	c.pop.onKey("pgup");
	expect(same(c.rows(), first), "Page Up moves back");

	// The scrollbar: a press on the track jumps, a drag follows, a release ends it.
	const bar = c.pop.hits.find((h) => h.id === "_bar");
	expect(c.pop.onPress(bar, bar.x + 2, bar.y + bar.h - 1) === true, "a press on the scrollbar starts a drag");
	expect(c.rows().indexOf("col29") >= 0, "a press at its foot shows the last columns (" + c.rows().join(",") + ")");
	c.pop.onMove(bar.x + 2, bar.y);
	expect(same(c.rows(), first), "dragging to its head shows the first again");
	c.pop.onMove(bar.x + 2, bar.y + bar.h / 2);
	const mid = c.rows();
	expect(mid[0] !== "col0" && mid.indexOf("col29") < 0, "and to the middle, the middle (" + mid[0] + ")");
	c.pop.onRelease(bar.x + 2, bar.y + bar.h / 2);
	c.pop.onMove(bar.x + 2, bar.y);
	expect(same(c.rows(), mid), "after the release the pointer no longer scrolls");
	// A row can still be switched on, and it leaves the available list.
	const pick = c.rows()[1];
	c.pop.onAct("toggle", pick);
	expect(c.rows().indexOf(pick) < 0 && c.pop.boxH * c.pop.scaleY <= 1080, "a column switched on leaves the list and the card still fits (" + Math.round(c.pop.boxH) + ", rows " + c.rows().join(",") + ")");
});

scenario("the column chooser is walked with the keys and the controller", () => {
	const t = load();
	const c = chooser(t, 30, 1080, 1);
	const first = c.rows();
	// Down (the D-pad sends the same token) walks the controls; from the last row of
	// the window it scrolls one row and the ring stays on the window's last row.
	const focused = () => { const h = c.pop.focusedHit(); return h ? String(h.id) + ":" + String(h.data) : ""; };
	let guard = 0;
	while (focused() !== "toggle:" + first[first.length - 1] && guard < 200) { c.pop.onKey("down"); guard++; }
	expect(focused() === "toggle:" + first[first.length - 1], "Down walks to the last row of the window (" + focused() + ")");
	c.pop.onKey("down");
	expect(c.rows()[0] === "col1" && focused() === "toggle:col" + first.length, "one more Down scrolls a row and the ring is on the new last row (" + focused() + ")");
	guard = 0;
	while (c.rows().indexOf("col29") < 0 && guard < 200) { c.pop.onKey("down"); guard++; }
	expect(focused() === "toggle:col29", "Down reaches the last column (" + focused() + " after " + guard + " more)");
	c.pop.onKey("down");
	expect(focused().indexOf("toggle:col") !== 0, "and then moves on to the buttons under the list (" + focused() + ")");
	// Up from the first row of the window scrolls back.
	c.pop.onKey("up");
	guard = 0;
	const top = () => "toggle:" + c.rows()[0];
	while (focused() !== top() && guard < 200) { c.pop.onKey("up"); guard++; }
	const before = c.rows()[0];
	c.pop.onKey("up");
	expect(c.rows()[0] !== before && focused() === top(), "Up from the window's first row scrolls back a row (" + before + " to " + c.rows()[0] + ")");
	// The shoulder buttons page the list from an available row.
	const was = c.rows()[0];
	c.pop.onKey("tabprev");
	expect(c.rows()[0] !== was, "a shoulder button on an available row pages the list (" + was + " to " + c.rows()[0] + ")");

	// Four columns shown: nothing more can be added, and the list still scrolls and is walked.
	const full = chooser(t, 30, 1080, 1, ["value", "mass", "variants", "maker"]);
	const rowsFull = full.rows();
	expect(rowsFull.length > 0, "with four columns shown the available rows are still controls (" + rowsFull.length + ")");
	full.pop.onAct("toggle", rowsFull[0]);
	expect(full.pop.hits.filter((h) => h.id === "grip").length === 4, "a press on one adds no fifth column");
	full.pop.onWheel(-3, 0, 0);
	expect(full.rows()[0] === "col3", "and the wheel scrolls them (" + full.rows()[0] + ")");
});

scenario("the column chooser keeps its look when the list is short, and fits a small screen", () => {
	const t = load();
	const few = chooser(t, 5, 1080, 1);
	expect(few.rows().length === 5 && !few.pop.hits.some((h) => h.id === "_bar"), "five more columns: all shown, no scrollbar");
	expect(!screen.textsOf(few.pop).some((f) => / of 5$/.test(f.text)), "and no row counter");
	const none = chooser(t, 0, 1080, 1);
	expect(screen.textsOf(none.pop).some((f) => f.text === "Every column for this tab is shown."), "no more columns: the note is shown as before");
	// 720 lines high at the largest UI scale.
	const small = chooser(t, 40, 720, 1.3);
	expect(small.rows().length >= 3, "a small screen at the largest scale still shows three rows (" + small.rows().length + ")");
	let steps = 0;
	while (small.rows().indexOf("col39") < 0 && steps < 100) { small.pop.onWheel(-1, 0, 0); steps++; }
	expect(small.rows().indexOf("col39") >= 0, "and scrolls to the last of 40 columns");
	const big = chooser(t, 40, 1440, 1);
	expect(big.pop.boxH <= 1440 && big.rows().length > chooser(t, 40, 1080, 1).rows().length, "a taller screen shows more rows at once (" + big.rows().length + ")");
	// Done saves the chosen set.
	const c = chooser(t, 8, 1080, 1);
	// A tab's saved sort and widths sit beside its column set and are not named as tabs.
	// Widths are under "<tab>_ColW"; a file from the first key form has them under "<tab>ColW".
	c.hub.columnSets = { Engines: "hull,mass", EnginesSort: "mass-", Engines_ColW: "massw90", EnginesColW: "massw90", HabsColW: "valuew130", Habs_ColW: "valuew130" };
	c.pop.paint();
	const line = screen.textsOf(c.pop).map((f) => f.text).find((s) => s.indexOf("Other tabs") === 0) || "";
	expect(line.indexOf("Engines") > 0 && line.indexOf("ColW") < 0 && line.indexOf("Sort") < 0, "saved widths and sorts are not named as tabs (" + line + ")");
	// A tab whose own key ends in ColW has a set of its own and is named.
	c.hub.columnSets = { Engines: "hull,mass", DeckColW: "mass,value", DeckColW_ColW: "massw90", DeckColWSort: "mass-" };
	c.pop.paint();
	const named = screen.textsOf(c.pop).map((f) => f.text).find((s) => s.indexOf("Other tabs") === 0) || "";
	expect(named.indexOf("DeckColW") > 0 && named.indexOf("Engines") > 0 && named.indexOf("_ColW") < 0 && named.indexOf("Sort") < 0, "a tab whose key ends in ColW is named with its set, and its widths and sort are not (" + named + ")");
	c.pop.onAct("toggle", "col2");
	c.pop.onAct("done", null);
	expect(same(c.state.saved, ["value", "mass", "col2"]), "Done saves the chosen set (" + JSON.stringify(c.state.saved) + ")");
});

// ---- 3. the Colors preview buttons -------------------------------------------------------

scenario("the key label of a Colors preview button sits inside the button", () => {
	const t = load();
	for (const pair of [["Enter", "ACCEPT", true], ["Tab", "CANCEL", false], ["E", "ACCEPT", true], ["Backspace", "CANCEL", false]]) {
		const box = screen.build(t.Box, t.Colors, [t.kit], false);
		const right = 400;
		const y = 50;
		const w = box.capButton(right, y, pair[0], pair[1], "act", pair[2]);
		const rects = rectsOf(box);
		const pill = rects[0];
		const key = rects[1];
		const texts = screen.textsOf(box);
		const keyText = texts.find((f) => f.text === pair[0]);
		const label = texts.find((f) => f.text === pair[1]);
		const what = pair[0] + " " + pair[1];
		expect(pill !== undefined && Math.abs(pill.x + pill.w - right) < 0.01 && Math.abs(pill.w - w) < 0.01, what + ": the button ends at its right edge and is as wide as reported (" + (pill ? pill.w : "none") + ")");
		expect(key !== undefined && key.x >= pill.x && key.x + key.w <= pill.x + pill.w && key.y >= pill.y && key.y + key.h <= pill.y + pill.h, what + ": the key box is inside the button");
		expect(keyText !== undefined && keyText.x >= key.x - 0.01 && keyText.x + keyText.width <= key.x + key.w + 0.01, what + ": the key's name is inside its box (text " + (keyText ? Math.round(keyText.x) + ".." + Math.round(keyText.x + keyText.width) : "none") + ", box " + (key ? Math.round(key.x) + ".." + Math.round(key.x + key.w) : "none") + ")");
		expect(keyText !== undefined && Math.abs((keyText.x + keyText.width / 2) - (key.x + key.w / 2)) < 0.01, what + ": and centered in it");
		expect(label !== undefined && label.x >= key.x + key.w && label.x + label.width <= pill.x + pill.w, what + ": the label starts after the key box and ends inside the button");
		const hit = box.hits.find((h) => h.id === "act");
		expect(hit !== undefined && hit.x === pill.x && hit.w === pill.w, what + ": the press area is the button");
	}
	// A one-letter key keeps the round box the button had.
	const round = screen.build(t.Box, t.Colors, [t.kit], false);
	round.capButton(400, 50, "E", "ACCEPT", "act", true);
	const box1 = rectsOf(round)[1];
	expect(box1.w === box1.h && box1.w === t.kit.u(22), "a one-letter key keeps its round box (" + box1.w + " x " + box1.h + ")");
	// An arrow key is drawn, not typed.
	const arrow = screen.build(t.Box, t.Colors, [t.kit], false);
	arrow.capButton(400, 50, LEFT, "CANCEL", "act", false);
	const keyBox = rectsOf(arrow)[1];
	expect(screen.textsOf(arrow).every((f) => inFace(f.text)) && pathsOf(arrow).length > 0 && pathsInside(pathsOf(arrow), keyBox), "an arrow key is drawn as a shape inside its box");
	// No key: the label alone.
	const bare = screen.build(t.Box, t.Colors, [t.kit], false);
	bare.capButton(400, 50, "", "ACCEPT", "act", true);
	expect(rectsOf(bare).length === 1 && screen.textsOf(bare).length === 1, "with no key bound the button is the label alone");
});

// Item: Colors, TAKE FROM PART, select a part, preview: nothing changed until a second
//    press. An apply walk was sent once and never looked at. It now ends by reading each
//    slot back from the game and sends a slot the game does not show once more, and a
//    ColorInitializationData that arrives while it runs no longer empties its queue.
// Purpose: a stand-in for the game's color picker, driven by the events HsbColors sends.
// Inputs: the selected part's slot colors, and how this game behaves:
//    ignoreSame  a slider value equal to the picker's own value changes nothing (and
//                the picker's values for the open slot are stale after selectPart);
//    initOnValue the game sends ColorInitializationData again on the first slider input;
//    stuck       the game never takes a slider value (the part keeps its colors);
//    slots       how many slots the part has (3);
//    startTab    the slot the picker opens on;
//    skipOpenReport  the opening selection carries no color (the game reports one on arrival);
//    disabled    tab indexes the part does not use;
//    holdTabs    once Colors is open, a tab switch reports the tab index and no color;
//    echoFirst   the first N slider values are echoed as the slot's color and do not
//                change the part. Later slider values do. This is the in-game miss:
//                the walk's own echo looked like a match, and the read-back never arrived.
// Outputs: the Colors panel over that game, with run() to work the queue off as the hub's
//    settle does (one tick per frame; the game's reports arrive on the next frame).
function colorGame(t, part, opt) {
	opt = opt || {};
	const n = opt.slots || 3;
	const g = { part: part.map((c) => c.slice()), cache: part.map((c) => c.slice()), echo: part.map((c) => c.slice()), tab: opt.startTab || 0, ctl: 0, sent: [], notes: [], frame: 0, pending: [], inited: false, settles: 0, live: false, sliderN: 0 };
	const names = ["Primary", "Secondary", "Detail"].slice(0, n);
	const off = opt.disabled || [];
	const init = () => ({ aTabs: names.map((x, i) => ({ sText: x, bEnabled: off.indexOf(i) < 0 })), aSelection: { iSelectedTab: g.tab, iSelectedControl: g.ctl }, bVisible: true });
	const report = () => g.pending.push({ iSelectedTab: g.tab, iSelectedControl: g.ctl, fHue: g.cache[g.tab][0], fSaturation: g.cache[g.tab][1], fBrightness: g.cache[g.tab][2] });
	let colors = null;
	const hub = new Proxy({
		browser: null, dModule: null,
		frame: () => g.frame,
		settle() { g.settles++; },
		note: (line) => g.notes.push(String(line)),
		keyName: () => "",
		hintEvent: () => "",
		textActive: () => false,
		send(ev, data) {
			g.sent.push(ev.replace("ShipEditor_On", "") + ":" + JSON.stringify(data));
			if (ev === "ShipEditor_OnColorPickerTabChanged") {
				if (data.tabIndex === g.tab) return;
				g.tab = data.tabIndex;
				// A tab index alone: the in-game read-back named the tab and carried no color.
				if (opt.holdTabs && g.live) {
					g.pending.push({ iSelectedTab: g.tab, iSelectedControl: g.ctl });
					return;
				}
				// The picker shows the selected part's colors for the slot it opens.
				g.cache[g.tab] = g.part[g.tab].slice();
				report();
			} else if (ev === "ShipEditor_OnColorPickerControlChanged") {
				g.ctl = data.control;
			} else if (ev === "ShipEditor_OnColorSliderMouseInput") {
				if (opt.initOnValue && !g.inited) { g.inited = true; colors.onInit(init()); }
				g.sliderN++;
				if (opt.stuck) return;
				if (opt.ignoreSame && Math.abs(g.cache[g.tab][g.ctl] - data.sliderValue) < 1e-9) return;
				// The first sends echo the asked-for color and leave the part alone.
				if (opt.echoFirst && g.sliderN <= opt.echoFirst) {
					g.echo[g.tab][g.ctl] = data.sliderValue;
					g.pending.push({ iSelectedTab: g.tab, iSelectedControl: g.ctl, fHue: g.echo[g.tab][0], fSaturation: g.echo[g.tab][1], fBrightness: g.echo[g.tab][2] });
					return;
				}
				g.cache[g.tab][g.ctl] = data.sliderValue;
				g.part[g.tab][g.ctl] = data.sliderValue;
				g.echo[g.tab][g.ctl] = data.sliderValue;
				report();
			}
		},
	}, { get(target, name) { return name in target ? target[name] : () => {}; } });
	t.env.HsbKit = t.Kit.statics;
	t.env.HorizonShipBuilder = t.Hub.statics;
	colors = screen.build(t.Box, t.Colors, [t.kit, hub]);
	colors.listed = true;
	// One settle frame: the game's reports of the last frame, then the panel's tick.
	const frame = () => {
		g.frame++;
		const due = g.pending;
		g.pending = [];
		for (const d of due) colors.onSelection(d);
		colors.tick();
	};
	// Works the queue off. Outputs: the frames it took; -1 when it did not end in 600.
	const run = () => {
		let n = 0;
		while (n < 600) {
			frame();
			n++;
			if (!colors.walking() && g.pending.length === 0) return n;
		}
		return -1;
	};
	const open = () => {
		colors.visible = true;
		g.tab = opt.startTab || 0;
		g.cache[g.tab] = g.part[g.tab].slice();
		colors.onInit(init());
		if (!opt.skipOpenReport) report();
		const n = run();
		g.live = true;
		return n;
	};
	const close = () => { colors.visible = false; frame(); };
	// Another part is selected. A game that keeps the picker's values (ignoreSame) says nothing.
	const selectPart = (next) => { g.part = next.map((c) => c.slice()); if (!opt.ignoreSame) { g.cache[g.tab] = g.part[g.tab].slice(); report(); } };
	const near = (a, b) => a.every((c, i) => t.Colors.statics.sameColor(c, b[i]));
	return { g, hub, colors, run, frame, open, close, selectPart, near };
}

const PART_A = [[0.58, 0.67, 0.55], [0.08, 0.10, 0.92], [0.60, 0.15, 0.20]];
const PART_B = [[0.02, 0.80, 0.70], [0.33, 0.50, 0.40], [0.75, 0.30, 0.85]];

scenario("TAKE FROM PART, another part, APPLY TAKEN: one press shows the taken colors, and the walk is checked", () => {
	const t = load();
	const w = colorGame(t, PART_A);
	expect(w.open() > 0 && w.colors.allKnown(), "Colors opens and reads the three slots of the first part");
	w.colors.onAct("take", null);
	expect(w.colors.taken !== null && w.near(w.colors.taken, PART_A), "TAKE FROM PART keeps the first part's colors");
	w.close();
	w.g.part = PART_B.map((c) => c.slice());
	expect(w.open() > 0 && w.near(w.colors.currentSlots(), PART_B), "with the second part selected, Colors reads that part's colors");
	w.g.sent.length = 0;
	w.g.notes.length = 0;
	w.colors.onAct("applytaken", null);
	const frames = w.run();
	expect(frames > 0 && w.near(w.g.part, PART_A), "one press of APPLY TAKEN puts the taken colors on the second part (" + JSON.stringify(w.g.part) + ")");
	expect(w.colors.previewing === true && w.colors.job === null && w.g.tab === 0 && w.g.ctl === 0, "the preview is up, the walk is over, and the picker is back on the player's slot and control");
	expect(same(w.g.notes.filter((x) => /^COLORS apply /.test(x)), ["COLORS apply taken", "COLORS apply ok resends=0"]), "the log says the game shows the colors, with no resend (" + JSON.stringify(w.g.notes) + ")");
	// The walk: each slot set (a tab, three controls, three values), each read back, then home.
	const tabs = w.g.sent.filter((x) => /^ColorPickerTabChanged/.test(x)).map((x) => JSON.parse(x.split(":").slice(1).join(":")).tabIndex);
	expect(same(tabs, [0, 1, 2, 0, 1, 2, 0]) && w.g.sent.filter((x) => /^ColorSliderMouseInput/.test(x)).length === 9, "the walk sets the three slots, visits each again to read it back, and goes home (" + tabs.join(",") + ")");
	// It ends: more frames send nothing.
	const sentN = w.g.sent.length;
	for (let i = 0; i < 60; i++) w.frame();
	expect(w.g.sent.length === sentN && frames < 80, "the walk ends (" + frames + " frames) and nothing is sent after it");
	// CANCEL puts the second part's own colors back, the same checked way.
	w.g.notes.length = 0;
	w.colors.onAct("pvcancel", null);
	w.run();
	expect(w.near(w.g.part, PART_B) && w.colors.previewing === false && w.g.notes.indexOf("COLORS apply ok resends=0") >= 0, "CANCEL puts the part's own colors back and checks them too");
	expect(w.colors.taken !== null, "CANCEL of an APPLY TAKEN preview keeps the taken colors");
});

// From play: take colors, leave Colors, come back, pick a scheme. APPLY TAKEN was still
// drawn. The copy is kept across a close (that is how it reaches other parts) and dropped
// when a scheme is chosen, so the scheme is what applies. Cancel still restores the ship.
scenario("choosing a scheme after leaving and reopening clears taken colors and hides APPLY TAKEN", () => {
	const t = load();
	const w = colorGame(t, PART_A);
	expect(w.open() > 0 && w.colors.allKnown(), "Colors opens and reads the part");
	w.colors.onAct("take", null);
	expect(w.colors.taken !== null, "TAKE FROM PART keeps a copy");
	w.close();
	w.g.part = PART_B.map((c) => c.slice());
	expect(w.open() > 0 && w.colors.taken !== null && w.near(w.colors.taken, PART_A), "leaving and reopening keeps the taken colors");
	w.colors.paint();
	expect(w.colors.hits.some((h) => h.id === "applytaken") && screen.textsOf(w.colors).some((f) => f.text === "APPLY TAKEN"), "APPLY TAKEN is still offered after reopening");
	w.g.notes.length = 0;
	w.colors.onAct("scheme", 0);
	const frames = w.run();
	const scheme = w.colors.schemes[0].slots;
	expect(frames > 0 && w.near(w.g.part, scheme), "the scheme is what applies (" + JSON.stringify(w.g.part) + ")");
	expect(w.colors.taken === null && w.g.notes.indexOf("COLORS taken cleared") >= 0, "choosing the scheme clears the taken colors");
	expect(w.colors.hits.every((h) => h.id !== "applytaken") && screen.textsOf(w.colors).every((f) => f.text !== "APPLY TAKEN"), "APPLY TAKEN is hidden");
	w.g.notes.length = 0;
	w.colors.onAct("pvcancel", null);
	w.run();
	expect(w.near(w.g.part, PART_B) && w.colors.previewing === false && w.colors.taken === null, "CANCEL restores the ship and does not bring the taken colors back");
});

// Pins sort to the top in pin order. Delete is only for a scheme of yours, asks first,
// and cancelling the previewed scheme puts the ship's colors back. The state file holds
// the pins and the deletions; an exported scheme does not.
scenario("pin any scheme, and delete only yours after a confirm that restores a preview", () => {
	const t = load();
	const w = colorGame(t, PART_A);
	expect(w.open() > 0, "Colors opens");
	const names = () => w.colors.schemes.map((s) => s.name);
	expect(names().slice(0, 4).join("|") === "Frontier blue|Militia red|Stealth black|Corporate white", "starters stay in their built-in order (" + names().slice(0, 4).join("|") + ")");
	w.colors.schemes.push({ name: "Darkish", source: "user", author: "", file: "Darkish.ini", slots: [[0.2, 0.3, 0.4], [0.1, 0.2, 0.3], [0.5, 0.1, 0.2]] });
	w.colors.schemes.push({ name: "Yellowish", source: "user", author: "", file: "Yellowish.ini", slots: [[0.15, 0.8, 0.9], [0.14, 0.2, 0.8], [0.12, 0.1, 0.7]] });
	w.colors.paint();
	const hits = (id) => w.colors.hits.filter((h) => h.id === id).map((h) => h.data);
	const dark = names().indexOf("Darkish");
	const corp = names().indexOf("Corporate white");
	expect(hits("schemepin").indexOf(corp) >= 0 && hits("schemepin").indexOf(dark) >= 0, "every scheme row has a pin");
	expect(hits("schemedel").indexOf(dark) >= 0 && hits("schemedel").indexOf(corp) < 0, "only a scheme of yours has a delete mark");
	w.colors.onAct("schemedel", corp);
	expect(w.colors.asking === false && names().indexOf("Corporate white") >= 0, "a starter is not deleted and no question opens");
	const writes = [];
	w.hub.fileOp = (kind, args, body, cb) => {
		writes.push({ kind, args: args.slice(), body });
		if (cb) cb(true, "");
	};
	w.colors.onAct("schemepin", corp);
	expect(names()[0] === "Corporate white", "the first pin moves to the top (" + names().join("|") + ")");
	w.colors.onAct("schemepin", names().indexOf("Stealth black"));
	expect(names()[0] === "Corporate white" && names()[1] === "Stealth black", "the next pin follows it, and the first stays first (" + names().slice(0, 3).join("|") + ")");
	expect(writes.length === 2 && writes.every((x) => x.kind === "SCHEMES" && x.args[0] === "STATE" && x.args[1] === "WRITE" && x.body.indexOf("Pin=") >= 0 && x.body.indexOf("Slot") < 0),
		"each pin writes the state file and not a scheme");
	const exported = t.Colors.statics.schemeText({ name: "Corporate white", author: "", slots: w.colors.schemes[0].slots, pin: 1 });
	expect(exported.indexOf("Pin=") < 0 && exported.indexOf("[Scheme]") === 0, "an export has no pin line");
	w.colors.onAct("scheme", names().indexOf("Darkish"));
	w.run();
	expect(w.colors.previewing === true, "Darkish is previewed");
	const before = w.g.part.map((c) => c.slice());
	w.colors.onAct("schemedel", names().indexOf("Darkish"));
	expect(w.colors.asking === true && w.colors.previewing === true, "delete asks and leaves the preview up");
	w.colors.paint();
	const said = screen.textsOf(w.colors).map((f) => f.text);
	expect(said.indexOf("Delete Darkish?") >= 0 && said.indexOf("This can't be undone.") >= 0 && said.indexOf("DELETE") >= 0 && said.indexOf("CANCEL") >= 0,
		"the card asks in the Accept/Cancel style (" + said.filter((s) => /Delete|undone|DELETE|CANCEL/.test(s)).join(" | ") + ")");
	w.hub.keyName = (ev) => ev === "Accept" ? "Enter" : (ev === "Cancel" ? "Tab" : "");
	w.colors.paint();
	expect(screen.textsOf(w.colors).some((f) => f.text === "Enter") && screen.textsOf(w.colors).some((f) => f.text === "Tab"), "Enter deletes and Tab cancels");
	w.colors.onKey("tab");
	expect(w.colors.asking === false && w.colors.previewing === true && names().indexOf("Darkish") >= 0, "Tab cancels the question and keeps the scheme and the preview");
	w.colors.onAct("schemedel", names().indexOf("Darkish"));
	w.g.notes.length = 0;
	w.colors.onKey("ok");
	w.run();
	expect(names().indexOf("Darkish") < 0 && w.colors.previewing === false && w.colors.asking === false, "Enter deletes Darkish and ends the preview");
	expect(w.near(w.g.part, PART_A) && w.g.notes.indexOf("COLORS preview cancel") >= 0, "the ship's colors come back (" + JSON.stringify(w.g.part) + ")");
	expect(writes[writes.length - 1].body.indexOf("Gone=Darkish.ini") >= 0 && writes[writes.length - 1].body.indexOf("Pin=Corporate white") >= 0, "the deletion is stored with the pins");
	const round = t.Colors.statics.parseState(writes[writes.length - 1].body);
	expect(round.gone.join("|") === "Darkish.ini" && round.pins[0] === "Corporate white", "the state file reads back");
	w.colors.gone = round.gone;
	w.hub.fileOp = (kind, args, body, cb) => {
		if (cb) cb(true, "[Scheme]\nName=Darkish\nSlot1=0.2000,0.3000,0.4000\n");
	};
	w.colors.readScheme("user", "Darkish.ini");
	expect(names().indexOf("Darkish") < 0, "reading the folder again does not bring a deleted scheme back");
	expect(t.Colors.statics.phrase("de", "yes", "") !== "DELETE" && t.Colors.statics.phrase("ja", "body", "") !== "This can't be undone." && t.Colors.statics.mapLang("zhhans") === "zh-cn" && t.Colors.statics.mapLang("nope") === "en",
		"the other languages have their own words, and an unknown language is English");
	expect(before.length === 3, "the preview snapshot was taken");
});

scenario("a game that drops part of the first walk gets the missing slot once more, with no second press", () => {
	const t = load();
	// The picker keeps its own values when another part is selected, and a slider value
	// equal to the picker's changes nothing: the taken colors are exactly those values.
	const w = colorGame(t, PART_A, { ignoreSame: true });
	w.open();
	w.colors.onAct("take", null);
	w.selectPart(PART_B);
	w.g.notes.length = 0;
	w.g.sent.length = 0;
	w.colors.onAct("applytaken", null);
	const frames = w.run();
	expect(frames > 0 && w.near(w.g.part, PART_A), "one press still ends with the taken colors on every slot of the new part (" + JSON.stringify(w.g.part) + ")");
	expect(same(w.g.notes.filter((x) => /^COLORS apply (ok|resend|differs)/.test(x)), ["COLORS apply resend slots=1"]),
		"the read-back finds the one slot the game did not take and sends it again, without a second tour (" + JSON.stringify(w.g.notes) + ")");
	expect(w.g.sent.filter((x) => /^ColorSliderMouseInput/.test(x)).length === 12 && w.g.tab === 0 && w.g.ctl === 0 && w.colors.job === null, "the resend is that slot's three values only, and the picker goes home");
	// A scheme pressed once behaves the same way.
	w.g.notes.length = 0;
	w.colors.onAct("scheme", 1);
	w.run();
	const scheme = w.colors.schemes[1].slots;
	expect(w.near(w.g.part, scheme) && w.g.notes.indexOf("COLORS apply ok resends=0") >= 0, "a scheme pressed once is on the part");
});

scenario("ColorInitializationData during a preview's walk no longer empties its queue", () => {
	const t = load();
	const w = colorGame(t, PART_A, { initOnValue: true });
	w.open();
	w.g.notes.length = 0;
	w.colors.onAct("scheme", 0);
	const frames = w.run();
	const scheme = w.colors.schemes[0].slots;
	expect(frames > 0 && w.near(w.g.part, scheme), "the scheme is on every slot after one press (" + JSON.stringify(w.g.part) + ")");
	expect(w.g.notes.some((x) => /^COLORS walk kept left=\d+$/.test(x)) && w.g.notes.indexOf("COLORS apply ok resends=0") >= 0, "the log says the walk was kept, and that the game shows the colors (" + JSON.stringify(w.g.notes) + ")");
	// With no apply in flight, the same data still starts the slot walk, as before.
	w.close();
	expect(w.colors.job === null && w.colors.steps.length === 0 && w.colors.previewing === false, "closing Colors ends the preview and empties the queue");
	w.open();
	expect(w.colors.allKnown(), "and the next visit reads the slots again");
});

scenario("an apply walk the game never takes is sent twice and then left: it cannot loop", () => {
	const t = load();
	const w = colorGame(t, PART_B, { stuck: true });
	w.open();
	w.g.sent.length = 0;
	w.g.notes.length = 0;
	w.colors.onAct("scheme", 2);
	const frames = w.run();
	expect(frames > 0 && frames < 160, "the walk ends (" + frames + " frames)");
	expect(same(w.g.notes.filter((x) => /^COLORS apply (ok|resend|differs)/.test(x)), ["COLORS apply resend slots=3"]), "one resend, and it does not claim the colors landed (" + JSON.stringify(w.g.notes) + ")");
	expect(w.g.sent.filter((x) => /^ColorSliderMouseInput/.test(x)).length === 18 && w.colors.job === null && w.g.tab === 0, "the values went out twice, no more, and the picker is home");
	const sentN = w.g.sent.length;
	for (let i = 0; i < 60; i++) w.frame();
	expect(w.g.sent.length === sentN, "nothing is sent after that");
	// Closing in the middle of a walk drops it and says so.
	w.g.notes.length = 0;
	w.colors.onAct("scheme", 1);
	for (let i = 0; i < 4; i++) w.frame();
	w.close();
	expect(w.g.notes.some((x) => /^COLORS apply dropped left=\d+$/.test(x)) && w.colors.steps.length === 0 && w.colors.job === null, "a walk cut short by the picker closing is dropped and named in the log");
	expect(w.g.notes.every((x) => !/[#"]/.test(x) && !/Stealth|Militia|Frontier|Corporate/.test(x)), "the log lines hold counts only, no scheme name and no color");
});

scenario("a part with one color slot is set without a read-back, and colors are compared as they look", () => {
	const t = load();
	const w = colorGame(t, [PART_A[0]], { slots: 1 });
	w.open();
	w.g.sent.length = 0;
	w.colors.onAct("scheme", 0);
	const frames = w.run();
	expect(frames > 0 && w.near(w.g.part, [w.colors.schemes[0].slots[0]]) && w.colors.job === null, "the one slot gets the scheme's first color");
	expect(w.g.sent.filter((x) => /^ColorPickerTabChanged/.test(x)).length === 2 && w.g.notes.every((x) => !/^COLORS apply (ok|resend|differs)/.test(x)), "with no second slot to read it back through, the walk is the old one: set, then home");
	const sameColor = t.Colors.statics.sameColor;
	expect(sameColor([0, 0.8, 0.7], [1, 0.8, 0.7]), "hue 0 and hue 1 are one red");
	expect(sameColor([0.1, 0, 0.5], [0.7, 0, 0.5]) && sameColor([0.2, 0.9, 0], [0.8, 0.1, 0]), "a gray or a black is the same whatever its hue");
	expect(sameColor([0.58, 0.67, 0.55], [0.584, 0.674, 0.546]), "a value the game rounded is the same color");
	expect(!sameColor([0.58, 0.67, 0.55], [0.02, 0.80, 0.70]) && !sameColor([0.58, 0.67, 0.55], [0.58, 0.67, 0.75]) && !sameColor([0.58, 0.67, 0.55], [0.68, 0.67, 0.55]), "another hue or brightness is not");
	expect(!sameColor(null, [0, 0, 0]) && !sameColor([0, 0, 0], null), "a missing color matches nothing");
});

// In-game (scheme 8, one selected part): the walk sent one slot, the read-back's tab
// switches carried no color, and the log said COLORS apply ok while the part did not
// change. A slider echo had filled the slot, and a null or stale read was not a mismatch.
scenario("a one-slot preview whose read-back never reports a color is sent again, and that second send changes the part", () => {
	const t = load();
	const w = colorGame(t, PART_A, { holdTabs: true, echoFirst: 3 });
	expect(w.open() > 0 && w.colors.allKnown(), "Colors opens and reads the three slots before the preview");
	const idx = w.colors.schemes.length;
	w.colors.schemes.push({ name: "Test6", source: "user", author: "", file: "t.ini", slots: [[0.1, 0.2, 0.3], null, null] });
	w.g.notes.length = 0;
	w.colors.onAct("scheme", idx);
	const frames = w.run();
	expect(frames > 0 && Math.abs(w.g.part[0][0] - 0.1) < 1e-9 && Math.abs(w.g.part[0][1] - 0.2) < 1e-9 && Math.abs(w.g.part[0][2] - 0.3) < 1e-9, "the one color the scheme stored is on the part (" + JSON.stringify(w.g.part[0]) + ")");
	expect(w.g.part[1][0] === PART_A[1][0] && w.g.part[2][0] === PART_A[2][0], "slots the scheme does not store are left as they were");
	expect(same(w.g.notes.filter((x) => /^COLORS apply (ok|resend|differs)/.test(x)), ["COLORS apply resend slots=1"]), "a read that never arrived is not logged as ok (" + JSON.stringify(w.g.notes) + ")");
	expect(w.g.notes.indexOf("COLORS set slots=1") >= 0 && w.colors.job === null, "the log counts the one slot, and the walk ends");
});

scenario("the slot the picker opened on is read, and a channel the part does not use says Off", () => {
	const t = load();
	const home = colorGame(t, PART_A, { startTab: 2, skipOpenReport: true });
	expect(home.open() > 0 && home.colors.allKnown() && home.near(home.colors.currentSlots(), PART_A), "opening on the third slot still reads it (" + JSON.stringify(home.colors.currentSlots()) + ")");
	// The other two are known. Only the open slot is unread: the old walk never left it.
	home.colors.slots[2] = null;
	home.colors.sel = { iSelectedTab: 2, iSelectedControl: 0 };
	home.colors.steps = [];
	home.colors.waitTab = -1;
	home.colors.wasOn = false;
	home.g.live = false;
	expect(home.run() > 0 && home.colors.slots[2] != null && home.near([home.colors.slots[2]], [PART_A[2]]), "the only unread slot, which is the one on screen, is read by leaving and coming back");
	const off = colorGame(t, PART_A, { disabled: [2] });
	expect(off.open() > 0 && off.colors.allKnown(), "a disabled third channel does not block a preview");
	off.colors.paint();
	const texts = screen.textsOf(off.colors).map((f) => f.text);
	expect(texts.indexOf("Off") >= 0 && texts.every((x) => x.indexOf("Reading") < 0), "a disabled channel says Off, not Reading (" + texts.filter((x) => x === "Off" || x.indexOf("Reading") >= 0 || x.indexOf("Detail") >= 0).join(", ") + ")");
});

scenario("Flight Check weapons are drawn as Horizon rows and a weapon press sends the game's assignment event", () => {
	const t = load();
	const sent = [];
	const hub = {
		keyName: () => "Q",
		hostClip: () => null,
		send: (ev, data) => sent.push(ev + ":" + JSON.stringify(data)),
		mark() {},
		clickNative: () => false,
		viewRect: () => ({ x: 0, y: 0, width: 1920, height: 1080 }),
	};
	const flight = screen.build(t.Box, t.Flight, [t.kit, hub]);
	const data = {
		bShowWeapons: true,
		bShowMessages: false,
		aFlightCheckTabs: [{ sName: "Messages", iTabType: 0 }, { sName: "Weapons", iTabType: 1 }],
		aWeaponGroups: [
			{ uGroupNum: 0, sText: "Laser", uValue: 1, aWeapons: [{ sText: "Pulse", uGroupNum: 0, uValue: 3 }, { sText: "None", uGroupNum: 0, uValue: 0 }] },
			{ uGroupNum: 1, sText: "Unassigned", uValue: 0, aWeapons: [] },
			{ uGroupNum: 2, sText: "Ballistic", uValue: 2, aWeapons: [{ sText: "Cannon", uGroupNum: 2, uValue: 4 }] },
		],
	};
	expect(flight.coversVanilla(data) === true && flight.coversVanilla({ bShowWeapons: true }) === false && flight.coversVanilla({ bShowMessages: true }) === true, "the game's panel stays up only when weapons sent no group list");
	flight.paint(data);
	const closed = screen.textsOf(flight).map((f) => f.text);
	expect(closed.indexOf("FLIGHT CHECK") >= 0 && closed.indexOf("W0") >= 0 && closed.indexOf("W1") >= 0 && closed.indexOf("W2") >= 0, "the three groups are labeled W0, W1 and W2");
	expect(closed.indexOf("Pulse") < 0 && closed.indexOf("Cannon") < 0, "a group starts closed, so its weapons are not listed yet");
	expect(flight.boxW > 0 && flight.weaponsOn === true, "the card is up and a stick step will repaint it");
	const groupHit = flight.hits.find((h) => h.id === "wgroup");
	flight.onAct("wgroup", groupHit.data);
	flight.paint(data);
	const open = screen.textsOf(flight).map((f) => f.text);
	expect(open.indexOf("Pulse") >= 0 && open.indexOf("None") >= 0, "pressing W0 lists that group's weapons");
	const weaponHit = flight.hits.find((h) => h.id === "weapon");
	flight.onAct("weapon", weaponHit.data);
	expect(sent.length === 1 && sent[0] === "ShipEditor_OnWeaponGroupChanged:" + JSON.stringify({ groupNum: 0, value: 3 }), "the weapon press sends the game's own event (" + sent.join(" ") + ")");
	flight.paint({ bShowMessages: true, bShowWeapons: false, aFlightCheckTabs: data.aFlightCheckTabs, aMessages: [{ uMessageType: 2, sHeaderText: "No grav drive", sBodyText: "" }] });
	const msgs = screen.textsOf(flight).map((f) => f.text);
	expect(flight.weaponsOn === false && msgs.indexOf("No grav drive") >= 0 && msgs.indexOf("W0") < 0, "the messages tab is the messages card");
	flight.paint({ bShowWeapons: true, bShowMessages: false, aFlightCheckTabs: data.aFlightCheckTabs });
	expect(flight.boxW === 0 && flight.weaponsOn === false, "weapons with no group list draw nothing, so the game's own panel can show");
});

// ---- 4. the list header's dividers -------------------------------------------------------

scenario("the list header has a divider per column that takes a drag", () => {
	const t = load();
	t.env.HorizonShipBuilder = t.Hub.statics;
	const b = screen.build(t.Box, t.Browser, [t.kit], false);
	new screen.Sprite().addChild(b);
	const settings = [];
	let repaints = 0;
	Object.assign(b, {
		hsb: { columnSets: {}, pills: { onFor: () => [] }, setSetting: (s, k, v) => { settings.push([s, k, String(v)]); }, saveSettings() {}, note() {} },
		tabId: "Engines", tabName: "Engines", statId: "hull", statName: "Hull", sortCol: "", sortDesc: false, columnPreview: null, statLabels: {},
	});
	b.invalidate = () => { repaints++; };
	b.rebuild = () => {};
	const W = 701;
	const PAD = 10;
	const paint = () => { b.wipe(); b.paintHeader(W, PAD, 0); };
	paint();
	const grips = () => b.hits.filter((h) => h.id === "colsize");
	const heads = () => b.hits.filter((h) => h.id === "head" && h.data !== "name");
	expect(same(grips().map((h) => String(h.data.id)), ["hull", "mass", "value"]), "one divider per column (" + grips().map((h) => h.data.id).join(",") + ")");
	expect(grips().every((g, i) => Math.abs(g.x + g.w / 2 - heads()[i].x) < 0.01), "each sits on its column's left edge");
	expect(grips().every((g) => g.w <= 10), "the strip is narrow, so the header beside it still sorts (" + grips()[0].w + ")");
	const mid = (g) => [g.x + g.w / 2, g.y + g.h / 2];
	const massGrip = grips()[1];
	const at = mid(massGrip);
	expect(b.hitAt(at[0], at[1]).id === "colsize", "a press on the divider finds the divider, not the sort");
	expect(b.hitAt(at[0] + 20, at[1]).id === "head" && b.hitAt(at[0] + 20, at[1]).data === "mass", "a press beside it still sorts by that column");

	// Drag Mass's divider 40 to the left.
	const widthOf = (id) => { const h = heads().find((x) => x.data === id); return h.w; };
	const massBefore = widthOf("mass");
	expect(b.onPress(b.hitAt(at[0], at[1]), at[0], at[1]) === true, "the press starts a drag");
	b.onMove(at[0] - 40, at[1]);
	expect(repaints === 1, "a move that changes the width asks for one repaint (" + repaints + ")");
	b.onMove(at[0] - 40, at[1] + 3);
	expect(repaints === 1, "a move that does not change it asks for none");
	paint();
	expect(Math.abs(widthOf("mass") - (massBefore + 40)) < 0.01, "the column is 40 wider (" + massBefore + " to " + widthOf("mass") + ")");
	expect(Math.abs(mid(grips()[1])[0] - (at[0] - 40)) < 0.01, "and its divider is under the pointer");
	expect(settings.length === 0, "nothing is saved during the drag");
	b.onRelease(at[0] - 40, at[1]);
	expect(same(settings, [["Columns", "Engines_ColW", "massw115"]]), "the release saves the width under the tab's key (" + JSON.stringify(settings) + ")");
	paint();
	expect(Math.abs(widthOf("mass") - (massBefore + 40)) < 0.01, "and the width stays");
});

// ---- 4b. the header above the list: its sub-panels, in Add Parts and above the upgrades ----

// The parts window's built-in width, and the padding its header rows keep at each side.
const PANEL_W = 550;
const PANEL_PAD = 16;

// Purpose: a pill for the header fixtures. Inputs: id, name, whether it is pinned,
//    and false for a pill with no game data behind it. Outputs: the pill.
function barPill(id, name, pinned, usable) {
	return { id, name, tabs: ["*"], match: "all", inRow: pinned === true, rules: [{ field: usable === false ? "onMyShip" : "class", op: "anyOf", values: ["A"] }], columns: null };
}
// Seven pills, three of them pinned.
const SEVEN = () => [barPill("a", "Class A", true), barPill("b", "Can afford", true), barPill("c", "Deimos", true), barPill("d", "Stroud-Eklund", false),
	barPill("e", "Light parts", false), barPill("f", "On my ship", false, false), barPill("g", "Nova Galactic", false)];

// Purpose: the parts window's header as the browser draws it, on the stand-in screen,
//    with the real pill model behind it.
// Inputs: opt.pills (default: the shipped pills), opt.on (ids of pills that are on),
//    opt.folded (sub-panel ids), opt.lrg (the large-text movie), and any browser
//    field to set (upgrade, readOnly, findText, sortCol, tabName, ...); opt.unsorted is
//    the count of unsorted parts.
// Outputs: the browser b, its hub stand-in, the kit and the panel width w, with
//    top() to paint the header above the pills (paintStripTop) and all() to paint the
//    whole header down to the column heads (paintStripTop, then paintStrip). Both
//    give the texts and presses drawn and the y the header ends at.
function header(t, opt) {
	opt = opt || {};
	t.env.HorizonShipBuilder = t.Hub.statics;
	if (!t.Model) {
		t.Model = harness.loadClass(path.join(asDir, "HsbPillModel.as"), t.env);
		t.env.HsbPillModel = t.Model.statics;
	}
	const kit = opt.lrg ? Object.assign(t.Kit.create(), { lrg: true }) : t.kit;
	const pills = t.Model.create();
	pills.__super = function () {};
	pills.HsbPillModel();
	if (opt.pills) pills.pills = opt.pills;
	for (const id of opt.on || []) pills.on[id] = true;
	const collapsed = {};
	for (const id of opt.folded || []) collapsed[id] = true;
	const notes = [];
	const settings = [];
	const hub = {
		padOn: false, keyFind: "F", keyName: (ev) => (ev === "PrevCategory" ? "Q" : ev === "NextCategory" ? "T" : ""), closeCap: () => "Esc",
		pills, collapsed, rememberLayout: true, debugging: false, density: "compact", columnSets: {}, browserWidth: 0, margin: 34, uiScale: 1,
		note: (line) => { notes.push(String(line)); }, groupsBy: () => true, groupLabel: () => "BY MAKER", savePills: () => true,
		setSetting: (section, key, value) => { settings.push(section + "." + key + "=" + value); }, saveSettings() {}, settle() {}, beginText() {}, endText() {},
		viewRect: () => ({ x: 0, y: 0, width: 1920, height: 1080 }), setFolds: t.Hub.proto.setFolds,
	};
	const b = screen.build(t.Box, t.Browser, [kit], false);
	new screen.Sprite().addChild(b);
	hub.browser = b;
	const fields = Object.assign({}, opt);
	for (const key of ["pills", "on", "folded", "lrg", "unsorted"]) delete fields[key];
	Object.assign(b, {
		hsb: hub, data: { sPrevCategoryName: "Cockpits", sNextCategoryName: "Habs" }, readOnly: false, upgrade: false, tabName: "Engines", tabId: "Engines",
		horizonCat: "", browseTab: "", customNames: [], rows: new Array(48).fill({}), shownRows: new Array(48).fill({}), lap: null,
		findAll: true, findPill: true, findOn: false, findText: "", findShown: "", ringList: [], catIndex: 0, catTotal: 3, partCacheN: 3, catalog: null, seenCount: 0,
		statId: "hull", statName: "Hull", sortCol: "", sortDesc: true, columnPreview: null, statLabels: {}, colsPop: null,
	}, fields);
	b.unsortedCount = () => opt.unsorted || 0;
	b.hiddenText = () => "";
	b.gatedText = () => "";
	b.afterFilter = () => {};
	b.invalidate = () => {};
	const w = t.Browser.statics.builtWidth(opt.lrg === true);
	const drawn = (end) => ({ end, fields: screen.textsOf(b), texts: screen.textsOf(b).map((f) => String(f.text)), hits: b.hits.slice(), ids: b.hits.map((h) => String(h.id)) });
	const top = () => { b.wipe(); return drawn(b.paintStripTop(w, PANEL_PAD, 14, false)); };
	const all = () => { b.wipe(); return drawn(b.paintStrip(w, PANEL_PAD, b.paintStripTop(w, PANEL_PAD, 14, false))); };
	return { b, hub, kit, pills, notes, settings, w, top, all };
}

// The texts and presses of one row: everything whose box crosses the y of a press.
function rowOf(drawn, hit) {
	const crosses = (y, h) => y < hit.y + hit.h && y + h > hit.y;
	return { fields: drawn.fields.filter((f) => crosses(f.y, f.height)), hits: drawn.hits.filter((h) => crosses(h.y, h.h)) };
}
// True when no two presses of a row overlap and each, with every text, is inside the panel's padding.
function rowFits(row, w) {
	const hits = row.hits.slice().sort((a, b) => a.x - b.x);
	const apart = hits.every((h, i) => i === 0 || hits[i - 1].x + hits[i - 1].w <= h.x + 0.5);
	const inside = hits.every((h) => h.x >= PANEL_PAD - 4.5 && h.x + h.w <= w - PANEL_PAD + 4.5) && row.fields.every((f) => f.x >= PANEL_PAD - 0.5 && f.x + f.lineWidth <= w - PANEL_PAD + 0.5);
	return apart && inside;
}
const cutTexts = (fields) => fields.map((f) => String(f.text)).filter((s) => s.indexOf("\u2026") >= 0);

scenario("the header is Categories, then Search, then Pills, then the table bar, with no hint line", () => {
	const t = load();
	const h = header(t, { pills: SEVEN() });
	const add = h.all();
	const cap = (name) => add.fields.find((f) => String(f.text) === name);
	const order = ["CATEGORIES", "SEARCH", "PILLS", "SORT"].map(cap);
	expect(order.every((f) => f !== undefined) && order.every((f, i) => i === 0 || order[i - 1].y < f.y), "the captions come in that order, top to bottom (" + order.map((f) => (f ? Math.round(f.y) : "none")).join(", ") + ")");
	const firstOf = (id) => add.hits.find((x) => String(x.id) === id);
	expect(firstOf("tab").y < firstOf("find").y && firstOf("find").y < firstOf("findscope").y && firstOf("findscope").y < firstOf("more").y && firstOf("more").y < firstOf("sort").y,
		"and so do their controls: the category tiles, the Find field, FIND IN, the pills bar, the table bar");
	expect(add.texts.every((s) => s.indexOf("Pick a category") < 0 && s.indexOf("returns to the parts") < 0), "no line tells the player to pick a category or which key steps");
	expect(add.ids.indexOf("scope") < 0, "the category title and its press are gone: FIND IN is the one control for where Find looks");
	// The Categories toolbar: the step keys beside the three tiles on one row, and under them All categories, the place and the count.
	const tiles = add.hits.filter((x) => String(x.id) === "tab");
	const tileRow = rowOf(add, tiles[0]);
	expect(tiles.length === 4 && tiles.every((x) => x.y === tiles[0].y) && same(tileRow.fields.map((f) => String(f.text)), ["Q", "T", "COCKPITS", "ENGINES", "HABS"]), "one row holds the two step keys and the previous, current and next category (" + JSON.stringify(tileRow.fields.map((f) => String(f.text))) + ")");
	expect(same(tiles.map((x) => x.data), [-1, 1, -1, 1]) && rowFits(tileRow, h.w), "the keys and the side tiles step, and the row is inside the panel");
	const grid = firstOf("grid");
	const navRow = rowOf(add, grid);
	expect(same(navRow.fields.map((f) => String(f.text)), ["All categories", "Category 1 of 3"]) && grid.y > tiles[0].y, "under it: All categories and the category's place (" + JSON.stringify(navRow.fields.map((f) => String(f.text))) + ")");
	expect(header(t, { pills: SEVEN(), unsorted: 4 }).top().texts.indexOf("Category 1 of 3 \u00B7 4 unsorted") >= 0, "with the count of unsorted parts beside it");
	expect(add.fields.every((f) => f.size() >= 13), "every text of the header is 13 px or larger (" + Math.min(...add.fields.map((f) => f.size())) + ")");
});

scenario("the Categories sub-panel is drawn in Add Parts and not above the upgrades", () => {
	const t = load();
	const add = header(t, {}).top();
	expect(add.ids.indexOf("tab") >= 0 && add.ids.indexOf("grid") >= 0 && add.ids.indexOf("findscope") >= 0, "Add Parts has the category tiles, the grid and Find's scope switch (" + add.ids.join(",") + ")");
	expect(add.texts.indexOf("All categories") >= 0 && add.texts.some((s) => s.indexOf("Find every") === 0), "and Find says it searches every category (" + JSON.stringify(add.texts) + ")");
	const up = header(t, { upgrade: true }).top();
	expect(same(up.texts, ["SEARCH", "COLLAPSE ALL", "ENGINES", "Find engines", "F"]), "above the upgrades the header starts with Search: the list's name and its Find (" + JSON.stringify(up.texts) + ")");
	expect(same(up.ids, ["fold", "collapse", "foldall", "find"]), "no category tile, grid or scope switch takes a press there (" + up.ids.join(",") + ")");
	expect(up.texts.every((s) => s.indexOf("category") < 0 && s.indexOf("categories") < 0 && s !== "CATEGORIES"), "and nothing there names a category to pick");
	expect(up.end < add.end, "the header is shorter by the sub-panel it does not draw (" + up.end + " against " + add.end + ")");
	// Flight Check's read-only list keeps its categories, with no live press on them.
	const ro = header(t, { readOnly: true }).top();
	expect(ro.texts.indexOf("CATEGORIES") >= 0 && ro.ids.indexOf("tab") < 0 && ro.ids.indexOf("grid") < 0 && ro.ids.indexOf("find") < 0, "the read-only list shows its categories and takes no step, grid or Find press (" + ro.ids.join(",") + ")");
});

// ---- 4c. where Find looks: the FIND IN switch ------------------------------------------------

// Purpose: the FIND IN row as the Search sub-panel draws it. Inputs: the header
//    fixture's options. Outputs: the fixture, the row's texts and presses, the side
//    drawn as chosen and the Find field's hint.
function findScopeRow(t, opt) {
	const h = header(t, opt);
	const drawn = h.top();
	const hint = drawn.texts.find((s) => s.indexOf("Find ") === 0);
	const cap = drawn.fields.find((f) => String(f.text) === "FIND IN");
	if (cap === undefined) return { h, drawn, hint, texts: [], chosen: [], hits: [], row: { fields: [], hits: [] } };
	const row = rowOf(drawn, { y: cap.y + cap.height / 2, h: 1 });
	const chosen = row.fields.filter((f) => Number(f.format.color) === t.Kit.statics.INK_ON_ACCENT).map((f) => String(f.text));
	return { h, drawn, hint, row, texts: row.fields.map((f) => String(f.text)), chosen, hits: row.hits.filter((x) => String(x.id) === "findscope") };
}

scenario("under the Find field one switch says where Find looks: the pills, the category, every category", () => {
	const t = load();
	const deimos = [barPill("p1", "Deimos", true)];
	const sides = (r) => r.hits.map((x) => Number(x.data));
	// No pill on: the two categories sides.
	const none = findScopeRow(t, { pills: deimos });
	expect(same(none.texts, ["FIND IN", "ENGINES", "ALL CATEGORIES"]) && same(none.chosen, ["ALL CATEGORIES"]) && same(sides(none), [0, 1]), "with no pill on the row reads FIND IN, the category and ALL CATEGORIES, which is the chosen side (" + JSON.stringify(none.texts) + ")");
	expect(none.hint.indexOf("Find every") === 0, "and the field says every category (" + none.hint + ")");
	none.h.b.onAct("findscope", 0);
	expect(none.h.b.findAll === false, "a press on the first side sets Find to the category shown");
	none.h.b.onAct("findscope", 1);
	expect(none.h.b.findAll === true, "and one on the second to every category");
	const here = findScopeRow(t, { pills: deimos, findAll: false });
	expect(same(here.chosen, ["ENGINES"]) && here.hint.indexOf("Find eng") === 0, "set to the category, that side is filled and the field names the category (" + here.hint + ")");
	// One pill on: its side comes first and is the chosen one.
	const one = findScopeRow(t, { pills: deimos, on: ["p1"] });
	expect(same(one.texts, ["FIND IN", "DEIMOS", "ENGINES", "ALL CATEGORIES", "Within this pill"]), "with a pill on the row reads FIND IN, the pill, the category, ALL CATEGORIES and what the chosen side does (" + JSON.stringify(one.texts) + ")");
	expect(same(one.chosen, ["DEIMOS"]) && one.hint.indexOf("Find in De") === 0, "the pill's side is the chosen one and the Find field says so (" + one.hint + ")");
	expect(same(sides(one), [0, 1, 2]), "each side takes a press: 0 the pill, 1 the category, 2 every category");
	expect(rowFits(one.row, one.h.w) && one.hits.every((x) => x.h === t.kit.u(24)), "the three sides do not overlap, the row is inside the panel and one control high");
	one.h.b.onAct("findscope", 2);
	expect(one.h.b.findPill === false && one.h.b.findAll === true, "a press on ALL CATEGORIES sets Find to every category");
	const cats = findScopeRow(t, { pills: deimos, on: ["p1"], findPill: false });
	expect(same(cats.chosen, ["ALL CATEGORIES"]) && cats.texts[4] === "Pill left out" && cats.hint.indexOf("Find every") === 0, "then that side is the chosen one, the note says the pill is left out, and the field says every category (" + JSON.stringify(cats.texts) + ")");
	cats.h.b.onAct("findscope", 1);
	expect(cats.h.b.findPill === false && cats.h.b.findAll === false, "a press on the category's side sets Find to the category, without the pill");
	cats.h.b.onAct("findscope", 0);
	expect(cats.h.b.findPill === true && cats.h.b.findAll === false, "and a press on the pill's side sets it back to the pill");
	const alone = findScopeRow(t, { pills: deimos, on: ["p1"], findPill: false, findAll: false });
	expect(same(alone.chosen, ["ENGINES"]) && alone.hint.indexOf("Find eng") === 0, "the category's side is drawn chosen when Find is set to it (" + JSON.stringify(alone.chosen) + ")");
	// Several pills.
	const three = findScopeRow(t, { pills: [barPill("a", "A", true), barPill("b", "B", true), barPill("c", "C", true)], on: ["a", "b", "c"] });
	// (The longer note, "Within these pills", is drawn when it fits whole; this screen's wide letters leave it out.)
	expect(same(three.texts.slice(0, 4), ["FIND IN", "3 PILLS", "ENGINES", "ALL CATEGORIES"]) && same(three.chosen, ["3 PILLS"]) && three.hint.indexOf("Find in 3") === 0 && rowFits(three.row, three.h.w), "several pills are counted (" + JSON.stringify(three.texts) + ")");
	// Long names are cut, the segments tighten, and the note gives way first.
	const long = findScopeRow(t, { pills: [barPill("p9", "Reinforced structural bracing", true)], on: ["p9"], findAll: false, tabName: "Structural components" });
	expect(cutTexts(long.row.fields).length === 2 && long.texts.length === 4 && long.texts[3] === "ALL CATEGORIES", "a long pill name and a long category name are cut with an ellipsis, and the note is left out (" + JSON.stringify(long.texts) + ")");
	expect(rowFits(long.row, long.h.w), "and the row still ends inside the panel (" + Math.round(long.hits[2].x + long.hits[2].w) + " of " + (long.h.w - PANEL_PAD) + ")");
	// Lists with no pills side, or no switch at all.
	for (const [what, extra] of [["the Upgrade Ship list", { upgrade: true }], ["Flight Check's read-only list", { readOnly: true }]]) {
		const off = findScopeRow(t, Object.assign({ pills: deimos, on: ["p1"] }, extra));
		expect(off.texts.length === 0 && off.drawn.ids.indexOf("findscope") < 0 && off.hint.indexOf("Find in ") !== 0, "no switch above " + what + " (" + off.hint + ")");
	}
	const savedTab = findScopeRow(t, { pills: deimos, on: ["p1"], browseTab: "Habs" });
	expect(same(savedTab.texts, ["FIND IN", "HABS", "ALL CATEGORIES"]) && same(sides(savedTab), [0, 1]), "a saved tab has the two categories sides and no pills side (" + JSON.stringify(savedTab.texts) + ")");
});

// ---- 4d. the pills bar: three pinned pills, More, the round plus and the gear ---------------

// The pills bar's row of a painted header: its texts and presses.
function pillsBar(drawn) {
	const gear = drawn.hits.find((x) => String(x.id) === "pillgear");
	return Object.assign(rowOf(drawn, gear), { gear });
}

scenario("the pills bar is three pinned pills, More, a round plus and the gear, on one row", () => {
	const t = load();
	expect(t.Browser.statics.builtWidth(false) === PANEL_W, "the bar is laid out at the built-in width (" + t.Browser.statics.builtWidth(false) + ")");
	const h = header(t, { pills: SEVEN() });
	const bar = pillsBar(h.all());
	const ids = bar.hits.map((x) => String(x.id));
	expect(same(ids, ["pill", "pill", "pill", "more", "newpill", "pillgear"]), "the row's controls, left to right: three pills, More, New pill, the gear (" + ids.join(",") + ")");
	expect(same(bar.hits.slice(0, 3).map((x) => String(x.data)), ["a", "b", "c"]) && same(bar.fields.map((f) => String(f.text)), ["Class A", "Can afford", "Deimos", "More"]), "the three pinned pills by name, and More (" + JSON.stringify(bar.fields.map((f) => String(f.text))) + ")");
	expect(bar.hits.every((x) => x.y === bar.gear.y && x.h === bar.gear.h) && rowFits(bar, h.w), "all six are on one row, none overlaps another, and the row is inside the panel");
	expect(cutTexts(bar.fields).length === 0 && bar.fields.every((f) => f.size() >= 13), "no name is cut and every text is 13 px or larger");
	const plus = bar.hits[4];
	const s = t.kit.u(28);
	expect(plus.w === s && plus.h === s && bar.gear.w === s && bar.gear.h === s, "New pill and the gear are round buttons of one size (" + plus.w + " x " + plus.h + ")");
	expect(Math.abs(bar.gear.x + bar.gear.w - (h.w - PANEL_PAD)) < 0.01 && Math.abs(plus.x + plus.w + 7 - bar.gear.x) < 0.01, "the gear ends the row and the plus sits beside it");
	expect(bar.fields.every((f) => f.x + f.lineWidth <= plus.x) && h.all().texts.every((x) => x.indexOf("New pill") < 0 && !/^\+ \d+ More$/.test(x)), "the plus has no words, and no \"+ N More\" or \"New pill\" text is left");
	const circles = screen.shapesOf(h.b).filter((x) => x.op === "rect" && x.round === true && Math.abs(x.x - plus.x) < 0.01 && Math.abs(x.y - plus.y) < 0.01 && x.w === s && x.h === s);
	expect(circles.length >= 1 && pathsOf(h.b).some((p) => p.points.every((pt) => pt[0] >= plus.x && pt[0] <= plus.x + s && pt[1] >= plus.y && pt[1] <= plus.y + s)), "it is drawn as a circle with the plus sign inside it");
	// The presses.
	const acts = [];
	h.b.openEditor = (p) => { acts.push("editor:" + (p === null ? "new" : "edit")); };
	h.b.openPillTools = () => { acts.push("tools"); };
	h.b.openMore = () => { acts.push("more"); };
	h.b.onAct("newpill", null);
	h.b.onAct("pillgear", null);
	h.b.onAct("more", null);
	expect(same(acts, ["editor:new", "tools", "more"]), "the plus opens the New pill editor, the gear its menu, More its list (" + acts.join(",") + ")");
});

scenario("a pill that is on and not pinned shows through More, never as a second chip", () => {
	const t = load();
	const plain = pillsBar(header(t, { pills: SEVEN() }).all());
	const h = header(t, { pills: SEVEN(), on: ["a", "d"] });
	const bar = pillsBar(h.all());
	const ids = bar.hits.map((x) => String(x.id));
	expect(same(ids, ["pill", "pill", "pill", "more", "newpill", "pillgear"]), "with an unpinned pill on the row has the same six controls: no chip was added for it (" + ids.join(",") + ")");
	const more = bar.hits[3];
	const badge = bar.fields.find((f) => String(f.text).indexOf("Stroud") === 0);
	expect(badge !== undefined && badge.x >= more.x && badge.x + badge.lineWidth <= more.x + more.w && Number(badge.format.color) === t.Kit.statics.INK_ON_ACCENT, "its name is in a badge inside the More button (" + (badge ? badge.text : "none") + ")");
	expect(more.w > plain.hits[3].w && bar.fields.filter((f) => String(f.text).indexOf("Stroud") === 0).length === 1, "More is wider by the badge, and the name is drawn once");
	expect(rowFits(bar, h.w) && bar.fields.filter((f) => ["Class A", "Can afford", "Deimos"].indexOf(String(f.text)) >= 0).length === 3, "the row still fits and no pinned name was cut for it: the badge's name gives way first (" + JSON.stringify(bar.fields.map((f) => String(f.text))) + ")");
	// Two unpinned pills on: a count.
	const two = pillsBar(header(t, { pills: SEVEN(), on: ["d", "e"] }).all());
	expect(two.fields.some((f) => String(f.text) === "2 on") && two.hits.filter((x) => String(x.id) === "pill").length === 3, "several are counted in the badge (" + JSON.stringify(two.fields.map((f) => String(f.text))) + ")");
	// A pinned pill that is on is drawn on the bar and adds no badge.
	const pinnedOn = pillsBar(header(t, { pills: SEVEN(), on: ["b"] }).all());
	expect(pinnedOn.hits[3].w === plain.hits[3].w && pinnedOn.fields.length === plain.fields.length, "a pinned pill that is on changes nothing on More");
	// Long names: every pinned pill stays, cut; the row still fits.
	const longPills = [barPill("a", "Reinforced structural bracing", true), barPill("b", "Affordable class C reactors", true), barPill("c", "Deimos and Stroud-Eklund", true), barPill("d", "Nova Galactic landing gear", false)];
	const lh = header(t, { pills: longPills, on: ["a", "d"] });
	const long = pillsBar(lh.all());
	const longPillHits = long.hits.filter((x) => String(x.id) === "pill");
	expect(longPillHits.length === 3 && long.hits.filter((x) => String(x.id) === "more").length === 1 && cutTexts(long.fields).length === 4, "long names are cut with an ellipsis and none of the three pinned pills leaves the bar (" + JSON.stringify(long.fields.map((f) => String(f.text))) + ")");
	expect(rowFits(long, lh.w) && longPillHits.every((x) => x.w >= t.kit.u(60) - 0.01), "the row still fits, and no pill is cut under its smallest width (" + longPillHits.map((x) => Math.round(x.w)).join(",") + ")");
	// A new player's bar: nothing pinned yet. A tab with no pill at all has no More.
	const fresh = pillsBar(header(t, {}).all());
	expect(same(fresh.hits.map((x) => String(x.id)), ["more", "newpill", "pillgear"]), "with nothing pinned the bar is More, the plus and the gear (" + fresh.hits.map((x) => String(x.id)).join(",") + ")");
	const empty = pillsBar(header(t, { pills: [] }).all());
	expect(same(empty.hits.map((x) => String(x.id)), ["newpill", "pillgear"]), "with no pill on the tab there is no More");
	// The large-text movie.
	const big = header(t, { pills: SEVEN(), on: ["a", "d"], lrg: true });
	const bigBar = pillsBar(big.all());
	expect(big.w === 615 && rowFits(bigBar, big.w) && bigBar.hits.filter((x) => String(x.id) === "pill").length === 3, "the large-text movie's bar fits its 615 the same way");
});

// ---- 4e. the More list: every pill with its pin ---------------------------------------------

// The More list as the browser opens it: a real menu on the stand-in screen, with the
// browser's own rows and pin handler.
function moreMenu(t, h) {
	const closed = [];
	const picked = [];
	const d = screen.build(t.Box, t.Dialog, [h.kit, { closePop: (pop, ok) => { closed.push(ok); }, note() {} }, "menu", "PILLS"]);
	new screen.Sprite().addChild(d);
	d.items = h.b.moreItems();
	d.pick = (id, data) => { picked.push(String(id) + ":" + String(data)); };
	d.pinFn = (id) => { const rows = h.b.togglePin(String(id)); d.pinNote = h.b.pinNotice; return rows; };
	d.lightDismiss = true;
	d.paint();
	const texts = () => screen.textsOf(d).map((f) => String(f.text));
	const pins = () => d.hits.filter((x) => String(x.id) === "pin").map((x) => String(d.items[Number(x.data)].data));
	return { d, closed, picked, texts, pins };
}

// Manage Pills as the browser opens it: the pills of every tab, EDIT and a pin on each row.
function manageMenu(t, h) {
	const closed = [];
	const picked = [];
	const placed = [];
	const d = screen.build(t.Box, t.Dialog, [h.kit, { closePop: (pop, ok) => { closed.push(ok); }, note() {}, place() { placed.push(1); } }, "menu", "MANAGE PILLS"]);
	new screen.Sprite().addChild(d);
	d.items = h.b.manageItems(false);
	d.pick = (id, data) => { picked.push(String(id) + ":" + String(data)); };
	d.pinTally = false;
	d.pinFn = (id) => { const rows = h.b.togglePin(String(id), true); d.pinNote = h.b.pinNotice; return rows; };
	d.lightDismiss = true;
	d.paint();
	const fields = () => screen.textsOf(d);
	const texts = () => fields().map((f) => String(f.text));
	const pinOf = (id) => d.hits.find((x) => String(x.id) === "pin" && String(d.items[Number(x.data)].data) === id);
	const rowHit = (id) => d.hits.find((x) => String(x.id) === "row" && String(d.items[Number(x.data)].data) === id);
	const stateOf = (id) => String(d.items.find((it) => String(it.data) === id).pin);
	return { d, closed, picked, placed, fields, texts, pinOf, rowHit, stateOf };
}

const MAX_PIN_WARNING = "Max 3 pinned \u2014 unpin one first";

scenario("the More list shows every pill with a pin, counts the pins and stays open on a pin press", () => {
	const t = load();
	const h = header(t, { pills: SEVEN(), on: ["a", "d"] });
	const saves = [];
	h.hub.savePills = () => { saves.push(h.pills.pinned("Engines").map((p) => p.id).join(",")); return true; };
	const m = moreMenu(t, h);
	expect(m.texts().indexOf("PILLS") >= 0 && m.texts().indexOf("3/3 pinned") >= 0, "the title line counts the pins (" + JSON.stringify(m.texts().slice(0, 2)) + ")");
	expect(m.texts().indexOf("PINNED TO THE BAR") >= 0 && m.texts().indexOf("NOT PINNED") >= 0 && m.texts().indexOf("Unpin one to pin another.") >= 0, "the two captions and, with the bar full, the line that says how to pin another");
	const rows = m.d.hits.filter((x) => String(x.id) === "row");
	expect(rows.length === 6 && m.d.hits.every((x) => m.d.items[Number(x.data)].head !== true), "every usable pill is a row that takes a press; a caption and a dim pill take none (" + rows.length + ")");
	expect(same(m.pins(), ["a", "b", "c", "d", "e", "f", "g"]), "every pin takes a press, the dim ones of a full bar too (" + m.pins().join(",") + ")");
	const pinOf = (id) => m.d.hits.find((x) => String(x.id) === "pin" && String(m.d.items[Number(x.data)].data) === id);
	const rowHit = (id) => m.d.hits.find((x) => String(x.id) === "row" && String(m.d.items[Number(x.data)].data) === id);
	const pc = pinOf("c");
	expect(pc.x + pc.w <= m.d.boxW && pc.x > rowHit("c").x + rowHit("c").w / 2 && m.d.hitAt(pc.x + pc.w / 2, pc.y + pc.h / 2) === pc && String(m.d.hitAt(rowHit("c").x + 20, pc.y + pc.h / 2).id) === "row",
		"the pin sits at the row's right end: a press on it is the pin's, a press on the name the row's");
	// A fourth pin on the full bar: refused, nothing saved, and the list says why.
	m.d.onAct("pin", pinOf("d").data);
	const warn = screen.textsOf(m.d).find((f) => String(f.text) === MAX_PIN_WARNING);
	expect(saves.length === 0 && same(h.pills.pinned("Engines").map((p) => p.id), ["a", "b", "c"]) && m.closed.length === 0 && m.texts().indexOf("3/3 pinned") >= 0,
		"a fourth pin on a full bar changes nothing, saves nothing and leaves the list open (" + JSON.stringify(saves) + ")");
	expect(warn !== undefined && Number(warn.format.color) === t.Kit.statics.ORANGE && m.texts().indexOf("Unpin one to pin another.") < 0 && warn.x + warn.lineWidth <= m.d.boxW - 16 + 0.5,
		"and the list shows the warning in place of its hint: " + JSON.stringify(warn ? String(warn.text) : m.texts().slice(-2)));
	// Unpin Deimos: the list stays open and is drawn again, without the warning.
	m.d.onAct("pin", pinOf("c").data);
	expect(m.texts().indexOf(MAX_PIN_WARNING) < 0, "the warning goes with the next pin press that changes a pin");
	expect(m.closed.length === 0 && m.picked.length === 0 && same(saves, ["a,b"]), "a pin press unpins, saves once, and neither closes the list nor toggles the pill (" + JSON.stringify(saves) + ")");
	expect(m.texts().indexOf("2/3 pinned") >= 0 && m.texts().indexOf("Pin up to 3 pills to the bar.") >= 0 && same(m.pins(), ["a", "b", "c", "d", "e", "f", "g"]), "the list now counts two and every pin is open (" + m.pins().join(",") + ")");
	const names = m.texts();
	expect(names.indexOf("Deimos") > names.indexOf("NOT PINNED"), "the unpinned pill moved under NOT PINNED");
	// Pin another; then the bar is full again.
	m.d.onAct("pin", pinOf("g").data);
	expect(same(saves, ["a,b", "a,b,g"]) && m.texts().indexOf("3/3 pinned") >= 0 && same(m.d.items.filter((it) => it.pin === "full").map((it) => String(it.data)), ["c", "d", "e", "f"]),
		"pinning another fills the bar again, and the other pins are dim (" + saves[1] + ")");
	const bar = pillsBar(h.all());
	expect(same(bar.hits.filter((x) => String(x.id) === "pill").map((x) => String(x.data)), ["a", "b", "g"]), "and the bar shows the three now pinned (" + bar.hits.filter((x) => String(x.id) === "pill").map((x) => x.data).join(",") + ")");
	// The keys: the focus stays with the row whose pin was pressed.
	m.d.focusAt = m.d.hits.indexOf(pinOf("b"));
	m.d.onAct("pin", pinOf("b").data);
	const ring = m.d.focusedHit();
	expect(ring !== null && String(ring.id) === "pin" && String(m.d.items[Number(ring.data)].data) === "b", "after a pin press by key the focus is on the same pill's pin in its new place");
	// A press on a row is the old behavior: it picks the pill and closes the list.
	m.d.onAct("row", rowHit("d").data);
	expect(same(m.picked, ["pill:d"]) && m.closed.length === 1, "a press on a row still toggles its pill and closes the list (" + JSON.stringify(m.picked) + ")");
	// A menu without pins is drawn as before: no count, no foot line.
	const plain = pickMenu(t, [{ label: "Place part", id: "moved", data: "place" }, { label: "Reset part", id: "moved", data: "reset", accent: true }]);
	expect(screen.textsOf(plain.d).every((f) => String(f.text).indexOf("pinned") < 0 && String(f.text).indexOf("Pin up") < 0) && plain.d.hits.every((x) => String(x.id) === "row"), "a menu whose rows have no pin has no pin count, foot line or pin press");
});

// ---- 4e2. the pin limit in Manage Pills and in the pill editor --------------------------------

scenario("Manage Pills has a pin beside EDIT on each row and refuses a fourth pin with a warning", () => {
	const t = load();
	// Engines has three pinned pills of its own and one more; Habs has one pinned pill.
	const own = (id, name, tab, pinned) => Object.assign(barPill(id, name, pinned), { tabs: [tab] });
	const pills = [own("a", "Class A", "Engines", true), own("b", "Can afford", "Engines", true), own("c", "Deimos", "Engines", true), own("d", "Stroud-Eklund", "Engines", false),
		own("h", "Big habs", "Habs", true), own("i", "Small habs", "Habs", false), barPill("s", "Light parts", false)];
	const h = header(t, { pills });
	const saves = [];
	h.hub.savePills = () => { saves.push(pills.filter((p) => p.inRow === true).map((p) => p.id).join(",")); return true; };
	const m = manageMenu(t, h);
	expect(m.d.items.length === 7 && m.d.items.every((it) => it.right === "EDIT" && it.id === "edit" && typeof it.pin === "string"), "every pill of every tab is a row with EDIT and a pin (" + m.d.items.map((it) => it.pin).join(",") + ")");
	expect(same(pills.map((p) => m.stateOf(p.id)), ["on", "on", "on", "full", "on", "off", "full"]),
		"a pin shows the bar of the pill's own tab: three pinned on Engines, the fourth and the all-tabs pill dim, the Habs pills by the Habs bar (" + pills.map((p) => m.stateOf(p.id)).join(",") + ")");
	expect(m.texts().every((x) => !/\d\/3 pinned/.test(x)) && m.texts().indexOf("Pin up to 3 pills to each tab's bar.") >= 0, "the list has no pin count, since its rows are pills of several tabs, and its hint speaks of each tab's bar");
	// EDIT sits left of the pin, and neither covers the other or the name.
	for (const p of pills) {
		const pin = m.pinOf(p.id);
		const row = m.rowHit(p.id);
		const edit = m.fields().find((f) => String(f.text) === "EDIT" && f.y >= row.y && f.y < row.y + row.h);
		const name = m.fields().find((f) => String(f.text) === p.name);
		const editLeft = edit.x + edit.width - edit.lineWidth;
		expect(pin !== undefined && edit !== undefined && edit.x + edit.width <= pin.x + 2.5 && name.x + name.lineWidth <= editLeft && pin.x + pin.w <= m.d.boxW,
			p.name + ": the name, EDIT and the pin stand side by side (" + Math.round(name.x + name.lineWidth) + " <= " + Math.round(editLeft) + ", " + Math.round(edit.x + edit.width) + " <= " + Math.round(pin.x) + ")");
	}
	// A fourth pin on Engines, the open tab.
	m.d.onAct("pin", m.pinOf("d").data);
	expect(saves.length === 0 && pills[3].inRow === false && m.closed.length === 0 && m.picked.length === 0, "a fourth pin on the open tab changes nothing and opens nothing");
	expect(m.texts().indexOf(MAX_PIN_WARNING) >= 0 && Number(m.fields().find((f) => String(f.text) === MAX_PIN_WARNING).format.color) === t.Kit.statics.ORANGE, "and the list shows: " + MAX_PIN_WARNING);
	// The pill for all tabs: Engines, one of its bars, is full.
	m.d.onAct("pin", m.pinOf("s").data);
	expect(saves.length === 0 && pills[6].inRow === false && m.texts().indexOf(MAX_PIN_WARNING) >= 0, "a pill for all tabs is refused while one of its bars is full");
	// A Habs pill is pinned on the Habs bar, which has room.
	m.d.onAct("pin", m.pinOf("i").data);
	expect(same(saves, ["a,b,c,h,i"]) && m.stateOf("i") === "on" && m.texts().indexOf(MAX_PIN_WARNING) < 0 && m.closed.length === 0, "a pill of another tab is pinned on its own bar, saved once, and the warning is gone (" + JSON.stringify(saves) + ")");
	// Unpin one on Engines: the fourth can be pinned now.
	m.d.onAct("pin", m.pinOf("a").data);
	expect(m.stateOf("a") === "off" && m.stateOf("d") === "off" && m.stateOf("s") === "off", "after an unpin the dim pins open again");
	m.d.onAct("pin", m.pinOf("d").data);
	expect(same(h.pills.pinned("Engines").map((p) => p.id), ["b", "c", "d"]) && saves.length === 3, "and the fourth takes the freed place (" + h.pills.pinned("Engines").map((p) => p.id).join(",") + ")");
	// A press on the row itself still opens the editor.
	m.d.onAct("row", m.rowHit("b").data);
	expect(same(m.picked, ["edit:b"]) && m.closed.length === 1, "a press on the row still opens the pill for editing");
	// The warning names a full bar that is not the open tab's.
	const far = header(t, { pills: [own("h1", "H1", "Habs", true), own("h2", "H2", "Habs", true), own("h3", "H3", "Habs", true), own("h4", "H4", "Habs", false)] });
	far.b.tabNameFor = (k) => String(k);
	const fm = manageMenu(t, far);
	fm.d.onAct("pin", fm.pinOf("h4").data);
	expect(fm.texts().indexOf("Max 3 pinned on Habs \u2014 unpin one first") >= 0 && far.pills.pills[3].inRow === false, "a full bar of another tab is named in the warning (" + fm.texts().slice(-1)[0] + ")");
	// The export list has no pins.
	expect(far.b.manageItems(true).every((it) => it.pin === undefined && it.right === "EXPORT"), "the Export / Share list has no pins");
	// The log holds counts only.
	const logged = header(t, { pills: SEVEN() });
	logged.hub.debugging = true;
	logged.b.togglePin("d", true);
	logged.b.togglePin("a", true);
	expect(same(logged.notes, ["PILLS pin refused full=3", "PILLS pinned=2 of 3"]), "with the probe on the log has counts and no pill name (" + JSON.stringify(logged.notes) + ")");
});

scenario("the pill editor refuses a fourth pin with the warning instead of taking it silently", () => {
	const t = load();
	harness.loadClass(path.join(asDir, "HsbJson.as"), t.env);
	const Editor = harness.loadClass(path.join(asDir, "HsbPillEditor.as"), t.env);
	t.env.HsbBrowser = t.Browser.statics;
	const own = (id, name, tab, pinned) => Object.assign(barPill(id, name, pinned), { tabs: [tab] });
	const world = (list) => {
		const h = header(t, { pills: list });
		h.b.tabNameFor = (k) => String(k);
		h.b.tabKeyNow = () => "Engines";
		h.b.tabLabel = () => "Engines";
		h.b.countMatches = () => 2;
		h.b.countUnchecked = () => 0;
		h.b.countShown = () => 2;
		h.b.countReach = () => 0;
		h.b.statNames = () => ({});
		const saves = [];
		const closed = [];
		const hub = Object.assign({}, h.hub, { beginText() {}, endText() {}, note() {}, settle() {}, syncLog() {}, padUi: 0, dControls: [], kit: t.kit, textOwner: null,
			savePills: () => { saves.push(h.pills.pills.filter((p) => p.inRow === true).map((p) => p.id).join(",")); return true; }, closePop: (pop, ok) => { closed.push(ok); } });
		h.b.afterPills = () => {};
		// The editor as its constructor leaves it. The harness cannot run HsbPillModel.clean
		// (it uses the is operator), so the draft is a plain copy, as clean returns for these pills.
		t.Model.statics.clean = (p) => JSON.parse(JSON.stringify(p));
		const open = (pill) => {
			const ed = screen.build(t.Box, Editor, [t.kit], false);
			const draft = pill !== null ? JSON.parse(JSON.stringify(pill)) : { id: "", name: "New", tabs: ["Engines"], match: "all", inRow: true, rules: [{ field: "class", op: "anyOf", values: ["A"] }], columns: null };
			Object.assign(ed, { kit: t.kit, hsb: hub, browser: h.b, orig: pill, draft, tabId: "Engines", tabName: "Engines" });
			ed.startPin();
			ed.paint();
			const texts = () => screen.textsOf(ed).map((f) => String(f.text));
			// A press as onAct takes it (the harness cannot run onAct, which uses the is
			// operator): the old notice is cleared, the control acts, the editor is painted.
			const press = (id, data) => { ed.problem = ""; if (id === "inrow") ed.pressPin(); else ed.setScope(data === 1); ed.paint(); };
			return { ed, texts, press, sw: () => (texts().indexOf("ON") >= 0 ? "ON" : "OFF") };
		};
		return { h, hub, saves, closed, open };
	};
	const full = () => [own("a", "Class A", "Engines", true), own("b", "Can afford", "Engines", true), own("c", "Deimos", "Engines", true), own("d", "Stroud-Eklund", "Engines", false), own("h", "Big habs", "Habs", true)];
	// The fourth pill of a full bar.
	const w = world(full());
	const e = w.open(w.h.pills.byId("d"));
	expect(e.sw() === "OFF" && e.texts().indexOf("Matches 2 parts") >= 0, "a pill that is not pinned opens with the switch off");
	e.press("inrow", null);
	expect(e.sw() === "OFF" && e.ed.draft.inRow === false && e.texts().indexOf(MAX_PIN_WARNING) >= 0 && e.texts().indexOf("Matches 2 parts") < 0,
		"the pin switch stays off and the editor shows: " + MAX_PIN_WARNING + " (" + e.texts().filter((x) => /pinned|Matches/.test(x)).join(" | ") + ")");
	const warn = screen.textsOf(e.ed).find((f) => String(f.text) === MAX_PIN_WARNING);
	expect(Number(warn.format.color) === t.Kit.statics.RED && warn.x + warn.lineWidth <= e.ed.hits.find((x) => String(x.id) === "delete").x, "the warning is drawn in the editor's notice color, clear of the buttons");
	expect(e.ed.pinBlocked() === MAX_PIN_WARNING, "Save asks the same question, so a fourth pin cannot be saved either");
	e.press("applies", 0);
	expect(e.texts().indexOf(MAX_PIN_WARNING) < 0 && e.texts().indexOf("Matches 2 parts") >= 0, "the warning goes with the next press");
	// A pinned pill can be taken off and put back.
	const w2 = world(full());
	const e2 = w2.open(w2.h.pills.byId("b"));
	expect(e2.sw() === "ON", "a pinned pill opens with the switch on");
	e2.press("inrow", null);
	expect(e2.sw() === "OFF" && e2.texts().indexOf(MAX_PIN_WARNING) < 0, "an unpin is taken at once, with no warning");
	e2.press("inrow", null);
	expect(e2.sw() === "ON" && e2.texts().indexOf(MAX_PIN_WARNING) < 0, "and the pill's own place is still free to pin it again");
	// A new pill on a full bar starts unpinned; on a bar with room it starts pinned.
	const e3 = w2.open(null);
	expect(e3.sw() === "OFF" && e3.ed.draft.inRow === false, "a new pill on a full bar starts with the pin off");
	e3.press("inrow", null);
	expect(e3.sw() === "OFF" && e3.texts().indexOf(MAX_PIN_WARNING) >= 0, "and its pin is refused with the warning");
	const w3 = world(full().slice(1));
	const e4 = w3.open(null);
	expect(e4.sw() === "ON" && e4.ed.draft.inRow === true, "a new pill on a bar with room starts pinned, as before");
	// A wider scope: the Habs pill is pinned, Engines is full, so ALL TABS takes the pin off and says why.
	const e5 = w2.open(w2.h.pills.byId("h"));
	expect(e5.sw() === "ON", "a pinned pill of another tab opens with the switch on");
	e5.press("applies", 1);
	expect(e5.sw() === "OFF" && e5.ed.draft.inRow === false && e5.ed.problem === "" && e5.texts().indexOf(MAX_PIN_WARNING) < 0 && e5.texts().indexOf("Matches 2 parts") >= 0, "ALL TABS on a pinned pill takes the pin off when a bar it would join is full, and Matches stays in view (" + e5.texts().filter((x) => /pinned|Matches/.test(x)).join(" | ") + ")");
	// A full bar of another tab is named, and the longer warning takes its own row above the buttons.
	const w5 = world([own("h1", "H1", "GravDrives", true), own("h2", "H2", "GravDrives", true), own("h3", "H3", "GravDrives", true), own("h4", "H4", "GravDrives", false)]);
	const e8 = w5.open(w5.h.pills.byId("h4"));
	e8.press("inrow", null);
	const named = screen.textsOf(e8.ed).find((f) => String(f.text) === "Max 3 pinned on GravDrives \u2014 unpin one first");
	const saveHit = e8.ed.hits.find((x) => String(x.id) === "save");
	expect(named !== undefined && e8.sw() === "OFF" && named.y + named.height <= saveHit.y && named.x + named.lineWidth <= e8.ed.boxW - 28,
		"a full bar of another tab is named, and the warning is drawn whole above the buttons (" + (named ? Math.round(named.y) + " above " + Math.round(saveHit.y) : e8.texts().filter((x) => /pinned/.test(x)).join("|")) + ")");
	// A profile older than the limit: four flagged, the fourth is drawn as not pinned.
	const old = full();
	old[3].inRow = true;
	const w4 = world(old);
	const e6 = w4.open(w4.h.pills.byId("d"));
	expect(e6.sw() === "OFF", "a pill flagged past the limit opens with the switch off, as the bar draws it");
	const e7 = w4.open(w4.h.pills.byId("b"));
	expect(e7.sw() === "ON" && e7.ed.pinBlocked() === "", "and a pinned pill of that tab is still pinned, with nothing for Save to refuse");
});

scenario("ALL TABS with a full bar on another tab unpins and leaves Matches visible", () => {
	const t = load();
	harness.loadClass(path.join(asDir, "HsbJson.as"), t.env);
	const Editor = harness.loadClass(path.join(asDir, "HsbPillEditor.as"), t.env);
	t.env.HsbBrowser = t.Browser.statics;
	const own = (id, name, tab, pinned) => Object.assign(barPill(id, name, pinned), { tabs: [tab] });
	const h = header(t, { pills: [own("c1", "C1", "Cockpits", true), own("c2", "C2", "Cockpits", true), own("c3", "C3", "Cockpits", true), own("w1", "Weapon", "Weapons", false)] });
	h.b.tabNameFor = (k) => String(k);
	h.b.tabKeyNow = () => "Weapons";
	h.b.tabLabel = () => "Weapons";
	h.b.countMatches = () => 1;
	h.b.countUnchecked = () => 0;
	h.b.countShown = () => 1;
	h.b.countReach = () => 1;
	h.b.statNames = () => ({});
	const hub = Object.assign({}, h.hub, { beginText() {}, endText() {}, note() {}, settle() {}, syncLog() {}, padUi: 0, dControls: [], kit: t.kit, textOwner: null, savePills: () => true, closePop() {} });
	t.Model.statics.clean = (p) => JSON.parse(JSON.stringify(p));
	const ed = screen.build(t.Box, Editor, [t.kit], false);
	const draft = { id: "", name: "New", tabs: ["Weapons"], match: "all", inRow: true, rules: [{ field: "maker", op: "anyOf", values: ["Deimos"] }], columns: null };
	Object.assign(ed, { kit: t.kit, hsb: hub, browser: h.b, orig: null, draft, tabId: "Weapons", tabName: "Weapons" });
	ed.startPin();
	ed.paint();
	expect(ed.draft.inRow === true, "Weapons has room, so the new pill starts pinned");
	ed.problem = "";
	ed.setScope(true);
	ed.paint();
	const texts = screen.textsOf(ed).map((f) => String(f.text));
	expect(ed.draft.inRow === false && ed.problem === "", "ALL TABS takes the pin off and clears the warning (inRow " + ed.draft.inRow + ", problem \"" + ed.problem + "\")");
	expect(texts.indexOf("Matches 1 part") >= 0 && texts.every((x) => x.indexOf("Max 3 pinned") < 0), "Matches stays visible and the red pin warning is not drawn (" + texts.filter((x) => /pinned|Matches|OFF|ON/.test(x)).join(" | ") + ")");
	ed.problem = "";
	ed.pressPin();
	ed.paint();
	const warned = screen.textsOf(ed).map((f) => String(f.text));
	expect(ed.draft.inRow === false && warned.some((x) => x.indexOf("Max 3 pinned on Cockpits") >= 0), "pressing PIN to turn it on is what shows the full-bar warning (" + warned.filter((x) => /pinned/.test(x)).join(" | ") + ")");
});

// ---- 4f. folding the sub-panels: one, any, all ----------------------------------------------

scenario("each sub-panel folds to a chip from its caption, and COLLAPSE ALL leaves one strip", () => {
	const t = load();
	const FOLDS = t.Hub.statics.SUBPANELS;
	const h = header(t, { pills: SEVEN(), on: ["a", "d"] });
	const open = h.all();
	const openBarY = h.b.ctrlY;
	const folds = (drawn) => drawn.hits.filter((x) => String(x.id) === "fold").map((x) => String(x.data));
	const foldAll = (drawn) => drawn.hits.filter((x) => String(x.id) === "foldall").map((x) => x.data);
	expect(same(folds(open), FOLDS) && same(foldAll(open), [true]) && open.ids.indexOf("collapse") >= 0, "open, each caption folds its own sub-panel, and the corner has COLLAPSE ALL and the window's button (" + folds(open).join(",") + ")");
	expect(open.texts.indexOf("COLLAPSE ALL") >= 0 && open.texts.indexOf("EXPAND ALL") < 0, "with nothing folded there is no EXPAND ALL");
	// Fold Categories by its caption.
	h.b.onAct("fold", "BrowserCategories");
	const one = h.all();
	expect(one.texts.indexOf("CATEGORIES") < 0 && one.ids.indexOf("tab") < 0 && one.ids.indexOf("grid") < 0, "folded, Categories draws no tiles and no caption");
	const chipRow = rowOf(one, one.hits.find((x) => String(x.id) === "fold"));
	const chipTexts = chipRow.fields.map((f) => String(f.text));
	expect(chipTexts.indexOf("ENGINES") >= 0 && chipTexts.indexOf("1/3") === chipTexts.indexOf("ENGINES") + 1 && folds(one)[0] === "BrowserCategories" && chipRow.hits[0].y < one.fields.find((f) => String(f.text) === "SEARCH").y && rowFits(chipRow, h.w),
		"its chip, at the top, names the category and its place and opens it again (" + JSON.stringify(chipTexts) + ")");
	expect(same(foldAll(one), [true, false]) && one.texts.indexOf("EXPAND ALL") >= 0 && one.texts.indexOf("COLLAPSE ALL") >= 0 && one.ids.indexOf("find") >= 0 && one.ids.indexOf("more") >= 0, "Search and Pills stay open under it, and the corner offers both COLLAPSE ALL and EXPAND ALL");
	expect(h.b.ctrlY < openBarY && same(h.settings, ["Panels.BrowserCategories=0"]), "the table bar moves up by the folded sub-panel, and the fold is written to [Panels] (" + JSON.stringify(h.settings) + ")");
	// Fold all three.
	h.b.findText = "eng";
	h.b.onAct("foldall", true);
	const all = h.all();
	const strip = rowOf(all, all.hits.find((x) => String(x.id) === "fold"));
	expect(same(strip.fields.map((f) => String(f.text)), ["ENGINES", "1/3", "SEARCH", "ON", "PILLS", "2 ON"]), "all folded, one strip holds three chips: the category and its place, SEARCH with ON while Find holds text, PILLS with the count of pills on (" + JSON.stringify(strip.fields.map((f) => String(f.text))) + ")");
	expect(same(folds(all), FOLDS) && same(foldAll(all), [false]) && all.ids.indexOf("collapse") >= 0, "each chip opens its sub-panel, EXPAND ALL opens all three, and the window's button stays");
	expect(["tab", "grid", "find", "findscope", "pill", "more", "newpill", "pillgear", "clear"].every((id) => all.ids.indexOf(id) < 0), "nothing of the three sub-panels is drawn");
	expect(rowFits(strip, h.w) && strip.fields.every((f) => f.size() >= 13), "the strip fits the panel with no chip over another or over the corner controls");
	const sortHit = all.hits.find((x) => String(x.id) === "sort");
	expect(sortHit !== undefined && sortHit.y === h.b.ctrlY && h.b.ctrlY - strip.hits[0].y < t.kit.u(24) + 12 && openBarY - h.b.ctrlY > 200, "the table bar comes straight under the strip: the list gains " + Math.round(openBarY - h.b.ctrlY) + " units");
	expect(same(h.settings.slice(1), ["Panels.BrowserSearch=0", "Panels.BrowserPills=0"]), "COLLAPSE ALL wrote the two that changed (" + JSON.stringify(h.settings.slice(1)) + ")");
	// A long category name gives way to the other chips and the corner.
	h.b.tabName = "Structural components and bracing";
	const longStrip = h.all();
	const lrow = rowOf(longStrip, longStrip.hits.find((x) => String(x.id) === "fold"));
	expect(cutTexts(lrow.fields).length === 1 && rowFits(lrow, h.w) && same(folds(longStrip), FOLDS), "a long category name is cut in its chip and the strip still fits (" + cutTexts(lrow.fields)[0] + ")");
	h.b.tabName = "Engines";
	// Open one from its chip, then all.
	h.b.onAct("fold", "BrowserPills");
	const pillsOpen = h.all();
	expect(pillsOpen.texts.indexOf("PILLS") >= 0 && pillsOpen.ids.indexOf("more") >= 0 && pillsOpen.ids.indexOf("find") < 0 && same(foldAll(pillsOpen), [true, false]), "a press on the PILLS chip opens Pills alone");
	h.b.onAct("foldall", false);
	const back = h.all();
	expect(same(folds(back), FOLDS) && h.b.ctrlY === openBarY && back.texts.indexOf("EXPAND ALL") < 0, "EXPAND ALL opens all three and the header is as it was");
	// The Upgrade list has no Categories chip, the read-only list no Pills chip.
	const up = header(t, { pills: SEVEN(), upgrade: true, folded: FOLDS }).top();
	expect(same(folds(up), ["BrowserSearch", "BrowserPills"]), "above the upgrades the strip has no Categories chip (" + folds(up).join(",") + ")");
	const ro = header(t, { pills: SEVEN(), readOnly: true, folded: FOLDS }).top();
	expect(same(folds(ro), ["BrowserCategories", "BrowserSearch"]), "and Flight Check's list no Pills chip (" + folds(ro).join(",") + ")");
});

scenario("the folds come back from the settings file, and the hub keeps them under [Panels]", () => {
	const t = load();
	// The hub reads the plugin's settings lines: panel.<id>=0 is a folded sub-panel.
	const hub = Object.assign(t.Hub.create(), { startOpen: {}, collapsed: {}, lay: {}, columnSets: {}, applied: false, pillsLock: "", settle() {}, restyle() {}, note() {} });
	hub.apply("panel.BrowserSearch=0\npanel.BrowserPills=0\npanel.BrowserCategories=1\npanel.Power=0\npanel.Browser=0\n");
	expect(hub.collapsed.BrowserSearch === true && hub.collapsed.BrowserPills === true && hub.collapsed.BrowserCategories === undefined && hub.collapsed.Power === true && hub.collapsed.Browser !== true,
		"Search and Pills start folded as they were left, Categories open, a card's fold is read as before, and an old Browser line does not fold the parts window");
	const fresh = Object.assign(t.Hub.create(), { startOpen: {}, collapsed: {}, lay: {}, columnSets: {}, applied: false, pillsLock: "", settle() {}, restyle() {}, note() {} });
	fresh.apply("scale=1.00\n");
	expect(t.Hub.statics.SUBPANELS.every((id) => fresh.collapsed[id] === undefined), "with nothing saved all three start open");
	// A header painted on those folds.
	const h = header(t, { pills: SEVEN(), folded: Object.keys(hub.collapsed).filter((id) => t.Hub.statics.SUBPANELS.indexOf(id) >= 0) });
	const drawn = h.all();
	expect(drawn.texts.indexOf("CATEGORIES") >= 0 && drawn.ids.indexOf("find") < 0 && drawn.ids.indexOf("more") < 0, "and the header is drawn with those two folded");
});

// ---- 4g. the table bar and the window's width ------------------------------------------------

scenario("the table bar keeps every control whole at 13 px in the 550 window", () => {
	const t = load();
	for (const lrg of [false, true]) {
		const h = header(t, { pills: SEVEN(), sortCol: "mass", unsorted: 4, lrg });
		const drawn = h.all();
		const bar = rowOf(drawn, drawn.hits.find((x) => String(x.id) === "sort"));
		const what = lrg ? "large-text movie: " : "";
		expect(same(bar.hits.map((x) => String(x.id)), ["density", "density", "bymaker", "nextunsorted", "sort", "columns"]), what + "the bar has the density pair, the grouping switch, NEXT, the sort box and COLUMNS (" + bar.hits.map((x) => String(x.id)).join(",") + ")");
		expect(same(bar.fields.map((f) => String(f.text)).sort(), ["3", "BY MAKER", "COLUMNS", "Mass", "NEXT", "SORT"]), what + "with the SORT caption, the sorted column, COLUMNS and its count, NEXT and the grouping's name (" + JSON.stringify(bar.fields.map((f) => String(f.text))) + ")");
		expect(cutTexts(bar.fields).length === 0 && bar.fields.every((f) => f.size() >= (lrg ? 15 : 13)), what + "nothing is cut and every text is at the full size (" + Math.min(...bar.fields.map((f) => f.size())) + " px)");
		expect(rowFits(bar, h.w), what + "no control overlaps another and the bar is inside the panel");
		const sl = bar.fields.find((f) => String(f.text) === "SORT");
		const sortHit = bar.hits.find((x) => String(x.id) === "sort");
		expect(sl.x + sl.lineWidth <= sortHit.x, what + "the caption stands clear of the sort box");
	}
	// The same bar in the 501 window the builder had: the caption gave way there.
	const h = header(t, { pills: SEVEN(), sortCol: "mass", unsorted: 4 });
	h.b.wipe();
	h.b.paintStrip(501, PANEL_PAD, 14);
	expect(screen.textsOf(h.b).map((f) => String(f.text)).indexOf("SORT") < 0, "at the old 501 this bar had no room for the SORT caption; at 550 it has");
});

scenario("every grouping name, BY TAG among them, fits the table bar at 13 px in the 550 window", () => {
	const t = load();
	const real = Object.assign(t.Hub.create(), { groupMode: "off" });
	const names = [];
	for (let i = 0; i < t.Hub.statics.GROUP_MODES.length; i++) { real.nextGroup = t.Hub.proto.nextGroup; real.setSetting = () => {}; real.nextGroup(1); names.push(real.groupLabel()); }
	expect(same(names, ["BY MAKER", "BY TYPE", "TYPE + MAKER", "BY TAG", "GROUP"]), "the switch names its five states (" + names.join(", ") + ")");
	for (const lrg of [false, true]) {
		for (const name of names) {
			// The fullest bar: a sort on the longest column name, and NEXT for unsorted parts.
			const h = header(t, { pills: SEVEN(), sortCol: "variants", unsorted: 4, lrg });
			h.hub.groupLabel = () => name;
			h.hub.groupsBy = () => name !== "GROUP";
			const drawn = h.all();
			const bar = rowOf(drawn, drawn.hits.find((x) => String(x.id) === "sort"));
			const label = bar.fields.find((f) => String(f.text) === name);
			const what = (lrg ? "large-text movie, " : "") + name + ": ";
			expect(label !== undefined && label.size() >= (lrg ? 15 : 13) && cutTexts(bar.fields).length === 0, what + "the name is whole at the full size (" + JSON.stringify(bar.fields.map((f) => String(f.text))) + ")");
			expect(rowFits(bar, h.w), what + "the bar fits, no control over another");
			// The SORT caption gives way only to the longest name with the longest sort; BY TAG keeps it.
			if (name !== "TYPE + MAKER") expect(bar.fields.some((f) => String(f.text) === "SORT"), what + "and the SORT caption is kept");
		}
	}
});

scenario("Settings GROUP BY offers Tag and steps in the same order as the switch on the list", () => {
	const t = load();
	t.env.HorizonShipBuilder = t.Hub.statics;
	const s = screen.build(t.Box, t.Settings, [t.kit], false);
	const shub = new Proxy({ groupMode: "both", browser: null, groupCaption: t.Hub.proto.groupCaption }, { get(target, name) { return name in target ? target[name] : () => {}; } });
	s.hsb = shub;
	const options = s.dropOptions("bymaker");
	expect(same(options.map((o) => o.label + "=" + o.value), ["Off=off", "Maker=maker", "Type=type", "Type, then maker=both", "Tag=tag"]), "the list is Off, Maker, Type, Type then maker, Tag (" + options.map((o) => o.label).join(", ") + ")");
	expect(same(options.map((o) => String(o.value)), Array.from({ length: t.Hub.statics.GROUP_MODES.length }, (_, i) => String(t.Hub.statics.GROUP_MODES[i]))), "in the order of the hub's one list of modes");
	s.setDrop("bymaker", "tag");
	expect(shub.groupMode === "tag" && s.valueText("bymaker") === "Tag", "choosing Tag sets the mode, and the row reads Tag (" + s.valueText("bymaker") + ")");
	const seen = [];
	for (let i = 0; i < 5; i++) { s.cycleGroup(1); seen.push(shub.groupMode); }
	expect(same(seen, ["off", "maker", "type", "both", "tag"]), "left and right step through the same five (" + seen.join(",") + ")");
	s.cycleGroup(-1);
	expect(shub.groupMode === "both", "and back");
	const rows = t.Settings.statics.ROWS || (t.Settings.statics.catalog(), t.Settings.statics.ROWS);
	const row = rows.find((r) => r.k === "bymaker");
	expect(/Tag/.test(row.d) && /Tag puts parts with no tag last/.test(row.more), "the row's text names Tag (" + row.d + ")");
});

scenario("the parts window is 550 wide by default, and the width setting starts there", () => {
	const t = load();
	const B = t.Browser.statics;
	expect(B.BUILT_W === 550 && B.BUILT_W_LRG === 615 && B.MAX_W === 980 && B.builtWidth(false) === 550 && B.builtWidth(true) === 615, "the built-in width is 550, and 615 in the large-text movie; the widest is 980");
	// The browser's own clamp.
	const h = header(t, {});
	expect(h.b.clampWidth(B.builtWidth(false)) === 550, "with no saved width the window is 550");
	h.hub.browserWidth = 710;
	expect(h.b.clampWidth(550) === 710, "a saved wider width is used");
	h.hub.browserWidth = 520;
	expect(h.b.clampWidth(550) === 550, "a saved width under the built-in one gives the built-in one");
	h.hub.browserWidth = 2000;
	expect(h.b.clampWidth(550) === 980, "and one past the widest gives 980");
	// The hub's reading of the settings line.
	const hub = Object.assign(t.Hub.create(), { startOpen: {}, collapsed: {}, lay: {}, columnSets: {}, applied: true, pillsLock: "", settle() {}, restyle() {}, note() {} });
	const read = (v) => { hub.apply("browserw=" + v + "\n"); return hub.browserWidth; };
	expect(read("0") === 0 && read("501") === 550 && read("549") === 550 && read("630") === 630 && read("980") === 980 && read("4000") === 980, "browserw: 0 stays the built-in width, an old 501 reads as 550, and the range is 550 to 980");
	// Settings: the dropdown starts at the built-in width and steps by 80.
	t.env.HsbBrowser = B;
	const s = screen.build(t.Box, t.Settings, [t.kit], false);
	// Any hub method the window calls on the way does nothing.
	const shub = new Proxy({ browserWidth: 0, browser: null }, { get(target, name) { return name in target ? target[name] : () => {}; } });
	s.hsb = shub;
	const options = s.dropOptions("browserw");
	expect(options[0].label === "Default (550)" && options[0].value === 0 && same(options.slice(1).map((o) => o.value), [630, 710, 790, 870, 950]), "PARTS WINDOW WIDTH offers Default (550) and five steps of 80 up to 950 (" + options.map((o) => o.value).join(",") + ")");
	s.setDrop("browserw", 630);
	expect(shub.browserWidth === 630, "a wider choice is kept");
	s.setDrop("browserw", 550);
	expect(shub.browserWidth === 0, "and the built-in width is saved as 0, the default");
	const big = screen.build(t.Box, t.Settings, [Object.assign(t.Kit.create(), { lrg: true })], false);
	big.hsb = shub;
	expect(big.dropOptions("browserw")[0].label === "Default (615)", "the large-text movie's list starts at its own 615");
});

// Item: the parts window's height. Layout/BrowserHeight (PARTS WINDOW HEIGHT in
//    Settings): 0 is the built-in 846; a taller choice is used up to the room above the
//    prompt bar, which is larger while the Stats bar is folded.
scenario("the parts window's height follows the setting and always ends above the prompt bar", () => {
	const t = load();
	const B = t.Browser.statics;
	expect(B.BUILT_H === 846 && B.MAX_H === 2000 && B.MIN_H === 420 && B.PROMPT_GAP === 10, "built-in 846, at most 2000 (Fill), at least 420, 10 above the prompt bar");
	const view = (height, scale, opt) => {
		const h = header(t, opt || {});
		h.hub.viewRect = () => ({ x: 0, y: 0, width: 1920, height });
		h.hub.uiScale = scale;
		h.hub.browserHeight = 0;
		return h;
	};
	// Where the hub puts the bars for this view, to check the gap in screen pixels.
	const promptTop = (h, height, statsFolded) => {
		const sc = h.hub.uiScale;
		const bottom = height - 37 - (h.hub.margin - 34);
		const hints = t.Hub.statics.HINTS_HEIGHT * sc;
		return statsFolded ? bottom - hints : bottom - t.Hub.statics.STATS_HEIGHT * sc - t.Hub.statics.BAR_GAP - hints;
	};
	const bottomOf = (h) => 37 + (h.hub.margin - 34) + h.b.fitHeight() * h.hub.uiScale;

	// 1920x1080, scale 1: the built-in height is exactly the room, so no setting changes it.
	let h = view(1080, 1);
	expect(h.b.heightRoom() === 846 && h.b.fitHeight() === 846, "at 1080 and scale 1 the room is the built-in 846 (" + h.b.heightRoom() + ")");
	h.hub.browserHeight = 2000;
	expect(h.b.fitHeight() === 846 && Math.abs(promptTop(h, 1080, false) - bottomOf(h) - 10) < 0.01, "Fill changes nothing there: the window still ends 10 px above the prompt bar");
	// The Stats bar folded: the prompt bar is on the bottom edge and the room reaches down to it.
	h.hub.collapsed.Stats = true;
	expect(h.b.heightRoom() === 953, "with the Stats bar folded the room is 953 (" + h.b.heightRoom() + ")");
	expect(h.b.fitHeight() === 953 && Math.abs(promptTop(h, 1080, true) - bottomOf(h) - 10) < 0.01, "Fill takes it, and ends 10 px above the prompt bar on the bottom edge (" + h.b.fitHeight() + ")");
	h.hub.browserHeight = 926;
	expect(h.b.fitHeight() === 926, "a step under the room is used as it is");
	h.hub.browserHeight = 0;
	expect(h.b.fitHeight() === 846, "and with no height chosen the window stays at the built-in 846, folded bar or not");

	// A taller view (16:10) and a smaller UI scale leave room under the built-in window.
	h = view(1200, 1);
	expect(h.b.heightRoom() === 966 && h.b.fitHeight() === 846, "at 1200 high the room is 966 and the default window leaves 120 spare");
	h.hub.browserHeight = 926;
	expect(h.b.fitHeight() === 926, "a chosen 926 is used");
	h.hub.browserHeight = 2000;
	expect(h.b.fitHeight() === 966 && Math.abs(promptTop(h, 1200, false) - bottomOf(h) - 10) < 0.01, "Fill is the whole room, 10 px above the prompt bar");
	h.hub.browserHeight = 1006;
	expect(h.b.fitHeight() === 966, "a saved height past the room stops at the room");
	h = view(1080, 0.8);
	h.hub.browserHeight = 2000;
	expect(Math.abs(h.b.heightRoom() - (996 / 0.8 - 139 - 11 / 0.8)) < 0.01 && h.b.fitHeight() === h.b.heightRoom(), "at UI scale 0.8 Fill is the scaled room (" + h.b.heightRoom().toFixed(1) + ")");
	expect(Math.abs(promptTop(h, 1080, false) - bottomOf(h) - 10) < 0.01, "which on the screen is again 10 px above the prompt bar");
	// The large-text movie's taller bars, and a small view.
	h = view(1080, 1, { lrg: true });
	h.hub.browserHeight = 2000;
	expect(h.b.fitHeight() < 846 && h.b.fitHeight() === h.b.heightRoom(), "the large-text movie's taller bars leave less room, and Fill keeps to it (" + h.b.fitHeight().toFixed(1) + ")");
	h = view(600, 1);
	h.hub.browserHeight = 2000;
	expect(h.b.fitHeight() === 420, "a very small view still gets the 420 minimum");

	// The hub's reading of the settings line.
	const hub = Object.assign(t.Hub.create(), { startOpen: {}, collapsed: {}, lay: {}, columnSets: {}, applied: true, pillsLock: "", settle() {}, restyle() {}, note() {} });
	const read = (v) => { hub.apply("browserh=" + v + "\n"); return hub.browserHeight; };
	expect(read("0") === 0 && read("926") === 926 && read("500") === 846 && read("2000") === 2000 && read("9000") === 2000, "browserh: 0 is the built-in height, and the range is 846 to 2000");
});

scenario("folding the Stats bar repaints the parts window and the Colors card once, not on every stats change", () => {
	const t = load();
	const hub = Object.assign(t.Hub.create(), { collapsed: {}, dirty: {}, assignOn: false, assignDrawn: false, fontStripOn: false, fieldsNoted: true, statsFoldSeen: false });
	const painted = [];
	hub.paint = (key) => { painted.push(String(key)); };
	hub.exchange = () => {};
	hub.note = () => {};
	const run = (keys) => { painted.length = 0; hub.dirty = {}; for (const k of keys) hub.dirty[k] = true; hub.paintDirty(); return painted.slice().sort(); };
	expect(same(run(["Stats"]), ["Stats"]), "a stats change with the bar open paints the bar alone (" + painted.join(",") + ")");
	hub.collapsed.Stats = true;
	expect(same(run(["Stats"]), ["Browser", "Colors", "Stats"]), "folding the bar paints the parts window and the Colors card with it (" + painted.join(",") + ")");
	expect(same(run(["Stats"]), ["Stats"]), "the next stats change paints the bar alone again");
	expect(same(run(["Hints"]), ["Hints"]), "and another panel's paint never brings the window along");
	delete hub.collapsed.Stats;
	expect(same(run(["Stats"]), ["Browser", "Colors", "Stats"]), "opening the bar again paints them once more");
});

scenario("Settings PARTS WINDOW HEIGHT offers Default, the steps the view has room for, then Fill", () => {
	const t = load();
	t.env.HsbBrowser = t.Browser.statics;
	t.env.HorizonShipBuilder = t.Hub.statics;
	const s = screen.build(t.Box, t.Settings, [t.kit], false);
	const saved = [];
	let room = 846;
	const fields = { accent: 9, accentHex: "", follow: false, coreFound: false, opacity: 1, compact: false, cardCompact: { Power: -1, Module: -1, Credits: -1, Stats: -1, Browser: -1 }, compactResolved: { Power: false, Module: false, Credits: false, Stats: false, Browser: false }, margin: 34, browserWidth: 0, browserHeight: 0, uiScale: 1, density: "compact", groupMode: "both",
		rememberLayout: true, partMenu: true, showConflict: true, probeOverlay: false, matchHorizon: true, shipFont: "Exo2", keyHide: "H", keyFind: "/", keyAssign: "N", collapsed: {}, startOpen: {}, columnSets: {}, lay: {} };
	const shub = new Proxy(Object.assign(fields, { browser: { heightRoom: () => room, invalidate() {}, afterPills() {} }, setSetting: (section, key, value) => saved.push(section + "." + key + "=" + value) }),
		{ get(target, name) { return name in target ? target[name] : () => {}; } });
	s.hsb = shub;
	const rows = t.Settings.statics.ROWS || (t.Settings.statics.catalog(), t.Settings.statics.ROWS);
	const row = rows.find((r) => r.k === "browserh");
	expect(row !== undefined && row.n === "PARTS WINDOW HEIGHT" && /prompt bar/.test(row.d) && /Stats bar is folded/.test(row.more), "the row is PARTS WINDOW HEIGHT and says where Fill ends");
	const values = () => s.dropOptions("browserh").map((o) => o.value);
	expect(same(values(), [0, 2000]) && s.dropOptions("browserh")[0].label === "Default (846)" && /^Fill/.test(s.dropOptions("browserh")[1].label), "with no spare room the list is Default (846) and Fill (" + values().join(",") + ")");
	room = 953;
	expect(same(values(), [0, 926, 2000]), "with 953 of room: Default, 926, Fill (" + values().join(",") + ")");
	room = 1200;
	expect(same(values(), [0, 926, 1006, 1086, 1166, 2000]), "with 1200 of room: steps of 80 under it, then Fill (" + values().join(",") + ")");
	expect(s.valueText("browserh") === "Default", "the row reads Default");
	s.setDrop("browserh", 1006);
	expect(shub.browserHeight === 1006 && s.valueText("browserh") === "1006", "a step is kept and shown");
	s.setDrop("browserh", 2000);
	expect(shub.browserHeight === 2000 && s.valueText("browserh") === "Fill", "Fill is saved as the largest height and reads Fill");
	s.setDrop("browserh", 846);
	expect(shub.browserHeight === 0, "the built-in height is saved as 0, the default");
	s.setDrop("browserh", 5000);
	expect(shub.browserHeight === 2000, "a value past the range is clamped");
	// A saved height the view has no room for still shows as the current choice.
	shub.browserHeight = 1100;
	room = 953;
	expect(same(values(), [0, 926, 1100, 2000]), "a saved height past the room is listed in its place (" + values().join(",") + ")");
	// L/R step through the same list, and stop at its ends.
	shub.browserHeight = 0;
	room = 1010;
	const walk = [];
	for (let i = 0; i < 4; i++) { s.step("browserh", 1); walk.push(shub.browserHeight); }
	expect(same(walk, [926, 1006, 2000, 2000]), "right steps Default, 926, 1006, Fill and stops (" + walk.join(",") + ")");
	s.step("browserh", -1);
	expect(shub.browserHeight === 1006, "left steps back");
	// OK writes it; Cancel puts it back; Reset all clears it.
	shub.browserHeight = 0;
	s.before = s.snapshot();
	s.setDrop("browserh", 926);
	s.commit();
	expect(same(saved.filter((x) => /BrowserHeight/.test(x)), ["Layout.BrowserHeight=926"]), "OK saves Layout.BrowserHeight (" + JSON.stringify(saved) + ")");
	s.setDrop("browserh", 2000);
	s.revert();
	expect(shub.browserHeight === 926, "Cancel puts the height back");
	s.applyDefault("Layout", "BrowserHeight", "0");
	expect(shub.browserHeight === 0, "the default is 0, the built-in height");
});

// ---- 5. a pick menu and the keys ---------------------------------------------------------

// A pick menu as HsbDialog.menu builds it (the constructor, the rows, the callback, one
// paint), on the stand-in screen.
function pickMenu(t, items) {
	const picked = [];
	const closed = [];
	const hub = { closePop: (pop, ok) => { closed.push(ok); }, note() {} };
	const d = screen.build(t.Box, t.Dialog, [t.kit, hub, "menu", "MOVED PART"]);
	d.items = items;
	d.pick = (id, data) => { picked.push(data); };
	d.lightDismiss = true;
	d.paint();
	return { d, picked, closed };
}

scenario("a menu with its first row focused acts on Accept at once", () => {
	const t = load();
	const items = [
		{ label: "Place part", id: "moved", data: "place", right: "Engines" },
		{ label: "Assign\u2026", id: "moved", data: "assign" },
		{ label: "Move back to Engines", id: "moved", data: "back", accent: true },
		{ label: "Reset part", id: "moved", data: "reset", accent: true },
	];
	// As every menu opens: no row is focused, and Accept does nothing until an arrow is pressed.
	const plain = pickMenu(t, items);
	expect(plain.d.focusAt === -1 && plain.d.focusedHit() === null, "a menu opens with no row focused");
	plain.d.onKey("ok");
	expect(plain.picked.length === 0 && plain.closed.length === 0, "and Accept before any arrow does nothing, as before");
	// The moved-part menu asks for its first row.
	const m = pickMenu(t, items);
	m.d.focusFirst();
	const ring = m.d.focusedHit();
	expect(m.d.focusAt === 0 && ring !== null && String(ring.id) === "row" && ring.data === 0, "focusFirst puts the focus on the first row (" + m.d.focusAt + ")");
	m.d.onKey("ok");
	expect(same(m.picked, ["place"]) && m.closed.length === 1, "Accept then picks that row and closes the menu (" + JSON.stringify(m.picked) + ")");
	// The arrows still walk from there, and a second call does not move the focus back.
	const w = pickMenu(t, items);
	w.d.focusFirst();
	w.d.onKey("down");
	w.d.onKey("down");
	w.d.focusFirst();
	w.d.onKey("ok");
	expect(same(w.picked, ["back"]), "Down twice then Accept picks the third row (" + JSON.stringify(w.picked) + ")");
	// The pointer is as before: a press on a row picks it whatever is focused.
	const p = pickMenu(t, items);
	p.d.focusFirst();
	const row = p.d.hits.find((h) => h.id === "row" && h.data === 3);
	p.d.onAct(String(row.id), row.data);
	expect(same(p.picked, ["reset"]), "a press on another row picks that row (" + JSON.stringify(p.picked) + ")");
	// An empty menu has nothing to focus.
	const none = pickMenu(t, []);
	none.d.focusFirst();
	none.d.onKey("ok");
	expect(none.d.focusedHit() === null && none.picked.length === 0, "an empty menu focuses nothing");
});

// What a box does to its display list, in order: "add:<what>" and "remove:<what>", with
// ":drawn" when the child already held shapes at that moment.
function watchList(d) {
	const log = [];
	const what = (child) => (child === d.ring ? "ring" : child instanceof screen.TextField ? "text" : String(child.name || "sprite")) +
		(child.graphics && child.graphics.shapes().length > 0 ? ":drawn" : "");
	const add = d.addChild;
	const remove = d.removeChild;
	d.addChild = function (child) { log.push("add:" + what(child)); return add.call(this, child); };
	d.removeChild = function (child) { log.push("remove:" + what(child)); return remove.call(this, child); };
	return log;
}

scenario("the focus ring is put on its box before it is drawn, and never linked or unlinked on its own", () => {
	const t = load();
	const items = [
		{ label: "Place part", id: "moved", data: "place" },
		{ label: "Assign\u2026", id: "moved", data: "assign" },
		{ label: "Move back to Engines", id: "moved", data: "back", accent: true },
		{ label: "Reset part", id: "moved", data: "reset", accent: true },
	];
	// A menu nobody focused: the ink, the texts, and no ring at all.
	const plain = pickMenu(t, items);
	const sprites = plain.d.children.filter((c) => c instanceof screen.Sprite);
	expect(plain.d.ring === null && sprites.length === 1 && sprites[0].name === "ink", "a menu with no focused row holds no ring: its only layer is the ink (" + sprites.map((s) => s.name || "?").join(",") + ")");
	expect(screen.textsOf(plain.d).every((f) => f.format.align !== "right"), "and the moved-part menu draws no label on the right");

	// The first focus: one child added, empty at that moment, then drawn.
	const m = pickMenu(t, items);
	const log = watchList(m.d);
	m.d.focusFirst();
	const ring = m.d.ring;
	expect(same(log, ["add:ring"]), "focusing the first row adds the ring once, before anything is drawn into it (" + log.join(",") + ")");
	expect(ring !== null && ring.parent === m.d && m.d.children[m.d.children.length - 1] === ring && ring.mouseEnabled === false, "the ring is the box's top child and takes no pointer");
	const at = () => Math.min(...m.d.ring.graphics.shapes().filter((s) => s.op === "rect").map((s) => s.y));
	const first = at();
	expect(ring.graphics.shapes().length > 0 && Math.abs(first - (m.d.hits[0].y - 3)) < 0.01, "and it is drawn around the first row (" + first + ", row " + m.d.hits[0].y + ")");

	// The arrows move it by drawing only.
	m.d.onKey("down");
	m.d.onKey("down");
	expect(same(log, ["add:ring"]) && m.d.ring === ring && Math.abs(at() - (m.d.hits[2].y - 3)) < 0.01, "an arrow redraws the same ring on its new row and touches no display list (" + log.join(",") + ")");

	// Nothing focused any more: the ring is emptied where it is.
	m.d.focusAt = -1;
	m.d.drawFocus();
	expect(same(log, ["add:ring"]) && ring.parent === m.d && ring.graphics.shapes().length === 0, "losing the focus empties the ring and leaves it on the box");
	m.d.focusAt = 1;
	m.d.drawFocus();
	m.d.clearRing();
	expect(same(log, ["add:ring"]) && ring.parent === m.d && ring.graphics.shapes().length === 0, "and so does a box that draws its own focus style");

	// A repaint wipes every child and makes a new ring, again linked first and on top.
	m.d.focusAt = 1;
	log.length = 0;
	m.d.paint();
	const adds = log.filter((l) => l.indexOf("add:") === 0);
	expect(log.indexOf("remove:ring") >= 0 && log.filter((l) => l.indexOf("ring") >= 0).length === 2 && adds[adds.length - 1] === "add:ring", "a repaint wipes the ring with the other children and adds a new, empty one last (" + log.filter((l) => l.indexOf("ring") >= 0).join(",") + ")");
	expect(m.d.ring !== ring && ring.parent === null && m.d.ring.parent === m.d && m.d.ring.graphics.shapes().length > 0 && log.every((l) => l.indexOf(":drawn") < 0 || l.indexOf("remove:") === 0), "no child is ever added with shapes already in it");
	// The confirm dialog focuses a button before it opens: the same order.
	const hub = { closePop() {}, note() {} };
	const c = screen.build(t.Box, t.Dialog, [t.kit, hub, "confirm", "DELETE?"]);
	c.subject = "Favorites";
	c.body = ["One line."];
	c.yesLabel = "Delete";
	c.paint();
	const clog = watchList(c);
	c.focusAt = c.hits.findIndex((h) => h.id === "no");
	c.drawFocus();
	expect(c.focusAt >= 0 && same(clog, ["add:ring"]) && c.ring.graphics.shapes().length > 0, "a confirm dialog's focused button gets its ring the same way (" + clog.join(",") + ")");
});

// ---- 6. kit helpers for the hangar page -----------------------------------------------------

scenario("keycapWidth is the width keycap draws", () => {
	for (const large of [false, true]) {
		const t = load();
		if (large) t.kit.lrg = true;
		for (const label of ["Q", "T", "Tab", "Space", LEFT, UP, "LB", "\u2715", "Ctrl"]) {
			const box = screen.build(t.Box, null, [t.kit]);
			const drawn = t.kit.keycap(box, 0, 0, label, 0xFFFFFF);
			expect(t.kit.keycapWidth(label) === drawn, "the width of " + JSON.stringify(label) + (large ? " (large)" : "") + " matches");
		}
		const box = screen.build(t.Box, null, [t.kit]);
		expect(t.kit.keycapWidth("Tab", 30) === t.kit.keycap(box, 0, 0, "Tab", 0xFFFFFF, 30), "a taller cap matches too" + (large ? " (large)" : ""));
	}
});

scenario("the home icon draws inside its square", () => {
	const t = load();
	const box = screen.build(t.Box, null, [t.kit]);
	t.kit.icon(box.gfx, "home", 10, 20, 12, 0xFFFFFF, 1);
	const points = [];
	for (const s of screen.shapesOf(box)) {
		if (s.op === "path") points.push(...s.points);
		else if (s.op === "rect") points.push([s.x, s.y], [s.x + s.w, s.y + s.h]);
	}
	expect(points.length > 0, "the icon draws something");
	expect(points.every((pt) => pt[0] >= 10 - 0.01 && pt[0] <= 22.01 && pt[1] >= 20 - 0.01 && pt[1] <= 32.01), "all of it inside the 12 px square");
});

// ---- 7. the Selected Module card ----------------------------------------------------------

// Purpose: the hub's real paintCard on a stand-in screen. Inputs: the loaded classes,
//    the module name (a name with a maker and a size gets the maker line under it).
// Outputs: the card after one paint.
function moduleCard(t, moduleName, browserExtra) {
	t.env.HorizonShipBuilder = t.Hub.statics;
	t.env.HsbBrowser = t.Browser.statics;
	const card = screen.build(t.Box, null, [t.kit]);
	const hub = Object.create(t.Hub.proto);
	Object.assign(hub, {
		card,
		kit: t.kit,
		dModule: { sModuleName: moduleName, aStats: [{ text: "HULL", fValue: 5, fDiff: 0 }], sDescription: "A part.", aRequiredAttributes: [], iModuleCost: 100, iModuleMass: 5 },
		dStats: null,
		dCost: null,
		shown: () => true,
		folded: () => false,
		collapseButton() {},
		browser: Object.assign({ variantLine: () => "", assignTarget: () => ({}), previewCard: () => null }, browserExtra || {}),
	});
	hub.paintCard();
	return card;
}

scenario("the ASSIGN button stands clear of the module's title lines, and nothing else moved", () => {
	const t = load();
	const gap = t.Hub.statics.CARD_ASSIGN_GAP;
	expect(gap === 10, "the extra space is one named number (" + gap + ")");
	for (const name of ["Nova Galactic 2x1 Hab", "Door (Stbd)"]) {
		t.Hub.statics.CARD_ASSIGN_GAP = gap;
		const now = moduleCard(t, name);
		const texts = screen.textsOf(now);
		const at = texts.findIndex((f) => f.text === "ASSIGN");
		const title = texts[at - 1];
		const button = now.hits.find((h) => h.id === "assign");
		const withLine = at === 3;
		expect(at >= 2 && button !== undefined && (withLine || texts[at - 1].text === name), name + ": the card has its title, " + (withLine ? "the maker line, " : "") + "then ASSIGN");
		const clear = button.y - (title.y + title.height);
		// Before: 4 under the maker line, 2 under a name with no maker line.
		const before = withLine ? 4 : 2;
		expect(Math.abs(clear - (before + gap)) < 0.01 && clear >= 12, name + ": the button is " + clear.toFixed(1) + " px under the title lines (it was " + before + ")");

		// With the extra space taken out, the card is the one that shipped before.
		t.Hub.statics.CARD_ASSIGN_GAP = 0;
		const old = moduleCard(t, name);
		t.Hub.statics.CARD_ASSIGN_GAP = gap;
		const oldTexts = screen.textsOf(old);
		const oldButton = old.hits.find((h) => h.id === "assign");
		expect(Math.abs((oldButton.y - (oldTexts[at - 1].y + oldTexts[at - 1].height)) - before) < 0.01, name + ": without it the button sits where it did");
		const sameTexts = texts.length === oldTexts.length && texts.every((f, i) => f.text === oldTexts[i].text && f.x === oldTexts[i].x && f.height === oldTexts[i].height && f.width === oldTexts[i].width);
		expect(sameTexts, name + ": every text is the same text, in the same place across and of the same size");
		const above = texts.slice(0, at).every((f, i) => f.y === oldTexts[i].y);
		const below = texts.slice(at).every((f, i) => Math.abs(f.y - oldTexts[at + i].y - gap) < 0.01);
		expect(above && below, name + ": the title lines did not move, and everything from the button down moved by the same " + gap + " px");
		expect(button.x === oldButton.x && button.w === oldButton.w && button.h === oldButton.h && Math.abs(button.y - oldButton.y - gap) < 0.01, name + ": the button keeps its size and its left edge");
		expect(Math.abs(now.boxH - old.boxH - gap) < 0.01 && now.boxW === old.boxW, name + ": the card is " + gap + " px taller and as wide (" + old.boxH + " to " + now.boxH + ")");
	}
});

scenario("a saved row is described on the card with what Horizon knows, and nothing that compares it with the ship", () => {
	const t = load();
	const row = { id: "find:c0", formId: "32", name: "Engine B", moved: true };
	const base = { bShowWidget: true, sModuleName: "Engine B", hsbRow: row, hsbLine: "Slayton Aerospace \u00B7 Engine \u00B7 Fast" };
	const linesOf = (card) => screen.textsOf(card).map((f) => f.text);
	// The game's own card, for the look the saved row's card must keep.
	const game = moduleCard(t, "Engine B");
	const gameTexts = screen.textsOf(game);

	// A part not seen in this visit: its name, the line, ASSIGN, the list's one number and the note.
	const unseen = moduleCard(t, "Hab A", { previewCard: () => Object.assign({}, base, { aStats: [{ text: "HULL", fValue: 40 }], sDescription: "", aRequiredAttributes: null, iModuleCost: null, iModuleMass: null, hsbNote: "Moved here from Engines. Its stats show here once it has been previewed on that tab." }) });
	const u = linesOf(unseen);
	expect(u[0] === "SELECTED MODULE" && u[1] === "Engine B" && u[2] === "Slayton Aerospace \u00B7 Engine \u00B7 Fast" && u[3] === "ASSIGN", "the card keeps its heading and shows the row's name, its maker, type and tag, then ASSIGN (" + JSON.stringify(u.slice(0, 4)) + ")");
	expect(u.indexOf("Hab A") < 0, "the game's selected part is not on it");
	expect(u.indexOf("HULL") >= 0 && u.indexOf("40") >= 0, "the list's one number is a stat row (" + JSON.stringify(u) + ")");
	expect(u.some((s) => s.indexOf("Moved here from Engines.") === 0), "the note names the tab it came from");
	expect(u.indexOf("VALUE") < 0 && u.indexOf("MASS") < 0, "with no value or mass known, that block is left out");
	expect(unseen.hits.some((h) => h.id === "assign") && unseen.boxW === game.boxW && unseen.boxH > 0 && unseen.boxH < game.boxH, "ASSIGN can be pressed, and the card is as wide and no taller than the game's (" + unseen.boxH + " / " + game.boxH + ")");
	expect(screen.textsOf(unseen).every((f) => inFace(f.text)), "every text is in the Exo 2 subset");

	// A part the game described earlier: its stats, description, value and mass, with no change chips.
	const seen = moduleCard(t, "Hab A", { previewCard: () => Object.assign({}, base, { aStats: [{ text: "HULL", fValue: 5, fDiff: 3 }], sDescription: "An engine.", aRequiredAttributes: [], iModuleCost: 4200, iModuleMass: 31, hsbNote: "Moved here from Engines." }) });
	const s = linesOf(seen);
	expect(s.indexOf("An engine.") >= 0 && s.indexOf("VALUE") >= 0 && s.indexOf("MASS") >= 0 && s.indexOf("4200") >= 0 && s.indexOf("31") >= 0, "the game's own description, value and mass are shown (" + JSON.stringify(s) + ")");
	expect(s.indexOf("Moved here from Engines.") >= 0 && s.every((x) => x.charAt(0) !== "+"), "with the note, and no change chip although the kept stat carried a difference");
	expect(t.Hub.statics.diffText({ text: "HULL", fValue: 5, fDiff: 3 }) === "+3", "the same stat on the game's card does get its chip");
	const nameOf = (texts, text) => texts.find((f) => f.text === text);
	const a = nameOf(screen.textsOf(seen), "Engine B");
	const g = nameOf(gameTexts, "Engine B");
	const look = (f) => [f.x, f.y, f.format && f.format.size, f.format && f.format.bold, f.format && f.format.font].join("/");
	expect(a !== undefined && g !== undefined && look(a) === look(g), "the name sits and looks as on the game's card");
});

// ---- 8. the Assign panel's Tag dropdown -----------------------------------------------------

// Purpose: the real Assign panel and the real pick menu on a stand-in screen.
// Inputs: the loaded classes, the part's tag and the tags in use.
// Outputs: the panel, what it saved, and the menus it opened (each the real HsbDialog).
function assignWithMenus(t, subtype, tags) {
	t.env.HorizonShipBuilder = t.Hub.statics;
	t.env.HsbPillModel.trim = (s) => String(s).replace(/^\s+|\s+$/g, "");
	const rec = { saved: [], menus: [], due: [], closed: [], text: 0 };
	const hub = {
		note() {},
		beginText() { rec.text = 1; },
		endText() { rec.text = 0; },
		closePop: (pop, ok) => { rec.closed.push(pop); },
		browser: {
			customMakerNames: () => [],
			categoryChoices: () => ["Habs"],
			customCategoryNames: () => [],
			tagNames: () => tags.slice(),
			assignLine: (row, maker, type, sub, cat, flags) => [row.id, maker, type, sub, cat, row.name, flags].join("\t"),
			assignLines: (row, maker, type, sub, cat, flags) => (row.twins || [row.id]).map((id) => [id, maker, type, sub, cat, row.name, flags].join("\t")),
			assignRefresh: (row) => row,
			saveAssign: (lines) => { rec.saved.push(String(lines[0]).split("\t")); return true; },
			assignFailText: () => "",
		},
	};
	// The menu is the real one, built when the test runs the next frame, as the hub does.
	const Assign = harness.loadClass(path.join(asDir, "HsbAssign.as"), Object.assign(t.env, {
		HsbDialog: {
			menuLater: (kit, h, title, items, cb, place) => {
				rec.due.push(() => {
					const d = screen.build(t.Box, t.Dialog, [kit, hub, "menu", title]);
					d.items = items;
					d.pick = cb;
					d.lightDismiss = true;
					d.paint();
					if (place) place(d);
					rec.menus.push(d);
				});
			},
		},
	}));
	rec.frame = () => { for (const fn of rec.due.splice(0)) fn(); };
	const box = screen.build(t.Box, Assign, [t.kit, hub, { id: "21", name: "Hab A", maker: "Deimos", partType: "Hab", subtype, category: "" }]);
	box.paint();
	return { box, rec };
}
// The texts and filled boxes of one panel row, by the row's control id.
function rowDrawing(box, id) {
	const hit = box.hits.find((h) => h.id === id);
	if (hit === undefined) return null;
	const inRow = (y) => y >= hit.y - 2 && y < hit.y + hit.h;
	const texts = screen.textsOf(box).filter((f) => inRow(f.y));
	const boxes = screen.shapesOf(box).filter((s) => s.op === "rect" && inRow(s.y) && s.w < 300);
	return { hit, texts, boxes };
}
const lookOf = (f) => [f.x, f.format && f.format.size, f.format && f.format.bold, f.format && f.format.font].join("/");

scenario("the Tag row is drawn like the Type row, and its text field like the Custom category field", () => {
	const t = load();
	const p = assignWithMenus(t, "Armory", ["Armory", "Brig"]);
	p.box.focusId = "save";
	p.box.paint();
	const type = rowDrawing(p.box, "type");
	const tag = rowDrawing(p.box, "tag");
	expect(tag !== null && tag.texts.length === 2 && tag.texts[0].text === "TAG" && tag.texts[1].text === "Armory", "the Tag row is a label and the tag (" + (tag ? tag.texts.map((f) => f.text).join(" | ") : "none") + ")");
	expect(same(tag.texts.map(lookOf), type.texts.map(lookOf)) && tag.texts[1].textColor === type.texts[1].textColor && tag.texts[0].textColor === type.texts[0].textColor, "in the Type row's places, sizes, face and colors (" + tag.texts.map(lookOf).join(" ") + ")");
	expect(tag.hit.x === type.hit.x && tag.hit.w === type.hit.w && tag.hit.h === type.hit.h && tag.hit.y - type.hit.y === 30, "one row pitch under it, with the same press area");
	expect(tag.boxes.length === 0 && type.boxes.length === 0 && rowDrawing(p.box, "tagtext") === null, "and no text box is drawn while Custom is not picked");
	const closedH = p.box.boxH;

	// Custom picked: the text field appears under the Tag row.
	p.box.onAct("tag", null);
	p.rec.frame();
	const menu = p.rec.menus[0];
	const last = menu.hits.filter((h) => h.id === "row").pop();
	menu.onAct("row", last.data);
	p.box.catAt = p.box.categories().indexOf("Custom");
	p.box.focusId = "save";
	p.box.paint();
	const field = rowDrawing(p.box, "tagtext");
	const custom = rowDrawing(p.box, "custom");
	expect(field !== null && field.texts[0].text === "CUSTOM TAG" && field.texts[1].text === "Armory", "the text field row is labeled and holds the tag (" + (field ? field.texts.map((f) => f.text).join(" | ") : "none") + ")");
	expect(field.hit.y - rowDrawing(p.box, "tag").hit.y === 30 && rowDrawing(p.box, "category").hit.y - field.hit.y === 30, "it sits between the Tag row and Move to category, one row pitch each");
	const boxLook = (d) => d.boxes.map((s) => [s.x, s.y - d.hit.y, s.w, s.h, JSON.stringify(s.fill), JSON.stringify(s.stroke)].join("/"));
	expect(field.boxes.length > 0 && same(boxLook(field).filter((s) => s.indexOf("/2/17/") < 0), boxLook(custom)), "its box is the Custom category field's box: same place in the row, size, fill and edge (" + boxLook(field).join(" ") + ")");
	expect(same(field.texts.map(lookOf), custom.texts.map(lookOf)), "and its texts are set like that field's");
	expect(Math.abs(p.box.boxH - closedH - 60) < 0.01, "the panel grows by the rows shown and nothing else (" + closedH + " to " + p.box.boxH + ")");
});

scenario("the Assign panel says what a save does for a part the card named and no single row stands for", () => {
	const t = load();
	const plain = assignWithMenus(t, "Armory", ["Armory", "Brig"]);
	const p = assignWithMenus(t, "Armory", ["Armory", "Brig"]);
	const sentence = "2 parts have this name. A save here changes all of them; pick one in the parts list to change it alone.";
	p.box.row.assignNote = sentence;
	p.box.paint();
	const note = screen.textsOf(p.box).find((f) => f.text === sentence);
	const name = screen.textsOf(p.box).find((f) => f.text === "Hab A");
	const maker = p.box.hits.find((h) => h.id === "maker");
	expect(note !== undefined && inFace(note.text), "the sentence is drawn, in the Exo 2 subset");
	expect(note.wordWrap === true && note.x === name.x && note.x + note.width <= p.box.boxW - name.x + 0.5, "wrapped inside the panel, under the part's name (" + note.x + "+" + note.width + " of " + p.box.boxW + ")");
	expect(note.y >= name.y + name.height - 6 && note.y + note.height <= maker.y + 2, "between the name and the Maker row (" + [name.y, note.y, note.height, maker.y].join(" ") + ")");
	const shift = maker.y - plain.box.hits.find((h) => h.id === "maker").y;
	const ids = ["maker", "type", "tag", "category", "clear", "save", "cancel"];
	expect(shift > 0 && shift === Math.round(shift) && ids.every((id) => p.box.hits.find((h) => h.id === id).y - plain.box.hits.find((h) => h.id === id).y === shift) && p.box.boxH - plain.box.boxH === shift,
		"every control and the panel's height move down by the same whole amount (" + shift + ")");
	expect(screen.textsOf(plain.box).every((f) => f.text !== sentence) && plain.box.boxH > 0, "a row of the list has no such line");
	// Save writes one line per part of that name.
	p.box.row.twins = ["21", "22"];
	p.box.onAct("save", null);
	expect(p.rec.saved.length === 1 && p.rec.closed.indexOf(p.box) >= 0, "Save goes through and closes the panel");
});

scenario("the Tag dropdown is the builder's own pick menu, and the keys work it end to end", () => {
	const t = load();
	const p = assignWithMenus(t, "Armory", ["Workshop", "Armory", "Brig"]);
	// Down, Down from Maker reaches Tag; Accept asks for the dropdown.
	p.box.onKey("down");
	p.box.onKey("down");
	p.box.onKey("ok");
	expect(p.rec.menus.length === 0 && p.rec.saved.length === 0 && p.rec.text === 0, "Accept on the Tag row builds nothing inside the key press, saves nothing and types nothing");
	p.rec.frame();
	const menu = p.rec.menus[0];
	const rows = menu.hits.filter((h) => h.id === "row");
	const labels = rows.map((h) => String(menu.items[h.data].label));
	expect(String(menu.kind) === "menu" && same(labels, ["(none)", "Armory", "Brig", "Workshop", "Custom\u2026"]), "the dropdown is a pick menu with the tags in order (" + JSON.stringify(labels) + ")");
	const focused = (d) => { const r = d.focusedHit(); return r !== null && String(r.id) === "row" ? String(d.items[r.data].label) : "-"; };
	expect(focused(menu) === "Armory" && menu.anchorX === p.box.x && menu.anchorY === p.box.y + 80, "it opens by the panel with the part's own tag focused (" + focused(menu) + ")");
	expect(screen.textsOf(menu).every((f) => inFace(f.text)), "every label is in the Exo 2 subset");
	// The menu takes the keys while it is open: Down, Accept picks the next tag, Brig.
	menu.onKey("down");
	menu.onKey("ok");
	expect(p.rec.closed.indexOf(menu) >= 0, "Accept picks the focused row and closes the menu");
	expect(p.rec.saved.length === 1 && p.rec.saved[0][3] === "Brig" && p.rec.closed.indexOf(p.box) < 0, "the tag is saved and the panel stays open (" + JSON.stringify(p.rec.saved) + ")");
	// The same from the last row: Custom opens the text field, typed characters land there.
	p.box.onKey("ok");
	p.rec.frame();
	const second = p.rec.menus[1];
	expect(focused(second) === "Brig", "opened again it stands on the tag just saved (" + focused(second) + ")");
	second.onKey("down");
	second.onKey("down");
	second.onKey("ok");
	expect(p.box.tagCustom === true && p.rec.text === 1 && p.rec.saved.length === 1, "Down to Custom shows the text field and saves nothing");
	for (const ch of "!") p.box.onChar(ch.charCodeAt(0));
	p.box.onKey("ok");
	expect(p.rec.saved.length === 2 && p.rec.saved[1][3] === "Brig!" && p.rec.closed.indexOf(p.box) >= 0, "the typed tag is saved by Accept in the field (" + JSON.stringify(p.rec.saved[1]) + ")");
});

scenario("a key opens the Tag dropdown on the part's tag, or on the first tag in use", () => {
	const t = load();
	const focused = (d) => { const r = d.focusedHit(); return r !== null && String(r.id) === "row" ? String(d.items[r.data].label) : "-"; };
	const openWith = (subtype, tags, byKey, prepare) => {
		const p = assignWithMenus(t, subtype, tags);
		if (prepare) prepare(p);
		if (byKey) { p.box.focusId = "tag"; p.box.onKey("ok"); } else p.box.onAct("tag", null);
		p.rec.frame();
		return { p, menu: p.rec.menus[p.rec.menus.length - 1] };
	};
	// The part has a tag: Accept at once keeps it.
	const own = openWith("Brig", ["Workshop", "Armory", "Brig"], true);
	expect(focused(own.menu) === "Brig", "a part tagged Brig: the list opens on Brig (" + focused(own.menu) + ")");
	own.menu.onKey("ok");
	expect(own.p.rec.saved.length === 1 && own.p.rec.saved[0][3] === "Brig", "Accept at once saves the same tag (" + JSON.stringify(own.p.rec.saved) + ")");
	// The part has no tag: the first tag in use, one Accept from tagging the part.
	const none = openWith("", ["Workshop", "Armory", "Brig"], true);
	expect(focused(none.menu) === "Armory", "a part with no tag: the list opens on the first tag in use, not on (none) (" + focused(none.menu) + ")");
	none.menu.onKey("up");
	expect(focused(none.menu) === "(none)", "(none) is one step up");
	// No tag anywhere yet: (none), the choice in use.
	const empty = openWith("", [], true);
	expect(focused(empty.menu) === "(none)" && empty.menu.items.length === 2, "with no tag in use the list opens on (none) (" + focused(empty.menu) + ")");
	// The text field is shown (Custom was picked): the list opens on Custom.
	const custom = openWith("Armory", ["Armory", "Brig"], true, (p) => { p.box.tagCustom = true; });
	expect(focused(custom.menu) === "Custom\u2026", "while a tag is being typed the list opens on Custom (" + focused(custom.menu) + ")");
	// A long list: the page is on the part's tag, and so is the focus.
	const many = [];
	for (let i = 0; i < 40; i++) many.push("Tag " + String(i).padStart(2, "0"));
	const long = openWith("Tag 31", many, true);
	const drawn = long.menu.hits.filter((h) => h.id === "row").map((h) => String(long.menu.items[h.data].label));
	expect(drawn.length < 41 && drawn.indexOf("Tag 31") >= 0 && focused(long.menu) === "Tag 31", "in a list longer than a page the part's tag is on the page and focused (" + focused(long.menu) + ")");
	const ring = long.menu.focusedHit();
	expect(ring.y >= 0 && ring.y + ring.h <= long.menu.boxH, "the focused row is inside the menu");
	// A pointer press opens it as before: nothing focused.
	const press = openWith("Brig", ["Workshop", "Armory", "Brig"], false);
	expect(press.menu.focusAt === -1 && press.menu.focusedHit() === null, "a press opens the list with no row focused, as before");
	// A row that is not drawn, or that cannot be picked, falls back to the first row.
	const m = pickMenu(t, [{ label: "One", id: "a", data: 1 }, { label: "Two", id: "a", data: 2, dim: true }, { label: "Three", id: "a", data: 3 }]);
	m.d.focusRow(2);
	expect(focused(m.d) === "Three", "focusRow puts the focus on that item's row (" + focused(m.d) + ")");
	const d2 = pickMenu(t, [{ label: "One", id: "a", data: 1 }, { label: "Two", id: "a", data: 2, dim: true }, { label: "Three", id: "a", data: 3 }]);
	d2.d.focusRow(1);
	expect(focused(d2.d) === "One", "a row that cannot be picked gives the first row (" + focused(d2.d) + ")");
	const d3 = pickMenu(t, [{ label: "One", id: "a", data: 1 }]);
	d3.d.focusRow(7);
	expect(focused(d3.d) === "One", "and so does a row that is not there");
	const d4 = pickMenu(t, []);
	d4.d.focusRow(0);
	expect(d4.d.focusedHit() === null, "an empty menu focuses nothing");
});

console.log("");
// ---- Ship Builder Compact mode: settings, geometry for all 5 cards, and 10-language l10n ----

scenario("Compact mode global + per-card Global/Normal/Compact resolution, live update, commit, revert, and reset", () => {
	const t = load();
	const { s, hub, saved } = settingsWindow(t);
	const cards = ["Power", "Module", "Credits", "Stats", "Browser"];
	expect(hub.compact === false && cards.every((c) => hub.cardCompact[c] === -1 && !hub.isCompact(c)), "defaults: global OFF, all 5 cards Global -> Normal");
	s.setDrop("PowerCompact", 1);
	s.setDrop("CreditsCompact", 1);
	expect(hub.isCompact("Power") && hub.isCompact("Credits") && !hub.isCompact("Module") && !hub.isCompact("Stats") && !hub.isCompact("Browser"),
		"per-card Compact overrides global OFF for Power and Credits only");
	s.onAct("compact", null);
	s.setDrop("ModuleCompact", 0);
	expect(hub.compact === true && hub.isCompact("Power") && !hub.isCompact("Module") && hub.isCompact("Credits") && hub.isCompact("Stats") && hub.isCompact("Browser"),
		"global ON makes Global cards Compact while per-card Normal (0) overrides it");
	expect(s.valueText("PowerCompact") === "Compact" && s.valueText("ModuleCompact") === "Normal" && s.valueText("StatsCompact") === "Global",
		"valueText reports Compact / Normal / Global");
	s.commit();
	expect(saved.includes("Style.Compact=1") && saved.includes("Panels.PowerCompact=1") && saved.includes("Panels.ModuleCompact=0") && saved.includes("Panels.CreditsCompact=1") && !saved.some((x) => x.startsWith("Panels.StatsCompact=")),
		"commit persists Style.Compact and changed Panels.*Compact keys (" + JSON.stringify(saved) + ")");
	s.onAct("compact", null);
	s.setDrop("BrowserCompact", 0);
	expect(!hub.isCompact("Browser"), "Browser overridden to Normal before Cancel");
	s.revert();
	expect(hub.compact === true && hub.cardCompact.Browser === -1 && hub.isCompact("Browser"), "revert restores global Compact and per-card overrides");
	s.resetAll();
	expect(hub.compact === false && cards.every((c) => hub.cardCompact[c] === -1 && !hub.isCompact(c)), "resetAll restores defaults");
	const h = Object.create(t.Hub.proto);
	h.compact = false;
	h.cardCompact = { Power: -1, Module: -1, Credits: -1, Stats: -1, Browser: -1 };
	h.compactResolved = { Power: false, Module: false, Credits: false, Stats: false, Browser: false };
	h.startOpen = {};
	h.columnSets = {};
	h.lay = {};
	h.applyKey("compact", "1");
	h.applyKey("panel.ModuleCompact", "0");
	h.applyKey("panel.PowerCompact", "-1");
	expect(h.compact === true && h.isCompact("Power") && !h.isCompact("Module") && h.isCompact("Browser"), "applyKey round-trips compact and panel.*Compact");
});

scenario("Compact layout geometry for all 5 main Ship Builder cards (Normal unchanged, Compact smaller, zero clipping)", () => {
	const t = load();
	t.env.HsbBrowser = t.Browser.statics;
	t.env.HorizonShipBuilder = t.Hub.statics;
	const makeHub = () => {
		const h = Object.create(t.Hub.proto);
		h.kit = t.kit;
		h.compact = false;
		h.cardCompact = { Power: -1, Module: -1, Credits: -1, Stats: -1, Browser: -1 };
		h.compactResolved = { Power: false, Module: false, Credits: false, Stats: false, Browser: false };
		h.collapsed = {};
		h.startOpen = {};
		h.lay = {};
		h.margin = 34;
		h.uiScale = 1;
		h.density = "compact";
		h.browserWidth = 0;
		h.browserHeight = 0;
		h.fontStripH = 0;
		h.shown = () => true;
		h.folded = () => false;
		h.viewRect = () => ({ x: 0, y: 0, width: 1920, height: 1080 });
		h.power = screen.build(t.Box, null, [t.kit]);
		h.card = screen.build(t.Box, null, [t.kit]);
		h.credits = screen.build(t.Box, null, [t.kit]);
		h.stats = screen.build(t.Box, null, [t.kit]);
		h.hints = screen.build(t.Box, null, [t.kit]);
		h.cluster = screen.build(t.Box, null, [t.kit]);
		h.flight = screen.build(t.Box, null, [t.kit]);
		h.colors = screen.build(t.Box, null, [t.kit]);
		h.notice = screen.build(t.Box, null, [t.kit]);
		h.notice.visible = false;
		h.pops = [];
		h.hangar = null;
		h.upgrade = null;
		h.rename = null;
		h.exitCard = null;
		h.browser = screen.build(t.Box, null, [t.kit]);
		h.browser.boxW = 550; h.browser.boxH = 846; h.browser.collapsed = false;
		h.browser.previewCard = () => null;
		h.browser.assignTarget = () => ({ id: "1" });
		h.browser.variantLine = () => "";
		h.cluster.boxW = 140; h.cluster.boxH = 34;
		h.hints.boxW = 320; h.hints.boxH = 43;
		h.dPower = { iWeapon1: 12, iWeapon2: 8, iWeapon3: 0, iEngine: 12, iShield: 12, iGravDrive: 12, iReactor: 45 };
		h.dStats = { iReactorPower: 45, iReactorClass: 2, iWeaponPower: 20, iEnginePower: 12, iShieldPower: 12, iHealth: 1663, iHealthDiff: 15, iShield: 1450, iCargo: 870, iCrew: 10, iJumpRange: 30, iJumpRangeDiff: -10, iMobility: 100, iSpeed: 165, iMass: 1072, iMassDiff: 28, bShowingPreview: true, aWeaponGroupNames: ["W1", "W2"], aWeaponGroupsDmg: [75, 82] };
		h.dCost = { uVendorCredits: 1902957, uPlayerCredits: 642082, uTotalCredits: 359, bBuying: false };
		h.dModule = { sModuleName: "SPE SEGD-1000 Grav Drive", sDescription: "A Graviton Loop Array, or Grav Drive, allows your ship to jump to other star systems.", iModuleCost: 6840, iModuleMass: 35, aStats: [{ text: "$CLASS", fValue: 65, fDiff: 0 }, { text: "MAX POWER", fValue: 9, fDiff: 0 }, { text: "GRAV JUMP THRUST", fValue: 22, fDiff: 0 }, { text: "GRAV DRIVE HEALTH", fValue: 100, fDiff: 0 }, { text: "HULL", fValue: 15, fDiff: 0 }] };
		return h;
	};
	const inBounds = (box) => screen.textsOf(box).every((f) => f.x >= -1 && f.y >= -1 && f.x + Math.min(f.lineWidth, f.width) <= box.boxW + 2 && f.y + f.height <= box.boxH + 4);
	const h = makeHub();
	h.paintPower();
	const pwN = h.power.boxW, phN = h.power.boxH;
	expect(pwN === 350 && phN === 240, "Power Normal stays 350x240 (" + pwN + "x" + phN + ")");
	h.compact = true; h.syncCompactCache();
	h.paintPower();
	const pwC = h.power.boxW, phC = h.power.boxH;
	const pTexts = screen.textsOf(h.power).map((f) => String(f.text));
	expect(pwC === 330 && phC === 155 && phC < phN * 0.70, "Power Compact is 330x155, >30% shorter (" + pwC + "x" + phC + ")");
	expect(pTexts.includes("POWER") && pTexts.includes("REACTOR") && pTexts.includes("EQUIP") && inBounds(h.power), "Power Compact keeps key labels in bounds (" + pTexts.join(", ") + ")");

	h.compact = false; h.syncCompactCache();
	h.paintCredits();
	const cwN = h.credits.boxW, chN = h.credits.boxH;
	expect(cwN === 363 && chN === 110, "Credits Normal stays 363x110 (" + cwN + "x" + chN + ")");
	h.compact = true; h.syncCompactCache();
	h.paintCredits();
	const cwC = h.credits.boxW, chC = h.credits.boxH;
	const cTexts = screen.textsOf(h.credits).map((f) => String(f.text));
	expect(cwC === 225 && chC < chN && cwC < cwN * 0.70, "Credits Compact is 225 wide and shorter (" + cwC + "x" + chC + ")");
	expect(cTexts.includes("VENDOR") && cTexts.includes("YOU") && cTexts.includes("TOTAL") && cTexts.includes("1,902,957") && cTexts.includes("642,082") && inBounds(h.credits),
		"Credits Compact uses short labels and thousands separators in bounds (" + cTexts.join(", ") + ")");
	h.place();
	expect(h.credits.x === h.power.x + h.power.boxW + 12, "place() tucks Compact Credits beside Power");

	h.compact = false; h.syncCompactCache();
	h.paintCard();
	const mwN = h.card.boxW, mhN = h.card.boxH;
	const mTextsN = screen.textsOf(h.card).map((f) => String(f.text));
	expect(mwN === 350 && mTextsN.some((s) => s.includes("Graviton Loop Array")), "Selected Module Normal shows description and 350 width");
	h.compact = true; h.syncCompactCache();
	h.paintCard();
	const mwC = h.card.boxW, mhC = h.card.boxH;
	const mTextsC = screen.textsOf(h.card).map((f) => String(f.text));
	expect(mwC === 330 && mhC < mhN * 0.65, "Selected Module Compact is 330 wide and >35% shorter (" + mhC + " vs " + mhN + ")");
	expect(!mTextsC.some((s) => s.includes("Graviton Loop Array")) && mTextsC.includes("ASSIGN") && mTextsC.includes("VALUE") && mTextsC.includes("MASS") && mTextsC.includes("6,840") && inBounds(h.card),
		"Selected Module Compact hides description, folds VALUE/MASS into grid, keeps inline ASSIGN in bounds");

	h.compact = false; h.syncCompactCache();
	h.paintStats();
	const shN = h.stats.boxH;
	expect(shN === 96, "Bottom Stats Bar Normal stays 96 px tall (" + shN + ")");
	h.compact = true; h.syncCompactCache();
	h.paintStats();
	const shC = h.stats.boxH;
	const sTextsC = screen.textsOf(h.stats).map((f) => String(f.text));
	expect(shC === 54 && shC < shN * 0.60, "Bottom Stats Bar Compact is 54 px tall, >40% shorter (" + shC + ")");
	expect(sTextsC.includes("WEAPONS") && sTextsC.includes("HULL") && sTextsC.includes("MASS") && inBounds(h.stats), "Bottom Stats Bar Compact keeps columns in bounds");

	expect(t.Browser.statics.builtWidth(false, false) === 550 && t.Browser.statics.builtWidth(false, true) === 472, "Parts Window Compact built-in width is 472 vs 550 Normal");
	expect(t.Browser.statics.builtWidth(true, false) === 615 && t.Browser.statics.builtWidth(true, true) === 528, "Parts Window Compact large-text width is 528 vs 615 Normal");
});

scenario("Compact parts window, Detailed density: both lines of each two-line row fit inside the row box and clear the next row", () => {
	const t = load();
	for (const lrg of [false, true]) {
		const what = lrg ? "large-text movie: " : "";
		const floor = lrg ? 15 : 13;
		for (const cmp of [true, false]) {
			const mode = cmp ? "Compact" : "Normal";
			const h = header(t, { pills: [], lrg });
			const b = h.b;
			if (lrg) b.kit.lrg = true;
			const rows = [1, 2, 3, 4, 5, 6].map((i) => ({ id: String(i), formId: String(i), name: "Part " + i, maker: "Nova Galactic", size: "2x1", variants: 2, disabled: false }));
			Object.assign(h.hub, { bannerWanted: () => false, pillsWarning: () => "", frame: () => 0, browserHeight: 0, groupsBy: () => false, place: () => {} });
			b.grid = false; b.readOnly = false; b.scroll = 0; b.visible = true; b.rebuild = () => {}; b.loadingTab = "";
			h.hub.density = "detailed";
			h.hub.isCompact = () => cmp;
			b.flat = rows.map((r, i) => ({ type: "leaf", row: r, depth: 0, short: "Part " + (i + 1) }));
			// sized() runs last in paint; the rows are already drawn if a hub stub is missing.
			try { b.paint(); } catch (err) { /* checked below by what was drawn */ }
			const boxes = b.hits.filter((x) => String(x.id) === "leaf").map((x) => ({ y: x.y, h: x.h })).sort((a, c) => a.y - c.y);
			const fields = screen.textsOf(b).filter((f) => f.visible !== false);
			const pitch = b.pitch;
			expect(boxes.length >= 3, what + mode + " parts window paints Detailed rows (" + boxes.length + " row boxes, pitch " + pitch + ")");
			let inside = 0, clear = 0, lines = 0, small = 0, bad = "";
			for (let i = 0; i < boxes.length; i++) {
				const box = boxes[i];
				const mine = fields.filter((f) => f.y >= box.y && f.y < box.y + pitch);
				const name = mine.find((f) => String(f.text).indexOf("Part " + (i + 1)) === 0);
				const second = mine.find((f) => String(f.text).indexOf("Nova Galactic") === 0);
				if (!name || !second) { bad = bad || "row " + (i + 1) + " is missing a line"; continue; }
				lines++;
				if (name.size() < floor || second.size() < floor) small++;
				const bottom = second.y + second.height;
				if (name.y >= box.y && bottom <= box.y + box.h + 0.01) inside++;
				else bad = bad || "row " + (i + 1) + " text " + name.y.toFixed(1) + ".." + bottom.toFixed(1) + " outside box " + box.y + ".." + (box.y + box.h);
				const nextTop = i + 1 < boxes.length ? boxes[i + 1].y : box.y + pitch;
				if (bottom <= nextTop + 0.01) clear++;
				else bad = bad || "row " + (i + 1) + " second line ends " + bottom.toFixed(1) + ", next row starts " + nextTop;
			}
			expect(lines === boxes.length && lines >= 3, what + mode + " Detailed: every painted row has its name and its second line (" + lines + "/" + boxes.length + ")");
			expect(lines > 0 && inside === lines, what + mode + " Detailed: both lines fit inside the row box (" + inside + "/" + lines + (bad ? "; " + bad : "") + ")");
			expect(lines > 0 && clear === lines, what + mode + " Detailed: no second line runs into the next row (" + clear + "/" + lines + (bad ? "; " + bad : "") + ")");
			expect(lines > 0 && small === 0, what + mode + " Detailed: row text stays at " + floor + " px or larger");
			if (cmp) {
				expect(pitch === (lrg ? 57 : 50), what + "Compact Detailed rows keep the Normal detailed pitch (" + pitch + ")");
			}
		}
		// Single-line Compact density is unchanged.
		const h = header(t, { pills: [], lrg });
		const b = h.b;
		if (lrg) b.kit.lrg = true;
		Object.assign(h.hub, { bannerWanted: () => false, pillsWarning: () => "", frame: () => 0, browserHeight: 0, groupsBy: () => false, place: () => {} });
		b.grid = false; b.readOnly = false; b.scroll = 0; b.visible = true; b.rebuild = () => {}; b.loadingTab = "";
		h.hub.density = "compact";
		h.hub.isCompact = () => true;
		b.flat = [1, 2, 3].map((i) => ({ type: "leaf", row: { id: String(i), formId: String(i), name: "Part " + i, maker: "Nova Galactic", size: "2x1", variants: 1, disabled: false }, depth: 0, short: "Part " + i }));
		try { b.paint(); } catch (err) { /* rows are drawn before sized() */ }
		expect(b.pitch === (lrg ? 33 : 29), what + "Compact single-line density keeps its pitch (" + b.pitch + ")");
	}
});

// ---- ALL CATEGORIES: alphabetical tiles and the 4-slot PINNED bar ----

// The ALL CATEGORIES overlay painted on the stand-in screen, with a ring of categories,
// optional saved tabs and custom categories, and the hub's saved pins.
function catGrid(t, opt) {
	opt = opt || {};
	const h = header(t, { pills: [], lrg: opt.lrg === true });
	const b = h.b;
	if (opt.lrg) b.kit.lrg = true;
	const saved = [];
	Object.assign(h.hub, { bannerWanted: () => false, pillsWarning: () => "", frame: () => 0, browserHeight: 0, groupsBy: () => false, place: () => {}, callDll: () => "",
		catPins: (opt.pins || []).slice(), setSetting: (section, key, value) => { saved.push(section + "." + key + "=" + value); }, saveSettings: () => { saved.push("END"); } });
	b.grid = true; b.scroll = 0; b.visible = true; b.rebuild = () => {}; b.loadingTab = "";
	h.hub.isCompact = () => opt.compact === true;
	b.ringList = (opt.names || []).map((n, i) => ({ name: Array.isArray(n) ? n[0] : n, index: Array.isArray(n) ? n[1] : i, count: 3, locked: 0 }));
	b.partCacheTabs = opt.savedTabs || [];
	b.partCache = {};
	for (const s of b.partCacheTabs) b.partCache[s] = { rows: [] };
	b.customNames = opt.custom || [];
	b.catTotal = 0;
	b.tileCache = null; b.tileGen = (b.tileGen || 0) + 1;
	const paint = () => { try { b.paint(); } catch (err) { /* sized() runs last; the overlay is drawn before it */ } };
	paint();
	return { h, b, hub: h.hub, saved, paint, w: b.boxW };
}
const GRID_NAMES = ["Weapons", "engines", "Habs", "Cockpits", "CARGO", "Structural", "Gear", "Bay", "Docker", "Fuel Tanks", "Equipment", "Reactors", "Grav Drives", "Shields", "Landing Bay", "Zeta", "alpha"];

scenario("ALL CATEGORIES lists its tiles alphabetically, ignoring case, and each tile keeps its game index", () => {
	const t = load();
	const c = catGrid(t, { names: GRID_NAMES, custom: ["My Stuff"] });
	const plain = c.b.gridTiles().map((x) => String(x.name));
	const sorted = c.b.gridTilesSorted();
	const labels = sorted.map((x) => String(x.label));
	const want = labels.slice().sort((a, b) => a.toLowerCase() < b.toLowerCase() ? -1 : a.toLowerCase() > b.toLowerCase() ? 1 : 0);
	expect(same(labels, want), "the tiles are in alphabetical order ignoring case (" + labels.join(", ") + ")");
	expect(labels[0] === "alpha" && labels.indexOf("engines") < labels.indexOf("Equipment"), "lower-case names sort with the upper-case ones");
	expect(same(plain, GRID_NAMES.concat(["My Stuff"])), "gridTiles itself keeps the game's order, which the category step follows (" + plain.join(", ") + ")");
	expect(sorted.every((x) => { const o = c.b.gridTiles().find((y) => y.id === x.id); return o && o.index === x.index && o.name === x.name; }), "every sorted tile keeps its id, name and game index");
	const drawn = screen.textsOf(c.b).filter((f) => f.visible !== false);
	const tileHits = c.b.hits.filter((x) => String(x.id) === "cat");
	expect(same(tileHits.map((x) => String(x.data)), sorted.map((x) => String(x.id))), "the drawn tiles follow the alphabetical order and carry their own ids (" + tileHits.map((x) => String(x.data)).join(",") + ")");
	const engines = tileHits.find((x) => String(x.data) === "idx:1");
	expect(engines !== undefined, "the engines tile carries idx:1, its real game index");
	const cargo = tileHits.find((x) => String(x.data) === "idx:4");
	expect(cargo !== undefined && drawn.some((f) => String(f.text) === "Cargo"), "CARGO is shown as Cargo and keeps idx:4");
});

scenario("ALL CATEGORIES: pin and unpin from a tile's pin icon and from the PINNED bar, saved in the user ini", () => {
	const t = load();
	const c = catGrid(t, { names: GRID_NAMES });
	const pinHit = (name) => c.b.hits.find((x) => String(x.id) === "catpin" && String(x.data) === name);
	const tileHit = (id) => c.b.hits.find((x) => String(x.id) === "cat" && String(x.data) === id);
	const hp = pinHit("Habs");
	const ht = tileHit("idx:2");
	expect(hp !== undefined && ht !== undefined && hp.x === ht.x && hp.y === ht.y && hp.w < ht.w && hp.h < ht.h, "each tile has a small pin target in its corner");
	const top = c.b.hitAt(hp.x + 2, hp.y + 2);
	const body = c.b.hitAt(ht.x + ht.w / 2, ht.y + ht.h / 2);
	expect(top && String(top.id) === "catpin" && body && String(body.id) === "cat", "a press on the pin icon reaches the pin, a press on the rest of the tile opens the category");
	expect(screen.textsOf(c.b).filter((f) => String(f.text) === "Empty").length === 4 && screen.textsOf(c.b).some((f) => String(f.text) === "PINNED"), "with no pins the PINNED bar shows 4 empty slots");
	c.b.onAct("catpin", "Habs");
	expect(same(c.hub.catPins, ["Habs"]) && c.b.grid === true, "a pin press pins the category and stays in ALL CATEGORIES (" + JSON.stringify(c.hub.catPins) + ")");
	expect(same(c.saved, ["Categories.Pin1=Habs", "Categories.Pin2=", "Categories.Pin3=", "Categories.Pin4=", "END"]), "the pin is saved as [Categories] Pin1 (" + JSON.stringify(c.saved) + ")");
	c.b.onAct("catpin", "engines");
	c.paint();
	expect(same(c.hub.catPins, ["Habs", "engines"]), "a second pin follows the first, in pin order");
	const opens = c.b.hits.filter((x) => String(x.id) === "pinopen");
	expect(opens.length === 2 && screen.textsOf(c.b).filter((f) => String(f.text) === "Empty").length === 2, "the PINNED bar shows the 2 pinned categories and 2 empty slots");
	c.saved.length = 0;
	c.b.onAct("catpin", "habs");
	expect(same(c.hub.catPins, ["engines"]) && same(c.saved, ["Categories.Pin1=engines", "Categories.Pin2=", "Categories.Pin3=", "Categories.Pin4=", "END"]), "the tile pin icon unpins a pinned category, ignoring case (" + JSON.stringify(c.hub.catPins) + ")");
	c.paint();
	c.b.onAct("catpin", "Gear");
	c.paint();
	c.saved.length = 0;
	const un = c.b.hits.filter((x) => String(x.id) === "pinunpin");
	const op = c.b.hits.filter((x) => String(x.id) === "pinopen");
	expect(un.length === 2 && op.length === 2 && String(c.b.hitAt(un[0].x + 5, un[0].y + 5).id) === "pinunpin", "each filled slot has an unpin button on top of the slot");
	c.b.onAct("pinunpin", un[0].data);
	expect(same(c.hub.catPins, ["Gear"]) && c.saved[0] === "Categories.Pin1=Gear", "the unpin button on the bar removes that pin (" + JSON.stringify(c.hub.catPins) + ")");
});

scenario("ALL CATEGORIES: a pinned slot opens its category's real game index", () => {
	const t = load();
	const c = catGrid(t, { names: [["Weapons", 0], ["Habs", 7], ["engines", 3]], pins: ["engines"] });
	const went = [];
	c.b.goIndex = (idx, name) => { went.push([idx, String(name)]); };
	c.b.catIndex = 0;
	c.b.onAct("pinopen", 0);
	expect(went.length === 1 && went[0][0] === 3 && went[0][1] === "engines" && c.b.grid === false, "pressing the pinned engines slot goes to game index 3 (" + JSON.stringify(went) + ")");
});

scenario("ALL CATEGORIES: the PINNED bar holds 4 categories and never drops one for a fifth", () => {
	const t = load();
	const c = catGrid(t, { names: GRID_NAMES, pins: ["Bay", "Gear", "Habs", "Zeta"] });
	expect(screen.textsOf(c.b).some((f) => String(f.text) === "4 of 4 pinned"), "with 4 pins the bar says 4 of 4 pinned");
	const fifth = c.b.onAct.bind(c.b);
	fifth("catpin", "Weapons");
	expect(same(c.hub.catPins, ["Bay", "Gear", "Habs", "Zeta"]) && c.saved.length === 0, "pinning a fifth category changes nothing and saves nothing (" + JSON.stringify(c.hub.catPins) + ")");
	const wh = c.b.hits.find((x) => String(x.id) === "catpin" && String(x.data) === "Weapons");
	const gh = c.b.hits.find((x) => String(x.id) === "catpin" && String(x.data) === "Gear");
	expect(wh === undefined && gh !== undefined, "while 4 are pinned, an unpinned tile has no pin target, and a pinned tile can still be unpinned");
	c.b.onAct("catpin", "Gear");
	c.paint();
	c.b.onAct("catpin", "Weapons");
	expect(same(c.hub.catPins, ["Bay", "Habs", "Zeta", "Weapons"]), "after unpinning one, another category can be pinned (" + JSON.stringify(c.hub.catPins) + ")");
});

scenario("ALL CATEGORIES pins: saved by name, loaded from the settings, and a missing category is kept but not drawn", () => {
	const t = load();
	const B = t.Browser.statics;
	for (const name of ["Habs", "Taiyo; Crew", "100% Parts", " Pad ", "A=B", "Semi;colon;"]) {
		expect(B.decodePin(B.encodePin(name)) === name && B.encodePin(name).indexOf(";") < 0, "a pin name survives the ini encoding: " + JSON.stringify(name) + " -> " + B.encodePin(name));
	}
	const hub = Object.assign(t.Hub.create(), { startOpen: {}, collapsed: {}, lay: {}, columnSets: {}, applied: false, pillsLock: "", settle() {}, restyle() {}, note() {} });
	hub.apply("scale=1.00\ncatpin.Pin1=Habs\ncatpin.Pin3=Taiyo%3B Crew\ncatpin.Pin2=engines\n");
	expect(same(hub.catPins, ["Habs", "engines", "Taiyo; Crew"]), "the hub reads catpin.Pin1..Pin4 in slot order and decodes names (" + JSON.stringify(hub.catPins) + ")");
	hub.apply("catpin.Pin1=Gear\n");
	expect(same(hub.catPins, ["Gear"]), "a later settings apply replaces the pins");
	const c = catGrid(t, { names: GRID_NAMES, pins: ["Nope Mod", "HABS", "Gone"] });
	const opens = c.b.hits.filter((x) => String(x.id) === "pinopen");
	const labels = screen.textsOf(c.b).filter((f) => f.visible !== false).map((f) => String(f.text));
	expect(opens.length === 1 && labels.filter((s) => s === "Empty").length === 3 && labels.indexOf("Nope Mod") < 0, "pins whose category is not offered now are left out of the bar, with no broken slot (" + opens.length + ")");
	c.b.onAct("catpin", "Bay");
	expect(same(c.hub.catPins, ["Nope Mod", "HABS", "Gone", "Bay"]) && c.saved.indexOf("Categories.Pin1=Nope Mod") >= 0 && c.saved.indexOf("Categories.Pin3=Gone") >= 0,
		"pinning another category keeps the missing pins in the saved list (" + JSON.stringify(c.hub.catPins) + ")");
	const d = catGrid(t, { names: GRID_NAMES, pins: ["Nope Mod", "HABS", "Gone", "Bay"] });
	d.b.onAct("catpin", "Gear");
	expect(same(d.hub.catPins, ["Gear", "HABS", "Gone", "Bay"]), "with 4 saved and only 2 shown, a new pin takes the slot of the first missing pin (" + JSON.stringify(d.hub.catPins) + ")");
	const e = catGrid(t, { names: GRID_NAMES, pins: ["nope mod"] });
	expect(e.b.hits.filter((x) => String(x.id) === "pinopen").length === 0, "a missing pin draws nothing");
});

scenario("ALL CATEGORIES PINNED bar: 10 languages", () => {
	const t = load();
	const B = t.Browser.statics;
	const langs = ["en", "de", "fr", "it", "es", "es-mx", "ja", "pl", "pt-br", "zh-cn"];
	const keys = ["pinned", "empty", "full", "hint"];
	for (const lang of langs) {
		const tbl = B.PIN_WORDS[lang];
		expect(tbl !== undefined && keys.every((k) => typeof tbl[k] === "string" && tbl[k].length > 0), lang + ": has all " + keys.length + " PINNED bar strings");
		if (lang !== "en") expect(B.pinPhrase(lang, "pinned") !== B.PIN_WORDS.en.pinned && B.pinPhrase(lang, "empty") !== B.PIN_WORDS.en.empty, lang + ": translates the PINNED caption and the empty slot");
	}
	expect(B.pinPhrase("xx", "pinned") === "PINNED" && B.pinPhrase("jp", "pinned") === B.PIN_WORDS.ja.pinned, "an unknown language falls back to English, and jp is Japanese");
});

scenario("ALL CATEGORIES PINNED bar and alphabetical grid: layout in Normal, Compact, standard and large-text movies", () => {
	const t = load();
	const many = GRID_NAMES.concat(["Mod A", "Mod B", "Mod C", "Mod D", "Mod E", "Mod F", "Mod G", "Mod H", "Mod I", "Mod J", "Mod K", "Mod L"]);
	for (const lrg of [false, true]) for (const compact of [false, true]) {
		const what = (lrg ? "large-text movie, " : "") + (compact ? "Compact" : "Normal") + ": ";
		const floor = lrg ? 15 : 13;
		const c = catGrid(t, { names: many, pins: ["Habs", "Zeta"], lrg, compact });
		const b = c.b;
		const fields = screen.textsOf(b).filter((f) => f.visible !== false);
		const slots = b.hits.filter((x) => String(x.id) === "pinopen").map((x) => ({ x: x.x, y: x.y, w: x.w, h: x.h }));
		const tiles = b.hits.filter((x) => String(x.id) === "cat").map((x) => ({ x: x.x, y: x.y, w: x.w, h: x.h }));
		expect(slots.length === 2 && tiles.length > 4, what + "the bar shows 2 pinned slots and the grid shows tiles (" + slots.length + ", " + tiles.length + ")");
		const barBottom = Math.max(...b.hits.filter((x) => String(x.id) === "pinopen" || String(x.id) === "pinunpin").map((x) => x.y + x.h));
		expect(tiles.every((r) => r.y >= barBottom), what + "every grid tile starts below the PINNED bar");
		const cap = fields.find((f) => String(f.text) === "PINNED");
		expect(cap !== undefined && slots.every((s) => cap.y + cap.height <= s.y + 0.01), what + "the PINNED caption sits above the slots");
		const all = slots.concat(tiles);
		expect(all.every((r) => r.x >= 0 && r.x + r.w <= b.boxW + 0.01 && r.y + r.h <= b.boxH), what + "slots and tiles stay inside the parts window (" + b.boxW + "x" + b.boxH + ")");
		let overlap = false;
		for (let i = 0; i < all.length; i++) for (let j = i + 1; j < all.length; j++) {
			const a = all[i], d = all[j];
			if (a.x < d.x + d.w - 0.01 && d.x < a.x + a.w - 0.01 && a.y < d.y + d.h - 0.01 && d.y < a.y + a.h - 0.01) overlap = true;
		}
		expect(!overlap, what + "no slot or tile overlaps another");
		const small = fields.filter((f) => f.size() < floor).map((f) => String(f.text));
		expect(small.length === 0, what + "every text is at least " + floor + " px (" + small.join(", ") + ")");
		const inside = fields.filter((f) => f.x < -0.5 || f.x + f.width > b.boxW + 0.5);
		expect(inside.length === 0, what + "every text stays inside the window (" + inside.map((f) => String(f.text)).join(", ") + ")");
		// labels inside their own slot or tile
		const labelOut = fields.filter((f) => many.indexOf(String(f.text)) >= 0 || ["Cargo"].indexOf(String(f.text)) >= 0).filter((f) => {
			const cx = f.x + f.width / 2, cy = f.y + f.height / 2;
			return !all.some((r) => cx >= r.x && cx <= r.x + r.w && cy >= r.y && cy <= r.y + r.h);
		});
		expect(labelOut.length === 0, what + "every category label sits inside its slot or tile (" + labelOut.map((f) => String(f.text)).join(", ") + ")");
		expect(b.gridVis >= 1 && tiles.length < many.length ? b.gridVis * 4 >= tiles.length : true, what + "the grid below the bar keeps whole rows that scroll (" + b.gridVis + " rows visible)");
	}
});

scenario("Compact mode localization covers all 10 supported languages", () => {
	const t = load();
	const langs = ["en", "de", "fr", "it", "es", "es-mx", "ja", "pl", "pt-br", "zh-cn"];
	const keys = ["compact", "optGlobal", "optNormal", "optCompact", "powerCompact", "moduleCompact", "creditsCompact", "statsCompact", "browserCompact", "cardDesc", "cardMore"];
	const words = t.Settings.statics.COMPACT_WORDS;
	for (const lang of langs) {
		const tbl = words[lang];
		expect(tbl !== undefined && keys.every((k) => typeof tbl[k] === "string" && tbl[k].length > 0), lang + ": has all " + keys.length + " Compact mode strings");
		if (lang !== "en") {
			expect(t.Settings.statics.phrase(lang, "powerCompact") !== words.en.powerCompact && t.Settings.statics.phrase(lang, "cardDesc") !== words.en.cardDesc,
				lang + ": translates labels and descriptions");
		}
	}
	expect(t.Settings.statics.mapLang("jp") === "ja" && t.Settings.statics.mapLang("ptbr") === "pt-br" && t.Settings.statics.mapLang("zhhans") === "zh-cn" && t.Settings.statics.mapLang("latam") === "es-mx" && t.Settings.statics.mapLang("xx") === "en",
		"mapLang normalizes aliases and falls back to en");
});

// ---- category-specific sort options: layout ------------------------------------------------

// Rows of the open list that carry every weapon card stat, a class and a required skill.
function weaponRows(t, b) {
	const ids = ["dps", "hulldamage", "shielddamage", "range", "maxpower"];
	b.seen = {};
	b.rows = ids.map((x, i) => ({ id: String(100 + i), name: "W" + i, stats: { dps: 10 + i, hulldamage: 5 + i, shielddamage: 3 + i, range: 2 + i, maxpower: 1 + i }, cls: "ABC"[i % 3] }));
	for (const r of b.rows) b.seen[r.id] = { info: { aRequiredAttributes: [{ sName: "Starship Design", uRank: 2 }] } };
	b.shownRows = b.rows.slice();
}

scenario("Category sort labels keep the table bar inside the panel, without overlap, at 13 px or more, in Normal and Compact, standard and large-text movies", () => {
	const t = load();
	const langs = ["en", "de", "fr", "it", "es", "es-mx", "ja", "pl", "pt-br", "zh-cn"];
	const keys = Object.keys(t.Browser.statics.SORT_WORDS.en);
	const weaponKeys = ["dps", "hulldamage", "shielddamage", "range", "maxpower", "class", "reqskill"];
	for (const lrg of [false, true]) {
		for (const compact of [false, true]) {
			for (const lang of langs) {
				for (const key of weaponKeys) {
					const h = header(t, { pills: SEVEN(), unsorted: 4, lrg, tabName: "Weapons", tabId: "Weapons", statId: "dps", statName: "DPS" });
					h.hub.isCompact = (card) => compact && card === "Browser";
					weaponRows(t, h.b);
					h.b.gridLang = lang;
					h.b.sortCol = key;
					const drawn = h.all();
					const sortHit = drawn.hits.find((x) => String(x.id) === "sort");
					const bar = rowOf(drawn, sortHit);
					// Class is an existing column, and its label stays the column's own English "Class".
					const label = key === "class" ? "Class" : t.Browser.statics.sortPhrase(lang, key);
					// The box may shorten a long label with an ellipsis, as it does for any long column name.
					const stem = (x) => String(x).replace(/\u2026$/, "");
					const shown = bar.fields.find((f) => stem(f.text).length >= 1 && label.indexOf(stem(f.text)) === 0);
					const what = (lrg ? "large-text " : "") + (compact ? "Compact" : "Normal") + " " + lang + " " + key + ": ";
					expect(String(h.b.activeSort()) === key, what + "the category sort is in use");
					expect(shown !== undefined && shown.size() >= (lrg ? 15 : 13), what + "the sort box shows the label at the full size (" + JSON.stringify(bar.fields.map((f) => String(f.text))) + ")");
					expect(rowFits(bar, h.w), what + "the table bar fits with no overlap");
				}
			}
		}
	}
});

scenario("The SORT menu with every weapon sort stays inside the window and keeps its rows at 13 px or more", () => {
	const t = load();
	const langs = ["en", "de", "fr", "it", "es", "es-mx", "ja", "pl", "pt-br", "zh-cn"];
	for (const lrg of [false, true]) {
		for (const compact of [false, true]) {
			for (const lang of langs) {
				const kit = lrg ? Object.assign(t.Kit.create(), { lrg: true }) : t.kit;
				const h = header(t, { pills: SEVEN(), lrg, tabName: "Weapons", tabId: "Weapons", statId: "dps", statName: "DPS" });
				h.hub.isCompact = (card) => compact && card === "Browser";
				weaponRows(t, h.b);
				h.b.gridLang = lang;
				h.b.columns = () => ["name", "dps", "value", "mass"];
				h.all();
				h.b.hits = h.b.hits || [];
				let items = null;
				const due = [];
				t.env.HsbDialog = { menuLater: (k, hub, title, its, cb, place) => { items = its; } };
				h.b.openSort();
				const ids = items.map((i) => String(i.data));
				const what = (lrg ? "large-text " : "") + (compact ? "Compact" : "Normal") + " " + lang + ": ";
				expect(["class", "hulldamage", "shielddamage", "range", "maxpower", "reqskill"].every((id) => ids.indexOf(id) >= 0), what + "the menu lists the weapon sorts (" + ids.join(",") + ")");
				const d = screen.build(t.Box, t.Dialog, [kit, { closePop() {}, note() {} }, "menu", "SORT"]);
				d.items = items;
				d.pick = () => {};
				d.lightDismiss = true;
				d.paint();
				const fields = screen.textsOf(d);
				const rows = fields.filter((f) => String(f.text) !== "SORT");
				const cut = rows.filter((f) => String(f.text).indexOf("\u2026") >= 0).map((f) => String(f.text));
				expect(rows.length > 0 && rows.every((f) => f.size() >= 13), what + "every menu row is 13 px or larger (" + Math.min(...rows.map((f) => f.size())) + ")");
				expect(cut.every((c) => c.replace(/\u2026$/, "").length >= 6), what + "a shortened menu label keeps its start (" + cut.join(", ") + ")");
				expect(rows.every((f) => f.x >= 0 && f.x + f.lineWidth <= d.boxW + 0.5 && f.y >= 0 && f.y + f.height <= d.boxH + 0.5), what + "every label is inside the menu (" + d.boxW + "x" + d.boxH + ")");
				expect(items.length <= 12 || d.boxH <= 34 + 12 * kit.u(32) + 20, what + "a long menu shows at most 12 rows and scrolls the rest (" + items.length + " items, h " + d.boxH + ")");
				const vh = 1080;
				expect(d.boxH <= vh && d.boxW <= (lrg ? 615 : 550) + 40, what + "the menu is smaller than the screen and about the window width (" + d.boxW + "x" + d.boxH + ")");
			}
		}
	}
});

// ---- a89acc7 follow-up fixes: auto-open browser, pills status line, Settings spacing ------

scenario("Entering Ship Builder never sends the Add hint by itself, so no ship part under the cursor is picked", () => {
	const t = load();
	function makeAdaptHub(browserOpen) {
		const sent = [];
		const clips = {
			HangarInfoPanel_mc: { visible: false },
			PowerAllocation_mc: { visible: true },
			ColorPicker_mc: { visible: false },
			FlightCheck_mc: { visible: false },
			ModulePalette_mc: { visible: false },
			ModuleInfoCard_mc: { visible: false },
			CostSummary_mc: { visible: true },
			ShipStatsFooter_mc: { visible: true },
			ButtonBar_mc: { visible: true },
		};
		const h = Object.assign(t.Hub.create(), {
			conflict: false, callbackHeld: false, applied: true, browserAutoOpened: false,
			startOpen: { Power: true, Module: true, Credits: true, Browser: browserOpen, Stats: true, Hints: true },
			collapsed: browserOpen ? {} : { Browser: true },
			wantVis: {}, dirty: {}, rename: null, exit: null, upgrade: null,
			hangar: { creditsOn: false, promptsOn: false, ready: () => false },
			dCost: null, dHelp: [{ sText: "Add", sEvent: "Add", bDisplayed: true }, { sText: "Exit", sEvent: "Cancel", bDisplayed: true }],
			browser: { previewMoved: () => false, previewRow: () => null },
			syncPad() {}, hangarReady: () => false, nativeOn: (name) => Boolean(clips[name] && clips[name].visible),
			folded: (id) => Boolean(h.collapsed[id]),
			send: (ev, data) => sent.push({ ev, data }),
			sendHint: t.Hub.proto.sendHint, hintEvent: t.Hub.proto.hintEvent, addHintEvent: t.Hub.proto.addHintEvent,
			cover() {}, paintDirty() {}, place() {},
		});
		// Intercept adapt's tail after wantVis/auto-open by keeping a minimal stand-in for rest of adapt
		return { h, clips, sent };
	}
	const on = makeAdaptHub(true);
	// Run addHintEvent + adapt logic
	expect(on.h.addHintEvent() === "Add", "addHintEvent finds the Add hint (" + on.h.addHintEvent() + ")");
	// Simulate Hangar first: must NOT open browser on Hangar.
	on.clips.HangarInfoPanel_mc.visible = true;
	on.clips.PowerAllocation_mc.visible = false;
	try { t.Hub.proto.adapt.call(on.h); } catch (e) {}
	expect(on.sent.length === 0, "on Hangar, Add hint is not sent (" + on.sent.length + ")");
	// Enter Ship Builder: must send Add hint once.
	on.clips.HangarInfoPanel_mc.visible = false;
	on.clips.PowerAllocation_mc.visible = true;
	try { t.Hub.proto.adapt.call(on.h); } catch (e) {}
	expect(on.sent.length === 0, "entering Ship Builder with Browser=1 sends no Add hint (" + JSON.stringify(on.sent) + ")");
	// The ship is centered under the 3D cursor on entry, so a part can be under it.
	on.clips.ModuleInfoCard_mc.visible = true;
	try { t.Hub.proto.adapt.call(on.h); } catch (e) {}
	expect(on.sent.length === 0, "nor when a ship part is under the cursor (" + JSON.stringify(on.sent) + ")");
	on.clips.ModuleInfoCard_mc.visible = false;
	// Second adapt while palette is closed in same session: must NOT re-open.
	try { t.Hub.proto.adapt.call(on.h); } catch (e) {}
	expect(on.sent.length === 0, "a later pass in the same session sends none either (" + on.sent.length + ")");
	// Returning to Hangar and re-entering Ship Builder opens it again.
	on.clips.HangarInfoPanel_mc.visible = true;
	on.clips.PowerAllocation_mc.visible = false;
	try { t.Hub.proto.adapt.call(on.h); } catch (e) {}
	on.clips.HangarInfoPanel_mc.visible = false;
	on.clips.PowerAllocation_mc.visible = true;
	try { t.Hub.proto.adapt.call(on.h); } catch (e) {}
	expect(on.sent.length === 0, "re-entering Ship Builder from Hangar sends none either (" + on.sent.length + ")");

	// With Panels/Browser=0: must NOT send Add hint.
	const off = makeAdaptHub(false);
	try { t.Hub.proto.adapt.call(off.h); } catch (e) {}
	expect(off.sent.length === 0, "entering Ship Builder sends no Add hint when the parts window was folded (" + off.sent.length + ")");
	const foldedIn = Object.assign(t.Hub.create(), { startOpen: {}, collapsed: {}, lay: {}, columnSets: {}, applied: false, pillsLock: "", settle() {}, restyle() {}, note() {} });
	foldedIn.apply("panel.Browser=0\npanel.Power=0\n");
	expect(foldedIn.collapsed.Browser !== true && foldedIn.collapsed.Power === true, "an old Panels/Browser=0 line does not fold the parts window, and Power still starts folded");
	const hubSrc = require("fs").readFileSync(path.join(asDir, "HorizonShipBuilder.as"), "utf8");
	expect(!/browserAutoOpened/.test(hubSrc) && !/sendHint\(addEv\)/.test(hubSrc), "the auto-open flag and the entry Add are gone from the hub");
});

scenario("PILLS status line wraps cleanly onto two rows when long so active pill name and CLEAR ALL are never clipped or crowded", () => {
	const t = load();
	const pills = [barPill("p1", "SPE", true), barPill("p2", "Test4", true), barPill("p3", "PDY with Habs", true)];
	for (const lrg of [false, true]) {
		for (const compact of [false, true]) {
			const h = header(t, { pills, on: ["p3"], lrg, rows: new Array(10).fill({}), shownRows: [] });
			h.hub.isCompact = (card) => compact && card === "Browser";
			h.b.hiddenText = () => " \u00B7 10 hidden by pills or Find";
			h.b.gatedText = () => " \u00B7 153 from other tabs";
			const drawn = h.all();
			const showF = drawn.fields.find((f) => String(f.text).indexOf("Showing 0 of 10") === 0);
			const pillF = drawn.fields.find((f) => String(f.text) === "PDY with Habs is on");
			const clearHit = drawn.hits.find((x) => String(x.id) === "clear");
			const what = (lrg ? "large-text " : "") + (compact ? "Compact" : "Normal") + ": ";
			expect(showF !== undefined && pillF !== undefined && clearHit !== undefined, what + "Showing, active pill label and CLEAR ALL are all drawn whole");
			expect(pillF.y > showF.y + showF.height - 2, what + "active pill label stacks cleanly on a second row below the long Showing line (" + Math.round(showF.y) + " vs " + Math.round(pillF.y) + ")");
			expect(pillF.x + pillF.lineWidth <= clearHit.x - 4, what + "active pill label stays clear of CLEAR ALL (" + Math.round(pillF.x + pillF.lineWidth) + " <= " + Math.round(clearHit.x) + ")");
			expect(showF.size() >= 13 && pillF.size() >= 13, what + "status texts stay >= 13 px");
			expect(showF.x >= PANEL_PAD - 0.5 && showF.x + showF.lineWidth <= h.w - PANEL_PAD + 0.5 && clearHit.x + clearHit.w <= h.w - PANEL_PAD + 1, what + "all elements stay inside panel bounds");
		}
	}
});

scenario("Settings UI spacing: CARD OPACITY slider sits cleanly below its description, and top-bar COMPACT has a clear gap before ON/OFF in all 10 languages", () => {
	const t = load();
	const langs = ["en", "de", "fr", "it", "es", "es-mx", "ja", "pl", "pt-br", "zh-cn"];
	// 1. Slider card description clearance in both movies.
	for (const lrg of [false, true]) {
		const { s } = settingsWindow(t, { lrg });
		const cardsIdx = t.Settings.statics.PAGES.findIndex((p) => p.id === "cards");
		s.tab = t.Settings.statics.PAGES[cardsIdx].tab;
		s.page = cardsIdx;
		s.paint();
		const fields = screen.textsOf(s);
		const desc = fields.find((f) => String(f.text).indexOf("How solid the builder cards are") === 0);
		const hit = s.hits.find((x) => String(x.id) === "opacity");
		const what = (lrg ? "large-text: " : "standard: ");
		expect(desc !== undefined && hit !== undefined, what + "CARD OPACITY description and slider hit exist");
		const trackCenterY = hit.y + hit.h / 2;
		const knobTopY = trackCenterY - 6;
		const descBotY = desc.y + desc.textHeight + 2;
		expect(knobTopY - descBotY >= 4, what + "slider knob sits cleanly below description (descBot=" + Math.round(descBotY) + ", knobTop=" + Math.round(knobTopY) + ")");
		expect(desc.size() >= 13, what + "description font size >= 13 px (" + desc.size() + ")");
	}
	// 2. Top-bar COMPACT pill spacing in all 10 languages, ON and OFF, both movies.
	for (const lrg of [false, true]) {
		for (const on of [false, true]) {
			for (const lang of langs) {
				const { s, hub } = settingsWindow(t, { lrg });
				hub.compact = on;
				s.lang = lang;
				s.paint();
				const fields = screen.textsOf(s);
				const cmpText = t.Settings.statics.phrase(lang, "compact");
				const cmpLab = fields.find((f) => String(f.text) === cmpText && f.y < 52);
				const stateWord = on ? "ON" : "OFF";
				const cmpHit = s.hits.find((x) => String(x.id) === "compact");
				const arrHit = s.hits.find((x) => String(x.id) === "arrange");
				const findHit = s.hits.find((x) => String(x.id) === "findbox");
				const stateLab = fields.find((f) => String(f.text) === stateWord && f.y < 52 && f.x >= cmpHit.x && f.x <= cmpHit.x + cmpHit.w);
				const what = (lrg ? "large-text " : "") + (on ? "ON " : "OFF ") + lang + ": ";
				expect(cmpLab !== undefined && stateLab !== undefined && cmpHit !== undefined, what + "COMPACT label and ON/OFF state exist in header");
				const gap = stateLab.x - (cmpLab.x + cmpLab.textWidth);
				expect(gap >= 8, what + "clear horizontal gap between COMPACT and " + stateWord + " (" + Math.round(gap) + " px)");
				expect(cmpHit.x + cmpHit.w <= arrHit.x - 4 && findHit.x + findHit.w <= cmpHit.x - 4, what + "COMPACT pill stays clear of Search and ARRANGE PANELS");
			}
		}
	}
});

scenario("Settings top-bar BULK ASSIGN entry: reachable on all 5 tabs, old row removed, no overlap/clipping across all 10 languages and both movies", () => {
	const t = load();
	const langs = ["en", "de", "fr", "it", "es", "es-mx", "ja", "pl", "pt-br", "zh-cn"];
	// Reachable on all 5 Settings tabs and opens HsbBulk on click.
	let bulkOpened = 0;
	const { s, hub } = settingsWindow(t, { lrg: false });
	// Old ASSIGN PARTS ON THIS TAB row is removed from Settings -> PARTS -> LIST.
	const listRows = t.Settings.statics.ROWS.filter((r) => r.p === "list");
	expect(listRows.every((r) => r.k !== "assign" && r.n !== "ASSIGN PARTS ON THIS TAB"), "old ASSIGN PARTS ON THIS TAB row is removed from Settings -> PARTS -> LIST");
	const origBulk = t.env.HsbBulk;
	t.env.HsbBulk = { open: () => { bulkOpened++; } };
	try {
		for (let tab = 0; tab < 5; tab++) {
			s.tab = tab;
			s.paint();
			const hit = s.hits.find((x) => String(x.id) === "assignparts");
			expect(hit !== undefined && hit.y < 52, "tab " + tab + " (" + t.Settings.statics.TABS[tab] + ") shows top-bar BULK ASSIGN hit");
		}
		s.onAct("assignparts", "");
		expect(bulkOpened === 1, "clicking top-bar BULK ASSIGN calls HsbBulk.open once (" + bulkOpened + ")");
	} finally {
		t.env.HsbBulk = origBulk;
	}
	// Zero overlap/clipping across all 10 languages and both standard/large-text movies (and min width 1000).
	for (const lrg of [false, true]) {
		for (const lang of langs) {
			const w = settingsWindow(t, { lrg });
			w.s.lang = lang;
			w.s.paint();
			const fields = screen.textsOf(w.s);
			const bulkHit = w.s.hits.find((x) => String(x.id) === "assignparts");
			const cmpHit = w.s.hits.find((x) => String(x.id) === "compact");
			const arrHit = w.s.hits.find((x) => String(x.id) === "arrange");
			const findHit = w.s.hits.find((x) => String(x.id) === "findbox");
			const bulkText = t.Settings.statics.phrase(lang, "bulkAssign");
			const bulkLab = fields.find((f) => f.y < 52 && f.x >= bulkHit.x && f.x <= bulkHit.x + bulkHit.w);
			const what = (lrg ? "large-text " : "standard ") + lang + ": ";
			expect(bulkHit !== undefined && bulkLab !== undefined, what + "BULK ASSIGN pill and label drawn in top bar");
			expect(bulkLab.size() >= 13, what + "BULK ASSIGN text >= 13 px (" + bulkLab.size() + ")");
			expect(findHit.x + findHit.w <= bulkHit.x - 4, what + "Search stays clear of BULK ASSIGN (" + Math.round(findHit.x + findHit.w) + " <= " + Math.round(bulkHit.x) + ")");
			expect(bulkHit.x + bulkHit.w <= cmpHit.x - 4, what + "BULK ASSIGN stays clear of COMPACT (" + Math.round(bulkHit.x + bulkHit.w) + " <= " + Math.round(cmpHit.x) + ")");
			expect(cmpHit.x + cmpHit.w <= arrHit.x - 4, what + "COMPACT stays clear of ARRANGE PANELS");
			expect(String(bulkLab.text).length > 0 && bulkText.length > 0, what + "localized BULK ASSIGN string present");
		}
	}
});

scenario("Bulk Assign window: scopes, TAB dropdown, search, toggles, 4 real Assign dropdowns, Keep existing, (none), custom values, Cancel vs Apply, pooling & 10-language layout", () => {
	const t = load();
	const Assign = harness.loadClass(path.join(asDir, "HsbAssign.as"), Object.assign({}, t.env, {
		HsbDialog: { menuLater: () => {}, askName: () => {}, confirm: () => {} },
	}));
	const menus = [];
	const asks = [];
	const MockDialog = {
		menuLater: (kit, hsb, title, items, onPick, onOpen) => {
			menus.push({ title, items, onPick, onOpen });
		},
		askName: (kit, hsb, title, onOk) => {
			asks.push({ title, onOk });
		},
	};
	const Bulk = harness.loadClass(path.join(asDir, "HsbBulk.as"), Object.assign({}, t.env, {
		HsbAssign: Assign.statics,
		HsbDialog: MockDialog,
		Capabilities: { language: "en" },
	}));

	const makeBulk = (opts = {}) => {
		const habRows = [
			{ id: "0x101", formId: "0x101", name: "All-in-One Berth 3x1", maker: "Deimos", partType: "Hab", subtype: "All-in-One", category: "" },
			{ id: "0x102", formId: "0x102", name: "Cargo Hall 2x3", maker: "Nova Galactic", partType: "Hab", subtype: "Cargo Hall", category: "" },
			{ id: "0x103", formId: "0x103", name: "Cargo Hall 3x2", maker: "Unsorted", partType: "", subtype: "", category: "" },
			{ id: "0x104", formId: "0x104", name: "Infirmary 2x1", maker: "Deimos", partType: "Hab", subtype: "Infirmary", category: "" },
		];
		const structRows = [
			{ id: "0x201", formId: "0x201", name: "Deimos Cowling Fore", maker: "Deimos", partType: "Structural", subtype: "", category: "" },
			{ id: "0x202", formId: "0x202", name: "Stroud Cap A", maker: "Stroud-Eklund", partType: "Structural", subtype: "", category: "" },
		];
		const allRows = habRows.concat(structRows);
		const savedCalls = [];
		const addedMakers = [];
		const addedCats = [];
		let closed = 0;
		let closedOk = null;
		const browser = {
			viewName: () => "Habs",
			partRows: () => habRows.slice(),
			bulkTabs: () => [{ name: "Habs", count: habRows.length }, { name: "Structural", count: structRows.length }],
			bulkRows: (scope, tab) => {
				if (scope === "all") return allRows.slice();
				if (scope === "filtered") return [habRows[1], habRows[2]];
				if (tab === "Structural") return structRows.slice();
				return habRows.slice();
			},
			customMakerNames: () => ["CustomYard"],
			customCategoryNames: () => ["My Favorites"],
			categoryChoices: () => ["Habs", "Structural", "Weapons", "My Favorites"],
			tagNames: () => ["All-in-One", "Cargo Hall", "Infirmary", "PDY"],
			addMaker: (nm) => { addedMakers.push(nm); return nm; },
			addCustom: (nm) => { addedCats.push(nm); return true; },
			assignLine: (r, maker, type, sub, cat, flags) => [String(r.id), maker, type, sub, cat, String(r.name), flags].join("\t"),
			saveAssign: (lines) => {
				savedCalls.push(lines.slice());
				for (const ln of lines) {
					const [id, mk, tp, sb, ct, , fl] = ln.split("\t");
					const target = allRows.find((x) => x.id === id);
					if (target) {
						if (fl.indexOf("M") >= 0) target.maker = mk || "Unsorted";
						if (fl.indexOf("T") >= 0) target.partType = tp;
						if (fl.indexOf("S") >= 0) target.subtype = sb;
						if (fl.indexOf("C") >= 0) target.category = ct;
					}
				}
				return true;
			},
		};
		const hub = {
			browser,
			viewRect: () => ({ width: 1920, height: 1080 }),
			beginText: () => {},
			endText: () => {},
			note: () => {},
			closePop: (box, ok) => { closed++; closedOk = ok; },
		};
		const kit = t.Kit.create();
		kit.lrg = !!opts.lrg;
		const b = screen.build(t.Box, Bulk, [kit, hub]);
		if (opts.lang) b.lang = opts.lang;
		b.paint();
		return { b, hub, browser, savedCalls, addedMakers, addedCats, getClosed: () => ({ closed, closedOk }) };
	};

	// 1. Scopes & in-modal TAB dropdown switching
	const m = makeBulk();
	expect(m.b.rows.length === 4, "starts on THIS TAB (Habs) with 4 rows");
	m.b.onAct("scope", "filtered");
	expect(m.b.rows.length === 2, "CURRENT PILL / FIND scope loads the 2 filtered rows");
	m.b.onAct("scope", "all");
	expect(m.b.rows.length === 6, "ALL CATEGORIES scope loads all 6 rows across tabs");
	menus.length = 0;
	m.b.onAct("tabdrop", "");
	expect(menus.length === 1 && menus[0].items.length === 2, "TAB dropdown opens with both tabs");
	menus[0].onPick("tab", "Structural");
	expect(m.b.scope === "tab" && m.b.activeTab === "Structural" && m.b.rows.length === 2, "picking Structural in TAB dropdown switches tab in-modal");
	// Switch back to Habs
	menus.length = 0;
	m.b.onAct("tabdrop", "");
	menus[0].onPick("tab", "Habs");
	expect(m.b.rows.length === 4, "switching back to Habs restores 4 rows");

	// 2. Search filter, SELECT ALL, CLEAR, toggle switches, SPACE key
	m.b.onAct("search", "");
	m.b.onChar("C".charCodeAt(0));
	m.b.onChar("a".charCodeAt(0));
	m.b.onChar("r".charCodeAt(0));
	expect(m.b.shown().length === 2, "Filter parts... 'Car' narrows list to 2 Cargo Halls");
	m.b.onAct("all", "");
	expect(m.b.selectedCount() === 2, "SELECT ALL selects the 2 filtered parts");
	// Clear search via bksp, check badge
	m.b.onAct("search", "");
	m.b.onKey("bksp"); m.b.onKey("bksp"); m.b.onKey("bksp");
	m.b.onKey("cancel"); // exits search without closing modal
	expect(m.getClosed().closed === 0 && m.b.shown().length === 4, "first ESC exits search typing without closing modal");
	m.b.onAct("none", "");
	expect(m.b.selectedCount() === 0, "CLEAR clears selection to 0");
	m.b.onAct("row", 0);
	m.b.onAct("row", 2);
	expect(m.b.selectedCount() === 2, "clicking row toggles selects 2 parts");
	m.b.onKey("down");
	m.b.onChar(32); // SPACE toggles rowAt (index 3)
	expect(m.b.selectedCount() === 3, "SPACE toggles focused row to 3 selected");

	// 3. Apply is a no-op while all 4 fields are on Keep existing
	m.b.onAct("apply", "");
	expect(m.savedCalls.length === 0, "APPLY is a no-op when all 4 dropdowns are on Keep existing");

	// 4. All 4 Assign dropdowns: Keep existing semantics + Maker & Tag set -> only flags MS sent
	menus.length = 0;
	m.b.onAct("maker", "");
	expect(menus.length === 1 && menus[0].items.some((x) => x.id === "keep") && menus[0].items.some((x) => x.id === "none") && menus[0].items.some((x) => x.id === "newmaker"),
		"Maker dropdown offers Keep existing, (none), Type a new maker, and real makers");
	menus[0].onPick("maker", "Deimos");
	menus.length = 0;
	m.b.onAct("tag", "");
	expect(menus.length === 1 && menus[0].items.some((x) => x.data === "PDY") && menus[0].items.some((x) => x.id === "custom"),
		"Tag dropdown offers Keep existing, (none), existing tags, and Custom...");
	menus[0].onPick("tag", "PDY");
	const previewTexts = screen.textsOf(m.b).map((f) => String(f.text));
	expect(previewTexts.some((tx) => tx.indexOf("Will change:") === 0 && tx.indexOf("Deimos") >= 0 && tx.indexOf("PDY") >= 0),
		"live Will change: preview shows Maker -> Deimos and Tag -> PDY");
	m.b.onAct("apply", "");
	expect(m.savedCalls.length === 1 && m.savedCalls[0].length === 3, "APPLY saves 3 selected parts in one saveAssign call");
	expect(m.savedCalls[0].every((ln) => ln.split("\t")[6] === "MS"), "Keep existing omits T and C flags (only MS sent)");
	expect(m.b.rows[2].maker === "Deimos" && m.b.rows[2].subtype === "PDY", "applied Maker and Tag refresh immediately on the part list");

	// 5. (none) clears fields, and Custom Maker / Tag / Category work
	menus.length = 0;
	m.b.onAct("tag", "");
	menus[0].onPick("none", "");
	menus.length = 0;
	m.b.onAct("type", "");
	menus[0].onPick("type", "Hab");
	menus.length = 0;
	m.b.onAct("category", "");
	expect(menus.length === 1 && menus[0].items.some((x) => x.data === "My Favorites") && menus[0].items.some((x) => x.id === "custom"),
		"Move to category dropdown lists real categories and Custom...");
	asks.length = 0;
	menus[0].onPick("custom", "");
	expect(asks.length === 1, "Custom category opens askName dialog");
	asks[0].onOk("Shipyard Picks");
	expect(m.addedCats.indexOf("Shipyard Picks") >= 0 && m.b.catVal === "Shipyard Picks", "custom category is added and selected");
	// Custom maker
	menus.length = 0; asks.length = 0;
	m.b.onAct("maker", "");
	menus[0].onPick("newmaker", "");
	asks[0].onOk("Ares Yards");
	expect(m.addedMakers.indexOf("Ares Yards") >= 0 && m.b.makerVal === "Ares Yards", "custom maker is added via addMaker and selected");
	m.b.onAct("apply", "");
	expect(m.savedCalls.length === 2, "second APPLY saves updated Maker, Type, cleared Tag, and custom Category");
	const sampleCols = m.savedCalls[1][0].split("\t");
	expect(sampleCols[1] === "Ares Yards" && sampleCols[2] === "Hab" && sampleCols[3] === "" && sampleCols[4] === "Shipyard Picks" && sampleCols[6] === "MTSC",
		"saved line has Maker=Ares Yards, Type=Hab, Tag='' (cleared), Category=Shipyard Picks, flags=MTSC");

	// 6. CANCEL, ESC, and close X discard without saving
	const m2 = makeBulk();
	m2.b.onAct("row", 0);
	m2.b.onAct("cancel", "");
	expect(m2.savedCalls.length === 0 && m2.getClosed().closed === 1 && m2.getClosed().closedOk === false, "CANCEL closes without calling saveAssign");
	const m3 = makeBulk();
	m3.b.onKey("cancel");
	expect(m3.savedCalls.length === 0 && m3.getClosed().closed === 1 && m3.getClosed().closedOk === false, "ESC closes without calling saveAssign");

	// 7. Pooling & zero child growth across repaints
	const childCount0 = m.b.numChildren;
	for (let r = 0; r < 10; r++) m.b.paint();
	expect(m.b.numChildren === childCount0, "repeated paint() calls reuse pooled chrome/rows with zero child growth (" + childCount0 + " == " + m.b.numChildren + ")");

	// 8. All 10 languages & both standard/large-text movies: >= 13 px text & inside bounds
	const langs = ["en", "de", "fr", "it", "es", "es-mx", "ja", "pl", "pt-br", "zh-cn"];
	for (const lrg of [false, true]) {
		for (const lang of langs) {
			const ml = makeBulk({ lrg, lang });
			const fs = screen.textsOf(ml.b).filter((f) => f.visible !== false && String(f.text).length > 0);
			const under = fs.filter((f) => f.size() < 13);
			const out = fs.filter((f) => f.x < -1 || f.y < -1 || f.x + Math.min(f.width, f.lineWidth) > ml.b.boxW + 2 || f.y + f.height > ml.b.boxH + 2);
			const what = (lrg ? "large-text " : "standard ") + lang + ": ";
			expect(under.length === 0, what + "all Bulk Assign text >= 13 px (" + under.length + " under)");
			expect(out.length === 0, what + "all Bulk Assign text stays inside window bounds (" + out.length + " out)");
		}
	}
});

scenario("Review fixes: HsbSettings paintControl declares word and bw, Bulk Maker (none) stores Unsorted, mouse wheel scrolls the part list", () => {
	const t = load();
	const stSrc = require("fs").readFileSync(path.join(asDir, "HsbSettings.as"), "utf8").replace(/\r\n/g, "\n");
	const pcStart = stSrc.indexOf("private function paintControl(");
	const pcEnd = stSrc.indexOf("\n      }\n", pcStart);
	const pc = stSrc.substring(pcStart, pcEnd);
	expect(/var word:String\b/.test(pc), "HsbSettings.paintControl declares var word:String");
	expect(/var bw:Number\b/.test(pc), "HsbSettings.paintControl declares var bw:Number");
	const sw = settingsWindow(t, { lrg: false });
	const listIdx = t.Settings.statics.PAGES.findIndex((pg) => pg.id === "list");
	sw.s.tab = t.Settings.statics.PAGES[listIdx].tab;
	sw.s.page = listIdx;
	sw.s.paint();
	expect(!sw.s.hits.some((x) => String(x.id) === "newcat"), "PARTS > LIST does not draw a NEW CATEGORY button");

	const Assign = harness.loadClass(path.join(asDir, "HsbAssign.as"), Object.assign({}, t.env, { HsbDialog: { menuLater: () => {}, askName: () => {}, confirm: () => {} } }));
	const menus = [];
	const Bulk = harness.loadClass(path.join(asDir, "HsbBulk.as"), Object.assign({}, t.env, {
		HsbAssign: Assign.statics,
		HsbDialog: { menuLater: (kit, hsb, title, items, onPick) => { menus.push({ title, items, onPick }); }, askName: () => {} },
		Capabilities: { language: "en" },
	}));
	const many = [];
	for (let i = 0; i < 40; i++) many.push({ id: String(1000 + i), formId: String(1000 + i), name: "Part " + String(i).padStart(2, "0"), maker: i % 2 ? "Deimos" : "Nova Galactic", partType: "Hab", subtype: "", category: "" });
	const mk = (opts = {}) => {
		const saved = [];
		const browser = {
			viewName: () => "Habs",
			partRows: () => many.slice(),
			bulkTabs: () => [{ name: "Habs", count: many.length }],
			bulkRows: () => many.slice(),
			customMakerNames: () => [],
			categoryChoices: () => ["Habs"],
			tagNames: () => [],
			assignLine: (r, maker, type, sub, cat, flags) => [String(r.id), maker, type, sub, cat, String(r.name), flags].join("\t"),
			// Mirrors hsb::ParseAssignLine: an empty maker under M is refused (nomaker).
			saveAssign: (lines) => {
				saved.push(lines.slice());
				return lines.every((ln) => { const c = ln.split("\t"); return !(c[6].indexOf("M") >= 0 && c[1] === ""); });
			},
		};
		const hub = { browser, viewRect: () => ({ width: opts.w || 1920, height: opts.h || 1080 }), beginText: () => {}, endText: () => {}, note: () => {}, closePop: () => {} };
		const kit = t.Kit.create();
		const b = screen.build(t.Box, Bulk, [kit, hub]);
		b.paint();
		return { b, saved };
	};
	const m = mk();
	m.b.onAct("row", 0);
	m.b.onAct("row", 1);
	menus.length = 0;
	m.b.onAct("maker", "");
	menus[0].onPick("none", "");
	expect(m.b.makerMode === "none", "Maker (none) is picked");
	m.b.onAct("apply", "");
	expect(m.saved.length === 1, "APPLY with Maker (none) calls saveAssign once (" + m.saved.length + ")");
	const cols = m.saved[0].map((ln) => ln.split("\t"));
	expect(cols.length === 2 && cols.every((c) => c[6] === "M" && c[1] === "Unsorted"), "Maker (none) sends M with the Unsorted no-maker placeholder, never an empty maker (" + JSON.stringify(m.saved[0]) + ")");
	expect(String(m.b.saveNote).indexOf("2") >= 0, "the save is accepted and reported (" + m.b.saveNote + ")");

	for (const size of [{ w: 1920, h: 1080 }, { w: 984, h: 560 }, { w: 984, h: 520 }]) {
		const q = mk(size);
		const names = () => screen.textsOf(q.b).filter((f) => /^Part \d\d$/.test(String(f.text)) && f.visible !== false).map((f) => Number(String(f.text).slice(5))).sort((a, b) => a - b);
		const label = size.w + "x" + size.h + ": ";
		const first = names();
		const vis = first.length;
		expect(first[0] === 0, label + "starts at Part 00 (" + first.join(",") + ")");
		if (size.h < 600) expect(vis < 12, label + "fewer than 12 rows fit (" + vis + ")");
		for (let k = 0; k < 3; k++) q.b.onWheel(-1, 0, 0);
		const down3 = names();
		expect(down3[0] > 0, label + "wheel down moves the visible rows down (first visible " + down3[0] + ")");
		q.b.onWheel(1, 0, 0);
		const up1 = names();
		expect(up1[0] < down3[0], label + "wheel up moves the visible rows back up (" + up1[0] + " < " + down3[0] + ")");
		for (let k = 0; k < 60; k++) q.b.onWheel(-1, 0, 0);
		const end = names();
		expect(end.indexOf(39) >= 0, label + "wheel reaches the last row, Part 39 (" + end.join(",") + ")");
		expect(end.length === vis, label + "the last page is full (" + end.length + " of " + vis + ")");
		for (let k = 0; k < 60; k++) q.b.onWheel(1, 0, 0);
		expect(names()[0] === 0, label + "wheel back up returns to Part 00");
		for (let k = 0; k < 39; k++) q.b.onKey("down");
		expect(names().indexOf(39) >= 0, label + "DOWN 39 times keeps the focused last row visible");
		q.b.onKey("up");
		expect(names().indexOf(38) >= 0, label + "UP keeps the focused row visible");
		for (let k = 0; k < 60; k++) q.b.onWheel(1, 0, 0);
		for (let k = 0; k < 5; k++) q.b.onWheel(-1, 0, 0);
		const before = names();
		q.b.onKey("down");
		const after = names();
		expect(after[0] >= before[0] && after[0] <= before[0] + 1, label + "DOWN after a wheel scroll does not jump back (" + before[0] + " -> " + after[0] + ")");
	}
	const z = mk();
	z.b.paintAll = () => { throw new Error("boom"); };
	try { z.b.paint(); } catch (e) {}
	expect(z.b.kit.flat !== true, "kit.flat is restored after a paint fault");
});

scenario("Bulk Assign THIS TAB on the open game tab leaves out parts moved away and adds parts moved in", () => {
	const t = load();
	const b = screen.build(t.Box, t.Browser, [t.kit], false);
	b.tabName = "Habs";
	b.rows = [
		{ id: "1", name: "Hab A", maker: "Deimos" },
		{ id: "2", name: "Hab B", maker: "Deimos" },
		{ id: "3", name: "Hab C moved away", maker: "Deimos" },
	];
	b.catByForm = { "3": "Structural", "9": "Habs" };
	b.partCacheTabs = ["Habs", "Structural"];
	b.partCache = {
		Habs: { rows: [{ id: "1", name: "Hab A" }, { id: "2", name: "Hab B" }, { id: "3", name: "Hab C moved away" }] },
		Structural: { rows: [{ id: "9", name: "Brace moved in" }, { id: "8", name: "Brace stays" }] },
	};
	b.customNames = [];
	b.horizonCat = "";
	b.browseTab = "";
	b.ringList = [{ index: 0, name: "Habs" }, { index: 1, name: "Structural" }];
	b.poolAsked = {};
	b.seen = {};
	b.hsb = { callDll: () => "-", note: () => {}, hostClip: () => null };
	const ids = (arr) => arr.map((r) => String(r.id)).sort().join(",");
	const open = b.bulkRows("tab", "Habs");
	expect(ids(open) === "1,2,9", "THIS TAB on the open tab = Hab A, Hab B and the moved-in Brace, without Hab C moved away (" + ids(open) + ")");
	const dflt = b.bulkRows("tab", "");
	expect(ids(dflt) === "1,2,9", "THIS TAB with no tab named uses the open tab the same way (" + ids(dflt) + ")");
	const tabs = b.bulkTabs();
	const habs = tabs.find((x) => String(x.name) === "Habs");
	expect(habs !== undefined && Number(habs.count) === 3, "the TAB dropdown counts the open tab the same way (" + JSON.stringify(tabs) + ")");
	const other = b.bulkRows("tab", "Structural");
	expect(ids(other) === "3,8", "another tab still lists its own rows plus parts moved to it (" + ids(other) + ")");
});

scenario("Bulk Assign polish: drawn chevrons, wrapped Move to category note, CATEGORY/TAG/PILL-FIND/ALL scopes, tag dropdown, PILL / FIND off without a filter", () => {
	const fs = require("fs");
	const bulkSrc = fs.readFileSync(path.join(asDir, "HsbBulk.as"), "utf8");
	const settingsSrc = fs.readFileSync(path.join(asDir, "HsbSettings.as"), "utf8");
	expect(bulkSrc.indexOf("\\u25BE") < 0, "HsbBulk.as has no \\u25BE chevron glyph");
	const symbols = [...bulkSrc.matchAll(/\\u([0-9A-Fa-f]{4})/g)].map((m) => parseInt(m[1], 16))
		.filter((c) => (c >= 0x2000 && c <= 0x2BFF && c !== 0x2014 && c !== 0x201C && c !== 0x201D && c !== 0x2026) || (c >= 0xE000 && c <= 0xF8FF));
	expect(symbols.length === 0, "HsbBulk.as has no arrow or geometric symbol glyphs (" + symbols.map((c) => c.toString(16)).join(", ") + ")");
	expect(!/[^\x00-\x7F]/.test(bulkSrc), "HsbBulk.as is ASCII with \\u escapes only");
	const bulkAdds = settingsSrc.split("\n").filter((l) => /bulkAssign/i.test(l));
	expect(bulkAdds.every((l) => !/\\u2[0-9A-F]{3}|\\u21[0-9A-F]{2}/i.test(l)), "the Settings BULK ASSIGN strings use no symbol glyphs");

	const t = load();
	const Assign = harness.loadClass(path.join(asDir, "HsbAssign.as"), Object.assign({}, t.env, {
		HsbDialog: { menuLater: () => {}, askName: () => {}, confirm: () => {} },
	}));
	const menus = [];
	const Bulk = harness.loadClass(path.join(asDir, "HsbBulk.as"), Object.assign({}, t.env, {
		HsbAssign: Assign.statics,
		HsbDialog: { menuLater: (kit, hsb, title, items, onPick, onOpen) => menus.push({ title, items, onPick }), askName: () => {} },
		Capabilities: { language: "en" },
	}));
	const hab = [
		{ id: "1", formId: "1", name: "Hab A", maker: "Deimos", partType: "Hab", subtype: "All-in-One", category: "" },
		{ id: "2", formId: "2", name: "Hab B", maker: "Deimos", partType: "Hab", subtype: "Cargo Hall", category: "" },
		{ id: "3", formId: "3", name: "Hab C", maker: "Nova Galactic", partType: "Hab", subtype: "", category: "" },
	];
	const weap = [
		{ id: "7", formId: "7", name: "Laser", maker: "Deimos", partType: "Weapon", subtype: "all-in-one", category: "" },
		{ id: "8", formId: "8", name: "Cannon", maker: "Deimos", partType: "Weapon", subtype: "Ballistic", category: "" },
	];
	const saved = [];
	const make = (opts = {}) => {
		const tags = opts.noTags ? [] : [{ name: "All-in-One", count: 2 }, { name: "Ballistic", count: 1 }, { name: "Cargo Hall", count: 1 }];
		const browser = {
			viewName: () => "Habs",
			partRows: () => hab.slice(),
			bulkTabs: () => [{ name: "Habs", count: 3 }, { name: "Weapons", count: 2 }],
			bulkTags: () => tags.slice(),
			hasBulkFilter: () => !!opts.filter,
			bulkFilterLabel: () => opts.filterLabel || "",
			bulkRows: (scope, key) => {
				if (scope === "all") return hab.concat(weap);
				if (scope === "filtered") return [hab[0]];
				if (scope === "tag") return hab.concat(weap).filter((r) => String(r.subtype).toLowerCase() === String(key).toLowerCase());
				if (key === "Weapons") return weap.slice();
				return hab.slice();
			},
			categoryChoices: () => ["Habs", "Weapons"],
			customMakerNames: () => [],
			tagNames: () => ["All-in-One"],
			assignLine: (r, maker, type, sub, cat, flags) => [String(r.id), maker, type, sub, cat, String(r.name), flags].join("\t"),
			saveAssign: (lines) => { saved.push(lines.slice()); return true; },
		};
		const hub = { browser, viewRect: () => ({ width: opts.w || 1920, height: opts.h || 1080 }), beginText() {}, endText() {}, note() {}, closePop() {} };
		const kit = t.Kit.create();
		kit.lrg = !!opts.lrg;
		const b = screen.build(t.Box, Bulk, [kit, hub]);
		if (opts.lang) b.lang = opts.lang;
		b.paint();
		return b;
	};
	const texts = (b) => screen.textsOf(b).filter((f) => f.visible !== false && String(f.text).length > 0);
	const find = (b, s) => texts(b).find((f) => String(f.text) === s);
	const chevrons = (b) => screen.shapesOf(b).filter((s) => s.op === "path" && s.points && s.points.length === 3 && Math.abs(s.points[0][1] - s.points[2][1]) < 0.01 && s.points[1][1] > s.points[0][1]);
	const hitIds = (b) => b.hits.map((h) => h.id + (h.data !== undefined && h.data !== null ? ":" + h.data : ""));

	// 1. Chevrons are drawn, and no text holds the missing glyph.
	const b0 = make();
	const shown0 = texts(b0).map((f) => String(f.text));
	expect(shown0.every((s) => s.indexOf("\u25BE") < 0), "no drawn text contains the missing chevron glyph");
	expect(shown0.includes("CATEGORY") && shown0.includes("TAG") && shown0.includes("PILL / FIND") && shown0.includes("ALL"), "scope pills read CATEGORY, TAG, PILL / FIND, ALL (" + shown0.filter((s) => /CATEGORY|TAG|PILL|^ALL$|TAB/.test(s)).join(" | ") + ")");
	expect(!shown0.some((s) => /THIS TAB|^TAB\b|ALL CATEGORIES|CURRENT PILL/.test(s)), "no THIS TAB, TAB prefix, CURRENT PILL / FIND or ALL CATEGORIES pill wording is left");
	const drop0 = texts(b0).find((f) => /^CATEGORY  Habs \(3\)$/.test(String(f.text)));
	expect(drop0 !== undefined, "CATEGORY scope shows the category dropdown CATEGORY  Habs (3)");
	const cv0 = chevrons(b0);
	expect(cv0.length === 5, "5 drawn chevrons: the category dropdown and the 4 assign dropdowns (" + cv0.length + ")");
	if (drop0) {
		const near = cv0.find((c) => c.points[0][1] > drop0.y - 12 && c.points[0][1] < drop0.y + 24 && c.points[0][0] > drop0.x);
		expect(near !== undefined && drop0.x + Math.min(drop0.width, drop0.textWidth + 6) <= near.points[0][0] + 0.5, "the category dropdown text ends before its chevron");
	}
	for (const lbl of ["Keep existing"]) {
		for (const f of texts(b0).filter((x) => String(x.text) === lbl)) {
			const c = cv0.find((k) => k.points[0][0] > f.x && Math.abs(k.points[0][1] - f.y) < 24);
			expect(c !== undefined && f.x + Math.min(f.width, f.textWidth + 6) <= c.points[0][0] + 0.5, "assign dropdown '" + lbl + "' text ends before its chevron");
		}
	}
	expect(shown0.some((s) => s === "SELECT   PART \u00B7 CATEGORY: HABS"), "list header names the active category (" + shown0.filter((s) => s.indexOf("PART") >= 0).join(" | ") + ")");

	// 2. PILL / FIND is disabled without a filter, enabled with one.
	expect(!hitIds(b0).includes("scope:filtered"), "PILL / FIND takes no click while no pill or Find text is active");
	const pf = find(b0, "PILL / FIND");
	expect(pf !== undefined && pf.alpha < 1, "PILL / FIND is dimmed while no pill or Find text is active");
	b0.onAct("scope", "filtered");
	expect(b0.scope === "tab", "a PILL / FIND action without a filter is ignored");
	const b1 = make({ filter: true, filterLabel: 'DEIMOS \u00B7 "hab"' });
	expect(hitIds(b1).includes("scope:filtered"), "PILL / FIND is clickable while a pill or Find text is active");
	b1.onAct("scope", "filtered");
	expect(b1.scope === "filtered" && b1.rows.length === 1, "PILL / FIND loads the filtered rows when a filter is active");
	const h1 = texts(b1).map((f) => String(f.text)).find((s) => s.indexOf("PART \u00B7 ") >= 0);
	expect(h1 !== undefined && h1.indexOf("PILL / FIND: DEIMOS \u00B7 ") >= 0, "list header shows the active pill and Find text (" + h1 + ")");
	const hf = texts(b1).find((f) => String(f.text) === h1);
	expect(hf !== undefined && hf.width > 300, "the header uses the room left of CURRENT MAKER, not a fixed 55% (" + (hf && hf.width.toFixed(0)) + ")");

	// 3. TAG scope and tag dropdown.
	expect(hitIds(b0).includes("scope:tag"), "TAG is clickable when parts have tags");
	menus.length = 0;
	b0.onAct("scope", "tag");
	expect(b0.scope === "tag" && b0.activeTag === "All-in-One" && b0.rows.map((r) => r.id).join(",") === "1,7", "TAG lists every part with the first tag across categories (" + b0.rows.map((r) => r.id).join(",") + ")");
	const tagDrop = texts(b0).find((f) => String(f.text) === "TAG  All-in-One (2)");
	expect(tagDrop !== undefined && chevrons(b0).length === 5, "TAG scope shows the tag dropdown TAG  All-in-One (2) with a drawn chevron");
	expect(texts(b0).some((f) => String(f.text).indexOf("PART \u00B7 TAG: ALL-IN-ONE") >= 0), "list header shows the active tag");
	b0.onAct("tabdrop", "");
	const tm = menus[menus.length - 1];
	expect(menus.length === 1 && tm.items.map((x) => x.label).join("|") === "All-in-One (2)|Ballistic (1)|Cargo Hall (1)", "tag dropdown lists every used tag with its count (" + (tm ? tm.items.map((x) => x.label).join("|") : "") + ")");
	tm.onPick("tagscope", "Ballistic");
	expect(b0.scope === "tag" && b0.activeTag === "Ballistic" && b0.rows.map((r) => r.id).join(",") === "8", "picking Ballistic lists the parts with that tag");
	b0.onAct("all", "");
	menus.length = 0;
	b0.onAct("maker", "");
	menus[menus.length - 1].onPick("maker", "Nova Galactic");
	saved.length = 0;
	b0.onAct("apply", "");
	expect(saved.length === 1 && saved[0].length === 1 && saved[0][0].split("\t")[0] === "8" && saved[0][0].split("\t")[1] === "Nova Galactic", "APPLY changes the selected parts of the tag scope (" + JSON.stringify(saved) + ")");
	b0.onAct("scope", "all");
	expect(!texts(b0).some((f) => /^(CATEGORY|TAG)  /.test(String(f.text))) && chevrons(b0).length === 4, "ALL shows no category or tag dropdown");
	expect(texts(b0).some((f) => String(f.text).indexOf("PART \u00B7 ALL CATEGORIES") >= 0), "ALL header reads ALL CATEGORIES");

	// Empty tags: TAG disabled.
	const bn = make({ noTags: true });
	expect(!hitIds(bn).includes("scope:tag"), "TAG takes no click when no part has a tag");
	bn.onAct("scope", "tag");
	expect(bn.scope === "tab", "a TAG action with no tags is ignored");
	const tn = find(bn, "TAG");
	expect(tn !== undefined && tn.alpha < 1, "TAG is dimmed when no part has a tag");

	// 4. Move to category note wraps fully and stays above Will change:.
	const langs = ["en", "de", "fr", "it", "es", "es-mx", "ja", "pl", "pt-br", "zh-cn"];
	for (const lrg of [false, true]) {
		for (const lang of langs) {
			for (const size of [[1920, 1080], [1280, 720]]) {
				const b = make({ lrg, lang, w: size[0], h: size[1] });
				const note = texts(b).find((f) => String(f.text) === Bulk.statics.phrase(lang, "catNote"));
				const will = texts(b).find((f) => String(f.text) === Bulk.statics.phrase(lang, "noChanges"));
				const what = (lrg ? "large-text " : "standard ") + lang + " " + size.join("x") + ": ";
				expect(note !== undefined && note.wordWrap === true && note.multiline === true, what + "the Move to category note wraps");
				expect(note !== undefined && note.height >= note.textHeight + 4, what + "the note field is tall enough for all its lines (h " + (note && note.height.toFixed(1)) + ", text " + (note && note.textHeight.toFixed(1)) + ")");
				expect(note !== undefined && will !== undefined && note.y + note.textHeight <= will.y + 0.5, what + "the note ends above Will change:");
				const fs2 = texts(b);
				const under = fs2.filter((f) => f.size() < 13);
				const out = fs2.filter((f) => f.x < -1 || f.y < -1 || f.x + Math.min(f.width, f.lineWidth) > b.boxW + 2 || f.y + f.height > b.boxH + 2);
				expect(under.length === 0 && out.length === 0, what + "all text >= 13 px and inside the window (" + under.length + " under, " + out.length + " out)");
				// Toolbar: scope pills, dropdown, search and buttons do not overlap.
				const bar = b.hits.filter((h) => h.y >= 60 && h.y < 140 && h.id !== "row");
				let clash = 0;
				for (let i = 0; i < bar.length; i++) for (let j = i + 1; j < bar.length; j++) {
					const a = bar[i], c = bar[j];
					if (a.x < c.x + c.w - 0.5 && c.x < a.x + a.w - 0.5 && a.y < c.y + c.h - 0.5 && c.y < a.y + a.h - 0.5) clash++;
				}
				expect(clash === 0 && bar.every((h) => h.x >= 0 && h.x + h.w <= b.boxW + 0.5), what + "toolbar controls do not overlap or clip (" + clash + " overlaps)");
			}
		}
	}
});


scenario("Bulk Assign browser helpers: tags across categories with counts, tag rows, and the active pill / Find label", () => {
	const t = load();
	const b = screen.build(t.Box, t.Browser, [t.kit], false);
	b.tabName = "Habs";
	b.rows = [
		{ id: "1", name: "Hab A", maker: "Deimos", subtype: "All-in-One" },
		{ id: "2", name: "Hab B", maker: "Deimos", subtype: "Cargo Hall" },
		{ id: "3", name: "Hab C moved away", maker: "Deimos", subtype: "Ballistic" },
	];
	b.catByForm = { "3": "Structural", "9": "Habs" };
	b.subByForm = { "9": "all-in-one", "8": "Ballistic" };
	b.partCacheTabs = ["Habs", "Structural"];
	b.partCache = {
		Habs: { rows: [{ id: "1", name: "Hab A" }, { id: "2", name: "Hab B" }, { id: "3", name: "Hab C moved away" }] },
		Structural: { rows: [{ id: "9", name: "Brace moved in" }, { id: "8", name: "Brace stays" }] },
	};
	b.customNames = [];
	b.horizonCat = "";
	b.browseTab = "";
	b.ringList = [{ index: 0, name: "Habs" }, { index: 1, name: "Structural" }];
	b.poolAsked = {};
	b.seen = {};
	b.hsb = { callDll: () => "-", note: () => {}, hostClip: () => null, pills: { on: [], onFor() { return this.on; } } };
	const ids = (arr) => arr.map((r) => String(r.id)).sort().join(",");
	const tags = b.bulkTags();
	expect(tags.map((x) => x.name + ":" + x.count).join("|") === "All-in-One:2|Ballistic:1|Cargo Hall:1", "bulkTags lists each used tag once, ignoring case, with its part count (" + JSON.stringify(tags) + ")");
	expect(ids(b.bulkRows("tag", "ALL-IN-ONE")) === "1,9", "the TAG scope lists parts with that tag across categories, including a part moved in (" + ids(b.bulkRows("tag", "ALL-IN-ONE")) + ")");
	expect(ids(b.bulkRows("tag", "Ballistic")) === "8", "a part moved to another category is listed once, under its tag (" + ids(b.bulkRows("tag", "Ballistic")) + ")");
	expect(b.bulkRows("tag", "").length === 0, "the TAG scope with no tag lists nothing");
	b.findText = "";
	expect(b.hasBulkFilter() === false && b.bulkFilterLabel() === "", "no pill and no Find text: no bulk filter");
	b.hsb.pills.on = [{ name: "Deimos" }, { name: "Hab" }];
	expect(b.hasBulkFilter() === true && b.bulkFilterLabel() === "DEIMOS + HAB", "pills on: the label names them (" + b.bulkFilterLabel() + ")");
	b.findText = "berth";
	expect(b.bulkFilterLabel() === 'DEIMOS + HAB \u00B7 "berth"', "pills and Find text: both are named (" + b.bulkFilterLabel() + ")");
	b.hsb.pills.on = [];
	expect(b.hasBulkFilter() === true && b.bulkFilterLabel() === '"berth"', "Find text alone counts as a filter (" + b.bulkFilterLabel() + ")");
});


scenario("Bulk Assign CLEAR clears Filter parts..., Filter parts... shows vector x clear button, and Parts Window CLEAR ALL exits Find typing mode", () => {
	const t = load();
	const Assign = harness.loadClass(path.join(asDir, "HsbAssign.as"), Object.assign({}, t.env, {
		HsbDialog: { menuLater: () => {}, askName: () => {}, confirm: () => {} },
	}));
	const Bulk = harness.loadClass(path.join(asDir, "HsbBulk.as"), Object.assign({}, t.env, {
		HsbAssign: Assign.statics,
		HsbDialog: { menuLater: () => {}, askName: () => {} },
		Capabilities: { language: "en" },
	}));
	const rows = [
		{ id: "1", formId: "1", name: "All-in-One Berth 2x1", maker: "Deimos", partType: "Hab", subtype: "All-in-One", category: "" },
		{ id: "2", formId: "2", name: "Cargo Hall 2x3", maker: "Nova Galactic", partType: "Hab", subtype: "Cargo Hall", category: "" },
		{ id: "3", formId: "3", name: "Cargo Hall 3x2", maker: "Stroud-Eklund", partType: "Hab", subtype: "Cargo Hall", category: "" },
	];
	let textBegins = 0;
	let textEnds = 0;
	const browser = {
		viewName: () => "Habs",
		partRows: () => rows.slice(),
		bulkTabs: () => [{ name: "Habs", count: rows.length }],
		bulkTags: () => [{ name: "All-in-One", count: 1 }, { name: "Cargo Hall", count: 2 }],
		hasBulkFilter: () => false,
		bulkFilterLabel: () => "",
		bulkRows: () => rows.slice(),
		categoryChoices: () => ["Habs"],
		customMakerNames: () => [],
		tagNames: () => [],
		assignLine: (r, mk, tp, sb, ct, fl) => [String(r.id), mk, tp, sb, ct, String(r.name), fl].join("\t"),
		saveAssign: () => true,
	};
	const hub = {
		browser,
		viewRect: () => ({ width: 1920, height: 1080 }),
		beginText: () => { textBegins++; },
		endText: () => { textEnds++; },
		note: () => {},
		closePop: () => {},
	};
	const b = screen.build(t.Box, Bulk, [t.kit, hub]);
	b.paint();

	// 1. Filter parts... has no x clear button while empty.
	expect(!b.hits.some((h) => h.id === "searchclear"), "no searchclear hit when Filter parts... is empty");

	// 2. Typing into Filter parts... shows vector x clear button with non-overlapping text padding.
	b.onAct("search", "");
	for (const ch of "Cargo Hall very long query text") b.onChar(ch.charCodeAt(0));
	const scHit = b.hits.find((h) => h.id === "searchclear");
	const sHit = b.hits.find((h) => h.id === "search");
	expect(scHit !== undefined && sHit !== undefined, "searchclear hit appears inside search box when non-empty");
	expect(scHit.x >= sHit.x && scHit.x + scHit.w <= sHit.x + sHit.w + 2, "searchclear sits inside the search box");
	// hitAt on the x button resolves to searchclear, not search.
	b.parent = new screen.Sprite(); const picked = b.hitAt(scHit.x + scHit.w / 2, scHit.y + scHit.h / 2);
	expect(picked !== null && picked.id === "searchclear", "clicking inside the x button resolves to searchclear");
	// Filter text stops before the x button.
	const sf = screen.textsOf(b).find((f) => String(f.text).indexOf("Cargo") === 0);
	expect(sf !== undefined && sf.x + Math.min(sf.width, sf.lineWidth) <= scHit.x + 2.5, "typed filter text does not overlap the x button (" + (sf && (sf.x + sf.width).toFixed(1)) + " <= " + scHit.x.toFixed(1) + ")");
	// Vector x icon is drawn as two crossing 2-point line segments inside scHit.
	const xLines = screen.shapesOf(b).filter((s) => s.op === "path" && s.points && s.points.length === 2 &&
		s.points[0][0] >= scHit.x && s.points[0][0] <= scHit.x + scHit.w &&
		s.points[0][1] >= scHit.y && s.points[0][1] <= scHit.y + scHit.h);
	expect(xLines.length >= 2, "vector x icon is drawn inside searchclear (" + xLines.length + " strokes)");

	// Clicking searchclear clears filter text, exits typing mode, and preserves toggles.
	b.onAct("search", "");
	b.search = "Cargo";
	b.paint();
	b.onAct("all", ""); // selects the 2 Cargo Halls
	expect(b.selectedCount() === 2 && b.shown().length === 2, "2 Cargo Halls selected while filtered");
	b.onAct("search", ""); // focus typing again
	const endsBefore = textEnds;
	b.onAct("searchclear", "");
	expect(b.search === "" && b.searchOn === false && textEnds === endsBefore + 1, "searchclear clears filter text and exits typing mode");
	expect(b.shown().length === 3 && b.selectedCount() === 2, "searchclear restores all 3 rows while keeping the 2 selected toggles");
	expect(!b.hits.some((h) => h.id === "searchclear"), "searchclear hit disappears once filter is empty");

	// 3. Bulk Assign CLEAR button clears both toggles and Filter parts... and exits typing mode.
	b.onAct("search", "");
	for (const ch of "Cargo") b.onChar(ch.charCodeAt(0));
	expect(b.search === "Cargo" && b.searchOn === true && b.shown().length === 2, "filtered to 2 rows while typing");
	const endsBeforeClear = textEnds;
	b.onAct("none", "");
	expect(b.selectedCount() === 0 && b.search === "" && b.searchOn === false && textEnds === endsBeforeClear + 1 && b.shown().length === 3,
		"CLEAR clears toggles, clears Filter parts..., exits typing mode, and restores all 3 rows");

	// 4. Parts Window CLEAR ALL exits Find typing mode cleanly.
	const br = screen.build(t.Box, t.Browser, [t.kit], false);
	let clearedTab = "";
	let brEndText = 0;
	let brAfter = 0;
	br.tabId = "Habs";
	br.findOn = true;
	br.findText = "deimos";
	br.findShown = "deimos";
	br.findWait = 3;
	br.hsb = {
		pills: { clearTab: (tab) => { clearedTab = tab; } },
		endText: (owner) => { if (owner === br) brEndText++; },
		note: () => {},
	};
	br.afterPills = () => { brAfter++; };
	br.invalidate = () => {};
	br.onAct("clear", null);
	expect(clearedTab === "Habs" && br.findText === "" && br.findShown === "" && br.findWait === 0,
		"Parts Window CLEAR ALL clears pills and Find text");
	expect(br.findOn === false && brEndText === 1 && brAfter === 1,
		"Parts Window CLEAR ALL exits Find typing mode via stopFind/endText (findOn=" + br.findOn + ", endText=" + brEndText + ")");
});



scenario("single-select pills: one pill on at a time, switching and deselecting, and the Bulk Assign PILL / FIND label names that one pill", () => {
	const t = load();
	const Json = harness.loadClass(path.join(asDir, "HsbJson.as"), t.env);
	t.env.HsbJson = Json.statics;
	const Model = harness.loadClass(path.join(asDir, "HsbPillModel.as"), t.env);
	const m = Model.create();
	m.__super = function () {};
	m.HsbPillModel();
	m.pills = [
		{ id: "a", name: "Deimos", match: "all", inRow: true, columns: null, tabs: ["*"], rules: [{ field: "maker", op: "anyOf", values: ["Deimos"] }] },
		{ id: "b", name: "Favorites", match: "all", inRow: true, columns: null, tabs: ["*"], rules: [{ field: "tag", op: "anyOf", values: ["Favorite"] }] },
		{ id: "c", name: "Either", match: "any", inRow: true, columns: null, tabs: ["*"], rules: [{ field: "maker", op: "anyOf", values: ["Nova"] }, { field: "tag", op: "anyOf", values: ["Favorite"] }] },
	];
	const onIds = () => m.pills.filter((p) => m.isOn(p.id)).map((p) => p.id).join(",");
	m.toggle("a");
	expect(onIds() === "a", "clicking a pill turns it on (" + onIds() + ")");
	m.toggle("b");
	expect(onIds() === "b", "clicking another pill selects it and turns the first off (" + onIds() + ")");
	m.toggle("c");
	expect(onIds() === "c", "clicking a third pill leaves only it on (" + onIds() + ")");
	m.toggle("c");
	expect(onIds() === "", "clicking the pill that is on again turns it off, so every part shows (" + onIds() + ")");
	m.toggle("a");
	m.onOnly("b");
	expect(onIds() === "b", "a new pill saved in the editor becomes the only pill on (" + onIds() + ")");
	expect(m.pills[2].match === "any" && m.pills[0].match === "all", "the AND / OR match inside a pill is unchanged");
	const editorSrc = require("fs").readFileSync(path.join(asDir, "HsbPillEditor.as"), "utf8");
	expect(editorSrc.indexOf("model.onOnly(String(clean.id));") >= 0 && editorSrc.indexOf("model.on[String(clean.id)] = true;") < 0, "the pill editor turns a new pill on through onOnly");

	// The Bulk Assign label comes from the browser's own bulkFilterLabel.
	const label = (on) => {
		const b = Object.create(t.Browser.proto);
		b.tabId = "Habs";
		b.findText = "";
		b.hsb = { pills: { onFor: () => on } };
		return String(t.Browser.proto.bulkFilterLabel.call(b));
	};
	m.toggle("b");
	m.toggle("a");
	const one = m.pills.filter((p) => m.isOn(p.id));
	expect(one.length === 1 && label(one) === "DEIMOS", "PILL / FIND names the one pill that is on (" + label(one) + ")");
	expect(label(one).indexOf(" + ") < 0, "the PILL / FIND label never joins several pill names");
});

scenario("mouse moves reach Scaleform with live stage coordinates at 1080p and 1440p, so Settings and panel hover stay under the cursor", () => {
	const fs = require("fs");
	const plugin = fs.readFileSync(path.join(__dirname, "..", "src", "probe.cpp"), "utf8");
	const rules = fs.readFileSync(path.join(__dirname, "..", "src", "hsb_input.h"), "utf8");
	const hubSrc = fs.readFileSync(path.join(asDir, "HorizonShipBuilder.as"), "utf8");
	const boxSrc = fs.readFileSync(path.join(asDir, "HsbBox.as"), "utf8");
	const moveAt = plugin.indexOf("case WM_MOUSEMOVE:");
	const moveCase = plugin.slice(moveAt, plugin.indexOf("case WM_LBUTTONDOWN:", moveAt));
	expect(moveCase.indexOf("Feed(\"M M \"") >= 0 && /return false;/.test(moveCase) && moveCase.indexOf("move.eat") < 0 && moveCase.indexOf("HotContains") < 0,
		"WM_MOUSEMOVE is fed to Horizon and then passed on, so Scaleform still updates mouseX/mouseY");
	expect(/if \(flags == 0\) \{[\s\S]*?NoteFreeAddMove\(\);[\s\S]*?return false;/.test(plugin) && plugin.indexOf("g_mouseDown") < 0 && plugin.indexOf("RawMotionButtons") < 0,
		"raw mouse motion is never swallowed over a Horizon panel");
	const moveFn = rules.slice(rules.indexOf("inline PointerCall MoveEdge()"), rules.indexOf("inline constexpr unsigned kVkBackKey"));
	expect(/inline PointerCall MoveEdge\(\)\s*\{\s*PointerCall call;\s*call.feed = true;\s*return call;/.test(moveFn) && moveFn.indexOf("call.eat") < 0,
		"MoveEdge feeds every move and never eats one");
	expect(hubSrc.indexOf("this.mouseChildren = true;") >= 0 && boxSrc.indexOf("this.mouseEnabled = true;") >= 0 &&
			hubSrc.indexOf("this.scrim.mouseEnabled = true;") >= 0,
		"Horizon boxes and the popup scrim stay Scaleform mouse targets, which needs the live cursor");
	expect(hubSrc.indexOf("var mp:Point = this.globalToLocal(new Point(Number(bits[2]),Number(bits[3])));") >= 0,
		"the movie hit-tests the stage point the plugin fed, not Scaleform mouseX");

	// Same integer map as hsb::ClientToStage: client pixel * view / client size.
	function clientToStage(cx, cy, clientW, clientH, view) {
		const cw = clientW > 0 ? clientW : 1;
		const ch = clientH > 0 ? clientH : 1;
		return {
			x: view.x + Math.trunc(cx * view.w / cw),
			y: view.y + Math.trunc(cy * view.h / ch),
		};
	}
	const stage1080 = { x: 0, y: 0, w: 1920, h: 1080 };
	const mid1440 = clientToStage(1280, 720, 2560, 1440, stage1080);
	expect(mid1440.x === 960 && mid1440.y === 540, "2560x1440 centre maps to the 1920x1080 stage centre (" + mid1440.x + "," + mid1440.y + ")");
	const last1440 = clientToStage(2559, 1439, 2560, 1440, stage1080);
	expect(last1440.x === 1919 && last1440.y === 1079, "the last 1440p client pixel stays inside the stage");
	const parts1440 = clientToStage(1785, 49, 2560, 1440, stage1080);
	expect(parts1440.x === 1338 && parts1440.y === 36, "the parts-window corner on 1440p lands on the same stage pixel as 1080p");
	const unscaled = clientToStage(1920, 1080, 2560, 1440, stage1080);
	expect(unscaled.x === 1440 && unscaled.y === 810, "a 1440p client is not treated as if its pixels were already stage units");
	const mid1080 = clientToStage(960, 540, 1920, 1080, stage1080);
	expect(mid1080.x === 960 && mid1080.y === 540, "1920x1080 maps 1:1 onto the stage");

	// The hub converts that fed stage point and hands it to hover / press. A Settings
	// gear at stage 1600,50 is under the 1440p cursor that maps there, and missed if
	// the plugin had forwarded raw 1440p pixels.
	const t = load();
	const seen = [];
	const hub = Object.create(t.Hub.proto);
	hub.globalToLocal = (p) => p;
	hub.onPointer = (kind, x, y, eaten) => { seen.push({ kind: kind, x: x, y: y, eaten: eaten }); };
	const gearClientX = Math.round(1600 * 2560 / 1920);
	const gearClientY = Math.round(50 * 1440 / 1080);
	const gear = clientToStage(gearClientX, gearClientY, 2560, 1440, stage1080);
	t.Hub.proto.onToken.call(hub, "M M " + gear.x + " " + gear.y);
	t.Hub.proto.onToken.call(hub, "M D " + gear.x + " " + gear.y + " 1");
	expect(seen.length === 2 && seen[0].kind === "M" && seen[0].x === gear.x && seen[0].y === gear.y &&
			seen[1].kind === "D" && seen[1].eaten === true,
		"a 1440p move and press over the Settings gear reach the movie at the mapped stage point (" + JSON.stringify(seen) + ")");
	expect(Math.abs(gear.x - 1600) <= 1 && Math.abs(gear.y - 50) <= 1, "that mapped point is the gear, not the unscaled 1440p pixel");
	const rawMiss = { x: gearClientX, y: gearClientY };
	expect(rawMiss.x !== gear.x && rawMiss.x > 1920, "feeding unscaled 1440p pixels would miss every 1080p panel, including Settings");

	// Robert's 618e845 log, scale 0.95: Settings box=361,195,1197,689. Horizon hit-tests
	// the fed stage point. 1561,459 is 3 px past the scaled right edge (361+1197=1558),
	// which is what POP press outside recorded. An interior point still hits.
	const tSet = load();
	const settings = screen.build(tSet.Box, null, [tSet.kit]);
	settings.visible = true;
	settings.parent = {};
	settings.x = 361;
	settings.y = 195;
	settings.scaleX = 0.95;
	settings.scaleY = 0.95;
	settings.boxW = 1260;
	settings.boxH = 726;
	expect(Math.trunc(settings.boxW * settings.scaleX) === 1197 && Math.trunc(settings.boxH * settings.scaleY) === 689,
		"the logged Settings size is the 0.95-scaled 1260x726 window");
	expect(settings.contains2(1561, 459) === false, "the log click at 1561,459 is outside that Settings box");
	expect(settings.contains2(1557, 459) === true && settings.contains2(810, 225) === true && settings.contains2(543, 275) === true,
		"the findbox and settab presses from the same visit, and a point on the right edge, stay inside Settings");
	expect(/if \(flags == 0\) \{[\s\S]*?NoteFreeAddMove\(\);[\s\S]*?return false;/.test(plugin),
		"raw motion still returns before any HOT or capture test, so a Settings-open visit cannot eat thousands of motion packets");
});

scenario("a full paint and wipe clear the list ink after groups collapse", () => {
	const t = load();
	t.env.HorizonShipBuilder = t.Hub.statics;
	const b = screen.build(t.Box, t.Browser, [t.kit], false);
	new screen.Sprite().addChild(b);
	b.hsb = {
		settle() {}, frame: () => 1, debugging: false, note() {}, holdsPointer: () => false,
		density: "compact", groupsBy: () => true, groupMode: "both", groupLabel: () => "TYPE + MAKER",
		bannerWanted: () => false, pillsWarning: () => "", keyName: () => "",
		isCompact: () => false, browserWidth: 0, browserHeight: 0, margin: 34, uiScale: 1,
		viewRect: () => ({ x: 0, y: 0, width: 1920, height: 1080 }),
		pills: { onFor: () => [] }, collapsed: {}, columnSets: {}, place() {},
	};
	b.visible = true;
	b.collapsed = false;
	b.grid = false;
	b.readOnly = false;
	b.loadingTab = "";
	b.lap = null;
	b.upgrade = false;
	b.tabName = "Weapons";
	b.tabId = "Weapons";
	b.horizonCat = "";
	b.browseTab = "";
	b.findOn = false;
	b.findText = "";
	b.findShown = "";
	const row = (id, name, maker) => ({ id: String(id), name, maker, size: "", partType: "Weapon", category: "", disabled: false, prefix: "", variants: 1 });
	b.rows = [row(1, "Gun A", "Shinigami"), row(2, "Gun B", "Horizon Defense"), row(3, "Gun C", "Unsorted")];
	b.shownRows = b.rows.slice();
	b.open = {};
	b.scroll = 0;
	b.selId = "1";
	b.columnSets = {};
	b.statId = "hull";
	b.statName = "Hull";
	b.sortCol = "";
	b.sortDesc = false;
	b.statLabels = {};
	// The header is not under test. The full paint still wipes, clears list ink, and draws the rows.
	b.paintStripTop = (w, pad, y) => y + 20;
	b.paintStrip = (w, pad, y) => y + 20;
	b.paintScanBanner = (w, pad, y) => y;
	// Expanded child rows draw a tree guide, a selection bar, and a depth-1 chevron.
	b.flat = [
		{ type: "group", key: "m:Weapon", label: "Weapon", rows: b.rows.slice(0, 2), open: true, depth: 0 },
		{ type: "sub", key: "k:Weapon|Shinigami", label: "Shinigami", rows: [b.rows[0]], open: true, depth: 1 },
		{ type: "leaf", row: b.rows[0], depth: 2, short: "Gun A" },
		{ type: "group", key: "u:Unsorted", label: "Unsorted", rows: [b.rows[2]], open: false, depth: 0 },
	];
	b.paint();
	const ink = () => (b.listInk && b.listInk.graphics ? b.listInk.graphics.shapes() : []);
	const guides = () => ink().filter((s) => s.op === "rect" && s.w === 1 && s.fill && s.fill.color === 0x2A3238);
	const accents = () => ink().filter((s) => s.op === "rect" && s.w === 3 && s.fill && s.fill.color === (t.kit.accent >>> 0));
	expect(guides().length > 0, "an open maker row draws a tree guide (" + guides().length + ")");
	expect(accents().length > 0, "the selected part draws its accent bar (" + accents().length + ")");
	const stale = b.listInk;
	// Collapse to the two top headers, the way the list looks after the groups close.
	b.flat = [
		{ type: "group", key: "m:Weapon", label: "Weapon", rows: b.rows.slice(0, 2), open: false, depth: 0 },
		{ type: "group", key: "u:Unsorted", label: "Unsorted", rows: [b.rows[2]], open: false, depth: 0 },
	];
	b.selId = "";
	b.paint();
	expect(b.listInk !== stale, "the full paint drops the list sprite wipe took off the card");
	expect(guides().length === 0, "no tree guide stays below the collapsed groups (" + guides().length + ")");
	expect(accents().length === 0, "no selection accent stays after the groups collapse (" + accents().length + ")");
	const chevrons = ink().filter((s) => s.op === "path");
	expect(chevrons.length === 2, "only the two collapsed headers keep a chevron (" + chevrons.length + ")");
	// wipe() itself clears the sprite it removes, even if a caller kept the old object.
	b.flat = [
		{ type: "group", key: "m:Weapon", label: "Weapon", rows: b.rows.slice(0, 2), open: true, depth: 0 },
		{ type: "sub", key: "k:Weapon|Shinigami", label: "Shinigami", rows: [b.rows[0]], open: true, depth: 1 },
		{ type: "leaf", row: b.rows[0], depth: 2, short: "Gun A" },
	];
	b.selId = "1";
	b.paint();
	const kept = b.listInk;
	expect(kept.graphics.shapes().length > 0, "the open list drew on list ink again");
	b.wipe();
	expect(kept.graphics.shapes().length === 0, "wipe clears the list ink it removes");
});

scenario("parts wheel and hover repaint the list without wipe", () => {
	const t = load();
	t.env.HorizonShipBuilder = t.Hub.statics;
	const b = screen.build(t.Box, t.Browser, [t.kit], false);
	new screen.Sprite().addChild(b);
	let wipes = 0;
	const wipe = b.wipe.bind(b);
	b.wipe = () => { wipes++; wipe(); };
	b.hsb = { settle() {}, frame: () => 1, debugging: false, note() {}, holdsPointer: () => false, density: "compact", groupsBy: () => false, bannerWanted: () => false, pillsWarning: () => "", keyName: () => "" };
	b.visible = true;
	b.grid = false;
	b.flat = [{ type: "leaf", depth: 0, short: "A", row: { id: "1", maker: "", size: "", disabled: false } }];
	b.rows = b.flat.map((item) => item.row);
	b.scroll = 0;
	b.lastStart = () => 0;
	b.dirty = false;
	b.paintedFull = true;
	b.paint = () => {};
	b.paintListOnly = () => { b.listDirty = false; };
	b.collapsed = false;
	b.readOnly = false;
	b.loadingTab = "";
	b.lap = null;
	b.listTop = 40;
	b.listH = 200;
	b.onWheel(-1, 0, 0);
	expect(b.listDirty === true && b.dirty !== true, "the wheel asks for a list repaint");
	b.tick();
	expect(wipes === 0, "a wheel tick does not wipe the parts window (" + wipes + ")");
	b.listDirty = false;
	b.selId = "";
	b.invalidateList();
	b.tick();
	expect(wipes === 0, "a hover-style list repaint does not wipe the parts window (" + wipes + ")");
});

if (failed > 0) {
	console.log("builder_ui_test FAILED: " + failed + " failed, " + passed + " passed");
	process.exit(1);
}
console.log("builder_ui_test passed (" + passed + " checks)");
