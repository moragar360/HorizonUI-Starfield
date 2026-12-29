// Ports the selected-quest tracker in horizon_block.as.
// Bullets and the subtitle come from that quest's open steps. Markers only supply distance.
// Run: node tests/quest_tracker_test.js
"use strict";

const fs = require("fs");
const path = require("path");

const root = path.join(__dirname, "..");
const as = fs.readFileSync(path.join(root, "actionscript", "horizon_block.as"), "utf8").replace(/\r\n/g, "\n");
const checks = fs.readFileSync(path.join(root, "CHECKS_0.43.1.0.md"), "utf8").replace(/\r\n/g, "\n");
const log = fs.readFileSync(path.join(root, "CHANGELOG.md"), "utf8").replace(/\r\n/g, "\n");

let failed = 0;
function expect(cond, msg) {
	if (cond) {
		console.log("ok  " + msg);
		return;
	}
	failed++;
	console.error("FAIL " + msg);
}

function funcBody(src, name) {
	const key = "function " + name + "(";
	const i = src.indexOf(key);
	expect(i >= 0, "function " + name);
	if (i < 0) return "";
	const brace = src.indexOf("{", i);
	let depth = 0;
	for (let p = brace; p < src.length; p++) {
		if (src[p] === "{") depth++;
		else if (src[p] === "}") {
			depth--;
			if (depth === 0) return src.slice(brace, p + 1);
		}
	}
	return "";
}

const QUEST_TEXT = 11;

function isOpt(t) {
	if (t == null) return false;
	return /\(\s*optional\s*\)|^\s*optional\b/i.test(String(t));
}

function optStrip(t) {
	return String(t).replace(/\s*\(\s*optional\s*\)\s*/i, " ").replace(/^\s*optional\s*[:\-]?\s*/i, "").replace(/^\s+|\s+$/g, "");
}

function fmtDist(m) {
	if (Number.isNaN(m) || m <= 0) return "";
	return m >= 1000 ? (m / 1000).toFixed(1) + " km" : Math.round(m) + " m";
}

function idOf(q, key) {
	if (!q || q[key] === undefined || q[key] === null) return "";
	return String(q[key]);
}

const QUEST_ADDED = 3;
const QUEST_ACTIVE = 1;

function tracker() {
	return {
		name: "",
		id: "",
		disp: "",
		objs: [],
		subs: [],
		list: [],
		marks: null,
		cache: [],
		text: "",
		dist: "",
		start: "",
		tracked: false,
	};
}

function isSelected(st, q) {
	if (!q) return false;
	const qid = idOf(q, "uQuestID");
	const did = idOf(q, "uDisplayedQuestID");
	const hasU = qid.length > 0 || did.length > 0;
	const hasS = st.id.length > 0 || st.disp.length > 0;
	if (hasU && hasS) {
		if (qid.length > 0 && (qid === st.id || qid === st.disp)) return true;
		if (did.length > 0 && (did === st.id || did === st.disp)) return true;
		return false;
	}
	const nm = q.strQuestName != null ? String(q.strQuestName) : "";
	return st.name.length > 0 && nm.toLowerCase() === st.name.toLowerCase();
}

function isProse(q) {
	if (!q) return false;
	if (q.bSummary === true || q.bQuestText === true) return true;
	if (q.uType === undefined || q.uType === null) return false;
	return Number(q.uType) === QUEST_TEXT;
}

function carriesSteps(q) {
	if (!q || isProse(q)) return false;
	if (Array.isArray(q.ObjectiveDataA)) return true;
	if (q.uType === undefined || q.uType === null) return true;
	const t = Number(q.uType);
	return t === 0 || t === 3 || t === 4 || t === 5 || t === 6 || t === 7 || t === 9;
}

function buffer(st, q) {
	if (!q || isProse(q) || !Array.isArray(q.ObjectiveDataA)) return;
	const name = q.strQuestName != null ? String(q.strQuestName) : "";
	if (!name) return;
	const savedId = st.id;
	const savedDisp = st.disp;
	const saved = st.objs.slice();
	setObjs(st, q);
	st.id = idOf(q, "uQuestID");
	st.disp = idOf(q, "uDisplayedQuestID");
	remember(st, q);
	st.id = savedId;
	st.disp = savedDisp;
	st.objs = saved;
}

