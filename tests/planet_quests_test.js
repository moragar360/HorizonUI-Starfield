// Planet Quests card pins: settings, snapshot entry, no new frame timer, localization keys.
// Run: node tests/planet_quests_test.js
"use strict";
const fs = require("fs");
const path = require("path");
const root = path.join(__dirname, "..");
const as = fs.readFileSync(path.join(root, "actionscript", "horizon_block.as"), "utf8");
const cpp = fs.readFileSync(path.join(root, "src", "hz_planet_quests.cpp"), "utf8");
const main = fs.readFileSync(path.join(root, "src", "main.cpp"), "utf8");
const ini = fs.readFileSync(path.join(root, "Interface", "HorizonUI", "HorizonUI.default.ini"), "utf8");
let failed = 0;
function expect(cond, msg) {
	if (cond) { console.log("ok  " + msg); return; }
	failed++;
	console.error("FAIL " + msg);
}
function fnText(src, name) {
	let i = src.indexOf("private function " + name + "(");
	if (i < 0) i = src.indexOf("public function " + name + "(");
	if (i < 0) throw new Error("missing function " + name);
	const brace = src.indexOf("{", i);
	let depth = 0;
	for (let p = brace; p < src.length; p++) {
		if (src[p] === "{") depth++;
		else if (src[p] === "}") { depth--; if (depth === 0) return { sig: src.slice(i, brace), body: src.slice(brace + 1, p) }; }
	}
	throw new Error("unbalanced " + name);
}
function toJs(body) {
	return body
		.replace(/for each\s*\(\s*var\s+(\w+)\s*:\s*[\w.*]+\s+in\s+/g, "for (var $1 of ")
		.replace(/catch\s*\(\s*([A-Za-z_]\w*)\s*:\s*[\w.*]+\s*\)/g, "catch($1)")
		.replace(/var\s+([A-Za-z_]\w*)\s*:\s*[\w.*]+/g, "var $1")
		.replace(/\s+as\s+[A-Za-z_][\w.]*/g, "");
}
function bind(host, name) {
	const f = fnText(as, name);
	const args = f.sig.match(/\(([^)]*)\)/)[1].split(",").map((a) => a.trim().split(":")[0].trim()).filter(Boolean);
	host[name] = Function.apply(null, args.concat(["with(this){\n" + toJs(f.body) + "\n}"])).bind(host);
}

