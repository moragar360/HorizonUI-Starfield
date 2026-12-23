// Purpose: add the Horizon Aerospace slot (DefineFont3 id 16) to a FontLib
// SWF, so the pack's FFDec replace can fill it from HorizonAerospace TTF.
// The slot starts with one empty space glyph copied from Titillium Web
// Regular (id 13), the Aerospace vertical metrics, a DefineFontName with the
// CC0 credit, and three export names that all point at id 16 (one weight, so
// headers use the Regular outlines and nothing is faked bold).
// Existing tags are copied byte for byte. Running it again changes nothing.
// Inputs: path to an uncompressed FontLib SWF (required; the pack passes its
// work copy, never the committed SWF). Outputs: that file, rewritten in place.
// Dependencies: Node.js. Does not call FFDec and does not use a temp folder.
// Author: Moragar. Last modified: 2026-12-15.
"use strict";

const fs = require("fs");
const path = require("path");

const SLOT = {
	id: 16,
	name: "Horizon Aerospace Regular",
	copyright: "Horizon Aerospace. Based on Nasal by Raymond Larabie of Typodermic Fonts. Modified by Moragar for the Horizon UI project. CC0 1.0 Universal",
	exports: ["$Horizon_Font_Aerospace", "$Horizon_Font_Aerospace_Regular", "$Horizon_Font_Aerospace_Bold"],
	// HorizonAerospace.otf: 1000 units per em, ascent 999, descent 201, space 403.
	upm: 1000,
	ascent: 999,
	descent: 201,
	space: 403,
	template: 13,
};

function rectBytes(buf, off) {
	const nBits = buf[off] >> 3;
	return Math.ceil((5 + nBits * 4) / 8);
}

function readCString(buf, p) {
	const start = p;
	while (p < buf.length && buf[p] !== 0) p++;
	if (p >= buf.length) throw new Error("unterminated string");
	return { s: buf.toString("utf8", start, p), p: p + 1 };
}

function parseTags(raw) {
	if (raw.toString("ascii", 0, 3) !== "FWS") throw new Error("only an uncompressed FWS FontLib is rewritten");
	if (raw.readUInt32LE(4) !== raw.length) throw new Error("SWF length field does not match the file");
	const bodyOff = 8 + rectBytes(raw, 8) + 4;
	const body = raw.slice(bodyOff);
	const tags = [];
	let i = 0;
	while (i < body.length) {
		const rec = body.readUInt16LE(i);
		const code = rec >> 6;
		let len = rec & 0x3f;
		let header = 2;
		if (len === 0x3f) {
			len = body.readUInt32LE(i + 2);
			header = 6;
		}
		tags.push({ code, raw: Buffer.from(body.slice(i, i + header + len)), data: Buffer.from(body.slice(i + header, i + header + len)) });
		i += header + len;
		if (code === 0) break;
	}
	return { bodyOff, tags };
}

function encodeTag(code, data) {
	if (data.length < 0x3f) {
		const h = Buffer.alloc(2);
		h.writeUInt16LE((code << 6) | data.length, 0);
		return Buffer.concat([h, data]);
	}
	const h = Buffer.alloc(6);
	h.writeUInt16LE((code << 6) | 0x3f, 0);
	h.writeUInt32LE(data.length, 2);
	return Buffer.concat([h, data]);
}

// Returns the shape bytes of one code point in a DefineFont3 tag body.
function glyphShape(data, code) {
	const flags = data[2];
	const wideOffsets = (flags & 0x08) !== 0;
	const wideCodes = (flags & 0x04) !== 0;
	let p = 5 + data[4];
	const n = data.readUInt16LE(p);
	p += 2;
	const table = p;
	const offs = [];
	for (let k = 0; k < n; k++) {
		offs.push(wideOffsets ? data.readUInt32LE(p) : data.readUInt16LE(p));
		p += wideOffsets ? 4 : 2;
	}
	const codeOff = wideOffsets ? data.readUInt32LE(p) : data.readUInt16LE(p);
	const codes = table + codeOff;
	for (let k = 0; k < n; k++) {
		const c = wideCodes ? data.readUInt16LE(codes + k * 2) : data[codes + k];
		if (c !== code) continue;
		const end = k + 1 < n ? offs[k + 1] : codeOff;
		return { lang: data[3], shape: data.slice(table + offs[k], table + end) };
	}
	throw new Error("template font has no glyph for code " + code);
}

