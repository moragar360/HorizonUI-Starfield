      // ===================== Horizon UI Crew Roster (0.45.0 Unified Polish Step 2) =====================
      // Spliced into vanilla ShipCrewMenu (shipcrewmenu.swf / _lrg, game 1.16.244).
      // Vanilla providers, OpenAssignMenu, ViewedItem, and SkillPatches stay.
      // PreviewSceneRect_mc stays registered and hidden. No 3D placement or frame work.
      // Horizon draws Roster / Board / Matrix, a crew profile, and search.
      // Assign / Unassign open ShipCrewAssignMenu. No ENTER_FRAME, poll, or UI-thread file I/O.
      private static const HZCR_LRG:Boolean = __HZCR_LRG__;
      private static const HZCR_BUILD:String = "0.45.0";
      // Temporary in-game diagnosis. Logs one line per list paint or click. No frame listener.
      private static const HZCR_DEBUG:Boolean = true;
      private var hzcrOn:Boolean = false;
      private var hzcrDbg:String = "";
      private var hzcrPaintStep:String = "";
      private var hzcrSkillFault:String = "";
      private var hzcrUpBusy:Boolean = false;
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
      private var hzcrRootBound:Boolean = false;
      private var hzcrModeBtns:Array = null;
      private var hzcrFiltBtns:Array = null;
      private var hzcrPtrDown:Boolean = false;
      private var hzcrDirty:int = 0;
      private var hzcrSkillFilt:int = 0;
      private var hzcrSortOpen:Boolean = false;
      private var hzcrSortDismiss:Boolean = false;
      private var hzcrSortDir:int = 1;
      private var hzcrCollapsed:Object = null;
      private var hzcrIconLib:LibraryLoader = null;
      private var hzcrIconLibBound:Boolean = false;
      private var hzcrDrawGen:int = 0;
      private var hzcrPressGen:int = 0;
      private var hzcrPressX:int = 0;
      private var hzcrPressY:int = 0;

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
         if(this.hzcrOn) { this.hzcrRequest(8); }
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
         if(this.hzcrOn) { this.hzcrRequest(8); }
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
         // Click and search notes must survive the next list paint. The paint
         // summary is returned only when no input note is waiting.
         // A row fault must reach HorizonUI.log even if an earlier click note is waiting.
         if(this.hzcrDbg != null && this.hzcrDbg.indexOf("dbg=rowfault") == 0) { return this.hzcrDbg; }
         if(this.hzcrProf != null && this.hzcrProf.indexOf("dbg=") != 0 && this.hzcrProf.indexOf("open=") != 0) { return this.hzcrProf; }
         if(this.hzcrDbg != null && this.hzcrDbg.length > 0) { return this.hzcrDbg; }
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
         this.hzcrSearchRefresh();
         this.hzcrPaintSearch();
      }

      // Purpose: search changed the visible roster. Refresh the list and Crew Profile
      // from the stable handle. List-only paints left the profile on the previous crew.
      private function hzcrSearchRefresh() : void
      {
         this.hzcrApply();
         this.hzcrPaintList();
         this.hzcrPaintDetail();
      }

      // Purpose: typed search keys from the same QueueKey path F11 uses.
      // A paint fault must not escape this call. The C++ search capture stays on
      // until the movie reports it released, and an uncaught error leaves the menu frozen.
      public function hzcrSearchKey(code:String) : void
      {
         if(!this.hzcrOn || !this.hzcrSearchOn || code == null) { return; }
         try { this.hzcrSearchKeyDo(code); }
         catch(searchErr:Error)
         {
            if(HZCR_DEBUG) { this.hzcrProf = "search=fault " + String(searchErr.message); }
         }
      }

      private function hzcrSearchKeyDo(code:String) : void
      {
         if(!this.hzcrOn || !this.hzcrSearchOn || code == null) { return; }
         // Record that a key reached the movie before the roster repaint. A later
         // paint fault used to be swallowed, and the log then showed only capture on/off.
         if(HZCR_DEBUG) { this.hzcrProf = "search=key"; }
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
               this.hzcrSearchRefresh();
               this.hzcrSearchSync();
            }
            this.hzcrNote("search", t0);
            return;
         }
         if(code.indexOf("bind:") == 0) { return; }
         // Arrows leave typing mode, keep the query, and move through the matches.
         if(code == "up" || code == "down")
         {
            this.hzcrSearchOn = false;
            this.hzcrSearchRedraw = false;
            this.hzcrMove(code == "up" ? -1 : 1);
            this.hzcrNote("search", t0);
            return;
         }
         // Keyboard Enter never arrives as Accept. WndProc swallows VK_RETURN and
         // FlushCrewSearch calls hzcrSearchKey("ok"). Ignoring "ok" left Search capturing,
         // so the next click arrived as Accept and the crew row was not selected.
         if(code == "ok")
         {
            this.hzcrSearchOn = false;
            this.hzcrSearchRedraw = false;
            this.hzcrSearchRefresh();
            this.hzcrPaintSearch();
            this.hzcrNote("search", t0);
            return;
         }
         if(code.indexOf("ch:") == 0 && code.length == 4)
         {
            this.hzcrQuery += code.charAt(3);
            this.hzcrSearchRefresh();
            this.hzcrSearchSync();
            this.hzcrNote("search", t0);
         }
      }

      private function hzcrNote(kind:String, t0:int) : void
      {
         var dt:int = getTimer() - t0;
         this.hzcrProf = kind + "=" + String(dt) + "ms open=" + String(this.hzcrOpenMs) + "ms rows=" + String(this.hzcrView != null ? this.hzcrView.length : 0);
         // Search scope is logged without the query text. all means the skill pill is paused.
         if(kind == "search") { this.hzcrProf += " scope=" + (this.hzcrQuery.length > 0 ? "all" : "filter"); }
      }

      // Purpose: bind stage input once the movie is actually on stage.
      // Constructor boot often runs before stage exists, which left Search dead on first open.
      private function hzcrBindStage() : void
      {
         // Mission Log binds mouse down and mouse up on the stage only. A second
         // listener on the Horizon root delivered the same mouse up twice: the
         // first release cleared hzcrPressName, and the second logged press=.
         // Bind the stage when it exists. Use the root only while stage is still null.
         if(stage != null)
         {
            if(this.hzcrStageBound) { return; }
            if(this.hzcrRoot != null && this.hzcrRootBound)
            {
               this.hzcrRoot.removeEventListener(MouseEvent.MOUSE_DOWN, this.hzcrOnStageDown);
               this.hzcrRoot.removeEventListener(MouseEvent.MOUSE_UP, this.hzcrOnUp);
               this.hzcrRootBound = false;
            }
            stage.addEventListener(KeyboardEvent.KEY_DOWN, this.hzcrOnKey);
            stage.addEventListener(MouseEvent.MOUSE_WHEEL, this.hzcrOnWheel);
            stage.addEventListener(MouseEvent.MOUSE_MOVE, this.hzcrOnMove);
            // Capture phase. The vanilla tab bar sits on the Board / Matrix row and can
            // take the mouse event before it bubbles to the stage. Mission Log can use
            // the bubble path because its native tabs do not cover those controls.
            stage.addEventListener(MouseEvent.MOUSE_UP, this.hzcrOnUp, true);
            stage.addEventListener(MouseEvent.MOUSE_DOWN, this.hzcrOnStageDown, true);
            this.hzcrStageBound = true;
            return;
         }
         if(this.hzcrRoot == null || this.hzcrRootBound) { return; }
         this.hzcrRoot.addEventListener(MouseEvent.MOUSE_DOWN, this.hzcrOnStageDown);
         this.hzcrRoot.addEventListener(MouseEvent.MOUSE_UP, this.hzcrOnUp);
         this.hzcrRootBound = true;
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
         this.hzcrListHost.mouseChildren = true;
         this.hzcrDetailHost.mouseEnabled = false;
         this.hzcrDetailHost.mouseChildren = true;
         this.hzcrRoot.addChild(this.hzcrChrome);
         this.hzcrRoot.addChild(this.hzcrListHost);
         this.hzcrRoot.addChild(this.hzcrDetailHost);
         addChild(this.hzcrRoot);
         try { BSUIDataManager.Subscribe("ShipCrewAssignData", this.hzcrOnAssignData); } catch(eSub:Error) { }
         this.hzcrBindStage();
         this.hzcrOpenIconLib();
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
      // TabBar_mc is placed over that same header row. The roll-on timeline fades it in
      // after boot, so the named clips are disabled again the same way Mission Log does.
      // PreviewSceneRect_mc stays in the tree and hidden so its 3D rect is not shown.
      private function hzcrHideVanilla() : void
      {
         this.hzcrMuteNative(this.TabBar_mc);
         this.hzcrMuteNative(this.Tabs_mc);
         this.hzcrMuteNative(this.CrewList_mc);
         this.hzcrMuteNative(this.ButtonBar_mc);
         this.hzcrMuteNative(this.Vignette_mc);
         this.hzcrMuteNative(this.PreviewSceneRect_mc);
         this.hzcrMuteNative(this.MenuBackground_mc);
         var i:int = 0;
         while(i < this.numChildren)
         {
            var ch:* = this.getChildAt(i);
            if(ch != null && ch != this.hzcrRoot) { this.hzcrMuteNative(ch); }
            i++;
         }
         // A later vanilla refresh can put a native clip back above the Horizon root.
         if(this.hzcrRoot != null && this.hzcrRoot.parent == this)
         {
            this.setChildIndex(this.hzcrRoot, this.numChildren - 1);
         }
      }

      // Purpose: one native clip cannot stay visible or keep mouse hits.
      // Alpha is cleared because the crew roll-on timeline fades TabBar_mc back in.
      private function hzcrMuteNative(ch:*) : void
      {
         if(ch == null) { return; }
         try { ch.visible = false; } catch(visErr:Error) { }
         try { ch.alpha = 0; } catch(alphaErr:Error) { }
         try { ch.mouseEnabled = false; } catch(mouseErr:Error) { }
         try { ch.mouseChildren = false; } catch(kidsErr:Error) { }
         try { if("tabEnabled" in ch) { ch.tabEnabled = false; } } catch(tabErr:Error) { }
         try { if("tabChildren" in ch) { ch.tabChildren = false; } } catch(tabKidsErr:Error) { }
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
            stage.removeEventListener(MouseEvent.MOUSE_UP, this.hzcrOnUp, true);
            stage.removeEventListener(MouseEvent.MOUSE_DOWN, this.hzcrOnStageDown, true);
         }
         if(this.hzcrRoot != null && this.hzcrRootBound)
         {
            this.hzcrRoot.removeEventListener(MouseEvent.MOUSE_DOWN, this.hzcrOnStageDown);
            this.hzcrRoot.removeEventListener(MouseEvent.MOUSE_UP, this.hzcrOnUp);
         }
         this.hzcrStageBound = false;
         this.hzcrRootBound = false;
         removeEventListener(Event.ADDED_TO_STAGE, this.hzcrOnAdded);
         removeEventListener(Event.REMOVED_FROM_STAGE, this.hzcrOnGone);
         if(this.hzcrRoot && this.hzcrRoot.parent) { this.hzcrRoot.parent.removeChild(this.hzcrRoot); }
         this.hzcrRoot = null;
         this.hzcrChrome = null;
         this.hzcrListHost = null;
         this.hzcrDetailHost = null;
         this.hzcrCloseIconLib();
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
         if(this.hzcrOn) { this.hzcrRequest(5); }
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
         if(this.hzcrOn) { this.hzcrRequest(7); }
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
      // A typed search looks across every crew member. The skill pill stays selected and
      // applies again as soon as the query is cleared. Assignment tabs still apply.
      private function hzcrFiltOk(c:Object) : Boolean
      {
         if(c == null) { return false; }
         var t:int = int(c.uAssignmentType);
         if(this.hzcrFilt == 1 && t != ShipCrewUtils.ASSIGNMENT_TYPE_SHIP) { return false; }
         if(this.hzcrFilt == 2)
         {
            if(t != ShipCrewUtils.ASSIGNMENT_TYPE_OUTPOST) { return false; }
            if(this.hzcrHasCurrent && !Boolean(c.bCurrent)) { return false; }
         }
         if(this.hzcrFilt == 3 && t != ShipCrewUtils.ASSIGNMENT_TYPE_OUTPOST) { return false; }
         if(this.hzcrFilt == 4 && t != ShipCrewUtils.ASSIGNMENT_TYPE_UNASSIGNED) { return false; }
         if(this.hzcrQuery.length == 0 && this.hzcrSkillFilt > 0 && !this.hzcrCrewHasSkillCat(c, this.hzcrSkillFilt)) { return false; }
         return true;
      }

      // Purpose: empty-list copy. A search miss is not described as a filter miss.
      private function hzcrEmptyText() : String
      {
         if(this.hzcrQuery.length > 0) { return this.hzcrT("noSearch", "No crew match this search."); }
         return this.hzcrT("noCrew", "No crew match this filter.");
      }

      private function hzcrCrewHasSkillCat(c:Object, cat:int) : Boolean
      {
         if(c == null || c.aSkills == null) { return false; }
         var i:int = 0;
         while(i < c.aSkills.length)
         {
            if(this.hzcrSkillOk(c.aSkills[i]) && this.hzcrSkillCat(c.aSkills[i]) == cat) { return true; }
            i++;
         }
         return false;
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
         if(picked.length == 1 && picked[0].c != null)
         {
            // Exactly one crew member matches. Select that handle, never a display name.
            keep = uint(picked[0].c.uHandle);
            found = -1;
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
            // The previous crew member is no longer in the filtered roster.
            // Select the first visible crew row, or leave the empty state.
            this.hzcrSel = this.hzcrView.length > 0 ? this.hzcrSkipHead(0, 1) : 0;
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
         var dir:int = this.hzcrSortDir == -1 ? -1 : 1;
         if(this.hzcrSort == 1)
         {
            var aa:String = String(a.c.sAssignment != null ? a.c.sAssignment : "").toLowerCase();
            var ba:String = String(b.c.sAssignment != null ? b.c.sAssignment : "").toLowerCase();
            if(aa < ba) { return -1 * dir; }
            if(aa > ba) { return 1 * dir; }
         }
         else if(this.hzcrSort == 2)
         {
            var skillA:int = this.hzcrSkillCount(a.c);
            var skillB:int = this.hzcrSkillCount(b.c);
            if(skillA < skillB) { return -1 * dir; }
            if(skillA > skillB) { return 1 * dir; }
         }
         if(an < bn) { return -1 * dir; }
         if(an > bn) { return 1 * dir; }
         return 0;
      }

      private function hzcrSkillCount(c:Object) : int
      {
         if(c == null || c.aSkills == null) { return 0; }
         var n:int = 0;
         var i:int = 0;
         while(i < c.aSkills.length)
         {
            if(this.hzcrSkillOk(c.aSkills[i])) { n++; }
            i++;
         }
         return n;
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
            out.push({"kind":"h","title":g,"count":groups[g].length,"cap":this.hzcrCapFor(g),"key":g});
            if(this.hzcrCollapsed != null && this.hzcrCollapsed[g] === true) { i++; continue; }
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
            out.push({"kind":"h","title":key,"count":names[key].length,"cap":"","key":key});
            if(this.hzcrCollapsed != null && this.hzcrCollapsed[key] === true) { i++; continue; }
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

      // Purpose: 1 active, 0 inactive, -1 unknown. Missing assignment fields must
      // not be drawn as inactive. Native rule is crew.uAssignmentType == skill.uAssignmentType.
      private function hzcrSkillAct(c:Object, sk:Object) : int
      {
         if(c == null || sk == null) { return -1; }
         if(c.uAssignmentType === undefined || c.uAssignmentType === null) { return -1; }
         if(sk.uAssignmentType === undefined || sk.uAssignmentType === null) { return -1; }
         return int(c.uAssignmentType) == int(sk.uAssignmentType) ? 1 : 0;
      }

      private function hzcrSkillActive(c:Object, sk:Object) : Boolean
      {
         return this.hzcrSkillAct(c, sk) == 1;
      }

      private function hzcrLoc(c:Object) : String
      {
         if(c == null) { return ""; }
         // Vanilla CrewListEntry prefers parent body and star. Fallback is last.
         var star:String = String(c.sParentStarName != null ? c.sParentStarName : "");
         var body:String = String(c.sParentBodyName != null ? c.sParentBodyName : "");
         if(star.length > 0)
         {
            if(body.length > 0 && body != star) { return body + ", " + star; }
            return star;
         }
         return String(c.sFallbackLocationName != null ? c.sFallbackLocationName : "");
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

      // Purpose: skill-category filter. 0 shows every skill category.
      private function hzcrSetSkillFilt(next:int) : void
      {
         var t0:int = getTimer();
         this.hzcrSearchRelease();
         this.hzcrSkillFilt = next;
         this.hzcrScroll = 0;
         this.hzcrApply();
         this.hzcrPaintChrome();
         this.hzcrPaintList();
         this.hzcrPaintDetail();
         this.hzcrNote("filter", t0);
      }

      // Purpose: choose a sort field. Clicking the same field reverses direction.
      private function hzcrPickSort(next:int) : void
      {
         if(next < 0) { next = 0; }
         if(this.hzcrSort == next) { this.hzcrSortDir = this.hzcrSortDir == 1 ? -1 : 1; }
         else { this.hzcrSort = next; this.hzcrSortDir = 1; }
         this.hzcrSortOpen = false;
         this.hzcrApply();
         this.hzcrPaintChrome();
         this.hzcrPaintList();
      }

      private function hzcrToggleGroup(key:String) : void
      {
         if(this.hzcrCollapsed == null) { this.hzcrCollapsed = {}; }
         this.hzcrCollapsed[key] = this.hzcrCollapsed[key] !== true;
         this.hzcrApply();
         this.hzcrPaintList();
      }

      private function hzcrSetAllGroups(collapse:Boolean) : void
      {
         this.hzcrCollapsed = {};
         if(collapse && this.hzcrView != null)
         {
            var i:int = 0;
            while(i < this.hzcrView.length)
            {
               if(this.hzcrView[i].kind == "h" && this.hzcrView[i].key != null)
               {
                  this.hzcrCollapsed[String(this.hzcrView[i].key)] = true;
               }
               i++;
            }
         }
         this.hzcrApply();
         this.hzcrPaintChrome();
         this.hzcrPaintList();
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
         if(this.hzcrSortOpen && ev == "Cancel")
         {
            this.hzcrSortOpen = false;
            this.hzcrPaintChrome();
            return true;
         }
         if(ev == "Cancel") { this.onBack(); return true; }
         // A mouse click can arrive as Accept after search has already released.
         // Opening Assign here swallows the filter or row click that is still in progress.
         // A mouse click on ShipCrewMenu also arrives as Accept. Opening Assign here
         // swallows the pill or row CLICK. Keyboard Accept still opens Assign.
         if(ev == "Accept" && (this.hzcrPtrDown || this.hzcrMouseActed)) { return true; }
         if(ev == "Accept" && this.hzcrPressName.length > 0) { return true; }
         if(ev == "Accept") { this.hzcrAssign(true); return true; }
         if(ev == "XButton") { this.hzcrAssign(false); return true; }
         if(ev == "R3") { this.hzcrPickSort((this.hzcrSort + 1) % 3); return true; }
         if(ev == "YButton")
         {
            // Keyboard and controller view switch. The footer names this Y action.
            // A missing mouse hit on Board or Matrix is separate from this path.
            this.hzcrSetMode((this.hzcrMode + 1) % 3);
            return true;
         }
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
                  this.hzcrSearchRefresh();
                  this.hzcrSearchSync();
               }
               return;
            }
            if(e.keyCode == Keyboard.ESCAPE)
            {
               this.hzcrSearchOff(true);
               return;
            }
            if(e.keyCode == Keyboard.ENTER)
            {
               this.hzcrSearchOn = false;
               this.hzcrSearchRedraw = false;
               this.hzcrSearchRefresh();
               this.hzcrPaintSearch();
               return;
            }
            if(e.charCode >= 32 && e.charCode != 47)
            {
               this.hzcrQuery += String.fromCharCode(e.charCode);
               this.hzcrSearchRefresh();
               this.hzcrSearchSync();
            }
            return;
         }
         if(e.keyCode == Keyboard.ESCAPE && this.hzcrSortOpen)
         {
            this.hzcrSortOpen = false;
            this.hzcrPaintChrome();
            return;
         }
         if(e.keyCode == 49 || e.keyCode == 97) { this.hzcrSetMode(0); }
         else if(e.keyCode == 50 || e.keyCode == 98) { this.hzcrSetMode(1); }
         else if(e.keyCode == 51 || e.keyCode == 99) { this.hzcrSetMode(2); }
      }

      // Purpose: hold redraws while the mouse is down. A snapshot, style push, or
      // Assign-data refresh that rebuilds chrome between mouse down and mouse up
      // destroys the pill under the cursor, so the first click is lost.
      // Inputs: dirty bits 1 chrome, 2 list, 4 detail, 8 full draw. Outputs: none.
      private function hzcrRequest(bits:int) : void
      {
         if(this.hzcrPtrDown)
         {
            this.hzcrDirty = this.hzcrDirty | bits;
            return;
         }
         this.hzcrFlush(bits);
      }

      private function hzcrFlush(bits:int) : void
      {
         if(!this.hzcrOn) { return; }
         if((bits & 8) != 0) { this.hzcrDraw(); return; }
         if((bits & 1) != 0) { this.hzcrPaintChrome(); }
         if((bits & 2) != 0) { this.hzcrPaintList(); }
         if((bits & 4) != 0) { this.hzcrPaintDetail(); }
      }

      // Purpose: a press outside Search leaves typing mode. Hover never starts it.
      // Release the flag on the press, but do not redraw. Mission Log 1.3 showed that a
      // mouse-down redraw destroys the pill, row, or button before the click lands.
      // Search focus paints the caret in place. Rebuilding the box on mouse down was
      // the Crew Search miss: the pressed control was gone before CLICK.
      private function hzcrOnStageDown(e:MouseEvent) : void
      {
         this.hzcrMouseActed = false;
         this.hzcrPtrDown = true;
         // A vanilla refresh can put a native clip back over the Horizon root.
         // Hide it again before the hit test. This does not rebuild Horizon controls.
         this.hzcrHideVanilla();
         this.hzcrPressGen = this.hzcrDrawGen;
         this.hzcrPressX = e != null ? int(e.stageX) : 0;
         this.hzcrPressY = e != null ? int(e.stageY) : 0;
         // Mission Log records the sealed event target on mouse down and does not redraw.
         // The bounds walk stays only when that target is missing or the point is outside it.
         try { this.hzcrPressName = this.hzcrHitControl(e); }
         catch(hitErr:Error) { this.hzcrPressName = this.hzcrControlName(e != null ? e.target : null); }
         if(HZCR_DEBUG) { this.hzcrProf = this.hzcrHitLine("down", this.hzcrPressName, e); }
         this.hzcrPressSearch = this.hzcrSearchOn;
         if(!this.hzcrOn) { return; }
         if(this.hzcrPressName == "hzcrResize")
         {
            this.hzcrDrag = true;
            return;
         }
         if(this.hzcrPressName == "hzcrSearchBox")
         {
            // First explicit press focuses Search. Do not wait for CLICK.
            // Paint the caret on the live box. Rebuilding it here was the Search miss.
            this.hzcrSearchOn = true;
            this.hzcrSearchRedraw = false;
            // Mission Log does not mark the press handled here. A lost search CLICK
            // must not swallow the next pill or row CLICK.
            this.hzcrSearchSync();
            return;
         }
         if(this.hzcrSortOpen && this.hzcrPressName != "hzcrSortBtn" && this.hzcrPressName.indexOf("sort") != 0)
         {
            // Dismiss on the press, but do not rebuild chrome. The control under the
            // pointer must survive until mouse up. The open menu also blocks Reset Filters.
            this.hzcrSortDismiss = true;
            this.hzcrSortOpen = false;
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

      // Purpose: resolve the Horizon control under the pointer.
      // Mission Log walks the sealed event target. Use that name only when the point
      // is still inside that control. Otherwise use stage bounds. A target the point
      // has left must not win, and the hit box is not enlarged to cover a miss.
      private function hzcrHitControl(e:MouseEvent) : String
      {
         if(e == null) { return ""; }
         var targetName:String = this.hzcrControlName(e.target);
         if(targetName.length > 0 && this.hzcrPointInNamed(targetName, e.stageX, e.stageY)) { return targetName; }
         var walked:String = "";
         try { walked = this.hzcrHitWalk(this.hzcrRoot, e.stageX, e.stageY); }
         catch(walkErr:Error) { walked = ""; }
         return walked;
      }

      // Purpose: true when the named control's stage bounds contain the point.
      private function hzcrPointInNamed(nm:String, sx:Number, sy:Number) : Boolean
      {
         if(nm == null || nm.length == 0 || this.hzcrRoot == null) { return false; }
         var node:* = this.hzcrFindNamed(this.hzcrRoot, nm);
         if(node == null) { return false; }
         try { return node.hitTestPoint(sx, sy, false); }
         catch(hitErr:Error) { return false; }
      }

      // Purpose: one debug line for a press or release. Coordinates and stage bounds
      // show whether the visible control and the hit box agree. No timer and no poll.
      private function hzcrHitLine(kind:String, nm:String, e:MouseEvent) : String
      {
         var sx:int = e != null ? int(e.stageX) : 0;
         var sy:int = e != null ? int(e.stageY) : 0;
         var tgt:String = "";
         try { if(e != null && e.target != null) { tgt = String(e.target.name); } } catch(tgtErr:Error) { tgt = ""; }
         var line:String = "hit=" + kind + " name=" + nm + " x=" + String(sx) + " y=" + String(sy) + " tgt=" + tgt;
         if(nm != null && nm.length > 0) { line += " box=" + this.hzcrStageBox(nm); }
         // A miss records the clip that actually received the event. Names and flags only.
         // Text content is never copied, and this does not change which control is activated.
         else { line += " miss=" + this.hzcrMissTarget(e); }
         line += " gen=" + String(this.hzcrDrawGen);
         if(kind == "up")
         {
            line += " press=" + this.hzcrPressName + " dx=" + String(sx - this.hzcrPressX) + " dy=" + String(sy - this.hzcrPressY);
            line += " redraw=" + (this.hzcrDrawGen != this.hzcrPressGen ? "1" : "0");
         }
         return line;
      }

      // Purpose: name the display object under a missed Crew click, plus its parents.
      // Inputs: the mouse event. Outputs: clip names with visible, mouseEnabled, and alpha.
      // Dependencies: the event target chain. Does not read text fields or change hit routing.
      private function hzcrMissTarget(e:MouseEvent) : String
      {
         if(e == null || e.target == null) { return "none"; }
         var t:* = e.target;
         var parts:String = "";
         var depth:int = 0;
         while(t != null && depth < 5)
         {
            var nm:String = "";
            try { nm = String(t.name); } catch(nameErr:Error) { nm = ""; }
            if(nm == null || nm.length == 0 || nm == "null" || nm == "undefined")
            {
               try { nm = getQualifiedClassName(t); } catch(clsErr:Error) { nm = "?"; }
            }
            var vis:String = "?";
            var mouse:String = "?";
            var alphaPct:String = "?";
            try { vis = t.visible ? "1" : "0"; } catch(visErr:Error) { }
            try { mouse = t.mouseEnabled ? "1" : "0"; } catch(mouseErr:Error) { }
            try { alphaPct = String(int(Number(t.alpha) * 100)); } catch(alphaErr:Error) { }
            if(parts.length > 0) { parts += "/"; }
            parts += nm + "(v" + vis + "m" + mouse + "a" + alphaPct + ")";
            try { t = t.parent; } catch(parentErr:Error) { t = null; }
            depth++;
         }
         return parts.length > 0 ? parts : "none";
      }

      // Purpose: stage-space bounds of one named control, after parent offsets and scale.
      private function hzcrStageBox(nm:String) : String
      {
         var node:* = this.hzcrFindNamed(this.hzcrRoot, nm);
         if(node == null || node.stage == null) { return ""; }
         try
         {
            var r:Rectangle = node.getBounds(node.stage);
            return String(int(r.x)) + "," + String(int(r.y)) + "," + String(int(r.width)) + "," + String(int(r.height));
         }
         catch(boxErr:Error) { return ""; }
      }

      // Purpose: a scrollRect clips drawing, but Scaleform hitTestPoint can still succeed
      // outside that rectangle. Reject stage points that fall outside the clip.
      // A transform fault returns true so the bounds test still decides the hit.
      private function hzcrClipOk(node:*, sx:Number, sy:Number) : Boolean
      {
         if(node == null || node.scrollRect == null) { return true; }
         try
         {
            var p:Point = node.globalToLocal(new Point(sx, sy));
            var r:Rectangle = node.scrollRect;
            return p.x >= r.x && p.y >= r.y && p.x <= r.x + r.width && p.y <= r.y + r.height;
         }
         catch(clipErr:Error) { return true; }
      }

      // Purpose: one hit target per named control. shapeFlag false uses the control bounds,
      // not glyph pixels or a low-alpha fill. A sealed control does not let a child steal the hit.
      // Search keeps mouseChildren on so the clear button inside it can still win.
      private function hzcrHitWalk(node:*, sx:Number, sy:Number) : String
      {
         if(node == null || node.visible === false) { return ""; }
         if(!this.hzcrClipOk(node, sx, sy)) { return ""; }
         var nm:String = String(node.name);
         var named:Boolean = this.hzcrNamedControl(nm);
         if(named && node.mouseChildren === false)
         {
            return node.hitTestPoint(sx, sy, false) ? nm : "";
         }
         var i:int = node.numChildren != null ? int(node.numChildren) - 1 : -1;
         while(i >= 0)
         {
            var hit:String = this.hzcrHitWalk(node.getChildAt(i), sx, sy);
            if(hit.length > 0) { return hit; }
            i--;
         }
         if(named && node.hitTestPoint(sx, sy, false)) { return nm; }
         return "";
      }

      // Purpose: activate the pressed control on mouse up. The trailing CLICK is
      // ignored so the same press cannot fire twice. Search stays focused when the
      // press was the search box.
      private function hzcrActivatePress(nm:String) : void
      {
         if(nm == null || nm.length == 0) { return; }
         this.hzcrMouseActed = true;
         if(nm == "hzcrSearchBox")
         {
            this.hzcrSearchOn = true;
            this.hzcrSearchRedraw = false;
            this.hzcrSearchSync();
            return;
         }
         this.hzcrSearchOn = false;
         this.hzcrSearchRedraw = false;
         if(nm.indexOf("mode") == 0) { this.hzcrSetMode(int(nm.substr(4))); return; }
         if(nm.indexOf("filt") == 0) { this.hzcrSetFilt(int(nm.substr(4))); return; }
         if(nm.indexOf("skf") == 0) { this.hzcrSetSkillFilt(int(nm.substr(3))); return; }
         if(nm.indexOf("sort") == 0 && nm != "hzcrSortBtn") { this.hzcrPickSort(int(nm.substr(4))); return; }
         if(nm.indexOf("colh") == 0) { this.hzcrPickSort(int(nm.substr(4))); return; }
         if(nm.indexOf("grp") == 0) { this.hzcrToggleGroup(nm.substr(3)); return; }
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
            this.hzcrSortOpen = !this.hzcrSortOpen;
            this.hzcrPaintChrome();
            return;
         }
         if(nm == "hzcrClearBtn") { this.hzcrClearSearch(); return; }
         if(nm == "hzcrResetBtn") { this.hzcrResetFilters(); return; }
         if(nm == "hzcrExpandAll") { this.hzcrSetAllGroups(false); return; }
         if(nm == "hzcrCollapseAll") { this.hzcrSetAllGroups(true); return; }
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
         if(name == "hzcrSearchBox" || name == "hzcrClearBtn" || name == "hzcrResetBtn" || name == "hzcrAssignBtn" || name == "hzcrUnassignBtn" || name == "hzcrFoldBtn" || name == "hzcrSortBtn" || name == "hzcrExpandAll" || name == "hzcrCollapseAll" || name == "hzcrResize") { return true; }
         if(name.indexOf("mode") == 0 || name.indexOf("filt") == 0 || name.indexOf("row") == 0) { return true; }
         if(name.indexOf("skf") == 0 || name.indexOf("sort") == 0 || name.indexOf("colh") == 0 || name.indexOf("grp") == 0) { return true; }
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

      // Purpose: true when the control named by the mouse-down press still contains the pointer.
      private function hzcrPressStillHit(e:MouseEvent) : Boolean
      {
         if(e == null || this.hzcrRoot == null || this.hzcrPressName.length == 0) { return false; }
         var node:* = this.hzcrFindNamed(this.hzcrRoot, this.hzcrPressName);
         return node != null && node.hitTestPoint(e.stageX, e.stageY, false);
      }

      private function hzcrFindNamed(node:*, nm:String) : *
      {
         if(node == null) { return null; }
         if(String(node.name) == nm) { return node; }
         var i:int = node.numChildren != null ? int(node.numChildren) - 1 : -1;
         while(i >= 0)
         {
            var hit:* = this.hzcrFindNamed(node.getChildAt(i), nm);
            if(hit != null) { return hit; }
            i--;
         }
         return null;
      }

      // Purpose: clear the query, leave typing mode, and rebuild the roster.
      // Assignment and skill filters stay as the player set them.
      private function hzcrClearSearch() : void
      {
         this.hzcrQuery = "";
         this.hzcrSearchOn = false;
         this.hzcrSearchRedraw = false;
         this.hzcrApply();
         this.hzcrPaintChrome();
         this.hzcrPaintList();
         this.hzcrPaintDetail();
      }

      // Purpose: clear search and restore All / All Skills.
      private function hzcrResetFilters() : void
      {
         this.hzcrQuery = "";
         this.hzcrSearchOn = false;
         this.hzcrSearchRedraw = false;
         this.hzcrFilt = 0;
         this.hzcrSkillFilt = 0;
         this.hzcrScroll = 0;
         this.hzcrApply();
         this.hzcrPaintChrome();
         this.hzcrPaintList();
         this.hzcrPaintDetail();
      }

      private function hzcrOnUp(e:MouseEvent) : void
      {
         // One release owns the press. A duplicate mouse up must not clear it
         // before the first release activates the pill or row.
         if(this.hzcrUpBusy) { return; }
         this.hzcrUpBusy = true;
         try { this.hzcrFinishUp(e); }
         catch(upErr:Error)
         {
            this.hzcrPressName = "";
            this.hzcrPtrDown = false;
            if(HZCR_DEBUG) { this.hzcrProf = "hit=up fault=" + String(upErr.message); }
         }
         this.hzcrUpBusy = false;
      }

      private function hzcrFinishUp(e:MouseEvent) : void
      {
         if(this.hzcrDrag)
         {
            this.hzcrDrag = false;
            this.hzcrPtrDown = false;
            this.hzcrDirty = 0;
            this.hzcrDraw();
            return;
         }
         // Mission Log activates a normal pill or row on CLICK. Mouse up activates only
         // when the press began while Search owned the keyboard, because that press
         // releases typing and the trailing CLICK can be lost.
         var upName:String = this.hzcrHitControl(e);
         if(HZCR_DEBUG) { this.hzcrProf = this.hzcrHitLine("up", upName, e); }
         // Root and stage can both deliver mouse up. The first release owns the press.
         if(this.hzcrMouseActed && this.hzcrPressName.length == 0)
         {
            this.hzcrPtrDown = false;
            return;
         }
         if(!this.hzcrPressSearch)
         {
            // Mission Log activates a normal control on CLICK. ShipCrewMenu did not
            // deliver that CLICK in 804577c or 1b3747b. 755bb38 activated on mouse up
            // and the filter notes appeared. The trailing CLICK is ignored.
            if(this.hzcrPressName.length > 0 && this.hzcrPressName != "hzcrSearchBox" && !this.hzcrMouseActed)
            {
               // Activate the press only when the release is the same control, or the
               // pointer is still inside that press. A different release target is dropped.
               if(upName == this.hzcrPressName || this.hzcrPressStillHit(e))
               {
                  this.hzcrActivatePress(this.hzcrPressName);
               }
            }
            this.hzcrPressName = "";
            this.hzcrPtrDown = false;
            var dirtyIdle:int = this.hzcrDirty;
            this.hzcrDirty = 0;
            if(dirtyIdle != 0) { this.hzcrFlush(dirtyIdle); }
            return;
         }
         if(this.hzcrSortDismiss)
         {
            this.hzcrSortDismiss = false;
            this.hzcrPressName = "";
            this.hzcrPtrDown = false;
            this.hzcrDirty = 0;
            if(this.hzcrOn) { this.hzcrPaintChrome(); }
            return;
         }
         if(this.hzcrPressName.length > 0 && this.hzcrPressName != "hzcrSearchBox")
         {
            // Scaleform can report a neighbor on mouse up even when the press
            // never left the original pill. Keep the press if that control still
            // contains the pointer, so the first click is not dropped.
            if(upName == this.hzcrPressName || this.hzcrPressStillHit(e))
            {
               this.hzcrActivatePress(this.hzcrPressName);
               this.hzcrPressName = "";
               this.hzcrPressSearch = false;
               this.hzcrPtrDown = false;
               var dirtyAct:int = this.hzcrDirty;
               this.hzcrDirty = 0;
               if(dirtyAct != 0) { this.hzcrFlush(dirtyAct); }
               return;
            }
         }
         this.hzcrPressSearch = false;
         this.hzcrPtrDown = false;
         var dirty:int = this.hzcrDirty;
         this.hzcrDirty = 0;
         if(dirty != 0) { this.hzcrFlush(dirty); }
         if(!this.hzcrSearchRedraw) { return; }
         // Redrawing on mouse up would destroy the control before CLICK, same as a
         // mouse-down redraw. Named controls draw themselves. Empty space redraws here.
         if(upName == "hzcrSearchBox" || this.hzcrNamedControl(upName)) { return; }
         this.hzcrSearchRedraw = false;
         if(this.hzcrOn) { this.hzcrSearchSync(); }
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

      // Purpose: closed rounded ring drawn as filled bars and quarter corners.
      // A stroked drawRoundRect loses its right edge in Scaleform, which left keycaps
      // and skill wells looking like open brackets.
      private function hzcrRing(g:*, x:Number, y:Number, w:Number, h:Number, r:Number, col:uint, a:Number) : void
      {
         if(g == null || a <= 0 || w <= 2 || h <= 2) { return; }
         var t:Number = 1;
         r = Math.max(t, Math.min(r, Math.min(w, h) / 2));
         g.lineStyle();
         g.beginFill(col, a); g.drawRect(x + r, y, w - 2 * r, t); g.endFill();
         g.beginFill(col, a); g.drawRect(x + r, y + h - t, w - 2 * r, t); g.endFill();
         g.beginFill(col, a); g.drawRect(x, y + r, t, h - 2 * r); g.endFill();
         g.beginFill(col, a); g.drawRect(x + w - t, y + r, t, h - 2 * r); g.endFill();
         this.hzcrQuarter(g, x + r, y + r, r, t, 180, col, a);
         this.hzcrQuarter(g, x + w - r, y + r, r, t, 270, col, a);
         this.hzcrQuarter(g, x + w - r, y + h - r, r, t, 0, col, a);
         this.hzcrQuarter(g, x + r, y + h - r, r, t, 90, col, a);
      }

      private function hzcrQuarter(g:*, cx:Number, cy:Number, r:Number, t:Number, a0:Number, col:uint, a:Number) : void
      {
         var n:int = 8;
         var ri:Number = Math.max(0, r - t);
         var i:int = 0;
         var ang:Number = 0;
         g.beginFill(col, a);
         while(i <= n)
         {
            ang = (a0 + 90 * i / n) * Math.PI / 180;
            if(i == 0) { g.moveTo(cx + Math.cos(ang) * r, cy + Math.sin(ang) * r); }
            else { g.lineTo(cx + Math.cos(ang) * r, cy + Math.sin(ang) * r); }
            i++;
         }
         i = n;
         while(i >= 0)
         {
            ang = (a0 + 90 * i / n) * Math.PI / 180;
            g.lineTo(cx + Math.cos(ang) * ri, cy + Math.sin(ang) * ri);
            i--;
         }
         g.endFill();
      }

      // Purpose: short accent rail beside a section heading. Never full card height.
      private function hzcrRail(p:Sprite, x:Number, y:Number) : void
      {
         p.graphics.beginFill(this.hzcrAccent, 1);
         p.graphics.drawRect(x, y, 3, 14);
         p.graphics.endFill();
      }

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
         this.hzcrRing(s.graphics, 0, 0, w, h, 14, this.hzcrEdge(), 0.7);
         this.hzcrRing(s.graphics, 2, 2, w - 4, h - 4, 12, 0xFFFFFF, 0.06);
         s.x = x;
         s.y = y;
         // The card fill is decoration. Children stay hittable, and the event target
         // is the sealed control instead of the card behind it.
         s.mouseEnabled = false;
         s.mouseChildren = true;
         p.addChild(s);
         return s;
      }

      // Purpose: static orbital telemetry behind Crew Profile. Low alpha, no animation.
      private function hzcrOrbit(p:Sprite, w:Number, h:Number) : void
      {
         var cx:Number = w * 0.54;
         var cy:Number = h * 0.62;
         p.graphics.lineStyle(1, this.hzcrAccent, 0.06);
         p.graphics.drawCircle(cx, cy, 78);
         p.graphics.lineStyle(1, this.hzcrMute, 0.05);
         p.graphics.drawCircle(cx, cy, 118);
         p.graphics.drawCircle(cx, cy, 156);
         p.graphics.lineStyle(1, this.hzcrAccent, 0.05);
         var i:int = 0;
         while(i < 24)
         {
            var a:Number = i * Math.PI / 12;
            var inner:Number = i % 3 == 0 ? 148 : 152;
            p.graphics.moveTo(cx + Math.cos(a) * inner, cy + Math.sin(a) * inner);
            p.graphics.lineTo(cx + Math.cos(a) * 160, cy + Math.sin(a) * 160);
            i++;
         }
         p.graphics.lineStyle(1, this.hzcrAccent, 0.07);
         p.graphics.moveTo(cx - 16, cy);
         p.graphics.lineTo(cx + 16, cy);
         p.graphics.moveTo(cx, cy - 16);
         p.graphics.lineTo(cx, cy + 16);
         p.graphics.lineStyle();
         p.graphics.beginFill(this.hzcrAccent, 0.07);
         p.graphics.drawCircle(cx + 46, cy - 38, 1.4);
         p.graphics.drawCircle(cx - 62, cy + 28, 1.2);
         p.graphics.drawCircle(cx + 88, cy + 54, 1.1);
         p.graphics.endFill();
      }

      // Purpose: shared expand control. Collapsed draws +, expanded draws -.
      private function hzcrPlusMinus(p:Sprite, x:Number, y:Number, open:Boolean, col:uint) : void
      {
         var cx:Number = x + 9;
         var cy:Number = y + 9;
         p.graphics.lineStyle(1.8, col, 1);
         p.graphics.moveTo(cx - 5, cy);
         p.graphics.lineTo(cx + 5, cy);
         if(!open)
         {
            p.graphics.moveTo(cx, cy - 5);
            p.graphics.lineTo(cx, cy + 5);
         }
         p.graphics.lineStyle();
      }

      private function hzcrKeycap(p:Sprite, x:Number, y:Number, label:String, col:uint) : Number
      {
         var tf:TextField = this.hzcrText(p, label, x, y + 2, 80, 11, col, true);
         var w:Number = Math.max(22, tf.textWidth + 14);
         tf.width = w;
         tf.x = x + (w - tf.textWidth) / 2 - 2;
         this.hzcrRing(p.graphics, x, y, w, 20, 5, col, 0.9);
         return w;
      }

      private function hzcrKeycapRight(p:Sprite, btnW:Number, y:Number, label:String, col:uint) : void
      {
         var probe:TextField = this.hzcrText(p, label, 0, 0, 80, 11, col, true);
         var w:Number = Math.max(22, probe.textWidth + 14);
         if(probe.parent == p) { p.removeChild(probe); }
         this.hzcrKeycap(p, btnW - w - 8, y, label, col);
      }

      private function hzcrKeyName(ev:String, fallback:String) : String
      {
         try
         {
            if(this.KeyHelper != null)
            {
               var n:String = String(this.KeyHelper.GetButtonNameForEvent(ev));
               if(n != null && n.length > 0) { return n; }
            }
         }
         catch(keyErr:Error) { }
         return fallback;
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
         this.hzcrRing(s.graphics, 0, 0, w, h, 4, line, la);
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
         s.tabEnabled = false;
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
         this.hzcrRing(s.graphics, 0, 0, w, h, h / 2, line, la);
         s.x = x;
         s.y = y;
         s.buttonMode = true;
         s.mouseChildren = false;
         s.mouseEnabled = true;
         s.tabEnabled = false;
         p.addChild(s);
         return s;
      }

      // Purpose: decorative children must not split a row or pill hit. Scaleform can still
      // report a TextField or SkillPatches clip as the event target when mouseEnabled stays on.
      private function hzcrMuteKids(node:*) : void
      {
         if(node == null || node.numChildren == null) { return; }
         var i:int = 0;
         while(i < int(node.numChildren))
         {
            var ch:* = node.getChildAt(i);
            if(ch != null)
            {
               // SkillPatches glyphs contain flash.display.Shape children. Shape is
               // not an InteractiveObject, so tabEnabled and tabChildren throw.
               // mouseEnabled is safe on every display object.
               try { ch.mouseEnabled = false; } catch(mouseErr:Error) { }
               try { if("tabEnabled" in ch) { ch.tabEnabled = false; } } catch(tabErr:Error) { }
               try { if(ch.mouseChildren != null) { ch.mouseChildren = false; } } catch(kidsErr:Error) { }
               try { if("tabChildren" in ch) { ch.tabChildren = false; } } catch(tabKidsErr:Error) { }
               this.hzcrMuteKids(ch);
            }
            i++;
         }
      }

      // Purpose: seal a row or pill after its labels and icons are attached.
      private function hzcrSealHit(s:Sprite) : void
      {
         if(s == null) { return; }
         s.mouseEnabled = true;
         s.mouseChildren = false;
         s.buttonMode = true;
         s.tabEnabled = false;
         s.tabChildren = false;
         this.hzcrMuteKids(s);
      }

      // Purpose: show a hover ring on one header pill without rebuilding chrome.
      // The ring is created once with the pill. ROLL_OVER and ROLL_OUT only change
      // its visibility, so hover adds no paint, timer, or frame listener.
      // The ring stays mouse-disabled so the sealed pill keeps the click hit.
      // Inputs: sealed pill and its drawn size. Outputs: none.
      private function hzcrBindHover(s:Sprite, w:Number, h:Number) : void
      {
         if(s == null) { return; }
         var hi:Sprite = new Sprite();
         hi.name = "hzcrHover";
         hi.mouseEnabled = false;
         hi.mouseChildren = false;
         hi.tabEnabled = false;
         hi.visible = false;
         hi.graphics.lineStyle(2, this.hzcrAccent, 1);
         hi.graphics.drawRoundRect(1, 1, w - 2, h - 2, h - 2, h - 2);
         s.addChild(hi);
         s.addEventListener(MouseEvent.ROLL_OVER, this.hzcrHoverOn);
         s.addEventListener(MouseEvent.ROLL_OUT, this.hzcrHoverOff);
      }

      // Purpose: reveal the pre-created hover ring. Does not redraw the pill.
      private function hzcrHoverOn(e:MouseEvent) : void
      {
         var s:Sprite = e != null ? e.currentTarget as Sprite : null;
         if(s == null) { return; }
         var hi:* = s.getChildByName("hzcrHover");
         if(hi != null) { hi.visible = true; }
      }

      // Purpose: hide the pre-created hover ring. Does not redraw the pill.
      private function hzcrHoverOff(e:MouseEvent) : void
      {
         var s:Sprite = e != null ? e.currentTarget as Sprite : null;
         if(s == null) { return; }
         var hi:* = s.getChildByName("hzcrHover");
         if(hi != null) { hi.visible = false; }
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
         g.lineStyle(Math.max(1.3, m / 14), col, 1);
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
            // Horizon HUD ship mark: nose up, swept wings, cockpit cut-out.
            var u:Number = m / 14;
            var cx:Number = m * 0.50;
            var cy:Number = m * 0.52;
            var sx:Array = [0,1.4,1.9,6.7,6.7,2.1,2.3,0.8,0,-0.8,-2.3,-2.1,-6.7,-6.7,-1.9,-1.4];
            var sy:Array = [-6.8,-4.4,-1.2,2.6,4.5,3.5,6.4,6.4,5.3,6.4,6.4,3.5,4.5,2.6,-1.2,-4.4];
            g.moveTo(cx + Number(sx[0]) * u, cy + Number(sy[0]) * u);
            var si:int = 1;
            while(si < sx.length) { g.lineTo(cx + Number(sx[si]) * u, cy + Number(sy[si]) * u); si++; }
            g.lineTo(cx + Number(sx[0]) * u, cy + Number(sy[0]) * u);
            g.moveTo(cx, cy - 4.2 * u);
            g.lineTo(cx + 0.9 * u, cy - 3.3 * u);
            g.lineTo(cx + 0.9 * u, cy - 2.0 * u);
            g.lineTo(cx, cy - 1.3 * u);
            g.lineTo(cx - 0.9 * u, cy - 2.0 * u);
            g.lineTo(cx - 0.9 * u, cy - 3.3 * u);
            g.lineTo(cx, cy - 4.2 * u);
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
            g.drawCircle(m * 0.34, m * 0.30, m * 0.12);
            g.moveTo(m * 0.16, m * 0.78);
            g.curveTo(m * 0.34, m * 0.50, m * 0.52, m * 0.78);
            g.moveTo(m * 0.68, m * 0.38);
            g.lineTo(m * 0.68, m * 0.70);
            g.moveTo(m * 0.52, m * 0.54);
            g.lineTo(m * 0.84, m * 0.54);
         }
         else if(kind == "unassign")
         {
            g.drawCircle(m * 0.34, m * 0.30, m * 0.12);
            g.moveTo(m * 0.16, m * 0.78);
            g.curveTo(m * 0.34, m * 0.50, m * 0.52, m * 0.78);
            g.moveTo(m * 0.56, m * 0.54);
            g.lineTo(m * 0.86, m * 0.54);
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
         else if(kind == "pain")
         {
            g.drawCircle(m * 0.50, m * 0.50, m * 0.28);
            g.moveTo(m * 0.50, m * 0.28);
            g.lineTo(m * 0.50, m * 0.54);
            g.drawCircle(m * 0.50, m * 0.66, m * 0.04);
         }
         else if(kind == "robot")
         {
            g.drawRoundRect(m * 0.24, m * 0.28, m * 0.52, m * 0.40, 6, 6);
            g.drawCircle(m * 0.38, m * 0.46, m * 0.06);
            g.drawCircle(m * 0.62, m * 0.46, m * 0.06);
            g.moveTo(m * 0.50, m * 0.16);
            g.lineTo(m * 0.50, m * 0.28);
            g.moveTo(m * 0.34, m * 0.68);
            g.lineTo(m * 0.34, m * 0.82);
            g.moveTo(m * 0.66, m * 0.68);
            g.lineTo(m * 0.66, m * 0.82);
         }
         else if(kind == "energy")
         {
            g.moveTo(m * 0.58, m * 0.14);
            g.lineTo(m * 0.34, m * 0.50);
            g.lineTo(m * 0.50, m * 0.50);
            g.lineTo(m * 0.40, m * 0.86);
            g.lineTo(m * 0.70, m * 0.42);
            g.lineTo(m * 0.52, m * 0.42);
            g.lineTo(m * 0.58, m * 0.14);
         }
         else if(kind == "manage")
         {
            g.drawRect(m * 0.20, m * 0.22, m * 0.60, m * 0.56);
            g.moveTo(m * 0.20, m * 0.38);
            g.lineTo(m * 0.80, m * 0.38);
            g.moveTo(m * 0.36, m * 0.38);
            g.lineTo(m * 0.36, m * 0.78);
         }
         else if(kind == "shotgun")
         {
            g.moveTo(m * 0.16, m * 0.42);
            g.lineTo(m * 0.62, m * 0.42);
            g.lineTo(m * 0.84, m * 0.34);
            g.moveTo(m * 0.62, m * 0.42);
            g.lineTo(m * 0.84, m * 0.50);
            g.drawRect(m * 0.22, m * 0.42, m * 0.16, m * 0.22);
         }
         else if(kind == "pistol")
         {
            g.drawRect(m * 0.22, m * 0.34, m * 0.46, m * 0.16);
            g.drawRect(m * 0.28, m * 0.50, m * 0.14, m * 0.26);
         }
         else if(kind == "rifle")
         {
            g.moveTo(m * 0.12, m * 0.46);
            g.lineTo(m * 0.86, m * 0.46);
            g.drawRect(m * 0.28, m * 0.46, m * 0.14, m * 0.22);
            g.moveTo(m * 0.54, m * 0.46);
            g.lineTo(m * 0.54, m * 0.34);
         }
         else if(kind == "sniper")
         {
            g.moveTo(m * 0.10, m * 0.50);
            g.lineTo(m * 0.90, m * 0.50);
            g.drawCircle(m * 0.58, m * 0.36, m * 0.10);
            g.drawRect(m * 0.26, m * 0.50, m * 0.12, m * 0.20);
         }
         else if(kind == "outposteng")
         {
            g.drawRect(m * 0.18, m * 0.46, m * 0.40, m * 0.30);
            g.moveTo(m * 0.14, m * 0.46);
            g.lineTo(m * 0.38, m * 0.24);
            g.lineTo(m * 0.62, m * 0.46);
            g.drawCircle(m * 0.74, m * 0.62, m * 0.12);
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
      // Purpose: native skill identity. The SkillPatches image name is stable across
      // languages. Localized sName is never part of the icon key.
      private function hzcrSkillArtName(sk:Object) : String
      {
         try
         {
            if(sk != null && sk.iconImage != null && sk.iconImage.sImageName != null)
            {
               return String(sk.iconImage.sImageName);
            }
         }
         catch(imgErr:Error) { }
         return "";
      }

      // Purpose: language-stable skill key for the fallback mark and the category filter.
      private function hzcrSkillKey(sk:Object) : String
      {
         return this.hzcrSkillArtName(sk).toLowerCase();
      }

      // Purpose: map a crew skill to a distinct Horizon mark. Specific names win over
      // generic stems, so Engineering is never drawn as an engine and certifications
      // never share one rifle mark.
      private function hzcrSkillKind(sk:Object) : String
      {
         var n:String = this.hzcrSkillKey(sk);
         if(n.indexOf("pain") >= 0) { return "pain"; }
         if(n.indexOf("robot") >= 0) { return "robot"; }
         if(n.indexOf("shotgun") >= 0) { return "shotgun"; }
         if(n.indexOf("pistol") >= 0) { return "pistol"; }
         if(n.indexOf("sniper") >= 0) { return "sniper"; }
         if(n.indexOf("rifle") >= 0) { return "rifle"; }
         if(n.indexOf("particle") >= 0) { return "particle"; }
         if(n.indexOf("energy") >= 0 || n.indexOf("laser") >= 0) { return "energy"; }
         if(n.indexOf("missile") >= 0) { return "missile"; }
         if(n.indexOf("ballistic") >= 0) { return "ballistic"; }
         if(n.indexOf("shield") >= 0) { return "shield"; }
         if(n.indexOf("pilot") >= 0) { return "pilot"; }
         if(n.indexOf("astro") >= 0) { return "astro"; }
         if(n.indexOf("payload") >= 0) { return "payload"; }
         if(n.indexOf("outpost management") >= 0 || n.indexOf("outpostmanagement") >= 0) { return "manage"; }
         if(n.indexOf("outpost engineering") >= 0 || n.indexOf("outpostengineering") >= 0) { return "outposteng"; }
         if(n.indexOf("starship engineering") >= 0 || n.indexOf("engineering") >= 0 || n.indexOf("engineer") >= 0) { return "engineer"; }
         if(n.indexOf("engine") >= 0) { return "engine"; }
         if(n.indexOf("scaveng") >= 0) { return "scavenge"; }
         if(n.indexOf("weight") >= 0 || n.indexOf("lift") >= 0) { return "lift"; }
         if(n.indexOf("demol") >= 0) { return "demo"; }
         if(n.indexOf("leader") >= 0 || n.indexOf("command") >= 0) { return "lead"; }
         if(n.indexOf("stealth") >= 0 || n.indexOf("conceal") >= 0) { return "stealth"; }
         if(n.indexOf("security") >= 0 || n.indexOf("theft") >= 0) { return "lock"; }
         if(n.indexOf("gastro") >= 0 || n.indexOf("cuisine") >= 0) { return "gastro"; }
         if(n.indexOf("botany") >= 0) { return "botany"; }
         if(n.indexOf("survey") >= 0) { return "survey"; }
         if(n.indexOf("medic") >= 0 || n.indexOf("wellness") >= 0) { return "medical"; }
         if(n.indexOf("zoo") >= 0 || n.indexOf("geo") >= 0 || n.indexOf("chem") >= 0 || n.indexOf("research") >= 0) { return "science"; }
         return "skill";
      }

      // Purpose: skill-category filter id. 1 combat, 2 pilot, 3 engineering, 4 outpost, 5 science.
      private function hzcrSkillCat(sk:Object) : int
      {
         var k:String = this.hzcrSkillKind(sk);
         if(k == "pilot" || k == "astro") { return 2; }
         if(k == "engineer" || k == "engine" || k == "payload" || k == "robot" || k == "shield") { return 3; }
         if(k == "manage" || k == "outposteng" || k == "botany" || k == "scavenge" || k == "outpost") { return 4; }
         if(k == "science" || k == "survey" || k == "medical" || k == "gastro") { return 5; }
         return 1;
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

      // Purpose: load the game SkillPatches library once. This is runtime access to
      // native skill art. Horizon does not ship Bethesda assets. One load event
      // redraws the roster; there is no poll.
      private function hzcrOpenIconLib() : void
      {
         if(this.hzcrIconLib != null) { return; }
         try
         {
            this.hzcrIconLib = new LibraryLoader(LibraryLoaderConfig.SKILL_PATCHES_LIBRARY_CONFIG);
            this.hzcrIconLib.addEventListener(this.hzcrIconLib.loadCompleteEventName, this.hzcrOnIconLib);
            this.hzcrIconLibBound = true;
         }
         catch(libErr:Error)
         {
            this.hzcrIconLib = null;
         }
      }

      private function hzcrCloseIconLib() : void
      {
         if(this.hzcrIconLib != null && this.hzcrIconLibBound)
         {
            try { this.hzcrIconLib.removeEventListener(this.hzcrIconLib.loadCompleteEventName, this.hzcrOnIconLib); } catch(offErr:Error) { }
         }
         this.hzcrIconLibBound = false;
         if(this.hzcrIconLib != null)
         {
            try { this.hzcrIconLib.UnloadLibrary(); } catch(unErr:Error) { }
         }
         this.hzcrIconLib = null;
      }

      private function hzcrOnIconLib(e:Event) : void
      {
         if(!this.hzcrOn) { return; }
         this.hzcrPaintList();
         this.hzcrPaintDetail();
      }

      // Purpose: place the native skill clip in the well when the library has that
      // exact art name. Scale to fit, keep aspect, and center. Missing or default
      // fallback clips return false so the Horizon vector mark is used instead.
      private function hzcrAttachSkillArt(box:Sprite, sk:Object, well:Number) : Boolean
      {
         if(this.hzcrIconLib == null || !this.hzcrIconLib.isLoaded() || sk == null) { return false; }
         // One native identity for Roster, Board, Matrix, and Crew Profile.
         // LibraryLoader keeps the clip cache; this call does not key off the localized name.
         var art:String = this.hzcrSkillArtName(sk);
         if(art.length == 0) { return false; }
         var clip:MovieClip = null;
         try { clip = this.hzcrIconLib.LoadClip(art, ""); } catch(loadErr:Error) { clip = null; }
         if(clip == null) { return false; }
         var cls:String = "";
         try { cls = getQualifiedClassName(clip); } catch(clsErr:Error) { cls = ""; }
         if(cls.indexOf("PatchFull_Default") >= 0 && art != "PatchFull_Default") { return false; }
         clip.mouseEnabled = false;
         clip.mouseChildren = false;
         clip.tabEnabled = false;
         // SkillPatches frame 1 is the skill glyph. Later rank frames add a near-black plate
         // (#0e0822). Rank stays on the RANK pill, so the well always stops on the glyph frame.
         try { clip.gotoAndStop(1); } catch(frameErr:Error) { }
         var b:Object = null;
         try { b = clip.getBounds(clip); }
         catch(boundsErr:Error) { return false; }
         var bw:Number = b != null ? Number(b.width) : 0;
         var bh:Number = b != null ? Number(b.height) : 0;
         if(bw < 1 || bh < 1) { return false; }
         var pad:Number = 5;
         var fit:Number = Math.min((well - pad * 2) / bw, (well - pad * 2) / bh);
         clip.scaleX = fit;
         clip.scaleY = fit;
         clip.x = well / 2 - (Number(b.x) + bw / 2) * fit;
         clip.y = well / 2 - (Number(b.y) + bh / 2) * fit;
         box.addChild(clip);
         return true;
      }

      // Purpose: colorize a SkillPatches glyph with the live accent and make it opaque.
      // Frame-1 fills are #b7b7b7 at fill-opacity 0.2, so a tint that keeps alpha stays a faint silhouette.
      // Alpha multiplier 5 lifts that 0.2 fill to full opacity. Multipliers stay 0 so the source gray cannot survive.
      // Inactive uses a softer accent that stays well above the dark well.
      private function hzcrTintSkill(clip:MovieClip, act:int) : void
      {
         if(clip == null) { return; }
         var col:uint = this.hzcrAccent;
         var r:Number = (col >> 16) & 255;
         var gch:Number = (col >> 8) & 255;
         var b:Number = col & 255;
         if(act != 1)
         {
            r = Math.min(255, r * 0.72 + 48);
            gch = Math.min(255, gch * 0.72 + 48);
            b = Math.min(255, b * 0.72 + 48);
         }
         else
         {
            r = Math.min(255, r + 28);
            gch = Math.min(255, gch + 28);
            b = Math.min(255, b + 28);
         }
         clip.alpha = 1;
         var ct:ColorTransform = new ColorTransform(0, 0, 0, 5, r, gch, b, 0);
         // Parent-only tint left nested SkillPatches shapes unchanged. Paint every child shape.
         this.hzcrTintTree(clip, ct);
      }

      private function hzcrTintTree(node:*, ct:ColorTransform) : void
      {
         if(node == null || ct == null) { return; }
         try { node.transform.colorTransform = ct; } catch(tintErr:Error) { }
         var n:int = 0;
         try { if(node.numChildren != null) { n = int(node.numChildren); } } catch(countErr:Error) { return; }
         var i:int = 0;
         while(i < n)
         {
            try { this.hzcrTintTree(node.getChildAt(i), ct); } catch(childErr:Error) { }
            i++;
         }
      }

      private function hzcrSkillWell(p:Sprite, sk:Object, x:Number, y:Number, well:Number, act:int) : void
      {
         // A plain well, not the shadowed panel helper. The shadow and the old gold
         // active outline were clipped by the row and read as broken icon borders.
         var box:Sprite = new Sprite();
         box.mouseEnabled = false;
         box.mouseChildren = false;
         box.graphics.beginFill(this.hzcrPanel, 0.95);
         box.graphics.drawRoundRect(0, 0, well, well, 6, 6);
         box.graphics.endFill();
         // Closed filled ring. An inset stroke still lost the right edge in Scaleform.
         // Neutral well. Active state is a separate green badge, never a gold icon.
         this.hzcrRing(box.graphics, 0, 0, well, well, 3, this.hzcrEdge(), 0.85);
         box.x = x;
         box.y = y;
         // SkillPatches bounds can extend past the well. Clip the glyph to the well so a
         // row cannot paint its icon over the crew above or below it.
         box.scrollRect = new Rectangle(0, 0, well, well);
         p.addChild(box);
         var artOk:Boolean = false;
         try { artOk = this.hzcrAttachSkillArt(box, sk, well); }
         catch(artErr:Error)
         {
            artOk = false;
            this.hzcrSkillFault = String(artErr.message);
         }
         if(artOk)
         {
            try
            {
               var artClip:MovieClip = box.getChildAt(box.numChildren - 1) as MovieClip;
               this.hzcrTintSkill(artClip, act);
               // Bright accent mark stays under the native art. If a nested shape still
               // resists the tint, the accent glyph remains readable in the well.
               this.hzcrIcon(box, this.hzcrSkillKind(sk), 6, 6, well - 12, act == 1 ? this.hzcrAccent : this.hzcrTextCol);
               if(artClip != null) { box.setChildIndex(artClip, box.numChildren - 1); }
            }
            catch(tintErr:Error)
            {
               this.hzcrSkillFault = String(tintErr.message);
               this.hzcrIcon(box, this.hzcrSkillKind(sk), 6, 6, well - 12, act == 1 ? this.hzcrAccent : this.hzcrTextCol);
            }
         }
         else
         {
            this.hzcrIcon(box, this.hzcrSkillKind(sk), 6, 6, well - 12, act == 1 ? this.hzcrAccent : this.hzcrTextCol);
         }
         if(act == 1)
         {
            box.graphics.beginFill(0x6FE3A6, 1);
            box.graphics.drawCircle(well - 6, 6, 2.4);
            box.graphics.endFill();
         }
      }

      // Purpose: compact rank pill. The number is always drawn so rank is not color-only.
      // 1 slate, 2 blue, 3 violet, 4 gold. Activation stays a separate green mark.
      private function hzcrRankPill(p:Sprite, rank:int, x:Number, y:Number) : void
      {
         var n:int = rank;
         if(n < 1) { n = 1; }
         if(n > 4) { n = 4; }
         var fill:uint = 0x3A4652;
         if(n == 2) { fill = 0x2A4A6A; }
         else if(n == 3) { fill = 0x4A3A68; }
         else if(n == 4) { fill = 0x6A5A28; }
         var lab:String = this.hzcrT("rank", "RANK") + " " + String(n);
         var pill:Sprite = new Sprite();
         pill.mouseEnabled = false;
         pill.mouseChildren = false;
         pill.graphics.beginFill(fill, 0.95);
         pill.graphics.drawRoundRect(0, 0, 58, 16, 16, 16);
         pill.graphics.endFill();
         pill.x = x;
         pill.y = y;
         p.addChild(pill);
         this.hzcrText(pill, lab, 4, 0, 52, 10, this.hzcrTextCol, true);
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
         this.hzcrPaintChrome();
         this.hzcrPaintList();
         this.hzcrPaintDetail();
      }

      private function hzcrPaintChrome() : void
      {
         this.hzcrDrawGen++;
         this.hzcrClear(this.hzcrChrome);
         this.hzcrHead = null;
         this.hzcrSearchTf = null;
         this.hzcrSearchCaret = null;
         this.hzcrModeBtns = [];
         this.hzcrFiltBtns = [];
         var W:Number = this.hzcrSW;
         var H:Number = this.hzcrSH;
         var sc:Number = HZCR_LRG ? 1.07 : 1;
         this.hzcrChrome.graphics.beginFill(0x04070B, 0.96);
         this.hzcrChrome.graphics.drawRect(0, 0, W, H);
         this.hzcrChrome.graphics.endFill();
         var head:Sprite = this.hzcrGlass(this.hzcrChrome, 28, 16, W - 56, 168);
         head.name = "hzcrHeadCard";
         this.hzcrHead = head;
         var emblem:Sprite = new Sprite();
         emblem.mouseEnabled = false;
         emblem.mouseChildren = false;
         this.hzDrawEmblem(emblem.graphics, 0, 0, 24 * sc, this.hzcrAccent);
         emblem.x = 16;
         emblem.y = 6;
         head.addChild(emblem);
         var titleSize:int = int(16 * sc);
         this.hzcrText(head, "HORIZON UI", 48, 8, 150, titleSize, this.hzcrAccent, true);
         head.graphics.lineStyle(1, this.hzcrAccent, 0.45);
         head.graphics.moveTo(198, 10);
         head.graphics.lineTo(198, 26);
         head.graphics.lineStyle();
         this.hzcrText(head, this.hzcrT("title", "CREW ROSTER"), 210, 8, 280, titleSize, this.hzcrTextCol, true);
         this.hzcrSummaryBadges(head, W - 56);
         head.graphics.lineStyle(1, this.hzcrAccent, 0.35);
         head.graphics.moveTo(18, 40);
         head.graphics.lineTo(W - 74, 40);
         head.graphics.lineStyle();

         var modes:Array = [this.hzcrT("viewRoster", "ROSTER"), this.hzcrT("viewBoard", "BOARD"), this.hzcrT("viewMatrix", "MATRIX")];
         var kinds:Array = ["roster", "board", "matrix"];
         var i:int = 0;
         while(i < modes.length)
         {
            var on:Boolean = this.hzcrMode == i;
            var mb:Sprite = this.hzcrPill(head, 18 + i * 138, 48, 130, 32, on ? this.hzcrAccent : 0x101820, on ? 0.22 : 0.95, on ? this.hzcrAccent : this.hzcrEdge(), 0.9);
            this.hzcrIcon(mb, String(kinds[i]), 8, 6, 20, on ? this.hzcrAccent : this.hzcrTextCol);
            this.hzcrText(mb, String(modes[i]), 32, 7, 88, 12, this.hzcrTextCol, on);
            mb.name = "mode" + i;
            this.hzcrSealHit(mb);
            this.hzcrBindHover(mb, 130, 32);
            mb.addEventListener(MouseEvent.CLICK, this.hzcrClickMode);
            this.hzcrModeBtns.push(mb);
            i++;
         }
         head.graphics.lineStyle(1, this.hzcrAccent, 0.28);
         head.graphics.moveTo(18, 88);
         head.graphics.lineTo(W - 74, 88);
         head.graphics.lineStyle();

         var filts:Array = [this.hzcrT("filtAll", "ALL"), this.hzcrT("filtShip", "SHIP"), this.hzcrT("filtCurrent", "CURRENT OUTPOST"), this.hzcrT("filtOutpost", "OUTPOST"), this.hzcrT("filtUnassigned", "UNASSIGNED")];
         var fx:Number = 18;
         var f:int = 0;
         while(f < filts.length)
         {
            var fw:Number = 64 + String(filts[f]).length * 7;
            var fon:Boolean = this.hzcrFilt == f;
            var fb:Sprite = this.hzcrPill(head, fx, 96, fw, 26, fon ? this.hzcrAccent : 0x101820, fon ? 0.22 : 0.95, fon ? this.hzcrAccent : this.hzcrEdge(), 0.9);
            var fk:String = f == 1 ? "ship" : (f == 2 || f == 3 ? "outpost" : (f == 4 ? "unassigned" : "crew"));
            this.hzcrIcon(fb, fk, 6, 3, 18, fon ? this.hzcrAccent : this.hzcrTextCol);
            this.hzcrText(fb, String(filts[f]), 26, 4, fw - 54, 11, this.hzcrTextCol, fon);
            var chip:Sprite = this.hzcrBox(fb, fw - 28, 4, 22, 18, 0x101820, 0.95, this.hzcrEdge(), 0.7);
            this.hzcrText(chip, String(this.hzcrCountFilt(f)), 2, 1, 18, 10, this.hzcrMute, true);
            fb.name = "filt" + f;
            this.hzcrSealHit(fb);
            this.hzcrBindHover(fb, fw, 26);
            fb.addEventListener(MouseEvent.CLICK, this.hzcrClickFilt);
            this.hzcrFiltBtns.push(fb);
            fx += fw + 8;
            f++;
         }
         var skLabs:Array = [this.hzcrT("skillAll", "ALL SKILLS"), this.hzcrT("skillCombat", "SHIP COMBAT"), this.hzcrT("skillPilot", "PILOTING"), this.hzcrT("skillEngine", "ENGINEERING"), this.hzcrT("skillOutpost", "OUTPOST"), this.hzcrT("skillScience", "SCIENCE")];
         var sx:Number = 18;
         var sk:int = 0;
         while(sk < skLabs.length)
         {
            var sw:Number = 62 + String(skLabs[sk]).length * 7;
            var son:Boolean = this.hzcrSkillFilt == sk;
            var sb:Sprite = this.hzcrPill(head, sx, 130, sw, 26, son ? this.hzcrAccent : 0x101820, son ? 0.22 : 0.95, son ? this.hzcrAccent : this.hzcrEdge(), 0.9);
            var skKind:String = sk == 1 ? "ship" : (sk == 2 ? "pilot" : (sk == 3 ? "engine" : (sk == 4 ? "outpost" : (sk == 5 ? "science" : "crew"))));
            this.hzcrIcon(sb, skKind, 6, 3, 18, son ? this.hzcrAccent : this.hzcrTextCol);
            this.hzcrText(sb, String(skLabs[sk]), 26, 4, sw - 52, 11, this.hzcrTextCol, son);
            var schip:Sprite = this.hzcrBox(sb, sw - 26, 4, 20, 18, 0x101820, 0.95, this.hzcrEdge(), 0.7);
            this.hzcrText(schip, String(this.hzcrCountSkill(sk)), 2, 1, 16, 10, this.hzcrMute, true);
            sb.name = "skf" + sk;
            this.hzcrSealHit(sb);
            this.hzcrBindHover(sb, sw, 26);
            sb.addEventListener(MouseEvent.CLICK, this.hzcrClickSkillFilt);
            sx += sw + 8;
            sk++;
         }
         var sortLab:String = this.hzcrT("sortBy", "SORT BY") + "  " + this.hzcrSortLabel();
         var sortBtn:Sprite = this.hzcrBtn(head, W - 56 - 268, 48, 248, 32, this.hzcrSortOpen ? 0x142D33 : 0x101820, 0.95, this.hzcrSortOpen ? this.hzcrAccent : this.hzcrEdge(), 0.9);
         sortBtn.name = "hzcrSortBtn";
         this.hzcrText(sortBtn, sortLab, 12, 7, 190, 12, this.hzcrTextCol, false);
         sortBtn.graphics.lineStyle(1.6, this.hzcrTextCol, 1);
         sortBtn.graphics.moveTo(220, 12);
         sortBtn.graphics.lineTo(226, 19);
         sortBtn.graphics.lineTo(232, 12);
         sortBtn.graphics.lineStyle();
         this.hzcrSealHit(sortBtn);
         sortBtn.addEventListener(MouseEvent.CLICK, this.hzcrClickSort);
         this.hzcrPaintSearch();
         var reset:Sprite = this.hzcrBtn(head, W - 56 - 268, 130, 248, 26, 0x101820, 0.95, this.hzcrEdge(), 0.8);
         reset.name = "hzcrResetBtn";
         this.hzcrText(reset, this.hzcrT("resetFilters", "RESET FILTERS"), 12, 4, 224, 11, this.hzcrTextCol, true);
         this.hzcrSealHit(reset);
         reset.addEventListener(MouseEvent.CLICK, this.hzcrClickReset);
         this.hzcrPaintFoot(sc);
         if(this.hzcrSortOpen) { this.hzcrDrawSortMenu(W); }
      }

      // Purpose: layered sort popup on the chrome root, above the header card and Reset Filters.
      // Opaque fill and shadow. Hit walk visits later children first, so this menu wins.
      private function hzcrDrawSortMenu(W:Number) : void
      {
         var opts:Array = [this.hzcrT("colName", "NAME"), this.hzcrT("colAssign", "ASSIGNMENT"), this.hzcrT("colSkills", "SKILLS")];
         var menu:Sprite = this.hzcrGlass(this.hzcrChrome, W - 296, 96, 248, 16 + opts.length * 26);
         menu.name = "hzcrSortMenu";
         var oi:int = 0;
         while(oi < opts.length)
         {
            var ob:Sprite = this.hzcrBtn(menu, 8, 8 + oi * 26, 232, 24, this.hzcrSort == oi ? 0x142D33 : 0x101820, 0.98, this.hzcrSort == oi ? this.hzcrAccent : this.hzcrEdge(), 0.85);
            ob.name = "sort" + oi;
            this.hzcrText(ob, String(opts[oi]), 12, 4, 208, 12, this.hzcrTextCol, this.hzcrSort == oi);
            this.hzcrSealHit(ob);
            ob.addEventListener(MouseEvent.CLICK, this.hzcrClickSortOpt);
            oi++;
         }
      }

      // Purpose: Horizon footer card with live keycaps. Replaces the old hint line.
      private function hzcrPaintFoot(sc:Number) : void
      {
         var foot:Sprite = this.hzcrGlass(this.hzcrChrome, 28, this.hzcrSH - 56, this.hzcrSW - 56, 44);
         foot.name = "hzcrFootCard";
         var x:Number = 16;
         x = this.hzcrFootBit(foot, x, this.hzcrT("assign", "ASSIGN"), this.hzcrKeyName("Accept", "E"));
         x = this.hzcrFootBit(foot, x, this.hzcrT("unassign", "UNASSIGN"), this.hzcrKeyName("XButton", "X"));
         x = this.hzcrFootBit(foot, x, this.hzcrT("viewRoster", "ROSTER") + " / " + this.hzcrT("viewBoard", "BOARD") + " / " + this.hzcrT("viewMatrix", "MATRIX"), this.hzcrKeyName("YButton", "Y"));
         this.hzcrFootBit(foot, x, this.hzcrT("back", "BACK"), this.hzcrKeyName("Cancel", "TAB"));
      }

      private function hzcrFootBit(foot:Sprite, x:Number, lab:String, key:String) : Number
      {
         var probe:TextField = this.hzcrText(foot, lab, 0, 0, 360, 11, this.hzcrTextCol, true);
         var keyProbe:TextField = this.hzcrText(foot, key, 0, 0, 80, 11, this.hzcrTextCol, true);
         var keyW:Number = Math.max(22, keyProbe.textWidth + 14);
         if(keyProbe.parent == foot) { foot.removeChild(keyProbe); }
         var w:Number = Math.max(90, probe.textWidth + keyW + 36);
         if(probe.parent == foot) { foot.removeChild(probe); }
         var bit:Sprite = this.hzcrBox(foot, x, 6, w, 32, 0x101820, 0.95, this.hzcrEdge(), 0.8);
         bit.mouseEnabled = false;
         bit.mouseChildren = false;
         var kw:Number = this.hzcrKeycap(bit, 8, 6, key, this.hzcrTextCol);
         this.hzcrText(bit, lab, 8 + kw + 10, 7, w - kw - 26, 11, this.hzcrTextCol, true);
         return x + w + 10;
      }

      private function hzcrSortLabel() : String
      {
         if(this.hzcrSort == 1) { return this.hzcrT("colAssign", "ASSIGNMENT"); }
         if(this.hzcrSort == 2) { return this.hzcrT("colSkills", "SKILLS"); }
         return this.hzcrT("colName", "NAME");
      }

      private function hzcrCountFilt(f:int) : int
      {
         if(this.hzcrCrew == null) { return 0; }
         var n:int = 0;
         var i:int = 0;
         var keepF:int = this.hzcrFilt;
         var keepS:int = this.hzcrSkillFilt;
         this.hzcrFilt = f;
         this.hzcrSkillFilt = 0;
         while(i < this.hzcrCrew.length)
         {
            if(this.hzcrFiltOk(this.hzcrCrew[i])) { n++; }
            i++;
         }
         this.hzcrFilt = keepF;
         this.hzcrSkillFilt = keepS;
         return n;
      }

      private function hzcrCountSkill(sk:int) : int
      {
         if(this.hzcrCrew == null) { return 0; }
         var n:int = 0;
         var i:int = 0;
         while(i < this.hzcrCrew.length)
         {
            if(sk == 0 || this.hzcrCrewHasSkillCat(this.hzcrCrew[i], sk)) { n++; }
            i++;
         }
         return n;
      }

      private function hzcrSummaryBadges(head:Sprite, cardW:Number) : void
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
         var labs:Array = [this.hzcrT("total", "TOTAL") + " " + String(total), this.hzcrT("assigned", "ASSIGNED") + " " + String(assigned), this.hzcrT("unassigned", "UNASSIGNED") + " " + String(unassigned)];
         var shipCap:String = this.hzcrCapKind(0);
         var outCap:String = this.hzcrCapKind(1);
         if(shipCap.length > 0) { labs.push(this.hzcrT("filtShip", "SHIP") + " " + shipCap); }
         if(outCap.length > 0) { labs.push(this.hzcrT("filtOutpost", "OUTPOST") + " " + outCap); }
         var x:Number = 500;
         i = 0;
         while(i < labs.length && x < cardW - 180)
         {
            var lab:String = String(labs[i]);
            var bw:Number = 18 + lab.length * 7;
            var b:Sprite = this.hzcrBox(head, x, 12, bw, 22, 0x101820, 0.95, this.hzcrEdge(), 0.7);
            this.hzcrText(b, lab, 8, 2, bw - 12, 11, this.hzcrMute, true);
            x += bw + 8;
            i++;
         }
      }

      private function hzcrCapKind(kind:int) : String
      {
         if(this.hzcrDest == null || this.hzcrDest.length == 0) { return ""; }
         var occ:int = 0;
         var tot:int = 0;
         var known:Boolean = false;
         var i:int = 0;
         while(i < this.hzcrDest.length)
         {
            var d:Object = this.hzcrDest[i];
            if(d != null && d.uAssignmentType !== undefined && int(d.uAssignmentType) == kind && d.uOccupiedCrewSlots !== undefined && d.uTotalCrewSlots !== undefined)
            {
               occ += int(d.uOccupiedCrewSlots);
               tot += int(d.uTotalCrewSlots);
               known = true;
            }
            i++;
         }
         if(!known || tot <= 0) { return ""; }
         return String(occ) + "/" + String(tot);
      }

      // Purpose: update the search label, caret, and focus ring on the live box.
      // Removing hzcrSearchBox on the first press destroyed the control before CLICK.
      private function hzcrSearchSync() : void
      {
         var box:* = this.hzcrHead != null ? this.hzcrHead.getChildByName("hzcrSearchBox") : null;
         if(box == null || this.hzcrSearchTf == null)
         {
            this.hzcrPaintSearch();
            return;
         }
         var clrNow:* = box.getChildByName("hzcrClearBtn");
         if((this.hzcrQuery.length > 0) != (clrNow != null))
         {
            this.hzcrPaintSearch();
            return;
         }
         var searchW:Number = Math.max(360, this.hzcrSW - 56 - 440 - 280);
         box.graphics.clear();
         box.graphics.beginFill(0x000000, 0.22);
         box.graphics.drawRoundRect(1, 2, searchW, 32, 8, 8);
         box.graphics.endFill();
         box.graphics.beginFill(0x0E1419, 1);
         box.graphics.drawRoundRect(0, 0, searchW, 32, 8, 8);
         box.graphics.endFill();
         this.hzcrRing(box.graphics, 0, 0, searchW, 32, 4, this.hzcrSearchOn ? this.hzcrAccent : this.hzcrEdge(), 1);
         var shown:String = this.hzcrQuery.length > 0 ? this.hzcrQuery : (this.hzcrSearchOn ? "" : this.hzcrT("search", "Search crew, skills, assignments..."));
         this.hzcrSearchTf.text = shown;
         this.hzcrSearchTf.setTextFormat(new TextFormat(this.hzcrFont, 13, this.hzcrSearchOn || this.hzcrQuery.length > 0 ? this.hzcrTextCol : this.hzcrMute, false));
         if(this.hzcrSearchCaret != null)
         {
            this.hzcrSearchCaret.visible = this.hzcrSearchOn;
            this.hzcrSearchCaret.x = 36 + Math.min(400, this.hzcrSearchTf.textWidth + 2);
         }
         this.hzcrSearchPaintOn = this.hzcrSearchOn;
      }

      private function hzcrPaintSearch() : void
      {
         if(this.hzcrHead == null) { return; }
         var old:* = this.hzcrHead.getChildByName("hzcrSearchBox");
         if(old != null) { this.hzcrHead.removeChild(old); }
         var searchW:Number = Math.max(360, this.hzcrSW - 56 - 440 - 280);
         var search:Sprite = this.hzcrBtn(this.hzcrHead, 440, 48, searchW, 32, 0x0E1419, 1, this.hzcrSearchOn ? this.hzcrAccent : this.hzcrEdge(), 1);
         search.name = "hzcrSearchBox";
         // The clear control is a child. Keep child hits on, and leave the label inert.
         search.mouseChildren = true;
         search.addEventListener(MouseEvent.CLICK, this.hzcrClickSearch);
         this.hzcrIcon(search, "search", 8, 7, 20, this.hzcrSearchOn ? this.hzcrAccent : this.hzcrMute);
         var shown:String = this.hzcrQuery.length > 0 ? this.hzcrQuery : (this.hzcrSearchOn ? "" : this.hzcrT("search", "Search crew, skills, assignments..."));
         this.hzcrSearchTf = this.hzcrText(search, shown, 34, 7, searchW - 80, 13, this.hzcrSearchOn || this.hzcrQuery.length > 0 ? this.hzcrTextCol : this.hzcrMute, false);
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
         var keyX:Number = this.hzcrQuery.length > 0 ? searchW - 68 : searchW - 38;
         var key:Sprite = this.hzcrBox(search, keyX, 5, 28, 24, 0x101820, 1, this.hzcrEdge(), 0.9);
         key.mouseEnabled = false;
         key.mouseChildren = false;
         this.hzcrText(key, "/", 9, 2, 14, 13, this.hzcrMute, true);
         if(this.hzcrQuery.length > 0)
         {
            var clr:Sprite = this.hzcrBox(search, searchW - 34, 5, 26, 24, 0x132028, 1, this.hzcrEdge(), 1);
            clr.name = "hzcrClearBtn";
            clr.buttonMode = true;
            clr.mouseEnabled = true;
            clr.mouseChildren = false;
            var xt:TextField = this.hzcrText(clr, "X", 0, 2, 26, 14, this.hzcrTextCol, true);
            xt.x = (26 - xt.textWidth) / 2 - 2;
            this.hzcrSealHit(clr);
            clr.addEventListener(MouseEvent.CLICK, this.hzcrClickClear);
         }
         this.hzcrSearchPaintOn = this.hzcrSearchOn;
      }

      private function hzcrListGeom() : Object
      {
         var detailW:Number = this.hzcrDetailOn ? this.hzcrDetailW : 48;
         var gap:Number = 16;
         var foldW:Number = 8;
         var leftW:Number = this.hzcrSW - detailW - 28 - gap - 28;
         if(leftW < 420) { leftW = 420; }
         var top:Number = 200;
         var listH:Number = this.hzcrSH - top - 68;
         // A bad stage measure must not collapse the roster to one row.
         // 240 px still leaves the header, footer, and several 58 px rows.
         if(!(listH >= 240)) { listH = 1080 - top - 68; }
         var foldX:Number = 28 + leftW + 4;
         var rightX:Number = 28 + leftW + gap;
         return {"detailW":detailW,"leftW":leftW,"top":top,"listH":listH,"rightX":rightX,"foldX":foldX,"foldW":foldW};
      }

      private function hzcrPaintList() : void
      {
         if(this.hzcrListHost == null) { return; }
         this.hzcrDrawGen++;
         this.hzcrClear(this.hzcrListHost);
         var g:Object = this.hzcrListGeom();
         var left:Sprite = this.hzcrGlass(this.hzcrListHost, 28, Number(g.top), Number(g.leftW), Number(g.listH));
         var water:Sprite = new Sprite();
         water.mouseEnabled = false;
         water.mouseChildren = false;
         this.hzcrOrbit(water, Number(g.leftW), Number(g.listH));
         left.addChild(water);
         // The outer card, column headers, background, and scrollbar stay on this
         // glass. 1b3747b masked the whole card from a shape at list-host 0,0, and
         // Scaleform clipped the card and hid every allocated row. Rows live in
         // their own container and are already limited to the visible window.
         var nameW:Number = Number(g.leftW) * 0.22;
         var asgW:Number = Number(g.leftW) * 0.22;
         var colN:Sprite = this.hzcrBtn(left, 16, 6, nameW - 8, 22, 0x101820, 0.2, this.hzcrEdge(), 0.2);
         colN.name = "colh0";
         this.hzcrText(colN, this.hzcrT("colName", "NAME"), 4, 2, nameW - 16, 11, this.hzcrMute, true);
         this.hzcrSealHit(colN);
         colN.addEventListener(MouseEvent.CLICK, this.hzcrClickCol);
         var colA:Sprite = this.hzcrBtn(left, 16 + nameW, 6, asgW - 8, 22, 0x101820, 0.2, this.hzcrEdge(), 0.2);
         colA.name = "colh1";
         this.hzcrText(colA, this.hzcrT("colAssign", "ASSIGNMENT"), 4, 2, asgW - 16, 11, this.hzcrMute, true);
         this.hzcrSealHit(colA);
         colA.addEventListener(MouseEvent.CLICK, this.hzcrClickCol);
         var colS:Sprite = this.hzcrBtn(left, 16 + nameW + asgW, 6, 90, 22, 0x101820, 0.2, this.hzcrEdge(), 0.2);
         colS.name = "colh2";
         this.hzcrText(colS, this.hzcrT("colSkills", "SKILLS"), 4, 2, 80, 11, this.hzcrMute, true);
         this.hzcrSealHit(colS);
         colS.addEventListener(MouseEvent.CLICK, this.hzcrClickCol);
         // While a query is typed, the header count is the search result across every skill.
         // The selected skill pill is unchanged and returns when the query is cleared.
         if(this.hzcrQuery.length > 0)
         {
            var matchN:int = this.hzcrView != null ? this.hzcrView.length : 0;
            var scopeLab:String = (this.hzcrSkillFilt > 0 ? this.hzcrT("searchAll", "ALL CREW") : this.hzcrT("searchHits", "MATCHES")) + "  " + String(matchN);
            var scopeX:Number = this.hzcrMode != 0 ? Number(g.leftW) - 520 : Number(g.leftW) - 280;
            this.hzcrText(left, scopeLab, scopeX, 8, 250, 11, this.hzcrMute, true);
         }
         if(this.hzcrMode != 0)
         {
            var exp:Sprite = this.hzcrBtn(left, Number(g.leftW) - 248, 6, 108, 22, 0x101820, 0.95, this.hzcrEdge(), 0.7);
            exp.name = "hzcrExpandAll";
            this.hzcrText(exp, this.hzcrT("expandAll", "EXPAND ALL"), 8, 3, 96, 10, this.hzcrMute, true);
            this.hzcrSealHit(exp);
            exp.addEventListener(MouseEvent.CLICK, this.hzcrClickExpand);
            var colp:Sprite = this.hzcrBtn(left, Number(g.leftW) - 132, 6, 112, 22, 0x101820, 0.95, this.hzcrEdge(), 0.7);
            colp.name = "hzcrCollapseAll";
            this.hzcrText(colp, this.hzcrT("collapseAll", "COLLAPSE ALL"), 8, 3, 100, 10, this.hzcrMute, true);
            this.hzcrSealHit(colp);
            colp.addEventListener(MouseEvent.CLICK, this.hzcrClickCollapse);
         }
         var rows:Sprite = new Sprite();
         rows.name = "hzcrRowHost";
         rows.x = 0;
         rows.y = 32;
         rows.mouseEnabled = false;
         rows.mouseChildren = true;
         left.addChild(rows);
         if(this.hzcrView == null || this.hzcrView.length == 0)
         {
            this.hzcrText(rows, this.hzcrEmptyText(), 16, 8, Number(g.leftW) - 48, 14, this.hzcrMute, false);
            this.hzcrDrawBar(left, Number(g.leftW), Number(g.listH));
            return;
         }
         var rowH:Number = 58;
         this.hzcrRowsVis = int((Number(g.listH) - 36) / rowH);
         if(this.hzcrRowsVis < 4) { this.hzcrRowsVis = 4; }
         var y:Number = 0;
         var i:int = this.hzcrScroll;
         var drawn:int = 0;
         var faults:int = 0;
         var faultLine:String = "";
         var dbgRows:String = "";
         var selInk:uint = this.hzcrTextCol;
         var rowW:Number = Number(g.leftW) - 40;
         while(i < this.hzcrView.length && drawn < this.hzcrRowsVis && y + rowH < Number(g.listH) - 40)
         {
            var row:Object = this.hzcrView[i];
            var kidsBefore:int = rows.numChildren;
            var step:Number = row != null && row.kind == "h" ? 32 : rowH;
            // One bad skill clip must not stop the rows under it. A failed row is
            // removed and Y still advances, otherwise the next crew is painted on
            // top of the unfinished row.
            this.hzcrPaintStep = "row";
            try
            {
            if(row.kind == "h")
            {
               var head:Sprite = this.hzcrBtn(rows, 12, y, rowW - 12, 28, this.hzcrPanel, 0.9, this.hzcrEdge(), 0.6);
               var gkey:String = String(row.key != null ? row.key : row.title);
               var open:Boolean = this.hzcrCollapsed == null || this.hzcrCollapsed[gkey] !== true;
               this.hzcrPlusMinus(head, 6, 5, open, open ? this.hzcrAccent : this.hzcrTextCol);
               var cap:String = String(row.cap != null ? row.cap : "");
               this.hzcrText(head, String(row.title).toUpperCase(), 30, 5, rowW - 120, 12, this.hzcrTextCol, true);
               var chip:Sprite = this.hzcrBox(head, rowW - 70, 4, 34, 20, 0x101820, 0.95, this.hzcrEdge(), 0.7);
               this.hzcrText(chip, String(row.count), 4, 2, 28, 11, this.hzcrMute, true);
               if(cap.length > 0) { this.hzcrText(head, cap, Number(g.leftW) - 220, 5, 140, 11, this.hzcrMute, false); }
               head.name = "grp" + gkey;
               this.hzcrSealHit(head);
               head.addEventListener(MouseEvent.CLICK, this.hzcrClickGroup);
            }
            else
            {
               var c:Object = row.c;
               var sel:Boolean = i == this.hzcrSel;
               var alt:Boolean = (drawn % 2) == 1;
               var fill:uint = sel ? this.hzcrSelectFill() : (alt ? this.hzcrLift(this.hzcrCard) : this.hzcrCard);
               var card:Sprite = this.hzcrBtn(rows, 12, y, rowW - 12, rowH - 6, fill, sel ? 0.96 : this.hzcrCardA, this.hzcrEdge(), sel ? 0.7 : 0.45);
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
                  this.hzcrIcon(card, this.hzcrTypeKind(c), 8, 10, 28, sel ? selInk : this.hzcrTextCol);
                  this.hzcrText(card, String(c.sName != null ? c.sName : ""), 42, 6, nameW - 50, 14, ink, true);
                  this.hzcrText(card, this.hzcrTypeName(c), 42, 28, nameW - 50, 11, mute, false);
               }
               if(this.hzcrCols.assign != false)
               {
                  var ak:String = this.hzcrAssignKind(c);
                  var pill:Sprite = this.hzcrBox(card, nameW, 8, asgW - 12, 36, 0x101820, 0.9, this.hzcrEdge(), 0.6);
                  this.hzcrIcon(pill, ak, 4, 8, 20, mute);
                  var badge:String = String(c.sAssignment != null && String(c.sAssignment).length > 0 ? c.sAssignment : this.hzcrT("unassigned", "UNASSIGNED"));
                  this.hzcrText(pill, badge, 28, 2, asgW - 44, 12, ink, false);
                  this.hzcrText(pill, this.hzcrLoc(c), 28, 18, asgW - 44, 11, mute, false);
               }
               if(this.hzcrCols.skills != false && c.aSkills != null)
               {
                  var sx:Number = nameW + asgW;
                  var s:int = 0;
                  var skillN:int = 0;
                  var scan:int = 0;
                  while(scan < c.aSkills.length) { if(this.hzcrSkillOk(c.aSkills[scan])) { skillN++; } scan++; }
                  var skillRoom:Number = rowW - sx - 16;
                  var skillW:Number = skillN > 0 ? skillRoom / skillN : 160;
                  if(skillW < 156) { skillW = 156; }
                  if(skillW > 240) { skillW = 240; }
                  while(s < c.aSkills.length && sx + 48 < rowW - 8)
                  {
                     var sk:Object = c.aSkills[s];
                     if(!this.hzcrSkillOk(sk)) { s++; continue; }
                     var act:int = this.hzcrSkillAct(c, sk);
                     this.hzcrSkillWell(card, sk, sx, 8, 32, act);
                     var label:String = String(sk.sName);
                     var rank:int = sk.uRank != null ? int(sk.uRank) : 1;
                     this.hzcrText(card, skillW >= 156 ? label : this.hzcrEllipsis(label, skillW - 52, 11), sx + 42, 6, skillW - 50, 11, act == 1 ? ink : mute, false);
                     this.hzcrRankPill(card, rank, sx + 42, 28);
                     sx += skillW;
                     s++;
                  }
               }
               card.name = "row" + i;
               this.hzcrPaintStep = "seal";
               this.hzcrSealHit(card);
               card.addEventListener(MouseEvent.CLICK, this.hzcrClickRow);
            }
            }
            catch(rowErr:Error)
            {
               while(rows.numChildren > kidsBefore) { rows.removeChildAt(rows.numChildren - 1); }
               faults++;
               if(HZCR_DEBUG && faultLine.length == 0)
               {
                  var faultWho:String = row != null && row.c != null && row.c.sName != null ? String(row.c.sName) : "";
                  var faultId:String = row != null && row.c != null && row.c.uHandle != null ? String(row.c.uHandle) : "";
                  // Keep the first fault. The paint summary used to overwrite this
                  // line before the DLL could log the handle, name, step, and message.
                  faultLine = "dbg=rowfault i=" + String(i) + " id=" + faultId + " name=" + faultWho + " step=" + this.hzcrPaintStep + " " + String(rowErr.message);
               }
            }
            // Y advances even when the row faulted. Sharing one Y is what stacked
            // later crew text and skill icons under the last readable row.
            if(HZCR_DEBUG && row != null && row.kind != "h")
            {
               var who:String = row.c != null && row.c.sName != null ? String(row.c.sName) : "";
               var slot:Sprite = rows.getChildByName("row" + i) as Sprite;
               dbgRows += " [" + i + " y=" + int(y + 32) + " h=" + int(rowH) + " vis=" + (slot != null && slot.visible ? "1" : "0") + " a=" + (slot != null ? int(slot.alpha * 100) : 0) + " " + who + "]";
            }
            y += step;
            if(row == null || row.kind != "h") { drawn++; }
            i++;
         }
         if(HZCR_DEBUG)
         {
            var selNow:Object = this.hzcrSelected();
            var selName:String = selNow != null && selNow.sName != null ? String(selNow.sName) : "";
            if(faultLine.length > 0) { this.hzcrDbg = faultLine + " faults=" + String(faults); }
            else { this.hzcrDbg = "dbg=native=" + String(this.hzcrCrew != null ? this.hzcrCrew.length : 0) + " filtered=" + String(this.hzcrView != null ? this.hzcrView.length : 0) + " alloc=" + String(drawn) + " vis=" + String(drawn) + " faults=" + String(faults) + " sel=" + String(this.hzcrSel) + " " + selName + dbgRows; }
         }
         this.hzcrDrawBar(left, Number(g.leftW), Number(g.listH));
      }

      // Purpose: scrollbar sits on the outer card, outside the row container.
      // Wheel input already moves the visible window. The thumb only shows position.
      private function hzcrDrawBar(left:Sprite, leftW:Number, listH:Number) : void
      {
         if(left == null || this.hzcrView == null || this.hzcrView.length <= this.hzcrRowsVis) { return; }
         var track:Sprite = new Sprite();
         track.name = "hzcrScrollTrack";
         track.mouseEnabled = false;
         track.mouseChildren = false;
         track.graphics.beginFill(0x101820, 0.85);
         track.graphics.drawRoundRect(0, 0, 10, listH - 48, 4, 4);
         track.graphics.endFill();
         track.x = leftW - 22;
         track.y = 36;
         var span:Number = listH - 48;
         var thumbH:Number = Math.max(28, span * this.hzcrRowsVis / this.hzcrView.length);
         var maxS:int = this.hzcrView.length - this.hzcrRowsVis;
         var travel:Number = span - thumbH;
         var thumbY:Number = maxS > 0 ? travel * this.hzcrScroll / maxS : 0;
         track.graphics.beginFill(this.hzcrAccent, 0.9);
         track.graphics.drawRoundRect(1, thumbY, 8, thumbH, 4, 4);
         track.graphics.endFill();
         left.addChild(track);
      }

      private function hzcrPaintDetail() : void
      {
         if(this.hzcrDetailHost == null) { return; }
         this.hzcrClear(this.hzcrDetailHost);
         var g:Object = this.hzcrListGeom();
         var detailW:Number = Number(g.detailW);
         var rightX:Number = Number(g.rightX);
         if(this.hzcrDetailOn)
         {
            var grip:Sprite = new Sprite();
            grip.name = "hzcrResize";
            grip.buttonMode = true;
            grip.mouseChildren = false;
            grip.graphics.beginFill(this.hzcrMute, 0.28);
            grip.graphics.drawRoundRect(0, 0, 6, 56, 6, 6);
            grip.graphics.endFill();
            grip.x = rightX - 11;
            grip.y = Number(g.top) + Number(g.listH) * 0.5 - 28;
            this.hzcrDetailHost.addChild(grip);
         }
         var right:Sprite = this.hzcrGlass(this.hzcrDetailHost, rightX, Number(g.top), detailW, Number(g.listH));
         right.scrollRect = new Rectangle(0, 0, detailW, Number(g.listH));
         this.hzcrOrbit(right, detailW, Number(g.listH));
         var fold:Sprite = this.hzcrBtn(right, detailW - 78, 10, 60, 22, 0x101820, 0.95, this.hzcrEdge(), 0.8);
         fold.name = "hzcrFoldBtn";
         this.hzcrText(fold, this.hzcrDetailOn ? this.hzcrT("hide", "HIDE") : ">", 10, 2, 44, 11, this.hzcrMute, true);
         this.hzcrSealHit(fold);
         fold.addEventListener(MouseEvent.CLICK, this.hzcrClickFold);
         if(!this.hzcrDetailOn)
         {
            this.hzcrText(right, ">", 18, 36, 20, 16, this.hzcrAccent, true);
            return;
         }
         var c:Object = this.hzcrSelected();
         this.hzcrRail(right, 16, 14);
         this.hzcrText(right, this.hzcrT("profile", "CREW PROFILE"), 26, 12, detailW - 110, 12, this.hzcrMute, true);
         // Zero matches is a deliberate empty profile. A stale index must not hide the pane.
         if(c == null)
         {
            this.hzcrText(right, this.hzcrEmptyText(), 22, 48, detailW - 44, 14, this.hzcrMute, false);
            return;
         }
         var well:Sprite = this.hzcrBox(right, 22, 40, 52, 52, 0x101820, 0.95, this.hzcrEdge(), 0.7);
         well.mouseEnabled = false;
         this.hzcrIcon(well, this.hzcrTypeKind(c), 6, 6, 40, this.hzcrTextCol);
         this.hzcrText(right, String(c.sName != null ? c.sName : ""), 84, 40, detailW - 110, 20, this.hzcrTextCol, true);
         this.hzcrText(right, this.hzcrTypeName(c), 84, 64, detailW - 110, 13, this.hzcrMute, false);
         var assigned:Boolean = int(c.uAssignmentType) != ShipCrewUtils.ASSIGNMENT_TYPE_UNASSIGNED;
         var badge:Sprite = this.hzcrBox(right, 22, 102, 140, 22, assigned ? 0x16302A : 0x1A242C, 0.95, assigned ? 0x6FE3A6 : this.hzcrEdge(), 0.8);
         this.hzcrText(badge, assigned ? this.hzcrT("assigned", "ASSIGNED") : this.hzcrT("unassigned", "UNASSIGNED"), 8, 2, 124, 11, assigned ? 0x6FE3A6 : this.hzcrMute, true);
         var dest:Sprite = this.hzcrBox(right, 22, 132, detailW - 44, 70, 0x101820, 0.92, this.hzcrEdge(), 0.7);
         this.hzcrIcon(dest, this.hzcrAssignKind(c), 8, 8, 20, this.hzcrMute);
         this.hzcrText(dest, this.hzcrT("destination", "DESTINATION"), 34, 6, detailW - 90, 10, this.hzcrMute, true);
         this.hzcrText(dest, String(c.sAssignment != null && String(c.sAssignment).length > 0 ? c.sAssignment : this.hzcrT("unassigned", "UNASSIGNED")), 34, 22, detailW - 90, 13, this.hzcrTextCol, true);
         this.hzcrText(dest, this.hzcrT("location", "LOCATION") + "  " + this.hzcrLoc(c), 34, 42, detailW - 90, 12, this.hzcrMute, false);
         var cap:String = this.hzcrCapFor(String(c.sAssignment != null ? c.sAssignment : ""));
         if(cap.length > 0) { this.hzcrText(dest, cap, detailW - 180, 6, 120, 11, this.hzcrMute, true); }
         var flags:String = "";
         if(Boolean(c.bNew)) { flags += this.hzcrT("new", "NEW") + "  "; }
         if(Boolean(c.bReassignDisabled)) { flags += this.hzcrT("locked", "REASSIGN DISABLED") + "  "; }
         if(c.bCurrent !== undefined && c.bCurrent !== null && Boolean(c.bCurrent)) { flags += this.hzcrT("here", "CURRENT OUTPOST") + "  "; }
         if(c.uSlotCost !== undefined && c.uSlotCost !== null) { flags += this.hzcrT("slotCost", "SLOTS") + " " + String(c.uSlotCost); }
         this.hzcrText(right, flags, 22, 208, detailW - 44, 12, this.hzcrMute, false);
         this.hzcrRail(right, 16, 230);
         this.hzcrText(right, this.hzcrT("skills", "SKILLS"), 26, 228, 200, 12, this.hzcrMute, true);
         var help:TextField = this.hzcrText(right, this.hzcrT("skillHelp", "ACTIVE: Starfield is using this skill for the current assignment. INACTIVE: the crew member has the skill, but it is not contributing now."), 26, 246, detailW - 48, 11, this.hzcrMute, false);
         help.wordWrap = true;
         help.multiline = true;
         help.height = 32;
         var y:Number = 282;
         if(c.aSkills != null)
         {
            var i:int = 0;
            while(i < c.aSkills.length && y < Number(g.listH) - 64)
            {
               var sk:Object = c.aSkills[i];
               i++;
               if(!this.hzcrSkillOk(sk)) { continue; }
               var actN:int = this.hzcrSkillAct(c, sk);
               var desc:String = sk.sDescription != null ? String(sk.sDescription) : "";
               var cardH:Number = desc.length > 0 ? 72 : 52;
               var card:Sprite = this.hzcrBox(right, 22, y, detailW - 44, cardH, this.hzcrPanel, 0.92, this.hzcrEdge(), 0.7);
               this.hzcrSkillWell(card, sk, 10, 8, 36, actN);
               this.hzcrText(card, String(sk.sName), 54, 8, detailW - 176, 13, this.hzcrTextCol, true);
               var rankN:int = sk.uRank != null ? int(sk.uRank) : 1;
               this.hzcrRankPill(card, rankN > 0 ? rankN : 1, 54, 28);
               if(actN >= 0)
               {
                  var act:Sprite = this.hzcrBox(card, detailW - 160, 12, 96, 22, actN == 1 ? 0x16302A : 0x1A242C, 0.95, actN == 1 ? 0x6FE3A6 : this.hzcrEdge(), 0.75);
                  this.hzcrText(act, actN == 1 ? this.hzcrT("active", "ACTIVE") : this.hzcrT("inactive", "INACTIVE"), 8, 2, 82, 11, actN == 1 ? 0x6FE3A6 : this.hzcrMute, true);
               }
               if(desc.length > 0) { this.hzcrText(card, desc, 54, 48, detailW - 80, 11, this.hzcrMute, false); }
               y += cardH + 6;
            }
         }
         var btnY:Number = Number(g.listH) - 48;
         var asg:Sprite = this.hzcrBtn(right, 22, btnY, 168, 32, this.hzcrCard, 0.95, this.hzcrAccent, 1);
         asg.name = "hzcrAssignBtn";
         this.hzcrIcon(asg, "assign", 8, 6, 20, this.hzcrTextCol);
         this.hzcrText(asg, this.hzcrT("assign", "ASSIGN"), 32, 6, 80, 13, this.hzcrTextCol, true);
         this.hzcrKeycapRight(asg, 168, 6, this.hzcrKeyName("Accept", "E"), this.hzcrTextCol);
         this.hzcrSealHit(asg);
         asg.addEventListener(MouseEvent.CLICK, this.hzcrClickAssign);
         var unas:Sprite = this.hzcrBtn(right, 200, btnY, 176, 32, this.hzcrCard, 0.9, this.hzcrEdge(), 0.9);
         unas.name = "hzcrUnassignBtn";
         this.hzcrIcon(unas, "unassign", 8, 6, 20, this.hzcrTextCol);
         this.hzcrText(unas, this.hzcrT("unassign", "UNASSIGN"), 32, 6, 88, 13, this.hzcrTextCol, true);
         this.hzcrKeycapRight(unas, 176, 6, this.hzcrKeyName("XButton", "X"), this.hzcrTextCol);
         this.hzcrSealHit(unas);
         unas.addEventListener(MouseEvent.CLICK, this.hzcrClickUnassign);
         right.scrollRect = new Rectangle(0, 0, detailW, Number(g.listH));
      }

      private function hzcrClickSort(e:MouseEvent) : void
      {
         if(this.hzcrMouseActed) { this.hzcrMouseActed = false; return; }
         this.hzcrSortOpen = !this.hzcrSortOpen;
         this.hzcrPaintChrome();
      }
      private function hzcrClickSortOpt(e:MouseEvent) : void
      {
         if(this.hzcrMouseActed) { this.hzcrMouseActed = false; return; }
         this.hzcrPickSort(int(String(e.currentTarget.name).substr(4)));
      }
      private function hzcrClickSkillFilt(e:MouseEvent) : void
      {
         if(this.hzcrMouseActed) { this.hzcrMouseActed = false; return; }
         this.hzcrSetSkillFilt(int(String(e.currentTarget.name).substr(3)));
      }
      private function hzcrClickCol(e:MouseEvent) : void
      {
         if(this.hzcrMouseActed) { this.hzcrMouseActed = false; return; }
         this.hzcrPickSort(int(String(e.currentTarget.name).substr(4)));
      }
      private function hzcrClickGroup(e:MouseEvent) : void
      {
         if(this.hzcrMouseActed) { this.hzcrMouseActed = false; return; }
         this.hzcrToggleGroup(String(e.currentTarget.name).substr(3));
      }
      private function hzcrClickExpand(e:MouseEvent) : void
      {
         if(this.hzcrMouseActed) { this.hzcrMouseActed = false; return; }
         this.hzcrSetAllGroups(false);
      }
      private function hzcrClickCollapse(e:MouseEvent) : void
      {
         if(this.hzcrMouseActed) { this.hzcrMouseActed = false; return; }
         this.hzcrSetAllGroups(true);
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
      private function hzcrClickClear(e:MouseEvent) : void
      {
         // Stop the bubble before the acted-return. Mouse up already cleared the
         // query, and the trailing CLICK would otherwise reach hzcrClickSearch
         // and turn typing capture back on.
         if(e != null) { e.stopPropagation(); }
         if(this.hzcrMouseActed) { this.hzcrMouseActed = false; return; }
         this.hzcrClearSearch();
      }
      private function hzcrClickReset(e:MouseEvent) : void
      {
         if(this.hzcrMouseActed) { this.hzcrMouseActed = false; return; }
         this.hzcrResetFilters();
      }
      private function hzcrClickSearch(e:MouseEvent) : void
      {
         if(this.hzcrMouseActed) { this.hzcrMouseActed = false; return; }
         this.hzcrBindStage();
         this.hzcrSearchOn = true;
         this.hzcrSearchRedraw = false;
         this.hzcrSearchSync();
      }
      private function hzcrClickFold(e:MouseEvent) : void
      {
         if(this.hzcrMouseActed) { this.hzcrMouseActed = false; return; }
         this.hzcrSearchRelease();
         this.hzcrDetailOn = !this.hzcrDetailOn;
         this.hzcrDraw();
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
