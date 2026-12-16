// Purpose: F11 APPEARANCE FONT is one dropdown. FontFace 0/1/2/3 and [Style]
// Font= still load and save; the row maps both keys to Game / Exo2 / Saira /
// Horizon Stellar / Titillium / Horizon Aerospace / Roboto / Semi. Aliases are fontconfig maps, not a
// second SWF load. Pins section 13 (no new poll / timer / UI-thread font I/O).
// Run: node tests/font_family_test.js
// Author: Moragar. Last modified: 2026-12-15.
"use strict";
const fs = require("fs");
const path = require("path");
const root = path.join(__dirname, "..");

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; console.log("ok  " + msg); return; }
	failed++;
	console.error("FAIL " + msg);
}
function rd(rel) {
	return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n");
}
function fnText(src, name) {
	const re = new RegExp("(?:private|public) function " + name + "\\(([^)]*)\\)[^{]*\\{");
	const m = re.exec(src);
	if (!m) throw new Error("missing function " + name);
	const brace = m.index + m[0].length - 1;
	let depth = 0;
	for (let p = brace; p < src.length; p++) {
		if (src[p] === "{") depth++;
		else if (src[p] === "}") { depth--; if (depth === 0) return { params: m[1], body: src.slice(brace + 1, p) }; }
	}
	throw new Error("unbalanced " + name);
}

const as = rd("actionscript/horizon_block.as");
const insert = rd("actionscript/hz51_insert.as");
const draw = rd("actionscript/hz51_draw.as");
const ini = rd("Interface/HorizonUI/HorizonUI.default.ini");
const hzc = rd("actionscript/comms/hzc_block.as");
const hzd = rd("actionscript/comms/hzd_block.as");
const hzs = rd("actionscript/scanner/hzs_block.as");
const hzq = rd("actionscript/favorites/hzq_main.as");
const fomod = rd("fomod/ModuleConfig.xml");
const cfg = rd("Interface/HorizonUI/fonts/fontconfig_horizon_families.txt");
const en = JSON.parse(rd("Data/SFSE/Plugins/HorizonUI/Localization/en.json"));

expect(/HZ_FONT_FAM_IDS:Array = \["Exo2","Saira","HorizonStellar","Titillium","HorizonAerospace"\]/.test(as),
	"Font family ids are Exo2 / Saira / Horizon Stellar / Titillium / Horizon Aerospace");
expect(/HZ_FONT_FAM_NAMES:Array = \["EXO 2","SAIRA","HORIZON STELLAR","TITILLIUM WEB","HORIZON AEROSPACE"\]/.test(as),
	"Font family labels keep the font names");
expect(/HZ_FONT_IDS:Array = \[1,2,0,3\]/.test(as),
	"FontFace 0/1/2/3 stay (game / Horizon family / Roboto / game semibold)");
expect(/HZ_FONT_PICK_IDS:Array = \["Game","Exo2","Saira","HorizonStellar","Titillium","HorizonAerospace","Roboto","Semi"\]/.test(as),
	"unified FONT tokens cover Game, the five Horizon families, Roboto, and Semi");
expect(/public var hzFontFam:String = "Exo2"/.test(as), "HUD default family is Exo2");
expect(/Font=Exo2/.test(ini), "default.ini [Style] Font=Exo2");
expect(/FontFace=1/.test(ini), "default.ini FontFace=1 (Exo 2)");
expect(/"k":"FontFace","l":"FONT","t":"l","vals":HZ_FONT_PICK_IDS/.test(insert)
	&& /"k":"FontFace","l":"FONT","t":"l","vals":HZ_FONT_PICK_IDS/.test(as),
	"F11 APPEARANCE has one FONT dropdown, spliced into the HUD");
expect(!/"l":"FONT FAMILY"/.test(insert) && !/"l":"FONT FAMILY"/.test(as),
	"FONT FAMILY is not a separate F11 row");

const fam = fnText(as, "hzFontFamNorm").body;
expect(/saira/.test(fam) && /orbitron/.test(fam) && /horizonstellar/.test(fam) && /titillium/.test(fam) && /return "Exo2"/.test(fam),
	"unknown Font= tokens keep Exo 2");
expect(/s == "orbitron" \|\| s == "horizonstellar"/.test(fam) && /return "HorizonStellar"/.test(fam),
	"Font=Orbitron and Font=HorizonStellar both load as Horizon Stellar; a save writes HorizonStellar");
