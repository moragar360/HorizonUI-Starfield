// Purpose: Horizon Aerospace, the CC0 derivative of Nasal. Proves the original
// Nasal files are byte-for-byte the Typodermic download, the derivative is
// rebuilt exactly by tools/build_horizon_aerospace.py, its names and the
// attribution text match the notice files word for word, the vertical metrics
// carry the baseline fix, no existing glyph changed, every non-CJK character of
// the 10 languages has a glyph, and F11 keeps Exo 2 as the default.
// Inputs: repo files; Python 3 with fontTools (HORIZON_PYTHON, py, python3, or
// python). Writes only build/aerospace-slot-test (gitignored) and removes it.
// Run: node tests/font_aerospace_test.js
// Author: Moragar. Last modified: 2026-12-15.
"use strict";
const fs = require("fs");
const path = require("path");
const crypto = require("crypto");
const { spawnSync } = require("child_process");
const sfnt = require("./lib/sfnt_names");
const fc = require("./lib/font_cover");
const root = path.join(__dirname, "..");

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; console.log("ok  " + msg); return; }
	failed++;
	console.error("FAIL " + msg);
}
function rd(rel) { return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n"); }
function sha(rel) { return crypto.createHash("sha256").update(fs.readFileSync(path.join(root, rel))).digest("hex"); }
function findPython() {
	const tries = [];
	if (process.env.HORIZON_PYTHON) tries.push([process.env.HORIZON_PYTHON, []]);
	tries.push(["py", ["-3"]], ["python3", []], ["python", []]);
	for (const [exe, pre] of tries) {
		const r = spawnSync(exe, pre.concat(["-c", "import fontTools"]), { encoding: "utf8" });
		if (r.status === 0) return [exe, pre];
	}
	return null;
}

const ATTR = [
	"Horizon Aerospace",
	"",
	"Based on Nasal by Raymond Larabie of Typodermic Fonts.",
	"",
	"The original Nasal typeface was released under CC0 1.0 Universal.",
	"",
	"Modified by Moragar for the Horizon UI project, including expanded glyph coverage, baseline normalization, and interface compatibility improvements.",
	"",
	"Horizon Aerospace is distributed under CC0 1.0 Universal.",
	"",
	"This typeface is not affiliated with or endorsed by NASA or Typodermic Fonts."
].join("\n");
const CC0_URL = "https://creativecommons.org/publicdomain/zero/1.0/";
const NASAL = "Interface/HorizonUI/fonts/nasal/Nasal.otf";
const README_HTML = "Interface/HorizonUI/fonts/nasal/read-this.html";
const AERO = "Interface/HorizonUI/fonts/horizon-aerospace/HorizonAerospace.otf";

// ---- originals stay byte-for-byte ----
expect(sha(NASAL) === "3b587ef1e5626c1effbea1750326f50a0f10b13b5ce43bd907eabd9312b47a2e",
	"Nasal.otf is the unmodified Typodermic file (SHA-256)");
expect(sha(README_HTML) === "4e7b5a58c9b26ac66c79b7ea50cd3b73e654c8a46332c67cb12ca71217c8bac3",
	"read-this.html is the unmodified Typodermic file (SHA-256)");
expect(/NASAL_SHA256 = "3b587ef1e5626c1effbea1750326f50a0f10b13b5ce43bd907eabd9312b47a2e"/.test(rd("tools/build_horizon_aerospace.py")),
	"the build script pins the same source SHA-256");

// ---- names ----
const buf = fs.readFileSync(path.join(root, AERO));
const recs = sfnt.names(buf);
function nm(id) { return recs.filter((r) => r.nameID === id); }
const plats = (id) => nm(id).map((r) => r.platform + "/" + r.encoding + "/" + r.language).sort().join(",");
for (const [id, want] of [[1, "Horizon Aerospace"], [2, "Regular"], [4, "Horizon Aerospace Regular"],
	[6, "HorizonAerospace-Regular"], [16, "Horizon Aerospace"], [17, "Regular"]]) {
	expect(nm(id).length === 2 && nm(id).every((r) => r.text === want) && plats(id) === "1/0/0,3/1/1033",
		"name ID " + id + " is '" + want + "' on Mac and Windows");
}
for (const id of [10, 13]) {
	expect(nm(id).length === 2 && nm(id).every((r) => r.text === ATTR),
		"name ID " + id + " is the attribution text, word for word with its line breaks");
}
expect(nm(14).length === 2 && nm(14).every((r) => r.text === CC0_URL), "name ID 14 is the CC0 URL");
expect(recs.every((r) => !/nasalization/i.test(r.text)), "no name record mentions Nasalization");
expect(recs.every((r) => r.nameID === 0 || r.nameID === 5 || r.nameID === 9 || r.nameID === 10 || r.nameID === 12 || r.nameID === 13 || !/\bnasal\b/i.test(r.text)),
	"Nasal appears only in the credit records (0, 5, 9, 10, 13), never in a family name");
expect(/^Nasal \(c\) Raymond Larabie/.test(nm(0)[0].text) && /Moragar/.test(nm(0)[0].text),
	"name ID 0 keeps the Nasal credit and adds the Horizon modifications");

// ---- the same text in every notice ----
const readme = rd("Interface/HorizonUI/fonts/horizon-aerospace/README.md");
const tpn = rd("packaging/notices/THIRD-PARTY-NOTICES.txt");
const cc0 = rd("packaging/notices/CC0-HorizonAerospace.txt");
expect(readme.indexOf(ATTR) >= 0, "horizon-aerospace README carries the attribution text exactly");
expect(tpn.indexOf(ATTR) >= 0, "THIRD-PARTY-NOTICES carries the attribution text exactly");
expect(cc0.startsWith(ATTR + "\n"), "CC0-HorizonAerospace.txt opens with the attribution text exactly");
expect(cc0.indexOf(CC0_URL) >= 0 && tpn.indexOf(CC0_URL) >= 0, "the notices give the CC0 URL");
expect(/not\s+covered by the GNU General Public License/.test(rd("EXCEPTIONS")) && /Horizon Aerospace/.test(rd("EXCEPTIONS")),
	"EXCEPTIONS has the third-party font block for Horizon Aerospace");
expect(!/Aerospace|Nasal/.test(rd("LICENSE")), "LICENSE is not edited for the font");
expect(/Horizon Aerospace/.test(rd("README.md")) && /Horizon Aerospace/.test(rd("fomod/info.xml"))
	&& /Horizon Aerospace[^<]*CC0 1\.0 Universal/.test(rd("fomod/ModuleConfig.xml")),
	"README, info.xml, and the Font plugin credit Horizon Aerospace under CC0");
expect(/CC0-HorizonAerospace\.txt/.test(rd("tools/pack_fomod.ps1")) && (rd("tools/check_fomod_notices.js").match(/CC0-HorizonAerospace\.txt/g) || []).length === 4,
	"the pack copies the CC0 notice and the zip check requires it in Core and the Font module");
expect(/CC0-HorizonAerospace\.txt/.test(rd("docs/RELEASE.md")), "RELEASE.md lists the CC0 notice");

// ---- metrics: the 0.263 em nudge is baked into the vertical metrics ----
const m = sfnt.metrics(buf);
expect(m.upm === 1000 && m.hheaAscent === 999 && m.hheaDescent === -201 && m.hheaLineGap === 0,
	"hhea is 999 / -201 / 0");
expect(m.typoAscent === 999 && m.typoDescent === -201 && m.typoLineGap === 0 && (m.fsSelection & 0x80) !== 0,
	"OS/2 typo metrics match hhea and USE_TYPO_METRICS is set");
expect(m.winAscent === 1010 && m.winDescent === 218, "usWin metrics clear the tallest and lowest outlines");
expect(m.vendor === "NONE", "vendor ID is NONE, not Typodermic's");
// Nasal's own line: 1210 / 290 (ascent / descent) puts the cap center 0.263 em low in Scaleform's box.
const src = sfnt.metrics(fs.readFileSync(path.join(root, NASAL)));
expect(src.hheaAscent === 736 && Math.abs((m.hheaAscent - src.hheaAscent) / src.upm - 0.263) < 0.0005,
	"the new ascent is Nasal's 736 plus the 0.263 em baseline nudge (999)");

// ---- fontTools checks ----
const py = findPython();
expect(!!py, "Python 3 with fontTools is available for the font checks");
if (py) {
	const env = Object.assign({}, process.env, { PYTHONDONTWRITEBYTECODE: "1" });
	const chk = spawnSync(py[0], py[1].concat([path.join(root, "tools", "build_horizon_aerospace.py"), "--check"]), { cwd: root, encoding: "utf8", env });
	expect(chk.status === 0, "build_horizon_aerospace.py --check rebuilds the committed OTF exactly" + (chk.status ? ": " + (chk.stderr || chk.stdout).slice(-300) : ""));
	const deep = spawnSync(py[0], py[1].concat([path.join(__dirname, "lib", "font_derivative_check.py"), "aerospace", root]), { cwd: root, encoding: "utf8", env });
	let d = null;
	try { d = JSON.parse(deep.stdout); } catch (e) { d = null; }
	expect(!!d, "derivative check ran" + (d ? "" : ": " + String(deep.stderr).slice(-300)));
	if (d) {
		expect(d.lost.length === 0 && d.changed_adv.length === 0 && d.changed_outline.length === 0,
			"every Nasal glyph keeps its outline and advance");
		expect(d.new.length === 30 && d.empty_new.length === 0, "30 new characters, each with an outline");
		expect(d.is_cff && d.cff_name === "HorizonAerospace-Regular", "the CFF font name is renamed too");
		expect(d.created_same && d.modified === 3848774400, "head.created is Nasal's, head.modified is pinned");
		expect(d.weight === 400 && !d.bold_bits, "one Regular weight, no bold flag");
	}
}

// ---- coverage: from the OTF now, from the SWF after the approved pack ----
const { cmap } = fc.loadCmaps(root);
const loc = fc.loadLangLatin(root);
for (const code of fc.LANGS) {
	const miss = fc.missingAfter(cmap.HorizonAerospace, loc[code].latin, null);
	expect(miss.length === 0, code + ": Horizon Aerospace has every non-CJK character" + (miss.length ? " (missing " + fc.show(miss) + ")" : ""));
}
expect(loc.ja.cjk.size > 0 && loc["zh-cn"].cjk.size > 0, "ja and zh-cn CJK text keeps the game CJK face");
const data = fc.compute(root);
const pending = fc.swfFont.missingPending ? true : false;
expect(pending, "HorizonAerospace is a pending SWF slot until the approved pack adds id 16");
if (data.embed.HorizonAerospace.size === 0) {
	for (const code of fc.LANGS) {
		expect(data.cover[code].hide.indexOf("HorizonAerospace") >= 0,
			code + ": F11 hides Horizon Aerospace until fonts_horizon.swf embeds it");
	}
}

// ---- F11: a normal family, Exo 2 stays the default ----
const as = rd("actionscript/horizon_block.as");
function fnBody(src, name) {
	const re = new RegExp("(?:private|public) function " + name + "\\(([^)]*)\\)[^{]*\\{");
	const mm = re.exec(src);
	if (!mm) throw new Error("missing " + name);
	let depth = 0;
	const start = mm.index + mm[0].length - 1;
	for (let p = start; p < src.length; p++) {
		if (src[p] === "{") depth++;
		else if (src[p] === "}" && --depth === 0) return { params: mm[1], body: src.slice(start + 1, p) };
	}
	throw new Error("unbalanced " + name);
}
const norm = fnBody(as, "hzFontFamNorm");
// The AS3 body is plain JavaScript once the type annotations are removed.
const js = norm.body.replace(/:(String|int|Number|Boolean)\b/g, "");
const famNorm = new Function("v", js);
expect(famNorm("") === "Exo2" && famNorm(null) === "Exo2" && famNorm("Something") === "Exo2", "empty or unknown Font= is Exo 2");
expect(famNorm("Orbitron") === "HorizonStellar" && famNorm("HorizonStellar") === "HorizonStellar", "Font=Orbitron still means Horizon Stellar");
expect(famNorm("HorizonAerospace") === "HorizonAerospace" && famNorm("Horizon Aerospace") === "HorizonAerospace" && famNorm("aerospace") === "HorizonAerospace",
	"Font=HorizonAerospace selects Horizon Aerospace");
expect(famNorm("Nasal") === "Exo2" && famNorm("Nasalization") === "Exo2", "Font=Nasal is not an alias (the family is Horizon Aerospace)");
expect(/public var hzFontFam:String = "Exo2"/.test(as) && /"Font":"Exo2"/.test(as) && /Font=Exo2/.test(rd("Interface/HorizonUI/HorizonUI.default.ini")),
	"HUD, Reset to Defaults, and the default INI keep Exo 2");
expect(/HZ_FONT_PICK_IDS:Array = \["Game","Exo2","Saira","HorizonStellar","Titillium","HorizonAerospace","Roboto","Semi"\]/.test(as),
	"F11 FONT lists Horizon Aerospace after Titillium Web");
const movies = [
	"actionscript/horizon_block.as", "actionscript/comms/hzc_block.as", "actionscript/comms/hzd_block.as",
	"actionscript/scanner/hzs_block.as", "actionscript/favorites/hzq_main.as",
	"actionscript/imp/imp/scripts/HUDMessagesMenu.as", "actionscript/imp/imp-Lrg/scripts/HUDMessagesMenu.as",
	"actionscript/imp/dimp/scripts/DialogueMenu.as", "actionscript/imp/dimp-Lrg/scripts/DialogueMenu.as",
	"actionscript/imp/simp_monoclemenu/MonocleMenu.as", "actionscript/imp/simp_monoclemenu_lrg/MonocleMenu.as",
	"actionscript/favorites/imp/pimp_favoritesmenu/FavoritesMenu.as", "actionscript/favorites/imp/pimp_favoritesmenu_lrg/FavoritesMenu.as"
];
for (const rel of movies) {
	const t = rd(rel);
	expect(/s == "horizonaerospace" \|\| s == "aerospace"\) \{ return "HorizonAerospace"; \}/.test(t)
		&& /f == "HorizonAerospace"\) \{ return \(b & 16\) != 0; \}/.test(t)
		&& /fam == "HorizonAerospace"\) \{ return "\$Horizon_Font_Aerospace"; \}/.test(t),
		rel + " maps Font=HorizonAerospace, its coverage bit, and its alias");
}
const cfg = rd("Interface/HorizonUI/fonts/fontconfig_horizon_families.txt");
expect(/\$Horizon_Font_Aerospace" = "Horizon Aerospace Regular"/.test(cfg)
	&& /\$Horizon_Font_Aerospace_Bold" = "Horizon Aerospace Regular"/.test(cfg),
	"fontconfig: the Bold alias uses the Regular face (no faked bold)");