expect(as.indexOf("public function hzPlanetQuests(") >= 0, "HUD accepts the Planet Quests snapshot");
expect(as.indexOf('opts":["DETAILED","SIMPLE"]') >= 0 && as.indexOf('opts":["DETAILED","COMPACT STRIP","SIMPLE"]') < 0, "F11 mode options are Detailed and Simple");
expect(pqSyncWait(), "Detailed compact strip follows the Quests Compact toggle");
function pqSyncWait() {
	const body = fnText(as, "hzPqSync").body;
	const sync = fnText(as, "hzQSync").body;
	return body.indexOf('hz34C("Quests")') >= 0 && body.indexOf("hzPqMode == 1") < 0 && sync.indexOf("hzPqMode == 0") >= 0;
}
expect(as.indexOf("auto-fits up to Planet Quests Max") >= 0, "F11 help says Detailed mode auto-fits up to Planet Quests Max");
expect(as.indexOf("OFF PLANET") >= 0 && as.indexOf("hzPqSync") >= 0, "off-planet tracked quest stays on the planet card");
expect(as.indexOf("this.hzPqDrawOffBadge(12, y, w - 24, boxH, this.hzUC(body))") < 0, "a local pinned quest does not repeat the current planet badge");
const pqSync = fnText(as, "hzPqSync").body;
expect(pqSync.indexOf("ENTER_FRAME") < 0 && pqSync.indexOf("setInterval") < 0 && pqSync.indexOf("addEventListener") < 0, "hzPqSync has no ENTER_FRAME, timer, or listener");
expect(pqSync.indexOf('hzLt("ON")') < 0 && pqSync.indexOf('hzLt("LOCAL")') < 0, "Planet Quests ON and LOCAL use dotted keys");
expect(pqSync.indexOf('hzL("hud.hud_label.on"') >= 0 && pqSync.indexOf("hud.hud_label.main") >= 0, "Planet Quests reads hud.hud_label.on and hud.hud_label.main");
expect(pqSync.indexOf("this.hzPqPlace(this.hzPqHdrName, 16, y") >= 0 && pqSync.indexOf("this.hzPqSize(w, 36)") >= 0, "planet header sits below the pinned quest and compact strip is 36 px");
expect(pqSync.indexOf("hzQMaxH") < 0 && pqSync.indexOf("hzPqSafeH") >= 0, "Detailed Planet Quests ignores classic QuestsMaxHeight and uses the safe viewport height");
expect(pqSync.indexOf("nFit == 0") >= 0 && pqSync.indexOf("localN - shownLocal") >= 0, "a category header is drawn only with a row, and MORE is local total minus shown local");
expect(pqSync.indexOf("tracked.local !== true") >= 0 && pqSync.indexOf("hzPqDrawOffBadge") >= 0, "the pinned quest uses the snapshot local flag for the OFF PLANET badge");
expect(pqSync.indexOf("rowBase") >= 0 && pqSync.indexOf("catBase") >= 0 && pqSync.indexOf("activity ? 4 : 6") >= 0, "Detailed rows indent past the category headers, and Activities stay on one line");
expect(pqSync.indexOf("hzPqCatOn") >= 0 && pqSync.indexOf("hzPqMain") >= 0, "the planet list and count honor the category toggles");
expect(pqSync.indexOf("PlanetQuestsMain") >= 0 || pqSync.indexOf("hzPqMain ?") >= 0, "the redraw signature includes the category toggles");
expect(as.indexOf("this.hzPqHideClassic(true)") >= 0 && fnText(as, "hzPqHideClassic").body.indexOf("hzCQ19T.visible = true") >= 0 && fnText(as, "hzPqHideClassic").body.indexOf("hzQsOk = false") >= 0, "Simple mode restores classic and compact quest fields and forces a classic rewrite");
expect(fnText(as, "hzPqHideClassic").body.indexOf("this.hz27QH != 78") >= 0 && fnText(as, "hzQSync").body.indexOf("hzPqRestoreClassicSize") >= 0, "Simple mode always restores the classic card height after Detailed");
expect(fnText(as, "hzPqRestoreClassicSize").body.indexOf("hzPqPaintClassicPanel") >= 0 && fnText(as, "hzPqPaintClassicPanel").body.indexOf("hzPanel") >= 0, "Simple mode repaints the classic panel so a leftover Detailed height cannot stay on screen");
expect(fnText(as, "hzPqSync").body.indexOf("localN == 0 && tracked == null") >= 0, "Detailed keeps the tracked pin even when the local list is empty");
expect(fnText(as, "hzPqPickTracked").body.indexOf("this.hzQName") >= 0 && fnText(as, "hzPqPickTracked").body.indexOf("wantOk") >= 0, "the tracked pin falls back to the live provider title");
expect(as.indexOf("hzPqInternalTitle") >= 0 && cpp.indexOf("PlayerFacingText") >= 0 && cpp.indexOf("Never publish an internal wrapper title") >= 0, "wrapper quests publish the player-facing objective, never the internal wrapper title");
expect(fnText(as, "hzPqHideClassic").body.indexOf("hzCQ19T.visible = true") >= 0, "leaving Detailed shows the compact title again");
expect(pqSync.indexOf("EXPAND") < 0 && pqSync.indexOf("hzPqMax") >= 0 && pqSync.indexOf("hzL10nUsed") >= 0 && pqSync.indexOf('hz34C("Quests")') >= 0, "compact cue has no EXPAND, and the signature includes max, language, and Quests Compact");
expect(pqSync.indexOf("pinName") >= 0 && pqSync.indexOf("pinObj") >= 0 && pqSync.indexOf("hz27ActOff") >= 0, "Detailed signature includes the provider title, objective, and off-planet state");
expect(fnText(as, "hzPqPickTracked").body.indexOf("q.tracked !== true") < 0 && fnText(as, "hzPqPickTracked").body.indexOf("named") >= 0, "the pinned quest follows the provider title even when the snapshot tracked bit is stale");
expect(fnText(as, "hzPqPickTracked").body.indexOf("tq.tracked === true") >= 0, "a snapshot tracked row still pins the quest when the provider title is empty");
expect(cpp.indexOf("if ((flags & 0x2u) != 0 && !tracked) continue;") >= 0 && cpp.indexOf("if (!displayed && !row.tracked) continue;") >= 0, "a tracked quest stays in the snapshot when the completed bit or a missing objective would drop a normal row");
expect(cpp.indexOf("else if (row.tracked)") >= 0 && cpp.indexOf("kMaxQuests") >= 0, "the HUD list keeps the tracked quest even when the local cap is full");
expect(main.indexOf("DataMenu closed, snapshot marked dirty") >= 0 && main.indexOf("hzpq::MarkDirty()") >= 0, "closing DataMenu marks the Planet Quests snapshot dirty");
expect(cpp.indexOf("Quest.SetActive writes that bit") >= 0 && cpp.indexOf("TESQuestEvent notify") >= 0 && cpp.indexOf("QuestStatus is not on") >= 0, "active-quest toggle is documented as a TESQuestEvent, and QuestStatus is not on that path");
expect(pqSync.indexOf("var local:Array = []") > pqSync.indexOf("sig == this.hzPqSig"), "unchanged compass sync does not allocate the local array");
expect(as.indexOf("if(bt != this.hzPpBodyType)") >= 0 && /hzPpBodyType = bt;[\s\S]{0,80}hzQSync/.test(as) && /hzPpKind = pk;[\s\S]{0,80}hzQSync/.test(as), "body type and kind changes resync the planet card");
expect(cpp.indexOf("0xC0") >= 0 && cpp.indexOf("63412") >= 0 && cpp.indexOf("0xED8") < 0, "native reads use verified 1.16.244 location path");
expect(cpp.indexOf("kTargetCount = 0x00") >= 0 && cpp.indexOf("kTargetArray = 0x08") >= 0, "resolved targets use the verified count and array");
expect(cpp.indexOf("QuestRunning") >= 0 && cpp.indexOf("kIdIsRunning") < 0, "running quests use verified flag reads");
expect(cpp.indexOf("64160") >= 0 && cpp.indexOf("64162") >= 0 && cpp.indexOf("68395") >= 0, "quest event sinks use verified sources");
expect(cpp.indexOf("ENTER_FRAME") < 0 && cpp.indexOf("setInterval") < 0, "C++ snapshot has no timer");
expect(cpp.indexOf("kPlayerFormId = 0x14") >= 0 && cpp.indexOf("IsPlayerActor") >= 0, "cell changes are filtered to the player");
expect(cpp.indexOf("IsPlayerRef") >= 0 && cpp.indexOf("kTargetAlias = 0x30") >= 0 && cpp.indexOf("kResolvedGate = 0x48") >= 0, "local matching resolves the objective alias and skips the player ref");
expect(cpp.indexOf("if (ft == kFormRefr || ft == kFormActor)\n						loc = CallPlayerLoc(ref);") < 0 && cpp.indexOf("IsPlayerRef(a_ref)") >= 0, "quest targets skip the player before reading a ref location");
expect(cpp.indexOf("StripMarkup") >= 0 && cpp.indexOf("kIdAliasSubst = 67657") >= 0, "objective text substitutes aliases and strips leftover markup");
expect(cpp.indexOf("planet quests: {}") >= 0 && cpp.indexOf("matched") >= 0, "snapshot change logs matched local quest names");
expect(cpp.indexOf("kIdQuestFullNameObj = 47393") >= 0 && cpp.indexOf("InternalQuestName") >= 0 && cpp.indexOf("misc pointer") >= 0, "quest titles use TESFullName and drop internal pointer or companion editor names");
expect(cpp.indexOf("WrapperQuestName") >= 0 && cpp.indexOf("wrapper for ") >= 0 && cpp.indexOf("row.group = 2") >= 0, "Wrapper quests become Activities and use the objective text");
expect(cpp.indexOf("ActiveDisplayedState") >= 0 && cpp.indexOf("return a_state == 1;") >= 0 && cpp.indexOf("if (!ActiveDisplayedState(state)) continue;") >= 0, "local matching, objective text, and the district label use only active displayed objectives");
expect(cpp.indexOf("DisplayedObjectiveState") >= 0 && cpp.indexOf("Wrapper for Viewport Quest Line") >= 0, "a tracked wrapper with no active objective uses the displayed activity objective");
expect(cpp.indexOf("IsObjectiveCompleted accepts states 2 and 3") >= 0 && cpp.indexOf("IsObjectiveFailed accepts states 4 and 5") >= 0, "completed and failed displayed objectives are excluded from the planet card");
expect(cpp.indexOf("kRvaOrbitalLocKeyword") >= 0 && cpp.indexOf("row.surface") >= 0, "a planet surface drops orbital station targets such as The Eye");
expect(cpp.indexOf("An off-world target such as Neon") >= 0, "the district label comes from the target that matched this body");
expect(cpp.indexOf("void* SingPtr(") >= 0 && cpp.indexOf("CallSing") < 0, "player and data-handler singletons are read from their storage slots");
expect(cpp.indexOf("REL::Relocation<void**>") >= 0 && cpp.indexOf("return *stored") >= 0, "SingPtr dereferences the singleton slot instead of calling it");
expect(cpp.indexOf("using SingFn = void* (*)()") < 0, "singleton IDs are not treated as getter functions");
{
	const take = cpp.slice(cpp.indexOf("std::string TakePush()"), cpp.indexOf("void NoteSent()"));
	expect(take.indexOf("if (!Build(snap))") >= 0 && take.indexOf("g_dirty.store(true") < 0 && take.indexOf("MarkDirty()") < 0, "a failed Build does not re-dirty every HUD frame");
	expect(take.indexOf("planet quests: skipped") >= 0 && take.indexOf("scanned=") >= 0 && take.indexOf("trackedOff=") >= 0, "TakePush logs skip reasons and snapshot counts only when the snapshot is rebuilt");
}
expect(main.indexOf("planet quests: push OK") >= 0 && main.indexOf("planet quests: push fail") >= 0 && main.indexOf("planet quests: snapshot fault") >= 0, "main logs Planet Quests push success, failure, and faults");
expect(main.indexOf("g_pqPushFailLogged") >= 0, "a failed HUD push is logged once until a later push succeeds");
expect(cpp.indexOf("g_last = text") < 0 && cpp.indexOf("void NoteSent()") >= 0, "g_last is committed only after a successful HUD invoke");
expect(main.indexOf("hzpq::NoteSent()") >= 0, "main acknowledges a successful hzPlanetQuests invoke");
expect(cpp.indexOf("if (form) ReleaseHandle(form)") >= 0, "LookupHandle releases a form left behind by a caught fault");
expect(cpp.indexOf("kFormArrayStride") < 0 && cpp.indexOf("kFormArrayBase") < 0, "unused form-array constants are gone");
expect(/g_sinkOnce = true;/.test(cpp) && cpp.indexOf("src->RegisterSink(&sink)") < cpp.indexOf("g_sinkOnce = true"), "sink registration is marked done only after the cell sink registers");
expect(as.indexOf("hzPqSize") >= 0 && as.indexOf("hzPqHidePlanet") >= 0, "planet card redraws its panel and hides on fallback");
expect(/PlanetQuests=1/.test(ini) && /PlanetQuestsMode=0/.test(ini) && /PlanetQuestsMax=12/.test(ini), "default ini ships Planet Quests on");
expect(/"planetquests"/.test(fnText(as, "hz34Ini").body) && /"planetquestsmode"/.test(fnText(as, "hz34Ini").body) && /"planetquestsmax"/.test(fnText(as, "hz34Ini").body) && /"planetquestsmission"/.test(fnText(as, "hz34Ini").body), "startup INI parser reads the Planet Quests keys");
expect(as.indexOf("PlanetQuestsMain") >= 0 && as.indexOf("PlanetQuestsFaction") >= 0 && as.indexOf("PlanetQuestsMisc") >= 0 && as.indexOf("PlanetQuestsMission") >= 0 && as.indexOf("PlanetQuestsActivities") >= 0, "F11 Quest Tracker lists every Planet Quests category toggle");
expect(as.indexOf("Used only when Planet Quests Mode is Detailed") >= 0, "Simple mode locks Planet Quests Max and the category toggles");
expect(cpp.indexOf("kQuestJournalType") < 0 && cpp.indexOf("kRvaQuestTypeTableCount") >= 0 && cpp.indexOf("kGroupUnclassified") >= 0, "Planet Quests groups use the live keyword table and keep unknown types unclassified");
expect(cpp.indexOf("return 2;") < 0 || cpp.indexOf("kFormQuestTypeActivities") >= 0, "unknown quest types are not filed as Activities");
expect(cpp.indexOf("relFn(holder + 1)") >= 0 && cpp.indexOf("relFn(holder);") < 0, "quest name release frees holder+8, matching the official caller");
{
	const h = { hzPqOn: true, hzPqMode: 0, hzPqMax: 12, hzLaidOut: true, HZ34_CARDS: [], int: (v) => Number(v) | 0, isNaN: isNaN, Math: Math };
	bind(h, "hz34Ini");
	expect(h.hz34Ini("planetquests", 0) === true && h.hzPqOn === false, "INI PlanetQuests=0 turns the card off");
	expect(h.hz34Ini("planetquests", 1) === true && h.hzPqOn === true, "INI PlanetQuests=1 turns the card on");
	h.hzPqModeClamp = function (v) { if (v === null || v === undefined || String(v) === "" || isNaN(Number(v))) return 0; return (Number(v) | 0) <= 0 ? 0 : 1; };
	expect(h.hz34Ini("planetquestsmode", 9) === true && h.hzPqMode === 1, "INI PlanetQuestsMode clamps to Simple");
	expect(h.hz34Ini("planetquestsmode", 2) === true && h.hzPqMode === 1, "INI PlanetQuestsMode=2 from the earlier list loads as Simple");
	expect(h.hz34Ini("planetquestsmode", 0) === true && h.hzPqMode === 0, "INI PlanetQuestsMode=0 stays Detailed");
	expect(h.hz34Ini("planetquestsmax", 2) === true && h.hzPqMax === 4, "INI PlanetQuestsMax=2 clamps to 4");
	expect(h.hz34Ini("planetquestsmax", 99) === true && h.hzPqMax === 24, "INI PlanetQuestsMax=99 clamps to 24");
	expect(h.hz34Ini("planetquestsmax", NaN) === true && h.hzPqMax === 12, "INI PlanetQuestsMax empty uses 12");
	h.hzPqMain = true; h.hzPqFaction = true; h.hzPqMisc = true; h.hzPqAct = true;
	expect(h.hz34Ini("planetquestsmisc", 0) === true && h.hzPqMisc === false, "INI PlanetQuestsMisc=0 turns Misc off");
	expect(h.hz34Ini("planetquestsactivities", 0) === true && h.hzPqAct === false, "INI PlanetQuestsActivities=0 turns Activities off");
	expect(h.hz34Ini("planetquestsmain", 1) === true && h.hzPqMain === true, "INI PlanetQuestsMain=1 keeps Main on");
	expect(h.hz34Ini("planetquestsfaction", NaN) === true && h.hzPqFaction === true, "INI PlanetQuestsFaction empty stays on");
}
{
	const badge = { text: "", visible: false, alpha: 0, x: 0, y: 0, width: 0, height: 0, textColor: 0 };
	const host = {
		hzPqOffBadge: badge,
		hzQNew: { numChildren: 3, setChildIndex: function () {} },
		hzPqArt: { graphics: { lineStyle: function () {}, beginFill: function () {}, drawRoundRect: function () {}, endFill: function () {} } },
		hzL: function (k, fb) { return fb; },
		hzTextAccent: function () { return 0x7FDBFF; }
	};
	bind(host, "hzPqDrawOffBadge");
	host.hzPqDrawOffBadge(12, 12, 436, 54);
	expect(badge.visible === true && badge.alpha === 1 && badge.text === "OFF PLANET", "OFF PLANET badge is visible and reads OFF PLANET");
	expect(badge.x >= 12 && badge.y >= 12 && badge.x + badge.width <= 12 + 436 && badge.y + badge.height <= 12 + 54, "OFF PLANET badge stays inside the pinned box");
}
{
	const lines = [];
	const host = {
		hzPqOn: true, hzPqMode: 0, hzPqMax: 12, hzPqMain: true, hzPqFaction: false, hzPqMisc: true, hzPqAct: false,
		HZ34_CARDS: [],
		hz34ScStr: function () { return "-1"; },
		hz34CmClamp: function (v) { return v; },
		hzQWClamp: function (v) { return v == null ? 380 : v; },
		hzQHClamp: function (v) { return v == null ? 300 : v; },
		hzPqModeClamp: function (v) { return Number(v) >= 1 ? 1 : 0; },
		int: function (v) { return Number(v) | 0; }
	};
	bind(host, "hz34SetCur");
	bind(host, "hz34IniLines");
	const cur = {};
	host.hz34SetCur(cur);
	expect(cur.PlanetQuestsFaction === 0 && cur.PlanetQuestsActivities === 0 && cur.PlanetQuestsMain === 1, "saved settings keep the category toggles");
	host.hz34IniLines(lines, cur);
	const text = lines.join("\n");
	expect(text.indexOf("PlanetQuestsFaction=0") >= 0 && text.indexOf("PlanetQuestsMain=1") >= 0 && text.indexOf("PlanetQuestsActivities=0") >= 0, "INI writer round-trips the category toggles");
}
{
	function field() {
		return { text: "", visible: false, alpha: 1, x: 0, y: 0, width: 0, height: 0, textColor: 0 };
	}
	const titles = [];
	const objs = [];
	const pois = [];
	const cats = [];
	for (let n = 0; n < 8; n++) { titles.push(field()); objs.push(field()); pois.push(field()); }
	for (let n = 0; n < 4; n++) cats.push(field());
	const gfx = { clear: function () {}, beginFill: function () {}, drawRoundRect: function () {}, endFill: function () {}, drawRect: function () {}, lineStyle: function () {}, moveTo: function () {}, lineTo: function () {} };
	const host = {
		hzPqOn: true, hzPqMode: 0, hzPqMax: 12, hzPqMain: true, hzPqFaction: true, hzPqMisc: true, hzPqAct: true,
		hzPqList: [], hzPqChain: [], hzPqBodyKind: 0, hzPqBodyId: 0, hzPqStationId: 0, hzPqBodyName: "", hzPqRaw: "",
		hzPqSig: "", hzPqLive: false, hzPpKind: "planet", hzPpBodyType: 6, hzQW: 460, hzL10nUsed: "en",
		hzPqSnapTrackId: 0, hzPqSnapTrackSeen: false, hzPqSnapTrackFresh: false,
		hzQActiveId: 0, hzPqDbg: "", hz27QList: [],
		hzQName: "", hzQObjStr: "", hzQDistStr: "", hz27ActOff: false, hzPlanTitle: null, HZ_ACCENT: 0x7FDBFF,
		hzQPlanetHdr: field(), hzPqHdrName: field(), hzPqHdrCount: field(),
		hzPqTrackName: field(), hzPqTrackDist: field(), hzPqTrackObj: field(), hzPqOffBadge: field(),
		hzQFooter: field(), hzPqCue: field(), hzPqArt: { graphics: gfx },
		hzPqCat: cats, hzPqTitle: titles, hzPqPoi: pois, hzPqObj: objs, hzQRows: titles.slice(),
		TextField: function (tf) { return tf; },
		int: function (v) { return Number(v) | 0; },
		Math: Math,
		hz34C: function () { return false; },
		hzL: function (k, fb) { return fb; },
		hzUC: function (s) { return String(s).toUpperCase(); },
		hzPqSafeH: function () { return 520; },
		hzPqEnsure: function () {},
		hzPqHideClassic: function () {}, hzPqRestoreClassicSize: function () {},
		hzPqSize: function () {},
		hzPqPlace: function (tf, x, y) { if (tf) { tf.x = x; tf.y = y; } },
		hzFitText: function (tf, text) { if (tf) tf.text = text != null ? String(text) : ""; },
		hzRefreshVisibility: function () {},
		hzPqDrawOffBadge: function (x, y, w, h, label) { this.hzPqOffBadge.visible = true; this.hzPqOffBadge.text = label != null && String(label).length > 0 ? String(label) : "OFF PLANET"; },
		hzTxtTop: function () {}
	};
	["hzPqInternalTitle", "hzPqParse", "hzPqDestLabel", "hzPqRowForLive", "hzPqPinTitle", "hzPqPinDest", "hzPqPickTracked", "hzPqPinObj", "hzPqCatOn", "hzPqOnBody", "hzPqMatchId", "hzPqHideFields", "hzPqHidePlanet", "hzPqPoiText", "hzPqSync"].forEach(function (name) { bind(host, name); });
	function visibleRows() {
		const rows = [];
		for (let i = 0; i < host.hzPqTitle.length; i++) if (host.hzPqTitle[i].visible) rows.push(String(host.hzPqTitle[i].text));
		return rows;
	}
	const localSnap = "v1|1|42|0|Jemison|42\n1|0|1|1|Into the Unknown|Find the artifact|New Atlantis|42\n2|1|0|1|The Long Haul|Deliver the cargo|Cydonia|42\n3|0|0|0|A Legacy Forged|Talk to the client|Akila|99";
	host.hzPqParse(localSnap);
	host.hzQName = "Into the Unknown";
	host.hzQObjStr = "Find the artifact";
	host.hzPqSync();
	expect(host.hzPqTrackName.text === "INTO THE UNKNOWN", "the pinned quest starts on the active local quest");
	expect(host.hzPqOffBadge.visible !== true, "a local active quest does not show a second planet badge");
	expect(visibleRows().indexOf("THE LONG HAUL") >= 0 && visibleRows().indexOf("INTO THE UNKNOWN") < 0, "the local list leaves out the pinned local quest");
	host.hzQName = "The Long Haul";
	host.hzQObjStr = "Deliver the cargo";
	host.hzQDistStr = "120 m";
	host.hzPqSync();
	expect(host.hzPqTrackName.text === "THE LONG HAUL" && host.hzPqTrackObj.text === "Deliver the cargo", "switching the provider title updates the pinned quest and objective before the snapshot changes");
	expect(host.hzPqOffBadge.visible !== true, "switching to another local quest still leaves the planet badge off");
	expect(visibleRows().indexOf("INTO THE UNKNOWN") >= 0 && visibleRows().indexOf("THE LONG HAUL") < 0, "switching the active quest puts the previous local quest back on the list");
	const offSnap = "v1|1|42|0|Jemison|42\n1|0|0|1|Into the Unknown|Find the artifact|New Atlantis|42\n2|1|0|1|The Long Haul|Deliver the cargo|Cydonia|42\n3|0|1|0|A Legacy Forged|Talk to the client|Akila|99";
	host.hzPqParse(offSnap);
	host.hzQName = "A Legacy Forged";
	host.hzQObjStr = "Talk to the client";
	host.hz27ActOff = true;
	host.hzQDistStr = "OFF PLANET";
	host.hzPqSync();
	expect(host.hzPqTrackName.text === "A LEGACY FORGED", "switching to an off-world quest updates the pinned quest");
	expect(host.hzPqOffBadge.visible === true && host.hzPqOffBadge.text === "OFF PLANET", "an off-world quest with no resolved planet stays OFF PLANET");
	expect(visibleRows().indexOf("INTO THE UNKNOWN") >= 0 && visibleRows().indexOf("THE LONG HAUL") >= 0 && visibleRows().indexOf("A LEGACY FORGED") < 0, "an off-world active quest leaves both local quests on the planet list");
	const destSnap = "v1|1|42|0|Jemison|42\n1|0|0|1|Into the Unknown|Find the artifact|New Atlantis|42|New Atlantis|Jemison|Alpha Centauri\n3|0|1|0|A Legacy Forged|Talk to the client|Akila|99|Akila City|Akila|Cheyenne";
	host.hzPqParse(destSnap);
	host.hzQName = "Into the Unknown";
	host.hzPqSync();
	host.hzQName = "Into the Unknown";
	host.hzPqParse(destSnap.replace("1|0|0|1|Into the Unknown", "1|0|1|1|Into the Unknown").replace("3|0|1|0|A Legacy Forged", "3|0|0|0|A Legacy Forged"));
	host.hz27ActOff = false;
	host.hzPqSync();
	host.hzQName = "Into the Unknown";
	host.hzPqParse(destSnap);
	host.hz27ActOff = true;
	host.hzQDistStr = "OFF PLANET";
	host.hzPqSync();
	expect(host.hzPqTrackName.text === "A LEGACY FORGED", "a new snapshot tracked id updates the pin even when the provider title is still the previous quest");
	expect(host.hzPqOffBadge.visible === true && host.hzPqOffBadge.text === "AKILA", "a resolved off-world objective shows the destination planet");
	host.hzQName = "Into the Unknown";
	host.hzQObjStr = "Find the artifact";
	host.hzPqParse(destSnap.replace("3|0|1|0|A Legacy Forged", "3|0|0|0|A Legacy Forged").replace("1|0|0|1|Into the Unknown", "1|0|1|1|Into the Unknown"));
	host.hz27ActOff = false;
	host.hzPqSync();
	expect(host.hzPqTrackName.text === "INTO THE UNKNOWN", "reactivating the previous quest updates the pin again");
}
const langs = ["en", "de", "fr", "it", "es", "es-mx", "ja", "pl", "pt-br", "zh-cn"];
for (const lang of langs) {
	const j = JSON.parse(fs.readFileSync(path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization", lang + ".json"), "utf8"));
	expect(j.settings.details.PlanetQuests && j.settings.details.PlanetQuestsMain && j.settings.details.PlanetQuestsFaction && j.settings.details.PlanetQuestsMisc && j.settings.details.PlanetQuestsMission && j.settings.details.PlanetQuestsActivities && j.settings.ui.planet_quests_main && j.settings.ui.planet_quests_mission && j.settings.ui.planet_quests_activities && j.hud.hud_label.quests && j.hud.hud_label.main && j.hud.hud_label.mission && j.hud.hud_label.detailed && j.hud.hud_label.simple && j.hud.hud_label.compact_strip === undefined, lang + " Planet Quests strings exist");
}
const en = JSON.parse(fs.readFileSync(path.join(root, "Data", "SFSE", "Plugins", "HorizonUI", "Localization", "en.json"), "utf8"));
expect(en.hud.hud_label.detailed === "DETAILED" && en.hud.hud_label.simple === "SIMPLE", "English Detailed and Simple labels exist");
if (failed) process.exit(1);
