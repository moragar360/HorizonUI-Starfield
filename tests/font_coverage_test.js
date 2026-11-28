// Purpose: glyph coverage of SHIPPED DefineFont3 code tables vs JSON + AS
// chrome. The committed table (font_cover.json and HZ_FONT_COVER) must match
// a fresh compute from font_embed_codes.json. Offered pairs have zero leftover
// glyphs after Orbitron punctuation substitution. Polish Exo 2 / Orbitron stay
// hidden until the pack replaces FontLib ids 1-3. CJK stays the game FontLib
// (Option A). Run:
//   node tests/font_coverage_test.js
// Author: Moragar. Last modified: 2026-11-28.
"use strict";
const fs = require("fs");
const path = require("path");
const cover = require("./lib/font_cover");
const root = path.join(__dirname, "..");

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; console.log("ok  " + msg); return; }
	failed++;
	console.error("FAIL " + msg);
}

const data = cover.compute(root);
const tablePath = path.join(root, "Interface", "HorizonUI", "fonts", "font_cover.json");
expect(fs.existsSync(tablePath), "font_cover.json is committed");
const table = JSON.parse(fs.readFileSync(tablePath, "utf8"));

expect(JSON.stringify(table.cover) === JSON.stringify((() => {
	const o = {};
	for (const code of data.langs) o[code] = data.cover[code];
	return o;
})()), "font_cover.json matches a fresh embed+JSON compute");

function asCoverOf(rel) {
	const src = fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n");
	const m = src.match(/private static const HZ_FONT_COVER:Object = (\{[^;]+\});/);
	expect(!!m, rel + " has HZ_FONT_COVER");
	return m ? JSON.parse(m[1]) : {};
}
const wantBits = {};
for (const code of data.langs) wantBits[code] = data.cover[code].bits;
const asFiles = [
	"actionscript/horizon_block.as",
	"actionscript/comms/hzc_block.as",
	"actionscript/comms/hzd_block.as",
	"actionscript/scanner/hzs_block.as",
	"actionscript/favorites/hzq_main.as"
];
for (const rel of asFiles) {
	expect(JSON.stringify(asCoverOf(rel)) === JSON.stringify(wantBits),
		path.basename(rel) + " HZ_FONT_COVER matches the table");
}

console.log("\nFont sizes (source TTF, pack SWF is separate):");
let total = 0;
for (const [name] of cover.FAMILIES) {
	total += data.sizes[name] || 0;
	console.log("  " + name + "  " + ((data.sizes[name] || 0) / 1024).toFixed(1) + " KiB");
}
console.log("  total  " + (total / 1024).toFixed(1) + " KiB");

console.log("\nCoverage table (offered after Orbitron punctuation sub):");
for (const code of data.langs) {
	const c = data.cover[code];
	const hide = c.hide.length ? "  hide=" + c.hide.join(",") : "";
	console.log("  " + code + "  " + c.offer.join(",") + hide);
}

const exoTtf = data.ttfRows.find((r) => r.name === "Exo2");
expect(exoTtf.pl.n === 0, "source Exo 2 TTF covers Polish (pack embed is the gap)");
expect(data.rows[0].pl.n > 0, "packed Exo 2 Regular is missing Polish Latin Extended-A");
expect(data.rows.find((r) => r.name === "Saira").pl.n === 0, "packed Saira covers Polish");
expect(data.rows.find((r) => r.name === "Titillium").pl.n === 0, "packed Titillium Web covers Polish");
expect(data.rows.find((r) => r.name === "Exo2").de.n > 0, "packed Exo 2 is missing German „");

const swfPath = cover.swfFont.findSwf(root);
if (swfPath) {
	const live = cover.swfFont.familySets(cover.swfFont.dumpSwf(swfPath));
	for (const [name] of cover.FAMILIES) {
		const a = [...data.embed[name]].sort((x, y) => x - y).join(",");
		const b = [...live[name]].sort((x, y) => x - y).join(",");
		expect(a === b, "font_embed_codes.json " + name + " matches " + swfPath);
	}
} else {
	expect(data.embed.Exo2.size === 209, "committed Exo 2 embed snapshot has 209 glyphs");
}

expect(data.locCp["zh-cn"].cjk.size > 0, "zh-cn.json has CJK codepoints");
for (const [name] of cover.FAMILIES) {
	expect(cover.missingAfter(data.cmap[name], data.locCp["zh-cn"].cjk, null).length === data.locCp["zh-cn"].cjk.size,
		name + " does not claim CJK (Option A: game FontLib)");
}

expect(data.cover.pl.hide.indexOf("Orbitron") >= 0, "Polish does not offer Orbitron");
expect(data.cover.pl.hide.indexOf("Exo2") >= 0, "Polish does not offer packed Exo 2");
expect(data.cover.pl.offer.indexOf("Saira") >= 0 && data.cover.pl.offer.indexOf("Titillium") >= 0,
	"Polish offers Saira and Titillium Web");
expect(data.cover.pl.fallback === "Saira", "Polish uncovered Font= live-falls back to Saira");
expect(data.cover.de.hide.indexOf("Exo2") >= 0, "German does not offer packed Exo 2 (missing „)");
expect(data.fallback[0] === "Saira" && data.fallback[1] === "Titillium",
	"fallback chain prefers Saira then Titillium, not Exo 2 blindly");
for (const code of ["en", "de", "fr", "es", "es-mx"]) {
	expect(data.cover[code].offer.indexOf("Orbitron") >= 0,
		code + " offers Orbitron after punctuation substitution");
}

const orbSub = data.orbSub;
expect(orbSub[0x00B7] === 0x2022 || orbSub[0x00B7] === 0x002D, "Orbitron substitutes middot");
expect(orbSub[0x201E] === 0x0022 && orbSub[0x00AB] === 0x0022 && orbSub[0x00BB] === 0x0022,
	"Orbitron substitutes „ « » with ASCII quotes");

for (const code of data.langs) {
	for (const fam of data.cover[code].offer) {
		const row = data.rows.find((r) => r.name === fam);
		const miss = row[code].miss;
		expect(miss.length === 0,
			"offered " + fam + "/" + code + " has zero leftover glyphs after substitution"
				+ (miss.length ? " (" + cover.show(miss) + ")" : ""));
	}
}

const as = fs.readFileSync(path.join(root, "actionscript", "horizon_block.as"), "utf8");
expect(/function hzFontCovered/.test(as) && /HZ_FONT_COVER\[lang\]/.test(as),
	"HUD uses the build-time table, not a runtime cmap");
expect(!/parseCmap/.test(as) && !/readUInt16BE/.test(as) && !/font_cover\.json/.test(as) && !/DefineFont3/.test(as),
	"HUD never parses a TTF, SWF, or font_cover.json");
expect(/HZ_FONT_FALLBACK:Array = \["Saira","Titillium","Exo2","Orbitron"\]/.test(as),
	"HUD fallback order is Saira then Titillium then Exo2 then Orbitron");

if (failed) {
	console.error("\n" + failed + " failed, " + passed + " passed");
	process.exit(1);
}
console.log("\n" + passed + " passed");
