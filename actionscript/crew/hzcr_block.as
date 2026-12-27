      // ===================== Horizon UI Crew Roster (0.45.0 Phase 1.1) =====================
      // Spliced into vanilla ShipCrewMenu (shipcrewmenu.swf / _lrg, game 1.16.244).
      // Vanilla providers, OpenAssignMenu, ViewedItem, and SkillPatches stay.
      // PreviewSceneRect_mc stays registered and hidden. No 3D placement or frame work.
      // Horizon draws Name / Assignment / Skills, a collapsible detail panel, and search.
      // Assign / Unassign open ShipCrewAssignMenu. No ENTER_FRAME, poll, or UI-thread file I/O.
      private static const HZCR_LRG:Boolean = __HZCR_LRG__;
      private static const HZCR_BUILD:String = "0.45.0";
      private var hzcrOn:Boolean = false;
      private var hzcrRoot:Sprite = null;
      private var hzcrChrome:Sprite = null;
      private var hzcrListHost:Sprite = null;
      private var hzcrDetailHost:Sprite = null;
      private var hzcrCrew:Array = null;
      private var hzcrView:Array = null;
      private var hzcrHay:Array = null;
      private var hzcrDest:Array = null;
      private var hzcrSnap:Object = null;
      private var hzcrL10n:Object = null;
      private var hzcrSel:int = 0;
      private var hzcrSelHandle:uint = 0;
      private var hzcrScroll:int = 0;
      private var hzcrQuery:String = "";
      private var hzcrSearchOn:Boolean = false;
      private var hzcrMode:int = 0;
      private var hzcrFilt:int = 0;
      private var hzcrSort:int = 0;
      private var hzcrDetailOn:Boolean = true;
      private var hzcrDetailW:Number = 520;
      private var hzcrDrag:Boolean = false;
      private var hzcrCols:Object = null;
      private var hzcrAccent:uint = 0xC5CDDA;
      private var hzcrCard:uint = 0x0B1218;
      private var hzcrCardA:Number = 0.92;
      private var hzcrFont:String = "$MAIN_Font";
      private var hzcrFontPushed:String = "";
      private var hzcrStyleReady:Boolean = false;
      private var hzcrRowsVis:int = 10;
      private var hzcrViewed:uint = 0;
      private var hzcrSX:Number = 0;
      private var hzcrSY:Number = 0;
      private var hzcrSW:Number = 1920;
      private var hzcrSH:Number = 1080;
      private var hzcrHasCurrent:Boolean = false;
      private var hzcrProf:String = "";
      private var hzcrOpenMs:int = 0;

      // Purpose: Horizon chrome lookup. DLL table wins; otherwise the baked English fallback.
      private function hzcrT(k:String, fb:String) : String
      {
         if(this.hzcrL10n != null)
         {
            var v:* = this.hzcrL10n["crew." + k];
            if(v != null && String(v).length > 0) { return String(v); }
         }
         return fb;
      }

      private function hzcrL10nUnesc(s:String) : String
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

      // Purpose: public DLL entry. Parse the cached l10n table once per push.
      public function hzcrSetL10n(s:String) : void
      {
         this.hzcrL10n = {};
         if(s == null || s.length == 0) { return; }
         var lines:Array = String(s).split("\n");
         if(lines.length == 0 || String(lines[0]).indexOf("#l10n1") != 0) { return; }
         var i:int = 1;
         while(i < lines.length)
         {
            var line:String = String(lines[i]);
            if(line.length > 0 && line.charAt(line.length - 1) == "\r") { line = line.substr(0, line.length - 1); }
            var tab:int = line.indexOf("\t");
            if(tab > 0) { this.hzcrL10n[line.substring(0, tab)] = this.hzcrL10nUnesc(line.substring(tab + 1)); }
            i++;
         }
         if(this.hzcrOn) { this.hzcrDraw(); }
      }

      // Purpose: public DLL entry. Style already in memory: accent|card|opacity|fontFace.
      // A valid payload replaces the pre-style neutral. No cyan fallback after this call.
      public function hzcrSetStyle(s:String) : void
      {
         if(s == null || s.length == 0) { return; }
         var p:Array = s.split("|");
         if(p.length > 0 && String(p[0]).length > 0) { this.hzcrAccent = uint(parseInt(String(p[0]), 16)); }
         if(p.length > 1 && String(p[1]).length > 0) { this.hzcrCard = uint(parseInt(String(p[1]), 16)); }
         if(p.length > 2)
         {
            var op:Number = Number(p[2]);
            if(op >= 20 && op <= 100) { this.hzcrCardA = op / 100; }
         }
         if(p.length > 3 && String(p[3]).length > 0)
         {
            this.hzcrFontPushed = String(p[3]) == "02" ? "$MAIN_Font" : String(p[3]);
            this.hzcrFont = this.hzcrFontPushed;
         }
         this.hzcrStyleReady = true;
         if(this.hzcrOn) { this.hzcrDraw(); }
      }

      // Purpose: public DLL entry. Fail-safe snapshot. Destinations stay omitted.
      public function hzcrSnapshot(s:String) : void
      {
         this.hzcrSnap = {"safeDest":0,"follower":0};
         if(s != null && s.length > 0)
         {
            var lines:Array = String(s).split("\n");
            if(lines.length == 0 || String(lines[0]).indexOf("#crew1") != 0) { return; }
            var i:int = 0;
            while(i < lines.length)
            {
               var line:String = String(lines[i]);
               var tab:int = line.indexOf("\t");
               if(tab > 0) { this.hzcrSnap[line.substring(0, tab)] = line.substring(tab + 1); }
               i++;
            }
         }
      }

      // Purpose: last open/select/search/filter/scroll/view timings for the DLL log.
      public function hzcrProfile() : String
      {
         return this.hzcrProf;
      }

      public function hzcrSearchCapture() : Boolean
      {
         return this.hzcrOn && this.hzcrSearchOn;
      }

      // Purpose: Alt-Tab / focus loss leaves typing mode and keeps the query.
      public function hzcrSearchRelease() : void
      {
         if(this.hzcrSearchOn) { this.hzcrSearchOff(false); }
      }

      // Purpose: leave typing mode. Esc / Back clear the query. Click-outside does not.
      private function hzcrSearchOff(clearQuery:Boolean) : void
      {
         if(clearQuery) { this.hzcrQuery = ""; }
         this.hzcrSearchOn = false;
         this.hzcrApply();
         this.hzcrPaintList();
         this.hzcrPaintSearch();
      }

      // Purpose: typed search keys from the same QueueKey path F11 uses.
      public function hzcrSearchKey(code:String) : void
      {
         if(!this.hzcrOn || !this.hzcrSearchOn || code == null) { return; }
         var t0:int = getTimer();
         if(code == "cancel" || code == "tabnext" || code == "tabprev")
         {
            this.hzcrSearchOff(true);
            this.hzcrNote("search", t0);
            return;
         }
         if(code == "bksp")
         {
            if(this.hzcrQuery.length > 0)
            {
               this.hzcrQuery = this.hzcrQuery.substr(0, this.hzcrQuery.length - 1);
               this.hzcrApply();
               this.hzcrPaintList();
               this.hzcrPaintSearch();
            }
            this.hzcrNote("search", t0);
            return;
         }
         if(code.indexOf("bind:") == 0) { return; }
         if(code.indexOf("ch:") == 0 && code.length == 4)
         {
            this.hzcrQuery += code.charAt(3);
            this.hzcrApply();
            this.hzcrPaintList();
            this.hzcrPaintSearch();
            this.hzcrNote("search", t0);
         }
      }

      private function hzcrNote(kind:String, t0:int) : void
      {
         var dt:int = getTimer() - t0;
         this.hzcrProf = kind + "=" + String(dt) + "ms open=" + String(this.hzcrOpenMs) + "ms rows=" + String(this.hzcrView != null ? this.hzcrView.length : 0);
      }

      // Purpose: start the Horizon look once the vanilla menu is on stage.
      private function hzcrBoot() : void
      {
         if(this.hzcrOn) { return; }
         var t0:int = getTimer();
         this.hzcrOn = true;
         this.hzcrCols = {"name":true,"assign":true,"skills":true};
         this.hzcrPickFont();
         this.hzcrHideVanilla();
         this.hzcrRoot = new Sprite();
         this.hzcrRoot.name = "HorizonCrew_mc";
         this.hzcrChrome = new Sprite();
         this.hzcrListHost = new Sprite();
         this.hzcrDetailHost = new Sprite();
         this.hzcrRoot.addChild(this.hzcrChrome);
         this.hzcrRoot.addChild(this.hzcrListHost);
         this.hzcrRoot.addChild(this.hzcrDetailHost);
         addChild(this.hzcrRoot);
         try { BSUIDataManager.Subscribe("ShipCrewAssignData", this.hzcrOnAssignData); } catch(eSub:Error) { }
         if(stage)
         {
            stage.addEventListener(KeyboardEvent.KEY_DOWN, this.hzcrOnKey);
            stage.addEventListener(MouseEvent.MOUSE_WHEEL, this.hzcrOnWheel);
            stage.addEventListener(MouseEvent.MOUSE_MOVE, this.hzcrOnMove);
            stage.addEventListener(MouseEvent.MOUSE_UP, this.hzcrOnUp);
            stage.addEventListener(MouseEvent.MOUSE_DOWN, this.hzcrOnStageDown);
         }
         addEventListener(Event.REMOVED_FROM_STAGE, this.hzcrOnGone);
         if(this.CrewData != null) { this.hzcrTakeCrew(this.CrewData); }
         this.hzcrDraw();
         this.hzcrOpenMs = getTimer() - t0;
         this.hzcrNote("open", t0);
      }

      private function hzcrFontProbe(n:String) : Boolean
      {
         try
         {
            var t:TextField = new TextField();
            t.embedFonts = true;
            var f:TextFormat = new TextFormat(n, 20, 0xFFFFFF);
            t.defaultTextFormat = f;
            t.text = "WW";
            t.setTextFormat(f);
            var ok:Boolean = t.textWidth > 8 && t.textHeight > 4;
            if(ok)
            {
               var b:TextField = new TextField();
               b.embedFonts = true;
               var bf:TextFormat = new TextFormat("$Horizon_NoSuchFace_x", 20, 0xFFFFFF);
               b.defaultTextFormat = bf;
               b.text = "WW";
               b.setTextFormat(bf);
               if(Math.abs(t.textWidth - b.textWidth) < 0.5 && Math.abs(t.textHeight - b.textHeight) < 0.5) { ok = false; }
            }
            return ok;
         }
         catch(eProbe:Error) { return false; }
      }

      private function hzcrPickFont() : void
      {
         if(this.hzcrFontPushed.length > 0) { this.hzcrFont = this.hzcrFontPushed; return; }
         this.hzcrFont = "$MAIN_Font";
         if(this.hzcrFontProbe("$Horizon_Font")) { this.hzcrFont = "$Horizon_Font"; }
      }

      // Purpose: hide every vanilla child, including the left CREW ROSTER chrome.
      // PreviewSceneRect_mc stays in the tree and hidden so its 3D rect is not shown.
      private function hzcrHideVanilla() : void
      {
         var i:int = 0;
         while(i < this.numChildren)
         {
            var ch:* = this.getChildAt(i);
            if(ch != null && ch != this.hzcrRoot) { ch.visible = false; }
            i++;
         }
         if(this.PreviewSceneRect_mc)
         {
            this.PreviewSceneRect_mc.visible = false;
         }
      }

      // Purpose: map the live stage into this menu's local space so 16:9 and 21:9 both cover.
      private function hzcrMeasure() : void
      {
         this.hzcrSX = 0;
         this.hzcrSY = 0;
         this.hzcrSW = 1920;
         this.hzcrSH = 1080;
         if(stage == null) { return; }
         try
         {
            var tl:Point = this.globalToLocal(new Point(0, 0));
            var br:Point = this.globalToLocal(new Point(stage.stageWidth, stage.stageHeight));
            var w:Number = br.x - tl.x;
            var h:Number = br.y - tl.y;
            if(w >= 640 && h >= 360)
            {
               this.hzcrSX = tl.x;
               this.hzcrSY = tl.y;
               this.hzcrSW = w;
               this.hzcrSH = h;
            }
         }
         catch(eFit:Error) { }
      }

      private function hzcrOnGone(e:Event) : void { this.hzcrDrop(); }

      // Purpose: drop listeners and indexes when the menu closes.
      private function hzcrDrop() : void
      {
         this.hzcrCrew = null;
         this.hzcrView = null;
         this.hzcrHay = null;
         this.hzcrDest = null;
         this.hzcrQuery = "";
         this.hzcrSearchOn = false;
         this.hzcrDrag = false;
         if(stage)
         {
            stage.removeEventListener(KeyboardEvent.KEY_DOWN, this.hzcrOnKey);
            stage.removeEventListener(MouseEvent.MOUSE_WHEEL, this.hzcrOnWheel);
            stage.removeEventListener(MouseEvent.MOUSE_MOVE, this.hzcrOnMove);
            stage.removeEventListener(MouseEvent.MOUSE_UP, this.hzcrOnUp);
            stage.removeEventListener(MouseEvent.MOUSE_DOWN, this.hzcrOnStageDown);
         }
         removeEventListener(Event.REMOVED_FROM_STAGE, this.hzcrOnGone);
         if(this.hzcrRoot && this.hzcrRoot.parent) { this.hzcrRoot.parent.removeChild(this.hzcrRoot); }
         this.hzcrRoot = null;
         this.hzcrChrome = null;
         this.hzcrListHost = null;
         this.hzcrDetailHost = null;
         this.hzcrOn = false;
      }

      private function hzcrOnAssignData(param1:FromClientDataEvent) : void
      {
         this.hzcrDest = [];
         try
         {
            var data:Object = param1 != null ? param1.data : null;
            var cats:Array = data != null ? data.AssignmentCategoryA as Array : null;
            if(cats != null)
            {
               var c:int = 0;
               while(c < cats.length)
               {
                  var cat:Object = cats[c];
                  var rows:Array = cat != null ? (cat.AssignmentInfoA as Array) : null;
                  if(rows != null)
                  {
                     var r:int = 0;
                     while(r < rows.length)
                     {
                        if(rows[r] != null) { this.hzcrDest.push(rows[r]); }
                        r++;
                     }
                  }
                  c++;
               }
            }
         }
         catch(eDest:Error) { this.hzcrDest = []; }
         if(this.hzcrOn) { this.hzcrPaintDetail(); }
      }

      private function hzcrTakeCrew(data:Object) : void
      {
         this.hzcrCrew = [];
         this.hzcrHasCurrent = false;
         var src:Array = data != null ? data.CrewInfoA as Array : null;
         if(src != null)
         {
            var i:int = 0;
            while(i < src.length)
            {
               if(src[i] != null)
               {
                  this.hzcrCrew.push(src[i]);
                  if(src[i].bCurrent !== undefined && src[i].bCurrent !== null) { this.hzcrHasCurrent = true; }
               }
               i++;
            }
         }
         this.hzcrRebuildHay();
         this.hzcrApply();
         if(this.hzcrOn) { this.hzcrPaintList(); this.hzcrPaintDetail(); }
      }

      private function hzcrRebuildHay() : void
      {
         this.hzcrHay = [];
         if(this.hzcrCrew == null) { return; }
         var i:int = 0;
         while(i < this.hzcrCrew.length)
         {
            var c:Object = this.hzcrCrew[i];
            var hay:String = String(c.sName != null ? c.sName : "") + " " + String(c.sAssignment != null ? c.sAssignment : "");
            hay += " " + String(c.sFallbackLocationName != null ? c.sFallbackLocationName : "");
            hay += " " + String(c.sParentStarName != null ? c.sParentStarName : "");
            if(c.aSkills != null)
            {
               var s:int = 0;
               while(s < c.aSkills.length)
               {
                  if(c.aSkills[s] != null) { hay += " " + String(c.aSkills[s].sName != null ? c.aSkills[s].sName : ""); }
                  s++;
               }
            }
            this.hzcrHay.push(hay.toLowerCase());
            i++;
         }
      }

      // Purpose: match native roster tabs. Current Outpost uses bCurrent when the payload has it.
      // Vanilla Current Outpost ignores CurrentOnly, so a payload without bCurrent keeps every outpost row.
      private function hzcrFiltOk(c:Object) : Boolean
      {
         if(c == null) { return false; }
         var t:int = int(c.uAssignmentType);
         if(this.hzcrFilt == 1) { return t == ShipCrewUtils.ASSIGNMENT_TYPE_SHIP; }
         if(this.hzcrFilt == 2)
         {
            if(t != ShipCrewUtils.ASSIGNMENT_TYPE_OUTPOST) { return false; }
            if(!this.hzcrHasCurrent) { return true; }
            return Boolean(c.bCurrent);
         }
         if(this.hzcrFilt == 3) { return t == ShipCrewUtils.ASSIGNMENT_TYPE_OUTPOST; }
         if(this.hzcrFilt == 4) { return t == ShipCrewUtils.ASSIGNMENT_TYPE_UNASSIGNED; }
         return true;
      }

      private function hzcrSearchOk(idx:int) : Boolean
      {
         if(this.hzcrQuery.length == 0) { return true; }
         if(this.hzcrHay == null || idx < 0 || idx >= this.hzcrHay.length) { return false; }
         return String(this.hzcrHay[idx]).indexOf(this.hzcrQuery.toLowerCase()) >= 0;
      }

      // Purpose: rebuild the visible index and keep the selected crew when that row is still shown.
      private function hzcrApply() : void
      {
         var keep:uint = this.hzcrSelHandle;
         this.hzcrView = [];
         if(this.hzcrCrew == null) { return; }
         var picked:Array = [];
         var i:int = 0;
         while(i < this.hzcrCrew.length)
         {
            if(this.hzcrFiltOk(this.hzcrCrew[i]) && this.hzcrSearchOk(i)) { picked.push({"c":this.hzcrCrew[i],"i":i}); }
            i++;
         }
         var self:ShipCrewMenu = this;
         picked.sort(function(a:Object, b:Object):Number { return self.hzcrCmp(a, b); });
         if(this.hzcrMode == 1) { this.hzcrView = this.hzcrGroup(picked); }
         else if(this.hzcrMode == 2) { this.hzcrView = this.hzcrMatrix(picked); }
         else
         {
            i = 0;
            while(i < picked.length)
            {
               this.hzcrView.push({"kind":"c","c":picked[i].c});
               i++;
            }
         }
         var found:int = -1;
         if(keep != 0)
         {
            i = 0;
            while(i < this.hzcrView.length)
            {
               if(this.hzcrView[i].kind == "c" && this.hzcrView[i].c != null && uint(this.hzcrView[i].c.uHandle) == keep)
               {
                  found = i;
                  break;
               }
               i++;
            }
         }
         if(found >= 0) { this.hzcrSel = found; }
         else
         {
            if(this.hzcrSel >= this.hzcrView.length) { this.hzcrSel = this.hzcrView.length > 0 ? this.hzcrView.length - 1 : 0; }
            this.hzcrSel = this.hzcrSkipHead(this.hzcrSel, 1);
         }
         var sel:Object = this.hzcrSelected();
         this.hzcrSelHandle = sel != null && sel.uHandle != null ? uint(sel.uHandle) : 0;
         if(this.hzcrScroll > this.hzcrSel) { this.hzcrScroll = this.hzcrSel; }
         if(this.hzcrSel >= this.hzcrScroll + this.hzcrRowsVis) { this.hzcrScroll = this.hzcrSel - this.hzcrRowsVis + 1; }
         if(this.hzcrScroll < 0) { this.hzcrScroll = 0; }
      }

      private function hzcrCmp(a:Object, b:Object) : Number
      {
         var an:String = String(a.c.sName != null ? a.c.sName : "").toLowerCase();
         var bn:String = String(b.c.sName != null ? b.c.sName : "").toLowerCase();
         if(this.hzcrSort == 1)
         {
            var aa:String = String(a.c.sAssignment != null ? a.c.sAssignment : "").toLowerCase();
            var ba:String = String(b.c.sAssignment != null ? b.c.sAssignment : "").toLowerCase();
            if(aa < ba) { return -1; }
            if(aa > ba) { return 1; }
         }
         if(an < bn) { return -1; }
         if(an > bn) { return 1; }
         return 0;
      }

      private function hzcrGroup(picked:Array) : Array
      {
         var groups:Object = {};
         var order:Array = [];
         var i:int = 0;
         while(i < picked.length)
         {
            var c:Object = picked[i].c;
            var key:String = String(c.sAssignment != null && String(c.sAssignment).length > 0 ? c.sAssignment : this.hzcrT("unassigned", "UNASSIGNED"));
            if(groups[key] == null) { groups[key] = []; order.push(key); }
            groups[key].push(c);
            i++;
         }
         var out:Array = [];
         i = 0;
         while(i < order.length)
         {
            var g:String = String(order[i]);
            out.push({"kind":"h","title":g,"count":groups[g].length,"cap":this.hzcrCapFor(g)});
            var r:int = 0;
            while(r < groups[g].length)
            {
               out.push({"kind":"c","c":groups[g][r]});
               r++;
            }
            i++;
         }
         return out;
      }

      private function hzcrCapFor(name:String) : String
      {
         if(this.hzcrDest == null || this.hzcrDest.length == 0) { return ""; }
         var i:int = 0;
         while(i < this.hzcrDest.length)
         {
            var d:Object = this.hzcrDest[i];
            if(d != null && String(d.sName) == name)
            {
               if(d.uOccupiedCrewSlots === undefined || d.uAvailableCrewSlots === undefined) { return ""; }
               return String(d.uOccupiedCrewSlots) + "/" + String(d.uTotalCrewSlots != null ? d.uTotalCrewSlots : "?") + "  " + this.hzcrT("free", "FREE") + " " + String(d.uAvailableCrewSlots);
            }
            i++;
         }
         return "";
      }

      private function hzcrMatrix(picked:Array) : Array
      {
         var names:Object = {};
         var order:Array = [];
         var i:int = 0;
         while(i < picked.length)
         {
            var c:Object = picked[i].c;
            if(c.aSkills != null)
            {
               var s:int = 0;
               while(s < c.aSkills.length)
               {
                  var sk:Object = c.aSkills[s];
                  var nm:String = sk != null && sk.sName != null ? String(sk.sName) : "";
                  if(nm.length > 0 && names[nm] == null) { names[nm] = []; order.push(nm); }
                  if(nm.length > 0) { names[nm].push({"c":c,"sk":sk}); }
                  s++;
               }
            }
            i++;
         }
         order.sort();
         var out:Array = [];
         i = 0;
         while(i < order.length)
         {
            var key:String = String(order[i]);
            out.push({"kind":"h","title":key,"count":names[key].length,"cap":""});
            var r:int = 0;
            while(r < names[key].length)
            {
               out.push({"kind":"c","c":names[key][r].c,"sk":names[key][r].sk});
               r++;
            }
            i++;
         }
         return out;
      }

      private function hzcrSkipHead(idx:int, dir:int) : int
      {
         if(this.hzcrView == null || this.hzcrView.length == 0) { return 0; }
         var n:int = this.hzcrView.length;
         var i:int = idx;
         var guard:int = 0;
         while(guard < n)
         {
            if(i < 0) { i = n - 1; }
            if(i >= n) { i = 0; }
            if(this.hzcrView[i].kind == "c") { return i; }
            i += dir;
            guard++;
         }
         return 0;
      }

      private function hzcrSelected() : Object
      {
         if(this.hzcrView == null || this.hzcrSel < 0 || this.hzcrSel >= this.hzcrView.length) { return null; }
         if(this.hzcrView[this.hzcrSel].kind != "c") { return null; }
         return this.hzcrView[this.hzcrSel].c;
      }

      // Purpose: native CrewListEntry treats type 0 and type 1 as Crew. 2 is Elite, 3 is Companion.
      private function hzcrTypeName(c:Object) : String
      {
         var t:int = c != null ? int(c.uType) : 0;
         if(t == ShipCrewUtils.CREW_TYPE_COMPANION) { return this.hzcrT("companion", "COMPANION"); }
         if(t == ShipCrewUtils.CREW_TYPE_ELITE) { return this.hzcrT("elite", "ELITE"); }
         if(t == ShipCrewUtils.CREW_TYPE_CREW || t == ShipCrewUtils.CREW_TYPE_NONE) { return this.hzcrT("crew", "CREW"); }
         return this.hzcrT("unknown", "UNKNOWN");
      }

      private function hzcrTypeFrame(c:Object) : String
      {
         var t:int = c != null ? int(c.uType) : 0;
         if(t == ShipCrewUtils.CREW_TYPE_COMPANION) { return "Companion"; }
         if(t == ShipCrewUtils.CREW_TYPE_ELITE) { return "EliteCrew"; }
         return "Crew";
      }

      // Purpose: vanilla badge rule. A skill is active when its assignment type matches the crew assignment.
      private function hzcrSkillActive(c:Object, sk:Object) : Boolean
      {
         if(c == null || sk == null) { return false; }
         return int(c.uAssignmentType) == int(sk.uAssignmentType);
      }

      private function hzcrLoc(c:Object) : String
      {
         if(c == null) { return ""; }
         var a:String = String(c.sFallbackLocationName != null ? c.sFallbackLocationName : "");
         var b:String = String(c.sParentStarName != null ? c.sParentStarName : "");
         if(a.length > 0 && b.length > 0) { return a + " / " + b; }
         return a.length > 0 ? a : b;
      }

      private function hzcrProcess(ev:String, down:Boolean) : Boolean
      {
         if(!this.hzcrOn) { return false; }
         if(this.hzcrSearchOn)
         {
            if(down && (ev == "Cancel" || ev == "Back")) { this.hzcrSearchOff(true); }
            return true;
         }
         if(!down) { return false; }
         if(ev == "Cancel") { this.onBack(); return true; }
         if(ev == "Accept") { this.hzcrAssign(true); return true; }
         if(ev == "XButton") { this.hzcrAssign(false); return true; }
         if(ev == "R3") { this.hzcrSort = (this.hzcrSort + 1) % 2; this.hzcrApply(); this.hzcrPaintList(); return true; }
         if(ev == "YButton")
         {
            var t0:int = getTimer();
            this.hzcrMode = (this.hzcrMode + 1) % 3;
            this.hzcrApply();
            this.hzcrDraw();
            this.hzcrNote("view", t0);
            return true;
         }
         if(ev == "LShoulder" || ev == "Left") { this.hzcrSetFilt((this.hzcrFilt + 4) % 5); return true; }
         if(ev == "RShoulder" || ev == "Right") { this.hzcrSetFilt((this.hzcrFilt + 1) % 5); return true; }
         if(ev == "Up" || ev == "Forward") { this.hzcrMove(-1); return true; }
         if(ev == "Down" || ev == "Back") { this.hzcrMove(1); return true; }
         return false;
      }

      private function hzcrSetFilt(next:int) : void
      {
         var t0:int = getTimer();
         this.hzcrFilt = next;
         this.hzcrApply();
         this.hzcrDraw();
         this.hzcrNote("filter", t0);
      }

      private function hzcrOnKey(e:KeyboardEvent) : void
      {
         if(!this.hzcrOn) { return; }
         if(e.keyCode == 191 || e.charCode == 47)
         {
            this.hzcrSearchOn = true;
            this.hzcrPaintSearch();
            return;
         }
         if(!this.hzcrSearchOn) { return; }
         if(e.keyCode == Keyboard.BACKSPACE)
         {
            if(this.hzcrQuery.length > 0)
            {
               this.hzcrQuery = this.hzcrQuery.substr(0, this.hzcrQuery.length - 1);
               this.hzcrApply();
               this.hzcrPaintList();
               this.hzcrPaintSearch();
            }
            return;
         }
         if(e.keyCode == Keyboard.ESCAPE)
         {
            this.hzcrSearchOff(true);
            return;
         }
         if(e.charCode >= 32 && e.charCode != 47)
         {
            this.hzcrQuery += String.fromCharCode(e.charCode);
            this.hzcrApply();
            this.hzcrPaintList();
            this.hzcrPaintSearch();
         }
      }

      // Purpose: a click outside the search box leaves typing mode. Hover never starts it.
      private function hzcrOnStageDown(e:MouseEvent) : void
      {
         if(!this.hzcrOn || !this.hzcrSearchOn) { return; }
         var t:* = e.target;
         while(t)
         {
            if(String(t.name) == "hzcrSearchBox") { return; }
            t = t.parent;
         }
         this.hzcrSearchOff(false);
      }

      private function hzcrOnWheel(e:MouseEvent) : void
      {
         if(!this.hzcrOn) { return; }
         var t0:int = getTimer();
         this.hzcrScroll += e.delta > 0 ? -1 : 1;
         if(this.hzcrScroll < 0) { this.hzcrScroll = 0; }
         var maxS:int = this.hzcrView != null ? this.hzcrView.length - this.hzcrRowsVis : 0;
         if(maxS < 0) { maxS = 0; }
         if(this.hzcrScroll > maxS) { this.hzcrScroll = maxS; }
         this.hzcrPaintList();
         this.hzcrNote("scroll", t0);
      }

      private function hzcrOnMove(e:MouseEvent) : void
      {
         if(!this.hzcrOn || !this.hzcrDrag || this.hzcrRoot == null) { return; }
         var w:Number = this.hzcrSW - this.hzcrRoot.mouseX - 28;
         if(w < 320) { w = 320; }
         if(w > this.hzcrSW * 0.48) { w = this.hzcrSW * 0.48; }
         this.hzcrDetailW = w;
      }

      private function hzcrOnUp(e:MouseEvent) : void
      {
         if(!this.hzcrDrag) { return; }
         this.hzcrDrag = false;
         this.hzcrDraw();
      }

      private function hzcrMove(dir:int) : void
      {
         if(this.hzcrView == null || this.hzcrView.length == 0) { return; }
         var t0:int = getTimer();
         this.hzcrSel = this.hzcrSkipHead(this.hzcrSel + dir, dir);
         var sel:Object = this.hzcrSelected();
         this.hzcrSelHandle = sel != null && sel.uHandle != null ? uint(sel.uHandle) : 0;
         if(this.hzcrSel < this.hzcrScroll) { this.hzcrScroll = this.hzcrSel; }
         if(this.hzcrSel >= this.hzcrScroll + this.hzcrRowsVis) { this.hzcrScroll = this.hzcrSel - this.hzcrRowsVis + 1; }
         this.hzcrMarkViewed();
         this.hzcrPaintList();
         this.hzcrPaintDetail();
         this.hzcrNote("select", t0);
      }

      // Purpose: clear the native NEW flag. Does not move or refresh the 3D preview.
      private function hzcrMarkViewed() : void
      {
         var c:Object = this.hzcrSelected();
         if(c == null || c.uHandle == null) { return; }
         var h:uint = uint(c.uHandle);
         if(h == this.hzcrViewed) { return; }
         this.hzcrViewed = h;
         if(Boolean(c.bNew))
         {
            BSUIDataManager.dispatchEvent(new CustomEvent(ShipCrewMenu_ViewedItem, {"uHandle":h}));
         }
      }

      // Purpose: open the native assign popup. Never assign from a Horizon snapshot.
      private function hzcrAssign(assign:Boolean) : void
      {
         var c:Object = this.hzcrSelected();
         if(c == null || Boolean(c.bReassignDisabled)) { return; }
         if(!assign && int(c.uAssignmentType) == ShipCrewUtils.ASSIGNMENT_TYPE_UNASSIGNED) { return; }
         BSUIDataManager.dispatchEvent(new CustomEvent(ShipCrewMenu_OpenAssignMenu, {
            "uHandle":c.uHandle,
            "bAssign":assign
         }));
      }

      private function hzcrText(p:Sprite, txt:String, x:Number, y:Number, w:Number, size:int, col:uint, bold:Boolean) : TextField
      {
         var tf:TextField = new TextField();
         var fmt:TextFormat = new TextFormat(this.hzcrFont, size, col, bold, false, false, null, null, "left");
         tf.defaultTextFormat = fmt;
         tf.embedFonts = true;
         tf.selectable = false;
         tf.mouseEnabled = false;
         tf.x = x;
         tf.y = y;
         tf.width = w;
         tf.height = size + 10;
         tf.text = txt;
         tf.setTextFormat(fmt);
         p.addChild(tf);
         return tf;
      }

      private function hzcrBox(p:Sprite, x:Number, y:Number, w:Number, h:Number, fill:uint, fa:Number, line:uint, la:Number) : Sprite
      {
         var s:Sprite = new Sprite();
         s.graphics.lineStyle(1, line, la);
         s.graphics.beginFill(fill, fa);
         s.graphics.drawRoundRect(0, 0, w, h, 8, 8);
         s.graphics.endFill();
         s.x = x;
         s.y = y;
         p.addChild(s);
         return s;
      }

      private function hzcrClear(p:Sprite) : void
      {
         if(p == null) { return; }
         while(p.numChildren > 0) { p.removeChildAt(0); }
         p.graphics.clear();
      }

      // Purpose: load the vanilla SkillClip so SkillPatches art appears, then clamp it in the well.
      private function hzcrSkillWell(p:Sprite, sk:Object, x:Number, y:Number, well:Number) : void
      {
         var box:Sprite = this.hzcrBox(p, x, y, well, well, this.hzcrCard, 0.95, this.hzcrAccent, 0.7);
         box.scrollRect = new Rectangle(0, 0, well, well);
         box.mouseEnabled = false;
         try
         {
            if(sk != null)
            {
               var clip:SkillClip = new SkillClip();
               clip.LoadClip(sk);
               clip.mouseEnabled = false;
               clip.mouseChildren = false;
               box.addChild(clip);
               this.hzcrFitClip(clip, well);
            }
         }
         catch(eWell:Error) { }
      }

      // Purpose: scale a skill or type clip so its bounds stay inside the well.
      private function hzcrFitClip(clip:MovieClip, well:Number) : void
      {
         if(clip == null) { return; }
         var b:Rectangle = clip.getBounds(clip);
         var bw:Number = b.width > 1 ? b.width : 64;
         var bh:Number = b.height > 1 ? b.height : 64;
         var sc:Number = Math.min((well - 4) / bw, (well - 4) / bh);
         if(sc > 1) { sc = 1; }
         clip.scaleX = sc;
         clip.scaleY = sc;
         clip.x = (well - bw * sc) / 2 - b.x * sc;
         clip.y = (well - bh * sc) / 2 - b.y * sc;
      }

      // Purpose: crew-type icon from a CrewListEntry Icon_mc frame, clamped in the detail header.
      private function hzcrTypeIcon(p:Sprite, c:Object, x:Number, y:Number, well:Number) : void
      {
         var box:Sprite = this.hzcrBox(p, x, y, well, well, this.hzcrCard, 0.95, this.hzcrAccent, 0.8);
         box.scrollRect = new Rectangle(0, 0, well, well);
         try
         {
            var entry:CrewListEntry = new CrewListEntry();
            if(entry.Icon_mc != null)
            {
               entry.Icon_mc.gotoAndStop(this.hzcrTypeFrame(c));
               box.addChild(entry.Icon_mc);
               this.hzcrFitClip(entry.Icon_mc, well);
            }
         }
         catch(eIcon:Error)
         {
            this.hzcrText(box, this.hzcrTypeName(c).substr(0, 1), 8, 8, well - 10, 16, this.hzcrAccent, true);
         }
      }

      private function hzcrDraw() : void
      {
         if(!this.hzcrOn || this.hzcrRoot == null) { return; }
         this.hzcrHideVanilla();
         this.hzcrMeasure();
         this.hzcrRoot.x = this.hzcrSX;
         this.hzcrRoot.y = this.hzcrSY;
         this.hzcrRoot.scrollRect = new Rectangle(0, 0, this.hzcrSW, this.hzcrSH);
         this.hzcrPaintChrome();
         this.hzcrPaintList();
         this.hzcrPaintDetail();
      }

      private function hzcrPaintChrome() : void
      {
         this.hzcrClear(this.hzcrChrome);
         var W:Number = this.hzcrSW;
         var H:Number = this.hzcrSH;
         var sc:Number = HZCR_LRG ? 1.07 : 1;
         var m:Number = 28;
         this.hzcrChrome.graphics.beginFill(0x05080C, 1);
         this.hzcrChrome.graphics.drawRect(0, 0, W, H);
         this.hzcrChrome.graphics.endFill();
         this.hzcrText(this.hzcrChrome, this.hzcrT("title", "CREW ROSTER"), m, 16, 520, int(22 * sc), this.hzcrAccent, true);
         this.hzcrText(this.hzcrChrome, this.hzcrT("subtitle", "ROSTER  ·  BOARD  ·  MATRIX"), m, 46, 560, int(13 * sc), 0x8A9BA8, false);

         var modes:Array = [this.hzcrT("viewRoster", "ROSTER"), this.hzcrT("viewBoard", "BOARD"), this.hzcrT("viewMatrix", "MATRIX")];
         var mx:Number = m;
         var i:int = 0;
         while(i < modes.length)
         {
            var mb:Sprite = this.hzcrBox(this.hzcrChrome, mx, 74, 120, 28, this.hzcrMode == i ? this.hzcrAccent : this.hzcrCard, this.hzcrMode == i ? 0.28 : this.hzcrCardA, this.hzcrMode == i ? this.hzcrAccent : 0x2A3A44, 0.9);
            this.hzcrText(mb, String(modes[i]), 10, 5, 100, 12, 0xE8F2F5, this.hzcrMode == i);
            mb.name = "mode" + i;
            mb.addEventListener(MouseEvent.CLICK, this.hzcrClickMode);
            mx += 128;
            i++;
         }

         var filts:Array = [this.hzcrT("filtAll", "ALL"), this.hzcrT("filtShip", "SHIP"), this.hzcrT("filtCurrent", "CURRENT OUTPOST"), this.hzcrT("filtOutpost", "OUTPOST"), this.hzcrT("filtUnassigned", "UNASSIGNED")];
         var fx:Number = m;
         var f:int = 0;
         while(f < filts.length)
         {
            var fw:Number = 28 + String(filts[f]).length * 8;
            var fb:Sprite = this.hzcrBox(this.hzcrChrome, fx, 110, fw, 26, this.hzcrFilt == f ? this.hzcrAccent : this.hzcrCard, this.hzcrFilt == f ? 0.28 : this.hzcrCardA, this.hzcrFilt == f ? this.hzcrAccent : 0x2A3A44, 0.9);
            this.hzcrText(fb, String(filts[f]), 8, 4, fw - 12, 11, 0xE8F2F5, this.hzcrFilt == f);
            fb.name = "filt" + f;
            fb.addEventListener(MouseEvent.CLICK, this.hzcrClickFilt);
            fx += fw + 8;
            f++;
         }
         this.hzcrPaintSearch();
         this.hzcrText(this.hzcrChrome, this.hzcrT("hint", "ASSIGN opens the game popup. BACK closes."), m, H - 32, 900, 12, 0xC5CDDA, false);
      }

      private function hzcrPaintSearch() : void
      {
         if(this.hzcrChrome == null) { return; }
         var old:* = this.hzcrChrome.getChildByName("hzcrSearchBox");
         if(old != null) { this.hzcrChrome.removeChild(old); }
         var search:Sprite = this.hzcrBox(this.hzcrChrome, 28, 146, 460, 32, this.hzcrCard, this.hzcrCardA, this.hzcrSearchOn ? this.hzcrAccent : 0x2A3A44, 0.9);
         search.name = "hzcrSearchBox";
         search.addEventListener(MouseEvent.CLICK, this.hzcrClickSearch);
         var shown:String = this.hzcrQuery.length > 0 ? this.hzcrQuery : this.hzcrT("search", "Search crew, skills, assignments...");
         this.hzcrText(search, shown, 10, 6, 440, 13, this.hzcrQuery.length > 0 ? 0xE8F2F5 : 0x6E828A, false);
      }

      private function hzcrListGeom() : Object
      {
         var detailW:Number = this.hzcrDetailOn ? this.hzcrDetailW : 48;
         var leftW:Number = this.hzcrSW - detailW - 72;
         if(leftW < 420) { leftW = 420; }
         var top:Number = 190;
         var listH:Number = this.hzcrSH - top - 48;
         return {"detailW":detailW,"leftW":leftW,"top":top,"listH":listH,"rightX":this.hzcrSW - detailW - 28};
      }

      private function hzcrPaintList() : void
      {
         if(this.hzcrListHost == null) { return; }
         this.hzcrClear(this.hzcrListHost);
         var g:Object = this.hzcrListGeom();
         var left:Sprite = this.hzcrBox(this.hzcrListHost, 28, Number(g.top), Number(g.leftW), Number(g.listH), this.hzcrCard, this.hzcrCardA, 0x2A3A44, 0.85);
         left.scrollRect = new Rectangle(0, 0, Number(g.leftW), Number(g.listH));
         var nameW:Number = Number(g.leftW) * 0.28;
         var asgW:Number = Number(g.leftW) * 0.24;
         this.hzcrText(left, this.hzcrT("colName", "NAME"), 16, 8, nameW, 11, 0x8A9BA8, true);
         this.hzcrText(left, this.hzcrT("colAssign", "ASSIGNMENT"), 16 + nameW, 8, asgW, 11, 0x8A9BA8, true);
         this.hzcrText(left, this.hzcrT("colSkills", "SKILLS"), 16 + nameW + asgW, 8, Number(g.leftW) - nameW - asgW - 28, 11, 0x8A9BA8, true);
         if(this.hzcrView == null || this.hzcrView.length == 0)
         {
            this.hzcrText(left, this.hzcrT("noCrew", "No crew match this filter."), 16, 40, Number(g.leftW) - 32, 14, 0x8A9BA8, false);
            return;
         }
         var rowH:Number = 62;
         this.hzcrRowsVis = int((Number(g.listH) - 36) / rowH);
         if(this.hzcrRowsVis < 4) { this.hzcrRowsVis = 4; }
         var y:Number = 32;
         var i:int = this.hzcrScroll;
         var drawn:int = 0;
         while(i < this.hzcrView.length && drawn < this.hzcrRowsVis && y + rowH < Number(g.listH) - 8)
         {
            var row:Object = this.hzcrView[i];
            if(row.kind == "h")
            {
               var head:Sprite = this.hzcrBox(left, 12, y, Number(g.leftW) - 24, 24, 0x101820, 0.9, 0x2A3A44, 0.6);
               var cap:String = String(row.cap != null ? row.cap : "");
               this.hzcrText(head, String(row.title) + "  " + String(row.count) + (cap.length > 0 ? "   " + cap : ""), 10, 3, Number(g.leftW) - 44, 12, this.hzcrAccent, true);
               y += 28;
            }
            else
            {
               var c:Object = row.c;
               var sel:Boolean = i == this.hzcrSel;
               var card:Sprite = this.hzcrBox(left, 12, y, Number(g.leftW) - 24, rowH - 6, sel ? 0x1A242C : 0x101820, sel ? 0.98 : 0.88, sel ? this.hzcrAccent : 0x2A3A44, sel ? 1 : 0.55);
               if(this.hzcrCols.name != false)
               {
                  this.hzcrText(card, String(c.sName != null ? c.sName : ""), 10, 6, nameW - 16, 14, sel ? 0xF2F8FA : 0xE8F2F5, true);
                  this.hzcrText(card, this.hzcrTypeName(c), 10, 28, nameW - 16, 11, 0x8A9BA8, false);
               }
               if(this.hzcrCols.assign != false)
               {
                  this.hzcrText(card, String(c.sAssignment != null && String(c.sAssignment).length > 0 ? c.sAssignment : this.hzcrT("unassigned", "UNASSIGNED")), nameW, 8, asgW - 8, 13, 0xE8F2F5, false);
                  this.hzcrText(card, this.hzcrLoc(c), nameW, 28, asgW - 8, 11, 0x8A9BA8, false);
               }
               if(this.hzcrCols.skills != false && c.aSkills != null)
               {
                  var sx:Number = nameW + asgW;
                  var s:int = 0;
                  while(s < c.aSkills.length && sx < Number(g.leftW) - 70)
                  {
                     var sk:Object = c.aSkills[s];
                     this.hzcrSkillWell(card, sk, sx, 10, 36);
                     var label:String = String(sk != null && sk.sName != null ? sk.sName : "");
                     var rank:String = String(sk != null && sk.uRank != null ? sk.uRank : "");
                     this.hzcrText(card, label, sx + 40, 8, 110, 11, 0xE8F2F5, false);
                     this.hzcrText(card, this.hzcrT("rank", "RANK") + " " + rank, sx + 40, 26, 110, 10, this.hzcrSkillActive(c, sk) ? this.hzcrAccent : 0x8A9BA8, false);
                     sx += 156;
                     s++;
                  }
               }
               card.name = "row" + i;
               card.addEventListener(MouseEvent.CLICK, this.hzcrClickRow);
               y += rowH;
               drawn++;
            }
            i++;
         }
      }

      private function hzcrPaintDetail() : void
      {
         if(this.hzcrDetailHost == null) { return; }
         this.hzcrClear(this.hzcrDetailHost);
         var g:Object = this.hzcrListGeom();
         var detailW:Number = Number(g.detailW);
         var rightX:Number = Number(g.rightX);
         var right:Sprite = this.hzcrBox(this.hzcrDetailHost, rightX, Number(g.top), detailW, Number(g.listH), this.hzcrCard, this.hzcrCardA, 0x2A3A44, 0.85);
         right.scrollRect = new Rectangle(0, 0, detailW, Number(g.listH));
         var fold:Sprite = this.hzcrBox(this.hzcrDetailHost, rightX - 18, Number(g.top), 16, Number(g.listH), this.hzcrCard, 0.7, this.hzcrAccent, 0.5);
         fold.addEventListener(MouseEvent.MOUSE_DOWN, this.hzcrClickFold);
         if(!this.hzcrDetailOn)
         {
            this.hzcrText(right, ">", 16, 20, 20, 16, this.hzcrAccent, true);
            return;
         }
         var c:Object = this.hzcrSelected();
         this.hzcrText(right, this.hzcrT("detail", "CREW DETAIL"), 16, 10, detailW - 32, 12, 0x8A9BA8, true);
         if(c == null) { return; }
         this.hzcrTypeIcon(right, c, 16, 32, 56);
         this.hzcrText(right, String(c.sName != null ? c.sName : ""), 84, 34, detailW - 104, 20, 0xE8F2F5, true);
         this.hzcrText(right, this.hzcrTypeName(c) + "   " + String(c.sAssignment != null ? c.sAssignment : this.hzcrT("unassigned", "UNASSIGNED")), 84, 62, detailW - 104, 13, 0x8A9BA8, false);
         this.hzcrText(right, this.hzcrLoc(c), 16, 98, detailW - 32, 12, 0x8A9BA8, false);
         var flags:String = "";
         if(Boolean(c.bNew)) { flags += this.hzcrT("new", "NEW") + "  "; }
         if(Boolean(c.bReassignDisabled)) { flags += this.hzcrT("locked", "REASSIGN DISABLED") + "  "; }
         if(c.bCurrent !== undefined && c.bCurrent !== null && Boolean(c.bCurrent)) { flags += this.hzcrT("here", "CURRENT OUTPOST") + "  "; }
         if(c.uSlotCost !== undefined && c.uSlotCost !== null) { flags += this.hzcrT("slotCost", "SLOTS") + " " + String(c.uSlotCost); }
         this.hzcrText(right, flags, 16, 118, detailW - 32, 12, this.hzcrAccent, false);
         this.hzcrText(right, this.hzcrT("skills", "SKILLS"), 16, 144, 200, 12, 0x8A9BA8, true);
         var y:Number = 168;
         if(c.aSkills != null)
         {
            var i:int = 0;
            while(i < c.aSkills.length && y < Number(g.listH) - 120)
            {
               var sk:Object = c.aSkills[i];
               this.hzcrSkillWell(right, sk, 16, y, 40);
               var active:Boolean = this.hzcrSkillActive(c, sk);
               this.hzcrText(right, String(sk != null && sk.sName != null ? sk.sName : ""), 66, y + 2, detailW - 86, 13, 0xE8F2F5, true);
               var rank:String = this.hzcrT("rank", "RANK") + " " + String(sk != null && sk.uRank != null ? sk.uRank : "");
               var act:String = active ? this.hzcrT("active", "ACTIVE") : this.hzcrT("inactive", "INACTIVE");
               this.hzcrText(right, rank + "   " + act, 66, y + 20, detailW - 86, 12, active ? this.hzcrAccent : 0x8A9BA8, false);
               y += 48;
               i++;
            }
         }
         this.hzcrText(right, this.hzcrT("assignSum", "ASSIGNMENT"), 16, y + 4, detailW - 32, 12, 0x8A9BA8, true);
         this.hzcrText(right, String(c.sAssignment != null && String(c.sAssignment).length > 0 ? c.sAssignment : this.hzcrT("unassigned", "UNASSIGNED")), 16, y + 24, detailW - 32, 14, 0xE8F2F5, false);
         var btnY:Number = Number(g.listH) - 52;
         var asg:Sprite = this.hzcrBox(right, 16, btnY, 140, 32, this.hzcrAccent, 0.22, this.hzcrAccent, 1);
         this.hzcrText(asg, this.hzcrT("assign", "ASSIGN"), 16, 6, 110, 13, 0xE8F2F5, true);
         asg.addEventListener(MouseEvent.CLICK, this.hzcrClickAssign);
         var unas:Sprite = this.hzcrBox(right, 168, btnY, 140, 32, this.hzcrCard, 0.9, 0x2A3A44, 0.9);
         this.hzcrText(unas, this.hzcrT("unassign", "UNASSIGN"), 12, 6, 116, 13, 0xE8F2F5, true);
         unas.addEventListener(MouseEvent.CLICK, this.hzcrClickUnassign);
      }

      private function hzcrClickMode(e:MouseEvent) : void
      {
         var t0:int = getTimer();
         this.hzcrMode = int(String(e.currentTarget.name).substr(4));
         this.hzcrApply();
         this.hzcrDraw();
         this.hzcrNote("view", t0);
      }
      private function hzcrClickFilt(e:MouseEvent) : void
      {
         this.hzcrSetFilt(int(String(e.currentTarget.name).substr(4)));
      }
      private function hzcrClickSearch(e:MouseEvent) : void
      {
         this.hzcrSearchOn = true;
         this.hzcrPaintSearch();
      }
      private function hzcrClickFold(e:MouseEvent) : void
      {
         if(this.hzcrDetailOn && e.localX < 16) { this.hzcrDetailOn = false; this.hzcrDraw(); }
         else if(!this.hzcrDetailOn) { this.hzcrDetailOn = true; this.hzcrDraw(); }
         else { this.hzcrDrag = true; }
      }
      private function hzcrClickRow(e:MouseEvent) : void
      {
         var t0:int = getTimer();
         this.hzcrSel = int(String(e.currentTarget.name).substr(3));
         var sel:Object = this.hzcrSelected();
         this.hzcrSelHandle = sel != null && sel.uHandle != null ? uint(sel.uHandle) : 0;
         this.hzcrMarkViewed();
         this.hzcrPaintList();
         this.hzcrPaintDetail();
         this.hzcrNote("select", t0);
      }
      private function hzcrClickAssign(e:MouseEvent) : void { this.hzcrAssign(true); }
      private function hzcrClickUnassign(e:MouseEvent) : void { this.hzcrAssign(false); }
      // =================== end Horizon UI Crew Roster ===================
