// Purpose: generate or check the committed font-coverage table from a
// fonts_horizon.swf the pack just wrote. --swf dumps DefineFont3 codes from
// that file. Without --check it writes font_embed_codes.json, font_cover.json,
// and the ActionScript bitmasks. --check fails (exit 1) when the committed
// snapshot or bitmasks do not match that SWF. Source TTF cmaps are a
// diagnostic only. Run from repo root:
//   node tools/build_font_coverage.js --swf <fonts_horizon.swf> [--check]
// Author: Moragar. Last modified: 2026-12-15.
"use strict";

const fs = require("fs");
const path = require("path");
const ROOT = path.join(__dirname, "..");
const cover = require(path.join(ROOT, "tests", "lib", "font_cover.js"));
const swfFont = require(path.join(ROOT, "tests", "lib", "swf_font.js"));

const argv = process.argv.slice(2);
let swfPath = "";
let checkOnly = false;
for (let i = 0; i < argv.length; i++) {
	if (argv[i] === "--swf") swfPath = argv[++i] || "";
	else if (argv[i] === "--check") checkOnly = true;
	else {
		console.error("unknown arg " + argv[i]);
		process.exit(2);
	}
}
if (checkOnly && !swfPath) {
	console.error("--check requires --swf <fonts_horizon.swf>");
	process.exit(2);
}

const START = "// ---- generated font coverage (tools/build_font_coverage.js) ----";
const END = "// ---- end generated font coverage ----";
const SNAP = path.join(ROOT, "Interface", "HorizonUI", "fonts", "font_embed_codes.json");
const LATIN = ["en", "de", "fr", "it", "es", "es-mx", "pl", "pt-br"];

function asCoverOf(rel) {
	const src = fs.readFileSync(path.join(ROOT, rel), "utf8").replace(/\r\n/g, "\n");
	const m = src.match(/private static const HZ_FONT_COVER:Object = (\{[^;]+\});/);
	if (!m) return null;
	return JSON.parse(m[1]);
}

if (swfPath) {
	if (!fs.existsSync(swfPath)) {
		console.error("SWF missing: " + swfPath);
		process.exit(1);
	}
	const fonts = swfFont.dumpSwf(swfPath);
	const snap = swfFont.snapshotFromFonts(fonts);
	for (const meta of snap.meta) {
		console.log("DefineFont3 id " + meta.id + " " + meta.name + " glyphs " + meta.glyphs);
	}
	const liveEmbed = {};
	for (const name of Object.keys(snap.families)) liveEmbed[name] = new Set(snap.families[name]);
	if (checkOnly) {
		const committed = JSON.parse(fs.readFileSync(SNAP, "utf8"));
		const live = cover.compute(ROOT, liveEmbed);
		const table = JSON.parse(fs.readFileSync(path.join(ROOT, "Interface", "HorizonUI", "fonts", "font_cover.json"), "utf8"));
		let stale = false;
		const pending = swfFont.missingPending(fonts);
		if (pending.length) {
			console.error("SWF is missing pending DefineFont3 slots: " + pending.join(", "));
			console.error("Run tools/add_font_slot.js (and the pack) before --check on a new SWF.");
			stale = true;
		}
		for (const name of Object.keys(snap.families)) {
			const a = snap.families[name].join(",");
			const b = (committed.families && committed.families[name] ? committed.families[name] : []).join(",");
			if (a !== b) {
				console.error("stale font_embed_codes.json for " + name);
				stale = true;
			}
		}
		const asFiles = [
			"actionscript/horizon_block.as",
			"actionscript/comms/hzc_block.as",
			"actionscript/comms/hzd_block.as",
			"actionscript/scanner/hzs_block.as",
			"actionscript/favorites/hzq_main.as"
		];
		for (const code of live.langs) {
			if (!table.cover[code] || table.cover[code].bits !== live.cover[code].bits) {
				console.error("stale font_cover.json for " + code + " (swf bits " + live.cover[code].bits + ")");
				stale = true;
			}
		}
		for (const rel of asFiles) {
			const got = asCoverOf(rel);
			const want = {};
			for (const code of live.langs) want[code] = live.cover[code].bits;
			if (!got || JSON.stringify(got) !== JSON.stringify(want)) {
				console.error("stale HZ_FONT_COVER in " + rel);
				stale = true;
			}
		}
		for (const code of LATIN) {
			if (live.cover[code].offer.indexOf("Exo2") < 0) {
				console.error("Exo 2 is not offered for " + code);
				stale = true;
			}
		}
		// Horizon Stellar is offered for Polish only when its packed codes cover
		// Polish (0.44.3 adds the Polish letters to the Horizon Stellar build).
		const stellarPl = live.rows.find((r) => r.name === "HorizonStellar").pl.n;
		if (live.cover.pl.offer.indexOf("HorizonStellar") >= 0 && stellarPl !== 0) {
			console.error("Polish offers Horizon Stellar without full Polish coverage");
			stale = true;
		}
		if (live.fallback[0] !== "Saira" || live.fallback[1] !== "Titillium") {
			console.error("fallback chain is not Saira then Titillium");
			stale = true;
		}
		if (stale) {
			console.error("coverage is stale relative to the SWF just written. Re-run with -Update.");
			process.exit(1);
		}
		console.log("coverage matches the SWF just written");
		process.exit(0);
	}
	fs.writeFileSync(SNAP, JSON.stringify(snap) + "\n");
	console.log("wrote " + path.relative(ROOT, SNAP) + " from SWF");
}