function setObjs(st, q) {
	st.objs = [];
	const a = q && Array.isArray(q.ObjectiveDataA) ? q.ObjectiveDataA : null;
	if (!a) return;
	for (const ob of a) {
		if (!ob || ob.strObjectiveText == null) continue;
		if (ob.bCompleted === true || ob.bFailed === true || ob.bDormant === true) continue;
		if (ob.bSummary === true || ob.bQuestText === true) continue;
		const s = String(ob.strObjectiveText);
		if (s.length > 0 && st.objs.indexOf(s) < 0) st.objs.push(s);
	}
}

function remember(st, q) {
	const qid = idOf(q, "uQuestID");
	const did = idOf(q, "uDisplayedQuestID");
	if (qid.length > 0) st.id = qid;
	if (did.length > 0) st.disp = did;
	const name = q.strQuestName != null ? String(q.strQuestName) : st.name;
	if (!name) return;
	let hit = st.cache.find((c) => String(c.name).toLowerCase() === name.toLowerCase());
	if (!hit) {
		hit = { name, id: "", disp: "", objs: [] };
		st.cache.push(hit);
	}
	hit.name = name;
	if (st.id) hit.id = st.id;
	if (st.disp) hit.disp = st.disp;
	hit.objs = st.objs.slice();
}

function applyCache(st, name) {
	const hit = st.cache.find((c) => String(c.name).toLowerCase() === name.toLowerCase());
	if (!hit) return;
	st.id = hit.id != null ? String(hit.id) : "";
	st.disp = hit.disp != null ? String(hit.disp) : "";
	st.objs = hit.objs.slice();
}

function markFor(list, text) {
	for (const o of list) {
		if (o && String(o.strText) === text) return o;
	}
	return null;
}

function firstObj(st) {
	let any = "";
	for (const ob of st.objs) {
		if (!any) any = ob;
		if (!isOpt(ob)) return ob;
	}
	return any;
}

function pickMain(st) {
	const text = firstObj(st);
	if (!text) return null;
	const mk = markFor(st.list, text);
	if (mk) return mk;
	return { strText: text, fDistanceToPlayer: 0, uiMarkerIconType: 0 };
}

function buildSubs(st, active) {
	const mt = active ? String(active.strText) : "";
	const subs = [];
	for (const ob of st.objs) {
		if (subs.length >= 3) break;
		if (ob === mt) continue;
		const mk = markFor(st.list, ob);
		const off = mk && Number(mk.uiMarkerIconType) === 3;
		subs.push({
			t: optStrip(ob),
			opt: isOpt(ob),
			d: !mk ? "" : off ? "OFF PLANET" : fmtDist(Number(mk.fDistanceToPlayer)),
		});
	}
	subs.sort((a, b) => {
		if (Boolean(a.opt) !== Boolean(b.opt)) return a.opt ? 1 : -1;
		const ta = String(a.t).toLowerCase();
		const tb = String(b.t).toLowerCase();
		return ta < tb ? -1 : ta > tb ? 1 : 0;
	});
	st.subs = subs;
}

function writeActive(st, active) {
	st.text = active ? String(active.strText) : "";
	if (!active) st.dist = "";
	else if (Number(active.uiMarkerIconType) === 3) st.dist = "OFF PLANET";
	else st.dist = fmtDist(Number(active.fDistanceToPlayer));
}

function refresh(st) {
	const active = pickMain(st);
	buildSubs(st, active);
	writeActive(st, active);
}

function fill(st, mm) {
	st.list = [];
	if (!mm) return;
	for (const o of mm) {
		if (!o) continue;
		const t = o.strText ? String(o.strText) : "";
		if (!t || st.list.some((x) => String(x.strText) === t)) continue;
		st.list.push(o);
	}
}

function updateQuests(st, mm) {
	if (mm) st.marks = mm;
	fill(st, mm || st.marks);
	refresh(st);
}

function clearSteps(st) {
	st.objs = [];
	st.subs = [];
	st.id = "";
	st.disp = "";
	st.text = "";
	st.dist = "";
}

function setTitle(st, name) {
	const next = name != null ? String(name) : "";
	const changed = next.toLowerCase() !== st.name.toLowerCase();
	if (changed) {
		clearSteps(st);
		applyCache(st, next);
	}
	st.name = next;
	if (changed) updateQuests(st, st.marks);
	else refresh(st);
}

