// Purpose: glyph coverage of SHIPPED DefineFont3 code tables vs JSON + AS
// chrome. The committed table (font_cover.json and HZ_FONT_COVER) must match
// a fresh compute from font_embed_codes.json, and that snapshot must match
// Interface/HorizonUI/fonts/fonts_horizon.swf. Exo 2 covers en/de/fr/es/es-mx/pl.
// Polish offers Horizon Stellar only when the packed SWF covers it (the derivative
// has the letters; the committed SWF predates it). Fallback is still Saira, then Titillium Web.
// Horizon Aerospace is offered only once fonts_horizon.swf embeds slot 16.
// CJK stays the game FontLib (Option A). Run:
//   node tests/font_coverage_test.js
// Author: Moragar. Last modified: 2026-12-15.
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

console.log("\nCoverage table (offered after Horizon Stellar punctuation sub):");
for (const code of data.langs) {
	const c = data.cover[code];
	const hide = c.hide.length ? "  hide=" + c.hide.join(",") : "";
	console.log("  " + code + "  " + c.offer.join(",") + hide);
}

const exoTtf = data.ttfRows.find((r) => r.name === "Exo2");
expect(exoTtf.pl.n === 0, "source Exo 2 TTF covers Polish");
expect(exoTtf.de.n === 0, "source Exo 2 TTF covers German");
expect(data.rows.find((r) => r.name === "Exo2").pl.n === 0, "packed Exo 2 covers Polish Latin Extended-A");
expect(data.rows.find((r) => r.name === "Saira").pl.n === 0, "packed Saira covers Polish");
expect(data.rows.find((r) => r.name === "Titillium").pl.n === 0, "packed Titillium Web covers Polish");
expect(data.rows.find((r) => r.name === "Exo2").de.n === 0, "packed Exo 2 covers German low-9 quote");
expect(data.embed.Exo2.size > 209, "packed Exo 2 is larger than the old 209-glyph Latin-1 subset");
for (const cp of [0x0141, 0x0142, 0x0104, 0x0105, 0x017B, 0x017C, 0x201E, 0x201C, 0x201D, 0x2013, 0x2014, 0x2026, 0x2022, 0x00B7]) {
	expect(data.embed.Exo2.has(cp), "packed Exo 2 has U+" + cp.toString(16).toUpperCase());
}

const swfPath = cover.swfFont.findSwf(root);
expect(!!swfPath && swfPath.indexOf("fonts_horizon.swf") >= 0, "coverage SWF is the repo fonts_horizon.swf or HORIZON_FONT_SWF");
if (swfPath) {
	const live = cover.swfFont.familySets(cover.swfFont.dumpSwf(swfPath));
	for (const [name] of cover.FAMILIES) {
		const a = [...data.embed[name]].sort((x, y) => x - y).join(",");
		const b = [...live[name]].sort((x, y) => x - y).join(",");
		expect(a === b, "font_embed_codes.json " + name + " matches the SWF");
	}
}
expect(!/C:\\Users\\/.test(fs.readFileSync(path.join(root, "tests", "lib", "swf_font.js"), "utf8")),
	"swf_font.js has no personal path");

expect(data.locCp["zh-cn"].cjk.size > 0, "zh-cn.json has CJK codepoints");
for (const [name] of cover.FAMILIES) {
	expect(cover.missingAfter(data.cmap[name], data.locCp["zh-cn"].cjk, null).length === data.locCp["zh-cn"].cjk.size,
		name + " does not claim CJK (Option A: game FontLib)");
}

const plStellar = data.rows.find((r) => r.name === "HorizonStellar").pl.n === 0;
expect((data.cover.pl.offer.indexOf("HorizonStellar") >= 0) === plStellar && (data.cover.pl.hide.indexOf("HorizonStellar") >= 0) === !plStellar,
	"Polish offers Horizon Stellar exactly when the packed codes cover Polish (" + (plStellar ? "covered" : "not yet packed") + ")");
for (const code of data.langs) {
	const n = data.rows.find((r) => r.name === "HorizonAerospace")[code].n;
	expect((data.cover[code].offer.indexOf("HorizonAerospace") >= 0) === (n === 0) && (data.embed.HorizonAerospace.size > 0 || n > 0),
		code + ": Horizon Aerospace follows the packed codes (hidden while slot 16 is not packed)");
}
expect(data.cover.pl.offer.indexOf("Exo2") >= 0, "Polish offers Exo 2");
expect(data.cover.pl.offer.indexOf("Saira") >= 0 && data.cover.pl.offer.indexOf("Titillium") >= 0,
	"Polish offers Saira and Titillium Web");
expect(data.cover.pl.fallback === "Saira", "Polish uncovered Font= live-falls back to Saira");
expect(data.cover.de.offer.indexOf("Exo2") >= 0, "German offers Exo 2");
expect(data.fallback[0] === "Saira" && data.fallback[1] === "Titillium",
	"fallback chain prefers Saira then Titillium, not Exo 2 blindly");
for (const code of ["en", "de", "fr", "it", "es", "es-mx", "pl", "pt-br"]) {
	expect(data.cover[code].offer.indexOf("Exo2") >= 0, code + " offers Exo 2 as a default face");
	expect(data.cover[code].offer.indexOf("HorizonStellar") >= 0 || (code === "pl" && !plStellar),
		code + " offers Horizon Stellar after punctuation substitution (Polish once packed)");
}

const orbSub = data.orbSub;
expect(orbSub[0x00B7] === 0x2022 || orbSub[0x00B7] === 0x002D, "Horizon Stellar substitutes middot");
expect(orbSub[0x201E] === 0x0022 && orbSub[0x00AB] === 0x0022 && orbSub[0x00BB] === 0x0022,
	"Horizon Stellar substitutes „ « » with ASCII quotes");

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
expect(/HZ_FONT_FALLBACK:Array = \["Saira","Titillium","Exo2","HorizonStellar"\]/.test(as),
	"HUD fallback order is Saira then Titillium then Exo2 then Horizon Stellar");

if (failed) {
	console.error("\n" + failed + " failed, " + passed + " passed");
	process.exit(1);
}
console.log("\n" + passed + " passed");
