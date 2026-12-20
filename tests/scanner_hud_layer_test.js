// 0.44.3 scanner first-open rebuild.
// The drawing layer lives on the persistent HUD movie. MonocleMenu is a thin host that packs provider data.
// Run: node tests/scanner_hud_layer_test.js
// Author: Moragar. Last modified: 2026-12-20.
"use strict";

const fs = require("fs");
const path = require("path");
const R = require("./lib/r3");

const root = R.root;
const expect = R.expect;
function rd(rel) { return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n"); }
function body(src, name) { const f = R.fnText(src, name); return f ? f.body : ""; }

const HUD = R.stripComments(rd("actionscript/horizon_block.as"));
const DRAW = R.stripComments(rd("actionscript/scanner/hzs_block.as"));
const HOST = R.stripComments(rd("actionscript/scanner/hzs_host.as"));
const DLL = rd("src/main.cpp");
const HOSTS = ["actionscript/imp/simp_monoclemenu/MonocleMenu.as", "actionscript/imp/simp_monoclemenu_lrg/MonocleMenu.as"];

// persistent layer
expect(/try \{ this\.hzsHudReady\(\); \}/.test(HUD), "HUD ready builds the scanner layer once");
expect(/this\.hzsTick\(null\)/.test(body(HUD, "hz40Frame")), "the existing HUD frame calls the scanner tick");
expect(/if\(on\) \{ this\.hzsHudOpen\(\); \} else \{ this\.hzsHudClose\(\); \}/.test(body(HUD, "hz40SetScan")), "scan open and close are edges on the HUD");
expect(!/ENTER_FRAME/.test(body(DRAW, "hzsInit")), "HUD scanner init adds no ENTER_FRAME listener");
expect(!/hzsRead\(/.test(body(DRAW, "hzsInit")) && !/hzs37IniRead/.test(body(DRAW, "hzsInit")), "HUD scanner init does not read settings files");
expect(!/font\.marker/.test(body(DRAW, "hzsInit")), "HUD scanner init does not probe font.marker");
expect(/this\.hzsCfgFromHud\(\)/.test(body(DRAW, "hzsInit")) && /this\.hzsPoolWarm\(\)/.test(body(DRAW, "hzsInit")), "HUD ready copies cached config and warms the text pool");
expect(/if\(!this\.hzsScanOn && this\.hzsAlpha <= 0\.01\) \{ return; \}/.test(body(DRAW, "hzsTick")), "a hidden scanner layer returns before draw work");
expect(/if\(!this\.hzsScanOn\) \{ return; \}/.test(body(DRAW, "hzHudScanPack")), "a pack that arrives after close is ignored");
expect(/this\.hzsTrTf == null/.test(body(DRAW, "hzsTr")), "translation reuses one TextField");
expect(/this\.hzFontProbe\(n\)/.test(body(DRAW, "hzsProbe")), "font probes use the HUD cache");

// thin host lifecycle
expect(/public function hzsHostPack\(/.test(HOST) && /public function hzsHostRev\(/.test(HOST), "the host answers pack and revision");
expect(!/hzsDrawPanel|hzs37IniRead|font\.marker|GlobalFunc\.SetText/.test(HOST), "the host draws no panels, reads no INI, and translates no keys");
expect(/addEventListener\(Event\.ENTER_FRAME,this\.hzsHostTick\)/.test(body(HOST, "hzsInit")), "the host keeps the existing scanner-movie frame listener");
expect(/this\.hzsHostMarkSig\(\)/.test(body(HOST, "hzsHostTick")) && /this\.hzsHostBtnSig\(\)/.test(body(HOST, "hzsHostTick")), "marker moves and button labels bump the host revision");
expect(/this\.hzsHostBump\(\)/.test(body(HOST, "hzsHostOnPD")), "pick data bumps the host revision");
expect(/this\.hzsHostBump\(\)/.test(body(HOST, "hzsOnOpened")), "open complete bumps the host revision");
for (const rel of HOSTS) {
	const movie = rd(rel);
	expect(movie.indexOf("public function hzsHostPack") > 0, path.basename(path.dirname(rel)) + " carries hzsHostPack");
	expect(movie.indexOf("hzsDrawPanel") < 0, path.basename(path.dirname(rel)) + " does not carry hzsDrawPanel");
	expect(fs.readFileSync(path.join(root, rel), "utf8").indexOf("\r\n") >= 0, path.basename(path.dirname(rel)) + " keeps CRLF");
}

// DLL bridge: pull on the scanner movie, push on the HUD, only when the revision changes
expect(/void ScanHostPull\(\)/.test(DLL) && /void ScanHostPush\(\)/.test(DLL), "the DLL copies the host pack");
expect(/hzsHostRev/.test(DLL) && /hzHudScanPack/.test(DLL), "the DLL reads hzsHostRev and calls hzHudScanPack");
expect(/nowRev == g_scanHostRev/.test(DLL), "an unchanged revision does not copy the pack again");
expect(/g_scanHostRev == g_scanHostSent/.test(DLL), "an unchanged revision does not push the pack again");
expect(/try \{ ScanHostPull\(\); \}/.test(DLL) && /try \{ ScanHostPush\(\); \}/.test(DLL), "pull runs on the scanner advance and push runs on the HUD poll");
expect(!/Timer|setTimeout|ENTER_FRAME/.test(DLL.slice(DLL.indexOf("void ScanHostPull"), DLL.indexOf("void ScanHostPull") + 1800)), "the host bridge adds no timer");

// F11 Arrange, including the item card
expect(/ScanCardX/.test(HUD) && /ScanCardY/.test(HUD), "HUD keeps ScanCardX and ScanCardY");
expect(/this\.hzScUserAt\(/.test(body(HUD, "hzScCardAt")), "a saved item-card spot still goes through hzScUserAt");
expect(/try \{ if\(this\.hzsL != null\) \{ this\.hzsCfgFromHud\(\); \} \}/.test(body(HUD, "hz40SetLive")), "F11 live apply recopies scanner config");
expect(/try \{ if\(this\.hzsL != null\) \{ this\.hzsCfgFromHud\(\); \} \}/.test(body(HUD, "hz40ParseIni")), "an INI reload recopies scanner config");

// font and language invalidation
expect(/this\.hzsCfgFromHud\(\)/.test(body(HUD, "hzFontApply")), "a font change recopies scanner config");
expect(/this\.hzsSetL10n\(s\)/.test(body(HUD, "hzSetL10n")), "a language change forwards the localization payload");
expect(/this\.hzsTrC = \{\}/.test(body(DRAW, "hzsSetL10n")), "a language change clears the scanner translation cache");
expect(/this\.hzsFontOk = \{\}/.test(body(DRAW, "hzsFontApply")), "a font change clears the scanner probe cache");

// loot card open path
expect(/var xs:Array = this\.hzScXs/.test(body(HUD, "hzScTry")) && /xs\.length = 0/.test(body(HUD, "hzScTry")), "placement search reuses the candidate arrays");
expect(/var lo:int = 1/.test(HUD) && /Same row count as stepping down from 5/.test(rd("actionscript/horizon_block.as")), "container row count uses the tallest list that still fits");
expect(/ScanCardX/.test(body(HUD, "hzScCardAt")) && /ScanCardY/.test(body(HUD, "hzScCardAt")), "loot-card placement still keys on ScanCardX and ScanCardY");

// pack format: tagged serializer on the host, tagged parser on the HUD
expect(rd("actionscript/scanner/hzs_host.as").indexOf('return "o{"') >= 0 && rd("actionscript/scanner/hzs_block.as").indexOf('if(c == "o")') >= 0, "host objects use the tagged pack the HUD parser reads");
expect(/split\(","\)/.test(body(HOST, "hzsHostEsc")) && /ch == ","/.test(body(DRAW, "hzsHostParseAt")), "commas inside names are escaped before the pack is split");

// open and close on a small HUD stand-in
{
	const h = {
		hz30Mod: { scanner: 1 },
		hzsL: { visible: false, alpha: 0 },
		hzsScanOn: false,
		hzsCfgFromHud() { this.cfg = (this.cfg || 0) + 1; },
		hzsHudReady() { this.ready = (this.ready || 0) + 1; },
	};
	R.bind(h, DRAW, "hzsHudOpen");
	R.bind(h, DRAW, "hzsHudClose");
	h.hzsHudOpen();
	expect(h.hzsScanOn === true && h.hzsL.visible === true && h.cfg === 1, "open shows the prebuilt layer and recopies config");
	h.hzsMD = { s: 1 };
	h.hzsHudClose();
	expect(h.hzsScanOn === false && h.hzsL.visible === false && h.hzsMD == null && h.hzsHostLive === false, "close hides the layer and drops the scan snapshot");
	h.hzsHudOpen();
	expect(h.ready == null && h.cfg === 2, "a second open does not rebuild the layer");
}

R.finish("scanner_hud_layer");