const data = cover.compute(ROOT);
const orbFrom = Object.keys(data.orbSub).map((k) => Number(k)).sort((a, b) => a - b);
const asCover = {};
for (const code of data.langs) asCover[code] = data.cover[code].bits;

const json = {
	generated_by: "tools/build_font_coverage.js",
	families: data.families,
	bits: data.bits,
	cover: {},
	orb_sub: {},
	chrome: cover.AS_CHROME
};
for (const code of data.langs) {
	const c = data.cover[code];
	json.cover[code] = { bits: c.bits, offer: c.offer, hide: c.hide, fallback: c.fallback };
}
for (const from of orbFrom) json.orb_sub[String(from)] = data.orbSub[from];

const jsonPath = path.join(ROOT, "Interface", "HorizonUI", "fonts", "font_cover.json");
fs.writeFileSync(jsonPath, JSON.stringify(json, null, "\t") + "\n");
console.log("wrote " + path.relative(ROOT, jsonPath));

function asEsc(cp) {
	return "\"\\u" + cp.toString(16).toUpperCase().padStart(4, "0") + "\"";
}
const asBlock = [
	"      " + START,
	"      private static const HZ_FONT_COVER:Object = " + JSON.stringify(asCover) + ";",
	"      private static const HZ_ORB_FROM:Array = [" + orbFrom.join(",") + "];",
	"      private static const HZ_ORB_TO:Array = [" + orbFrom.map((c) => asEsc(data.orbSub[c])).join(",") + "];",
	"      " + END
].join("\n");

