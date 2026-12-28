// 0.44.3 scanner first-open rebuild.
// The drawing layer lives on the persistent HUD movie. MonocleMenu is a thin host that packs provider data.
// Run: node tests/scanner_hud_layer_test.js
// Author: Moragar. Last modified: 2026-12-24.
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
expect(/if\(!this\.hzsScanOn\) \{ return false; \}/.test(body(DRAW, "hzHudScanPack")), "a pack that arrives after close is not marked delivered");
expect(/applied\.GetBoolean\(\)/.test(DLL) && /hzsHudNeedsPack/.test(DLL), "the DLL resends a pack the open scanner layer has not applied");
expect(/this\.hzsTrTf == null/.test(body(DRAW, "hzsTr")), "translation reuses one TextField");
expect(/this\.hzFontProbe\(n\)/.test(body(DRAW, "hzsProbe")), "font probes use the HUD cache");

// thin host lifecycle
expect(/public function hzsHostPack\(/.test(HOST) && /public function hzsHostRev\(/.test(HOST), "the host answers pack and revision");
expect(!/public function hzsHostMotion\(/.test(HOST) && !/public function hzsHostMotRev\(/.test(HOST), "the host no longer answers a marker motion snapshot");
expect(/public function hzsHostDist\(/.test(HOST) && /public function hzsHostDistRev\(/.test(HOST), "the host answers RANGE distance and distance revision");
expect(/public function hzHudScanDist\(/.test(DRAW) && !/this\.hzsDirty = true/.test(body(DRAW, "hzHudScanDist")), "distance apply updates RANGE without dirtying scanner cards");
expect(!/function hzHudScanMotion\(/.test(DRAW) && !/hzHudScanMotion/.test(DLL) && !/ScanHostMotionPush/.test(DLL), "the C++ marker motion relay is gone");
expect(!/hzsDrawPanel|hzs37IniRead|font\.marker/.test(HOST), "the host reads no INI and does not carry the HUD drawing panels");
expect(/function hzsHostDrawHover\(/.test(HOST) && /HUDRolloverData/.test(HOST) && /hzsHostOnRoll/.test(HOST), "the host draws hover aim, the world tag, and the rollover card on MonocleMenu");
expect(/this\.hzsP\.Tag\.visible = false/.test(body(DRAW, "hzsTick")) && /this\.hzsP\.Info\.visible = false/.test(body(DRAW, "hzsTick")) && /this\.hzsP\.Social\.visible = false/.test(body(DRAW, "hzsTick")), "the HUD tick hides the hover tag, scan-info card, and person strip");
expect(/n == "Info" \|\| n == "Social"/.test(body(DRAW, "hzsDrawAll")), "the HUD poll does not redraw the hover Info or Social cards");
expect(/public function hzsHostRangeRev\(/.test(HOST) && /public function hzsHostRanges\(/.test(HOST) && /public function hzHudScanRanges\(/.test(DRAW) && !/this\.hzsDirty = true/.test(body(DRAW, "hzHudScanRanges")), "marker ranges travel on a compact snapshot that does not dirty cards");
expect(/hzsHostRangeRev/.test(DLL) && /hzHudScanRanges/.test(DLL) && /ScanHostRangePush/.test(DLL), "the DLL copies compact marker ranges and pushes them to the HUD");
expect(/uiHandle/.test(body(HOST, "hzsHostMkKey")) && /hzsHostMkMap/.test(HOST) && /hzsHostMkKey/.test(body(HOST, "hzsHostDrawMarks")) && /hzsHostMkKey/.test(body(HOST, "hzsHostRangeSample")) && /hzsHudMkKey/.test(body(DRAW, "hzHudScanRanges")), "marker slots and range snapshots use the same uiHandle key");
expect(/slot\.key = null/.test(body(HOST, "hzsHostSetStyle")) && !/hzsHostMkMap = \{\}/.test(body(HOST, "hzsHostSetStyle")), "a style change reuses marker sprites instead of orphaning them");
expect(/hzsHostAimApply/.test(body(HOST, "hzsHostDistSample")) && /PICK_TYPE_NPC/.test(body(HOST, "hzsHostDistSample")), "an NPC distance change re-evaluates body aim");
expect(/bPickBountyAccepted/.test(body(HOST, "hzsHostHoverSig")) && /uBountyAmount/.test(body(HOST, "hzsHostHoverSig")), "the hover signature includes bounty accepted and bounty amount");
expect(/ScanInfoX/.test(body(DRAW, "hzsWorldMarkStyle")) && /ScanSocialX/.test(body(DRAW, "hzsWorldMarkStyle")) && /BOUNTY ACCEPTED/.test(body(DRAW, "hzsWorldMarkStyle")), "style sync carries card layout and localized hover labels");
expect(/220 \* k/.test(body(HOST, "hzsHostPlaceCard")) && /defRight \? sh - M - hh : sh - M - hh - 220 \* k/.test(body(HOST, "hzsHostPlaceCard")), "default ScanInfo sits above the left Planet and Bioscan stack");
expect(/hzsHostLabNoBounty/.test(body(HOST, "hzsHostPaintSocial")) && /hzsHostLabPerson/.test(body(HOST, "hzsHostPaintSocial")) && /bPickHasBounty/.test(body(HOST, "hzsHostPaintSocial")), "the person strip shows NO BOUNTY or the bounty row from the original Social card");
expect(/drawRoundRect/.test(body(HOST, "hzsHostBox")) && !/lineTo\(w - r,0\)/.test(body(HOST, "hzsHostBox")) && /r \* 2/.test(body(HOST, "hzsHostBox")), "hover cards use a filled rounded ring, not a chamfered outline");
expect(/hzsHostRangeHoverSig/.test(body(HOST, "hzsHostDrawHover")) && !/hzsHostDistN/.test(body(HOST, "hzsHostHoverSig")), "a RANGE meter change does not rebuild the hover tag, Info card, or person strip");
expect(/PERSON/.test(body(DRAW, "hzsWorldMarkStyle")) && /No bounty/.test(body(DRAW, "hzsWorldMarkStyle")) && /TEMPERAMENT/.test(body(DRAW, "hzsWorldMarkStyle")), "style sync carries the original Social and Info labels");
expect(/CONTRABAND/.test(body(DRAW, "hzsWorldMarkStyle")) && /STEALING/.test(body(DRAW, "hzsWorldMarkStyle")) && /TAGGED/.test(body(DRAW, "hzsWorldMarkStyle")) && /DEAD/.test(body(DRAW, "hzsWorldMarkStyle")) && /DISEASED/.test(body(DRAW, "hzsWorldMarkStyle")), "style sync carries localized world-tag flag labels");
expect(/RARE/.test(body(DRAW, "hzsWorldMarkStyle")) && /EPIC/.test(body(DRAW, "hzsWorldMarkStyle")) && /LEGENDARY/.test(body(DRAW, "hzsWorldMarkStyle")) && /EXOTIC/.test(body(DRAW, "hzsWorldMarkStyle")), "style sync carries localized flora rarity labels");
expect(/hzsHostFlagLab/.test(body(HOST, "hzsHostPaintTag")) && /hzsHostLabRare/.test(body(HOST, "hzsHostPaintInfo")) && /hzsHostLabLegend/.test(body(HOST, "hzsHostPaintInfo")), "the host paints flag and rarity text from the style-synced labels");
expect(!/tpx \+ tw \* tk/.test(body(DRAW, "hzsDrawRet")) || /return;\s*\n\s*var tgk/.test(body(DRAW, "hzsDrawRet")), "HUD reticle draw returns before the hidden tag and does not paint a live leader");
expect(/addEventListener\(Event\.ENTER_FRAME,this\.hzsHostTick\)/.test(body(HOST, "hzsInit")), "the host keeps the existing scanner-movie frame listener");
expect(/this\.hzsHostDistSample\(\)/.test(body(HOST, "hzsHostTick")) && !/this\.hzsHostBump\(\)/.test(body(HOST, "hzsHostDistSample")), "the existing host tick samples RANGE distance without a content bump");
expect(/this\.hzsHostFdLive\(\)/.test(body(HOST, "hzsHostTick")) && /this\.hzsHostDrawMarks\(\)/.test(body(HOST, "hzsHostTick")), "the existing host tick reads the live freq payload and draws POI markers on MonocleMenu");
expect(/GetDataFromClient\("MonocleMenuFreqData"\)/.test(body(HOST, "hzsHostFdLive")), "the host reads the live MonocleMenuFreqData payload");
expect(/localToGlobal/.test(body(HOST, "hzsHostDrawMarks")) && /fScreenXPct/.test(body(HOST, "hzsHostDrawMarks")), "host marker draw uses the 0.43.4 holder transform and live screen percents");
expect(!/this\.hzsDrawMarks\(\)/.test(body(DRAW, "hzsTick")) && /this\.hzsP\.Marks\.visible = false/.test(body(DRAW, "hzsTick")), "the HUD scanner tick hides HUD marker sprites and does not draw world markers");
expect(/public function hzsHostDiag\(/.test(HOST) && /scanner: motion close/.test(DLL), "scanner close writes one motion diagnostic line");
expect(/public function hzsHostSetMarks\(/.test(HOST) && /hzsHostMarksOn/.test(body(HOST, "hzsHostDrawMarks")), "the scanner movie draws POI markers only when the HUD marker setting is on");
expect(/public function hzsWorldMarksOn\(/.test(DRAW) && /hzsWorldMarksOn/.test(DLL) && /hzsHostSetMarks/.test(DLL), "the DLL copies the HUD marker setting to the scanner movie");
expect(/public function hzsWorldMarkStyle\(/.test(DRAW) && /hzsWorldMarkStyle/.test(DLL) && /public function hzsHostSetStyle\(/.test(HOST) && /hzsHostSetStyle/.test(DLL), "the DLL copies the HUD marker accent, face, and units to the scanner movie");
expect(/embedFonts = true/.test(body(HOST, "hzsHostMkPaint")) && /setTextFormat/.test(body(HOST, "hzsHostMkPaint")) && /hzsHostAcc/.test(body(HOST, "hzsHostMkPaint")) && /60 \* i \+ 30/.test(body(HOST, "hzsHostMkPaint")), "marker paint embeds the scanner face and draws the 0.43.4 hex");
expect(/hzsHostFontOk/.test(body(HOST, "hzsHostFaceOf")) && /hzsHostGameFont/.test(body(HOST, "hzsHostFaceOf")), "marker face falls back when MonocleMenu cannot embed the HUD face");
expect(/public function hzsHostFontDiag\(/.test(HOST) && /scanner: marker font/.test(DLL) && /enumerateFonts\(false\)/.test(HOST), "scanner open logs the marker face, enumerateFonts hit, and embedFonts");
expect(/hzsHostMkText/.test(body(HOST, "hzsHostDrawMarks")) && !/graphics\.clear/.test(body(HOST, "hzsHostMkText")), "a distance-only change updates the existing text field and does not redraw the icon");
expect(/needDiag/.test(DLL) && /ScanHostDiagCache/.test(DLL), "the host close snapshot is cached without a per-frame diagnostic Invoke");
expect(!/hzsHostMarkSig/.test(HOST) && !/fScreenXPct/.test(body(HOST, "hzsHostTick")), "marker screen points do not bump the content revision");
expect(/this\.hzsHostHoldSig\(\)/.test(body(HOST, "hzsHostTick")) && /this\.hzsHostBtnSig\(\)/.test(body(HOST, "hzsHostTick")), "holder transform and button labels bump the host revision only when they change");
expect(/this\.hzsHostSub\("MonocleMenuData"/.test(body(HOST, "hzsInit")) && /this\.hzsHostSub\("MonocleMenuFreqData"/.test(body(HOST, "hzsInit")) && /this\.hzsHostSub\("MonoclePickRefData"/.test(body(HOST, "hzsInit")) && /this\.hzsHostSub\("MonocleKnownResourcesData"/.test(body(HOST, "hzsInit")), "the host subscribes to the four Monocle providers HUDMenu does not receive");
expect(!/hzsHostOnCmp|hzsHostOnEnv|hzsHostOnLoc/.test(HOST), "the host does not pack compass or environment providers");
expect(/hzsHostFdSigOf/.test(HOST) && !/iScanDistance/.test(body(HOST, "hzsHostFdSigOf")) && !/fScreenXPct/.test(body(HOST, "hzsHostFdSigOf")) && !/uRangeM/.test(body(HOST, "hzsHostFdSigOf")), "freq content signature ignores scan distance, marker screen percents, and one-meter ranges");
expect(/this\.hzsHostSub\("MonocleEventsData"/.test(body(HOST, "hzsInit")), "the host still hears the scan-complete event");
expect(/aLegendaryMods/.test(body(HOST, "hzsOnPickApplied")) && /continue/.test(body(HOST, "hzsOnPickApplied")), "the applied pick copy drops unused legendary-mod rows");
expect(/this\.hzsHostBump\(\)/.test(body(HOST, "hzsOnPickApplied")), "an applied pick bumps the host revision");
expect(/this\.hzsHostBump\(\)/.test(body(HOST, "hzsOnOpened")), "open complete bumps the host revision");
expect(!/this\.hzsSub\("MonocleMenuData"/.test(body(DRAW, "hzsHudProv")) && !/this\.hzsSub\("MonocleMenuFreqData"/.test(body(DRAW, "hzsHudProv")) && /this\.hzsSub\("HudCompassData"/.test(body(DRAW, "hzsHudProv")) && /this\.hzsSub\("LocalEnvironmentData"/.test(body(DRAW, "hzsHudProv")), "the HUD scanner layer keeps the five HUD-owned providers and does not subscribe to Monocle card providers");
expect(/GetDataFromClient/.test(body(DRAW, "hzsHudTake")) && /p\.dataReady/.test(body(DRAW, "hzsHudTake")) && /this\.hzsHudPeek\(\)/.test(body(DRAW, "hzsHudOpen")), "scanner open peeks the current HUD provider payloads");
expect(!/this\.hzsDirty = true/.test(body(DRAW, "hzsOnFD")) && !/this\.hzsDirty = true/.test(body(DRAW, "hzsOnCmp")), "freq and compass events do not dirty the whole scanner");
expect(/k == "md"/.test(body(DRAW, "hzHudScanPack")) && /k == "fd"/.test(body(DRAW, "hzHudScanPack")) && /k == "pd"/.test(body(DRAW, "hzHudScanPack")) && /k == "rd"/.test(body(DRAW, "hzHudScanPack")) && !/k == "cmp"/.test(body(DRAW, "hzHudScanPack")) && !/k == "mk"/.test(body(DRAW, "hzHudScanPack")), "the HUD pack reader applies Monocle card lines and ignores compass and marker-point blobs");
expect(/if\(card\) \{ this\.hzsDirty = true; \}/.test(body(DRAW, "hzHudScanPack")), "a bridge pack dirties the scanner only when card state changed");
expect(/if\(paLine != null && paLine != this\.hzsHostPaKey\)/.test(body(DRAW, "hzHudScanPack")), "the pick is re-applied only when the applied pick changed");
for (const rel of HOSTS) {
	const movie = rd(rel);
	expect(movie.indexOf("public function hzsHostPack") > 0, path.basename(path.dirname(rel)) + " carries hzsHostPack");
	expect(movie.indexOf("hzsDrawPanel") < 0, path.basename(path.dirname(rel)) + " does not carry hzsDrawPanel");
	expect(fs.readFileSync(path.join(root, rel), "utf8").indexOf("\r\n") >= 0, path.basename(path.dirname(rel)) + " keeps CRLF");
}

// DLL bridge: pull on the scanner movie, push on the HUD, only when the revision changes
expect(/void ScanHostPull\(\)/.test(DLL) && /void ScanHostPush\(\)/.test(DLL), "the DLL copies the host pack");
expect(/hzsHostRev/.test(DLL) && /hzHudScanPack/.test(DLL), "the DLL reads hzsHostRev and calls hzHudScanPack");
expect(/hzsHostDistRev/.test(DLL) && /hzHudScanDist/.test(DLL), "the DLL reads hzsHostDistRev and calls hzHudScanDist");
expect(/hzsHostMarksI/.test(HOST) && /c !== this\.hzsHostMkI/.test(body(HOST, "hzsHideVanilla")), "the unnamed-clip hide leaves the named marker layers visible");
expect(/nowRev == g_scanHostRevPub/.test(DLL), "an unchanged revision does not copy the pack again");
expect(/g_scanHostRev == g_scanHostSent/.test(DLL), "an unchanged revision does not push the pack again");
expect(/public function hzsHostRev\(\) : int/.test(HOST), "the host revision is an AS3 int");
expect(/a_rev\.IsInt\(\)/.test(DLL) && /a_rev\.GetInt\(\)/.test(DLL), "the DLL reads an AS3 int revision as VT_Int");
expect(/a_rev\.IsUInt\(\)/.test(DLL) && /a_rev\.IsNumber\(\)/.test(DLL), "the DLL also accepts a uint or number revision");
expect(!/Invoke\("hzsHostRev"[\s\S]{0,180}rev\.IsNumber\(\)/.test(DLL), "a Number-only revision read cannot drop the AS3 int");
expect(/scanner: pack open len=\{\} md=\{\} pa=\{\} hud=\{\}/.test(DLL), "each scanner open logs pack length, planet, target, and HUD accept once");
expect(/g_scanPackHave\.store\(true/.test(DLL.slice(DLL.indexOf("void ScanHostPull"), DLL.indexOf("void ScanHostPull") + 3600)) && /g_scanHostNeedPush\.store/.test(DLL.slice(DLL.indexOf("void ScanHostPull"), DLL.indexOf("void ScanHostPull") + 3600)), "pull records pack length, planet, and target before need-push");
expect(/ScanPackOpenLog\(1\)/.test(DLL) && /ScanPackOpenLog\(0\)/.test(DLL), "the open log records a HUD accept or a close with no accept");

// Scaleform AS3 returns hzsHostRev as VT_Int. A Number-only read leaves rev at -1.
// sent starts at -1, so rev == sent and hzHudScanPack is never called. The mode pill still draws.
{
	function readRev(kind, value) {
		if (kind === "int" || kind === "uint" || kind === "number") return value | 0;
		return -1;
	}
	function numberOnly(kind, value) { return kind === "number" ? value | 0 : -1; }
	const sent0 = -1;
	const broken = numberOnly("int", 1);
	expect(broken === sent0, "a Number-only read of the first AS3 int revision stays at the unsent sentinel");
	const packHeld = true;
	const pushSkipped = packHeld && broken === sent0;
	expect(pushSkipped, "that sentinel makes the push skip hzHudScanPack");
	const fixed = readRev("int", 1);
	expect(fixed === 1 && fixed !== sent0, "reading VT_Int keeps the first revision different from the unsent sentinel");
	expect(readRev("number", 4) === 4 && readRev("uint", 2) === 2, "a number or uint revision still copies");
	expect(/void ScanPackOpenReset\(\)/.test(DLL) && /ScanPackOpenReset\(\)/.test(DLL), "a new scanner open resets the one-line pack log");
}
expect(/try \{ ScanHostPull\(\); \}/.test(DLL) && /try \{ ScanHostPush\(\); \}/.test(DLL), "pull runs on the scanner advance and push runs on the HUD poll");
expect(!/Timer|setTimeout|ENTER_FRAME/.test(DLL.slice(DLL.indexOf("void ScanHostPull"), DLL.indexOf("void ScanHostPull") + 3600)), "the host bridge adds no timer");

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
		hzsHudPeek() { this.peek = (this.peek || 0) + 1; },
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

// safety-net closes and session clear hide the persistent scanner layer
expect(/std::mutex\s+g_scanHostMu/.test(DLL) && /lock_guard<std::mutex> lock\(g_scanHostMu\)/.test(DLL), "the host pack handoff is guarded by a mutex");
expect(/g_scanHostNeedPush\.load/.test(DLL) && /g_scanHostRevPub\.load/.test(DLL), "unchanged scanner advances use an atomic fast path");
expect(/ScanHostClear\(\)/.test(DLL.slice(DLL.indexOf("void TryAdoptLiveRoot"), DLL.indexOf("void TryAdoptLiveRoot") + 1800)), "adopting MonocleMenu clears the stale host pack");
expect(/this\.hzsHudClose\(\)/.test(body(HUD, "hz40Clear")), "hz40Clear hides the scanner layer");
expect(/this\.hzsHudClose\(\)/.test(body(HUD, "hzSessionClear")), "hzSessionClear hides the scanner layer");
expect(/else if\(!this\.hz41DllOn\)/.test(body(HUD, "hz41DllScan")) && /this\.hzsHudClose\(\)/.test(body(HUD, "hz41DllScan")), "a DLL close still hides the layer when hz40Scan was already cleared");

// fnText stops at a brace inside a string, and the pack parser contains "}".
function fnBody(src, name) {
	let i = src.indexOf("function " + name + "(");
	if (i < 0) throw new Error("missing " + name);
	const brace = src.indexOf("{", i);
	let depth = 0, q = null;
	for (let p = brace; p < src.length; p++) {
		const ch = src[p];
		if (q) { if (ch === "\\") { p++; continue; } if (ch === q) q = null; continue; }
		if (ch === '"' || ch === "'") { q = ch; continue; }
		if (ch === "{") depth++;
		else if (ch === "}") { depth--; if (depth === 0) return src.slice(brace + 1, p); }
	}
	throw new Error("unbalanced " + name);
}
function bindAs(host, src, name) {
	const body = fnBody(src, name)
		.replace(/catch\s*\(\s*([A-Za-z_]\w*)\s*:\s*[\w.*]+\s*\)/g, "catch($1)")
		.replace(/var\s+([A-Za-z_]\w*)\s*:\s*[\w.*<>]+/g, "var $1")
		.replace(/\s+as\s+[A-Za-z_][\w.]*/g, "");
	host[name] = Function("box", "s", "with(this){\n" + body + "\n}").bind(host);
	// pack functions use their own argument names; rebuild with the real signature
	const sig = src.slice(src.indexOf("function " + name + "("), src.indexOf("{", src.indexOf("function " + name + "(")));
	const args = (sig.match(/\(([^)]*)\)/)[1] || "").split(",").map((a) => a.trim().split(":")[0].trim()).filter(Boolean);
	host[name] = Function.apply(null, args.concat(["with(this){\n" + body + "\n}"])).bind(host);
}

function scanHud() {
	const layer = { visible: true, alpha: 1 };
	const h = R.baseHost({
		hzsL: layer,
		hzsScanOn: true,
		hzsHostLive: true,
		hzsAlpha: 1,
		hzsSig: {},
		hz40Scan: true,
		hz40Hide: false,
		hz40Latch: false,
		hz40LastT: 1000,
		hz40LastGV: 1,
		hzGroupVisible: true,
		hz41DllOn: true,
		hz41DllT: 0,
		hz43ScanHideSync() {},
		hz43FollowApply() {},
		hz45Sync() {},
		hzRefreshVisibility() {},
		hz41VitTick() {},
		hz41LocHide() {},
		hz41QmHide() {},
		hz41DllFresh() { return false; },
		hzsTick() {},
		hz27QCache: [],
		hz27QBuf: [],
		hz27QClearSteps() {},
		hzQSync() {},
		Date,
	});
	for (const n of ["hzsHudClose", "hz40Clear", "hz40Frame", "hzSessionClear", "hz41DllScan", "hz40SetScan", "hz40Apply", "hz40Want"]) {
		if (R.fnText(HUD, n)) R.bind(h, HUD, n);
	}
	h.hz40Cfg = () => ({ HideMainHudWhileScanning: 0 });
	h.hz30Mod = { scanner: 1 };
	return h;
}
{
	const h = scanHud();
	h.hz40Frame(2500);
	expect(h.hzsScanOn === false && h.hzsL.visible === false && h.hz40Scan === false, "the 1 s stall safety net hides the HUD scanner layer");
}
{
	const h = scanHud();
	h.hzGroupVisible = false;
	h.hz40Frame(1100);
	expect(h.hzsScanOn === false && h.hzsL.visible === false && h.hz40Scan === false, "the group-visible safety net hides the HUD scanner layer");
}
{
	const h = scanHud();
	h.hzSessionClear();
	expect(h.hzsScanOn === false && h.hzsL.visible === false && h.hzsMD == null, "hzSessionClear closes and resets the HUD scanner layer");
}
{
	const h = scanHud();
	h.hz40Scan = false;
	h.hzsScanOn = true;
	h.hzsL.visible = true;
	h.hz41DllScan(false);
	expect(h.hzsScanOn === false && h.hzsL.visible === false, "a DLL close after a safety-net close does not leave hzsScanOn stuck true");
}
{
	const h = scanHud();
	h.hz41DllFresh = () => true;
	h.hz41DllOn = true;
	h.hzsHostLive = true;
	h.hzsMD = { bShowPlanetInfo: true, fSurveyPercentage: 0.4 };
	h.hz40Frame(2500);
	expect(h.hzsScanOn === true && h.hz40Scan === true && h.hzsHostLive === true && h.hzsMD != null, "a stall while the DLL scan is open keeps the scanner layer and its pack");
}

// host pack round trip: planet data must survive serialize, parse, and a reopen
{
	const host = R.baseHost({
		hzsHostRevN: 1,
		hzsHostCacheRev: -1,
		hzsHostCache: null,
		hzsHostPA: { uPickRefType: 4, sName: "Lorenzo", aLegendaryMods: [{ sName: "Skip" }] },
		hzsHostMD: { bShowPlanetInfo: true, fSurveyPercentage: 0.4, aSocialSpells: [{ uSpellIndex: 1, sName: "Manipulate" }] },
		hzsHostFD: { iScanDistance: 12, aScannableMarkers: [{ uiHandle: 7, uRangeM: 42, bIsDiscovered: false, uCategory: 1, uType: 2, uLocationMarkerState: 0, fScreenXPct: 0.4, fScreenYPct: 0.5 }] },
		hzsHostPD: { uPickRefType: 4, uFormID: 9, uHandle: 7 },
		hzsHostRD: { aKnownResources: ["Iron"] },
		hzsHostFlash: 0,
		hzsHostGame: "$MAIN_Font",
		hzsHostHoldOk: false,
		hzsHostHoldA: 1, hzsHostHoldB: 0, hzsHostHoldC: 0, hzsHostHoldD: 1, hzsHostHoldX: 0, hzsHostHoldY: 0,
		isMenuClosing: false,
		CurrentPickRefType: 4,
		PICK_TYPE_NONE: 0, PICK_TYPE_RESOURCE: 1, PICK_TYPE_FLORA: 2, PICK_TYPE_FAUNA: 3, PICK_TYPE_NPC: 4, PICK_TYPE_MAP_MARKER: 6,
		bDoingSocialScan: false, bPickHasBounty: false, bPickBountyAccepted: false,
		hzsHostGameFont() { return "$MAIN_Font"; },
		hzsHostButtons() { return { AButton_mc: { vis: true, lab: "SCAN", key: "E" } }; },
		hzsHostHoldRead() {},
	});
	for (const n of ["hzsHostPack", "hzsHostFdPack", "hzsHostPdPack", "hzsHostSer", "hzsHostSerAt", "hzsHostEsc"]) R.bind(host, HOST, n);
	const pack = host.hzsHostPack();
	expect(pack.indexOf("#hzs1") === 0 && pack.indexOf("Lorenzo") >= 0, "the host pack carries the applied pick");
	expect(pack.indexOf("aLegendaryMods") < 0 && pack.indexOf("Jemison") < 0 && pack.indexOf("\nmd\t") >= 0 && pack.indexOf("\nfd\t") >= 0 && pack.indexOf("\npd\t") >= 0 && pack.indexOf("\nrd\t") >= 0 && pack.indexOf("\ncmp\t") < 0 && pack.indexOf("\nmk\t") < 0, "the host pack carries Monocle card lines and no legendary mods, compass, or marker-point blobs");
	expect(pack.indexOf("Manipulate") >= 0 && pack.indexOf("iScanDistance") >= 0 && pack.indexOf("Iron") >= 0, "the host pack carries planet spells, compact freq data, and known resources");

	let picks = 0;
	const hud = R.baseHost({
		int: (v) => Number(v) | 0,
		uint: (v) => Number(v) >>> 0,
		hzsScanOn: false,
		hzsHostLive: false,
		hzsGot: {},
		hzsSig: {},
		hzsC: { ScanCompleteFlash: 0 },
		hzs41RA: false,
		hzsDirty: false,
		hzsHostPaKey: "",
		hzsHostBtnKey: "",
		hzsHostMdKey: "",
		hzsHostFdKey: "",
		hzsHostPdKey: "",
		hzsHostRdKey: "",
		hzsFDDist: -1,
		hzsPickType() { return 0; },
		hzsPickNpc() { return 4; },
		hzsAimApply() {},
		hzsOnPickApplied() { picks++; },
		hzsHudPeek() { this.peek = (this.peek || 0) + 1; },
		hzsHudHold() {},
	});
	for (const n of ["hzHudScanPack", "hzsHudNeedsPack", "hzsHostParse", "hzsHostParseAt", "hzsHudOpen", "hzsHudClose"]) {
		bindAs(hud, DRAW, n);
	}
	hud.hz30Mod = { scanner: 1 };
	hud.hzsL = { visible: false, alpha: 0 };
	hud.hzsCfgFromHud = () => {};
	expect(hud.hzHudScanPack(pack) === false && hud.hzsPA == null, "a pack sent before the layer opens is refused");
	hud.hzsHudOpen();
	expect(hud.hzsHudNeedsPack() === true && hud.peek === 1, "an open layer peeks live providers and asks for the bridge pack");
	expect(hud.hzHudScanPack(pack) === true && hud.hzsHostPickN === 4 && picks === 1, "the open layer applies the bridge pick once");
	expect(hud.hzsMD != null && hud.hzsMD.bShowPlanetInfo === true && hud.hzsFD != null && hud.hzsFD.iScanDistance === 12 && hud.hzsFD.aScannableMarkers.length === 1 && hud.hzsPD != null && hud.hzsRD != null, "the open layer restores planet, freq, pick, and known-resource stores from the pack");
	hud.hzsDirty = false;
	expect(hud.hzHudScanPack(pack) === true && picks === 1 && hud.hzsDirty === false, "the same bridge pack does not re-apply the pick or dirty the scanner");
	expect(hud.hzsHudNeedsPack() === false, "an applied pack stops the resend");
	hud.hzsHudClose();
	hud.hzsHudOpen();
	expect(hud.hzsHudNeedsPack() === true && hud.hzsPA == null, "reopening the layer asks for the pack again");
	expect(hud.hzHudScanPack(pack.replace(/\n/g, "\r\n")) === true && hud.hzsHostPickN === 4, "a CRLF pack still restores the bridge pick");
}
{
	const hud = R.baseHost({
		hzsScanOn: true,
		hzsFD: null,
		hzsGot: {},
		hzsFDDist: -1,
		hzsPickType() { return 0; },
		hzsPickNpc() { return 4; },
		hzsAimApply() { this.aimed = (this.aimed || 0) + 1; },
	});
	bindAs(hud, DRAW, "hzsOnFD");
	hud.hzsOnFD({ data: { iScanDistance: 6, aScannableMarkers: [{ fScreenXPct: 0.4 }] } });
	expect(hud.hzsFD != null && hud.hzsFD.iScanDistance === 6 && hud.hzsDirty !== true, "a live freq event stores scan distance on the HUD without dirtying every panel");
}

R.finish("scanner_hud_layer");
