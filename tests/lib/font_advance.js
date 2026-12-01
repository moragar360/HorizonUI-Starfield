// Purpose: TTF advance widths at a pixel size, for F11 header layout tests.
// Not a Scaleform raster; it is the source-face metric the embed started from.
// Never loaded at HUD runtime. Author: Moragar. Last modified: 2026-11-28.
"use strict";
const fs = require("fs");

function tableOff(buf, tag) {
	const n = buf.readUInt16BE(4);
	for (let i = 0; i < n; i++) {
		const rec = 12 + i * 16;
		if (buf.toString("ascii", rec, rec + 4) === tag) return buf.readUInt32BE(rec + 8);
	}
	throw new Error("no " + tag);
}

function cmapGid(buf) {
	const cmapOff = tableOff(buf, "cmap");
	const num = buf.readUInt16BE(cmapOff + 2);
	let best = null;
	let bestScore = -1;
	for (let i = 0; i < num; i++) {
		const rec = cmapOff + 4 + i * 8;
		const plat = buf.readUInt16BE(rec);
		const enc = buf.readUInt16BE(rec + 2);
		const off = cmapOff + buf.readUInt32BE(rec + 4);
		const fmt = buf.readUInt16BE(off);
		let s = 0;
		if (fmt === 12) s += 4;
		if (fmt === 4) s += 2;
		if (plat === 0 || plat === 3) s += 1;
		if (s > bestScore) { bestScore = s; best = { fmt, off }; }
	}
	const map = new Map();
	if (!best) return map;
	if (best.fmt === 4) {
		const segCount = buf.readUInt16BE(best.off + 6) / 2;
		const endOff = best.off + 14;
		const startOff = endOff + 2 + segCount * 2;
		const deltaOff = startOff + segCount * 2;
		const rangeOff = deltaOff + segCount * 2;
		for (let i = 0; i < segCount; i++) {
			const end = buf.readUInt16BE(endOff + i * 2);
			const start = buf.readUInt16BE(startOff + i * 2);
			const delta = buf.readInt16BE(deltaOff + i * 2);
			const range = buf.readUInt16BE(rangeOff + i * 2);
			for (let c = start; c <= end; c++) {
				let gid;
				if (range === 0) gid = (c + delta) & 0xffff;
				else {
					const p = rangeOff + i * 2 + range + (c - start) * 2;
					gid = buf.readUInt16BE(p);
					if (gid) gid = (gid + delta) & 0xffff;
				}
				if (gid) map.set(c, gid);
			}
		}
	} else if (best.fmt === 12) {
		const nGroups = buf.readUInt32BE(best.off + 12);
		for (let i = 0; i < nGroups; i++) {
			const g = best.off + 16 + i * 12;
			const start = buf.readUInt32BE(g);
			const end = buf.readUInt32BE(g + 4);
			let gid = buf.readUInt32BE(g + 8);
			for (let c = start; c <= end; c++) map.set(c, gid++);
		}
	}
	return map;
}

function hmtx(buf) {
	const hhea = tableOff(buf, "hhea");
	const num = buf.readUInt16BE(hhea + 34);
	const upem = buf.readUInt16BE(tableOff(buf, "head") + 18);
	const off = tableOff(buf, "hmtx");
	const adv = [];
	for (let i = 0; i < num; i++) adv.push(buf.readUInt16BE(off + i * 4));
	return { adv, upem, last: adv[adv.length - 1] || 0 };
}

function loadFace(ttfPath) {
	const buf = fs.readFileSync(ttfPath);
	return { gid: cmapGid(buf), met: hmtx(buf) };
}

function width(face, text, px) {
	if (!text) return 0;
	let w = 0;
	for (const ch of text) {
		const cp = ch.codePointAt(0);
		const g = face.gid.get(cp) || 0;
		const adv = g < face.met.adv.length ? face.met.adv[g] : face.met.last;
		w += adv;
	}
	return w * px / face.met.upem;
}

module.exports = { loadFace, width };