function noteStart(st, q) {
	if (!q) return;
	const nm = q.strQuestName != null ? String(q.strQuestName) : "";
	const started = q.uType !== undefined && q.uType !== null && Number(q.uType) === QUEST_ADDED;
	const gameActive = q.bActiveQuest === true || (q.uType !== undefined && q.uType !== null && Number(q.uType) === QUEST_ACTIVE);
	if (started && nm.length > 0) st.start = nm;
	if (gameActive) {
		st.tracked = true;
		if (nm.length > 0) setTitle(st, nm);
		return;
	}
	if (!started || nm.length === 0 || st.tracked) return;
	setTitle(st, nm);
}

function onUpdate(st, entries) {
	let accepted = false;
	for (const q of entries) {
		if (isProse(q)) continue;
		noteStart(st, q);
		if (isSelected(st, q) && carriesSteps(q)) {
			setObjs(st, q);
			remember(st, q);
			accepted = true;
		} else buffer(st, q);
	}
	if (!accepted) return;
	refresh(st);
}

function shown(st) {
	return [st.text, st.dist].concat(st.subs.map((s) => s.t + " " + s.d)).join(" | ");
}

function absent(st, words) {
	const blob = shown(st);
	for (const w of words) {
		if (blob.indexOf(w) >= 0) return false;
	}
	return true;
}

const m = (text, dist) => ({ strText: text, uiMarkerIconType: 1, fDistanceToPlayer: dist });
const markers = [m("Yumi", 127), m("Well", 110), m("Tuala", 130), m("Washakie", 400)];

const st = tracker();
setTitle(st, "Yumi");
updateQuests(st, markers);
onUpdate(st, [{ strQuestName: "Yumi", uQuestID: 2, ObjectiveDataA: [{ strObjectiveText: "Yumi" }] }]);
expect(st.text === "Yumi" && st.dist === "127 m", "Yumi's own step is cached with its marker distance");

setTitle(st, "PFB");
updateQuests(st, markers);
expect(st.text === "" && st.subs.length === 0 && absent(st, ["Yumi", "Well", "Tuala", "Washakie"]), "an empty step list shows no marker-derived rows");

onUpdate(st, [{ strQuestName: "PFB", uQuestID: 1, ObjectiveDataA: [{ strObjectiveText: "Washakie" }] }]);
expect(st.text === "Washakie" && st.dist === "400 m", "the subtitle is Washakie at 400 m");
expect(st.subs.length === 0 && absent(st, ["Yumi", "Well", "Tuala"]), "Yumi, Well, and Tuala appear nowhere");

updateQuests(st, markers);
expect(st.text === "Washakie" && st.dist === "400 m" && absent(st, ["Yumi", "Well", "Tuala"]), "a later compass tick does not bring the other markers back");

onUpdate(st, [{ strQuestName: "PFB", uQuestID: 1, uType: QUEST_TEXT, ObjectiveDataA: [{ strObjectiveText: "Quest text line" }] }]);
onUpdate(st, [{ strQuestName: "PFB", uQuestID: 1, bSummary: true, uType: 0, ObjectiveDataA: [{ strObjectiveText: "Summary line" }] }]);
expect(st.text === "Washakie" && absent(st, ["Quest text line", "Summary line"]), "a summary or quest-text update never becomes a bullet");

onUpdate(st, [{ strQuestName: "Other", uQuestID: 99, ObjectiveDataA: [{ strObjectiveText: "Yumi" }] }]);
expect(st.text === "Washakie" && absent(st, ["Yumi"]), "an update for a non-selected quest is ignored");

onUpdate(st, [{
	strQuestName: "PFB",
	uQuestID: 1,
	uType: 4,
	ObjectiveDataA: [
		{ strObjectiveText: "Washakie", bCompleted: true },
		{ strObjectiveText: "Report back" },
	],
}]);
expect(st.text === "Report back" && absent(st, ["Washakie"]), "a completed step drops out");

onUpdate(st, [{ strQuestName: "PFB", uQuestID: 1, uType: 3 }]);
expect(st.objs.length === 0 && st.text === "" && st.subs.length === 0 && absent(st, ["Yumi", "Well", "Tuala", "Washakie", "Report back"]), "a missing ObjectiveDataA clears");

