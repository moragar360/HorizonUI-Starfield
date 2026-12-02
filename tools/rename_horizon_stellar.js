// Purpose: rename the modified Orbitron subset to Horizon Stellar inside
// fonts_horizon.swf, and correct the DefineFontName copyright on Saira,
// that subset, and Titillium Web. Glyph shape bytes, advances, and codes
// are copied unchanged. The script is safe to run again.
// Inputs: path to a FontLib SWF. Defaults to the repo fonts_horizon.swf.
// Outputs: the same file, rewritten in place. Prints a glyph-byte hash for
// each DefineFont3 before and after so a rename can be checked.
// Dependencies: Node.js. Does not call FFDec and does not use a temp folder.
// Author: Moragar. Last modified: 2026-12-02.
"use strict";

const fs = require("fs");
const path = require("path");
const crypto = require("crypto");

const SAIRA_COPY = "Copyright 2020 The Saira Project Authors (https://github.com/Omnibus-Type/Saira). SIL Open Font License 1.1";
const STELLAR_COPY = "Copyright 2018 The Orbitron Project Authors (https://github.com/theleagueof/orbitron), with Reserved Font Name: \"Orbitron\". SIL Open Font License 1.1";
const TITILLIUM_COPY = "Copyright (c) 2009-2011 by Accademia di Belle Arti di Urbino and students of MA course of Visual design. Some rights reserved. SIL Open Font License 1.1";
const WRONG_EXO = "Copyright 2013 The Exo 2 Project Authors (https://github.com/googlefonts/Exo-2.0). SIL Open Font License 1.1";

function rectBytes(buf, off) {
	const nBits = buf[off] >> 3;
	return Math.ceil((5 + nBits * 4) / 8);
}

function mapFontName(name) {
	if (name.startsWith("Orbitron ")) return "Horizon Stellar " + name.slice("Orbitron ".length);
	return name;
}

function sha(buf) {
	return crypto.createHash("sha256").update(buf).digest("hex");
}

function readCString(buf, p) {
	const start = p;
	while (p < buf.length && buf[p] !== 0) p++;
	return { s: buf.toString("utf8", start, p), p: p + 1 };
}

function parseTags(raw) {
	if (raw.toString("ascii", 0, 3) !== "FWS") throw new Error("only an uncompressed FWS FontLib is rewritten");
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
		tags.push({ code, data: Buffer.from(body.slice(i + header, i + header + len)) });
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

function font3Name(data) {
	const n = data[4];
	return data.toString("utf8", 5, 5 + n);
}

function glyphBytes(data) {
	return data.slice(5 + data[4]);
}

function rewriteFont3(data) {
	const name = font3Name(data);
	const next = mapFontName(name);
	if (next === name) return data;
	const nb = Buffer.from(next, "utf8");
	if (nb.length > 255) throw new Error("font name too long: " + next);
	const out = Buffer.alloc(5 + nb.length + (data.length - 5 - data[4]));
	data.copy(out, 0, 0, 4);
	out[4] = nb.length;
	nb.copy(out, 5);
	data.copy(out, 5 + nb.length, 5 + data[4]);
	return out;
}

function rewriteFontInfo(data) {
	const name = readCString(data, 2);
	const copy = readCString(data, name.p);
	const newName = mapFontName(name.s);
	let newCopy = copy.s;
	if (newCopy === WRONG_EXO) {
		if (newName.startsWith("Saira ")) newCopy = SAIRA_COPY;
		else if (newName.startsWith("Horizon Stellar ")) newCopy = STELLAR_COPY;
		else if (newName.startsWith("Titillium Web ")) newCopy = TITILLIUM_COPY;
	}
	if (newName === name.s && newCopy === copy.s) return data;
	return Buffer.concat([data.slice(0, 2), Buffer.from(newName + "\0" + newCopy + "\0", "utf8")]);
}

function rewriteExports(data) {
	const count = data.readUInt16LE(0);
	let p = 2;
	const parts = [data.slice(0, 2)];
	let changed = false;
	for (let k = 0; k < count; k++) {
		const id = data.readUInt16LE(p);
		p += 2;
		const name = readCString(data, p);
		p = name.p;
		const next = name.s.replace(/\$Horizon_Font_Orbitron/g, "$Horizon_Font_Stellar");
		if (next !== name.s) changed = true;
		const idb = Buffer.alloc(2);
		idb.writeUInt16LE(id, 0);
		parts.push(idb, Buffer.from(next + "\0", "utf8"));
	}
	if (p !== data.length) throw new Error("export table did not end on the tag");
	return changed ? Buffer.concat(parts) : data;
}

function main(argv) {
	const swfPath = path.resolve(argv[2] || path.join(__dirname, "..", "Interface", "HorizonUI", "fonts", "fonts_horizon.swf"));
	const raw = fs.readFileSync(swfPath);
	const parsed = parseTags(raw);
	const before = new Map();
	for (const tag of parsed.tags) {
		if (tag.code !== 75) continue;
		before.set(tag.data.readUInt16LE(0), sha(glyphBytes(tag.data)));
	}
	const tags = parsed.tags.map((tag) => {
		if (tag.code === 75) return { code: 75, data: rewriteFont3(tag.data) };
		if (tag.code === 88) return { code: 88, data: rewriteFontInfo(tag.data) };
		if (tag.code === 56) return { code: 56, data: rewriteExports(tag.data) };
		return tag;
	});
	let mismatch = 0;
	for (const tag of tags) {
		if (tag.code !== 75) continue;
		const id = tag.data.readUInt16LE(0);
		const after = sha(glyphBytes(tag.data));
		const same = before.get(id) === after;
		if (!same) mismatch++;
		console.log("glyph " + id + " " + font3Name(tag.data) + " " + (same ? "unchanged" : "CHANGED") + " " + after);
	}
	if (mismatch) {
		console.error("glyph bytes changed; the SWF was not written");
		process.exit(1);
	}
	const body = Buffer.concat(tags.map((tag) => encodeTag(tag.code, tag.data)));
	const out = Buffer.alloc(parsed.bodyOff + body.length);
	raw.copy(out, 0, 0, parsed.bodyOff);
	body.copy(out, parsed.bodyOff);
	out.writeUInt32LE(out.length, 4);
	fs.writeFileSync(swfPath, out);
	console.log("wrote " + swfPath + " bytes " + raw.length + " -> " + out.length);
}

if (require.main === module) main(process.argv);
