// Crew search, one-result selection, first click, and sort layering pins.
// Run: node tests/crew_search_input_test.js
// Author: Moragar. Last modified: 2026-12-27.
"use strict";
const fs = require("fs");
const path = require("path");
const { root, expect, finish, stripComments } = require("./lib/r3");

const as = fs.readFileSync(path.join(root, "actionscript", "crew", "hzcr_block.as"), "utf8").replace(/\r\n/g, "\n");
const body = stripComments(as);

expect(as.indexOf("function hzcrSearchRefresh") >= 0 && as.indexOf("this.hzcrPaintDetail();") >= 0, "search refresh repaints Crew Profile");
expect(/code == \"ok\"[\s\S]{0,220}hzcrSearchRefresh/.test(as), "Enter refreshes the profile and releases typing");
expect(/code == \"bksp\"[\s\S]{0,280}hzcrSearchRefresh/.test(as), "Backspace refreshes the profile");
expect(/code\.indexOf\(\"ch:\"\)[\s\S]{0,180}hzcrSearchRefresh/.test(as), "typed characters refresh the list and profile immediately");
expect(as.indexOf("picked.length == 1") >= 0 && as.indexOf("uint(picked[0].c.uHandle)") >= 0, "exactly one result selects that crew member by handle");
expect(as.indexOf("uint(this.hzcrView[i].c.uHandle) == keep") >= 0, "selection identity stays the handle, never the display name");
expect(as.indexOf("this.hzcrSel = this.hzcrView.length > 0 ? this.hzcrSkipHead(0, 1) : 0") >= 0, "multiple results keep the previous handle or select the first visible crew row");
expect(as.indexOf("if(ev == \"Accept\" && (this.hzcrPtrDown || this.hzcrMouseActed)) { return true; }") >= 0, "a click that arrives as Accept while the pointer is down does not open Assign");
expect(as.indexOf("this.hzcrActivatePress(this.hzcrPressName)") >= 0, "the first mouse up activates the pressed row or filter");
expect(as.indexOf("function hzcrClearSearch") >= 0 && as.indexOf("Assignment and skill filters stay") >= 0, "clear X keeps assignment and skill filters");
expect(as.indexOf("this.hzcrQuery.length == 0 && this.hzcrSkillFilt > 0") >= 0, "a typed search skips the skill filter and searches every crew member");
expect(as.slice(as.indexOf("function hzcrClearSearch"), as.indexOf("function hzcrResetFilters")).indexOf("hzcrSkillFilt") < 0, "clearing search does not reset the selected skill pill");
expect(as.indexOf("searchAll") >= 0 && as.indexOf("scope=") >= 0 && as.indexOf("noSearch") >= 0, "search header, empty state, and log say the query covers all crew");
expect(as.indexOf("this.hzcrFilt = 0") >= 0 && as.indexOf("this.hzcrSkillFilt = 0") >= 0 && as.indexOf("function hzcrResetFilters") >= 0, "Reset Filters restores All and All Skills");
expect(as.indexOf("function hzcrSearchOff") >= 0 && as.indexOf("code == \"cancel\"") >= 0, "Escape and cancel release search capture");
expect(as.indexOf("hzcrDrawSortMenu") >= 0 && as.indexOf("this.hzcrChrome, W - 296") >= 0, "the sort menu is a chrome-level popup above the header");
expect(as.indexOf("hzcrSortDismiss") >= 0 && as.indexOf("hzcrSortOpen && ev == \"Cancel\"") >= 0, "Escape and an outside press dismiss the sort menu without activating Reset Filters");
expect(body.indexOf("ENTER_FRAME") < 0 && body.indexOf("setTimeout") < 0 && body.indexOf("setInterval") < 0, "crew search stays event-driven");

finish();