setTitle(st, "Yumi");
expect(st.text === "Yumi" && st.dist === "127 m" && st.subs.length === 0 && absent(st, ["Washakie", "Report back", "Well", "Tuala"]), "switching to Yumi shows only Yumi, with no previous steps and no hold");

const late = tracker();
setTitle(late, "POWER FROM BEYOND");
updateQuests(late, markers);
expect(late.text === "" && late.subs.length === 0 && absent(late, ["Yumi", "Well", "Tuala", "Washakie"]), "a title with no steps yet shows no foreign markers");
onUpdate(late, [{
	strQuestName: "POWER FROM BEYOND",
	uType: 15,
	ObjectiveDataA: [
		{ strObjectiveText: "Scan the anomaly" },
		{ strObjectiveText: "Return to the lodge" },
	],
}]);
expect(late.text === "Scan the anomaly" && late.subs.length === 1 && late.subs[0].t === "Return to the lodge" && absent(late, ["Yumi", "Well", "Tuala", "Washakie"]), "a later step update fills the subtitle and the bullet");

const early = tracker();
onUpdate(early, [{
	strQuestName: "POWER FROM BEYOND",
	uQuestID: 7,
	uType: 15,
	ObjectiveDataA: [
		{ strObjectiveText: "Scan the anomaly" },
		{ strObjectiveText: "Return to the lodge" },
	],
}]);
expect(early.text === "" && early.name === "", "an update before the title does not invent a card");
setTitle(early, "POWER FROM BEYOND");
updateQuests(early, markers);
expect(early.text === "Scan the anomaly" && early.subs.length === 1 && early.subs[0].t === "Return to the lodge" && absent(early, ["Yumi", "Well", "Tuala", "Washakie"]), "the title picks up the buffered steps");

const named = tracker();
setTitle(named, "PFB");
onUpdate(named, [{ strQuestName: "PFB", uQuestID: 1, ObjectiveDataA: [{ strObjectiveText: "Washakie" }] }]);
onUpdate(named, [{ strQuestName: "PFB", ObjectiveDataA: [{ strObjectiveText: "Talk to the contact" }] }]);
expect(named.text === "Talk to the contact" && named.id === "1" && absent(named, ["Washakie", "Yumi"]), "a name-only update still applies after an id is stored");