const base = fnText(as, "hzFontHorizonBase").body;
expect(/\$Horizon_Font_Saira/.test(base) && /\$Horizon_Font_Stellar/.test(base)
	&& /\$Horizon_Font_Titillium/.test(base) && /\$Horizon_Font_Aerospace/.test(base) && /return "\$Horizon_Font"/.test(base),
	"FontFace 1 aliases are $Horizon_Font plus Saira / Horizon Stellar / Titillium / Horizon Aerospace");
const name = fnText(as, "hzFontName").body;
expect(/hzFontHorizonBase/.test(name) && /base != "\$Horizon_Font" && this\.hzFontProbe\("\$Horizon_Font"\)/.test(name),
	"a missing family falls back to Exo 2 then the game font");
expect(/hzFontFace == 3/.test(name) && /hzFontFace != 1 && this\.hzFontFace != 2/.test(name),
	"FontFace 0/2/3 do not use Font=");

const rows = fnText(as, "hz30FontRows").body;
expect(/id == "Game" \|\| id == "Semi"/.test(rows) && /offer = true/.test(rows),
	"Game font (and semibold) are always offered");
expect(/hzFontCovered\(id\)/.test(rows) && /savedPick == id/.test(rows) && /r0\.vals = ids/.test(rows),
	"FONT hides uncovered families unless that family is the saved pick (P2#3)");
expect(/hz51FontUnavailNote/.test(rows) && !/SetPend\.Font\s*=/.test(rows),
	"an uncovered Font= keeps the INI value and shows a short note");
expect(/function hzFontPickId/.test(as) && /face == 0/.test(fnText(as, "hzFontPickId").body)
	&& /return this\.hzFontFamNorm\(fam\)/.test(fnText(as, "hzFontPickId").body),
	"old FontFace 0/1/2/3 plus Font= map to one FONT token");
expect(/FontFace = 1/.test(fnText(as, "hzFontPickApply").body)
	&& /FontFace = 0/.test(fnText(as, "hzFontPickApply").body)
	&& /hzSetPend\.Font = this\.hzFontFamNorm/.test(fnText(as, "hzFontPickApply").body),
	"a FONT pick writes FontFace and Font= together");
expect(/function hzSetRowVal/.test(as) && /k\) == "FontFace"/.test(fnText(as, "hzSetRowVal").body)
	&& /hzFontPickCur/.test(fnText(as, "hzSetRowVal").body),
	"FONT paints the derived pick, not FontFace as an int");
expect(/hzSetListIdx\(r,this\.hzSetRowVal\(r\)\)/.test(fnText(as, "hzSetChange").body)
	&& /hzSetListIdx\(r,this\.hzSetRowVal\(r\)\)/.test(fnText(draw, "hz51OpenDrop").body)
	&& /r\.dis \? r\.dv : this\.hzSetRowVal\(r\)/.test(fnText(draw, "hz51DrawList").body),
	"list paint / cycle / open-drop use hzSetRowVal so a hidden saved Horizon Stellar is not index 0");
expect(/k == "FontFace"/.test(fnText(insert, "hz51DropPick").body)
	&& /hzFontPickApply/.test(fnText(insert, "hz51DropPick").body),
	"dropdown pick writes both INI keys through hzFontPickApply");
expect(/function hzFontFamLive/.test(as) && /HZ_FONT_FALLBACK/.test(fnText(as, "hzFontFamLive").body)
	&& /return "Saira"/.test(fnText(as, "hzFontFamLive").body)
	&& !/return "Exo2"/.test(fnText(as, "hzFontFamLive").body),
	"uncovered Font= live-falls back to Saira then Titillium, not Exo 2 blindly");
expect(/function hzFontText/.test(as) && /hzFontLive != "HorizonStellar"/.test(fnText(as, "hzFontText").body)
	&& !/hzFontFamLive\(\)/.test(fnText(as, "hzFontText").body),
	"punctuation substitution reads the cached live family, not a coverage resolve");
expect(/t\.text = this\.hzFontText\(txt\)/.test(fnText(as, "hzT").body)
	&& /full = this\.hzFontText\(full\)/.test(fnText(as, "hzFitText").body)
	&& /t\.text = this\.hzFontText\(txt\)/.test(fnText(as, "hzWT").body),
	"Horizon Stellar substitution is at set-text time (hzT / hzWT / hzFitText)");
