// Purpose: inspect compiled ABC instance traits in a packed SWF/GFX (not
// decompiled source). Fails if any class has both a Slot/Const and a
// Method/Getter/Setter of the same name — the HUD wipe where var hzDot
// shadowed function hzDot. Pack mode checks every class in the HUD and menu
// movies the pack just wrote.
// Inputs: one movie path, or --dir <folder of packed movies>.
// Outputs: JSON report on stdout; exit 1 on any collision or a missing movie.
// Does not decompile. Does not modify the movie.
// Author: Moragar. Last modified: 2026-12-27.
"use strict";
const fs = require("fs");
const zlib = require("zlib");

const KIND = { 0: "slot", 1: "method", 2: "getter", 3: "setter", 4: "class", 5: "function", 6: "const" };
const SLOT = { slot: 1, const: 1 };
const METH = { method: 1, getter: 1, setter: 1, function: 1 };

function rectBytes(buf, off) {
	const nBits = buf[off] >> 3;
	return Math.ceil((5 + nBits * 4) / 8);
}
function parseTags(body) {
	const tags = [];
	let i = 0;
	while (i < body.length) {
		if (i + 2 > body.length) break;
		const rec = body.readUInt16LE(i);
		i += 2;
		const code = rec >> 6;
		let len = rec & 0x3f;
		if (len === 0x3f) {
			len = body.readUInt32LE(i);
			i += 4;
		}
		tags.push({ code, data: Buffer.from(body.slice(i, i + len)) });
		i += len;
		if (code === 0) break;
	}
	return tags;
}
function movieBody(raw) {
	const sig = raw.toString("ascii", 0, 3);
	if (sig === "CWS" || sig === "CFX") {
		const unzip = zlib.unzipSync(raw.slice(8));
		return unzip.slice(rectBytes(unzip, 0) + 4);
	}
	if (sig === "FWS" || sig === "GFX") {
		return raw.slice(8 + rectBytes(raw, 8) + 4);
	}
	throw new Error("bad movie sig " + sig);
}

function Abc(buf) {
	this.b = buf;
	this.p = 0;
}
Abc.prototype.u8 = function () { return this.b[this.p++]; };
Abc.prototype.u30 = function () {
	let r = 0, s = 0;
	for (let i = 0; i < 5; i++) {
		const x = this.b[this.p++];
		r |= (x & 0x7f) << s;
		if (!(x & 0x80)) break;
		s += 7;
	}
	return r >>> 0;
};
Abc.prototype.s32 = function () {
	const u = this.u30();
	return (u & 1) ? -(u >> 1) - 0 : (u >> 1);
};
Abc.prototype.skip = function (n) { this.p += n; };
Abc.prototype.str = function (n) {
	const s = this.b.toString("utf8", this.p, this.p + n);
	this.p += n;
	return s;
};

