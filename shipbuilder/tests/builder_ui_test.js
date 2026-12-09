// Purpose: layout and input tests for the ship builder's panels. They run the movie's own
//    drawing code (HsbKit.as, HsbBox.as, HsbColumns.as, HsbColors.as, the key names of
//    HorizonShipBuilder.as and the list header of HsbBrowser.as) under Node on a stand-in
//    screen, and look at what was drawn and which controls were recorded.
// What is proven (each fails on the build the owner tested, e7203ef, and passes now):
//    1. a key hint always shows the bound key: an arrow key, a D-pad direction and a
//       PlayStation button are drawn as shapes, and no text field ever gets a character
//       the label face lacks or a one-letter code of the game's glyph font;
//    3. the key labels of the Colors preview buttons sit inside their buttons;
// Inputs: HSB_AS_DIR, the folder with the .as files (default: ../actionscript), so the
//    same test can be pointed at another revision's sources.
// Run: node shipbuilder/tests/builder_ui_test.js
// Dependencies: lib/as_harness.js, lib/as_screen.js. Text is measured by a fixed rule
//    there, so these are layout rules, not pixel positions in the game.
// Author: Moragar. Last modified: 2026-12-09.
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
		},
	});
	const Kit = harness.loadClass(path.join(asDir, "HsbKit.as"), env);
	const Box = harness.loadClass(path.join(asDir, "HsbBox.as"), env);
	const Hub = harness.loadClass(path.join(asDir, "HorizonShipBuilder.as"), env);
	const Browser = harness.loadClass(path.join(asDir, "HsbBrowser.as"), env);
	const Columns = harness.loadClass(path.join(asDir, "HsbColumns.as"), env);
	const Colors = harness.loadClass(path.join(asDir, "HsbColors.as"), env);
	const kit = Kit.create();
	return { env, Kit, Box, Hub, Browser, Columns, Colors, kit };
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

console.log("");
if (failed > 0) {
	console.log("builder_ui_test FAILED: " + failed + " failed, " + passed + " passed");
	process.exit(1);
}
console.log("builder_ui_test passed (" + passed + " checks)");