expect(/hzCmpCenter\.text = HZ_CARD\[idx\] \+ " " \+ this\.hzMid/.test(as),
	"compass ticks use a cached hzMid, not hzFontText");
{
	const i = as.indexOf("this.hzCmpCenter.text = HZ_CARD");
	expect(i >= 0 && as.slice(i, i + 160).indexOf("hzFontText") < 0,
		"compass heading assign does not walk the string");
}
expect(/private var hzMid:String/.test(as) && /private function hzDot\(d:Sprite, col:uint\)/.test(as),
	"middot cache is hzMid; status-dot painter stays hzDot");
expect(!/this\.hzDot\s*=/.test(as), "painter slot is never assigned a string");
expect(/function hzFontApply/.test(as) && /hzFontApply\(\)/.test(fnText(insert, "hzSetL10n").body),
	"language apply refreshes the live family and hzMid once");
expect(/this\.hzFontApply\(\);/.test(fnText(as, "hzOnIni").body),
	"INI load resolves the live family once after the whole file");
expect(/if\(fontDirty\) \{ this\.hzFontApply\(\); \}/.test(fnText(as, "hzSetLive").body)
	&& !/this\.hzFontApply\(\);/.test(fnText(as, "hzSetLive").body.replace("if(fontDirty) { this.hzFontApply(); }", "")),
	"F11 live apply re-resolves only when Font, FontFace, or Language changed");
expect(!/hzFontFamLive\(\)/.test(fnText(as, "hzFontHorizonBase").body)
	&& /this\.hzFontLive/.test(fnText(as, "hzFontHorizonBase").body),
	"FontFace 1 alias reads the cached live family");
expect(/hz51FontUnavailNote/.test(fnText(as, "hz30FontRows").body)
	&& /Using \{font\}/.test(fnText(as, "hz51FontUnavailNote").body),
	"uncovered FONT note names the cached live face");
expect(/HZ_FONT_COVER:Object/.test(as) && /HZ_ORB_FROM:Array/.test(as),
	"HUD carries the generated coverage table");
expect(/function hzcFontFamLive/.test(hzc) && /function hzdFontFamLive/.test(hzd)
	&& /function hzsFontFamLive/.test(hzs) && /function hzqFontFamLive/.test(hzq),
	"modules live-resolve Font= from the same table");
expect(/function hzcFontApply/.test(hzc) && /hzcFontLive != "HorizonStellar"/.test(fnText(hzc, "hzcFontText").body)
	&& /function hzsFontApply/.test(hzs) && /hzsFontLive != "HorizonStellar"/.test(fnText(hzs, "hzsFontText").body)
	&& /function hzdFontApply/.test(hzd) && /function hzqFontApply/.test(hzq),
	"modules cache the covering family on INI/language apply, not per set-text");
expect(/k == "used"/.test(fnText(hzc, "hzcSetL10n").body) && /k == "used"/.test(fnText(hzd, "hzdSetL10n").body),
	"comms and dialogue store used so coverage can hide Horizon Stellar for Polish");

expect(/case "font": this\.hzFontFam = this\.hzFontFamNorm\(v\); break;/.test(as),
	"INI reader stores Font=");
expect(/"Font":this\.hzFontFam/.test(fnText(as, "hzSetCurrent").body),
	"OK writes Font from hzFontFam");
expect(/p\.Font != undefined/.test(fnText(as, "hzSetLive").body),
	"live apply stores Font (no file I/O)");
expect(/Font=" \+ this\.hzFontFamNorm/.test(fnText(as, "hzBuildIniText").body),
	"F11 save writes Font=");
expect(/"Font":"Exo2"/.test(as), "HZ_SET_DEF Font=Exo2");

expect(/String\(r\.k\) == "FontFace" \|\| String\(r\.k\) == "Font"/.test(fnText(insert, "hz51LocOne").body),
	"FONT option names stay Exo 2 / Saira / Horizon Stellar / Titillium Web (not slugged into details)");
expect(/case "FontFace": return "Font for Horizon text\. Game font is the game/.test(fnText(insert, "hz51Help").body),
	"Setting Details for FONT cover Game font and the Horizon faces");
expect(!/case "Font":/.test(fnText(insert, "hz51Help").body),
	"FONT FAMILY no longer has its own Setting Details case");
expect(/k == "FontFace" \|\| k == "Font" \|\| k == "TextScale"/.test(fnText(draw, "hz51PvKind").body),
	"FONT is a theme / typography live preview");

expect(/function hzcFontHorizonBase/.test(hzc) && /HZC_STR[\s\S]*"Font":1/.test(hzc),
	"comms reads [Style] Font=");
