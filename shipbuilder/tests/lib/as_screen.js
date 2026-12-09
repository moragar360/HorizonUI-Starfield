// Purpose: a stand-in for the Flash display classes, so a test can run the ship builder's
//    own drawing code (HsbKit, HsbBox and the panels built on them) under Node and look
//    at what it drew: which text went where, which shapes, which hit rectangles.
// Inputs: none. Outputs: screenEnv(), an environment for lib/as_harness.js with
//    TextField, TextFormat, Sprite, Dictionary, Point and GlobalFunc; and build(), which
//    makes one object of a class that extends HsbBox.
// How text is measured: there is no font here. A character is 0.55 of the text size
//    wide (plus the letter spacing) and a line is 1.2 of the size high. A test therefore
//    proves layout rules (a label stays inside its button, a list stops at the screen's
//    edge), not pixel positions in the game.
// Dependencies: lib/as_harness.js. No game, no Flash player.
// Author: Moragar. Last modified: 2026-12-09.
"use strict";

const harness = require("./as_harness.js");

const CHAR_WIDTH = 0.55;
const LINE_HEIGHT = 1.2;

// Records every drawing call. A shape is kept with the fill and the line style that
// were open (stroke is null for a filled shape with no line), and a path is kept as
// its points, so a test can ask what was drawn where and tell a line drawing from a fill.
class Graphics {
	constructor() { this.clear(); }
	clear() { this.ops = []; this.fillNow = null; this.path = null; this.stroke = null; }
	lineStyle(thickness, color) { this.endPath(); this.stroke = thickness === undefined ? null : { thickness, color: color >>> 0 }; }
	beginFill(color, alpha) { this.endPath(); this.fillNow = { color: color >>> 0, alpha: alpha === undefined ? 1 : alpha }; }
	endFill() { this.endPath(); this.fillNow = null; }
	endPath() {
		if (this.path !== null && this.path.length > 1) this.ops.push({ op: "path", points: this.path, fill: this.fillNow, stroke: this.stroke });
		this.path = null;
	}
	moveTo(x, y) { this.endPath(); this.path = [[x, y]]; }
	lineTo(x, y) { if (this.path === null) this.path = [[0, 0]]; this.path.push([x, y]); }
	curveTo(cx, cy, x, y) { if (this.path === null) this.path = [[0, 0]]; this.path.push([cx, cy], [x, y]); }
	drawRect(x, y, w, h) { this.ops.push({ op: "rect", x, y, w, h, fill: this.fillNow, stroke: this.stroke }); }
	drawRoundRect(x, y, w, h) { this.ops.push({ op: "rect", x, y, w, h, fill: this.fillNow, stroke: this.stroke, round: true }); }
	drawCircle(x, y, r) { this.ops.push({ op: "circle", x, y, r, fill: this.fillNow, stroke: this.stroke }); }
	drawEllipse(x, y, w, h) { this.ops.push({ op: "rect", x, y, w, h, fill: this.fillNow, stroke: this.stroke, round: true }); }
	// Every recorded shape, with any open path closed first.
	shapes() { this.endPath(); return this.ops; }
}

let nextId = 1;

class DisplayObject {
	constructor() {
		this.id = nextId++;
		this.x = 0;
		this.y = 0;
		this.scaleX = 1;
		this.scaleY = 1;
		this.visible = true;
		this.parent = null;
		this.name = "";
		this.mouseEnabled = true;
	}
	// A distinct key when a field is used as a Dictionary key.
	toString() { return "display" + this.id; }
}

class Sprite extends DisplayObject {
	constructor() {
		super();
		this.children = [];
		this.graphics = new Graphics();
		this.mouseChildren = true;
	}
	get numChildren() { return this.children.length; }
	addChild(child) {
		if (child.parent) child.parent.removeChild(child);
		this.children.push(child);
		child.parent = this;
		return child;
	}
	removeChild(child) {
		const at = this.children.indexOf(child);
		if (at >= 0) { this.children.splice(at, 1); child.parent = null; }
		return child;
	}
	removeChildAt(at) { return this.removeChild(this.children[at]); }
	getChildAt(at) { return this.children[at]; }
	contains(child) {
		let node = child;
		while (node) {
			if (node === this) return true;
			node = node.parent;
		}
		return false;
	}
}

class TextFormat {
	constructor(font, size, color) {
		this.font = font === undefined ? null : font;
		this.size = size === undefined ? null : size;
		this.color = color === undefined ? null : color;
		this.letterSpacing = null;
		this.align = null;
	}
}