const targets = [
	{
		rel: "actionscript/horizon_block.as",
		anchor: "private static const HZ_FONT_FAM_NAMES:Array = [\"EXO 2\",\"SAIRA\",\"HORIZON STELLAR\",\"TITILLIUM WEB\",\"HORIZON AEROSPACE\"];"
	},
	{
		rel: "actionscript/comms/hzc_block.as",
		anchor: "private static const HZC_SEMI:String = \"$NB_Grotesk_Semibold\";"
	},
	{
		rel: "actionscript/comms/hzd_block.as",
		anchor: "private static const HZD_SEMI:String = \"$NB_Grotesk_Semibold\";"
	},
	{
		rel: "actionscript/scanner/hzs_block.as",
		anchor: "private static const HZS_SEMI:String = \"$NB_Grotesk_Semibold\";"
	},
	{
		rel: "actionscript/favorites/hzq_main.as",
		anchor: "private static const HZQ_GLYPH:String = \"$Controller_Buttons\";"
	},
	{
		rel: "actionscript/imp/imp/scripts/HUDMessagesMenu.as",
		anchor: "private static const HZC_SEMI:String = \"$NB_Grotesk_Semibold\";"
	},
	{
		rel: "actionscript/imp/imp-Lrg/scripts/HUDMessagesMenu.as",
		anchor: "private static const HZC_SEMI:String = \"$NB_Grotesk_Semibold\";"
	},
	{
		rel: "actionscript/imp/dimp/scripts/DialogueMenu.as",
		anchor: "private static const HZD_SEMI:String = \"$NB_Grotesk_Semibold\";"
	},
	{
		rel: "actionscript/imp/dimp-Lrg/scripts/DialogueMenu.as",
		anchor: "private static const HZD_SEMI:String = \"$NB_Grotesk_Semibold\";"
	},
	{
		rel: "actionscript/imp/simp_monoclemenu/MonocleMenu.as",
		anchor: "private static const HZS_SEMI:String = \"$NB_Grotesk_Semibold\";"
	},
	{
		rel: "actionscript/imp/simp_monoclemenu_lrg/MonocleMenu.as",
		anchor: "private static const HZS_SEMI:String = \"$NB_Grotesk_Semibold\";"
	},
	{
		rel: "actionscript/favorites/imp/pimp_favoritesmenu/FavoritesMenu.as",
		anchor: "private static const HZQ_GLYPH:String = \"$Controller_Buttons\";"
	},
	{
		rel: "actionscript/favorites/imp/pimp_favoritesmenu_lrg/FavoritesMenu.as",
		anchor: "private static const HZQ_GLYPH:String = \"$Controller_Buttons\";"
	}
];

function patch(rel, anchor) {
	const p = path.join(ROOT, rel);
	let t = fs.readFileSync(p, "utf8");
	const crlf = t.indexOf("\r\n") >= 0;
	t = t.replace(/\r\n/g, "\n");
	const i0 = t.indexOf(START);
	const i1 = t.indexOf(END);
	if (i0 >= 0 && i1 > i0) {
		const lineStart = t.lastIndexOf("\n", i0) + 1;
		t = t.slice(0, lineStart) + asBlock + t.slice(i1 + END.length);
	} else {
		const a = t.indexOf(anchor);
		if (a < 0) {
			console.error("anchor missing in " + rel);
			process.exit(1);
		}
		const lineEnd = t.indexOf("\n", a);
		t = t.slice(0, lineEnd + 1) + asBlock + "\n" + t.slice(lineEnd + 1);
	}
	if (crlf) t = t.replace(/\n/g, "\r\n");
	fs.writeFileSync(p, t);
	console.log("patched " + rel);
}

for (const t of targets) patch(t.rel, t.anchor);

console.log("\nOffered after Horizon Stellar punctuation sub (non-CJK JSON + AS chrome):");
for (const code of data.langs) {
	const c = data.cover[code];
	const hide = c.hide.length ? " hide=" + c.hide.join(",") : "";
	console.log("  " + code + "  offer=" + c.offer.join(",") + hide + "  bits=" + c.bits);
}
console.log("Horizon Stellar sub: " + orbFrom.map((c) => {
	const to = data.orbSub[c];
	return "U+" + c.toString(16).toUpperCase().padStart(4, "0") + "->" + "U+" + to.toString(16).toUpperCase().padStart(4, "0");
}).join(" "));
for (const row of data.rows) {
	if (row.name !== "HorizonStellar") continue;
	for (const code of data.langs) {
		if (row[code].n) console.log("  Horizon Stellar leftover " + code + ": " + cover.show(row[code].miss));
	}
}