expect(/function hzdFontHorizonBase/.test(hzd) && /HZD_STR[\s\S]*"Font":1/.test(hzd),
	"dialogue reads [Style] Font=");
expect(/function hzsFontHorizonBase/.test(hzs) && /k == "font"/.test(hzs),
	"scanner reads [Style] Font=");
expect(/function hzqFontHorizonBase/.test(hzq) && /k == "font"/.test(hzq),
	"quick menu reads [Style] Font=");

const hosts = [
	["actionscript/imp/imp/scripts/HUDMessagesMenu.as", "hzcFontHorizonBase"],
	["actionscript/imp/imp-Lrg/scripts/HUDMessagesMenu.as", "hzcFontHorizonBase"],
	["actionscript/imp/dimp/scripts/DialogueMenu.as", "hzdFontHorizonBase"],
	["actionscript/imp/dimp-Lrg/scripts/DialogueMenu.as", "hzdFontHorizonBase"],
	["actionscript/imp/simp_monoclemenu/MonocleMenu.as", "hzsFontHorizonBase"],
	["actionscript/imp/simp_monoclemenu_lrg/MonocleMenu.as", "hzsFontHorizonBase"],
	["actionscript/favorites/imp/pimp_favoritesmenu/FavoritesMenu.as", "hzqFontHorizonBase"],
	["actionscript/favorites/imp/pimp_favoritesmenu_lrg/FavoritesMenu.as", "hzqFontHorizonBase"]
];
for (const [rel, fn] of hosts) {
	expect(rd(rel).indexOf("function " + fn) >= 0, path.basename(path.dirname(rel)) + "/" + path.basename(rel) + " carries " + fn);
}

expect(/\$Horizon_Font_Saira/.test(cfg) && /\$Horizon_Font_Stellar/.test(cfg)
	&& /\$Horizon_Font_Titillium/.test(cfg) && /\$Horizon_Font_Aerospace/.test(cfg),
	"pack-time fontconfig maps the extra family aliases");
expect(/Do not load extra/.test(cfg) && /FontLibs at runtime/.test(cfg),
	"fontconfig note: no runtime FontLib load");
expect(/Saira, Horizon Stellar, and Titillium Web/.test(fomod),
	"FOMOD Font plugin lists Saira / Horizon Stellar / Titillium Web");
expect(/Enables FONT in the F11 settings window/.test(fomod) && !/FONT FAMILY/.test(fomod),
	"FOMOD Font plugin describes one FONT dropdown");

const ofl = [
	"Interface/HorizonUI/fonts/exo2/OFL.txt",
	"Interface/HorizonUI/fonts/saira/OFL.txt",
	"Interface/HorizonUI/fonts/orbitron/OFL.txt",
	"Interface/HorizonUI/fonts/titilliumweb/OFL.txt"
];
for (const rel of ofl) {
	expect(fs.existsSync(path.join(root, rel)), rel + " is the SIL OFL");
}
expect(fs.existsSync(path.join(root, "Interface/HorizonUI/fonts/saira/Saira-Variable.ttf")),
	"Saira TTF is bundled");
expect(fs.existsSync(path.join(root, "Interface/HorizonUI/fonts/orbitron/Orbitron-Variable.ttf")),
	"the upstream Orbitron TTF is bundled; the registered family is Horizon Stellar");
expect(fs.existsSync(path.join(root, "Interface/HorizonUI/fonts/horizon-stellar/HorizonStellar-Variable.ttf")),
	"the Horizon Stellar derivative (SIL OFL) is bundled next to it");
expect(fs.existsSync(path.join(root, "Interface/HorizonUI/fonts/nasal/Nasal.otf"))
	&& fs.existsSync(path.join(root, "Interface/HorizonUI/fonts/horizon-aerospace/HorizonAerospace.otf")),
	"Nasal (CC0) and the Horizon Aerospace derivative (CC0) are bundled");
expect(fs.existsSync(path.join(root, "Interface/HorizonUI/fonts/titilliumweb/TitilliumWeb-Regular.ttf")),
	"Titillium Web Regular TTF is bundled");
expect(fs.existsSync(path.join(root, "Interface/HorizonUI/fonts/exo2/Exo2-Variable.ttf")),
	"Exo 2 TTF is bundled");

expect(!en.settings.ui.font_family, "en.json has no leftover settings.ui.font_family");
expect(en.settings.ui.not_available_for_this_language === "Not available for this language.",
	"en.json has the uncovered-family note");
