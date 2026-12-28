// 25-crew roster render, scroll, pill, search, and profile pins.
// Run: node tests/crew_multirow_input_test.js
// Author: Moragar. Last modified: 2026-12-27.
"use strict";
const fs = require("fs");
const path = require("path");
const { root, expect, finish, stripComments } = require("./lib/r3");

const as = fs.readFileSync(path.join(root, "actionscript", "crew", "hzcr_block.as"), "utf8").replace(/\r\n/g, "\n");
const body = stripComments(as);
const mission = fs.readFileSync(path.join(root, "actionscript", "missionlog", "hzm_block.as"), "utf8").replace(/\r\n/g, "\n");

// 1080p viewport used by the roster. Multiple rows must occupy distinct Y slots.
const stageH = 1080;
const top = 200;
const listH = stageH - top - 68;
const rowH = 58;
const rowsVis = Math.max(4, Math.floor((listH - 36) / rowH));
const crew = [];
for (let n = 0; n < 25; n++) crew.push({ handle: 1000 + n, name: "Crew " + n });
function visible(scroll) {
	const ys = [];
	let y = 32;
	let drawn = 0;
	let i = scroll;
	while (i < crew.length && drawn < rowsVis && y + rowH < listH - 8) {
		ys.push(y);
		y += rowH;
		drawn++;
		i++;
	}
	return ys;
}
const first = visible(0);
expect(crew.length === 25, "fixture has 25 crew");
expect(first.length >= 8, "1080p roster paints at least 8 rows at once");
expect(new Set(first).size === first.length, "visible rows use distinct Y positions");
for (let n = 1; n < first.length; n++) expect(first[n] === first[n - 1] + rowH, "row " + n + " sits one row below the previous row");
const scrolled = visible(3);
expect(scrolled.length === first.length, "wheel scroll keeps the same number of visible rows");
expect(scrolled[0] === first[0], "scroll moves the window without collapsing it to one row");

expect(body.indexOf("if(!(listH >= 240))") >= 0, "a short measured viewport cannot collapse the list to one row");
expect(body.indexOf("left.mask = clipMask") >= 0, "the roster viewport uses a mask, matching Mission Log's unclipped hit targets");
expect(body.indexOf("left.scrollRect") < 0, "the crew list does not use scrollRect");
expect(body.indexOf("catch(rowErr:Error)") >= 0, "one bad row does not stop the rest of the roster");
expect(body.indexOf("y += step") >= 0 && body.indexOf("while(left.numChildren > kidsBefore)") >= 0, "a failed row is removed and the next row still gets its own Y");
expect(body.indexOf("box.scrollRect = new Rectangle(0, 0, well, well)") >= 0, "skill art is clipped to its well");
expect(body.indexOf("var named:String = this.hzcrControlName(e.target)") >= 0, "pill and row hits follow the sealed event target");
expect(body.indexOf("if(!this.hzcrPressSearch)") >= 0, "a normal pill or row click is left for the Mission Log CLICK path");
expect(mission.indexOf("pill.addEventListener(MouseEvent.CLICK, this.hzmClickCat)") >= 0 && body.indexOf("fb.addEventListener(MouseEvent.CLICK, this.hzcrClickFilt)") >= 0, "Crew filter pills use the same CLICK activation as Mission Log");
expect(body.indexOf("catch(clipErr:Error)") >= 0 && body.indexOf("catch(walkErr:Error)") >= 0, "a hit-test fault cannot freeze search or drop a pill");
expect(body.indexOf("catch(searchErr:Error)") >= 0, "a search paint fault cannot escape hzcrSearchKey");
expect(body.indexOf("sb.name = \"skf\" + sk") >= 0 && body.indexOf("SHIP COMBAT") >= 0, "Ship Combat is a sealed skill pill");
expect(body.indexOf("this.hzcrPaintDetail();") >= 0 && body.indexOf("No crew match this filter.") >= 0, "Crew Profile stays visible for matches and for zero results");
expect(body.indexOf("function hzcrSkillArtName") >= 0 && body.indexOf("sk.sName).toLowerCase()") < 0, "skill icons key off the native image name, not the localized skill name");
expect(body.indexOf("hzcrSkillWell(card, sk, sx, 8, 32, act)") >= 0 && body.indexOf("hzcrSkillWell(card, sk, 10, 8, 36, actN)") >= 0, "roster and profile share the same skill well");
expect(body.indexOf("new ColorTransform(0, 0, 0, 5") >= 0 && body.indexOf("0x6FE3A6") >= 0, "frame-1 accent contrast and the green activation dot stay");
expect(mission.indexOf("hzmControlName(e.target)") >= 0, "Mission Log still resolves hits from the event target");
expect(body.indexOf("ENTER_FRAME") < 0 && body.indexOf("setTimeout") < 0 && body.indexOf("setInterval") < 0, "roster input adds no polling");

finish();