const pick = funcBody(as, "hz27PickMain");
expect(pick.indexOf("3000") < 0 && pick.indexOf("list[0]") < 0 && pick.indexOf("hzHeld") < 0, "the subtitle has no hold and no foreign-marker fallback");
expect(pick.indexOf("hz27QFirst") >= 0 && pick.indexOf("hz27QMark") >= 0, "the subtitle is the selected quest's first open step");
const subs = funcBody(as, "hz27QBuildSubs");
expect(subs.indexOf("hz27QObjs") >= 0 && subs.indexOf("subs.push") < 0, "bullets are taken from the selected quest's steps");
const setBody = funcBody(as, "hz27QSetObjs");
expect(setBody.indexOf("this.hz27QObjs = []") >= 0, "a missing objective array clears the step list");
expect(setBody.indexOf("bCompleted") >= 0 && setBody.indexOf("bFailed") >= 0 && setBody.indexOf("bDormant") >= 0, "completed, failed, and dormant steps are dropped");
const upd = funcBody(as, "hzOnQuestUpdate");
expect(upd.indexOf("uQuestID") >= 0 && upd.indexOf("uDisplayedQuestID") >= 0, "an update must match the selected quest id");
expect(upd.indexOf("hz27QIsProse") >= 0 && funcBody(as, "hz27QIsProse").indexOf("HDT_QUEST_TEXT_UPDATED") >= 0, "quest-text and summary updates are not steps");
expect(upd.indexOf("hz27QBuildSubs") >= 0 && upd.indexOf("hzQSync") >= 0, "the update handler rebuilds the bullets and syncs the card");
expect(upd.indexOf("hz27QBuffer") >= 0, "an update is kept until the title arrives");
expect(funcBody(as, "hz27QCarriesSteps").indexOf("ObjectiveDataA") >= 0, "a step list is accepted even when the type is outside the old list");
expect(funcBody(as, "hz27QIsSelected").indexOf("strQuestName") >= 0, "a name can still match after an id is stored");
const title = funcBody(as, "hzSetQuestTitle");
expect(title.indexOf("hz27QClearSteps") >= 0 && title.indexOf("hz27QApplyCache") >= 0 && title.indexOf("hzUpdateQuests") >= 0, "a new title clears, restores that quest's steps, and reruns the marker lookup");
const qdata = funcBody(as, "hzOnQuestData");
expect(qdata.indexOf("bActive === true") >= 0 && qdata.indexOf("break") >= 0, "the card still takes the first tracked quest");
expect(qdata.indexOf('hzSetQuestTitle("")') >= 0 && qdata.indexOf("hzQListReady") >= 0 && qdata.indexOf("hzQStart") >= 0 && qdata.indexOf("hzRefreshVisibility") < 0, "only a ready list with nothing tracked and no mission start clears a leftover title");
const noteAt = as.indexOf("function hz27QNoteStart");
const noteAround = as.slice(Math.max(0, noteAt - 900), noteAt) + funcBody(as, "hz27QNoteStart");
expect(noteAround.indexOf("HZ27_UT_QUEST_ADDED") >= 0 && noteAround.indexOf("HUDNotification_SetMissionActive") >= 0 && funcBody(as, "hz27QNoteStart").indexOf("dispatchEvent") < 0 && funcBody(as, "hz27QNoteStart").indexOf("SetActive") < 0, "a mission start is shown from the toast, and the card does not set the game's active quest");
expect(as.indexOf("HZ27_UT_QUEST_ACTIVE:uint = 1") >= 0 && as.indexOf("HZ27_UT_QUEST_ADDED:uint = 3") >= 0, "quest-added is 3 and set-active is 1");
expect(as.indexOf("HUDMessagesMenu.as") >= 0 && as.indexOf("QUEST_ADDED 3") >= 0, "the numbers cite the messages-menu enum");
expect(funcBody(as, "hz27QNoteStart").indexOf("== 1") < 0 && funcBody(as, "hz27QNoteStart").indexOf("== 3") < 0, "the start check uses the named quest-update constants");
expect(funcBody(as, "hzSessionClear").indexOf('this.hzQStart = ""') >= 0, "a new game drops the previous character's started quest");
expect(funcBody(as, "hzQListReady").indexOf("dataReady") >= 0 && funcBody(as, "hzQListReady").indexOf("qs.length == 0") >= 0, "a clear requires a ready, non-empty quest list");
expect(funcBody(as, "hzRefreshVisibility").indexOf("hzQTracked") < 0, "quest visibility stays on the existing settings and the quest-marker bit");
expect(funcBody(as, "hzSessionClear").indexOf("this.hzQTitle.text = this.hzUActObj") >= 0, "a new game writes the same empty-title placeholder");
expect(funcBody(as, "hzCardApplyLoc").indexOf("this.hzQName.toUpperCase()") >= 0, "a language stamp keeps the live quest name");
expect(funcBody(as, "hzCardApplyLoc").indexOf("if(this.hzQTitle) { this.hzQTitle.text = this.hzUActObj; }") < 0, "a language stamp does not replace a live quest title with the placeholder");

function listReady(e, qs) {
	if (e == null || e.data == null || !Array.isArray(qs) || qs.length === 0) return false;
	const host = e.fromClient;
	if (host != null && Object.prototype.hasOwnProperty.call(host, "dataReady") && host.dataReady !== true) return false;
	return true;
}

function onQuestData(st, e) {
	const data = e != null ? e.data : null;
	const qs = data != null && Array.isArray(data.aQuests) ? data.aQuests : null;
	let name = "";
	let anyActive = false;
	if (qs) {
		for (const q of qs) {
			if (q && q.bActive === true) {
				anyActive = true;
				if (q.sName) { name = String(q.sName); break; }
			}
		}
	}
	if (name.length > 0) { st.tracked = true; setTitle(st, name); }
	else if (!anyActive && listReady(e, qs)) {
		st.tracked = false;
		if (st.start.length > 0) setTitle(st, st.start);
		else if (st.name.length > 0) setTitle(st, "");
	}
}

function showing(label) {
	const card = tracker();
	setTitle(card, "One Small Step");
	onUpdate(card, [{ strQuestName: "One Small Step", uQuestID: 3448, ObjectiveDataA: [{ strObjectiveText: "Follow Lin" }] }]);
	updateQuests(card, [m("Follow Lin", 12)]);
	onQuestData(card, label);
	return card;
}

