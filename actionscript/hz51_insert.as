      // ===================== Settings 2.0 (F11 rebuild) =====================
      // Purpose: five-tab settings shell (CARDS / APPEARANCE / SCANNER / COMMS / SYSTEM)
      // with one shared sidebar, table-boxed rows, dropdowns, header search, and live
      // Diagnostics. Runs only while F11 is open: the search index is built on open
      // and dropped on close. No HUD-frame polling. Author: Moragar. Last modified: 2026-11-27.
      private var hzSetPage:int = 0;
      private var hzSetDrop:int = -1;
      private var hzSetDropHi:int = 0;
      private var hzSetFindOn:Boolean = false;
      private var hzSetFind:String = "";
      private var hzSetFindHi:int = 0;
      private var hzSetIdx:Array = null;
      private var hzSetGlowK:String = "";
      private var hzSetGlowT:Number = 0;
      private var hzSetHexK:String = "";
      private var hzSetHexBuf:String = "";
      private var hzSetHexPrev:int = -1;
      private var hzSetSideHits:Array = [];
      private var hz51Pad:Boolean = false;        // last F11 input was gamepad (hzpad / D-pad / A/B / LB/RB / stick); mouse/letters clear it
      private var hzSetDropBox:Object = null;     // last drawn dropdown control {x,y,w,h} for menu anchoring
      private var hzSetDropMenu:Object = null;    // open menu rect {x,y,w,h}; clicks inside never fall through
      private var hzSetDropScroll:int = 0;        // first visible option when the menu is taller than the gap
      private var hzSetDropVis:int = 0;           // how many options the open menu can show
      private var hzSetDropDrag:Boolean = false;  // 0.44.1 round 4: the open menu's scroll bar is held (mouse down on dtrk)
      private var hzSetOver:Sprite = null;        // dropdown / find layer above row text (body.graphics sits behind children)
      private var hz51FbSeen:Object = null;       // tag:page already logged this F11 open (hz51Rows runs every draw)
      private var hz51FbDbg:String = "";          // Debug Overlay lines so a fallback never looks like success
      private var hz51OpenFolder:String = "";     // one-shot folder request for the DLL (Message Log SHOW)
      private var hz51MeasTf:TextField = null;    // one F11 measure field for header labels; never per HUD tick
      private var hzSetWinMask:Sprite = null;     // rounded clip for the settings window body
      private var hzSetWinRing:Sprite = null;     // accent outline on the window, not the masked body
      // Localization: filled once by hzSetL10n from the DLL. Lookups at build / language change only.
      private var hzL10n:Object = null;
      private var hzL10nGame:String = "";
      private var hzL10nGameName:String = "";
      private var hzL10nFiles:Array = null;
      private var hzL10nUsed:String = "en";
      private var hzL10nCjk:Boolean = false;
      // Cached HUD chrome. Filled in hzL10nCacheHud on language change only.
      // Ticks and card syncs concatenate these strings; they never call hzL / hzLt.
      private var hzUCr:String = "CR";
      private var hzUKg:String = "KG";
      private var hzULv:String = "LV";
      private var hzUXp:String = "XP";
      private var hzUToNext:String = "TO NEXT";
      private var hzUSkillPt:String = "SKILL PT";
      private var hzUSkillPts:String = "SKILL PTS";
      private var hzUBoost:String = "BOOST";
      private var hzURech:String = "RECHARGING";
      private var hzUDet:String = "DETECTION";
      private var hzUEm:String = "EM";
      private var hzUCrit:String = "CRIT";
      private var hzUResist:String = "RESIST";
      private var hzUItem:String = "ITEM";
      private var hzUItems:String = "ITEMS";
      private var hzUExit:String = "EXIT";
      private var hzUMore:String = "MORE";
      private var hzUNoneAf:String = "NO AFFLICTIONS";
      private var hzUExposure:String = "Exposure";
      private var hzUHsOn:String = "HAZARD STATUS";
      private var hzUHsOff:String = "SUIT PROTECTION";
      private var hzUM:String = "m";
      private var hzUKm:String = "km";
      private var hzUG:String = "g";
      private var hzUTempC:String = " °C";
      private var hzUTempF:String = " °F";
      private var hzStNames:Array = ["HIDDEN","DETECTED","CAUTION","EVADING","DANGER"];
      // Compass abbreviations and HUD chrome cached on language change. Heading ticks read these only.
      private var hzCardLoc:Array = ["N","NE","E","SE","S","SW","W","NW"];
      private var hzUHold:String = "HOLD";
      private var hzUNoObj:String = "No active objective";
      private var hzUActObj:String = "ACTIVE OBJECTIVE";
      private var hzURar:Array = ["","RARE","EPIC","LEGENDARY","EXOTIC"];
      private var hzJaFont:Boolean = false;   // JP_NB is loaded (game language is Japanese)
      private var hzZhFont:Boolean = false;   // DFZongYi is loaded (game language is Chinese)
      private var hzLanguage:String = "auto";
      private var hzHsWordLoc:String = "HAZARD";
      // Compact shell: old F11 was 1000x660. Height stays 726. Width 1260 gives the
      // header, extended key grid, and right-aligned controls room without covering
      // HUD side cards at 1080p or 1440p (hz51Fit never grows past this cap).
      // Style (filled 1px bars, accent, Exo 2) matches the mockup; type and rows are scaled to fit.
      private static const HZ51_WIN_W:Number = 1260;    // width cap; height stays 726
      private static const HZ51_ROW:Number = 48;        // scaled from mockup 58
      private static const HZ51_HEAD:Number = 52;       // scaled from mockup 62
      private static const HZ51_TABS:Number = 38;       // scaled from mockup 46
      private static const HZ51_SIDE_W:Number = 248;    // one-line labels at 11px; slimming further does not shrink the window
      private static const HZ51_PREV_W:Number = 196;    // scaled from mockup 292
      private static const HZ51_FOOT:Number = 46;       // one hint row
      private static const HZ51_SEC:Number = 36;        // section title + rule + gap before the first row
      private static const HZ51_FIND_W:Number = 176;    // header search slot
      private static const HZ51_FIND_H:Number = 30;     // header control height
      private static const HZ51_DD_H:Number = 28;       // dropdown box height
      private static const HZ51_CTRL_W:Number = 148;    // dropdown / button min width; all controls share right edge R
      private static const HZ51_Z_RESERVE:Number = 320; // z-row: GLOBAL/CUSTOM chip + slider + value; labels must end before this
      private static const HZ51_SW_W:Number = 42;       // mock toggle track
      private static const HZ51_SW_H:Number = 22;
      private static const HZ51_BTN_H:Number = 22;      // OPEN / RESET / SHOW on 48px rows
      private static const HZ51_INFO_R:Number = 6;      // 12px (i) disc, smaller than the old 16px
      private static const HZ51_PVC_H:Number = 120;     // live preview card
      private static const HZ51_WIN_R:Number = 10;
      private static const HZ51_BOX_R:Number = 6;
      private static const HZ51_DROP_ITEM:Number = 24;  // one option row in an open menu
      private static const HZ51_TITLE_PX:Number = 12;
      private static const HZ51_HELP_PX:Number = 11;
      private static const HZ51_SH_PX:Number = 10;
      private static const HZ51_DIV_A:Number = 0.08;    // .row border-bottom txt 8%
      private static const HZ51_BOX_A:Number = 0.18;    // .box border acc 18%
      private static const HZ51_SH_A:Number = 0.28;     // .sh:after acc 28%
      private static const HZ51_SEL_A:Number = 0.10;    // .row.sel acc 10%
      private static const HZ51_WIN_EA:Number = 0.28;   // .win border acc 28%
      private static const HZ51_QM_TH2:Number = 112;    // two name lines, clash below them, key chip
      private static const HZ51_QM_TH1:Number = 84;     // one name line plus ellipsis when the well is short
      private static const HZ51_QM_HEAD:Number = 36;    // one-line hint + CLEAR ALL KEYS
      private static const HZ51_QM_LOCK:Number = 24;
      private static const HZ51_QM_GAP:Number = 8;
      private static const HZ51_QM_WARN:Number = 44;
      private static const HZ51_QM_CLASH:uint = 0xF2A03A;
      private static const HZ51_QM_NMG:Number = 8;     // gap between the 14px item box and the name
      private static const HZ51_MOD_GAP:Number = 10;    // space under a module banner / between module cards
      private static const HZ51_PERF_NAMES:Array = ["BASELINE","HOVER SKIP","FIXTURE","FULL PIPELINE","SAME TARGET","RAPID TARGETS","SCANNER","BACKGROUND HUD"];

      // Purpose: size the F11 window. Height stays 726. Width caps at 1260 so HUD
      // side cards stay visible at 1080p (330px each side) and 1440p. Never grow
      // past the cap; shrinks on a 720p HUD so the window still fits. Called on
      // open and on each draw while F11 is open.
      // Inputs: Extensions.visibleRect. Outputs: HZ_SET_W / HZ_SET_H.
      private function hz51Fit() : void
      {
         var W:Number = HZ51_WIN_W;
         var H:Number = 726;
         try
         {
            var vr:Rectangle = Extensions.visibleRect;
            if(vr != null && this.stage != null)
            {
               var tl:Point = this.globalToLocal(new Point(vr.left, vr.top));
               var br:Point = this.globalToLocal(new Point(vr.right, vr.bottom));
               var vw:Number = br.x - tl.x;
               var vh:Number = br.y - tl.y;
               if(vw >= 400 && vh >= 300)
               {
                  W = Math.round(Math.max(1000, Math.min(HZ51_WIN_W, vw - 80)));
                  H = Math.round(Math.max(560, Math.min(726, vh - 80)));
               }
            }
         }
         catch(eFit:Error) { }
         this.HZ_SET_W = W;
         this.HZ_SET_H = H;
      }
      // Purpose: 1px stroke as four filled bars, each its own beginFill/endFill,
      // strictly inside [x,y,w,h]. Scaleform even-odd (outer roundRect minus inner)
      // joined the two subpaths with a diagonal and filled a teal wedge from the
      // control, past the row and scrollbar, into the preview. r is kept so call
      // sites stay the same; corners stay sharp. Never lineStyle.
      // Inputs: graphics, box, color, alpha, unused radius. Outputs: 1px frame.
      private function hz51Stroke(g:*, x:Number, y:Number, w:Number, h:Number, col:uint, a:Number, r:Number = 0) : void
      {
         x = Math.round(x); y = Math.round(y); w = Math.round(w); h = Math.round(h);
         if(g == null || w < 2 || h < 2 || a <= 0) { return; }
         g.beginFill(col, a);
         g.drawRect(x, y, w, 1);
         g.endFill();
         g.beginFill(col, a);
         g.drawRect(x, y + h - 1, w, 1);
         g.endFill();
         if(h > 2)
         {
            g.beginFill(col, a);
            g.drawRect(x, y + 1, 1, h - 2);
            g.endFill();
            g.beginFill(col, a);
            g.drawRect(x + w - 1, y + 1, 1, h - 2);
            g.endFill();
         }
      }
      // Purpose: Settings 2.0 text at the intended pixel size. hzWT floors at 13px
      // unless minPx is passed, which made 11–12px labels jump and overlap.
      private function hz51T(b:Sprite, txt:String, x:Number, y:Number, w:Number, fs:Number, face:String, col:uint, ls:Number = 0, align:String = "left") : TextField
      {
         return this.hzWT(b, txt, x, y, w, fs, face, col, ls, align, int(Math.round(fs)));
      }
      // Purpose: whole-pixel filled hairline (row divider, section rule, column rule).
      private function hz51Hair(g:*, x:Number, y:Number, w:Number, h:Number, col:uint, a:Number) : void
      {
         if(g == null || a <= 0) { return; }
         g.beginFill(col, a);
         g.drawRect(Math.round(x), Math.round(y), Math.max(1, Math.round(w)), Math.max(1, Math.round(h)));
         g.endFill();
      }
      // Purpose: place a dropdown flush with its box (same left and right edges).
      // Prefer 4px below; flip above if the leftover below is smaller. Height is
      // clipped to the leftover so a 15-item list near the bottom stays inside
      // the window; the draw path then scrolls. Never right-aligns to a wider menu.
      // Inputs: control rect, requested menu size, window. Outputs: {x,y,w,h,vis}.
      private function hz51DropRect(ctrlX:Number, ctrlY:Number, ctrlW:Number, ctrlH:Number, menuW:Number, menuH:Number, winW:Number, winH:Number, foot:Number, top:Number) : Object
      {
         var w:Number = Math.round(ctrlW > 8 ? ctrlW : menuW);
         var x:Number = Math.round(ctrlX);
         if(x < 8) { x = 8; }
         if(x + w > winW - 8) { x = Math.round(Math.max(8, winW - 8 - w)); }
         var gap:Number = 4;
         var maxY:Number = winH - foot - 4;
         var below:Number = maxY - (ctrlY + ctrlH + gap);
         var above:Number = ctrlY - gap - top;
         var need:Number = Math.max(HZ51_DROP_ITEM + 8, menuH);
         var y:Number;
         var h:Number;
         // 0.44.1 round 4: a long list (Object Ring Color, 16 rows) used to open below whenever three rows fit there,
         // even with room for the whole list above, so it showed 3 - 5 rows and felt stuck. Below when the whole
         // list fits there; else above when it fits there; else the side with more room (that one scrolls).
         var downOk:Boolean = below >= need || (above < need && below >= above);
         if(downOk)
         {
            y = Math.round(ctrlY + ctrlH + gap);
            h = Math.round(Math.max(HZ51_DROP_ITEM + 8, Math.min(need, Math.max(HZ51_DROP_ITEM + 8, below))));
         }
         else
         {
            h = Math.round(Math.max(HZ51_DROP_ITEM + 8, Math.min(need, Math.max(HZ51_DROP_ITEM + 8, above))));
            y = Math.round(ctrlY - gap - h);
            if(y < top) { y = Math.round(top); h = Math.round(Math.max(HZ51_DROP_ITEM + 8, ctrlY - gap - y)); }
         }
         var vis:int = Math.max(1, int(Math.floor((h - 8) / HZ51_DROP_ITEM)));
         return {"x":x,"y":y,"w":w,"h":h,"vis":vis};
      }
      // Purpose: one resolution of the face, pixel size, letter spacing, and
      // text scale that hzWT draws. hz51StrW measures with the same object, so
      // a header label cannot be sized in Exo 2 and painted in the game's
      // Japanese face, or measured one pixel smaller than the glyphs.
      // Japanese and Chinese use hzCjkFont (JP_NB, then the Chinese game face)
      // and letter spacing 0. Size is round(design * TextScale), TextScale
      // clamped to 0.9-1.15, then the caller's minPx floor. hz51T passes
      // round(fs), so TextScale 0.90 still draws an 11px header label.
      // Inputs: the string, design size, face token, letter spacing, minPx.
      // Outputs: {font, sz, ls}. F11 draw and its measure only.
      // Author: Moragar. Last modified: 2026-11-28.
      private function hzWtResolve(txt:String, fs:Number, face:String, ls:Number, minPx:int) : Object
      {
         var ts:Number = Math.max(0.9,Math.min(1.15,this.hzTextScale));
         var sz:int = Math.max(9,int(Math.round(fs * ts)));
         if(minPx > sz) { sz = minPx; }
         var slot:String = face;
         if(slot == "rg" && sz <= 12) { slot = "sb"; }
         var cjk:Boolean = this.hzL10nCjk || this.hzHasCjk(txt);
         var font:String = cjk ? this.hzCjkFont(slot) : this.hzFontName(slot);
         var sp:Number = cjk ? 0 : ls;
         return {"font":font,"sz":sz,"ls":sp};
      }
      // Purpose: width of one F11 header label at the face, size, spacing, and
      // scale hzWT will draw. Uses hzWtResolve, then hzTW, so letter spacing
      // is included exactly when the draw includes it. Reuses one TextField.
      // F11 draw only, never a HUD tick or set-text path.
      // Author: Moragar. Last modified: 2026-11-28.
      private function hz51StrW(s:String, fs:Number, face:String, ls:Number = 0) : Number
      {
         if(s == null || s.length == 0) { return 0; }
         if(this.hz51MeasTf == null)
         {
            var t:TextField = new TextField();
            t.embedFonts = true;
            t.selectable = false;
            t.mouseEnabled = false;
            t.visible = false;
            t.width = 800;
            t.height = 32;
            this.hz51MeasTf = t;
         }
         var r:Object = this.hzWtResolve(s, fs, face, ls, int(Math.round(fs)));
         var f:TextFormat = new TextFormat(String(r.font), int(r.sz));
         f.letterSpacing = Number(r.ls);
         this.hz51MeasTf.defaultTextFormat = f;
         this.hz51MeasTf.text = s;
         this.hz51MeasTf.setTextFormat(f);
         return this.hzTW(this.hz51MeasTf);
      }
      // Purpose: width of one F11 row help line. Same reserve as the row title,
      // so a help string that already fits on one line keeps that width.
      // Inputs: row. Outputs: pixels. F11 layout only. Never a HUD tick.
      // Author: Moragar. Last modified: 2026-12-29.
      private function hz51HelpW(r:Object) : Number
      {
         var box:Object = this.hz51ListBox();
         var boxW:Number = Number(box.w);
         var reserve:Number = 220;
         if(r != null && r.t == "z") { reserve = HZ51_Z_RESERVE; }
         else if(r != null && r.t == "b") { reserve = HZ51_SW_W + 22; }
         var w:Number = boxW - reserve;
         if(w < 80) { w = 80; }
         return w;
      }
      // Purpose: wrapped line count of one F11 help string at labW.
      // Uses hz51StrW so the count matches the face hz51T draws. A word wider
      // than labW, or a CJK run with no spaces, wraps by character.
      // Inputs: help text, label width. Outputs: at least 1. F11 layout only.
      // Author: Moragar. Last modified: 2026-12-29.
      private function hz51HelpLines(s:String, labW:Number) : int
      {
         if(s == null || s.length == 0) { return 1; }
         if(labW < 8) { labW = 8; }
         var words:Array = s.split(" ");
         var lines:int = 1;
         var cur:Number = 0;
         var i:int = 0;
         var spaceW:Number = this.hz51StrW(" ", HZ51_HELP_PX, "rg", 0.1);
         while(i < words.length)
         {
            var word:String = String(words[i]);
            var ww:Number = this.hz51StrW(word, HZ51_HELP_PX, "rg", 0.1);
            if(ww > labW + 0.5)
            {
               if(cur > 0) { lines++; cur = 0; }
               var c:int = 0;
               while(c < word.length)
               {
                  var ch:String = word.charAt(c);
                  var cw:Number = this.hz51StrW(ch, HZ51_HELP_PX, "rg", 0.1);
                  if(cur > 0 && cur + cw > labW + 0.5) { lines++; cur = 0; }
                  cur += cw;
                  c++;
               }
            }
            else if(cur <= 0) { cur = ww; }
            else if(cur + spaceW + ww > labW + 0.5) { lines++; cur = ww; }
            else { cur += spaceW + ww; }
            i++;
         }
         if(lines < 1) { lines = 1; }
         return lines;
      }
      // Purpose: keep a row help string to two wrapped lines. A longer string
      // ends with a clean ellipsis on line 2. The details panel still shows
      // the full paragraph. Inputs: help text, width. Outputs: {t, lines}.
      // F11 layout only. Author: Moragar. Last modified: 2026-12-29.
      private function hz51HelpFit(s:String, labW:Number) : Object
      {
         if(s == null) { s = ""; }
         // A string that already fits on one line stays one line. Do not wrap
         // or grow a row whose help width has not changed.
         if(this.hz51StrW(s, HZ51_HELP_PX, "rg", 0.1) <= labW + 0.5) { return {"t":s, "lines":1}; }
         var lines:int = this.hz51HelpLines(s, labW);
         if(lines < 2) { lines = 2; }
         if(lines <= 2) { return {"t":s, "lines":lines}; }
         var ell:String = "\u2026";
         var cut:String = s;
         while(cut.length > 1)
         {
            var sp:int = cut.lastIndexOf(" ");
            if(sp > 0) { cut = cut.substr(0, sp); }
            else { cut = cut.substr(0, cut.length - 1); }
            while(cut.length > 0 && cut.charAt(cut.length - 1) == " ") { cut = cut.substr(0, cut.length - 1); }
            if(cut.length > 0 && this.hz51HelpLines(cut + ell, labW) <= 2) { return {"t":cut + ell, "lines":2}; }
         }
         return {"t":ell, "lines":1};
      }
      // Purpose: fitted help for one row. Cached on the row so a later F11
      // redraw does not measure the same paragraph again. Inputs: row.
      // Outputs: {t, lines}. F11 layout and draw only.
      // Author: Moragar. Last modified: 2026-12-29.
      private function hz51HelpFitRow(r:Object) : Object
      {
         var note:String = r != null && r.note != undefined ? String(r.note) : "";
         var labW:Number = this.hz51HelpW(r);
         if(r != null && r._hfW == labW && r._hfN == note && r._hf != null) { return r._hf; }
         var fit:Object = this.hz51HelpFit(note, labW);
         if(r != null) { r._hfW = labW; r._hfN = note; r._hf = fit; }
         return fit;
      }
      // Purpose: one settings row height. A help line that needs two wraps
      // grows the 48 px row by 16 px so the second line is not clipped.
      // Inputs: row. Outputs: pixels. F11 layout and draw only.
      // Author: Moragar. Last modified: 2026-12-29.
      private function hz51HelpRowH(r:Object) : Number
      {
         var h:Number = HZ51_ROW;
         if(r == null || r.note == undefined) { return h; }
         var note:String = String(r.note);
         if(note.length == 0) { return h; }
         var fit:Object = this.hz51HelpFitRow(r);
         if(int(fit.lines) > 1) { h += 16; }
         return h;
      }
      // Purpose: shrink then ellipsize a header button label to maxW. Last
      // resort is "...". Outputs: {t, fs, w}.
      private function hz51FitHeadLab(s:String, maxW:Number, fs0:Number, face:String) : Object
      {
         if(s == null) { s = ""; }
         var fs:Number = fs0;
         var t:String = s;
         while(fs > 8 && this.hz51StrW(t, fs, face) > maxW) { fs -= 1; }
         if(this.hz51StrW(t, fs, face) > maxW && t.length > 2)
         {
            var lo:int = 1;
            var hi:int = t.length;
            while(lo < hi)
            {
               var mid:int = (lo + hi + 1) >> 1;
               if(this.hz51StrW(t.substr(0,mid) + "...", fs, face) <= maxW) { lo = mid; }
               else { hi = mid - 1; }
            }
            t = t.substr(0,lo).replace(/\s+$/,"") + "...";
         }
         return {"t":t,"fs":fs,"w":this.hz51StrW(t, fs, face)};
      }
      // Purpose: longest prefix of s that fits maxW. Character boundary, so a
      // glyph is never cut in half. Inputs: string, width, the same face, size,
      // and spacing hz51T will draw. Outputs: character count. F11 redraw only.
      // Author: Moragar. Last modified: 2026-11-28.
      private function hz51FitChars(s:String, maxW:Number, fs:Number, face:String, ls:Number) : int
      {
         if(s == null || s.length == 0) { return 0; }
         if(this.hz51StrW(s, fs, face, ls) <= maxW) { return s.length; }
         var lo:int = 1;
         var hi:int = s.length;
         while(lo < hi)
         {
            var mid:int = (lo + hi + 1) >> 1;
            if(this.hz51StrW(s.substr(0, mid), fs, face, ls) <= maxW) { lo = mid; }
            else { hi = mid - 1; }
         }
         return lo;
      }
      // Purpose: ellipsize s to maxW with "..." on a character boundary.
      // Inputs: string, width, face, size, spacing. Outputs: the drawn string.
      // Author: Moragar. Last modified: 2026-11-28.
      private function hz51Ellip(s:String, maxW:Number, fs:Number, face:String, ls:Number) : String
      {
         if(s == null || s.length == 0) { return ""; }
         if(this.hz51StrW(s, fs, face, ls) <= maxW) { return s; }
         var lo:int = 1;
         var hi:int = s.length;
         while(lo < hi)
         {
            var mid:int = (lo + hi + 1) >> 1;
            if(this.hz51StrW(s.substr(0, mid) + "...", fs, face, ls) <= maxW) { lo = mid; }
            else { hi = mid - 1; }
         }
         var t:String = s.substr(0, lo).replace(/\s+$/, "");
         if(t.length == 0) { t = s.substr(0, 1); }
         return t + "...";
      }
      // Purpose: fit an extended-slot item name on two lines without clipping a
      // glyph. Prefer a space break. A word longer than the line splits on a
      // character boundary. The second line ellipsizes only when it still
      // overflows. Measure is hz51StrW (hzWtResolve) on the F11 redraw.
      // Inputs: full name, line-1 width, line-2 width, face, size, spacing.
      // Outputs: {a, b, cut}. cut is true when the full name is not on screen.
      // Author: Moragar. Last modified: 2026-11-28.
      private function hz51QmName(s:String, w1:Number, w2:Number, fs:Number, face:String, ls:Number) : Object
      {
         if(s == null) { s = ""; }
         if(this.hz51StrW(s, fs, face, ls) <= w1) { return {"a":s,"b":"","cut":false}; }
         var breakAt:int = -1;
         var i:int = 0;
         while(i < s.length)
         {
            if(s.charAt(i) == " ")
            {
               if(this.hz51StrW(s.substr(0, i), fs, face, ls) <= w1) { breakAt = i; }
               else { break; }
            }
            i++;
         }
         var line1:String = "";
         var rest:String = "";
         if(breakAt > 0)
         {
            line1 = s.substr(0, breakAt);
            rest = s.substr(breakAt + 1);
         }
         else
         {
            var n1:int = this.hz51FitChars(s, w1, fs, face, ls);
            if(n1 < 1) { n1 = 1; }
            if(n1 >= s.length) { return {"a":s,"b":"","cut":false}; }
            line1 = s.substr(0, n1);
            rest = s.substr(n1);
         }
         if(rest.length == 0) { return {"a":line1,"b":"","cut":false}; }
         if(this.hz51StrW(rest, fs, face, ls) <= w2) { return {"a":line1,"b":rest,"cut":false}; }
         return {"a":line1,"b":this.hz51Ellip(rest, w2, fs, face, ls),"cut":true};
      }
      // Purpose: where the extended-slot name sits beside the 14px item box.
      // The box is at the 8px tile inset. HZ51_QM_NMG is the gap before line 1.
      // Line 2 is the full inner width under the box. Both stop 8px before the
      // tile edge, which is also the key chip's right edge, so the wrap and
      // the field are the same width and the name cannot overlap the chip.
      // Inputs: tile width, two-line tile. Outputs: {x, w1, w2}. w2 is 0 on
      // a one-line tile. Author: Moragar. Last modified: 2026-11-28.
      private function hz51QmNameBox(tw:Number, two:Boolean) : Object
      {
         var x:Number = 8 + 14 + HZ51_QM_NMG;
         var w1:Number = tw - x - 8;
         if(w1 < 8) { w1 = 8; }
         return {"x":x,"w1":w1,"w2":two ? tw - 16 : 0};
      }
      // Purpose: when the hovered extended-slot name was ellipsized, append the
      // full name to Setting Details. Measured on this F11 redraw only, through
      // hz51QmName. Inputs: the row's details text. Outputs: that text, plus
      // the full name when the tile cut it. Author: Moragar. Last modified: 2026-11-28.
      private function hz51QmDetail(help:String) : String
      {
         var hv:String = this.hzSetHover != null ? String(this.hzSetHover) : "";
         if(hv.length < 4 || hv.substr(0, 3) != "qmk") { return help; }
         var sn:int = int(hv.substr(3));
         if(sn < 13 || sn > 24) { return help; }
         var nm:String = "";
         if(this.hzQmItem != null && this.hzQmItem[String(sn)] != null) { nm = String(this.hzQmItem[String(sn)]); }
         if(nm.length == 0) { return help; }
         var box:Object = this.hz51ListBox();
         var innerW:Number = Number(box.r) - Number(box.x);
         var per:int = this.hz51QmCols(innerW);
         var tw:Number = (innerW - 20 - (per - 1) * HZ51_QM_GAP) / per;
         if(tw < 72) { tw = 72; }
         var nb:Object = this.hz51QmNameBox(tw, this.hz51QmTileH(this.hz51QmKgDis()) >= HZ51_QM_TH2);
         var fit:Object = this.hz51QmName(nm, nb.w1, nb.w2, 9, "rg", 0.2);
         if(fit == null || !fit.cut) { return help; }
         if(help == null) { help = ""; }
         return help + "\n\n" + this.hzLt("SLOT") + " " + sn + "\n" + nm;
      }
      // Purpose: F11 header: title left, search centered, Compact + Arrange on
      // the right. The same boxes on every tab. Arrange is as wide as the
      // longer of ARRANGE CARDS and ARRANGE SCANNER at the drawn face, plus
      // padding, so the full label is never clipped or ellipsized. Compact
      // uses the short bar label; the full name stays in Setting Details.
      // Search stays centered when the full box fits. At the 1000 px floor it
      // shrinks or shifts into the gap so it never overlaps the title,
      // Compact, or Arrange. Measured on F11 draw only.
      // Outputs: pixel rects plus the full labels.
      private function hz51HeadSlots() : Object
      {
         var W:Number = this.HZ_SET_W;
         var fy:Number = Math.round((HZ51_HEAD - HZ51_FIND_H) / 2);
         var h:Number = HZ51_FIND_H;
         var gap:Number = 8;
         var titleR:Number = 340;
         var fs:Number = 11;
         var cards:String = this.hzLt("ARRANGE CARDS");
         var scan:String = this.hzLt("ARRANGE SCANNER");
         var shown:String = this.hzSetTab == 2 ? scan : cards;
         var wCards:Number = this.hz51StrW(cards, fs, "bd", 1.2);
         var wScan:Number = this.hz51StrW(scan, fs, "bd", 1.2);
         var textW:Number = wCards > wScan ? wCards : wScan;
         var arrW:Number = Math.ceil(textW) + 36;
         if(arrW < 88) { arrW = 88; }
         var ax:Number = W - 16 - arrW;
         var cmpRaw:String = this.hzL("settings.chrome.compactBar", "COMPACT");
         if(cmpRaw == null || cmpRaw.length == 0) { cmpRaw = "COMPACT"; }
         var cmpW:Number = this.hz51StrW(cmpRaw, fs, "bd", 0.8);
         var compactW:Number = Math.ceil(cmpW) + 12 + 86 + 16;
         if(compactW < 128) { compactW = 128; }
         var cx:Number = ax - gap - compactW;
         var left:Number = titleR + gap;
         var right:Number = cx - gap;
         var room:Number = right - left;
         var findW:Number = HZ51_FIND_W;
         if(room < findW) { findW = Math.floor(room); }
         if(findW < 0) { findW = 0; }
         var fx:Number = Math.round((W - findW) / 2);
         if(fx < left || fx + findW > right)
         {
            fx = Math.round(left + Math.max(0, room - findW) / 2);
            if(fx < left) { fx = left; }
            if(fx + findW > right) { fx = right - findW; }
         }
         return {"titleR":titleR,"cx":cx,"cw":compactW,"fx":fx,"findW":findW,"ax":ax,"arrW":arrW,"fy":fy,"h":h,"W":W,"gap":gap,"arrLab":shown,"arrFs":fs,"cmpLab":cmpRaw,"cmpFs":fs};
      }
      // Purpose: one typed character from QueueKey. Letters arrive as the pair
      // ch:v then bind:V (FlushInputToHud calls hzSettingsKey for each). Find and
      // hex append only ch:; bind: is capture-only and must not type a second char.
      private function hz51TypeChar(code:String) : String
      {
         if(code == null) { return ""; }
         if(code.indexOf("ch:") == 0 && code.length >= 4) { return code.substr(3, 1); }
         return "";
      }
      private function hz51NotePad(code:String) : void
      {
         if(code == "hzpad" || code == "padx" || code == "pady" || code == "tabprev" || code == "tabnext") { this.hz51Pad = true; }
         else if(this.hzVehPad == 1 && (code == "up" || code == "down" || code == "left" || code == "right" || code == "ok" || code == "cancel")) { this.hz51Pad = true; }
         else if(this.hz51TypeChar(code).length > 0) { this.hz51Pad = false; }
      }
      // Purpose: unescape one payload field from the DLL (#l10n1 snapshot).
      private function hzL10nUnesc(s:String) : String
      {
         if(s == null) { return ""; }
         var o:String = "";
         var i:int = 0;
         while(i < s.length)
         {
            var c:String = s.charAt(i);
            if(c == "\\" && i + 1 < s.length)
            {
               var n:String = s.charAt(i + 1);
               if(n == "n") { o += "\n"; i += 2; continue; }
               if(n == "r") { o += "\r"; i += 2; continue; }
               if(n == "t") { o += "\t"; i += 2; continue; }
               if(n == "\\") { o += "\\"; i += 2; continue; }
               o += n; i += 2; continue;
            }
            o += c; i++;
         }
         return o;
      }
      // Purpose: true when every character is in the HUD Exo 2 face (Latin,
      // Latin Extended, Vietnamese, combining marks, punctuation, currency).
      // CJK / Hangul / Arabic / Thai / Cyrillic / surrogates are false. Used
      // by the Language dropdown so it never draws tofu and never switches
      // that list to $MAIN_Font. Not a per-stem flag: a future script Exo 2
      // lacks is rejected the same way. Translated HUD text still uses
      // hzHasCjk + $MAIN_Font per string when that string has CJK. The
      // Language dropdown never uses that path (Final rule: English name
      // in Exo 2 when Exo 2 cannot render the native name).
      // Inputs: a UI string. Outputs: whether Exo 2 can render it.
      private function hzExo2Can(s:String) : Boolean
      {
         if(s == null) { return true; }
         var i:int = 0;
         while(i < s.length)
         {
            var c:int = s.charCodeAt(i);
            if(c >= 0xD800 && c <= 0xDFFF) { return false; }
            var ok:Boolean = c <= 0x024F || (c >= 0x0300 && c <= 0x036F) || (c >= 0x1E00 && c <= 0x1EFF) || (c >= 0x2000 && c <= 0x206F) || (c >= 0x20A0 && c <= 0x20CF);
            if(!ok) { return false; }
            i++;
         }
         return true;
      }
      // Purpose: Language dropdown label that Exo 2 can draw. Native name if
      // Exo 2 has the glyphs; otherwise the last parenthetical (English) or fb.
      // Never returns CJK. Call at catalog / language change, not per HUD frame.
      private function hz51Exo2Text(s:String, fb:String = null) : String
      {
         if(s == null || s.length == 0) { return fb != null ? fb : ""; }
         if(this.hzExo2Can(s)) { return s; }
         var a:int = s.lastIndexOf("(");
         var b:int = s.lastIndexOf(")");
         if(a >= 0 && b > a + 1)
         {
            var inner:String = s.substring(a + 1, b);
            while(inner.length > 0 && inner.charAt(0) == " ") { inner = inner.substr(1); }
            while(inner.length > 0 && inner.charAt(inner.length - 1) == " ") { inner = inner.substr(0, inner.length - 1); }
            if(inner.length > 0 && this.hzExo2Can(inner)) { return inner; }
         }
         if(fb != null && fb.length > 0 && this.hzExo2Can(fb)) { return fb; }
         var o:String = "";
         var i:int = 0;
         while(i < s.length)
         {
            var ch:String = s.charAt(i);
            if(this.hzExo2Can(ch)) { o += ch; }
            i++;
         }
         while(o.length > 0 && o.charAt(0) == " ") { o = o.substr(1); }
         while(o.length > 0 && o.charAt(o.length - 1) == " ") { o = o.substr(0, o.length - 1); }
         if(o.length > 0) { return o; }
         return fb != null && fb.length > 0 ? fb : s;
      }
      private function hz51Exo2Arr(a:Array) : void
      {
         if(a == null) { return; }
         var i:int = 0;
         while(i < a.length) { a[i] = this.hz51Exo2Text(String(a[i])); i++; }
      }
      // Language names and font names stay Exo 2. Other dropdowns keep their
      // translation when the game CJK face is in use. Otherwise Exo 2 would
      // strip Japanese down to punctuation and leave a Latin leftover visible.
      private function hz51DropText(r:Object, s:String) : String
      {
         if(s == null) { return ""; }
         if(r != null && (r.k == "Language" || r.k == "FontFace")) { return this.hz51Exo2Text(s); }
         if(this.hzL10nCjk) { return s; }
         return this.hz51Exo2Text(s);
      }
      // Purpose: MapCode for dropdown stems so es-419 / esmx / latam collapse
      // to es-mx (one Español (Latinoamérica) row, not a community duplicate).
      private function hz51LangCode(raw:String) : String
      {
         var c:String = raw != null ? String(raw).toLowerCase() : "";
         while(c.length > 0 && (c.charAt(0) == " " || c.charAt(0) == "\t")) { c = c.substr(1); }
         while(c.length > 0 && (c.charAt(c.length - 1) == " " || c.charAt(c.length - 1) == "\t")) { c = c.substr(0, c.length - 1); }
         if(c.length == 0 || c == "auto") { return "auto"; }
         if(c.indexOf("/") >= 0 || c.indexOf("\\") >= 0 || c.indexOf(":") >= 0 || c.indexOf("..") >= 0) { return "auto"; }
         if(c == "en" || c == "english" || c == "en-us" || c == "en_us" || c == "enus") { return "en"; }
         if(c == "de" || c == "german" || c == "de-de" || c == "de_de") { return "de"; }
         if(c == "fr" || c == "french" || c == "fr-fr" || c == "fr_fr") { return "fr"; }
         if(c == "it" || c == "italian" || c == "it-it" || c == "it_it") { return "it"; }
         if(c == "esmx" || c == "es-mx" || c == "es_mx" || c == "esla" || c == "es-419" || c == "latam" || c == "es-latam" || c == "es_latam") { return "es-mx"; }
         if(c == "es" || c == "spanish" || c == "es-es" || c == "es_es" || c == "eses") { return "es"; }
         if(c == "jp" || c == "ja" || c == "japanese") { return "ja"; }
         if(c == "pl" || c == "polish" || c == "pl-pl" || c == "pl_pl") { return "pl"; }
         if(c == "ptbr" || c == "pt-br" || c == "pt_br" || c == "brazilian" || c == "pt-brz") { return "pt-br"; }
         if(c == "zhhans" || c == "zh-cn" || c == "zhcn" || c == "zh_cn" || c == "zh" || c == "zh-hans" || c == "schinese") { return "zh-cn"; }
         return c;
      }
      // Purpose: Settings 2.0 label for a Localization file code. Exo 2 only:
      // native name when the face has the glyphs, English name otherwise.
      private function hz51LangName(code:String) : String
      {
         var c:String = this.hz51LangCode(code);
         var fb:String = "";
         if(c == "auto") { fb = "Auto (game)"; }
         else if(c == "en") { fb = "English"; }
         else if(c == "de") { fb = "Deutsch (German)"; }
         else if(c == "fr") { fb = "Français (French)"; }
         else if(c == "es-mx") { fb = "Español (Latinoamérica)"; }
         else if(c == "es") { fb = "Español (Spanish)"; }
         else if(c == "it") { fb = "Italiano (Italian)"; }
         else if(c == "ja")
         {
            if(!this.hzJaFont) { return "Japanese (set the game to Japanese)"; }
            fb = "Japanese";
         }
         else if(c == "pl") { fb = "Polski (Polish)"; }
         else if(c == "pt-br") { fb = "Português (Brasil)"; }
         else if(c == "zh-cn")
         {
            if(!this.hzZhFont) { return "Simplified Chinese (set the game to Chinese)"; }
            fb = "Simplified Chinese";
         }
         else { return this.hz51Exo2Text(c.toUpperCase(), c.toUpperCase()); }
         return this.hz51Exo2Text(this.hzL("settings.language." + c, fb), fb);
      }
      // Purpose: Auto plus one option per unique mapped stem the DLL listed.
      // Alias files (es-419, esmx) share es-mx so Latinoamérica is not listed twice.
      private function hz51LangOpts() : Object
      {
         var vals:Array = ["auto"];
         var names:Array = [this.hz51LangName("auto")];
         var seen:Object = {"auto":true};
         var files:Array = this.hzL10nFiles != null ? this.hzL10nFiles : ["en"];
         var i:int = 0;
         while(i < files.length)
         {
            var c:String = this.hz51LangCode(String(files[i]));
            if(c.length > 0 && seen[c] != true)
            {
               seen[c] = true;
               vals.push(c);
               names.push(this.hz51LangName(c));
            }
            i++;
         }
         return {"vals":vals,"names":names};
      }
      // Japanese and Chinese stay in the list so the note is visible, but a
      // click does nothing while that game font is not loaded.
      private function hz51LangBlocked(code:String) : Boolean
      {
         var c:String = this.hz51LangCode(code);
         if(c == "ja") { return !this.hzJaFont; }
         if(c == "zh-cn") { return !this.hzZhFont; }
         return false;
      }
      // Purpose: cache the localization snapshot from HorizonUI.dll. One Invoke
      // per movie load or Language reload. No file I/O. Lookups run when a menu
      // is built or the language changes, never from a HUD tick.
      // Author: Moragar. Last modified: 2026-11-28.
      public function hzSetL10n(s:String) : void
      {
         try
         {
            if(s == null) { return; }
            var lines:Array = String(s).split("\n");
            if(lines.length == 0 || String(lines[0]).indexOf("#l10n1") != 0) { return; }
            var tab:Object = {};
            var files:Array = ["en"];
            var jaok:Boolean = false;
            var zhok:Boolean = false;
            var i:int = 1;
            while(i < lines.length)
            {
               var ln:String = String(lines[i]);
               if(ln.length > 0 && ln.charAt(ln.length - 1) == "\r") { ln = ln.substr(0, ln.length - 1); }
               var tabAt:int = ln.indexOf("\t");
               if(tabAt > 0)
               {
                  var k:String = ln.substr(0, tabAt);
                  var v:String = this.hzL10nUnesc(ln.substr(tabAt + 1));
                  if(k == "g") { this.hzL10nGame = v; }
                  else if(k == "gn") { this.hzL10nGameName = v; }
                  else if(k == "used") { this.hzL10nUsed = v; }
                  else if(k == "jaok") { jaok = v == "1"; }
                  else if(k == "zhok") { zhok = v == "1"; }
                  else if(k == "files") { files = v.length > 0 ? v.split(",") : ["en"]; }
                  else if(k != "o") { tab[k] = v; }
               }
               i++;
            }
            this.hzL10n = tab;
            this.hzTgVerbBuild();   // 0.44.1 round 2: the target icon verb lists, once per language change (before any CJK drop)
            this.hzL10nFiles = files;
            // Probe only when the DLL says the game language loaded that face.
            // A miss is cached for the session, so an English game must not probe.
            this.hzJaFont = jaok && this.hzFontProbe("JP_NB Architekt Light Regular");
            this.hzZhFont = zhok && this.hzFontProbe("DFZongYi-GB Otf W5 Regular");
            if((this.hzL10nUsed == "ja" && !this.hzJaFont) || (this.hzL10nUsed == "zh-cn" && !this.hzZhFont))
            {
               this.hzL10nDropCjk();
               this.hzL10nUsed = "en";
            }
            this.hzL10nCjk = (this.hzL10nUsed == "ja" && this.hzJaFont) || (this.hzL10nUsed == "zh-cn" && this.hzZhFont);
            this.hzFontApply();
            this.hzL10nApplyHud();
            try { if(this.hzsSetL10n != null) { this.hzsSetL10n(s); } } catch(eHzsL10n:Error) { }
            if(this.hzSetIsOpen)
            {
               try { this.hz51IndexBuild(); } catch(eIdxL:Error) { }
               this.hzSetDraw();
            }
         }
         catch(err:Error) { }
      }
      // Purpose: look up a cached dotted key. Call from build / language change
      // only. Inputs: table key and English fallback. Outputs: overlay or fallback.
      private function hzL(key:String, fb:String) : String
      {
         if(this.hzL10n != null)
         {
            var v:* = this.hzL10n[key];
            if(v != null)
            {
               var s:String = String(v);
               if(s.length > 0) { return s; }
            }
         }
         return fb != null ? fb : key;
      }
      // Purpose: true for shipped CJK stems. Set once in hzSetL10n so chrome
      // uses the game CJK FontLib (fonts_zhcn) instead of Exo 2. Not a poll.
      private function hzL10nStemCjk(s:String) : Boolean
      {
         if(s == null) { return false; }
         var c:String = s.toLowerCase();
         return c == "zh-cn" || c == "zhhans" || c == "zhcn" || c == "zh" || c == "ja" || c == "jp";
      }
      // Drop overlay strings the Latin face cannot draw. English literals remain
      // the fallback. Runs once inside hzSetL10n, never from a frame.
      private function hzL10nDropCjk() : void
      {
         if(this.hzL10n == null) { return; }
         for(var k:String in this.hzL10n)
         {
            if(this.hzHasCjk(String(this.hzL10n[k]))) { delete this.hzL10n[k]; }
         }
      }
      // Purpose: CJK / Hangul / kana / fullwidth. Used on set-text only so Exo 2
      // stays on Latin and the game CJK face is chosen per field, never per frame.
      private function hzHasCjk(s:String) : Boolean
      {
         if(s == null) { return false; }
         var i:int = 0;
         while(i < s.length)
         {
            var c:int = s.charCodeAt(i);
            if(c >= 0x2E80 && c <= 0x9FFF) { return true; }
            if(c >= 0x3040 && c <= 0x30FF) { return true; }
            if(c >= 0x31F0 && c <= 0x31FF) { return true; }
            if(c >= 0xAC00 && c <= 0xD7AF) { return true; }
            if(c >= 0xF900 && c <= 0xFAFF) { return true; }
            if(c >= 0xFF00 && c <= 0xFFEF) { return true; }
            i++;
         }
         return false;
      }
      // Purpose: slug used by en.json hud.hud_label / hud.help / settings.ui keys.
      private function hzLSlug(s:String) : String
      {
         if(s == null) { return ""; }
         var o:String = "";
         var i:int = 0;
         var prevUs:Boolean = false;
         while(i < s.length && o.length < 48)
         {
            var c:String = s.charAt(i);
            var code:int = s.charCodeAt(i);
            var ok:Boolean = (code >= 48 && code <= 57) || (code >= 65 && code <= 90) || (code >= 97 && code <= 122);
            if(ok)
            {
               o += c.toLowerCase();
               prevUs = false;
            }
            else if(o.length > 0 && !prevUs)
            {
               o += "_";
               prevUs = true;
            }
            i++;
         }
         if(o.length > 0 && o.charAt(o.length - 1) == "_") { o = o.substr(0, o.length - 1); }
         return o;
      }
      // Purpose: overlay-on-English lookup from a visible English literal.
      // Tries dotted prefixes the English table already uses. Missing key = English.
      // Settings catalog uses this (settings.ui first). HUD clock labels must
      // not: settings.ui.local_game / pc_real are Settings strings, not planet
      // or watch chrome. Those call sites use hud.hud_label.* via hzL.
      private function hzLt(en:String) : String
      {
         if(en == null || en.length == 0) { return en; }
         var hit:String = this.hzL(en, "");
         if(hit.length > 0 && hit != en && this.hzL10n != null && this.hzL10n[en] != undefined) { return hit; }
         var slug:String = this.hzLSlug(en);
         if(slug.length == 0) { return en; }
         var pfx:Array = ["settings.ui.","settings.chrome.","settings.language.","settings.tabs.","hud.hud_label.","hud.option.","hud.help.","hud."];
         var i:int = 0;
         while(i < pfx.length)
         {
            var k:String = String(pfx[i]) + slug;
            var v:String = this.hzL(k, "");
            if(v.length > 0) { return v; }
            i++;
         }
         if(slug.length > 48) { slug = slug.substr(0, 48); }
         var h:String = this.hzL("hud.help." + slug, "");
         if(h.length > 0) { return h; }
         return en;
      }
      private function hz51LocArr(a:Array) : void
      {
         if(a == null) { return; }
         var i:int = 0;
         while(i < a.length) { a[i] = this.hzLt(String(a[i])); i++; }
      }
      // Purpose: stamp translated labels onto a Settings row at catalog finish
      // (F11 build / language change), not per HUD frame. note / inote are already
      // localized by hz51Line / hz51HelpOf (by setting key). Re-slugging them
      // would expand a short row line back into the full details paragraph.
      private function hz51LocOne(r:Object) : void
      {
         if(r == null) { return; }
         if(r.l != undefined) { r.l = this.hzLt(String(r.l)); }
         if(r.h != undefined && String(r.h).length > 0) { r.h = this.hzLt(String(r.h)); }
         if(r.s != undefined) { r.s = this.hzLt(String(r.s)); }
         if(r.body != undefined) { r.body = this.hzLt(String(r.body)); }
         if(r.badge != undefined) { r.badge = this.hzLt(String(r.badge)); }
         if(r.btn != undefined && r.t == "x") { r.btn = this.hzLt(String(r.btn)); }
         if(String(r.k) == "_l10nGame" && r.btn != undefined) { r.btn = this.hz51Exo2Text(String(r.btn)); }
         if(r.t == "p" || r.t == "c") { return; }
         if(String(r.k) == "Language")
         {
            this.hz51Exo2Arr(r.names as Array);
            return;
         }
         if(String(r.k) == "FontFace" || String(r.k) == "Font")
         {
            this.hz51LocArr(r.names as Array);
            this.hz51Exo2Arr(r.names as Array);
            return;
         }
         this.hz51LocArr(r.opts as Array);
         this.hz51LocArr(r.names as Array);
      }
      private function hz51LocRows(rows:Array) : Array
      {
         var i:int = 0;
         while(i < rows.length) { this.hz51LocOne(rows[i]); i++; }
         return rows;
      }
      // Purpose: stamp one HUD TextField from the l10n table. Optional key is the
      // explicit dotted path (hud.hud_label.*) so planet/watch clocks do not pick
      // up settings.ui.local_game / settings.ui.pc_real. Call from language apply
      // only. Inputs: field, English fallback, optional table key. Outputs: text
      // and format. Author: Moragar. Last modified: 2026-11-27.
      private function hzL10nTf(tf:TextField, en:String, key:String = null) : void
      {
         if(tf == null || en == null) { return; }
         tf.text = key != null && key.length > 0 ? this.hzL(key, en) : this.hzLt(en);
         var o:Object = this.hzTxtObj(tf);
         if(o != null) { this.hzApplyFmt(o); }
      }
      // Purpose: resolve HUD unit suffixes and state words once per language
      // change. Card ticks and syncs read these fields and never look up JSON.
      // Inputs: the filled hzL10n table. Outputs: cached strings on this movie.
      // Dependencies: hzL / hzLt. Author: Moragar. Last modified: 2026-12-24.
      private function hzL10nCacheHud() : void
      {
         this.hzUCr = this.hzL("hud.unit.cr", "CR");
         this.hzUKg = this.hzL("hud.unit.kg", "KG");
         this.hzULv = this.hzL("hud.unit.lv", "LV");
         this.hzUXp = this.hzL("hud.unit.xp", "XP");
         this.hzUToNext = this.hzLt("TO NEXT");
         this.hzUSkillPt = this.hzL("hud.unit.skill_pt", "SKILL PT");
         this.hzUSkillPts = this.hzL("hud.unit.skill_pts", "SKILL PTS");
         this.hzUBoost = this.hzLt("BOOST");
         this.hzURech = this.hzLt("RECHARGING");
         // hud.hud_label.detection is the stealth word. settings.ui.detection is the F11 header.
         this.hzUDet = this.hzL("hud.hud_label.detection", "DETECTION");
         this.hzUEm = this.hzL("hud.unit.em", "EM");
         this.hzUCrit = this.hzLt("CRIT");
         this.hzUResist = this.hzLt("RESIST");
         this.hzUItem = this.hzLt("ITEM");
         this.hzUItems = this.hzLt("ITEMS");
         this.hzUExit = this.hzLt("EXIT");
         this.hzUMore = this.hzLt("MORE");
         this.hzUNoneAf = this.hzLt("NO AFFLICTIONS");
         this.hzUExposure = this.hzL("hud.hud_label.exposure", "Exposure");
         this.hzUHsOn = this.hzLt("HAZARD STATUS");
         this.hzUHsOff = this.hzL("hud.hud_label.suit_protection", "SUIT PROTECTION");
         this.hzUM = this.hzL("hud.unit.m", "m");
         this.hzUKm = this.hzL("hud.unit.km", "km");
         this.hzUG = this.hzL("hud.unit.g", "g");
         this.hzUTempC = this.hzL("hud.unit.c", " °C");
         this.hzUTempF = this.hzL("hud.unit.f", " °F");
         // Stealth HIDDEN is not hud.hud_label.hidden (that key means a hidden UI element).
         this.hzStNames = [
            this.hzL("hud.stealth.hidden", "HIDDEN"),
            this.hzL("hud.stealth.detected", "DETECTED"),
            this.hzL("hud.stealth.caution", "CAUTION"),
            this.hzL("hud.stealth.evading", "EVADING"),
            this.hzL("hud.stealth.danger", "DANGER")
         ];
         this.hzCardLoc = [
            this.hzL("hud.compass.n", "N"),
            this.hzL("hud.compass.ne", "NE"),
            this.hzL("hud.compass.e", "E"),
            this.hzL("hud.compass.se", "SE"),
            this.hzL("hud.compass.s", "S"),
            this.hzL("hud.compass.sw", "SW"),
            this.hzL("hud.compass.w", "W"),
            this.hzL("hud.compass.nw", "NW")
         ];
         this.hzUHold = this.hzLt("HOLD");
         this.hzUNoObj = this.hzL("hud.hud_label.no_active_objective", "No active objective");
         this.hzUActObj = this.hzL("hud.hud_label.active_objective", "ACTIVE OBJECTIVE");
         this.hzURar = ["", this.hzLt("RARE"), this.hzLt("EPIC"), this.hzLt("LEGENDARY"), this.hzLt("EXOTIC")];
         this.hzCardApplyLoc();
      }
      // Purpose: stamp cached compass letters onto existing label fields after a
      // language change. Heading ticks keep reading hzCardLoc and never call hzL.
      // Inputs: hzCardLoc. Outputs: compass / watch label text. Author: Moragar.
      private function hzCardApplyLoc() : void
      {
         var i:int = 0;
         if(this.hzCmpLabels != null)
         {
            while(i < this.hzCmpLabels.length && i < this.hzCardLoc.length)
            {
               try { TextField(this.hzCmpLabels[i]).text = String(this.hzCardLoc[i]); } catch(eC:Error) { }
               i++;
            }
         }
         i = 0;
         if(this.hzCmpLbl19 != null)
         {
            while(i < this.hzCmpLbl19.length && i < this.hzCardLoc.length)
            {
               try { TextField(this.hzCmpLbl19[i]).text = String(this.hzCardLoc[i]); } catch(eC2:Error) { }
               i++;
            }
         }
         i = 0;
         if(this.hz43Cards != null)
         {
            while(i < this.hz43Cards.length && i < this.hzCardLoc.length)
            {
               try { TextField(this.hz43Cards[i]).text = String(this.hzCardLoc[i]); } catch(eC3:Error) { }
               i++;
            }
         }
         if(this.hzT19Btn != null)
         {
            i = 0;
            while(i < this.hzT19Btn.length)
            {
               try { TextField(this.hzT19Btn[i].hh).text = this.hzUHold; } catch(eH:Error) { }
               i++;
            }
         }
         // Keep a live quest name. Stamp the placeholder only when no quest is set.
         if(this.hzQTitle)
         {
            if(this.hzQName != null && this.hzQName.length > 0) { this.hzQTitle.text = this.hzQName.toUpperCase(); }
            else { this.hzQTitle.text = this.hzUActObj; }
         }
         if(this.hzQActive && (this.hzQName == null || this.hzQName.length == 0) && (this.hzQObjStr == null || this.hzQObjStr.length == 0)) { this.hzQActive.text = this.hzUNoObj; }
      }
      // Purpose: refresh HUD chrome that was stamped at card build. Called from
      // hzSetL10n only. Ticks keep using the TextField text already set here.
      // Never stamp player / planet / quest / credit / level fields: those hold
      // live game values. MASS / POWER / RELOAD are state words; hz26CharSync
      // and hzE19Sync pick the right one with hzLt. Target pill verbs (TRADE)
      // live in hzT19Content: clearing hzT19Sig rebuilds them on the next tick
      // when Hover is on. When Hover is off, restore vanilla so a language
      // apply cannot leave Horizon's circle and leader line up.
      private function hzL10nApplyHud() : void
      {
         try
         {
            if(this.hzVnLbl != null)
            {
               if(this.hzVnLbl.length > 0) { this.hzL10nTf(TextField(this.hzVnLbl[0]), "HEALTH"); }
               if(this.hzVnLbl.length > 1) { this.hzL10nTf(TextField(this.hzVnLbl[1]), "OXYGEN"); }
            }
            this.hzL10nTf(this.hzJ19Title, "JETPACK");
            this.hzL10nTf(this.hzPpLocL, "LOCAL", "hud.hud_label.local_game");
            this.hzL10nTf(this.hzPpRealL, "PC/REAL", "hud.hud_label.pc_real");
            this.hzPpUtWord = "";
            this.hzL10nTf(this.hz43LocL, "LOCAL", "hud.hud_label.local_game");
            this.hzL10nTf(this.hz43RealL, "PC/REAL", "hud.hud_label.pc_real");
            this.hzL10nTf(this.hz43DayT, "DAY");
            this.hzHsWordLoc = this.hzLt("HAZARD");
            this.hzL10nCacheHud();
            try { this.hz26CharSync(); } catch(eCh:Error) { }
            try { this.hz26XpSync(); } catch(eXpL:Error) { }
            try { this.hzJ19Sync(); } catch(eJ19L:Error) { }
            try { this.hz26StDraw(this.hz26Now()); } catch(eStL:Error) { }
            try { this.hzHsDraw(); } catch(eHsL:Error) { }
            try { if(this.hz26EnEmL) { this.hz26EnEmL.text = this.hzUEm; } } catch(eEmL:Error) { }
            try { this.hzE19Sync(); } catch(eEq:Error) { }
            try { this.hzPpLayout(); } catch(ePp:Error) { }
            try { if(this.hzAfNew) { this.hzAfSync(); } } catch(eAfN:Error) { }   // sustenance titles, once on language change
            this.hzT19Sig = "";
            this.hz41VLay = "";
            this.hz41VSig = "";
            this.hz42ScSig = "";
            this.hzVehSig = "";
            if(this.hzArrange) { try { this.hzArrDraw(); } catch(eArrL:Error) { } }
            if(!this.hzShowTarget) { this.hzT19Off(); this.hzT19GiveRing(); this.hz38StockLive(); }
         }
         catch(eApp:Error) { }
      }

      private function hz51Side(tab:int) : Array
      {
         if(tab == 0) { return [{"g":"HUD CARDS","items":[{"id":"gen","l":"GENERAL","s":"Compact strips size · HUD scale · Margin"},{"id":"sta","l":"STATUS","s":"Vitals · Jetpack · Afflictions · Hazard Status"},{"id":"com","l":"COMBAT","s":"Equipment · Enemy Health · Stealth · Scope"},{"id":"nav","l":"NAVIGATION","s":"Compass · Quest Tracker · Planet"},{"id":"chr","l":"CHARACTER & WATCH","s":"Character and Watch"}]},{"g":"WORLD","items":[{"id":"int","l":"INTERACTION","s":"Target & Hover · Container · Vehicle Exit"}]},{"g":"MENUS & ALERTS","items":[{"id":"qm","l":"QUICK MENU / FAVORITES MENU","s":"Horizon style · Extended slots"},{"id":"ntf","l":"NOTIFICATIONS","s":"XP toast"}]}]; }
         if(tab == 1) { return [{"g":"LOOK","items":[{"id":"col","l":"COLORS","s":"Accent · Card background"},{"id":"pan","l":"PANELS","s":"Opacity · Background % · Shadow"},{"id":"typ","l":"TYPOGRAPHY","s":"Font · Size · Tone"}]},{"g":"PLACE","items":[{"id":"siz","l":"SIZE & PLACEMENT","s":"HUD scale · Margin · Pixel snap"}]},{"g":"MOTION","items":[{"id":"mot","l":"MOTION & FADING","s":"Smooth bars · Fade · Combat dim"}]},{"g":"CLOCKS","items":[{"id":"clk","l":"CLOCKS & UNITS","s":"Planet time · 12/24 · Temperature"}]}]; }
         if(tab == 2) { return [{"g":"SCANNER","items":[{"id":"ov","l":"OVERVIEW","s":"Module · Layout · Reach"},{"id":"hud","l":"HUD","s":"What stays while you scan"},{"id":"tl","l":"TOOLS","s":"Mode pill · Hints · Outlines"}]},{"g":"FINDINGS","items":[{"id":"sig","l":"SIGNALS","s":"Signals · Compass · World tags"},{"id":"sv","l":"SURVEY","s":"Planet · Bioscan · Traits"}]},{"g":"LOOK","items":[{"id":"pop","l":"POPUPS","s":"Quest and trait popups"},{"id":"ap","l":"APPEARANCE","s":"Colors · Font · Distance"}]}]; }
         if(tab == 3) { return [{"g":"CONVERSATION","items":[{"id":"sub","l":"SUBTITLES","s":"Lines · Size · Card"},{"id":"spk","l":"SPEAKER","s":"Name · Color · Card"},{"id":"dly","l":"DIALOGUE LAYOUT","s":"List · Size · Offset"},{"id":"dlap","l":"DIALOGUE APPEARANCE","s":"Font · Colors · Panel"},{"id":"prs","l":"CHOICES & PERSUASION","s":"Already-said · Tags · Meter"},{"id":"inp","l":"INPUT & HINTS","s":"Keys · Wheel · Bar"}]},{"g":"ALERTS","items":[{"id":"mst","l":"MISSION TOASTS & REACTIONS","s":"Quest banner and companion lines"}]},{"g":"MODULE","items":[{"id":"cmp","l":"COMPATIBILITY","s":"Auto-pause · Conflicts · Use Horizon"}]}]; }
         return [{"g":"SETUP","items":[{"id":"pr","l":"PRESETS","s":"Select · Apply · Save"},{"id":"mod","l":"MODULES","s":"Enabled · Paused · Missing"}]},{"g":"DATA","items":[{"id":"ml","l":"MESSAGE LOG","s":"Record · History · Open"}]},{"g":"SESSION","items":[{"id":"loc","l":"LANGUAGE / LOCALIZATION","s":"Detected language · Override"},{"id":"ctl","l":"CONTROLS & WINDOW","s":"Menu key · Opacity"},{"id":"bak","l":"BACKUP & RESET","s":"Backup · scoped resets"},{"id":"dg","l":"DIAGNOSTICS","s":"Debug overlay"}]}];
      }
      private function hz51Pages(tab:int) : Array
      {
         var out:Array = [];
         var g:int = 0;
         var groups:Array = this.hz51Side(tab);
         while(g < groups.length)
         {
            var items:Array = groups[g].items as Array;
            var i:int = 0;
            while(i < items.length) { out.push(items[i]); i++; }
            g++;
         }
         return out;
      }
      private function hz51PageIndex(tab:int, id:String) : int
      {
         var p:Array = this.hz51Pages(tab);
         var i:int = 0;
         while(i < p.length) { if(String(p[i].id) == id) { return i; } i++; }
         return 0;
      }
      private function hz51PageClamp(tab:int) : int
      {
         var n:int = this.hz51Pages(tab).length;
         if(n <= 0) { return 0; }
         if(this.hzSetPage < 0) { return 0; }
         if(this.hzSetPage >= n) { return n - 1; }
         return this.hzSetPage;
      }
      private function hz51PageId(tab:int) : String
      {
         var p:Array = this.hz51Pages(tab);
         var i:int = this.hz51PageClamp(tab);
         if(i < 0 || i >= p.length) { return ""; }
         return String(p[i].id);
      }
      private function hz51Crumb(tab:int, page:int) : String
      {
         var tabs:Array = HZ_SET_TABS;
         var t:String = tab >= 0 && tab < tabs.length ? String(tabs[tab]) : "";
         var pages:Array = this.hz51Pages(tab);
         var lab:String = page >= 0 && page < pages.length ? String(pages[page].l) : "";
         var gid:String = page >= 0 && page < pages.length ? String(pages[page].id) : "";
         var gname:String = "";
         var groups:Array = this.hz51Side(tab);
         var g:int = 0;
         while(g < groups.length)
         {
            var items:Array = groups[g].items as Array;
            var i:int = 0;
            while(i < items.length)
            {
               if(String(items[i].id) == gid) { gname = String(groups[g].g); }
               i++;
            }
            g++;
         }
         if(lab.length == 0) { return this.hzLt(t); }
         if(gname.length > 0 && gname != lab) { return this.hzLt(t) + " > " + this.hzLt(gname) + " > " + this.hzLt(lab); }
         return this.hzLt(t) + " > " + this.hzLt(lab);
      }
      private function hz51CopyArr(a:Array) : Array
      {
         var o:Array = [];
         if(a == null) { return o; }
         var i:int = 0;
         while(i < a.length) { o.push(a[i]); i++; }
         return o;
      }
      // Copy option lists. hz51LocArr writes translations into the array it is
      // given. A shared static list would keep the first language forever
      // (German "GROSS + GESPERRT" still showing after a switch to Japanese).
      private function hz51Copy(r:Object) : Object
      {
         var o:Object = {};
         if(r == null) { return o; }
         for(var k:String in r)
         {
            var v:* = r[k];
            if(v is Array) { o[k] = this.hz51CopyArr(v as Array); }
            else { o[k] = v; }
         }
         return o;
      }
      private function hz51ByKey(rows:Array) : Object
      {
         var m:Object = {};
         var i:int = 0;
         while(i < rows.length) { if(rows[i] != null && rows[i].k != null) { m[String(rows[i].k)] = rows[i]; } i++; }
         return m;
      }
      private function hz51Pick(src:Array, keys:Array) : Array
      {
         var m:Object = this.hz51ByKey(src);
         var out:Array = [];
         var i:int = 0;
         while(i < keys.length)
         {
            var k:String = String(keys[i]);
            if(m[k] != undefined) { out.push(this.hz51Copy(m[k])); }
            i++;
         }
         return out;
      }
      // Purpose: table key for Setting Details. Module banners share settings.details.modban.
      // Inputs: catalog k. Outputs: dotted-id used by hzL. Looked up at F11 build only.
      private function hz51HelpKey(k:String) : String
      {
         if(k != null && k.indexOf("_modban_") == 0) { return "modban"; }
         return k != null ? k : "";
      }
      private function hz51HelpOf(k:String, r:Object) : String
      {
         // Preset / backup rows build info at F11 rebuild (preset name, folder).
         // A static settings.details._hz37* string would hide that live text.
         if(k != null && k.indexOf("_hz37") == 0 && r != null && r.info != undefined && String(r.info).length > 0)
         {
            return String(r.info);
         }
         var id:String = this.hz51HelpKey(k);
         var byId:String = id.length > 0 ? this.hzL("settings.details." + id, "") : "";
         if(byId.length > 0) { return byId; }
         var h:String = this.hz51Help(k);
         if(h == null || h.length == 0)
         {
            if(r != null && r.inote != undefined) { h = String(r.inote); }
            else if(r != null && r.info != undefined) { h = String(r.info); }
            else if(r != null && r.note != undefined) { h = String(r.note); }
            else
            {
               var lab:String = r != null && r.l != undefined ? String(r.l) : k;
               h = this.hzL("settings.help.changes_hud", "Changes {0} on your HUD.").split("{0}").join(this.hzLt(lab).toLowerCase());
            }
         }
         return this.hzLt(h);
      }
      // Short line under the row label. Diagnostics wording is from the live overlay / timing / dump paths.
      // settings.line.<k> wins so a copy edit of details does not restamp the row via slug collision.
      private function hz51Line(k:String, r:Object) : String
      {
         var lineId:String = this.hzL("settings.line." + k, "");
         if(lineId.length > 0) { return lineId; }
         switch(k)
         {
            case "Language": return this.hzLt("Language for Horizon labels, Settings, and Quick Menu. Auto follows the game language.");
            case "_l10nGame": return this.hzLt("Detected at start. Does not follow the override.");
            case "Debug": return this.hzLt("Shows extra on-screen info about the scanner and compass to help track down a problem.");
            case "PerfDiag": return this.hzLt("Measures how long the HUD takes to update and saves it so a problem can be found.");
            case "PerfMode": return this.hzLt("Switches which HUD test runs. Ordinary play uses Baseline.");
            case "PerfDump": return this.hzLt("Saves one performance report the next time you apply settings.");
            case "_diagoff": return this.hzLt("These stay off while you play. Turn them on only if something needs checking.");
            default: break;
         }
         var h:String = this.hz51HelpOf(k, r);
         var d:int = h.indexOf(". ");
         if(d > 16 && d < 148) { return h.substr(0, d + 1); }
         if(h.length > 118) { return h.substr(0, 115) + "..."; }
         return h;
      }
      private function hz51Help(k:String) : String
      {
         switch(k)
         {
            case "_qmkeys": return "Click a key chip to bind. Esc cancels. Backspace or Delete clears. A clash (another slot, the settings key, or a game control) is warned and ignored. Tiles are slots 13 through Slot Count, wrapped by Slots per Row. Slots 1-12 keep the game's own favorite keys. If Extended Mode is off or paused, the grid is grayed and saved keys are kept.";
            case "Debug": return "Shows extra yellow text on the HUD about the crosshair, the weapon in your hands, what the compass sees, and environment keys. Compass icons also get small numbers. You see this on screen as soon as it is on. Turn it on only while you are tracking down a HUD problem, then turn it off so the extra text does not stay.";
            case "PerfDiag": return "Measures how long the HUD takes to update and keeps those timings so a slowdown can be found. You will not see a new panel on screen; the numbers are stored for a report. Ordinary play should leave this off. Turn it on only when you need a timing report, then turn it off. Saved looks do not change this.";
            case "PerfMode": return "Switches which HUD test runs while Advanced Performance Timing is on. Baseline is ordinary play and is the one to use unless you were asked to try a specific test. Hover Skip turns off Horizon hover cards and scanner drawing (the game's own hover can still show). Fixture shows a test stand-in instead of live loot, people, or ships. Full Pipeline, Same Target, Rapid Targets, Scanner, and Background HUD each isolate a different part of the HUD. These tests can hide cards or drawing on purpose.";
            case "PerfDump": return "Saves one performance report the next time you press OK. Leave this off for ordinary play. Turn it on, press OK, play for a short while, then turn it off again. Nothing is saved until you apply settings. Needs Advanced Performance Timing to be on.";
            case "_diagoff": return "Debug Overlay, Advanced Performance Timing, Perf Mode, and Arm Perf Dump stay off during ordinary play. Support can turn them on if something needs checking.";
            case "Compact": return "Turns the jetpack, health, and oxygen into slim strips. Mouse and keyboard only; this switch stays in the header so it is always in reach.";
            case "CompactScale": return "Size of the slim jetpack, health, and oxygen strips when Compact Mode is on. Follow HUD uses the overall HUD size. Custom sets a size just for those strips.";
            case "ShowVitals": return "Turns the health and oxygen card on or off. When it is on, Show when still decides the moments it appears, so an On switch with a Show when rule is not broken.";
            case "VitalsRule": return "When the vitals card appears. Always keeps it visible. HP or O2 below full shows it only when health or oxygen is not full. It can also show only in combat, or hide while you are in your ship.";
            case "VitalsLayout": return "Vertical stacks health above oxygen. Horizontal puts oxygen beside health on one row.";
            case "VitalsBars": return "Full keeps separate health and oxygen cards. Compact uses the same slim boost, health, and oxygen card as Compact Mode. If either Compact Mode or this Compact choice is on, that merged card shows.";
            case "AutoCenterVitals": return "When the equipment card is hidden, the vitals card slides to the exact center. After you move vitals in Arrange Cards, this is ignored.";
            case "RegenSliver": return "A green sliver ahead of the health bar while health is coming back.";
            case "ShowJetpack": return "Turns the boost card on or off. Show when still decides the moments it appears.";
            case "JetpackRule": return "When the boost card appears. In use / not full shows it while you are boosting or boost is not full.";
            case "ShowAfflictions": return "Turns the afflictions card on or off.";
            case "AfflictionsRule": return "When the afflictions card appears. Only when afflicted shows it while you have an injury or effect.";
            case "AfflictionLayout": return "How affliction chips are arranged: a column of cards, a row of cards, a column of icons, or a row of icons.";
            case "AfflictionMaxChips": return "How many affliction chips show before the rest collapse into +N more. The range is 1 to 10. 4 matches the card you have now. A higher number shows that chip directly instead of +1 more. Text size stays the same.";
            case "AfflictionSustenance": return "Which sustenance effects appear on the afflictions card. Buff and debuff shows benefits such as Fed and Hydrated and problems such as Malnourished and Dehydrated. Debuffs only hides the benefits and keeps the problems. Off hides every sustenance effect. With Show when set to Only when afflicted, a hidden sustenance effect does not open the card. A benefit that is set to show does open the card while it is active. Injuries and environmental hazards still do.";
            case "AfflictionColorMode": return "How affliction chips are colored. Dynamic: green for a benefit, red for an injury, amber for a mild hazard or overweight. Custom color: the debuff color for an injury, hazard, or debuff, and the buff color for a benefit. An empty buff color uses the debuff color, so an older single-color choice stays one color. Vanilla red paints every injury and hazard red. Sustenance chips follow Sustenance color. The color changes when the list or this setting changes.";
            case "AfflictionColorHex": return "The debuff color when Affliction color is Custom color. Injuries, hazards, debuffs, and overweight use it. Example: #FF8800. Empty uses the accent. An older single-color value stays this debuff color. An invalid value keeps the last good color.";
            case "AfflictionColorGoodHex": return "The buff color when Affliction color is Custom color. Benefits other than sustenance use it. Empty uses the debuff color, so an older one-color choice stays one color. Example: #5EE3A1. An invalid value keeps the last good color.";
            case "AfflictionSustenanceColor": return "The color of Fed, Hydrated, Malnourished, and Dehydrated. Dynamic keeps green for a benefit and red for a problem. Custom uses one sustenance color for every sustenance chip. This stays separate from Affliction color.";
            case "AfflictionSustenanceColorHex": return "The color when Sustenance color is Custom. One color covers every sustenance chip. Example: #3DDCFF. Empty uses the accent. An invalid value keeps the last good color.";
            case "HazardStatus": return "A small card that turns red while a hazard is hurting you and green while suit protection is restoring.";
            case "EdgePulse": return "A soft pulse at the edges of the screen when health or oxygen is very low. The center of the view stays clear.";
            case "ShowAmmo": return "Turns the equipment card (weapon, ammo, grenades, Starborn power) on or off.";
            case "AmmoRule": return "Drawn follows a weapon reticle (rifle, pistol, shotgun, laser, cutter). The HUD crosshair can be off.";
            case "EquipmentExtras": return "Shows grenade count and the selected Starborn power on the equipment card. Off hides those extras and also hides the game's leftover grenade and power clips so no stray line stays on the HUD.";
            case "EnemyBar": return "Enemy health at the top center. Turns off the game's own enemy bar while this is on.";
            case "StealthMeter": return "A stealth pill above the crosshair while you sneak. Turns off the game's own stealth meter while this is on.";
            case "CrosshairRule": return "When the center aiming reticle shows. Always is the default. When weapon drawn shows it only with a weapon out. Off hides the reticle only; prompts, target cards, hit markers, the kill X, the damage ring, and the stealth pill stay.";
            case "CrosshairStyle": return "Look of the reticle while you look at something you can use: the game's ring, a Horizon dot, a Horizon cross, or none.";
            case "HitMarkers": return "A hit mark and a kill X at the crosshair. Turns off the game's own markers while this is on.";
            case "DamageNumbers": return "Floating damage numbers. Turns off the game's own numbers while this is on.";
            case "DirectionRing": return "A ring around the crosshair that shows where damage came from. Turns off the game's own arcs while this is on.";
            case "ScopeHoldBreathChip": return "While you aim down a scope, the hold-breath prompt is a Horizon chip with an oxygen meter. Off uses the game's own prompt. Needs the Scope module. If Scope is not installed, this row stays locked and the game's prompt is used. Saved preference is kept.";
            case "ScopeChipScale": return "Size of the hold-breath chip. 1.00 matches the game's prompt. Use plus and minus for a precise size.";
            case "_hz42scrst": return "Puts the hold-breath chip back at the game's spot and size.";
            case "ShowCompass": return "Turns the Horizon compass on or off.";
            case "CompassRule": return "When the compass appears.";
            case "CompassMarkers": return "Master switch for markers on the Horizon compass. Quest objectives still show while this is on.";
            case "ShowFollowers": return "Markers for your follower and companions on the compass.";
            case "FollowerColor": return "Color of follower and companion markers on the compass.";
            case "ShowLocations": return "Location, point-of-interest, and outpost markers on the compass.";
            case "ShowShip": return "Your ship and vehicle on the compass.";
            case "ShowEnemies": return "Enemy markers on the compass.";
            case "ShowPlayerMarker": return "Your custom map marker on the compass.";
            case "ShowQuests": return "Turns the quest tracker on or off.";
            case "QuestsRule": return "When the quest tracker appears.";
            case "QuestsWidth": return "How wide the quest tracker is. Font size stays the same. A narrower card wraps the objective onto more lines.";
            case "QuestsMaxHeight": return "How tall the quest tracker may grow. Extra lines stop at this height.";
            case "QuestsWrap": return "When on, long quest text starts a new line instead of ending in an ellipsis.";
            case "ShowPlanet": return "Turns the planet card on or off.";
            case "PlanetRule": return "When the planet card appears.";
            case "PlanetDetails": return "Adds a gravity and air line under the planet name.";
            case "HazardAlert": return "While exposure to heat, cold, radiation, or other hazards builds up, the planet card gets a pulsing amber outline.";
            case "ShowCharacter": return "Turns the character card (level, XP, credits, mass) on or off. When it is on, Show when still decides the moments it appears. Off hides the card completely, including after XP or a level up.";
            case "CharacterRule": return "When the character card appears. Event choices show it for a few seconds after XP, a level up, credits, or a skill point, and can also show when you are overweight.";
            case "CharacterShowSeconds": return "How many seconds the character card stays up after an event. This is used only when Show when is an event choice. It does nothing when Show when is Always.";
            case "WatchStyle": return "Wrist watch in the lower left. Off hides it. Vanilla is the game's watch. Vanilla + Horizon keeps the game's watch and paints it with Horizon colors. Horizon digital is a number readout. Horizon analog is a clock face. Use Off if you never look at it. Use Horizon digital if you want a clear time at a glance.";
            case "ShowTarget": return "Horizon's card for the activate prompt and item hover (name, keys, value). Off uses the game's prompt exactly, including the game's name bar and key boxes. Turn this off if you want the original look. Turn it on for Horizon's target card.";
            case "NameHover": return "Compact is one line: icon, name, and key. Full is the taller card.";
            case "HoverScale": return "Size of activate prompts, loose-item cards, compare cards, and enemy tags.";
            case "TargetAnchor": return "Where hover cards sit. Crosshair keeps them by the reticle. Follow target sits them next to the object on screen. Line end sits them on the fixed point where the game's leader line ends, even when that circle and line are hidden. The line meets the middle of the card's side. Only Line end uses that point. When the object ring is Vanilla, Crosshair and Follow target keep the circle and hide the line, so the line does not point away from the card.";
            case "TargetShowValue": return "Shows value and weight on the item hover card and on the selected container row.";
            case "ContainerScale": return "Size of the full container item list.";
            case "ContainerOpacity": return "How solid the container list and crosshair item cards are. This is separate from HUD card opacity.";
            case "ObjectRing": return "The ring and line the game draws around the object you look at. Off never shows it. Containers only shows it on a container list. Vanilla is the game's own drawing.";
            case "ObjectRingColor": return "Color of the game's object ring and its leader line. Vanilla keeps the game's color. Accent uses the HUD accent color. The swatches after those are the same colors as Accent Color, including Custom. Type the custom color on the hex field under this row. The color is applied when you change this, or when the ring appears. It is not repainted every frame.";
            case "ObjectRingCustomColor": return "Your own object ring color as six digits (red, green, then blue). Type them after the hash. An incomplete or invalid color keeps the last good one. This is the same entry Custom Accent uses, saved on its own, so the HUD accent does not change. The ring uses it when Object Ring Color is Custom. The color is applied when you change this, or when the ring appears. It is not repainted every frame.";
            case "VehicleExitPill": return "While you are in a vehicle, the hold-to-exit prompt is a Horizon pill. Off uses the game's prompt. Move it in Arrange Cards.";
            case "QuickMenuHorizon": return "The game's quick menu (favorites cross) as Horizon cards in your colors and font. Off is the game's look. This switch is the enable. Turn it on if you want the Horizon favorites menu. Turn it off to keep the original cross. Extended Mode stays muted until this is on.";
            case "QuickMenuExtended": return "Off is the game's 12-slot T. On is up to 24 slots. Paused if another favorites add-on is installed; saved On/Off is kept. Slots 1-12 still use the game's own favorite keys. Turn this on after Horizon Style if you want extra slots and key chips.";
            case "QuickMenuSlotCount": return "How many slots show when Extended Mode is on, 12-24. The key grid shows slots 13 through this number. Default 24. Lowering the count only hides extra tiles; keys and items are kept.";
            case "QuickMenuSlotsPerRow": return "4, 6, or 8. Default 6. The key grid wraps to this many tiles per row. Use 4 on a small screen, 8 if you want fewer rows to scroll.";
            case "QuickMenuExtendedLayout": return "Cross + Bars keeps the vanilla T for slots 1-12 and puts Horizon slots in bars underneath. Bars draws every slot in rows. Use Cross + Bars if you still want the familiar T. Use Bars for a simple grid.";
            case "QuickMenuExtEmptySlots": return "SHOW = unused extras appear as empty squares with a faint plus. HIDE = leave them off until assigned. Occupied extras always show, and inventory assign still shows empties so you can pick one.";
            case "QuickMenuExtPanelOpacity": return "How solid the extra window is. It does not change other HUD cards. Applies the next time you open the Quick Menu.";
            case "QuickMenuExtSlotScale": return "Extra slot size compared with slots 1-12; 1.0 is the same size. Applies the next time you open the Quick Menu.";
            case "_qmclear": return "Clears every extra-slot key. The slots still work from the menu.";
            case "XpToast": return "A short +XP note beside the character card. With Horizon messages installed, the game's own +XP popup is hidden while this is on. Off keeps the game's popup (or none, if the game would not show one).";
            case "MissionToast": return "Replaces the game's quest banner with a Horizon toast. Move it in Arrange Cards.";
            case "MissionToastTime": return "How many seconds each mission toast stays on screen.";
            case "MissionToastMax": return "How many mission toasts may stack at once.";
            case "MissionToastScale": return "Size of the mission toast. Follow HUD uses the overall HUD size.";
            case "MissionToastSound": return "The quest sound comes from the game's banner and always plays. It cannot be turned off here.";
            case "TutorialCard": return "Shows the game's tutorial and help tips as a Horizon card. Off shows the game's tip.";
            case "ReactionCard": return "Restyles companion 'liked that' lines as a Horizon card. English game text only for now; other lines stay the game's.";
            case "GameCardTitle": return "Small label above the game's other notices. None shows just the message. Data or Misc adds that label. Applies from the next message.";
            case "AccentColor": return "Color of highlights, switches, selected rows, and this window. Pick a named color for a ready-made look, or Custom to mix your own. The whole settings screen follows this color as soon as you change it. Use a brighter accent if cards feel hard to see, or a calmer one for long play sessions.";
            case "AccentHex": return "Your own accent color as six digits (red, green, then blue). Type them after the hash. An incomplete or invalid color keeps the last good one. Use this when none of the named colors match what you want. This is not a file name and not a setting key — it is only the color.";
            case "SpeakerHex": return "Your own speaker name color as six digits (red, green, then blue). Type them after the hash. An incomplete or invalid color keeps the last good one. The speaker name uses it when Speaker Name Color is Custom. The HUD accent does not change.";
            case "CardColor": return "Fill color of HUD cards and this window. Pick a named color, or Custom to mix your own. Light fills switch the text to dark so labels stay readable. Use a dark fill for night scenes and a light fill if you want a paper look.";
            case "CardOpacity": return "How solid HUD cards are. Values above 1.00 stay fully solid and then push the fill darker or brighter. This is not the same as Card background.";
            case "CardBgOpacity": return "How see-through the card fill is, from clear at 0 to solid at 100. This is direct transparency and is separate from Card opacity, which can go above 1.00.";
            case "CardShadow": return "Strength of the shadow under HUD cards. 0 is none. 12 is the built-in look. 100 is a strong shadow.";
            case "SettingsOpacity": return "How see-through this settings window is. 30 is the lightest. 100 is solid.";
            case "FontFace": return "Font for Horizon text. Game font is the game's own face. Exo 2 is the default for English, German, French, Spanish, and Polish. Saira, Horizon Stellar, Titillium Web, and Horizon Aerospace are other Horizon faces. Families the active language cannot cover are hidden. A saved choice this language cannot draw keeps your setting and uses Saira, then Titillium Web. Horizon Stellar stays for English, German, French, and Spanish. Polish does not offer Horizon Stellar. Roboto and Game font (semibold) stay on this list. If a Horizon font is not installed, the game font is used and your choice is kept.";
            case "TextScale": return "Size of Horizon text, on top of HUD scale.";
            case "TextOpacity": return "How see-through the words on Horizon cards are, from light at 20 to solid at 100. 100 is the same as today. This does not change the card fill.";
            case "TextTone": return "Auto uses dark text on light card colors. Light and Dark force one tone.";
            case "HeaderStyle": return "Card titles in spaced capital letters, or in title case with tight spacing.";
            case "TextShadow": return "A soft drop shadow under HUD text. Helps on bright scenery; off is sharpest.";
            case "HudScale": return "Size of every Horizon card that follows the HUD. A card with its own Custom size no longer follows this.";
            case "Margin": return "Gap between the screen edge and the cards. Cards you moved in Arrange Cards keep their distance from this line.";
            case "ScreenHeight": return "Your vertical resolution so crosshair cards land on whole pixels and stay sharp. Off skips snapping.";
            case "SmoothBars": return "Horizon bars glide to a new value instead of jumping. Health bars also keep a short fading ghost of what you just lost.";
            case "FadeCards": return "Cards fade and slide when they appear or hide, instead of popping.";
            case "CombatDim": return "Out of combat (and not at low health) HUD cards fade toward Dim opacity.";
            case "DimOpacity": return "How far cards fade out of combat. Lower is fainter.";
            case "TimeLine1": return "Time Line 1 is the first clock on the planet card. Off hides that line. Local is planet time. UT is the game's 24-hour universal time. PC is your computer's clock. Time Line 2 can show a second clock. Both Off hides the time area. The same choice on both lines shows once.";
            case "TimeLine2": return "Time Line 2 is the second clock on the planet card. Off, Local, UT, or PC, the same choices as Time Line 1. It sits under the first clock, or to its right when the card is compact. Both Off hides the time area. The same choice on both lines shows once.";
            case "TimeDisplay": return "Older planet-card time value. It loads as Time Line 1 and Time Line 2 when those two are still Local and PC.";
            case "ClockFormat": return "12-hour or 24-hour clock for local, game, and PC time.";
            case "TempUnit": return "Celsius or Fahrenheit on the planet card and scanner.";
            case "StartupIntro": return "Plays a short HORIZON UI welcome after you load a save. It never pauses the game and never takes input.";
            case "SettingsKey": return "The key that opens this window. A new key takes effect after you restart the game.";
            case "Language": return "Language for Horizon labels, Settings, and Quick Menu. Auto follows the game language detected when Horizon started. Changing this and pressing OK reloads the table once. Game item names and the game's own $ tokens stay in the game language. Simplified Chinese text requires Starfield itself to be set to Simplified Chinese; otherwise CJK characters cannot render.";
            case "_l10nGame": return "The interface language Starfield was using when Horizon started. This line is read once at init and does not change until you restart the game. It does not follow the override below.";
            case "Record": return "When on, new HUD messages are stored in the log. When off, nothing new is stored. Messages still show on screen.";
            case "Persist": return "When on, the log is saved on disk. Turning this off only stops writing; existing files are not deleted.";
            case "HistorySize": return "How many messages to keep per character.";
            case "_mlfolder": return "Opens the Message Log folder in Explorer (the same folder the game writes when Save to disk is on). The path is shown in Setting Details after you press SHOW. The folder is not created if Save to disk has never been on. Use this to copy or back up log files.";
            case "_mlold": return "Opens the Message Log folder in Explorer so you can see log files from other characters. Each character is a separate file in that folder. Search and pins still live inside the in-game log window. This does not switch the character you are playing.";
            case "_msglog": return "Opens the in-game message log. Type filters, search, pins, and clear stay inside that window. This is not the disk folder — use Folder SHOW for Explorer.";
            case "ScanReach": return "Changes how far the scanner can outline and scan things. Vanilla leaves the game as it is. 2x, 3x, and 5x multiply that distance, never past 500 meters. A long reach can cost frame rate in busy areas. Applies the next time you open the scanner.";
            case "ScanHighlightArea": return "How far from the screen center the scanner picks up and outlines things. This does not change how far away you can scan (that is Scan reach). Small is about half the game's circle. Vanilla leaves the game's cone: Horizon writes nothing, so the game or another highlight-radius mod stays. Large reaches the top and bottom. Wide reaches the left and right. Full screen covers the corners too. Applies the next time you open the scanner.";
            case "ScanOutlineThickness": return "How thick scanner outlines are. Vanilla keeps the game's own look. Thick is one and a half times. Thicker is twice. Applies the next time you open the scanner.";
            case "ScanCompactAll": return "GLOBAL = COMPACT MODE (CARDS). On always uses compact scanner panels. Off always uses the full panels.";
            case "HideMainHudWhileScanning": return "Hides ordinary Horizon HUD cards while the hand scanner is open. Item cards, the container list, the activate prompt, and combat feedback always stay.";
            case "HideWatchWhileScanning": return "Hides the watch while the hand scanner is open. Shared clocks on the planet card are unchanged.";
            case "HideQuestPopupsWhileScanning": return "Hides quest popups and the mission toast while you scan. This belongs with messages and works even when the scanner add-on is not installed.";
            case "DimTraitPopupDuringBioscan": return "Dims the trait popup while you scan. This belongs with messages and works even when the scanner add-on is not installed.";
            case "TraitPopupDim": return "How dim the trait popup is while you scan.";
            case "_hz41arrscan": return "Opens a mock scanner on the HUD so you can drag panels, the kept vitals, and the item card, then save.";
            case "_hz40rstlay": return "Puts scanner panel spots, sizes, and compact forms back to their defaults. Other Horizon settings are kept.";
            case "_hz40rstall": return "Puts every scanner setting back to its default. Cards, look, and message settings are kept.";
            case "_goto_hudscale": return "Opens Size and Placement so you can change the shared HUD scale.";
            case "_goto_margin": return "Opens Size and Placement so you can change the shared screen margin.";
            case "_goto_clocks": return "Opens Clocks and Units, which the watch and planet card also use.";
            case "_goto_scanwatch": return "Opens Scanner HUD for hiding the watch while you scan.";
            case "_arrange": return "Drag HUD cards on screen. Save keeps the new spots. Arrange is always in the header, including while you search, so you can jump to layout without leaving the finder.";
            case "ScanShowSignals": return "Turns the scanner's nearby-signal list on or off. On shows what the scanner has found around you (flora, fauna, resources, and similar pings). Off hides that list so the scanner view is quieter. Saved preference is kept if the Scanner module is not installed.";
            case "ScanSignalsScale": return "Size of the signal list. Follow HUD uses the shared HUD scale. Custom sets a size just for this list. Use Custom when the list is hard to read or covers too much of the view.";
            case "ScanMaxSignals": return "How many signals the list may show at once. A lower number keeps the list short in busy areas. A higher number shows more finds before older ones drop off. This does not change how far the scanner can see.";
            case "ScanShowShip": return "Shows your ship and vehicle on the scanner so you can find them while you scan. Off hides those markers if you want a cleaner scan view.";
            case "ScanShowCompass": return "Shows a small compass while the scanner is open so you can keep your heading. Off hides it. The main HUD compass is a separate switch under Cards.";
            case "ScanCompassScale": return "Size of the scanner compass. Follow HUD uses the shared HUD scale. Custom is only for this compass.";
            case "ScanShowWorldTags": return "Shows place names on the scanner (settlements, outposts, and similar labels). Off hides those names so the view is only outlines and signals.";
            case "ScanShowInfo": return "Shows what you have scanned on the current plant or creature: temperament, notes, and what you can harvest. A plant also shows its rarity when the scanner name plate is not the standard frame. Hidden until that target is scanned. Off hides the card. You can move it in Arrange Scanner.";
            case "ScanSignalsCompact": return "Internal compact form for the signal list. Kept in the settings file; not shown here because Compact-all already covers it.";
            case "ScanCompassCompact": return "Internal compact form for the scanner compass. Kept in the settings file; not shown here because Compact-all already covers it.";
            case "ScanWorldTagScale": return "Internal size for place-name tags. Kept in the settings file; move scanner panels in Arrange Scanner instead.";
            case "ScanNearestUnscanned": return "Internal highlight for the nearest unscanned find. Kept in the settings file; not shown here.";
            case "ScanWorldMarkers": return "Internal world-marker drawing while you scan. Kept in the settings file; not shown here.";
            case "DlgSaidStyle": return "How dialogue options the game has already used are shown. Dimmed: they stay in the list, faded. Hidden: they leave the list (numbers 1-9 and the count only include what is still shown; if every option was said, all come back). Tagged: they stay, faded, with a SAID chip. Persuasion lists never hide options. Use Dimmed if you still want to pick an old line. Use Hidden for a shorter list. Use Tagged if you want a clear SAID mark.";
            case "DlgPersuadeStyle": return "How persuasion options are marked. Chip: a small tag beside the line. Colored text: the line itself uses the persuasion color. None: no extra mark (the game's own look). Use Chip if you want a quick scan of which lines are persuasion. Use Colored text if you dislike extra tags. Use None to stay close to the game.";
            case "DlgPersuadeColor": return "Color of the persuasion mark when the tag is a chip or colored text. Pick a named color so persuasion lines stand out from ordinary choices. Ignored when Persuasion tag is None.";
            case "DlgPersuasionMeter": return "On: Horizon draws the persuasion score, the highlighted reply, and remaining turns in place of the game's bars. Off: the game's own meter is used. Turn this on for a meter that matches Horizon dialogue. Turn it off if you prefer the original bars.";
            case "DlgMarkers": return "Experimental question and advance markers on dialogue options. This game version has no marker data, so the switch stays off and does nothing. Your saved choice is kept for a later game update.";
            case "SubAutoPause": return "When on, Horizon pauses its own subtitles if another subtitle add-on is installed, so the two do not overlap. This is the default. Turn it off (or press Use Horizon) only if you want Horizon's subtitles on top of that other add-on. Saved preference is kept.";
            case "DlgAutoPause": return "When on, Horizon pauses its own dialogue list if another dialogue add-on is installed, so the two do not overlap. This is the default. Turn it off (or press Use Horizon) only if you want Horizon's list from the next conversation. Saved preference is kept.";
            case "_hz31usesub": return "Horizon found another subtitle add-on (such as Enhanced Subtitles) and paused Horizon subtitles so the two do not overlap. Use Horizon turns auto-pause off (SubAutoPause=0) so Horizon's subtitles show again. This only works if Horizon's HUD messages file is the one installed.";
            case "_hz31usedlg": return "Horizon found another dialogue add-on (such as Enhanced Dialogue Interface) and paused Horizon's dialogue list. Use Horizon turns auto-pause off (DlgAutoPause=0). The change applies from the next conversation.";
            case "_ownsub": return "Whether Horizon is drawing subtitles right now. Active means Horizon's subtitles are on. Paused means another subtitle add-on was found and auto-pause is on.";
            case "_owndlg": return "Whether Horizon is drawing the dialogue list right now. Active means Horizon's list is on. Paused means another dialogue add-on was found and auto-pause is on.";
            case "_mod_core": return "Core HUD is always installed with Horizon. It draws the vitals, compass, quest tracker, and the other HUD cards. There is nothing to add or remove here.";
            case "_mod_font": return "The Horizon font pack (Exo 2 and friends). Installed: Horizon text uses the font you pick under Appearance. Not installed: the game font is used and your font choice is kept.";
            case "_mod_quickmenu": return "Quick Menu restyles the favorites cross and can add extra slots. Installed: the Quick Menu page is live. Not installed: the game's favorites menu is used. Installed - disabled: Horizon Style is off. Paused - conflict: another favorites add-on is in the way of Extended Mode.";
            case "_mod_comms": return "Comms and Dialogue restyles subtitles, the dialogue list, mission toasts, and companion reaction cards. Installed: those pages are live. Not installed: the game's own look is used and your saved choices are kept. Paused - conflict: another subtitle or dialogue add-on was found and auto-pause is on.";
            case "_mod_scanner": return "Scanner restyles the hand scanner. Installed: Scanner pages are live. Not installed: the game's scanner is used and your saved choices are kept.";
            case "_mod_scope": return "Scope restyles the hold-breath prompt while you aim down a scope. Installed: Combat > Scope is live. Not installed: the game's prompt is used and your saved choice is kept.";
            case "_mod_msglog": return "Notifications records HUD messages into the Message Log. Installed: Message Log pages are live. Not installed: nothing is written to disk from this menu.";
            case "_dirinst": return "Installed means the add-on's files are in this load order. Enabled means you turned that add-on's own switch on (for example Horizon Style). Visible means a card is allowed to appear by its Show when rule. A module can be installed and still look off because a switch or a Show when rule is hiding it.";
            case "_goto_showwhen": return "Opens Cards > Status so you can set when vitals and other cards appear. Show when is per card: Always, only in combat, only when not full, and similar rules.";
            case "_goto_mst": return "Opens Mission Toasts and Reaction Cards, which also need the Comms module.";
            default: return this.hz51HelpMore(k);
         }
      }
      // Purpose: extra Setting Details copy so every remaining key has what it does,
      // what each option means, and when to use it. Empty still falls through to the row note.
      private function hz51HelpMore(k:String) : String
      {
         if(k == "Subtitles") { return "Turns Horizon subtitles on or off. On draws spoken lines as a Horizon card. Off uses the game's subtitles (or another add-on's). Use On for Horizon's look. Use Off if you already have a subtitle add-on you prefer."; }
         if(k == "Dialogue") { return "Turns the Horizon dialogue list on or off. On draws replies as Horizon cards. Off uses the game's dialogue menu (or another add-on's). Applies from the next conversation."; }
         if(k == "ShowSpeaker") { return "Shows the speaker's name above the subtitle. Off is the line only. Use On in busy scenes so you know who is talking."; }
         if(k == "SpeakerCard") { return "Gives the speaker name its own small card in dialogue. Off draws the name as plain text. Use On to match other Horizon cards."; }
         if(k == "SubSize") { return "Size of subtitle text. About 1.00 is the usual size. Raise it if lines are hard to read. Lower it if the card covers too much of the scene."; }
         if(k == "SubWidth") { return "How wide the subtitle card is, as a percent of the screen. Wider wraps less often. Narrower keeps more of the scene visible."; }
         if(k == "SubCard") { return "On draws a panel behind the subtitle. Off is text only, with a soft dark outline. Use Off for a quieter picture. Use On for contrast on bright worlds."; }
         if(k == "DlgLayout") { return "Shape of the reply list. Card list is Horizon's stacked cards. Compact is a tighter stack. Classic centered is closer to the game's centered list. Use Compact on smaller screens."; }
         if(k == "DlgVisible") { return "How many replies show at once. All fits every option on the card. A number caps the list and can show an N more hint. Use a cap if a long list covers the speaker."; }
         if(k == "DlgButtonBar") { return "Key hints under the dialogue card. Horizon is a restyled strip. Game bar is the original. Hidden draws no strip (the keys still work). Use Hidden if you already know the keys."; }
         if(k == "MissionToast") { return "Replaces the game's quest banner with a Horizon toast. Off uses the game's banner. Move the toast in Arrange Cards. Needs the Comms module."; }
         if(k == "TutorialCard") { return "Shows the game's tutorial and help tips as a Horizon card. Off shows the game's tip. Needs the Comms module."; }
         if(k == "ReactionCard") { return "Restyles companion 'liked that' lines as a Horizon card. English game text only for now; other languages stay the game's. Needs the Comms module."; }
         if(k.indexOf("_modban_") == 0) { return "This add-on is listed in the Horizon UI installer. Installed means its files are loaded. Not installed means the game's own look is used. Paused - conflict means another add-on was found and Horizon stepped aside. Saved choices are kept either way. You can add the add-on from the Horizon UI installer."; }
         if(k == "_cmpok") { return "No other subtitle or dialogue add-on was found. Horizon is drawing its own subtitles and dialogue."; }
         return "";
      }
      private function hz51Finish(rows:Array) : Array
      {
         // Compact Mode lives in the header, not as a list row. Every list row keeps a
         // short help line (note) and longer Setting Details (inote).
         var out:Array = [];
         var i:int = 0;
         while(i < rows.length)
         {
            var r:Object = this.hz51Copy(rows[i]);
            var k:String = String(r.k);
            var help:String = this.hz51HelpOf(k, r);
            r.inote = help;
            // Empty notes get the short row line. Disabled rows (GAME LANGUAGE)
            // used to copy the long details string into note, which hzFitText
            // then chopped with '...'. Details stay in inote / SETTING DETAILS.
            // Catalog notes used to win over settings.line and stay English.
            // settings.note.<k> keeps the short English row line and its translations.
            var noteLoc:String = k.length > 0 ? this.hzL("settings.note." + k, "") : "";
            // Preset rows keep the builder note (count, backup state). settings.note._hz37pick
            // is the empty-list line and must not replace a live preset count.
            if(k.indexOf("_hz37") == 0 && r.note != undefined && String(r.note).length > 0) { r.note = this.hzLt(String(r.note)); }
            else if(noteLoc.length > 0) { r.note = noteLoc; }
            else if(r.note == undefined || String(r.note).length == 0) { r.note = this.hz51Line(k, r); }
            else { r.note = this.hzLt(String(r.note)); }
            if(r.dis) { r.n13 = true; }
            if(this.hz37Cf == k && k.indexOf("_hz37") != 0) { r.note = this.hz37Note(k, String(r.note)); }
            if(k.length >= 7 && k.substr(k.length - 7) == "Compact" && r.opts == undefined)
            {
               r.t = "r";
               r.opts = ["GLOBAL","ON","OFF"];
               r.ids = [-1,1,0];
            }
            if(r.t == "a" && r.names != undefined)
            {
               var names:Array = (r.names as Array).concat();
               if(names.length == 0 || String(names[names.length - 1]) != "CUSTOM") { names.push("CUSTOM"); r.names = names; }
               if(r.pal != undefined)
               {
                  var pal:Array = (r.pal as Array).concat();
                  if(pal.length < names.length) { pal.push(pal.length > 0 ? pal[pal.length - 1] : HZ_ACCENT); r.pal = pal; }
               }
            }
            out.push(r);
            i++;
         }
         return this.hz51LocRows(this.hz51Mute(out));
      }
      private function hz51On(k:String) : Boolean
      {
         if(this.hzSetPend == null) { return true; }
         var v:* = this.hzSetPend[k];
         if(v === undefined) { return true; }
         if(v === true || v === false) { return Boolean(v); }
         return Number(v) >= 0.5;
      }
      // Purpose: enable or mute dependent rows from the current pending parent
      // values on every draw. A parent toggle (MARKERS, Show Compass, Horizon
      // Style, and every other master) mutes children by setting dis=true.
      // Never assigns dis=false: hz51Finish recopies builder rows every draw, so
      // FOLLOWERS unlocks when the parent is on, and builder locks (DlgMarkers,
      // MissionToastSound, KEEP OFF, STATUS DIRECTORY) always survive.
      // Unavail/module-lock (chip) is never cleared. No per-frame work.
      private function hz51Mute(rows:Array) : Array
      {
         var i:int = 0;
         var parentOn:Boolean = true;
         var markersOn:Boolean = true;
         var extOn:Boolean = this.hz51On("QuickMenuExtended") && this.hz51On("QuickMenuHorizon");
         var hideHud:Boolean = this.hz51On("HideMainHudWhileScanning");
         var charRule:int = this.hzSetPend != null ? int(this.hzSetPend.CharacterRule) : 0;
         while(i < rows.length)
         {
            var r:Object = rows[i];
            var k:String = String(r.k);
            var locked:Boolean = r.chip == "unavail";
            if(r.h) { parentOn = true; markersOn = true; }
            var mute:Boolean = Boolean(r.sub) && !parentOn;
            if(k == "ShowFollowers" || k == "FollowerColor" || k == "ShowLocations" || k == "ShowShip" || k == "ShowEnemies" || k == "ShowPlayerMarker")
            {
               if(!markersOn) { mute = true; }
            }
            if(k == "FollowerColor" && !this.hz51On("ShowFollowers")) { mute = true; }
            if(r.t == "b" && k.indexOf("Show") == 0 && k != "ShowFollowers" && k != "ShowLocations" && k != "ShowShip" && k != "ShowEnemies" && k != "ShowPlayerMarker") { parentOn = this.hz51On(k); }
            if(k == "HazardStatus" || k == "EnemyBar" || k == "StealthMeter" || k == "XpToast" || k == "MissionToast" || k == "Subtitles" || k == "Dialogue" || k == "QuickMenuHorizon" || k == "QuickMenuExtended" || k == "Record" || k == "Persist") { parentOn = this.hz51On(k); }
            if(k == "CompassMarkers") { markersOn = parentOn && this.hz51On("CompassMarkers"); }
            if(k == "CharacterShowSeconds")
            {
               var eventRule:Boolean = charRule == 7 || charRule == 8 || charRule == 9;
               if(!eventRule)
               {
                  mute = true;
                  r.note = this.hzL("settings.note.char_seconds_event", "Used only when Show when is an event choice. Your saved time is kept.");
                  r.n13 = true;
               }
            }
            if(k == "QuickMenuExtended" && !this.hz51On("QuickMenuHorizon"))
            {
               mute = true;
               r.note = this.hzL("settings.note.qm_style_first", "Turn on Horizon Style first. Extended Mode stays off until the Horizon look is on. Saved preference is kept.");
               r.n13 = true;
            }
            if(k.indexOf("QuickMenuKey") == 0 || k == "QuickMenuSlotCount" || k == "QuickMenuSlotsPerRow" || k == "QuickMenuExtendedLayout" || k == "QuickMenuExtEmptySlots" || k == "QuickMenuExtPanelOpacity" || k == "QuickMenuExtSlotScale" || k == "_qmkeys" || k == "_qmclear")
            {
               if(!extOn)
               {
                  mute = true;
                  r.note = this.hzL("settings.note.qm_ext_keys", "Turn on Extended Mode to bind keys. Saved keys are kept.");
                  r.n13 = true;
               }
            }
            if(k.indexOf("ScanShowVitals") == 0 || k == "ScanVitalsCompact" || k == "ScanVitalsLayout")
            {
               if(!hideHud)
               {
                  mute = true;
                  r.note = this.hzL("settings.note.scan_vitals_hidehud", "Only used while Hide Horizon HUD while scanning is on.");
                  r.n13 = true;
               }
            }
            if((k == "PerfMode" || k == "PerfDump") && !this.hz51On("PerfDiag"))
            {
               mute = true;
               r.note = this.hzL("settings.note.perf_timing_off", "Turn on Advanced Performance Timing first. These turn off with it.");
               r.n13 = true;
            }
            if(!locked && mute)
            {
               r.dis = true;
               if(r.dv === undefined) { r.dv = this.hzSetPend != null ? this.hzSetPend[k] : 0; }
            }
            i++;
         }
         return rows;
      }
      private function hz51RuleRow(key:String, ids:Array) : Object
      {
         var opts:Array = [];
         var i:int = 0;
         if(ids == null) { ids = []; }
         while(i < ids.length)
         {
            var id:int = int(ids[i]);
            if(key == "CrosshairRule")
            {
               if(id == 0) { opts.push("ALWAYS"); }
               else if(id == 1) { opts.push("WHEN WEAPON DRAWN"); }
               else { opts.push("OFF"); }
            }
            else { opts.push(String(HZ_RULE_NAMES[Math.max(0,Math.min(HZ_RULE_NAMES.length - 1,id))])); }
            i++;
         }
         var t:String = key == "CrosshairRule" ? "r" : "q";
         var r:Object = {"k":key,"l":"SHOW WHEN","t":t,"ids":ids != null ? ids : [],"opts":opts,"sub":true};
         if(key == "CrosshairRule") { r.t = "r"; }
         return r;
      }
      private function hz51Card(onKey:String, onLab:String, section:String, ruleKey:String, ruleIds:Array, scaleKey:String, compactKey:String, extra:Array) : Array
      {
         var rows:Array = [{"k":onKey,"l":onLab,"t":"b","h":section}];
         if(ruleKey != null && ruleKey.length > 0) { rows.push(this.hz51RuleRow(ruleKey, ruleIds)); }
         if(scaleKey != null && scaleKey.length > 0) { rows.push({"k":scaleKey,"l":"SIZE","t":"z","sub":true}); }
         if(compactKey != null && compactKey.length > 0) { rows.push({"k":compactKey,"l":"COMPACT FORM","t":"r","opts":["GLOBAL","ON","OFF"],"ids":[-1,1,0],"sub":true}); }
         var i:int = 0;
         while(extra != null && i < extra.length) { if(extra[i] != null) { rows.push(extra[i]); } i++; }
         return rows;
      }
      // Purpose: one HorizonUI.log line per fallback catch per F11 open. hz51Rows
      // runs every draw, so the same throw must not queue or rebuild the overlay
      // again. Inputs: catch tag, page or section id, Error. Outputs: hzWlPush
      // once; Debug Overlay text when hzDebug is on. No HUD-frame work.
      private function hz51FbLog(tag:String, page:String, err:Error) : void
      {
         if(this.hz51FbSeen == null) { this.hz51FbSeen = {}; }
         var key:String = String(tag) + ":" + String(page);
         if(this.hz51FbSeen[key] === true) { return; }
         this.hz51FbSeen[key] = true;
         var msg:String = "";
         if(err != null) { try { msg = String(err.message); } catch(eMsg:Error) { msg = "error"; } }
         var line:String = "hz51 fallback " + tag + " page=" + page + " err=" + msg;
         if(this.hzWlOn) { this.hzWlPush(line); }
         if(this.hz51FbDbg == null) { this.hz51FbDbg = ""; }
         if(this.hz51FbDbg.length > 0) { this.hz51FbDbg += "\n"; }
         this.hz51FbDbg += line;
         if(this.hzDebug) { this.hzDbgShow(); }
      }
      // Purpose: append one card's rows. A throw in extras (null copy, missing
      // name table) must not wipe the rest of STATUS / COMBAT / INTERACTION.
      private function hz51AddCard(rows:Array, onKey:String, onLab:String, section:String, ruleKey:String, ruleIds:Array, scaleKey:String, compactKey:String, extra:Array) : void
      {
         try
         {
            var more:Array = this.hz51Card(onKey, onLab, section, ruleKey, ruleIds, scaleKey, compactKey, extra);
            var i:int = 0;
            while(i < more.length) { rows.push(more[i]); i++; }
         }
         catch(eAdd:Error)
         {
            this.hz51FbLog("eAdd", section, eAdd);
            rows.push({"k":onKey,"l":onLab,"t":"b","h":section});
            if(ruleKey != null && ruleKey.length > 0)
            {
               try { rows.push(this.hz51RuleRow(ruleKey, ruleIds)); } catch(eAddRule:Error) { }
            }
         }
      }
      private function hz51Goto(id:String, lab:String, tab:int, page:int, key:String, section:String) : Object
      {
         return {"k":id,"l":lab,"t":"x","btn":"OPEN","h":section,"goT":tab,"goP":page,"goK":key};
      }
      private function hz51ModState(id:String) : Object
      {
         var st:Object = {"id":id,"on":false,"inst":false,"paused":false,"why":"","act":""};
         if(id == "core") { st.inst = true; st.on = true; return st; }
         if(id == "font") { st.inst = this.hz30FontAvail(); st.on = st.inst; if(!st.inst) { st.why = this.hzLt("Install it from the Horizon UI installer."); } return st; }
         if(id == "quickmenu")
         {
            st.inst = this.hz30Mod["quickmenu"] === 1;
            st.on = st.inst && this.hzQmOn !== false;
            st.paused = st.inst && this.hzQmConflict;
            if(!st.inst) { st.why = this.hzLt("Install it from the Horizon UI installer."); }
            else if(st.paused) { st.why = this.hzLt("Extended Mode is paused because another favorites add-on is installed."); st.act = this.hzLt("Horizon style still works. Extended slots stay off until the other add-on is removed."); }
            return st;
         }
         if(id == "comms")
         {
            st.inst = this.hz30Mod["comms"] === 1;
            st.on = st.inst && this.hz51On("Subtitles");
            st.paused = st.inst && this.hz31SubForeign().length > 0 && Boolean(this.hz31Val("SubAutoPause"));
            if(!st.inst) { st.why = this.hzLt("Install it from the Horizon UI installer."); }
            else if(st.paused) { st.why = this.hzLt("Horizon subtitles are paused because another add-on was found."); st.act = this.hzLt("Use Horizon to turn Horizon's own menus back on."); }
            return st;
         }
         if(id == "comms_dialogue")
         {
            st.inst = this.hz30Mod["comms"] === 1;
            st.on = st.inst && this.hz51On("Dialogue");
            st.paused = st.inst && this.hz31DlgForeign() && Boolean(this.hz31Val("DlgAutoPause"));
            if(!st.inst) { st.why = this.hzLt("Install it from the Horizon UI installer."); }
            else if(st.paused) { st.why = this.hzLt("Horizon dialogue is paused because another add-on was found."); st.act = this.hzLt("Use Horizon to turn Horizon's own menus back on."); }
            return st;
         }
         if(id == "scanner")
         {
            st.inst = this.hz30Mod["scanner"] === 1;
            st.on = st.inst;
            if(!st.inst) { st.why = this.hzLt("Install it from the Horizon UI installer."); }
            return st;
         }
         if(id == "scope")
         {
            st.inst = this.hz30Mod["scope"] === 1;
            st.on = st.inst;
            if(!st.inst) { st.why = this.hzLt("Install it from the Horizon UI installer."); }
            return st;
         }
         st.inst = this.hzMsglogModule() == 1;
         st.on = st.inst;
         if(!st.inst) { st.why = this.hzLt("Install it from the Horizon UI installer."); }
         return st;
      }
      private function hz51Unavail(rows:Array, why:String) : Array
      {
         var i:int = 0;
         while(i < rows.length)
         {
            if(!rows[i].pill && rows[i].t != "m" && rows[i].t != "mb" && rows[i].t != "mc")
            {
               rows[i].dis = true;
               rows[i].chip = "unavail";
               if(rows[i].dv === undefined && this.hzSetPend != null) { rows[i].dv = this.hzSetPend[String(rows[i].k)]; }
               var note:String = String(rows[i].note != undefined ? rows[i].note : why);
               if(note.indexOf("Saved preference is kept.") < 0 && note.indexOf(this.hzLt("Saved preference is kept.")) < 0) { note = (note.length > 0 ? note + " " : "") + this.hzLt("Saved preference is kept."); }
               rows[i].note = note;
               rows[i].n13 = true;
            }
            i++;
         }
         return rows;
      }
      // Purpose: module banner row (installed / not installed / paused). Inputs: module id, optional body.
      private function hz51ModRow(mod:String, body:String, st:String) : Object
      {
         var r:Object = {"k":"_modban_" + mod,"l":"","t": body != null && body.length > 0 ? "mb" : "m","mod":mod,"dis":true};
         if(body != null && body.length > 0) { r.body = body; }
         if(st != null && st.length > 0) { r.st = st; }
         return r;
      }
      // Purpose: installed banner, or not-installed banner plus dimmed rows. Saved values stay on the row.
      private function hz51WrapMod(rows:Array, mod:String, miss:String) : Array
      {
         var st:Object = this.hz51ModState(mod);
         if(!st.inst)
         {
            rows.unshift(this.hz51ModRow(mod, miss, "off"));
            return this.hz51Unavail(rows, miss);
         }
         if(st.paused)
         {
            var why:String = String(st.why != undefined ? st.why : "");
            if(st.act != undefined && String(st.act).length > 0) { why = why + " " + String(st.act); }
            rows.unshift(this.hz51ModRow(mod, why, "paused"));
            return rows;
         }
         rows.unshift(this.hz51ModRow(mod, "", "on"));
         return rows;
      }
      private function hz51Rows(tab:int, page:int) : Array
      {
         var id:String = "";
         var pages:Array = this.hz51Pages(tab);
         if(page >= 0 && page < pages.length) { id = String(pages[page].id); }
         var rows:Array = [];
         // A throw in one sidebar builder (STATUS used to abort here) must not
         // leave F11 with an empty body: fall through to the placeholder row.
         try
         {
            if(tab == 0) { rows = this.hz51Cards(id); }
            else if(tab == 1) { rows = this.hz51Appear(id); }
            else if(tab == 2) { rows = this.hz51Scan(id); }
            else if(tab == 3) { rows = this.hz51Comms(id); }
            else { rows = this.hz51System(id); }
         }
         catch(eRows:Error)
         {
            // Keep any rows already built; only a total miss uses the placeholder.
            this.hz51FbLog("eRows", id, eRows);
            try { rows = this.hz51Fallback(tab, id); } catch(eFb:Error) { this.hz51FbLog("eFb", id, eFb); if(rows == null) { rows = []; } }
         }
         var done:Array = this.hz51Finish(rows);
         if(done == null || done.length == 0)
         {
            // Never leave a sidebar page blank: show a row so the pane is never an empty card.
            done = this.hz51Finish([{"k":"_empty","l":"NO SETTINGS IN THIS SECTION","t":"x","btn":"—","h":"THIS SECTION","dis":true}]);
         }
         return done;
      }
      // Purpose: rebuild a CARDS page from hz34CardRows when the pretty builder
      // throws, so STATUS / COMBAT / INTERACTION never draw empty.
      // Inputs: tab, sidebar id. Outputs: row array (may be empty for other pages).
      private function hz51Fallback(tab:int, id:String) : Array
      {
         if(tab != 0) { return []; }
         var keys:Array = [];
         if(id == "sta") { keys = ["ShowVitals","VitalsRule","VitalsScale","VitalsLayout","VitalsBars","AutoCenterVitals","RegenSliver","ShowJetpack","JetpackRule","JetpackScale","ShowAfflictions","AfflictionsRule","AfflictionsScale","AfflictionLayout","AfflictionColorMode","AfflictionColorHex","HazardStatus","HazardScale","HazardCompact","EdgePulse"]; }
         else if(id == "com") { keys = ["ShowAmmo","AmmoRule","EquipmentScale","EquipmentCompact","EquipmentExtras","EnemyBar","EnemyScale","StealthMeter","StealthScale"]; }
         else if(id == "int") { keys = ["ShowTarget","NameHover","HoverScale","TargetAnchor","TargetShowValue","ContainerScale","ContainerOpacity","ObjectRing","ObjectRingColor","ObjectRingCustomColor","VehicleExitPill"]; }
         else { return []; }
         var picked:Array = [];
         try { picked = this.hz51Pick(this.hz34CardRows(), keys); } catch(ePick:Error) { this.hz51FbLog("ePick", id, ePick); picked = []; }
         if(id == "sta")
         {
            picked.push({"k":"EdgePulse","l":"LOW HEALTH / O2 SCREEN-EDGE PULSE","t":"b","h":"WARNINGS"});
            picked.push({"k":"AfflictionLayout","l":"LAYOUT","t":"r","opts":["COLUMN","ROW","ICON COLUMN","ICON ROW"],"ids":[0,1,2,3],"sub":true});
            picked.push({"k":"AfflictionMaxChips","l":"MAX SHOWN","t":"n","mn":1,"mx":10,"st":1,"sub":true});
            picked.push({"k":"AfflictionSustenance","l":"SUSTENANCE","t":"r","opts":["BUFF & DEBUFF","DEBUFFS ONLY","OFF"],"ids":[0,1,2],"sub":true});
            picked.push({"k":"AfflictionSustenanceColor","l":"SUSTENANCE COLOR","t":"r","opts":["DYNAMIC","CUSTOM"],"ids":[0,1],"sub":true});
            picked.push({"k":"AfflictionSustenanceColorHex","l":"CUSTOM SUSTENANCE COLOR","t":"h","hex":"AfflictionSustenanceColorHex","sub":true});
            picked.push({"k":"AfflictionColorMode","l":"AFFLICTION COLOR","t":"r","opts":["DYNAMIC","CUSTOM COLOR","VANILLA RED"],"ids":[0,1,2],"sub":true});
            picked.push({"k":"AfflictionColorHex","l":"DEBUFF COLOR","t":"h","hex":"AfflictionColorHex","sub":true});
            picked.push({"k":"AfflictionColorGoodHex","l":"BUFF COLOR","t":"h","hex":"AfflictionColorGoodHex","sub":true});
            picked.push({"k":"AutoCenterVitals","l":"AUTO-CENTER WHEN EQUIPMENT HIDDEN","t":"b","sub":true});
            picked.push({"k":"RegenSliver","l":"HEALING REGEN SLIVER","t":"b","sub":true});
            // SHOW WHEN lives on the old RULES tab, not hz34CardRows; pick cannot restore it.
            var haveSta:Object = this.hz51ByKey(picked);
            if(haveSta["VitalsRule"] == undefined) { picked.push(this.hz51RuleRow("VitalsRule",[0,5,1,2])); }
            if(haveSta["JetpackRule"] == undefined) { picked.push(this.hz51RuleRow("JetpackRule",[0,4,1,2])); }
            if(haveSta["AfflictionsRule"] == undefined) { picked.push(this.hz51RuleRow("AfflictionsRule",[0,6,1,2])); }
         }
         if(id == "com")
         {
            picked.push({"k":"CrosshairRule","l":"SHOW WHEN","t":"r","opts":["ALWAYS","WHEN WEAPON DRAWN","OFF"],"ids":[0,1,2],"h":"CROSSHAIR"});
            picked.push({"k":"CrosshairStyle","l":"INTERACTION STYLE","t":"r","opts":["VANILLA","HORIZON DOT","HORIZON CROSS","NONE"],"sub":true});
            picked.push({"k":"HitMarkers","l":"HIT MARKER / KILL X","t":"b","h":"COMBAT FEEDBACK"});
            picked.push({"k":"DamageNumbers","l":"DAMAGE NUMBERS","t":"b"});
            picked.push({"k":"DirectionRing","l":"DAMAGE DIRECTION RING","t":"b"});
            try { this.hz42ScRows(picked); } catch(eScFb:Error) { this.hz51FbLog("eSc", id, eScFb); }
         }
         if(id == "int")
         {
            var haveInt:Object = this.hz51ByKey(picked);
            if(haveInt["ObjectRingColor"] == undefined) { picked.push({"k":"ObjectRingColor","l":"OBJECT RING COLOR","t":"a","pal":this.hzRingPal(),"names":this.hzRingNames(),"h":"OBJECT HIGHLIGHT"}); }
            if(haveInt["ObjectRingCustomColor"] == undefined) { picked.push({"k":"ObjectRingCustomColor","l":"CUSTOM RING COLOR","t":"h","hex":"ObjectRingCustomColor","sub":true}); }
         }
         return picked;
      }
      private function hz51Cards(id:String) : Array
      {
         var all:Array = [];
         try { all = this.hz34CardRows(); } catch(eAll:Error) { all = []; }
         var m:Object = this.hz51ByKey(all);
         var rows:Array = [];
         if(id == "gen")
         {
            if(m["CompactScale"] != undefined) { var cs:Object = this.hz51Copy(m["CompactScale"]); cs.h = "COMPACT STRIPS"; cs.l = "COMPACT STRIPS: SIZE"; rows.push(cs); }
            rows.push(this.hz51Goto("_goto_hudscale","HUD SCALE",1,3,"HudScale","RELATED APPEARANCE SETTINGS"));
            rows.push(this.hz51Goto("_goto_margin","SCREEN MARGIN",1,3,"Margin",""));
            rows.push({"k":"_arrange","l":"ARRANGE CARDS","t":"x","btn":"ARRANGE"});
            return rows;
         }
         if(id == "sta")
         {
            // Literals only: copying hz34CardRows objects (or HZ_AFLAY_NAMES in a
            // nested extra) threw on STATUS and the outer try left the page empty.
            this.hz51AddCard(rows,"ShowVitals","VITALS","VITALS","VitalsRule",[0,5,1,2],"VitalsScale","", [
               {"k":"VitalsLayout","l":"LAYOUT","t":"r","opts":["VERTICAL","HORIZONTAL"],"ids":[0,1],"sub":true},
               {"k":"VitalsBars","l":"HEALTH AND O2 BARS","t":"r","opts":["FULL","COMPACT"],"ids":[0,1],"sub":true},
               {"k":"AutoCenterVitals","l":"AUTO-CENTER WHEN EQUIPMENT HIDDEN","t":"b","sub":true},
               {"k":"RegenSliver","l":"HEALING REGEN SLIVER","t":"b","sub":true}
            ]);
            this.hz51AddCard(rows,"ShowJetpack","JETPACK","JETPACK","JetpackRule",[0,4,1,2],"JetpackScale","", []);
            this.hz51AddCard(rows,"ShowAfflictions","AFFLICTIONS","AFFLICTIONS","AfflictionsRule",[0,6,1,2],"AfflictionsScale","", [
               {"k":"AfflictionLayout","l":"LAYOUT","t":"r","opts":["COLUMN","ROW","ICON COLUMN","ICON ROW"],"ids":[0,1,2,3],"sub":true},
               {"k":"AfflictionMaxChips","l":"MAX SHOWN","t":"n","mn":1,"mx":10,"st":1,"sub":true},
               {"k":"AfflictionSustenance","l":"SUSTENANCE","t":"r","opts":["BUFF & DEBUFF","DEBUFFS ONLY","OFF"],"ids":[0,1,2],"sub":true},
               {"k":"AfflictionSustenanceColor","l":"SUSTENANCE COLOR","t":"r","opts":["DYNAMIC","CUSTOM"],"ids":[0,1],"sub":true},
               {"k":"AfflictionSustenanceColorHex","l":"CUSTOM SUSTENANCE COLOR","t":"h","hex":"AfflictionSustenanceColorHex","sub":true},
               {"k":"AfflictionColorMode","l":"AFFLICTION COLOR","t":"r","opts":["DYNAMIC","CUSTOM COLOR","VANILLA RED"],"ids":[0,1,2],"sub":true},
               {"k":"AfflictionColorHex","l":"DEBUFF COLOR","t":"h","hex":"AfflictionColorHex","sub":true},
               {"k":"AfflictionColorGoodHex","l":"BUFF COLOR","t":"h","hex":"AfflictionColorGoodHex","sub":true}
            ]);
            this.hz51AddCard(rows,"HazardStatus","HAZARD STATUS","HAZARD STATUS","",null,"HazardScale","HazardCompact", []);
            rows.push({"k":"EdgePulse","l":"LOW HEALTH / O2 SCREEN-EDGE PULSE","t":"b","h":"WARNINGS"});
            return rows;
         }
         if(id == "com")
         {
            this.hz51AddCard(rows,"ShowAmmo","EQUIPMENT","EQUIPMENT","AmmoRule",[0,3,1,2],"EquipmentScale","EquipmentCompact", [
               {"k":"EquipmentExtras","l":"GRENADES + STARBORN POWER","t":"b","sub":true}
            ]);
            this.hz51AddCard(rows,"EnemyBar","ENEMY HEALTH","ENEMY HEALTH","",null,"EnemyScale","", []);
            this.hz51AddCard(rows,"StealthMeter","STEALTH","STEALTH","",null,"StealthScale","", []);
            rows.push({"k":"CrosshairRule","l":"SHOW WHEN","t":"r","opts":["ALWAYS","WHEN WEAPON DRAWN","OFF"],"ids":[0,1,2],"h":"CROSSHAIR"});
            rows.push({"k":"CrosshairStyle","l":"INTERACTION STYLE","t":"r","opts":["VANILLA","HORIZON DOT","HORIZON CROSS","NONE"],"sub":true});
            rows.push({"k":"HitMarkers","l":"HIT MARKER / KILL X","t":"b","h":"COMBAT FEEDBACK"});
            rows.push({"k":"DamageNumbers","l":"DAMAGE NUMBERS","t":"b"});
            rows.push({"k":"DirectionRing","l":"DAMAGE DIRECTION RING","t":"b"});
            try { this.hz42ScRows(rows); } catch(eSc:Error) { this.hz51FbLog("eSc", id, eSc); }
            if(this.hz30Mod["scope"] !== 1)
            {
               var haveSc:Object = this.hz51ByKey(rows);
               if(haveSc["ScopeHoldBreathChip"] == undefined)
               {
                  rows.push({"k":"ScopeHoldBreathChip","l":"SCOPE: HOLD-BREATH CHIP","t":"b","h":"SCOPE"});
                  rows.push({"k":"ScopeChipScale","l":"CHIP SIZE","t":"n","mn":0.6,"mx":1.6,"st":0.05,"sub":true});
                  rows.push({"k":"_hz42scrst","l":"CHIP SPOT + SIZE","t":"x","btn":"RESET","sub":true});
               }
               var missSc:String = this.hzLt("Scope is not installed. The hold-breath chip is unavailable. You can add Scope from the Horizon UI installer. Saved choices are kept.");
               var si:int = 0;
               var inserted:Boolean = false;
               while(si < rows.length)
               {
                  var sk:String = String(rows[si].k);
                  if(sk == "ScopeHoldBreathChip" || sk == "ScopeChipScale" || sk == "_hz42scrst")
                  {
                     if(!inserted)
                     {
                        rows.splice(si, 0, this.hz51ModRow("scope", missSc, "off"));
                        inserted = true;
                        si++;
                     }
                     rows[si].dis = true;
                     rows[si].chip = "unavail";
                     rows[si].note = missSc;
                     rows[si].n13 = true;
                     if(rows[si].dv === undefined && this.hzSetPend != null) { rows[si].dv = this.hzSetPend[sk]; }
                  }
                  si++;
               }
            }
            return rows;
         }
         if(id == "nav")
         {
            rows = rows.concat(this.hz51Card("ShowCompass","COMPASS","COMPASS","CompassRule",[0,1,2],"CompassScale","CompassCompact", [
               {"k":"CompassMarkers","l":"MARKERS","t":"b","sub":true},
               {"k":"ShowFollowers","l":"FOLLOWERS / COMPANIONS","t":"b","sub":true},
               {"k":"FollowerColor","l":"MARKER COLOR","t":"a","pal":HZ_FOL_PAL,"names":HZ_FOL_NAMES,"sub":true},
               {"k":"ShowLocations","l":"LOCATIONS / POIS / OUTPOSTS","t":"b","sub":true},
               {"k":"ShowShip","l":"SHIP / VEHICLE","t":"b","sub":true},
               {"k":"ShowEnemies","l":"ENEMIES","t":"b","sub":true},
               {"k":"ShowPlayerMarker","l":"CUSTOM MAP MARKER","t":"b","sub":true}
            ]));
            rows = rows.concat(this.hz51Card("ShowQuests","QUEST TRACKER","QUEST TRACKER","QuestsRule",[0,1,2],"QuestsScale","QuestsCompact", [
               {"k":"QuestsWidth","l":"WIDTH","t":"n","mn":380,"mx":660,"st":20,"sub":true},
               {"k":"QuestsMaxHeight","l":"MAX HEIGHT","t":"n","mn":100,"mx":300,"st":10,"sub":true},
               {"k":"QuestsWrap","l":"TEXT WRAPPING","t":"b","sub":true}
            ]));
            rows = rows.concat(this.hz51Card("ShowPlanet","PLANET","PLANET","PlanetRule",[0,1,2],"PlanetScale","PlanetCompact", [
               {"k":"PlanetDetails","l":"DETAILS LINE","t":"b","sub":true},
               {"k":"HazardAlert","l":"HAZARD ALERT","t":"b","sub":true}
            ]));
            return rows;
         }
         if(id == "chr")
         {
            rows = rows.concat(this.hz51Card("ShowCharacter","CHARACTER","CHARACTER","CharacterRule",[0,7,8,9,1,2],"CharacterScale","CharacterCompact", [
               {"k":"CharacterShowSeconds","l":"SHOW FOR (SECONDS)","t":"n","mn":2,"mx":60,"st":1,"sub":true}
            ]));
            rows.push({"k":"WatchStyle","l":"WATCH","t":"r","h":"WATCH","opts":["OFF","VANILLA","VANILLA + HORIZON","HORIZON DIGITAL","HORIZON ANALOG"],"ids":[0,1,2,3,4]});
            rows.push({"k":"WatchScale","l":"SIZE","t":"z","sub":true});
            rows.push(this.hz51Goto("_goto_clocks","CLOCKS & UNITS",1,5,"TimeLine1","LINKS"));
            rows.push(this.hz51Goto("_goto_scanwatch","HIDE WATCH WHILE SCANNING",2,1,"HideWatchWhileScanning",""));
            return rows;
         }
         if(id == "int")
         {
            this.hz51AddCard(rows,"ShowTarget","TARGET CARD","TARGET & HOVER","",null,"","", [
               {"k":"NameHover","l":"NAME HOVER","t":"r","opts":["COMPACT","FULL"],"ids":[0,1],"sub":true},
               {"k":"HoverScale","l":"HOVER SIZE","t":"z","sub":true},
               {"k":"TargetAnchor","l":"ANCHOR","t":"r","opts":["CROSSHAIR","FOLLOW TARGET","LINE END"],"sub":true},
               {"k":"TargetShowValue","l":"ITEM VALUE / WEIGHT","t":"b","sub":true}
            ]);
            rows.push({"k":"ContainerScale","l":"LIST SIZE","t":"z","h":"CONTAINER"});
            rows.push({"k":"ContainerOpacity","l":"CONTAINER / CROSSHAIR CARD OPACITY","t":"n","mn":0.2,"mx":1.6,"st":0.05,"sub":true});
            rows.push({"k":"ObjectRing","l":"OBJECT RING / LEADER LINE","t":"r","opts":["OFF","CONTAINERS ONLY","VANILLA"],"h":"OBJECT HIGHLIGHT"});
            rows.push({"k":"ObjectRingColor","l":"OBJECT RING COLOR","t":"a","pal":this.hzRingPal(),"names":this.hzRingNames(),"sub":true});
            rows.push({"k":"ObjectRingCustomColor","l":"CUSTOM RING COLOR","t":"h","hex":"ObjectRingCustomColor","sub":true});
            rows.push({"k":"VehicleExitPill","l":"HORIZON EXIT PILL","t":"b","h":"VEHICLE"});
            return rows;
         }
         if(id == "qm") { return this.hz51Quick(); }
         var xp:Object = m["XpToastScale"] != undefined ? this.hz51Copy(m["XpToastScale"]) : {"k":"XpToastScale","l":"SIZE","t":"z"};
         xp.h = "XP TOAST";
         rows.push({"k":"XpToast","l":"XP TOAST","t":"b","h":"XP TOAST"});
         rows.push(xp);
         return rows;
      }
      private function hz51Quick() : Array
      {
         var rows:Array = [{"k":"QuickMenuHorizon","l":"HORIZON STYLE","t":"b","h":"QUICK MENU / FAVORITES MENU"},
            {"k":"QuickMenuExtended","l":"EXTENDED MODE","t":"b"},
            {"k":"QuickMenuSlotCount","l":"SLOT COUNT","t":"n","mn":12,"mx":24,"st":1},
            {"k":"QuickMenuSlotsPerRow","l":"SLOTS PER ROW","t":"r","opts":["4","6","8"],"ids":[4,6,8]},
            {"k":"QuickMenuExtendedLayout","l":"EXTENDED LAYOUT","t":"r","opts":["CROSS + BARS","BARS"],"ids":[0,1]},
            {"k":"QuickMenuExtEmptySlots","l":"EMPTY SLOTS","t":"r","opts":["SHOW","HIDE"],"ids":[1,0],"h":"EXTENDED LOOK"},
            {"k":"QuickMenuExtPanelOpacity","l":"PANEL OPACITY","t":"n","mn":0,"mx":100,"st":1,"pct":1,"n13":true},
            {"k":"QuickMenuExtSlotScale","l":"SLOT SCALE","t":"n","mn":0.7,"mx":1.4,"st":0.05},
            {"k":"_qmkeys","l":"EXTENDED SLOT KEYS","t":"kg","h":"EXTENDED SLOT KEYS"}];
         var qmOff:Boolean = this.hz30Mod["quickmenu"] !== 1;
         var qmConf:Boolean = this.hzQmConflict;
         var miss:String = this.hzLt("Quick Menu is not installed. The favorites cross stays the game's. You can add Quick Menu from the Horizon UI installer. Saved choices are kept.");
         if(qmOff)
         {
            rows.unshift(this.hz51ModRow("quickmenu", miss, "off"));
            return this.hz51Unavail(rows, this.hzLt("Quick Menu module not installed. Reinstall Horizon UI and pick Quick Menu in the installer to use these settings."));
         }
         rows.unshift(this.hz51ModRow("quickmenu", "", "on"));
         if(qmConf)
         {
            var i:int = 0;
            while(i < rows.length)
            {
               if(String(rows[i].k) != "QuickMenuHorizon" && String(rows[i].t) != "m" && String(rows[i].t) != "mb")
               {
                  rows[i].dis = true;
                  rows[i].note = this.hzLt("Extended Mode is paused because another favorites add-on is installed. Saved keys are kept.");
                  rows[i].n13 = true;
               }
               i++;
            }
            rows.splice(1, 0, this.hz51ModRow("quickmenu", this.hzLt("Another favorites add-on is installed. Horizon Style still works. Extended slots stay off until that add-on is removed."), "paused"));
         }
         return rows;
      }
      private function hz51Appear(id:String) : Array
      {
         if(id == "col")
         {
            return [{"k":"AccentColor","l":"ACCENT COLOR","t":"a","pal":this.hzAccPal(),"names":this.hzAccNames(),"h":"ACCENT"},
               {"k":"AccentHex","l":"CUSTOM ACCENT","t":"h","hex":"AccentHex","sub":true},
               {"k":"CardColor","l":"CARD BACKGROUND","t":"a","pal":this.hzCardPal(),"names":this.hzCardNames(),"h":"BACKGROUND"},
               {"k":"CardHex","l":"CUSTOM BACKGROUND","t":"h","hex":"CardHex","sub":true}];
         }
         if(id == "pan")
         {
            return [{"k":"CardOpacity","l":"HUD CARD OPACITY","t":"n","mn":0.2,"mx":1.6,"st":0.05,"h":"PANELS"},
               {"k":"CardBgOpacity","l":"CARD BACKGROUND %","t":"n","mn":0,"mx":100,"st":1,"pct":1},
               {"k":"CardShadow","l":"CARD SHADOW %","t":"n","mn":0,"mx":100,"st":1,"pct":1}];
         }
         if(id == "typ")
         {
            return this.hz30FontRows([{"k":"FontFace","l":"FONT","t":"l","vals":HZ_FONT_PICK_IDS,"names":HZ_FONT_PICK_NAMES,"h":"TYPE"},
               {"k":"TextScale","l":"TEXT SIZE","t":"n","mn":0.8,"mx":1.3,"st":0.05},
               {"k":"TextOpacity","l":"TEXT OPACITY","t":"n","mn":20,"mx":100,"st":1,"pct":1},
               {"k":"TextTone","l":"TEXT TONE","t":"r","opts":HZ_TONE_NAMES},
               {"k":"HeaderStyle","l":"HEADER STYLE","t":"r","opts":HZ_HDRSTYLE_NAMES},
               {"k":"TextShadow","l":"TEXT SHADOW","t":"b"}]);
         }
         if(id == "siz")
         {
            return [{"k":"HudScale","l":"HUD SCALE","t":"n","mn":0.7,"mx":1.4,"st":0.05,"h":"SIZE & PLACEMENT"},
               {"k":"Margin","l":"SCREEN MARGIN","t":"n","mn":20,"mx":200,"st":10},
               {"k":"ScreenHeight","l":"SCREEN HEIGHT (PIXEL SNAP)","t":"l","vals":HZ_SET_SCRH,"names":HZ_SET_SCRH_N}];
         }
         if(id == "mot")
         {
            return [{"k":"SmoothBars","l":"SMOOTH BARS","t":"b","h":"MOTION"},
               {"k":"FadeCards","l":"FADE CARDS","t":"b"},
               {"k":"CombatDim","l":"DIM OUT OF COMBAT","t":"b"},
               {"k":"DimOpacity","l":"DIM OPACITY","t":"n","mn":0.2,"mx":1,"st":0.05}];
         }
         return [{"k":"TimeLine1","l":"TIME LINE 1","t":"r","opts":HZ_TIME_LINE_NAMES,"h":"CLOCKS"},
            {"k":"TimeLine2","l":"TIME LINE 2","t":"r","opts":HZ_TIME_LINE_NAMES},
            {"k":"ClockFormat","l":"CLOCK FORMAT","t":"r","opts":HZ_CLOCK_NAMES},
            {"k":"TempUnit","l":"TEMPERATURE UNITS","t":"r","opts":HZ_TEMP_NAMES}];
      }
      private function hz51Scan(id:String) : Array
      {
         if(id == "pop")
         {
            var pop:Array = [];
            try { pop = this.hz40PopupRows(); } catch(ePop:Error) { pop = []; }
            var i:int = 0;
            while(i < pop.length) { if(String(pop[i].k) == "HideQuestPopupsWhileScanning") { pop[i].h = "POPUPS"; } i++; }
            if(pop.length == 0)
            {
               pop = [{"k":"HideQuestPopupsWhileScanning","l":"HIDE QUEST POPUPS WHILE SCANNING","t":"b","h":"POPUPS"},
                  {"k":"DimTraitPopupDuringBioscan","l":"DIM TRAIT POPUP WHILE SCANNING","t":"b"},
                  {"k":"TraitPopupDim","l":"TRAIT POPUP DIM","t":"n","mn":0.1,"mx":0.9,"st":0.05,"sub":true}];
            }
            return pop;
         }
         var src:Array = [];
         try { src = this.hz40ScanRows(); } catch(eScan:Error) { src = []; }
         var m:Object = this.hz51ByKey(src);
         var keys:Array = [];
         var rows:Array = [];
         if(id == "ov") { keys = ["_hz41arrscan","ScanCompactAll","ScanHighlightArea","ScanReach","_hz40rstlay","_hz40rstall"]; }
         else if(id == "hud")
         {
            try { var hud:Array = this.hz41TopRows(); if(hud != null && hud.length > 0) { rows = hud; } } catch(eHud:Error) { }
            if(rows.length == 0)
            {
               rows = [{"k":"HideMainHudWhileScanning","l":"HIDE HORIZON HUD WHILE SCANNING","t":"b","h":"MAIN HUD"},
                  {"k":"ScanShowVitalsHealth","l":"KEEP HEALTH","t":"b","sub":true},
                  {"k":"ScanShowVitalsO2","l":"KEEP O2","t":"b","sub":true},
                  {"k":"ScanShowVitalsBoost","l":"KEEP BOOST","t":"b","sub":true},
                  {"k":"ScanVitalsCompact","l":"COMPACT VITALS","t":"b","sub":true},
                  {"k":"ScanVitalsLayout","l":"VITALS LAYOUT","t":"r","opts":["VERTICAL","HORIZONTAL"],"ids":[0,1],"sub":true},
                  {"k":"HideWatchWhileScanning","l":"HIDE WATCH WHILE SCANNING","t":"b"}];
            }
         }
         else if(id == "tl") { keys = ["ScanShowMode","ScanModeScale","ScanShowHints","ScanHintsScale","ScanOutlineThickness"]; }
         else if(id == "sig") { keys = ["ScanShowSignals","ScanSignalsScale","ScanMaxSignals","ScanShowShip","ScanShowCompass","ScanCompassScale","ScanShowWorldTags","ScanShowInfo","ScanInfoScale"]; }
         else if(id == "sv") { keys = ["ScanShowPlanet","ScanPlanetScale","ScanPlanetCompact","ScanShowBodyType","ScanHazardWarn","ScanHazardCrit","ScanShowBioscan","ScanBioscanScale","ScanBioscanCompact","ScanHideBioscanDone","ScanCompleteFlash","ScanLeftToFind","ScanShowTraits","ScanTraitsScale","ScanTraitsCompact","ScanMinRarity"]; }
         else { keys = ["ScanOpacity","ScanAccIdx","ScanTextCase","ScanFont","ScanMargin","ScanUnits"]; }
         if(rows.length == 0)
         {
            rows = this.hz51Pick(src, keys);
            var have:Object = this.hz51ByKey(rows);
            var ki:int = 0;
            while(ki < keys.length)
            {
               var kk:String = String(keys[ki]);
               if(have[kk] == undefined)
               {
                  if(kk.indexOf("Scale") > 0) { rows.push({"k":kk,"l":"SIZE","t":"z","sub":true}); }
                  else if(kk.indexOf("Compact") > 0) { rows.push({"k":kk,"l":"COMPACT FORM","t":"r","opts":["GLOBAL","ON","OFF"],"ids":[-1,1,0],"sub":true}); }
                  else { rows.push({"k":kk,"l":kk,"t":"b"}); }
               }
               ki++;
            }
         }
         if(id == "sig")
         {
            var labs:Object = {"ScanShowSignals":"SIGNALS","ScanSignalsScale":"SIZE","ScanMaxSignals":"HOW MANY SIGNALS","ScanShowShip":"YOUR SHIP AND VEHICLE","ScanShowCompass":"SCANNER COMPASS","ScanCompassScale":"COMPASS SIZE","ScanShowWorldTags":"PLACE NAMES","ScanShowInfo":"SCANNED FLORA AND FAUNA"};
            var ri:int = 0;
            while(ri < rows.length)
            {
               var lk:String = String(rows[ri].k);
               if(labs[lk] != undefined) { rows[ri].l = String(labs[lk]); }
               if(lk == "ScanShowSignals") { rows[ri].h = "SIGNALS"; }
               if(lk == "ScanShowCompass") { rows[ri].h = "COMPASS"; }
               if(lk == "ScanShowWorldTags") { rows[ri].h = "PLACE NAMES"; }
               ri++;
            }
         }
         if(id == "ov" && m["_hz30m_scanner"] != undefined) { /* banner comes from hz51WrapMod */ }
         if(id == "ap") { rows.push(this.hz51Goto("_goto_temp","TEMPERATURE UNITS",1,this.hz51PageIndex(1,"clk"),"TempUnit","SHORTCUT")); }
         return this.hz51WrapMod(rows, "scanner", this.hzLt("Scanner is not installed. Scanner panels and signals are unavailable. You can add Scanner from the Horizon UI installer. Saved choices are kept."));
      }
      private function hz51CommsMap() : Object
      {
         var m:Object = {};
         var saved:int = this.hz31Page;
         var pg:int = 0;
         while(pg < 2)
         {
            this.hz31Page = pg;
            var full:Array = [];
            try { full = this.hz31CommsRows(); } catch(eCom:Error) { full = []; }
            var i:int = 0;
            while(i < full.length)
            {
               if(full[i] != null && full[i].k != null) { m[String(full[i].k)] = this.hz51Copy(full[i]); }
               i++;
            }
            pg++;
         }
         this.hz31Page = saved;
         return m;
      }
      private function hz51Comms(id:String) : Array
      {
         var miss:String = this.hzLt("Comms is not installed. Mission toasts and reaction cards are unavailable. You can add Comms from the Horizon UI installer. Saved choices are kept.");
         var src:Object = this.hz51CommsMap();
         var keys:Array = [];
         var rows:Array = [];
         if(id == "mst")
         {
            rows = [{"k":"MissionToast","l":"MISSION TOAST","t":"b","h":"MISSION TOASTS"},
               {"k":"MissionToastScale","l":"SIZE","t":"z","sub":true},
               {"k":"MissionToastTime","l":"SECONDS ON SCREEN","t":"n","mn":2,"mx":15,"st":1,"sub":true},
               {"k":"MissionToastMax","l":"MAX STACKED","t":"n","mn":1,"mx":5,"st":1,"sub":true},
               {"k":"MissionToastSound","l":"GAME QUEST SOUND","t":"b","dis":true,"dv":true},
               {"k":"ReactionCard","l":"COMPANION REACTION CARD","t":"b","h":"REACTIONS"},
               {"k":"GameCardTitle","l":"NOTICE LABEL","t":"r","opts":["NONE","DATA","MISC"],"ids":[0,1,2]},
               {"k":"TutorialCard","l":"TUTORIAL HINT CARD","t":"b","h":"TUTORIAL HINTS"}];
            return this.hz51WrapMod(rows, "comms", miss);
         }
         if(id == "cmp")
         {
            var subF:Boolean = this.hz31SubForeign().length > 0;
            var dlgF:Boolean = this.hz31DlgForeign();
            var subPause:Boolean = subF && Boolean(this.hz31Val("SubAutoPause"));
            var dlgPause:Boolean = dlgF && this.hz31On("comms_dialogue") && Boolean(this.hz31Val("DlgAutoPause"));
            if(subF)
            {
               rows.push({"k":"_hz31usesub","l":"ANOTHER SUBTITLE MOD DETECTED: HORIZON SUBTITLES PAUSED","t":"x","btn":"USE HORIZON","h":"CONFLICTS"});
            }
            if(dlgF)
            {
               rows.push({"k":"_hz31usedlg","l":"ANOTHER DIALOGUE MOD DETECTED: HORIZON DIALOGUE PAUSED","t":"x","btn":"USE HORIZON","h": subF ? "" : "CONFLICTS"});
            }
            if(!subF && !dlgF)
            {
               rows.push({"k":"_cmpok","l":"NO CONFLICT","t":"x","btn":"OK","dis":true,"dv":true,"h":"CONFLICTS","note":"Horizon is drawing its own subtitles and dialogue."});
            }
            rows.push({"k":"SubAutoPause","l":"SUBTITLE CONFLICT AUTO-PAUSE","t":"b","h":"AUTO-PAUSE"});
            rows.push({"k":"DlgAutoPause","l":"DIALOGUE CONFLICT AUTO-PAUSE","t":"b"});
            rows.push({"k":"_ownsub","l":"SUBTITLES","t":"md","badge": subPause ? "PAUSED" : "ACTIVE","h":"OWNERSHIP","dis":true});
            rows.push({"k":"_owndlg","l":"DIALOGUE","t":"md","badge": dlgPause ? "PAUSED" : "ACTIVE","dis":true});
            rows.push(this.hz51Goto("_goto_mst",this.hzL("settings.ui.mission_toasts_reaction_cards","MISSION TOASTS & REACTION CARDS"),3,this.hz51PageIndex(3,"mst"),"MissionToast","RELATED"));
            var stC:Object = this.hz51ModState("comms");
            if(!stC.inst) { return this.hz51WrapMod(rows, "comms", miss); }
            if(stC.paused)
            {
               rows.unshift(this.hz51ModRow("comms", "Another subtitle / dialogue mod is installed (Enhanced Subtitles or Enhanced Dialogue Interface). Horizon Comms is paused so the two do not overlap.", "paused"));
               return rows;
            }
            rows.unshift(this.hz51ModRow("comms", "", "on"));
            return rows;
         }
         if(id == "prs")
         {
            // Same persuasion keys as the old F11 DIALOGUE page (OPTION TAGS), listed here
            // so CHOICES & PERSUASION does not depend on copying that catalog.
            rows = [{"k":"DlgSaidStyle","l":"ALREADY-SAID STYLE","t":"r","opts":["DIMMED","HIDDEN","TAGGED"],"h":"CHOICES & PERSUASION"},
               {"k":"DlgPersuadeStyle","l":"PERSUASION TAG","t":"r","opts":["CHIP","COLORED TEXT","NONE"]},
               {"k":"DlgPersuadeColor","l":"PERSUASION TAG COLOR","t":"a","pal":HZ_ACCENTS,"names":HZ_SET_ACCNAMES},
               {"k":"DlgPersuasionMeter","l":"PERSUASION METER","t":"b"},
               {"k":"DlgMarkers","l":"QUESTION / ADVANCE MARKERS","t":"b","dis":true,"dv":false}];
            return this.hz51WrapMod(rows, "comms", miss);
         }
         if(id == "sub") { keys = ["Subtitles","SubSize","SubWidth","SubBgOpacity","SubPosition","SubOffsetY","SubOffsetX","SubAlign","SubCard","TxtColIdx","KeepInDialogue","FixedInDialogue","SubMaxLines","SubFont"]; }
         else if(id == "spk") { keys = ["ShowSpeaker","SpkColIdx","SpeakerHex","SpeakerCard"]; }
         else if(id == "dly") { keys = ["Dialogue","DlgLayout","DlgVisible","DlgMoreHint","DlgScale","DlgOffsetX","DlgOffsetY"]; }
         else if(id == "dlap") { keys = ["DlgTextSize","DlgFont","DlgCard","DlgBgColor","DlgBgOpacity","DlgTxtIdx","DlgAnim"]; }
         else { keys = ["DlgNumberKeys","DlgWheel","DlgHoverScroll","DlgInputDelay","DlgRolloverSound","DlgButtonBar","DlgQuickPickHint","DlgSelectHint"]; }
         var ki:int = 0;
         while(ki < keys.length)
         {
            var kk:String = String(keys[ki]);
            if(src[kk] != undefined) { rows.push(this.hz51Copy(src[kk])); }
            else { rows.push({"k":kk,"l":kk,"t":"b"}); }
            ki++;
         }
         if(id == "sub" && rows.length > 0) { rows[0].h = "SUBTITLES"; }
         if(id == "spk" && rows.length > 0) { rows[0].h = "SPEAKER"; }
         if(id == "dly" && rows.length > 0) { rows[0].h = "DIALOGUE LAYOUT"; }
         if(id == "dlap" && rows.length > 0) { rows[0].h = "DIALOGUE APPEARANCE"; }
         if(id == "inp" && rows.length > 0) { rows[0].h = "INPUT & HINTS"; }
         return this.hz51WrapMod(rows, "comms", miss);
      }
      private function hz51System(id:String) : Array
      {
         if(id == "pr")
         {
            var pr:Array = this.hz37Rows();
            var keep:Array = [];
            var i:int = 0;
            while(i < pr.length)
            {
               var k:String = String(pr[i].k);
               if(k == "_hz37bak") { i++; continue; }
               keep.push(pr[i]);
               i++;
            }
            return keep;
         }
         if(id == "mod") { return this.hz51Modules(); }
         if(id == "ml") { return this.hz51Msglog(); }
         if(id == "loc")
         {
            var detected:String = this.hz51LangName(this.hzL10nGame);
            if(detected == this.hzL("settings.language.auto", "Auto (game)") || detected.length == 0) { detected = "—"; }
            var opts:Object = this.hz51LangOpts();
            return [{"k":"_l10nGame","l":"GAME LANGUAGE","t":"x","btn":detected,"h":"DETECTION","dis":true,"dv":true},
               {"k":"Language","l":"HORIZON LANGUAGE","t":"l","vals":opts.vals,"names":opts.names,"h":"OVERRIDE"}];
         }
         if(id == "ctl")
         {
            return [{"k":"SettingsKey","l":"SETTINGS MENU KEY","t":"c","h":"CONTROLS"},
               {"k":"SettingsOpacity","l":"SETTINGS WINDOW %","t":"n","mn":30,"mx":100,"st":1,"pct":1,"h":"WINDOW"},
               {"k":"StartupIntro","l":"WELCOME INTRO","t":"b","h":"WELCOME","note":"Plays HORIZON UI on save load","n13":true}];
         }
         if(id == "bak")
         {
            var bak:Array = [];
            var src:Array = this.hz37Rows();
            var j:int = 0;
            while(j < src.length) { if(String(src[j].k) == "_hz37bak") { bak.push(src[j]); } j++; }
            bak.push({"k":"_hz40rstlay","l":"RESET SCANNER LAYOUT","t":"x","btn":"RESET","h":"SCOPED RESETS"});
            bak.push({"k":"_hz40rstall","l":"RESET ALL SCANNER SETTINGS","t":"x","btn":"RESET"});
            bak.push({"k":"_hz42scrst","l":"RESET SCOPE CHIP","t":"x","btn":"RESET"});
            return bak;
         }
         return [{"k":"Debug","l":"DEBUG OVERLAY","t":"b","h":"DEBUG"},
            {"k":"PerfDiag","l":"ADVANCED PERFORMANCE TIMING","t":"b","h":"PERFORMANCE"},
            {"k":"PerfMode","l":"PERF MODE","t":"r","opts":HZ51_PERF_NAMES,"ids":[0,1,2,3,4,5,6,7]},
            {"k":"PerfDump","l":"ARM PERF DUMP","t":"b"},
            {"k":"_diagoff","l":"LEAVE THESE OFF","t":"x","btn":"KEEP OFF","h":"NOTE","dis":true,"dv":true}];
      }
      private function hz51ModBadge(st:Object, id:String) : String
      {
         if(!st.inst) { return "NOT INSTALLED"; }
         if(st.paused) { return "PAUSED - CONFLICT"; }
         if(id == "quickmenu" && !this.hz51On("QuickMenuHorizon")) { return "INSTALLED - DISABLED"; }
         if((id == "comms" || id == "comms_dialogue") && st.inst && !st.paused && !st.on) { return "INSTALLED - DISABLED"; }
         if(st.on) { return "INSTALLED"; }
         return "INSTALLED - DISABLED";
      }
      private function hz51Modules() : Array
      {
         // Runtime-disableable modules get swk (an existing INI key). Install-only
         // modules are status. No new INI keys. Author: Moragar. Last modified: 2026-11-27.
         var list:Array = [
            {"id":"core","l":"CORE HUD","d":this.hzLt("Vitals, compass, quest tracker, and the other HUD cards.")},
            {"id":"font","l":"HORIZON FONT","d":this.hzLt("Exo 2 and the other Horizon typefaces. Face is chosen under Appearance.")},
            {"id":"quickmenu","l":"QUICK MENU","d":this.hzLt("Horizon favorites cross and extra slots 13-24. Off hands the menu back to the game."),"swk":"QuickMenuHorizon"},
            {"id":"comms","l":"COMMS","d":this.hzLt("Horizon subtitle lines. Off leaves the game's subtitles."),"swk":"Subtitles"},
            {"id":"comms_dialogue","l":"COMMS DIALOGUE","d":this.hzLt("Horizon dialogue list. Off leaves the game's dialogue menu."),"swk":"Dialogue"},
            {"id":"scanner","l":"SCANNER","d":this.hzLt("Horizon hand scanner panels, signals, and survey.")},
            {"id":"scope","l":"SCOPE","d":this.hzLt("Hold-breath chip while you aim down a scope.")},
            {"id":"msglog","l":"NOTIFICATIONS","d":this.hzLt("Message Log recording. Record on/off lives on the Message Log page.")}
         ];
         var rows:Array = [{"k":"_dirinst","l":"INSTALLED, ENABLED, AND VISIBLE","t":"x","btn":"—","h":"STATUS DIRECTORY","dis":true,"dv":true}];
         rows.push(this.hz51Goto("_goto_showwhen","SHOW WHEN",0,this.hz51PageIndex(0,"sta"),"VitalsRule","RELATED"));
         var i:int = 0;
         while(i < list.length)
         {
            var id:String = String(list[i].id);
            var st:Object = this.hz51ModState(id);
            var badge:String = this.hz51ModBadge(st, id);
            var r:Object = {"k":"_mod_" + id,"l":String(list[i].l),"t":"mc","badge":badge,"h": i == 0 ? "MODULES" : "","modid":id,"body":String(list[i].d)};
            r.t = "mc";
            // Draw uses these flags after LocRows translates the badge text.
            r.modInst = st.inst === true;
            r.modPaused = st.paused === true;
            r.modOn = st.on === true;
            if(list[i].swk != undefined) { r.swk = String(list[i].swk); }
            if(!st.inst) { r.note = String(st.why); r.n13 = true; r.dis = true; r.dv = 0; r.chip = "unavail"; }
            else if(st.paused) { r.note = String(st.why) + (st.act.length > 0 ? " " + String(st.act) : ""); r.n13 = true; r.warn = true; }
            rows.push(r);
            i++;
         }
         return rows;
      }
      private function hz51Msglog() : Array
      {
         var rows:Array = [{"k":"Record","l":"RECORD MESSAGES","t":"b","h":"MESSAGE LOG"},
            {"k":"Persist","l":"SAVE TO DISK","t":"b"},
            {"k":"HistorySize","l":"HISTORY LENGTH","t":"n","mn":100,"mx":1000,"st":100},
            {"k":"_mlfolder","l":"FOLDER","t":"x","btn":"SHOW"},
            {"k":"_mlold","l":"OLD CHARACTER LOGS","t":"x","btn":"OPEN"},
            {"k":"_msglog","l":"OPEN LOG","t":"x","btn":"OPEN"}];
         if(this.hzMsglogModule() == 0) { return this.hz51WrapMod(rows, "msglog", this.hzLt("Notifications is not installed. The Message Log is unavailable. You can add it from the Horizon UI installer. Saved choices are kept.")); }
         return rows;
      }
      private function hz51IndexBuild() : void
      {
         var idx:Array = [];
         var tab:int = 0;
         var savedPage:int = this.hzSetPage;
         while(tab < HZ_SET_TABS.length)
         {
            var pages:Array = this.hz51Pages(tab);
            var p:int = 0;
            while(p < pages.length)
            {
               try
               {
                  var rows:Array = this.hz51Rows(tab, p);
                  var r:int = 0;
                  while(r < rows.length)
                  {
                     var row:Object = rows[r];
                     if(row == null || row.pill || row.t == "m" || row.t == "mb" || row.t == "mc" || row.t == "g" || row.t == "w" || String(row.k) == "_empty") { r++; continue; }
                     var lab:String = String(row.l != undefined ? row.l : "");
                     var note:String = row.note != undefined ? String(row.note) : "";
                     if(lab.length == 0) { r++; continue; }
                     var help:String = this.hz51HelpOf(String(row.k), row);
                     var hay:String = (lab + " " + note + " " + help + " " + String(row.k) + " " + this.hz51Crumb(tab, p)).toLowerCase();
                     idx.push({"k":String(row.k),"l":lab,"tab":tab,"page":p,"row":r,"crumb":this.hz51Crumb(tab, p),"hay":hay});
                     r++;
                  }
               }
               catch(eIdxP:Error) { }
               p++;
            }
            tab++;
         }
         this.hzSetPage = savedPage;
         this.hzSetIdx = idx;
      }
      private function hz51FindHits() : Array
      {
         var q:String = this.hzSetFind.toLowerCase();
         var out:Array = [];
         if(this.hzSetIdx == null || q.length == 0) { return out; }
         var i:int = 0;
         while(i < this.hzSetIdx.length)
         {
            if(String(this.hzSetIdx[i].hay).indexOf(q) >= 0) { out.push(this.hzSetIdx[i]); }
            i++;
         }
         return out;
      }
      private function hz51GotoHit(h:Object) : void
      {
         if(h == null) { return; }
         this.hz51FindClose();
         this.hzSetTab = int(h.tab);
         this.hzSetPage = int(h.page);
         this.hzSetGlowK = String(h.k);
         this.hzSetGlowT = new Date().getTime() + 1800;
         var rows:Array = this.hzSetRows(this.hzSetTab);
         var i:int = 0;
         while(i < rows.length)
         {
            if(String(rows[i].k) == String(h.k)) { this.hzSetRow = i; break; }
            i++;
         }
         this.hzSetScroll = 0;
         this.hzSetFollow(rows);
      }
      private function hz51Jump(tab:int, page:int, key:String) : void
      {
         this.hzSetTab = tab;
         this.hzSetPage = page;
         this.hzSetRow = 0;
         this.hzSetScroll = 0;
         this.hzSetDrop = -1;
         if(key != null && key.length > 0)
         {
            var rows:Array = this.hzSetRows(tab);
            var i:int = 0;
            while(i < rows.length) { if(String(rows[i].k) == key) { this.hzSetRow = i; break; } i++; }
            this.hzSetGlowK = key;
            this.hzSetGlowT = new Date().getTime() + 1800;
            this.hzSetFollow(rows);
         }
      }
      private function hz51DropOpts(r:Object) : Array
      {
         if(r == null) { return []; }
         if(r.t == "r" || r.t == "l") { return r.opts != undefined ? r.opts as Array : (r.names as Array); }
         if(r.t == "q")
         {
            var ids:Array = r.ids as Array;
            var o:Array = [];
            var i:int = 0;
            while(ids != null && i < ids.length)
            {
               var id:int = int(ids[i]);
               o.push(String(HZ_RULE_NAMES[Math.max(0,Math.min(HZ_RULE_NAMES.length - 1,id))]));
               i++;
            }
            if(r.opts != undefined) { return r.opts as Array; }
            return o;
         }
         if(r.t == "a") { return r.names as Array; }
         if(r.t == "c") { return HZ_SET_KEYS; }
         if(r.t == "p") { return this.hz51PresetNames(); }
         return [];
      }
      // Purpose: names for the PRESET dropdown from the last DLL scan
      // (hz37Ps). Save-as-new-name must appear here without reopening F11.
      private function hz51PresetNames() : Array
      {
         var o:Array = [];
         var i:int = 0;
         var ps:Array = this.hz37Ps;
         if(ps == null) { return o; }
         while(i < ps.length)
         {
            var p:Object = ps[i];
            if(p != null && p.n != undefined && String(p.n).length > 0) { o.push(String(p.n)); }
            i++;
         }
         return o;
      }
      private function hz51DropPick(r:Object, idx:int) : void
      {
         if(r == null || this.hzSetPend == null) { return; }
         var opts:Array = this.hz51DropOpts(r);
         if(idx < 0 || opts == null || idx >= opts.length) { return; }
         var k:String = String(r.k);
         if(r.t == "p")
         {
            if(this.hz37Ps != null && idx < this.hz37Ps.length)
            {
               this.hz37Sel = idx;
               this.hz37SelId = String(this.hz37Ps[idx].id);
            }
            return;
         }
         if(r.t == "r" && r.ids != undefined) { this.hzSetPend[k] = int((r.ids as Array)[idx]); }
         else if(r.t == "r") { this.hzSetPend[k] = idx; }
         else if(r.t == "q") { this.hzSetPend[k] = int((r.ids as Array)[idx]); }
         else          if(r.t == "l")
         {
            if(k == "FontFace") { this.hzFontPickApply(String((r.vals as Array)[idx])); }
            else if(k == "Language" && this.hz51LangBlocked(String((r.vals as Array)[idx]))) { return; }
            else { this.hzSetPend[k] = (r.vals as Array)[idx]; }
         }
         else if(r.t == "a") { this.hzSetPend[k] = idx; }
         else if(r.t == "c") { this.hzSetPend[k] = HZ_SET_KEYS[idx]; }
         this.hzSetLive(this.hzSetPend);
      }
      // Purpose: topmost hit under the cursor. An open dropdown owns the click:
      // dopt rows and the menu rect win. A SIZE slider under the list used to
      // break the walk on "bar" before dopt was seen, so every option after the
      // first applied to the row below. Scroll and upward menus use the same
      // dopt rects the draw path paints (visible slot y, option index in the id).
      // Inputs: mouse in HorizonSettings_mc space. Outputs: hit or null.
      private function hz51HitAt(mx:Number, my:Number) : Object
      {
         var hits:Array = this.hzSetHits;
         if(hits == null) { return null; }
         var i:int;
         var h:Object;
         if(this.hzSetDrop >= 0)
         {
            i = hits.length - 1;
            while(i >= 0)
            {
               h = hits[i];
               if(h != null && h.id == "dtrk" && mx >= Number(h.x) && mx <= Number(h.x) + Number(h.w) && my >= Number(h.y) && my <= Number(h.y) + Number(h.h)) { return h; }
               i--;
            }
            i = hits.length - 1;
            while(i >= 0)
            {
               h = hits[i];
               if(h != null && mx >= Number(h.x) && mx <= Number(h.x) + Number(h.w) && my >= Number(h.y) && my <= Number(h.y) + Number(h.h) && String(h.id).indexOf("dopt") == 0)
               {
                  return h;
               }
               i--;
            }
            var box:Object = this.hzSetDropMenu;
            if(box != null && mx >= Number(box.x) && mx <= Number(box.x) + Number(box.w) && my >= Number(box.y) && my <= Number(box.y) + Number(box.h))
            {
               return {"id":"dropbg","x":box.x,"y":box.y,"w":box.w,"h":box.h};
            }
            return {"id":"dropout","x":mx,"y":my,"w":1,"h":1};
         }
         i = hits.length - 1;
         while(i >= 0)
         {
            h = hits[i];
            if(h != null && mx >= Number(h.x) && mx <= Number(h.x) + Number(h.w) && my >= Number(h.y) && my <= Number(h.y) + Number(h.h))
            {
               return h;
            }
            i--;
         }
         return null;
      }
      // Purpose: filled disc from lineTo segments so Scaleform anti-aliases a
      // circle at 12px (drawCircle plus hz51Stroke's four bars looked square).
      private function hz51Disk(g:*, cx:Number, cy:Number, r:Number, col:uint, a:Number) : void
      {
         if(g == null || r < 2 || a <= 0) { return; }
         cx = Math.round(cx);
         cy = Math.round(cy);
         r = Math.round(r);
         var n:int = 16;
         var i:int = 0;
         g.beginFill(col, a);
         while(i <= n)
         {
            var ang:Number = i * Math.PI * 2 / n;
            var px:Number = cx + Math.cos(ang) * r;
            var py:Number = cy + Math.sin(ang) * r;
            if(i == 0) { g.moveTo(px, py); }
            else { g.lineTo(px, py); }
            i++;
         }
         g.endFill();
      }
      private function hz51HexCommit() : void
      {
         if(this.hzSetHexK.length == 0 || this.hzSetPend == null) { return; }
         var n:int = this.hzParseHex(this.hzSetHexBuf);
         if(n < 0)
         {
            this.hzSetHexBuf = this.hzSetHexPrev >= 0 ? this.hzHex(this.hzSetHexPrev).substr(1) : this.hzSetHexBuf;
            return;
         }
         this.hzSetPend[this.hzSetHexK] = this.hzHex(n);
         if(this.hzSetHexK == "AccentHex") { this.hzAccentHex = n; this.hzSetPend.AccentColor = this.hzAccPal().length - 1; }
         else if(this.hzSetHexK == "CardHex") { this.hzCardHex = n; this.hzSetPend.CardColor = this.hzCardPal().length - 1; }
         else if(this.hzSetHexK == "ObjectRingCustomColor") { this.hzObjRingHex = n; this.hzSetPend.ObjectRingColor = this.hzRingMax(); }
         else if(this.hzSetHexK == "ScanAccentHex") { this.hzSetPend.ScanAccIdx = this.hz40AccPal().length - 1; }
         else if(this.hzSetHexK == "AfflictionColorHex") { this.hzAfColHex = n; this.hzSetPend.AfflictionColorMode = 1; }
         else if(this.hzSetHexK == "AfflictionColorGoodHex") { this.hzAfColGood = n; this.hzSetPend.AfflictionColorMode = 1; }
         else if(this.hzSetHexK == "AfflictionSustenanceColorHex") { this.hzAfSusHex = n; this.hzSetPend.AfflictionSustenanceColor = 1; }
         else if(this.hzSetHexK == "SpeakerHex") { this.hzSetPend.SpkColIdx = this.hz31SpkPal().length - 1; }
         this.hzSetLive(this.hzSetPend);
      }
      private function hz51QmClear() : void
      {
         if(this.hzSetPend == null) { return; }
         var n:int = 13;
         while(n <= 24) { this.hzSetPend["QuickMenuKey" + n] = ""; n++; }
         this.hzSetLive(this.hzSetPend);
      }
      // Purpose: search is "open" while the box is focused or still has text
      // (GotoHit used to clear focus but leave the query, so Esc closed F11).
      private function hz51FindOpen() : Boolean
      {
         return this.hzSetFindOn || this.hzSetFind.length > 0;
      }
      // Purpose: Esc / B / RMB / the search X close results and return to the page.
      // Inputs: none. Outputs: findOn, find, findHi, focus, glow cleared.
      private function hz51FindClose() : void
      {
         this.hzSetFindOn = false;
         this.hzSetFind = "";
         this.hzSetFindHi = 0;
         this.hzSetFocus = 0;
         this.hzSetGlowK = "";
      }
      // Purpose: 22px row button (OPEN / RESET / SHOW / ARRANGE) matching 48px
      // rows and 11px labels. hzSetBtn stays 28px for the footer OK / CANCEL.
      // Inputs: label, right edge R, row center. Outputs: width, hit id.
      private function hz51Btn(b:Sprite, g:*, R:Number, cy:Number, lab:String, hov:Boolean, T:Object, id:String) : Number
      {
         var acc:uint = uint(T.acc);
         var fs:Number = 11;
         var t:TextField = this.hz51T(b,lab,0,cy - 8,220,fs,"sb",uint(T.txt),1.2);
         var tw:Number = Math.ceil(this.hzTW(t) + 8);
         var w:Number = Math.round(Math.max(HZ51_CTRL_W > 88 ? 88 : HZ51_CTRL_W, tw + 20));
         if(w < 88) { w = 88; }
         var h:Number = HZ51_BTN_H;
         var x:Number = Math.round(R - w);
         var y:Number = Math.round(cy - h / 2);
         b.removeChild(t);
         g.beginFill(uint(T.mut),hov ? 0.32 : 0.16);
         g.drawRoundRect(x,y,w,h,HZ51_BOX_R,HZ51_BOX_R);
         g.endFill();
         this.hz34Ring(b,x,y,w,h,HZ51_BOX_R,hov ? acc : uint(T.txt),hov ? 0.85 : 0.28,1);
         this.hz51T(b,lab,x + w / 2,y + 4,w,fs,"sb",uint(T.txt),1.2,"center");
         this.hzSetHits.push({"id":id,"x":x,"y":y,"w":w,"h":h});
         return w;
      }
      // Purpose: scanner / comms / quick menu / scope module banner inside the
      // Settings 2.0 content column. Inputs: list box x/width and the row (mod, st, body).
      // Outputs: 40px installed chip or 88px not-installed / paused card.
      private function hz51ModBanner(b:Sprite, g:*, y:Number, x0:Number, boxW:Number, T:Object, r:Object, sel:Boolean, idx:int) : Number
      {
         var mod:String = r != null && r.mod != undefined ? String(r.mod) : "";
         var live:* = this.hz30Mod != null ? this.hz30Mod[mod] : 0;
         if(mod == "msglog") { live = this.hzMsglogModule(); }
         if(mod == "font") { live = this.hz30FontAvail() ? 1 : 0; }
         if(mod == "core") { live = 1; }
         var kind:String = r != null && r.st != undefined ? String(r.st) : (live === 1 ? "on" : "off");
         var on:Boolean = kind == "on";
         var paused:Boolean = kind == "paused";
         var acc:uint = uint(T.acc);
         var warn:uint = 0xE8B84A;
         var body:String = r != null && r.body != undefined ? String(r.body) : "";
         var h:Number = body.length > 0 ? 88 : 40;
         var y0:Number = Math.round(y);
         var w:Number = Math.max(80, boxW);
         var edge:uint = paused ? warn : (on ? acc : uint(T.line));
         g.beginFill(uint(T.tile),Number(T.tia)); g.drawRoundRect(x0,y0,w,h,HZ51_BOX_R,HZ51_BOX_R); g.endFill();
         if(on) { g.beginFill(acc,0.08); g.drawRoundRect(x0,y0,w,h,HZ51_BOX_R,HZ51_BOX_R); g.endFill(); }
         if(paused) { g.beginFill(warn,0.08); g.drawRoundRect(x0,y0,w,h,HZ51_BOX_R,HZ51_BOX_R); g.endFill(); }
         if(sel || this.hzSetHover == "row" + idx) { g.beginFill(acc,sel ? 0.10 : 0.05); g.drawRoundRect(x0,y0,w,h,HZ51_BOX_R,HZ51_BOX_R); g.endFill(); }
         this.hz34Ring(b,x0,y0,w,h,HZ51_BOX_R,edge,on || paused ? 0.70 : 0.28,1);
         var ccx:Number = x0 + 20;
         var ccy:Number = y0 + 20;
         g.beginFill(on ? acc : (paused ? warn : uint(T.line)),on ? 0.16 : 0.1); g.drawCircle(ccx,ccy,10); g.endFill();
         if(on) { this.hz30Check(g,ccx,ccy,9,acc); }
         else if(paused) { this.hz51T(b,"!",ccx,ccy - 7,16,11,"bd",warn,0,"center"); }
         else { this.hz30Lock(g,ccx,ccy + 1,10,uint(T.mut),1,uint(T.fill)); }
         var names:Object = {"scanner":"SCANNER MODULE","comms":"COMMS MODULE","comms_dialogue":"COMMS DIALOGUE","quickmenu":"QUICK MENU MODULE","scope":"SCOPE MODULE","font":"HORIZON FONT","core":"CORE HUD","msglog":"NOTIFICATIONS MODULE"};
         var title:String = this.hzLt(names[mod] != undefined ? String(names[mod]) : (mod.toUpperCase() + " MODULE"));
         var stx:String = this.hzLt(on ? "INSTALLED" : (paused ? "PAUSED - CONFLICT" : (live !== 0 && live !== 1 && kind != "off" ? "CHECKING..." : "NOT INSTALLED")));
         this.hz51T(b,this.hzLt("MODULE"),x0 + 38,y0 + 6,70,8,"sb",uint(T.mut),1.2);
         this.hz51T(b,title,x0 + 38,y0 + 18,Math.max(80,w * 0.55),11,"bd",uint(T.txt),1.4);
         this.hz51T(b,stx,x0 + w - 16,y0 + 16,150,11,"sb",paused ? warn : (on ? acc : uint(T.lab)),1.2,"right");
         if(body.length > 0)
         {
            var bt:TextField = this.hz51T(b,body,x0 + 16,y0 + 40,w - 32,10,"rg",uint(T.lab),0.1);
            bt.wordWrap = true; bt.multiline = true; bt.width = w - 32;
            this.hzMsglogWrap(bt,w - 32,40);
         }
         if(idx >= 0) { this.hzSetHits.push({"id":"row" + idx,"x":x0,"y":y0,"w":w,"h":h}); }
         return h;
      }
      // Purpose: 12px round (i) disc with a centered letter, not a square stroke.
      // hz51Stroke is four 1px bars (the teal-wedge fix) and boxed the old disc
      // at 1080p and 1440p. Fill is a 16-gon; the ring is hz34Ring (quarter
      // curves). The 'i' is a pixel-fitted TextField so it stays centered.
      private function hz51InfoIcon(b:Sprite, g:*, cx:Number, cy:Number, acc:uint, T:Object, on:Boolean, i:int) : void
      {
         var r:Number = HZ51_INFO_R;
         cx = Math.round(cx);
         cy = Math.round(cy);
         this.hz51Disk(g,cx,cy,r,acc,on ? 0.32 : 0.14);
         this.hz34Ring(b,cx - r,cy - r,r * 2,r * 2,r,acc,on ? 1 : 0.7,1);
         this.hz51T(b,"i",cx,cy - r + 2,r * 2,8,"bd",on ? uint(T.txt) : acc,0,"center");
         this.hzSetHits.push({"id":"inf" + i,"x":cx - 10,"y":cy - 10,"w":20,"h":20});
      }
