      // ===================== Horizon UI Crew Roster (0.45.0 Phase 1) =====================
      // Spliced into vanilla ShipCrewMenu (shipcrewmenu.swf / _lrg, game 1.16.244).
      // Vanilla providers, OpenAssignMenu, ViewedItem, SkillPatches, and PreviewSceneRect_mc stay.
      // This block hides the vanilla list chrome and draws the Horizon split:
      // roster / board / matrix on the left, detail and the live 3D preview on the right.
      // Destination capacities are shown only when ShipCrewAssignData arrives.
      // HorizonUI.dll does not call the native assign builder.
      // Assign / Unassign always open the native popup. No ENTER_FRAME, poll, or UI-thread file I/O.
      private static const HZCR_LRG:Boolean = __HZCR_LRG__;
      private static const HZCR_BUILD:String = "0.45.0";
      private var hzcrOn:Boolean = false;
      private var hzcrRoot:Sprite = null;
      private var hzcrCrew:Array = null;
      private var hzcrView:Array = null;
      private var hzcrHay:Array = null;
      private var hzcrDest:Array = null;
      private var hzcrSnap:Object = null;
      private var hzcrL10n:Object = null;
      private var hzcrSel:int = 0;
      private var hzcrScroll:int = 0;
      private var hzcrQuery:String = "";
      private var hzcrSearchOn:Boolean = false;
      private var hzcrMode:int = 0;
      private var hzcrFilt:int = 0;
      private var hzcrSort:int = 0;
      private var hzcrDetailOn:Boolean = true;
      private var hzcrDetailW:Number = 620;
      private var hzcrDrag:Boolean = false;
      private var hzcrCols:Object = null;
      private var hzcrAccent:uint = 0x3FD0E0;
      private var hzcrCard:uint = 0x0B1218;
      private var hzcrCardA:Number = 0.92;
      private var hzcrFont:String = "$MAIN_Font";
      private var hzcrFontPushed:String = "";
      private var hzcrRowsVis:int = 12;
      private var hzcrViewed:uint = 0;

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
         if(this.hzcrOn) { this.hzcrDraw(); }
      }

      // Purpose: public DLL entry. Fail-safe snapshot. Destinations stay omitted.
      // Format: #crew1 then key/value lines. safeDest=0 means do not invent capacities.
      public function hzcrSnapshot(s:String) : void
      {
         this.hzcrSnap = {"safeDest":0,"follower":0};
         if(s != null && s.length > 0)
         {
            var lines:Array = String(s).split("\n");
            var i:int = 0;
            while(i < lines.length)
            {
               var line:String = String(lines[i]);
               var tab:int = line.indexOf("\t");
               if(tab > 0) { this.hzcrSnap[line.substring(0, tab)] = line.substring(tab + 1); }
               i++;
            }
         }
         if(this.hzcrOn) { this.hzcrDraw(); }
      }

      public function hzcrSearchCapture() : Boolean
      {
         return this.hzcrOn && this.hzcrSearchOn;
      }
      public function hzcrSearchRelease() : void
      {
         if(this.hzcrSearchOn) { this.hzcrSearchOn = false; this.hzcrApply(); this.hzcrDraw(); }
      }

      public function hzcrSearchKey(code:String) : void
      {
         if(!this.hzcrOn || !this.hzcrSearchOn || code == null) { return; }
         if(code == "cancel" || code == "tabnext" || code == "tabprev")
         {
            this.hzcrQuery = "";
            this.hzcrSearchOn = false;
            this.hzcrApply();
            this.hzcrDraw();
            return;
         }
         if(code == "bksp")
         {
            if(this.hzcrQuery.length > 0)
            {
               this.hzcrQuery = this.hzcrQuery.substr(0, this.hzcrQuery.length - 1);
               this.hzcrApply();
               this.hzcrDraw();
            }
            return;
         }
         if(code.indexOf("bind:") == 0) { return; }
         if(code.indexOf("ch:") == 0 && code.length == 4)
         {
            this.hzcrQuery += code.charAt(3);
            this.hzcrApply();
            this.hzcrDraw();
         }
      }

      // Purpose: start the Horizon look once the vanilla menu is on stage.
      private function hzcrBoot() : void
      {
         if(this.hzcrOn) { return; }
         this.hzcrOn = true;
         this.hzcrCols = {"name":true,"type":true,"assign":true,"loc":true,"skills":true};
         this.hzcrPickFont();
         this.hzcrHideVanilla();
         this.hzcrRoot = new Sprite();
         this.hzcrRoot.name = "HorizonCrew_mc";
         addChild(this.hzcrRoot);
         try { BSUIDataManager.Subscribe("ShipCrewAssignData", this.hzcrOnAssignData); } catch(eSub:Error) { }
         if(stage)
         {
            stage.addEventListener(KeyboardEvent.KEY_DOWN, this.hzcrOnKey);
            stage.addEventListener(MouseEvent.MOUSE_WHEEL, this.hzcrOnWheel);
            stage.addEventListener(MouseEvent.MOUSE_MOVE, this.hzcrOnMove);
            stage.addEventListener(MouseEvent.MOUSE_UP, this.hzcrOnUp);
         }
         addEventListener(Event.REMOVED_FROM_STAGE, this.hzcrOnGone);
         if(this.CrewData != null) { this.hzcrTakeCrew(this.CrewData); }
         this.hzcrDraw();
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

      // Purpose: hide vanilla list chrome. Keep PreviewSceneRect_mc and SkillPatches alive.
      private function hzcrHideVanilla() : void
      {
         if(this.CrewList_mc) { this.CrewList_mc.visible = false; }
         if(this.Tabs_mc) { this.Tabs_mc.visible = false; }
         if(this.TabBar_mc) { this.TabBar_mc.visible = false; }
         if(this.ButtonBar_mc) { this.ButtonBar_mc.visible = false; this.ButtonBar_mc.alpha = 0; }
         if(this.MenuBackground_mc) { this.MenuBackground_mc.visible = false; }
         if(this.Vignette_mc) { this.Vignette_mc.visible = false; }
         if(this.PreviewSceneRect_mc) { this.PreviewSceneRect_mc.visible = this.hzcrDetailOn; }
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
         }
         removeEventListener(Event.REMOVED_FROM_STAGE, this.hzcrOnGone);
         if(this.hzcrRoot && this.hzcrRoot.parent) { this.hzcrRoot.parent.removeChild(this.hzcrRoot); }
         this.hzcrRoot = null;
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
                  if(rows == null && cat != null) { rows = cat.AssignmentA as Array; }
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
         if(this.hzcrOn) { this.hzcrDraw(); }
      }

      private function hzcrTakeCrew(data:Object) : void
      {
         this.hzcrCrew = [];
         var src:Array = data != null ? data.CrewInfoA as Array : null;
         if(src != null)
         {
            var i:int = 0;
            while(i < src.length)
            {
               if(src[i] != null) { this.hzcrCrew.push(src[i]); }
               i++;
            }
         }
         this.hzcrRebuildHay();
         this.hzcrApply();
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

      private function hzcrFiltOk(c:Object) : Boolean
      {
         if(c == null) { return false; }
         var t:int = int(c.uAssignmentType);
         if(this.hzcrFilt == 1) { return t == ShipCrewUtils.ASSIGNMENT_TYPE_SHIP; }
         if(this.hzcrFilt == 2)
         {
            if(t != ShipCrewUtils.ASSIGNMENT_TYPE_OUTPOST) { return false; }
            if(c.bCurrent === undefined || c.bCurrent === null) { return false; }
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

      private function hzcrApply() : void
      {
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
         if(this.hzcrMode == 1)
         {
            this.hzcrView = this.hzcrGroup(picked);
         }
         else if(this.hzcrMode == 2)
         {
            this.hzcrView = this.hzcrMatrix(picked);
         }
         else
         {
            i = 0;
            while(i < picked.length)
            {
               this.hzcrView.push({"kind":"c","c":picked[i].c});
               i++;
            }
         }
         if(this.hzcrSel >= this.hzcrView.length) { this.hzcrSel = this.hzcrView.length > 0 ? this.hzcrView.length - 1 : 0; }
         this.hzcrSel = this.hzcrSkipHead(this.hzcrSel, 1);
         if(this.hzcrScroll > this.hzcrSel) { this.hzcrScroll = this.hzcrSel; }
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
            var cap:String = this.hzcrCapFor(g);
            out.push({"kind":"h","title":g,"count":groups[g].length,"cap":cap});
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

      private function hzcrTypeName(c:Object) : String
      {
         var t:int = c != null ? int(c.uType) : 0;
         if(t == ShipCrewUtils.CREW_TYPE_COMPANION) { return this.hzcrT("companion", "COMPANION"); }
         if(t == ShipCrewUtils.CREW_TYPE_ELITE) { return this.hzcrT("elite", "ELITE"); }
         if(t == ShipCrewUtils.CREW_TYPE_CREW) { return this.hzcrT("crew", "CREW"); }
         return this.hzcrT("unknown", "UNKNOWN");
      }

      private function hzcrLoc(c:Object) : String
      {
         if(c == null) { return ""; }
         var a:String = String(c.sFallbackLocationName != null ? c.sFallbackLocationName : "");
         var b:String = String(c.sParentStarName != null ? c.sParentStarName : "");
         if(a.length > 0 && b.length > 0) { return a + " / " + b; }
         return a.length > 0 ? a : b;
      }

      private function hzcrSkillLine(c:Object) : String
      {
         if(c == null || c.aSkills == null) { return ""; }
         var o:String = "";
         var i:int = 0;
         while(i < c.aSkills.length)
         {
            var sk:Object = c.aSkills[i];
            if(sk != null)
            {
               if(o.length > 0) { o += "  "; }
               o += String(sk.sName != null ? sk.sName : "") + " " + String(sk.uRank != null ? sk.uRank : "");
            }
            i++;
         }
         return o;
      }

      private function hzcrProcess(ev:String, down:Boolean) : Boolean
      {
         if(!this.hzcrOn) { return false; }
         if(this.hzcrSearchOn)
         {
            if(ev == "Cancel" && down)
            {
               this.hzcrQuery = "";
               this.hzcrSearchOn = false;
               this.hzcrApply();
               this.hzcrDraw();
            }
            return true;
         }
         if(!down) { return false; }
         if(ev == "Cancel") { this.onBack(); return true; }
         if(ev == "Accept") { this.hzcrAssign(true); return true; }
         if(ev == "XButton") { this.hzcrAssign(false); return true; }
         if(ev == "R3") { this.hzcrSort = (this.hzcrSort + 1) % 2; this.hzcrApply(); this.hzcrDraw(); return true; }
         if(ev == "YButton") { this.hzcrMode = (this.hzcrMode + 1) % 3; this.hzcrApply(); this.hzcrDraw(); return true; }
         if(ev == "LShoulder" || ev == "Left") { this.hzcrFilt = (this.hzcrFilt + 4) % 5; this.hzcrApply(); this.hzcrDraw(); return true; }
         if(ev == "RShoulder" || ev == "Right") { this.hzcrFilt = (this.hzcrFilt + 1) % 5; this.hzcrApply(); this.hzcrDraw(); return true; }
         if(ev == "Up" || ev == "Forward") { this.hzcrMove(-1); return true; }
         if(ev == "Down" || ev == "Back") { this.hzcrMove(1); return true; }
         return false;
      }

      private function hzcrOnKey(e:KeyboardEvent) : void
      {
         if(!this.hzcrOn) { return; }
         if(e.keyCode == 191 || e.charCode == 47)
         {
            this.hzcrSearchOn = true;
            this.hzcrDraw();
            return;
         }
         if(!this.hzcrSearchOn) { return; }
         if(e.keyCode == Keyboard.BACKSPACE)
         {
            if(this.hzcrQuery.length > 0)
            {
               this.hzcrQuery = this.hzcrQuery.substr(0, this.hzcrQuery.length - 1);
               this.hzcrApply();
               this.hzcrDraw();
            }
            return;
         }
         if(e.keyCode == Keyboard.ESCAPE)
         {
            this.hzcrQuery = "";
            this.hzcrSearchOn = false;
            this.hzcrApply();
            this.hzcrDraw();
            return;
         }
         if(e.charCode >= 32 && e.charCode != 47)
         {
            this.hzcrQuery += String.fromCharCode(e.charCode);
            this.hzcrApply();
            this.hzcrDraw();
         }
      }

      private function hzcrOnWheel(e:MouseEvent) : void
      {
         if(!this.hzcrOn) { return; }
         this.hzcrScroll += e.delta > 0 ? -1 : 1;
         if(this.hzcrScroll < 0) { this.hzcrScroll = 0; }
         var maxS:int = this.hzcrView != null ? this.hzcrView.length - this.hzcrRowsVis : 0;
         if(maxS < 0) { maxS = 0; }
         if(this.hzcrScroll > maxS) { this.hzcrScroll = maxS; }
         this.hzcrDraw();
      }

      private function hzcrOnMove(e:MouseEvent) : void
      {
         if(!this.hzcrOn || !this.hzcrDrag) { return; }
         var w:Number = 1920 - this.hzcrRoot.mouseX - 36;
         if(w < 360) { w = 360; }
         if(w > 900) { w = 900; }
         this.hzcrDetailW = w;
         this.hzcrDraw();
      }

      private function hzcrOnUp(e:MouseEvent) : void { this.hzcrDrag = false; }

      private function hzcrMove(dir:int) : void
      {
         if(this.hzcrView == null || this.hzcrView.length == 0) { return; }
         this.hzcrSel = this.hzcrSkipHead(this.hzcrSel + dir, dir);
         if(this.hzcrSel < this.hzcrScroll) { this.hzcrScroll = this.hzcrSel; }
         if(this.hzcrSel >= this.hzcrScroll + this.hzcrRowsVis) { this.hzcrScroll = this.hzcrSel - this.hzcrRowsVis + 1; }
         this.hzcrSyncPreview();
         this.hzcrDraw();
      }

      // Purpose: keep the native 3D preview on the selected crew. No extra frame listener.
      private function hzcrSyncPreview() : void
      {
         var c:Object = this.hzcrSelected();
         if(c == null || c.uHandle == null) { return; }
         var h:uint = uint(c.uHandle);
         if(h == this.hzcrViewed) { return; }
         this.hzcrViewed = h;
         BSUIDataManager.dispatchEvent(new CustomEvent(ShipCrewMenu_ViewedItem, {"uHandle":h}));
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
         while(p.numChildren > 0) { p.removeChildAt(0); }
         p.graphics.clear();
      }

      // Purpose: clamp a SkillPatches clip into a well so roster icons cannot overflow.
      private function hzcrSkillWell(p:Sprite, sk:Object, x:Number, y:Number) : void
      {
         var well:Sprite = this.hzcrBox(p, x, y, 28, 28, this.hzcrCard, 0.9, this.hzcrAccent, 0.7);
         well.scrollRect = new flash.geom.Rectangle(0, 0, 28, 28);
         try
         {
            if(this.SkillLibrary != null && sk != null)
            {
               var art:String = sk.iconImage != null && sk.iconImage.sImageName != null ? String(sk.iconImage.sImageName) : "";
               var clip:MovieClip = art.length > 0 ? this.SkillLibrary.LoadClip(art) as MovieClip : null;
               if(clip != null)
               {
                  var rank:int = int(sk.uRank);
                  if(rank < 1) { rank = 1; }
                  clip.gotoAndStop("Rank" + String(rank));
                  var bw:Number = clip.width > 1 ? clip.width : 64;
                  var bh:Number = clip.height > 1 ? clip.height : 64;
                  var sc:Number = Math.min(24 / bw, 24 / bh);
                  clip.scaleX = sc;
                  clip.scaleY = sc;
                  clip.x = 14;
                  clip.y = 14;
                  well.addChild(clip);
               }
            }
         }
         catch(eWell:Error) { }
         this.hzcrText(p, String(sk != null && sk.sName != null ? sk.sName : ""), x + 32, y + 4, 150, 12, 0xE8F2F5, false);
      }

      private function hzcrPlacePreview(x:Number, y:Number, w:Number, h:Number) : void
      {
         if(this.PreviewSceneRect_mc == null) { return; }
         this.PreviewSceneRect_mc.visible = this.hzcrDetailOn;
         if(!this.hzcrDetailOn) { return; }
         this.PreviewSceneRect_mc.x = x;
         this.PreviewSceneRect_mc.y = y;
         this.PreviewSceneRect_mc.width = w;
         this.PreviewSceneRect_mc.height = h;
         setChildIndex(this.PreviewSceneRect_mc, this.numChildren - 1);
      }

      private function hzcrDraw() : void
      {
         if(!this.hzcrOn || this.hzcrRoot == null) { return; }
         this.hzcrHideVanilla();
         this.hzcrClear(this.hzcrRoot);
         var W:Number = 1920;
         var H:Number = 1080;
         var sc:Number = HZCR_LRG ? 1.07 : 1;
         this.hzcrRoot.graphics.beginFill(0x05080C, 0.94);
         this.hzcrRoot.graphics.drawRect(0, 0, W, H);
         this.hzcrRoot.graphics.endFill();
         this.hzcrText(this.hzcrRoot, this.hzcrT("title", "CREW ROSTER"), 36, 18, 480, int(22 * sc), this.hzcrAccent, true);
         this.hzcrText(this.hzcrRoot, this.hzcrT("subtitle", "ROSTER  ·  BOARD  ·  MATRIX"), 36, 48, 520, int(13 * sc), 0x8A9BA8, false);

         var modes:Array = [this.hzcrT("viewRoster", "ROSTER"), this.hzcrT("viewBoard", "BOARD"), this.hzcrT("viewMatrix", "MATRIX")];
         var mx:Number = 36;
         var m:int = 0;
         while(m < modes.length)
         {
            var mb:Sprite = this.hzcrBox(this.hzcrRoot, mx, 78, 120, 28, this.hzcrMode == m ? this.hzcrAccent : this.hzcrCard, this.hzcrMode == m ? 0.28 : this.hzcrCardA, this.hzcrMode == m ? this.hzcrAccent : 0x2A3A44, 0.9);
            this.hzcrText(mb, String(modes[m]), 10, 5, 100, 12, 0xE8F2F5, this.hzcrMode == m);
            mb.name = "mode" + m;
            mb.addEventListener(MouseEvent.CLICK, this.hzcrClickMode);
            mx += 128;
            m++;
         }

         var filts:Array = [this.hzcrT("filtAll", "ALL"), this.hzcrT("filtShip", "SHIP"), this.hzcrT("filtCurrent", "CURRENT OUTPOST"), this.hzcrT("filtOutpost", "OUTPOST"), this.hzcrT("filtUnassigned", "UNASSIGNED")];
         var fx:Number = 36;
         var f:int = 0;
         while(f < filts.length)
         {
            var fw:Number = 28 + String(filts[f]).length * 8;
            var fb:Sprite = this.hzcrBox(this.hzcrRoot, fx, 116, fw, 26, this.hzcrFilt == f ? this.hzcrAccent : this.hzcrCard, this.hzcrFilt == f ? 0.28 : this.hzcrCardA, this.hzcrFilt == f ? this.hzcrAccent : 0x2A3A44, 0.9);
            this.hzcrText(fb, String(filts[f]), 8, 4, fw - 12, 11, 0xE8F2F5, this.hzcrFilt == f);
            fb.name = "filt" + f;
            fb.addEventListener(MouseEvent.CLICK, this.hzcrClickFilt);
            fx += fw + 8;
            f++;
         }

         var search:Sprite = this.hzcrBox(this.hzcrRoot, 36, 152, 420, 32, this.hzcrCard, this.hzcrCardA, this.hzcrSearchOn ? this.hzcrAccent : 0x2A3A44, 0.9);
         search.addEventListener(MouseEvent.CLICK, this.hzcrClickSearch);
         var shown:String = this.hzcrQuery.length > 0 ? this.hzcrQuery : this.hzcrT("search", "Search crew, skills, assignments...");
         this.hzcrText(search, shown, 10, 6, 400, 13, this.hzcrQuery.length > 0 ? 0xE8F2F5 : 0x6E828A, false);

         var colBtn:Sprite = this.hzcrBox(this.hzcrRoot, 468, 152, 120, 32, this.hzcrCard, this.hzcrCardA, 0x2A3A44, 0.9);
         this.hzcrText(colBtn, this.hzcrT("columns", "COLUMNS"), 12, 6, 96, 12, 0xE8F2F5, false);
         colBtn.addEventListener(MouseEvent.CLICK, this.hzcrClickCols);

         var detailW:Number = this.hzcrDetailOn ? this.hzcrDetailW : 48;
         var leftW:Number = W - detailW - 72;
         var left:Sprite = this.hzcrBox(this.hzcrRoot, 36, 196, leftW, 800, this.hzcrCard, this.hzcrCardA, 0x2A3A44, 0.85);
         this.hzcrDrawList(left, leftW, sc);

         var rightX:Number = W - detailW - 36;
         var right:Sprite = this.hzcrBox(this.hzcrRoot, rightX, 196, detailW, 800, this.hzcrCard, this.hzcrCardA, 0x2A3A44, 0.85);
         var fold:Sprite = this.hzcrBox(this.hzcrRoot, rightX - 18, 196, 16, 800, this.hzcrCard, 0.7, this.hzcrAccent, 0.5);
         fold.addEventListener(MouseEvent.MOUSE_DOWN, this.hzcrClickFold);
         if(this.hzcrDetailOn) { this.hzcrDrawDetail(right, detailW, sc); }
         else { this.hzcrText(right, ">", 16, 20, 20, 16, this.hzcrAccent, true); }

         this.hzcrText(this.hzcrRoot, this.hzcrT("hint", "ASSIGN opens the game popup. BACK closes."), 36, 1010, 900, 12, 0xC5CDDA, false);
         this.hzcrPlacePreview(rightX + 16, 430, detailW - 32, 280);
         this.hzcrSyncPreview();
      }

      private function hzcrDrawList(left:Sprite, leftW:Number, sc:Number) : void
      {
         if(this.hzcrView == null || this.hzcrView.length == 0)
         {
            this.hzcrText(left, this.hzcrT("noCrew", "No crew match this filter."), 16, 20, leftW - 32, 14, 0x8A9BA8, false);
            return;
         }
         var y:Number = 12;
         var i:int = this.hzcrScroll;
         var drawn:int = 0;
         while(i < this.hzcrView.length && drawn < this.hzcrRowsVis && y < 760)
         {
            var row:Object = this.hzcrView[i];
            if(row.kind == "h")
            {
               var head:Sprite = this.hzcrBox(left, 12, y, leftW - 24, 24, 0x101820, 0.9, 0x2A3A44, 0.6);
               var cap:String = String(row.cap != null ? row.cap : "");
               this.hzcrText(head, String(row.title) + "  " + String(row.count) + (cap.length > 0 ? "   " + cap : ""), 10, 3, leftW - 44, 12, this.hzcrAccent, true);
               y += 28;
            }
            else
            {
               var c:Object = row.c;
               var sel:Boolean = i == this.hzcrSel;
               var card:Sprite = this.hzcrBox(left, 12, y, leftW - 24, 52, sel ? 0x1A242C : 0x101820, sel ? 0.98 : 0.88, sel ? this.hzcrAccent : 0x2A3A44, sel ? 1 : 0.55);
               var line:String = "";
               if(this.hzcrCols.name) { line += String(c.sName != null ? c.sName : ""); }
               if(this.hzcrCols.type) { line += (line.length > 0 ? "   " : "") + this.hzcrTypeName(c); }
               if(this.hzcrCols.assign) { line += (line.length > 0 ? "   " : "") + String(c.sAssignment != null ? c.sAssignment : this.hzcrT("unassigned", "UNASSIGNED")); }
               this.hzcrText(card, line, 10, 4, leftW - 48, 13, sel ? 0xF2F8FA : 0xE8F2F5, true);
               var sub:String = "";
               if(this.hzcrCols.loc) { sub += this.hzcrLoc(c); }
               if(this.hzcrCols.skills) { sub += (sub.length > 0 ? "   " : "") + this.hzcrSkillLine(c); }
               if(c.uSlotCost !== undefined && c.uSlotCost !== null) { sub += (sub.length > 0 ? "   " : "") + this.hzcrT("slotCost", "SLOTS") + " " + String(c.uSlotCost); }
               this.hzcrText(card, sub, 10, 26, leftW - 48, 11, 0x8A9BA8, false);
               card.name = "row" + i;
               card.addEventListener(MouseEvent.CLICK, this.hzcrClickRow);
               y += 56;
               drawn++;
            }
            i++;
         }
      }

      private function hzcrDrawDetail(right:Sprite, detailW:Number, sc:Number) : void
      {
         var c:Object = this.hzcrSelected();
         this.hzcrText(right, this.hzcrT("detail", "CREW DETAIL"), 16, 10, detailW - 32, 12, 0x8A9BA8, true);
         if(c == null) { return; }
         this.hzcrText(right, String(c.sName != null ? c.sName : ""), 16, 32, detailW - 32, int(20 * sc), 0xE8F2F5, true);
         this.hzcrText(right, this.hzcrTypeName(c) + "   " + String(c.sAssignment != null ? c.sAssignment : this.hzcrT("unassigned", "UNASSIGNED")), 16, 60, detailW - 32, 13, 0x8A9BA8, false);
         this.hzcrText(right, this.hzcrLoc(c), 16, 80, detailW - 32, 12, 0x8A9BA8, false);
         var flags:String = "";
         if(Boolean(c.bNew)) { flags += this.hzcrT("new", "NEW") + "  "; }
         if(Boolean(c.bReassignDisabled)) { flags += this.hzcrT("locked", "REASSIGN DISABLED") + "  "; }
         if(c.bCurrent !== undefined && c.bCurrent !== null && Boolean(c.bCurrent)) { flags += this.hzcrT("here", "CURRENT OUTPOST") + "  "; }
         if(c.uSlotCost !== undefined && c.uSlotCost !== null) { flags += this.hzcrT("slotCost", "SLOTS") + " " + String(c.uSlotCost); }
         this.hzcrText(right, flags, 16, 100, detailW - 32, 12, this.hzcrAccent, false);
         this.hzcrText(right, this.hzcrT("skills", "SKILLS"), 16, 124, 200, 12, 0x8A9BA8, true);
         var y:Number = 146;
         if(c.aSkills != null)
         {
            var i:int = 0;
            while(i < c.aSkills.length && y < 400)
            {
               var sk:Object = c.aSkills[i];
               this.hzcrSkillWell(right, sk, 16, y);
               var rank:String = this.hzcrT("rank", "RANK") + " " + String(sk != null && sk.uRank != null ? sk.uRank : "");
               var act:String = sk != null && Boolean(sk.bActive) ? this.hzcrT("active", "ACTIVE") : this.hzcrT("inactive", "INACTIVE");
               this.hzcrText(right, rank + "  " + act, 200, y + 4, detailW - 220, 12, Boolean(sk.bActive) ? this.hzcrAccent : 0x8A9BA8, false);
               y += 32;
               i++;
            }
         }
         this.hzcrText(right, this.hzcrT("preview", "LIVE PREVIEW"), 16, 408, 200, 12, 0x8A9BA8, true);
         var asg:Sprite = this.hzcrBox(right, 16, 724, 140, 32, this.hzcrAccent, 0.22, this.hzcrAccent, 1);
         this.hzcrText(asg, this.hzcrT("assign", "ASSIGN"), 16, 6, 110, 13, 0xE8F2F5, true);
         asg.addEventListener(MouseEvent.CLICK, this.hzcrClickAssign);
         var unas:Sprite = this.hzcrBox(right, 168, 724, 140, 32, this.hzcrCard, 0.9, 0x2A3A44, 0.9);
         this.hzcrText(unas, this.hzcrT("unassign", "UNASSIGN"), 12, 6, 116, 13, 0xE8F2F5, true);
         unas.addEventListener(MouseEvent.CLICK, this.hzcrClickUnassign);
         if(this.hzcrDest == null || this.hzcrDest.length == 0)
         {
            this.hzcrText(right, this.hzcrT("capWait", "Slot counts appear in the game assign popup."), 16, 764, detailW - 32, 11, 0x8A9BA8, false);
         }
      }

      private function hzcrClickMode(e:MouseEvent) : void
      {
         this.hzcrMode = int(String(e.currentTarget.name).substr(4));
         this.hzcrApply();
         this.hzcrDraw();
      }
      private function hzcrClickFilt(e:MouseEvent) : void
      {
         this.hzcrFilt = int(String(e.currentTarget.name).substr(4));
         this.hzcrApply();
         this.hzcrDraw();
      }
      private function hzcrClickSearch(e:MouseEvent) : void { this.hzcrSearchOn = true; this.hzcrDraw(); }
      private function hzcrClickCols(e:MouseEvent) : void
      {
         if(this.hzcrCols.skills) { this.hzcrCols.skills = false; }
         else if(this.hzcrCols.loc) { this.hzcrCols.loc = false; }
         else if(this.hzcrCols.assign) { this.hzcrCols.assign = false; }
         else if(this.hzcrCols.type) { this.hzcrCols.type = false; }
         else
         {
            this.hzcrCols.name = true;
            this.hzcrCols.type = true;
            this.hzcrCols.assign = true;
            this.hzcrCols.loc = true;
            this.hzcrCols.skills = true;
         }
         this.hzcrDraw();
      }
      private function hzcrClickFold(e:MouseEvent) : void
      {
         if(this.hzcrDetailOn && e.localX < 16) { this.hzcrDetailOn = false; }
         else if(!this.hzcrDetailOn) { this.hzcrDetailOn = true; }
         else { this.hzcrDrag = true; }
         this.hzcrDraw();
      }
      private function hzcrClickRow(e:MouseEvent) : void
      {
         this.hzcrSel = int(String(e.currentTarget.name).substr(3));
         this.hzcrSyncPreview();
         this.hzcrDraw();
      }
      private function hzcrClickAssign(e:MouseEvent) : void { this.hzcrAssign(true); }
      private function hzcrClickUnassign(e:MouseEvent) : void { this.hzcrAssign(false); }
      // =================== end Horizon UI Crew Roster ===================