for (const code of fc.LANGS) {
	const j = JSON.parse(rd("Data/SFSE/Plugins/HorizonUI/Localization/" + code + ".json"));
	const s = JSON.stringify(j);
	expect(/"horizon_aerospace":"HORIZON AEROSPACE"/.test(s) && /Horizon Aerospace/.test(j.settings.details.FontFace),
		code + ".json names Horizon Aerospace");
}

// ---- pack slot (no pack build: scratch copies only) ----
// Before the rebuild, fonts_horizon.swf had no id 16 and the slot was empty.
// After it, id 16 is the embedded Horizon Aerospace face, and add_font_slot
// must leave the SWF unchanged.
const slot = require("../tools/add_font_slot");
const work = path.join(root, "build", "aerospace-slot-test");
fs.mkdirSync(work, { recursive: true });
try {
	const raw = fs.readFileSync(path.join(root, "Interface/HorizonUI/fonts/fonts_horizon.swf"));
	const embedded = fc.swfFont.dumpSwf(path.join(root, "Interface/HorizonUI/fonts/fonts_horizon.swf")).find((x) => x.id === 16);
	const res = slot.addSlot(raw);
	const again = slot.addSlot(res.buf);
	expect(!again.changed && again.buf.equals(res.buf), "add_font_slot is safe to run again");
	if (!embedded) {
		expect(res.changed, "add_font_slot adds id 16 to a SWF without it");
		const before = slot.parseTags(raw).tags.filter((t) => t.code === 75 || t.code === 88);
		const after = slot.parseTags(res.buf).tags.filter((t) => t.code === 75 || t.code === 88);
		expect(before.every((t, k) => t.raw.equals(after[k].raw)), "existing font tags are copied byte for byte");
	} else {
		expect(!res.changed && res.buf.equals(raw), "fonts_horizon.swf already has id 16; add_font_slot leaves it unchanged");
	}
	const after = slot.parseTags(res.buf).tags.filter((t) => t.code === 75 || t.code === 88);
	const f16 = after.find((t) => t.code === 75 && t.data.readUInt16LE(0) === 16);
	expect(!!f16 && (f16.data[2] & 0x01) === 0 && f16.data.toString("utf8", 5, 5 + f16.data[4]) === "Horizon Aerospace Regular",
		"id 16 is Horizon Aerospace Regular with no bold flag");
	const exp = slot.exportsOf(slot.parseTags(res.buf).tags.find((t) => t.code === 56).data);
	expect(["$Horizon_Font_Aerospace", "$Horizon_Font_Aerospace_Regular", "$Horizon_Font_Aerospace_Bold"].every((n) => exp.some((e) => e.id === 16 && e.name === n)),
		"the three Aerospace export names all point at the one face");
	if (embedded) {
		const codes = new Set(embedded.codes);
		const want = [...cmap.HorizonAerospace].filter((cp) => cp > 0x20);
		const miss = want.filter((cp) => !codes.has(cp));
		expect(miss.length === 0, "embedded id 16 carries every Horizon Aerospace character (" + want.length + " checked)" + (miss.length ? ": missing " + fc.show(miss) : ""));
		for (const code of fc.LANGS) {
			expect(data.embed.HorizonAerospace.size > 0 && data.cover[code].offer.indexOf("HorizonAerospace") >= 0,
				code + ": F11 offers Horizon Aerospace from the packed codes");
		}
	} else {
		const p = path.join(work, "fonts_horizon.swf");
		fs.writeFileSync(p, res.buf);
		const f = fc.swfFont.dumpSwf(p).find((x) => x.id === 16);
		expect(!!f && f.codes.length === 1 && f.codes[0] === 32, "the slot parses as a DefineFont3 with only the space glyph");
	}
} finally {
	fs.rmSync(work, { recursive: true, force: true });
}
expect(/add_font_slot\.js/.test(rd("tools/build_fonts_horizon.ps1")) && /"16", \(Join-Path \$ttfDir "HorizonAerospace-Regular\.ttf"\)/.test(rd("tools/build_fonts_horizon.ps1")),
	"the font pack adds slot 16 and fills it from the Aerospace TTF");
expect(/HorizonAerospace\.otf/.test(rd("tools/instantiate_ofl_fonts.py")), "the pack converts the Aerospace OTF to TrueType");

if (failed) {
	console.error("\n" + failed + " failed, " + passed + " passed");
	process.exit(1);
}
console.log("\n" + passed + " passed");