function buildFont3(spec, shape, lang) {
	const name = Buffer.from(spec.name, "utf8");
	const unit = 1024 * 20 / spec.upm;
	const head = Buffer.alloc(5);
	head.writeUInt16LE(spec.id, 0);
	head[2] = 0x84; // HasLayout, WideCodes; one weight, so no Bold or Italic flag
	head[3] = lang;
	head[4] = name.length;
	const glyphs = Buffer.alloc(6);
	glyphs.writeUInt16LE(1, 0); // NumGlyphs
	glyphs.writeUInt16LE(4, 2); // OffsetTable[0], from the table start
	glyphs.writeUInt16LE(4 + shape.length, 4); // CodeTableOffset
	const layout = Buffer.alloc(2 + 6 + 2 + 1 + 2);
	layout.writeUInt16LE(32, 0); // code table: space
	layout.writeInt16LE(Math.round(spec.ascent * unit), 2);
	layout.writeInt16LE(Math.round(spec.descent * unit), 4);
	layout.writeInt16LE(0, 6); // leading
	layout.writeInt16LE(Math.round(spec.space * unit), 8);
	layout[10] = 0; // empty bounds RECT (Nbits 0)
	layout.writeUInt16LE(0, 11); // KerningCount
	return Buffer.concat([head, name, glyphs, shape, layout]);
}

function exportsOf(data) {
	const count = data.readUInt16LE(0);
	let p = 2;
	const list = [];
	for (let k = 0; k < count; k++) {
		const id = data.readUInt16LE(p);
		const nm = readCString(data, p + 2);
		list.push({ id, name: nm.s });
		p = nm.p;
	}
	if (p !== data.length) throw new Error("export table did not end on the tag");
	return list;
}

function encodeExports(list) {
	const parts = [Buffer.alloc(2)];
	parts[0].writeUInt16LE(list.length, 0);
	for (const e of list) {
		const idb = Buffer.alloc(2);
		idb.writeUInt16LE(e.id, 0);
		parts.push(idb, Buffer.from(e.name + "\0", "utf8"));
	}
	return Buffer.concat(parts);
}

function addSlot(raw, spec) {
	spec = spec || SLOT;
	const parsed = parseTags(raw);
	const tags = parsed.tags;
	const fontIds = tags.filter((t) => t.code === 75).map((t) => t.data.readUInt16LE(0));
	const exportIdx = tags.findIndex((t) => t.code === 56);
	if (exportIdx < 0) throw new Error("no ExportAssets tag");
	let list = exportsOf(tags[exportIdx].data);
	for (const e of list) {
		if (spec.exports.includes(e.name) && e.id !== spec.id) throw new Error(e.name + " already exported by id " + e.id);
	}
	const out = [];
	let changed = false;
	if (!fontIds.includes(spec.id)) {
		const tpl = tags.find((t) => t.code === 75 && t.data.readUInt16LE(0) === spec.template);
		if (!tpl) throw new Error("template font id " + spec.template + " missing");
		const g = glyphShape(tpl.data, 32);
		// insert after the last DefineFont3 / DefineFontName pair, before ExportAssets
		let at = -1;
		tags.forEach((t, k) => { if ((t.code === 75 || t.code === 88) && k < exportIdx) at = k; });
		for (let k = 0; k < tags.length; k++) {
			out.push(tags[k]);
			if (k === at) {
				out.push({ code: 75, data: buildFont3(spec, g.shape, g.lang) });
				const idb = Buffer.alloc(2);
				idb.writeUInt16LE(spec.id, 0);
				out.push({ code: 88, data: Buffer.concat([idb, Buffer.from(spec.name + "\0" + spec.copyright + "\0", "utf8")]) });
			}
		}
		changed = true;
	} else {
		out.push(...tags);
	}
	const exp = out.find((t) => t.code === 56);
	list = exportsOf(exp.data);
	for (const nm of spec.exports) {
		if (!list.some((e) => e.name === nm)) { list.push({ id: spec.id, name: nm }); changed = true; }
	}
	if (!changed) return { changed: false, buf: raw };
	const expAt = out.indexOf(exp);
	out[expAt] = { code: 56, data: encodeExports(list) };
	const body = Buffer.concat(out.map((t) => (t.raw && t.code !== 56 ? t.raw : encodeTag(t.code, t.data))));
	const buf = Buffer.alloc(parsed.bodyOff + body.length);
	raw.copy(buf, 0, 0, parsed.bodyOff);
	body.copy(buf, parsed.bodyOff);
	buf.writeUInt32LE(buf.length, 4);
	return { changed: true, buf };
}

function main(argv) {
	if (!argv[2]) {
		console.error("usage: node add_font_slot.js <work copy of fonts_horizon.swf>");
		process.exit(2);
	}
	const swfPath = path.resolve(argv[2]);
	const raw = fs.readFileSync(swfPath);
	const res = addSlot(raw, SLOT);
	if (!res.changed) {
		console.log("slot " + SLOT.id + " already present; unchanged");
		return;
	}
	fs.writeFileSync(swfPath, res.buf);
	console.log("added slot " + SLOT.id + " " + SLOT.name + "; bytes " + raw.length + " -> " + res.buf.length);
}

module.exports = { SLOT, addSlot, parseTags, exportsOf };

if (require.main === module) main(process.argv);
