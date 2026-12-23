// Purpose: read DefineFont3 code tables from a packed fonts_horizon.swf.
// Used by tests/lib/font_cover.js so coverage matches SHIPPED glyphs, not
// source TTF cmaps. Never loaded at HUD runtime.
// Author: Moragar. Last modified: 2026-12-15.
"use strict";
const fs = require("fs");
const zlib = require("zlib");

const FAMILY_IDS = { Exo2: 1, Saira: 7, HorizonStellar: 10, Titillium: 13 };
// Families the next approved font pack adds as a new DefineFont3 (see
// tools/add_font_slot.js). Until that SWF exists the family has no packed codes,
// so the coverage rule hides it in every language. A SWF that has the id is
// read like any other family. build_font_coverage.js --check requires the id in
// a SWF the pack just wrote.
const PENDING_FAMILY_IDS = { HorizonAerospace: 16 };

function rectBytes(buf, off) {
	const nBits = buf[off] >> 3;
	return Math.ceil((5 + nBits * 4) / 8);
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
	throw new Error("bad SWF signature " + sig);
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

function parseFont3(data) {
	const id = data.readUInt16LE(0);
	const flags = data[2];
	const wideOffsets = (flags & 0x08) !== 0;
	const wideCodes = (flags & 0x04) !== 0;
	const nameLen = data[4];
	const name = data.toString("utf8", 5, 5 + nameLen);
	let o = 5 + nameLen;
	const num = data.readUInt16LE(o);
	o += 2;
	const offSize = wideOffsets ? 4 : 2;
	const offsetTableStart = o;
	for (let i = 0; i < num; i++) o += offSize;
	const codeTableOffset = wideOffsets ? data.readUInt32LE(o) : data.readUInt16LE(o);
	const codeOff = offsetTableStart + codeTableOffset;
	const codes = [];
	for (let i = 0; i < num; i++) {
		codes.push(wideCodes ? data.readUInt16LE(codeOff + i * 2) : data[codeOff + i]);
	}
	const hasLayout = (flags & 0x80) !== 0;
	let ascent = 0;
	const advances = [];
	let p = codeOff + num * (wideCodes ? 2 : 1);
	if (hasLayout && p + 6 + num * 2 <= data.length) {
		ascent = data.readInt16LE(p);
		p += 6;
		for (let i = 0; i < num; i++) {
			advances.push(data.readInt16LE(p));
			p += 2;
		}
	}
	return { id, name, flags, num, codes, ascent, advances };
}

function dumpSwf(swfPath) {
	const tags = parseTags(movieBody(fs.readFileSync(swfPath)));
	const fonts = [];
	for (const t of tags) {
		if (t.code === 75) fonts.push(parseFont3(t.data));
	}
	return fonts;
}

function familySets(fonts) {
	const out = {};
	for (const [fam, id] of Object.entries(FAMILY_IDS)) {
		const f = fonts.find((x) => x.id === id);
		if (!f) throw new Error("DefineFont3 id " + id + " (" + fam + ") missing");
		out[fam] = new Set(f.codes);
	}
	for (const [fam, id] of Object.entries(PENDING_FAMILY_IDS)) {
		const f = fonts.find((x) => x.id === id);
		out[fam] = new Set(f ? f.codes : []);
	}
	return out;
}

function missingPending(fonts) {
	const out = [];
	for (const [fam, id] of Object.entries(PENDING_FAMILY_IDS)) {
		if (!fonts.find((x) => x.id === id)) out.push(fam + " (DefineFont3 id " + id + ")");
	}
	return out;
}

function snapshotFromFonts(fonts) {
	const families = {};
	const meta = [];
	for (const [fam, id] of Object.entries(FAMILY_IDS)) {
		const f = fonts.find((x) => x.id === id);
		if (!f) throw new Error("DefineFont3 id " + id + " (" + fam + ") missing");
		const codes = f.codes.slice().sort((a, b) => a - b);
		families[fam] = codes;
		meta.push({ id: f.id, name: f.name, glyphs: f.num });
	}
	for (const [fam, id] of Object.entries(PENDING_FAMILY_IDS)) {
		const f = fonts.find((x) => x.id === id);
		families[fam] = f ? f.codes.slice().sort((a, b) => a - b) : [];
		meta.push(f ? { id: f.id, name: f.name, glyphs: f.num } : { id, name: null, glyphs: 0, pending: true });
	}
	return {
		generated_by: "tests/lib/swf_font.js",
		note: "DefineFont3 code tables from the packed fonts_horizon.swf Regular slots (ids 1/7/10/13, and 16 once the pack adds Horizon Aerospace). HUD coverage must use this, not source TTF cmaps. A family with an empty list is not in this SWF and is never offered.",
		families,
		meta
	};
}

function findSwf(root) {
	const path = require("path");
	const cands = [];
	if (process.env.HORIZON_FONT_SWF) cands.push(process.env.HORIZON_FONT_SWF);
	cands.push(path.join(root, "Interface", "HorizonUI", "fonts", "fonts_horizon.swf"));
	for (const p of cands) {
		if (p && fs.existsSync(p)) return p;
	}
	return null;
}

module.exports = {
	FAMILY_IDS, PENDING_FAMILY_IDS, dumpSwf, familySets, missingPending, snapshotFromFonts, findSwf, parseFont3
};
