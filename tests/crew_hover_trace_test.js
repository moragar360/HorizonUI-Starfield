// Crew header hover, Clear bubbling, and double-click trace pins.
// Hover may only toggle a pre-created ring. It must not repaint chrome or the list.
// Run: node tests/crew_hover_trace_test.js
// Author: Moragar. Last modified: 2026-12-28.
"use strict";
const fs = require("fs");
const path = require("path");
const { root, expect, finish, stripComments, fnText } = require("./lib/r3");

const as = fs.readFileSync(path.join(root, "actionscript", "crew", "hzcr_block.as"), "utf8").replace(/\r\n/g, "\n");
const body = stripComments(as);
const main = fs.readFileSync(path.join(root, "src", "main.cpp"), "utf8").replace(/\r\n/g, "\n");

const mode = fnText(body, "hzcrSetMode");
expect(mode && mode.body.indexOf("this.hzcrMode = next") >= 0 && mode.body.indexOf("hzcrPaintChrome") >= 0 && mode.body.indexOf("hzcrPaintList") >= 0, "Board and Matrix clicks switch the live view and repaint");
expect(body.indexOf("if(this.hzcrMode == 1) { this.hzcrView = this.hzcrGroup(picked); }") >= 0, "Board groups the filtered roster by assignment");
expect(body.indexOf("else if(this.hzcrMode == 2) { this.hzcrView = this.hzcrMatrix(picked); }") >= 0, "Matrix groups the filtered roster by skill");
expect(body.indexOf("this.hzcrSetMode(int(String(e.currentTarget.name).substr(4)))") >= 0, "mode0, mode1, and mode2 clicks call hzcrSetMode");
expect(body.indexOf("if(nm.indexOf(\"mode\") == 0) { this.hzcrSetMode(int(nm.substr(4))); return; }") >= 0, "a stage mouse-up on Board or Matrix also switches the view");

const bind = fnText(body, "hzcrBindHover");
expect(bind && bind.body.indexOf("hi.mouseEnabled = false") >= 0 && bind.body.indexOf("hi.visible = false") >= 0, "the hover ring starts hidden and cannot take the click");
expect(bind && bind.body.indexOf("MouseEvent.ROLL_OVER") >= 0 && bind.body.indexOf("MouseEvent.ROLL_OUT") >= 0, "header pills listen for roll over and roll out");
expect(bind && bind.body.indexOf("hzcrPaintChrome") < 0 && bind.body.indexOf("hzcrPaintList") < 0, "binding hover does not repaint");
const on = fnText(body, "hzcrHoverOn");
const off = fnText(body, "hzcrHoverOff");
expect(on && on.body.indexOf("hi.visible = true") >= 0 && on.body.indexOf("hzcrPaintChrome") < 0 && on.body.indexOf("hzcrPaintList") < 0 && on.body.indexOf("removeChild") < 0, "roll over only shows the existing ring");
expect(off && off.body.indexOf("hi.visible = false") >= 0 && off.body.indexOf("hzcrPaintChrome") < 0 && off.body.indexOf("hzcrPaintList") < 0 && off.body.indexOf("removeChild") < 0, "roll out only hides the existing ring");
expect(body.indexOf("this.hzcrBindHover(mb, 130, 32)") >= 0 && body.indexOf("this.hzcrBindHover(fb, fw, 26)") >= 0 && body.indexOf("this.hzcrBindHover(sb, sw, 26)") >= 0, "Roster, Board, Matrix, assignment pills, and skill pills get the hover ring");
expect(body.indexOf("ENTER_FRAME") < 0 && body.indexOf("setTimeout") < 0 && body.indexOf("setInterval") < 0, "hover adds no polling");

const clear = fnText(body, "hzcrClickClear");
expect(clear && clear.body.indexOf("e.stopPropagation()") >= 0 && clear.body.indexOf("e.stopPropagation()") < clear.body.indexOf("hzcrMouseActed"), "Clear stops the click before the acted-return can skip it");
expect(clear && clear.body.indexOf("hzcrClickSearch") < 0, "Clear does not call the search click handler");

const winNote = main.slice(main.indexOf("void NoteCrewWinMouse"), main.indexOf("std::atomic<std::uint32_t> g_crewMouseSfx"));
expect(winNote.indexOf("WM_LBUTTONDBLCLK") >= 0 && winNote.indexOf("dblclk") >= 0, "the Crew mouse ring records a double-click");
const wnd = main.slice(main.indexOf("LRESULT CALLBACK HzWndProc"), main.indexOf("void EnsureSubclass"));
expect(wnd.indexOf("WM_LBUTTONDBLCLK") >= 0 && wnd.indexOf("NoteCrewWinMouse") >= 0, "WndProc records WM_LBUTTONDBLCLK without consuming it");
expect(wnd.indexOf("REX::INFO") < 0 && wnd.indexOf("ofstream") < 0, "double-click tracing still does not write the log from WndProc");

finish("crew hover trace");
