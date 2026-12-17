// Purpose: small read-only sfnt reader for the font tests: table directory,
// name records (all platforms), hhea, OS/2 vertical metrics, and head.
// Never loaded at HUD runtime. Author: Moragar. Last modified: 2026-12-15.
"use strict";

function tables(buf) {
	const n = buf.readUInt16BE(4);
	const out = {};
	for (let i = 0; i < n; i++) {
		const rec = 12 + i * 16;
		out[buf.toString("latin1", rec, rec + 4)] = { off: buf.readUInt32BE(rec + 8), len: buf.readUInt32BE(rec + 12) };
	}
	return out;
}

function names(buf) {
	const t = tables(buf).name;
	if (!t) throw new Error("no name table");
	const base = t.off;
	const count = buf.readUInt16BE(base + 2);
	const strOff = base + buf.readUInt16BE(base + 4);
	const out = [];
	for (let i = 0; i < count; i++) {
		const r = base + 6 + i * 12;
		const platform = buf.readUInt16BE(r);
		const encoding = buf.readUInt16BE(r + 2);
		const language = buf.readUInt16BE(r + 4);
		const nameID = buf.readUInt16BE(r + 6);
		const len = buf.readUInt16BE(r + 8);
		const off = strOff + buf.readUInt16BE(r + 10);
		let text;
		if (platform === 3 || platform === 0) {
			const b = Buffer.from(buf.slice(off, off + len));
			b.swap16();
			text = b.toString("utf16le");
		} else {
			text = buf.toString("latin1", off, off + len);
		}
		out.push({ platform, encoding, language, nameID, text });
	}
	return out;
}

function metrics(buf) {
	const t = tables(buf);
	const h = t.hhea.off, o = t["OS/2"].off, hd = t.head.off;
	return {
		upm: buf.readUInt16BE(hd + 18),
		hheaAscent: buf.readInt16BE(h + 4),
		hheaDescent: buf.readInt16BE(h + 6),
		hheaLineGap: buf.readInt16BE(h + 8),
		os2Version: buf.readUInt16BE(o),
		fsSelection: buf.readUInt16BE(o + 62),
		typoAscent: buf.readInt16BE(o + 68),
		typoDescent: buf.readInt16BE(o + 70),
		typoLineGap: buf.readInt16BE(o + 72),
		winAscent: buf.readUInt16BE(o + 74),
		winDescent: buf.readUInt16BE(o + 76),
		vendor: buf.toString("latin1", o + 58, o + 62),
	};
}

module.exports = { tables, names, metrics };