function parseAbc(data) {
	const a = new Abc(data);
	a.u30(); a.u30(); // skip? no: minor/major are u16
}
function parseAbcFile(data) {
	const a = new Abc(data);
	const minor = a.b.readUInt16LE(a.p); a.p += 2;
	const major = a.b.readUInt16LE(a.p); a.p += 2;
	const intCount = a.u30();
	for (let i = 1; i < intCount; i++) a.s32();
	const uintCount = a.u30();
	for (let i = 1; i < uintCount; i++) a.u30();
	const doubleCount = a.u30();
	if (doubleCount > 1) a.skip((doubleCount - 1) * 8);
	const stringCount = a.u30();
	const strings = [""];
	for (let i = 1; i < stringCount; i++) strings.push(a.str(a.u30()));
	const nsCount = a.u30();
	const nss = [null];
	for (let i = 1; i < nsCount; i++) { a.u8(); nss.push(strings[a.u30()] || ""); }
	const nsSetCount = a.u30();
	for (let i = 1; i < nsSetCount; i++) {
		const c = a.u30();
		for (let j = 0; j < c; j++) a.u30();
	}
	const mnCount = a.u30();
	const names = [""];
	for (let i = 1; i < mnCount; i++) {
		const k = a.u8();
		if (k === 0x07 || k === 0x0d) { a.u30(); names.push(strings[a.u30()] || ""); }
		else if (k === 0x0f || k === 0x10) names.push(strings[a.u30()] || "");
		else if (k === 0x11 || k === 0x12) names.push("*");
		else if (k === 0x09 || k === 0x0e) { names.push(strings[a.u30()] || ""); a.u30(); }
		else if (k === 0x1b || k === 0x1c) { a.u30(); names.push("*"); }
		else if (k === 0x1d) {
			names.push(names[a.u30()] || "");
			const n = a.u30();
			for (let j = 0; j < n; j++) a.u30();
		} else {
			throw new Error("unknown multiname kind 0x" + k.toString(16) + " at " + (a.p - 1));
		}
	}

	function skipMethod() {
		const pc = a.u30();
		a.u30();
		for (let i = 0; i < pc; i++) a.u30();
		a.u30();
		const flags = a.u8();
		if (flags & 0x08) {
			const oc = a.u30();
			for (let i = 0; i < oc; i++) { a.u30(); a.u8(); }
		}
		if (flags & 0x80) for (let i = 0; i < pc; i++) a.u30();
	}
	function readTraits() {
		const n = a.u30();
		const out = [];
		for (let i = 0; i < n; i++) {
			const name = names[a.u30()] || "";
			const kindByte = a.u8();
			const kind = KIND[kindByte & 0x0f] || ("k" + (kindByte & 0x0f));
			if ((kindByte & 0x0f) === 0 || (kindByte & 0x0f) === 6) {
				a.u30(); a.u30();
				const vindex = a.u30();
				if (vindex) a.u8();
			} else if ((kindByte & 0x0f) === 1 || (kindByte & 0x0f) === 2 || (kindByte & 0x0f) === 3) {
				a.u30(); a.u30();
			} else if ((kindByte & 0x0f) === 4 || (kindByte & 0x0f) === 5) {
				a.u30(); a.u30();
			} else {
				throw new Error("unknown trait kind " + (kindByte & 0x0f));
			}
			if (kindByte & 0x40) {
				const mc = a.u30();
				for (let j = 0; j < mc; j++) a.u30();
			}
			out.push({ name, kind });
		}
		return out;
	}

	const methodCount = a.u30();
	for (let i = 0; i < methodCount; i++) skipMethod();
	const metaCount = a.u30();
	for (let i = 0; i < metaCount; i++) {
		a.u30();
		const ic = a.u30();
		for (let j = 0; j < ic; j++) { a.u30(); a.u30(); }
	}
	const classCount = a.u30();
	const classes = [];
	for (let i = 0; i < classCount; i++) {
		const name = names[a.u30()] || "";
		a.u30();
		const flags = a.u8();
		if (flags & 0x08) a.u30();
		const ic = a.u30();
		for (let j = 0; j < ic; j++) a.u30();
		a.u30();
		const traits = readTraits();
		classes.push({ name, traits });
	}
	for (let i = 0; i < classCount; i++) {
		a.u30();
		readTraits();
	}
	const scriptCount = a.u30();
	for (let i = 0; i < scriptCount; i++) {
		a.u30();
		readTraits();
	}
	return { minor, major, classes };
}

function abcFromDoAbc(tag) {
	if (tag.code === 72) return tag.data;
	if (tag.code !== 82) return null;
	let o = 4;
	while (o < tag.data.length && tag.data[o] !== 0) o++;
	return tag.data.slice(o + 1);
}

function collisionsOf(traits) {
	const slots = Object.create(null);
	const meths = Object.create(null);
	for (const t of traits) {
		if (SLOT[t.kind]) slots[t.name] = t.kind;
		if (METH[t.kind]) meths[t.name] = t.kind;
	}
	return Object.keys(slots).filter((n) => meths[n]).map((n) => ({ name: n, slot: slots[n], method: meths[n] }));
}

// Packed HUD and menu movies. hud:true checks the hzDot painter and trait collisions.
// hzMid was the old Horizon Stellar punctuation slot. It is gone, so the pack does not require it.
const PACK_MOVIES = [
	{ file: "hudmenu.gfx", className: "HUDMenu", hud: true },
	{ file: "hudmenu_lrg.gfx", className: "HUDMenu", hud: true },
	{ file: "favoritesmenu.swf", className: "FavoritesMenu", hud: false },
	{ file: "favoritesmenu_lrg.swf", className: "FavoritesMenu", hud: false },
	{ file: "monoclemenu.swf", className: "MonocleMenu", hud: false },
	{ file: "monoclemenu_lrg.swf", className: "MonocleMenu", hud: false },
	{ file: "hudmessagesmenu.gfx", className: "HUDMessagesMenu", hud: false },
	{ file: "hudmessagesmenu_lrg.gfx", className: "HUDMessagesMenu", hud: false },
	{ file: "dialoguemenu.swf", className: "DialogueMenu", hud: false },
	{ file: "dialoguemenu_lrg.swf", className: "DialogueMenu", hud: false },
	{ file: "scopemenu.swf", className: "ScopeMenu", hud: false },
	{ file: "scopemenu_lrg.swf", className: "ScopeMenu", hud: false },
	{ file: "missionmenu.swf", className: "MissionMenu", hud: false },
	{ file: "missionmenu_lrg.swf", className: "MissionMenu", hud: false },
	{ file: "shipcrewmenu.swf", className: "ShipCrewMenu", hud: false },
	{ file: "shipcrewmenu_lrg.swf", className: "ShipCrewMenu", hud: false },
	{ file: "shipcrewassignmenu.swf", className: "ShipCrewAssignMenu", hud: false },
	{ file: "shipcrewassignmenu_lrg.swf", className: "ShipCrewAssignMenu", hud: false }
];

