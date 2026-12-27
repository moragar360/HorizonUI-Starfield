      // ===================== Horizon UI Crew Roster (0.45.0 Unified Polish Step 2) =====================
      // Spliced into vanilla ShipCrewMenu (shipcrewmenu.swf / _lrg, game 1.16.244).
      // Vanilla providers, OpenAssignMenu, ViewedItem, and SkillPatches stay.
      // PreviewSceneRect_mc stays registered and hidden. No 3D placement or frame work.
      // Horizon draws Roster / Board / Matrix, a crew profile, and search.
      // Assign / Unassign open ShipCrewAssignMenu. No ENTER_FRAME, poll, or UI-thread file I/O.
      private static const HZCR_LRG:Boolean = __HZCR_LRG__;
      private static const HZCR_BUILD:String = "0.45.0";
      private var hzcrOn:Boolean = false;
      private var hzcrRoot:Sprite = null;
      private var hzcrChrome:Sprite = null;
      private var hzcrHead:Sprite = null;
      private var hzcrSearchTf:TextField = null;
      private var hzcrSearchCaret:Sprite = null;
      private var hzcrSearchPaintOn:Boolean = false;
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
      private var hzcrSearchRedraw:Boolean = false;
      private var hzcrPressName:String = "";
      private var hzcrPressSearch:Boolean = false;
      private var hzcrMouseActed:Boolean = false;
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
      private var hzcrTextCol:uint = 0xE8F2F5;
      private var hzcrMute:uint = 0x8AA0A8;
      private var hzcrBorder:uint = 0x2A3A44;
      private var hzcrSelBg:uint = 0xC5CDDA;
      private var hzcrPanel:uint = 0x0B1218;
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
      private var hzcrStageBound:Boolean = false;
      private var hzcrModeBtns:Array = null;
      private var hzcrFiltBtns:Array = null;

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

      // Purpose: public DLL entry. Nine-field Horizon style:
      // accent|cardBg|opacity|font|text|muted|border|selectionBg|panelBg.
      // The first four fields stay valid if an older four-field payload arrives.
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
         if(p.length > 4 && String(p[4]).length > 0) { this.hzcrTextCol = uint(parseInt(String(p[4]), 16)); }
         if(p.length > 5 && String(p[5]).length > 0) { this.hzcrMute = uint(parseInt(String(p[5]), 16)); }
         if(p.length > 6 && String(p[6]).length > 0) { this.hzcrBorder = uint(parseInt(String(p[6]), 16)); }
         if(p.length > 7 && String(p[7]).length > 0) { this.hzcrSelBg = uint(parseInt(String(p[7]), 16)); }
         if(p.length > 8 && String(p[8]).length > 0) { this.hzcrPanel = uint(parseInt(String(p[8]), 16)); }
         else { this.hzcrPanel = this.hzcrCard; this.hzcrSelBg = this.hzcrAccent; this.hzcrBorder = this.hzcrAccent; }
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

      // Purpose: Alt-Tab / focus loss / Assign open leaves typing mode and keeps the query.
      // Does not redraw. A redraw during a mouse press destroys the control being clicked.
      public function hzcrSearchRelease() : void
      {
         if(this.hzcrSearchOn)
         {
            this.hzcrSearchOn = false;
            this.hzcrSearchRedraw = true;
         }
      }

      // Purpose: leave typing mode. Esc / Back clear the query. Click-outside does not.
      private function hzcrSearchOff(clearQuery:Boolean) : void
      {
         if(clearQuery) { this.hzcrQuery = ""; }
         this.hzcrSearchOn = false;
         this.hzcrSearchRedraw = false;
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
               this.hzcrSearchSync();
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
            this.hzcrSearchSync();
            this.hzcrNote("search", t0);
         }
      }

      private function hzcrNote(kind:String, t0:int) : void
      {
         var dt:int = getTimer() - t0;
         this.hzcrProf = kind + "=" + String(dt) + "ms open=" + String(this.hzcrOpenMs) + "ms rows=" + String(this.hzcrView != null ? this.hzcrView.length : 0);
      }

      // Purpose: bind stage input once the movie is actually on stage.
      // Constructor boot often runs before stage exists, which left Search dead on first open.
      private function hzcrBindStage() : void
      {
         if(stage == null || this.hzcrStageBound) { return; }
         stage.addEventListener(KeyboardEvent.KEY_DOWN, this.hzcrOnKey);
         stage.addEventListener(MouseEvent.MOUSE_WHEEL, this.hzcrOnWheel);
         stage.addEventListener(MouseEvent.MOUSE_MOVE, this.hzcrOnMove);
         stage.addEventListener(MouseEvent.MOUSE_UP, this.hzcrOnUp);
         stage.addEventListener(MouseEvent.MOUSE_DOWN, this.hzcrOnStageDown);
         this.hzcrStageBound = true;
      }

      private function hzcrOnAdded(e:Event) : void
      {
         // Cached reopen must not keep the previous visit's typing capture.
         this.hzcrSearchOn = false;
         this.hzcrSearchRedraw = false;
         this.hzcrPressName = "";
         this.hzcrPressSearch = false;
         this.hzcrMouseActed = false;
         if(!this.hzcrOn) { this.hzcrBoot(); }
         else { this.hzcrBindStage(); this.hzcrDraw(); }
      }

      // Purpose: start the Horizon look once the vanilla menu is constructed.
      private function hzcrBoot() : void
      {
         if(this.hzcrOn) { this.hzcrBindStage(); return; }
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
         this.hzcrListHost.mouseEnabled = false;
         this.hzcrDetailHost.mouseEnabled = false;
         this.hzcrRoot.addChild(this.hzcrChrome);
         this.hzcrRoot.addChild(this.hzcrListHost);
         this.hzcrRoot.addChild(this.hzcrDetailHost);
         addChild(this.hzcrRoot);
         try { BSUIDataManager.Subscribe("ShipCrewAssignData", this.hzcrOnAssignData); } catch(eSub:Error) { }
         this.hzcrBindStage();
         addEventListener(Event.ADDED_TO_STAGE, this.hzcrOnAdded);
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

      // Purpose: hide every vanilla child and stop it from eating mouse hits.
      // Hidden Scaleform clips can still receive clicks, which made BOARD / MATRIX look dead.
      // PreviewSceneRect_mc stays in the tree and hidden so its 3D rect is not shown.
      private function hzcrHideVanilla() : void
      {
         var i:int = 0;
         while(i < this.numChildren)
         {
            var ch:* = this.getChildAt(i);
            if(ch != null && ch != this.hzcrRoot)
            {
               ch.visible = false;
               ch.mouseEnabled = false;
               ch.mouseChildren = false;
            }
            i++;
         }
         if(this.PreviewSceneRect_mc)
         {
            this.PreviewSceneRect_mc.visible = false;
            this.PreviewSceneRect_mc.mouseEnabled = false;
            this.PreviewSceneRect_mc.mouseChildren = false;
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
         this.hzcrModeBtns = null;
         this.hzcrFiltBtns = null;
         if(stage)
         {
            stage.removeEventListener(KeyboardEvent.KEY_DOWN, this.hzcrOnKey);
            stage.removeEventListener(MouseEvent.MOUSE_WHEEL, this.hzcrOnWheel);
            stage.removeEventListener(MouseEvent.MOUSE_MOVE, this.hzcrOnMove);
            stage.removeEventListener(MouseEvent.MOUSE_UP, this.hzcrOnUp);
            stage.removeEventListener(MouseEvent.MOUSE_DOWN, this.hzcrOnStageDown);
         }
         this.hzcrStageBound = false;
         removeEventListener(Event.ADDED_TO_STAGE, this.hzcrOnAdded);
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
         if(this.hzcrOn) { this.hzcrPaintChrome(); this.hzcrPaintDetail(); }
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
         if(this.hzcrOn) { this.hzcrPaintChrome(); this.hzcrPaintList(); this.hzcrPaintDetail(); }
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

      private function hzcrTypeKind(c:Object) : String
      {
         var t:int = c != null ? int(c.uType) : 0;
         if(t == ShipCrewUtils.CREW_TYPE_COMPANION) { return "companion"; }
         if(t == ShipCrewUtils.CREW_TYPE_ELITE) { return "elite"; }
         return "crew";
      }

      private function hzcrSkillActive(c:Object, sk:Object) : Boolean
      {
         if(c == null || sk == null) { return false; }
         return int(c.uAssignmentType) == int(sk.uAssignmentType);
      }

      private function hzcrLoc(c:Object) : String
      {
         if(c == null) { return ""; }
         var loc:String = String(c.sFallbackLocationName != null ? c.sFallbackLocationName : "");
         var star:String = String(c.sParentStarName != null ? c.sParentStarName : "");
         if(loc.length > 0 && star.length > 0) { return loc + "  ·  " + star; }
         if(loc.length > 0) { return loc; }
         return star;
      }

      private function hzcrAssignKind(c:Object) : String
      {
         var t:int = c != null ? int(c.uAssignmentType) : 3;
         if(t == ShipCrewUtils.ASSIGNMENT_TYPE_SHIP) { return "ship"; }
         if(t == ShipCrewUtils.ASSIGNMENT_TYPE_OUTPOST) { return "outpost"; }
         return "unassigned";
      }

      // Purpose: switch Roster / Board / Matrix without rebuilding the native snapshot.
      private function hzcrSetMode(next:int) : void
      {
         if(next < 0 || next > 2) { return; }
         var t0:int = getTimer();
         this.hzcrSearchRelease();
         this.hzcrMode = next;
         this.hzcrScroll = 0;
         this.hzcrApply();
         this.hzcrPaintChrome();
         this.hzcrPaintList();
         this.hzcrPaintDetail();
         this.hzcrNote("view", t0);
      }

      // Purpose: filter changes rebuild the visible index and list only. No snapshot refresh.
      private function hzcrSetFilt(next:int) : void
      {
         var t0:int = getTimer();
         this.hzcrSearchRelease();
         this.hzcrFilt = next;
         this.hzcrScroll = 0;
         this.hzcrApply();
         this.hzcrPaintChrome();
         this.hzcrPaintList();
         this.hzcrPaintDetail();
         this.hzcrNote("filter", t0);
      }

      private function hzcrProcess(ev:String, down:Boolean) : Boolean
      {
         if(!this.hzcrOn) { return false; }
         this.hzcrBindStage();
         if(this.hzcrSearchOn)
         {
            if(down && (ev == "Cancel" || ev == "Back")) { this.hzcrSearchOff(true); }
            if(down && (ev == "Accept" || ev == "Activate"))
            {
               // A mouse click can arrive as Accept while Search owns the menu.
               // Redrawing here destroys the control before mouse up, so the first click is lost.
               this.hzcrSearchOn = false;
               this.hzcrSearchRedraw = true;
            }
            return true;
         }
         if(!down) { return false; }
         if(ev == "Cancel") { this.onBack(); return true; }
         if(ev == "Accept") { this.hzcrAssign(true); return true; }
         if(ev == "XButton") { this.hzcrAssign(false); return true; }
         if(ev == "R3") { this.hzcrSort = (this.hzcrSort + 1) % 2; this.hzcrApply(); this.hzcrPaintList(); return true; }
         if(ev == "YButton") { this.hzcrSetMode((this.hzcrMode + 1) % 3); return true; }
         if(ev == "LShoulder" || ev == "Left") { this.hzcrSetFilt((this.hzcrFilt + 4) % 5); return true; }
         if(ev == "RShoulder" || ev == "Right") { this.hzcrSetFilt((this.hzcrFilt + 1) % 5); return true; }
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
            this.hzcrPaintSearch();
            return;
         }
         if(this.hzcrSearchOn)
         {
            if(e.keyCode == Keyboard.BACKSPACE)
            {
               if(this.hzcrQuery.length > 0)
               {
                  this.hzcrQuery = this.hzcrQuery.substr(0, this.hzcrQuery.length - 1);
                  this.hzcrApply();
                  this.hzcrPaintList();
                  this.hzcrSearchSync();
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
               this.hzcrSearchSync();
            }
            return;
         }
         if(e.keyCode == 49 || e.keyCode == 97) { this.hzcrSetMode(0); }
         else if(e.keyCode == 50 || e.keyCode == 98) { this.hzcrSetMode(1); }
         else if(e.keyCode == 51 || e.keyCode == 99) { this.hzcrSetMode(2); }
      }

      // Purpose: a press outside Search leaves typing mode. Hover never starts it.
      // Release the flag on the press, but do not redraw. Mission Log 1.3 showed that a
      // mouse-down redraw destroys the pill, row, or button before the click lands.
      private function hzcrOnStageDown(e:MouseEvent) : void
      {
         this.hzcrMouseActed = false;
         this.hzcrPressName = this.hzcrControlName(e.target);
         this.hzcrPressSearch = this.hzcrSearchOn;
         if(!this.hzcrOn) { return; }
         if(this.hzcrPressName == "hzcrSearchBox")
         {
            // First explicit press focuses Search. Do not wait for CLICK.
            this.hzcrSearchOn = true;
            this.hzcrSearchRedraw = false;
            this.hzcrMouseActed = true;
            this.hzcrPaintSearch();
            return;
         }
         if(!this.hzcrSearchOn) { return; }
         // Release typing on the press. Do not redraw, or the control is gone before mouse up.
         this.hzcrSearchOn = false;
         this.hzcrSearchRedraw = true;
      }

      private function hzcrControlName(start:*) : String
      {
         var t:* = start;
         while(t)
         {
            var nm:String = String(t.name);
            if(this.hzcrNamedControl(nm)) { return nm; }
            t = t.parent;
         }
         return "";
      }

      // Purpose: activate the control pressed while Search owned the keyboard.
      // The trailing CLICK is ignored so the same press cannot fire twice.
      private function hzcrActivatePress(nm:String) : void
      {
         if(nm == null || nm.length == 0) { return; }
         this.hzcrSearchOn = false;
         this.hzcrSearchRedraw = false;
         this.hzcrMouseActed = true;
         if(nm.indexOf("mode") == 0) { this.hzcrSetMode(int(nm.substr(4))); return; }
         if(nm.indexOf("filt") == 0) { this.hzcrSetFilt(int(nm.substr(4))); return; }
         if(nm.indexOf("row") == 0)
         {
            var t0:int = getTimer();
            this.hzcrSel = int(nm.substr(3));
            var sel:Object = this.hzcrSelected();
            this.hzcrSelHandle = sel != null && sel.uHandle != null ? uint(sel.uHandle) : 0;
            this.hzcrMarkViewed();
            this.hzcrPaintList();
            this.hzcrPaintDetail();
            this.hzcrSearchSync();
            this.hzcrNote("select", t0);
            return;
         }
         if(nm == "hzcrSortBtn")
         {
            this.hzcrSort = this.hzcrSort == 0 ? 1 : 0;
            this.hzcrApply();
            this.hzcrPaintChrome();
            this.hzcrPaintList();
            return;
         }
         if(nm == "hzcrAssignBtn") { this.hzcrAssign(true); return; }
         if(nm == "hzcrUnassignBtn") { this.hzcrAssign(false); return; }
         if(nm == "hzcrFoldBtn")
         {
            this.hzcrDetailOn = !this.hzcrDetailOn;
            this.hzcrDraw();
         }
      }

      // Purpose: true when the release landed on a named control. That control's click draws.
      private function hzcrNamedControl(name:String) : Boolean
      {
         if(name == null || name.length == 0) { return false; }
         if(name == "hzcrSearchBox" || name == "hzcrAssignBtn" || name == "hzcrUnassignBtn" || name == "hzcrFoldBtn" || name == "hzcrSortBtn") { return true; }
         if(name.indexOf("mode") == 0 || name.indexOf("filt") == 0 || name.indexOf("row") == 0) { return true; }
         return false;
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
         if(this.hzcrDrag)
         {
            this.hzcrDrag = false;
            this.hzcrDraw();
            return;
         }
         // A press that began while Search owned the keyboard activates on mouse up.
         // Waiting for CLICK lost the first press when Accept released Search.
         if(this.hzcrPressSearch && this.hzcrPressName.length > 0 && this.hzcrPressName != "hzcrSearchBox")
         {
            var upName:String = this.hzcrControlName(e.target);
            if(upName == this.hzcrPressName || upName.length == 0)
            {
               this.hzcrActivatePress(this.hzcrPressName);
               this.hzcrPressName = "";
               this.hzcrPressSearch = false;
               return;
            }
         }
         this.hzcrPressSearch = false;
         if(!this.hzcrSearchRedraw) { return; }
         // Redrawing on mouse up would destroy the control before CLICK, same as a
         // mouse-down redraw. Named controls draw themselves. Empty space redraws here.
         var t:* = e.target;
         while(t)
         {
            // The search click paints the caret. Repainting here would destroy that box
            // before CLICK and the first search click would be lost again.
            if(String(t.name) == "hzcrSearchBox") { return; }
            t = t.parent;
         }
         this.hzcrSearchRedraw = false;
         if(this.hzcrOn) { this.hzcrPaintSearch(); }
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
         this.hzcrSearchRelease();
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

      // Purpose: neutral edge. The live style payload currently sends the accent as the
      // border, which painted every Crew edge gold. A distinct configured border is kept.
      private function hzcrEdge() : uint
      {
         if(this.hzcrBorder != this.hzcrAccent) { return this.hzcrBorder; }
         return 0x22292E;
      }

      // Purpose: selected row surface. Ship Builder uses a dark teal, never a solid accent fill.
      private function hzcrSelectFill() : uint
      {
         return 0x142D33;
      }

      // Purpose: lift a dark card just enough for an alternating row to stay distinct.
      private function hzcrLift(c:uint) : uint
      {
         var r:int = int((c >> 16) & 255) + 14;
         var g:int = int((c >> 8) & 255) + 16;
         var b:int = int(c & 255) + 18;
         if(r > 255) { r = 255; }
         if(g > 255) { g = 255; }
         if(b > 255) { b = 255; }
         return uint((r << 16) | (g << 8) | b);
      }

      // Purpose: rounded panel with an inset stroke. Scaleform drops the right edge of a
      // stroke that sits on the outer bounds, which clipped Crew borders.

      // Purpose: Ship Builder glass card. Five static shadow steps at alpha 0.07, radius 14.
      // Named hzcrGlass so it cannot share a trait with the hzcrPanel style color.
      // Scaleform keeps the slot, and a colliding method makes this.hzcrPanel(...) fail movie init.
      private function hzcrGlass(p:Sprite, x:Number, y:Number, w:Number, h:Number) : Sprite
      {
         var s:Sprite = new Sprite();
         var i:int = 0;
         while(i < 5)
         {
            s.graphics.beginFill(0x000000, 0.07);
            s.graphics.drawRoundRect(-i * 0.8, 2 + i * 1.6, w + i * 1.6, h + i * 0.6, 28 + i, 28 + i);
            s.graphics.endFill();
            i++;
         }
         s.graphics.beginFill(this.hzcrCard, this.hzcrCardA);
         s.graphics.drawRoundRect(0, 0, w, h, 28, 28);
         s.graphics.endFill();
         s.graphics.lineStyle(1, 0x3A444B, 0.55);
         s.graphics.drawRoundRect(1, 1, w - 2, h - 2, 26, 26);
         s.x = x;
         s.y = y;
         p.addChild(s);
         return s;
      }

      private function hzcrBox(p:Sprite, x:Number, y:Number, w:Number, h:Number, fill:uint, fa:Number, line:uint, la:Number) : Sprite
      {
         var s:Sprite = new Sprite();
         s.graphics.beginFill(0x000000, 0.22);
         s.graphics.drawRoundRect(1, 2, w, h, 8, 8);
         s.graphics.endFill();
         s.graphics.beginFill(fill, fa);
         s.graphics.drawRoundRect(0, 0, w, h, 8, 8);
         s.graphics.endFill();
         s.graphics.lineStyle(1, line, la);
         s.graphics.drawRoundRect(1, 1, w - 2, h - 2, 6, 6);
         s.x = x;
         s.y = y;
         p.addChild(s);
         return s;
      }

      // Purpose: clickable Horizon control. mouseChildren stays off so the label cannot steal the hit.
      private function hzcrBtn(p:Sprite, x:Number, y:Number, w:Number, h:Number, fill:uint, fa:Number, line:uint, la:Number) : Sprite
      {
         var s:Sprite = this.hzcrBox(p, x, y, w, h, fill, fa, line, la);
         s.buttonMode = true;
         s.mouseChildren = false;
         s.mouseEnabled = true;
         return s;
      }

      // Purpose: rounded filter and view pill. Radius follows the control height so the border closes.
      private function hzcrPill(p:Sprite, x:Number, y:Number, w:Number, h:Number, fill:uint, fa:Number, line:uint, la:Number) : Sprite
      {
         var s:Sprite = new Sprite();
         var rad:Number = h;
         s.graphics.beginFill(fill, fa);
         s.graphics.drawRoundRect(0, 0, w, h, rad, rad);
         s.graphics.endFill();
         s.graphics.lineStyle(1, line, la);
         s.graphics.drawRoundRect(1.5, 1.5, w - 3, h - 3, rad - 2, rad - 2);
         s.x = x;
         s.y = y;
         s.buttonMode = true;
         s.mouseChildren = false;
         s.mouseEnabled = true;
         p.addChild(s);
         return s;
      }

      private function hzcrClear(p:Sprite) : void
      {
         if(p == null) { return; }
         while(p.numChildren > 0) { p.removeChildAt(0); }
         p.graphics.clear();
      }

      // Purpose: original Horizon vector mark. Cached as drawn geometry, not a runtime texture.
      private function hzcrIcon(p:Sprite, kind:String, x:Number, y:Number, size:Number, col:uint) : void
      {
         var s:Sprite = new Sprite();
         s.mouseEnabled = false;
         s.mouseChildren = false;
         var inset:Number = Math.max(2, size * 0.12);
         s.x = x + inset;
         s.y = y + inset;
         var g:* = s.graphics;
         var m:Number = size - Math.max(2, size * 0.12) * 2;
         if(m < 8) { m = 8; }
         // Keep the stroke inside the sprite. A stroke centered on the path clips at the well edge.
         g.lineStyle(Math.max(1, m / 18), col, 1);
         if(kind == "crew" || kind == "elite" || kind == "companion")
         {
            g.drawCircle(m * 0.50, m * 0.32, m * 0.16);
            g.moveTo(m * 0.22, m * 0.82);
            g.curveTo(m * 0.50, m * 0.48, m * 0.78, m * 0.82);
            if(kind == "elite")
            {
               g.moveTo(m * 0.50, m * 0.08);
               g.lineTo(m * 0.58, m * 0.22);
               g.lineTo(m * 0.42, m * 0.22);
               g.lineTo(m * 0.50, m * 0.08);
            }
            if(kind == "companion")
            {
               g.moveTo(m * 0.78, m * 0.18);
               g.lineTo(m * 0.84, m * 0.30);
               g.lineTo(m * 0.72, m * 0.30);
               g.lineTo(m * 0.78, m * 0.18);
            }
         }
         else if(kind == "ship")
         {
            g.moveTo(m * 0.12, m * 0.58);
            g.lineTo(m * 0.50, m * 0.22);
            g.lineTo(m * 0.88, m * 0.58);
            g.lineTo(m * 0.70, m * 0.58);
            g.lineTo(m * 0.70, m * 0.78);
            g.lineTo(m * 0.30, m * 0.78);
            g.lineTo(m * 0.30, m * 0.58);
            g.lineTo(m * 0.12, m * 0.58);
         }
         else if(kind == "outpost")
         {
            g.drawRect(m * 0.22, m * 0.42, m * 0.56, m * 0.36);
            g.moveTo(m * 0.18, m * 0.42);
            g.lineTo(m * 0.50, m * 0.18);
            g.lineTo(m * 0.82, m * 0.42);
         }
         else if(kind == "unassigned")
         {
            g.drawCircle(m * 0.50, m * 0.50, m * 0.28);
            g.moveTo(m * 0.32, m * 0.50);
            g.lineTo(m * 0.68, m * 0.50);
         }
         else if(kind == "roster")
         {
            g.drawRect(m * 0.18, m * 0.20, m * 0.64, m * 0.16);
            g.drawRect(m * 0.18, m * 0.42, m * 0.64, m * 0.16);
            g.drawRect(m * 0.18, m * 0.64, m * 0.64, m * 0.16);
         }
         else if(kind == "board")
         {
            g.drawRect(m * 0.16, m * 0.22, m * 0.20, m * 0.56);
            g.drawRect(m * 0.40, m * 0.22, m * 0.20, m * 0.56);
            g.drawRect(m * 0.64, m * 0.22, m * 0.20, m * 0.56);
         }
         else if(kind == "matrix")
         {
            g.drawRect(m * 0.18, m * 0.18, m * 0.26, m * 0.26);
            g.drawRect(m * 0.56, m * 0.18, m * 0.26, m * 0.26);
            g.drawRect(m * 0.18, m * 0.56, m * 0.26, m * 0.26);
            g.drawRect(m * 0.56, m * 0.56, m * 0.26, m * 0.26);
         }
         else if(kind == "search")
         {
            g.drawCircle(m * 0.42, m * 0.42, m * 0.22);
            g.moveTo(m * 0.58, m * 0.58);
            g.lineTo(m * 0.82, m * 0.82);
         }
         else if(kind == "assign")
         {
            g.drawRect(m * 0.18, m * 0.28, m * 0.40, m * 0.44);
            g.moveTo(m * 0.48, m * 0.50);
            g.lineTo(m * 0.82, m * 0.50);
            g.lineTo(m * 0.68, m * 0.36);
            g.moveTo(m * 0.82, m * 0.50);
            g.lineTo(m * 0.68, m * 0.64);
         }
         else if(kind == "unassign")
         {
            g.drawRect(m * 0.42, m * 0.28, m * 0.40, m * 0.44);
            g.moveTo(m * 0.52, m * 0.50);
            g.lineTo(m * 0.18, m * 0.50);
            g.lineTo(m * 0.32, m * 0.36);
            g.moveTo(m * 0.18, m * 0.50);
            g.lineTo(m * 0.32, m * 0.64);
         }
         else if(kind == "pilot")
         {
            g.moveTo(m * 0.50, m * 0.16);
            g.lineTo(m * 0.78, m * 0.78);
            g.lineTo(m * 0.50, m * 0.62);
            g.lineTo(m * 0.22, m * 0.78);
            g.lineTo(m * 0.50, m * 0.16);
         }
         else if(kind == "ballistic")
         {
            g.drawRect(m * 0.18, m * 0.42, m * 0.50, m * 0.16);
            g.moveTo(m * 0.68, m * 0.42);
            g.lineTo(m * 0.86, m * 0.50);
            g.lineTo(m * 0.68, m * 0.58);
         }
         else if(kind == "laser")
         {
            g.moveTo(m * 0.18, m * 0.70);
            g.lineTo(m * 0.78, m * 0.22);
            g.moveTo(m * 0.62, m * 0.22);
            g.lineTo(m * 0.82, m * 0.22);
            g.lineTo(m * 0.82, m * 0.42);
         }
         else if(kind == "missile")
         {
            g.moveTo(m * 0.22, m * 0.70);
            g.lineTo(m * 0.70, m * 0.22);
            g.lineTo(m * 0.78, m * 0.30);
            g.lineTo(m * 0.30, m * 0.78);
            g.lineTo(m * 0.22, m * 0.70);
         }
         else if(kind == "particle")
         {
            g.drawCircle(m * 0.50, m * 0.50, m * 0.12);
            g.drawCircle(m * 0.50, m * 0.50, m * 0.28);
         }
         else if(kind == "shield")
         {
            g.moveTo(m * 0.50, m * 0.16);
            g.lineTo(m * 0.80, m * 0.30);
            g.lineTo(m * 0.74, m * 0.62);
            g.lineTo(m * 0.50, m * 0.84);
            g.lineTo(m * 0.26, m * 0.62);
            g.lineTo(m * 0.20, m * 0.30);
            g.lineTo(m * 0.50, m * 0.16);
         }
         else if(kind == "engine")
         {
            g.drawRect(m * 0.28, m * 0.22, m * 0.44, m * 0.36);
            g.moveTo(m * 0.34, m * 0.58);
            g.lineTo(m * 0.28, m * 0.82);
            g.moveTo(m * 0.50, m * 0.58);
            g.lineTo(m * 0.50, m * 0.84);
            g.moveTo(m * 0.66, m * 0.58);
            g.lineTo(m * 0.72, m * 0.82);
         }
         else if(kind == "payload")
         {
            g.drawRect(m * 0.22, m * 0.34, m * 0.56, m * 0.42);
            g.moveTo(m * 0.22, m * 0.34);
            g.lineTo(m * 0.50, m * 0.18);
            g.lineTo(m * 0.78, m * 0.34);
         }
         else if(kind == "engineer")
         {
            g.drawCircle(m * 0.50, m * 0.50, m * 0.16);
            g.moveTo(m * 0.50, m * 0.18);
            g.lineTo(m * 0.50, m * 0.30);
            g.moveTo(m * 0.50, m * 0.70);
            g.lineTo(m * 0.50, m * 0.82);
            g.moveTo(m * 0.18, m * 0.50);
            g.lineTo(m * 0.30, m * 0.50);
            g.moveTo(m * 0.70, m * 0.50);
            g.lineTo(m * 0.82, m * 0.50);
         }
         else if(kind == "science")
         {
            g.drawCircle(m * 0.50, m * 0.38, m * 0.16);
            g.moveTo(m * 0.50, m * 0.54);
            g.lineTo(m * 0.50, m * 0.78);
            g.moveTo(m * 0.36, m * 0.78);
            g.lineTo(m * 0.64, m * 0.78);
         }
         else if(kind == "medical")
         {
            g.drawRect(m * 0.42, m * 0.20, m * 0.16, m * 0.60);
            g.drawRect(m * 0.20, m * 0.42, m * 0.60, m * 0.16);
         }
         else if(kind == "scavenge")
         {
            g.drawRect(m * 0.22, m * 0.38, m * 0.56, m * 0.40);
            g.moveTo(m * 0.22, m * 0.38);
            g.lineTo(m * 0.50, m * 0.18);
            g.lineTo(m * 0.78, m * 0.38);
            g.moveTo(m * 0.50, m * 0.48);
            g.lineTo(m * 0.50, m * 0.68);
         }
         else if(kind == "lift")
         {
            g.moveTo(m * 0.18, m * 0.50);
            g.lineTo(m * 0.82, m * 0.50);
            g.drawRect(m * 0.14, m * 0.34, m * 0.12, m * 0.32);
            g.drawRect(m * 0.74, m * 0.34, m * 0.12, m * 0.32);
         }
         else if(kind == "astro")
         {
            g.drawCircle(m * 0.50, m * 0.50, m * 0.10);
            g.moveTo(m * 0.16, m * 0.50);
            g.curveTo(m * 0.50, m * 0.28, m * 0.84, m * 0.50);
            g.curveTo(m * 0.50, m * 0.72, m * 0.16, m * 0.50);
         }
         else if(kind == "demo")
         {
            g.moveTo(m * 0.50, m * 0.16);
            g.lineTo(m * 0.78, m * 0.70);
            g.lineTo(m * 0.22, m * 0.70);
            g.lineTo(m * 0.50, m * 0.16);
            g.moveTo(m * 0.50, m * 0.36);
            g.lineTo(m * 0.50, m * 0.52);
            g.drawCircle(m * 0.50, m * 0.62, m * 0.04);
         }
         else if(kind == "lead")
         {
            g.moveTo(m * 0.22, m * 0.62);
            g.lineTo(m * 0.50, m * 0.28);
            g.lineTo(m * 0.78, m * 0.62);
            g.moveTo(m * 0.30, m * 0.74);
            g.lineTo(m * 0.70, m * 0.74);
         }
         else if(kind == "stealth")
         {
            g.drawCircle(m * 0.50, m * 0.46, m * 0.22);
            g.moveTo(m * 0.28, m * 0.70);
            g.lineTo(m * 0.72, m * 0.28);
         }
         else if(kind == "lock")
         {
            g.drawRect(m * 0.28, m * 0.46, m * 0.44, m * 0.32);
            g.moveTo(m * 0.36, m * 0.46);
            g.lineTo(m * 0.36, m * 0.32);
            g.curveTo(m * 0.50, m * 0.16, m * 0.64, m * 0.32);
            g.lineTo(m * 0.64, m * 0.46);
         }
         else if(kind == "gastro")
         {
            g.moveTo(m * 0.22, m * 0.42);
            g.curveTo(m * 0.50, m * 0.82, m * 0.78, m * 0.42);
            g.moveTo(m * 0.34, m * 0.28);
            g.lineTo(m * 0.34, m * 0.42);
            g.moveTo(m * 0.50, m * 0.22);
            g.lineTo(m * 0.50, m * 0.42);
         }
         else if(kind == "botany")
         {
            g.moveTo(m * 0.50, m * 0.78);
            g.lineTo(m * 0.50, m * 0.40);
            g.moveTo(m * 0.50, m * 0.46);
            g.curveTo(m * 0.22, m * 0.40, m * 0.28, m * 0.22);
            g.moveTo(m * 0.50, m * 0.52);
            g.curveTo(m * 0.78, m * 0.44, m * 0.72, m * 0.24);
         }
         else if(kind == "survey")
         {
            g.drawCircle(m * 0.46, m * 0.46, m * 0.22);
            g.moveTo(m * 0.62, m * 0.62);
            g.lineTo(m * 0.80, m * 0.80);
            g.moveTo(m * 0.46, m * 0.32);
            g.lineTo(m * 0.46, m * 0.60);
            g.moveTo(m * 0.32, m * 0.46);
            g.lineTo(m * 0.60, m * 0.46);
         }
         else
         {
            // Modded or unknown skills get a plain badge, not the old crosshair.
            g.drawRoundRect(m * 0.22, m * 0.22, m * 0.56, m * 0.56, 6, 6);
            g.drawCircle(m * 0.50, m * 0.50, m * 0.08);
         }
         p.addChild(s);
      }

      // Purpose: map a crew skill name to a Horizon mark. Unknown and mod skills use the category fallback.
      private function hzcrSkillKind(sk:Object) : String
      {
         var n:String = sk != null && sk.sName != null ? String(sk.sName).toLowerCase() : "";
         if(n.indexOf("pilot") >= 0) { return "pilot"; }
         if(n.indexOf("ballistic") >= 0) { return "ballistic"; }
         if(n.indexOf("laser") >= 0) { return "laser"; }
         if(n.indexOf("missile") >= 0) { return "missile"; }
         if(n.indexOf("particle") >= 0) { return "particle"; }
         if(n.indexOf("shield") >= 0) { return "shield"; }
         if(n.indexOf("engine") >= 0) { return "engine"; }
         if(n.indexOf("payload") >= 0) { return "payload"; }
         if(n.indexOf("scaveng") >= 0) { return "scavenge"; }
         if(n.indexOf("weight") >= 0 || n.indexOf("lift") >= 0) { return "lift"; }
         if(n.indexOf("astro") >= 0) { return "astro"; }
         if(n.indexOf("demol") >= 0) { return "demo"; }
         if(n.indexOf("leader") >= 0 || n.indexOf("command") >= 0) { return "lead"; }
         if(n.indexOf("stealth") >= 0 || n.indexOf("conceal") >= 0) { return "stealth"; }
         if(n.indexOf("security") >= 0 || n.indexOf("theft") >= 0) { return "lock"; }
         if(n.indexOf("gastro") >= 0 || n.indexOf("cuisine") >= 0) { return "gastro"; }
         if(n.indexOf("botany") >= 0) { return "botany"; }
         if(n.indexOf("survey") >= 0) { return "survey"; }
         if(n.indexOf("engineer") >= 0 || n.indexOf("engineering") >= 0) { return "engineer"; }
         if(n.indexOf("medic") >= 0 || n.indexOf("wellness") >= 0) { return "medical"; }
         if(n.indexOf("zoo") >= 0 || n.indexOf("geo") >= 0 || n.indexOf("chem") >= 0 || n.indexOf("research") >= 0) { return "science"; }
         return "skill";
      }

      // Purpose: a skill slot is drawable only when the game gave it a name.
      // Empty slots produced a ghost chip with a fallback icon and blank rank pips.
      private function hzcrSkillOk(sk:Object) : Boolean
      {
         if(sk == null || sk.sName == null) { return false; }
         var n:String = String(sk.sName);
         while(n.length > 0 && (n.charAt(0) == " " || n.charAt(n.length - 1) == " "))
         {
            if(n.charAt(0) == " ") { n = n.substr(1); }
            else { n = n.substr(0, n.length - 1); }
         }
         return n.length > 0;
      }

      private function hzcrSkillWell(p:Sprite, sk:Object, x:Number, y:Number, well:Number, active:Boolean) : void
      {
         // A plain well, not the shadowed panel helper. The shadow and the old gold
         // active outline were clipped by the row and read as broken icon borders.
         var box:Sprite = new Sprite();
         box.mouseEnabled = false;
         box.mouseChildren = false;
         box.graphics.beginFill(this.hzcrPanel, 0.95);
         box.graphics.drawRoundRect(0, 0, well, well, 6, 6);
         box.graphics.endFill();
         // Inset the stroke so the well border closes inside the badge.
         box.graphics.lineStyle(1, active ? this.hzcrAccent : this.hzcrEdge(), active ? 0.95 : 0.75);
         box.graphics.drawRoundRect(1.5, 1.5, well - 3, well - 3, 5, 5);
         box.x = x;
         box.y = y;
         p.addChild(box);
         this.hzcrIcon(box, this.hzcrSkillKind(sk), 4, 4, well - 8, active ? this.hzcrAccent : this.hzcrMute);
      }

      private function hzcrRankDots(p:Sprite, rank:int, x:Number, y:Number, active:Boolean) : void
      {
         var n:int = rank;
         if(n < 1) { n = 1; }
         if(n > 4) { n = 4; }
         var i:int = 0;
         while(i < 4)
         {
            var d:Sprite = new Sprite();
            d.mouseEnabled = false;
            if(i < n)
            {
               d.graphics.beginFill(active ? this.hzcrAccent : this.hzcrTextCol, 1);
               d.graphics.drawCircle(0, 0, 3.4);
               d.graphics.endFill();
            }
            else
            {
               d.graphics.lineStyle(1.4, this.hzcrMute, 0.95);
               d.graphics.drawCircle(0, 0, 3.2);
            }
            d.x = x + i * 10;
            d.y = y;
            p.addChild(d);
            i++;
         }
      }

      // Purpose: keep a long skill name inside the row. The detail panel still shows the full name.
      private function hzcrEllipsis(label:String, width:Number, size:int) : String
      {
         if(label == null) { return ""; }
         var maxChars:int = int(width / Math.max(6, size * 0.55));
         if(maxChars < 4) { maxChars = 4; }
         if(label.length <= maxChars) { return label; }
         return label.substr(0, maxChars - 1) + "...";
      }

      private function hzcrLum(c:uint) : Number
      {
         var r:Number = ((c >> 16) & 255) / 255;
         var g:Number = ((c >> 8) & 255) / 255;
         var b:Number = (c & 255) / 255;
         return 0.2126 * r + 0.7152 * g + 0.0722 * b;
      }

      private function hzcrSummary() : String
      {
         var total:int = this.hzcrCrew != null ? this.hzcrCrew.length : 0;
         var assigned:int = 0;
         var unassigned:int = 0;
         var i:int = 0;
         while(this.hzcrCrew != null && i < this.hzcrCrew.length)
         {
            if(int(this.hzcrCrew[i].uAssignmentType) == ShipCrewUtils.ASSIGNMENT_TYPE_UNASSIGNED) { unassigned++; }
            else { assigned++; }
            i++;
         }
         var line:String = this.hzcrT("total", "TOTAL") + " " + String(total) + "   " + this.hzcrT("assigned", "ASSIGNED") + " " + String(assigned) + "   " + this.hzcrT("unassigned", "UNASSIGNED") + " " + String(unassigned);
         if(this.hzcrDest != null && this.hzcrDest.length > 0)
         {
            var occ:int = 0;
            var tot:int = 0;
            var known:Boolean = true;
            i = 0;
            while(i < this.hzcrDest.length)
            {
               var d:Object = this.hzcrDest[i];
               if(d == null || d.uOccupiedCrewSlots === undefined || d.uTotalCrewSlots === undefined) { known = false; break; }
               occ += int(d.uOccupiedCrewSlots);
               tot += int(d.uTotalCrewSlots);
               i++;
            }
            if(known && tot > 0) { line += "   " + this.hzcrT("slotCost", "SLOTS") + " " + String(occ) + "/" + String(tot); }
         }
         return line;
      }

      private function hzcrDraw() : void
      {
         if(!this.hzcrOn || this.hzcrRoot == null) { return; }
         this.hzcrBindStage();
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
         this.hzcrHead = null;
         this.hzcrSearchTf = null;
         this.hzcrSearchCaret = null;
         this.hzcrModeBtns = [];
         this.hzcrFiltBtns = [];
         var W:Number = this.hzcrSW;
         var H:Number = this.hzcrSH;
         var sc:Number = HZCR_LRG ? 1.07 : 1;
         this.hzcrChrome.graphics.beginFill(0x05080C, 1);
         this.hzcrChrome.graphics.drawRect(0, 0, W, H);
         this.hzcrChrome.graphics.endFill();
         // One header card holds the title, search, sort, views, and filters.
         // Loose controls on the backdrop were the Ship Builder mismatch.
         var head:Sprite = this.hzcrGlass(this.hzcrChrome, 28, 16, W - 56, 176);
         head.name = "hzcrHeadCard";
         this.hzcrHead = head;
         this.hzcrText(head, this.hzcrT("title", "CREW ROSTER"), 18, 10, 420, int(22 * sc), this.hzcrTextCol, true);
         this.hzcrText(head, this.hzcrSummary(), 18, 38, W - 120, int(12 * sc), this.hzcrMute, false);

         var modes:Array = [this.hzcrT("viewRoster", "ROSTER"), this.hzcrT("viewBoard", "BOARD"), this.hzcrT("viewMatrix", "MATRIX")];
         var kinds:Array = ["roster", "board", "matrix"];
         var mx:Number = 18;
         var i:int = 0;
         while(i < modes.length)
         {
            var on:Boolean = this.hzcrMode == i;
            var mb:Sprite = this.hzcrPill(head, mx, 104, 128, 28, on ? this.hzcrAccent : 0x101820, on ? 0.22 : 0.95, on ? this.hzcrAccent : this.hzcrEdge(), 0.9);
            this.hzcrIcon(mb, String(kinds[i]), 8, 4, 20, on ? this.hzcrAccent : this.hzcrTextCol);
            this.hzcrText(mb, String(modes[i]), 32, 5, 88, 12, this.hzcrTextCol, on);
            mb.name = "mode" + i;
            mb.addEventListener(MouseEvent.CLICK, this.hzcrClickMode);
            this.hzcrModeBtns.push(mb);
            mx += 136;
            i++;
         }

         var filts:Array = [this.hzcrT("filtAll", "ALL"), this.hzcrT("filtShip", "SHIP"), this.hzcrT("filtCurrent", "CURRENT OUTPOST"), this.hzcrT("filtOutpost", "OUTPOST"), this.hzcrT("filtUnassigned", "UNASSIGNED")];
         var fx:Number = 18;
         var f:int = 0;
         while(f < filts.length)
         {
            var fw:Number = 28 + String(filts[f]).length * 8;
            var fon:Boolean = this.hzcrFilt == f;
            var fb:Sprite = this.hzcrPill(head, fx, 140, fw, 26, fon ? this.hzcrAccent : 0x101820, fon ? 0.22 : 0.95, fon ? this.hzcrAccent : this.hzcrEdge(), 0.9);
            this.hzcrText(fb, String(filts[f]), 10, 4, fw - 16, 11, this.hzcrTextCol, fon);
            fb.name = "filt" + f;
            fb.addEventListener(MouseEvent.CLICK, this.hzcrClickFilt);
            this.hzcrFiltBtns.push(fb);
            fx += fw + 8;
            f++;
         }
         var sortLab:String = this.hzcrT("sort", "SORT") + ": " + (this.hzcrSort == 1 ? this.hzcrT("colAssign", "ASSIGNMENT") : this.hzcrT("colName", "NAME"));
         var sortBtn:Sprite = this.hzcrBtn(head, W - 56 - 248, 62, 230, 34, 0x101820, 0.95, this.hzcrEdge(), 0.9);
         sortBtn.name = "hzcrSortBtn";
         this.hzcrText(sortBtn, sortLab, 12, 8, 188, 12, this.hzcrTextCol, false);
         sortBtn.graphics.lineStyle(1.6, this.hzcrMute, 1);
         sortBtn.graphics.moveTo(206, 13);
         sortBtn.graphics.lineTo(212, 20);
         sortBtn.graphics.lineTo(218, 13);
         sortBtn.addEventListener(MouseEvent.CLICK, this.hzcrClickSort);
         this.hzcrPaintSearch();
         this.hzcrText(this.hzcrChrome, this.hzcrT("hint", "ASSIGN opens the Horizon popup. 1 2 3 or Y switches views. BACK closes."), 28, H - 32, 1100, 12, this.hzcrMute, false);
      }

      // Purpose: update the search label and caret without rebuilding the header.
      // A full search rebuild on every keystroke was the slow, awkward typing path.
      private function hzcrSearchSync() : void
      {
         if(this.hzcrSearchTf == null || this.hzcrSearchPaintOn != this.hzcrSearchOn)
         {
            this.hzcrPaintSearch();
            return;
         }
         var shown:String = this.hzcrQuery.length > 0 ? this.hzcrQuery : (this.hzcrSearchOn ? "" : this.hzcrT("search", "Search crew, skills, assignments..."));
         this.hzcrSearchTf.text = shown;
         this.hzcrSearchTf.setTextFormat(new TextFormat(this.hzcrFont, 13, this.hzcrSearchOn || this.hzcrQuery.length > 0 ? this.hzcrTextCol : this.hzcrMute, false));
         if(this.hzcrSearchCaret != null)
         {
            this.hzcrSearchCaret.visible = this.hzcrSearchOn;
            this.hzcrSearchCaret.x = 36 + Math.min(400, this.hzcrSearchTf.textWidth + 2);
         }
      }

      private function hzcrPaintSearch() : void
      {
         if(this.hzcrHead == null) { return; }
         var old:* = this.hzcrHead.getChildByName("hzcrSearchBox");
         if(old != null) { this.hzcrHead.removeChild(old); }
         var search:Sprite = this.hzcrBtn(this.hzcrHead, 18, 62, 520, 34, 0x0E1419, 1, this.hzcrSearchOn ? this.hzcrAccent : this.hzcrEdge(), 1);
         search.name = "hzcrSearchBox";
         search.addEventListener(MouseEvent.CLICK, this.hzcrClickSearch);
         this.hzcrIcon(search, "search", 8, 7, 20, this.hzcrSearchOn ? this.hzcrAccent : this.hzcrMute);
         var shown:String = this.hzcrQuery.length > 0 ? this.hzcrQuery : (this.hzcrSearchOn ? "" : this.hzcrT("search", "Search crew, skills, assignments..."));
         this.hzcrSearchTf = this.hzcrText(search, shown, 34, 7, 430, 13, this.hzcrSearchOn || this.hzcrQuery.length > 0 ? this.hzcrTextCol : this.hzcrMute, false);
         var caret:Sprite = new Sprite();
         caret.mouseEnabled = false;
         caret.graphics.beginFill(this.hzcrAccent, 1);
         caret.graphics.drawRect(0, 0, 2, 18);
         caret.graphics.endFill();
         caret.x = 36 + Math.min(400, this.hzcrSearchTf.textWidth + 2);
         caret.y = 8;
         caret.visible = this.hzcrSearchOn;
         search.addChild(caret);
         this.hzcrSearchCaret = caret;
         var key:Sprite = this.hzcrBox(search, 482, 5, 28, 24, 0x101820, 1, this.hzcrEdge(), 0.9);
         key.mouseEnabled = false;
         key.mouseChildren = false;
         this.hzcrText(key, "/", 9, 2, 14, 13, this.hzcrMute, true);
         this.hzcrSearchPaintOn = this.hzcrSearchOn;
      }

      private function hzcrListGeom() : Object
      {
         var detailW:Number = this.hzcrDetailOn ? this.hzcrDetailW : 48;
         // Leave a clear seam for the fold handle so the roster and profile cards do not touch.
         var foldW:Number = 10;
         var gap:Number = 8;
         var leftW:Number = this.hzcrSW - detailW - 28 - gap - foldW - gap - 28;
         if(leftW < 420) { leftW = 420; }
         var top:Number = 204;
         var listH:Number = this.hzcrSH - top - 48;
         var foldX:Number = 28 + leftW + gap;
         var rightX:Number = foldX + foldW + gap;
         return {"detailW":detailW,"leftW":leftW,"top":top,"listH":listH,"rightX":rightX,"foldX":foldX,"foldW":foldW};
      }

      private function hzcrPaintList() : void
      {
         if(this.hzcrListHost == null) { return; }
         this.hzcrClear(this.hzcrListHost);
         var g:Object = this.hzcrListGeom();
         var left:Sprite = this.hzcrGlass(this.hzcrListHost, 28, Number(g.top), Number(g.leftW), Number(g.listH));
         left.scrollRect = new Rectangle(0, 0, Number(g.leftW), Number(g.listH));
         left.graphics.beginFill(this.hzcrAccent, 1);
         left.graphics.drawRect(0, 16, 3, Number(g.listH) - 32);
         left.graphics.endFill();
         var nameW:Number = Number(g.leftW) * 0.18;
         var asgW:Number = Number(g.leftW) * 0.16;
         this.hzcrText(left, this.hzcrT("colName", "NAME"), 16, 8, nameW, 11, this.hzcrMute, true);
         this.hzcrText(left, this.hzcrT("colAssign", "ASSIGNMENT"), 16 + nameW, 8, asgW, 11, this.hzcrMute, true);
         this.hzcrText(left, this.hzcrT("colSkills", "SKILLS"), 16 + nameW + asgW, 8, Number(g.leftW) - nameW - asgW - 28, 11, this.hzcrMute, true);
         if(this.hzcrView == null || this.hzcrView.length == 0)
         {
            this.hzcrText(left, this.hzcrT("noCrew", "No crew match this filter."), 16, 40, Number(g.leftW) - 32, 14, this.hzcrMute, false);
            return;
         }
         var rowH:Number = 58;
         this.hzcrRowsVis = int((Number(g.listH) - 36) / rowH);
         if(this.hzcrRowsVis < 4) { this.hzcrRowsVis = 4; }
         var y:Number = 32;
         var i:int = this.hzcrScroll;
         var drawn:int = 0;
         var selInk:uint = this.hzcrTextCol;
         while(i < this.hzcrView.length && drawn < this.hzcrRowsVis && y + rowH < Number(g.listH) - 8)
         {
            var row:Object = this.hzcrView[i];
            if(row.kind == "h")
            {
               var head:Sprite = this.hzcrBox(left, 12, y, Number(g.leftW) - 24, 24, this.hzcrPanel, 0.9, this.hzcrEdge(), 0.6);
               var cap:String = String(row.cap != null ? row.cap : "");
               this.hzcrText(head, String(row.title) + "  " + String(row.count) + (cap.length > 0 ? "   " + cap : ""), 10, 3, Number(g.leftW) - 44, 12, this.hzcrAccent, true);
               y += 28;
            }
            else
            {
               var c:Object = row.c;
               var sel:Boolean = i == this.hzcrSel;
               var alt:Boolean = (drawn % 2) == 1;
               var fill:uint = sel ? this.hzcrSelectFill() : (alt ? this.hzcrLift(this.hzcrCard) : this.hzcrCard);
               var card:Sprite = this.hzcrBtn(left, 12, y, Number(g.leftW) - 24, rowH - 6, fill, sel ? 0.96 : this.hzcrCardA, this.hzcrEdge(), sel ? 0.7 : 0.45);
               if(sel)
               {
                  card.graphics.beginFill(this.hzcrAccent, 1);
                  card.graphics.drawRect(2, 6, 3, rowH - 18);
                  card.graphics.endFill();
               }
               var ink:uint = sel ? selInk : this.hzcrTextCol;
               var mute:uint = sel ? selInk : this.hzcrMute;
               if(this.hzcrCols.name != false)
               {
                  this.hzcrIcon(card, this.hzcrTypeKind(c), 8, 10, 28, sel ? selInk : this.hzcrAccent);
                  this.hzcrText(card, String(c.sName != null ? c.sName : ""), 42, 6, nameW - 50, 14, ink, true);
                  this.hzcrText(card, this.hzcrTypeName(c), 42, 28, nameW - 50, 11, mute, false);
               }
               if(this.hzcrCols.assign != false)
               {
                  var ak:String = this.hzcrAssignKind(c);
                  this.hzcrIcon(card, ak, nameW, 14, 22, ak == "unassigned" ? mute : this.hzcrAccent);
                  var badge:String = String(c.sAssignment != null && String(c.sAssignment).length > 0 ? c.sAssignment : this.hzcrT("unassigned", "UNASSIGNED"));
                  this.hzcrText(card, badge, nameW + 26, 6, asgW - 34, 13, ink, false);
                  this.hzcrText(card, this.hzcrLoc(c), nameW + 26, 26, asgW - 34, 11, mute, false);
               }
               if(this.hzcrCols.skills != false && c.aSkills != null)
               {
                  var sx:Number = nameW + asgW;
                  var s:int = 0;
                  var skillN:int = 0;
                  var scan:int = 0;
                  while(scan < c.aSkills.length) { if(this.hzcrSkillOk(c.aSkills[scan])) { skillN++; } scan++; }
                  var skillRoom:Number = Number(g.leftW) - sx - 28;
                  var skillW:Number = skillN > 0 ? skillRoom / skillN : 160;
                  if(skillW < 148) { skillW = 148; }
                  if(skillW > 210) { skillW = 210; }
                  while(s < c.aSkills.length && sx + 48 < Number(g.leftW) - 20)
                  {
                     var sk:Object = c.aSkills[s];
                     if(!this.hzcrSkillOk(sk)) { s++; continue; }
                     var active:Boolean = this.hzcrSkillActive(c, sk);
                     this.hzcrSkillWell(card, sk, sx, 8, 32, active);
                     var label:String = String(sk.sName);
                     var rank:int = sk.uRank != null ? int(sk.uRank) : 1;
                     this.hzcrText(card, this.hzcrEllipsis(label, skillW - 52, 11), sx + 40, 6, skillW - 48, 11, active ? ink : mute, false);
                     this.hzcrRankDots(card, rank, sx + 42, 36, active);
                     sx += skillW;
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
         var right:Sprite = this.hzcrGlass(this.hzcrDetailHost, rightX, Number(g.top), detailW, Number(g.listH));
         right.scrollRect = new Rectangle(0, 0, detailW, Number(g.listH));
         right.graphics.beginFill(this.hzcrAccent, 1);
         right.graphics.drawRect(0, 14, 3, Number(g.listH) - 28);
         right.graphics.endFill();
         var fold:Sprite = this.hzcrBtn(this.hzcrDetailHost, Number(g.foldX), Number(g.top) + 16, Number(g.foldW), Number(g.listH) - 32, this.hzcrCard, 0.7, this.hzcrEdge(), 0.7);
         fold.name = "hzcrFoldBtn";
         fold.addEventListener(MouseEvent.CLICK, this.hzcrClickFold);
         if(!this.hzcrDetailOn)
         {
            this.hzcrText(right, ">", 16, 20, 20, 16, this.hzcrAccent, true);
            return;
         }
         var c:Object = this.hzcrSelected();
         this.hzcrText(right, this.hzcrT("profile", "CREW PROFILE"), 18, 10, detailW - 36, 12, this.hzcrMute, true);
         if(c == null) { return; }
         this.hzcrIcon(right, this.hzcrTypeKind(c), 18, 32, 44, this.hzcrAccent);
         this.hzcrText(right, String(c.sName != null ? c.sName : ""), 72, 32, detailW - 92, 20, this.hzcrTextCol, true);
         this.hzcrText(right, this.hzcrTypeName(c), 72, 56, detailW - 92, 13, this.hzcrMute, false);
         var assigned:Boolean = int(c.uAssignmentType) != ShipCrewUtils.ASSIGNMENT_TYPE_UNASSIGNED;
         var badge:Sprite = this.hzcrBox(right, 18, 86, 150, 24, assigned ? 0x16302A : 0x1A242C, 0.95, assigned ? 0x6FE3A6 : this.hzcrEdge(), 0.8);
         this.hzcrText(badge, assigned ? this.hzcrT("assigned", "ASSIGNED") : this.hzcrT("unassigned", "UNASSIGNED"), 10, 3, 130, 11, assigned ? 0x6FE3A6 : this.hzcrMute, true);
         var kindBadge:Sprite = this.hzcrBox(right, 176, 86, 160, 24, 0x101820, 0.95, this.hzcrEdge(), 0.8);
         this.hzcrIcon(kindBadge, this.hzcrAssignKind(c), 6, 2, 18, this.hzcrAccent);
         this.hzcrText(kindBadge, String(c.sAssignment != null && String(c.sAssignment).length > 0 ? c.sAssignment : this.hzcrT("unassigned", "UNASSIGNED")), 28, 3, 124, 11, this.hzcrTextCol, false);
         this.hzcrText(right, this.hzcrLoc(c), 18, 116, detailW - 36, 12, this.hzcrMute, false);
         var flags:String = "";
         if(Boolean(c.bNew)) { flags += this.hzcrT("new", "NEW") + "  "; }
         if(Boolean(c.bReassignDisabled)) { flags += this.hzcrT("locked", "REASSIGN DISABLED") + "  "; }
         if(c.bCurrent !== undefined && c.bCurrent !== null && Boolean(c.bCurrent)) { flags += this.hzcrT("here", "CURRENT OUTPOST") + "  "; }
         if(c.uSlotCost !== undefined && c.uSlotCost !== null) { flags += this.hzcrT("slotCost", "SLOTS") + " " + String(c.uSlotCost); }
         this.hzcrText(right, flags, 18, 134, detailW - 36, 12, this.hzcrAccent, false);
         this.hzcrText(right, this.hzcrT("skills", "SKILLS"), 18, 156, 200, 12, this.hzcrMute, true);
         var y:Number = 176;
         if(c.aSkills != null)
         {
            var i:int = 0;
            while(i < c.aSkills.length && y < Number(g.listH) - 118)
            {
               var sk:Object = c.aSkills[i];
               i++;
               if(!this.hzcrSkillOk(sk)) { continue; }
               var active:Boolean = this.hzcrSkillActive(c, sk);
               var desc:String = sk.sDescription != null ? String(sk.sDescription) : "";
               var cardH:Number = desc.length > 0 ? 68 : 50;
               var card:Sprite = this.hzcrBox(right, 18, y, detailW - 36, cardH, this.hzcrPanel, 0.92, this.hzcrEdge(), 0.7);
               this.hzcrSkillWell(card, sk, 8, 6, 36, active);
               this.hzcrText(card, String(sk.sName), 52, 6, detailW - 160, 13, this.hzcrTextCol, true);
               var rankN:int = sk.uRank != null ? int(sk.uRank) : 0;
               this.hzcrText(card, this.hzcrT("rank", "RANK") + " " + String(rankN), 52, 26, 90, 12, this.hzcrMute, false);
               this.hzcrRankDots(card, rankN > 0 ? rankN : 1, 140, 32, active);
               var act:Sprite = this.hzcrBox(card, detailW - 150, 12, 96, 22, active ? 0x16302A : 0x1A242C, 0.95, active ? 0x6FE3A6 : this.hzcrEdge(), 0.75);
               this.hzcrText(act, active ? this.hzcrT("active", "ACTIVE") : this.hzcrT("inactive", "INACTIVE"), 8, 2, 82, 11, active ? 0x6FE3A6 : this.hzcrMute, true);
               if(desc.length > 0) { this.hzcrText(card, desc, 52, 46, detailW - 100, 11, this.hzcrMute, false); }
               y += cardH + 6;
            }
         }
         var btnY:Number = Number(g.listH) - 48;
         var asg:Sprite = this.hzcrBtn(right, 18, btnY, 150, 32, this.hzcrCard, 0.95, this.hzcrAccent, 1);
         asg.name = "hzcrAssignBtn";
         this.hzcrIcon(asg, "assign", 8, 6, 20, this.hzcrTextCol);
         this.hzcrText(asg, this.hzcrT("assign", "ASSIGN"), 32, 6, 110, 13, this.hzcrTextCol, true);
         asg.addEventListener(MouseEvent.CLICK, this.hzcrClickAssign);
         var unas:Sprite = this.hzcrBtn(right, 178, btnY, 160, 32, this.hzcrCard, 0.9, this.hzcrEdge(), 0.9);
         unas.name = "hzcrUnassignBtn";
         this.hzcrIcon(unas, "unassign", 8, 6, 20, this.hzcrTextCol);
         this.hzcrText(unas, this.hzcrT("unassign", "UNASSIGN"), 32, 6, 120, 13, this.hzcrTextCol, true);
         unas.addEventListener(MouseEvent.CLICK, this.hzcrClickUnassign);
      }

      private function hzcrClickSort(e:MouseEvent) : void
      {
         if(this.hzcrMouseActed) { this.hzcrMouseActed = false; return; }
         this.hzcrSort = this.hzcrSort == 0 ? 1 : 0;
         this.hzcrApply();
         this.hzcrPaintChrome();
         this.hzcrPaintList();
      }

      private function hzcrClickMode(e:MouseEvent) : void
      {
         if(this.hzcrMouseActed) { this.hzcrMouseActed = false; return; }
         this.hzcrSetMode(int(String(e.currentTarget.name).substr(4)));
      }
      private function hzcrClickFilt(e:MouseEvent) : void
      {
         if(this.hzcrMouseActed) { this.hzcrMouseActed = false; return; }
         this.hzcrSetFilt(int(String(e.currentTarget.name).substr(4)));
      }
      private function hzcrClickSearch(e:MouseEvent) : void
      {
         if(this.hzcrMouseActed) { this.hzcrMouseActed = false; return; }
         this.hzcrBindStage();
         this.hzcrSearchOn = true;
         this.hzcrSearchRedraw = false;
         this.hzcrPaintSearch();
      }
      private function hzcrClickFold(e:MouseEvent) : void
      {
         if(this.hzcrMouseActed) { this.hzcrMouseActed = false; return; }
         this.hzcrSearchRelease();
         if(this.hzcrDetailOn && e.localX < 16) { this.hzcrDetailOn = false; this.hzcrDraw(); }
         else if(!this.hzcrDetailOn) { this.hzcrDetailOn = true; this.hzcrDraw(); }
         else { this.hzcrDrag = true; }
      }
      private function hzcrClickRow(e:MouseEvent) : void
      {
         if(this.hzcrMouseActed) { this.hzcrMouseActed = false; return; }
         var t0:int = getTimer();
         this.hzcrSearchRelease();
         this.hzcrSel = int(String(e.currentTarget.name).substr(3));
         var sel:Object = this.hzcrSelected();
         this.hzcrSelHandle = sel != null && sel.uHandle != null ? uint(sel.uHandle) : 0;
         this.hzcrMarkViewed();
         this.hzcrPaintList();
         this.hzcrPaintDetail();
         this.hzcrNote("select", t0);
      }
      private function hzcrClickAssign(e:MouseEvent) : void { if(this.hzcrMouseActed) { this.hzcrMouseActed = false; return; } this.hzcrAssign(true); }
      private function hzcrClickUnassign(e:MouseEvent) : void { if(this.hzcrMouseActed) { this.hzcrMouseActed = false; return; } this.hzcrAssign(false); }
      // =================== end Horizon UI Crew Roster ===================