const keepNull = showing(null);
expect(keepNull.name === "One Small Step" && keepNull.text === "Follow Lin" && keepNull.id === "3448" && keepNull.dist === "12 m", "a null payload keeps the showing title, step, id, and distance");
const keepData = showing({ data: null });
expect(keepData.name === "One Small Step" && keepData.id === "3448" && keepData.dist === "12 m", "a null e.data keeps the showing title");
const keepMissing = showing({ data: {}, fromClient: { dataReady: true } });
expect(keepMissing.name === "One Small Step" && keepMissing.text === "Follow Lin", "a missing aQuests keeps the showing title");
const keepEmpty = showing({ data: { aQuests: [] }, fromClient: { dataReady: true } });
expect(keepEmpty.name === "One Small Step" && keepEmpty.text === "Follow Lin" && keepEmpty.id === "3448", "an empty quest array keeps the showing title");
const keepPartial = showing({ data: { aQuests: [{ sName: "Side Job", bActive: false }] }, fromClient: { dataReady: false } });
expect(keepPartial.name === "One Small Step" && keepPartial.text === "Follow Lin", "a provider that is not ready keeps the showing title");
const cleared = showing({ data: { aQuests: [{ sName: "Side Job", bActive: false }, { sName: "One Small Step", bActive: false }] }, fromClient: { dataReady: true } });
expect(cleared.name === "" && cleared.text === "" && cleared.id === "" && cleared.dist === "", "a ready list with nothing tracked clears the title and its steps");
const tracked = showing({ data: { aQuests: [{ sName: "Side Job", bActive: false }, { sName: "One Small Step", bActive: true }] } });
expect(tracked.name === "One Small Step" && tracked.text === "Follow Lin", "a tracked quest still shows, and an untracked entry before it does not");
const firstTracked = showing({ data: { aQuests: [{ sName: "Side Job", bActive: true }, { sName: "One Small Step", bActive: true }] }, fromClient: { dataReady: true } });
expect(firstTracked.name === "Side Job", "the first tracked quest is still the one shown");

const fresh = tracker();
onUpdate(fresh, [{ strQuestName: "One Small Step", uQuestID: 3448, uType: QUEST_ADDED, ObjectiveDataA: [{ strObjectiveText: "Board the ship" }] }]);
expect(fresh.name === "One Small Step" && fresh.text === "Board the ship" && fresh.start === "One Small Step" && fresh.tracked === false, "Mission started shows that quest when nothing is tracked");
onQuestData(fresh, { data: { aQuests: [{ sName: "One Small Step", bActive: false }] }, fromClient: { dataReady: true } });
expect(fresh.name === "One Small Step" && fresh.text === "Board the ship", "a ready list with nothing tracked keeps the quest the toast started");
onUpdate(fresh, [{ strQuestName: "Side Job", uQuestID: 9, uType: QUEST_ADDED, ObjectiveDataA: [{ strObjectiveText: "Meet the contact" }] }]);
expect(fresh.name === "Side Job" && fresh.text === "Meet the contact", "a later mission start replaces the card while nothing is tracked");
onQuestData(fresh, { data: { aQuests: [{ sName: "Side Job", bActive: false }, { sName: "One Small Step", bActive: true }] }, fromClient: { dataReady: true } });
expect(fresh.name === "One Small Step" && fresh.tracked === true, "a tracked quest replaces the started one");
onUpdate(fresh, [{ strQuestName: "Side Job", uQuestID: 9, uType: QUEST_ADDED, ObjectiveDataA: [{ strObjectiveText: "Meet the contact" }] }]);
expect(fresh.name === "One Small Step", "a mission start does not replace a tracked quest");
const marked = tracker();
onUpdate(marked, [{ strQuestName: "One Small Step", uType: QUEST_ACTIVE, bActiveQuest: true, ObjectiveDataA: [{ strObjectiveText: "Talk to Sarah" }] }]);
expect(marked.name === "One Small Step" && marked.text === "Talk to Sarah" && marked.tracked === true, "an update the game marks active shows that quest");

