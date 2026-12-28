      // ===================== Horizon UI Mission Log (0.45.0 Option B) =====================
      // Spliced into vanilla MissionMenu (missionmenu.swf / missionmenu_lrg.swf, game 1.16.244).
      // Vanilla data subscriptions, MissionMenu_* events, and close timeline stay in the host.
      // This block hides the vanilla list / info / tabs and draws the Horizon two-pane log:
      // left mission list, right Mission Detail, planet/system groups, live search,
      // category and location pills, and the vanilla actions.
      // Optional HorizonUI.dll Invokes: hzmSetL10n, hzmSetStyle, hzmPlanetQuests.
      // No ENTER_FRAME, setInterval, poll, or UI-thread file I/O. Indexes build on open,
      // QuestData push, snapshot Invoke, and player input, and drop on close.
      private static const HZM_LRG:Boolean = __HZM_LRG__;
      private static const HZM_BUILD:String = "0.45.0";
      private static const HZM_ACCENT_DEF:uint = 0x3FD0E0;
      private static const HZM_CARD_DEF:uint = 0x0B1218;
      private static const HZM_CARD_A:Number = 0.92;
      private var hzmOn:Boolean = false;
      private var hzmRoot:Sprite = null;
      private var hzmQuests:Array = null;
      private var hzmHay:Array = null;
      private var hzmView:Array = null;
      private var hzmSel:int = 0;
      private var hzmScroll:int = 0;
      private var hzmDetailOpen:Boolean = true;
      private var hzmDetailScroll:int = 0;
      private var hzmDetailMax:int = 0;
      private var hzmPressName:String = "";
      private var hzmPressSearch:Boolean = false;
      private var hzmMouseActed:Boolean = false;
      private var hzmQuery:String = "";
      private var hzmSearchOn:Boolean = false;
      private var hzmObjIndex:int = -1;
      private var hzmFontPushed:String = "";
      private var hzmCat:int = 0;
      private var hzmLoc:int = 0;
      private var hzmSort:int = 0;
      private var hzmSortOpen:Boolean = false;
      private var hzmHideDone:Boolean = false;
      private var hzmShowAll:Boolean = false;
      private var hzmDoneOpen:Boolean = false;
      private var hzmObjScroll:int = 0;
      private var hzmDensity:int = 1;
      private var hzmCollapsed:Object = null;
      private var hzmL10n:Object = null;
      private var hzmAccent:uint = 0x3FD0E0;
      private var hzmCard:uint = 0x0B1218;
      private var hzmCardA:Number = 0.92;
      private var hzmTextCol:uint = 0xE8F2F5;
      private var hzmMute:uint = 0x8AA0A8;
      private var hzmBorder:uint = 0x2A3A44;
      private var hzmSelBg:uint = 0x3FD0E0;
      private var hzmPanel:uint = 0x0B1218;
      private var hzmFont:String = "$MAIN_Font";
      private var hzmVisSlots:int = 15;
      private var hzmSearchRedraw:Boolean = false;
      private var hzmBarDrag:Boolean = false;
      private var hzmBarGrab:Number = 0;
      private var hzmPqReady:Boolean = false;
      private var hzmBodyName:String = "";
      private var hzmSystemName:String = "";
      private var hzmPqById:Object = null;
      private var hzmChain:Object = null;
      private var hzmRowsVis:int = 15;
      private var hzmLastRow:int = -1;
      private var hzmLastMs:Number = 0;
      private var hzmDblDone:Boolean = false;
      private var hzmObjMax:int = 0;

      // Purpose: Horizon chrome lookup. DLL table wins; otherwise the baked English default.
      // Inputs: key without the missionLog prefix, English fallback. Outputs: display string.
      private function hzmT(k:String, fb:String) : String
      {
         if(this.hzmL10n != null)
         {
            var v:* = this.hzmL10n["missionLog." + k];
            if(v != null && String(v).length > 0)
            {
               return String(v);
            }
         }
         return fb;
      }

      // Purpose: public DLL entry. Parse the cached #l10n1 table once per push.
      private function hzmL10nUnesc(s:String) : String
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
      public function hzmSetL10n(s:String) : void
      {
         this.hzmL10n = {};
         if(s == null || s.length == 0)
         {
            return;
         }
         var lines:Array = String(s).split("\n");
         if(lines.length == 0 || String(lines[0]).indexOf("#l10n1") != 0)
         {
            return;
         }
         var i:int = 1;
         while(i < lines.length)
         {
            var line:String = String(lines[i]);
            if(line.length > 0 && line.charAt(line.length - 1) == "\r") { line = line.substr(0, line.length - 1); }
            var tab:int = line.indexOf("\t");
            if(tab > 0)
            {
               this.hzmL10n[line.substring(0, tab)] = this.hzmL10nUnesc(line.substring(tab + 1));
            }
            i++;
         }
         if(this.hzmOn)
         {
            this.hzmDraw();
         }
      }

      // Purpose: public DLL entry. Style already in memory: accent|card|opacity|fontFace.
      public function hzmSetStyle(s:String) : void
      {
         if(s == null || s.length == 0)
         {
            return;
         }
         var p:Array = s.split("|");
         if(p.length > 0 && String(p[0]).length > 0)
         {
            this.hzmAccent = uint(parseInt(String(p[0]), 16));
         }
         if(p.length > 1 && String(p[1]).length > 0)
         {
            this.hzmCard = uint(parseInt(String(p[1]), 16));
         }
         if(p.length > 2)
         {
            var op:Number = Number(p[2]);
            if(op >= 0 && op <= 100)
            {
               this.hzmCardA = op / 100;
            }
         }
         if(p.length > 3 && String(p[3]).length > 0)
         {
            // "0" is the old Game-font token. Any other value is the HUD face,
            // including $MAIN_Font, each $Horizon_Font family, and the CJK face.
            this.hzmFontPushed = String(p[3]) == "0" ? "$MAIN_Font" : String(p[3]);
            this.hzmFont = this.hzmFontPushed;
         }
         // Extra Horizon fields. Crew ignores anything after the font.
         if(p.length > 4 && String(p[4]).length > 0) { this.hzmTextCol = uint(parseInt(String(p[4]), 16)); }
         if(p.length > 5 && String(p[5]).length > 0) { this.hzmMute = uint(parseInt(String(p[5]), 16)); }
         if(p.length > 6 && String(p[6]).length > 0) { this.hzmBorder = uint(parseInt(String(p[6]), 16)); }
         if(p.length > 7 && String(p[7]).length > 0) { this.hzmSelBg = uint(parseInt(String(p[7]), 16)); }
         if(p.length > 8 && String(p[8]).length > 0) { this.hzmPanel = uint(parseInt(String(p[8]), 16)); }
         else { this.hzmPanel = this.hzmCard; this.hzmSelBg = this.hzmAccent; this.hzmBorder = this.hzmAccent; }
         // Field 10 is Mission Log density. Crew ignores anything after the shared style fields.
         if(p.length > 9 && String(p[9]).length > 0) { this.hzmDensity = int(p[9]) == 0 ? 0 : 1; }
         if(this.hzmOn)
         {
            this.hzmDraw();
         }
      }

      // Purpose: public DLL entry. Mission Log copy of the Planet Quests walk.
      // Format: ml1|kind|bodyId|stationId|bodyName|systemName|chain
      // then id|local|poi|locIds. Empty payload hides location pills.
      // Purpose: true while Mission Log search owns the keyboard.
      // Hover never sets this. Only a click or '/' starts typing capture.
      // The DLL reads this on the menu AdvanceFrame and swallows game keys.
      public function hzmSearchCapture() : Boolean
      {
         return this.hzmOn && this.hzmSearchOn;
      }

      // Purpose: drop typing capture when the game window loses focus. Query text stays.
      public function hzmSearchRelease() : void
      {
         if(this.hzmSearchOn)
         {
            this.hzmSearchOff(false);
         }
      }

      // Purpose: leave typing mode and release DLL capture. Query text stays
      // unless the caller asks to clear it. Esc / Back clear, click-outside does not.
      private function hzmSearchOff(clearQuery:Boolean) : void
      {
         if(clearQuery)
         {
            this.hzmQuery = "";
         }
         this.hzmSearchOn = false;
         this.hzmApply();
         this.hzmDraw();
      }

      // Purpose: typed search keys from the same QueueKey path F11 uses.
      // Inputs: cancel, bksp, or ch:X. Outputs: query update.
      // Closing search makes hzmSearchCapture false so the DLL releases the keys.
      public function hzmSearchKey(code:String) : void
      {
         if(!this.hzmOn || !this.hzmSearchOn || code == null)
         {
            return;
         }
         // Esc and Tab/Back both leave typing mode before the menu can close.
         if(code == "cancel" || code == "tabnext" || code == "tabprev")
         {
            this.hzmSearchOff(true);
            return;
         }
         if(code == "bksp")
         {
            if(this.hzmQuery.length > 0)
            {
               this.hzmQuery = this.hzmQuery.substring(0, this.hzmQuery.length - 1);
               this.hzmApply();
               this.hzmDraw();
            }
            return;
         }
         // Arrows leave typing mode, keep the query, and move through the matches.
         if(code == "up" || code == "down")
         {
            this.hzmSearchOn = false;
            this.hzmMove(code == "up" ? -1 : 1);
            return;
         }
         if(code == "ok")
         {
            this.hzmSearchOn = false;
            this.hzmDraw();
            return;
         }
         if(code.indexOf("bind:") == 0)
         {
            return;
         }
         if(code.indexOf("ch:") == 0 && code.length == 4)
         {
            this.hzmQuery += code.charAt(3);
            this.hzmApply();
            this.hzmDraw();
         }
      }

      public function hzmPlanetQuests(s:String) : void
      {
         this.hzmPqReady = false;
         this.hzmBodyName = "";
         this.hzmSystemName = "";
         this.hzmPqById = {};
         this.hzmChain = {};
         if(s != null && s.length > 0)
         {
            var lines:Array = s.split("\n");
            var head:Array = String(lines[0]).split("|");
            if(head.length >= 6 && String(head[0]) == "ml1")
            {
               this.hzmBodyName = String(head[4]);
               this.hzmSystemName = String(head[5]);
               if(head.length > 6 && String(head[6]).length > 0)
               {
                  var ch:Array = String(head[6]).split(",");
                  var c:int = 0;
                  while(c < ch.length)
                  {
                     this.hzmChain[String(ch[c])] = true;
                     c++;
                  }
               }
               var i:int = 1;
               while(i < lines.length)
               {
                  var row:Array = String(lines[i]).split("|");
                  if(row.length >= 2)
                  {
                     this.hzmPqById[String(row[0])] = {
                        local: String(row[1]) == "1",
                        poi: row.length > 2 ? String(row[2]) : "",
                        locs: row.length > 3 && String(row[3]).length > 0 ? String(row[3]).split(",") : [],
                        destPlace: row.length > 4 ? String(row[4]) : "",
                        destBody: row.length > 5 ? String(row[5]) : "",
                        destSystem: row.length > 6 ? String(row[6]) : ""
                     };
                  }
                  i++;
               }
               this.hzmPqReady = this.hzmBodyName.length > 0 || this.hzmSystemName.length > 0;
            }
         }
         if(this.hzmOn)
         {
            this.hzmRebuildHay();
            this.hzmApply();
            this.hzmDraw();
         }
      }

      // Purpose: start the Horizon look once the vanilla menu is on stage.
      private function hzmBoot() : void
      {
         // Cached reopen can call onAddedToStage again. Drop leftover typing so
         // the first click is not still owned by the previous search.
         if(this.hzmOn)
         {
            this.hzmSearchOn = false;
            this.hzmSearchRedraw = false;
            this.hzmHideVanilla();
            this.hzmTakeQtState();
            this.hzmDraw();
            return;
         }
         this.hzmOn = true;
         this.hzmCollapsed = {};
         this.hzmPickFont();
         this.hzmHideVanilla();
         this.hzmTakeQtState();
         this.hzmRoot = new Sprite();
         this.hzmRoot.name = "HorizonMissionLog_mc";
         addChild(this.hzmRoot);
         if(stage)
         {
            stage.addEventListener(KeyboardEvent.KEY_DOWN, this.hzmOnKey);
            stage.addEventListener(MouseEvent.MOUSE_WHEEL, this.hzmOnWheel);
            stage.addEventListener(MouseEvent.MOUSE_DOWN, this.hzmOnStageDown);
            stage.addEventListener(MouseEvent.MOUSE_MOVE, this.hzmOnBarMove);
            stage.addEventListener(MouseEvent.MOUSE_UP, this.hzmOnBarUp);
            stage.addEventListener(MouseEvent.MOUSE_UP, this.hzmOnSearchUp);
         }
         addEventListener(Event.REMOVED_FROM_STAGE, this.hzmOnGone);
         if(this.QuestData != null)
         {
            this.hzmTakeQuests(this.QuestData);
         }
         this.hzmDraw();
      }

      private function hzmFontProbe(n:String) : Boolean
      {
         try
         {
            var t:TextField = new TextField();
            t.embedFonts = true;
            var tf:TextFormat = new TextFormat(n,20,0xFFFFFF);
            t.defaultTextFormat = tf;
            t.text = "WMW";
            t.setTextFormat(tf);
            var ok:Boolean = t.textWidth > 8 && t.textHeight > 4;
            if(ok)
            {
               var b:TextField = new TextField();
               b.embedFonts = true;
               var bf:TextFormat = new TextFormat("$Horizon_NoSuchFace_x",20,0xFFFFFF);
               b.defaultTextFormat = bf;
               b.text = "WMW";
               b.setTextFormat(bf);
               if(Math.abs(t.textWidth - b.textWidth) < 0.5 && Math.abs(t.textHeight - b.textHeight) < 0.5) { ok = false; }
            }
            return ok;
         }
         catch(eProbe:Error)
         {
            return false;
         }
      }

      // Purpose: resolve the live Scaleform face the same way the Horizon HUD does.
      // $Horizon_Font is the Horizon HUD face when fonts_horizon is loaded. Otherwise $MAIN_Font.
      // The device face name is never used: it is not an embedded face and draws tofu.
      private function hzmPickFont() : void
      {
         if(this.hzmFontPushed.length > 0)
         {
            this.hzmFont = this.hzmFontPushed;
            return;
         }
         this.hzmFont = "$MAIN_Font";
         if(this.hzmFontProbe("$Horizon_Font")) { this.hzmFont = "$Horizon_Font"; }
      }

      private function hzmHideVanilla() : void
      {
         if(this.MissionsList_mc) { this.MissionsList_mc.visible = false; this.MissionsList_mc.mouseEnabled = false; this.MissionsList_mc.mouseChildren = false; }
         if(this.MissionInfo_mc) { this.MissionInfo_mc.visible = false; this.MissionInfo_mc.mouseEnabled = false; this.MissionInfo_mc.mouseChildren = false; }
         if(this.TabbedFilterSelection_mc) { this.TabbedFilterSelection_mc.visible = false; this.TabbedFilterSelection_mc.mouseEnabled = false; this.TabbedFilterSelection_mc.mouseChildren = false; }
         if(this.Vignette_mc) { this.Vignette_mc.visible = false; this.Vignette_mc.mouseEnabled = false; this.Vignette_mc.mouseChildren = false; }
         if(this.PreviewSceneRect_mc) { this.PreviewSceneRect_mc.visible = false; this.PreviewSceneRect_mc.mouseEnabled = false; this.PreviewSceneRect_mc.mouseChildren = false; }
         if(this.UniversalBackButton_mc) { this.UniversalBackButton_mc.visible = false; this.UniversalBackButton_mc.mouseEnabled = false; this.UniversalBackButton_mc.mouseChildren = false; }
         if(this.ButtonBar_mc)
         {
            this.ButtonBar_mc.visible = false;
            this.ButtonBar_mc.alpha = 0;
            this.ButtonBar_mc.mouseEnabled = false;
            this.ButtonBar_mc.mouseChildren = false;
         }
         var i:int = 0;
         while(i < this.numChildren)
         {
            var ch:* = this.getChildAt(i);
            if(ch != null && String(ch.name) != "HorizonMissionLog_mc")
            {
               ch.visible = false;
               // Hidden vanilla clips can still take mouse hits in Scaleform.
               ch.mouseEnabled = false;
               ch.mouseChildren = false;
            }
            i++;
         }
      }

      private function hzmOnGone(e:Event) : void
      {
         this.hzmDrop();
      }

      // Purpose: drop search indexes and listeners when the menu closes.
      private function hzmDrop() : void
      {
         this.hzmQuests = null;
         this.hzmHay = null;
         this.hzmView = null;
         this.hzmQuery = "";
         this.hzmSearchOn = false;
         this.hzmSearchRedraw = false;
         this.hzmObjIndex = -1;
         if(stage)
         {
            stage.removeEventListener(KeyboardEvent.KEY_DOWN, this.hzmOnKey);
            stage.removeEventListener(MouseEvent.MOUSE_WHEEL, this.hzmOnWheel);
            stage.removeEventListener(MouseEvent.MOUSE_DOWN, this.hzmOnStageDown);
            stage.removeEventListener(MouseEvent.MOUSE_MOVE, this.hzmOnBarMove);
            stage.removeEventListener(MouseEvent.MOUSE_UP, this.hzmOnBarUp);
            stage.removeEventListener(MouseEvent.MOUSE_UP, this.hzmOnSearchUp);
         }
         removeEventListener(Event.REMOVED_FROM_STAGE, this.hzmOnGone);
         if(this.hzmRoot && this.hzmRoot.parent)
         {
            this.hzmRoot.parent.removeChild(this.hzmRoot);
         }
         this.hzmRoot = null;
         this.hzmOn = false;
      }

      private function hzmTakeQuests(src:Array) : void
      {
         this.hzmQuests = [];
         if(src == null)
         {
            this.hzmRebuildHay();
            this.hzmApply();
            return;
         }
         var i:int = 0;
         while(i < src.length)
         {
            var q:Object = src[i];
            if(q != null && q.bIsMiscQuest !== true)
            {
               this.hzmQuests.push(q);
            }
            else if(q != null && q.bIsMiscQuest === true && q.aObjectives)
            {
               var m:int = 0;
               while(m < q.aObjectives.length)
               {
                  var ob:Object = q.aObjectives[m];
                  if(ob != null)
                  {
                     this.hzmQuests.push({
                        uID: ob.uOwnerQuestFormID,
                        uInstanceID: ob.uInstanceID,
                        sName: ob.sName,
                        sDescription: "",
                        iType: 3,
                        uIndex: ob.uIndex,
                        // Keep the parent quest faction. 0 is Paradiso in the native enum,
                        // and a missing value must not be guessed as a named faction.
                        iFaction: q.iFaction != null ? q.iFaction : -1,
                        strFactionIconName: q.strFactionIconName != null ? String(q.strFactionIconName) : "",
                        bActive: ob.bActive,
                        bComplete: ob.bComplete,
                        bFailed: ob.bFailed,
                        bCanBeRejected: ob.bCanBeRejected,
                        bIsMiscObjective: true,
                        iRemainingTime: ob.iRemainingTime != null ? ob.iRemainingTime : q.iRemainingTime,
                        aObjectives: [ob]
                     });
                  }
                  m++;
               }
            }
            i++;
         }
         this.hzmRebuildHay();
         this.hzmApply();
      }

      // Purpose: location and objective destination for one quest.
      // Inputs: quest row and the ml1 index. Outputs: planet/system labels for the list and detail header.
      // The detail destination comes from destPlace/destBody/destSystem. The player's current
      // system is used only when that destination is actually the current system, or when a
      // local quest has no named destination yet.
      private function hzmLocOf(q:Object) : Object
      {
         var id:String = q != null ? String(q.uID) : "";
         var hit:Object = this.hzmPqById != null ? this.hzmPqById[id] : null;
         var planet:String = "";
         var system:String = "";
         var place:String = "";
         var local:Boolean = false;
         var inSystem:Boolean = false;
         if(hit != null)
         {
            local = Boolean(hit.local);
            var destPlace:String = hit.destPlace != null ? String(hit.destPlace) : "";
            var destBody:String = hit.destBody != null ? String(hit.destBody) : "";
            var destSystem:String = hit.destSystem != null ? String(hit.destSystem) : "";
            place = destPlace.length > 0 ? destPlace : destBody;
            if(destBody.length > 0) { planet = destBody; }
            else if(destPlace.length > 0) { planet = destPlace; }
            else if(local && this.hzmBodyName.length > 0) { planet = this.hzmBodyName; }
            else if(String(hit.poi).length > 0) { planet = String(hit.poi); }
            if(destSystem.length > 0)
            {
               system = destSystem;
               inSystem = this.hzmSystemName.length > 0 && destSystem.toLowerCase() == this.hzmSystemName.toLowerCase();
            }
            else
            {
               var locs:Array = hit.locs as Array;
               if(locs)
               {
                  var i:int = 0;
                  while(i < locs.length)
                  {
                     if(this.hzmChain != null && this.hzmChain[String(locs[i])])
                     {
                        inSystem = true;
                        break;
                     }
                     i++;
                  }
               }
               if(local) { inSystem = true; }
               // Do not stamp the player's current system onto a remote objective.
               system = (local && inSystem) ? this.hzmSystemName : "";
            }
            if(local) { inSystem = true; }
         }
         return {planet: planet, system: system, place: place, local: local, inSystem: inSystem, known: hit != null};
      }

      private function hzmRebuildHay() : void
      {
         this.hzmHay = [];
         if(this.hzmQuests == null)
         {
            return;
         }
         var i:int = 0;
         while(i < this.hzmQuests.length)
         {
            var q:Object = this.hzmQuests[i];
            var loc:Object = this.hzmLocOf(q);
            var hay:String = String(q.sName != null ? q.sName : "") + " " + String(q.sDescription != null ? q.sDescription : "");
            hay += " " + String(loc.planet) + " " + String(loc.system) + " " + String(loc.place != null ? loc.place : "");
            if(q.aObjectives)
            {
               var o:int = 0;
               while(o < q.aObjectives.length)
               {
                  if(q.aObjectives[o] && q.aObjectives[o].sName)
                  {
                     hay += " " + String(q.aObjectives[o].sName);
                  }
                  o++;
               }
            }
            this.hzmHay.push(hay.toLowerCase());
            i++;
         }
      }

      private function hzmTypeOf(q:Object) : int
      {
         if(q == null || q.iType == null || String(q.iType) == "")
         {
            return -1;
         }
         return int(q.iType);
      }

      private function hzmKnownType(t:int) : Boolean
      {
         return t >= 0 && t <= 4;
      }

      private function hzmCatOk(q:Object) : Boolean
      {
         if(q == null)
         {
            return false;
         }
         if(this.hzmCat == 0)
         {
            return q.bComplete !== true;
         }
         if(this.hzmCat == 6)
         {
            return q.bComplete === true;
         }
         if(q.bComplete === true)
         {
            return false;
         }
         var typ:int = this.hzmTypeOf(q);
         if(this.hzmCat == 7)
         {
            return !this.hzmKnownType(typ);
         }
         var want:int = this.hzmCat == 1 ? 1 : (this.hzmCat == 2 ? 2 : (this.hzmCat == 3 ? 3 : (this.hzmCat == 4 ? 4 : 0)));
         return typ == want;
      }

      private function hzmLocOk(q:Object) : Boolean
      {
         if(!this.hzmPqReady || this.hzmLoc == 0)
         {
            return true;
         }
         var loc:Object = this.hzmLocOf(q);
         if(this.hzmLoc == 1)
         {
            return loc.local === true;
         }
         if(this.hzmLoc == 2)
         {
            return loc.inSystem === true;
         }
         if(this.hzmLoc == 3)
         {
            return loc.known === true && loc.local !== true;
         }
         return true;
      }

      private function hzmSearchOk(idx:int) : Boolean
      {
         if(this.hzmQuery.length == 0)
         {
            return true;
         }
         if(this.hzmHay == null || idx < 0 || idx >= this.hzmHay.length)
         {
            return false;
         }
         return String(this.hzmHay[idx]).indexOf(this.hzmQuery.toLowerCase()) >= 0;
      }

      private function hzmApply() : void
      {
         this.hzmView = [];
         if(this.hzmQuests == null)
         {
            return;
         }
         var picked:Array = [];
         var i:int = 0;
         while(i < this.hzmQuests.length)
         {
            var q:Object = this.hzmQuests[i];
            if(this.hzmCatOk(q) && this.hzmLocOk(q) && this.hzmSearchOk(i))
            {
               picked.push({q: q, i: i, loc: this.hzmLocOf(q)});
            }
            i++;
         }
         var selfSort:MissionMenu = this;
         picked.sort(function(a:Object, b:Object):Number { return selfSort.hzmCmp(a, b); });
         if(this.hzmSort == 4)
         {
            this.hzmView = this.hzmGroupFaction(picked);
         }
         else if(this.hzmSort == 0 && this.hzmPqReady)
         {
            this.hzmView = this.hzmGroup(picked);
         }
         else if(this.hzmSort == 3)
         {
            this.hzmView = this.hzmGroupCategory(picked);
         }
         else
         {
            i = 0;
            while(i < picked.length)
            {
               this.hzmView.push({kind: "q", q: picked[i].q, loc: picked[i].loc});
               i++;
            }
         }
         if(this.hzmSel >= this.hzmView.length)
         {
            this.hzmSel = this.hzmView.length > 0 ? this.hzmView.length - 1 : 0;
         }
         this.hzmSel = this.hzmSkipHead(this.hzmSel, 1);
         if(this.hzmScroll > this.hzmSel)
         {
            this.hzmScroll = this.hzmSel;
         }
         this.hzmClampScroll();
      }

      private function hzmCmp(a:Object, b:Object) : Number
      {
         if(this.hzmSort == 1)
         {
            if(Boolean(a.q.bActive) != Boolean(b.q.bActive))
            {
               return a.q.bActive ? -1 : 1;
            }
         }
         if(this.hzmSort == 3)
         {
            if(int(a.q.iType) != int(b.q.iType))
            {
               return int(a.q.iType) - int(b.q.iType);
            }
         }
         var an:String = String(a.q.sName != null ? a.q.sName : "").toLowerCase();
         var bn:String = String(b.q.sName != null ? b.q.sName : "").toLowerCase();
         if(an < bn)
         {
            return -1;
         }
         if(an > bn)
         {
            return 1;
         }
         return 0;
      }

      private function hzmGroup(picked:Array) : Array
      {
         // Nested System -> Planet / settlement -> missions, matching the Ship Builder tree.
         var systems:Object = {};
         var sysOrder:Array = [];
         var i:int = 0;
         while(i < picked.length)
         {
            var loc:Object = picked[i].loc;
            var sys:String = String(loc.system).length > 0 ? String(loc.system).toUpperCase() : this.hzmT("unknown", "UNKNOWN LOCATION");
            var planet:String = this.hzmT("unknown", "UNKNOWN LOCATION");
            if(loc.local && this.hzmBodyName.length > 0) { planet = this.hzmBodyName.toUpperCase(); }
            else if(String(loc.place).length > 0) { planet = String(loc.place).toUpperCase(); }
            else if(String(loc.planet).length > 0) { planet = String(loc.planet).toUpperCase(); }
            else if(loc.known) { planet = this.hzmT("offPlanet", "OFF PLANET"); }
            if(systems[sys] == null)
            {
               systems[sys] = {order:[], planets:{}};
               sysOrder.push(sys);
            }
            if(systems[sys].planets[planet] == null)
            {
               systems[sys].planets[planet] = [];
               systems[sys].order.push(planet);
            }
            systems[sys].planets[planet].push(picked[i]);
            i++;
         }
         var currentSys:String = this.hzmSystemName.length > 0 ? this.hzmSystemName.toUpperCase() : "";
         sysOrder.sort(function(a:String, b:String):Number
         {
            if(a == currentSys) { return -1; }
            if(b == currentSys) { return 1; }
            if(a < b) { return -1; }
            if(a > b) { return 1; }
            return 0;
         });
         var out:Array = [];
         i = 0;
         while(i < sysOrder.length)
         {
            var sysName:String = String(sysOrder[i]);
            var bucket:Object = systems[sysName];
            var sysCount:int = 0;
            var p:int = 0;
            while(p < bucket.order.length)
            {
               sysCount += bucket.planets[bucket.order[p]].length;
               p++;
            }
            var sysKey:String = "sys:" + sysName;
            out.push({kind:"h", title:sysName, count:sysCount, key:sysKey, depth:0, glyph:"sys"});
            if(this.hzmCollapsed[sysKey] !== true)
            {
               p = 0;
               while(p < bucket.order.length)
               {
                  var planetName:String = String(bucket.order[p]);
                  var rows:Array = bucket.planets[planetName];
                  var planetKey:String = sysKey + "/" + planetName;
                  out.push({kind:"h", title:planetName, count:rows.length, key:planetKey, depth:1, glyph:this.hzmLocGlyph(planetName, rows.length > 0 ? rows[0].loc : null)});
                  if(this.hzmCollapsed[planetKey] !== true)
                  {
                     var r:int = 0;
                     while(r < rows.length)
                     {
                        out.push({kind:"q", q:rows[r].q, loc:rows[r].loc, depth:2});
                        r++;
                     }
                  }
                  p++;
               }
            }
            i++;
         }
         return out;
      }

      private function hzmGroupCategory(picked:Array) : Array
      {
         var groups:Object = {};
         var order:Array = [];
         var i:int = 0;
         while(i < picked.length)
         {
            var key:String = "catg:" + String(this.hzmTypeOf(picked[i].q));
            if(groups[key] == null)
            {
               groups[key] = [];
               order.push(key);
            }
            groups[key].push(picked[i]);
            i++;
         }
         var out:Array = [];
         i = 0;
         while(i < order.length)
         {
            var g:String = String(order[i]);
            var rows:Array = groups[g];
            out.push({kind:"h", title:this.hzmCatName(this.hzmTypeOf(rows[0].q)), count:rows.length, key:g, depth:0, glyph:"cat"});
            if(this.hzmCollapsed[g] !== true)
            {
               var r:int = 0;
               while(r < rows.length)
               {
                  out.push({kind:"q", q:rows[r].q, loc:rows[r].loc, depth:1});
                  r++;
               }
            }
            i++;
         }
         return out;
      }

      // Purpose: group the filtered list by the native QuestData iFaction.
      // Verified on Starfield 1.16.244 missionmenu.swf FactionUtils:
      // -1 none, 0 Paradiso, 1 United Colonies, 2 Ryujin, 3 House Va'ruun,
      // 4 Freestar, 5 Crimson Fleet, 6 Constellation, 7 Trackers Alliance,
      // 8 Terran Armada, 9 Creations. Any other value goes to Unknown / Other Faction.
      // Inputs: picked rows after category, location, and search filters.
      // Outputs: header and quest rows. Header count equals the missions in that group.
      private function hzmFactionId(q:Object) : int
      {
         if(q == null || q.iFaction == null) { return -1; }
         return int(q.iFaction);
      }

      private function hzmFactionKnown(id:int) : Boolean
      {
         return id >= 1 && id <= 9;
      }

      private function hzmFactionTitle(id:int) : String
      {
         if(id == 9) { return this.hzmT("facCreations", "CREATIONS"); }
         if(!this.hzmFactionKnown(id)) { return this.hzmT("unknownFaction", "UNKNOWN / OTHER FACTION"); }
         var name:String = "";
         try { name = FactionUtils.GetFactionName(id); } catch(facErr:Error) { name = ""; }
         name = this.hzmPlain(name);
         if(name.length == 0) { return this.hzmT("unknownFaction", "UNKNOWN / OTHER FACTION"); }
         return name;
      }

      private function hzmGroupFaction(picked:Array) : Array
      {
         var groups:Object = {};
         var order:Array = [];
         var i:int = 0;
         while(i < picked.length)
         {
            var id:int = this.hzmFactionId(picked[i].q);
            var key:String = this.hzmFactionKnown(id) ? ("f" + id) : "fX";
            if(groups[key] == null)
            {
               groups[key] = [];
               order.push(key);
            }
            groups[key].push(picked[i]);
            i++;
         }
         order.sort(function(a:String, b:String):Number
         {
            if(a == "fX") { return 1; }
            if(b == "fX") { return -1; }
            var ai:int = int(a.substring(1));
            var bi:int = int(b.substring(1));
            if(ai < bi) { return -1; }
            if(ai > bi) { return 1; }
            return 0;
         });
         var out:Array = [];
         i = 0;
         while(i < order.length)
         {
            var g:String = String(order[i]);
            var fid:int = g == "fX" ? -1 : int(g.substring(1));
            var sample:Object = groups[g].length > 0 ? groups[g][0].q : null;
            out.push({kind: "h", title: this.hzmFactionTitle(fid), count: groups[g].length, key: g, fac: fid, q: sample, depth: 0, glyph: "faction"});
            if(this.hzmCollapsed[g] !== true)
            {
               var r:int = 0;
               while(r < groups[g].length)
               {
                  out.push({kind: "q", q: groups[g][r].q, loc: groups[g][r].loc, depth: 1});
                  r++;
               }
            }
            i++;
         }
         return out;
      }

      private function hzmClampScroll() : void
      {
         if(this.hzmScroll < 0) { this.hzmScroll = 0; }
         var slots:int = this.hzmVisSlots > 0 ? this.hzmVisSlots : this.hzmRowsVis;
         var maxS:int = this.hzmView != null ? this.hzmView.length - slots : 0;
         if(maxS < 0) { maxS = 0; }
         if(this.hzmScroll > maxS) { this.hzmScroll = maxS; }
      }

      private function hzmSkipHead(idx:int, dir:int) : int
      {
         if(this.hzmView == null || this.hzmView.length == 0)
         {
            return 0;
         }
         var n:int = this.hzmView.length;
         var i:int = idx;
         var guard:int = 0;
         while(guard < n)
         {
            if(i < 0)
            {
               i = n - 1;
            }
            if(i >= n)
            {
               i = 0;
            }
            if(this.hzmView[i].kind == "q")
            {
               return i;
            }
            i += dir;
            guard++;
         }
         return 0;
      }

      private function hzmSelected() : Object
      {
         if(this.hzmView == null || this.hzmSel < 0 || this.hzmSel >= this.hzmView.length)
         {
            return null;
         }
         if(this.hzmView[this.hzmSel].kind != "q")
         {
            return null;
         }
         return this.hzmView[this.hzmSel].q;
      }

      private function hzmCountCat(cat:int) : int
      {
         return this.hzmCountCatScoped(cat, false);
      }

      // Purpose: category pill count. Search and the current location filter apply.
      // The selected category does not, so each pill shows the result of clicking it.
      private function hzmCountCatScoped(cat:int, scoped:Boolean) : int
      {
         if(this.hzmQuests == null)
         {
            return 0;
         }
         var save:int = this.hzmCat;
         this.hzmCat = cat;
         var n:int = 0;
         var i:int = 0;
         while(i < this.hzmQuests.length)
         {
            if(this.hzmCatOk(this.hzmQuests[i]) && (!scoped || (this.hzmLocOk(this.hzmQuests[i]) && this.hzmSearchOk(i))))
            {
               n++;
            }
            i++;
         }
         this.hzmCat = save;
         return n;
      }

      private function hzmCountLoc(loc:int) : int
      {
         return this.hzmCountLocScoped(loc, false);
      }

      // Purpose: location pill count. Search and the current category filter apply.
      // The selected location does not. Completed and incomplete stay separated by the category rule.
      private function hzmCountLocScoped(loc:int, scoped:Boolean) : int
      {
         if(this.hzmQuests == null)
         {
            return 0;
         }
         var save:int = this.hzmLoc;
         this.hzmLoc = loc;
         var n:int = 0;
         var i:int = 0;
         while(i < this.hzmQuests.length)
         {
            var q:Object = this.hzmQuests[i];
            if(q != null && this.hzmLocOk(q) && (!scoped ? q.bComplete !== true : (this.hzmCatOk(q) && this.hzmSearchOk(i))))
            {
               n++;
            }
            i++;
         }
         this.hzmLoc = save;
         return n;
      }

      private function hzmActiveCount() : int
      {
         if(this.hzmQuests == null)
         {
            return 0;
         }
         var n:int = 0;
         var i:int = 0;
         while(i < this.hzmQuests.length)
         {
            if(this.hzmQuests[i] != null && this.hzmQuests[i].bComplete !== true)
            {
               n++;
            }
            i++;
         }
         return n;
      }

      private function hzmMatchCount() : int
      {
         var n:int = 0;
         if(this.hzmView == null)
         {
            return 0;
         }
         var i:int = 0;
         while(i < this.hzmView.length)
         {
            if(this.hzmView[i].kind == "q")
            {
               n++;
            }
            i++;
         }
         return n;
      }

      // Purpose: named game events. Search focus eats movement keys that would type.
      private function hzmProcess(ev:String, down:Boolean) : Boolean
      {
         if(!this.hzmOn)
         {
            return false;
         }
         if(this.hzmSearchOn)
         {
            if(down && (ev == "Cancel" || ev == "Back"))
            {
               this.hzmSearchOff(true);
               return true;
            }
            if(down && (ev == "Up" || ev == "Forward"))
            {
               this.hzmSearchOn = false;
               this.hzmMove(-1);
               return true;
            }
            if(down && ev == "Down")
            {
               this.hzmSearchOn = false;
               this.hzmMove(1);
               return true;
            }
            if(down && (ev == "Accept" || ev == "Activate"))
            {
               // Keyboard Enter never arrives here. WndProc swallows VK_RETURN and
               // FlushMissionSearch calls hzmSearchKey("ok"), which releases typing and redraws.
               // A mouse click can arrive as Accept while Search still owns the menu.
               // Redrawing on that Accept destroys the row before mouse up, so the first
               // click does nothing until Enter has already released Search.
               this.hzmSearchOn = false;
               this.hzmSearchRedraw = true;
               return true;
            }
            return true;
         }
         if(!down)
         {
            return false;
         }
         if(ev == "Select")
         {
            // Native MissionMenu binds Select to ToggleQTDisplay. That flag controls
            // map quest markers, not which missions appear in this log.
            this.hzmToggleQt();
            return true;
         }
         if(ev == "YButton")
         {
            this.hzmShowMap();
            return true;
         }
         if(ev == "XButton")
         {
            this.hzmPlot();
            return true;
         }
         if(ev == "R3")
         {
            this.hzmReject();
            return true;
         }
         if(ev == "Up" || ev == "Forward")
         {
            this.hzmMove(-1);
            return true;
         }
         if(ev == "Down" || ev == "Back")
         {
            this.hzmMove(1);
            return true;
         }
         if(ev == "Accept" || ev == "Activate")
         {
            this.hzmTrack();
            return true;
         }
         return false;
      }

      private function hzmOnKey(e:KeyboardEvent) : void
      {
         if(!this.hzmOn)
         {
            return;
         }
         if(e.keyCode == 191 || e.charCode == 47)
         {
            this.hzmSearchOn = true;
            this.hzmDraw();
            return;
         }
         if(!this.hzmSearchOn)
         {
            if(e.keyCode == Keyboard.ESCAPE && this.hzmSortOpen)
            {
               this.hzmSortOpen = false;
               this.hzmDraw();
            }
            return;
         }
         if(e.keyCode == Keyboard.BACKSPACE)
         {
            if(this.hzmQuery.length > 0)
            {
               this.hzmQuery = this.hzmQuery.substring(0, this.hzmQuery.length - 1);
               this.hzmApply();
               this.hzmDraw();
            }
            return;
         }
         if(e.keyCode == Keyboard.ESCAPE)
         {
            if(this.hzmSortOpen)
            {
               this.hzmSortOpen = false;
               this.hzmDraw();
               return;
            }
            this.hzmSearchOff(true);
            return;
         }
         if(e.charCode >= 32 && e.charCode != 47)
         {
            this.hzmQuery += String.fromCharCode(e.charCode);
            this.hzmApply();
            this.hzmDraw();
         }
      }

      private function hzmOnWheel(e:MouseEvent) : void
      {
         if(!this.hzmOn)
         {
            return;
         }
         // Wheel over the detail card scrolls the objective list. Action buttons stay fixed.
         if(this.hzmDetailOpen && e.stageX >= 1248)
         {
            this.hzmObjScroll += e.delta > 0 ? -28 : 28;
            if(this.hzmObjScroll < 0) { this.hzmObjScroll = 0; }
            if(this.hzmObjScroll > this.hzmObjMax) { this.hzmObjScroll = this.hzmObjMax; }
            this.hzmDraw();
            return;
         }
         this.hzmScroll += e.delta > 0 ? -1 : 1;
         if(this.hzmScroll < 0)
         {
            this.hzmScroll = 0;
         }
         this.hzmClampScroll();
         this.hzmDraw();
      }

      private function hzmMove(dir:int) : void
      {
         if(this.hzmView == null || this.hzmView.length == 0)
         {
            return;
         }
         this.hzmSel = this.hzmSkipHead(this.hzmSel + dir, dir);
         if(this.hzmSel < this.hzmScroll)
         {
            this.hzmScroll = this.hzmSel;
         }
         var slots:int = this.hzmVisSlots > 0 ? this.hzmVisSlots : this.hzmRowsVis;
         if(this.hzmSel >= this.hzmScroll + slots)
         {
            this.hzmScroll = this.hzmSel - slots + 1;
         }
         this.hzmClampScroll();
         this.hzmDraw();
      }

      private function hzmTrack() : void
      {
         var q:Object = this.hzmSelected();
         if(q == null || q.bComplete === true)
         {
            return;
         }
         BSUIDataManager.dispatchEvent(new CustomEvent("MissionMenu_ToggleTrackingQuest", {
            "questID": q.uID,
            "instanceID": q.uInstanceID
         }));
         this.hzmDraw();
      }

      // Purpose: double-click timing for Make Active. Single click only selects.
      // Inputs: view index. Outputs: true when this is the second click on the same row.
      private function hzmNoteRow(idx:int) : Boolean
      {
         var now:Number = new Date().time;
         var dbl:Boolean = idx == this.hzmLastRow && now >= this.hzmLastMs && now - this.hzmLastMs <= 450;
         this.hzmLastRow = idx;
         this.hzmLastMs = now;
         return dbl;
      }

      // Purpose: expand or collapse every current group header. No timer and no per-frame work.
      private function hzmSetAllGroups(collapse:Boolean) : void
      {
         this.hzmCollapsed = {};
         if(collapse)
         {
            this.hzmApply();
            if(this.hzmView != null)
            {
               var i:int = 0;
               while(i < this.hzmView.length)
               {
                  if(this.hzmView[i].kind == "h")
                  {
                     this.hzmCollapsed[String(this.hzmView[i].key)] = true;
                  }
                  i++;
               }
            }
         }
         this.hzmApply();
         this.hzmDraw();
      }

      private function hzmShowMap() : void
      {
         var q:Object = this.hzmSelected();
         if(q == null)
         {
            return;
         }
         var oid:int = this.hzmPlotIndex(q);
         BSUIDataManager.dispatchEvent(new CustomEvent("MissionMenu_ShowItemLocation", {
            "questID": q.uID,
            "objectiveID": oid
         }));
      }

      private function hzmPlot() : void
      {
         var q:Object = this.hzmSelected();
         if(q == null)
         {
            return;
         }
         var oid:int = this.hzmPlotIndex(q);
         BSUIDataManager.dispatchEvent(new CustomEvent("MissionMenu_PlotToLocation", {
            "questID": q.uID,
            "objectiveID": oid
         }));
      }

      // Purpose: native plot index. Mission row is -1. A selected objective uses uIndex.
      // A misc objective row is that objective, not a mission header.
      private function hzmPlotIndex(q:Object) : int
      {
         if(q != null && q.bIsMiscObjective === true && q.uIndex != null)
         {
            return int(q.uIndex);
         }
         if(this.hzmObjIndex >= 0)
         {
            return this.hzmObjIndex;
         }
         return -1;
      }

      private function hzmKeyName(ev:String, fallback:String) : String
      {
         try
         {
            if(this.KeyHelper)
            {
               var name:String = this.KeyHelper.GetButtonNameForEvent(ev, "");
               if(name != null && name.length > 0)
               {
                  return name;
               }
            }
         }
         catch(eKey:Error)
         {
         }
         return fallback;
      }

      private function hzmReject() : void
      {
         var q:Object = this.hzmSelected();
         if(q == null || q.bCanBeRejected !== true)
         {
            return;
         }
         BSUIDataManager.dispatchEvent(new CustomEvent("MissionMenu_RejectQuest", {
            "questID": q.uID,
            "instanceID": q.uInstanceID
         }));
      }

      // Purpose: read the native map-marker flag. ShowOnlyActiveQTs comes from
      // MissionMenuStateData.bShowOnlyActiveQTs. Horizon does not invent this state.
      private function hzmTakeQtState() : void
      {
         this.hzmShowAll = this.ShowOnlyActiveQTs !== true;
      }

      // Purpose: fire the real MissionMenu toggle, then mirror the native flag.
      // The game owns the marker state. The local flip is only the immediate label
      // until MissionMenuStateData arrives and hzmTakeQtState overwrites it.
      private function hzmToggleQt() : void
      {
         BSUIDataManager.dispatchEvent(new Event("MissionMenu_ToggleQTDisplay"));
         this.hzmShowAll = !this.hzmShowAll;
         this.hzmDraw();
      }

      private function hzmText(p:Sprite, txt:String, x:Number, y:Number, w:Number, size:int, col:uint, bold:Boolean) : TextField
      {
         var tf:TextField = new TextField();
         var fmt:TextFormat = new TextFormat(this.hzmFont, size, col, bold, false, false, null, null, "left");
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

      // Purpose: right-align a meta field. Rebuild the format with the live embedded face
      // and the color the caller already chose. Reading defaultTextFormat.color back from
      // Scaleform returned 0, which painted MARS / JEMISON / CHTHONIA nearly black.
      private function hzmAlignRight(tf:TextField, col:uint) : void
      {
         if(tf == null)
         {
            return;
         }
         var src:TextFormat = tf.defaultTextFormat;
         var size:int = src != null && src.size != null ? int(src.size) : 11;
         var bold:Boolean = src != null && src.bold == true;
         var fmt:TextFormat = new TextFormat(this.hzmFont, size, col, bold, false, false, null, null, "right");
         tf.embedFonts = true;
         tf.defaultTextFormat = fmt;
         tf.setTextFormat(fmt);
      }

      // Purpose: relative luminance of a packed RGB color, 0 dark to 1 light.
      private function hzmLum(c:uint) : Number
      {
         var r:Number = (c >> 16) & 255;
         var g:Number = (c >> 8) & 255;
         var b:Number = c & 255;
         return (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255;
      }

      // Purpose: location-column ink. Use the configured secondary color when it
      // stays readable on both slate rows. Lift to the primary text color when the
      // style payload sends a near-black mute, and always use primary text on the
      // selected row.
      private function hzmLocInk(sel:Boolean) : uint
      {
         if(sel || this.hzmLum(this.hzmMute) < 0.42)
         {
            return this.hzmTextCol;
         }
         return this.hzmMute;
      }

      // Purpose: compact content-sized metadata pill. Width follows the label so
      // category, faction, and status sit next to each other without long boxes.
      private function hzmMetaPill(p:Sprite, x:Number, y:Number, lab:String, fill:uint, fa:Number, line:uint, ink:uint) : Number
      {
         var probe:TextField = this.hzmText(p, lab, 0, 0, 240, 10, ink, true);
         var w:Number = Math.max(36, probe.textWidth + 16);
         if(probe.parent == p) { p.removeChild(probe); }
         var pill:Sprite = new Sprite();
         pill.mouseEnabled = false;
         pill.mouseChildren = false;
         pill.graphics.beginFill(fill, fa);
         pill.graphics.drawRoundRect(0, 0, w, 20, 20, 20);
         pill.graphics.endFill();
         this.hzmRing(pill.graphics, 0, 0, w, 20, 10, line, 0.8);
         pill.x = x;
         pill.y = y;
         p.addChild(pill);
         this.hzmText(pill, lab, 8, 2, w - 12, 10, ink, true);
         return w;
      }

      // Purpose: closed rounded ring drawn as filled bars and quarter corners.
      // A stroked drawRoundRect loses its right edge in Scaleform, which left keycaps,
      // wells, and buttons looking like open brackets.
      private function hzmRing(g:*, x:Number, y:Number, w:Number, h:Number, r:Number, col:uint, a:Number) : void
      {
         if(g == null || a <= 0 || w <= 2 || h <= 2) { return; }
         var t:Number = 1;
         r = Math.max(t, Math.min(r, Math.min(w, h) / 2));
         g.lineStyle();
         g.beginFill(col, a); g.drawRect(x + r, y, w - 2 * r, t); g.endFill();
         g.beginFill(col, a); g.drawRect(x + r, y + h - t, w - 2 * r, t); g.endFill();
         g.beginFill(col, a); g.drawRect(x, y + r, t, h - 2 * r); g.endFill();
         g.beginFill(col, a); g.drawRect(x + w - t, y + r, t, h - 2 * r); g.endFill();
         this.hzmQuarter(g, x + r, y + r, r, t, 180, col, a);
         this.hzmQuarter(g, x + w - r, y + r, r, t, 270, col, a);
         this.hzmQuarter(g, x + w - r, y + h - r, r, t, 0, col, a);
         this.hzmQuarter(g, x + r, y + h - r, r, t, 90, col, a);
      }

      private function hzmQuarter(g:*, cx:Number, cy:Number, r:Number, t:Number, a0:Number, col:uint, a:Number) : void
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
      private function hzmRail(p:Sprite, x:Number, y:Number) : void
      {
         p.graphics.beginFill(this.hzmAccent, 1);
         p.graphics.drawRect(x, y, 3, 14);
         p.graphics.endFill();
      }

      // Purpose: neutral edge. The live style payload can send the accent as the border,
      // which painted every Mission Log edge gold. A distinct configured border is kept.
      private function hzmEdge() : uint
      {
         if(this.hzmBorder != this.hzmAccent) { return this.hzmBorder; }
         return 0x2A3A44;
      }

      // Purpose: visible height of one top-level group inside the list window.
      private function hzmGroupSpan(start:int, y:Number, rowH:Number, headH:Number) : Number
      {
         var span:Number = 0;
         var i:int = start;
         var first:Boolean = true;
         while(i < this.hzmView.length && y + span < 790)
         {
            var row:Object = this.hzmView[i];
            var depth:int = row.depth != null ? int(row.depth) : 0;
            if(!first && row.kind == "h" && depth == 0) { break; }
            span += row.kind == "h" ? headH + 2 : rowH;
            first = false;
            i++;
         }
         if(span < headH) { span = headH; }
         return span;
      }

      private function hzmBox(p:Sprite, x:Number, y:Number, w:Number, h:Number, fill:uint, fa:Number, line:uint, la:Number) : Sprite
      {
         var s:Sprite = new Sprite();
         s.graphics.beginFill(fill, fa);
         s.graphics.drawRoundRect(0, 0, w, h, 8, 8);
         s.graphics.endFill();
         this.hzmRing(s.graphics, 0, 0, w, h, 4, line, la);
         s.x = x;
         s.y = y;
         p.addChild(s);
         return s;
      }

      // Ship Builder glass card: soft static shadow, raised themed fill, hairline edge, radius 14.
      // Named hzmGlass so it cannot share a trait with the hzmPanel style color.
      // Scaleform keeps the slot, and a colliding method makes this.hzmPanel(...) fail movie init.
      // The same inset accent rail is drawn on every major card so the three panels share one edge.
      private function hzmGlass(p:Sprite, x:Number, y:Number, w:Number, h:Number) : Sprite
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
         s.graphics.beginFill(this.hzmCard, this.hzmCardA);
         s.graphics.drawRoundRect(0, 0, w, h, 28, 28);
         s.graphics.endFill();
         // Neutral closed edge. Accent stays on selection, focus, and the short heading rail.
         this.hzmRing(s.graphics, 0, 0, w, h, 14, this.hzmEdge(), 0.7);
         this.hzmRing(s.graphics, 2, 2, w - 4, h - 4, 12, 0xFFFFFF, 0.06);
         s.x = x;
         s.y = y;
         p.addChild(s);
         return s;
      }

      // Purpose: static orbital telemetry behind Mission Detail. Low alpha, no animation, no blur.
      // Inputs: detail card sprite and its size. Outputs: none. Drawn once per redraw.
      private function hzmOrbit(p:Sprite, w:Number, h:Number) : void
      {
         var cx:Number = w * 0.54;
         var cy:Number = h * 0.62;
         p.graphics.lineStyle(1, this.hzmAccent, 0.06);
         p.graphics.drawCircle(cx, cy, 78);
         p.graphics.lineStyle(1, this.hzmMute, 0.05);
         p.graphics.drawCircle(cx, cy, 118);
         p.graphics.drawCircle(cx, cy, 156);
         p.graphics.lineStyle(1, this.hzmAccent, 0.05);
         var i:int = 0;
         while(i < 24)
         {
            var a:Number = i * Math.PI / 12;
            var inner:Number = i % 3 == 0 ? 148 : 152;
            p.graphics.moveTo(cx + Math.cos(a) * inner, cy + Math.sin(a) * inner);
            p.graphics.lineTo(cx + Math.cos(a) * 160, cy + Math.sin(a) * 160);
            i++;
         }
         p.graphics.lineStyle(1, this.hzmAccent, 0.07);
         p.graphics.moveTo(cx - 16, cy);
         p.graphics.lineTo(cx + 16, cy);
         p.graphics.moveTo(cx, cy - 16);
         p.graphics.lineTo(cx, cy + 16);
         p.graphics.lineStyle();
         p.graphics.beginFill(this.hzmAccent, 0.07);
         p.graphics.drawCircle(cx + 46, cy - 38, 1.4);
         p.graphics.drawCircle(cx - 62, cy + 28, 1.2);
         p.graphics.drawCircle(cx + 88, cy + 54, 1.1);
         p.graphics.drawCircle(cx - 24, cy - 92, 1.3);
         p.graphics.drawCircle(cx + 12, cy + 108, 1.0);
         p.graphics.endFill();
      }

      // Purpose: native remaining time. Vanilla MissionInfo reads iRemainingTime in minutes.
      // Outputs: resolved game string, or empty when the quest has no timer.
      private function hzmTimeLeft(q:Object) : String
      {
         if(q == null || q.bComplete === true || q.iRemainingTime == null)
         {
            return "";
         }
         var mins:int = int(q.iRemainingTime);
         if(mins < 0)
         {
            return "";
         }
         try
         {
            var raw:String = GlobalFunc.GetQuestTimeRemainingString(mins);
            var tf:TextField = new TextField();
            GlobalFunc.SetText(tf, raw);
            if(tf.text != null && tf.text.length > 0)
            {
               return tf.text;
            }
            return raw;
         }
         catch(timeErr:Error)
         {
         }
         return "";
      }

      // Purpose: XP only when native QuestData actually carries a reward field.
      private function hzmXpText(q:Object) : String
      {
         if(q == null)
         {
            return "";
         }
         var n:Number = NaN;
         if(q.iXPReward != null) { n = Number(q.iXPReward); }
         else if(q.uXPReward != null) { n = Number(q.uXPReward); }
         else if(q.iXP != null) { n = Number(q.iXP); }
         if(isNaN(n) || n <= 0)
         {
            return "";
         }
         return String(int(n)) + " " + this.hzmT("xp", "XP");
      }

      private function hzmMetaRight(q:Object) : String
      {
         var time:String = this.hzmTimeLeft(q);
         var xp:String = this.hzmXpText(q);
         if(time.length > 0 && xp.length > 0) { return time + "   " + xp; }
         if(time.length > 0) { return time; }
         return xp;
      }

      // Purpose: shared expand control for every grouping mode. Collapsed draws +, expanded draws -.
      // Inputs: parent, top-left of the 18 px hit slot, open flag, stroke color.
      // Outputs: none. The glyph is centered in the slot. Crew Board/Matrix can reuse this pattern.
      private function hzmPlusMinus(p:Sprite, x:Number, y:Number, open:Boolean, col:uint) : void
      {
         var sz:Number = 18;
         var cx:Number = x + sz / 2;
         var cy:Number = y + sz / 2;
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

      // Purpose: Horizon toggle. Distinct track and thumb, clear on/off. Same 38x18 switch as Ship Builder.
      private function hzmToggle(p:Sprite, x:Number, y:Number, on:Boolean) : void
      {
         p.graphics.beginFill(on ? this.hzmAccent : 0x2A3238, 1);
         p.graphics.drawRoundRect(x, y, 38, 18, 18, 18);
         p.graphics.endFill();
         var kx:Number = on ? x + 23 : x + 3;
         p.graphics.beginFill(on ? 0x101820 : 0x8D959B, 1);
         p.graphics.drawRoundRect(kx, y + 3, 12, 12, 12, 12);
         p.graphics.endFill();
      }

      // Purpose: location group glyph. System, planet, station, and settlement stay distinct.
      private function hzmLocGlyph(title:String, loc:Object) : String
      {
         var t:String = title != null ? title.toUpperCase() : "";
         if(t.indexOf("STATION") >= 0 || t.indexOf("DOCK") >= 0)
         {
            return "station";
         }
         if(loc != null && loc.place != null && String(loc.place).length > 0 && String(loc.planet).length > 0 && String(loc.place).toUpperCase() != String(loc.planet).toUpperCase() && t == String(loc.place).toUpperCase())
         {
            return "place";
         }
         return "planet";
      }

      // Purpose: compact vector mark for a group header. Drawn once per header, never per frame.
      private function hzmGroupGlyph(p:Sprite, x:Number, y:Number, kind:String, col:uint) : void
      {
         p.graphics.lineStyle(1.4, col, 0.95);
         if(kind == "sys")
         {
            p.graphics.drawCircle(x + 8, y + 8, 3);
            p.graphics.drawCircle(x + 8, y + 8, 7);
         }
         else if(kind == "station")
         {
            p.graphics.drawRect(x + 3, y + 4, 10, 8);
            p.graphics.moveTo(x + 8, y + 2);
            p.graphics.lineTo(x + 8, y + 4);
            p.graphics.moveTo(x + 1, y + 8);
            p.graphics.lineTo(x + 3, y + 8);
            p.graphics.moveTo(x + 13, y + 8);
            p.graphics.lineTo(x + 15, y + 8);
         }
         else if(kind == "place")
         {
            p.graphics.moveTo(x + 8, y + 2);
            p.graphics.lineTo(x + 14, y + 8);
            p.graphics.lineTo(x + 8, y + 14);
            p.graphics.lineTo(x + 2, y + 8);
            p.graphics.lineTo(x + 8, y + 2);
         }
         else if(kind == "cat")
         {
            p.graphics.drawRect(x + 3, y + 3, 10, 10);
         }
         else
         {
            p.graphics.drawCircle(x + 8, y + 8, 6);
            p.graphics.moveTo(x + 3, y + 8);
            p.graphics.lineTo(x + 13, y + 8);
         }
         p.graphics.lineStyle();
      }

      // Purpose: incomplete objective mark. Vector diamond, not a text box.
      private function hzmDiamond(p:Sprite, x:Number, y:Number, col:uint) : void
      {
         p.graphics.lineStyle(1.5, col, 1);
         p.graphics.moveTo(x + 6, y);
         p.graphics.lineTo(x + 12, y + 6);
         p.graphics.lineTo(x + 6, y + 12);
         p.graphics.lineTo(x, y + 6);
         p.graphics.lineTo(x + 6, y);
         p.graphics.lineStyle();
      }

      // Purpose: completed objective mark. Vector check, not [x] text.
      private function hzmCheck(p:Sprite, x:Number, y:Number, col:uint) : void
      {
         p.graphics.lineStyle(1.8, col, 1);
         p.graphics.moveTo(x, y + 6);
         p.graphics.lineTo(x + 4, y + 11);
         p.graphics.lineTo(x + 12, y + 1);
         p.graphics.lineStyle();
      }

      // Ship Builder key cap: rounded outline, inset stroke, centered live key name. Returns the cap width.
      private function hzmKeycap(p:Sprite, x:Number, y:Number, label:String, col:uint) : Number
      {
         var tf:TextField = this.hzmText(p, label, x, y + 2, 80, 11, col, true);
         var w:Number = Math.max(22, tf.textWidth + 14);
         tf.width = w;
         tf.x = x + (w - tf.textWidth) / 2 - 2;
         this.hzmRing(p.graphics, x, y, w, 20, 5, col, 0.9);
         return w;
      }

      // Purpose: right-align a keycap inside a button so the right edge is never clipped.
      private function hzmKeycapRight(p:Sprite, btnW:Number, y:Number, label:String, col:uint) : void
      {
         var probe:TextField = this.hzmText(p, label, 0, 0, 80, 11, col, true);
         var w:Number = Math.max(22, probe.textWidth + 14);
         if(probe.parent == p) { p.removeChild(probe); }
         this.hzmKeycap(p, btnW - w - 8, y, label, col);
      }

      private function hzmRowH() : Number
      {
         return this.hzmDensity == 0 ? 28 : 34;
      }

      private function hzmHeadH() : Number
      {
         return this.hzmDensity == 0 ? 26 : 30;
      }

      // Resolve a faction or category token. Raw $TOKEN strings are never shown.
      private function hzmPlain(s:String) : String
      {
         if(s == null || s.length == 0) { return ""; }
         if(s.charAt(0) != "$") { return s; }
         try
         {
            var tf:TextField = new TextField();
            GlobalFunc.SetText(tf, s);
            if(tf.text != null && tf.text.length > 0 && tf.text.charAt(0) != "$") { return tf.text; }
         }
         catch(trErr:Error)
         {
         }
         return "";
      }

      private function hzmClear(p:Sprite) : void
      {
         while(p.numChildren > 0)
         {
            p.removeChildAt(0);
         }
         p.graphics.clear();
      }

      private function hzmDraw() : void
      {
         if(!this.hzmOn || this.hzmRoot == null)
         {
            return;
         }
         this.hzmSearchRedraw = false;
         this.hzmHideVanilla();
         this.hzmClear(this.hzmRoot);
         var W:Number = 1920;
         var H:Number = 1080;
         var sc:Number = HZM_LRG ? 1.07 : 1;
         this.hzmRoot.graphics.beginFill(0x04070B, 0.96);
         this.hzmRoot.graphics.drawRect(0, 0, W, H);
         this.hzmRoot.graphics.endFill();

         var head:Sprite = this.hzmGlass(this.hzmRoot, 28, 16, 1864, 160);
         head.name = "hzmHeadCard";
         var emblem:Sprite = new Sprite();
         emblem.mouseEnabled = false;
         emblem.mouseChildren = false;
         this.hzDrawEmblem(emblem.graphics, 0, 0, 24 * sc, this.hzmAccent);
         emblem.x = 16;
         emblem.y = 6;
         head.addChild(emblem);
         var titleSize:int = int(16 * sc);
         this.hzmText(head, "HORIZON UI", 48, 8, 150, titleSize, this.hzmAccent, true);
         head.graphics.lineStyle(1, this.hzmAccent, 0.45);
         head.graphics.moveTo(198, 10);
         head.graphics.lineTo(198, 26);
         head.graphics.lineStyle();
         this.hzmText(head, this.hzmT("title", "MISSION LOG"), 210, 8, 280, titleSize, this.hzmTextCol, true);
         var localN:int = this.hzmCountLoc(1);
         var now:String = "";
         if(this.hzmBodyName.length > 0)
         {
            now = this.hzmT("nowOn", "NOW ON") + " " + this.hzmBodyName.toUpperCase();
            if(this.hzmSystemName.length > 0) { now += " | " + this.hzmSystemName.toUpperCase(); }
            now += " | " + String(localN) + " " + this.hzmT("missionsHere", "MISSIONS ON THIS PLANET");
         }
         else if(this.hzmSystemName.length > 0)
         {
            now = this.hzmSystemName.toUpperCase() + " | " + String(this.hzmCountLoc(2)) + " " + this.hzmT("missionsSystem", "MISSIONS IN THIS SYSTEM");
         }
         if(now.length > 0)
         {
            this.hzmAlignRight(this.hzmText(head, now, 700, 10, 1140, int(12 * sc), this.hzmAccent, true), this.hzmAccent);
         }
         head.graphics.lineStyle(1, this.hzmAccent, 0.35);
         head.graphics.moveTo(22, 36);
         head.graphics.lineTo(1842, 36);
         head.graphics.lineStyle();

         var search:Sprite = this.hzmBox(head, 22, 46, 620, 32, 0x0E1419, 0.96, this.hzmSearchOn ? this.hzmAccent : 0x2A3A44, 0.95);
         search.name = "hzmSearchBox";
         search.mouseEnabled = true;
         search.addEventListener(MouseEvent.CLICK, this.hzmClickSearch);
         search.graphics.lineStyle(1.5, this.hzmSearchOn ? this.hzmAccent : 0x8AA0A8, 0.9);
         search.graphics.drawCircle(16, 16, 6);
         search.graphics.moveTo(20, 20);
         search.graphics.lineTo(25, 25);
         var shown:String = this.hzmQuery.length > 0 ? this.hzmQuery : this.hzmT("search", "Search missions, objectives, planets, NPCs...");
         this.hzmText(search, shown, 34, 6, 500, int(13 * sc), this.hzmQuery.length > 0 ? this.hzmTextCol : this.hzmMute, false);
         var slash:Sprite = this.hzmBox(search, 548, 4, 28, 24, 0x101820, 1, 0x2A3A44, 0.9);
         this.hzmText(slash, "/", 8, 2, 16, 13, this.hzmMute, true);
         if(this.hzmSearchOn)
         {
            search.graphics.beginFill(this.hzmAccent, 1);
            search.graphics.drawRect(34 + Math.min(500, this.hzmQuery.length * 8), 6, 2, 18);
            search.graphics.endFill();
         }
         if(this.hzmQuery.length > 0)
         {
            var clr:Sprite = this.hzmBox(search, 582, 4, 26, 24, 0x132028, 1, 0x2A3A44, 1);
            clr.name = "hzmClearBtn";
            clr.mouseChildren = false;
            var xt:TextField = this.hzmText(clr, "X", 0, 2, 26, 14, this.hzmTextCol, true);
            xt.x = (26 - xt.textWidth) / 2 - 2;
            clr.addEventListener(MouseEvent.CLICK, this.hzmClickClear);
         }
         var sortLab:String = this.hzmSortLabel();
         var sortBtn:Sprite = this.hzmBox(head, 652, 46, 250, 32, this.hzmSortOpen ? 0x142D33 : 0x101820, 0.95, this.hzmSortOpen ? this.hzmAccent : 0x2A3A44, 0.9);
         sortBtn.name = "hzmSortBtn";
         this.hzmText(sortBtn, this.hzmT("sortBy", "SORT BY") + ": " + sortLab, 10, 7, 200, int(12 * sc), this.hzmTextCol, false);
         sortBtn.graphics.lineStyle(1.6, this.hzmTextCol, 1);
         sortBtn.graphics.moveTo(226, 12);
         sortBtn.graphics.lineTo(232, 19);
         sortBtn.graphics.lineTo(238, 12);
         sortBtn.graphics.lineStyle();
         sortBtn.addEventListener(MouseEvent.CLICK, this.hzmClickSort);
         var hide:Sprite = new Sprite();
         hide.name = "hzmHideBtn";
         hide.x = 1560;
         hide.y = 46;
         hide.graphics.beginFill(0x000000, 0.01);
         hide.graphics.drawRect(0, 0, 286, 32);
         hide.graphics.endFill();
         hide.mouseEnabled = true;
         hide.mouseChildren = false;
         this.hzmToggle(hide, 0, 7, this.hzmHideDone);
         this.hzmText(hide, this.hzmT("hideCompleted", "HIDE COMPLETED OBJECTIVES"), 46, 7, 232, int(10 * sc), this.hzmTextCol, false);
         hide.addEventListener(MouseEvent.CLICK, this.hzmClickHide);
         head.addChild(hide);
         head.graphics.lineStyle(1, this.hzmAccent, 0.28);
         head.graphics.moveTo(22, 86);
         head.graphics.lineTo(1842, 86);
         head.graphics.lineStyle();

         this.hzmDrawPills(head, 22, 94, sc);
         this.hzmDrawLocPills(head, 22, 124, sc);

         var listW:Number = this.hzmDetailOpen ? 1204 : 1864;
         var list:Sprite = this.hzmGlass(this.hzmRoot, 28, 186, listW, 818);
         list.name = "hzmListPane";
         var water:Sprite = new Sprite();
         water.mouseEnabled = false;
         water.mouseChildren = false;
         this.hzmOrbit(water, listW, 818);
         list.addChildAt(water, 0);
         var listHead:String = this.hzmQuery.length > 0 ? this.hzmT("matches", "MATCHES FOR") + " \"" + this.hzmQuery.toUpperCase() + "\"" : (this.hzmSort == 4 ? this.hzmT("groupedFaction", "GROUPED BY FACTION") : (this.hzmSort == 0 ? this.hzmT("grouped", "GROUPED BY PLANET / SYSTEM") : (this.hzmSort == 3 ? this.hzmT("sortCat", "Category") : this.hzmT("list", "MISSION LIST"))));
         var totalM:int = this.hzmCat == 6 ? this.hzmCountCat(6) : this.hzmCountCat(0);
         var shownM:int = this.hzmMatchCount();
         var filtered:Boolean = this.hzmQuery.length > 0 || this.hzmCat != 0 || this.hzmLoc != 0;
         var listCount:String = filtered ? String(shownM) + " " + this.hzmT("of", "OF") + " " + String(totalM) + " " + this.hzmT("missions", "MISSIONS") : String(totalM) + " " + this.hzmT("missions", "MISSIONS");
         listHead += "   " + listCount;
         this.hzmRail(list, 16, 12);
         var headRoom:Number = this.hzmDetailOpen ? 280 : 380;
         this.hzmText(list, listHead, 26, 10, listW - headRoom, int(12 * sc), this.hzmMute, true);
         var colpX:Number = listW - 132;
         var expX:Number = listW - 248;
         if(!this.hzmDetailOpen)
         {
            // DETAIL sits left of Expand All so it cannot cover COLLAPSE ALL.
            var show:Sprite = this.hzmBox(list, listW - 344, 8, 88, 22, 0x101820, 0.95, 0x2A3A44, 0.8);
            show.name = "hzmDetailFold";
            this.hzmText(show, this.hzmT("detailShow", "DETAIL"), 12, 3, 68, 10, this.hzmAccent, true);
            show.addEventListener(MouseEvent.CLICK, this.hzmClickFold);
         }
         var exp:Sprite = this.hzmBox(list, expX, 8, 108, 22, 0x101820, 0.95, 0x2A3A44, 0.7);
         exp.name = "hzmExpandAll";
         this.hzmText(exp, this.hzmT("expandAll", "EXPAND ALL"), 8, 3, 96, 10, this.hzmMute, true);
         exp.addEventListener(MouseEvent.CLICK, this.hzmClickExpand);
         var colp:Sprite = this.hzmBox(list, colpX, 8, 112, 22, 0x101820, 0.95, 0x2A3A44, 0.7);
         colp.name = "hzmCollapseAll";
         this.hzmText(colp, this.hzmT("collapseAll", "COLLAPSE ALL"), 8, 3, 100, 10, this.hzmMute, true);
         colp.addEventListener(MouseEvent.CLICK, this.hzmClickCollapse);
         this.hzmDrawList(list, sc, listW);

         if(this.hzmDetailOpen)
         {
            var detail:Sprite = this.hzmGlass(this.hzmRoot, 1248, 186, 644, 818);
            detail.name = "hzmDetailPane";
            this.hzmRail(detail, 16, 14);
            this.hzmText(detail, this.hzmT("detail", "MISSION DETAIL"), 26, 12, 400, int(12 * sc), this.hzmMute, true);
            var fold:Sprite = this.hzmBox(detail, 560, 10, 68, 24, 0x101820, 0.95, 0x2A3A44, 0.8);
            fold.name = "hzmDetailFold";
            this.hzmText(fold, this.hzmT("hide", "HIDE"), 16, 3, 44, 11, this.hzmMute, true);
            fold.addEventListener(MouseEvent.CLICK, this.hzmClickFold);
            this.hzmDrawDetail(detail, sc);
         }
         this.hzmDrawKeys(sc);
         if(this.hzmSortOpen) { this.hzmDrawSortMenu(); }
      }

      private function hzmSortLabel() : String
      {
         if(this.hzmSort == 1) { return this.hzmT("sortActiveShort", "ACTIVE FIRST"); }
         if(this.hzmSort == 2) { return this.hzmT("sortAzShort", "A-Z"); }
         if(this.hzmSort == 4) { return this.hzmT("sortFactionShort", "FACTION"); }
         if(this.hzmSort == 3) { return this.hzmT("sortCatShort", "CATEGORY"); }
         return this.hzmT("sortPlanetShort", "PLANET / SYSTEM");
      }

      // Purpose: layered sort popup. Drawn last so it sits above the header and list.
      private function hzmDrawSortMenu() : void
      {
         var labs:Array = [this.hzmT("sortPlanet", "By Planet / System"), this.hzmT("sortActive", "Active First"), this.hzmT("sortAz", "A-Z"), this.hzmT("sortCat", "Category"), this.hzmT("sortFaction", "Group by Faction")];
         var menu:Sprite = this.hzmGlass(this.hzmRoot, 680, 96, 250, 16 + labs.length * 26);
         menu.name = "hzmSortMenu";
         var i:int = 0;
         while(i < labs.length)
         {
            var opt:Sprite = this.hzmBox(menu, 8, 8 + i * 26, 234, 24, this.hzmSort == i ? 0x142D33 : 0x101820, 0.98, this.hzmSort == i ? this.hzmAccent : 0x2A3A44, 0.8);
            opt.name = "hzmSortOpt" + i;
            opt.mouseEnabled = true;
            opt.mouseChildren = false;
            this.hzmText(opt, String(labs[i]), 10, 3, 214, 12, this.hzmTextCol, this.hzmSort == i);
            opt.addEventListener(MouseEvent.CLICK, this.hzmClickSortOpt);
            i++;
         }
      }

      // Purpose: Horizon footer card. Actions stay available whether Mission Detail is open or hidden.
      // Show All Targets reflects MissionMenu.ShowOnlyActiveQTs, the native map-marker flag.
      private function hzmDrawKeys(sc:Number) : void
      {
         var foot:Sprite = this.hzmGlass(this.hzmRoot, 28, 1012, 1864, 52);
         foot.name = "hzmFootCard";
         var qtLab:String = this.hzmShowAll ? this.hzmT("showOnlyActiveTargets", "SHOW ONLY ACTIVE TARGETS") : this.hzmT("showAllTargets", "SHOW ALL TARGETS");
         var qtState:String = this.hzmShowAll ? this.hzmT("targetsAll", "ALL TARGETS") : this.hzmT("targetsActive", "ACTIVE TARGETS");
         var x:Number = 16;
         x = this.hzmFootBtn(foot, x, "hzmQtBtn", qtLab, this.hzmKeyName("Select", "V"), qtState, true);
         x = this.hzmFootBtn(foot, x, "hzmMapBtn", this.hzmT("showOnMap", "SHOW ON MAP"), this.hzmKeyName("YButton", "Y"), "", false);
         x = this.hzmFootBtn(foot, x, "hzmCourseBtn", this.hzmT("setCourse", "SET COURSE"), this.hzmKeyName("XButton", "X"), "", false);
         x = this.hzmFootBtn(foot, x, "hzmTrackBtn", this.hzmT("makeActive", "MAKE ACTIVE"), this.hzmKeyName("Accept", "E"), "", false);
         var backLab:String = this.hzmT("back", "BACK") + "  /  " + this.hzmT("holdExit", "HOLD TO EXIT");
         this.hzmFootBtn(foot, 1864 - 16 - 280, "", backLab, this.hzmKeyName("Cancel", "TAB"), "", false);
      }

      // Purpose: one footer action with a live keycap. Returns the next x.
      private function hzmFootBtn(foot:Sprite, x:Number, nm:String, lab:String, key:String, state:String, on:Boolean) : Number
      {
         var text:String = state.length > 0 ? lab + "  ·  " + state : lab;
         var probe:TextField = this.hzmText(foot, text, 0, 0, 420, 11, this.hzmTextCol, true);
         var keyProbe:TextField = this.hzmText(foot, key, 0, 0, 80, 11, this.hzmTextCol, true);
         var keyW:Number = Math.max(22, keyProbe.textWidth + 14);
         if(keyProbe.parent == foot) { foot.removeChild(keyProbe); }
         var w:Number = Math.max(120, probe.textWidth + keyW + 36);
         if(probe.parent == foot) { foot.removeChild(probe); }
         var btn:Sprite = this.hzmBox(foot, x, 10, w, 32, on ? 0x142D33 : 0x101820, 0.95, on ? this.hzmAccent : 0x2A3A44, 0.85);
         if(nm.length > 0)
         {
            btn.name = nm;
            btn.mouseEnabled = true;
            btn.mouseChildren = false;
            if(nm == "hzmQtBtn") { btn.addEventListener(MouseEvent.CLICK, this.hzmClickQt); }
            else if(nm == "hzmMapBtn") { btn.addEventListener(MouseEvent.CLICK, this.hzmClickMap); }
            else if(nm == "hzmCourseBtn") { btn.addEventListener(MouseEvent.CLICK, this.hzmClickCourse); }
            else if(nm == "hzmTrackBtn") { btn.addEventListener(MouseEvent.CLICK, this.hzmClickTrack); }
         }
         else
         {
            btn.mouseEnabled = false;
            btn.mouseChildren = false;
         }
         var kw:Number = this.hzmKeycap(btn, 8, 6, key, this.hzmTextCol);
         this.hzmText(btn, text, 8 + kw + 10, 7, w - kw - 26, 11, this.hzmTextCol, true);
         return x + w + 10;
      }

      private function hzmAttachListIcon(parent:Sprite, q:Object, x:Number, y:Number) : void
      {
         try
         {
            var entry:MissionsListEntry = new MissionsListEntry();
            entry.gotoAndStop("Mission");
            var icon:MovieClip = entry.factionIcon;
            if(icon == null)
            {
               return;
            }
            var holder:MovieClip = icon.CreationsFactionHolder_mc as MovieClip;
            var fac:int = q != null && q.iFaction != null ? int(q.iFaction) : 0;
            var typ:int = q != null && q.iType != null ? int(q.iType) : 3;
            var cre:String = q != null && q.strFactionIconName != null ? String(q.strFactionIconName) : "";
            QuestUtils.ShowFactionIcon(fac, typ, cre, icon, holder, false);
            // Keep the list entry constructed so the reparented icon clip stays valid.
            entry.visible = false;
            entry.mouseEnabled = false;
            entry.mouseChildren = false;
            parent.addChild(entry);
            icon.mouseEnabled = false;
            icon.mouseChildren = false;
            icon.scaleX = 0.72;
            icon.scaleY = 0.72;
            icon.x = x;
            icon.y = 0;
            parent.addChild(icon);
            // Center the symbol in the 34 px row. The vanilla anchor is not the row middle,
            // and y = 3 lifts the art into the header on both movie sizes.
            var ib:Object = icon.getBounds(parent);
            if(ib != null)
            {
               var mid:Number = (Number(ib.top) + Number(ib.bottom)) / 2;
               icon.y = 17 - mid;
               if(this.hzmDensity == 0) { icon.y = 14 - mid; }
            }
         }
         catch(err:Error)
         {
         }
      }

      private function hzmAttachDetailIcon(parent:Sprite, q:Object) : void
      {
         try
         {
            var fac:int = q != null && q.iFaction != null ? int(q.iFaction) : 0;
            var typ:int = this.hzmTypeOf(q);
            if(!this.hzmKnownType(typ))
            {
               typ = 3;
            }
            var icon:MovieClip = MissionInfo.GetQuestColorIcon(fac, typ);
            if(icon == null)
            {
               return;
            }
            // The detail icon sits in a 52 px well beside the title. List-row
            // centering must not move this clip onto the heading.
            icon.scaleX = 0.62;
            icon.scaleY = 0.62;
            icon.mouseEnabled = false;
            icon.mouseChildren = false;
            parent.addChild(icon);
            var ib:Object = icon.getBounds(parent);
            if(ib != null)
            {
               icon.x += 26 - Number(ib.left);
               icon.y += 4 - Number(ib.top);
               ib = icon.getBounds(parent);
               var ih:Number = Number(ib.bottom) - Number(ib.top);
               var iw:Number = Number(ib.right) - Number(ib.left);
               if(ih > 44 || iw > 44)
               {
                  var fit:Number = 44 / Math.max(ih, iw);
                  icon.scaleX *= fit;
                  icon.scaleY *= fit;
                  ib = icon.getBounds(parent);
               }
               icon.x += 26 - (Number(ib.left) + Number(ib.right)) / 2;
               icon.y += 26 - (Number(ib.top) + Number(ib.bottom)) / 2;
               ib = icon.getBounds(parent);
               if(Number(ib.top) < 2) { icon.y += 2 - Number(ib.top); }
               if(Number(ib.bottom) > 50) { icon.y -= Number(ib.bottom) - 50; }
            }
            else
            {
               icon.x = 8;
               icon.y = 8;
            }
         }
         catch(err:Error)
         {
         }
      }

      private function hzmDrawPills(host:Sprite, x:Number, y:Number, sc:Number) : void
      {
         var labels:Array = [
            this.hzmT("catAll", "ALL"),
            this.hzmT("catMain", "MAIN"),
            this.hzmT("catFaction", "FACTION"),
            this.hzmT("catMisc", "MISC"),
            this.hzmT("catMission", "MISSION"),
            this.hzmT("catActivity", "ACTIVITY"),
            this.hzmT("catCompleted", "COMPLETED")
         ];
         var cats:Array = [0, 1, 2, 3, 4, 5, 6];
         if(this.hzmCountCat(7) > 0)
         {
            labels.push(this.hzmT("catUnclassified", "UNCLASSIFIED"));
            cats.push(7);
         }
         var i:int = 0;
         var px:Number = x;
         while(i < labels.length)
         {
            var catId:int = int(cats[i]);
            var n:int = this.hzmCountCatScoped(catId, true);
            var lab:String = String(labels[i]);
            var w:Number = 22 + lab.length * 8 + 28;
            var on:Boolean = this.hzmCat == catId;
            var pill:Sprite = this.hzmBox(host, px, y, w, 24, on ? this.hzmAccent : 0x101820, on ? 0.22 : 0.92, on ? this.hzmAccent : 0x2A3A44, 0.9);
            this.hzmText(pill, lab, 8, 3, w - 34, int(11 * sc), this.hzmTextCol, on);
            var chip:Sprite = this.hzmBox(pill, w - 26, 3, 20, 18, on ? this.hzmAccent : 0x1A242C, on ? 0.45 : 0.95, 0x2A3A44, 0.6);
            this.hzmText(chip, String(n), 2, 1, 16, 10, this.hzmTextCol, true);
            pill.name = "cat" + catId;
            pill.addEventListener(MouseEvent.CLICK, this.hzmClickCat);
            px += w + 8;
            i++;
         }
      }

      private function hzmDrawLocPills(host:Sprite, x:Number, y:Number, sc:Number) : void
      {
         if(!this.hzmPqReady)
         {
            return;
         }
         var labels:Array = [
            this.hzmT("locAll", "ALL LOCATIONS"),
            this.hzmT("locPlanet", "THIS PLANET") + (this.hzmBodyName.length > 0 ? ": " + this.hzmBodyName.toUpperCase() : ""),
            this.hzmT("locSystem", "THIS SYSTEM") + (this.hzmSystemName.length > 0 ? ": " + this.hzmSystemName.toUpperCase() : ""),
            this.hzmT("locOff", "OFF PLANET")
         ];
         var i:int = 0;
         var px:Number = x;
         while(i < labels.length)
         {
            var n:int = this.hzmCountLocScoped(i, true);
            var lab:String = String(labels[i]);
            var w:Number = 22 + lab.length * 7.2 + 28;
            var on:Boolean = this.hzmLoc == i;
            var pill:Sprite = this.hzmBox(host, px, y, w, 24, on ? this.hzmAccent : this.hzmCard, on ? 0.28 : this.hzmCardA, on ? this.hzmAccent : 0x2A3A44, 0.9);
            this.hzmText(pill, lab, 8, 3, w - 34, int(11 * sc), this.hzmTextCol, on);
            var chip:Sprite = this.hzmBox(pill, w - 26, 3, 20, 18, on ? this.hzmAccent : 0x1A242C, on ? 0.45 : 0.95, 0x2A3A44, 0.6);
            this.hzmText(chip, String(n), 2, 1, 16, 10, this.hzmTextCol, true);
            pill.name = "loc" + i;
            pill.addEventListener(MouseEvent.CLICK, this.hzmClickLoc);
            px += w + 8;
            i++;
         }
      }

      private function hzmDrawList(left:Sprite, sc:Number, listW:Number) : void
      {
         if(this.hzmView == null || this.hzmView.length == 0)
         {
            this.hzmText(left, this.hzmT("noMissions", "No missions match this filter."), 20, 50, 800, int(14 * sc), this.hzmMute, false);
            return;
         }
         var y:Number = 42;
         var i:int = this.hzmScroll;
         var drawn:int = 0;
         var rowW:Number = listW - 36;
         var rowH:Number = this.hzmRowH();
         var headH:Number = this.hzmHeadH();
         var prevHead:Boolean = false;
         while(i < this.hzmView.length && y < 790)
         {
            var row:Object = this.hzmView[i];
            var depth:int = row.depth != null ? int(row.depth) : 0;
            if(row.kind == "h")
            {
               if(depth == 0 && drawn > 0) { y += 8; }
               if(depth == 0)
               {
                  var span:Number = this.hzmGroupSpan(i, y, rowH, headH);
                  var group:Sprite = new Sprite();
                  group.mouseEnabled = false;
                  group.graphics.beginFill(0x12181E, 0.94);
                  group.graphics.drawRoundRect(0, 0, rowW, span, 10, 10);
                  group.graphics.endFill();
                  this.hzmRing(group.graphics, 0, 0, rowW, span, 5, this.hzmEdge(), 0.4);
                  group.x = 16;
                  group.y = y;
                  left.addChild(group);
               }
               var headFill:uint = depth > 0 ? 0x1F2429 : 0x192027;
               var head:Sprite = this.hzmBox(left, 16 + depth * 10, y, rowW - depth * 10, headH, headFill, 0.96, this.hzmEdge(), depth > 0 ? 0.2 : 0.35);
               var open:Boolean = this.hzmCollapsed[row.key] !== true;
               var slot:Number = 8 + depth * 18;
               // Fixed +/- slot. The group icon starts after it, so the two never overlap.
               this.hzmPlusMinus(head, slot, (headH - 18) / 2, open, open ? this.hzmAccent : this.hzmTextCol);
               var titleX:Number = slot + 26;
               var glyph:String = row.glyph != null ? String(row.glyph) : "";
               if(glyph == "faction" && row.q != null)
               {
                  this.hzmAttachHeadIcon(head, row.q, titleX);
                  titleX += 24;
               }
               else if(glyph.length > 0 && glyph != "faction")
               {
                  this.hzmGroupGlyph(head, titleX, (headH - 16) / 2, glyph, this.hzmMute);
                  titleX += 22;
               }
               this.hzmText(head, this.hzmPlain(String(row.title)).toUpperCase(), titleX, (headH - 18) / 2, rowW - titleX - 70, int(12 * sc), this.hzmTextCol, true);
               var chip:Sprite = this.hzmBox(head, rowW - depth * 10 - 46, (headH - 20) / 2, 34, 20, 0x101820, 0.95, this.hzmEdge(), 0.7);
               this.hzmText(chip, String(row.count), 4, 2, 28, 11, this.hzmMute, true);
               head.name = "h" + i;
               head.mouseChildren = false;
               head.addEventListener(MouseEvent.CLICK, this.hzmClickHead);
               y += headH + 2;
               prevHead = true;
            }
            else
            {
               var q:Object = row.q;
               var sel:Boolean = i == this.hzmSel;
               var indent:Number = 22 + depth * 18;
               if(depth > 0)
               {
                  left.graphics.beginFill(0x2A3238, 0.7);
                  left.graphics.drawRect(28, y + 4, 1, rowH - 10);
                  left.graphics.endFill();
               }
               var rowFill:uint = sel ? 0x142D33 : (q.bActive === true ? 0x1C2830 : ((drawn % 2) == 0 ? 0x181E24 : 0x1A242C));
               var card:Sprite = new Sprite();
               card.graphics.beginFill(rowFill, 0.96);
               card.graphics.drawRoundRect(0, 0, rowW - indent, rowH - 2, 6, 6);
               card.graphics.endFill();
               card.x = 16 + indent;
               card.y = y;
               left.addChild(card);
               if(sel)
               {
                  card.graphics.beginFill(this.hzmAccent, 1);
                  card.graphics.drawRect(4, 6, 3, 20);
                  card.graphics.endFill();
               }
               var textX:Number = 18;
               var iconX:Number = 22;
               if(this.hzmSort != 4)
               {
                  this.hzmAttachListIcon(card, q, iconX, 0);
                  textX = iconX + 26;
               }
               var activePad:Number = q.bActive === true ? 62 : 0;
               var nameW:Number = rowW - indent - textX - 180 - activePad;
               var nameTf:TextField = this.hzmText(card, this.hzmPlain(String(q.sName != null ? q.sName : "")).toUpperCase(), textX, this.hzmDensity == 0 ? 4 : 6, nameW, int(13 * sc), 0xF2F4F5, true);
               if(q.bActive === true)
               {
                  var actX:Number = textX + Math.min(nameTf.textWidth + 8, nameW + 4);
                  var act:Sprite = this.hzmBox(card, actX, this.hzmDensity == 0 ? 5 : 8, 54, 16, 0x101820, 0.95, this.hzmAccent, 0.8);
                  act.mouseEnabled = false;
                  act.mouseChildren = false;
                  this.hzmText(act, this.hzmT("active", "ACTIVE"), 4, 0, 48, 10, this.hzmAccent, true);
               }
               var meta:String = this.hzmMetaRight(q);
               if(meta.length > 0)
               {
                  this.hzmAlignRight(this.hzmText(card, meta, rowW - indent - 168, this.hzmDensity == 0 ? 5 : 7, 156, int(10 * sc), this.hzmAccent, true), this.hzmAccent);
               }
               else if(this.hzmDensity != 0 && row.loc && String(row.loc.planet).length > 0)
               {
                  var planetLab:String = this.hzmPlain(String(row.loc.planet));
                  if(planetLab.length == 0) { planetLab = String(row.loc.planet); }
                  var locInk:uint = this.hzmLocInk(sel);
                  this.hzmAlignRight(this.hzmText(card, planetLab.toUpperCase(), rowW - indent - 170, 7, 156, int(11 * sc), locInk, false), locInk);
               }
               card.name = "q" + i;
               card.mouseEnabled = true;
               card.mouseChildren = false;
               card.doubleClickEnabled = true;
               card.addEventListener(MouseEvent.CLICK, this.hzmClickRow);
               card.addEventListener(MouseEvent.DOUBLE_CLICK, this.hzmDblRow);
               y += rowH;
               prevHead = false;
            }
            drawn++;
            i++;
         }
         this.hzmVisSlots = drawn > 0 ? drawn : this.hzmRowsVis;
         this.hzmDrawBar(left, listW);
      }

      // Purpose: compact faction icon for a group header. Keeps the vanilla icon colors.
      // The list-row icon is centered for a 34 px row and would overlap the next mission.
      private function hzmAttachHeadIcon(parent:Sprite, q:Object, x:Number) : void
      {
         this.hzmAttachListIcon(parent, q, x, 0);
         var i:int = parent.numChildren - 1;
         while(i >= 0)
         {
            var ch:* = parent.getChildAt(i);
            if(ch != null && !(ch is TextField) && !(ch is Sprite && String(ch.name).indexOf("h") == 0))
            {
               if(ch is MovieClip)
               {
                  ch.scaleX = 0.48;
                  ch.scaleY = 0.48;
                  var ib:Object = ch.getBounds(parent);
                  if(ib != null)
                  {
                     var mid:Number = (Number(ib.top) + Number(ib.bottom)) / 2;
                     ch.y += 15 - mid;
                  }
                  break;
               }
            }
            i--;
         }
      }

      private function hzmLum(c:uint) : Number
      {
         return (0.2126 * ((c >> 16) & 0xFF) + 0.7152 * ((c >> 8) & 0xFF) + 0.0722 * (c & 0xFF)) / 255;
      }

      // Purpose: Horizon scrollbar for the mission list. Drag updates scroll on mouse events only.
      private function hzmDrawBar(left:Sprite, listW:Number) : void
      {
         if(this.hzmView == null || this.hzmView.length <= this.hzmVisSlots)
         {
            return;
         }
         var trackX:Number = listW - 22;
         var track:Sprite = this.hzmBox(left, trackX, 42, 12, 760, 0x101820, 0.85, 0x2A3A44, 0.7);
         track.name = "hzmScrollTrack";
         track.mouseEnabled = true;
         track.addEventListener(MouseEvent.MOUSE_DOWN, this.hzmOnBarDown);
         var span:Number = 760;
         var thumbH:Number = Math.max(28, span * this.hzmVisSlots / this.hzmView.length);
         var maxS:int = this.hzmView.length - this.hzmVisSlots;
         var travel:Number = span - thumbH;
         var thumbY:Number = maxS > 0 ? travel * this.hzmScroll / maxS : 0;
         var thumb:Sprite = this.hzmBox(track, 1, thumbY, 10, thumbH, 0x3A4652, 0.95, 0x3A4652, 1);
         thumb.name = "hzmScrollThumb";
         thumb.mouseEnabled = true;
         thumb.addEventListener(MouseEvent.MOUSE_DOWN, this.hzmOnBarDown);
      }

      private function hzmOnBarDown(e:MouseEvent) : void
      {
         e.stopPropagation();
         this.hzmBarDrag = true;
         this.hzmBarGrab = e.localY;
         this.hzmBarTo(e);
      }

      private function hzmOnBarMove(e:MouseEvent) : void
      {
         if(!this.hzmBarDrag) { return; }
         this.hzmBarTo(e);
      }

      private function hzmOnBarUp(e:MouseEvent) : void
      {
         this.hzmBarDrag = false;
      }

      // Purpose: redraw after a search release when the click did not already redraw.
      // Inputs: stage mouse up. Outputs: caret cleared. Does not clear the query.
      private function hzmOnSearchUp(e:MouseEvent) : void
      {
         // A press that began while Search owned the keyboard must activate the control
         // on mouse up. Enter releases Search through hzmSearchKey and never needed this click.
         // Waiting for CLICK lost the first press whenever Accept or a redraw destroyed the row.
         if(this.hzmPressSearch && this.hzmPressName.length > 0 && this.hzmPressName != "hzmSearchBox")
         {
            var upName:String = this.hzmControlName(e.target);
            if(upName == this.hzmPressName || upName.length == 0)
            {
               this.hzmActivatePress(this.hzmPressName);
               this.hzmPressName = "";
               this.hzmPressSearch = false;
               return;
            }
         }
         this.hzmPressSearch = false;
         if(!this.hzmSearchRedraw)
         {
            return;
         }
         var t:* = e.target;
         while(t)
         {
            if(this.hzmIsSearchControl(String(t.name)))
            {
               return;
            }
            t = t.parent;
         }
         this.hzmSearchRedraw = false;
         if(this.hzmOn)
         {
            this.hzmDraw();
         }
      }

      private function hzmIsSearchControl(nm:String) : Boolean
      {
         if(nm == null || nm.length == 0)
         {
            return false;
         }
         if(nm == "hzmSearchBox" || nm == "hzmClearBtn" || nm == "hzmSortBtn" || nm == "hzmHideBtn" || nm == "hzmQtBtn" || nm == "hzmTrackBtn" || nm == "hzmMapBtn" || nm == "hzmCourseBtn" || nm == "hzmDetailFold" || nm == "hzmScrollTrack" || nm == "hzmScrollThumb" || nm == "hzmExpandAll" || nm == "hzmCollapseAll" || nm == "hzmDoneFold" || nm.indexOf("hzmSortOpt") == 0)
         {
            return true;
         }
         if(nm.indexOf("cat") == 0 || nm.indexOf("loc") == 0 || nm.indexOf("obj") == 0)
         {
            return true;
         }
         var c:String = nm.charAt(0);
         return (c == "q" || c == "h") && nm.length > 1;
      }

      private function hzmBarTo(e:MouseEvent) : void
      {
         if(this.hzmView == null || this.hzmRoot == null) { return; }
         var list:Sprite = this.hzmRoot.getChildByName("hzmListPane") as Sprite;
         if(list == null) { return; }
         // The list pane is the left Ship Builder card. Use stage coordinates against the pane.
         var paneY:Number = 186 + 42;
         var localY:Number = e.stageY - paneY;
         var span:Number = 760;
         var thumbH:Number = Math.max(28, span * this.hzmVisSlots / this.hzmView.length);
         var travel:Number = span - thumbH;
         var maxS:int = this.hzmView.length - this.hzmVisSlots;
         if(maxS < 1 || travel <= 0) { return; }
         var t:Number = (localY - thumbH / 2) / travel;
         if(t < 0) { t = 0; }
         if(t > 1) { t = 1; }
         this.hzmScroll = int(Math.round(t * maxS));
         this.hzmClampScroll();
         this.hzmDraw();
      }

      private function hzmCatName(t:int) : String
      {
         if(t == 1)
         {
            return this.hzmT("catMain", "MAIN");
         }
         if(t == 2)
         {
            return this.hzmT("catFaction", "FACTION");
         }
         if(t == 3)
         {
            return this.hzmT("catMisc", "MISC");
         }
         if(t == 4)
         {
            return this.hzmT("catMission", "MISSION");
         }
         if(t == 0)
         {
            return this.hzmT("catActivity", "ACTIVITY");
         }
         return this.hzmT("catUnclassified", "UNCLASSIFIED");
      }

      private function hzmDrawDetail(right:Sprite, sc:Number) : void
      {
         var q:Object = this.hzmSelected();
         if(q == null)
         {
            return;
         }
            this.hzmOrbit(right, 644, 818);
         var body:Sprite = new Sprite();
         body.name = "hzmDetailBody";
         body.y = 40;
         right.addChild(body);
         var well:Sprite = this.hzmBox(body, 22, 0, 52, 52, 0x101820, 0.95, 0x2A3A44, 0.7);
         well.mouseEnabled = false;
         this.hzmAttachDetailIcon(well, q);
         var metaD:String = this.hzmMetaRight(q);
         var titleW:Number = metaD.length > 0 ? 338 : 530;
         this.hzmText(body, String(q.sName != null ? q.sName : ""), 84, 0, titleW, int(18 * sc), this.hzmTextCol, true);
         var facName:String = "";
         try
         {
            facName = this.hzmPlain(FactionUtils.GetFactionName(q.iFaction != null ? int(q.iFaction) : 0));
         }
         catch(facErr:Error)
         {
            facName = "";
         }
         var catLab:String = this.hzmCatName(this.hzmTypeOf(q));
         var pillX:Number = 84;
         pillX += this.hzmMetaPill(body, pillX, 28, catLab, 0x101820, 0.95, this.hzmEdge(), this.hzmMute) + 8;
         if(facName.length > 0 && facName.toUpperCase() != catLab.toUpperCase())
         {
            pillX += this.hzmMetaPill(body, pillX, 28, facName.toUpperCase(), 0x101820, 0.95, this.hzmEdge(), this.hzmMute) + 8;
         }
         if(q.bActive)
         {
            this.hzmMetaPill(body, pillX, 28, this.hzmT("active", "ACTIVE"), this.hzmAccent, 0.22, this.hzmAccent, this.hzmAccent);
         }
         if(metaD.length > 0)
         {
            this.hzmAlignRight(this.hzmText(body, metaD, 430, 2, 190, 11, this.hzmAccent, true), this.hzmAccent);
         }
         var loc:Object = this.hzmLocOf(q);
         var destY:Number = 60;
         var destBox:Sprite = this.hzmBox(body, 16, destY, 608, 54, 0x101820, 0.92, 0x2A3A44, 0.7);
         var sysRaw:String = this.hzmPlain(String(loc.system));
         if(sysRaw.length == 0) { sysRaw = String(loc.system); }
         var planetRaw:String = this.hzmPlain(String(loc.planet));
         if(planetRaw.length == 0) { planetRaw = String(loc.planet); }
         var placeRaw:String = loc.place != null ? this.hzmPlain(String(loc.place)) : "";
         if(placeRaw.length == 0 && loc.place != null) { placeRaw = String(loc.place); }
         var sys:String = sysRaw.length > 0 ? sysRaw.toUpperCase() : this.hzmT("unknown", "UNKNOWN LOCATION");
         var planet:String = planetRaw.length > 0 ? planetRaw.toUpperCase() : "";
         var place:String = placeRaw.length > 0 ? placeRaw.toUpperCase() : "";
         this.hzmText(destBox, sys, 12, 4, 580, 11, this.hzmAccent, true);
         this.hzmText(destBox, planet, 12, 20, 580, 11, this.hzmTextCol, false);
         if(place.length > 0 && place != planet)
         {
            this.hzmText(destBox, place, 12, 36, 580, 10, this.hzmMute, false);
         }
         var descTxt:String = String(q.sDescription != null ? q.sDescription : "");
         var y:Number = 122;
         if(descTxt.length > 0)
         {
            var desc:TextField = this.hzmText(body, descTxt, 16, y, 608, int(13 * sc), this.hzmTextCol, false);
            desc.wordWrap = true;
            desc.multiline = true;
            desc.height = Math.max(18, desc.textHeight + 6);
            y += desc.height + 8;
         }
         this.hzmRail(body, 12, y + 2);
         this.hzmText(body, this.hzmT("objectives", "OBJECTIVES"), 22, y, 300, int(12 * sc), this.hzmMute, true);
         y += 22;
         var objTop:Number = y;
         var objPane:Sprite = new Sprite();
         objPane.name = "hzmObjPane";
         objPane.y = 40 + objTop - this.hzmObjScroll;
         right.addChild(objPane);
         var oy:Number = 0;
         var doneN:int = 0;
         var currentMarked:Boolean = false;
         if(q.aObjectives)
         {
            var i:int = 0;
            while(i < q.aObjectives.length)
            {
               var ob:Object = q.aObjectives[i];
               if(ob != null && ob.bComplete === true) { doneN++; }
               if(ob != null && ob.bComplete !== true)
               {
                  oy = this.hzmDrawObjLine(objPane, ob, oy, sc, !currentMarked);
                  if(ob.bFailed !== true) { currentMarked = true; }
               }
               i++;
            }
         }
         if(!this.hzmHideDone && doneN > 0)
         {
            var fold:Sprite = this.hzmBox(objPane, 16, oy, 608, 24, 0x192027, 0.95, 0x2A3A44, 0.45);
            fold.name = "hzmDoneFold";
            this.hzmPlusMinus(fold, 6, 3, this.hzmDoneOpen, this.hzmMute);
            this.hzmText(fold, this.hzmT("completedObjectives", "COMPLETED OBJECTIVES") + " (" + String(doneN) + ")", 30, 3, 560, 11, this.hzmMute, true);
            fold.addEventListener(MouseEvent.CLICK, this.hzmClickDone);
            oy += 28;
            if(this.hzmDoneOpen && q.aObjectives)
            {
               i = 0;
               while(i < q.aObjectives.length)
               {
                  ob = q.aObjectives[i];
                  if(ob != null && ob.bComplete === true)
                  {
                     oy = this.hzmDrawObjLine(objPane, ob, oy, sc, false);
                  }
                  i++;
               }
            }
         }
         var objH:Number = 818 - 48 - objTop - 8;
         this.hzmObjMax = Math.max(0, int(oy - objH));
         if(this.hzmObjScroll > this.hzmObjMax) { this.hzmObjScroll = this.hzmObjMax; }
         var objMask:Sprite = new Sprite();
         objMask.graphics.beginFill(0x000000, 1);
         objMask.graphics.drawRect(8, 40 + objTop, 628, objH);
         objMask.graphics.endFill();
         right.addChild(objMask);
         objPane.mask = objMask;
         var actY:Number = 780;
         var track:Sprite = this.hzmBox(right, 16, actY, 196, 32, this.hzmAccent, 0.22, this.hzmAccent, 0.9);
         track.name = "hzmTrackBtn";
         this.hzmText(track, q.bActive ? this.hzmT("active", "ACTIVE") : this.hzmT("makeActive", "MAKE ACTIVE"), 10, 7, 128, int(11 * sc), this.hzmTextCol, true);
         this.hzmKeycapRight(track, 196, 6, this.hzmKeyName("Accept", "E"), this.hzmTextCol);
         track.addEventListener(MouseEvent.CLICK, this.hzmClickTrack);
         var map:Sprite = this.hzmBox(right, 220, actY, 196, 32, 0x101820, 0.95, 0x2A3A44, 0.9);
         map.name = "hzmMapBtn";
         this.hzmText(map, this.hzmT("showOnMap", "SHOW ON MAP"), 8, 7, 128, int(11 * sc), this.hzmTextCol, false);
         this.hzmKeycapRight(map, 196, 6, this.hzmKeyName("YButton", "R"), this.hzmTextCol);
         map.addEventListener(MouseEvent.CLICK, this.hzmClickMap);
         var course:Sprite = this.hzmBox(right, 424, actY, 204, 32, 0x101820, 0.95, 0x2A3A44, 0.9);
         course.name = "hzmCourseBtn";
         this.hzmText(course, this.hzmT("setCourse", "SET COURSE"), 8, 7, 136, int(11 * sc), this.hzmTextCol, false);
         this.hzmKeycapRight(course, 204, 6, this.hzmKeyName("XButton", "V"), this.hzmTextCol);
         course.addEventListener(MouseEvent.CLICK, this.hzmClickCourse);
         this.hzmDetailMax = 0;
      }

      // Purpose: one objective row with a vector diamond or check. Current incomplete objective is prominent.
      private function hzmDrawObjLine(pane:Sprite, ob:Object, y:Number, sc:Number, current:Boolean) : Number
      {
         var failed:Boolean = ob.bFailed === true;
         var done:Boolean = ob.bComplete === true;
         var picked:Boolean = ob.uIndex != null && int(ob.uIndex) == this.hzmObjIndex;
         var line:Sprite = this.hzmBox(pane, 16, y, 608, 30, picked || current ? 0x142D33 : 0x181E24, 0.95, picked ? this.hzmAccent : 0x2A3A44, picked || current ? 0.7 : 0.25);
         if(picked || current)
         {
            line.graphics.beginFill(this.hzmAccent, 1);
            line.graphics.drawRect(2, 6, 3, 20);
            line.graphics.endFill();
         }
         if(failed)
         {
            this.hzmText(line, "!", 10, 5, 16, 13, 0xFF6A6A, true);
         }
         else if(done)
         {
            this.hzmCheck(line, 10, 8, this.hzmMute);
         }
         else
         {
            this.hzmDiamond(line, 10, 8, current || picked ? this.hzmAccent : this.hzmTextCol);
         }
         this.hzmText(line, String(ob.sName != null ? ob.sName : ""), 30, 5, 560, int(12 * sc), failed ? 0xFF6A6A : (done ? this.hzmMute : this.hzmTextCol), picked || current);
         line.name = "obj" + String(ob.uIndex != null ? ob.uIndex : -1);
         line.addEventListener(MouseEvent.CLICK, this.hzmClickObj);
         return y + 34;
      }

      private function hzmClickFold(e:MouseEvent) : void
      {
         if(this.hzmMouseActed) { this.hzmMouseActed = false; return; }
         this.hzmSearchOn = false;
         this.hzmDetailOpen = !this.hzmDetailOpen;
         this.hzmDraw();
      }

      private function hzmClickSearch(e:MouseEvent) : void
      {
         this.hzmSearchOn = true;
         this.hzmDraw();
      }

      // Purpose: a click outside the search box leaves typing mode. Hover never starts it.
      private function hzmOnStageDown(e:MouseEvent) : void
      {
         this.hzmMouseActed = false;
         this.hzmPressName = this.hzmControlName(e.target);
         this.hzmPressSearch = this.hzmSearchOn;
         if(this.hzmSortOpen && this.hzmPressName != "hzmSortBtn" && this.hzmPressName.indexOf("hzmSortOpt") != 0)
         {
            this.hzmSortOpen = false;
            this.hzmSearchRedraw = true;
         }
         if(!this.hzmOn || !this.hzmSearchOn)
         {
            return;
         }
         if(this.hzmPressName == "hzmSearchBox")
         {
            return;
         }
         // Release typing on the press, but do not redraw. A redraw here destroys
         // the row before mouse up, so the first click is lost.
         this.hzmSearchOn = false;
         this.hzmSearchRedraw = true;
      }

      private function hzmControlName(start:*) : String
      {
         var t:* = start;
         while(t)
         {
            var nm:String = String(t.name);
            if(this.hzmIsSearchControl(nm)) { return nm; }
            t = t.parent;
         }
         return "";
      }

      private function hzmActivatePress(nm:String) : void
      {
         if(nm == null || nm.length == 0) { return; }
         this.hzmSearchOn = false;
         this.hzmSearchRedraw = false;
         this.hzmMouseActed = true;
         if(nm.indexOf("hzmSortOpt") == 0)
         {
            this.hzmSort = int(nm.substring(10));
            this.hzmSortOpen = false;
            this.hzmApply();
            this.hzmDraw();
            return;
         }
         if(nm == "hzmSortBtn")
         {
            this.hzmSortOpen = !this.hzmSortOpen;
            this.hzmDraw();
            return;
         }
         if(nm.indexOf("q") == 0 && nm.length > 1)
         {
            var qIdx:int = int(nm.substring(1));
            var qDbl:Boolean = this.hzmNoteRow(qIdx);
            this.hzmSel = qIdx;
            this.hzmObjIndex = -1;
            this.hzmDraw();
            if(qDbl) { this.hzmDblDone = true; this.hzmTrack(); }
            return;
         }
         if(nm.indexOf("h") == 0 && nm.length > 1)
         {
            var idx:int = int(nm.substring(1));
            if(this.hzmView != null && idx >= 0 && idx < this.hzmView.length)
            {
               var key:String = String(this.hzmView[idx].key);
               this.hzmCollapsed[key] = this.hzmCollapsed[key] !== true;
               this.hzmApply();
               this.hzmDraw();
            }
            return;
         }
         if(nm.indexOf("cat") == 0)
         {
            this.hzmCat = int(nm.substring(3));
            if(this.hzmCat == 2) { this.hzmSort = 4; }
            this.hzmApply();
            this.hzmDraw();
            return;
         }
         if(nm.indexOf("loc") == 0)
         {
            this.hzmLoc = int(nm.substring(3));
            this.hzmApply();
            this.hzmDraw();
            return;
         }
         if(nm.indexOf("obj") == 0)
         {
            this.hzmObjIndex = int(nm.substring(3));
            this.hzmDraw();
            return;
         }
         if(nm == "hzmSortBtn") { this.hzmSort = (this.hzmSort + 1) % 5; this.hzmApply(); this.hzmDraw(); return; }
         if(nm == "hzmHideBtn") { this.hzmHideDone = !this.hzmHideDone; this.hzmDraw(); return; }
         if(nm == "hzmQtBtn") { this.hzmToggleQt(); return; }
         if(nm == "hzmTrackBtn") { this.hzmTrack(); this.hzmDraw(); return; }
         if(nm == "hzmMapBtn") { this.hzmShowMap(); return; }
         if(nm == "hzmCourseBtn") { this.hzmPlot(); return; }
         if(nm == "hzmClearBtn") { this.hzmQuery = ""; this.hzmApply(); this.hzmDraw(); return; }
         if(nm == "hzmDetailFold") { this.hzmDetailOpen = !this.hzmDetailOpen; this.hzmDraw(); return; }
         if(nm == "hzmExpandAll") { this.hzmSetAllGroups(false); return; }
         if(nm == "hzmCollapseAll") { this.hzmSetAllGroups(true); return; }
         if(nm == "hzmDoneFold") { this.hzmDoneOpen = !this.hzmDoneOpen; this.hzmDraw(); return; }
         this.hzmDraw();
      }

      private function hzmClickClear(e:MouseEvent) : void
      {
         if(this.hzmMouseActed) { this.hzmMouseActed = false; return; }
         e.stopPropagation();
         this.hzmQuery = "";
         this.hzmApply();
         this.hzmDraw();
      }

      private function hzmClickSort(e:MouseEvent) : void
      {
         if(this.hzmMouseActed) { this.hzmMouseActed = false; return; }
         this.hzmSearchOn = false;
         this.hzmSortOpen = !this.hzmSortOpen;
         this.hzmDraw();
      }

      private function hzmClickSortOpt(e:MouseEvent) : void
      {
         if(this.hzmMouseActed) { this.hzmMouseActed = false; return; }
         e.stopPropagation();
         var nm:String = String(e.currentTarget.name);
         this.hzmSort = int(nm.substring(10));
         this.hzmSortOpen = false;
         this.hzmApply();
         this.hzmDraw();
      }

      private function hzmClickCat(e:MouseEvent) : void
      {
         if(this.hzmMouseActed) { this.hzmMouseActed = false; return; }
         this.hzmSearchOn = false;
         var nm:String = String(e.currentTarget.name);
         this.hzmCat = int(nm.substring(3));
         // The Faction category defaults to native faction groups.
         if(this.hzmCat == 2) { this.hzmSort = 4; }
         this.hzmApply();
         this.hzmDraw();
      }

      private function hzmClickLoc(e:MouseEvent) : void
      {
         if(this.hzmMouseActed) { this.hzmMouseActed = false; return; }
         this.hzmSearchOn = false;
         var nm:String = String(e.currentTarget.name);
         this.hzmLoc = int(nm.substring(3));
         this.hzmApply();
         this.hzmDraw();
      }

      private function hzmClickHide(e:MouseEvent) : void
      {
         if(this.hzmMouseActed) { this.hzmMouseActed = false; return; }
         this.hzmSearchOn = false;
         this.hzmHideDone = !this.hzmHideDone;
         this.hzmDraw();
      }

      private function hzmClickQt(e:MouseEvent) : void
      {
         if(this.hzmMouseActed) { this.hzmMouseActed = false; return; }
         this.hzmSearchOn = false;
         this.hzmToggleQt();
      }

      private function hzmClickTrack(e:MouseEvent) : void
      {
         if(this.hzmMouseActed) { this.hzmMouseActed = false; return; }
         this.hzmSearchOn = false;
         this.hzmTrack();
      }

      private function hzmClickMap(e:MouseEvent) : void
      {
         if(this.hzmMouseActed) { this.hzmMouseActed = false; return; }
         this.hzmSearchOn = false;
         this.hzmShowMap();
      }

      private function hzmClickCourse(e:MouseEvent) : void
      {
         if(this.hzmMouseActed) { this.hzmMouseActed = false; return; }
         this.hzmSearchOn = false;
         this.hzmPlot();
      }

      private function hzmClickHead(e:MouseEvent) : void
      {
         if(this.hzmMouseActed) { this.hzmMouseActed = false; return; }
         this.hzmSearchOn = false;
         var idx:int = int(String(e.currentTarget.name).substring(1));
         if(this.hzmView != null && idx >= 0 && idx < this.hzmView.length)
         {
            this.hzmSearchOn = false;
            var key:String = String(this.hzmView[idx].key);
            this.hzmCollapsed[key] = this.hzmCollapsed[key] !== true;
            this.hzmApply();
            this.hzmDraw();
         }
      }

      private function hzmClickExpand(e:MouseEvent) : void
      {
         if(this.hzmMouseActed) { this.hzmMouseActed = false; return; }
         this.hzmSearchOn = false;
         this.hzmSetAllGroups(false);
      }

      private function hzmClickCollapse(e:MouseEvent) : void
      {
         if(this.hzmMouseActed) { this.hzmMouseActed = false; return; }
         this.hzmSearchOn = false;
         this.hzmSetAllGroups(true);
      }

      private function hzmClickDone(e:MouseEvent) : void
      {
         if(this.hzmMouseActed) { this.hzmMouseActed = false; return; }
         this.hzmSearchOn = false;
         this.hzmDoneOpen = !this.hzmDoneOpen;
         this.hzmDraw();
      }

      private function hzmClickRow(e:MouseEvent) : void
      {
         if(this.hzmMouseActed) { this.hzmMouseActed = false; return; }
         // Leave typing mode so the detail panel can update. Keep the search text.
         // Single click only selects. Double-click Make Active is handled separately.
         this.hzmSearchOn = false;
         var idx:int = int(String(e.currentTarget.name).substring(1));
         var dbl:Boolean = this.hzmNoteRow(idx);
         this.hzmSel = idx;
         this.hzmObjIndex = -1;
         this.hzmDraw();
         if(dbl)
         {
            this.hzmDblDone = true;
            this.hzmTrack();
         }
      }

      private function hzmDblRow(e:MouseEvent) : void
      {
         if(this.hzmMouseActed) { this.hzmMouseActed = false; return; }
         if(this.hzmDblDone) { this.hzmDblDone = false; return; }
         this.hzmSearchOn = false;
         this.hzmSel = int(String(e.currentTarget.name).substring(1));
         this.hzmObjIndex = -1;
         this.hzmTrack();
      }

      private function hzmClickObj(e:MouseEvent) : void
      {
         if(this.hzmMouseActed) { this.hzmMouseActed = false; return; }
         this.hzmSearchOn = false;
         this.hzmObjIndex = int(String(e.currentTarget.name).substring(3));
         this.hzmDraw();
      }
      // =================== end Horizon UI Mission Log ===================