expect(en.settings.ui.using_font === "Using {font}.", "en.json names the live fallback face");
expect(en.settings.details.FontFace && /Game font/.test(en.settings.details.FontFace)
	&& /uses Saira, then Titillium Web/.test(en.settings.details.FontFace)
	&& !/draws Exo 2/.test(en.settings.details.FontFace) && !en.settings.details.Font,
	"en.json FontFace details name the Saira then Titillium Web fallback");
const detailLangs = ["en", "de", "fr", "it", "es", "es-mx", "ja", "pl", "pt-br", "zh-cn"];
const oldLie = /draws Exo 2|dessine Exo 2|dibuja Exo 2|zeichnet Exo 2|rysuje Exo 2|画成 Exo 2/;
for (const code of detailLangs) {
	const loc = JSON.parse(rd("Data/SFSE/Plugins/HorizonUI/Localization/" + code + ".json"));
	const details = loc.settings && loc.settings.details && loc.settings.details.FontFace;
	const sairaAt = String(details).indexOf("Saira");
	const titiAt = String(details).indexOf("Titillium Web");
	expect(!!details && sairaAt >= 0 && titiAt > sairaAt && !oldLie.test(details),
		code + ".json Setting Details describe Saira, then Titillium Web");
}
expect(/uses Saira, then Titillium Web/.test(fnText(insert, "hz51Help").body)
	&& !/draws Exo 2/.test(fnText(insert, "hz51Help").body)
	&& /uses Saira, then Titillium Web/.test(fnText(as, "hz51Help").body),
	"F11 Setting Details fallback matches the JSON");
expect(en.settings.line.FontFace && !en.settings.line.Font,
	"en.json has settings.line.FontFace and no leftover settings.line.Font");
expect(/FONT dropdown/.test(rd("docs/localization/LOCALIZATION_PLAN.md"))
	&& /one dropdown/.test(rd("README.md")),
	"docs and README mention one FONT dropdown");

const pick = fnText(as, "hzFontHorizonBase").body + fnText(as, "hzFontFamNorm").body
	+ fnText(as, "hzFontFamLive").body + fnText(as, "hzFontCovered").body
	+ fnText(as, "hzFontText").body + fnText(as, "hzFontApply").body
	+ fnText(as, "hzFontPickId").body + fnText(as, "hzFontPickApply").body
	+ fnText(as, "hzFontPickCur").body + fnText(as, "hzSetRowVal").body
	+ fnText(as, "hzSetLive").body + fnText(as, "hz30FontRows").body;
expect(!/new Timer/.test(pick) && !/setInterval/.test(pick) && !/URLLoader/.test(pick)
	&& !/addEventListener/.test(pick) && !/ENTER_FRAME/.test(pick),
	"section 13: Font= switch is an alias, not a new timer or FontLib load");
expect(!/parseCmap|readUInt16BE|readFile/.test(pick),
	"section 13: coverage is a const table, no UI-thread font I/O");
expect(/hzFontLive = this\.hzFontFamLive/.test(fnText(as, "hzFontApply").body)
	&& !/hzFontFamLive\(\)/.test(fnText(as, "hzFontText").body + fnText(as, "hzFontHorizonBase").body),
	"section 13: covering font is resolved in hzFontApply and read from hzFontLive");
expect(!/charCodeAt/.test(fnText(as, "hzFontCovered").body) && /b & 2/.test(fnText(as, "hzFontCovered").body),
	"section 13: coverage lookup is a cached bitmask compare, not a glyph scan");
expect(/hzFrameN % 300 == 150/.test(as) && /hzFontRetry < 6/.test(as),
	"section 13: late font registration still uses the existing 6-try probe, no extra timer");
expect(!/ENTER_FRAME/.test(insert) && !/setInterval/.test(draw) && !/new Timer/.test(insert),
	"section 13: insert/draw add no per-frame timers for the Font row");
expect(/o\.twFam === this\.hzFontFam/.test(fnText(as, "hzTW").body),
	"section 13: hzTW cache misses when Font= changes (no per-tick remap)");
expect(/this\.hzFontFam !== this\.hzQsFam/.test(fnText(as, "hzQsSame").body),
	"section 13: quest change-only misses when Font= changes");

if (failed) {
	console.error("\n" + failed + " failed, " + passed + " passed");
	process.exit(1);
}
console.log("\n" + passed + " passed");