// A new game logged these as k:'quest', in this order, with nothing tracked.
// The first quest was logged twice (the start and its objective). The last start is the card.
const vigilance = { strQuestName: "VIGILANCE: The Signal", uQuestID: 101, uType: QUEST_ADDED, ObjectiveDataA: [{ strObjectiveText: "Investigate the SOS signal." }] };
const vigilanceStep = { strQuestName: "VIGILANCE: The Signal", uQuestID: 101, uType: 8, ObjectiveDataA: [{ strObjectiveText: "Investigate the SOS signal." }] };
const salvage = { strQuestName: "Salvage Runner Resupply Contracts", uQuestID: 202, uType: QUEST_ADDED, ObjectiveDataA: [{ strObjectiveText: "Deliver Salvage Crates to Hopetown" }] };
const oneSmall = { strQuestName: "One Small Step", uQuestID: 3448, uType: QUEST_ADDED, ObjectiveDataA: [{ strObjectiveText: "Follow Supervisor Lin" }] };
const burst = tracker();
onUpdate(burst, [vigilance, vigilanceStep, salvage, oneSmall]);
expect(burst.name === "One Small Step" && burst.text === "Follow Supervisor Lin" && burst.tracked === false && burst.start === "One Small Step", "several starts in one list, with nothing active, show the last quest");
const seq = tracker();
onUpdate(seq, [vigilance]);
onUpdate(seq, [vigilanceStep]);
expect(seq.name === "VIGILANCE: The Signal" && seq.text === "Investigate the SOS signal.", "the first start shows until a later one arrives");
onUpdate(seq, [salvage]);
expect(seq.name === "Salvage Runner Resupply Contracts" && seq.text === "Deliver Salvage Crates to Hopetown", "the second start replaces the first while nothing is tracked");
onUpdate(seq, [oneSmall]);
expect(seq.name === "One Small Step" && seq.text === "Follow Supervisor Lin" && seq.tracked === false, "separate events in log order still end on the last start");
const lockedFirst = tracker();
onUpdate(lockedFirst, [Object.assign({}, vigilance, { bActiveQuest: true })]);
onUpdate(lockedFirst, [salvage]);
onUpdate(lockedFirst, [oneSmall]);
expect(lockedFirst.name === "VIGILANCE: The Signal" && lockedFirst.tracked === true && lockedFirst.text === "Investigate the SOS signal.", "an earlier quest the game marks active is not replaced by later starts");
const afterHold = tracker();
onUpdate(afterHold, [vigilance, vigilanceStep, salvage, oneSmall]);
expect(afterHold.name === "One Small Step", "before the hold, the card is still the last start");
onUpdate(afterHold, [{ strQuestName: "VIGILANCE: The Signal", uQuestID: 101, uType: QUEST_ACTIVE, bActiveQuest: true, ObjectiveDataA: [{ strObjectiveText: "Investigate the SOS signal." }] }]);
expect(afterHold.name === "VIGILANCE: The Signal" && afterHold.tracked === true && afterHold.text === "Investigate the SOS signal.", "the quest the hold sets active replaces the last start");
const build = funcBody(as, "hz27QBuild");
expect(build.indexOf(',13,"rg","mut"') >= 0 && build.indexOf(",11,") < 0, "quest sub-lines are 13 px");

expect(checks.split("\n")[6].indexOf("quest_tracker_test.js") >= 0, "CHECKS lists the quest tracker suite");
expect(checks.indexOf("Digital: O2 fills from 7 o'clock, CO2 from 5 o'clock") >= 0, "CHECKS names the digital gauge starts");
expect(log.indexOf("steps come only from the selected quest") >= 0, "the changelog describes the selected-quest tracker");

const bio = funcBody(as, "hz27BioHide");
expect(bio.indexOf("this.hzShowAfflictions && !this.hzUserHidden") >= 0, "the bio popup follows the afflictions card");
expect(bio.indexOf("this.hzHideVanillaWatch && this.hzWatchStyle != 1 && this.hzWatchStyle != 2") >= 0, "the bio popup shows in Original Vanilla Watch mode (user 2026-11-10 10:11; was: does not follow the watch style)");
const det = funcBody(as, "hz31DetHide");
expect(det.indexOf("this.hzStealthOn || this.hzEnemyBarOn || this.hzEdgePulse") >= 0, "the detection ring follows the combat cues");
expect(det.indexOf("this.hzHideVanillaWatch && this.hzWatchStyle != 1 && this.hzWatchStyle != 2") >= 0, "the detection ring shows in Original Vanilla Watch mode (user 2026-11-10 10:11; was: does not follow the watch style)");

if (failed) {
	console.error(failed + " failed");
	process.exit(1);
}
console.log("quest tracker tests passed");
