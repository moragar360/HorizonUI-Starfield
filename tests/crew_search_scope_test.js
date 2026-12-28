// Crew search scope: a typed query searches every crew member, and clearing it
// restores the skill pill. Also pins the expanded mouse ring and miss-target log.
// Run: node tests/crew_search_scope_test.js
// Author: Moragar. Last modified: 2026-12-28.
"use strict";
const fs = require("fs");
const path = require("path");
const { root, expect, finish, stripComments, fnText } = require("./lib/r3");

const as = fs.readFileSync(path.join(root, "actionscript", "crew", "hzcr_block.as"), "utf8").replace(/\r\n/g, "\n");
const body = stripComments(as);
const main = fs.readFileSync(path.join(root, "src", "main.cpp"), "utf8").replace(/\r\n/g, "\n");

// Same rule as hzcrFiltOk: assignment tabs stay, and a non-empty query skips the skill pill.
function visible(crew, filt, skillFilt, query) {
	return crew.filter((c) => {
		if (filt === 1 && c.ship !== true) return false;
		if (skillFilt > 0 && query.length === 0 && c.skill !== skillFilt) return false;
		if (query.length > 0 && String(c.tag).indexOf(query) < 0) return false;
		return true;
	});
}

const crew = [
	{ tag: "alpha", skill: 1, ship: true },
	{ tag: "bravo", skill: 5, ship: true },
	{ tag: "charlie", skill: 5, ship: false }
];

expect(visible(crew, 0, 5, "").map((c) => c.tag).join(",") === "bravo,charlie", "Science with an empty query keeps only Science crew");
expect(visible(crew, 0, 5, "alpha").map((c) => c.tag).join(",") === "alpha", "a typed name outside the skill pill still matches");
expect(visible(crew, 0, 5, "zzz").length === 0, "a typed name that matches nobody stays empty");
expect(visible(crew, 0, 5, "").length === 2, "clearing the query restores the Science rows");
expect(visible(crew, 1, 5, "charlie").length === 0, "search still respects the Ship assignment tab");

const filt = fnText(body, "hzcrFiltOk");
expect(filt && filt.body.indexOf("this.hzcrQuery.length == 0 && this.hzcrSkillFilt > 0") >= 0, "hzcrFiltOk skips the skill test only while the query is non-empty");
expect(filt && filt.body.indexOf("ASSIGNMENT_TYPE_SHIP") >= 0, "hzcrFiltOk still applies the assignment tab during search");

const clear = fnText(body, "hzcrClearSearch");
expect(clear && clear.body.indexOf("this.hzcrQuery = \"\"") >= 0 && clear.body.indexOf("hzcrSkillFilt") < 0, "clearing search leaves hzcrSkillFilt selected");
expect(clear && clear.body.indexOf("this.hzcrApply()") >= 0, "clearing search rebuilds the list so the skill pill applies again");

const note = fnText(body, "hzcrNote");
expect(note && note.body.indexOf("scope=") >= 0 && note.body.indexOf("hzcrQuery") >= 0, "the search log records scope without the typed text");

const paint = fnText(body, "hzcrPaintList");
expect(paint && paint.body.indexOf("searchAll") >= 0 && paint.body.indexOf("hzcrView.length") >= 0, "the list header count is the search result while a query is typed");
expect(body.indexOf("hzcrEmptyText()") >= 0 && body.indexOf("No crew match this search.") >= 0, "a search miss uses the search empty state");

const hit = fnText(body, "hzcrHitLine");
expect(hit && hit.body.indexOf("hzcrMissTarget") >= 0 && hit.body.indexOf("miss=") >= 0, "a hit line with no Horizon control records the miss target");
const miss = fnText(body, "hzcrMissTarget");
expect(miss && miss.body.indexOf("t.parent") >= 0 && miss.body.indexOf(".text") < 0, "miss logging walks clip parents and does not copy text");
expect(body.indexOf("ENTER_FRAME") < 0 && body.indexOf("setTimeout") < 0 && body.indexOf("setInterval") < 0, "search scope and miss logging add no polling");

expect(main.indexOf("kCrewMouseCap = 256") >= 0 && main.indexOf("kCrewMouseCap = 48") < 0, "the Crew mouse ring holds 256 entries");
expect(main.indexOf("kCrewMouseDetail = 192") >= 0, "the ring detail can hold a miss clip chain");
const flushAt = main.indexOf("void FlushCrewMouseTrace");
const flush = main.slice(flushAt, main.indexOf("const char* VkToCode", flushAt));
expect(flush.indexOf("REX::INFO") >= 0 && flush.indexOf("crew mouse: flush") >= 0, "the ring still flushes on Crew close, not from the window click");
const wnd = main.slice(main.indexOf("LRESULT CALLBACK HzWndProc"), main.indexOf("void EnsureSubclass"));
expect(wnd.indexOf("REX::INFO") < 0 && wnd.indexOf("ofstream") < 0, "the larger ring still does not write the log from WndProc");

finish("crew search scope");