function classesIn(file) {
	const tags = parseTags(movieBody(fs.readFileSync(file)));
	const classes = [];
	for (const t of tags) {
		const blob = abcFromDoAbc(t);
		if (!blob || blob.length < 4) continue;
		const abc = parseAbcFile(blob);
		classes.push.apply(classes, abc.classes);
	}
	return classes;
}

function reportClass(file, cls) {
	const slots = cls.traits.filter((t) => SLOT[t.kind]).map((t) => t.name);
	const meths = cls.traits.filter((t) => METH[t.kind]).map((t) => t.name);
	return {
		file: file,
		className: cls.name,
		slotCount: slots.length,
		methodCount: meths.length,
		hasHzMidSlot: slots.indexOf("hzMid") >= 0,
		hasHzDotSlot: slots.indexOf("hzDot") >= 0,
		hasHzDotMethod: meths.indexOf("hzDot") >= 0,
		collisions: collisionsOf(cls.traits)
	};
}

function checkMovie(file, wantClass, hud) {
	const classes = classesIn(file);
	const names = classes.map((c) => c.name);
	if (wantClass && names.indexOf(wantClass) < 0) {
		console.error("class " + wantClass + " not in " + file + " (" + names.join(", ") + ")");
		return 1;
	}
	let code = 0;
	let hits = 0;
	for (const cls of classes) {
		const report = reportClass(file, cls);
		if (!report.collisions.length) continue;
		hits += report.collisions.length;
		console.error(file + " " + cls.name + " ABC trait collision: " + report.collisions.map((c) => c.name + " " + c.slot + "/" + c.method).join(", "));
		code = 1;
	}
	if (hud) {
		const hudCls = classes.find((c) => c.name === "HUDMenu");
		const report = reportClass(file, hudCls);
		console.log(JSON.stringify(report));
		if (report.hasHzDotSlot) { console.error(file + " HUDMenu ABC still has slot hzDot"); code = 1; }
		if (!report.hasHzDotMethod) { console.error(file + " HUDMenu ABC missing method hzDot"); code = 1; }
	} else {
		console.log(JSON.stringify({ file: file, className: wantClass, classes: names.length, collisions: hits }));
	}
	return code;
}

const argv = process.argv.slice(2);
if (argv[0] === "--dir") {
	const dir = argv[1];
	if (!dir) {
		console.error("usage: node tools/dump_abc_traits.cjs --dir <packed-movie-dir>");
		process.exit(2);
	}
	let code = 0;
	for (const movie of PACK_MOVIES) {
		const file = require("path").join(dir, movie.file);
		if (!fs.existsSync(file)) {
			console.error("packed movie missing: " + movie.file);
			code = 1;
			continue;
		}
		if (checkMovie(file, movie.className, movie.hud)) code = 1;
	}
	process.exit(code);
}

const file = argv[0];
const wantClass = argv[1] || "HUDMenu";
const outPath = argv[2];
if (!file) {
	console.error("usage: node tools/dump_abc_traits.cjs <movie> [ClassName] [out.json]");
	console.error("       node tools/dump_abc_traits.cjs --dir <packed-movie-dir>");
	process.exit(2);
}
const classes = classesIn(file);
const cls = classes.find((c) => c.name === wantClass);
if (!cls) {
	console.error("class " + wantClass + " not in ABC (" + classes.map((c) => c.name).join(", ") + ")");
	process.exit(1);
}
const report = reportClass(file, cls);
const text = JSON.stringify(report, null, 2);
console.log(text);
if (outPath) fs.writeFileSync(outPath, text);
if (report.collisions.length) {
	console.error("ABC trait collision: " + report.collisions.map((c) => c.name).join(", "));
	process.exit(1);
}
if (wantClass === "HUDMenu") {
	if (report.hasHzDotSlot) { console.error("HUDMenu ABC still has slot hzDot"); process.exit(1); }
	if (!report.hasHzDotMethod) { console.error("HUDMenu ABC missing method hzDot"); process.exit(1); }
}
process.exit(0);