class TextField extends DisplayObject {
	constructor() {
		super();
		this.text = "";
		this.width = 100;
		this.height = 100;
		this.multiline = false;
		this.wordWrap = false;
		this.selectable = true;
		this.embedFonts = false;
		this.textColor = 0;
		this.format = new TextFormat(null, 12, 0);
	}
	get defaultTextFormat() { return this.format; }
	set defaultTextFormat(fmt) { this.format = fmt; }
	setTextFormat(fmt) { this.format = fmt; }
	getTextFormat() { return this.format; }
	getLineMetrics() { return { ascent: this.size() * 0.95 }; }
	size() { return Number(this.format.size) > 0 ? Number(this.format.size) : 12; }
	// One line's width: the characters plus the spacing between them.
	get lineWidth() {
		const n = String(this.text).length;
		const spacing = Number(this.format.letterSpacing) > 0 ? Number(this.format.letterSpacing) : 0;
		return n * (this.size() * CHAR_WIDTH + spacing);
	}
	get textWidth() { return this.wordWrap && this.width > 0 ? Math.min(this.lineWidth, this.width) : this.lineWidth; }
	get textHeight() {
		const lines = this.wordWrap && this.width > 0 ? Math.max(1, Math.ceil(this.lineWidth / this.width)) : 1;
		return lines * this.size() * LINE_HEIGHT;
	}
}

class Point {
	constructor(x, y) { this.x = x || 0; this.y = y || 0; }
}

// Purpose: an environment with the display stand-ins and the game's key name table.
// Inputs: extra entries (stubs for classes a test does not load).
// Outputs: the environment for harness.loadClass.
function screenEnv(extra) {
	return harness.baseEnv(Object.assign({
		Graphics, Sprite, DisplayObject, TextField, TextFormat, Point,
		Dictionary: function () { return {}; },
		Bitmap: function () {},
		// The names the game's own table gives the arrow keys, and a few plain ones.
		GlobalFunc: {
			NameToTextMap: {
				PCUp: "\u2191", PCDown: "\u2193", PCLeft: "\u2190", PCRight: "\u2192",
				PCTab: "Tab", PCEnter: "Enter", PCEscape: "Esc", PCSpace: "Space", PCMouse1: "\uE000",
			},
			FormatNumberToString: (v) => String(v),
		},
		Math, Number, String, Boolean, Array, Object, isNaN, parseInt, parseFloat,
	}, extra || {}));
}

// Purpose: one object of a class that extends HsbBox, built the way Flash would: the
//    display object, then HsbBox's fields and constructor, then the class's own.
// Inputs: the loaded HsbBox class, the loaded class (or null for a plain box), and the
//    arguments of the class's constructor (ignored when construct is false, for a class
//    whose constructor needs the whole game; the test then sets the fields it uses).
// Outputs: the object. Its methods are the real ActionScript ones.
function build(Box, Class, args, construct) {
	const top = Class || Box;
	if (Class) Object.setPrototypeOf(Class.proto, Box.proto);
	Object.setPrototypeOf(Box.proto, Sprite.prototype);
	const obj = top.create();
	const base = Box.create();
	for (const key of Object.keys(base)) {
		if (!Object.prototype.hasOwnProperty.call(obj, key)) obj[key] = base[key];
	}
	const sprite = new Sprite();
	for (const key of Object.keys(sprite)) obj[key] = sprite[key];
	const boxConstructor = Box.proto.HsbBox;
	if (Class && construct !== false) {
		// "super(kit, name)" in the class's constructor runs HsbBox's constructor, whose
		// own "super()" is the display object's and has nothing left to do.
		obj.__super = function (kit, name) {
			this.__super = function () {};
			boxConstructor.call(this, kit, name);
		};
		Class.proto[Class.name].apply(obj, args || []);
	} else {
		obj.__super = function () {};
		boxConstructor.call(obj, (args || [])[0], Class ? Class.name : "HsbBox");
	}
	return obj;
}

// Every text field under a sprite, in drawing order.
function textsOf(sprite) {
	const out = [];
	for (const child of sprite.children || []) {
		if (child instanceof TextField) out.push(child);
		else out.push(...textsOf(child));
	}
	return out;
}

// Every shape drawn on a box: its card layer and its ink layer.
function shapesOf(box) {
	const out = box.graphics.shapes().slice();
	for (const child of box.children || []) {
		if (child instanceof Sprite) out.push(...shapesOf(child));
	}
	return out;
}

module.exports = { screenEnv, build, textsOf, shapesOf, Graphics, Sprite, TextField, TextFormat };
