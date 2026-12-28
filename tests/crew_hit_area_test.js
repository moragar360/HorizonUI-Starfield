// Crew row and pill hit-area pins. Scaleform shape hits miss glyph gaps and low-alpha fills,
// so every roster row and filter pill is one bounds target with children muted.
// Run: node tests/crew_hit_area_test.js
// Author: Moragar. Last modified: 2026-12-27.
"use strict";
const fs = require("fs");
const path = require("path");
const { root, expect, finish, stripComments } = require("./lib/r3");

const as = fs.readFileSync(path.join(root, "actionscript", "crew", "hzcr_block.as"), "utf8").replace(/\r\n/g, "\n");
const asg = fs.readFileSync(path.join(root, "actionscript", "crew", "hzca_block.as"), "utf8").replace(/\r\n/g, "\n");
const body = stripComments(as);

expect(as.indexOf("function hzcrSealHit") >= 0 && as.indexOf("function hzcrMuteKids") >= 0, "rows and pills seal one hit target and mute decorative children");
expect(as.indexOf("this.hzcrSealHit(card)") >= 0 && as.indexOf("card.name = \"row\" + i") >= 0, "each crew row is sealed after name, assignment, and skills are drawn");
expect(as.indexOf("this.hzcrSealHit(fb)") >= 0 && as.indexOf("this.hzcrSealHit(sb)") >= 0 && as.indexOf("this.hzcrSealHit(mb)") >= 0, "assignment pills, skill pills, and view tabs are sealed full-pill targets");
expect(as.indexOf("this.hzcrSealHit(sortBtn)") >= 0 && as.indexOf("this.hzcrSealHit(reset)") >= 0, "Sort and Reset Filters are sealed full-button targets");
expect(as.indexOf("hitTestPoint(sx, sy, false)") >= 0 && as.indexOf("hitTestPoint(sx, sy, true)") < 0, "hit testing uses control bounds, not shape pixels");
expect(as.indexOf("this.hzcrPointInNamed(targetName, e.stageX, e.stageY)") >= 0 && as.indexOf("this.hzcrHitWalk(this.hzcrRoot, e.stageX, e.stageY)") >= 0, "the sealed event target wins only when the point is inside it, otherwise stage bounds decide");
expect(as.indexOf("stage.addEventListener(MouseEvent.MOUSE_DOWN, this.hzcrOnStageDown, true)") >= 0 && as.indexOf("this.hzcrMuteNative(this.TabBar_mc)") >= 0, "stage capture sees Board and Matrix clicks, and the vanilla tab bar cannot keep the hit");
expect(as.indexOf("this.hzcrHitLine(\"down\"") >= 0 && as.indexOf("box=") >= 0 && as.indexOf("redraw=") >= 0 && as.indexOf("getBounds(node.stage)") >= 0, "a press logs stage coordinates, the control bounds, the event target, and whether a redraw happened");
expect(as.indexOf("function hzcrMissTarget") >= 0 && as.indexOf("miss=") >= 0 && as.indexOf("t.mouseEnabled") >= 0 && as.indexOf("t.alpha") >= 0, "a missed Crew click logs the receiving clip, parents, visibility, mouse flag, and alpha");
expect(as.indexOf("upName == this.hzcrPressName || this.hzcrPressStillHit(e)") >= 0 && as.indexOf("upName.length == 0 || this.hzcrPressStillHit") < 0, "a release on a different control is dropped unless the press still contains the pointer");
expect(as.indexOf("node.mouseChildren === false") >= 0, "a sealed control does not let a child clip steal the hit");
expect(as.indexOf("hitTestPoint(e.stageX, e.stageY, false)") >= 0, "mouse-up still-hit uses stage bounds, including after the list is clipped");
expect(as.indexOf("hzcrClipOk") >= 0 && as.indexOf("scrollRect") >= 0 && as.indexOf("setChildIndex(this.hzcrRoot") >= 0, "scroll clips reject hits outside the pane, and the Horizon root stays above native clips");
expect(as.indexOf("this.hzcrMuteNative(this.PreviewSceneRect_mc)") >= 0 && as.indexOf("ch.mouseChildren = false") >= 0, "native ShipCrewMenu clips cannot keep mouse or tab hits");
expect(as.indexOf("clip.gotoAndStop(1)") >= 0 && as.indexOf("gotoAndStop(rank)") < 0 && as.indexOf("new ColorTransform(0, 0, 0, 5") >= 0 && as.indexOf("hzcrTintTree") >= 0, "SkillPatches art stays on the glyph frame and is tinted opaque across every nested shape");
expect(asg.indexOf("row.mouseChildren = false") >= 0 && asg.indexOf("row.getChildAt(hi).mouseEnabled = false") >= 0 && asg.indexOf("hitTestPoint(e.stageX, e.stageY, true)") < 0 && asg.indexOf("hitTestPoint(e.stageX, e.stageY, false)") >= 0, "Assign popup rows mute child hits and use full button bounds");
expect(body.indexOf("ENTER_FRAME") < 0 && body.indexOf("setTimeout") < 0 && body.indexOf("setInterval") < 0, "hit sealing adds no polling");

finish();
